import Foundation

/// Provenance of a subscription feed item displayed on the Native Liquid Glass Home Screen.
public enum SubscriptionFeedSource: String, Codable, Hashable, Sendable {
    case youtubeSubscriptionsCapture
    case channelAtomRSS
}

/// Normalized subscription video candidate used for trending ranking and display on the Home Screen.
public struct SubscriptionFeedItem: Identifiable, Codable, Hashable, Sendable {
    public var id: String { videoID }
    public let videoID: String
    public let title: String
    public let channelName: String
    public let channelID: String
    public let channelURLString: String
    public let publishedAt: Date?
    public let viewCount: Int?
    public let viewsText: String
    public let publishedText: String
    public let isShort: Bool
    public let source: SubscriptionFeedSource

    private enum CodingKeys: String, CodingKey {
        case videoID
        case title
        case channelName
        case channelID
        case channelURLString
        case publishedAt
        case viewCount
        case viewsText
        case publishedText
        case isShort
        case source
    }

    public init(
        videoID: String,
        title: String,
        channelName: String,
        channelID: String = "",
        channelURLString: String = "",
        publishedAt: Date? = nil,
        viewCount: Int? = nil,
        viewsText: String = "",
        publishedText: String = "",
        isShort: Bool = false,
        source: SubscriptionFeedSource = .youtubeSubscriptionsCapture
    ) {
        let cleanVideoID = AgentSecurity.sanitizeWebText(videoID, maxLength: 32).text
        let cleanTitle = AgentSecurity.sanitizeWebText(title, maxLength: AgentSecurity.maxWebTitleLength).text
        let cleanChannelName = AgentSecurity.sanitizeWebText(channelName, maxLength: AgentSecurity.maxChannelNameLength).text
        let cleanChannelID = AgentSecurity.sanitizeWebText(channelID, maxLength: 64).text
        let cleanChannelURL = AgentSecurity.sanitizeWebText(channelURLString, maxLength: 300).text
        let cleanViewsText = AgentSecurity.sanitizeWebText(viewsText, maxLength: 64).text
        let cleanPublishedText = AgentSecurity.sanitizeWebText(publishedText, maxLength: 64).text

        self.videoID = cleanVideoID
        self.title = cleanTitle
        self.channelName = cleanChannelName
        self.channelID = cleanChannelID
        self.channelURLString = cleanChannelURL
        self.publishedAt = publishedAt
        self.viewCount = viewCount.flatMap { $0 >= 0 ? $0 : nil }
        self.viewsText = cleanViewsText
        self.publishedText = cleanPublishedText
        self.isShort = isShort
        self.source = source
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let videoID = try c.decode(String.self, forKey: .videoID)
        let title = try c.decode(String.self, forKey: .title)
        let channelName = try c.decodeIfPresent(String.self, forKey: .channelName) ?? ""
        let channelID = try c.decodeIfPresent(String.self, forKey: .channelID) ?? ""
        let channelURLString = try c.decodeIfPresent(String.self, forKey: .channelURLString) ?? ""
        let publishedAt = try c.decodeIfPresent(Date.self, forKey: .publishedAt)
        let viewCount = try c.decodeIfPresent(Int.self, forKey: .viewCount)
        let viewsText = try c.decodeIfPresent(String.self, forKey: .viewsText) ?? ""
        let publishedText = try c.decodeIfPresent(String.self, forKey: .publishedText) ?? ""
        let isShort = try c.decodeIfPresent(Bool.self, forKey: .isShort) ?? false
        let source = try c.decodeIfPresent(SubscriptionFeedSource.self, forKey: .source) ?? .youtubeSubscriptionsCapture

        self.init(
            videoID: videoID,
            title: title,
            channelName: channelName,
            channelID: channelID,
            channelURLString: channelURLString,
            publishedAt: publishedAt,
            viewCount: viewCount,
            viewsText: viewsText,
            publishedText: publishedText,
            isShort: isShort,
            source: source
        )
    }

    public var watchURL: URL? {
        guard !videoID.isEmpty else { return nil }
        return URL(string: "https://www.youtube.com/watch?v=\(videoID)")
    }

    public var thumbnailURL: URL? {
        guard !videoID.isEmpty else { return nil }
        return URL(string: "https://i.ytimg.com/vi/\(videoID)/mqdefault.jpg")
    }

    /// Concise formatted view-count badge (e.g. `"1.2M views"` or `"42.1K watching"`), or `""` when unavailable.
    public var formattedViewsBadge: String {
        let isWatching = viewsText.lowercased().contains("watching")
        if let count = viewCount ?? SubscriptionTrendingRanker.parseApproximateViewCount(viewsText) {
            let compact = Self.formatCompactCount(count)
            if isWatching {
                return "\(compact) watching"
            }
            return count == 1 ? "1 view" : "\(compact) views"
        }
        return viewsText
    }

    /// Concise relative age badge (e.g. `"3h ago"`, `"LIVE"`), or `""` when unavailable.
    public var formattedAgeBadge: String {
        formattedAgeBadge(relativeTo: Date())
    }

    /// Deterministic relative age badge helper for unit tests.
    public func formattedAgeBadge(relativeTo now: Date) -> String {
        if SubscriptionTrendingRanker.isLiveIndicator(publishedText: publishedText, viewsText: viewsText) {
            return "LIVE"
        }
        if let publishedAt {
            return Self.formatAgeHours(max(0.0, now.timeIntervalSince(publishedAt) / 3600.0))
        }
        if let hours = SubscriptionTrendingRanker.parseApproximateAgeHours(publishedText) {
            return Self.formatAgeHours(max(0.0, hours))
        }
        return publishedText
    }

    private static func formatAgeHours(_ hours: Double) -> String {
        if hours < 1.0 {
            let minutes = max(1, Int((hours * 60.0).rounded()))
            return "\(minutes)m ago"
        }
        if hours < 24.0 {
            let wholeHours = max(1, Int(hours.rounded(.down)))
            return "\(wholeHours)h ago"
        }
        let days = hours / 24.0
        if days < 7.0 {
            let wholeDays = max(1, Int(days.rounded(.down)))
            return "\(wholeDays)d ago"
        }
        if days < 30.0 {
            let wholeWeeks = max(1, Int((days / 7.0).rounded(.down)))
            return "\(wholeWeeks)w ago"
        }
        if days < 365.0 {
            let wholeMonths = max(1, Int((days / 30.0).rounded(.down)))
            return "\(wholeMonths)mo ago"
        }
        let wholeYears = max(1, Int((days / 365.0).rounded(.down)))
        return "\(wholeYears)y ago"
    }

    private static func formatCompactCount(_ count: Int) -> String {
        let safe = max(0, count)
        let locale = Locale(identifier: "en_US_POSIX")
        if safe < 1_000 {
            return "\(safe)"
        }
        if safe < 1_000_000 {
            return formatScaled(Double(safe) / 1_000.0, suffix: "K", locale: locale)
        }
        if safe < 1_000_000_000 {
            return formatScaled(Double(safe) / 1_000_000.0, suffix: "M", locale: locale)
        }
        return formatScaled(Double(safe) / 1_000_000_000.0, suffix: "B", locale: locale)
    }

    private static func formatScaled(_ value: Double, suffix: String, locale: Locale) -> String {
        if value >= 100.0 {
            return "\(Int(value.rounded()))\(suffix)"
        }
        let roundedTenth = (value * 10.0).rounded() / 10.0
        if abs(roundedTenth.rounded() - roundedTenth) < 0.05 {
            return "\(Int(roundedTenth.rounded()))\(suffix)"
        }
        return String(format: "%.1f%@", locale: locale, roundedTenth, suffix)
    }
}

/// Pure, deterministic velocity ranker combining passive YouTube Subscriptions captures and Atom RSS entries.
public enum SubscriptionTrendingRanker {
    /// Parses compact or comma-formatted YouTube view counts (e.g. `"1.2M views"`, `"845K watching"`, `"42,100 views"`).
    public static func parseApproximateViewCount(_ raw: String) -> Int? {
        let normalized = raw
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard !normalized.isEmpty else { return nil }
        if normalized == "no views" || normalized.hasPrefix("no views ") {
            return 0
        }

        let pattern = #"([0-9][0-9.,\s]*)\s*(k|m|b|t|mio\.?|mrd\.?|tsd\.?)?\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let nsRange = NSRange(normalized.startIndex..<normalized.endIndex, in: normalized)
        guard let match = regex.firstMatch(in: normalized, options: [], range: nsRange),
              let numberRange = Range(match.range(at: 1), in: normalized) else {
            return nil
        }

        let rawNumber = String(normalized[numberRange])
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: ".,"))
        guard !rawNumber.isEmpty else { return nil }

        let unitRaw: String
        if match.range(at: 2).location != NSNotFound,
           let unitRange = Range(match.range(at: 2), in: normalized) {
            unitRaw = String(normalized[unitRange]).trimmingCharacters(in: CharacterSet(charactersIn: "."))
        } else {
            unitRaw = ""
        }

        let multiplier: Double?
        switch unitRaw {
        case "k", "tsd":
            multiplier = 1_000.0
        case "m", "mio":
            multiplier = 1_000_000.0
        case "b", "mrd":
            multiplier = 1_000_000_000.0
        case "t":
            multiplier = 1_000_000_000_000.0
        default:
            multiplier = nil
        }

        let compactDigits = rawNumber.replacingOccurrences(of: " ", with: "")
        if let multiplier {
            guard let parsed = parseDecimalWithOptionalThousands(compactDigits) else {
                return nil
            }
            let scaled = parsed * multiplier
            guard scaled.isFinite, scaled >= 0, scaled <= Double(Int.max / 2) else {
                return nil
            }
            return Int(scaled.rounded())
        } else {
            let integerDigits = compactDigits
                .replacingOccurrences(of: ",", with: "")
                .replacingOccurrences(of: ".", with: "")
            guard !integerDigits.isEmpty, let value = Int(integerDigits), value >= 0 else {
                return nil
            }
            return value
        }
    }

    /// Parses relative YouTube age labels (e.g. `"12 minutes ago"`, `"3 hours ago"`, `"Streamed 4 hours ago"`, `"LIVE"`).
    public static func parseApproximateAgeHours(_ raw: String) -> Double? {
        let normalized = raw
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard !normalized.isEmpty else { return nil }

        if normalized == "live" || normalized == "live now" || normalized.contains("watching now") {
            return 0.0
        }
        if normalized == "just now" || normalized == "moments ago" {
            return 1.0 / 60.0
        }

        let pattern = #"([0-9]+(?:[.,][0-9]+)?)\s*(seconds?|secs?|s|minutes?|mins?|months?|mos?|m|hours?|hrs?|h|days?|d|weeks?|wks?|w|years?|yrs?|y)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let nsRange = NSRange(normalized.startIndex..<normalized.endIndex, in: normalized)
        guard let match = regex.firstMatch(in: normalized, options: [], range: nsRange),
              let valueRange = Range(match.range(at: 1), in: normalized),
              let unitRange = Range(match.range(at: 2), in: normalized) else {
            return nil
        }

        let valueString = String(normalized[valueRange]).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(valueString), value.isFinite, value >= 0 else {
            return nil
        }

        let unit = String(normalized[unitRange])
        switch unit {
        case "second", "seconds", "sec", "secs", "s":
            return value / 3600.0
        case "minute", "minutes", "min", "mins", "m":
            return value / 60.0
        case "hour", "hours", "hr", "hrs", "h":
            return value
        case "day", "days", "d":
            return value * 24.0
        case "week", "weeks", "wk", "wks", "w":
            return value * 24.0 * 7.0
        case "month", "months", "mo", "mos":
            return value * 24.0 * 30.0
        case "year", "years", "yr", "yrs", "y":
            return value * 24.0 * 365.0
        default:
            return nil
        }
    }

    /// Merges captured `/feed/subscriptions` items and Atom RSS entries, applies visibility filters,
    /// and ranks by view velocity with `< 48h` recency & `LIVE` boosts and deterministic tie-breakers.
    public static func rank(
        captured: [SubscriptionFeedItem],
        rssEntries: [ChannelInboxEntry],
        watchedVideoIDs: Set<String>,
        hideWatched: Bool,
        hideShorts: Bool,
        contentFilter: ContentFilterConfig,
        now: Date = Date(),
        limit: Int = 24
    ) -> [SubscriptionFeedItem] {
        guard limit > 0 else { return [] }

        var mergedByVideoID: [String: SubscriptionFeedItem] = [:]

        for entry in rssEntries {
            guard !entry.videoID.isEmpty, !entry.title.isEmpty else { continue }
            let canonicalChannelURL = entry.channelID.isEmpty
                ? ""
                : "https://www.youtube.com/channel/\(entry.channelID)"
            let rssItem = SubscriptionFeedItem(
                videoID: entry.videoID,
                title: entry.title,
                channelName: entry.channelName,
                channelID: entry.channelID,
                channelURLString: canonicalChannelURL,
                publishedAt: entry.publishedAt,
                viewCount: entry.viewCount,
                viewsText: "",
                publishedText: "",
                isShort: entry.isShort,
                source: .channelAtomRSS
            )
            mergedByVideoID[entry.videoID] = mergeItem(existing: mergedByVideoID[entry.videoID], incoming: rssItem)
        }

        for item in captured {
            guard !item.videoID.isEmpty, !item.title.isEmpty else { continue }
            let parsedViews = item.viewCount ?? parseApproximateViewCount(item.viewsText)
            let normalizedCaptured = SubscriptionFeedItem(
                videoID: item.videoID,
                title: item.title,
                channelName: item.channelName,
                channelID: item.channelID,
                channelURLString: item.channelURLString,
                publishedAt: item.publishedAt,
                viewCount: parsedViews,
                viewsText: item.viewsText,
                publishedText: item.publishedText,
                isShort: item.isShort,
                source: item.source
            )
            mergedByVideoID[item.videoID] = mergeItem(existing: mergedByVideoID[item.videoID], incoming: normalizedCaptured)
        }

        let filtered = mergedByVideoID.values.filter { item in
            if hideWatched && watchedVideoIDs.contains(item.videoID) {
                return false
            }
            if hideShorts && item.isShort {
                return false
            }
            if contentFilter.matches(title: item.title, channel: item.channelName) {
                return false
            }
            return true
        }

        let scored: [(item: SubscriptionFeedItem, score: Double)] = filtered.map { item in
            (item, velocityScore(for: item, now: now))
        }

        let sorted = scored.sorted { lhs, rhs in
            if lhs.score != rhs.score {
                return lhs.score > rhs.score
            }
            let lDate = lhs.item.publishedAt ?? .distantPast
            let rDate = rhs.item.publishedAt ?? .distantPast
            if lDate != rDate {
                return lDate > rDate
            }
            return lhs.item.videoID < rhs.item.videoID
        }

        return Array(sorted.prefix(limit).map(\.item))
    }

    static func isLiveIndicator(publishedText: String, viewsText: String) -> Bool {
        let pub = publishedText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let views = viewsText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return pub == "live" || pub == "live now" || views.contains("watching")
    }

    private static func velocityScore(for item: SubscriptionFeedItem, now: Date) -> Double {
        let views = item.viewCount ?? parseApproximateViewCount(item.viewsText) ?? 0
        let isLive = isLiveIndicator(publishedText: item.publishedText, viewsText: item.viewsText)

        let ageHours: Double
        if isLive {
            ageHours = 0.0
        } else if let publishedAt = item.publishedAt {
            ageHours = max(0.0, now.timeIntervalSince(publishedAt) / 3600.0)
        } else if let parsedAge = parseApproximateAgeHours(item.publishedText) {
            ageHours = max(0.0, parsedAge)
        } else {
            ageHours = 72.0
        }

        var score = Double(max(views, 1)) / pow(max(ageHours, 1.0) + 2.0, 1.35)
        if ageHours < 48.0 {
            let recencyBoost = 1.0 + 0.5 * ((48.0 - ageHours) / 48.0)
            score *= recencyBoost
        }
        if isLive {
            score *= 1.35
        }
        return score
    }

    private static func mergeItem(
        existing: SubscriptionFeedItem?,
        incoming: SubscriptionFeedItem
    ) -> SubscriptionFeedItem {
        guard let existing else { return incoming }

        let resolvedTitle = existing.title.isEmpty ? incoming.title : existing.title
        let resolvedChannelName = existing.channelName.isEmpty ? incoming.channelName : existing.channelName
        let resolvedChannelID = existing.channelID.isEmpty ? incoming.channelID : existing.channelID

        let resolvedChannelURL: String
        if !resolvedChannelID.isEmpty && resolvedChannelID.hasPrefix("UC") {
            resolvedChannelURL = "https://www.youtube.com/channel/\(resolvedChannelID)"
        } else if !existing.channelURLString.isEmpty {
            resolvedChannelURL = existing.channelURLString
        } else {
            resolvedChannelURL = incoming.channelURLString
        }

        let resolvedPublishedAt = existing.publishedAt ?? incoming.publishedAt
        let resolvedViewCount: Int?
        if existing.source == .channelAtomRSS, let rssViews = existing.viewCount {
            resolvedViewCount = rssViews
        } else if incoming.source == .channelAtomRSS, let rssViews = incoming.viewCount {
            resolvedViewCount = rssViews
        } else {
            resolvedViewCount = existing.viewCount ?? incoming.viewCount
        }

        let resolvedViewsText = !incoming.viewsText.isEmpty ? incoming.viewsText : existing.viewsText
        let resolvedPublishedText = !incoming.publishedText.isEmpty ? incoming.publishedText : existing.publishedText
        let resolvedIsShort = existing.isShort || incoming.isShort
        let resolvedSource: SubscriptionFeedSource =
            (existing.source == .youtubeSubscriptionsCapture || incoming.source == .youtubeSubscriptionsCapture)
            ? .youtubeSubscriptionsCapture
            : .channelAtomRSS

        return SubscriptionFeedItem(
            videoID: existing.videoID,
            title: resolvedTitle,
            channelName: resolvedChannelName,
            channelID: resolvedChannelID,
            channelURLString: resolvedChannelURL,
            publishedAt: resolvedPublishedAt,
            viewCount: resolvedViewCount,
            viewsText: resolvedViewsText,
            publishedText: resolvedPublishedText,
            isShort: resolvedIsShort,
            source: resolvedSource
        )
    }

    private static func parseDecimalWithOptionalThousands(_ token: String) -> Double? {
        if token.contains(".") && token.contains(",") {
            let lastDot = token.lastIndex(of: ".")!
            let lastComma = token.lastIndex(of: ",")!
            if lastComma > lastDot {
                let normalized = token.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
                return Double(normalized)
            } else {
                let normalized = token.replacingOccurrences(of: ",", with: "")
                return Double(normalized)
            }
        }
        if token.contains(",") {
            let parts = token.split(separator: ",", omittingEmptySubsequences: false)
            if parts.count == 2, let fractional = parts.last, fractional.count != 3 {
                return Double(token.replacingOccurrences(of: ",", with: "."))
            }
            return Double(token.replacingOccurrences(of: ",", with: ""))
        }
        if token.contains(".") {
            let parts = token.split(separator: ".", omittingEmptySubsequences: false)
            if parts.count > 2 {
                return Double(token.replacingOccurrences(of: ".", with: ""))
            }
        }
        return Double(token)
    }
}
