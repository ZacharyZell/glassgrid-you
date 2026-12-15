import AppKit
import Foundation
import Observation
import SwiftUI
import YouTubeMacCore

/// Persistent user preferences for distraction-free behavior, playback quality-of-life, windowing, and pinned destinations.
@MainActor
@Observable
public final class AppSettings {
    private enum Keys {
        static let hideShorts = "ytmac.hideShorts"
        static let redirectShortsToWatch = "ytmac.redirectShortsToWatch"
        static let cleanWebChrome = "ytmac.cleanWebChrome"
        static let hideWebHeader = "ytmac.hideWebHeader"
        static let autoTheaterMode = "ytmac.autoTheaterMode"
        static let hideEndScreens = "ytmac.hideEndScreens"
        static let hideWatchRecommendations = "ytmac.hideWatchRecommendations"
        static let hideComments = "ytmac.hideComments"
        static let hideHomeFeed = "ytmac.hideHomeFeed"
        static let disableAmbientMode = "ytmac.disableAmbientMode"
        static let autoDismissContinueWatching = "ytmac.autoDismissContinueWatching"
        static let preferOriginalAudio = "ytmac.preferOriginalAudio"
        static let preferredQuality = "ytmac.preferredQuality"
        static let defaultPlaybackRate = "ytmac.defaultPlaybackRate"
        static let sponsorBlockEnabled = "ytmac.sponsorBlockEnabled"
        static let sponsorBlockCategories = "ytmac.sponsorBlockCategories"
        static let deArrowEnabled = "ytmac.deArrowEnabled"
        static let deArrowThumbnailsEnabled = "ytmac.deArrowThumbnailsEnabled"
        static let singleViewAutoPauseEnabled = "ytmac.singleViewAutoPauseEnabled"
        static let contentFilterConfig = "ytmac.contentFilterConfig"
        static let videoBookmarks = "ytmac.videoBookmarks"
        static let globalHotkeysEnabled = "ytmac.globalHotkeysEnabled"
        static let globalHotKeyBindings = "ytmac.globalHotKeyBindings"
        static let notchMediaHUDEnabled = "ytmac.notchMediaHUDEnabled"
        static let openExternalLinksInBrowser = "ytmac.openExternalLinksInBrowser"
        static let alwaysShowTabBar = "ytmac.alwaysShowTabBar"
        static let miniPlayerAllSpaces = "ytmac.miniPlayerAllSpaces"
        static let autoMiniPlayerOnLeave = "ytmac.autoMiniPlayerOnLeave"
        static let showMenuBarControls = "ytmac.showMenuBarControls"
        static let isSidebarVisible = "ytmac.isSidebarVisible"
        static let compactHeaderMode = "ytmac.compactHeaderMode"
        static let showHomeShelf = "ytmac.showHomeShelf"
        static let savedMiniPlayerFrame = "ytmac.savedMiniPlayerFrame"
        static let savedMiniPlayerGridFrame = "ytmac.savedMiniPlayerGridFrame"
        static let cleanBoxStreamingPlayers = "ytmac.cleanBoxStreamingPlayers"
        static let startupDestination = "ytmac.startupDestination"
        static let appearance = "ytmac.appearance"
        static let holidayThemeSelection = "ytmac.holidayThemeSelection"
        static let holidayEffectsIntensity = "ytmac.holidayEffectsIntensity"
        static let pinnedItems = "ytmac.pinnedItems"
        static let pinnedFolders = "ytmac.pinnedFolders"
        static let continueWatching = "ytmac.continueWatching"
        static let watchedChannels = "ytmac.watchedChannels"
        static let restoreTabsOnLaunch = "ytmac.restoreTabsOnLaunch"
        static let autoPauseOnSystemEvents = "ytmac.autoPauseOnSystemEvents"
        static let savedSession = "ytmac.savedSession"
        static let searchAutocompleteEnabled = "ytmac.searchAutocompleteEnabled"
        static let savedMultiviewPresets = "ytmac.savedMultiviewPresets"
        static let multiviewQualityCeiling = "ytmac.multiviewQualityCeiling"
        static let multiviewAudioDuckingEnabled = "ytmac.multiviewAudioDuckingEnabled"
        static let multiviewDuckVolumePercent = "ytmac.multiviewDuckVolumePercent"
        static let automaticallyChecksForUpdates = "ytmac.automaticallyChecksForUpdates"
        static let hasCompletedStreamingOnboarding = "ytmac.hasCompletedStreamingOnboarding"
        static let enabledStreamingServiceIDs = "ytmac.enabledStreamingServiceIDs"
        static let signedInStreamingServiceIDs = "ytmac.signedInStreamingServiceIDs"
        static let miniPlayerOpacity = "ytmac.miniPlayerOpacity"
        static let miniPlayerPeekAwayEnabled = "ytmac.miniPlayerPeekAwayEnabled"
        static let miniPlayerNightDimmerLevel = "ytmac.miniPlayerNightDimmerLevel"
        static let agentControlEnabled = "ytmac.agentControlEnabled"
        static let agentPermissionLevel = "ytmac.agentPermissionLevel"
        static let agentShowHUDToasts = "ytmac.agentShowHUDToasts"
        static let allowURLSchemeActions = "ytmac.allowURLSchemeActions"
        static let agentHTTPServerEnabled = "ytmac.agentHTTPServerEnabled"
        static let agentHTTPPort = "ytmac.agentHTTPPort"
        static let livePulseEnabled = "ytmac.livePulse.enabled"
        static let livePulseShowTicker = "ytmac.livePulse.showTicker"
        static let livePulseShowDrawer = "ytmac.livePulse.showDrawer"
        static let livePulseDrawerWidth = "ytmac.livePulse.drawerWidth"
        static let livePulseSpoilerDelay = "ytmac.livePulse.spoilerDelay"
        static let livePulseEnabledLeagues = "ytmac.livePulse.enabledLeagues"
        static let livePulseLeaguePriority = "ytmac.livePulse.leaguePriority"
        static let livePulseStreamFocusOnly = "ytmac.livePulse.streamFocusOnly"
        static let livePulseShowMarkets = "ytmac.livePulse.showMarkets"
        static let livePulseSleeperUsername = "ytmac.livePulse.sleeperUsername"
        static let livePulseFantasyLeagues = "ytmac.livePulse.fantasyLeagues"
        static let livePulseMenuBarPin = "ytmac.livePulse.menuBarPin"
        static let livePulseScoringFlashes = "ytmac.livePulse.scoringFlashes"
        static let rydEnabled = "ytmac.rydEnabled"
        static let videoAspectFillEnabled = "ytmac.videoAspectFillEnabled"
        static let livePulseMaskScores = "ytmac.livePulse.maskScores"
        static let channelInboxHideWatched = "ytmac.channelInbox.hideWatched"
        static let channelInboxFilter = "ytmac.channelInbox.filter"
        static let watchQueue = "ytmac.watchQueue"
        static let watchedInboxVideoIDs = "ytmac.watchedInboxVideoIDs"
        static let videoNotesByVideoID = "ytmac.videoNotesByVideoID"
        static let savedWorkspaces = "ytmac.savedWorkspaces"
        static let smartAudioFocusEnabled = "ytmac.smartAudioFocusEnabled"
        static let channelSurfHistory = "ytmac.channelSurfHistory"
        static let streamingProfiles = "ytmac.streamingProfiles"
        static let gameReminders = "ytmac.gameReminders"
        static let liveChatDrawerWidth = "ytmac.liveChatDrawerWidth"
        static let useNativeHomeScreen = "ytmac.useNativeHomeScreen"
        static let allowStreamingLocationServices = "ytmac.allowStreamingLocationServices"
        static let capturedSubscriptionFeedItemsByProfile = "ytmac.capturedSubscriptionFeedItemsByProfile"
    }

    @ObservationIgnored
    private let defaults: UserDefaults

    @ObservationIgnored
    var onWebConfigDidChange: (() -> Void)?

    @ObservationIgnored
    var onWindowPreferencesDidChange: (() -> Void)?

    @ObservationIgnored
    var onAppearanceDidChange: (() -> Void)?

    @ObservationIgnored
    var onHolidayThemeDidChange: (() -> Void)?

    @ObservationIgnored
    var onSponsorBlockSettingDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    var onSponsorBlockCategoriesDidChange: (() -> Void)?

    @ObservationIgnored
    var onDeArrowSettingDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    var onDeArrowThumbnailsSettingDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    var onGlobalHotkeysSettingDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    var onNotchMediaHUDSettingDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    var onSystemPlaybackGuardSettingDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    var onMultiviewAudioDuckingDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    var onMiniPlayerOpacityDidChange: ((Double) -> Void)?

    @ObservationIgnored
    var onMiniPlayerPeekAwaySettingDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    var onMiniPlayerNightDimmerSettingDidChange: ((Double) -> Void)?

    @ObservationIgnored
    var onAgentSettingsDidChange: (() -> Void)?

    @ObservationIgnored
    var onShortcutsParametersDidChange: (() -> Void)?

    @ObservationIgnored
    public var onLivePulseSettingsDidChange: (() -> Void)?

    @ObservationIgnored
    public var onRYDSettingDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    public var onVideoAspectFillSettingDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    var onCompactHeaderModeDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    var onNativeHomeScreenSettingDidChange: ((Bool) -> Void)?

    @ObservationIgnored
    var onGameRemindersDidChange: (() -> Void)?

    @ObservationIgnored
    var onStreamingProfilesDidChange: (() -> Void)?

    public var hideShorts: Bool {
        didSet {
            guard hideShorts != oldValue else { return }
            defaults.set(hideShorts, forKey: Keys.hideShorts)
            onWebConfigDidChange?()
        }
    }

    public var redirectShortsToWatch: Bool {
        didSet {
            guard redirectShortsToWatch != oldValue else { return }
            defaults.set(redirectShortsToWatch, forKey: Keys.redirectShortsToWatch)
            onWebConfigDidChange?()
        }
    }

    public var cleanWebChrome: Bool {
        didSet {
            guard cleanWebChrome != oldValue else { return }
            defaults.set(cleanWebChrome, forKey: Keys.cleanWebChrome)
            onWebConfigDidChange?()
        }
    }

    public var cleanBoxStreamingPlayers: Bool {
        didSet {
            guard cleanBoxStreamingPlayers != oldValue else { return }
            defaults.set(cleanBoxStreamingPlayers, forKey: Keys.cleanBoxStreamingPlayers)
            onWebConfigDidChange?()
        }
    }

    public var hideWebHeader: Bool {
        didSet {
            guard hideWebHeader != oldValue else { return }
            defaults.set(hideWebHeader, forKey: Keys.hideWebHeader)
            onWebConfigDidChange?()
        }
    }

    public var autoTheaterMode: Bool {
        didSet {
            guard autoTheaterMode != oldValue else { return }
            defaults.set(autoTheaterMode, forKey: Keys.autoTheaterMode)
            onWebConfigDidChange?()
        }
    }

    public var hideEndScreens: Bool {
        didSet {
            guard hideEndScreens != oldValue else { return }
            defaults.set(hideEndScreens, forKey: Keys.hideEndScreens)
            onWebConfigDidChange?()
        }
    }

    public var hideWatchRecommendations: Bool {
        didSet {
            guard hideWatchRecommendations != oldValue else { return }
            defaults.set(hideWatchRecommendations, forKey: Keys.hideWatchRecommendations)
            onWebConfigDidChange?()
        }
    }

    public var hideComments: Bool {
        didSet {
            guard hideComments != oldValue else { return }
            defaults.set(hideComments, forKey: Keys.hideComments)
            onWebConfigDidChange?()
        }
    }

    public var hideHomeFeed: Bool {
        didSet {
            guard hideHomeFeed != oldValue else { return }
            defaults.set(hideHomeFeed, forKey: Keys.hideHomeFeed)
            onWebConfigDidChange?()
        }
    }

    public var disableAmbientMode: Bool {
        didSet {
            guard disableAmbientMode != oldValue else { return }
            defaults.set(disableAmbientMode, forKey: Keys.disableAmbientMode)
            onWebConfigDidChange?()
        }
    }

    public var autoDismissContinueWatching: Bool {
        didSet {
            guard autoDismissContinueWatching != oldValue else { return }
            defaults.set(autoDismissContinueWatching, forKey: Keys.autoDismissContinueWatching)
            onWebConfigDidChange?()
        }
    }

    public var preferOriginalAudio: Bool {
        didSet {
            guard preferOriginalAudio != oldValue else { return }
            defaults.set(preferOriginalAudio, forKey: Keys.preferOriginalAudio)
            onWebConfigDidChange?()
        }
    }

    public var preferredQuality: PreferredVideoQuality {
        didSet {
            guard preferredQuality != oldValue else { return }
            defaults.set(preferredQuality.rawValue, forKey: Keys.preferredQuality)
            onWebConfigDidChange?()
        }
    }

    public var defaultPlaybackRate: Double {
        didSet {
            guard abs(defaultPlaybackRate - oldValue) >= 0.001 else { return }
            defaults.set(defaultPlaybackRate, forKey: Keys.defaultPlaybackRate)
            onWebConfigDidChange?()
        }
    }

    public var sponsorBlockEnabled: Bool {
        didSet {
            guard sponsorBlockEnabled != oldValue else { return }
            defaults.set(sponsorBlockEnabled, forKey: Keys.sponsorBlockEnabled)
            onWebConfigDidChange?()
            onSponsorBlockSettingDidChange?(sponsorBlockEnabled)
        }
    }

    public var sponsorBlockCategories: Set<String> {
        didSet {
            let validSet = Set(SponsorSegmentCategory.allCases.map(\.rawValue))
            let normalized = Set(
                sponsorBlockCategories
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                    .filter { validSet.contains($0) }
            )
            let resolved = normalized.isEmpty ? SponsorSegmentCategory.defaultCategorySet : normalized
            if sponsorBlockCategories != resolved {
                sponsorBlockCategories = resolved
                return
            }
            guard sponsorBlockCategories != oldValue else { return }
            defaults.set(resolved.sorted(), forKey: Keys.sponsorBlockCategories)
            onSponsorBlockCategoriesDidChange?()
        }
    }

    public var sponsorBlockCategoryEnums: [SponsorSegmentCategory] {
        get {
            SponsorSegmentCategory.allCases.filter { sponsorBlockCategories.contains($0.rawValue) }
        }
        set {
            let next = Set(newValue.map(\.rawValue))
            sponsorBlockCategories = next.isEmpty ? SponsorSegmentCategory.defaultCategorySet : next
        }
    }

    public var deArrowEnabled: Bool {
        didSet {
            guard deArrowEnabled != oldValue else { return }
            defaults.set(deArrowEnabled, forKey: Keys.deArrowEnabled)
            onDeArrowSettingDidChange?(deArrowEnabled)
        }
    }

    public var deArrowThumbnailsEnabled: Bool {
        didSet {
            guard deArrowThumbnailsEnabled != oldValue else { return }
            defaults.set(deArrowThumbnailsEnabled, forKey: Keys.deArrowThumbnailsEnabled)
            onDeArrowThumbnailsSettingDidChange?(deArrowThumbnailsEnabled)
        }
    }

    public var singleViewAutoPauseEnabled: Bool {
        didSet {
            guard singleViewAutoPauseEnabled != oldValue else { return }
            defaults.set(singleViewAutoPauseEnabled, forKey: Keys.singleViewAutoPauseEnabled)
        }
    }

    public var contentFilterConfig: ContentFilterConfig {
        didSet {
            guard contentFilterConfig != oldValue else { return }
            saveContentFilterConfig()
            onWebConfigDidChange?()
        }
    }

    public var videoBookmarks: [VideoBookmark] {
        didSet {
            guard videoBookmarks != oldValue else { return }
            saveVideoBookmarks()
        }
    }

    public var globalHotkeysEnabled: Bool {
        didSet {
            guard globalHotkeysEnabled != oldValue else { return }
            defaults.set(globalHotkeysEnabled, forKey: Keys.globalHotkeysEnabled)
            onGlobalHotkeysSettingDidChange?(globalHotkeysEnabled)
        }
    }

    public var globalHotKeyBindings: [String: GlobalHotKeyBinding] {
        didSet {
            let normalized = Self.sanitizedGlobalHotKeyBindings(globalHotKeyBindings)
            if globalHotKeyBindings != normalized {
                globalHotKeyBindings = normalized
                return
            }
            guard globalHotKeyBindings != oldValue else { return }
            saveGlobalHotKeyBindings()
            onGlobalHotkeysSettingDidChange?(globalHotkeysEnabled)
        }
    }

    public var notchMediaHUDEnabled: Bool {
        didSet {
            guard notchMediaHUDEnabled != oldValue else { return }
            defaults.set(notchMediaHUDEnabled, forKey: Keys.notchMediaHUDEnabled)
            onNotchMediaHUDSettingDidChange?(notchMediaHUDEnabled)
        }
    }

    public var openExternalLinksInBrowser: Bool {
        didSet {
            guard openExternalLinksInBrowser != oldValue else { return }
            defaults.set(openExternalLinksInBrowser, forKey: Keys.openExternalLinksInBrowser)
        }
    }

    public var alwaysShowTabBar: Bool {
        didSet {
            guard alwaysShowTabBar != oldValue else { return }
            defaults.set(alwaysShowTabBar, forKey: Keys.alwaysShowTabBar)
        }
    }

    public var miniPlayerAllSpaces: Bool {
        didSet {
            guard miniPlayerAllSpaces != oldValue else { return }
            defaults.set(miniPlayerAllSpaces, forKey: Keys.miniPlayerAllSpaces)
            onWindowPreferencesDidChange?()
        }
    }

    public var autoMiniPlayerOnLeave: Bool {
        didSet {
            guard autoMiniPlayerOnLeave != oldValue else { return }
            defaults.set(autoMiniPlayerOnLeave, forKey: Keys.autoMiniPlayerOnLeave)
        }
    }

    public var showMenuBarControls: Bool {
        didSet {
            guard showMenuBarControls != oldValue else { return }
            defaults.set(showMenuBarControls, forKey: Keys.showMenuBarControls)
        }
    }

    public var isSidebarVisible: Bool {
        didSet {
            guard isSidebarVisible != oldValue else { return }
            defaults.set(isSidebarVisible, forKey: Keys.isSidebarVisible)
        }
    }

    public var compactHeaderMode: Bool {
        didSet {
            guard compactHeaderMode != oldValue else { return }
            defaults.set(compactHeaderMode, forKey: Keys.compactHeaderMode)
            onCompactHeaderModeDidChange?(compactHeaderMode)
        }
    }

    public var showHomeShelf: Bool {
        didSet {
            guard showHomeShelf != oldValue else { return }
            defaults.set(showHomeShelf, forKey: Keys.showHomeShelf)
        }
    }

    public var useNativeHomeScreen: Bool {
        didSet {
            guard useNativeHomeScreen != oldValue else { return }
            defaults.set(useNativeHomeScreen, forKey: Keys.useNativeHomeScreen)
            onNativeHomeScreenSettingDidChange?(useNativeHomeScreen)
        }
    }

    public var allowStreamingLocationServices: Bool {
        didSet {
            guard allowStreamingLocationServices != oldValue else { return }
            defaults.set(allowStreamingLocationServices, forKey: Keys.allowStreamingLocationServices)
        }
    }

    public var capturedSubscriptionFeedItemsByProfile: [String: [SubscriptionFeedItem]] {
        didSet {
            guard capturedSubscriptionFeedItemsByProfile != oldValue else { return }
            saveCapturedSubscriptionFeedItemsByProfile()
        }
    }

    public var restoreTabsOnLaunch: Bool {
        didSet {
            guard restoreTabsOnLaunch != oldValue else { return }
            defaults.set(restoreTabsOnLaunch, forKey: Keys.restoreTabsOnLaunch)
        }
    }

    public var autoPauseOnSystemEvents: Bool {
        didSet {
            guard autoPauseOnSystemEvents != oldValue else { return }
            defaults.set(autoPauseOnSystemEvents, forKey: Keys.autoPauseOnSystemEvents)
            onSystemPlaybackGuardSettingDidChange?(autoPauseOnSystemEvents)
        }
    }

    public var searchAutocompleteEnabled: Bool {
        didSet {
            guard searchAutocompleteEnabled != oldValue else { return }
            defaults.set(searchAutocompleteEnabled, forKey: Keys.searchAutocompleteEnabled)
        }
    }

    public var savedMultiviewPresets: [MultiviewPreset] {
        didSet {
            guard savedMultiviewPresets != oldValue else { return }
            saveMultiviewPresets()
            onShortcutsParametersDidChange?()
        }
    }

    public var savedWorkspaces: [WindowWorkspace] {
        didSet {
            let capped = Array(savedWorkspaces.prefix(WindowWorkspaceCodec.maxWorkspaces))
            if capped != savedWorkspaces {
                savedWorkspaces = capped
                return
            }
            guard savedWorkspaces != oldValue else { return }
            saveWorkspaces()
            onShortcutsParametersDidChange?()
        }
    }

    public var multiviewQualityCeiling: MultiviewQualityCeiling {
        didSet {
            guard multiviewQualityCeiling != oldValue else { return }
            defaults.set(multiviewQualityCeiling.rawValue, forKey: Keys.multiviewQualityCeiling)
            onWebConfigDidChange?()
        }
    }

    public var multiviewAudioDuckingEnabled: Bool {
        didSet {
            guard multiviewAudioDuckingEnabled != oldValue else { return }
            defaults.set(multiviewAudioDuckingEnabled, forKey: Keys.multiviewAudioDuckingEnabled)
            onMultiviewAudioDuckingDidChange?(multiviewAudioDuckingEnabled)
        }
    }

    public var multiviewDuckVolumePercent: Int {
        didSet {
            let clamped = MultiviewAudioMixer.clampDuckVolume(multiviewDuckVolumePercent)
            if multiviewDuckVolumePercent != clamped {
                multiviewDuckVolumePercent = clamped
                return
            }
            guard multiviewDuckVolumePercent != oldValue else { return }
            defaults.set(multiviewDuckVolumePercent, forKey: Keys.multiviewDuckVolumePercent)
            onMultiviewAudioDuckingDidChange?(multiviewAudioDuckingEnabled)
        }
    }

    public var automaticallyChecksForUpdates: Bool {
        didSet {
            guard automaticallyChecksForUpdates != oldValue else { return }
            defaults.set(automaticallyChecksForUpdates, forKey: Keys.automaticallyChecksForUpdates)
        }
    }

    public var savedSession: SavedSession? {
        get {
            guard let data = defaults.data(forKey: Keys.savedSession),
                  let decoded = try? JSONDecoder().decode(SavedSession.self, from: data) else {
                return nil
            }
            return decoded
        }
        set {
            if let session = newValue, let data = try? JSONEncoder().encode(session) {
                defaults.set(data, forKey: Keys.savedSession)
            } else if defaults.object(forKey: Keys.savedSession) != nil {
                defaults.removeObject(forKey: Keys.savedSession)
            }
        }
    }

    public var startupDestination: StartupDestination {
        didSet {
            guard startupDestination != oldValue else { return }
            defaults.set(startupDestination.rawValue, forKey: Keys.startupDestination)
        }
    }

    public var appearance: AppAppearance {
        didSet {
            guard appearance != oldValue else { return }
            defaults.set(appearance.rawValue, forKey: Keys.appearance)
            applyAppearance()
            onWindowPreferencesDidChange?()
            onAppearanceDidChange?()
        }
    }

    public var holidayThemeSelection: HolidayThemeSelection {
        didSet {
            guard holidayThemeSelection != oldValue else { return }
            defaults.set(holidayThemeSelection.rawValue, forKey: Keys.holidayThemeSelection)
            onHolidayThemeDidChange?()
        }
    }

    public var holidayEffectsIntensity: HolidayEffectsIntensity {
        didSet {
            guard holidayEffectsIntensity != oldValue else { return }
            defaults.set(holidayEffectsIntensity.rawValue, forKey: Keys.holidayEffectsIntensity)
            onHolidayThemeDidChange?()
        }
    }

    public private(set) var calendarHolidayThemeID: HolidayThemeID

    public var pinnedItems: [PinnedItem] {
        didSet {
            guard pinnedItems != oldValue else { return }
            savePinnedItems()
        }
    }

    public var hasCompletedStreamingOnboarding: Bool {
        didSet {
            guard hasCompletedStreamingOnboarding != oldValue else { return }
            defaults.set(hasCompletedStreamingOnboarding, forKey: Keys.hasCompletedStreamingOnboarding)
        }
    }

    public var enabledStreamingServiceIDs: [String] {
        didSet {
            guard enabledStreamingServiceIDs != oldValue else { return }
            defaults.set(enabledStreamingServiceIDs, forKey: Keys.enabledStreamingServiceIDs)
            onShortcutsParametersDidChange?()
        }
    }

    public var agentControlEnabled: Bool {
        didSet {
            guard agentControlEnabled != oldValue else { return }
            defaults.set(agentControlEnabled, forKey: Keys.agentControlEnabled)
            onAgentSettingsDidChange?()
        }
    }

    public var agentPermissionLevel: AgentPermissionLevel {
        didSet {
            guard agentPermissionLevel != oldValue else { return }
            defaults.set(agentPermissionLevel.rawValue, forKey: Keys.agentPermissionLevel)
        }
    }

    public var agentShowHUDToasts: Bool {
        didSet {
            guard agentShowHUDToasts != oldValue else { return }
            defaults.set(agentShowHUDToasts, forKey: Keys.agentShowHUDToasts)
        }
    }

    public var allowURLSchemeActions: Bool {
        didSet {
            guard allowURLSchemeActions != oldValue else { return }
            defaults.set(allowURLSchemeActions, forKey: Keys.allowURLSchemeActions)
        }
    }

    public var agentHTTPServerEnabled: Bool {
        didSet {
            guard agentHTTPServerEnabled != oldValue else { return }
            defaults.set(agentHTTPServerEnabled, forKey: Keys.agentHTTPServerEnabled)
            onAgentSettingsDidChange?()
        }
    }

    public var agentHTTPPort: Int {
        didSet {
            let clamped = min(max(agentHTTPPort, 1024), 65535)
            if agentHTTPPort != clamped {
                agentHTTPPort = clamped
                return
            }
            guard agentHTTPPort != oldValue else { return }
            defaults.set(agentHTTPPort, forKey: Keys.agentHTTPPort)
            onAgentSettingsDidChange?()
        }
    }

    public var signedInStreamingServiceIDs: [String] {
        didSet {
            guard signedInStreamingServiceIDs != oldValue else { return }
            defaults.set(signedInStreamingServiceIDs, forKey: Keys.signedInStreamingServiceIDs)
        }
    }

    public var miniPlayerOpacity: Double {
        didSet {
            let clamped = min(max(miniPlayerOpacity.isFinite ? miniPlayerOpacity : 1.0, 0.40), 1.0)
            if abs(miniPlayerOpacity - clamped) > 0.0001 {
                miniPlayerOpacity = clamped
                return
            }
            guard abs(miniPlayerOpacity - oldValue) > 0.0001 else { return }
            defaults.set(miniPlayerOpacity, forKey: Keys.miniPlayerOpacity)
            onMiniPlayerOpacityDidChange?(miniPlayerOpacity)
        }
    }

    public var miniPlayerPeekAwayEnabled: Bool {
        didSet {
            guard miniPlayerPeekAwayEnabled != oldValue else { return }
            defaults.set(miniPlayerPeekAwayEnabled, forKey: Keys.miniPlayerPeekAwayEnabled)
            onMiniPlayerPeekAwaySettingDidChange?(miniPlayerPeekAwayEnabled)
        }
    }

    public var miniPlayerNightDimmerLevel: Double {
        didSet {
            let clamped = min(max(miniPlayerNightDimmerLevel.isFinite ? miniPlayerNightDimmerLevel : 0.0, 0.0), 0.40)
            if abs(miniPlayerNightDimmerLevel - clamped) > 0.0001 {
                miniPlayerNightDimmerLevel = clamped
                return
            }
            guard abs(miniPlayerNightDimmerLevel - oldValue) > 0.0001 else { return }
            defaults.set(miniPlayerNightDimmerLevel, forKey: Keys.miniPlayerNightDimmerLevel)
            onMiniPlayerNightDimmerSettingDidChange?(miniPlayerNightDimmerLevel)
        }
    }

    public var livePulseEnabled: Bool {
        didSet {
            guard livePulseEnabled != oldValue else { return }
            defaults.set(livePulseEnabled, forKey: Keys.livePulseEnabled)
            if !livePulseEnabled && smartAudioFocusEnabled {
                smartAudioFocusEnabled = false
            }
            onLivePulseSettingsDidChange?()
        }
    }

    public var livePulseShowTicker: Bool {
        didSet {
            guard livePulseShowTicker != oldValue else { return }
            defaults.set(livePulseShowTicker, forKey: Keys.livePulseShowTicker)
            onLivePulseSettingsDidChange?()
        }
    }

    public var livePulseShowDrawer: Bool {
        didSet {
            guard livePulseShowDrawer != oldValue else { return }
            defaults.set(livePulseShowDrawer, forKey: Keys.livePulseShowDrawer)
            onLivePulseSettingsDidChange?()
        }
    }

    public var livePulseDrawerWidth: Double {
        didSet {
            let finite = livePulseDrawerWidth.isFinite ? CGFloat(livePulseDrawerWidth) : LivePulseLayout.drawerDefaultWidth
            let clamped = Double(LivePulseLayout.clampDrawerWidth(finite))
            if abs(livePulseDrawerWidth - clamped) > 0.0001 {
                livePulseDrawerWidth = clamped
                return
            }
            guard abs(livePulseDrawerWidth - oldValue) > 0.0001 else { return }
            defaults.set(livePulseDrawerWidth, forKey: Keys.livePulseDrawerWidth)
        }
    }

    public var livePulseSpoilerDelay: SpoilerDelayOption {
        didSet {
            guard livePulseSpoilerDelay != oldValue else { return }
            defaults.set(livePulseSpoilerDelay.rawValue, forKey: Keys.livePulseSpoilerDelay)
            onLivePulseSettingsDidChange?()
        }
    }

    public var livePulseEnabledLeagues: [SportsLeague] {
        didSet {
            guard livePulseEnabledLeagues != oldValue else { return }
            defaults.set(livePulseEnabledLeagues.map(\.rawValue), forKey: Keys.livePulseEnabledLeagues)
            onLivePulseSettingsDidChange?()
        }
    }

    public var livePulseLeaguePriority: [SportsLeague] {
        didSet {
            let normalized = SportsLeague.normalizedPriority(livePulseLeaguePriority)
            if livePulseLeaguePriority != normalized {
                livePulseLeaguePriority = normalized
                return
            }
            guard livePulseLeaguePriority != oldValue else { return }
            defaults.set(livePulseLeaguePriority.map(\.rawValue), forKey: Keys.livePulseLeaguePriority)
            onLivePulseSettingsDidChange?()
        }
    }

    public var livePulseStreamFocusOnly: Bool {
        didSet {
            guard livePulseStreamFocusOnly != oldValue else { return }
            defaults.set(livePulseStreamFocusOnly, forKey: Keys.livePulseStreamFocusOnly)
            onLivePulseSettingsDidChange?()
        }
    }

    public var orderedEnabledLivePulseLeagues: [SportsLeague] {
        livePulseLeaguePriority.filter { livePulseEnabledLeagues.contains($0) }
    }

    public func moveLivePulseLeagueToTop(_ league: SportsLeague) {
        var updated = SportsLeague.normalizedPriority(livePulseLeaguePriority)
        updated.removeAll { $0 == league }
        updated.insert(league, at: 0)
        livePulseLeaguePriority = updated
    }

    public func moveLivePulseLeague(_ league: SportsLeague, direction: Int) {
        guard direction != 0 else { return }
        var updated = SportsLeague.normalizedPriority(livePulseLeaguePriority)
        guard let currentIndex = updated.firstIndex(of: league) else { return }
        let targetIndex = min(max(currentIndex + direction, 0), updated.count - 1)
        guard targetIndex != currentIndex else { return }
        updated.remove(at: currentIndex)
        updated.insert(league, at: targetIndex)
        livePulseLeaguePriority = updated
    }

    public func moveLivePulseLeagues(from source: IndexSet, to destination: Int) {
        var updated = SportsLeague.normalizedPriority(livePulseLeaguePriority)
        updated.move(fromOffsets: source, toOffset: destination)
        livePulseLeaguePriority = updated
    }

    public var livePulseShowMarkets: Bool {
        didSet {
            guard livePulseShowMarkets != oldValue else { return }
            defaults.set(livePulseShowMarkets, forKey: Keys.livePulseShowMarkets)
            onLivePulseSettingsDidChange?()
        }
    }

    public var livePulseSleeperUsername: String {
        didSet {
            guard livePulseSleeperUsername != oldValue else { return }
            defaults.set(livePulseSleeperUsername, forKey: Keys.livePulseSleeperUsername)
            onLivePulseSettingsDidChange?()
        }
    }

    public var livePulseFantasyLeagues: [FantasyLeagueConfig] {
        didSet {
            guard livePulseFantasyLeagues != oldValue else { return }
            saveLivePulseFantasyLeagues()
            onLivePulseSettingsDidChange?()
        }
    }

    public var livePulseMenuBarPin: Bool {
        didSet {
            guard livePulseMenuBarPin != oldValue else { return }
            defaults.set(livePulseMenuBarPin, forKey: Keys.livePulseMenuBarPin)
            onLivePulseSettingsDidChange?()
        }
    }

    public var livePulseScoringFlashes: Bool {
        didSet {
            guard livePulseScoringFlashes != oldValue else { return }
            defaults.set(livePulseScoringFlashes, forKey: Keys.livePulseScoringFlashes)
            onLivePulseSettingsDidChange?()
        }
    }

    public var rydEnabled: Bool {
        didSet {
            guard rydEnabled != oldValue else { return }
            defaults.set(rydEnabled, forKey: Keys.rydEnabled)
            onRYDSettingDidChange?(rydEnabled)
        }
    }

    public var videoAspectFillEnabled: Bool {
        didSet {
            guard videoAspectFillEnabled != oldValue else { return }
            defaults.set(videoAspectFillEnabled, forKey: Keys.videoAspectFillEnabled)
            onVideoAspectFillSettingDidChange?(videoAspectFillEnabled)
            onWebConfigDidChange?()
        }
    }

    public var livePulseMaskScores: Bool {
        didSet {
            guard livePulseMaskScores != oldValue else { return }
            defaults.set(livePulseMaskScores, forKey: Keys.livePulseMaskScores)
            onLivePulseSettingsDidChange?()
        }
    }

    public var smartAudioFocusEnabled: Bool {
        didSet {
            guard smartAudioFocusEnabled != oldValue else { return }
            defaults.set(smartAudioFocusEnabled, forKey: Keys.smartAudioFocusEnabled)
            onLivePulseSettingsDidChange?()
        }
    }

    public var channelSurfHistory: [ChannelSurfEntry] {
        didSet {
            let sanitized = ChannelSurfHistory.sanitize(channelSurfHistory)
            if channelSurfHistory != sanitized {
                channelSurfHistory = sanitized
                return
            }
            guard channelSurfHistory != oldValue else { return }
            saveChannelSurfHistory()
        }
    }

    public var streamingProfiles: [StreamingProfile] {
        didSet {
            let normalized = StreamingProfileCatalog.normalize(streamingProfiles)
            if streamingProfiles != normalized {
                streamingProfiles = normalized
                return
            }
            guard streamingProfiles != oldValue else { return }
            saveStreamingProfiles()
            onStreamingProfilesDidChange?()
        }
    }

    public var gameReminders: [GameReminder] {
        didSet {
            let bounded = Array(gameReminders.prefix(GameReminderStoreCodec.maxReminders))
            if gameReminders != bounded {
                gameReminders = bounded
                return
            }
            guard gameReminders != oldValue else { return }
            saveGameReminders()
            onGameRemindersDidChange?()
        }
    }

    public var liveChatDrawerWidth: Double {
        didSet {
            let clamped = Double(
                LiveChatLayout.clampWidth(
                    liveChatDrawerWidth.isFinite ? CGFloat(liveChatDrawerWidth) : LiveChatLayout.defaultWidth
                )
            )
            if abs(liveChatDrawerWidth - clamped) >= 0.01 {
                liveChatDrawerWidth = clamped
                return
            }
            guard abs(liveChatDrawerWidth - oldValue) >= 0.01 else { return }
            defaults.set(liveChatDrawerWidth, forKey: Keys.liveChatDrawerWidth)
        }
    }

    public var channelInboxHideWatched: Bool {
        didSet {
            guard channelInboxHideWatched != oldValue else { return }
            defaults.set(channelInboxHideWatched, forKey: Keys.channelInboxHideWatched)
        }
    }

    public var channelInboxFilter: ChannelInboxFilter {
        didSet {
            guard channelInboxFilter != oldValue else { return }
            saveChannelInboxFilter()
        }
    }

    public var watchQueue: [WatchQueueItem] {
        didSet {
            if watchQueue.count > WatchQueuePolicy.maxItems {
                watchQueue = Array(watchQueue.prefix(WatchQueuePolicy.maxItems))
                return
            }
            guard watchQueue != oldValue else { return }
            saveWatchQueue()
        }
    }

    public var watchedInboxVideoIDs: [String] {
        didSet {
            let trimmed = Self.boundedWatchedInboxIDs(watchedInboxVideoIDs)
            if watchedInboxVideoIDs != trimmed {
                watchedInboxVideoIDs = trimmed
                return
            }
            guard watchedInboxVideoIDs != oldValue else { return }
            defaults.set(watchedInboxVideoIDs, forKey: Keys.watchedInboxVideoIDs)
        }
    }

    public var watchedInboxVideoIDSet: Set<String> {
        Set(watchedInboxVideoIDs)
    }

    public var videoNotesByVideoID: [String: VideoNoteEntry] {
        didSet {
            let bounded = Self.boundedVideoNotes(videoNotesByVideoID)
            if videoNotesByVideoID != bounded {
                videoNotesByVideoID = bounded
                return
            }
            guard videoNotesByVideoID != oldValue else { return }
            saveVideoNotesByVideoID()
        }
    }

    public var enabledStreamingServices: [StreamingService] {
        StreamingServiceCatalog.resolvedEnabledServices(from: enabledStreamingServiceIDs)
    }

    public func isServiceEnabled(_ serviceID: String) -> Bool {
        enabledStreamingServiceIDs.contains(serviceID)
    }

    public func toggleStreamingService(_ serviceID: String) {
        if let idx = enabledStreamingServiceIDs.firstIndex(of: serviceID) {
            if enabledStreamingServiceIDs.count > 1 {
                enabledStreamingServiceIDs.remove(at: idx)
            }
        } else if StreamingServiceCatalog.service(id: serviceID) != nil {
            let nextSet = Set(enabledStreamingServiceIDs + [serviceID])
            enabledStreamingServiceIDs = StreamingServiceCatalog.all
                .map(\.id)
                .filter { nextSet.contains($0) }
        }
    }

    public func isServiceSignedIn(_ serviceID: String) -> Bool {
        signedInStreamingServiceIDs.contains(serviceID)
    }

    public func setServiceSignedIn(_ serviceID: String, signedIn: Bool) {
        if signedIn {
            if !signedInStreamingServiceIDs.contains(serviceID) {
                signedInStreamingServiceIDs.append(serviceID)
            }
        } else {
            signedInStreamingServiceIDs.removeAll { $0 == serviceID }
        }
    }

    public var pinnedFolders: [PinnedFolder] {
        didSet {
            guard pinnedFolders != oldValue else { return }
            savePinnedFolders()
        }
    }

    public var continueWatching: [ContinueWatchingItem] {
        didSet {
            guard continueWatching != oldValue else { return }
            saveContinueWatching()
        }
    }

    public var watchedChannels: [WatchedChannelStat] {
        didSet {
            guard watchedChannels != oldValue else { return }
            saveWatchedChannels()
        }
    }

    public var savedMiniPlayerFrame: NSRect? {
        get {
            guard let raw = defaults.string(forKey: Keys.savedMiniPlayerFrame) else {
                return nil
            }
            let rect = NSRectFromString(raw)
            return rect.width >= 200 && rect.height >= 112 ? rect : nil
        }
        set {
            if let rect = newValue {
                let encoded = NSStringFromRect(rect)
                if defaults.string(forKey: Keys.savedMiniPlayerFrame) != encoded {
                    defaults.set(encoded, forKey: Keys.savedMiniPlayerFrame)
                }
            } else if defaults.object(forKey: Keys.savedMiniPlayerFrame) != nil {
                defaults.removeObject(forKey: Keys.savedMiniPlayerFrame)
            }
        }
    }

    public var savedMiniPlayerGridFrame: NSRect? {
        get {
            guard let raw = defaults.string(forKey: Keys.savedMiniPlayerGridFrame) else {
                return nil
            }
            let rect = NSRectFromString(raw)
            return rect.width >= 440 && rect.height >= 248 ? rect : nil
        }
        set {
            if let rect = newValue {
                let encoded = NSStringFromRect(rect)
                if defaults.string(forKey: Keys.savedMiniPlayerGridFrame) != encoded {
                    defaults.set(encoded, forKey: Keys.savedMiniPlayerGridFrame)
                }
            } else if defaults.object(forKey: Keys.savedMiniPlayerGridFrame) != nil {
                defaults.removeObject(forKey: Keys.savedMiniPlayerGridFrame)
            }
        }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.hideShorts = defaults.object(forKey: Keys.hideShorts) as? Bool ?? true
        self.redirectShortsToWatch = defaults.object(forKey: Keys.redirectShortsToWatch) as? Bool ?? true
        self.cleanWebChrome = defaults.object(forKey: Keys.cleanWebChrome) as? Bool ?? true
        self.cleanBoxStreamingPlayers = defaults.object(forKey: Keys.cleanBoxStreamingPlayers) as? Bool ?? true
        self.hideWebHeader = defaults.object(forKey: Keys.hideWebHeader) as? Bool ?? false
        self.autoTheaterMode = defaults.object(forKey: Keys.autoTheaterMode) as? Bool ?? true
        self.hideEndScreens = defaults.object(forKey: Keys.hideEndScreens) as? Bool ?? true
        self.hideWatchRecommendations = defaults.object(forKey: Keys.hideWatchRecommendations) as? Bool ?? false
        self.hideComments = defaults.object(forKey: Keys.hideComments) as? Bool ?? false
        self.hideHomeFeed = defaults.object(forKey: Keys.hideHomeFeed) as? Bool ?? false
        self.disableAmbientMode = defaults.object(forKey: Keys.disableAmbientMode) as? Bool ?? true
        self.autoDismissContinueWatching = defaults.object(forKey: Keys.autoDismissContinueWatching) as? Bool ?? true
        self.preferOriginalAudio = defaults.object(forKey: Keys.preferOriginalAudio) as? Bool ?? true
        self.sponsorBlockEnabled = defaults.object(forKey: Keys.sponsorBlockEnabled) as? Bool ?? false
        if let rawCategories = defaults.stringArray(forKey: Keys.sponsorBlockCategories) {
            let validSet = Set(SponsorSegmentCategory.allCases.map(\.rawValue))
            let filtered = Set(rawCategories.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { validSet.contains($0) })
            self.sponsorBlockCategories = filtered.isEmpty ? SponsorSegmentCategory.defaultCategorySet : filtered
        } else {
            self.sponsorBlockCategories = SponsorSegmentCategory.defaultCategorySet
        }
        self.deArrowEnabled = defaults.object(forKey: Keys.deArrowEnabled) as? Bool ?? false
        self.deArrowThumbnailsEnabled = defaults.object(forKey: Keys.deArrowThumbnailsEnabled) as? Bool ?? false
        self.singleViewAutoPauseEnabled = defaults.object(forKey: Keys.singleViewAutoPauseEnabled) as? Bool ?? false
        if let filterData = defaults.data(forKey: Keys.contentFilterConfig),
           let decodedFilter = try? JSONDecoder().decode(ContentFilterConfig.self, from: filterData) {
            self.contentFilterConfig = decodedFilter
        } else {
            self.contentFilterConfig = ContentFilterConfig()
        }
        if let bookmarksData = defaults.data(forKey: Keys.videoBookmarks),
           let decodedBookmarks = try? JSONDecoder().decode([VideoBookmark].self, from: bookmarksData) {
            self.videoBookmarks = decodedBookmarks
        } else {
            self.videoBookmarks = []
        }
        self.globalHotkeysEnabled = defaults.object(forKey: Keys.globalHotkeysEnabled) as? Bool ?? false
        if let bindingsData = defaults.data(forKey: Keys.globalHotKeyBindings),
           let decodedBindings = try? JSONDecoder().decode([String: GlobalHotKeyBinding].self, from: bindingsData) {
            self.globalHotKeyBindings = Self.sanitizedGlobalHotKeyBindings(decodedBindings)
        } else {
            self.globalHotKeyBindings = [:]
        }
        self.notchMediaHUDEnabled = defaults.object(forKey: Keys.notchMediaHUDEnabled) as? Bool ?? false
        self.openExternalLinksInBrowser = defaults.object(forKey: Keys.openExternalLinksInBrowser) as? Bool ?? true
        self.alwaysShowTabBar = defaults.object(forKey: Keys.alwaysShowTabBar) as? Bool ?? false
        self.miniPlayerAllSpaces = defaults.object(forKey: Keys.miniPlayerAllSpaces) as? Bool ?? true
        self.autoMiniPlayerOnLeave = defaults.object(forKey: Keys.autoMiniPlayerOnLeave) as? Bool ?? true
        self.showMenuBarControls = defaults.object(forKey: Keys.showMenuBarControls) as? Bool ?? true
        self.isSidebarVisible = defaults.object(forKey: Keys.isSidebarVisible) as? Bool ?? true
        self.compactHeaderMode = defaults.object(forKey: Keys.compactHeaderMode) as? Bool ?? false
        self.showHomeShelf = defaults.object(forKey: Keys.showHomeShelf) as? Bool ?? true
        self.useNativeHomeScreen = defaults.object(forKey: Keys.useNativeHomeScreen) as? Bool ?? true
        self.allowStreamingLocationServices = defaults.object(forKey: Keys.allowStreamingLocationServices) as? Bool ?? false
        self.restoreTabsOnLaunch = defaults.object(forKey: Keys.restoreTabsOnLaunch) as? Bool ?? true
        self.autoPauseOnSystemEvents = defaults.object(forKey: Keys.autoPauseOnSystemEvents) as? Bool ?? true
        self.searchAutocompleteEnabled = defaults.object(forKey: Keys.searchAutocompleteEnabled) as? Bool ?? true
        self.multiviewAudioDuckingEnabled = defaults.object(forKey: Keys.multiviewAudioDuckingEnabled) as? Bool ?? false
        if let storedDuckVolume = defaults.object(forKey: Keys.multiviewDuckVolumePercent) as? Int {
            self.multiviewDuckVolumePercent = MultiviewAudioMixer.clampDuckVolume(storedDuckVolume)
        } else {
            self.multiviewDuckVolumePercent = MultiviewAudioMixer.defaultDuckVolumePercent
        }
        self.automaticallyChecksForUpdates = defaults.object(forKey: Keys.automaticallyChecksForUpdates) as? Bool ?? true
        self.hasCompletedStreamingOnboarding = defaults.object(forKey: Keys.hasCompletedStreamingOnboarding) as? Bool ?? false
        self.agentControlEnabled = defaults.object(forKey: Keys.agentControlEnabled) as? Bool ?? false
        if let rawTier = defaults.string(forKey: Keys.agentPermissionLevel),
           let parsedTier = AgentPermissionLevel(rawValue: rawTier) {
            self.agentPermissionLevel = parsedTier
        } else {
            self.agentPermissionLevel = .playbackAndNavigation
        }
        self.agentShowHUDToasts = defaults.object(forKey: Keys.agentShowHUDToasts) as? Bool ?? true
        self.allowURLSchemeActions = defaults.object(forKey: Keys.allowURLSchemeActions) as? Bool ?? false
        self.agentHTTPServerEnabled = defaults.object(forKey: Keys.agentHTTPServerEnabled) as? Bool ?? false
        let storedPort = defaults.object(forKey: Keys.agentHTTPPort) as? Int ?? 41773
        self.agentHTTPPort = min(max(storedPort, 1024), 65535)

        if let savedServices = defaults.stringArray(forKey: Keys.enabledStreamingServiceIDs), !savedServices.isEmpty {
            let validSet = Set(StreamingServiceCatalog.all.map(\.id))
            let filtered = savedServices.filter { validSet.contains($0) }
            self.enabledStreamingServiceIDs = filtered.isEmpty ? StreamingServiceCatalog.defaultEnabledServiceIDs : filtered
        } else {
            self.enabledStreamingServiceIDs = StreamingServiceCatalog.defaultEnabledServiceIDs
        }

        if let savedSignedIn = defaults.stringArray(forKey: Keys.signedInStreamingServiceIDs) {
            self.signedInStreamingServiceIDs = savedSignedIn
        } else {
            self.signedInStreamingServiceIDs = []
        }

        if let savedOpacity = defaults.object(forKey: Keys.miniPlayerOpacity) as? Double,
           savedOpacity.isFinite {
            self.miniPlayerOpacity = min(max(savedOpacity, 0.40), 1.0)
        } else {
            self.miniPlayerOpacity = 1.0
        }
        self.miniPlayerPeekAwayEnabled = defaults.object(forKey: Keys.miniPlayerPeekAwayEnabled) as? Bool ?? false
        if let savedDimmer = defaults.object(forKey: Keys.miniPlayerNightDimmerLevel) as? Double,
           savedDimmer.isFinite {
            self.miniPlayerNightDimmerLevel = min(max(savedDimmer, 0.0), 0.40)
        } else {
            self.miniPlayerNightDimmerLevel = 0.0
        }

        if let rawCeiling = defaults.string(forKey: Keys.multiviewQualityCeiling),
           let parsedCeiling = MultiviewQualityCeiling(rawValue: rawCeiling) {
            self.multiviewQualityCeiling = parsedCeiling
        } else {
            self.multiviewQualityCeiling = .auto
        }

        if let rawQuality = defaults.string(forKey: Keys.preferredQuality),
           let parsed = PreferredVideoQuality(rawValue: rawQuality) {
            self.preferredQuality = parsed
        } else {
            self.preferredQuality = .auto
        }

        if let savedSpeed = defaults.object(forKey: Keys.defaultPlaybackRate) as? Double,
           savedSpeed.isFinite, savedSpeed >= 0.25, savedSpeed <= 4.0 {
            self.defaultPlaybackRate = savedSpeed
        } else {
            self.defaultPlaybackRate = 1.0
        }

        if let rawStartup = defaults.string(forKey: Keys.startupDestination),
           let parsed = StartupDestination(rawValue: rawStartup) {
            self.startupDestination = parsed
        } else {
            self.startupDestination = .home
        }

        if let rawAppearance = defaults.string(forKey: Keys.appearance),
           let parsed = AppAppearance(rawValue: rawAppearance) {
            self.appearance = parsed
        } else {
            self.appearance = .system
        }

        if let rawHolidayTheme = defaults.string(forKey: Keys.holidayThemeSelection),
           let parsedHolidayTheme = HolidayThemeSelection(rawValue: rawHolidayTheme) {
            self.holidayThemeSelection = parsedHolidayTheme
        } else {
            self.holidayThemeSelection = .auto
        }

        if let rawEffectsIntensity = defaults.string(forKey: Keys.holidayEffectsIntensity),
           let parsedEffectsIntensity = HolidayEffectsIntensity(rawValue: rawEffectsIntensity) {
            self.holidayEffectsIntensity = parsedEffectsIntensity
        } else {
            self.holidayEffectsIntensity = .subtle
        }

        self.calendarHolidayThemeID = HolidayCalendarEngine.activeHoliday(for: Date())

        if let data = defaults.data(forKey: Keys.pinnedItems),
           let decoded = try? JSONDecoder().decode([PinnedItem].self, from: data) {
            self.pinnedItems = decoded
        } else {
            self.pinnedItems = []
        }

        if let data = defaults.data(forKey: Keys.pinnedFolders),
           let decoded = try? JSONDecoder().decode([PinnedFolder].self, from: data) {
            self.pinnedFolders = decoded
        } else {
            self.pinnedFolders = []
        }

        if let data = defaults.data(forKey: Keys.continueWatching),
           let decoded = try? JSONDecoder().decode([ContinueWatchingItem].self, from: data) {
            self.continueWatching = decoded
        } else {
            self.continueWatching = []
        }

        if let data = defaults.data(forKey: Keys.watchedChannels),
           let decoded = try? JSONDecoder().decode([WatchedChannelStat].self, from: data) {
            self.watchedChannels = decoded
        } else {
            self.watchedChannels = []
        }

        if let data = defaults.data(forKey: Keys.savedMultiviewPresets),
           let decoded = try? JSONDecoder().decode([MultiviewPreset].self, from: data) {
            self.savedMultiviewPresets = decoded
        } else {
            self.savedMultiviewPresets = []
        }

        if let data = defaults.data(forKey: Keys.savedWorkspaces) {
            self.savedWorkspaces = WindowWorkspaceCodec.decodeWorkspaces(from: data, tier: .fullControl)
        } else {
            self.savedWorkspaces = []
        }

        let isLivePulseEnabled = defaults.object(forKey: Keys.livePulseEnabled) as? Bool ?? false
        self.livePulseEnabled = isLivePulseEnabled
        self.livePulseShowTicker = defaults.object(forKey: Keys.livePulseShowTicker) as? Bool ?? false
        self.livePulseShowDrawer = defaults.object(forKey: Keys.livePulseShowDrawer) as? Bool ?? false

        if let savedDrawerWidth = defaults.object(forKey: Keys.livePulseDrawerWidth) as? Double,
           savedDrawerWidth.isFinite {
            self.livePulseDrawerWidth = Double(LivePulseLayout.clampDrawerWidth(CGFloat(savedDrawerWidth)))
        } else {
            self.livePulseDrawerWidth = Double(LivePulseLayout.drawerDefaultWidth)
        }

        if let rawDelay = defaults.object(forKey: Keys.livePulseSpoilerDelay) as? Int,
           let parsedDelay = SpoilerDelayOption(rawValue: rawDelay) {
            self.livePulseSpoilerDelay = parsedDelay
        } else {
            self.livePulseSpoilerDelay = .off
        }

        if let rawLeagues = defaults.stringArray(forKey: Keys.livePulseEnabledLeagues) {
            self.livePulseEnabledLeagues = rawLeagues.compactMap(SportsLeague.init(rawValue:))
        } else {
            self.livePulseEnabledLeagues = SportsLeague.defaultEnabledLeagues
        }

        if let rawPriority = defaults.stringArray(forKey: Keys.livePulseLeaguePriority) {
            self.livePulseLeaguePriority = SportsLeague.normalizedPriority(rawPriority.compactMap(SportsLeague.init(rawValue:)))
        } else {
            self.livePulseLeaguePriority = SportsLeague.normalizedPriority([.nfl, .nba, .mlb, .nhl])
        }

        self.livePulseStreamFocusOnly = defaults.object(forKey: Keys.livePulseStreamFocusOnly) as? Bool ?? false

        self.livePulseShowMarkets = defaults.object(forKey: Keys.livePulseShowMarkets) as? Bool ?? true
        self.livePulseSleeperUsername = defaults.string(forKey: Keys.livePulseSleeperUsername) ?? ""

        if let data = defaults.data(forKey: Keys.livePulseFantasyLeagues),
           let decoded = try? JSONDecoder().decode([FantasyLeagueConfig].self, from: data) {
            self.livePulseFantasyLeagues = decoded
        } else {
            self.livePulseFantasyLeagues = []
        }

        self.livePulseMenuBarPin = defaults.object(forKey: Keys.livePulseMenuBarPin) as? Bool ?? false
        self.livePulseScoringFlashes = defaults.object(forKey: Keys.livePulseScoringFlashes) as? Bool ?? false
        self.rydEnabled = defaults.object(forKey: Keys.rydEnabled) as? Bool ?? false
        self.videoAspectFillEnabled = defaults.object(forKey: Keys.videoAspectFillEnabled) as? Bool ?? false
        self.livePulseMaskScores = defaults.object(forKey: Keys.livePulseMaskScores) as? Bool ?? false
        let storedSmartAudioFocus = defaults.object(forKey: Keys.smartAudioFocusEnabled) as? Bool ?? false
        self.smartAudioFocusEnabled = isLivePulseEnabled ? storedSmartAudioFocus : false
        self.channelInboxHideWatched = defaults.object(forKey: Keys.channelInboxHideWatched) as? Bool ?? false

        if let data = defaults.data(forKey: Keys.channelInboxFilter),
           let decoded = try? JSONDecoder().decode(ChannelInboxFilter.self, from: data) {
            self.channelInboxFilter = decoded
        } else {
            self.channelInboxFilter = .all
        }

        if let data = defaults.data(forKey: Keys.watchQueue),
           let decoded = try? JSONDecoder().decode([WatchQueueItem].self, from: data) {
            self.watchQueue = Array(decoded.prefix(WatchQueuePolicy.maxItems))
        } else {
            self.watchQueue = []
        }

        if let savedWatched = defaults.stringArray(forKey: Keys.watchedInboxVideoIDs) {
            self.watchedInboxVideoIDs = Self.boundedWatchedInboxIDs(savedWatched)
        } else {
            self.watchedInboxVideoIDs = []
        }

        if let data = defaults.data(forKey: Keys.videoNotesByVideoID),
           let decoded = try? JSONDecoder().decode([String: VideoNoteEntry].self, from: data) {
            self.videoNotesByVideoID = Self.boundedVideoNotes(decoded)
        } else {
            self.videoNotesByVideoID = [:]
        }

        if let data = defaults.data(forKey: Keys.channelSurfHistory),
           let decoded = try? JSONDecoder().decode([ChannelSurfEntry].self, from: data) {
            self.channelSurfHistory = ChannelSurfHistory.sanitize(decoded)
        } else {
            self.channelSurfHistory = []
        }

        if let data = defaults.data(forKey: Keys.streamingProfiles) {
            self.streamingProfiles = StreamingProfileCatalog.decode(from: data)
        } else {
            self.streamingProfiles = [StreamingProfileCatalog.defaultProfile]
        }

        if let data = defaults.data(forKey: Keys.gameReminders) {
            self.gameReminders = GameReminderStoreCodec.decode(from: data)
        } else {
            self.gameReminders = []
        }

        if let savedChatWidth = defaults.object(forKey: Keys.liveChatDrawerWidth) as? Double,
           savedChatWidth.isFinite {
            self.liveChatDrawerWidth = Double(LiveChatLayout.clampWidth(CGFloat(savedChatWidth)))
        } else {
            self.liveChatDrawerWidth = Double(LiveChatLayout.defaultWidth)
        }

        if let data = defaults.data(forKey: Keys.capturedSubscriptionFeedItemsByProfile),
           let decoded = try? JSONDecoder().decode([String: [SubscriptionFeedItem]].self, from: data) {
            self.capturedSubscriptionFeedItemsByProfile = Self.sanitizedCapturedSubscriptionFeedItemsByProfile(decoded)
        } else {
            self.capturedSubscriptionFeedItemsByProfile = [:]
        }
    }

    public var preferredColorScheme: ColorScheme? {
        switch appearance {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }

    public var isEffectivelyDark: Bool {
        switch appearance {
        case .dark:
            return true
        case .light:
            return false
        case .system:
            let match = NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
            return match == .darkAqua
        }
    }

    public func applyAppearance() {
        guard let app = NSApp else { return }
        switch appearance {
        case .system:
            app.appearance = nil
        case .dark:
            app.appearance = NSAppearance(named: .darkAqua)
        case .light:
            app.appearance = NSAppearance(named: .aqua)
        }
    }

    public var resolvedHolidayThemeID: HolidayThemeID {
        holidayThemeSelection.resolvedThemeID(calendarHoliday: calendarHolidayThemeID)
    }

    public var activeHolidayPalette: HolidayThemePalette {
        HolidayThemeCatalog.palette(for: resolvedHolidayThemeID)
    }

    @discardableResult
    public func refreshCalendarHolidayIfNeeded(now: Date = Date(), calendar: Calendar = .current) -> Bool {
        let next = HolidayCalendarEngine.activeHoliday(for: now, calendar: calendar)
        guard next != calendarHolidayThemeID else { return false }
        calendarHolidayThemeID = next
        onHolidayThemeDidChange?()
        return true
    }

    public func distractionFreeConfig(
        focusMode: Bool,
        miniPlayer: Bool,
        multiviewTile: Bool = false,
        qualityOverride: PreferredVideoQuality? = nil,
        cleanBoxBypassed: Bool = false,
        aspectFill: Bool = false
    ) -> DistractionFreeConfig {
        DistractionFreeConfig(
            hideShorts: hideShorts,
            redirectShortsToWatch: redirectShortsToWatch,
            cleanWebChrome: cleanWebChrome,
            hideWebHeader: hideWebHeader,
            autoTheaterMode: autoTheaterMode,
            hideEndScreens: hideEndScreens,
            hideWatchRecommendations: hideWatchRecommendations,
            hideComments: hideComments,
            hideHomeFeed: hideHomeFeed,
            disableAmbientMode: disableAmbientMode || multiviewTile,
            autoDismissContinueWatching: autoDismissContinueWatching,
            preferOriginalAudio: preferOriginalAudio,
            preferredQuality: qualityOverride ?? preferredQuality,
            defaultPlaybackRate: defaultPlaybackRate,
            sponsorBlockEnabled: sponsorBlockEnabled,
            appearance: appearance,
            focusModeActive: focusMode,
            miniPlayerActive: miniPlayer,
            multiviewTileActive: multiviewTile,
            cleanBoxStreamingPlayers: cleanBoxStreamingPlayers,
            cleanBoxBypassed: cleanBoxBypassed,
            contentFilterKeywords: contentFilterConfig.effectiveBlockedKeywords,
            contentFilterChannels: contentFilterConfig.effectiveBlockedChannels,
            aspectFill: aspectFill
        )
    }

    public func effectiveGlobalHotKeyBinding(for action: GlobalHotKeyAction) -> GlobalHotKeyBinding {
        if let custom = globalHotKeyBindings[action.rawValue], custom.isValid {
            return custom
        }
        return action.defaultBinding
    }

    public func isCustomGlobalHotKeyBinding(_ action: GlobalHotKeyAction) -> Bool {
        guard let custom = globalHotKeyBindings[action.rawValue], custom.isValid else {
            return false
        }
        return custom != action.defaultBinding
    }

    public func globalHotKeyConflict(
        for binding: GlobalHotKeyBinding,
        excluding action: GlobalHotKeyAction
    ) -> GlobalHotKeyAction? {
        guard binding.isValid else { return nil }
        for candidate in GlobalHotKeyAction.allCases where candidate != action {
            if effectiveGlobalHotKeyBinding(for: candidate) == binding {
                return candidate
            }
        }
        return nil
    }

    public func setGlobalHotKeyBinding(_ binding: GlobalHotKeyBinding?, for action: GlobalHotKeyAction) {
        guard let binding else {
            globalHotKeyBindings.removeValue(forKey: action.rawValue)
            return
        }
        guard binding.isValid else { return }
        if binding == action.defaultBinding {
            globalHotKeyBindings.removeValue(forKey: action.rawValue)
        } else {
            globalHotKeyBindings[action.rawValue] = binding
        }
    }

    public func resetAllGlobalHotKeyBindings() {
        globalHotKeyBindings = [:]
    }

    private static func sanitizedGlobalHotKeyBindings(
        _ raw: [String: GlobalHotKeyBinding]
    ) -> [String: GlobalHotKeyBinding] {
        var result: [String: GlobalHotKeyBinding] = [:]
        for (key, binding) in raw {
            guard let action = GlobalHotKeyAction(rawValue: key),
                  binding.isValid,
                  binding != action.defaultBinding else {
                continue
            }
            result[key] = binding
        }
        return result
    }

    public func clearLocalHistory() {
        continueWatching = []
        watchedChannels = []
        savedMultiviewPresets = []
        channelSurfHistory = []
        capturedSubscriptionFeedItemsByProfile = [:]
    }

    public func capturedSubscriptionItems(for profileID: UUID) -> [SubscriptionFeedItem] {
        let key = Self.normalizedProfileStorageKey(for: profileID)
        return capturedSubscriptionFeedItemsByProfile[key] ?? []
    }

    public func updateCapturedSubscriptionItems(_ items: [SubscriptionFeedItem], for profileID: UUID) {
        let key = Self.normalizedProfileStorageKey(for: profileID)
        let bounded = Self.boundedCapturedSubscriptionItems(items)
        var next = capturedSubscriptionFeedItemsByProfile
        if bounded.isEmpty {
            next.removeValue(forKey: key)
        } else {
            next[key] = bounded
        }
        if next != capturedSubscriptionFeedItemsByProfile {
            capturedSubscriptionFeedItemsByProfile = next
        }
    }

    public func clearCapturedSubscriptionItems(for profileID: UUID) {
        let key = Self.normalizedProfileStorageKey(for: profileID)
        guard capturedSubscriptionFeedItemsByProfile[key] != nil else { return }
        var next = capturedSubscriptionFeedItemsByProfile
        next.removeValue(forKey: key)
        capturedSubscriptionFeedItemsByProfile = next
    }

    public func clearAllCapturedSubscriptionItems() {
        guard !capturedSubscriptionFeedItemsByProfile.isEmpty else { return }
        capturedSubscriptionFeedItemsByProfile = [:]
    }

    private func saveGlobalHotKeyBindings() {
        if globalHotKeyBindings.isEmpty {
            if defaults.object(forKey: Keys.globalHotKeyBindings) != nil {
                defaults.removeObject(forKey: Keys.globalHotKeyBindings)
            }
        } else if let data = try? JSONEncoder().encode(globalHotKeyBindings) {
            defaults.set(data, forKey: Keys.globalHotKeyBindings)
        }
    }

    private func saveMultiviewPresets() {
        if let data = try? JSONEncoder().encode(savedMultiviewPresets) {
            defaults.set(data, forKey: Keys.savedMultiviewPresets)
        }
    }

    private func saveWorkspaces() {
        if let data = WindowWorkspaceCodec.encodeWorkspaces(savedWorkspaces) {
            defaults.set(data, forKey: Keys.savedWorkspaces)
        }
    }

    private func savePinnedItems() {
        if let data = try? JSONEncoder().encode(pinnedItems) {
            defaults.set(data, forKey: Keys.pinnedItems)
        }
    }

    private func savePinnedFolders() {
        if let data = try? JSONEncoder().encode(pinnedFolders) {
            defaults.set(data, forKey: Keys.pinnedFolders)
        }
    }

    private func saveContinueWatching() {
        if let data = try? JSONEncoder().encode(continueWatching) {
            defaults.set(data, forKey: Keys.continueWatching)
        }
    }

    private func saveWatchedChannels() {
        if let data = try? JSONEncoder().encode(watchedChannels) {
            defaults.set(data, forKey: Keys.watchedChannels)
        }
    }

    private func saveLivePulseFantasyLeagues() {
        if let data = try? JSONEncoder().encode(livePulseFantasyLeagues) {
            defaults.set(data, forKey: Keys.livePulseFantasyLeagues)
        }
    }

    private func saveContentFilterConfig() {
        if let data = try? JSONEncoder().encode(contentFilterConfig) {
            defaults.set(data, forKey: Keys.contentFilterConfig)
        }
    }

    private func saveVideoBookmarks() {
        if let data = try? JSONEncoder().encode(videoBookmarks) {
            defaults.set(data, forKey: Keys.videoBookmarks)
        }
    }

    private func saveChannelInboxFilter() {
        if let data = try? JSONEncoder().encode(channelInboxFilter) {
            defaults.set(data, forKey: Keys.channelInboxFilter)
        }
    }

    private func saveWatchQueue() {
        if let data = try? JSONEncoder().encode(watchQueue) {
            defaults.set(data, forKey: Keys.watchQueue)
        }
    }

    private func saveVideoNotesByVideoID() {
        if let data = try? JSONEncoder().encode(videoNotesByVideoID) {
            defaults.set(data, forKey: Keys.videoNotesByVideoID)
        }
    }

    private func saveChannelSurfHistory() {
        if let data = try? JSONEncoder().encode(channelSurfHistory) {
            defaults.set(data, forKey: Keys.channelSurfHistory)
        }
    }

    private func saveStreamingProfiles() {
        if let data = StreamingProfileCatalog.encode(streamingProfiles) {
            defaults.set(data, forKey: Keys.streamingProfiles)
        }
    }

    private func saveGameReminders() {
        if gameReminders.isEmpty {
            if defaults.object(forKey: Keys.gameReminders) != nil {
                defaults.removeObject(forKey: Keys.gameReminders)
            }
        } else if let data = GameReminderStoreCodec.encode(gameReminders) {
            defaults.set(data, forKey: Keys.gameReminders)
        }
    }

    private func saveCapturedSubscriptionFeedItemsByProfile() {
        if capturedSubscriptionFeedItemsByProfile.isEmpty {
            if defaults.object(forKey: Keys.capturedSubscriptionFeedItemsByProfile) != nil {
                defaults.removeObject(forKey: Keys.capturedSubscriptionFeedItemsByProfile)
            }
        } else if let data = try? JSONEncoder().encode(capturedSubscriptionFeedItemsByProfile) {
            defaults.set(data, forKey: Keys.capturedSubscriptionFeedItemsByProfile)
        }
    }

    private static func normalizedProfileStorageKey(for profileID: UUID) -> String {
        let resolvedID = StreamingProfileCatalog.isAllZeroUUID(profileID)
            ? StreamingProfileCatalog.defaultProfileID
            : profileID
        return resolvedID.uuidString
    }

    private static func boundedCapturedSubscriptionItems(_ items: [SubscriptionFeedItem]) -> [SubscriptionFeedItem] {
        var result: [SubscriptionFeedItem] = []
        var seen: Set<String> = []
        for item in items {
            guard !item.videoID.isEmpty,
                  !item.title.isEmpty,
                  seen.insert(item.videoID).inserted else {
                continue
            }
            result.append(item)
            if result.count >= 40 {
                break
            }
        }
        return result
    }

    private static func sanitizedCapturedSubscriptionFeedItemsByProfile(
        _ raw: [String: [SubscriptionFeedItem]]
    ) -> [String: [SubscriptionFeedItem]] {
        var sanitized: [String: [SubscriptionFeedItem]] = [:]
        for (rawKey, items) in raw {
            guard let uuid = UUID(uuidString: rawKey) else { continue }
            let key = normalizedProfileStorageKey(for: uuid)
            let bounded = boundedCapturedSubscriptionItems(items)
            if !bounded.isEmpty {
                sanitized[key] = bounded
            }
        }
        return sanitized
    }

    private static func boundedWatchedInboxIDs(_ raw: [String]) -> [String] {
        var deduped: [String] = []
        var seen: Set<String> = []
        for id in raw.reversed() {
            let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { continue }
            deduped.append(trimmed)
        }
        deduped.reverse()
        if deduped.count > 500 {
            return Array(deduped.suffix(500))
        }
        return deduped
    }

    private static func boundedVideoNotes(_ raw: [String: VideoNoteEntry]) -> [String: VideoNoteEntry] {
        guard raw.count > 200 else { return raw }
        let sorted = raw.sorted { lhs, rhs in
            if lhs.value.updatedAt != rhs.value.updatedAt {
                return lhs.value.updatedAt > rhs.value.updatedAt
            }
            return lhs.key < rhs.key
        }
        var result: [String: VideoNoteEntry] = [:]
        result.reserveCapacity(200)
        for (key, entry) in sorted.prefix(200) {
            result[key] = entry
        }
        return result
    }
}
