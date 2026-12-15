import Foundation

/// Strategy applied when importing a portable `.glassgrid` sync bundle into local state.
public enum GlassGridSyncImportMode: String, CaseIterable, Codable, Sendable {
    case merge
    case replace
}

/// Strictly non-secret user preferences exported in a `.glassgrid` backup/sync bundle.
/// Excludes all tokens, cookies, signed-in service flags, automation/HTTP/hotkey privileges,
/// machine-local window frames, Sleeper/fantasy usernames, and Channel-Surf history.
public struct GlassGridSyncSettings: Codable, Equatable, Sendable {
    // Appearance & Chrome
    public var appearance: AppAppearance
    public var holidayThemeSelection: HolidayThemeSelection
    public var holidayEffectsIntensity: HolidayEffectsIntensity
    public var alwaysShowTabBar: Bool
    public var isSidebarVisible: Bool
    public var compactHeaderMode: Bool
    public var showHomeShelf: Bool
    public var useNativeHomeScreen: Bool
    public var showMenuBarControls: Bool
    public var notchMediaHUDEnabled: Bool

    // Startup & Window Behavior
    public var startupDestination: StartupDestination
    public var restoreTabsOnLaunch: Bool
    public var openExternalLinksInBrowser: Bool
    public var searchAutocompleteEnabled: Bool
    public var singleViewAutoPauseEnabled: Bool
    public var autoPauseOnSystemEvents: Bool
    public var miniPlayerAllSpaces: Bool
    public var autoMiniPlayerOnLeave: Bool
    public var miniPlayerOpacity: Double
    public var miniPlayerPeekAwayEnabled: Bool
    public var miniPlayerNightDimmerLevel: Double

    // Playback & Multiview
    public var preferredQuality: PreferredVideoQuality
    public var defaultPlaybackRate: Double
    public var videoAspectFillEnabled: Bool
    public var preferOriginalAudio: Bool
    public var multiviewQualityCeiling: MultiviewQualityCeiling
    public var multiviewAudioDuckingEnabled: Bool
    public var multiviewDuckVolumePercent: Int

    // Distraction-Free & Content Enhancement
    public var hideShorts: Bool
    public var redirectShortsToWatch: Bool
    public var cleanWebChrome: Bool
    public var cleanBoxStreamingPlayers: Bool
    public var hideWebHeader: Bool
    public var autoTheaterMode: Bool
    public var hideEndScreens: Bool
    public var hideWatchRecommendations: Bool
    public var hideComments: Bool
    public var hideHomeFeed: Bool
    public var disableAmbientMode: Bool
    public var autoDismissContinueWatching: Bool
    public var sponsorBlockEnabled: Bool
    public var sponsorBlockCategories: [String]
    public var deArrowEnabled: Bool
    public var deArrowThumbnailsEnabled: Bool
    public var rydEnabled: Bool
    public var contentFilterConfig: ContentFilterConfig

    // Live Pulse Display Preferences (zero usernames or private fantasy configs)
    public var livePulseEnabled: Bool
    public var livePulseShowTicker: Bool
    public var livePulseShowDrawer: Bool
    public var livePulseDrawerWidth: Double
    public var livePulseSpoilerDelay: SpoilerDelayOption
    public var livePulseEnabledLeagues: [SportsLeague]
    public var livePulseLeaguePriority: [SportsLeague]
    public var livePulseStreamFocusOnly: Bool
    public var livePulseShowMarkets: Bool
    public var livePulseMenuBarPin: Bool
    public var livePulseScoringFlashes: Bool
    public var livePulseMaskScores: Bool
    public var smartAudioFocusEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case appearance
        case holidayThemeSelection
        case holidayEffectsIntensity
        case alwaysShowTabBar
        case isSidebarVisible
        case compactHeaderMode
        case showHomeShelf
        case useNativeHomeScreen
        case showMenuBarControls
        case notchMediaHUDEnabled
        case startupDestination
        case restoreTabsOnLaunch
        case openExternalLinksInBrowser
        case searchAutocompleteEnabled
        case singleViewAutoPauseEnabled
        case autoPauseOnSystemEvents
        case miniPlayerAllSpaces
        case autoMiniPlayerOnLeave
        case miniPlayerOpacity
        case miniPlayerPeekAwayEnabled
        case miniPlayerNightDimmerLevel
        case preferredQuality
        case defaultPlaybackRate
        case videoAspectFillEnabled
        case preferOriginalAudio
        case multiviewQualityCeiling
        case multiviewAudioDuckingEnabled
        case multiviewDuckVolumePercent
        case hideShorts
        case redirectShortsToWatch
        case cleanWebChrome
        case cleanBoxStreamingPlayers
        case hideWebHeader
        case autoTheaterMode
        case hideEndScreens
        case hideWatchRecommendations
        case hideComments
        case hideHomeFeed
        case disableAmbientMode
        case autoDismissContinueWatching
        case sponsorBlockEnabled
        case sponsorBlockCategories
        case deArrowEnabled
        case deArrowThumbnailsEnabled
        case rydEnabled
        case contentFilterConfig
        case livePulseEnabled
        case livePulseShowTicker
        case livePulseShowDrawer
        case livePulseDrawerWidth
        case livePulseSpoilerDelay
        case livePulseEnabledLeagues
        case livePulseLeaguePriority
        case livePulseStreamFocusOnly
        case livePulseShowMarkets
        case livePulseMenuBarPin
        case livePulseScoringFlashes
        case livePulseMaskScores
        case smartAudioFocusEnabled
    }

    public init(
        appearance: AppAppearance = .system,
        holidayThemeSelection: HolidayThemeSelection = .auto,
        holidayEffectsIntensity: HolidayEffectsIntensity = .subtle,
        alwaysShowTabBar: Bool = false,
        isSidebarVisible: Bool = true,
        compactHeaderMode: Bool = false,
        showHomeShelf: Bool = true,
        useNativeHomeScreen: Bool = true,
        showMenuBarControls: Bool = true,
        notchMediaHUDEnabled: Bool = false,
        startupDestination: StartupDestination = .home,
        restoreTabsOnLaunch: Bool = true,
        openExternalLinksInBrowser: Bool = true,
        searchAutocompleteEnabled: Bool = true,
        singleViewAutoPauseEnabled: Bool = false,
        autoPauseOnSystemEvents: Bool = true,
        miniPlayerAllSpaces: Bool = true,
        autoMiniPlayerOnLeave: Bool = true,
        miniPlayerOpacity: Double = 1.0,
        miniPlayerPeekAwayEnabled: Bool = false,
        miniPlayerNightDimmerLevel: Double = 0.0,
        preferredQuality: PreferredVideoQuality = .auto,
        defaultPlaybackRate: Double = 1.0,
        videoAspectFillEnabled: Bool = false,
        preferOriginalAudio: Bool = true,
        multiviewQualityCeiling: MultiviewQualityCeiling = .auto,
        multiviewAudioDuckingEnabled: Bool = false,
        multiviewDuckVolumePercent: Int = MultiviewAudioMixer.defaultDuckVolumePercent,
        hideShorts: Bool = true,
        redirectShortsToWatch: Bool = true,
        cleanWebChrome: Bool = true,
        cleanBoxStreamingPlayers: Bool = true,
        hideWebHeader: Bool = false,
        autoTheaterMode: Bool = true,
        hideEndScreens: Bool = true,
        hideWatchRecommendations: Bool = false,
        hideComments: Bool = false,
        hideHomeFeed: Bool = false,
        disableAmbientMode: Bool = true,
        autoDismissContinueWatching: Bool = true,
        sponsorBlockEnabled: Bool = false,
        sponsorBlockCategories: [String] = SponsorSegmentCategory.defaultEnabled.map(\.rawValue),
        deArrowEnabled: Bool = false,
        deArrowThumbnailsEnabled: Bool = false,
        rydEnabled: Bool = false,
        contentFilterConfig: ContentFilterConfig = .empty,
        livePulseEnabled: Bool = false,
        livePulseShowTicker: Bool = false,
        livePulseShowDrawer: Bool = false,
        livePulseDrawerWidth: Double = Double(LivePulseLayout.drawerDefaultWidth),
        livePulseSpoilerDelay: SpoilerDelayOption = .off,
        livePulseEnabledLeagues: [SportsLeague] = SportsLeague.defaultEnabledLeagues,
        livePulseLeaguePriority: [SportsLeague] = SportsLeague.normalizedPriority([.nfl, .nba, .mlb, .nhl]),
        livePulseStreamFocusOnly: Bool = false,
        livePulseShowMarkets: Bool = true,
        livePulseMenuBarPin: Bool = false,
        livePulseScoringFlashes: Bool = false,
        livePulseMaskScores: Bool = false,
        smartAudioFocusEnabled: Bool = false
    ) {
        self.appearance = appearance
        self.holidayThemeSelection = holidayThemeSelection
        self.holidayEffectsIntensity = holidayEffectsIntensity
        self.alwaysShowTabBar = alwaysShowTabBar
        self.isSidebarVisible = isSidebarVisible
        self.compactHeaderMode = compactHeaderMode
        self.showHomeShelf = showHomeShelf
        self.useNativeHomeScreen = useNativeHomeScreen
        self.showMenuBarControls = showMenuBarControls
        self.notchMediaHUDEnabled = notchMediaHUDEnabled
        self.startupDestination = startupDestination
        self.restoreTabsOnLaunch = restoreTabsOnLaunch
        self.openExternalLinksInBrowser = openExternalLinksInBrowser
        self.searchAutocompleteEnabled = searchAutocompleteEnabled
        self.singleViewAutoPauseEnabled = singleViewAutoPauseEnabled
        self.autoPauseOnSystemEvents = autoPauseOnSystemEvents
        self.miniPlayerAllSpaces = miniPlayerAllSpaces
        self.autoMiniPlayerOnLeave = autoMiniPlayerOnLeave
        self.miniPlayerOpacity = miniPlayerOpacity
        self.miniPlayerPeekAwayEnabled = miniPlayerPeekAwayEnabled
        self.miniPlayerNightDimmerLevel = miniPlayerNightDimmerLevel
        self.preferredQuality = preferredQuality
        self.defaultPlaybackRate = defaultPlaybackRate
        self.videoAspectFillEnabled = videoAspectFillEnabled
        self.preferOriginalAudio = preferOriginalAudio
        self.multiviewQualityCeiling = multiviewQualityCeiling
        self.multiviewAudioDuckingEnabled = multiviewAudioDuckingEnabled
        self.multiviewDuckVolumePercent = multiviewDuckVolumePercent
        self.hideShorts = hideShorts
        self.redirectShortsToWatch = redirectShortsToWatch
        self.cleanWebChrome = cleanWebChrome
        self.cleanBoxStreamingPlayers = cleanBoxStreamingPlayers
        self.hideWebHeader = hideWebHeader
        self.autoTheaterMode = autoTheaterMode
        self.hideEndScreens = hideEndScreens
        self.hideWatchRecommendations = hideWatchRecommendations
        self.hideComments = hideComments
        self.hideHomeFeed = hideHomeFeed
        self.disableAmbientMode = disableAmbientMode
        self.autoDismissContinueWatching = autoDismissContinueWatching
        self.sponsorBlockEnabled = sponsorBlockEnabled
        self.sponsorBlockCategories = sponsorBlockCategories
        self.deArrowEnabled = deArrowEnabled
        self.deArrowThumbnailsEnabled = deArrowThumbnailsEnabled
        self.rydEnabled = rydEnabled
        self.contentFilterConfig = contentFilterConfig
        self.livePulseEnabled = livePulseEnabled
        self.livePulseShowTicker = livePulseShowTicker
        self.livePulseShowDrawer = livePulseShowDrawer
        self.livePulseDrawerWidth = livePulseDrawerWidth
        self.livePulseSpoilerDelay = livePulseSpoilerDelay
        self.livePulseEnabledLeagues = livePulseEnabledLeagues
        self.livePulseLeaguePriority = livePulseLeaguePriority
        self.livePulseStreamFocusOnly = livePulseStreamFocusOnly
        self.livePulseShowMarkets = livePulseShowMarkets
        self.livePulseMenuBarPin = livePulseMenuBarPin
        self.livePulseScoringFlashes = livePulseScoringFlashes
        self.livePulseMaskScores = livePulseMaskScores
        self.smartAudioFocusEnabled = smartAudioFocusEnabled
        self = self.sanitized()
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = GlassGridSyncSettings()
        self.init(
            appearance: try c.decodeIfPresent(AppAppearance.self, forKey: .appearance) ?? defaults.appearance,
            holidayThemeSelection: try c.decodeIfPresent(HolidayThemeSelection.self, forKey: .holidayThemeSelection) ?? defaults.holidayThemeSelection,
            holidayEffectsIntensity: try c.decodeIfPresent(HolidayEffectsIntensity.self, forKey: .holidayEffectsIntensity) ?? defaults.holidayEffectsIntensity,
            alwaysShowTabBar: try c.decodeIfPresent(Bool.self, forKey: .alwaysShowTabBar) ?? defaults.alwaysShowTabBar,
            isSidebarVisible: try c.decodeIfPresent(Bool.self, forKey: .isSidebarVisible) ?? defaults.isSidebarVisible,
            compactHeaderMode: try c.decodeIfPresent(Bool.self, forKey: .compactHeaderMode) ?? defaults.compactHeaderMode,
            showHomeShelf: try c.decodeIfPresent(Bool.self, forKey: .showHomeShelf) ?? defaults.showHomeShelf,
            useNativeHomeScreen: try c.decodeIfPresent(Bool.self, forKey: .useNativeHomeScreen) ?? defaults.useNativeHomeScreen,
            showMenuBarControls: try c.decodeIfPresent(Bool.self, forKey: .showMenuBarControls) ?? defaults.showMenuBarControls,
            notchMediaHUDEnabled: try c.decodeIfPresent(Bool.self, forKey: .notchMediaHUDEnabled) ?? defaults.notchMediaHUDEnabled,
            startupDestination: try c.decodeIfPresent(StartupDestination.self, forKey: .startupDestination) ?? defaults.startupDestination,
            restoreTabsOnLaunch: try c.decodeIfPresent(Bool.self, forKey: .restoreTabsOnLaunch) ?? defaults.restoreTabsOnLaunch,
            openExternalLinksInBrowser: try c.decodeIfPresent(Bool.self, forKey: .openExternalLinksInBrowser) ?? defaults.openExternalLinksInBrowser,
            searchAutocompleteEnabled: try c.decodeIfPresent(Bool.self, forKey: .searchAutocompleteEnabled) ?? defaults.searchAutocompleteEnabled,
            singleViewAutoPauseEnabled: try c.decodeIfPresent(Bool.self, forKey: .singleViewAutoPauseEnabled) ?? defaults.singleViewAutoPauseEnabled,
            autoPauseOnSystemEvents: try c.decodeIfPresent(Bool.self, forKey: .autoPauseOnSystemEvents) ?? defaults.autoPauseOnSystemEvents,
            miniPlayerAllSpaces: try c.decodeIfPresent(Bool.self, forKey: .miniPlayerAllSpaces) ?? defaults.miniPlayerAllSpaces,
            autoMiniPlayerOnLeave: try c.decodeIfPresent(Bool.self, forKey: .autoMiniPlayerOnLeave) ?? defaults.autoMiniPlayerOnLeave,
            miniPlayerOpacity: try c.decodeIfPresent(Double.self, forKey: .miniPlayerOpacity) ?? defaults.miniPlayerOpacity,
            miniPlayerPeekAwayEnabled: try c.decodeIfPresent(Bool.self, forKey: .miniPlayerPeekAwayEnabled) ?? defaults.miniPlayerPeekAwayEnabled,
            miniPlayerNightDimmerLevel: try c.decodeIfPresent(Double.self, forKey: .miniPlayerNightDimmerLevel) ?? defaults.miniPlayerNightDimmerLevel,
            preferredQuality: try c.decodeIfPresent(PreferredVideoQuality.self, forKey: .preferredQuality) ?? defaults.preferredQuality,
            defaultPlaybackRate: try c.decodeIfPresent(Double.self, forKey: .defaultPlaybackRate) ?? defaults.defaultPlaybackRate,
            videoAspectFillEnabled: try c.decodeIfPresent(Bool.self, forKey: .videoAspectFillEnabled) ?? defaults.videoAspectFillEnabled,
            preferOriginalAudio: try c.decodeIfPresent(Bool.self, forKey: .preferOriginalAudio) ?? defaults.preferOriginalAudio,
            multiviewQualityCeiling: try c.decodeIfPresent(MultiviewQualityCeiling.self, forKey: .multiviewQualityCeiling) ?? defaults.multiviewQualityCeiling,
            multiviewAudioDuckingEnabled: try c.decodeIfPresent(Bool.self, forKey: .multiviewAudioDuckingEnabled) ?? defaults.multiviewAudioDuckingEnabled,
            multiviewDuckVolumePercent: try c.decodeIfPresent(Int.self, forKey: .multiviewDuckVolumePercent) ?? defaults.multiviewDuckVolumePercent,
            hideShorts: try c.decodeIfPresent(Bool.self, forKey: .hideShorts) ?? defaults.hideShorts,
            redirectShortsToWatch: try c.decodeIfPresent(Bool.self, forKey: .redirectShortsToWatch) ?? defaults.redirectShortsToWatch,
            cleanWebChrome: try c.decodeIfPresent(Bool.self, forKey: .cleanWebChrome) ?? defaults.cleanWebChrome,
            cleanBoxStreamingPlayers: try c.decodeIfPresent(Bool.self, forKey: .cleanBoxStreamingPlayers) ?? defaults.cleanBoxStreamingPlayers,
            hideWebHeader: try c.decodeIfPresent(Bool.self, forKey: .hideWebHeader) ?? defaults.hideWebHeader,
            autoTheaterMode: try c.decodeIfPresent(Bool.self, forKey: .autoTheaterMode) ?? defaults.autoTheaterMode,
            hideEndScreens: try c.decodeIfPresent(Bool.self, forKey: .hideEndScreens) ?? defaults.hideEndScreens,
            hideWatchRecommendations: try c.decodeIfPresent(Bool.self, forKey: .hideWatchRecommendations) ?? defaults.hideWatchRecommendations,
            hideComments: try c.decodeIfPresent(Bool.self, forKey: .hideComments) ?? defaults.hideComments,
            hideHomeFeed: try c.decodeIfPresent(Bool.self, forKey: .hideHomeFeed) ?? defaults.hideHomeFeed,
            disableAmbientMode: try c.decodeIfPresent(Bool.self, forKey: .disableAmbientMode) ?? defaults.disableAmbientMode,
            autoDismissContinueWatching: try c.decodeIfPresent(Bool.self, forKey: .autoDismissContinueWatching) ?? defaults.autoDismissContinueWatching,
            sponsorBlockEnabled: try c.decodeIfPresent(Bool.self, forKey: .sponsorBlockEnabled) ?? defaults.sponsorBlockEnabled,
            sponsorBlockCategories: try c.decodeIfPresent([String].self, forKey: .sponsorBlockCategories) ?? defaults.sponsorBlockCategories,
            deArrowEnabled: try c.decodeIfPresent(Bool.self, forKey: .deArrowEnabled) ?? defaults.deArrowEnabled,
            deArrowThumbnailsEnabled: try c.decodeIfPresent(Bool.self, forKey: .deArrowThumbnailsEnabled) ?? defaults.deArrowThumbnailsEnabled,
            rydEnabled: try c.decodeIfPresent(Bool.self, forKey: .rydEnabled) ?? defaults.rydEnabled,
            contentFilterConfig: try c.decodeIfPresent(ContentFilterConfig.self, forKey: .contentFilterConfig) ?? defaults.contentFilterConfig,
            livePulseEnabled: try c.decodeIfPresent(Bool.self, forKey: .livePulseEnabled) ?? defaults.livePulseEnabled,
            livePulseShowTicker: try c.decodeIfPresent(Bool.self, forKey: .livePulseShowTicker) ?? defaults.livePulseShowTicker,
            livePulseShowDrawer: try c.decodeIfPresent(Bool.self, forKey: .livePulseShowDrawer) ?? defaults.livePulseShowDrawer,
            livePulseDrawerWidth: try c.decodeIfPresent(Double.self, forKey: .livePulseDrawerWidth) ?? defaults.livePulseDrawerWidth,
            livePulseSpoilerDelay: try c.decodeIfPresent(SpoilerDelayOption.self, forKey: .livePulseSpoilerDelay) ?? defaults.livePulseSpoilerDelay,
            livePulseEnabledLeagues: try c.decodeIfPresent([SportsLeague].self, forKey: .livePulseEnabledLeagues) ?? defaults.livePulseEnabledLeagues,
            livePulseLeaguePriority: try c.decodeIfPresent([SportsLeague].self, forKey: .livePulseLeaguePriority) ?? defaults.livePulseLeaguePriority,
            livePulseStreamFocusOnly: try c.decodeIfPresent(Bool.self, forKey: .livePulseStreamFocusOnly) ?? defaults.livePulseStreamFocusOnly,
            livePulseShowMarkets: try c.decodeIfPresent(Bool.self, forKey: .livePulseShowMarkets) ?? defaults.livePulseShowMarkets,
            livePulseMenuBarPin: try c.decodeIfPresent(Bool.self, forKey: .livePulseMenuBarPin) ?? defaults.livePulseMenuBarPin,
            livePulseScoringFlashes: try c.decodeIfPresent(Bool.self, forKey: .livePulseScoringFlashes) ?? defaults.livePulseScoringFlashes,
            livePulseMaskScores: try c.decodeIfPresent(Bool.self, forKey: .livePulseMaskScores) ?? defaults.livePulseMaskScores,
            smartAudioFocusEnabled: try c.decodeIfPresent(Bool.self, forKey: .smartAudioFocusEnabled) ?? defaults.smartAudioFocusEnabled
        )
    }

    public func sanitized() -> GlassGridSyncSettings {
        var copy = self
        copy.miniPlayerOpacity = copy.miniPlayerOpacity.isFinite
            ? min(max(copy.miniPlayerOpacity, 0.40), 1.0)
            : 1.0
        copy.miniPlayerNightDimmerLevel = copy.miniPlayerNightDimmerLevel.isFinite
            ? min(max(copy.miniPlayerNightDimmerLevel, 0.0), 0.40)
            : 0.0
        copy.defaultPlaybackRate = copy.defaultPlaybackRate.isFinite
            ? min(max(copy.defaultPlaybackRate, 0.25), 4.0)
            : 1.0
        copy.multiviewDuckVolumePercent = MultiviewAudioMixer.clampDuckVolume(copy.multiviewDuckVolumePercent)
        let validCategories = Set(SponsorSegmentCategory.allCases.map(\.rawValue))
        let cleanCategories = Array(
            Set(
                copy.sponsorBlockCategories
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                    .filter { validCategories.contains($0) }
            )
        ).sorted()
        copy.sponsorBlockCategories = cleanCategories.isEmpty
            ? SponsorSegmentCategory.defaultEnabled.map(\.rawValue)
            : cleanCategories

        let cleanChannels = Array(
            copy.contentFilterConfig.blockedChannels
                .map { AgentSecurity.sanitizeWebText($0, maxLength: AgentSecurity.maxChannelNameLength).text }
                .filter { !$0.isEmpty }
                .prefix(200)
        )
        let cleanKeywords = Array(
            copy.contentFilterConfig.blockedKeywords
                .map { AgentSecurity.sanitizeWebText($0, maxLength: AgentSecurity.maxChannelNameLength).text }
                .filter { !$0.isEmpty }
                .prefix(200)
        )
        copy.contentFilterConfig = ContentFilterConfig(
            isEnabled: copy.contentFilterConfig.isEnabled,
            blockedChannels: cleanChannels,
            blockedKeywords: cleanKeywords
        )

        let rawDrawer = copy.livePulseDrawerWidth.isFinite
            ? CGFloat(copy.livePulseDrawerWidth)
            : LivePulseLayout.drawerDefaultWidth
        copy.livePulseDrawerWidth = Double(LivePulseLayout.clampDrawerWidth(rawDrawer))

        var seenLeagues = Set<SportsLeague>()
        copy.livePulseEnabledLeagues = copy.livePulseEnabledLeagues.filter { seenLeagues.insert($0).inserted }
        copy.livePulseLeaguePriority = SportsLeague.normalizedPriority(copy.livePulseLeaguePriority)

        if !copy.livePulseEnabled {
            copy.smartAudioFocusEnabled = false
        }
        return copy
    }
}

/// Summary counts for each collection inside a `.glassgrid` bundle.
public struct GlassGridSyncBundleCounts: Codable, Equatable, Sendable {
    public let savedWorkspaces: Int
    public let multiviewPresets: Int
    public let bookmarks: Int
    public let pinnedFolders: Int
    public let pinnedChannels: Int
    public let enabledServices: Int
    public let profiles: Int

    public init(
        savedWorkspaces: Int,
        multiviewPresets: Int,
        bookmarks: Int,
        pinnedFolders: Int,
        pinnedChannels: Int,
        enabledServices: Int,
        profiles: Int = 1
    ) {
        self.savedWorkspaces = savedWorkspaces
        self.multiviewPresets = multiviewPresets
        self.bookmarks = bookmarks
        self.pinnedFolders = pinnedFolders
        self.pinnedChannels = pinnedChannels
        self.enabledServices = enabledServices
        self.profiles = profiles
    }
}

/// Portable, zero-secret `.glassgrid` backup & multi-Mac sync bundle.
public struct GlassGridSyncBundle: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var appVersion: String
    public var exportedAt: Date
    public var savedWorkspaces: [WindowWorkspace]
    public var multiviewPresets: [MultiviewPreset]
    public var bookmarks: [VideoBookmark]
    public var pinnedFolders: [PinnedFolder]
    public var pinnedChannels: [PinnedItem]
    public var enabledServices: [String]
    public var settings: GlassGridSyncSettings
    public var profiles: [StreamingProfile]

    public init(
        schemaVersion: Int = GlassGridSyncBundleCodec.currentSchemaVersion,
        appVersion: String = GlassGridSyncBundleCodec.currentAppVersion,
        exportedAt: Date = Date(),
        savedWorkspaces: [WindowWorkspace] = [],
        multiviewPresets: [MultiviewPreset] = [],
        bookmarks: [VideoBookmark] = [],
        pinnedFolders: [PinnedFolder] = [],
        pinnedChannels: [PinnedItem] = [],
        enabledServices: [String] = StreamingServiceCatalog.defaultEnabledServiceIDs,
        settings: GlassGridSyncSettings = GlassGridSyncSettings(),
        profiles: [StreamingProfile] = []
    ) {
        self.schemaVersion = schemaVersion
        self.appVersion = appVersion
        self.exportedAt = exportedAt
        self.savedWorkspaces = savedWorkspaces
        self.multiviewPresets = multiviewPresets
        self.bookmarks = bookmarks
        self.pinnedFolders = pinnedFolders
        self.pinnedChannels = pinnedChannels
        self.enabledServices = enabledServices
        self.settings = settings.sanitized()
        self.profiles = profiles
    }

    public var counts: GlassGridSyncBundleCounts {
        GlassGridSyncBundleCounts(
            savedWorkspaces: savedWorkspaces.count,
            multiviewPresets: multiviewPresets.count,
            bookmarks: bookmarks.count,
            pinnedFolders: pinnedFolders.count,
            pinnedChannels: pinnedChannels.count,
            enabledServices: enabledServices.count,
            profiles: profiles.count
        )
    }
}

/// Summary returned by `GlassGridSyncBundleCodec.merge(existing:incoming:mode:)`.
public struct GlassGridSyncImportSummary: Equatable, Sendable {
    public let mode: GlassGridSyncImportMode
    public let workspacesAdded: Int
    public let presetsAdded: Int
    public let bookmarksAdded: Int
    public let foldersAdded: Int
    public let pinsAdded: Int
    public let profilesAdded: Int
    public let resultingCounts: GlassGridSyncBundleCounts

    public init(
        mode: GlassGridSyncImportMode,
        workspacesAdded: Int,
        presetsAdded: Int,
        bookmarksAdded: Int,
        foldersAdded: Int,
        pinsAdded: Int,
        profilesAdded: Int = 0,
        resultingCounts: GlassGridSyncBundleCounts
    ) {
        self.mode = mode
        self.workspacesAdded = workspacesAdded
        self.presetsAdded = presetsAdded
        self.bookmarksAdded = bookmarksAdded
        self.foldersAdded = foldersAdded
        self.pinsAdded = pinsAdded
        self.profilesAdded = profilesAdded
        self.resultingCounts = resultingCounts
    }

    public var humanSummary: String {
        switch mode {
        case .merge:
            return "Merged \(workspacesAdded) workspaces, \(presetsAdded) Multiview presets, \(bookmarksAdded) bookmarks, \(foldersAdded) folders, \(pinsAdded) pinned items, and \(profilesAdded) profiles."
        case .replace:
            return "Restored \(resultingCounts.savedWorkspaces) workspaces, \(resultingCounts.multiviewPresets) Multiview presets, \(resultingCounts.bookmarks) bookmarks, \(resultingCounts.pinnedFolders) folders, \(resultingCounts.pinnedChannels) pinned items, and \(resultingCounts.profiles) profiles."
        }
    }
}

/// Typed validation errors raised by `GlassGridSyncBundleCodec`.
public enum GlassGridSyncBundleError: Error, LocalizedError, Equatable, Sendable {
    case emptyPayload
    case payloadTooLarge(bytes: Int, limit: Int)
    case invalidJSON
    case unsupportedSchemaVersion(Int)
    case exceedsArrayLimit(section: String, count: Int, limit: Int)

    public var errorDescription: String? {
        switch self {
        case .emptyPayload:
            return "The selected .glassgrid sync bundle is empty."
        case .payloadTooLarge(let bytes, let limit):
            return "Sync bundle is too large (\(bytes) bytes; maximum allowed is \(limit) bytes)."
        case .invalidJSON:
            return "The selected file is not a valid GlassGrid You sync bundle."
        case .unsupportedSchemaVersion(let version):
            return "Unsupported sync bundle schema version (\(version))."
        case .exceedsArrayLimit(let section, let count, let limit):
            return "Sync bundle section '\(section)' contains \(count) entries (maximum allowed is \(limit))."
        }
    }
}

/// Pure, bounded encoder, decoder, security validator, and merge engine for `.glassgrid` sync bundles.
public enum GlassGridSyncBundleCodec {
    public static let currentSchemaVersion = 1
    public static let currentAppVersion = "1.10.1"
    public static let maxPayloadBytes = 2 * 1024 * 1024
    public static let maxWorkspaces = 16
    public static let maxMultiviewPresets = 32
    public static let maxBookmarks = 250
    public static let maxPinnedChannels = 200
    public static let maxPinnedFolders = 64
    public static let maxProfiles = StreamingProfileCatalog.maxProfiles

    /// Encodes a sanitized, bounded `.glassgrid` bundle as pretty-printed ISO-8601 JSON.
    public static func encode(_ bundle: GlassGridSyncBundle) throws -> Data {
        var clean = sanitize(bundle, tier: .fullControl)
        clean.schemaVersion = currentSchemaVersion
        let versionText = AgentSecurity.sanitizeWebText(clean.appVersion, maxLength: 32).text
        clean.appVersion = versionText.isEmpty ? currentAppVersion : versionText

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        var data = try encoder.encode(clean)
        data.append(0x0A)
        guard data.count <= maxPayloadBytes else {
            throw GlassGridSyncBundleError.payloadTooLarge(bytes: data.count, limit: maxPayloadBytes)
        }
        return data
    }

    /// Validates byte size BEFORE decoding JSON, enforces schema version and array caps,
    /// validates every URL with `AgentSecurity.validateURL`, and strips control/bidi characters.
    public static func decode(
        from data: Data,
        tier: AgentPermissionLevel = .fullControl
    ) throws -> GlassGridSyncBundle {
        guard !data.isEmpty else {
            throw GlassGridSyncBundleError.emptyPayload
        }
        guard data.count <= maxPayloadBytes else {
            throw GlassGridSyncBundleError.payloadTooLarge(bytes: data.count, limit: maxPayloadBytes)
        }

        struct RawPreset: Decodable {
            let id: UUID?
            let name: String
            let urlStrings: [String]
            let layoutMode: MultiviewLayoutMode?
            let splitRatios: MultiviewSplitRatios?
        }

        struct RawBookmark: Decodable {
            let id: UUID?
            let videoID: String?
            let urlString: String
            let title: String
            let channel: String?
            let note: String?
            let timestampSeconds: Double?
            let createdAt: Date?
        }

        struct RawFolder: Decodable {
            let id: UUID?
            let name: String
            let isExpanded: Bool?
            let createdAt: Date?
        }

        struct RawPin: Decodable {
            let id: UUID?
            let title: String
            let urlString: String
            let addedAt: Date?
            let folderID: UUID?
        }

        struct RawProfile: Decodable {
            let id: UUID?
            let name: String
            let symbolName: String?
            let accent: StreamingProfileAccent?
            let isDefault: Bool?
            let createdAt: Date?
        }

        struct RawBundle: Decodable {
            let schemaVersion: Int
            let appVersion: String?
            let exportedAt: Date?
            let savedWorkspaces: [WindowWorkspace]?
            let multiviewPresets: [RawPreset]?
            let bookmarks: [RawBookmark]?
            let pinnedFolders: [RawFolder]?
            let pinnedChannels: [RawPin]?
            let enabledServices: [String]?
            let settings: GlassGridSyncSettings?
            let profiles: [RawProfile]?
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let raw: RawBundle
        do {
            raw = try decoder.decode(RawBundle.self, from: data)
        } catch {
            throw GlassGridSyncBundleError.invalidJSON
        }

        guard raw.schemaVersion == currentSchemaVersion else {
            throw GlassGridSyncBundleError.unsupportedSchemaVersion(raw.schemaVersion)
        }

        let rawWorkspaces = raw.savedWorkspaces ?? []
        let rawPresets = raw.multiviewPresets ?? []
        let rawBookmarks = raw.bookmarks ?? []
        let rawFolders = raw.pinnedFolders ?? []
        let rawPins = raw.pinnedChannels ?? []
        let rawProfiles = raw.profiles ?? []

        if rawWorkspaces.count > maxWorkspaces {
            throw GlassGridSyncBundleError.exceedsArrayLimit(
                section: "savedWorkspaces",
                count: rawWorkspaces.count,
                limit: maxWorkspaces
            )
        }
        if rawPresets.count > maxMultiviewPresets {
            throw GlassGridSyncBundleError.exceedsArrayLimit(
                section: "multiviewPresets",
                count: rawPresets.count,
                limit: maxMultiviewPresets
            )
        }
        if rawBookmarks.count > maxBookmarks {
            throw GlassGridSyncBundleError.exceedsArrayLimit(
                section: "bookmarks",
                count: rawBookmarks.count,
                limit: maxBookmarks
            )
        }
        if rawPins.count > maxPinnedChannels {
            throw GlassGridSyncBundleError.exceedsArrayLimit(
                section: "pinnedChannels",
                count: rawPins.count,
                limit: maxPinnedChannels
            )
        }
        if rawFolders.count > maxPinnedFolders {
            throw GlassGridSyncBundleError.exceedsArrayLimit(
                section: "pinnedFolders",
                count: rawFolders.count,
                limit: maxPinnedFolders
            )
        }
        if rawProfiles.count > maxProfiles {
            throw GlassGridSyncBundleError.exceedsArrayLimit(
                section: "profiles",
                count: rawProfiles.count,
                limit: maxProfiles
            )
        }

        let mappedPresets = rawPresets.map {
            MultiviewPreset(
                id: $0.id ?? UUID(),
                name: $0.name,
                urlStrings: $0.urlStrings,
                layoutMode: $0.layoutMode ?? .auto,
                splitRatios: $0.splitRatios
            )
        }
        let mappedBookmarks = rawBookmarks.map {
            VideoBookmark(
                id: $0.id ?? UUID(),
                videoID: $0.videoID,
                urlString: $0.urlString,
                title: $0.title,
                channel: $0.channel ?? "",
                note: $0.note ?? "",
                timestampSeconds: $0.timestampSeconds ?? 0,
                createdAt: $0.createdAt ?? Date()
            )
        }
        let mappedFolders = rawFolders.map {
            PinnedFolder(
                id: $0.id ?? UUID(),
                name: $0.name,
                isExpanded: $0.isExpanded ?? true,
                createdAt: $0.createdAt ?? Date()
            )
        }
        let mappedPins = rawPins.map {
            PinnedItem(
                id: $0.id ?? UUID(),
                title: $0.title,
                urlString: $0.urlString,
                addedAt: $0.addedAt ?? Date(),
                folderID: $0.folderID
            )
        }
        let mappedProfiles = rawProfiles.map {
            let isDefault = $0.isDefault ?? false
            return StreamingProfile(
                id: $0.id ?? (isDefault ? StreamingProfileCatalog.defaultProfileID : UUID()),
                name: $0.name,
                symbolName: $0.symbolName ?? "person.crop.circle.fill",
                accent: $0.accent ?? (isDefault ? .crimson : .blue),
                isDefault: isDefault,
                createdAt: $0.createdAt ?? Date()
            )
        }

        let cleanVersion = AgentSecurity.sanitizeWebText(raw.appVersion ?? currentAppVersion, maxLength: 32).text
        let bundle = GlassGridSyncBundle(
            schemaVersion: raw.schemaVersion,
            appVersion: cleanVersion.isEmpty ? currentAppVersion : cleanVersion,
            exportedAt: raw.exportedAt ?? Date(),
            savedWorkspaces: rawWorkspaces,
            multiviewPresets: mappedPresets,
            bookmarks: mappedBookmarks,
            pinnedFolders: mappedFolders,
            pinnedChannels: mappedPins,
            enabledServices: raw.enabledServices ?? StreamingServiceCatalog.defaultEnabledServiceIDs,
            settings: raw.settings ?? GlassGridSyncSettings(),
            profiles: mappedProfiles
        )
        return sanitize(bundle, tier: tier)
    }

    /// Validates all URLs, sanitizes strings, prunes dangling folder IDs, and enforces all array caps.
    public static func sanitize(
        _ bundle: GlassGridSyncBundle,
        tier: AgentPermissionLevel = .fullControl
    ) -> GlassGridSyncBundle {
        let validWorkspaces = sanitizeWorkspaces(bundle.savedWorkspaces, tier: tier)
        let validPresets = sanitizePresets(bundle.multiviewPresets, tier: tier)
        let validBookmarks = sanitizeBookmarks(bundle.bookmarks, tier: tier)
        let validFolders = sanitizeFolders(bundle.pinnedFolders)
        let validFolderIDs = Set(validFolders.map(\.id))
        let validPins = sanitizePins(bundle.pinnedChannels, validFolderIDs: validFolderIDs, tier: tier)
        let validProfiles = bundle.profiles.isEmpty ? [] : StreamingProfileCatalog.normalize(bundle.profiles)

        let validCatalogIDs = Set(StreamingServiceCatalog.all.map(\.id))
        let filteredServices = Set(bundle.enabledServices.map { $0.lowercased() }.filter { validCatalogIDs.contains($0) })
        let orderedServices = StreamingServiceCatalog.all
            .map(\.id)
            .filter { filteredServices.contains($0) }
        let finalServices = orderedServices.isEmpty ? StreamingServiceCatalog.defaultEnabledServiceIDs : orderedServices

        let cleanVersion = AgentSecurity.sanitizeWebText(bundle.appVersion, maxLength: 32).text

        return GlassGridSyncBundle(
            schemaVersion: currentSchemaVersion,
            appVersion: cleanVersion.isEmpty ? currentAppVersion : cleanVersion,
            exportedAt: bundle.exportedAt,
            savedWorkspaces: validWorkspaces,
            multiviewPresets: validPresets,
            bookmarks: validBookmarks,
            pinnedFolders: validFolders,
            pinnedChannels: validPins,
            enabledServices: finalServices,
            settings: bundle.settings.sanitized(),
            profiles: validProfiles
        )
    }

    /// Purely merges or replaces `existing` state with `incoming`, respecting every array cap and remapping folder IDs.
    public static func merge(
        existing rawExisting: GlassGridSyncBundle,
        incoming rawIncoming: GlassGridSyncBundle,
        mode: GlassGridSyncImportMode
    ) -> (bundle: GlassGridSyncBundle, summary: GlassGridSyncImportSummary) {
        let existing = sanitize(rawExisting, tier: .fullControl)
        let incoming = sanitize(rawIncoming, tier: .fullControl)

        if mode == .replace {
            let summary = GlassGridSyncImportSummary(
                mode: .replace,
                workspacesAdded: incoming.savedWorkspaces.count,
                presetsAdded: incoming.multiviewPresets.count,
                bookmarksAdded: incoming.bookmarks.count,
                foldersAdded: incoming.pinnedFolders.count,
                pinsAdded: incoming.pinnedChannels.count,
                profilesAdded: incoming.profiles.count,
                resultingCounts: incoming.counts
            )
            return (incoming, summary)
        }

        // 1. Workspaces (dedupe by ID or lowercased name, cap 16)
        var mergedWorkspaces = existing.savedWorkspaces
        var seenWorkspaceIDs = Set(mergedWorkspaces.map(\.id))
        var seenWorkspaceNames = Set(mergedWorkspaces.map { $0.name.lowercased() })
        var workspacesAdded = 0
        for ws in incoming.savedWorkspaces where mergedWorkspaces.count < maxWorkspaces {
            let key = ws.name.lowercased()
            guard !seenWorkspaceIDs.contains(ws.id) && !seenWorkspaceNames.contains(key) else { continue }
            mergedWorkspaces.append(ws)
            seenWorkspaceIDs.insert(ws.id)
            seenWorkspaceNames.insert(key)
            workspacesAdded += 1
        }

        // 2. Multiview Presets (dedupe by ID, lowercased name, or exact URL sequence, cap 32)
        var mergedPresets = existing.multiviewPresets
        var seenPresetIDs = Set(mergedPresets.map(\.id))
        var seenPresetNames = Set(mergedPresets.map { $0.name.lowercased() })
        var seenPresetURLs = Set(mergedPresets.map { $0.urlStrings.map { $0.lowercased() } })
        var presetsAdded = 0
        for preset in incoming.multiviewPresets where mergedPresets.count < maxMultiviewPresets {
            let nameKey = preset.name.lowercased()
            let urlsKey = preset.urlStrings.map { $0.lowercased() }
            guard !seenPresetIDs.contains(preset.id),
                  !seenPresetNames.contains(nameKey),
                  !seenPresetURLs.contains(urlsKey) else { continue }
            mergedPresets.append(preset)
            seenPresetIDs.insert(preset.id)
            seenPresetNames.insert(nameKey)
            seenPresetURLs.insert(urlsKey)
            presetsAdded += 1
        }

        // 3. Bookmarks (dedupe by ID or normalized URL + whole-second timestamp, cap 250)
        var mergedBookmarks = existing.bookmarks
        var seenBookmarkIDs = Set(mergedBookmarks.map(\.id))
        var seenBookmarkKeys = Set(mergedBookmarks.map { bookmarkDedupeKey($0) })
        var bookmarksAdded = 0
        for bm in incoming.bookmarks where mergedBookmarks.count < maxBookmarks {
            let key = bookmarkDedupeKey(bm)
            guard !seenBookmarkIDs.contains(bm.id), !seenBookmarkKeys.contains(key) else { continue }
            mergedBookmarks.append(bm)
            seenBookmarkIDs.insert(bm.id)
            seenBookmarkKeys.insert(key)
            bookmarksAdded += 1
        }

        // 4. Pinned Folders (dedupe by ID or lowercased name, remap folder IDs, cap 64)
        var mergedFolders = existing.pinnedFolders
        var folderIDByID = Dictionary(uniqueKeysWithValues: mergedFolders.map { ($0.id, $0.id) })
        var folderIDByName = Dictionary(uniqueKeysWithValues: mergedFolders.map { ($0.name.lowercased(), $0.id) })
        var incomingFolderRemap: [UUID: UUID] = [:]
        var foldersAdded = 0

        for folder in incoming.pinnedFolders {
            if let existingID = folderIDByID[folder.id] {
                incomingFolderRemap[folder.id] = existingID
                continue
            }
            let nameKey = folder.name.lowercased()
            if let existingID = folderIDByName[nameKey] {
                incomingFolderRemap[folder.id] = existingID
                continue
            }
            if mergedFolders.count < maxPinnedFolders {
                mergedFolders.append(folder)
                folderIDByID[folder.id] = folder.id
                folderIDByName[nameKey] = folder.id
                incomingFolderRemap[folder.id] = folder.id
                foldersAdded += 1
            }
        }
        let validMergedFolderIDs = Set(mergedFolders.map(\.id))

        // 5. Pinned Channels (dedupe by ID or lowercased URL, remap folderID cleanly, cap 200)
        var mergedPins = existing.pinnedChannels
        var seenPinIDs = Set(mergedPins.map(\.id))
        var seenPinURLs = Set(mergedPins.map { $0.urlString.lowercased() })
        var pinsAdded = 0
        for var pin in incoming.pinnedChannels where mergedPins.count < maxPinnedChannels {
            let urlKey = pin.urlString.lowercased()
            guard !seenPinIDs.contains(pin.id), !seenPinURLs.contains(urlKey) else { continue }
            if let originalFolderID = pin.folderID {
                if let remapped = incomingFolderRemap[originalFolderID], validMergedFolderIDs.contains(remapped) {
                    pin.folderID = remapped
                } else {
                    pin.folderID = nil
                }
            }
            mergedPins.append(pin)
            seenPinIDs.insert(pin.id)
            seenPinURLs.insert(urlKey)
            pinsAdded += 1
        }

        // 6. Enabled Services (union in canonical catalog order)
        let combinedServiceIDs = Set(existing.enabledServices).union(incoming.enabledServices)
        let mergedServices = StreamingServiceCatalog.all
            .map(\.id)
            .filter { combinedServiceIDs.contains($0) }

        // 7. Streaming Profiles (metadata-only, dedupe by ID or lowercased name, cap 8)
        var mergedProfiles: [StreamingProfile]
        var profilesAdded = 0
        if existing.profiles.isEmpty && incoming.profiles.isEmpty {
            mergedProfiles = []
        } else {
            mergedProfiles = existing.profiles.isEmpty
                ? [StreamingProfileCatalog.defaultProfile]
                : StreamingProfileCatalog.normalize(existing.profiles)
            var seenProfileIDs = Set(mergedProfiles.map(\.id))
            var seenProfileNames = Set(mergedProfiles.map { $0.name.lowercased() })
            for profile in incoming.profiles where mergedProfiles.count < maxProfiles {
                guard !profile.isDefault,
                      !StreamingProfileCatalog.isAllZeroUUID(profile.id),
                      profile.id != StreamingProfileCatalog.defaultProfileID else {
                    continue
                }
                let nameKey = profile.name.lowercased()
                guard !seenProfileIDs.contains(profile.id), !seenProfileNames.contains(nameKey) else {
                    continue
                }
                mergedProfiles.append(profile)
                seenProfileIDs.insert(profile.id)
                seenProfileNames.insert(nameKey)
                profilesAdded += 1
            }
        }

        let mergedBundle = GlassGridSyncBundle(
            schemaVersion: currentSchemaVersion,
            appVersion: currentAppVersion,
            exportedAt: incoming.exportedAt,
            savedWorkspaces: mergedWorkspaces,
            multiviewPresets: mergedPresets,
            bookmarks: mergedBookmarks,
            pinnedFolders: mergedFolders,
            pinnedChannels: mergedPins,
            enabledServices: mergedServices.isEmpty ? StreamingServiceCatalog.defaultEnabledServiceIDs : mergedServices,
            settings: incoming.settings.sanitized(),
            profiles: mergedProfiles
        )
        let summary = GlassGridSyncImportSummary(
            mode: .merge,
            workspacesAdded: workspacesAdded,
            presetsAdded: presetsAdded,
            bookmarksAdded: bookmarksAdded,
            foldersAdded: foldersAdded,
            pinsAdded: pinsAdded,
            profilesAdded: profilesAdded,
            resultingCounts: mergedBundle.counts
        )
        return (mergedBundle, summary)
    }

    // MARK: - Private Sanitization Helpers

    private static func sanitizeWorkspaces(
        _ raw: [WindowWorkspace],
        tier: AgentPermissionLevel
    ) -> [WindowWorkspace] {
        var result: [WindowWorkspace] = []
        result.reserveCapacity(min(raw.count, maxWorkspaces))

        for ws in raw.prefix(maxWorkspaces) {
            let safeName = WindowWorkspaceCodec.sanitizeName(ws.name)
            let finalName = safeName.isEmpty ? "Workspace" : safeName

            var validWindows: [WorkspaceWindowSnapshot] = []
            validWindows.reserveCapacity(min(ws.windows.count, WindowWorkspaceCodec.maxWindowsPerWorkspace))

            for win in ws.windows.prefix(WindowWorkspaceCodec.maxWindowsPerWorkspace) {
                let validURLs = WindowWorkspaceCodec.validatedURLStrings(win.urlStrings, tier: tier)
                guard !validURLs.isEmpty else { continue }
                let safeAudioSlot = win.activeAudioSlot.flatMap { slot -> Int? in
                    let clamped = min(max(slot, 0), WindowWorkspaceCodec.maxURLsPerWindow - 1)
                    return clamped < validURLs.count ? clamped : nil
                }
                validWindows.append(
                    WorkspaceWindowSnapshot(
                        id: win.id,
                        displayID: win.displayID,
                        displayName: WindowWorkspaceCodec.sanitizeName(win.displayName),
                        displayIndex: win.displayIndex,
                        isPrimaryDisplay: win.isPrimaryDisplay,
                        normalizedFrame: win.normalizedFrame,
                        maximizeOnDisplay: win.maximizeOnDisplay,
                        urlStrings: validURLs,
                        isMultiview: win.isMultiview && validURLs.count >= 2,
                        layoutMode: win.layoutMode,
                        splitRatios: win.splitRatios,
                        activeAudioSlot: safeAudioSlot,
                        profileID: win.profileID
                    )
                )
            }
            guard !validWindows.isEmpty else { continue }
            result.append(
                WindowWorkspace(
                    id: ws.id,
                    name: finalName,
                    createdAt: ws.createdAt,
                    updatedAt: ws.updatedAt,
                    windows: validWindows
                )
            )
        }
        return result
    }

    private static func sanitizePresets(
        _ raw: [MultiviewPreset],
        tier: AgentPermissionLevel
    ) -> [MultiviewPreset] {
        var result: [MultiviewPreset] = []
        result.reserveCapacity(min(raw.count, maxMultiviewPresets))

        for preset in raw.prefix(maxMultiviewPresets) {
            var validURLs: [String] = []
            validURLs.reserveCapacity(MultiviewGridLayout.maxTiles)
            for rawURL in preset.urlStrings {
                if case .success(let validated) = AgentSecurity.validateURL(rawURL, tier: tier) {
                    validURLs.append(validated.absoluteString)
                    if validURLs.count >= MultiviewGridLayout.maxTiles {
                        break
                    }
                }
            }
            guard validURLs.count >= 2 else { continue }
            let cleanName = AgentSecurity.sanitizeWebText(
                preset.name,
                maxLength: MultiviewPresetTransferCodec.maxPresetNameLength
            ).text.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalName = cleanName.isEmpty ? "Imported Grid" : cleanName
            let normalizedRatios = preset.splitRatios.map {
                MultiviewSplitRatios(
                    columnRatio: $0.columnRatio,
                    rowRatio: $0.rowRatio,
                    spotlightRatio: $0.spotlightRatio,
                    stackedWeights: $0.stackedWeights
                )
            }
            result.append(
                MultiviewPreset(
                    id: preset.id,
                    name: finalName,
                    urlStrings: validURLs,
                    layoutMode: preset.layoutMode,
                    splitRatios: normalizedRatios
                )
            )
        }
        return result
    }

    private static func sanitizeBookmarks(
        _ raw: [VideoBookmark],
        tier: AgentPermissionLevel
    ) -> [VideoBookmark] {
        var result: [VideoBookmark] = []
        result.reserveCapacity(min(raw.count, maxBookmarks))

        for bm in raw.prefix(maxBookmarks) {
            guard case .success(let validatedURL) = AgentSecurity.validateURL(bm.urlString, tier: tier) else {
                continue
            }
            let cleanTitle = AgentSecurity.sanitizeWebText(bm.title, maxLength: AgentSecurity.maxWebTitleLength).text
            let cleanChannel = AgentSecurity.sanitizeWebText(bm.channel, maxLength: AgentSecurity.maxChannelNameLength).text
            let cleanNote = AgentSecurity.sanitizeWebText(bm.note, maxLength: 500).text
            let resolvedVideoID = bm.videoID
                .map { AgentSecurity.sanitizeWebText($0, maxLength: 32).text }
                .flatMap { $0.isEmpty ? nil : $0 }
                ?? YouTubeURLRouter.extractVideoID(from: validatedURL)
            let cleanSeconds = (bm.timestampSeconds.isFinite && bm.timestampSeconds >= 0) ? bm.timestampSeconds : 0

            result.append(
                VideoBookmark(
                    id: bm.id,
                    videoID: resolvedVideoID,
                    urlString: validatedURL.absoluteString,
                    title: cleanTitle.isEmpty ? (validatedURL.host ?? "Bookmark") : cleanTitle,
                    channel: cleanChannel,
                    note: cleanNote,
                    timestampSeconds: cleanSeconds,
                    createdAt: bm.createdAt
                )
            )
        }
        return result
    }

    private static func sanitizeFolders(_ raw: [PinnedFolder]) -> [PinnedFolder] {
        var result: [PinnedFolder] = []
        result.reserveCapacity(min(raw.count, maxPinnedFolders))
        var seenIDs = Set<UUID>()

        for folder in raw.prefix(maxPinnedFolders) {
            guard seenIDs.insert(folder.id).inserted else { continue }
            let cleanName = AgentSecurity.sanitizeWebText(folder.name, maxLength: 80).text
            guard !cleanName.isEmpty else { continue }
            result.append(
                PinnedFolder(
                    id: folder.id,
                    name: cleanName,
                    isExpanded: folder.isExpanded,
                    createdAt: folder.createdAt
                )
            )
        }
        return result
    }

    private static func sanitizePins(
        _ raw: [PinnedItem],
        validFolderIDs: Set<UUID>,
        tier: AgentPermissionLevel
    ) -> [PinnedItem] {
        var result: [PinnedItem] = []
        result.reserveCapacity(min(raw.count, maxPinnedChannels))

        for pin in raw.prefix(maxPinnedChannels) {
            guard case .success(let validatedURL) = AgentSecurity.validateURL(pin.urlString, tier: tier) else {
                continue
            }
            let cleanTitle = AgentSecurity.sanitizeWebText(pin.title, maxLength: AgentSecurity.maxWebTitleLength).text
            let resolvedFolderID = pin.folderID.flatMap { validFolderIDs.contains($0) ? $0 : nil }
            result.append(
                PinnedItem(
                    id: pin.id,
                    title: cleanTitle.isEmpty ? (validatedURL.host ?? "Pinned") : cleanTitle,
                    urlString: validatedURL.absoluteString,
                    addedAt: pin.addedAt,
                    folderID: resolvedFolderID
                )
            )
        }
        return result
    }

    private static func bookmarkDedupeKey(_ bookmark: VideoBookmark) -> String {
        let sec = Int(bookmark.timestampSeconds.rounded(.down))
        if let videoID = bookmark.videoID, !videoID.isEmpty {
            return "vid:\(videoID)@\(sec)"
        }
        return "url:\(bookmark.urlString.lowercased())@\(sec)"
    }
}
