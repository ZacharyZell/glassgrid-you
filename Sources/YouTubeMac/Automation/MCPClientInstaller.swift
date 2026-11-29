import Foundation
import YouTubeMacCore

public enum MCPClientInstallStatus: Equatable, Sendable {
    case notConfigured
    case installed(path: String)
    case needsUpdate(path: String, detail: String)
    case legacyDetected(legacyPath: String)
    case error(String)
}

/// Safely detects, installs, updates, and removes `glassgrid` MCP entries across
/// Claude Desktop, Claude Code, Gemini CLI, Antigravity, and Grok CLI using `O_NOFOLLOW` + atomic `0600` writes.
public enum MCPClientInstaller {
    public static func resolvedCLIBinaryPath() -> String {
        let bundled = Bundle.main.bundleURL
            .appendingPathComponent("Contents/MacOS/glassgrid")
            .path
        if FileManager.default.isExecutableFile(atPath: bundled) {
            return bundled
        }
        if FileManager.default.isExecutableFile(atPath: MCPClientConfigMerger.defaultBinaryPath) {
            return MCPClientConfigMerger.defaultBinaryPath
        }
        return bundled
    }

    public static var isRunningFromApplicationsBundle: Bool {
        Bundle.main.bundleURL.path == "/Applications/GlassGrid You.app"
            || FileManager.default.isExecutableFile(atPath: MCPClientConfigMerger.defaultBinaryPath)
    }

    /// Strictly read-only detection of whether an AI client app, config directory, or CLI binary is present
    /// on this Mac. Never creates files or directories and never spawns subprocesses.
    public static func isClientDetected(_ client: MCPClientKind, homeDirectory: String = NSHomeDirectory()) -> Bool {
        isClientDetected(
            client,
            homeDirectory: homeDirectory,
            environmentPATH: ProcessInfo.processInfo.environment["PATH"],
            includeSystemPaths: true
        )
    }

    static func isClientDetected(
        _ client: MCPClientKind,
        homeDirectory: String,
        environmentPATH: String?,
        includeSystemPaths: Bool
    ) -> Bool {
        let fm = FileManager.default
        let configPath = client.resolvedConfigPath(homeDirectory: homeDirectory)
        if fm.fileExists(atPath: configPath) {
            return true
        }
        if let legacyPath = client.resolvedLegacyConfigPath(homeDirectory: homeDirectory),
           fm.fileExists(atPath: legacyPath) {
            return true
        }

        switch client {
        case .claudeDesktop:
            let userApp = (homeDirectory as NSString).appendingPathComponent("Applications/Claude.app")
            let appSupportDir = (homeDirectory as NSString).appendingPathComponent("Library/Application Support/Claude")
            if fm.fileExists(atPath: userApp) || fm.fileExists(atPath: appSupportDir) {
                return true
            }
            return includeSystemPaths && fm.fileExists(atPath: "/Applications/Claude.app")

        case .claudeCode:
            let claudeDir = (homeDirectory as NSString).appendingPathComponent(".claude")
            if fm.fileExists(atPath: claudeDir) {
                return true
            }
            return isExecutableDetected(
                binaryName: "claude",
                homeDirectory: homeDirectory,
                environmentPATH: environmentPATH,
                includeSystemPaths: includeSystemPaths
            )

        case .geminiCLI:
            let geminiDir = (homeDirectory as NSString).appendingPathComponent(".gemini")
            if fm.fileExists(atPath: geminiDir) {
                return true
            }
            return isExecutableDetected(
                binaryName: "gemini",
                homeDirectory: homeDirectory,
                environmentPATH: environmentPATH,
                includeSystemPaths: includeSystemPaths
            )

        case .antigravity:
            let userApp = (homeDirectory as NSString).appendingPathComponent("Applications/Antigravity.app")
            let antigravityDir = (homeDirectory as NSString).appendingPathComponent(".gemini/antigravity")
            if fm.fileExists(atPath: userApp) || fm.fileExists(atPath: antigravityDir) {
                return true
            }
            if includeSystemPaths && fm.fileExists(atPath: "/Applications/Antigravity.app") {
                return true
            }
            return isExecutableDetected(
                binaryName: "agy",
                homeDirectory: homeDirectory,
                environmentPATH: environmentPATH,
                includeSystemPaths: includeSystemPaths
            )

        case .grokCLI:
            let grokDir = (homeDirectory as NSString).appendingPathComponent(".grok")
            if fm.fileExists(atPath: grokDir) {
                return true
            }
            return isExecutableDetected(
                binaryName: "grok",
                homeDirectory: homeDirectory,
                environmentPATH: environmentPATH,
                includeSystemPaths: includeSystemPaths
            )
        }
    }

    public static func detectedClients(homeDirectory: String = NSHomeDirectory()) -> [MCPClientKind] {
        MCPClientKind.allCases.filter { isClientDetected($0, homeDirectory: homeDirectory) }
    }

    /// Configures all detected AI clients that are currently `.notConfigured`, `.needsUpdate`, or `.legacyDetected`.
    /// Leaves already `.installed` clients untouched and skips any client whose existing config fails validation.
    public static func installAllDetected(
        homeDirectory: String = NSHomeDirectory()
    ) -> (configured: [MCPClientKind], failures: [(MCPClientKind, String)]) {
        var configured: [MCPClientKind] = []
        var failures: [(MCPClientKind, String)] = []

        for client in detectedClients(homeDirectory: homeDirectory) {
            switch status(for: client, homeDirectory: homeDirectory) {
            case .installed:
                continue
            case .error(let detail):
                failures.append((client, detail))
            case .notConfigured, .needsUpdate, .legacyDetected:
                switch install(client: client, homeDirectory: homeDirectory) {
                case .success:
                    configured.append(client)
                case .failure(let error):
                    failures.append((client, error.localizedDescription))
                }
            }
        }
        return (configured, failures)
    }

    private static func isExecutableDetected(
        binaryName: String,
        homeDirectory: String,
        environmentPATH: String?,
        includeSystemPaths: Bool
    ) -> Bool {
        let fm = FileManager.default
        var candidateDirs: [String] = [
            (homeDirectory as NSString).appendingPathComponent(".local/bin"),
            (homeDirectory as NSString).appendingPathComponent(".npm-global/bin")
        ]
        if includeSystemPaths {
            candidateDirs.append(contentsOf: ["/opt/homebrew/bin", "/usr/local/bin"])
        }
        if let environmentPATH {
            for entry in environmentPATH.split(separator: ":").map(String.init) where !entry.isEmpty {
                let expanded = (entry as NSString).expandingTildeInPath
                if !includeSystemPaths && (expanded == "/opt/homebrew/bin" || expanded == "/usr/local/bin") {
                    continue
                }
                candidateDirs.append(expanded)
            }
        }
        for dir in candidateDirs {
            let candidate = (dir as NSString).appendingPathComponent(binaryName)
            if fm.isExecutableFile(atPath: candidate) {
                return true
            }
        }
        return false
    }

    public static func status(for client: MCPClientKind, homeDirectory: String = NSHomeDirectory()) -> MCPClientInstallStatus {
        let binaryPath = resolvedCLIBinaryPath()
        let targetPath = client.resolvedConfigPath(homeDirectory: homeDirectory)
        let targetURL = URL(fileURLWithPath: targetPath)

        do {
            if let (data, _) = try AgentSecureFileIO.readFileNoFollow(at: targetURL) {
                if client == .grokCLI {
                    guard let text = String(data: data, encoding: .utf8) else {
                        return .error("Config is not valid UTF-8.")
                    }
                    let check = MCPClientConfigMerger.inspectTOMLServerConfigured(existing: text, expectedBinaryPath: binaryPath)
                    if !check.present {
                        return .notConfigured
                    }
                    return check.matchesBinary
                        ? .installed(path: targetPath)
                        : .needsUpdate(path: targetPath, detail: "Points to an older binary path.")
                } else {
                    if let entry = MCPClientConfigMerger.inspectJSONServer(existing: data) {
                        let cmd = entry["command"] as? String
                        let args = entry["args"] as? [String]
                        if cmd == binaryPath && args == ["mcp"] {
                            return .installed(path: targetPath)
                        }
                        return .needsUpdate(path: targetPath, detail: "Points to another binary or HTTP endpoint.")
                    }
                    return .notConfigured
                }
            }
        } catch {
            return .error(error.localizedDescription)
        }

        if let legacyPath = client.resolvedLegacyConfigPath(homeDirectory: homeDirectory),
           FileManager.default.fileExists(atPath: legacyPath) {
            return .legacyDetected(legacyPath: legacyPath)
        }

        return .notConfigured
    }

    public static func install(
        client: MCPClientKind,
        homeDirectory: String = NSHomeDirectory()
    ) -> Result<String, Error> {
        let binaryPath = resolvedCLIBinaryPath()
        let targetURL = URL(fileURLWithPath: client.resolvedConfigPath(homeDirectory: homeDirectory))
        let backupURL = URL(fileURLWithPath: targetURL.path + ".glassgrid-backup")

        do {
            let existing = try AgentSecureFileIO.readFileNoFollow(at: targetURL)
            let targetMode: mode_t = existing.map { min($0.mode, 0o600) } ?? 0o600

            let nextData: Data
            if client == .grokCLI {
                let existingString: String?
                if let data = existing?.data {
                    guard let s = String(data: data, encoding: .utf8) else {
                        throw MCPConfigMergeError.invalidTOML("non-UTF-8 file")
                    }
                    existingString = s
                } else {
                    existingString = nil
                }
                let merged = try MCPClientConfigMerger.mergeTOMLConfig(
                    existing: existingString,
                    mode: .stdio,
                    binaryPath: binaryPath
                )
                nextData = Data(merged.utf8)
            } else {
                let serverObj = MCPClientConfigMerger.stdioServerObject(binaryPath: binaryPath)
                nextData = try MCPClientConfigMerger.mergeJSONConfig(
                    existing: existing?.data,
                    serverObject: serverObj
                )
            }

            try AgentSecureFileIO.writeAtomicSecureFile(
                data: nextData,
                to: targetURL,
                mode: targetMode,
                backupURL: existing != nil ? backupURL : nil,
                existingDataForBackup: existing?.data
            )
            return .success("Configured \(client.displayName) at \(targetURL.path)")
        } catch let mergeErr as MCPConfigMergeError {
            return .failure(NSError(domain: "MCPClientInstaller", code: 1, userInfo: [NSLocalizedDescriptionKey: mergeErr.message]))
        } catch {
            return .failure(error)
        }
    }

    public static func remove(
        client: MCPClientKind,
        homeDirectory: String = NSHomeDirectory()
    ) -> Result<String, Error> {
        let targetURL = URL(fileURLWithPath: client.resolvedConfigPath(homeDirectory: homeDirectory))
        let backupURL = URL(fileURLWithPath: targetURL.path + ".glassgrid-backup")

        do {
            guard let existing = try AgentSecureFileIO.readFileNoFollow(at: targetURL) else {
                return .success("No config file found for \(client.displayName).")
            }
            let targetMode = min(existing.mode, 0o600)
            let nextData: Data
            if client == .grokCLI {
                guard let s = String(data: existing.data, encoding: .utf8) else {
                    throw MCPConfigMergeError.invalidTOML("non-UTF-8 file")
                }
                let updated = try MCPClientConfigMerger.removeTOMLConfig(existing: s)
                nextData = Data(updated.utf8)
            } else {
                nextData = try MCPClientConfigMerger.removeJSONConfig(existing: existing.data)
            }

            try AgentSecureFileIO.writeAtomicSecureFile(
                data: nextData,
                to: targetURL,
                mode: targetMode,
                backupURL: backupURL,
                existingDataForBackup: existing.data
            )
            return .success("Removed GlassGrid You from \(client.displayName).")
        } catch let mergeErr as MCPConfigMergeError {
            return .failure(NSError(domain: "MCPClientInstaller", code: 1, userInfo: [NSLocalizedDescriptionKey: mergeErr.message]))
        } catch {
            return .failure(error)
        }
    }
}
