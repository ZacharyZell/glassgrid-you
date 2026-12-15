import AppKit
import SwiftUI
import YouTubeMacCore

/// Attaches the backing `NSWindow` exactly once when the view moves into a window hierarchy.
final class WindowObserverNSView: NSView {
    var onWindowAvailable: ((NSWindow) -> Void)?
    private weak var attachedWindow: NSWindow?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, window !== attachedWindow else { return }
        attachedWindow = window
        onWindowAvailable?(window)
    }
}

struct WindowAccessor: NSViewRepresentable {
    let onWindowAvailable: (NSWindow) -> Void

    func makeNSView(context: Context) -> WindowObserverNSView {
        let view = WindowObserverNSView(frame: .zero)
        view.onWindowAvailable = onWindowAvailable
        return view
    }

    func updateNSView(_ nsView: WindowObserverNSView, context: Context) {
        nsView.onWindowAvailable = onWindowAvailable
    }
}

/// Apple Liquid Glass single-root macOS YouTube window where `TabWebViewHost` stays permanently mounted and respects WebKit fullscreen.
struct MainWindowView: View {
    @Bindable var controller: AppController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var omniboxState = OmniboxEditState()
    @FocusState private var isOmniboxFieldFocused: Bool
    @State private var isPillHovered = false
    @State private var isFocusPillHovered = false
    @State private var isHeaderHovered = false
    @State private var isSidebarHovered = false
    @State private var isDrawerHovered = false
    @State private var isControlsMenuHovered = false
    @State private var isCommandPalettePillHovered = false
    @State private var isCollapsedProfileHovered = false
    @State private var isCompactTabsPopoverPresented = false
    @State private var isCompactMultiviewPopoverPresented = false
    @State private var isHeaderAddPickerPresented = false
    @State private var isTranscriptPopoverPresented = false
    @State private var isBookmarksPopoverPresented = false
    @State private var hoveredCompactTabID: UUID?
    @State private var hoveredCompactCloseTabID: UUID?
    @State private var headerWidth: CGFloat = 1100
    @State private var inactiveTabsContentWidth: CGFloat = 0

    private var isOmniboxActive: Bool {
        omniboxState.isEditing || isOmniboxFieldFocused
    }

    private var shouldDimCinemaChrome: Bool {
        controller.focusModeActive
            && !controller.isMultiviewActive
            && !controller.anyTabInFullscreen
            && !isOmniboxActive
            && !controller.isCommandPalettePresented
            && !controller.isFindBarPresented
            && (controller.selectedTab?.mediaStatus.hasVideo ?? false)
    }

    private var shouldShowTabStrip: Bool {
        controller.tabs.count > 1 || controller.settings.alwaysShowTabBar
    }

    private var isSelectedTabPoppedOut: Bool {
        controller.isSelectedTabPoppedOut
    }

    private var isMultiviewGridPoppedOut: Bool {
        controller.isFloatingMultiviewGrid
    }

    private var isSelectedTabOnHome: Bool {
        guard let tab = controller.selectedTab, !tab.isCompanionTab else { return false }
        let effectiveURL = tab.pendingLazyURL ?? tab.url
        return SidebarDestination.matching(url: effectiveURL) == .home
    }

    private var shouldShowNativeHomeScreen: Bool {
        isSelectedTabOnHome
            && !isSelectedTabPoppedOut
            && !isMultiviewGridPoppedOut
            && !controller.isMultiviewActive
            && !controller.anyTabInFullscreen
            && !controller.hasLiveFullscreenTab
            && !controller.settings.hideHomeFeed
            && ((controller.settings.useNativeHomeScreen && !controller.isTabBypassingNativeHome(controller.selectedTabID))
                || (controller.settings.showHomeShelf && (controller.selectedTab?.mediaStatus.isHomeFeedEmpty ?? false)))
    }

    private var shouldShowCompactHomeShelf: Bool {
        isSelectedTabOnHome
            && !isSelectedTabPoppedOut
            && !isMultiviewGridPoppedOut
            && !controller.isMultiviewActive
            && !controller.focusModeActive
            && !controller.anyTabInFullscreen
            && !controller.hasLiveFullscreenTab
            && !controller.settings.hideHomeFeed
            && !shouldShowNativeHomeScreen
            && controller.settings.showHomeShelf
            && !(controller.selectedTab?.mediaStatus.isHomeFeedEmpty ?? false)
    }

    private var shouldShowHiddenHomeRecovery: Bool {
        isSelectedTabOnHome
            && !isSelectedTabPoppedOut
            && !isMultiviewGridPoppedOut
            && !controller.isMultiviewActive
            && !controller.anyTabInFullscreen
            && !controller.hasLiveFullscreenTab
            && controller.settings.hideHomeFeed
    }

    private var nativeHomeRefreshTaskID: String {
        "\(controller.selectedTabID.uuidString)-\(controller.activeProfileID.uuidString)-\(shouldShowNativeHomeScreen)"
    }

    var body: some View {
        HStack(spacing: 0) {
            if controller.isSidebarVisible {
                SidebarView(controller: controller)
                    .frame(width: WindowChromeLayout.sidebarWidth)
                    .opacity(shouldDimCinemaChrome && !isSidebarHovered ? 0.42 : 1.0)
                    .animation(.easeInOut(duration: 0.22), value: shouldDimCinemaChrome && !isSidebarHovered)
                    .onHover { isSidebarHovered = $0 }
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }

            VStack(spacing: 0) {
                topHeaderBar
                    .zIndex(1)
                    .opacity(shouldDimCinemaChrome && !isHeaderHovered ? 0.42 : 1.0)
                    .animation(.easeInOut(duration: 0.22), value: shouldDimCinemaChrome && !isHeaderHovered)
                    .onHover { isHeaderHovered = $0 }

                HStack(spacing: 0) {
                    VStack(spacing: 0) {
                        if !controller.isCompactHeaderActive && shouldShowTabStrip && !controller.isMultiviewActive {
                            TabStripView(controller: controller)
                                .zIndex(1)
                                .opacity(shouldDimCinemaChrome && !isHeaderHovered ? 0.42 : 1.0)
                                .animation(.easeInOut(duration: 0.22), value: shouldDimCinemaChrome && !isHeaderHovered)
                                .onHover { isHeaderHovered = $0 }
                        }

                        if !controller.isCompactHeaderActive && controller.isMultiviewActive && !controller.anyTabInFullscreen {
                            MultiviewControlBar(controller: controller)
                        }

                        if !controller.isCompactHeaderActive && shouldShowCompactHomeShelf {
                            HomeShelfBarView(controller: controller)
                        }

                        if controller.isLivePulseTickerRendered, let livePulseStore = controller.livePulseStore {
                            LivePulseTickerBar(
                                controller: controller,
                                store: livePulseStore,
                                isFrozen: controller.hasLiveFullscreenTab
                            )
                            .opacity(shouldDimCinemaChrome && !isHeaderHovered ? 0.42 : 1.0)
                            .animation(.easeInOut(duration: 0.22), value: shouldDimCinemaChrome && !isHeaderHovered)
                            .onHover { isHeaderHovered = $0 }
                        }

                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(Color.primary.opacity(0.06))
                                .frame(height: 1)

                            if let tab = controller.selectedTab, tab.isLoading {
                                GeometryReader { proxy in
                                    Rectangle()
                                        .fill(AppleTheme.accentText)
                                        .frame(width: proxy.size.width * max(0.08, tab.estimatedProgress), height: 2)
                                        .animation(.easeOut(duration: 0.18), value: tab.estimatedProgress)
                                }
                                .frame(height: 2)
                            }
                        }
                        .frame(height: 1)

                        // Single permanent WebKit container: never swapped across if/else branches and never mutates during fullscreen.
                        ZStack {
                            TabWebViewHost(
                                tabs: controller.tabs,
                                selectedTabID: controller.selectedTabID,
                                poppedOutTabIDs: controller.poppedOutTabIDs,
                                anyTabInFullscreen: controller.hasLiveFullscreenTab,
                                multiviewTabIDs: controller.multiviewTabIDs,
                                soloMultiviewTabID: controller.soloMultiviewTabID,
                                multiviewLayoutMode: controller.multiviewLayoutMode,
                                multiviewSplitRatios: controller.multiviewSplitRatios,
                                onHoveredTileChanged: { tileID in
                                    controller.setHoveredMultiviewTile(tileID)
                                },
                                onSplitRatiosChanged: { ratios in
                                    controller.updateMultiviewSplitRatios(ratios)
                                },
                                onDividerHoverChanged: { dividerID in
                                    controller.hoveredMultiviewDividerID = dividerID
                                },
                                onDividerDragStateChanged: { dividerID in
                                    controller.activeMultiviewDividerDragID = dividerID
                                },
                                onDividerDoubleClickReset: { dividerID in
                                    controller.handleMultiviewDividerDoubleClickReset(dividerID)
                                }
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                            if controller.isMultiviewActive && !controller.hasLiveFullscreenTab && !isMultiviewGridPoppedOut {
                                MultiviewOverlayView(controller: controller)
                            }

                            if shouldShowHiddenHomeRecovery {
                                HiddenHomeFeedRecoveryView(controller: controller)
                            } else if shouldShowNativeHomeScreen {
                                NativeHomeScreenView(controller: controller)
                                    .task(id: nativeHomeRefreshTaskID) {
                                        await controller.refreshHomeTrendingIfNeeded(force: false)
                                    }
                            }

                            if !controller.isMultiviewActive,
                               !controller.hasLiveFullscreenTab,
                               !isSelectedTabPoppedOut,
                               let tab = controller.selectedTab,
                               let loadError = tab.loadError {
                                TabErrorOverlayView(
                                    error: loadError,
                                    isCompactTile: false,
                                    onRetry: { tab.reloadOrStop() },
                                    onGoHome: { controller.navigateSelectedTab(to: .home) }
                                )
                            }

                            if isMultiviewGridPoppedOut {
                                poppedOutMultiviewPlaceholder
                            } else if isSelectedTabPoppedOut, let poppedTab = controller.poppedOutTab {
                                poppedOutPlaceholder(for: poppedTab)
                            }
                        }
                        .overlay(alignment: .top) {
                            if let toast = controller.activeToast {
                                AppleHUDToast(toast: toast) {
                                    controller.executeActiveToastAction()
                                }
                                .padding(.top, AppSpacing.lg)
                                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                            }
                        }
                        .overlay(alignment: .topTrailing) {
                            if controller.isFindBarPresented && !controller.anyTabInFullscreen && !isSelectedTabPoppedOut {
                                FindBarView(controller: controller)
                                    .padding(.top, AppSpacing.md)
                                    .padding(.trailing, AppSpacing.lg)
                                    .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(AppleTheme.canvasColor)

                    let effectiveDrawerWidth = controller.effectiveLivePulseDrawerWidth()
                    if controller.isLivePulseDrawerVisible,
                       effectiveDrawerWidth >= LivePulseLayout.drawerMinWidth,
                       let livePulseStore = controller.livePulseStore {
                        CompanionDrawerDividerNSView(
                            currentWidth: effectiveDrawerWidth,
                            isFrozen: controller.hasLiveFullscreenTab,
                            onDragWidthChanged: { newWidth in
                                controller.updateLivePulseDrawerWidth(newWidth)
                            },
                            onDoubleClickReset: {
                                controller.resetLivePulseDrawerWidth()
                            }
                        )
                        .frame(width: LivePulseLayout.drawerDividerWidth)

                        LiveCompanionDrawerView(
                            controller: controller,
                            store: livePulseStore,
                            isFrozen: controller.hasLiveFullscreenTab
                        )
                        .frame(width: effectiveDrawerWidth)
                        .opacity(shouldDimCinemaChrome && !isDrawerHovered ? 0.42 : 1.0)
                        .animation(.easeInOut(duration: 0.22), value: shouldDimCinemaChrome && !isDrawerHovered)
                        .onHover { isDrawerHovered = $0 }
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(AppleTheme.canvasColor)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppleTheme.canvasColor)
        }
        .ignoresSafeArea(.all, edges: .top)
        .overlay {
            if controller.isCommandPalettePresented && !controller.anyTabInFullscreen {
                CommandPaletteView(controller: controller)
                    .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            }
        }
        .animation(.easeOut(duration: 0.14), value: controller.isCommandPalettePresented)
        .sheet(isPresented: $controller.isOnboardingPresented) {
            StreamingOnboardingView(controller: controller)
                .environment(\.font, AppFont.body)
                .preferredColorScheme(controller.settings.preferredColorScheme)
                .tint(AppleTheme.accentText)
        }
        .onAppear {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                controller.presentStreamingOnboardingIfNeeded()
            }
        }
        .onExitCommand {
            guard controller.isMultiviewSoloActive,
                  !isOmniboxActive,
                  !controller.isFindBarPresented,
                  !controller.isCommandPalettePresented,
                  !controller.isOnboardingPresented,
                  !controller.anyTabInFullscreen else {
                return
            }
            if let responder = controller.mainWindow?.firstResponder, responder is NSTextView {
                return
            }
            controller.exitMultiviewSolo()
        }
        .background(
            WindowAccessor { window in
                controller.attachMainWindow(window)
            }
        )
        .onChange(of: controller.omniboxFocusTrigger) { _, _ in
            activateOmniboxForSearch(clearInput: controller.omniboxClearOnFocus)
        }
        .onChange(of: controller.isCommandPalettePresented) { _, isPresented in
            if isPresented {
                omniboxState.commandPaletteOpened()
                isOmniboxFieldFocused = false
            }
        }
        .onChange(of: controller.selectedTab?.url) { _, newURL in
            if !isOmniboxActive, let newURL {
                controller.omniboxText = newURL.absoluteString
            }
            controller.syncLivePulseStreamSignals()
        }
        .onChange(of: controller.selectedTabID) { _, _ in
            if !isOmniboxActive {
                controller.syncOmniboxToSelectedTab()
            }
            controller.syncWindowTitle()
            controller.syncLivePulseStreamSignals()
        }
        .onChange(of: controller.selectedTab?.title) { _, _ in
            controller.syncWindowTitle()
            controller.syncLivePulseStreamSignals()
        }
        .onChange(of: controller.multiviewTabIDs.count) { _, _ in
            controller.syncWindowTitle()
            controller.syncLivePulseStreamSignals()
        }
        .onChange(of: controller.selectedTab?.mediaStatus.isPlaying) { _, _ in
            controller.syncLivePulseStreamSignals()
        }
        .onChange(of: controller.selectedTab?.mediaStatus.title) { _, _ in
            controller.syncLivePulseStreamSignals()
        }
        .onChange(of: controller.selectedTab?.mediaStatus.streamContext) { _, _ in
            controller.syncLivePulseStreamSignals()
        }
        .onChange(of: controller.multiviewAudioTabID) { _, _ in
            controller.syncLivePulseStreamSignals()
        }
        .onChange(of: controller.isCompactHeaderActive) { _, isCompact in
            if !isCompact {
                isCompactTabsPopoverPresented = false
                isCompactMultiviewPopoverPresented = false
            }
        }
        .onChange(of: controller.isMultiviewActive) { _, isMultiview in
            if !isMultiview {
                isCompactMultiviewPopoverPresented = false
            }
        }
        .onChange(of: controller.hasLiveFullscreenTab) { _, isFullscreen in
            if isFullscreen {
                isCompactTabsPopoverPresented = false
                isCompactMultiviewPopoverPresented = false
            }
        }
    }

    @ViewBuilder
    private var topHeaderBar: some View {
        let isCompact = controller.isCompactHeaderActive
        let foldSecondaryControls = isCompact && CompactHeaderLayout.shouldFoldSecondaryControls(headerWidth: headerWidth)
        let horizontalGutterWidth = isCompact ? CompactHeaderLayout.minDragGutterWidth : AppSpacing.sm

        ZStack {
            WindowDragArea()

            LiquidGlassGroup(spacing: AppSpacing.md) {
                HStack(spacing: AppSpacing.md) {
                    // Leading Liquid Glass navigation capsule (clears traffic lights cleanly when sidebar is collapsed)
                    HStack(spacing: AppSpacing.xs) {
                        HStack(spacing: AppSpacing.xxs) {
                            if !controller.isSidebarVisible {
                                AppleIconButton(
                                    systemImage: "sidebar.leading",
                                    helpText: "Show Sidebar (⌘⌥S)"
                                ) {
                                    controller.toggleSidebar()
                                }
                            }

                            AppleIconButton(
                                systemImage: "chevron.left",
                                isDisabled: isSelectedTabPoppedOut || !(controller.selectedTab?.canGoBack ?? false),
                                helpText: "Back (⌘[)"
                            ) {
                                controller.selectedTab?.goBack()
                            }

                            AppleIconButton(
                                systemImage: "chevron.right",
                                isDisabled: isSelectedTabPoppedOut || !(controller.selectedTab?.canGoForward ?? false),
                                helpText: "Forward (⌘])"
                            ) {
                                controller.selectedTab?.goForward()
                            }

                            AppleIconButton(
                                systemImage: (controller.selectedTab?.isLoading ?? false) ? "xmark" : "arrow.clockwise",
                                isDisabled: isSelectedTabPoppedOut,
                                helpText: (controller.selectedTab?.isLoading ?? false) ? "Stop Loading" : "Reload (⌘R)"
                            ) {
                                controller.selectedTab?.reloadOrStop()
                            }
                        }
                        .padding(.horizontal, AppSpacing.xs)
                        .frame(height: 32)
                        .appleGlass(in: Capsule(style: .continuous), interactive: true)

                        if !controller.isSidebarVisible && StreamingProfileCatalog.shouldShowProfileSwitcher(profiles: controller.settings.streamingProfiles) {
                            collapsedProfileMenu
                        }
                    }
                    .padding(
                        .leading,
                        WindowChromeLayout.collapsedNavLeadingPadding(
                            isSidebarVisible: controller.isSidebarVisible,
                            isNativeFullScreen: controller.isWindowInNativeFullScreen
                        )
                    )

                    Spacer(minLength: horizontalGutterWidth)

                    if isCompact {
                        compactCenterRail
                    } else {
                        smartOmniboxPill()
                    }

                    Spacer(minLength: horizontalGutterWidth)

                    // Trailing Liquid Glass control capsules
                    HStack(spacing: AppSpacing.sm) {
                        if !isCompact && !foldSecondaryControls && !controller.isMultiviewActive && !controller.anyTabInFullscreen {
                            playerStatusPills
                        }

                        cleanBoxTogglePill

                        focusModePill

                        if isCompact && controller.isMultiviewActive && !controller.anyTabInFullscreen {
                            compactMultiviewPill
                        }

                        HStack(spacing: AppSpacing.xxs) {
                            if controller.alwaysOnTop {
                                AppleIconButton(
                                    systemImage: "pin.fill",
                                    isActive: true,
                                    helpText: "Always on Top Active — Click to Unpin (⌘⌥P)"
                                ) {
                                    controller.toggleAlwaysOnTop()
                                }
                            }

                            if !isCompact && !shouldShowTabStrip && !controller.isMultiviewActive {
                                headerAddButton(standaloneGlass: false)
                            }

                            AppleIconButton(
                                systemImage: controller.isMultiviewActive ? "square.grid.2x2.fill" : "square.grid.2x2",
                                isActive: controller.isMultiviewActive,
                                isDisabled: controller.hasLiveFullscreenTab,
                                helpText: controller.isMultiviewActive ? "Exit Multiview (⌘⇧G)" : "Multiview — Watch Up to 4 Streams (⌘⇧G)"
                            ) {
                                controller.toggleMultiview()
                            }

                            AppleIconButton(
                                systemImage: controller.isMiniPlayer ? "arrow.down.right.and.arrow.up.left" : "rectangle.inset.bottomright.filled",
                                isActive: controller.isMiniPlayer,
                                isDisabled: !controller.isMiniPlayer && !controller.canPopOutActiveContent,
                                helpText: controller.isMiniPlayer
                                    ? (controller.isFloatingMultiviewGrid ? "Return Floating Grid (⌘⇧M)" : "Return Floating Mini-Player (⌘⇧M)")
                                    : (controller.isMultiviewActive ? "Float Multiview Grid (⌘⇧M)" : "Pop Out Floating Mini-Player (⌘⇧M)")
                            ) {
                                controller.toggleMiniPlayer()
                            }

                            AppleIconButton(
                                systemImage: controller.settings.livePulseEnabled
                                    ? (controller.isLivePulseDrawerVisible ? "sportscourt.fill" : "sportscourt")
                                    : "sidebar.right",
                                isActive: controller.isLivePulseDrawerVisible || (controller.settings.livePulseEnabled && controller.isLivePulseTickerRendered),
                                isDisabled: controller.hasLiveFullscreenTab,
                                helpText: controller.settings.livePulseEnabled
                                    ? "Live Companion Drawer (⌘⌥I) · Right-Click for Ticker"
                                    : "Notes, Transcript & Companion Drawer (⌘⌥I)"
                            ) {
                                controller.toggleLivePulseDrawer()
                            }
                            .contextMenu {
                                Button(controller.isLivePulseDrawerVisible ? "Hide Companion Drawer" : "Show Companion Drawer") {
                                    controller.toggleLivePulseDrawer()
                                }
                                Button("Open Notes & Transcript") {
                                    controller.openCompanionDrawerNotes()
                                }
                                if controller.settings.livePulseEnabled {
                                    Divider()
                                    Button(controller.isLivePulseTickerRendered ? "Hide Live Pulse Ticker" : "Show Live Pulse Ticker") {
                                        controller.toggleLivePulseTicker()
                                    }
                                }
                            }

                            AppleIconButton(
                                systemImage: isCompact ? "rectangle.expand.vertical" : "rectangle.compress.vertical",
                                isActive: isCompact,
                                isDisabled: controller.hasLiveFullscreenTab,
                                helpText: isCompact ? "Expand Header Bars (⌘⌥\\)" : "Minimize Header to 1 Row (⌘⌥\\)"
                            ) {
                                controller.toggleCompactHeaderMode()
                            }

                            controlsMenu
                                .popover(isPresented: $controller.isAirPlayPopoverPresented, arrowEdge: .bottom) {
                                    AirPlayPopoverView(
                                        controller: controller,
                                        onDismiss: { controller.isAirPlayPopoverPresented = false }
                                    )
                                    .environment(\.font, AppFont.body)
                                }
                                .popover(isPresented: $isTranscriptPopoverPresented, arrowEdge: .bottom) {
                                    transcriptPopoverContent
                                }
                                .popover(isPresented: $isBookmarksPopoverPresented, arrowEdge: .bottom) {
                                    bookmarksPopoverContent
                                }
                        }
                        .padding(.horizontal, AppSpacing.xs)
                        .frame(height: 32)
                        .appleGlass(in: Capsule(style: .continuous), interactive: true)
                    }
                    .padding(.trailing, AppSpacing.lg)
                }
            }
        }
        .frame(height: WindowChromeLayout.topHeaderBarHeight)
        .background {
            ZStack {
                AppleTheme.canvasColor
                HolidayAmbientGlowView(
                    surface: .headerBar,
                    isPaused: controller.hasLiveFullscreenTab || controller.focusModeActive
                )
                HolidayParticlesView(
                    palette: controller.settings.activeHolidayPalette,
                    intensity: controller.settings.holidayEffectsIntensity,
                    surface: .headerBar,
                    isHardStopped: controller.hasLiveFullscreenTab || controller.focusModeActive || reduceMotion
                )
            }
            .clipped()
        }
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { headerWidth = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, w in
                        headerWidth = w
                    }
            }
        )
        .youtubeURLDropTarget(controller: controller)
    }

    @ViewBuilder
    private var collapsedProfileMenu: some View {
        let activeProfile = controller.activeProfile
        let profileAccent = AppleTheme.color(hex: activeProfile.accent.hexColor)
        let profiles = controller.settings.streamingProfiles

        Menu {
            Section("Switch Window Profile") {
                ForEach(profiles) { profile in
                    Button {
                        _ = controller.switchProfile(to: profile.id)
                    } label: {
                        if profile.id == activeProfile.id {
                            Label(profile.name, systemImage: "checkmark")
                        } else {
                            Label(profile.name, systemImage: profile.symbolName)
                        }
                    }
                }
            }

            Divider()

            Menu("New Window in Profile") {
                ForEach(profiles) { profile in
                    Button {
                        controller.coordinator?.openNewWindow(
                            profileID: profile.id,
                            initialURL: nil,
                            serviceID: nil
                        )
                    } label: {
                        Label(profile.name, systemImage: profile.symbolName)
                    }
                }
            }

            Divider()

            Button {
                controller.coordinator?.openSettings(tab: .account)
            } label: {
                Label("Add / Manage Profiles…", systemImage: "person.crop.circle.badge.plus")
            }
        } label: {
            Image(systemName: activeProfile.symbolName)
                .font(AppIconFont.sm(weight: .semibold))
                .foregroundStyle(profileAccent)
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(profileAccent.opacity(isCollapsedProfileHovered ? 0.20 : 0.12))
                )
                .contentShape(Circle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: 32, height: 32)
        .appleGlass(in: Circle(), interactive: true)
        .disabled(controller.hasLiveFullscreenTab)
        .onHover { isCollapsedProfileHovered = $0 }
        .help("Streaming Profile: \(activeProfile.name) — Switch or manage profiles")
    }

    @ViewBuilder
    private var compactCenterRail: some View {
        let inactiveTabs = controller.tabs.filter { $0.id != controller.selectedTabID }
        if controller.tabs.count <= 1 {
            HStack(spacing: AppSpacing.sm) {
                smartOmniboxPill(
                    minWidth: CompactHeaderLayout.minActiveOmniboxWidth,
                    idealWidth: 360,
                    maxWidth: 460
                )
                headerAddButton(standaloneGlass: true)
            }
        } else if CompactHeaderLayout.shouldCollapseInactiveTabs(headerWidth: headerWidth, tabCount: controller.tabs.count) {
            HStack(spacing: AppSpacing.sm) {
                compactTabsCollapseButton
                smartOmniboxPill(
                    minWidth: CompactHeaderLayout.minActiveOmniboxWidth,
                    idealWidth: 240,
                    maxWidth: 340
                )
                headerAddButton(standaloneGlass: true)
            }
        } else {
            HStack(spacing: AppSpacing.sm) {
                smartOmniboxPill(
                    minWidth: CompactHeaderLayout.minActiveOmniboxWidth,
                    idealWidth: 260,
                    maxWidth: 340
                )

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppSpacing.xs) {
                        ForEach(inactiveTabs) { tab in
                            compactInactiveTabPill(for: tab)
                        }
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .background(
                        GeometryReader { proxy in
                            Color.clear
                                .onAppear { inactiveTabsContentWidth = proxy.size.width }
                                .onChange(of: proxy.size.width) { _, w in
                                    inactiveTabsContentWidth = w
                                }
                        }
                    )
                }
                .frame(height: CompactHeaderLayout.compactTabHeight)
                .frame(
                    minWidth: inactiveTabsContentWidth > 0 ? min(inactiveTabsContentWidth, 76) : 0,
                    maxWidth: inactiveTabsContentWidth > 0 ? inactiveTabsContentWidth : nil
                )

                headerAddButton(standaloneGlass: true)
            }
        }
    }

    @ViewBuilder
    private func headerAddButton(standaloneGlass: Bool) -> some View {
        let button = AppleIconButton(
            systemImage: "plus",
            isActive: isHeaderAddPickerPresented,
            helpText: controller.isMultiviewActive
                ? "Add Screen to Multiview or New Tab (⌘T)"
                : "New Tab or Open Service (⌘T)"
        ) {
            isHeaderAddPickerPresented.toggle()
        }

        Group {
            if standaloneGlass {
                button
                    .frame(width: CompactHeaderLayout.compactTabHeight, height: CompactHeaderLayout.compactTabHeight)
                    .appleGlass(in: Circle(), interactive: true)
            } else {
                button
            }
        }
        .popover(isPresented: $isHeaderAddPickerPresented, arrowEdge: .bottom) {
            AddScreenServicePickerPopover(
                controller: controller,
                initialMode: GridPickerTargetMode.defaultMode(isMultiviewActive: controller.isMultiviewActive),
                onDismiss: { isHeaderAddPickerPresented = false }
            )
            .id(controller.isMultiviewActive)
            .environment(\.font, AppFont.body)
        }
    }

    @ViewBuilder
    private var compactTabsCollapseButton: some View {
        Button {
            isCompactTabsPopoverPresented.toggle()
        } label: {
            HStack(spacing: AppSpacing.xs) {
                Image(systemName: "square.on.square")
                    .font(AppIconFont.sm(weight: .semibold))
                    .foregroundStyle(AppleTheme.accentText)
                Text("\(controller.tabs.count) Tabs")
                    .font(AppFont.callout(weight: .semibold, tabular: true))
                    .foregroundStyle(.primary)
            }
            .padding(.horizontal, AppSpacing.md)
            .frame(height: CompactHeaderLayout.compactTabHeight)
            .appleGlass(in: Capsule(style: .continuous), interactive: true)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .help("Show All Open Tabs")
        .popover(isPresented: $isCompactTabsPopoverPresented, arrowEdge: .bottom) {
            CompactTabsPopoverView(
                controller: controller,
                onDismiss: { isCompactTabsPopoverPresented = false }
            )
            .environment(\.font, AppFont.body)
        }
    }

    @ViewBuilder
    private var compactMultiviewPill: some View {
        if controller.isMultiviewSoloActive {
            Button {
                controller.exitMultiviewSolo()
            } label: {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(AppIconFont.sm(weight: .semibold))
                    Text("Back")
                        .font(AppFont.callout(weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, AppSpacing.md)
                .frame(height: CompactHeaderLayout.compactTabHeight)
                .background(AppleTheme.accentFill, in: Capsule(style: .continuous))
                .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Return to Multiview Grid (Esc / ⌘⌥Z)")
        } else {
            let count = controller.multiviewTabs.count
            Button {
                isCompactMultiviewPopoverPresented.toggle()
            } label: {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(AppIconFont.sm(weight: .semibold))
                        .foregroundStyle(AppleTheme.accentText)
                    Text(count == 4 ? "Quad" : "\(count)")
                        .font(AppFont.callout(weight: .semibold, tabular: true))
                        .foregroundStyle(.primary)
                }
                .padding(.horizontal, AppSpacing.md)
                .frame(height: CompactHeaderLayout.compactTabHeight)
                .appleGlass(
                    in: Capsule(style: .continuous),
                    tint: AppleTheme.accentText.opacity(0.14),
                    interactive: true
                )
                .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Multiview Layout & Controls")
            .popover(isPresented: $isCompactMultiviewPopoverPresented, arrowEdge: .bottom) {
                MultiviewCompactControlsPopover(
                    controller: controller,
                    onDismiss: { isCompactMultiviewPopoverPresented = false }
                )
                .environment(\.font, AppFont.body)
            }
        }
    }

    @ViewBuilder
    private func compactInactiveTabPill(for tab: BrowserTab) -> some View {
        let isHovered = hoveredCompactTabID == tab.id
        let multiviewSlot = controller.multiviewSlotNumber(for: tab.id)
        let isMultiviewAudio = controller.isMultiviewActive && controller.multiviewAudioTab?.id == tab.id
        let isInteractiveMuteLeading = !controller.isTabPoppedOut(tab.id)
            && tab.mediaStatus.hasVideo
            && (tab.mediaStatus.isPlaying || tab.mediaStatus.isMuted)

        HStack(spacing: AppSpacing.xs) {
            if let multiviewSlot {
                Text("\(multiviewSlot)")
                    .font(AppFont.micro(weight: .bold, tabular: true))
                    .foregroundStyle(isMultiviewAudio ? .white : .primary)
                    .frame(width: 16, height: 16)
                    .background(
                        Circle()
                            .fill(isMultiviewAudio ? AppleTheme.accentFill : Color.primary.opacity(0.12))
                    )
            }

            compactTabLeadingIcon(for: tab)

            Text(controller.effectiveTitle(for: tab))
                .font(AppFont.callout(weight: .regular))
                .foregroundStyle(tab.isSleeping ? AppleTheme.textMuted : Color.primary.opacity(0.84))
                .lineLimit(1)
                .truncationMode(.tail)

            if isHovered && controller.tabs.count > 1 {
                let isCloseHovered = hoveredCompactCloseTabID == tab.id
                Button {
                    controller.closeTab(id: tab.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(AppIconFont.xs(weight: .bold))
                        .foregroundStyle(isCloseHovered ? Color.primary : AppleTheme.textSecondary)
                        .frame(width: 16, height: 16)
                        .background(Circle().fill(Color.primary.opacity(isCloseHovered ? 0.18 : 0.09)))
                        .minHitTarget(24, shape: Circle())
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    hoveredCompactCloseTabID = hovering ? tab.id : (hoveredCompactCloseTabID == tab.id ? nil : hoveredCompactCloseTabID)
                }
                .help("Close Tab (⌘W)")
            }
        }
        .padding(.leading, isInteractiveMuteLeading ? AppSpacing.xs : AppSpacing.md)
        .padding(.trailing, isHovered ? AppSpacing.xs : AppSpacing.md)
        .frame(height: CompactHeaderLayout.compactTabHeight)
        .frame(maxWidth: CompactHeaderLayout.maxInactiveTabWidth)
        .appleGlass(
            in: Capsule(style: .continuous),
            tint: multiviewSlot != nil
                ? AppleTheme.accentText.opacity(isHovered ? 0.14 : 0.08)
                : (isHovered ? Color.primary.opacity(0.06) : nil),
            interactive: true
        )
        .contentShape(Capsule(style: .continuous))
        .overlay(
            CompactTabMiddleClickDetector {
                if controller.tabs.count > 1 && !controller.anyTabInFullscreen {
                    controller.closeTab(id: tab.id)
                }
            }
        )
        .onTapGesture {
            controller.selectTab(id: tab.id)
        }
        .onHover { hovering in
            hoveredCompactTabID = hovering ? tab.id : (hoveredCompactTabID == tab.id ? nil : hoveredCompactTabID)
        }
        .contextMenu {
            Button("Switch to Tab") {
                controller.selectTab(id: tab.id)
            }
            if tab.mediaStatus.hasVideo {
                Button(tab.mediaStatus.isMuted ? "Unmute Tab" : "Mute Tab") {
                    controller.toggleMute(tabID: tab.id)
                }
            }
            if controller.isTabInMultiview(tab.id) {
                Button("Remove from Multiview") {
                    controller.removeTileFromMultiview(id: tab.id)
                }
            } else if !controller.isMultiviewActive || controller.canAddMultiviewTile {
                Button(controller.isMultiviewActive ? "Add to Multiview" : "Open in Multiview") {
                    controller.addExistingTabToMultiview(id: tab.id)
                }
            }
            Button("Open in New Window") {
                controller.openTabInNewWindow(id: tab.id)
            }
            if controller.isTabPoppedOut(tab.id) {
                Button(controller.isFloatingMultiviewGrid ? "Return Floating Grid to Window" : "Return Mini-Player to Tab") {
                    controller.dockMiniPlayer(selectTab: true, focusMain: false)
                }
            } else if controller.canPopOut(tab: tab) {
                Button("Pop Out to Mini-Player") {
                    controller.popOutToMiniPlayer(tab: tab, reason: .manual)
                }
            }
            let showCleanBoxAction = controller.settings.cleanBoxStreamingPlayers
                && (tab.mediaStatus.isCleanBoxActive || tab.isCleanBoxBypassed)
            if showCleanBoxAction {
                Button(tab.isCleanBoxBypassed ? "Video Only" : "Show Full Page") {
                    controller.toggleCleanBox(forTabID: tab.id)
                }
            }
            if controller.canPutTabToSleep(id: tab.id) {
                Button("Put Tab to Sleep") {
                    controller.putTabToSleep(id: tab.id)
                }
            }
            Divider()
            Button("Duplicate Tab") {
                controller.duplicateTab(id: tab.id)
            }
            if controller.tabs.count > 1 {
                Divider()
                Button("Close Tab") {
                    controller.closeTab(id: tab.id)
                }
                Button("Close Other Tabs") {
                    controller.closeOtherTabs(keepingID: tab.id)
                }
            }
        }
    }

    @ViewBuilder
    private func compactTabLeadingIcon(for tab: BrowserTab) -> some View {
        if controller.isTabPoppedOut(tab.id) {
            Image(systemName: "pip.fill")
                .font(AppIconFont.xs(weight: .semibold))
                .foregroundStyle(AppleTheme.accentText)
        } else if tab.mediaStatus.hasVideo && (tab.mediaStatus.isPlaying || tab.mediaStatus.isMuted) {
            Button {
                controller.toggleMute(tabID: tab.id)
            } label: {
                Image(systemName: tab.mediaStatus.isMuted ? "speaker.slash.fill" : "waveform")
                    .font(AppIconFont.xs(weight: .semibold))
                    .foregroundStyle(tab.mediaStatus.isMuted ? AppleTheme.textSecondary : AppleTheme.accentText)
                    .minHitTarget(24, shape: Circle())
            }
            .buttonStyle(.plain)
            .help(tab.mediaStatus.isMuted ? "Unmute Tab" : "Mute Tab")
        } else if tab.isSleeping {
            Image(systemName: "moon.zzz")
                .font(AppIconFont.xs(weight: .medium))
                .foregroundStyle(AppleTheme.textMuted)
        } else if tab.isLoading {
            ProgressView()
                .controlSize(.mini)
                .scaleEffect(0.65)
        } else {
            Image(systemName: tab.isCompanionTab ? "globe" : "play.rectangle")
                .font(AppIconFont.xs(weight: .medium))
                .foregroundStyle(AppleTheme.textSecondary)
        }
    }

    @ViewBuilder
    private var playerStatusPills: some View {
        let abLoop = controller.activeABLoop
        let highlight = controller.currentHighlightSegment
        let rydStats = controller.settings.rydEnabled ? controller.currentRYDStats : nil
        let hasAnyStatus = abLoop.startSeconds != nil || abLoop.isEnabled || highlight != nil || rydStats != nil

        if hasAnyStatus {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.xs) {
                    if controller.settings.rydEnabled, let stats = rydStats {
                        HStack(spacing: 3) {
                            Image(systemName: "hand.thumbsup.fill")
                                .font(AppIconFont.xs(weight: .semibold))
                            if let pct = stats.likePercentage {
                                Text("\(pct)%")
                                    .font(AppFont.micro(weight: .semibold, tabular: true))
                            }
                            Text("· \(stats.formattedDislikes)")
                                .font(AppFont.micro(weight: .medium, tabular: true))
                                .foregroundStyle(AppleTheme.textSecondary)
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, AppSpacing.md)
                        .frame(height: 28)
                        .appleGlass(in: Capsule(style: .continuous))
                        .help("Return YouTube Dislike estimate: \(stats.likes) likes · \(stats.formattedDislikes) dislikes")
                    }

                    if let highlight {
                        Button {
                            controller.jumpToHighlight()
                        } label: {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: "sparkle")
                                    .font(AppIconFont.xs(weight: .semibold))
                                Text("Highlight")
                                    .font(AppFont.caption(weight: .semibold))
                            }
                            .foregroundStyle(AppleTheme.accentText)
                            .padding(.horizontal, AppSpacing.md)
                            .frame(height: 28)
                            .appleGlass(
                                in: Capsule(style: .continuous),
                                tint: AppleTheme.accentText.opacity(0.14),
                                interactive: true
                            )
                            .contentShape(Capsule(style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("Jump to SponsorBlock Highlight (\(MediaState.formatTime(highlight.start)))")
                    }

                    if abLoop.startSeconds != nil || abLoop.isEnabled {
                        Button {
                            if abLoop.isComplete {
                                controller.toggleABLoop()
                            } else {
                                controller.setABLoopEnd()
                            }
                        } label: {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: "repeat")
                                    .font(AppIconFont.xs(weight: .semibold))
                                Text(abLoop.isComplete ? (abLoop.isEnabled ? "A-B" : "A-B Off") : "A…")
                                    .font(AppFont.caption(weight: .semibold, tabular: true))
                            }
                            .foregroundStyle(abLoop.isEnabled ? AppleTheme.accentText : Color.primary.opacity(0.86))
                            .padding(.horizontal, AppSpacing.md)
                            .frame(height: 28)
                            .appleGlass(
                                in: Capsule(style: .continuous),
                                tint: abLoop.isEnabled ? AppleTheme.accentText.opacity(0.16) : nil,
                                interactive: true
                            )
                            .contentShape(Capsule(style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help(abLoop.isComplete ? "Toggle A-B Loop (Right-Click for options)" : "Click to Set Loop End (B)")
                        .contextMenu {
                            Button("Set Loop Start (A)") { controller.setABLoopStart() }
                            Button("Set Loop End (B)") { controller.setABLoopEnd() }
                            if abLoop.isComplete {
                                Button(abLoop.isEnabled ? "Disable A-B Loop" : "Enable A-B Loop") {
                                    controller.toggleABLoop()
                                }
                            }
                            Button("Clear A-B Loop", role: .destructive) {
                                controller.clearABLoop()
                            }
                        }
                    }
                }
                .fixedSize()

                EmptyView()
            }
        }
    }

    @ViewBuilder
    private var cleanBoxTogglePill: some View {
        if controller.settings.cleanBoxStreamingPlayers,
           let tab = controller.selectedTab,
           !controller.isMultiviewActive,
           tab.routingMode == .companion,
           tab.mediaStatus.isCleanBoxActive || tab.isCleanBoxBypassed {
            let isCleanActive = !tab.isCleanBoxBypassed
            Button {
                controller.toggleCleanBoxForActiveTab()
            } label: {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppSpacing.xs) {
                        Image(systemName: isCleanActive ? "rectangle.expand.diagonal" : "rectangle.inset.filled")
                            .font(AppIconFont.sm(weight: .semibold))
                        Text(isCleanActive ? "Full Page" : "Video Only")
                            .font(AppFont.callout(weight: .semibold))
                    }
                    .padding(.horizontal, AppSpacing.lg)

                    Image(systemName: isCleanActive ? "rectangle.expand.diagonal" : "rectangle.inset.filled")
                        .font(AppIconFont.sm(weight: .semibold))
                        .padding(.horizontal, AppSpacing.md)
                }
                .foregroundStyle(isCleanActive ? Color.primary.opacity(0.86) : AppleTheme.accentText)
                .frame(height: 32)
                .appleGlass(
                    in: Capsule(style: .continuous),
                    tint: isCleanActive ? nil : AppleTheme.accentText.opacity(0.18),
                    interactive: true
                )
                .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(.plain)
            .help(isCleanActive ? "Show Full Service Page (⌘⇧B)" : "Switch to Video Only Player (⌘⇧B)")
        }
    }

    @ViewBuilder
    private var focusModePill: some View {
        Button {
            controller.toggleFocusMode()
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: controller.focusModeActive ? "eye.slash.fill" : "eye.slash")
                        .font(AppIconFont.sm(weight: .semibold))
                    if controller.focusModeActive {
                        Text("Focus")
                            .font(AppFont.callout(weight: .semibold))
                    }
                }
                .padding(.horizontal, controller.focusModeActive ? AppSpacing.lg : AppSpacing.md)

                Image(systemName: controller.focusModeActive ? "eye.slash.fill" : "eye.slash")
                    .font(AppIconFont.sm(weight: .semibold))
                    .padding(.horizontal, AppSpacing.md)
            }
            .foregroundStyle(
                controller.focusModeActive
                    ? AppleTheme.accentText
                    : (isFocusPillHovered ? Color.primary : Color.primary.opacity(0.80))
            )
            .frame(height: 32)
            .appleGlass(
                in: Capsule(style: .continuous),
                tint: controller.focusModeActive ? AppleTheme.accentText.opacity(0.20) : nil,
                interactive: true
            )
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isFocusPillHovered = $0 }
        .help("Focus Mode — Hide Recommendations & Comments (⌘⇧F)")
    }

    @ViewBuilder
    private func smartOmniboxPill(
        minWidth: CGFloat = 136,
        idealWidth: CGFloat = 360,
        maxWidth: CGFloat = 460
    ) -> some View {
        let selectedMedia = controller.selectedTab?.mediaStatus
        let selectedSlot: Int? = {
            guard controller.isCompactHeaderActive || controller.tabs.count > 1 else {
                return nil
            }
            return controller.multiviewSlotNumber(for: controller.selectedTabID)
        }()
        let isSelectedMultiviewAudio = controller.isMultiviewActive
            && controller.multiviewAudioTab?.id == controller.selectedTabID
        let displayLabel: String = {
            if isSelectedTabOnHome {
                return "Search YouTube"
            }
            guard let selectedTab = controller.selectedTab else {
                return "Search YouTube"
            }
            return controller.effectiveTitle(for: selectedTab)
        }()

        Group {
            if omniboxState.isEditing {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: "magnifyingglass")
                        .font(AppIconFont.md(weight: .medium))
                        .foregroundStyle(AppleTheme.accentText)

                    TextField("Search YouTube or paste URL…", text: $controller.omniboxText)
                        .textFieldStyle(.plain)
                        .font(AppFont.body)
                        .focused($isOmniboxFieldFocused)
                        .onAppear {
                            DispatchQueue.main.async {
                                if omniboxState.isEditing {
                                    isOmniboxFieldFocused = true
                                }
                            }
                        }
                        .onChange(of: isOmniboxFieldFocused) { _, newValue in
                            handleOmniboxFieldFocusChange(newValue)
                        }
                        .onSubmit {
                            omniboxState.submit()
                            isOmniboxFieldFocused = false
                            controller.submitOmnibox()
                        }
                        .onExitCommand {
                            omniboxState.cancel()
                            isOmniboxFieldFocused = false
                            controller.syncOmniboxToSelectedTab()
                            controller.focusActiveWebView()
                        }

                    if !controller.omniboxText.isEmpty {
                        Button {
                            omniboxState.clearButtonTapped()
                            controller.omniboxText = ""
                            DispatchQueue.main.async {
                                if omniboxState.isEditing {
                                    isOmniboxFieldFocused = true
                                }
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(AppIconFont.md)
                                .foregroundStyle(AppleTheme.textMuted)
                                .minHitTarget(24, shape: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                HStack(spacing: AppSpacing.xs) {
                    Button {
                        activateOmniboxForSearch(clearInput: isSelectedTabOnHome)
                    } label: {
                        HStack(spacing: AppSpacing.sm) {
                            if let selectedSlot {
                                Text("\(selectedSlot)")
                                    .font(AppFont.micro(weight: .bold, tabular: true))
                                    .foregroundStyle(isSelectedMultiviewAudio ? .white : .primary)
                                    .frame(width: 16, height: 16)
                                    .background(
                                        Circle()
                                            .fill(isSelectedMultiviewAudio ? AppleTheme.accentFill : Color.primary.opacity(0.12))
                                    )
                            }

                            if selectedMedia?.isPlaying == true {
                                Image(systemName: selectedMedia?.isMuted == true ? "speaker.slash.fill" : "waveform")
                                    .font(AppIconFont.md(weight: .semibold))
                                    .foregroundStyle(selectedMedia?.isMuted == true ? AppleTheme.textSecondary : AppleTheme.accentText)
                            } else {
                                Image(systemName: "magnifyingglass")
                                    .font(AppIconFont.md(weight: .medium))
                                    .foregroundStyle(AppleTheme.textSecondary)
                            }

                            Text(displayLabel)
                                .font(AppFont.body(weight: isSelectedTabOnHome ? .regular : .medium))
                                .foregroundStyle(isSelectedTabOnHome ? AppleTheme.textSecondary : Color.primary.opacity(0.9))
                                .lineLimit(1)
                                .truncationMode(.tail)

                            if selectedMedia?.isHDR == true {
                                AppleHDRBadge()
                            }

                            if let rateText = selectedMedia?.formattedPlaybackRate {
                                AppleSpeedBadge(rateText: rateText)
                            }

                            if isPillHovered {
                                Text("⌘L")
                                    .font(AppFont.micro(weight: .medium, tabular: true))
                                    .foregroundStyle(AppleTheme.textSecondary)
                                    .padding(.horizontal, AppSpacing.xs)
                                    .padding(.vertical, AppSpacing.xxs)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(Color.primary.opacity(0.08))
                                    )
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: 32)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Search or Edit URL (⌘L)")

                    Button {
                        controller.toggleCommandPalette()
                    } label: {
                        Text("⌘K")
                            .font(AppFont.micro(weight: .semibold, tabular: true))
                            .foregroundStyle(isCommandPalettePillHovered ? Color.primary : AppleTheme.textSecondary)
                            .padding(.horizontal, AppSpacing.sm)
                            .padding(.vertical, 3)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.primary.opacity(isCommandPalettePillHovered ? 0.14 : 0.08))
                            )
                            .minHitTarget(24, shape: Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(controller.anyTabInFullscreen)
                    .onHover { isCommandPalettePillHovered = $0 }
                    .help("Command Palette & Search (⌘K)")
                }
            }
        }
        .padding(.leading, (omniboxState.isEditing || selectedSlot == nil) ? AppSpacing.lg : AppSpacing.sm)
        .padding(.trailing, omniboxState.isEditing ? AppSpacing.lg : AppSpacing.sm)
        .frame(height: 32)
        .frame(minWidth: minWidth, idealWidth: idealWidth, maxWidth: maxWidth)
        .appleGlass(
            in: Capsule(style: .continuous),
            tint: omniboxState.isEditing ? AppleTheme.accentText.opacity(0.08) : nil,
            interactive: true
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(
                    omniboxState.isEditing ? AppleTheme.accentText.opacity(0.65) : Color.clear,
                    lineWidth: omniboxState.isEditing ? 1.2 : 0
                )
        )
        .contentShape(Capsule(style: .continuous))
        .onHover { isPillHovered = $0 }
    }

    @ViewBuilder
    private var controlsMenu: some View {
        let activeRate = controller.nowPlayingStatus.playbackRate
        let hasVideo = controller.nowPlayingStatus.hasVideo

        Menu {
            Section("Window & Layout") {
                Button {
                    controller.toggleMultiview()
                } label: {
                    Label(
                        controller.isMultiviewActive ? "Exit Multiview" : "Enter Multiview (Up to 4 Streams)",
                        systemImage: controller.isMultiviewActive ? "rectangle" : "square.grid.2x2"
                    )
                }

                Button {
                    controller.openYouTubeTVInMultiview()
                } label: {
                    Label("Open YouTube TV in Multiview", systemImage: "tv")
                }
                .disabled(controller.isMultiviewActive && !controller.canAddMultiviewTile)

                Button {
                    controller.toggleCompactHeaderMode()
                } label: {
                    Label(
                        controller.isCompactHeaderActive ? "Expand Header Bars" : "Minimize Header to 1 Row",
                        systemImage: controller.isCompactHeaderActive ? "rectangle.expand.vertical" : "rectangle.compress.vertical"
                    )
                }
                .disabled(controller.hasLiveFullscreenTab)

                Button {
                    controller.toggleAlwaysOnTop()
                } label: {
                    Label(
                        controller.alwaysOnTop ? "Always on Top: On" : "Always on Top",
                        systemImage: controller.alwaysOnTop ? "pin.fill" : "pin"
                    )
                }

                Button {
                    controller.toggleTheaterMode()
                } label: {
                    Label("Toggle Theater Mode", systemImage: "rectangle.expand.vertical")
                }
            }

            Section("Viewing & Cast") {
                Button {
                    controller.togglePictureInPicture()
                } label: {
                    Label(
                        controller.nowPlayingStatus.isPiP ? "Exit Picture in Picture" : "Picture in Picture",
                        systemImage: controller.nowPlayingStatus.isPiP ? "pip.exit" : "pip.enter"
                    )
                }
                .disabled(!hasVideo)

                Button {
                    Task { @MainActor in
                        controller.openAirPlayPopover()
                    }
                } label: {
                    Label("AirPlay & TV Displays…", systemImage: "airplayvideo")
                }
                .disabled(controller.hasLiveFullscreenTab)

                Toggle(
                    "Auto Pop-Up Mini-Player on Leave",
                    isOn: Binding(
                        get: { controller.settings.autoMiniPlayerOnLeave },
                        set: { controller.settings.autoMiniPlayerOnLeave = $0 }
                    )
                )
            }

            Section("Companion & Tools") {
                Button {
                    controller.toggleLivePulseTicker()
                } label: {
                    Label(
                        controller.isLivePulseTickerRendered ? "Hide Live Pulse Ticker" : "Show Live Pulse Ticker",
                        systemImage: controller.isLivePulseTickerRendered ? "waveform.path.ecg.rectangle.fill" : "waveform.path.ecg.rectangle"
                    )
                }
                .disabled(controller.hasLiveFullscreenTab)

                Button {
                    controller.toggleLivePulseDrawer()
                } label: {
                    Label(
                        controller.settings.livePulseEnabled
                            ? (controller.isLivePulseDrawerVisible ? "Hide Live Pulse Drawer" : "Show Live Pulse Drawer")
                            : (controller.isLivePulseDrawerVisible ? "Hide Companion Drawer" : "Show Companion Drawer"),
                        systemImage: controller.settings.livePulseEnabled
                            ? (controller.isLivePulseDrawerVisible ? "sportscourt.fill" : "sportscourt")
                            : "sidebar.right"
                    )
                }
                .disabled(controller.hasLiveFullscreenTab)

                Button {
                    controller.toggleLiveChatDrawer()
                } label: {
                    Label(
                        controller.isLiveChatDrawerVisible ? "Hide Live Chat" : "Show Live Chat",
                        systemImage: controller.isLiveChatDrawerVisible ? "bubble.left.and.bubble.right.fill" : "bubble.left.and.bubble.right"
                    )
                }
                .disabled(controller.hasLiveFullscreenTab)

                Button {
                    controller.openCompanionDrawerNotes()
                } label: {
                    Label("Open Notes & Transcript", systemImage: "note.text")
                }
                .disabled(controller.hasLiveFullscreenTab)

                Button {
                    Task { @MainActor in
                        isTranscriptPopoverPresented = true
                    }
                } label: {
                    Label("Transcript…", systemImage: "captions.bubble")
                }
                .disabled(controller.hasLiveFullscreenTab || !hasVideo)

                Button {
                    Task { @MainActor in
                        isBookmarksPopoverPresented = true
                    }
                } label: {
                    Label("Timestamp Bookmarks…", systemImage: "bookmark")
                }
                .disabled(controller.hasLiveFullscreenTab)
            }

            Section("Playback") {
                Menu("Playback Speed") {
                    Button("Increase Speed (+0.1×)") {
                        controller.stepPlaybackRate(by: 0.1)
                    }
                    .disabled(!hasVideo)

                    Button("Decrease Speed (−0.1×)") {
                        controller.stepPlaybackRate(by: -0.1)
                    }
                    .disabled(!hasVideo)

                    Button("Reset Speed (1×)") {
                        controller.resetPlaybackRate()
                    }
                    .disabled(!hasVideo)

                    Divider()

                    ForEach([0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0], id: \.self) { rate in
                        let isCurrent = hasVideo && abs(activeRate - rate) < 0.02
                        Button {
                            controller.setPlaybackRate(rate)
                        } label: {
                            if isCurrent {
                                Label(MediaStatus.formatPlaybackRate(rate), systemImage: "checkmark")
                            } else {
                                Text(MediaStatus.formatPlaybackRate(rate))
                            }
                        }
                        .disabled(!hasVideo)
                    }
                }

                Menu("Precision Playback") {
                    Button("Set Loop Start (A)") { controller.setABLoopStart() }
                        .disabled(!hasVideo)
                    Button("Set Loop End (B)") { controller.setABLoopEnd() }
                        .disabled(!hasVideo)
                    Button(controller.activeABLoop.isEnabled ? "Disable A-B Loop" : "Enable A-B Loop") {
                        controller.toggleABLoop()
                    }
                    .disabled(!controller.activeABLoop.isComplete)
                    Button("Clear A-B Loop") { controller.clearABLoop() }
                        .disabled(controller.activeABLoop.startSeconds == nil && controller.activeABLoop.endSeconds == nil)

                    Divider()

                    Button("Step Frame Backward (−1f)") { controller.stepFrame(forward: false) }
                        .disabled(!hasVideo || !controller.canApplyAspectFill)
                    Button("Step Frame Forward (+1f)") { controller.stepFrame(forward: true) }
                        .disabled(!hasVideo || !controller.canApplyAspectFill)
                    Button(controller.isAspectFillActive ? "Disable 21:9 Aspect Fill" : "Enable 21:9 Aspect Fill") {
                        controller.toggleAspectFill()
                    }
                    .disabled(!hasVideo || !controller.canApplyAspectFill)

                    if let highlight = controller.currentHighlightSegment {
                        Divider()
                        Button("Jump to Highlight (\(MediaState.formatTime(highlight.start)))") {
                            controller.jumpToHighlight()
                        }
                    }
                }
            }

            Section("Appearance & Web Cleanup") {
                Menu("Appearance") {
                    ForEach(AppAppearance.allCases) { mode in
                        Button {
                            controller.setAppearance(mode)
                        } label: {
                            if controller.settings.appearance == mode {
                                Label(mode.title, systemImage: "checkmark")
                            } else {
                                Text(mode.title)
                            }
                        }
                    }
                }

                let calendarHolidayPalette = HolidayThemeCatalog.palette(for: controller.settings.calendarHolidayThemeID)
                Menu("Holiday Theme") {
                    Button {
                        controller.setHolidayThemeSelection(.auto)
                    } label: {
                        let autoTitle = "Auto (\(calendarHolidayPalette.shortName))"
                        if controller.settings.holidayThemeSelection == .auto {
                            Label(autoTitle, systemImage: "checkmark")
                        } else {
                            Text(autoTitle)
                        }
                    }

                    Divider()

                    ForEach(HolidayThemeSelection.allCases.filter { $0 != .auto }) { selection in
                        Button {
                            controller.setHolidayThemeSelection(selection)
                        } label: {
                            if controller.settings.holidayThemeSelection == selection {
                                Label(selection.title, systemImage: "checkmark")
                            } else {
                                Text(selection.title)
                            }
                        }
                    }

                    Divider()

                    Menu("Ambient Effects") {
                        ForEach(HolidayEffectsIntensity.allCases) { intensity in
                            Button {
                                controller.setHolidayEffectsIntensity(intensity)
                            } label: {
                                if controller.settings.holidayEffectsIntensity == intensity {
                                    Label(intensity.title, systemImage: "checkmark")
                                } else {
                                    Text(intensity.title)
                                }
                            }
                        }
                    }
                }

                Menu("Web Cleanup") {
                    Toggle(
                        "Hide YouTube Shorts",
                        isOn: Binding(
                            get: { controller.settings.hideShorts },
                            set: { controller.settings.hideShorts = $0 }
                        )
                    )
                    Toggle(
                        "Clean Web Chrome",
                        isOn: Binding(
                            get: { controller.settings.cleanWebChrome },
                            set: { controller.settings.cleanWebChrome = $0 }
                        )
                    )
                    Toggle(
                        "Video Only Service Players",
                        isOn: Binding(
                            get: { controller.settings.cleanBoxStreamingPlayers },
                            set: { controller.settings.cleanBoxStreamingPlayers = $0 }
                        )
                    )
                    Toggle(
                        "Hide Top Web Header",
                        isOn: Binding(
                            get: { controller.settings.hideWebHeader },
                            set: { controller.settings.hideWebHeader = $0 }
                        )
                    )
                }
            }

            Section("Share & Page") {
                Button(controller.isCurrentPagePinned ? "Unpin Page" : "Pin Page to Sidebar") {
                    controller.togglePinCurrentPage()
                }
                Button("Copy Video / Page Link") {
                    controller.copyCurrentURL()
                }
                Button("Copy Link at Current Time") {
                    controller.copyCurrentURLAtTime()
                }
                .disabled(!hasVideo)

                Menu("Share & Frame Capture") {
                    Button {
                        controller.copyVideoFrame()
                    } label: {
                        Label("Copy Video Frame", systemImage: "camera.viewfinder")
                    }
                    .disabled(!hasVideo)

                    Button {
                        controller.saveVideoFrame()
                    } label: {
                        Label("Save Video Frame…", systemImage: "square.and.arrow.down")
                    }
                    .disabled(!hasVideo)

                    Divider()

                    Button {
                        controller.shareCurrentURL()
                    } label: {
                        Label("Share Link…", systemImage: "square.and.arrow.up")
                    }
                    .disabled(controller.currentShareURL == nil)

                    Button {
                        controller.shareCurrentURLAtTime()
                    } label: {
                        Label("Share Link at Current Time…", systemImage: "clock.arrow.2.circlepath")
                    }
                    .disabled(controller.currentTimestampedShareURL == nil)
                }

                Divider()

                Button("Find on Page…") {
                    controller.presentFindBar()
                }
                .disabled(isSelectedTabPoppedOut)

                Button("Open in Default Browser") {
                    controller.openCurrentInDefaultBrowser()
                }
                Button("Open Copied YouTube URL") {
                    controller.openURLFromClipboard()
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(AppIconFont.toolbar)
                .foregroundStyle(isControlsMenuHovered ? Color.primary : Color.primary.opacity(0.80))
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(isControlsMenuHovered ? Color.primary.opacity(0.09) : .clear)
                )
                .contentShape(Circle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .tint(.primary)
        .frame(width: 28, height: 28)
        .onHover { isControlsMenuHovered = $0 }
        .help("Controls, Share & Page Actions")
    }

    @ViewBuilder
    private func poppedOutPlaceholder(for tab: BrowserTab) -> some View {
        GlassRecoveryCard(
            systemImage: tab.mediaStatus.isPlaying ? "pip.fill" : "pause.circle.fill",
            title: controller.effectiveTitle(for: tab),
            message: tab.mediaStatus.isPlaying ? "Playing in Floating Mini-Player" : "Paused in Floating Mini-Player",
            messageLineLimit: 2,
            primaryAction: GlassRecoveryAction(
                "Return Video Here",
                systemImage: "arrow.down.right.and.arrow.up.left"
            ) {
                controller.dockMiniPlayer(selectTab: true, focusMain: true)
            },
            secondaryActions: [
                GlassRecoveryAction(
                    tab.mediaStatus.isPlaying ? "Pause" : "Play",
                    systemImage: tab.mediaStatus.isPlaying ? "pause.fill" : "play.fill"
                ) {
                    controller.togglePlayPause()
                },
                GlassRecoveryAction("Browse Home") {
                    controller.createTab(url: controller.settings.startupDestination.url, select: true)
                }
            ]
        )
    }

    @ViewBuilder
    private var poppedOutMultiviewPlaceholder: some View {
        let tabs = controller.multiviewTabs
        GlassRecoveryCard(
            systemImage: "pip.fill",
            title: "Multiview Grid in Floating Mini-Player",
            message: "\(tabs.count) streams active (\(controller.multiviewLayoutMode.title)) · Click a stream to switch audio",
            primaryAction: GlassRecoveryAction(
                "Return Grid Here",
                systemImage: "arrow.down.right.and.arrow.up.left"
            ) {
                controller.dockMiniPlayer(selectTab: true, focusMain: true)
            },
            secondaryActions: [
                GlassRecoveryAction("Mute All", systemImage: "speaker.slash.fill") {
                    controller.muteAllMultiviewTiles()
                },
                GlassRecoveryAction("Exit Multiview") {
                    controller.dockMiniPlayer(selectTab: true, focusMain: true)
                    controller.exitMultiview()
                }
            ]
        ) {
            if !tabs.isEmpty {
                HStack(spacing: AppSpacing.sm) {
                    ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                        let isAudio = controller.multiviewAudioTabID == tab.id && !tab.mediaStatus.isMuted
                        Button {
                            controller.focusMultiviewAudio(tabID: tab.id, showFeedback: false)
                        } label: {
                            HStack(spacing: AppSpacing.xs) {
                                Text("\(index + 1)")
                                    .font(AppFont.micro(weight: .bold, tabular: true))
                                Image(systemName: isAudio ? "waveform" : "speaker.slash.fill")
                                    .font(AppIconFont.xs(weight: .semibold))
                                Text(controller.effectiveTitle(for: tab))
                                    .font(AppFont.caption(weight: .medium))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(isAudio ? .white : Color.primary.opacity(0.86))
                            .padding(.horizontal, AppSpacing.md)
                            .padding(.vertical, AppSpacing.xs)
                            .minHitTarget(24, shape: Capsule(style: .continuous))
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isAudio ? AppleTheme.accentFill : Color.primary.opacity(0.08))
                            )
                            .frame(maxWidth: 160)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var transcriptPopoverContent: some View {
        let tab = controller.selectedTab
        let title = tab.map { controller.effectiveTitle(for: $0) } ?? "YouTube"
        let videoID = tab.flatMap { YouTubeURLRouter.extractVideoID(from: $0.url) } ?? ""
        let noteMarkdown = videoID.isEmpty ? "" : (controller.noteEntry(forVideoID: videoID)?.markdown ?? "")
        let currentTime = tab?.timeline.currentTime ?? controller.activeTimeline?.currentTime ?? 0
        TranscriptPopoverView(
            transcript: controller.currentTranscript,
            isLoading: controller.isFetchingTranscript,
            currentTime: currentTime,
            onRefresh: {
                Task { @MainActor in
                    _ = await controller.fetchCurrentTabTranscript()
                }
            },
            onSeek: { seconds in
                controller.seek(to: seconds)
            },
            videoTitle: title,
            videoID: videoID,
            urlString: tab?.url.absoluteString,
            bookmarks: controller.settings.videoBookmarks,
            chapters: controller.activeChapters,
            noteMarkdown: noteMarkdown,
            onBookmarkCue: { cue in
                controller.addBookmark(
                    title: title,
                    urlString: tab?.url.absoluteString ?? "https://www.youtube.com/watch?v=\(videoID)",
                    videoID: videoID.isEmpty ? nil : videoID,
                    channel: tab?.mediaStatus.channel ?? "",
                    note: cue.text,
                    timestampSeconds: cue.startSeconds
                )
            }
        )
        .onAppear {
            let currentVideoID = tab.flatMap { YouTubeURLRouter.extractVideoID(from: $0.url) }
            if controller.currentTranscript == nil || controller.currentTranscript?.videoID != currentVideoID {
                Task { @MainActor in
                    _ = await controller.fetchCurrentTabTranscript()
                }
            }
        }
    }

    @ViewBuilder
    private var bookmarksPopoverContent: some View {
        let tab = controller.selectedTab
        let title = tab.map { controller.effectiveTitle(for: $0) } ?? "YouTube"
        let videoID = tab.flatMap { YouTubeURLRouter.extractVideoID(from: $0.url) } ?? ""
        let noteMarkdown = videoID.isEmpty ? "" : (controller.noteEntry(forVideoID: videoID)?.markdown ?? "")
        let currentTime = tab?.timeline.currentTime ?? controller.activeTimeline?.currentTime ?? 0
        let hasVideo = controller.nowPlayingStatus.hasVideo
        BookmarksPopoverView(
            bookmarks: controller.settings.videoBookmarks,
            currentVideoTitle: title,
            currentTime: currentTime,
            hasVideo: hasVideo,
            onAddBookmark: { note in
                _ = controller.addCurrentTimestampBookmark(note: note)
            },
            onJump: { bookmark in
                controller.jumpToBookmark(bookmark)
                isBookmarksPopoverPresented = false
            },
            onDelete: { id in
                controller.removeVideoBookmark(id: id)
            },
            currentVideoID: videoID,
            currentURLString: tab?.url.absoluteString,
            transcript: controller.currentTranscript,
            chapters: controller.activeChapters,
            noteMarkdown: noteMarkdown
        )
    }

    private func activateOmniboxForSearch(clearInput: Bool) {
        let wasAlreadyEditing = omniboxState.isEditing
        omniboxState.beginEditing(clearInput: clearInput)
        if clearInput {
            controller.omniboxText = ""
        } else {
            controller.syncOmniboxToSelectedTab()
        }
        if wasAlreadyEditing {
            DispatchQueue.main.async {
                guard omniboxState.isEditing else { return }
                isOmniboxFieldFocused = true
                let shouldSelectAll = omniboxState.fieldDidGainFocus()
                if shouldSelectAll,
                   isOmniboxFieldFocused,
                   controller.mainWindow?.firstResponder is NSTextView {
                    NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
                }
            }
        }
    }

    private func handleOmniboxFieldFocusChange(_ isFocused: Bool) {
        if isFocused {
            let shouldSelectAll = omniboxState.fieldDidGainFocus()
            if shouldSelectAll {
                DispatchQueue.main.async {
                    if isOmniboxFieldFocused,
                       omniboxState.isEditing,
                       controller.mainWindow?.firstResponder is NSTextView {
                        NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
                    }
                }
            }
        } else {
            switch omniboxState.fieldDidLoseFocus() {
            case .ignore:
                break
            case .refocusField:
                DispatchQueue.main.async {
                    if omniboxState.isEditing {
                        isOmniboxFieldFocused = true
                    }
                }
            case .collapseAndSync:
                controller.syncOmniboxToSelectedTab()
            }
        }
    }
}

/// Strictly middle-click-only detector for compact inline header tab pills.
private final class CompactTabMiddleClickNSView: NSView {
    var onMiddleClick: (() -> Void)?

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let eventType = NSApp.currentEvent?.type,
              eventType == .otherMouseDown || eventType == .otherMouseUp else {
            return nil
        }
        return super.hitTest(point)
    }

    override func otherMouseDown(with event: NSEvent) {
        if event.buttonNumber == 2 {
            return
        }
        super.otherMouseDown(with: event)
    }

    override func otherMouseUp(with event: NSEvent) {
        if event.buttonNumber == 2 {
            onMiddleClick?()
            return
        }
        super.otherMouseUp(with: event)
    }
}

private struct CompactTabMiddleClickDetector: NSViewRepresentable {
    let onMiddleClick: () -> Void

    func makeNSView(context: Context) -> CompactTabMiddleClickNSView {
        let view = CompactTabMiddleClickNSView(frame: .zero)
        view.onMiddleClick = onMiddleClick
        return view
    }

    func updateNSView(_ nsView: CompactTabMiddleClickNSView, context: Context) {
        nsView.onMiddleClick = onMiddleClick
    }
}

/// Popover listing all open tabs when narrow Split Screen collapses inline tabs or when Multiview hides the tab strip.
struct CompactTabsPopoverView: View {
    @Bindable var controller: AppController
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.sm) {
                Text("Open Tabs")
                    .font(AppFont.body(weight: .semibold))
                Spacer()
                Text("\(controller.tabs.count)")
                    .font(AppFont.caption(weight: .semibold, tabular: true))
                    .foregroundStyle(AppleTheme.textSecondary)
                    .padding(.horizontal, AppSpacing.sm)
                    .padding(.vertical, AppSpacing.xxs)
                    .background(Color.primary.opacity(0.07), in: Capsule(style: .continuous))
            }

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: AppSpacing.xs) {
                    ForEach(controller.tabs) { tab in
                        let isSelected = tab.id == controller.selectedTabID
                        let multiviewSlot = controller.multiviewSlotNumber(for: tab.id)
                        let isMultiviewAudio = controller.isMultiviewActive && controller.multiviewAudioTab?.id == tab.id
                        let hasMediaControls = !controller.isTabPoppedOut(tab.id)
                            && tab.mediaStatus.hasVideo
                            && (tab.mediaStatus.isPlaying || tab.mediaStatus.isMuted)

                        HStack(spacing: AppSpacing.sm) {
                            Button {
                                controller.selectTab(id: tab.id)
                                onDismiss()
                            } label: {
                                HStack(spacing: AppSpacing.sm) {
                                    if let multiviewSlot {
                                        Text("\(multiviewSlot)")
                                            .font(AppFont.micro(weight: .bold, tabular: true))
                                            .foregroundStyle(isMultiviewAudio ? .white : .primary)
                                            .frame(width: 16, height: 16)
                                            .background(
                                                Circle()
                                                    .fill(isMultiviewAudio ? AppleTheme.accentFill : Color.primary.opacity(0.12))
                                            )
                                    } else {
                                        Image(systemName: tabIconName(for: tab))
                                            .font(AppIconFont.sm(weight: .medium))
                                            .foregroundStyle(tabIconColor(for: tab))
                                            .frame(width: 16, alignment: .center)
                                    }

                                    Text(controller.effectiveTitle(for: tab))
                                        .font(AppFont.callout(weight: isSelected ? .semibold : .regular))
                                        .foregroundStyle(tab.isSleeping ? AppleTheme.textMuted : .primary)
                                        .lineLimit(1)
                                        .truncationMode(.tail)

                                    Spacer(minLength: AppSpacing.xs)

                                    if isSelected {
                                        Image(systemName: "checkmark")
                                            .font(AppIconFont.xs(weight: .semibold))
                                            .foregroundStyle(AppleTheme.accentText)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .minHitTarget(24, shape: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                            }
                            .buttonStyle(.plain)

                            if hasMediaControls {
                                Button {
                                    controller.toggleMute(tabID: tab.id)
                                } label: {
                                    Image(systemName: tab.mediaStatus.isMuted ? "speaker.slash.fill" : "waveform")
                                        .font(AppIconFont.xs(weight: .semibold))
                                        .foregroundStyle(tab.mediaStatus.isMuted ? AppleTheme.textSecondary : AppleTheme.accentText)
                                        .minHitTarget(24, shape: Circle())
                                }
                                .buttonStyle(.plain)
                                .help(tab.mediaStatus.isMuted ? "Unmute Tab" : "Mute Tab")
                            }

                            if controller.tabs.count > 1 {
                                Button {
                                    controller.closeTab(id: tab.id)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(AppIconFont.xs(weight: .bold))
                                        .foregroundStyle(AppleTheme.textSecondary)
                                        .minHitTarget(24, shape: Circle())
                                }
                                .buttonStyle(.plain)
                                .help("Close Tab (⌘W)")
                            }
                        }
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, AppSpacing.xxs)
                        .background(
                            RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous)
                                .fill(isSelected ? AppleTheme.accentText.opacity(0.12) : Color.clear)
                        )
                    }
                }
            }
            .frame(maxHeight: 340)
        }
        .padding(AppSpacing.lg)
        .frame(width: 300)
    }

    private func tabIconName(for tab: BrowserTab) -> String {
        if controller.isTabPoppedOut(tab.id) {
            return "pip.fill"
        }
        if tab.mediaStatus.hasVideo && (tab.mediaStatus.isPlaying || tab.mediaStatus.isMuted) {
            return tab.mediaStatus.isMuted ? "speaker.slash.fill" : "waveform"
        }
        if tab.isSleeping {
            return "moon.zzz"
        }
        return tab.isCompanionTab ? "globe" : "play.rectangle"
    }

    private func tabIconColor(for tab: BrowserTab) -> Color {
        if controller.isTabPoppedOut(tab.id) {
            return AppleTheme.accentText
        }
        if tab.mediaStatus.hasVideo && tab.mediaStatus.isPlaying && !tab.mediaStatus.isMuted {
            return AppleTheme.accentText
        }
        if tab.isSleeping {
            return AppleTheme.textMuted
        }
        return AppleTheme.textSecondary
    }
}

/// Compact Liquid Glass Multiview controls popover used when Compact Single-Row Header hides `MultiviewControlBar`.
private struct MultiviewCompactControlsPopover: View {
    @Bindable var controller: AppController
    let onDismiss: () -> Void

    @State private var presetName: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "square.grid.2x2.fill")
                    .font(AppIconFont.sm(weight: .semibold))
                    .foregroundStyle(AppleTheme.accentText)
                Text("Multiview Controls")
                    .font(AppFont.body(weight: .semibold))
                Spacer()
                Text("\(controller.multiviewTabs.count) / 4")
                    .font(AppFont.caption(weight: .semibold, tabular: true))
                    .foregroundStyle(AppleTheme.textSecondary)
                    .padding(.horizontal, AppSpacing.sm)
                    .padding(.vertical, AppSpacing.xxs)
                    .background(Color.primary.opacity(0.07), in: Capsule(style: .continuous))
            }

            // Grid / Spotlight / Stacked mode selector (⌘⌥G)
            HStack(spacing: AppSpacing.xxs) {
                ForEach(MultiviewLayoutMode.allCases) { mode in
                    let isSelected = controller.multiviewLayoutMode == mode
                    Button {
                        controller.setMultiviewLayoutMode(mode)
                    } label: {
                        HStack(spacing: AppSpacing.xs) {
                            Image(systemName: mode.systemImage)
                                .font(AppIconFont.sm(weight: .semibold))
                            Text(mode.title)
                                .font(AppFont.caption(weight: isSelected ? .semibold : .medium))
                        }
                        .foregroundStyle(isSelected ? AppleTheme.accentText : Color.primary.opacity(0.84))
                        .frame(maxWidth: .infinity)
                        .minHitTarget(28, shape: Capsule(style: .continuous))
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? AppleTheme.accentText.opacity(0.16) : .clear)
                        )
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Multiview \(mode.title) Layout (⌘⌥G)")
                }
            }
            .padding(AppSpacing.xxs)
            .background(Color.primary.opacity(0.06), in: Capsule(style: .continuous))

            // Solo / Back to Grid toggle (⌘⌥Z)
            Button {
                if controller.isMultiviewSoloActive {
                    controller.exitMultiviewSolo()
                } else {
                    controller.toggleMultiviewSolo()
                }
                onDismiss()
            } label: {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: controller.isMultiviewSoloActive ? "square.grid.2x2" : "arrow.up.left.and.arrow.down.right")
                        .font(AppIconFont.sm(weight: .semibold))
                        .foregroundStyle(AppleTheme.accentText)
                        .frame(width: 18, alignment: .center)
                    Text(controller.isMultiviewSoloActive ? "Back to Multiview Grid" : "Solo Focused Tile")
                        .font(AppFont.callout(weight: .medium))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text("⌘⌥Z")
                        .font(AppFont.micro(weight: .medium, tabular: true))
                        .foregroundStyle(AppleTheme.textSecondary)
                }
                .padding(.horizontal, AppSpacing.sm)
                .minHitTarget(28, shape: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
            }
            .buttonStyle(.plain)

            Divider()

            // Save Layout Preset inline quick field & button
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text("Save Layout Preset")
                    .font(AppFont.caption(weight: .semibold))
                    .foregroundStyle(AppleTheme.textSecondary)

                HStack(spacing: AppSpacing.sm) {
                    TextField("e.g. Sunday Quad", text: $presetName)
                        .textFieldStyle(.roundedBorder)
                        .font(AppFont.body)
                        .onSubmit {
                            savePreset()
                        }

                    Button {
                        savePreset()
                    } label: {
                        Text("Save")
                            .font(AppFont.callout(weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, AppSpacing.md)
                            .minHitTarget(24, shape: RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
                            .background(AppleTheme.accentFill, in: RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()

            // Watch-Along Background Ducking Mix (Off / 15% / 25% / 40%)
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                let duckOn = controller.settings.multiviewAudioDuckingEnabled
                let duckPercent = controller.settings.multiviewDuckVolumePercent
                HStack {
                    Text("Watch-Along Audio Mix")
                        .font(AppFont.caption(weight: .semibold))
                        .foregroundStyle(AppleTheme.textSecondary)
                    Spacer()
                    Text(duckOn ? "Duck \(duckPercent)%" : "Muted")
                        .font(AppFont.micro(weight: .semibold, tabular: true))
                        .foregroundStyle(duckOn ? AppleTheme.accentText : AppleTheme.textSecondary)
                }

                HStack(spacing: AppSpacing.xxs) {
                    compactDuckOptionButton(title: "Off", isSelected: !duckOn) {
                        controller.setMultiviewAudioDucking(enabled: false)
                    }
                    ForEach(MultiviewAudioMixer.duckVolumePresets, id: \.self) { preset in
                        compactDuckOptionButton(title: "\(preset)%", isSelected: duckOn && duckPercent == preset) {
                            controller.setMultiviewAudioDucking(enabled: true, volumePercent: preset)
                        }
                    }
                }
                .padding(AppSpacing.xxs)
                .background(Color.primary.opacity(0.06), in: Capsule(style: .continuous))
            }

            Divider()

            // Mute All, Reset Mixer & Exit to Single View
            VStack(spacing: AppSpacing.xs) {
                if controller.hasCustomMultiviewMix {
                    Button {
                        controller.resetMultiviewMixer()
                        onDismiss()
                    } label: {
                        HStack(spacing: AppSpacing.sm) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(AppIconFont.sm(weight: .semibold))
                                .foregroundStyle(AppleTheme.accentText)
                                .frame(width: 18, alignment: .center)
                            Text("Reset Audio Mixer")
                                .font(AppFont.callout(weight: .medium))
                                .foregroundStyle(.primary)
                            Spacer()
                        }
                        .padding(.horizontal, AppSpacing.sm)
                        .minHitTarget(28, shape: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    controller.muteAllMultiviewTiles()
                    onDismiss()
                } label: {
                    HStack(spacing: AppSpacing.sm) {
                        Image(systemName: "speaker.slash.fill")
                            .font(AppIconFont.sm(weight: .semibold))
                            .foregroundStyle(AppleTheme.textSecondary)
                            .frame(width: 18, alignment: .center)
                        Text("Mute All Streams")
                            .font(AppFont.callout(weight: .medium))
                            .foregroundStyle(.primary)
                        Spacer()
                    }
                    .padding(.horizontal, AppSpacing.sm)
                    .minHitTarget(28, shape: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    onDismiss()
                    controller.exitMultiview()
                } label: {
                    HStack(spacing: AppSpacing.sm) {
                        Image(systemName: "rectangle")
                            .font(AppIconFont.sm(weight: .semibold))
                            .foregroundStyle(AppleTheme.accentText)
                            .frame(width: 18, alignment: .center)
                        Text("Exit to Single View")
                            .font(AppFont.callout(weight: .semibold))
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("⌘⇧G")
                            .font(AppFont.micro(weight: .medium, tabular: true))
                            .foregroundStyle(AppleTheme.textSecondary)
                    }
                    .padding(.horizontal, AppSpacing.sm)
                    .minHitTarget(28, shape: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(AppSpacing.lg)
        .frame(width: 300)
        .onAppear {
            if presetName.isEmpty {
                let count = controller.multiviewTabs.count
                presetName = count == 4 ? "Quad-Box Preset" : "\(count)-Stream Multiview"
            }
        }
    }

    private func savePreset() {
        controller.saveCurrentMultiviewAsPreset(name: presetName)
        onDismiss()
    }

    @ViewBuilder
    private func compactDuckOptionButton(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.caption(weight: isSelected ? .semibold : .medium, tabular: true))
                .foregroundStyle(isSelected ? AppleTheme.accentText : Color.primary.opacity(0.84))
                .frame(maxWidth: .infinity)
                .minHitTarget(26, shape: Capsule(style: .continuous))
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? AppleTheme.accentText.opacity(0.16) : .clear)
                )
                .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
