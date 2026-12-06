import Foundation
import Testing
@testable import YouTubeMacCore

@Suite("UX & Navigation Audit Polish Tests")
struct UXAuditPolishTests {
    @Test("GridPickerTargetMode.defaultMode switches between newTab and addToGrid")
    func gridPickerDefaultMode() {
        #expect(GridPickerTargetMode.defaultMode(isMultiviewActive: false) == .newTab)
        #expect(GridPickerTargetMode.defaultMode(isMultiviewActive: true) == .addToGrid)
    }

    @Test("StreamingProfileCatalog.shouldShowProfileSwitcher requires two or more profiles")
    func profileSwitcherVisibilityThreshold() {
        let defaultProfile = StreamingProfileCatalog.defaultProfile
        let sportsProfile = StreamingProfile(
            name: "Sports",
            symbolName: "sportscourt.fill",
            accent: .emerald,
            isDefault: false
        )

        #expect(StreamingProfileCatalog.shouldShowProfileSwitcher(profiles: []) == false)
        #expect(StreamingProfileCatalog.shouldShowProfileSwitcher(profiles: [defaultProfile]) == false)
        #expect(StreamingProfileCatalog.shouldShowProfileSwitcher(profiles: [defaultProfile, sportsProfile]) == true)
    }

    @Test("SettingsTabID covers all 7 tabs, uses self as id, and conforms to Sendable")
    func settingsTabIDContracts() {
        let allTabs = SettingsTabID.allCases
        #expect(allTabs.count == 7)
        #expect(Set(allTabs) == [
            .general,
            .playback,
            .distractionFree,
            .account,
            .automation,
            .livePulse,
            .shortcuts
        ])

        for tab in allTabs {
            #expect(tab.id == tab)
            let sendableValue: any Sendable = tab
            #expect(sendableValue as? SettingsTabID == tab)
        }
    }

    @Test("InAppShortcutCatalog exposes 4 non-empty groups, required shortcuts, and zero duplicates")
    func inAppShortcutCatalogContracts() {
        let groups = InAppShortcutCatalog.groups
        #expect(groups.count == 4)
        #expect(groups.map(\.title) == [
            "Navigation & Tabs",
            "Playback & Floating Video",
            "Multiview Grid",
            "View & Companion"
        ])

        for group in groups {
            #expect(!group.entries.isEmpty)
        }

        let allEntries = InAppShortcutCatalog.allEntries
        #expect(allEntries == groups.flatMap(\.entries))
        #expect(!allEntries.isEmpty)

        let keysSet = Set(allEntries.map(\.keys))
        for requiredKey in ["⌘L", "⌘K", "⌘⇧G", "⌘⌥U", "⌘⌥I", "⌘⇧B", "⌘⇧F", "⌘⇧M"] {
            #expect(keysSet.contains(requiredKey))
        }

        #expect(allEntries.contains { $0.keys == "⌘⇧B" && $0.title == "Video Only / Full Page" })

        var seenPairs = Set<String>()
        var seenIDs = Set<String>()
        for entry in allEntries {
            let pairKey = "\(entry.title)|\(entry.keys)"
            #expect(seenPairs.insert(pairKey).inserted)
            #expect(seenIDs.insert(entry.id).inserted)
        }
    }

    @Test("EnhancementScript hides redundant YouTube search bar when cleanWebChrome is true and hideWebHeader is false")
    func singleSearchBarCleanWebChromeRules() {
        let config = DistractionFreeConfig(
            cleanWebChrome: true,
            hideWebHeader: false
        )
        let script = EnhancementScript.bootstrapScript(config: config)

        #expect(script.contains("\"cleanWebChrome\": true"))
        #expect(script.contains("\"hideWebHeader\": false"))
        #expect(script.contains("#masthead #center"))
        #expect(script.contains("ytd-masthead #center"))
        #expect(script.contains("#masthead yt-searchbox"))
        #expect(script.contains("#masthead ytd-searchbox"))
        #expect(script.contains("justify-content: flex-end !important;"))
        #expect(!script.contains(":has("))
        #expect(!script.contains("MutationObserver"))
        #expect(!script.contains("AudioContext"))
    }

    @Test("CommandPaletteEngine uses Safari Fallback badge for strict-DRM services instead of Safari DRM")
    func commandPaletteSafariFallbackBadge() throws {
        let strictDRMServices = StreamingServiceCatalog.all.filter(\.requiresStrictDRM)
        #expect(!strictDRMServices.isEmpty)

        let netflix = try #require(StreamingServiceCatalog.service(id: "netflix"))
        #expect(netflix.requiresStrictDRM)

        let twitch = try #require(StreamingServiceCatalog.service(id: "twitch"))
        #expect(!twitch.requiresStrictDRM)

        let drmResults = CommandPaletteEngine.rank(
            query: "Netflix",
            openTabs: [],
            presets: [],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            enabledServices: [netflix, twitch],
            actions: [],
            suggestions: []
        )

        let openNetflix = try #require(drmResults.first { $0.payload == .openStreamingService("netflix") })
        #expect(openNetflix.badgeText == "Safari Fallback")
        #expect(!drmResults.contains { $0.badgeText == "Safari DRM" })

        let standardResults = CommandPaletteEngine.rank(
            query: "Twitch",
            openTabs: [],
            presets: [],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            enabledServices: [netflix, twitch],
            actions: [],
            suggestions: []
        )

        let openTwitch = try #require(standardResults.first { $0.payload == .openStreamingService("twitch") })
        #expect(openTwitch.badgeText == "Service")
    }
}
