import Foundation

/// Non-secret local loopback endpoint descriptor stored alongside `http-token` (`0600` in `0700`)
/// so local plugins (such as Elgato Stream Deck) can auto-discover the configured port and active state.
public struct AgentHTTPConnectionInfo: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1
    public static let defaultPort = 41773

    public let schemaVersion: Int
    public let host: String
    public let port: Int
    public let enabled: Bool
    public let updatedAt: String

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case host
        case port
        case enabled
        case updatedAt
    }

    public init(
        schemaVersion: Int = AgentHTTPConnectionInfo.currentSchemaVersion,
        host: String = "127.0.0.1",
        port: Int,
        enabled: Bool,
        updatedAt: String = ISO8601DateFormatter().string(from: Date())
    ) {
        self.schemaVersion = schemaVersion
        self.host = (host == "localhost") ? "localhost" : "127.0.0.1"
        self.port = min(max(port, 1024), 65535)
        self.enabled = enabled
        self.updatedAt = updatedAt
    }

    public func encodePretty() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        var data = try encoder.encode(self)
        data.append(0x0A)
        return data
    }

    public static func decode(from data: Data) throws -> AgentHTTPConnectionInfo {
        let info = try JSONDecoder().decode(AgentHTTPConnectionInfo.self, from: data)
        guard info.schemaVersion == currentSchemaVersion else {
            throw NSError(
                domain: "AgentHTTPConnectionInfo",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Unsupported http-connection.json schema version \(info.schemaVersion)."]
            )
        }
        guard info.host == "127.0.0.1" || info.host == "localhost" else {
            throw NSError(
                domain: "AgentHTTPConnectionInfo",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Refused non-loopback host in http-connection.json."]
            )
        }
        guard (1024...65535).contains(info.port) else {
            throw NSError(
                domain: "AgentHTTPConnectionInfo",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "Out-of-range port \(info.port) in http-connection.json."]
            )
        }
        return info
    }
}

/// First-class one-shot plugin and CLI integrations manageable from Settings → AI & Automation.
public enum OneShotIntegrationKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case streamDeck
    case raycastScripts
    case cliSymlink

    public var id: String { rawValue }
}

/// Unified installation and health status for one-shot plugins and symlinks.
public enum PluginInstallStatus: Equatable, Sendable {
    case notInstalled
    case installed(version: String?, path: String)
    case updateAvailable(installedVersion: String?, bundledVersion: String, path: String)
    case hostAppNotInstalled(detail: String)
    case conflict(path: String, detail: String)
    case error(String)
}

/// Structured outcome returned after invoking a 1-click plugin or CLI install action.
public struct PluginInstallOutcome: Equatable, Sendable {
    public let kind: OneShotIntegrationKind
    public let succeeded: Bool
    public let message: String
    public let resolvedPath: String?
    public let fallbackURL: URL?
    public let didAutoEnableAutomation: Bool
    public let didAutoEnableHTTP: Bool

    public init(
        kind: OneShotIntegrationKind,
        succeeded: Bool,
        message: String,
        resolvedPath: String? = nil,
        fallbackURL: URL? = nil,
        didAutoEnableAutomation: Bool = false,
        didAutoEnableHTTP: Bool = false
    ) {
        self.kind = kind
        self.succeeded = succeeded
        self.message = message
        self.resolvedPath = resolvedPath
        self.fallbackURL = fallbackURL
        self.didAutoEnableAutomation = didAutoEnableAutomation
        self.didAutoEnableHTTP = didAutoEnableHTTP
    }
}

/// Canonical distribution identifiers, relative paths, and public download URLs for plugins.
public enum PluginDistributionCatalog {
    public static let streamDeckPluginID = "com.glassgridyou.streamdeck"
    public static let streamDeckBundleName = "com.glassgridyou.streamdeck.sdPlugin"
    public static let streamDeckPackageName = "com.glassgridyou.streamdeck.streamDeckPlugin"
    public static let streamDeckInstalledRelativePath =
        "Library/Application Support/com.elgato.StreamDeck/Plugins/com.glassgridyou.streamdeck.sdPlugin"
    public static let raycastScriptsRelativePath =
        "Library/Application Support/GlassGridYou/RaycastScripts"
    public static let installersStagingRelativePath =
        "Library/Application Support/GlassGridYou/Installers"

    public static let streamDeckDownloadURL = URL(
        string: "https://updates.glassgridyou.com/plugins/GlassGrid-You-StreamDeck-v1.10.0.streamDeckPlugin"
    )!
    public static let raycastScriptsDownloadURL = URL(
        string: "https://updates.glassgridyou.com/plugins/GlassGrid-You-Raycast-Scripts-v1.10.0.zip"
    )!
}

/// Pure, Foundation-only version, manifest, and environment helpers shared across core tests and app installers.
public enum PluginInstallPlanner {
    public static func parseStreamDeckManifestVersion(from data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
              let version = obj["Version"] as? String else {
            return nil
        }
        let trimmed = version.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    public static func parseVersionComponents(_ raw: String) -> [Int] {
        raw.split(separator: ".")
            .map { part in
                let digits = part.prefix { $0.isNumber }
                return Int(digits) ?? 0
            }
    }

    public static func compareVersions(_ lhs: String, _ rhs: String) -> ComparisonResult {
        var a = parseVersionComponents(lhs)
        var b = parseVersionComponents(rhs)
        let maxLen = max(a.count, b.count)
        while a.count < maxLen { a.append(0) }
        while b.count < maxLen { b.append(0) }
        for (va, vb) in zip(a, b) {
            if va < vb { return .orderedAscending }
            if va > vb { return .orderedDescending }
        }
        return .orderedSame
    }

    public static func isDirectoryInPATH(_ directoryPath: String, environmentPATH: String? = ProcessInfo.processInfo.environment["PATH"]) -> Bool {
        guard let environmentPATH else { return false }
        let normalizedTarget = URL(fileURLWithPath: directoryPath).standardizedFileURL.path
        for entry in environmentPATH.split(separator: ":").map(String.init) where !entry.isEmpty {
            let expanded = (entry as NSString).expandingTildeInPath
            let normalizedEntry = URL(fileURLWithPath: expanded).standardizedFileURL.path
            if normalizedEntry == normalizedTarget {
                return true
            }
        }
        return false
    }
}
