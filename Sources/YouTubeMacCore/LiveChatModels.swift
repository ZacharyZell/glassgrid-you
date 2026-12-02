import CoreGraphics
import Foundation

/// Supported native live-chat platforms for the Companion Live Chat Pop-Out Drawer.
public enum LiveChatPlatform: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case youtube
    case twitch

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .youtube: return "YouTube Live Chat"
        case .twitch: return "Twitch Chat"
        }
    }

    public var symbolName: String {
        switch self {
        case .youtube: return "play.rectangle.fill"
        case .twitch: return "gamecontroller.fill"
        }
    }
}

/// Resolved live-chat target extracted from the active browser tab's stream URL.
public struct LiveChatTarget: Equatable, Hashable, Codable, Sendable {
    public let platform: LiveChatPlatform
    public let identifier: String
    public let sourceStreamURL: URL
    public let title: String

    public init(
        platform: LiveChatPlatform,
        identifier: String,
        sourceStreamURL: URL,
        title: String = ""
    ) {
        self.platform = platform
        self.identifier = identifier
        self.sourceStreamURL = sourceStreamURL
        self.title = title
    }

    public func chatURL(darkMode: Bool) -> URL? {
        switch platform {
        case .youtube:
            return LiveChatURLBuilder.youtubeLiveChatURL(videoID: identifier, darkMode: darkMode)
        case .twitch:
            return LiveChatURLBuilder.twitchPopoutChatURL(channel: identifier, darkMode: darkMode)
        }
    }
}

/// Shared layout geometry constants and clamping helpers for the Companion Live Chat Pop-Out Drawer (`⌘⌥U`).
public enum LiveChatLayout {
    public static let defaultWidth: CGFloat = 340
    public static let minWidth: CGFloat = 280
    public static let maxWidth: CGFloat = 520
    public static let minimumWebContentWidth: CGFloat = 480
    public static let dividerWidth: CGFloat = 6

    /// Clamps a requested chat drawer width strictly to `[minWidth, maxWidth]`.
    public static func clampWidth(_ raw: CGFloat) -> CGFloat {
        guard raw.isFinite else { return defaultWidth }
        return min(maxWidth, max(minWidth, raw))
    }

    /// Computes effective chat drawer width while preserving `minimumWebContentWidth` (480pt) for `TabWebViewHost`.
    public static func effectiveWidth(
        requested: CGFloat,
        windowWidth: CGFloat,
        isSidebarVisible: Bool
    ) -> CGFloat {
        let sidebarWidth = isSidebarVisible ? WindowChromeLayout.sidebarWidth : 0
        let availableForDrawer = windowWidth - sidebarWidth - dividerWidth - minimumWebContentWidth
        return max(0, min(clampWidth(requested), availableForDrawer))
    }
}

/// Pure URL builder and strict HTTPS navigation allowlist for the Companion Live Chat Pop-Out Drawer.
public enum LiveChatURLBuilder {
    private static let twitchReservedPaths: Set<String> = [
        "directory", "browse", "following", "search", "settings", "subscriptions",
        "inventory", "drops", "wallet", "turbo", "downloads", "jobs", "p",
        "login", "signup", "activate", "videos", "popout", "moderator",
        "u", "team", "store", "prime", "bits", "friends", "messages",
        "payments", "security", "privacy", "terms", "products", "broadcast",
        "creatorcamp", "redeem", "gift", "clip", "clips", "about", "schedule",
        "chat", "embed", "logout", "signout"
    ]

    /// Builds `https://www.youtube.com/live_chat?is_popout=1&v=<id>` (plus `&dark_theme=1` when `darkMode`).
    public static func youtubeLiveChatURL(videoID: String, darkMode: Bool = true) -> URL? {
        let trimmed = videoID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidYouTubeVideoID(trimmed) else {
            return nil
        }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "www.youtube.com"
        components.path = "/live_chat"
        var items = [
            URLQueryItem(name: "is_popout", value: "1"),
            URLQueryItem(name: "v", value: trimmed)
        ]
        if darkMode {
            items.append(URLQueryItem(name: "dark_theme", value: "1"))
        }
        components.queryItems = items
        return components.url
    }

    /// Builds `https://www.twitch.tv/popout/<channel>/chat` (plus `?darkpopout` when `darkMode`),
    /// rejecting reserved non-channel Twitch paths.
    public static func twitchPopoutChatURL(channel: String, darkMode: Bool = true) -> URL? {
        let trimmed = channel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidTwitchChannel(trimmed) else {
            return nil
        }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "www.twitch.tv"
        components.path = "/popout/\(trimmed)/chat"
        if darkMode {
            components.queryItems = [URLQueryItem(name: "darkpopout", value: nil)]
        }
        return components.url
    }

    /// Resolves a `LiveChatTarget` from a standard YouTube (`/watch`, `/live/`, `youtu.be/`) or Twitch channel URL.
    public static func resolveTarget(for streamURL: URL, title: String = "") -> LiveChatTarget? {
        guard let host = streamURL.host?.lowercased(), !host.isEmpty else {
            return nil
        }

        if host == "www.twitch.tv" || host == "twitch.tv" {
            let segments = streamURL.path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
            guard segments.count == 1, isValidTwitchChannel(segments[0]) else {
                return nil
            }
            return LiveChatTarget(
                platform: .twitch,
                identifier: segments[0],
                sourceStreamURL: streamURL,
                title: title.isEmpty ? segments[0] : title
            )
        }

        if YouTubeURLRouter.isStandardYouTubeHost(host),
           YouTubeURLRouter.isWatchURL(streamURL),
           let videoID = YouTubeURLRouter.extractVideoID(from: streamURL) {
            return LiveChatTarget(
                platform: .youtube,
                identifier: videoID,
                sourceStreamURL: streamURL,
                title: title.isEmpty ? "YouTube Live" : title
            )
        }

        return nil
    }

    /// Convenience helper returning the pop-out chat URL directly for a supported stream URL.
    public static func chatURL(for streamURL: URL, darkMode: Bool = true) -> URL? {
        resolveTarget(for: streamURL)?.chatURL(darkMode: darkMode)
    }

    /// Strict HTTPS navigation allowlist permitting ONLY `youtube.com/live_chat` and `twitch.tv/popout/<channel>/chat`.
    public static func isAllowedChatNavigationURL(_ url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == "https",
              components.user == nil,
              components.password == nil,
              url.user == nil,
              url.password == nil,
              let rawHost = components.host?.lowercased(),
              !rawHost.isEmpty else {
            return false
        }

        if rawHost == "www.twitch.tv" || rawHost == "twitch.tv" {
            let segments = components.path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
            return segments.count == 3
                && segments[0].lowercased() == "popout"
                && isValidTwitchChannel(segments[1])
                && segments[2].lowercased() == "chat"
        }

        if rawHost == "www.youtube.com" || rawHost == "youtube.com" {
            guard components.path.lowercased() == "/live_chat",
                  let videoID = components.queryItems?.first(where: { $0.name == "v" })?.value,
                  isValidYouTubeVideoID(videoID) else {
                return false
            }
            return true
        }

        return false
    }

    private static func isValidTwitchChannel(_ raw: String) -> Bool {
        guard (1...25).contains(raw.count),
              !twitchReservedPaths.contains(raw.lowercased()) else {
            return false
        }
        return raw.unicodeScalars.allSatisfy { s in
            (s.value >= 48 && s.value <= 57)
                || (s.value >= 65 && s.value <= 90)
                || (s.value >= 97 && s.value <= 122)
                || s == "_"
        }
    }

    private static func isValidYouTubeVideoID(_ raw: String) -> Bool {
        guard (6...20).contains(raw.count) else {
            return false
        }
        return raw.unicodeScalars.allSatisfy { s in
            (s.value >= 48 && s.value <= 57)
                || (s.value >= 65 && s.value <= 90)
                || (s.value >= 97 && s.value <= 122)
                || s == "-" || s == "_"
        }
    }
}
