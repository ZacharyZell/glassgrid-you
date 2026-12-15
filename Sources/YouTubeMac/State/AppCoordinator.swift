import AppKit
import Foundation
import Observation
import UniformTypeIdentifiers
@preconcurrency import UserNotifications
import WebKit
import YouTubeMacCore

/// Initial content requested when opening a new window (`⌘N`, `Open in New Window`, or `Launch Preset in New Window`).
public enum WindowLaunchRequest: Sendable {
    case standard
    case url(URL, TabRoutingMode)
    case multiviewPreset(MultiviewPreset)
    case workspaceWindow(WorkspaceWindowSnapshot, targetFrame: CGRect)
    case multiviewSharePayload(MultiviewSharePayload)
}

/// App-wide multi-window coordinator owning shared singletons (`AppSettings`, `SystemPlaybackGuard`,
/// single `FloatingMiniPlayerController`, `SparkleUpdaterManager`, and WebKit theme cookie sync) and
/// routing commands, Dock reopen, Menu Bar controls, and deep links cleanly to the active window.
@MainActor
@Observable
public final class AppCoordinator {
    public static weak var sharedActive: AppCoordinator?

    public let settings: AppSettings
    public let updater: SparkleUpdaterManager
    @ObservationIgnored
    public private(set) lazy var agentBridge: AgentBridgeController = AgentBridgeController(coordinator: self)

    @ObservationIgnored
    public private(set) lazy var livePulseStore: LivePulseStore = LivePulseStore(
        settings: settings,
        coordinator: self
    )

    public private(set) var windowOrder: [UUID] = []
    public var activeWindowID: UUID?
    public var floatingMiniPlayerOwnerWindowID: UUID?
    public var currentAudioOutputName: String = "System Output"
    public var isAirPlayAudioActive: Bool = false
    public var connectedDisplays: [ConnectedDisplayDescriptor] = []
    public var selectedSettingsTab: SettingsTabID = .general

    @ObservationIgnored
    public var openSettingsHandler: (() -> Void)?

    @ObservationIgnored
    public var hasAutoPresentedOnboardingThisSession: Bool = false

    @ObservationIgnored
    private var screenParametersObserver: (any NSObjectProtocol)?

    @ObservationIgnored
    private var calendarDayObserver: (any NSObjectProtocol)?

    @ObservationIgnored
    private var didBecomeActiveObserver: (any NSObjectProtocol)?

    @ObservationIgnored
    private var midnightRolloverTask: Task<Void, Never>?

    @ObservationIgnored
    private var controllersByID: [UUID: AppController] = [:]

    @ObservationIgnored
    private var pendingLaunchRequests: [UUID: WindowLaunchRequest] = [:]

    @ObservationIgnored
    private var pendingProfileIDs: [UUID: UUID] = [:]

    @ObservationIgnored
    private var gameReminderTimerTask: Task<Void, Never>?

    @ObservationIgnored
    private var hasRequestedNotificationPermission = false

    @ObservationIgnored
    let floatingMiniPlayer: FloatingMiniPlayerController

    @ObservationIgnored
    private let systemPlaybackGuard = SystemPlaybackGuard()

    @ObservationIgnored
    public let sponsorBlockClient = SponsorBlockClient()

    @ObservationIgnored
    public let deArrowClient = DeArrowClient()

    @ObservationIgnored
    public let channelInboxClient = ChannelInboxClient()

    @ObservationIgnored
    public let suggestClient = YouTubeSuggestClient()

    public let geolocationBridge = StreamingGeolocationBridge()

    public var locationAuthorizationStatus: StreamingLocationAuthStatus {
        geolocationBridge.authorizationStatus
    }

    public func refreshStreamingLocationStatus() {
        geolocationBridge.refreshStatus()
    }

    public func requestStreamingLocationPermission() {
        geolocationBridge.requestAuthorizationIfNeeded()
    }

    public func openLocationPrivacySystemSettings() {
        geolocationBridge.openSystemLocationSettings()
    }

    @ObservationIgnored
    private let globalHotKeyManager = GlobalHotKeyManager()

    @ObservationIgnored
    let notchHUD = NotchMediaHUDController()

    public var livePulse: LivePulseStore {
        livePulseStore
    }

    @ObservationIgnored
    public var initialThemeCookieSyncTask: Task<Void, Never>?

    @ObservationIgnored
    private var appearanceSyncTask: Task<Void, Never>?

    @ObservationIgnored
    private var serviceResetGeneration: [String: Int] = [:]

    public func resetGeneration(for serviceID: String) -> Int {
        serviceResetGeneration[serviceID, default: 0]
    }

    @ObservationIgnored
    public var openWindowHandler: ((UUID) -> Void)? {
        didSet {
            if openWindowHandler != nil {
                agentBridge.notifyWindowReady()
            }
        }
    }

    public init(settings: AppSettings = AppSettings()) {
        self.settings = settings
        self.updater = SparkleUpdaterManager(settings: settings)
        self.floatingMiniPlayer = FloatingMiniPlayerController(
            initialSavedFrame: settings.savedMiniPlayerFrame,
            initialSavedGridFrame: settings.savedMiniPlayerGridFrame,
            initialOpacity: settings.miniPlayerOpacity,
            initialPeekAwayEnabled: settings.miniPlayerPeekAwayEnabled,
            initialNightDimmerLevel: settings.miniPlayerNightDimmerLevel
        )
        _ = self.agentBridge

        bindSharedSettingsObservers()
        ThemeRuntime.shared.apply(palette: settings.activeHolidayPalette)
        bindSharedFloatingMiniPlayerCallbacks()
        refreshAudioOutputStatus()
        refreshConnectedDisplays()
        screenParametersObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refreshConnectedDisplays()
            }
        }
        calendarDayObserver = NotificationCenter.default.addObserver(
            forName: .NSCalendarDayChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleCalendarDayDidChange()
            }
        }
        didBecomeActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.geolocationBridge.refreshStatus()
            }
        }
        scheduleMidnightRolloverTask()
        updateSystemPlaybackGuard(enabled: settings.autoPauseOnSystemEvents)
        updateGlobalHotKeys(enabled: settings.globalHotkeysEnabled)
        if NSApp != nil {
            refreshNotchMediaHUD()
        }

        // Sync YouTube's PREF cookie once before the first window sends its initial HTTP request.
        self.initialThemeCookieSyncTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.syncThemeCookieToWebKitStore()
            self.initialThemeCookieSyncTask = nil
        }
        reconcileGameReminderTimer()
    }

    /// All currently registered open window controllers in deterministic creation order.
    public var openWindows: [AppController] {
        windowOrder.compactMap { controllersByID[$0] }
    }

    public var hasMultipleWindows: Bool {
        windowOrder.count > 1
    }

    public var hasActiveMultiviewWindow: Bool {
        openWindows.contains(where: \.isMultiviewActive)
    }

    public var hasAnyWindowInLiveFullscreen: Bool {
        openWindows.contains(where: \.hasLiveFullscreenTab)
    }

    /// Active command target for macOS menu shortcuts, Dock actions, and incoming URLs.
    /// Optional so a 0-window state (all windows closed while app stays running) never crashes.
    public var commandTarget: AppController? {
        if let key = NSApp?.keyWindow,
           let match = openWindows.first(where: { $0.mainWindow === key }) {
            return match
        }
        if let main = NSApp?.mainWindow,
           let match = openWindows.first(where: { $0.mainWindow === main }) {
            return match
        }
        if let activeWindowID, let active = controllersByID[activeWindowID] {
            return active
        }
        return openWindows.first
    }

    /// Controller surfaced in the Menu Bar popover and Dock Now Playing controls.
    /// Prioritizes an actively playing floating Mini-Player owner, then the focused window if playing,
    /// then any playing window, before falling back to `commandTarget`.
    public var nowPlayingController: AppController? {
        if let ownerID = floatingMiniPlayerOwnerWindowID,
           let owner = controllersByID[ownerID],
           owner.nowPlayingStatus.isPlaying {
            return owner
        }
        if let target = commandTarget, target.nowPlayingStatus.isPlaying {
            return target
        }
        if let playing = openWindows.first(where: { $0.nowPlayingStatus.isPlaying }) {
            return playing
        }
        if let ownerID = floatingMiniPlayerOwnerWindowID,
           let owner = controllersByID[ownerID] {
            return owner
        }
        return commandTarget
    }

    /// Strictly idempotent lookup/creation of the `AppController` backing a SwiftUI `WindowGroup` scene ID.
    public func controller(for windowID: UUID) -> AppController {
        if let existing = controllersByID[windowID] {
            return existing
        }

        let isPrimary = windowOrder.isEmpty
        let launchRequest = pendingLaunchRequests.removeValue(forKey: windowID) ?? .standard
        let requestedProfileID = pendingProfileIDs.removeValue(forKey: windowID)
        let resolvedProfile = StreamingProfileCatalog.resolve(
            id: requestedProfileID,
            in: settings.streamingProfiles
        )
        let controller = AppController(
            windowID: windowID,
            isPrimaryWindow: isPrimary,
            launchRequest: launchRequest,
            initialProfileID: resolvedProfile.id,
            coordinator: self
        )
        controllersByID[windowID] = controller
        windowOrder.append(windowID)
        if activeWindowID == nil {
            activeWindowID = windowID
        }
        agentBridge.notifyWindowReady()
        return controller
    }

    /// Opens a fresh macOS window (`⌘N`) optionally preloaded with a URL, saved Multiview preset, or Streaming Profile.
    public func openNewWindow(request: WindowLaunchRequest = .standard, profileID: UUID? = nil) {
        let newID = UUID()
        pendingLaunchRequests[newID] = request
        let targetProfileID: UUID?
        if let profileID {
            targetProfileID = profileID
        } else if case .workspaceWindow(let snapshot, _) = request {
            targetProfileID = snapshot.profileID
        } else {
            targetProfileID = commandTarget?.activeProfileID
        }
        if let targetProfileID {
            pendingProfileIDs[newID] = StreamingProfileCatalog.resolve(
                id: targetProfileID,
                in: settings.streamingProfiles
            ).id
        }
        NSApp?.activate(ignoringOtherApps: true)
        openWindowHandler?(newID)
    }

    public func openNewWindow(
        profileID: UUID,
        initialURL: URL? = nil,
        serviceID: String? = nil
    ) {
        let resolvedProfile = StreamingProfileCatalog.resolve(id: profileID, in: settings.streamingProfiles)
        let request: WindowLaunchRequest
        if let initialURL {
            request = .url(initialURL, YouTubeURLRouter.preferredRoutingMode(for: initialURL))
        } else if let serviceID,
                  let service = StreamingServiceCatalog.service(id: serviceID) {
            request = .url(service.homeURL, service.routingMode)
        } else {
            request = .standard
        }
        openNewWindow(request: request, profileID: resolvedProfile.id)
    }

    public func openURLInNewWindow(_ url: URL, routingMode: TabRoutingMode? = nil) {
        let mode = routingMode ?? YouTubeURLRouter.preferredRoutingMode(for: url)
        openNewWindow(request: .url(url, mode))
    }

    /// Opens the Preferences window directly to `tab` and activates the application.
    public func openSettings(tab: SettingsTabID) {
        selectedSettingsTab = tab
        openSettingsHandler?()
        NSApp?.activate(ignoringOtherApps: true)
    }

    public func launchPresetInNewWindow(_ preset: MultiviewPreset) {
        openNewWindow(request: .multiviewPreset(preset))
    }

    /// Cascades a newly opened secondary window slightly offset from the currently active window
    /// without ever touching Window 1's saved `setFrameAutosaveName` bounds.
    public func cascadeSecondaryWindow(_ newWindow: NSWindow, excluding windowID: UUID) {
        let reference = (activeWindowID != windowID ? activeWindowID.flatMap { controllersByID[$0]?.mainWindow } : nil)
            ?? openWindows.first(where: { $0.windowID != windowID })?.mainWindow
        guard let reference else { return }

        let refFrame = reference.frame
        var nextOrigin = NSPoint(x: refFrame.origin.x + 26, y: refFrame.origin.y - 26)
        let screenFrame = (reference.screen ?? NSScreen.main)?.visibleFrame ?? refFrame
        let size = newWindow.frame.size

        if nextOrigin.x + size.width > screenFrame.maxX {
            nextOrigin.x = max(screenFrame.minX + 20, screenFrame.minX + 40)
        }
        if nextOrigin.y < screenFrame.minY {
            nextOrigin.y = max(screenFrame.minY + 20, screenFrame.maxY - size.height - 24)
        }
        newWindow.setFrameOrigin(nextOrigin)
    }

    public func markWindowActive(_ windowID: UUID) {
        guard controllersByID[windowID] != nil else { return }
        if activeWindowID != windowID {
            activeWindowID = windowID
            refreshNotchMediaHUD()
        }
    }

    /// Cleans up a closing window's `WKWebView`s, observers, tasks, and shared Mini-Player ownership.
    public func handleWindowWillClose(_ windowID: UUID) {
        guard let closing = controllersByID[windowID] else { return }

        // Persist session before tearing down the last/primary window so relaunch or Dock reopen restores cleanly.
        if closing.isPrimaryWindow || windowOrder.count == 1 {
            closing.persistSessionForClose()
        }

        if floatingMiniPlayerOwnerWindowID == windowID {
            floatingMiniPlayerOwnerWindowID = nil
        }

        closing.teardownWindow()
        controllersByID.removeValue(forKey: windowID)
        windowOrder.removeAll { $0 == windowID }

        if activeWindowID == windowID {
            activeWindowID = windowOrder.last
        }

        livePulseStore.removeWindowSignals(windowID: windowID)
        livePulseStore.reconcileLifecycle()
        refreshNotchMediaHUD()
    }

    /// Enforces single shared `FloatingMiniPlayerController` ownership across all windows,
    /// refusing transfer when a floating tab or the previous owner is currently in live WebKit fullscreen.
    public func prepareMiniPlayerOwnership(for windowID: UUID) -> Bool {
        if floatingMiniPlayer.hasLiveFullscreenTab {
            return false
        }
        if let existingOwnerID = floatingMiniPlayerOwnerWindowID,
           existingOwnerID != windowID,
           let previousOwner = controllersByID[existingOwnerID] {
            if previousOwner.hasLiveFullscreenTab {
                return false
            }
            previousOwner.dockMiniPlayer(selectTab: false, focusMain: false)
            if previousOwner.isMiniPlayer {
                return false
            }
        }
        floatingMiniPlayerOwnerWindowID = windowID
        return true
    }

    public func releaseMiniPlayerOwnership(for windowID: UUID) {
        if floatingMiniPlayerOwnerWindowID == windowID {
            floatingMiniPlayerOwnerWindowID = nil
        }
    }

    // MARK: - AppKit Delegate Lifecycle & Global Actions

    public func handleDockReopen(hasVisibleWindows: Bool) {
        let windows = openWindows
        if windows.isEmpty {
            openNewWindow()
            return
        }
        if windows.count == 1 {
            windows[0].focusMainWindow()
            return
        }
        if let active = activeWindowID.flatMap({ controllersByID[$0] }) ?? windows.first {
            active.focusMainWindow()
        }
    }

    public func bringAllWindowsToFront() {
        NSApp.activate(ignoringOtherApps: true)
        if openWindows.isEmpty {
            openNewWindow()
            return
        }
        for controller in openWindows {
            if let window = controller.mainWindow {
                if window.isMiniaturized {
                    window.deminiaturize(nil)
                }
                window.orderFront(nil)
            }
        }
        commandTarget?.focusMainWindow()
    }

    public func handleAppDidResignActive() {
        // Route background auto-pop-out evaluation to a single eligible window so two windows never fight for the floating panel.
        if let ownerID = floatingMiniPlayerOwnerWindowID, let owner = controllersByID[ownerID] {
            owner.handleAppDidResignActive()
            return
        }
        if let target = commandTarget, target.nowPlayingStatus.isPlaying {
            target.handleAppDidResignActive()
            return
        }
        if let playing = openWindows.first(where: { $0.nowPlayingStatus.isPlaying }) {
            playing.handleAppDidResignActive()
            return
        }
        commandTarget?.handleAppDidResignActive()
    }

    public func handleAppDidBecomeActive() {
        if let ownerID = floatingMiniPlayerOwnerWindowID, let owner = controllersByID[ownerID] {
            owner.handleAppDidBecomeActive()
        } else {
            commandTarget?.handleAppDidBecomeActive()
        }
    }

    public func handleAppWillTerminate() {
        let windows = openWindows
        if let sessionOwner = windows.first(where: \.isPrimaryWindow) ?? commandTarget ?? windows.first {
            sessionOwner.persistSessionForClose()
        }
        for controller in windows {
            controller.handleAppWillTerminate()
        }
        appearanceSyncTask?.cancel()
        appearanceSyncTask = nil
        initialThemeCookieSyncTask?.cancel()
        initialThemeCookieSyncTask = nil
        midnightRolloverTask?.cancel()
        midnightRolloverTask = nil
        gameReminderTimerTask?.cancel()
        gameReminderTimerTask = nil
        if let calendarDayObserver {
            NotificationCenter.default.removeObserver(calendarDayObserver)
            self.calendarDayObserver = nil
        }
        if let didBecomeActiveObserver {
            NotificationCenter.default.removeObserver(didBecomeActiveObserver)
            self.didBecomeActiveObserver = nil
        }
        systemPlaybackGuard.stop()
        globalHotKeyManager.unregisterAll()
        notchHUD.shutdown()
        livePulseStore.shutdown()
        agentBridge.shutdown()
    }

    public func handleIncomingURL(_ url: URL) {
        if MultiviewShareLinkCodec.isMultiviewShareURL(url) {
            if let payload = MultiviewShareLinkCodec.decode(url, tier: .playbackAndNavigation) {
                launchMultiviewSharePayload(payload)
            } else {
                commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Invalid Multiview Share Link")
            }
            return
        }
        if AgentURLActionParser.isActionURL(url) {
            agentBridge.handleActionURL(url)
            return
        }
        if let target = commandTarget {
            target.handleIncomingURL(url)
        } else if let resolved = YouTubeURLRouter.resolveCustomSchemeURL(url) {
            let finalURL = settings.redirectShortsToWatch
                ? (YouTubeURLRouter.rewriteShortsURL(resolved) ?? resolved)
                : resolved
            openURLInNewWindow(finalURL)
        }
    }

    public func launchMultiviewSharePayload(_ payload: MultiviewSharePayload) {
        if let target = commandTarget {
            target.launchMultiviewSharePayload(payload)
            target.focusMainWindow()
        } else {
            openNewWindow(request: .multiviewSharePayload(payload))
        }
    }

    public func handleDroppedURL(_ url: URL) {
        if let target = commandTarget {
            target.handleDroppedURL(url)
        } else {
            openURLInNewWindow(url)
        }
    }

    public func openURLFromClipboard() {
        if let target = commandTarget {
            target.openURLFromClipboard()
            return
        }
        guard let clip = NSPasteboard.general.string(forType: .string),
              let url = YouTubeURLRouter.extractYouTubeURLFromString(clip) else {
            return
        }
        let targetURL = settings.redirectShortsToWatch
            ? (YouTubeURLRouter.rewriteShortsURL(url) ?? url)
            : url
        openURLInNewWindow(targetURL)
    }

    func pauseAllWindows(reason: SystemAutoPauseReason? = nil) {
        for controller in openWindows {
            controller.pauseAllPlayingTabs(reason: reason)
        }
    }

    // MARK: - Shared Storage / Website Data Actions (Settings)

    public func clearLocalHistory() {
        settings.clearLocalHistory()
        commandTarget?.showHUD(icon: "trash", message: "Local History Cleared")
    }

    public func clearWebCache() async {
        let cacheTypes: Set<String> = [
            WKWebsiteDataTypeDiskCache,
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeFetchCache,
            WKWebsiteDataTypeOfflineWebApplicationCache
        ]
        for store in allManagedDataStores() {
            let records = await store.dataRecords(ofTypes: cacheTypes)
            await store.removeData(ofTypes: cacheTypes, for: records)
        }
    }

    public var isSigningOutData: Bool = false

    public func clearAllWebsiteData() async {
        guard !isSigningOutData else { return }
        isSigningOutData = true
        defer { isSigningOutData = false }

        let allTypes = WKWebsiteDataStore.allWebsiteDataTypes()
        for store in allManagedDataStores() {
            let records = await store.dataRecords(ofTypes: allTypes)
            await store.removeData(ofTypes: allTypes, for: records)
        }
        await syncThemeCookieToWebKitStore()
        settings.clearAllCapturedSubscriptionItems()

        for controller in openWindows {
            controller.reloadAllTabsToStartupDestination()
        }
    }

    public func openSignIn() {
        if let target = commandTarget {
            target.openSignIn()
        } else if let url = URL(string: "https://accounts.google.com/ServiceLogin?service=youtube") {
            openURLInNewWindow(url, routingMode: .youtube)
        }
    }

    public func openGoogleAccount() {
        if let target = commandTarget {
            target.openGoogleAccount()
        } else if let url = URL(string: "https://myaccount.google.com/") {
            openURLInNewWindow(url, routingMode: .youtube)
        }
    }

    /// Clears WebKit site data and in-memory HTTP cookies strictly matching `service.dataDomains`
    /// without touching unrelated streaming services, then safely refreshes eligible matching open tabs across all windows.
    public func resetServiceData(for service: StreamingService) async {
        serviceResetGeneration[service.id, default: 0] += 1
        for controller in openWindows {
            controller.cancelSignInCheckTasks(forServiceID: service.id)
        }

        let allTypes = WKWebsiteDataStore.allWebsiteDataTypes()
        for store in allManagedDataStores() {
            let records = await store.dataRecords(ofTypes: allTypes)
            let matchingRecords = records.filter { record in
                StreamingServiceCatalog.matchesDataRecord(displayName: record.displayName, for: service)
            }
            if !matchingRecords.isEmpty {
                await store.removeData(ofTypes: allTypes, for: matchingRecords)
            }

            // Also purge in-memory session cookies that can survive record removal until relaunch.
            let cookieStore = store.httpCookieStore
            let cookies = await cookieStore.allCookies()
            for cookie in cookies where StreamingServiceCatalog.matchesCookieDomain(cookie.domain, for: service) {
                await cookieStore.deleteCookie(cookie)
            }
        }

        settings.setServiceSignedIn(service.id, signedIn: false)
        if service.id == "youtube" {
            settings.clearAllCapturedSubscriptionItems()
        }

        // Safely reload eligible open tabs belonging to the reset service (never mutate fullscreen or sleeping/lazy tabs).
        for controller in openWindows where !controller.hasLiveFullscreenTab {
            for tab in controller.tabs {
                guard !tab.isInFullscreen,
                      tab.webView.fullscreenState == .notInFullscreen,
                      !tab.isSleeping,
                      tab.pendingLazyURL == nil,
                      StreamingServiceCatalog.service(matchingURL: tab.url)?.id == service.id else {
                    continue
                }
                tab.authFlowServiceID = nil
                if StreamingServiceCatalog.isTransientAuthURL(tab.url) {
                    tab.load(service.homeURL)
                } else {
                    tab.loadError = nil
                    tab.webView.reload()
                }
            }
        }
        commandTarget?.showHUD(icon: "arrow.counterclockwise", message: "Reset \(service.name) Login & Data")
    }

    /// Reloads non-playing, non-fullscreen, non-sleeping tabs for `service` after a new sign-in completes elsewhere.
    public func refreshIdleTabs(for service: StreamingService, excludingTabID: UUID? = nil) {
        for controller in openWindows where !controller.hasLiveFullscreenTab {
            for tab in controller.tabs {
                guard tab.id != excludingTabID,
                      !controller.isTabPoppedOut(tab.id),
                      !tab.isInFullscreen,
                      tab.webView.fullscreenState == .notInFullscreen,
                      !tab.mediaStatus.isPlaying,
                      !tab.isSleeping,
                      tab.pendingLazyURL == nil,
                      !tab.isLoading,
                      StreamingServiceCatalog.service(matchingURL: tab.url)?.id == service.id else {
                    continue
                }
                if StreamingServiceCatalog.isTransientAuthURL(tab.url) {
                    tab.load(service.homeURL)
                } else {
                    tab.loadError = nil
                    tab.webView.reload()
                }
            }
        }
    }

    // MARK: - AirPlay Audio Output & Connected Displays

    public func refreshAudioOutputStatus() {
        let status = SystemPlaybackGuard.readCurrentAudioOutputStatus()
        currentAudioOutputName = status.name
        isAirPlayAudioActive = status.isAirPlay
    }

    public func refreshConnectedDisplays() {
        let screens = NSScreen.screens
        let primaryID = screens.first.flatMap(Self.displayID(for:))
        connectedDisplays = screens.compactMap { screen in
            guard let id = Self.displayID(for: screen) else { return nil }
            let scale = screen.backingScaleFactor
            let pixelW = Int((screen.frame.width * scale).rounded())
            let pixelH = Int((screen.frame.height * scale).rounded())
            return ConnectedDisplayDescriptor(
                id: id,
                name: screen.localizedName,
                visibleFrame: screen.visibleFrame,
                pixelWidth: pixelW,
                pixelHeight: pixelH,
                isPrimary: id == primaryID
            )
        }
    }

    public static func displayID(for screen: NSScreen) -> UInt32? {
        guard let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return nil
        }
        return num.uint32Value
    }

    public func openSoundOutputSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Sound-Settings.extension"),
           NSWorkspace.shared.open(url) {
            return
        }
        if let fallback = URL(string: "x-apple.systempreferences:com.apple.preference.sound") {
            NSWorkspace.shared.open(fallback)
        }
    }

    public func openDisplaysSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Displays-Settings.extension"),
           NSWorkspace.shared.open(url) {
            return
        }
        if let fallback = URL(string: "x-apple.systempreferences:com.apple.preference.displays") {
            NSWorkspace.shared.open(fallback)
        }
    }

    // MARK: - Multi-Display Sports Wall Workspaces & Smart Audio Focus

    @discardableResult
    public func saveCurrentWorkspace(named rawName: String, overwrite: Bool = true) -> WindowWorkspace? {
        let sanitizedName = WindowWorkspaceCodec.sanitizeName(rawName)
        guard !sanitizedName.isEmpty else { return nil }

        refreshConnectedDisplays()
        var snapshots: [WorkspaceWindowSnapshot] = []
        snapshots.reserveCapacity(min(openWindows.count, WindowWorkspaceCodec.maxWindowsPerWorkspace))

        for controller in openWindows.prefix(WindowWorkspaceCodec.maxWindowsPerWorkspace) {
            let rawURLs: [String]
            if controller.isMultiviewActive {
                rawURLs = controller.multiviewTabs.map { ($0.pendingLazyURL ?? $0.url).absoluteString }
            } else if controller.tabs.count <= WindowWorkspaceCodec.maxURLsPerWindow {
                rawURLs = controller.tabs.map { ($0.pendingLazyURL ?? $0.url).absoluteString }
            } else {
                var ordered: [BrowserTab] = []
                if let selected = controller.selectedTab {
                    ordered.append(selected)
                }
                for tab in controller.tabs where !ordered.contains(where: { $0.id == tab.id }) {
                    ordered.append(tab)
                    if ordered.count >= WindowWorkspaceCodec.maxURLsPerWindow {
                        break
                    }
                }
                rawURLs = ordered.map { ($0.pendingLazyURL ?? $0.url).absoluteString }
            }

            let validURLs = WindowWorkspaceCodec.validatedURLStrings(rawURLs, tier: .fullControl)
            guard !validURLs.isEmpty else { continue }

            let window = controller.mainWindow
            let screen = window?.screen ?? NSScreen.main ?? NSScreen.screens.first
            let resolvedDisplayID = screen.flatMap(Self.displayID(for:))
            let matchedDisplay = resolvedDisplayID.flatMap { id in
                connectedDisplays.first(where: { $0.id == id })
            } ?? connectedDisplays.first(where: \.isPrimary) ?? connectedDisplays.first
            let displayID = resolvedDisplayID ?? matchedDisplay?.id ?? 0
            let displayName = matchedDisplay?.name ?? screen?.localizedName ?? "Display"
            let displayIndex = matchedDisplay.flatMap { desc in
                connectedDisplays.firstIndex(where: { $0.id == desc.id })
            } ?? 0
            let isPrimary = matchedDisplay?.isPrimary ?? (displayIndex == 0)
            let visibleFrame = matchedDisplay?.visibleFrame
                ?? screen?.visibleFrame
                ?? window?.frame
                ?? CGRect(x: 0, y: 0, width: 1280, height: 800)
            let windowFrame = window?.frame ?? visibleFrame
            let normalizedFrame = WorkspaceNormalizedRect.from(windowFrame: windowFrame, in: visibleFrame)
            let isMaximized = abs(windowFrame.minX - visibleFrame.minX) <= 4
                && abs(windowFrame.minY - visibleFrame.minY) <= 4
                && abs(windowFrame.width - visibleFrame.width) <= 4
                && abs(windowFrame.height - visibleFrame.height) <= 4

            let isMultiview = controller.isMultiviewActive && validURLs.count >= 2
            let activeAudioSlot: Int? = isMultiview
                ? controller.multiviewAudioTabID.flatMap { id in controller.multiviewTabIDs.firstIndex(of: id) }
                : nil

            snapshots.append(
                WorkspaceWindowSnapshot(
                    displayID: displayID,
                    displayName: displayName,
                    displayIndex: displayIndex,
                    isPrimaryDisplay: isPrimary,
                    normalizedFrame: normalizedFrame,
                    maximizeOnDisplay: isMaximized,
                    urlStrings: validURLs,
                    isMultiview: isMultiview,
                    layoutMode: isMultiview ? controller.multiviewLayoutMode : .auto,
                    splitRatios: isMultiview ? controller.multiviewSplitRatios : nil,
                    activeAudioSlot: activeAudioSlot,
                    profileID: controller.activeProfile.isDefault ? nil : controller.activeProfileID
                )
            )
        }

        guard !snapshots.isEmpty else { return nil }

        let now = Date()
        var workspaces = settings.savedWorkspaces
        let saved: WindowWorkspace

        if let existingIdx = workspaces.firstIndex(where: { $0.name.caseInsensitiveCompare(sanitizedName) == .orderedSame }) {
            guard overwrite else { return nil }
            let existing = workspaces[existingIdx]
            saved = WindowWorkspace(
                id: existing.id,
                name: sanitizedName,
                createdAt: existing.createdAt,
                updatedAt: now,
                windows: snapshots
            )
            workspaces[existingIdx] = saved
        } else {
            saved = WindowWorkspace(
                name: sanitizedName,
                createdAt: now,
                updatedAt: now,
                windows: snapshots
            )
            workspaces.append(saved)
            if workspaces.count > WindowWorkspaceCodec.maxWorkspaces {
                workspaces.removeFirst(workspaces.count - WindowWorkspaceCodec.maxWorkspaces)
            }
        }

        settings.savedWorkspaces = workspaces
        commandTarget?.showHUD(icon: "rectangle.3.group.fill", message: "Saved \"\(saved.name)\"")
        return saved
    }

    public func promptSaveCurrentWorkspace() {
        let alert = NSAlert()
        alert.messageText = "Save Sports Wall Workspace"
        alert.informativeText = "Save all open windows, monitor placements, and Multiview grids as a reusable workspace."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")

        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        input.placeholderString = "e.g. Sunday RedZone Wall"
        let winCount = openWindows.count
        input.stringValue = winCount > 1 ? "Sports Wall (\(winCount) Windows)" : "Sports Wall"
        alert.accessoryView = input
        alert.window.initialFirstResponder = input

        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let name = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Workspace Name Cannot Be Empty")
            return
        }
        if saveCurrentWorkspace(named: name, overwrite: true) == nil {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Unable to Save Workspace")
        }
    }

    @discardableResult
    public func launchWorkspace(id: UUID) -> Bool {
        guard let workspace = settings.savedWorkspaces.first(where: { $0.id == id }) else {
            return false
        }
        return applyWorkspace(workspace)
    }

    @discardableResult
    public func launchWorkspace(named rawName: String) -> Bool {
        let sanitized = WindowWorkspaceCodec.sanitizeName(rawName)
        guard !sanitized.isEmpty else { return false }
        guard let workspace = settings.savedWorkspaces.first(where: {
            $0.name.caseInsensitiveCompare(sanitized) == .orderedSame
        }) else {
            return false
        }
        return applyWorkspace(workspace)
    }

    private func applyWorkspace(_ workspace: WindowWorkspace) -> Bool {
        guard !hasAnyWindowInLiveFullscreen,
              !floatingMiniPlayer.hasLiveFullscreenTab,
              !openWindows.contains(where: {
                  $0.mainWindow?.styleMask.contains(.fullScreen) == true || $0.isWindowInNativeFullScreen
              }) else {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Exit fullscreen before switching workspaces")
            return false
        }

        for controller in openWindows where controller.isMiniPlayer {
            controller.dockMiniPlayer(selectTab: false, focusMain: false)
        }
        guard !openWindows.contains(where: \.isMiniPlayer) else {
            return false
        }

        refreshConnectedDisplays()
        let placements = WorkspaceDisplayMatcher.resolvePlacements(for: workspace, displays: connectedDisplays)
        guard !placements.isEmpty else { return false }

        let existingControllers = openWindows
        for (index, placement) in placements.enumerated() {
            let resolvedProfile = StreamingProfileCatalog.resolve(
                id: placement.snapshot.profileID,
                in: settings.streamingProfiles
            )
            if index < existingControllers.count {
                let controller = existingControllers[index]
                if let window = controller.mainWindow, !window.styleMask.contains(.fullScreen) {
                    window.setFrame(placement.targetFrame, display: true, animate: true)
                    window.orderFront(nil)
                }
                if controller.activeProfileID != resolvedProfile.id {
                    _ = controller.switchProfile(to: resolvedProfile.id)
                }
                controller.applyWorkspaceSnapshot(placement.snapshot)
            } else {
                openNewWindow(
                    request: .workspaceWindow(placement.snapshot, targetFrame: placement.targetFrame),
                    profileID: resolvedProfile.id
                )
            }
        }

        if let first = existingControllers.first {
            first.focusMainWindow()
        }
        commandTarget?.showHUD(icon: "rectangle.3.group.fill", message: "Launched \"\(workspace.name)\"")
        return true
    }

    public func deleteWorkspace(id: UUID) {
        let previousCount = settings.savedWorkspaces.count
        settings.savedWorkspaces.removeAll { $0.id == id }
        if settings.savedWorkspaces.count < previousCount {
            commandTarget?.showHUD(icon: "trash", message: "Deleted Workspace")
        }
    }

    public func renameWorkspace(id: UUID, to newName: String) {
        let sanitized = WindowWorkspaceCodec.sanitizeName(newName)
        guard !sanitized.isEmpty,
              let idx = settings.savedWorkspaces.firstIndex(where: { $0.id == id }) else {
            return
        }
        settings.savedWorkspaces[idx] = settings.savedWorkspaces[idx].renamed(to: sanitized)
        commandTarget?.showHUD(icon: "pencil", message: "Renamed Workspace")
    }

    @discardableResult
    public func toggleSmartAudioFocus() -> Bool {
        setSmartAudioFocusEnabled(!settings.smartAudioFocusEnabled)
    }

    @discardableResult
    public func setSmartAudioFocusEnabled(_ enabled: Bool) -> Bool {
        if enabled && !settings.livePulseEnabled {
            settings.smartAudioFocusEnabled = false
            commandTarget?.showHUD(icon: "waveform.badge.magnifyingglass", message: "Enable Live Pulse in Settings first")
            return false
        }
        settings.smartAudioFocusEnabled = enabled
        livePulseStore.reconcileLifecycle()
        if enabled {
            evaluateSmartAudioFocus(snapshot: livePulseStore.snapshot)
        }
        commandTarget?.showHUD(
            icon: enabled ? "waveform.badge.magnifyingglass" : "waveform",
            message: enabled ? "Smart Audio Auto-Focus On" : "Smart Audio Auto-Focus Off"
        )
        return settings.smartAudioFocusEnabled
    }

    public func evaluateSmartAudioFocus(snapshot: LivePulseSnapshot) {
        guard settings.livePulseEnabled, settings.smartAudioFocusEnabled else { return }
        for controller in openWindows where controller.isMultiviewActive {
            controller.evaluateSmartAudioFocus(snapshot: snapshot)
        }
    }

    // MARK: - Backup & Multi-Mac Sync Bundle (.glassgrid)

    public func buildSyncBundle() -> GlassGridSyncBundle {
        let syncSettings = GlassGridSyncSettings(
            appearance: settings.appearance,
            holidayThemeSelection: settings.holidayThemeSelection,
            holidayEffectsIntensity: settings.holidayEffectsIntensity,
            alwaysShowTabBar: settings.alwaysShowTabBar,
            isSidebarVisible: settings.isSidebarVisible,
            compactHeaderMode: settings.compactHeaderMode,
            showHomeShelf: settings.showHomeShelf,
            useNativeHomeScreen: settings.useNativeHomeScreen,
            showMenuBarControls: settings.showMenuBarControls,
            notchMediaHUDEnabled: settings.notchMediaHUDEnabled,
            startupDestination: settings.startupDestination,
            restoreTabsOnLaunch: settings.restoreTabsOnLaunch,
            openExternalLinksInBrowser: settings.openExternalLinksInBrowser,
            searchAutocompleteEnabled: settings.searchAutocompleteEnabled,
            singleViewAutoPauseEnabled: settings.singleViewAutoPauseEnabled,
            autoPauseOnSystemEvents: settings.autoPauseOnSystemEvents,
            miniPlayerAllSpaces: settings.miniPlayerAllSpaces,
            autoMiniPlayerOnLeave: settings.autoMiniPlayerOnLeave,
            miniPlayerOpacity: settings.miniPlayerOpacity,
            miniPlayerPeekAwayEnabled: settings.miniPlayerPeekAwayEnabled,
            miniPlayerNightDimmerLevel: settings.miniPlayerNightDimmerLevel,
            preferredQuality: settings.preferredQuality,
            defaultPlaybackRate: settings.defaultPlaybackRate,
            videoAspectFillEnabled: settings.videoAspectFillEnabled,
            preferOriginalAudio: settings.preferOriginalAudio,
            multiviewQualityCeiling: settings.multiviewQualityCeiling,
            multiviewAudioDuckingEnabled: settings.multiviewAudioDuckingEnabled,
            multiviewDuckVolumePercent: settings.multiviewDuckVolumePercent,
            hideShorts: settings.hideShorts,
            redirectShortsToWatch: settings.redirectShortsToWatch,
            cleanWebChrome: settings.cleanWebChrome,
            cleanBoxStreamingPlayers: settings.cleanBoxStreamingPlayers,
            hideWebHeader: settings.hideWebHeader,
            autoTheaterMode: settings.autoTheaterMode,
            hideEndScreens: settings.hideEndScreens,
            hideWatchRecommendations: settings.hideWatchRecommendations,
            hideComments: settings.hideComments,
            hideHomeFeed: settings.hideHomeFeed,
            disableAmbientMode: settings.disableAmbientMode,
            autoDismissContinueWatching: settings.autoDismissContinueWatching,
            sponsorBlockEnabled: settings.sponsorBlockEnabled,
            sponsorBlockCategories: settings.sponsorBlockCategories.sorted(),
            deArrowEnabled: settings.deArrowEnabled,
            deArrowThumbnailsEnabled: settings.deArrowThumbnailsEnabled,
            rydEnabled: settings.rydEnabled,
            contentFilterConfig: settings.contentFilterConfig,
            livePulseEnabled: settings.livePulseEnabled,
            livePulseShowTicker: settings.livePulseShowTicker,
            livePulseShowDrawer: settings.livePulseShowDrawer,
            livePulseDrawerWidth: settings.livePulseDrawerWidth,
            livePulseSpoilerDelay: settings.livePulseSpoilerDelay,
            livePulseEnabledLeagues: settings.livePulseEnabledLeagues,
            livePulseLeaguePriority: settings.livePulseLeaguePriority,
            livePulseStreamFocusOnly: settings.livePulseStreamFocusOnly,
            livePulseShowMarkets: settings.livePulseShowMarkets,
            livePulseMenuBarPin: settings.livePulseMenuBarPin,
            livePulseScoringFlashes: settings.livePulseScoringFlashes,
            livePulseMaskScores: settings.livePulseMaskScores,
            smartAudioFocusEnabled: settings.livePulseEnabled ? settings.smartAudioFocusEnabled : false
        )

        return GlassGridSyncBundleCodec.sanitize(
            GlassGridSyncBundle(
                schemaVersion: GlassGridSyncBundleCodec.currentSchemaVersion,
                appVersion: GlassGridSyncBundleCodec.currentAppVersion,
                exportedAt: Date(),
                savedWorkspaces: settings.savedWorkspaces,
                multiviewPresets: settings.savedMultiviewPresets,
                bookmarks: settings.videoBookmarks,
                pinnedFolders: settings.pinnedFolders,
                pinnedChannels: settings.pinnedItems,
                enabledServices: settings.enabledStreamingServiceIDs,
                settings: syncSettings,
                profiles: settings.streamingProfiles
            ),
            tier: .fullControl
        )
    }

    public func exportSyncBundleData() throws -> Data {
        try GlassGridSyncBundleCodec.encode(buildSyncBundle())
    }

    @discardableResult
    public func applySyncBundle(
        _ bundle: GlassGridSyncBundle,
        mode: GlassGridSyncImportMode
    ) -> GlassGridSyncImportSummary {
        let (resolved, summary) = GlassGridSyncBundleCodec.merge(
            existing: buildSyncBundle(),
            incoming: bundle,
            mode: mode
        )

        settings.savedWorkspaces = resolved.savedWorkspaces
        settings.savedMultiviewPresets = resolved.multiviewPresets
        settings.videoBookmarks = resolved.bookmarks
        settings.pinnedFolders = resolved.pinnedFolders
        settings.pinnedItems = resolved.pinnedChannels
        settings.enabledStreamingServiceIDs = resolved.enabledServices
        if mode == .replace || !resolved.profiles.isEmpty {
            settings.streamingProfiles = StreamingProfileCatalog.normalize(resolved.profiles)
        }

        let s = resolved.settings.sanitized()
        settings.appearance = s.appearance
        settings.holidayThemeSelection = s.holidayThemeSelection
        settings.holidayEffectsIntensity = s.holidayEffectsIntensity
        settings.alwaysShowTabBar = s.alwaysShowTabBar
        settings.isSidebarVisible = s.isSidebarVisible
        settings.compactHeaderMode = s.compactHeaderMode
        settings.showHomeShelf = s.showHomeShelf
        settings.useNativeHomeScreen = s.useNativeHomeScreen
        settings.showMenuBarControls = s.showMenuBarControls
        settings.notchMediaHUDEnabled = s.notchMediaHUDEnabled
        settings.startupDestination = s.startupDestination
        settings.restoreTabsOnLaunch = s.restoreTabsOnLaunch
        settings.openExternalLinksInBrowser = s.openExternalLinksInBrowser
        settings.searchAutocompleteEnabled = s.searchAutocompleteEnabled
        settings.singleViewAutoPauseEnabled = s.singleViewAutoPauseEnabled
        settings.autoPauseOnSystemEvents = s.autoPauseOnSystemEvents
        settings.miniPlayerAllSpaces = s.miniPlayerAllSpaces
        settings.autoMiniPlayerOnLeave = s.autoMiniPlayerOnLeave
        settings.miniPlayerOpacity = s.miniPlayerOpacity
        settings.miniPlayerPeekAwayEnabled = s.miniPlayerPeekAwayEnabled
        settings.miniPlayerNightDimmerLevel = s.miniPlayerNightDimmerLevel
        settings.preferredQuality = s.preferredQuality
        settings.defaultPlaybackRate = s.defaultPlaybackRate
        settings.videoAspectFillEnabled = s.videoAspectFillEnabled
        settings.preferOriginalAudio = s.preferOriginalAudio
        settings.multiviewQualityCeiling = s.multiviewQualityCeiling
        settings.multiviewAudioDuckingEnabled = s.multiviewAudioDuckingEnabled
        settings.multiviewDuckVolumePercent = s.multiviewDuckVolumePercent
        settings.hideShorts = s.hideShorts
        settings.redirectShortsToWatch = s.redirectShortsToWatch
        settings.cleanWebChrome = s.cleanWebChrome
        settings.cleanBoxStreamingPlayers = s.cleanBoxStreamingPlayers
        settings.hideWebHeader = s.hideWebHeader
        settings.autoTheaterMode = s.autoTheaterMode
        settings.hideEndScreens = s.hideEndScreens
        settings.hideWatchRecommendations = s.hideWatchRecommendations
        settings.hideComments = s.hideComments
        settings.hideHomeFeed = s.hideHomeFeed
        settings.disableAmbientMode = s.disableAmbientMode
        settings.autoDismissContinueWatching = s.autoDismissContinueWatching
        settings.sponsorBlockEnabled = s.sponsorBlockEnabled
        settings.sponsorBlockCategories = Set(s.sponsorBlockCategories)
        settings.deArrowEnabled = s.deArrowEnabled
        settings.deArrowThumbnailsEnabled = s.deArrowThumbnailsEnabled
        settings.rydEnabled = s.rydEnabled
        settings.contentFilterConfig = s.contentFilterConfig
        settings.livePulseEnabled = s.livePulseEnabled
        settings.livePulseShowTicker = s.livePulseShowTicker
        settings.livePulseShowDrawer = s.livePulseShowDrawer
        settings.livePulseDrawerWidth = s.livePulseDrawerWidth
        settings.livePulseSpoilerDelay = s.livePulseSpoilerDelay
        settings.livePulseEnabledLeagues = s.livePulseEnabledLeagues
        settings.livePulseLeaguePriority = s.livePulseLeaguePriority
        settings.livePulseStreamFocusOnly = s.livePulseStreamFocusOnly
        settings.livePulseShowMarkets = s.livePulseShowMarkets
        settings.livePulseMenuBarPin = s.livePulseMenuBarPin
        settings.livePulseScoringFlashes = s.livePulseScoringFlashes
        settings.livePulseMaskScores = s.livePulseMaskScores
        settings.smartAudioFocusEnabled = s.livePulseEnabled ? s.smartAudioFocusEnabled : false

        return summary
    }

    @MainActor
    public func presentExportSyncBundlePanel() {
        guard !hasAnyWindowInLiveFullscreen,
              !floatingMiniPlayer.hasLiveFullscreenTab else {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Exit fullscreen before exporting sync bundle")
            return
        }

        let syncType = UTType(filenameExtension: "glassgrid", conformingTo: .json) ?? .json
        let panel = NSSavePanel()
        panel.allowedContentTypes = [syncType]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "GlassGrid-You-Backup.glassgrid"
        panel.title = "Export Sync Bundle"
        panel.message = "Save a zero-secret .glassgrid backup of your workspaces, Multiview presets, bookmarks, pins, and preferences."

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let destinationURL = panel.url else { return }

        do {
            let data = try exportSyncBundleData()
            try data.write(to: destinationURL, options: .atomic)
            commandTarget?.showHUD(icon: "square.and.arrow.up", message: "Exported Sync Bundle")
        } catch {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: error.localizedDescription)
        }
    }

    @MainActor
    public func presentImportSyncBundlePanel(preselectedURL: URL? = nil) {
        guard !hasAnyWindowInLiveFullscreen,
              !floatingMiniPlayer.hasLiveFullscreenTab,
              !openWindows.contains(where: {
                  $0.mainWindow?.styleMask.contains(.fullScreen) == true || $0.isWindowInNativeFullScreen
              }) else {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Exit fullscreen before importing sync bundle")
            return
        }

        let targetURL: URL
        if let preselectedURL {
            targetURL = preselectedURL
        } else {
            let syncType = UTType(filenameExtension: "glassgrid", conformingTo: .json) ?? .json
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [syncType, .json]
            panel.allowsMultipleSelection = false
            panel.canChooseDirectories = false
            panel.canChooseFiles = true
            panel.title = "Import Sync Bundle"
            panel.message = "Select a .glassgrid backup bundle to merge or restore."

            NSApp.activate(ignoringOtherApps: true)
            guard panel.runModal() == .OK, let selectedURL = panel.url else { return }
            targetURL = selectedURL
        }

        do {
            let data = try Self.readBoundedSyncBundleData(from: targetURL)
            let incoming = try GlassGridSyncBundleCodec.decode(from: data, tier: .fullControl)
            let counts = incoming.counts

            let alert = NSAlert()
            alert.messageText = "Import GlassGrid Sync Bundle?"
            alert.informativeText = """
            Bundle contains \(counts.savedWorkspaces) workspaces, \(counts.multiviewPresets) Multiview presets, \(counts.bookmarks) bookmarks, \(counts.pinnedFolders) folders, \(counts.pinnedChannels) pinned items, and \(counts.enabledServices) enabled services.

            Tokens, WebKit cookies, signed-in accounts, and automation/server flags are never imported.
            """
            alert.alertStyle = .informational
            alert.addButton(withTitle: "Merge with Existing")
            alert.addButton(withTitle: "Replace All")
            alert.addButton(withTitle: "Cancel")

            NSApp.activate(ignoringOtherApps: true)
            let response = alert.runModal()
            let mode: GlassGridSyncImportMode
            switch response {
            case .alertFirstButtonReturn:
                mode = .merge
            case .alertSecondButtonReturn:
                mode = .replace
            default:
                return
            }

            let summary = applySyncBundle(incoming, mode: mode)
            commandTarget?.showHUD(icon: "square.and.arrow.down", message: summary.humanSummary)
        } catch {
            let errorAlert = NSAlert()
            errorAlert.messageText = "Unable to Import Sync Bundle"
            errorAlert.informativeText = error.localizedDescription
            errorAlert.alertStyle = .warning
            errorAlert.addButton(withTitle: "OK")
            NSApp.activate(ignoringOtherApps: true)
            _ = errorAlert.runModal()
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: error.localizedDescription)
        }
    }

    private static func readBoundedSyncBundleData(from url: URL) throws -> Data {
        var st = stat()
        guard stat(url.path, &st) == 0 else {
            throw CocoaError(.fileReadNoSuchFile)
        }
        guard (st.st_mode & S_IFMT) == S_IFREG else {
            throw GlassGridSyncBundleError.invalidJSON
        }
        guard st.st_size > 0 else {
            throw GlassGridSyncBundleError.emptyPayload
        }
        let maxBytes = GlassGridSyncBundleCodec.maxPayloadBytes
        guard st.st_size <= Int64(maxBytes) else {
            throw GlassGridSyncBundleError.payloadTooLarge(
                bytes: Int(min(st.st_size, Int64(Int.max))),
                limit: maxBytes
            )
        }

        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: maxBytes + 1) ?? Data()
        guard !data.isEmpty else {
            throw GlassGridSyncBundleError.emptyPayload
        }
        guard data.count <= maxBytes else {
            throw GlassGridSyncBundleError.payloadTooLarge(bytes: data.count, limit: maxBytes)
        }
        return data
    }

    // MARK: - Shared Observers & Theme Cookie Sync

    private func bindSharedSettingsObservers() {
        settings.onWebConfigDidChange = { [weak self] in
            guard let self else { return }
            for controller in self.openWindows {
                controller.applyConfigToAllTabs()
            }
        }
        settings.onNativeHomeScreenSettingDidChange = { [weak self] enabled in
            guard let self else { return }
            for controller in self.openWindows {
                controller.handleNativeHomeScreenSettingChanged(enabled: enabled)
            }
        }
        settings.onWindowPreferencesDidChange = { [weak self] in
            guard let self else { return }
            self.floatingMiniPlayer.updateCollectionBehavior(allSpaces: self.settings.miniPlayerAllSpaces)
            for controller in self.openWindows {
                controller.applyWindowLevelAndCollectionBehavior()
            }
        }
        settings.onAppearanceDidChange = { [weak self] in
            self?.handleAppearanceDidChange()
        }
        settings.onHolidayThemeDidChange = { [weak self] in
            guard let self else { return }
            ThemeRuntime.shared.apply(palette: self.settings.activeHolidayPalette)
        }
        settings.onSponsorBlockSettingDidChange = { [weak self] enabled in
            guard let self else { return }
            for controller in self.openWindows {
                controller.handleSponsorBlockSettingChanged(enabled: enabled)
            }
        }
        settings.onSponsorBlockCategoriesDidChange = { [weak self] in
            guard let self, self.settings.sponsorBlockEnabled else { return }
            for controller in self.openWindows {
                controller.handleSponsorBlockSettingChanged(enabled: true)
            }
        }
        settings.onDeArrowSettingDidChange = { [weak self] enabled in
            guard let self else { return }
            for controller in self.openWindows {
                controller.handleDeArrowSettingChanged(enabled: enabled)
            }
        }
        settings.onDeArrowThumbnailsSettingDidChange = { [weak self] enabled in
            guard let self else { return }
            for controller in self.openWindows {
                controller.handleDeArrowThumbnailsSettingChanged(enabled: enabled)
            }
        }
        settings.onRYDSettingDidChange = { [weak self] enabled in
            guard let self else { return }
            for controller in self.openWindows {
                controller.handleRYDSettingChanged(enabled: enabled)
            }
        }
        settings.onVideoAspectFillSettingDidChange = { [weak self] enabled in
            guard let self else { return }
            for controller in self.openWindows {
                controller.handleVideoAspectFillSettingChanged(enabled: enabled)
            }
        }
        settings.onGlobalHotkeysSettingDidChange = { [weak self] enabled in
            self?.updateGlobalHotKeys(enabled: enabled)
        }
        settings.onNotchMediaHUDSettingDidChange = { [weak self] _ in
            self?.refreshNotchMediaHUD()
        }
        settings.onSystemPlaybackGuardSettingDidChange = { [weak self] enabled in
            self?.updateSystemPlaybackGuard(enabled: enabled)
        }
        settings.onMultiviewAudioDuckingDidChange = { [weak self] _ in
            guard let self else { return }
            for controller in self.openWindows {
                controller.refreshMultiviewAudioDuckingIfActive()
            }
        }
        settings.onMiniPlayerOpacityDidChange = { [weak self] opacity in
            self?.floatingMiniPlayer.updateOpacity(opacity)
        }
        settings.onMiniPlayerPeekAwaySettingDidChange = { [weak self] enabled in
            self?.floatingMiniPlayer.setPeekAwayEnabled(enabled)
        }
        settings.onMiniPlayerNightDimmerSettingDidChange = { [weak self] level in
            self?.floatingMiniPlayer.setNightDimmerLevel(level)
        }
        settings.onAgentSettingsDidChange = { [weak self] in
            self?.agentBridge.reconcileServerState()
        }
        settings.onShortcutsParametersDidChange = {
            GlassGridShortcutsProvider.updateAppShortcutParameters()
        }
        settings.onLivePulseSettingsDidChange = { [weak self] in
            guard let self else { return }
            for controller in self.openWindows {
                controller.syncLivePulseVisibilityFromSettings()
            }
            self.livePulseStore.reconcileLifecycle()
            self.refreshNotchMediaHUD()
        }
        settings.onCompactHeaderModeDidChange = { [weak self] _ in
            guard let self else { return }
            for controller in self.openWindows {
                controller.syncCompactHeaderModeFromSettings()
            }
        }
        settings.onGameRemindersDidChange = { [weak self] in
            self?.reconcileGameReminderTimer()
        }
        settings.onStreamingProfilesDidChange = { [weak self] in
            guard let self else { return }
            for controller in self.openWindows {
                controller.reconcileActiveProfileIfNeeded()
            }
        }
    }

    private func bindSharedFloatingMiniPlayerCallbacks() {
        floatingMiniPlayer.onFrameChanged = { [weak self] frame in
            self?.settings.savedMiniPlayerFrame = frame
        }
        floatingMiniPlayer.onGridFrameChanged = { [weak self] frame in
            self?.settings.savedMiniPlayerGridFrame = frame
        }
        floatingMiniPlayer.onOpacityChanged = { [weak self] opacity in
            self?.settings.miniPlayerOpacity = opacity
        }
        floatingMiniPlayer.onPeekAwayChanged = { [weak self] enabled in
            self?.settings.miniPlayerPeekAwayEnabled = enabled
        }
        floatingMiniPlayer.onNightDimmerLevelChanged = { [weak self] level in
            self?.settings.miniPlayerNightDimmerLevel = level
        }
        floatingMiniPlayer.onWindowClosedExternally = { [weak self] in
            guard let self,
                  let ownerID = self.floatingMiniPlayerOwnerWindowID,
                  let owner = self.controllersByID[ownerID] else {
                return
            }
            owner.closeMiniPlayerPopup()
        }
    }

    private func updateSystemPlaybackGuard(enabled: Bool) {
        if enabled {
            systemPlaybackGuard.start(
                onAutoPause: { [weak self] reason in
                    self?.pauseAllWindows(reason: reason)
                },
                onAudioRouteChanged: { [weak self] name, isAirPlay in
                    self?.currentAudioOutputName = name
                    self?.isAirPlayAudioActive = isAirPlay
                }
            )
        } else {
            systemPlaybackGuard.stop()
            refreshAudioOutputStatus()
        }
    }

    private func updateGlobalHotKeys(enabled: Bool) {
        let bindings = Dictionary(
            uniqueKeysWithValues: GlobalHotKeyAction.allCases.map {
                ($0, settings.effectiveGlobalHotKeyBinding(for: $0))
            }
        )
        globalHotKeyManager.configure(enabled: enabled, bindings: bindings) { [weak self] action in
            self?.handleGlobalHotKey(action)
        }
    }

    private func handleGlobalHotKey(_ action: GlobalHotKeyAction) {
        switch action {
        case .playPause:
            (nowPlayingController ?? commandTarget)?.togglePlayPause()
        case .toggleMiniPlayer:
            (nowPlayingController ?? commandTarget)?.toggleMiniPlayer()
        case .toggleGhostMode:
            let target = floatingMiniPlayerOwnerWindowID.flatMap { controllersByID[$0] }
                ?? nowPlayingController
                ?? commandTarget
            _ = target?.toggleMiniPlayerGhostMode()
        case .addBookmark:
            _ = (nowPlayingController ?? commandTarget)?.addCurrentTimestampBookmark()
        case .toggleMute:
            (nowPlayingController ?? commandTarget)?.toggleMute()
        case .multiviewAudio1:
            (nowPlayingController ?? commandTarget)?.focusMultiviewAudio(slot: 1)
        case .multiviewAudio2:
            (nowPlayingController ?? commandTarget)?.focusMultiviewAudio(slot: 2)
        case .multiviewAudio3:
            (nowPlayingController ?? commandTarget)?.focusMultiviewAudio(slot: 3)
        case .multiviewAudio4:
            (nowPlayingController ?? commandTarget)?.focusMultiviewAudio(slot: 4)
        }
    }

    public func refreshNotchMediaHUD() {
        let target = nowPlayingController
        let status = target?.nowPlayingStatus ?? .empty
        let timeline = target?.activeTimeline
        let isSuppressed = hasAnyWindowInLiveFullscreen || floatingMiniPlayer.isVisible || !status.hasVideo
        let scoreText = (settings.livePulseEnabled && settings.livePulseMenuBarPin)
            ? livePulse.menuBarPinnedScoreText
            : nil

        let activeTab = target?.activeMediaTab
        let rawTabURL = activeTab.map { $0.pendingLazyURL ?? $0.url }
        let videoID = rawTabURL.flatMap { YouTubeURLRouter.extractVideoID(from: $0) }
        let fallbackThumbURL: URL? = videoID.flatMap {
            URL(string: "https://i.ytimg.com/vi/\($0)/mqdefault.jpg")
        }
        let thumbnailURL = target?.effectiveThumbnailURL(forVideoID: videoID, fallback: fallbackThumbURL)
        let sponsorSegments = activeTab?.currentSponsorSegments ?? []
        let multiviewSlotCount = (target?.isMultiviewActive == true) ? (target?.multiviewTabIDs.count ?? 0) : 0
        let activeMultiviewSlot = (target?.isMultiviewActive == true)
            ? (target?.multiviewAudioTabID.flatMap { target?.multiviewSlotNumber(for: $0) } ?? 0)
            : 0

        notchHUD.update(
            status: status,
            timeline: timeline,
            isEnabled: settings.notchMediaHUDEnabled,
            isSuppressed: isSuppressed,
            scoreText: scoreText,
            thumbnailURL: thumbnailURL,
            sponsorSegments: sponsorSegments,
            multiviewSlotCount: multiviewSlotCount,
            activeMultiviewSlot: activeMultiviewSlot,
            onSelectMultiviewSlot: { [weak self] slot in
                (self?.nowPlayingController ?? self?.commandTarget)?.focusMultiviewAudio(slot: slot)
            },
            onSeekToTime: { [weak self] seconds in
                (self?.nowPlayingController ?? self?.commandTarget)?.seek(to: seconds)
            },
            isMaskScoresEnabled: settings.livePulseMaskScores,
            onTogglePlayPause: { [weak self] in
                (self?.nowPlayingController ?? self?.commandTarget)?.togglePlayPause()
            },
            onSeekBy: { [weak self] delta in
                (self?.nowPlayingController ?? self?.commandTarget)?.seek(by: delta)
            },
            onFocusWindow: { [weak self] in
                (self?.nowPlayingController ?? self?.commandTarget)?.focusMainWindow()
            }
        )
    }

    private func handleCalendarDayDidChange() {
        _ = settings.refreshCalendarHolidayIfNeeded()
        scheduleMidnightRolloverTask()
    }

    private func scheduleMidnightRolloverTask() {
        midnightRolloverTask?.cancel()
        midnightRolloverTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let now = Date()
                let rollover = HolidayCalendarEngine.nextMidnightRollover(after: now)
                let delaySeconds = max(1.0, rollover.timeIntervalSince(now))
                try? await Task.sleep(for: .seconds(delaySeconds))
                guard !Task.isCancelled, let self else { return }
                _ = self.settings.refreshCalendarHolidayIfNeeded()
            }
        }
    }

    private func handleAppearanceDidChange() {
        appearanceSyncTask?.cancel()
        appearanceSyncTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.syncThemeCookieToWebKitStore()
            guard !Task.isCancelled else { return }
            for controller in self.openWindows {
                controller.applyConfigToAllTabs()
            }
        }
    }

    public func syncThemeCookieToWebKitStore() async {
        let systemIsDark = (NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) ?? .darkAqua) == .darkAqua
        for store in activeThemeSyncDataStores() {
            await syncThemeCookie(to: store, systemIsDark: systemIsDark)
        }
    }

    private func activeThemeSyncDataStores() -> [WKWebsiteDataStore] {
        var stores: [WKWebsiteDataStore] = [.default()]
        var seenCustomIDs: Set<UUID> = []
        for controller in openWindows {
            let profile = controller.activeProfile
            if !profile.isDefault,
               !StreamingProfileCatalog.isAllZeroUUID(profile.id),
               seenCustomIDs.insert(profile.id).inserted {
                stores.append(WKWebsiteDataStore(forIdentifier: profile.id))
            }
        }
        for profile in settings.streamingProfiles where !profile.isDefault && !StreamingProfileCatalog.isAllZeroUUID(profile.id) {
            if seenCustomIDs.insert(profile.id).inserted {
                stores.append(WKWebsiteDataStore(forIdentifier: profile.id))
            }
        }
        return stores
    }

    private func allManagedDataStores() -> [WKWebsiteDataStore] {
        activeThemeSyncDataStores()
    }

    private func syncThemeCookie(to store: WKWebsiteDataStore, systemIsDark: Bool) async {
        let cookieStore = store.httpCookieStore
        let allCookies = await cookieStore.allCookies()
        let existingPREF = allCookies.first { cookie in
            cookie.name == "PREF"
                && YouTubeURLRouter.isYouTubeHost(cookie.domain.trimmingCharacters(in: CharacterSet(charactersIn: ".")))
        }
        let merged = YouTubeThemeCookie.mergedPREFValue(
            existingPREF?.value,
            appearance: settings.appearance,
            systemIsDark: systemIsDark
        )
        if existingPREF?.value == merged {
            return
        }

        var properties: [HTTPCookiePropertyKey: Any] = [
            .domain: ".youtube.com",
            .path: "/",
            .name: "PREF",
            .value: merged,
            .expires: Date().addingTimeInterval(365 * 24 * 60 * 60),
            .sameSitePolicy: HTTPCookieStringPolicy.sameSiteLax
        ]
        if existingPREF?.isSecure == true {
            properties[.secure] = "TRUE"
        }
        if let cookie = HTTPCookie(properties: properties) {
            await cookieStore.setCookie(cookie)
        }
    }

    // MARK: - Multi-Account Streaming Profiles & WebKit Store Isolation

    /// Maps Default, `nil`, or all-zero UUID strictly to `WKWebsiteDataStore.default()`,
    /// and custom non-zero profile IDs to `WKWebsiteDataStore(forIdentifier:)`.
    public func dataStore(for profileID: UUID?) -> WKWebsiteDataStore {
        let resolved = StreamingProfileCatalog.resolve(id: profileID, in: settings.streamingProfiles)
        guard !resolved.isDefault,
              !StreamingProfileCatalog.isAllZeroUUID(resolved.id),
              resolved.id != StreamingProfileCatalog.defaultProfileID else {
            return .default()
        }
        return WKWebsiteDataStore(forIdentifier: resolved.id)
    }

    @discardableResult
    public func createStreamingProfile(
        name: String,
        symbolName: String = "person.crop.circle.fill",
        accent: StreamingProfileAccent = .blue
    ) -> StreamingProfile? {
        let current = StreamingProfileCatalog.normalize(settings.streamingProfiles)
        guard current.count < StreamingProfileCatalog.maxProfiles else {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Maximum \(StreamingProfileCatalog.maxProfiles) Profiles Reached")
            return nil
        }

        let cleanName = StreamingProfileCatalog.sanitizeName(name)
        guard !cleanName.isEmpty else { return nil }
        guard !current.contains(where: { $0.name.caseInsensitiveCompare(cleanName) == .orderedSame }) else {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Profile \"\(cleanName)\" Already Exists")
            return nil
        }

        let created = StreamingProfile(
            name: cleanName,
            symbolName: symbolName,
            accent: accent,
            isDefault: false,
            createdAt: Date()
        )
        var next = current
        next.append(created)
        settings.streamingProfiles = next

        guard let persisted = settings.streamingProfiles.first(where: { $0.id == created.id }) else {
            return nil
        }

        Task { @MainActor [weak self] in
            guard let self else { return }
            let store = self.dataStore(for: persisted.id)
            let systemIsDark = (NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) ?? .darkAqua) == .darkAqua
            await self.syncThemeCookie(to: store, systemIsDark: systemIsDark)
        }
        commandTarget?.showHUD(icon: persisted.symbolName, message: "Created Profile \"\(persisted.name)\"")
        return persisted
    }

    public func updateStreamingProfile(
        id: UUID,
        name: String? = nil,
        symbolName: String? = nil,
        accent: StreamingProfileAccent? = nil
    ) {
        var current = StreamingProfileCatalog.normalize(settings.streamingProfiles)
        guard let idx = current.firstIndex(where: { $0.id == id }) else { return }
        let existing = current[idx]

        let nextName: String
        if let name {
            let cleaned = StreamingProfileCatalog.sanitizeName(name)
            if cleaned.isEmpty {
                nextName = existing.name
            } else if current.contains(where: { $0.id != id && $0.name.caseInsensitiveCompare(cleaned) == .orderedSame }) {
                return
            } else {
                nextName = cleaned
            }
        } else {
            nextName = existing.name
        }

        let nextSymbol = symbolName.map(StreamingProfileCatalog.sanitizeSymbolName) ?? existing.symbolName
        let nextAccent = accent ?? existing.accent

        current[idx] = StreamingProfile(
            id: existing.id,
            name: nextName,
            symbolName: nextSymbol,
            accent: nextAccent,
            isDefault: existing.isDefault,
            createdAt: existing.createdAt
        )
        settings.streamingProfiles = current
    }

    public func activeWindowCount(forProfileID id: UUID) -> Int {
        let resolvedID = StreamingProfileCatalog.resolve(id: id, in: settings.streamingProfiles).id
        return openWindows.filter { $0.activeProfileID == resolvedID }.count
    }

    public func isProfileDataStoreInUse(_ id: UUID) -> Bool {
        guard !StreamingProfileCatalog.isAllZeroUUID(id) else { return true }
        return openWindows.contains { controller in
            controller.activeProfileID == id
                || controller.tabs.contains(where: { $0.profileID == id })
                || (controller.isLiveChatDrawerVisible && controller.activeProfileID == id)
                || (controller.isLivePulseDrawerVisible && controller.activeProfileID == id)
                || (controller.isOnboardingPresented && controller.activeProfileID == id)
        }
    }

    public func clearStreamingProfileData(id: UUID) async -> Bool {
        guard !StreamingProfileCatalog.isAllZeroUUID(id),
              id != StreamingProfileCatalog.defaultProfileID,
              let profile = settings.streamingProfiles.first(where: { $0.id == id }),
              !profile.isDefault else {
            return false
        }

        guard !hasAnyWindowInLiveFullscreen,
              !floatingMiniPlayer.hasLiveFullscreenTab else {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Exit fullscreen before clearing profile data")
            return false
        }

        // Apple WebKit invariant: every WKWebView using the identifier store must be released before removal.
        guard !isProfileDataStoreInUse(profile.id) else {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Close windows using \"\(profile.name)\" before clearing data")
            return false
        }

        do {
            try await WKWebsiteDataStore.remove(forIdentifier: profile.id)
            settings.clearCapturedSubscriptionItems(for: profile.id)
            commandTarget?.showHUD(icon: "trash", message: "Cleared Data for \"\(profile.name)\"")
            return true
        } catch {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Failed to Clear Profile Data")
            return false
        }
    }

    public func deleteStreamingProfile(id: UUID, removeSiteData: Bool = true) async -> Bool {
        guard !StreamingProfileCatalog.isAllZeroUUID(id),
              id != StreamingProfileCatalog.defaultProfileID,
              let profile = settings.streamingProfiles.first(where: { $0.id == id }),
              !profile.isDefault else {
            return false
        }

        guard !hasAnyWindowInLiveFullscreen,
              !floatingMiniPlayer.hasLiveFullscreenTab else {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Exit fullscreen before deleting profile")
            return false
        }

        guard !isProfileDataStoreInUse(profile.id) else {
            commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Close windows using \"\(profile.name)\" before deleting")
            return false
        }

        if removeSiteData {
            do {
                try await WKWebsiteDataStore.remove(forIdentifier: profile.id)
            } catch {
                commandTarget?.showHUD(icon: "exclamationmark.triangle", message: "Failed to Remove Profile Store")
                return false
            }
        }

        settings.clearCapturedSubscriptionItems(for: profile.id)
        settings.streamingProfiles = settings.streamingProfiles.filter { $0.id != profile.id }
        commandTarget?.showHUD(icon: "trash", message: "Deleted Profile \"\(profile.name)\"")
        return true
    }

    // MARK: - Game-Start Auto-Tune & Local Reminders

    private var canUseUserNotifications: Bool {
        NSApp != nil
            && Bundle.main.bundleURL.pathExtension == "app"
            && Bundle.main.bundleIdentifier != nil
    }

    @discardableResult
    public func setGameReminder(
        game: LiveGame,
        action: GameReminderAction = .notifyOnly,
        serviceID: String? = nil,
        streamURL: URL? = nil,
        leadTimeSeconds: TimeInterval = 0
    ) -> GameReminder? {
        let startTime = game.startTime ?? Date().addingTimeInterval(60)
        let matchup = "\(game.away.abbreviation) @ \(game.home.abbreviation)"
        return setGameReminder(
            gameID: game.id,
            league: game.league,
            matchup: matchup,
            startTime: startTime,
            action: action,
            serviceID: serviceID,
            streamURL: streamURL,
            leadTimeSeconds: leadTimeSeconds,
            tier: .fullControl
        )
    }

    @discardableResult
    public func setGameReminder(
        gameID: String,
        league: SportsLeague,
        matchup: String,
        startTime: Date,
        action: GameReminderAction = .notifyOnly,
        serviceID: String? = nil,
        streamURL: URL? = nil,
        leadTimeSeconds: TimeInterval = 0,
        tier: AgentPermissionLevel = .fullControl
    ) -> GameReminder? {
        let cleanGameID = AgentSecurity.sanitizeWebText(gameID, maxLength: 80).text
        guard !cleanGameID.isEmpty else { return nil }

        if canUseUserNotifications && !hasRequestedNotificationPermission {
            hasRequestedNotificationPermission = true
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }

        let cleanStreamURLString = GameReminderStoreCodec.sanitizeStreamURLString(streamURL?.absoluteString, tier: tier)
        let reminder = GameReminder(
            gameID: cleanGameID,
            league: league,
            matchup: matchup,
            startTime: startTime,
            action: action,
            streamURLString: cleanStreamURLString,
            serviceID: serviceID,
            leadTimeSeconds: leadTimeSeconds,
            createdAt: Date(),
            firedAt: nil
        )
        let next = GameReminderStoreCodec.upsert(reminder, into: settings.gameReminders, tier: tier)
        settings.gameReminders = next
        reconcileGameReminderTimer()

        let stored = next.first(where: { $0.gameID == cleanGameID })
        if let stored {
            let hudMessage = stored.action == .autoTune
                ? "Auto-Tune Set: \(stored.matchup)"
                : "Reminder Set: \(stored.matchup)"
            commandTarget?.showHUD(icon: stored.action.symbolName, message: hudMessage)
        }
        return stored
    }

    public func reminder(forGameID gameID: String) -> GameReminder? {
        let clean = AgentSecurity.sanitizeWebText(gameID, maxLength: 80).text
        return settings.gameReminders.first(where: { $0.gameID == clean })
    }

    public func removeGameReminder(gameID: String) {
        let previousCount = settings.gameReminders.count
        let next = GameReminderStoreCodec.remove(gameID: gameID, from: settings.gameReminders)
        settings.gameReminders = next
        reconcileGameReminderTimer()
        if next.count < previousCount {
            commandTarget?.showHUD(icon: "bell.slash", message: "Removed Game Reminder")
        }
    }

    public func clearAllGameReminders() {
        let hadAny = !settings.gameReminders.isEmpty
        settings.gameReminders = []
        reconcileGameReminderTimer()
        if hadAny {
            commandTarget?.showHUD(icon: "bell.slash", message: "Cleared Game Reminders")
        }
    }

    public func evaluateGameReminders(liveGames: [LiveGame]? = nil, now: Date = Date()) {
        guard !settings.gameReminders.isEmpty else {
            reconcileGameReminderTimer()
            return
        }

        let games = liveGames ?? livePulseStore.snapshot.games
        let result = GameReminderEvaluator.evaluateDue(
            reminders: settings.gameReminders,
            now: now,
            liveGames: games
        )
        if result.didChange {
            settings.gameReminders = result.updatedReminders
        }
        reconcileGameReminderTimer()

        for due in result.dueReminders {
            deliverLocalNotification(for: due)
            if due.action == .autoTune {
                let isFullscreen = hasAnyWindowInLiveFullscreen
                    || floatingMiniPlayer.hasLiveFullscreenTab
                    || openWindows.contains(where: {
                        $0.mainWindow?.styleMask.contains(.fullScreen) == true || $0.isWindowInNativeFullScreen
                    })
                if isFullscreen {
                    commandTarget?.showHUD(icon: "play.tv.fill", message: "Game Starting: \(due.matchup)")
                    continue
                }
                if let target = GameReminderEvaluator.resolveAutoTuneTarget(
                    for: due,
                    enabledServiceIDs: settings.enabledStreamingServiceIDs,
                    tier: .fullControl
                ) {
                    if let controller = commandTarget {
                        if controller.isMultiviewActive && controller.canAddMultiviewTile {
                            controller.addTileToMultiview(url: target.url, routingMode: target.routingMode)
                        } else {
                            controller.createTab(url: target.url, select: true, routingMode: target.routingMode)
                        }
                        controller.focusMainWindow()
                        controller.showHUD(icon: "play.tv.fill", message: "Auto-Tuned: \(due.matchup)")
                    } else {
                        openURLInNewWindow(target.url, routingMode: target.routingMode)
                    }
                }
            } else {
                commandTarget?.showHUD(icon: "bell.fill", message: "Starting Soon: \(due.matchup)")
            }
        }
    }

    private func reconcileGameReminderTimer() {
        let hasPending = settings.gameReminders.contains(where: \.isPending)
        guard hasPending else {
            gameReminderTimerTask?.cancel()
            gameReminderTimerTask = nil
            return
        }
        guard gameReminderTimerTask == nil else { return }
        gameReminderTimerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                guard !Task.isCancelled, let self else { return }
                guard self.settings.gameReminders.contains(where: \.isPending) else {
                    self.gameReminderTimerTask = nil
                    return
                }
                self.evaluateGameReminders()
            }
        }
    }

    private func deliverLocalNotification(for reminder: GameReminder) {
        guard canUseUserNotifications else { return }
        let content = UNMutableNotificationContent()
        content.title = reminder.action == .autoTune ? "Auto-Tuning: \(reminder.matchup)" : "Game Starting: \(reminder.matchup)"
        content.body = "\(reminder.league.displayName) tip-off / kickoff"
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "glassgrid.gameReminder.\(reminder.id.uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request) { _ in }
    }
}
