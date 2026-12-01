import CoreGraphics
import Foundation
import Testing
@testable import YouTubeMacCore

@Suite("v1.7.0 Features Tests — Multiview Ducking, .glassgrid Sync Bundle & Channel-Surf")
struct V170FeaturesTests {

    // MARK: - 1. Multiview Audio Ducking (5%–60% + Presets)

    @Test("MultiviewAudioMixer preserves 15% default backward compatibility and clamps 5...60")
    func multiviewAudioDuckingClampingAndPriorities() {
        let activeID = UUID()
        let bgID = UUID()
        let customID = UUID()
        let mutedCustomID = UUID()

        #expect(MultiviewAudioMixer.defaultDuckVolumePercent == 15)
        #expect(MultiviewAudioMixer.minDuckVolumePercent == 5)
        #expect(MultiviewAudioMixer.maxDuckVolumePercent == 60)
        #expect(MultiviewAudioMixer.duckVolumePresets == [15, 25, 40])

        #expect(MultiviewAudioMixer.clampDuckVolume(-10) == 5)
        #expect(MultiviewAudioMixer.clampDuckVolume(0) == 5)
        #expect(MultiviewAudioMixer.clampDuckVolume(4) == 5)
        #expect(MultiviewAudioMixer.clampDuckVolume(5) == 5)
        #expect(MultiviewAudioMixer.clampDuckVolume(15) == 15)
        #expect(MultiviewAudioMixer.clampDuckVolume(25) == 25)
        #expect(MultiviewAudioMixer.clampDuckVolume(40) == 40)
        #expect(MultiviewAudioMixer.clampDuckVolume(60) == 60)
        #expect(MultiviewAudioMixer.clampDuckVolume(61) == 60)
        #expect(MultiviewAudioMixer.clampDuckVolume(100) == 60)

        let customVolumes: [UUID: Int] = [
            customID: 72,
            mutedCustomID: 0
        ]

        // Backward-compatible call without duckVolumePercent defaults to 15%
        let defaultDucked = MultiviewAudioMixer.effectiveLevel(
            for: bgID,
            activeAudioTabID: activeID,
            duckBackground: true,
            customVolumes: [:]
        )
        #expect(defaultDucked == MultiviewAudioLevel(muted: false, volumePercent: 15))

        // Active tile plays at 100%, single-tab mode also plays at 100%
        #expect(
            MultiviewAudioMixer.effectiveLevel(
                for: activeID,
                activeAudioTabID: activeID,
                duckBackground: true,
                duckVolumePercent: 25,
                customVolumes: customVolumes
            ) == MultiviewAudioLevel(muted: false, volumePercent: 100)
        )
        #expect(
            MultiviewAudioMixer.effectiveLevel(
                for: bgID,
                activeAudioTabID: activeID,
                duckBackground: false,
                duckVolumePercent: 25,
                customVolumes: [:],
                singleTabMode: true
            ) == MultiviewAudioLevel(muted: false, volumePercent: 100)
        )

        // Custom per-tile override beats ducking and active-audio rules (0 mutes cleanly)
        #expect(
            MultiviewAudioMixer.effectiveLevel(
                for: customID,
                activeAudioTabID: activeID,
                duckBackground: true,
                duckVolumePercent: 25,
                customVolumes: customVolumes
            ) == MultiviewAudioLevel(muted: false, volumePercent: 72)
        )
        #expect(
            MultiviewAudioMixer.effectiveLevel(
                for: mutedCustomID,
                activeAudioTabID: activeID,
                duckBackground: true,
                duckVolumePercent: 40,
                customVolumes: customVolumes
            ) == MultiviewAudioLevel(muted: true, volumePercent: 0)
        )

        // Preset and clamped ducking levels for background tiles
        for preset in [15, 25, 40] {
            #expect(
                MultiviewAudioMixer.effectiveLevel(
                    for: bgID,
                    activeAudioTabID: activeID,
                    duckBackground: true,
                    duckVolumePercent: preset,
                    customVolumes: customVolumes
                ) == MultiviewAudioLevel(muted: false, volumePercent: preset)
            )
        }
        #expect(
            MultiviewAudioMixer.effectiveLevel(
                for: bgID,
                activeAudioTabID: activeID,
                duckBackground: true,
                duckVolumePercent: 2,
                customVolumes: [:]
            ) == MultiviewAudioLevel(muted: false, volumePercent: 5)
        )
        #expect(
            MultiviewAudioMixer.effectiveLevel(
                for: bgID,
                activeAudioTabID: activeID,
                duckBackground: true,
                duckVolumePercent: 95,
                customVolumes: [:]
            ) == MultiviewAudioLevel(muted: false, volumePercent: 60)
        )

        // duckBackground: false hard-mutes non-custom background tiles
        #expect(
            MultiviewAudioMixer.effectiveLevel(
                for: bgID,
                activeAudioTabID: activeID,
                duckBackground: false,
                duckVolumePercent: 40,
                customVolumes: customVolumes
            ) == MultiviewAudioLevel(muted: true, volumePercent: 100)
        )
    }

    // MARK: - 2. .glassgrid Sync Bundle

    @Test("GlassGridSyncBundleCodec round-trips cleanly and emits zero secret keys")
    func syncBundleRoundTripAndZeroSecretCheck() throws {
        let folderID = UUID()
        let wsID = UUID()
        let presetID = UUID()
        let bmID = UUID()
        let pinID = UUID()
        let fixedDate = Date(timeIntervalSince1970: 1_760_000_000)

        let workspace = WindowWorkspace(
            id: wsID,
            name: "Sunday Wall",
            createdAt: fixedDate,
            updatedAt: fixedDate,
            windows: [
                WorkspaceWindowSnapshot(
                    displayID: 1,
                    displayName: "Studio Display",
                    displayIndex: 0,
                    isPrimaryDisplay: true,
                    normalizedFrame: WorkspaceNormalizedRect(x: 0.05, y: 0.05, width: 0.9, height: 0.9),
                    urlStrings: [
                        "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
                        "https://tv.youtube.com/live"
                    ],
                    isMultiview: true,
                    layoutMode: .spotlight,
                    activeAudioSlot: 0
                )
            ]
        )
        let preset = MultiviewPreset(
            id: presetID,
            name: "RedZone Quad",
            urlStrings: [
                "https://tv.youtube.com/live",
                "https://www.espn.com/watch/",
                "https://www.twitch.tv/esl"
            ],
            layoutMode: .auto
        )
        let bookmark = VideoBookmark(
            id: bmID,
            videoID: "dQw4w9WgXcQ",
            urlString: "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
            title: "Big Play",
            channel: "Highlight Hub",
            note: "4th quarter",
            timestampSeconds: 125,
            createdAt: fixedDate
        )
        let folder = PinnedFolder(id: folderID, name: "Sports", isExpanded: true, createdAt: fixedDate)
        let pin = PinnedItem(
            id: pinID,
            title: "ESPN",
            urlString: "https://www.espn.com/watch/",
            addedAt: fixedDate,
            folderID: folderID
        )

        let settings = GlassGridSyncSettings(
            appearance: .dark,
            multiviewAudioDuckingEnabled: true,
            multiviewDuckVolumePercent: 25,
            hideShorts: true,
            sponsorBlockEnabled: true,
            livePulseEnabled: false,
            smartAudioFocusEnabled: true // Must be forced false when livePulseEnabled == false
        )
        #expect(settings.smartAudioFocusEnabled == false)

        let bundle = GlassGridSyncBundle(
            schemaVersion: 1,
            appVersion: "1.7.0",
            exportedAt: fixedDate,
            savedWorkspaces: [workspace],
            multiviewPresets: [preset],
            bookmarks: [bookmark],
            pinnedFolders: [folder],
            pinnedChannels: [pin],
            enabledServices: ["youtube", "yttv", "espn", "twitch"],
            settings: settings
        )

        let data = try GlassGridSyncBundleCodec.encode(bundle)
        let jsonString = try #require(String(data: data, encoding: .utf8))

        // Zero-secret and non-escalation structural check
        for forbiddenKey in [
            "http-token",
            "cookie",
            "agentControlEnabled",
            "agentPermissionLevel",
            "allowURLSchemeActions",
            "agentHTTPServerEnabled",
            "agentHTTPPort",
            "globalHotkeysEnabled",
            "livePulseSleeperUsername",
            "livePulseFantasyLeagues",
            "signedInStreamingServiceIDs",
            "channelSurfHistory",
            "savedSession"
        ] {
            #expect(!jsonString.contains(forbiddenKey))
        }

        let decoded = try GlassGridSyncBundleCodec.decode(from: data)
        #expect(decoded.schemaVersion == 1)
        #expect(decoded.appVersion == "1.7.0")
        #expect(decoded.savedWorkspaces.count == 1)
        #expect(decoded.savedWorkspaces[0].id == wsID)
        #expect(decoded.multiviewPresets.count == 1)
        #expect(decoded.multiviewPresets[0].id == presetID)
        #expect(decoded.bookmarks.count == 1)
        #expect(decoded.bookmarks[0].id == bmID)
        #expect(decoded.pinnedFolders.count == 1)
        #expect(decoded.pinnedFolders[0].id == folderID)
        #expect(decoded.pinnedChannels.count == 1)
        #expect(decoded.pinnedChannels[0].folderID == folderID)
        #expect(decoded.enabledServices == ["youtube", "yttv", "twitch", "espn"])
        #expect(decoded.settings.appearance == .dark)
        #expect(decoded.settings.multiviewAudioDuckingEnabled == true)
        #expect(decoded.settings.multiviewDuckVolumePercent == 25)
        #expect(decoded.settings.livePulseEnabled == false)
        #expect(decoded.settings.smartAudioFocusEnabled == false)
    }

    @Test("GlassGridSyncBundleCodec rejects >2MB payloads before decode, empty payloads, invalid JSON, and bad schemaVersion")
    func syncBundlePayloadSizeAndSchemaValidation() {
        #expect(throws: GlassGridSyncBundleError.emptyPayload) {
            try GlassGridSyncBundleCodec.decode(from: Data())
        }

        // > 2 MB invalid bytes MUST reject with .payloadTooLarge BEFORE JSON decode
        let oversized = Data(repeating: 0x7B, count: GlassGridSyncBundleCodec.maxPayloadBytes + 1)
        #expect(
            throws: GlassGridSyncBundleError.payloadTooLarge(
                bytes: GlassGridSyncBundleCodec.maxPayloadBytes + 1,
                limit: GlassGridSyncBundleCodec.maxPayloadBytes
            )
        ) {
            try GlassGridSyncBundleCodec.decode(from: oversized)
        }

        #expect(throws: GlassGridSyncBundleError.invalidJSON) {
            try GlassGridSyncBundleCodec.decode(from: Data("{not valid json".utf8))
        }

        let wrongSchemaJSON = Data(#"{"schemaVersion":2,"appVersion":"1.7.0"}"#.utf8)
        #expect(throws: GlassGridSyncBundleError.unsupportedSchemaVersion(2)) {
            try GlassGridSyncBundleCodec.decode(from: wrongSchemaJSON)
        }

        let zeroSchemaJSON = Data(#"{"schemaVersion":0,"appVersion":"1.7.0"}"#.utf8)
        #expect(throws: GlassGridSyncBundleError.unsupportedSchemaVersion(0)) {
            try GlassGridSyncBundleCodec.decode(from: zeroSchemaJSON)
        }

        // Also enforce livePulseEnabled == false -> smartAudioFocusEnabled == false on raw JSON decode
        let rawForceFalse = Data(#"{"schemaVersion":1,"settings":{"livePulseEnabled":false,"smartAudioFocusEnabled":true}}"#.utf8)
        let decodedSettings = try? GlassGridSyncBundleCodec.decode(from: rawForceFalse)
        #expect(decodedSettings?.settings.livePulseEnabled == false)
        #expect(decodedSettings?.settings.smartAudioFocusEnabled == false)
    }

    @Test("GlassGridSyncBundleCodec enforces 16/32/250/200/64 array caps on decode, sanitize, and merge")
    func syncBundleArrayCapsEnforced() throws {
        // 1. Decode rejects oversized arrays
        let tooManyFolders = (0..<65).map { idx in
            #"{"id":"\#(UUID().uuidString)","name":"Folder \#(idx)"}"#
        }.joined(separator: ",")
        let foldersJSON = Data(#"{"schemaVersion":1,"pinnedFolders":[\#(tooManyFolders)]}"#.utf8)
        #expect(throws: GlassGridSyncBundleError.exceedsArrayLimit(section: "pinnedFolders", count: 65, limit: 64)) {
            try GlassGridSyncBundleCodec.decode(from: foldersJSON)
        }

        let tooManyWorkspaces = (0..<17).map { idx in
            #"{"name":"WS \#(idx)","windows":[]}"#
        }.joined(separator: ",")
        let wsJSON = Data(#"{"schemaVersion":1,"savedWorkspaces":[\#(tooManyWorkspaces)]}"#.utf8)
        #expect(throws: GlassGridSyncBundleError.exceedsArrayLimit(section: "savedWorkspaces", count: 17, limit: 16)) {
            try GlassGridSyncBundleCodec.decode(from: wsJSON)
        }

        let tooManyPresets = (0..<33).map { idx in
            #"{"name":"Preset \#(idx)","urlStrings":["https://www.youtube.com/watch?v=dQw4w9WgXcQ","https://tv.youtube.com/live"]}"#
        }.joined(separator: ",")
        let presetsJSON = Data(#"{"schemaVersion":1,"multiviewPresets":[\#(tooManyPresets)]}"#.utf8)
        #expect(throws: GlassGridSyncBundleError.exceedsArrayLimit(section: "multiviewPresets", count: 33, limit: 32)) {
            try GlassGridSyncBundleCodec.decode(from: presetsJSON)
        }

        let tooManyBookmarks = (0..<251).map { idx in
            #"{"urlString":"https://www.youtube.com/watch?v=vid\#(idx)","title":"BM \#(idx)"}"#
        }.joined(separator: ",")
        let bmJSON = Data(#"{"schemaVersion":1,"bookmarks":[\#(tooManyBookmarks)]}"#.utf8)
        #expect(throws: GlassGridSyncBundleError.exceedsArrayLimit(section: "bookmarks", count: 251, limit: 250)) {
            try GlassGridSyncBundleCodec.decode(from: bmJSON)
        }

        let tooManyPins = (0..<201).map { idx in
            #"{"title":"Pin \#(idx)","urlString":"https://www.youtube.com/@chan\#(idx)"}"#
        }.joined(separator: ",")
        let pinsJSON = Data(#"{"schemaVersion":1,"pinnedChannels":[\#(tooManyPins)]}"#.utf8)
        #expect(throws: GlassGridSyncBundleError.exceedsArrayLimit(section: "pinnedChannels", count: 201, limit: 200)) {
            try GlassGridSyncBundleCodec.decode(from: pinsJSON)
        }

        // 2. Sanitize & merge enforce caps when combining existing + incoming
        let existing = GlassGridSyncBundle(
            savedWorkspaces: (0..<10).map { i in
                WindowWorkspace(
                    name: "Existing WS \(i)",
                    windows: [WorkspaceWindowSnapshot(urlStrings: ["https://www.youtube.com/watch?v=dQw4w9WgXcQ"])]
                )
            },
            multiviewPresets: (0..<20).map { i in
                MultiviewPreset(name: "Existing Preset \(i)", urlStrings: ["https://www.youtube.com/watch?v=a\(i)", "https://tv.youtube.com/live?c=\(i)"])
            },
            bookmarks: (0..<200).map { i in
                VideoBookmark(videoID: "e\(i)", urlString: "https://www.youtube.com/watch?v=e\(i)", title: "E\(i)", timestampSeconds: Double(i))
            },
            pinnedFolders: (0..<50).map { i in
                PinnedFolder(name: "Existing Folder \(i)")
            },
            pinnedChannels: (0..<150).map { i in
                PinnedItem(title: "Existing Pin \(i)", urlString: "https://www.youtube.com/@existing\(i)")
            }
        )

        let incoming = GlassGridSyncBundle(
            savedWorkspaces: (0..<10).map { i in
                WindowWorkspace(
                    name: "Incoming WS \(i)",
                    windows: [WorkspaceWindowSnapshot(urlStrings: ["https://www.twitch.tv/esl"])]
                )
            },
            multiviewPresets: (0..<20).map { i in
                MultiviewPreset(name: "Incoming Preset \(i)", urlStrings: ["https://www.youtube.com/watch?v=b\(i)", "https://www.twitch.tv/in\(i)"])
            },
            bookmarks: (0..<100).map { i in
                VideoBookmark(videoID: "in\(i)", urlString: "https://www.youtube.com/watch?v=in\(i)", title: "I\(i)", timestampSeconds: Double(i))
            },
            pinnedFolders: (0..<30).map { i in
                PinnedFolder(name: "Incoming Folder \(i)")
            },
            pinnedChannels: (0..<100).map { i in
                PinnedItem(title: "Incoming Pin \(i)", urlString: "https://www.youtube.com/@incoming\(i)")
            }
        )

        let (merged, summary) = GlassGridSyncBundleCodec.merge(existing: existing, incoming: incoming, mode: .merge)
        #expect(merged.savedWorkspaces.count == 16)
        #expect(summary.workspacesAdded == 6)
        #expect(merged.multiviewPresets.count == 32)
        #expect(summary.presetsAdded == 12)
        #expect(merged.bookmarks.count == 250)
        #expect(summary.bookmarksAdded == 50)
        #expect(merged.pinnedFolders.count == 64)
        #expect(summary.foldersAdded == 14)
        #expect(merged.pinnedChannels.count == 200)
        #expect(summary.pinsAdded == 50)
    }

    @Test("GlassGridSyncBundleCodec strips SSRF, non-HTTPS, IPv4, localhost, auth, and Amazon checkout URLs")
    func syncBundleStripsUnsafeURLs() throws {
        let unsafeURLs = [
            "http://www.youtube.com/watch?v=123",
            "https://127.0.0.1/watch",
            "https://169.254.169.254/latest/meta-data",
            "https://localhost/watch",
            "https://mybox.local/stream",
            "https://accounts.google.com/ServiceLogin",
            "https://www.twitch.tv/login",
            "https://www.amazon.com/gp/checkoutportal/enter-checkout.html",
            "https://www.amazon.com/ap/signin",
            "file:///etc/passwd",
            "javascript:alert(1)"
        ]

        let validFolder = PinnedFolder(name: "Safe Folder")
        let danglingFolderID = UUID()

        let dirtyWorkspaces = [
            WindowWorkspace(
                name: "All Unsafe WS",
                windows: [WorkspaceWindowSnapshot(urlStrings: Array(unsafeURLs.prefix(4)))]
            ),
            WindowWorkspace(
                name: "Mixed WS",
                windows: [
                    WorkspaceWindowSnapshot(
                        urlStrings: [
                            "https://127.0.0.1/watch",
                            "https://www.amazon.com/gp/checkoutportal/enter-checkout.html",
                            "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
                        ],
                        isMultiview: true,
                        activeAudioSlot: 1
                    )
                ]
            )
        ]

        let dirtyPresets = [
            MultiviewPreset(
                name: "Drops Below Two",
                urlStrings: [
                    "https://127.0.0.1/watch",
                    "https://localhost/watch",
                    "https://www.amazon.com/gp/checkoutportal/enter-checkout.html",
                    "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
                ]
            ),
            MultiviewPreset(
                name: "Keeps Two Safe",
                urlStrings: [
                    "https://127.0.0.1/watch",
                    "https://www.amazon.com/gp/checkoutportal/enter-checkout.html",
                    "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
                    "https://tv.youtube.com/live"
                ]
            )
        ]

        let dirtyBookmarks = unsafeURLs.enumerated().map { idx, u in
            VideoBookmark(urlString: u, title: "Bad \(idx)")
        } + [
            VideoBookmark(urlString: "https://www.youtube.com/watch?v=dQw4w9WgXcQ", title: "Good BM")
        ]

        let dirtyPins = unsafeURLs.enumerated().map { idx, u in
            PinnedItem(title: "Bad Pin \(idx)", urlString: u, folderID: validFolder.id)
        } + [
            PinnedItem(title: "Good Pin", urlString: "https://www.twitch.tv/esl", folderID: validFolder.id),
            PinnedItem(title: "Dangling Folder Pin", urlString: "https://www.espn.com/watch/", folderID: danglingFolderID)
        ]

        let sanitized = GlassGridSyncBundleCodec.sanitize(
            GlassGridSyncBundle(
                savedWorkspaces: dirtyWorkspaces,
                multiviewPresets: dirtyPresets,
                bookmarks: dirtyBookmarks,
                pinnedFolders: [validFolder],
                pinnedChannels: dirtyPins
            )
        )

        // Also check #require to avoid crashing on empty arrays if anything regresses
        try #require(sanitized.savedWorkspaces.count == 1)
        #expect(sanitized.savedWorkspaces[0].name == "Mixed WS")
        #expect(sanitized.savedWorkspaces[0].windows[0].urlStrings == ["https://www.youtube.com/watch?v=dQw4w9WgXcQ"])
        #expect(sanitized.savedWorkspaces[0].windows[0].isMultiview == false)
        #expect(sanitized.savedWorkspaces[0].windows[0].activeAudioSlot == nil)

        try #require(sanitized.multiviewPresets.count == 1)
        #expect(sanitized.multiviewPresets[0].name == "Keeps Two Safe")
        #expect(sanitized.multiviewPresets[0].urlStrings.count == 2)

        #expect(sanitized.bookmarks.count == 1)
        #expect(sanitized.bookmarks[0].title == "Good BM")

        #expect(sanitized.pinnedChannels.count == 2)
        #expect(sanitized.pinnedChannels[0].folderID == validFolder.id)
        #expect(sanitized.pinnedChannels[1].folderID == nil)
    }

    @Test("GlassGridSyncBundleCodec merge deduplicates, preserves/remaps folderIDs, and replace overwrites")
    func syncBundleMergeVsReplace() {
        let existingFolderID = UUID()
        let incomingMatchingNameFolderID = UUID()
        let incomingNewFolderID = UUID()

        let existing = GlassGridSyncBundle(
            savedWorkspaces: [
                WindowWorkspace(
                    name: "Sunday Wall",
                    windows: [WorkspaceWindowSnapshot(urlStrings: ["https://www.youtube.com/watch?v=111"])]
                )
            ],
            multiviewPresets: [
                MultiviewPreset(
                    name: "NFL Grid",
                    urlStrings: ["https://tv.youtube.com/live", "https://www.espn.com/watch/"]
                )
            ],
            bookmarks: [
                VideoBookmark(
                    videoID: "abc123",
                    urlString: "https://www.youtube.com/watch?v=abc123",
                    title: "Existing BM",
                    timestampSeconds: 42.9
                )
            ],
            pinnedFolders: [
                PinnedFolder(id: existingFolderID, name: "Sports")
            ],
            pinnedChannels: [
                PinnedItem(title: "ESPN", urlString: "https://www.espn.com/watch/", folderID: existingFolderID)
            ],
            enabledServices: ["youtube", "espn"],
            settings: GlassGridSyncSettings(appearance: .light, multiviewDuckVolumePercent: 15)
        )

        let incoming = GlassGridSyncBundle(
            savedWorkspaces: [
                WindowWorkspace(
                    name: "sunday wall", // Duplicate by case-insensitive name
                    windows: [WorkspaceWindowSnapshot(urlStrings: ["https://www.twitch.tv/esl"])]
                ),
                WindowWorkspace(
                    name: "NBA Night",
                    windows: [WorkspaceWindowSnapshot(urlStrings: ["https://www.nba.com/watch"])]
                )
            ],
            multiviewPresets: [
                MultiviewPreset(
                    name: "Different Name Same URLs",
                    urlStrings: ["https://tv.youtube.com/live", "https://www.espn.com/watch/"]
                ),
                MultiviewPreset(
                    name: "Twitch + Prime",
                    urlStrings: ["https://www.twitch.tv/esl", "https://www.primevideo.com/storefront"]
                )
            ],
            bookmarks: [
                VideoBookmark(
                    videoID: "abc123",
                    urlString: "https://www.youtube.com/watch?v=abc123",
                    title: "Duplicate BM",
                    timestampSeconds: 42.1
                ),
                VideoBookmark(
                    videoID: "xyz999",
                    urlString: "https://www.youtube.com/watch?v=xyz999",
                    title: "New BM",
                    timestampSeconds: 10
                )
            ],
            pinnedFolders: [
                PinnedFolder(id: incomingMatchingNameFolderID, name: "sports"),
                PinnedFolder(id: incomingNewFolderID, name: "Esports")
            ],
            pinnedChannels: [
                PinnedItem(title: "ESPN Duplicate", urlString: "https://www.espn.com/watch/", folderID: incomingMatchingNameFolderID),
                PinnedItem(title: "NFL+", urlString: "https://www.nfl.com/plus/", folderID: incomingMatchingNameFolderID),
                PinnedItem(title: "ESL Twitch", urlString: "https://www.twitch.tv/esl", folderID: incomingNewFolderID)
            ],
            enabledServices: ["youtube", "twitch"],
            settings: GlassGridSyncSettings(appearance: .dark, multiviewDuckVolumePercent: 40)
        )

        let (merged, mergeSummary) = GlassGridSyncBundleCodec.merge(existing: existing, incoming: incoming, mode: .merge)
        #expect(mergeSummary.mode == .merge)
        #expect(mergeSummary.workspacesAdded == 1)
        #expect(mergeSummary.presetsAdded == 1)
        #expect(mergeSummary.bookmarksAdded == 1)
        #expect(mergeSummary.foldersAdded == 1)
        #expect(mergeSummary.pinsAdded == 2)

        #expect(merged.savedWorkspaces.map(\.name) == ["Sunday Wall", "NBA Night"])
        #expect(merged.multiviewPresets.map(\.name) == ["NFL Grid", "Twitch + Prime"])
        #expect(merged.bookmarks.count == 2)
        #expect(merged.pinnedFolders.map(\.name) == ["Sports", "Esports"])

        // Pin assigned to incoming "sports" folder remaps to existingFolderID!
        let nflPin = merged.pinnedChannels.first { $0.title == "NFL+" }
        #expect(nflPin?.folderID == existingFolderID)
        let eslPin = merged.pinnedChannels.first { $0.title == "ESL Twitch" }
        #expect(eslPin?.folderID == incomingNewFolderID)
        #expect(Set(merged.enabledServices) == Set(["youtube", "espn", "twitch"]))
        #expect(merged.settings.appearance == .dark)
        #expect(merged.settings.multiviewDuckVolumePercent == 40)

        // Replace mode overwrites collections cleanly
        let (replaced, replaceSummary) = GlassGridSyncBundleCodec.merge(existing: existing, incoming: incoming, mode: .replace)
        #expect(replaceSummary.mode == .replace)
        #expect(replaced.savedWorkspaces.count == 2)
        #expect(replaced.savedWorkspaces[0].name == "sunday wall")
        #expect(replaced.pinnedFolders.map(\.id) == [incomingMatchingNameFolderID, incomingNewFolderID])
        #expect(replaced.enabledServices == ["youtube", "twitch"])
    }

    // MARK: - 3. Quick Channel-Surf & Last Stream Flip (⌘J / ⌘⇧J)

    @Test("ChannelSurfHistory enforces 24-entry LRU cap, deduplicates across services, and filters auth/generic YouTube URLs")
    func channelSurfHistoryLRUDedupAndFiltering() {
        #expect(ChannelSurfHistory.maxEntries == 24)

        var history: [ChannelSurfEntry] = []
        let baseDate = Date(timeIntervalSince1970: 1_760_000_000)

        // Auth/SSO/non-HTTPS & generic YouTube routes must be excluded
        let excludedURLs = [
            "http://www.youtube.com/watch?v=dQw4w9WgXcQ",
            "https://www.youtube.com/",
            "https://www.youtube.com/feed/subscriptions",
            "https://www.youtube.com/results?search_query=nba",
            "https://accounts.google.com/ServiceLogin",
            "https://www.twitch.tv/login",
            "https://www.amazon.com/ap/signin",
            "https://127.0.0.1/live"
        ]
        for raw in excludedURLs {
            let url = URL(string: raw)!
            #expect(!ChannelSurfHistory.isRecordableURL(url))
            history = ChannelSurfHistory.record(url: url, title: "Ignored", into: history)
        }
        #expect(history.isEmpty)

        // Service entries across YouTube, YTTV, Twitch, ESPN, Prime Video, Disney+
        let serviceURLs: [(String, String, String?)] = [
            ("https://www.youtube.com/watch?v=dQw4w9WgXcQ", "YouTube Watch", "youtube"),
            ("https://tv.youtube.com/live/nfl-redzone", "NFL RedZone", "yttv"),
            ("https://www.twitch.tv/esl", "ESL CS2", "twitch"),
            ("https://www.espn.com/watch/player/_/id/123", "Monday Night Football", "espn"),
            ("https://www.primevideo.com/detail/tnf", "Thursday Night Football", "primevideo"),
            ("https://www.disneyplus.com/video/12345", "Disney+ Stream", "disneyplus")
        ]
        for (idx, item) in serviceURLs.enumerated() {
            let url = URL(string: item.0)!
            #expect(ChannelSurfHistory.isRecordableURL(url))
            history = ChannelSurfHistory.record(
                url: url,
                title: item.1,
                now: baseDate.addingTimeInterval(Double(idx)),
                into: history
            )
            #expect(history.first?.serviceID == item.2)
        }
        #expect(history.count == 6)

        // Deduplicate same YouTube video via youtu.be short URL -> moves to MRU front without growing count
        history = ChannelSurfHistory.record(
            url: URL(string: "https://youtu.be/dQw4w9WgXcQ?t=45")!,
            title: "(3) YouTube Watch - YouTube",
            now: baseDate.addingTimeInterval(100),
            into: history
        )
        #expect(history.count == 6)
        #expect(history.first?.id == "yt:dQw4w9WgXcQ")
        #expect(history.first?.title == "YouTube Watch")

        // Fill past 24 entries -> enforces 24-entry LRU eviction of oldest
        for i in 0..<25 {
            history = ChannelSurfHistory.record(
                url: URL(string: "https://www.twitch.tv/channel_\(i)")!,
                title: "Channel \(i)",
                now: baseDate.addingTimeInterval(Double(200 + i)),
                into: history
            )
        }
        #expect(history.count == 24)
        #expect(history.first?.title == "Channel 24")
        #expect(!history.contains { $0.title == "YouTube Watch" })
    }

    @Test("ChannelSurfHistory lastFlipTarget performs A<->B flip, returns nil for empty/single matching entry, and surfItems adds ⌘J hint")
    func channelSurfLastFlipTargetAndSurfItems() {
        let urlA = URL(string: "https://tv.youtube.com/live/redzone")!
        let urlB = URL(string: "https://www.espn.com/watch/player/_/id/99")!
        let urlC = URL(string: "https://www.twitch.tv/shroud")!

        // Empty history -> nil
        #expect(ChannelSurfHistory.lastFlipTarget(currentURL: urlA, in: []) == nil)

        // Single-entry matching current -> nil
        var history = ChannelSurfHistory.record(url: urlA, title: "NFL RedZone", into: [])
        #expect(ChannelSurfHistory.lastFlipTarget(currentURL: urlA, in: history) == nil)

        // Record B -> current is B, lastFlipTarget is A
        history = ChannelSurfHistory.record(url: urlB, title: "MNF on ESPN", channel: "ESPN", into: history)
        let flipFromB = ChannelSurfHistory.lastFlipTarget(currentURL: urlB, in: history)
        #expect(flipFromB?.urlString == urlA.absoluteString)

        // Record A (simulating flip back to A) -> current is A, lastFlipTarget is B
        history = ChannelSurfHistory.record(url: urlA, title: "NFL RedZone", into: history)
        let flipFromA = ChannelSurfHistory.lastFlipTarget(currentURL: urlA, in: history)
        #expect(flipFromA?.urlString == urlB.absoluteString)

        // Record C so history has [C, A, B]
        history = ChannelSurfHistory.record(url: urlC, title: "Shroud Live", channel: "shroud", into: history)

        let allItems = ChannelSurfHistory.surfItems(query: "", currentURL: urlC, history: history)
        #expect(allItems.count == 3)
        let topFlip = allItems.first { $0.shortcutHint == "⌘J" }
        #expect(topFlip?.title == "NFL RedZone")
        #expect(topFlip?.badgeText == "Last")
        #expect(topFlip?.section == .recentStreams)

        let espnQuery = ChannelSurfHistory.surfItems(query: "espn", currentURL: urlC, history: history)
        #expect(espnQuery.count == 1)
        #expect(espnQuery[0].title == "MNF on ESPN")
        if case .openChannelSurf(let targetURL, let mode) = espnQuery[0].payload {
            #expect(targetURL == urlB)
            #expect(mode == .companion)
        } else {
            Issue.record("Expected .openChannelSurf payload")
        }
    }

    @Test("CommandPaletteEngine.rank supports recentStreams and exposes v1.7.0 ducking, backup, and channel-surf actions")
    func commandPaletteRankCompatibilityAndV170Actions() {
        let history = [
            ChannelSurfEntry(
                urlString: "https://tv.youtube.com/live/redzone",
                title: "NFL RedZone",
                channel: "YouTube TV",
                serviceID: "yttv",
                routingMode: .youtube
            ),
            ChannelSurfEntry(
                urlString: "https://www.twitch.tv/esl",
                title: "ESL Pro League",
                channel: "ESL",
                serviceID: "twitch",
                routingMode: .companion
            )
        ]

        let actions = [
            CommandPaletteActionDescriptor(action: .flipLastStream, title: "Flip to Last Stream", keywords: "flip last previous channel", systemImage: "arrow.left.arrow.right", shortcutHint: "⌘J"),
            CommandPaletteActionDescriptor(action: .openQuickChannelSurf, title: "Quick Channel-Surf", keywords: "channel surf recent streams", systemImage: "tv.and.mediabox", shortcutHint: "⌘⇧J"),
            CommandPaletteActionDescriptor(action: .toggleMultiviewAudioDucking, title: "Toggle Multiview Audio Ducking", keywords: "ducking audio mix", systemImage: "speaker.wave.2"),
            CommandPaletteActionDescriptor(action: .exportSyncBundle, title: "Export Sync Bundle (.glassgrid)", keywords: "backup export sync bundle", systemImage: "square.and.arrow.up")
        ]

        let emptyRanked = CommandPaletteEngine.rank(
            query: "",
            openTabs: [],
            presets: [],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            recentStreams: history,
            actions: actions,
            suggestions: []
        )
        #expect(emptyRanked.contains { $0.section == .recentStreams && $0.title == "NFL RedZone" })

        let flipQuery = CommandPaletteEngine.rank(
            query: "flip last",
            openTabs: [],
            presets: [],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            recentStreams: history,
            actions: actions,
            suggestions: []
        )
        #expect(flipQuery.contains { item in
            item.payload == .runAction(.flipLastStream)
        })

        let surfQuery = CommandPaletteEngine.rank(
            query: "channel surf",
            openTabs: [],
            presets: [],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            recentStreams: history,
            actions: actions,
            suggestions: []
        )
        #expect(surfQuery.contains { item in
            item.payload == .runAction(.openQuickChannelSurf)
        })
    }
}
