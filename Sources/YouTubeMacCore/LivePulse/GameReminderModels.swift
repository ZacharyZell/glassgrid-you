import Foundation

/// Action taken when a scheduled Live Pulse game reminder fires.
public enum GameReminderAction: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case notifyOnly = "notify_only"
    case autoTune = "auto_tune"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .notifyOnly: return "Notify at Start"
        case .autoTune: return "Auto-Tune at Start"
        }
    }

    public var symbolName: String {
        switch self {
        case .notifyOnly: return "bell.fill"
        case .autoTune: return "play.tv.fill"
        }
    }

    public init?(rawMode: String) {
        switch rawMode.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "notify_only", "notifyonly", "notify-only", "notify":
            self = .notifyOnly
        case "auto_tune", "autotune", "auto-tune", "tune":
            self = .autoTune
        default:
            return nil
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if let parsed = GameReminderAction(rawMode: raw) {
            self = parsed
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported GameReminderAction value: \(raw)"
            )
        }
    }
}

/// Scheduled pregame reminder or Auto-Tune rule for an upcoming sporting event.
public struct GameReminder: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: UUID
    public let gameID: String
    public let league: SportsLeague
    public let matchup: String
    public let startTime: Date
    public let action: GameReminderAction
    public let streamURLString: String?
    public let serviceID: String?
    public let leadTimeSeconds: TimeInterval
    public let createdAt: Date
    public var firedAt: Date?

    public var triggerDate: Date {
        startTime.addingTimeInterval(-leadTimeSeconds)
    }

    public var isPending: Bool {
        firedAt == nil
    }

    public var streamURL: URL? {
        streamURLString.flatMap(URL.init(string:))
    }

    enum CodingKeys: String, CodingKey {
        case id
        case gameID
        case league
        case matchup
        case startTime
        case action
        case streamURLString
        case serviceID
        case leadTimeSeconds
        case createdAt
        case firedAt
    }

    public init(
        id: UUID = UUID(),
        gameID: String,
        league: SportsLeague,
        matchup: String,
        startTime: Date,
        action: GameReminderAction = .notifyOnly,
        streamURLString: String? = nil,
        serviceID: String? = nil,
        leadTimeSeconds: TimeInterval = 0,
        createdAt: Date = Date(),
        firedAt: Date? = nil
    ) {
        self.id = id
        self.gameID = AgentSecurity.sanitizeWebText(gameID, maxLength: 80).text
        self.league = league
        let cleanMatchup = AgentSecurity.sanitizeWebText(matchup, maxLength: 140).text
        self.matchup = cleanMatchup.isEmpty ? league.displayName : cleanMatchup
        self.startTime = startTime
        self.action = action
        self.streamURLString = GameReminderStoreCodec.sanitizeStreamURLString(streamURLString, tier: .fullControl)
        if let rawService = serviceID?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawService.isEmpty,
           let resolved = StreamingServiceCatalog.resolveService(identifierOrAlias: rawService) {
            self.serviceID = resolved.id
        } else {
            self.serviceID = nil
        }
        self.leadTimeSeconds = GameReminderStoreCodec.clampLeadTime(leadTimeSeconds)
        self.createdAt = createdAt
        self.firedAt = firedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        let gameID = try container.decode(String.self, forKey: .gameID)
        let league = try container.decode(SportsLeague.self, forKey: .league)
        let matchup = try container.decode(String.self, forKey: .matchup)
        let startTime = try container.decode(Date.self, forKey: .startTime)
        let action = try container.decodeIfPresent(GameReminderAction.self, forKey: .action) ?? .notifyOnly
        let streamURLString = try container.decodeIfPresent(String.self, forKey: .streamURLString)
        let serviceID = try container.decodeIfPresent(String.self, forKey: .serviceID)
        let leadTimeSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .leadTimeSeconds) ?? 0
        let createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        let firedAt = try container.decodeIfPresent(Date.self, forKey: .firedAt)

        self.init(
            id: id,
            gameID: gameID,
            league: league,
            matchup: matchup,
            startTime: startTime,
            action: action,
            streamURLString: streamURLString,
            serviceID: serviceID,
            leadTimeSeconds: leadTimeSeconds,
            createdAt: createdAt,
            firedAt: firedAt
        )
    }
}

/// Output of evaluating pending game reminders against the current clock and live scoreboard snapshot.
public struct GameReminderEvaluationResult: Equatable, Sendable {
    public let dueReminders: [GameReminder]
    public let updatedReminders: [GameReminder]
    public let prunedCount: Int
    public let didChange: Bool

    public init(
        dueReminders: [GameReminder],
        updatedReminders: [GameReminder],
        prunedCount: Int,
        didChange: Bool
    ) {
        self.dueReminders = dueReminders
        self.updatedReminders = updatedReminders
        self.prunedCount = prunedCount
        self.didChange = didChange
    }
}

/// Bounded persistence codec, URL validator, and deduplication store for `GameReminder`.
public enum GameReminderStoreCodec {
    public static let maxReminders = 24
    public static let minLeadTimeSeconds: TimeInterval = 0
    public static let maxLeadTimeSeconds: TimeInterval = 1800
    public static let staleWindowSeconds: TimeInterval = 6 * 3600

    public static func clampLeadTime(_ raw: TimeInterval) -> TimeInterval {
        guard raw.isFinite else { return 0 }
        return min(maxLeadTimeSeconds, max(minLeadTimeSeconds, raw))
    }

    public static func sanitizeStreamURLString(
        _ raw: String?,
        tier: AgentPermissionLevel = .fullControl
    ) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              case .success(let validated) = AgentSecurity.validateURL(trimmed, tier: tier) else {
            return nil
        }
        return validated.absoluteString
    }

    public static func upsert(
        _ reminder: GameReminder,
        into existing: [GameReminder],
        tier: AgentPermissionLevel = .fullControl
    ) -> [GameReminder] {
        let cleanGameID = AgentSecurity.sanitizeWebText(reminder.gameID, maxLength: 80).text
        guard !cleanGameID.isEmpty else { return Array(existing.prefix(maxReminders)) }

        let sanitizedReminder = GameReminder(
            id: reminder.id,
            gameID: cleanGameID,
            league: reminder.league,
            matchup: reminder.matchup,
            startTime: reminder.startTime,
            action: reminder.action,
            streamURLString: sanitizeStreamURLString(reminder.streamURLString, tier: tier),
            serviceID: reminder.serviceID,
            leadTimeSeconds: reminder.leadTimeSeconds,
            createdAt: reminder.createdAt,
            firedAt: reminder.firedAt
        )

        var updated = existing.filter { $0.gameID != cleanGameID && !$0.gameID.isEmpty }
        updated.append(sanitizedReminder)
        updated.sort { lhs, rhs in
            if lhs.isPending != rhs.isPending {
                return lhs.isPending && !rhs.isPending
            }
            if lhs.triggerDate != rhs.triggerDate {
                return lhs.triggerDate < rhs.triggerDate
            }
            return lhs.createdAt < rhs.createdAt
        }
        return Array(updated.prefix(maxReminders))
    }

    public static func remove(gameID: String, from existing: [GameReminder]) -> [GameReminder] {
        let target = AgentSecurity.sanitizeWebText(gameID, maxLength: 80).text
        return existing.filter { $0.gameID != target }
    }

    public static func remove(id: UUID, from existing: [GameReminder]) -> [GameReminder] {
        existing.filter { $0.id != id }
    }

    public static func pruneStale(_ reminders: [GameReminder], now: Date = Date()) -> [GameReminder] {
        reminders.filter { reminder in
            now.timeIntervalSince(reminder.startTime) <= staleWindowSeconds
        }
    }

    public static func encode(_ reminders: [GameReminder]) -> Data? {
        let bounded = Array(reminders.prefix(maxReminders))
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try? encoder.encode(bounded)
    }

    public static func decode(from data: Data, now: Date = Date()) -> [GameReminder] {
        guard !data.isEmpty else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let decoded = try? decoder.decode([GameReminder].self, from: data) else {
            return []
        }

        var sanitized: [GameReminder] = []
        for item in pruneStale(decoded, now: now) {
            sanitized = upsert(item, into: sanitized, tier: .fullControl)
        }
        return sanitized
    }
}

/// Pure evaluator determining which scheduled reminders are due and resolving Auto-Tune playback targets.
public enum GameReminderEvaluator {
    /// Evaluates pending reminders against `now` and the current `liveGames` scoreboard.
    /// Guarantees idempotent firing (marks `firedAt = now` once) and prunes stale entries (> 6h past `startTime`).
    public static func evaluateDue(
        reminders: [GameReminder],
        now: Date = Date(),
        liveGames: [LiveGame] = []
    ) -> GameReminderEvaluationResult {
        let gamesByID = Dictionary(uniqueKeysWithValues: liveGames.map { ($0.id, $0) })
        var dueReminders: [GameReminder] = []
        var updatedReminders: [GameReminder] = []
        updatedReminders.reserveCapacity(reminders.count)

        var prunedCount = 0
        var didChange = false

        for var reminder in reminders {
            if now.timeIntervalSince(reminder.startTime) > GameReminderStoreCodec.staleWindowSeconds {
                prunedCount += 1
                didChange = true
                continue
            }

            if reminder.isPending {
                let liveGame = gamesByID[reminder.gameID]
                if liveGame?.status == .final {
                    reminder.firedAt = now
                    didChange = true
                } else if liveGame?.status != .postponed {
                    let triggeredByClock = now >= reminder.triggerDate
                    let triggeredByLiveFeed = (liveGame?.status == .live)
                    if triggeredByClock || triggeredByLiveFeed {
                        reminder.firedAt = now
                        dueReminders.append(reminder)
                        didChange = true
                    }
                }
            }

            updatedReminders.append(reminder)
        }

        return GameReminderEvaluationResult(
            dueReminders: dueReminders,
            updatedReminders: updatedReminders,
            prunedCount: prunedCount,
            didChange: didChange
        )
    }

    /// Resolves the Auto-Tune playback destination for a reminder in priority order:
    /// 1) validated `streamURLString`, 2) configured `serviceID` home URL, 3) YouTube TV (if enabled), 4) YouTube search fallback.
    public static func resolveAutoTuneTarget(
        for reminder: GameReminder,
        enabledServiceIDs: [String] = StreamingServiceCatalog.defaultEnabledServiceIDs,
        tier: AgentPermissionLevel = .fullControl
    ) -> (url: URL, routingMode: TabRoutingMode)? {
        if let rawStreamURL = reminder.streamURLString,
           case .success(let validatedURL) = AgentSecurity.validateURL(rawStreamURL, tier: tier) {
            return (validatedURL, YouTubeURLRouter.preferredRoutingMode(for: validatedURL))
        }

        if let serviceID = reminder.serviceID,
           let service = StreamingServiceCatalog.resolveService(identifierOrAlias: serviceID) {
            return (service.homeURL, service.routingMode)
        }

        let normalizedEnabled = Set(enabledServiceIDs.map { $0.lowercased() })
        if normalizedEnabled.contains("yttv"),
           let yttv = StreamingServiceCatalog.service(id: "yttv") {
            return (yttv.homeURL, yttv.routingMode)
        }

        let query = "\(reminder.league.displayName) \(reminder.matchup) live"
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let searchURL = YouTubeURLRouter.youtubeSearchURL(for: query) {
            return (searchURL, .youtube)
        }
        return (SidebarDestination.home.url, .youtube)
    }
}
