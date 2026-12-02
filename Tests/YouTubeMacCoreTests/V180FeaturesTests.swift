import CoreGraphics
import Foundation
import Testing
@testable import YouTubeMacCore

@Suite("v1.8.0 Features Tests — Streaming Profiles, Game Reminders, Live Chat & Command Palette")
struct V180FeaturesTests {

    // MARK: - 1. Multi-Account Streaming Profiles, Workspaces & Sync Bundle

    @Test("StreamingProfileCatalog enforces non-zero UUID, normalization, sanitization, and 8-profile cap")
    func streamingProfileCatalogNormalizationAndGuards() throws {
        let zeroUUID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000000"))

        #expect(StreamingProfileCatalog.isAllZeroUUID(zeroUUID))
        #expect(!StreamingProfileCatalog.isAllZeroUUID(StreamingProfileCatalog.defaultProfileID))
        #expect(!StreamingProfileCatalog.isAllZeroUUID(StreamingProfileCatalog.defaultProfile.id))
        #expect(StreamingProfileCatalog.defaultProfile.isDefault)
        #expect(StreamingProfileCatalog.maxProfiles == 8)

        // Direct init with all-zero UUID must never store an all-zero UUID (WKWebsiteDataStore throws on it)
        let coercedCustom = StreamingProfile(id: zeroUUID, name: "Work", isDefault: false)
        #expect(!StreamingProfileCatalog.isAllZeroUUID(coercedCustom.id))
        #expect(coercedCustom.id != StreamingProfileCatalog.defaultProfileID)

        let coercedDefault = StreamingProfile(id: zeroUUID, name: "Default", isDefault: true)
        #expect(coercedDefault.id == StreamingProfileCatalog.defaultProfileID)

        // Normalize forces Default first, sanitizes names/symbols, dedupes IDs & case-insensitive names, caps at 8
        let dupID = UUID()
        let extraDefaultID = UUID()
        let validCustom1 = StreamingProfile(
            id: dupID,
            name: "  Sports   Account \n",
            symbolName: "sportscourt.fill",
            accent: .emerald
        )
        let duplicateIDCandidate = StreamingProfile(
            id: dupID,
            name: "Different Name Same ID",
            symbolName: "tv.fill",
            accent: .blue
        )
        let duplicateNameCandidate = StreamingProfile(
            id: UUID(),
            name: "sports account",
            symbolName: "tv.fill",
            accent: .amber
        )
        let badSymbolCandidate = StreamingProfile(
            id: UUID(),
            name: "Family",
            symbolName: "trash.slash.evil",
            accent: .violet
        )
        let emptyNameCandidate = StreamingProfile(
            id: UUID(),
            name: "   \n\t  ",
            symbolName: "tv.fill",
            accent: .teal
        )
        let extraDefaultCandidate = StreamingProfile(
            id: extraDefaultID,
            name: "Spoofed Default",
            symbolName: "house.fill",
            accent: .indigo,
            isDefault: true
        )

        var rawProfiles: [StreamingProfile] = [
            validCustom1,
            duplicateIDCandidate,
            duplicateNameCandidate,
            badSymbolCandidate,
            emptyNameCandidate,
            extraDefaultCandidate
        ]
        for idx in 1...10 {
            rawProfiles.append(
                StreamingProfile(
                    id: UUID(),
                    name: "Extra Profile \(idx)",
                    symbolName: "tv.fill",
                    accent: .slate
                )
            )
        }

        let normalized = StreamingProfileCatalog.normalize(rawProfiles)
        #expect(normalized.count == 8)
        #expect(normalized[0].id == StreamingProfileCatalog.defaultProfileID)
        #expect(normalized[0].isDefault)
        #expect(normalized[1].id == dupID)
        #expect(normalized[1].name == "Sports Account")
        #expect(normalized[1].symbolName == "sportscourt.fill")
        #expect(normalized[2].name == "Family")
        #expect(normalized[2].symbolName == "person.crop.circle.fill")
        #expect(!normalized.contains { $0.id == extraDefaultID })
        #expect(!normalized.contains { $0.name == "Different Name Same ID" })
        #expect(!normalized.contains { StreamingProfileCatalog.isAllZeroUUID($0.id) })

        // Long names capped to maxNameLength (40)
        let longName = String(repeating: "A", count: 60)
        #expect(StreamingProfileCatalog.sanitizeName(longName).count == StreamingProfileCatalog.maxNameLength)

        // Encode/decode round-trip preserves normalized set
        let encoded = try #require(StreamingProfileCatalog.encode(rawProfiles))
        let decoded = StreamingProfileCatalog.decode(from: encoded)
        #expect(decoded.count == 8)
        #expect(decoded[0].id == StreamingProfileCatalog.defaultProfileID)
        #expect(decoded[1].name == "Sports Account")
    }

    @Test("StreamingProfileCatalog resolve and find fall back cleanly to Default")
    func streamingProfileResolveAndFind() throws {
        let zeroUUID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000000"))
        let sportsID = UUID()
        let gamingID = UUID()
        let profiles = [
            StreamingProfile(id: sportsID, name: "Sports Wall", symbolName: "sportscourt.fill", accent: .emerald),
            StreamingProfile(id: gamingID, name: "Gaming Alt", symbolName: "gamecontroller.fill", accent: .violet)
        ]

        // resolve
        #expect(StreamingProfileCatalog.resolve(id: nil, in: profiles).isDefault)
        #expect(StreamingProfileCatalog.resolve(id: zeroUUID, in: profiles).isDefault)
        #expect(StreamingProfileCatalog.resolve(id: UUID(), in: profiles).isDefault)
        #expect(StreamingProfileCatalog.resolve(id: StreamingProfileCatalog.defaultProfileID, in: profiles).isDefault)
        #expect(StreamingProfileCatalog.resolve(id: sportsID, in: profiles).id == sportsID)

        // find by UUID string, zero UUID -> Default, exact case-insensitive, prefix, substring, empty
        #expect(StreamingProfileCatalog.find(query: gamingID.uuidString, in: profiles)?.id == gamingID)
        #expect(StreamingProfileCatalog.find(query: zeroUUID.uuidString, in: profiles)?.isDefault == true)
        #expect(StreamingProfileCatalog.find(query: "sports wall", in: profiles)?.id == sportsID)
        #expect(StreamingProfileCatalog.find(query: "Gam", in: profiles)?.id == gamingID)
        #expect(StreamingProfileCatalog.find(query: "Alt", in: profiles)?.id == gamingID)
        #expect(StreamingProfileCatalog.find(query: "   ", in: profiles) == nil)
        #expect(StreamingProfileCatalog.find(query: "nonexistent", in: profiles) == nil)
    }

    @Test("WindowWorkspace profileID supports optional encode/decode and coerces all-zero UUID to nil")
    func windowWorkspaceProfileIDHandling() throws {
        let zeroUUID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000000"))
        let customProfileID = UUID()
        let fixedDate = Date(timeIntervalSince1970: 1_765_000_000)

        let zeroSnapshot = WorkspaceWindowSnapshot(
            urlStrings: ["https://www.youtube.com/watch?v=dQw4w9WgXcQ"],
            profileID: zeroUUID
        )
        #expect(zeroSnapshot.profileID == nil)

        // Decode legacy JSON without profileID key and raw JSON with all-zero profileID
        let decoder = JSONDecoder()
        let legacyJSON = Data(#"{"urlStrings":["https://www.youtube.com/watch?v=dQw4w9WgXcQ"]}"#.utf8)
        let decodedLegacy = try decoder.decode(WorkspaceWindowSnapshot.self, from: legacyJSON)
        #expect(decodedLegacy.profileID == nil)

        let zeroJSON = Data(#"{"urlStrings":["https://www.youtube.com/watch?v=dQw4w9WgXcQ"],"profileID":"00000000-0000-0000-0000-000000000000"}"#.utf8)
        let decodedZero = try decoder.decode(WorkspaceWindowSnapshot.self, from: zeroJSON)
        #expect(decodedZero.profileID == nil)

        // Workspace codec round-trip preserves valid non-zero profileID
        let workspace = WindowWorkspace(
            name: "Game Day",
            createdAt: fixedDate,
            updatedAt: fixedDate,
            windows: [
                WorkspaceWindowSnapshot(
                    urlStrings: ["https://tv.youtube.com/live"],
                    profileID: customProfileID
                )
            ]
        )
        let encoded = try #require(WindowWorkspaceCodec.encodeWorkspaces([workspace]))
        let decodedWorkspaces = WindowWorkspaceCodec.decodeWorkspaces(from: encoded)
        #expect(decodedWorkspaces.count == 1)
        #expect(decodedWorkspaces[0].windows.first?.profileID == customProfileID)
    }

    @Test("GlassGridSyncBundle encodes profiles metadata-only without cookies/tokens and enforces 8-profile decode/merge cap")
    func syncBundleProfilesMetadataOnlyAndCap() throws {
        let customProfileID = UUID()
        let fixedDate = Date(timeIntervalSince1970: 1_765_000_000)

        let bundle = GlassGridSyncBundle(
            schemaVersion: 1,
            appVersion: GlassGridSyncBundleCodec.currentAppVersion,
            exportedAt: fixedDate,
            profiles: [
                StreamingProfileCatalog.defaultProfile,
                StreamingProfile(
                    id: customProfileID,
                    name: "Sports Account",
                    symbolName: "sportscourt.fill",
                    accent: .emerald,
                    isDefault: false,
                    createdAt: fixedDate
                )
            ]
        )
        #expect(bundle.counts.profiles == 2)

        let data = try GlassGridSyncBundleCodec.encode(bundle)
        let jsonString = try #require(String(data: data, encoding: .utf8))
        for forbiddenKey in [
            "cookie",
            "cookies",
            "token",
            "http-token",
            "WKWebsiteDataStore",
            "signedIn",
            "password",
            "credential"
        ] {
            #expect(!jsonString.localizedCaseInsensitiveContains(forbiddenKey))
        }

        let decoded = try GlassGridSyncBundleCodec.decode(from: data)
        #expect(decoded.profiles.count == 2)
        #expect(decoded.profiles[0].isDefault)
        #expect(decoded.profiles[1].id == customProfileID)
        #expect(decoded.profiles[1].name == "Sports Account")

        // Decode rejects > 8 profiles
        let tooManyProfiles = (0..<9).map { idx in
            #"{"id":"\#(UUID().uuidString)","name":"Profile \#(idx)"}"#
        }.joined(separator: ",")
        let oversizeJSON = Data(#"{"schemaVersion":1,"profiles":[\#(tooManyProfiles)]}"#.utf8)
        #expect(throws: GlassGridSyncBundleError.exceedsArrayLimit(section: "profiles", count: 9, limit: 8)) {
            try GlassGridSyncBundleCodec.decode(from: oversizeJSON)
        }

        // Merge enforces 8-profile cap and dedupes by ID / case-insensitive name
        let existingProfiles = [StreamingProfileCatalog.defaultProfile] + (1...5).map { idx in
            StreamingProfile(name: "Existing \(idx)", accent: .blue)
        }
        let incomingProfiles = [
            StreamingProfile(name: "existing 1", accent: .amber), // duplicate name
            StreamingProfile(name: "Incoming A", accent: .teal),
            StreamingProfile(name: "Incoming B", accent: .indigo),
            StreamingProfile(name: "Incoming C", accent: .slate)
        ]
        let (merged, summary) = GlassGridSyncBundleCodec.merge(
            existing: GlassGridSyncBundle(profiles: existingProfiles),
            incoming: GlassGridSyncBundle(profiles: incomingProfiles),
            mode: .merge
        )
        #expect(merged.profiles.count == 8)
        #expect(summary.profilesAdded == 2)
        #expect(merged.profiles.contains { $0.name == "Incoming A" })
        #expect(merged.profiles.contains { $0.name == "Incoming B" })
        #expect(!merged.profiles.contains { $0.name == "Incoming C" })
    }

    // MARK: - 2. Game-Start Reminders & Auto-Tune Evaluator

    @Test("GameReminderStoreCodec enforces gameID dedup, 24-cap, 0...1800 leadTime clamping, and SSRF filtering")
    func gameReminderStoreCodecConstraintsAndSecurity() {
        let baseDate = Date(timeIntervalSince1970: 1_765_000_000)

        #expect(GameReminderStoreCodec.maxReminders == 24)
        #expect(GameReminderStoreCodec.clampLeadTime(-120) == 0)
        #expect(GameReminderStoreCodec.clampLeadTime(0) == 0)
        #expect(GameReminderStoreCodec.clampLeadTime(300) == 300)
        #expect(GameReminderStoreCodec.clampLeadTime(1800) == 1800)
        #expect(GameReminderStoreCodec.clampLeadTime(7200) == 1800)
        #expect(GameReminderStoreCodec.clampLeadTime(.nan) == 0)
        #expect(GameReminderStoreCodec.clampLeadTime(.infinity) == 0)

        // SSRF / non-HTTPS / auth URLs stripped cleanly
        let unsafeURLs = [
            "http://www.youtube.com/watch?v=dQw4w9WgXcQ",
            "https://127.0.0.1:41773/mcp",
            "https://localhost/watch",
            "https://169.254.169.254/latest/meta-data",
            "file:///etc/passwd",
            "javascript:alert(1)",
            "https://accounts.google.com/ServiceLogin"
        ]
        for raw in unsafeURLs {
            #expect(GameReminderStoreCodec.sanitizeStreamURLString(raw, tier: .fullControl) == nil)
        }
        #expect(
            GameReminderStoreCodec.sanitizeStreamURLString("https://tv.youtube.com/live/redzone", tier: .playbackAndNavigation)
                == "https://tv.youtube.com/live/redzone"
        )
        #expect(
            GameReminderStoreCodec.sanitizeStreamURLString("https://tv.youtube.com/live/redzone", tier: .readOnly) == nil
        )

        // Upsert deduplicates by gameID and preserves 24-reminder cap
        var reminders: [GameReminder] = []
        let first = GameReminder(
            gameID: "nfl-401",
            league: .nfl,
            matchup: "KC @ BUF",
            startTime: baseDate.addingTimeInterval(3600),
            action: .notifyOnly,
            streamURLString: "https://127.0.0.1/bad",
            leadTimeSeconds: 9999,
            createdAt: baseDate
        )
        #expect(first.streamURLString == nil)
        #expect(first.leadTimeSeconds == 1800)

        reminders = GameReminderStoreCodec.upsert(first, into: reminders)
        #expect(reminders.count == 1)

        let replacement = GameReminder(
            gameID: "nfl-401",
            league: .nfl,
            matchup: "KC @ BUF",
            startTime: baseDate.addingTimeInterval(3600),
            action: .autoTune,
            streamURLString: "https://tv.youtube.com/live/kc-buf",
            serviceID: "yttv",
            leadTimeSeconds: -30,
            createdAt: baseDate.addingTimeInterval(10)
        )
        reminders = GameReminderStoreCodec.upsert(replacement, into: reminders)
        #expect(reminders.count == 1)
        #expect(reminders[0].action == .autoTune)
        #expect(reminders[0].leadTimeSeconds == 0)
        #expect(reminders[0].streamURLString == "https://tv.youtube.com/live/kc-buf")

        // Empty gameID ignored
        reminders = GameReminderStoreCodec.upsert(
            GameReminder(gameID: "   ", league: .nba, matchup: "Empty", startTime: baseDate),
            into: reminders
        )
        #expect(reminders.count == 1)

        // Cap at 24
        for idx in 1...30 {
            let entry = GameReminder(
                gameID: "nba-\(idx)",
                league: .nba,
                matchup: "Game \(idx)",
                startTime: baseDate.addingTimeInterval(Double(idx * 600)),
                createdAt: baseDate.addingTimeInterval(Double(idx))
            )
            reminders = GameReminderStoreCodec.upsert(entry, into: reminders)
        }
        #expect(reminders.count == 24)
    }

    @Test("GameReminderEvaluator fires due or live reminders idempotently, prunes >6h stale, and resolves Auto-Tune preference order")
    func gameReminderEvaluatorDueIdempotencyPruneAndAutoTune() throws {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let awayTeam = TeamScore(espnTeamID: "1", abbreviation: "KC", displayName: "Chiefs", shortName: "KC", score: 0)
        let homeTeam = TeamScore(espnTeamID: "2", abbreviation: "BUF", displayName: "Bills", shortName: "BUF", score: 0)

        // 1. Due by lead-time clock (startTime = now + 120, leadTime = 300 -> triggerDate = now - 180 <= now)
        let clockDue = GameReminder(
            gameID: "clock-due",
            league: .nfl,
            matchup: "KC @ BUF",
            startTime: now.addingTimeInterval(120),
            action: .autoTune,
            streamURLString: "https://www.twitch.tv/esl",
            serviceID: "espn",
            leadTimeSeconds: 300,
            createdAt: now.addingTimeInterval(-600)
        )

        // 2. Future triggerDate, but matched LiveGame is already .live
        let liveFeedDue = GameReminder(
            gameID: "live-feed-due",
            league: .nba,
            matchup: "LAL @ BOS",
            startTime: now.addingTimeInterval(900),
            action: .notifyOnly,
            leadTimeSeconds: 0,
            createdAt: now.addingTimeInterval(-600)
        )

        // 3. Future pregame not yet due
        let futurePending = GameReminder(
            gameID: "future-pending",
            league: .nhl,
            matchup: "NYR @ BOS",
            startTime: now.addingTimeInterval(3600),
            action: .notifyOnly,
            leadTimeSeconds: 300,
            createdAt: now.addingTimeInterval(-600)
        )

        // 4. Stale (> 6h past startTime)
        let staleReminder = GameReminder(
            gameID: "stale-old",
            league: .mlb,
            matchup: "NYY @ LAD",
            startTime: now.addingTimeInterval(-(6 * 3600 + 60)),
            action: .notifyOnly,
            createdAt: now.addingTimeInterval(-30000)
        )

        let liveGames = [
            LiveGame(id: "live-feed-due", league: .nba, status: .live, statusDetail: "Q1 10:00", startTime: now, away: awayTeam, home: homeTeam),
            LiveGame(id: "future-pending", league: .nhl, status: .pregame, statusDetail: "7:00 PM", startTime: now.addingTimeInterval(3600), away: awayTeam, home: homeTeam)
        ]

        let firstEval = GameReminderEvaluator.evaluateDue(
            reminders: [clockDue, liveFeedDue, futurePending, staleReminder],
            now: now,
            liveGames: liveGames
        )
        #expect(firstEval.prunedCount == 1)
        #expect(firstEval.didChange)
        #expect(firstEval.dueReminders.map(\.gameID) == ["clock-due", "live-feed-due"])
        #expect(firstEval.updatedReminders.count == 3)
        #expect(!firstEval.updatedReminders.contains { $0.gameID == "stale-old" })

        let updatedFuture = try #require(firstEval.updatedReminders.first { $0.gameID == "future-pending" })
        #expect(updatedFuture.isPending)

        // Idempotency: immediate second evaluation must NOT double-fire
        let secondEval = GameReminderEvaluator.evaluateDue(
            reminders: firstEval.updatedReminders,
            now: now.addingTimeInterval(5),
            liveGames: liveGames
        )
        #expect(secondEval.dueReminders.isEmpty)
        #expect(secondEval.prunedCount == 0)
        #expect(!secondEval.didChange)

        // Stale pruning also enforced during GameReminderStoreCodec.decode(from:now:)
        let encodedWithStale = try #require(GameReminderStoreCodec.encode([futurePending, staleReminder]))
        let decodedFreshOnly = GameReminderStoreCodec.decode(from: encodedWithStale, now: now)
        #expect(decodedFreshOnly.map(\.gameID) == ["future-pending"])

        // Auto-Tune preference order:
        // (1) validated streamURL -> companion for Twitch, youtube for tv.youtube.com
        let twitchTarget = try #require(GameReminderEvaluator.resolveAutoTuneTarget(for: clockDue))
        #expect(twitchTarget.url.absoluteString == "https://www.twitch.tv/esl")
        #expect(twitchTarget.routingMode == .companion)

        let yttvStreamReminder = GameReminder(
            gameID: "yttv-stream",
            league: .nfl,
            matchup: "KC @ BUF",
            startTime: now,
            action: .autoTune,
            streamURLString: "https://tv.youtube.com/live/redzone",
            serviceID: "espn"
        )
        let yttvStreamTarget = try #require(GameReminderEvaluator.resolveAutoTuneTarget(for: yttvStreamReminder))
        #expect(yttvStreamTarget.url.absoluteString == "https://tv.youtube.com/live/redzone")
        #expect(yttvStreamTarget.routingMode == .youtube)

        // (2) serviceID fallback when streamURLString is nil/blocked
        let serviceOnlyReminder = GameReminder(
            gameID: "service-only",
            league: .nba,
            matchup: "LAL @ BOS",
            startTime: now,
            action: .autoTune,
            streamURLString: "https://127.0.0.1/bad",
            serviceID: "espn"
        )
        let espnTarget = try #require(GameReminderEvaluator.resolveAutoTuneTarget(for: serviceOnlyReminder))
        #expect(espnTarget.url == StreamingServiceCatalog.service(id: "espn")?.homeURL)
        #expect(espnTarget.routingMode == .companion)

        // (3) YouTube TV fallback when enabledServiceIDs includes "yttv"
        let noTargetReminder = GameReminder(
            gameID: "no-target",
            league: .nfl,
            matchup: "DAL @ PHI",
            startTime: now,
            action: .autoTune
        )
        let yttvFallback = try #require(
            GameReminderEvaluator.resolveAutoTuneTarget(for: noTargetReminder, enabledServiceIDs: ["youtube", "yttv"])
        )
        #expect(yttvFallback.url == StreamingServiceCatalog.service(id: "yttv")?.homeURL)
        #expect(yttvFallback.routingMode == .youtube)

        // (4) YouTube search fallback when "yttv" is NOT enabled
        let searchFallback = try #require(
            GameReminderEvaluator.resolveAutoTuneTarget(for: noTargetReminder, enabledServiceIDs: ["youtube"])
        )
        #expect(searchFallback.url.host == "www.youtube.com")
        #expect(searchFallback.url.path == "/results")
        #expect(searchFallback.routingMode == .youtube)
    }

    // MARK: - 3. Companion Live Chat Pop-Out Drawer

    @Test("LiveChatURLBuilder builds canonical YouTube/Twitch popout chat URLs, rejects reserved/SSRF URLs, and enforces strict allowlist")
    func liveChatURLBuilderAndAllowlist() throws {
        // YouTube watch, /live/, and youtu.be variants
        let ytWatch = try #require(URL(string: "https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=30"))
        let ytLive = try #require(URL(string: "https://www.youtube.com/live/dQw4w9WgXcQ?si=abc"))
        let ytShort = try #require(URL(string: "https://youtu.be/dQw4w9WgXcQ"))

        for ytURL in [ytWatch, ytLive, ytShort] {
            let target = try #require(LiveChatURLBuilder.resolveTarget(for: ytURL))
            #expect(target.platform == .youtube)
            #expect(target.identifier == "dQw4w9WgXcQ")

            let lightURL = try #require(LiveChatURLBuilder.chatURL(for: ytURL, darkMode: false))
            #expect(lightURL.absoluteString == "https://www.youtube.com/live_chat?is_popout=1&v=dQw4w9WgXcQ")
            #expect(LiveChatURLBuilder.isAllowedChatNavigationURL(lightURL))

            let darkURL = try #require(LiveChatURLBuilder.chatURL(for: ytURL, darkMode: true))
            #expect(darkURL.absoluteString == "https://www.youtube.com/live_chat?is_popout=1&v=dQw4w9WgXcQ&dark_theme=1")
            #expect(LiveChatURLBuilder.isAllowedChatNavigationURL(darkURL))
        }

        // Twitch channel URLs
        let twitchURL = try #require(URL(string: "https://www.twitch.tv/shroud"))
        let twitchApex = try #require(URL(string: "https://twitch.tv/esl_cs"))
        for url in [twitchURL, twitchApex] {
            let target = try #require(LiveChatURLBuilder.resolveTarget(for: url))
            #expect(target.platform == .twitch)
            let light = try #require(target.chatURL(darkMode: false))
            #expect(light.absoluteString == "https://www.twitch.tv/popout/\(target.identifier)/chat")
            #expect(LiveChatURLBuilder.isAllowedChatNavigationURL(light))

            let dark = try #require(target.chatURL(darkMode: true))
            #expect(dark.absoluteString == "https://www.twitch.tv/popout/\(target.identifier)/chat?darkpopout")
            #expect(LiveChatURLBuilder.isAllowedChatNavigationURL(dark))
        }

        // Reserved Twitch non-channel paths & subpaths must reject
        for reserved in [
            "https://www.twitch.tv/directory",
            "https://www.twitch.tv/videos",
            "https://www.twitch.tv/settings",
            "https://www.twitch.tv/popout",
            "https://www.twitch.tv/login",
            "https://www.twitch.tv/browse",
            "https://www.twitch.tv/following",
            "https://www.twitch.tv/directory/game/Valorant",
            "https://www.twitch.tv/shroud/videos"
        ] {
            let url = try #require(URL(string: reserved))
            #expect(LiveChatURLBuilder.resolveTarget(for: url) == nil)
            #expect(LiveChatURLBuilder.chatURL(for: url, darkMode: true) == nil)
        }

        // Invalid / SSRF / non-watch / file URLs must reject
        for invalid in [
            "http://127.0.0.1:41773/watch?v=dQw4w9WgXcQ",
            "https://127.0.0.1/shroud",
            "file:///etc/passwd",
            "javascript:alert(1)",
            "https://www.youtube.com/",
            "https://www.youtube.com/results?search_query=nba",
            "https://www.espn.com/watch/"
        ] {
            if let url = URL(string: invalid) {
                #expect(LiveChatURLBuilder.resolveTarget(for: url) == nil)
                #expect(!LiveChatURLBuilder.isAllowedChatNavigationURL(url))
            }
        }

        // Strict navigation allowlist rejects non-HTTPS, userinfo, auth routes, and non-chat paths
        for disallowedNav in [
            "http://www.youtube.com/live_chat?is_popout=1&v=dQw4w9WgXcQ",
            "https://user:pass@www.youtube.com/live_chat?is_popout=1&v=dQw4w9WgXcQ",
            "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
            "https://www.youtube.com/live_chat?is_popout=1",
            "https://accounts.google.com/ServiceLogin",
            "https://www.twitch.tv/shroud",
            "https://www.twitch.tv/popout/directory/chat",
            "https://www.twitch.tv/popout/shroud/settings",
            "https://evil.example.com/live_chat?v=dQw4w9WgXcQ"
        ] {
            let url = try #require(URL(string: disallowedNav))
            #expect(!LiveChatURLBuilder.isAllowedChatNavigationURL(url))
        }
    }

    @Test("LiveChatLayout clamps drawer width to 280...520 while preserving 480pt minimum web content width")
    func liveChatLayoutWidthClamping() {
        #expect(LiveChatLayout.defaultWidth == 340)
        #expect(LiveChatLayout.minWidth == 280)
        #expect(LiveChatLayout.maxWidth == 520)
        #expect(LiveChatLayout.minimumWebContentWidth == 480)

        #expect(LiveChatLayout.clampWidth(100) == 280)
        #expect(LiveChatLayout.clampWidth(280) == 280)
        #expect(LiveChatLayout.clampWidth(360) == 360)
        #expect(LiveChatLayout.clampWidth(520) == 520)
        #expect(LiveChatLayout.clampWidth(900) == 520)
        #expect(LiveChatLayout.clampWidth(.nan) == 340)
        #expect(LiveChatLayout.clampWidth(.infinity) == 340)

        // Wide window with sidebar visible (1400 - 234 - 6 - 480 = 680 available) -> honors clamped 520
        #expect(LiveChatLayout.effectiveWidth(requested: 600, windowWidth: 1400, isSidebarVisible: true) == 520)

        // Medium window with sidebar visible (1050 - 234 - 6 - 480 = 330 available) -> caps at 330 to preserve 480pt web content
        #expect(LiveChatLayout.effectiveWidth(requested: 400, windowWidth: 1050, isSidebarVisible: true) == 330)

        // Same window with sidebar collapsed (1050 - 0 - 6 - 480 = 564 available) -> allows full 400
        #expect(LiveChatLayout.effectiveWidth(requested: 400, windowWidth: 1050, isSidebarVisible: false) == 400)

        // Very narrow window (< 486pt without sidebar) -> clamps cleanly to 0
        #expect(LiveChatLayout.effectiveWidth(requested: 340, windowWidth: 460, isSidebarVisible: false) == 0)
    }

    // MARK: - 4. Command Palette Compatibility

    @Test("CommandPaletteEngine.rank supports v1.8.0 actions and StreamingProfile switching")
    func commandPaletteRankV180ActionsAndProfiles() {
        let sportsProfile = StreamingProfile(
            id: UUID(),
            name: "Sunday Sports",
            symbolName: "sportscourt.fill",
            accent: .emerald
        )
        let profiles = [StreamingProfileCatalog.defaultProfile, sportsProfile]

        let actions = [
            CommandPaletteActionDescriptor(
                action: .toggleLiveChat,
                title: "Toggle Live Chat Drawer",
                keywords: "live chat popout youtube twitch",
                systemImage: "bubble.left.and.bubble.right",
                shortcutHint: "⌘⌥U"
            ),
            CommandPaletteActionDescriptor(
                action: .newWindowWithProfile,
                title: "New Window with Profile",
                keywords: "profile account isolated window",
                systemImage: "person.badge.plus"
            ),
            CommandPaletteActionDescriptor(
                action: .manageGameReminders,
                title: "Manage Game-Start Reminders",
                keywords: "reminder alert auto tune sports pregame",
                systemImage: "bell.badge"
            )
        ]

        let chatRanked = CommandPaletteEngine.rank(
            query: "live chat",
            openTabs: [],
            presets: [],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            profiles: profiles,
            actions: actions,
            suggestions: []
        )
        #expect(chatRanked.contains { $0.payload == .runAction(.toggleLiveChat) })

        let newWinProfileRanked = CommandPaletteEngine.rank(
            query: "new window profile",
            openTabs: [],
            presets: [],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            profiles: profiles,
            actions: actions,
            suggestions: []
        )
        #expect(newWinProfileRanked.contains { $0.payload == .runAction(.newWindowWithProfile) })

        let reminderRanked = CommandPaletteEngine.rank(
            query: "game reminder",
            openTabs: [],
            presets: [],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            profiles: profiles,
            actions: actions,
            suggestions: []
        )
        #expect(reminderRanked.contains { $0.payload == .runAction(.manageGameReminders) })

        let profileRanked = CommandPaletteEngine.rank(
            query: "Sunday Sports",
            openTabs: [],
            presets: [],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            profiles: profiles,
            actions: actions,
            suggestions: []
        )
        #expect(profileRanked.contains { $0.payload == .switchWindowProfile(sportsProfile.id) })
    }
}
