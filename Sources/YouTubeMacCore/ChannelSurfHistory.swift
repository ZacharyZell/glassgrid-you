import Foundation

/// A single recently visited stream or channel across all 18 streaming services and Companion tabs
/// powering Quick Channel-Surf (`⌘⇧J`) and Last Stream Flip (`⌘J`).
public struct ChannelSurfEntry: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let urlString: String
    public var title: String
    public var channel: String
    public let serviceID: String?
    public let routingMode: TabRoutingMode
    public var visitedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case urlString
        case title
        case channel
        case serviceID
        case routingMode
        case visitedAt
    }

    public init(
        id: String? = nil,
        urlString: String,
        title: String,
        channel: String = "",
        serviceID: String? = nil,
        routingMode: TabRoutingMode,
        visitedAt: Date = Date()
    ) {
        let resolvedID: String
        if let id, !id.isEmpty {
            resolvedID = id
        } else if let parsed = URL(string: urlString) {
            resolvedID = ChannelSurfHistory.canonicalKey(for: parsed)
        } else {
            resolvedID = urlString.lowercased()
        }
        self.id = resolvedID
        self.urlString = urlString
        self.title = title
        self.channel = channel
        self.serviceID = serviceID
        self.routingMode = routingMode
        self.visitedAt = visitedAt
    }

    public var url: URL? {
        URL(string: urlString)
    }
}

/// Pure, bounded MRU history and Command Palette projection for Quick Channel-Surf (`⌘⇧J`) and Last Stream Flip (`⌘J`).
public enum ChannelSurfHistory {
    public static let maxEntries = 24

    /// Returns a deterministic canonical deduplication key (`yt:<videoID>` for YouTube watch/live videos,
    /// or normalized lowercased `https://host/path[?query]` otherwise).
    public static func canonicalKey(for url: URL) -> String {
        if let videoID = YouTubeURLRouter.extractVideoID(from: url) {
            return "yt:\(videoID)"
        }
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let host = (components?.host ?? url.host ?? "")
            .lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
        var path = (components?.percentEncodedPath ?? url.path).lowercased()
        if path.isEmpty {
            path = "/"
        } else if path.count > 1 && path.hasSuffix("/") {
            path.removeLast()
        }
        components?.scheme = "https"
        components?.host = host
        components?.percentEncodedPath = path
        components?.fragment = nil

        if let query = components?.percentEncodedQuery, !query.isEmpty {
            return "https://\(host)\(path)?\(query.lowercased())"
        }
        return "https://\(host)\(path)"
    }

    /// Accepts YouTube videos/channels/playlists and all other 17 services + public Companion HTTPS URLs,
    /// while excluding auth/SSO/non-HTTPS/private URLs and generic YouTube feeds (`/`, `/feed/*`, `/results`).
    public static func isRecordableURL(_ url: URL) -> Bool {
        guard case .success(let validated) = AgentSecurity.validateURL(url.absoluteString, tier: .fullControl) else {
            return false
        }
        guard !StreamingServiceCatalog.isTransientAuthURL(validated) else {
            return false
        }
        if let host = validated.host, YouTubeURLRouter.isGoogleAuthHost(host) {
            return false
        }

        if let host = validated.host,
           YouTubeURLRouter.isYouTubeHost(host),
           !YouTubeURLRouter.isYouTubeTVHost(host) {
            let path = validated.standardized.path.lowercased()
            if path.isEmpty || path == "/" {
                return false
            }
            if path == "/feed" || path.hasPrefix("/feed/") {
                return false
            }
            if path == "/results" || path.hasPrefix("/results/") {
                return false
            }
        }
        return true
    }

    /// Validates, sanitizes, deduplicates, and prepends a visited stream to MRU history (capped at `maxCount`).
    public static func record(
        url: URL,
        title: String,
        channel: String = "",
        routingMode: TabRoutingMode? = nil,
        now: Date = Date(),
        into history: [ChannelSurfEntry],
        maxCount: Int = maxEntries
    ) -> [ChannelSurfEntry] {
        guard isRecordableURL(url) else {
            return history
        }

        let key = canonicalKey(for: url)
        let service = StreamingServiceCatalog.service(matchingURL: url)
        let resolvedMode = routingMode ?? service?.routingMode ?? YouTubeURLRouter.preferredRoutingMode(for: url)

        let cleanedRawTitle = YouTubeTitleFormatter.clean(title)
        let sanitizedTitle = AgentSecurity.sanitizeWebText(
            cleanedRawTitle,
            maxLength: AgentSecurity.maxWebTitleLength
        ).text
        let finalTitle = sanitizedTitle.isEmpty ? (service?.name ?? url.host ?? "Stream") : sanitizedTitle
        let sanitizedChannel = AgentSecurity.sanitizeWebText(
            channel,
            maxLength: AgentSecurity.maxChannelNameLength
        ).text

        let entry = ChannelSurfEntry(
            id: key,
            urlString: url.absoluteString,
            title: finalTitle,
            channel: sanitizedChannel,
            serviceID: service?.id,
            routingMode: resolvedMode,
            visitedAt: now
        )

        var updated = history.filter { $0.id != key }
        updated.insert(entry, at: 0)
        let cap = max(1, maxCount)
        if updated.count > cap {
            updated = Array(updated.prefix(cap))
        }
        return updated
    }

    /// Sanitizes and bounds a persisted array of `ChannelSurfEntry` items.
    public static func sanitize(
        _ entries: [ChannelSurfEntry],
        maxCount: Int = maxEntries
    ) -> [ChannelSurfEntry] {
        var seenIDs = Set<String>()
        var result: [ChannelSurfEntry] = []
        let cap = max(1, maxCount)
        result.reserveCapacity(min(entries.count, cap))

        for entry in entries {
            guard let parsed = entry.url, isRecordableURL(parsed) else { continue }
            let key = canonicalKey(for: parsed)
            guard seenIDs.insert(key).inserted else { continue }
            let service = StreamingServiceCatalog.service(matchingURL: parsed)
            let cleanTitle = AgentSecurity.sanitizeWebText(
                YouTubeTitleFormatter.clean(entry.title),
                maxLength: AgentSecurity.maxWebTitleLength
            ).text
            let cleanChannel = AgentSecurity.sanitizeWebText(
                entry.channel,
                maxLength: AgentSecurity.maxChannelNameLength
            ).text
            result.append(
                ChannelSurfEntry(
                    id: key,
                    urlString: parsed.absoluteString,
                    title: cleanTitle.isEmpty ? (service?.name ?? parsed.host ?? "Stream") : cleanTitle,
                    channel: cleanChannel,
                    serviceID: service?.id ?? entry.serviceID,
                    routingMode: service?.routingMode ?? entry.routingMode,
                    visitedAt: entry.visitedAt
                )
            )
            if result.count >= cap {
                break
            }
        }
        return result
    }

    /// Returns the most recent entry distinct from `currentURL` (used for instant `⌘J` A↔B flip).
    public static func lastFlipTarget(
        currentURL: URL?,
        in history: [ChannelSurfEntry]
    ) -> ChannelSurfEntry? {
        guard let currentURL else {
            return history.first
        }
        let currentKey = canonicalKey(for: currentURL)
        return history.first { $0.id != currentKey }
    }

    /// Builds `.recentStreams` Command Palette items across all 18 services with fuzzy filtering and `⌘J` hint.
    public static func surfItems(
        query: String = "",
        currentURL: URL? = nil,
        openTabs: [CommandPaletteTabSnapshot] = [],
        history: [ChannelSurfEntry]
    ) -> [CommandPaletteItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let flipTargetID = lastFlipTarget(currentURL: currentURL, in: history)?.id
        let openTabTitles = Set(openTabs.map { $0.title.lowercased() })

        var scored: [(score: Int, date: Date, item: CommandPaletteItem)] = []
        scored.reserveCapacity(history.count)

        for entry in history {
            guard let url = entry.url else { continue }
            let service = entry.serviceID.flatMap { StreamingServiceCatalog.service(id: $0) }
                ?? StreamingServiceCatalog.service(matchingURL: url)
            let serviceName = service?.name ?? ""

            if !trimmed.isEmpty {
                let titleScore = CommandPaletteEngine.fuzzyScore(query: trimmed, in: entry.title) ?? 0
                let channelScore = entry.channel.isEmpty ? 0 : (CommandPaletteEngine.fuzzyScore(query: trimmed, in: entry.channel).map { $0 - 40 } ?? 0)
                let serviceScore = serviceName.isEmpty ? 0 : (CommandPaletteEngine.fuzzyScore(query: trimmed, in: serviceName).map { $0 - 60 } ?? 0)
                let urlScore = CommandPaletteEngine.fuzzyScore(query: trimmed, in: entry.urlString).map { $0 - 160 } ?? 0
                let best = max(max(titleScore, channelScore), max(serviceScore, urlScore))
                guard best > 0 else { continue }
                let item = makeSurfItem(
                    entry: entry,
                    url: url,
                    service: service,
                    isFlipTarget: entry.id == flipTargetID,
                    isLikelyOpen: openTabTitles.contains(entry.title.lowercased())
                )
                scored.append((best, entry.visitedAt, item))
            } else {
                let item = makeSurfItem(
                    entry: entry,
                    url: url,
                    service: service,
                    isFlipTarget: entry.id == flipTargetID,
                    isLikelyOpen: openTabTitles.contains(entry.title.lowercased())
                )
                scored.append((0, entry.visitedAt, item))
            }
        }

        if !trimmed.isEmpty {
            scored.sort { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.date > rhs.date
            }
        }
        return scored.map(\.item)
    }

    private static func makeSurfItem(
        entry: ChannelSurfEntry,
        url: URL,
        service: StreamingService?,
        isFlipTarget: Bool,
        isLikelyOpen: Bool
    ) -> CommandPaletteItem {
        let subtitleParts = [
            service?.name,
            entry.channel.isEmpty ? nil : entry.channel,
            isLikelyOpen ? "Open Tab" : nil
        ].compactMap { $0 }

        let subtitle = subtitleParts.isEmpty ? (url.host ?? entry.urlString) : subtitleParts.joined(separator: " · ")
        let icon = service?.symbolName ?? YouTubeURLRouter.pinnedItemIcon(for: entry.urlString)

        return CommandPaletteItem(
            id: "surf-\(entry.id)",
            section: .recentStreams,
            title: entry.title,
            subtitle: subtitle,
            systemImage: icon,
            shortcutHint: isFlipTarget ? "⌘J" : nil,
            badgeText: isFlipTarget ? "Last" : service?.name,
            payload: .openChannelSurf(url, entry.routingMode)
        )
    }
}
