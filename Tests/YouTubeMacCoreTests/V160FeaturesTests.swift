import CoreGraphics
import Foundation
import Testing
@testable import YouTubeMacCore

@Suite("v1.6.0 Features Tests — Workspaces, Smart Audio Focus & Watch-Party Sync")
struct V160FeaturesTests {

    // MARK: - Helpers

    private func makeLiveGame(
        id: String = "g-1",
        league: SportsLeague,
        status: GameStatus = .live,
        statusDetail: String = "",
        clock: String? = nil,
        period: Int? = nil,
        awayScore: Int = 0,
        homeScore: Int = 0,
        isRedZone: Bool = false,
        runnersOnBaseText: String? = nil,
        winProbHistory: [WinProbabilityPoint] = []
    ) -> LiveGame {
        LiveGame(
            id: id,
            league: league,
            status: status,
            statusDetail: statusDetail,
            clock: clock,
            period: period,
            away: TeamScore(espnTeamID: "a-\(id)", abbreviation: "AWY", displayName: "Away", shortName: "Away", score: awayScore),
            home: TeamScore(espnTeamID: "h-\(id)", abbreviation: "HME", displayName: "Home", shortName: "Home", score: homeScore),
            situation: GameSituation(isRedZone: isRedZone, runnersOnBaseText: runnersOnBaseText),
            espnWinProbHistory: winProbHistory
        )
    }

    // MARK: - 1. Multi-Display Sports Wall Workspaces

    @Test("WorkspaceNormalizedRect converts and resolves frames across positive and negative monitor origins")
    func workspaceNormalizedRectMultiMonitorOriginsAndBounds() {
        let primaryVisible = CGRect(x: 0, y: 25, width: 2560, height: 1415)
        let leftNegativeVisible = CGRect(x: -1920, y: -360, width: 1920, height: 1055)

        // Positive origin round-trip
        let primaryWindow = CGRect(x: 128, y: 166.5, width: 1280, height: 800)
        let normPrimary = WorkspaceNormalizedRect.from(windowFrame: primaryWindow, in: primaryVisible)
        let resolvedPrimary = normPrimary.resolvedFrame(in: primaryVisible)
        #expect(resolvedPrimary.integral == resolvedPrimary)
        #expect(primaryVisible.contains(resolvedPrimary))
        #expect(resolvedPrimary.width >= 780)
        #expect(resolvedPrimary.height >= 520)

        // Negative multi-monitor origin round-trip
        let negWindow = CGRect(x: -1600, y: -200, width: 1100, height: 700)
        let normNeg = WorkspaceNormalizedRect.from(windowFrame: negWindow, in: leftNegativeVisible)
        let resolvedNeg = normNeg.resolvedFrame(in: leftNegativeVisible)
        #expect(resolvedNeg.integral == resolvedNeg)
        #expect(leftNegativeVisible.contains(resolvedNeg))
        #expect(abs(resolvedNeg.minX - (-1600)) <= 2)
        #expect(abs(resolvedNeg.minY - (-200)) <= 2)
        #expect(abs(resolvedNeg.width - 1100) <= 2)
        #expect(abs(resolvedNeg.height - 700) <= 2)

        // Enforces minimum 780x520 clamped inside displayVisibleFrame even near bottom-right edge
        let tinyNearEdge = WorkspaceNormalizedRect(x: 0.95, y: 0.95, width: 0.15, height: 0.15)
        let clampedEdge = tinyNearEdge.resolvedFrame(in: leftNegativeVisible)
        #expect(clampedEdge.integral == clampedEdge)
        #expect(clampedEdge.width == 780)
        #expect(clampedEdge.height == 520)
        #expect(leftNegativeVisible.contains(clampedEdge))
        #expect(clampedEdge.maxX <= leftNegativeVisible.maxX)
        #expect(clampedEdge.maxY <= leftNegativeVisible.maxY)

        // Display smaller than 780x520 clamps safely to display bounds
        let smallDisplay = CGRect(x: -600, y: 0, width: 600, height: 400)
        let smallResolved = tinyNearEdge.resolvedFrame(in: smallDisplay)
        #expect(smallResolved.width == 600)
        #expect(smallResolved.height == 400)
        #expect(smallDisplay.contains(smallResolved))

        // Non-finite inputs fail safely without NaN/Inf propagation
        let nonFiniteNorm = WorkspaceNormalizedRect.from(
            windowFrame: CGRect(x: CGFloat.nan, y: 0, width: 800, height: 600),
            in: primaryVisible
        )
        #expect(nonFiniteNorm == .defaultCentered)
        #expect(WorkspaceNormalizedRect.defaultCentered.resolvedFrame(in: .zero) == .zero)
    }

    @Test("WorkspaceDisplayMatcher resolves displayID, case-insensitive name, index, primary fallback, and +28/-28 cascade")
    func workspaceDisplayMatcherResolutionAndCascade() {
        let primary = ConnectedDisplayDescriptor(
            id: 101,
            name: "Studio Display",
            visibleFrame: CGRect(x: 0, y: 0, width: 2560, height: 1415),
            pixelWidth: 5120,
            pixelHeight: 2880,
            isPrimary: true
        )
        let secondary = ConnectedDisplayDescriptor(
            id: 202,
            name: "LG UltraFine",
            visibleFrame: CGRect(x: -1920, y: 0, width: 1920, height: 1055),
            pixelWidth: 3840,
            pixelHeight: 2160,
            isPrimary: false
        )
        let displays = [primary, secondary]

        let rect = WorkspaceNormalizedRect(x: 0.1, y: 0.1, width: 0.5, height: 0.5)
        let exactByID = WorkspaceWindowSnapshot(
            displayID: 202,
            displayName: "Wrong Name",
            displayIndex: 0,
            normalizedFrame: rect,
            urlStrings: ["https://www.youtube.com/watch?v=dQw4w9WgXcQ"]
        )
        let fallbackByName = WorkspaceWindowSnapshot(
            displayID: 999,
            displayName: "  lg ultrafine ",
            displayIndex: 0,
            normalizedFrame: rect,
            urlStrings: ["https://tv.youtube.com/live"]
        )
        let fallbackByIndex = WorkspaceWindowSnapshot(
            displayID: 888,
            displayName: "Disconnected TV",
            displayIndex: 1,
            normalizedFrame: rect,
            urlStrings: ["https://www.twitch.tv/esl"]
        )
        let fallbackToPrimary = WorkspaceWindowSnapshot(
            displayID: 777,
            displayName: "Missing Projector",
            displayIndex: 9,
            normalizedFrame: rect,
            urlStrings: ["https://www.espn.com/watch/"]
        )

        let workspace = WindowWorkspace(
            name: "Sunday Wall",
            windows: [exactByID, fallbackByName, fallbackByIndex, fallbackToPrimary]
        )
        let placements = WorkspaceDisplayMatcher.resolvePlacements(for: workspace, displays: displays)
        #expect(placements.count == 4)

        // 1. Exact displayID match
        #expect(placements[0].targetDisplay.id == 202)
        #expect(placements[0].usedFallbackDisplay == false)

        // 2. Case-insensitive displayName fallback (not marked fallback)
        #expect(placements[1].targetDisplay.id == 202)
        #expect(placements[1].usedFallbackDisplay == false)

        // 3. displayIndex fallback (marked fallback)
        #expect(placements[2].targetDisplay.id == 202)
        #expect(placements[2].usedFallbackDisplay == true)

        // 4. Primary fallback when index is out of range (marked fallback)
        #expect(placements[3].targetDisplay.id == 101)
        #expect(placements[3].usedFallbackDisplay == true)

        // Collision cascade (+28 X, -28 Y) when disconnected monitors fall back onto primary display
        let singleDisplay = [primary]
        let identicalWindowA = WorkspaceWindowSnapshot(
            displayID: 901,
            displayName: "External A",
            displayIndex: 4,
            normalizedFrame: rect,
            urlStrings: ["https://www.youtube.com/watch?v=111"]
        )
        let identicalWindowB = WorkspaceWindowSnapshot(
            displayID: 902,
            displayName: "External B",
            displayIndex: 5,
            normalizedFrame: rect,
            urlStrings: ["https://www.youtube.com/watch?v=222"]
        )
        let identicalWindowC = WorkspaceWindowSnapshot(
            displayID: 903,
            displayName: "External C",
            displayIndex: 6,
            normalizedFrame: rect,
            urlStrings: ["https://www.youtube.com/watch?v=333"]
        )
        let cascadeWorkspace = WindowWorkspace(
            name: "Single Screen Fallback",
            windows: [identicalWindowA, identicalWindowB, identicalWindowC]
        )
        let cascaded = WorkspaceDisplayMatcher.resolvePlacements(for: cascadeWorkspace, displays: singleDisplay)
        #expect(cascaded.count == 3)
        #expect(cascaded.allSatisfy { $0.usedFallbackDisplay && primary.visibleFrame.contains($0.targetFrame) })
        #expect(cascaded[1].targetFrame.minX == cascaded[0].targetFrame.minX + 28)
        #expect(cascaded[1].targetFrame.maxY == cascaded[0].targetFrame.maxY - 28)
        #expect(cascaded[2].targetFrame.minX == cascaded[0].targetFrame.minX + 56)
        #expect(cascaded[2].targetFrame.maxY == cascaded[0].targetFrame.maxY - 56)
    }

    @Test("WindowWorkspaceCodec enforces URL security, bounds (16/8/4/80), sanitization, and JSON round-trip")
    func windowWorkspaceCodecSecurityBoundsAndRoundTrip() throws {
        // SSRF / dangerous scheme URLs rejected, safe HTTPS URLs preserved up to 4 per window
        let dirtyURLs = [
            "file:///etc/passwd",
            "javascript:alert(1)",
            "http://www.youtube.com/watch?v=insecure",
            "https://127.0.0.1:41773/mcp",
            "https://169.254.169.254/latest/meta-data",
            "https://10.0.0.1/admin",
            "https://192.168.1.50/",
            "https://[::1]/",
            "https://user:pass@www.youtube.com/watch?v=auth",
            "https://accounts.google.com/ServiceLogin",
            "https://www.youtube.com/watch?v=valid1",
            "https://tv.youtube.com/live",
            "https://www.twitch.tv/esl",
            "https://www.espn.com/watch/",
            "https://www.youtube.com/watch?v=fifth_dropped"
        ]

        let validated = WindowWorkspaceCodec.validatedURLStrings(dirtyURLs)
        #expect(validated.count == 4)
        #expect(validated == [
            "https://www.youtube.com/watch?v=valid1",
            "https://tv.youtube.com/live",
            "https://www.twitch.tv/esl",
            "https://www.espn.com/watch/"
        ])

        // 80-char sanitized workspace name + control/bidi stripping
        let longDirtyName = "  NFL\u{202E}   RedZone \n\t " + String(repeating: "X", count: 120)
        let sanitized = WindowWorkspaceCodec.sanitizeName(longDirtyName)
        #expect(sanitized.count <= WindowWorkspaceCodec.maxNameLength)
        #expect(!sanitized.contains("\u{202E}"))
        #expect(!sanitized.contains("\n"))
        #expect(sanitized.hasPrefix("NFL RedZone"))

        // Encode 20 workspaces, each with 10 windows, and verify 16 workspaces / 8 windows / 4 URLs bounds on decode
        let fixedDate = Date(timeIntervalSince1970: 1_760_000_000)
        let safeWindow = WorkspaceWindowSnapshot(
            displayID: 101,
            displayName: "Main Display",
            displayIndex: 0,
            isPrimaryDisplay: true,
            normalizedFrame: WorkspaceNormalizedRect(x: 0.05, y: 0.05, width: 0.90, height: 0.90),
            maximizeOnDisplay: false,
            urlStrings: [
                "https://www.youtube.com/watch?v=a1",
                "https://tv.youtube.com/live",
                "https://www.twitch.tv/esl",
                "https://www.espn.com/watch/",
                "https://www.youtube.com/watch?v=extra"
            ],
            isMultiview: true,
            layoutMode: .spotlight,
            splitRatios: MultiviewSplitRatios(columnRatio: 0.62, rowRatio: 0.44, spotlightRatio: 0.70),
            activeAudioSlot: 2
        )
        let unsafeOnlyWindow = WorkspaceWindowSnapshot(
            displayID: 102,
            displayName: "Bad",
            urlStrings: ["javascript:alert(1)", "http://127.0.0.1/"]
        )

        var manyWorkspaces: [WindowWorkspace] = []
        for idx in 0..<20 {
            let windows = Array(repeating: safeWindow, count: 10)
            manyWorkspaces.append(
                WindowWorkspace(
                    name: "Workspace \(idx)",
                    createdAt: fixedDate,
                    updatedAt: fixedDate,
                    windows: windows
                )
            )
        }

        let encoded = try #require(WindowWorkspaceCodec.encodeWorkspaces(manyWorkspaces))
        let decoded = WindowWorkspaceCodec.decodeWorkspaces(from: encoded)
        #expect(decoded.count == WindowWorkspaceCodec.maxWorkspaces)
        #expect(decoded[0].name == "Workspace 0")
        #expect(decoded[0].windows.count == WindowWorkspaceCodec.maxWindowsPerWorkspace)
        #expect(decoded[0].windows[0].urlStrings.count == WindowWorkspaceCodec.maxURLsPerWindow)
        #expect(decoded[0].windows[0].isMultiview == true)
        #expect(decoded[0].windows[0].layoutMode == .spotlight)
        #expect(decoded[0].windows[0].splitRatios?.spotlightRatio == 0.70)
        #expect(decoded[0].windows[0].activeAudioSlot == 2)
        #expect(decoded[0].createdAt == fixedDate)

        // Mixed unsafe + valid windows: unsafe-only window is stripped while valid window survives
        let mixed = WindowWorkspace(name: "Mixed", windows: [unsafeOnlyWindow, safeWindow])
        let mixedData = try #require(WindowWorkspaceCodec.encodeWorkspaces([mixed]))
        let mixedDecoded = WindowWorkspaceCodec.decodeWorkspaces(from: mixedData)
        #expect(mixedDecoded.count == 1)
        #expect(mixedDecoded[0].windows.count == 1)

        // Malicious JSON with only SSRF URLs is dropped cleanly
        let maliciousJSON = Data(#"""
        [{"id":"00000000-0000-0000-0000-000000000001","name":"Evil","windows":[{"displayID":1,"urlStrings":["file:///etc/passwd","https://127.0.0.1/"]}]}]
        """#.utf8)
        #expect(WindowWorkspaceCodec.decodeWorkspaces(from: maliciousJSON).isEmpty)
    }

    @Test("CommandPaletteEngine.rank surfaces saved workspaces and v1.6.0 actions")
    func commandPaletteRanksWorkspacesAndV160Actions() {
        let wsID = UUID()
        let workspace = WindowWorkspace(
            id: wsID,
            name: "Sunday NFL Wall",
            windows: [
                WorkspaceWindowSnapshot(
                    displayID: 1,
                    displayName: "Primary",
                    urlStrings: ["https://tv.youtube.com/live", "https://www.youtube.com/watch?v=abc"]
                ),
                WorkspaceWindowSnapshot(
                    displayID: 2,
                    displayName: "Side",
                    urlStrings: ["https://www.espn.com/watch/"]
                )
            ]
        )

        let actions: [CommandPaletteActionDescriptor] = [
            CommandPaletteActionDescriptor(
                action: .saveCurrentWorkspace,
                title: "Save Current Sports Wall Workspace",
                keywords: "save workspace multi display wall layout",
                systemImage: "rectangle.3.group.badge.plus",
                shortcutHint: nil,
                isFeaturedWhenEmpty: true
            ),
            CommandPaletteActionDescriptor(
                action: .toggleSmartAudioFocus,
                title: "Toggle Smart Live-Sports Audio Auto-Focus",
                keywords: "smart audio focus crunch time live pulse multiview",
                systemImage: "waveform.badge.magnifyingglass",
                shortcutHint: nil,
                isFeaturedWhenEmpty: true
            ),
            CommandPaletteActionDescriptor(
                action: .copyWatchPartySyncLink,
                title: "Copy Watch-Party Sync Link",
                keywords: "watch party sync link share multiview timestamps",
                systemImage: "link.badge.plus",
                shortcutHint: nil,
                isFeaturedWhenEmpty: true
            )
        ]

        // Empty query shows saved workspaces in .workspaces section
        let emptyResults = CommandPaletteEngine.rank(
            query: "",
            openTabs: [],
            presets: [],
            workspaces: [workspace],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            actions: actions,
            suggestions: []
        )
        let emptyWorkspaceItem = emptyResults.first { $0.section == .workspaces }
        #expect(emptyWorkspaceItem?.title == "Sunday NFL Wall")
        #expect(emptyWorkspaceItem?.payload == .launchWorkspace(wsID))
        #expect(emptyWorkspaceItem?.badgeText == "2W")

        // Active query ranks saved workspace in .workspaces section
        let wsQueryResults = CommandPaletteEngine.rank(
            query: "Sunday NFL",
            openTabs: [],
            presets: [],
            workspaces: [workspace],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            actions: actions,
            suggestions: []
        )
        let matchedWorkspace = wsQueryResults.first { $0.section == .workspaces }
        #expect(matchedWorkspace?.payload == .launchWorkspace(wsID))

        // Active queries rank all 3 new v1.6.0 actions
        let watchPartyResults = CommandPaletteEngine.rank(
            query: "watch party",
            openTabs: [],
            presets: [],
            workspaces: [workspace],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            actions: actions,
            suggestions: []
        )
        #expect(watchPartyResults.first { $0.section == .actions }?.payload == .runAction(.copyWatchPartySyncLink))

        let saveWSResults = CommandPaletteEngine.rank(
            query: "save workspace",
            openTabs: [],
            presets: [],
            workspaces: [workspace],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            actions: actions,
            suggestions: []
        )
        #expect(saveWSResults.first { $0.section == .actions }?.payload == .runAction(.saveCurrentWorkspace))

        let smartAudioResults = CommandPaletteEngine.rank(
            query: "smart audio",
            openTabs: [],
            presets: [],
            workspaces: [workspace],
            continueWatching: [],
            pinnedItems: [],
            watchedChannels: [],
            actions: actions,
            suggestions: []
        )
        #expect(smartAudioResults.first { $0.section == .actions }?.payload == .runAction(.toggleSmartAudioFocus))
    }

    // MARK: - 2. Smart Live-Sports Audio Auto-Focus

    @Test("SmartAudioFocusEngine.score handles non-live states, all crunch-time sports, blowouts, and win-prob swing bonus")
    func smartAudioFocusScoringAcrossSports() {
        // Non-live statuses return 0
        for status in [GameStatus.pregame, .final, .postponed, .halftime] {
            let scored = SmartAudioFocusEngine.score(
                game: makeLiveGame(league: .nfl, status: status, clock: "0:45", period: 4, awayScore: 21, homeScore: 20, isRedZone: true)
            )
            #expect(scored.score == 0)
            #expect(scored.isCrunchTime == false)
        }

        // Crunch-time >= 75 across NFL, NBA, NHL, MLB, MLS/EPL, F1
        let nflRedZone = SmartAudioFocusEngine.score(
            game: makeLiveGame(league: .nfl, clock: "1:15", period: 4, awayScore: 24, homeScore: 21, isRedZone: true)
        )
        #expect(nflRedZone.score >= 75)
        #expect(nflRedZone.isCrunchTime == true)

        let nbaClose = SmartAudioFocusEngine.score(
            game: makeLiveGame(league: .nba, clock: "0:42", period: 4, awayScore: 108, homeScore: 106)
        )
        #expect(nbaClose.score >= 75)
        #expect(nbaClose.isCrunchTime == true)

        let nhlClose = SmartAudioFocusEngine.score(
            game: makeLiveGame(league: .nhl, clock: "3:20", period: 3, awayScore: 3, homeScore: 2)
        )
        #expect(nhlClose.score >= 75)
        #expect(nhlClose.isCrunchTime == true)

        let mlbNinthRunners = SmartAudioFocusEngine.score(
            game: makeLiveGame(league: .mlb, statusDetail: "Bot 9th", period: 9, awayScore: 4, homeScore: 3, runnersOnBaseText: "2nd & 3rd")
        )
        #expect(mlbNinthRunners.score >= 75)
        #expect(mlbNinthRunners.isCrunchTime == true)

        let eplLate = SmartAudioFocusEngine.score(
            game: makeLiveGame(league: .epl, statusDetail: "87'", clock: "87:10", period: 2, awayScore: 1, homeScore: 1)
        )
        #expect(eplLate.score >= 75)
        #expect(eplLate.isCrunchTime == true)

        let mlsLate = SmartAudioFocusEngine.score(
            game: makeLiveGame(league: .mls, statusDetail: "89'", clock: "89:05", period: 2, awayScore: 2, homeScore: 1)
        )
        #expect(mlsLate.score >= 75)
        #expect(mlsLate.isCrunchTime == true)

        let f1FinalLaps = SmartAudioFocusEngine.score(
            game: makeLiveGame(league: .f1, statusDetail: "Lap 56/58", clock: "56/58", period: 56)
        )
        #expect(f1FinalLaps.score >= 75)
        #expect(f1FinalLaps.isCrunchTime == true)

        // Blowout capped <= 25 even with win-prob swing history
        let swingPoints = [
            WinProbabilityPoint(sequence: 1, homeWinProb: 0.40, awayWinProb: 0.60),
            WinProbabilityPoint(sequence: 2, homeWinProb: 0.62, awayWinProb: 0.38)
        ]
        let nflBlowout = SmartAudioFocusEngine.score(
            game: makeLiveGame(league: .nfl, clock: "1:00", period: 4, awayScore: 42, homeScore: 10, isRedZone: true, winProbHistory: swingPoints)
        )
        #expect(nflBlowout.score <= 25)
        #expect(nflBlowout.isCrunchTime == false)

        // +8 win-prob swing bonus on non-blowout game
        let baseNBA = makeLiveGame(league: .nba, clock: "4:00", period: 4, awayScore: 95, homeScore: 90)
        let swingNBA = makeLiveGame(league: .nba, clock: "4:00", period: 4, awayScore: 95, homeScore: 90, winProbHistory: swingPoints)
        let baseScore = SmartAudioFocusEngine.score(game: baseNBA)
        let swingScore = SmartAudioFocusEngine.score(game: swingNBA)
        #expect(swingScore.score == baseScore.score + 8)
        #expect(swingScore.reason.contains("Win Prob Swing"))
    }

    @Test("SmartAudioFocusEngine.evaluate enforces opt-in, grace, dwell lock, threshold, margin, and tie-break")
    func smartAudioFocusHysteresisEvaluation() {
        let tabA = UUID()
        let tabB = UUID()
        let now = Date(timeIntervalSince1970: 1_760_000_000)

        let quietGame = makeLiveGame(id: "quiet", league: .nfl, clock: "10:00", period: 1, awayScore: 0, homeScore: 0) // 52
        let hotGame = makeLiveGame(id: "hot", league: .nfl, clock: "1:10", period: 4, awayScore: 24, homeScore: 21, isRedZone: true) // 95
        let warmGame = makeLiveGame(id: "warm", league: .nba, clock: "4:00", period: 4, awayScore: 98, homeScore: 91) // 86
        let lukewarmGame = makeLiveGame(id: "luke", league: .nfl, clock: "8:00", period: 2, awayScore: 10, homeScore: 7) // 52

        let hotCandidates = [
            SmartAudioFocusCandidate(tabID: tabA, slotIndex: 0, game: quietGame),
            SmartAudioFocusCandidate(tabID: tabB, slotIndex: 1, game: hotGame)
        ]

        // 1. Disabled
        #expect(
            SmartAudioFocusEngine.evaluate(
                isEnabled: false,
                candidates: hotCandidates,
                currentAudioTabID: tabA,
                lastAutoSwitchAt: nil,
                lastManualOverrideAt: nil,
                now: now
            ) == .hold(.disabled)
        )

        // 2. < 2 candidates (or < 2 unique tabIDs)
        #expect(
            SmartAudioFocusEngine.evaluate(
                isEnabled: true,
                candidates: [SmartAudioFocusCandidate(tabID: tabA, slotIndex: 0, game: hotGame)],
                currentAudioTabID: tabA,
                lastAutoSwitchAt: nil,
                lastManualOverrideAt: nil,
                now: now
            ) == .hold(.insufficientMatchedSlots)
        )
        #expect(
            SmartAudioFocusEngine.evaluate(
                isEnabled: true,
                candidates: [
                    SmartAudioFocusCandidate(tabID: tabA, slotIndex: 0, game: hotGame),
                    SmartAudioFocusCandidate(tabID: tabA, slotIndex: 1, game: quietGame)
                ],
                currentAudioTabID: tabA,
                lastAutoSwitchAt: nil,
                lastManualOverrideAt: nil,
                now: now
            ) == .hold(.insufficientMatchedSlots)
        )

        // 3. 90s manual override grace
        let manualHold = SmartAudioFocusEngine.evaluate(
            isEnabled: true,
            candidates: hotCandidates,
            currentAudioTabID: tabA,
            lastAutoSwitchAt: nil,
            lastManualOverrideAt: now.addingTimeInterval(-89),
            now: now
        )
        if case .hold(.manualOverrideGrace(let rem)) = manualHold {
            #expect(abs(rem - 1.0) < 0.001)
        } else {
            Issue.record("Expected manualOverrideGrace hold, got \(manualHold)")
        }

        // 4. 45s dwell lock (after manual grace expired)
        let dwellHold = SmartAudioFocusEngine.evaluate(
            isEnabled: true,
            candidates: hotCandidates,
            currentAudioTabID: tabA,
            lastAutoSwitchAt: now.addingTimeInterval(-44),
            lastManualOverrideAt: now.addingTimeInterval(-95),
            now: now
        )
        if case .hold(.dwellLock(let rem)) = dwellHold {
            #expect(abs(rem - 1.0) < 0.001)
        } else {
            Issue.record("Expected dwellLock hold, got \(dwellHold)")
        }

        // 5. Threshold >= 75
        let belowThreshold = SmartAudioFocusEngine.evaluate(
            isEnabled: true,
            candidates: [
                SmartAudioFocusCandidate(tabID: tabA, slotIndex: 0, game: quietGame),
                SmartAudioFocusCandidate(tabID: tabB, slotIndex: 1, game: lukewarmGame)
            ],
            currentAudioTabID: tabA,
            lastAutoSwitchAt: nil,
            lastManualOverrideAt: nil,
            now: now
        )
        #expect(belowThreshold == .hold(.belowThreshold(bestScore: 52)))

        // 6. Switch margin +15 (warm=86 vs hot=95 => diff 9 < 15 -> insufficientMargin)
        let marginHold = SmartAudioFocusEngine.evaluate(
            isEnabled: true,
            candidates: [
                SmartAudioFocusCandidate(tabID: tabA, slotIndex: 0, game: warmGame),
                SmartAudioFocusCandidate(tabID: tabB, slotIndex: 1, game: hotGame)
            ],
            currentAudioTabID: tabA,
            lastAutoSwitchAt: nil,
            lastManualOverrideAt: nil,
            now: now
        )
        #expect(marginHold == .hold(.insufficientMargin(bestScore: 95, currentScore: 86)))

        // 7. Already focused
        let already = SmartAudioFocusEngine.evaluate(
            isEnabled: true,
            candidates: hotCandidates,
            currentAudioTabID: tabB,
            lastAutoSwitchAt: nil,
            lastManualOverrideAt: nil,
            now: now
        )
        #expect(already == .hold(.alreadyFocused))

        // 8. Switches cleanly once grace & dwell expire and margin >= 15
        let switched = SmartAudioFocusEngine.evaluate(
            isEnabled: true,
            candidates: hotCandidates,
            currentAudioTabID: tabA,
            lastAutoSwitchAt: now.addingTimeInterval(-46),
            lastManualOverrideAt: now.addingTimeInterval(-91),
            now: now
        )
        if case .switchTo(let targetID, let slotIdx, let score, let prevScore) = switched {
            #expect(targetID == tabB)
            #expect(slotIdx == 1)
            #expect(score.score == 95)
            #expect(prevScore == 52)
        } else {
            Issue.record("Expected switchTo tabB, got \(switched)")
        }

        // 9. Deterministic tie-break: focused tab keeps audio on tie; otherwise lowest slotIndex wins
        let tieFocused = SmartAudioFocusEngine.evaluate(
            isEnabled: true,
            candidates: [
                SmartAudioFocusCandidate(tabID: tabA, slotIndex: 0, game: hotGame),
                SmartAudioFocusCandidate(tabID: tabB, slotIndex: 1, game: hotGame)
            ],
            currentAudioTabID: tabB,
            lastAutoSwitchAt: nil,
            lastManualOverrideAt: nil,
            now: now
        )
        #expect(tieFocused == .hold(.alreadyFocused))

        let tieUnfocused = SmartAudioFocusEngine.evaluate(
            isEnabled: true,
            candidates: [
                SmartAudioFocusCandidate(tabID: tabB, slotIndex: 2, game: hotGame),
                SmartAudioFocusCandidate(tabID: tabA, slotIndex: 0, game: hotGame)
            ],
            currentAudioTabID: nil,
            lastAutoSwitchAt: nil,
            lastManualOverrideAt: nil,
            now: now
        )
        if case .switchTo(let targetID, let slotIdx, _, _) = tieUnfocused {
            #expect(targetID == tabA)
            #expect(slotIdx == 0)
        } else {
            Issue.record("Expected deterministic tie-break to pick lowest slotIndex 0, got \(tieUnfocused)")
        }
    }

    // MARK: - 3. Watch-Party Sync Links (v1 & v2)

    @Test("MultiviewShareLinkCodec preserves v1 links and round-trips v2 Watch-Party Sync links")
    func multiviewShareLinkV1AndV2RoundTrip() throws {
        let urls = [
            "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
            "https://tv.youtube.com/live",
            "https://www.twitch.tv/esl"
        ]

        // Backward-compatible v1
        let v1URL = try #require(MultiviewShareLinkCodec.encode(urlStrings: urls, layoutMode: .spotlight))
        let v1Decoded = try #require(MultiviewShareLinkCodec.decode(v1URL))
        #expect(v1Decoded.layoutMode == .spotlight)
        #expect(v1Decoded.urls.map(\.absoluteString) == urls)
        #expect(v1Decoded.isWatchParty == false)
        #expect(v1Decoded.anchorEpochSeconds == nil)
        #expect(v1Decoded.slotTimestamps.isEmpty)
        #expect(v1Decoded.offsetLockEnabled == false)
        #expect(v1Decoded.splitRatios == nil)

        // v2 Watch-Party Sync
        let anchor: Double = 1_760_000_000
        let ratios = MultiviewSplitRatios(columnRatio: 0.63, rowRatio: 0.37)
        let v2URL = try #require(
            MultiviewShareLinkCodec.encodeWatchParty(
                urlStrings: urls,
                layoutMode: .auto,
                anchorEpochSeconds: anchor,
                slotTimestamps: [120, 450, 900],
                offsetLockEnabled: true,
                splitRatios: ratios
            )
        )
        let queryString = v2URL.query ?? ""
        #expect(queryString.contains("wp=1"))
        #expect(queryString.contains("anchor=1760000000"))
        #expect(queryString.contains("t1=120"))
        #expect(queryString.contains("t2=450"))
        #expect(queryString.contains("t3=900"))
        #expect(queryString.contains("lock=1"))
        #expect(queryString.contains("col=0.63"))
        #expect(queryString.contains("row=0.37"))

        let v2Decoded = try #require(MultiviewShareLinkCodec.decode(v2URL))
        #expect(v2Decoded.isWatchParty == true)
        #expect(v2Decoded.layoutMode == .auto)
        #expect(v2Decoded.urls.map(\.absoluteString) == urls)
        #expect(v2Decoded.anchorEpochSeconds == anchor)
        #expect(v2Decoded.slotTimestamps == [120, 450, 900])
        #expect(v2Decoded.offsetLockEnabled == true)
        #expect(abs((v2Decoded.splitRatios?.columnRatio ?? 0) - 0.63) < 0.001)
        #expect(abs((v2Decoded.splitRatios?.rowRatio ?? 0) - 0.37) < 0.001)
    }

    @Test("MultiviewSharePayload.targetMediaTime advances, clamps [0...43200] & [0...7200], and resists NaN/Inf/missing inputs")
    func watchPartyTargetMediaTimeSafetyAndClamping() throws {
        let baseURLs = [
            try #require(URL(string: "https://www.youtube.com/watch?v=111")),
            try #require(URL(string: "https://www.youtube.com/watch?v=222"))
        ]
        let anchor: Double = 1_760_000_000
        let payload = MultiviewSharePayload(
            layoutMode: .auto,
            urls: baseURLs,
            isWatchParty: true,
            anchorEpochSeconds: anchor,
            slotTimestamps: [100, 43_000, nil, -10], // negative dropped to nil, slot 1 near cap
            offsetLockEnabled: true
        )

        // Normal elapsed advancement (+45s)
        #expect(payload.targetMediaTime(slotIndex: 0, nowEpoch: anchor + 45) == 145)

        // Negative elapsed clamped to 0 (clock skew backwards)
        #expect(payload.targetMediaTime(slotIndex: 0, nowEpoch: anchor - 500) == 100)

        // Elapsed clamped at 7,200s max
        #expect(payload.targetMediaTime(slotIndex: 0, nowEpoch: anchor + 20_000) == 7_300.0)

        // Total timestamp clamped at 43,200s max (43_000 + 500 = 43_500 -> 43_200)
        #expect(payload.targetMediaTime(slotIndex: 1, nowEpoch: anchor + 500) == 43_200)

        // Missing slot, negative slot, out-of-bounds, NaN, Inf inputs return nil cleanly without trapping
        #expect(payload.targetMediaTime(slotIndex: -1, nowEpoch: anchor) == nil)
        #expect(payload.targetMediaTime(slotIndex: 2, nowEpoch: anchor) == nil)
        #expect(payload.targetMediaTime(slotIndex: 99, nowEpoch: anchor) == nil)
        #expect(payload.targetMediaTime(slotIndex: 0, nowEpoch: .nan) == nil)
        #expect(payload.targetMediaTime(slotIndex: 0, nowEpoch: .infinity) == nil)
        #expect(payload.targetMediaTime(slotIndex: 0, nowEpoch: -.infinity) == nil)

        // Adversarial payload init clamps >43,200 and drops NaN/Inf/negative slot times & anchors
        let adversarial = MultiviewSharePayload(
            layoutMode: .auto,
            urls: baseURLs,
            isWatchParty: true,
            anchorEpochSeconds: .nan,
            slotTimestamps: [90_000, .infinity, -5]
        )
        #expect(adversarial.anchorEpochSeconds == nil)
        #expect(adversarial.targetMediaTime(slotIndex: 0, nowEpoch: 1_760_000_000) == 43_200)
        #expect(adversarial.targetMediaTime(slotIndex: 1, nowEpoch: 1_760_000_000) == nil)
    }

    @Test("MultiviewShareLinkCodec blocks unsafe URLs and MultiviewGridLayout skips layer mask on strict DRM hosts")
    func watchPartyURLValidationAndStrictDRMGuard() throws {
        // Strict URL validation rejects javascript:, http://, and loopback URLs
        #expect(
            MultiviewShareLinkCodec.encodeWatchParty(
                urlStrings: ["javascript:alert(1)", "https://www.youtube.com/watch?v=abc"]
            ) == nil
        )
        #expect(
            MultiviewShareLinkCodec.encodeWatchParty(
                urlStrings: ["http://www.youtube.com/watch?v=abc", "https://127.0.0.1/live"]
            ) == nil
        )

        let unsafeLinks = [
            "glassgridyou://multiview?layout=auto&url=javascript:alert(1)&url=https://www.youtube.com/watch?v=abc&wp=1",
            "glassgridyou://multiview?layout=auto&url=http://www.youtube.com/watch?v=abc&url=https://www.twitch.tv/esl&wp=1",
            "glassgridyou://multiview?layout=auto&url=https://127.0.0.1:41773/mcp&url=https://www.youtube.com/watch?v=abc&wp=1",
            "glassgridyou://multiview?layout=auto&url=https://localhost/watch&url=https://www.youtube.com/watch?v=abc&wp=1"
        ]
        for raw in unsafeLinks {
            let url = try #require(URL(string: raw))
            #expect(MultiviewShareLinkCodec.decode(url) == nil)
        }

        // Strict-DRM skip guard for WKWebView layer masking
        for drmURLString in [
            "https://tv.youtube.com/watch/abc123",
            "https://www.disneyplus.com/video/12345",
            "https://www.netflix.com/watch/80123456"
        ] {
            let url = try #require(URL(string: drmURLString))
            #expect(MultiviewGridLayout.shouldMaskWebViewLayer(for: url) == false)
        }

        let youtubeURL = try #require(URL(string: "https://www.youtube.com/watch?v=dQw4w9WgXcQ"))
        #expect(MultiviewGridLayout.shouldMaskWebViewLayer(for: youtubeURL) == true)
    }
}
