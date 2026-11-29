import Darwin
import Foundation
import Testing
@testable import YouTubeMacCore

@Suite("One-Shot Plugins & Integrations Core Tests")
struct OneShotPluginsTests {

    // MARK: - 1. AgentHTTPConnectionInfo & Zero-Secret Contract

    @Test("AgentHTTPConnectionInfo round-trips cleanly, clamps port/host, and emits zero secrets")
    func connectionInfoRoundTripAndZeroSecret() throws {
        let info = AgentHTTPConnectionInfo(
            host: "127.0.0.1",
            port: 41773,
            enabled: true,
            updatedAt: "2026-11-29T01:00:00Z"
        )
        let data = try info.encodePretty()
        let decoded = try AgentHTTPConnectionInfo.decode(from: data)
        #expect(decoded == info)
        #expect(decoded.schemaVersion == AgentHTTPConnectionInfo.currentSchemaVersion)

        // Verify strict zero-secret JSON key whitelist
        let rawObj = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
        let keys = Set(rawObj?.keys.map { $0 } ?? [])
        #expect(keys == ["schemaVersion", "host", "port", "enabled", "updatedAt"])

        let jsonText = String(data: data, encoding: .utf8) ?? ""
        #expect(!jsonText.localizedCaseInsensitiveContains("bearer"))
        #expect(!jsonText.localizedCaseInsensitiveContains("token"))
        #expect(!jsonText.localizedCaseInsensitiveContains("secret"))

        // Port clamping and non-loopback host normalization on init
        let clampedLow = AgentHTTPConnectionInfo(host: "0.0.0.0", port: 80, enabled: false)
        #expect(clampedLow.host == "127.0.0.1")
        #expect(clampedLow.port == 1024)

        let clampedHigh = AgentHTTPConnectionInfo(host: "localhost", port: 99999, enabled: true)
        #expect(clampedHigh.host == "localhost")
        #expect(clampedHigh.port == 65535)
    }

    @Test("AgentHTTPConnectionInfo.decode rejects wrong schemaVersion, non-loopback hosts, and invalid ports")
    func connectionInfoDecodeRejectsUnsafePayloads() {
        let badSchema = Data(#"{"schemaVersion":2,"host":"127.0.0.1","port":41773,"enabled":true,"updatedAt":"2026-11-29T01:00:00Z"}"#.utf8)
        #expect(throws: Error.self) {
            _ = try AgentHTTPConnectionInfo.decode(from: badSchema)
        }

        for badHost in ["0.0.0.0", "192.168.1.10", "evil.example", "::1"] {
            let payload = Data(#"{"schemaVersion":1,"host":"\#(badHost)","port":41773,"enabled":true,"updatedAt":"2026-11-29T01:00:00Z"}"#.utf8)
            #expect(throws: Error.self) {
                _ = try AgentHTTPConnectionInfo.decode(from: payload)
            }
        }

        for badPort in [0, 80, 1023, 65536] {
            let payload = Data(#"{"schemaVersion":1,"host":"127.0.0.1","port":\#(badPort),"enabled":true,"updatedAt":"2026-11-29T01:00:00Z"}"#.utf8)
            #expect(throws: Error.self) {
                _ = try AgentHTTPConnectionInfo.decode(from: payload)
            }
        }
    }

    // MARK: - 2. PluginInstallModels & Catalog

    @Test("PluginDistributionCatalog & OneShotIntegrationKind expose expected canonical constants")
    func catalogAndModels() {
        #expect(OneShotIntegrationKind.allCases == [.streamDeck, .raycastScripts, .cliSymlink])
        #expect(PluginDistributionCatalog.streamDeckPluginID == "com.glassgridyou.streamdeck")
        #expect(PluginDistributionCatalog.streamDeckPackageName == "com.glassgridyou.streamdeck.streamDeckPlugin")
        #expect(PluginDistributionCatalog.streamDeckDownloadURL.scheme == "https")
        #expect(PluginDistributionCatalog.raycastScriptsDownloadURL.scheme == "https")
        #expect(PluginDistributionCatalog.raycastScriptsRelativePath.hasSuffix("GlassGridYou/RaycastScripts"))

        let outcome = PluginInstallOutcome(
            kind: .streamDeck,
            succeeded: true,
            message: "Installed",
            resolvedPath: "/tmp/test.streamDeckPlugin",
            fallbackURL: nil,
            didAutoEnableAutomation: true,
            didAutoEnableHTTP: true
        )
        #expect(outcome.didAutoEnableAutomation)
        #expect(outcome.didAutoEnableHTTP)
        #expect(PluginInstallStatus.notInstalled != .conflict(path: "/tmp/x", detail: "conflict"))
    }

    // MARK: - 3. PluginInstallPlanner Semver, Manifest & PATH Matching

    @Test("PluginInstallPlanner parses Stream Deck manifest versions and compares 3/4-part semver")
    func manifestVersionAndSemverComparison() {
        let validManifest = Data(#"{"UUID":"com.glassgridyou.streamdeck","Version":" 1.5.0.0 "}"#.utf8)
        #expect(PluginInstallPlanner.parseStreamDeckManifestVersion(from: validManifest) == "1.5.0.0")

        let emptyVersion = Data(#"{"Version":"   "}"#.utf8)
        #expect(PluginInstallPlanner.parseStreamDeckManifestVersion(from: emptyVersion) == nil)
        #expect(PluginInstallPlanner.parseStreamDeckManifestVersion(from: Data("not-json".utf8)) == nil)

        #expect(PluginInstallPlanner.compareVersions("1.4.0.0", "1.5.0.0") == .orderedAscending)
        #expect(PluginInstallPlanner.compareVersions("1.5.0", "1.5.0.0") == .orderedSame)
        #expect(PluginInstallPlanner.compareVersions("1.5.0.1", "1.5.0.0") == .orderedDescending)
        #expect(PluginInstallPlanner.compareVersions("2.0.0", "1.9.9.9") == .orderedDescending)
    }

    @Test("PluginInstallPlanner.isDirectoryInPATH handles exact matches, tildes, trailing slashes, and misses")
    func directoryInPATHMatching() {
        let homeLocal = (NSHomeDirectory() as NSString).appendingPathComponent(".local/bin")
        let envPATH = "/opt/homebrew/bin/::~/.local/bin:/usr/bin"

        #expect(PluginInstallPlanner.isDirectoryInPATH("/opt/homebrew/bin", environmentPATH: envPATH))
        #expect(PluginInstallPlanner.isDirectoryInPATH(homeLocal, environmentPATH: envPATH))
        #expect(PluginInstallPlanner.isDirectoryInPATH("/usr/bin/", environmentPATH: envPATH))
        #expect(!PluginInstallPlanner.isDirectoryInPATH("/usr/local/bin", environmentPATH: envPATH))
        #expect(!PluginInstallPlanner.isDirectoryInPATH("/opt/homebrew/bin", environmentPATH: nil))
    }

    // MARK: - 4. MCP Client Config Paths & Fail-Closed JSON / TOML Merging

    @Test("MCPClientKind resolves expected config and legacy paths for custom home directory")
    func mcpClientPaths() {
        let fakeHome = "/tmp/glassgrid-fake-home"
        #expect(MCPClientKind.claudeDesktop.resolvedConfigPath(homeDirectory: fakeHome) == "/tmp/glassgrid-fake-home/Library/Application Support/Claude/claude_desktop_config.json")
        #expect(MCPClientKind.claudeCode.resolvedConfigPath(homeDirectory: fakeHome) == "/tmp/glassgrid-fake-home/.claude.json")
        #expect(MCPClientKind.geminiCLI.resolvedConfigPath(homeDirectory: fakeHome) == "/tmp/glassgrid-fake-home/.gemini/settings.json")
        #expect(MCPClientKind.antigravity.resolvedConfigPath(homeDirectory: fakeHome) == "/tmp/glassgrid-fake-home/.gemini/config/mcp_config.json")
        #expect(MCPClientKind.antigravity.resolvedLegacyConfigPath(homeDirectory: fakeHome) == "/tmp/glassgrid-fake-home/.gemini/antigravity/mcp_config.json")
        #expect(MCPClientKind.grokCLI.resolvedConfigPath(homeDirectory: fakeHome) == "/tmp/glassgrid-fake-home/.grok/config.toml")
    }

    @Test("MCPClientConfigMerger merges, inspects, removes, and fails closed on invalid JSON and TOML")
    func mcpConfigMergerFailClosed() throws {
        let binaryPath = "/Applications/GlassGrid You.app/Contents/MacOS/glassgrid"
        let serverObj = MCPClientConfigMerger.stdioServerObject(binaryPath: binaryPath)

        // Preserves existing sibling keys and servers
        let existingJSON = Data(#"{"theme":"dark","mcpServers":{"other":{"command":"foo"}}}"#.utf8)
        let mergedJSON = try MCPClientConfigMerger.mergeJSONConfig(existing: existingJSON, serverObject: serverObj)
        let inspected = MCPClientConfigMerger.inspectJSONServer(existing: mergedJSON)
        #expect(inspected?["command"] as? String == binaryPath)
        #expect(inspected?["args"] as? [String] == ["mcp"])

        let afterRemoveJSON = try MCPClientConfigMerger.removeJSONConfig(existing: mergedJSON)
        #expect(MCPClientConfigMerger.inspectJSONServer(existing: afterRemoveJSON) == nil)
        let rootAfterRemove = try JSONSerialization.jsonObject(with: afterRemoveJSON, options: []) as? [String: Any]
        #expect(rootAfterRemove?["theme"] as? String == "dark")

        // Fails closed on invalid JSON / wrong root / non-object mcpServers
        #expect(throws: MCPConfigMergeError.self) {
            _ = try MCPClientConfigMerger.mergeJSONConfig(existing: Data("{broken".utf8), serverObject: serverObj)
        }
        #expect(throws: MCPConfigMergeError.nonObjectJSONRoot) {
            _ = try MCPClientConfigMerger.mergeJSONConfig(existing: Data("[1,2,3]".utf8), serverObject: serverObj)
        }
        #expect(throws: MCPConfigMergeError.nonObjectMCPServers) {
            _ = try MCPClientConfigMerger.mergeJSONConfig(existing: Data(#"{"mcpServers":[]}"#.utf8), serverObject: serverObj)
        }

        // TOML merge / inspect / remove preserving comments and other tables
        let existingTOML = """
        # User settings
        model = "grok-3"

        [mcp_servers.other]
        command = "other-tool"
        """
        let mergedTOML = try MCPClientConfigMerger.mergeTOMLConfig(existing: existingTOML, binaryPath: binaryPath)
        #expect(mergedTOML.contains("# User settings"))
        #expect(mergedTOML.contains("[mcp_servers.other]"))
        let tomlStatus = MCPClientConfigMerger.inspectTOMLServerConfigured(existing: mergedTOML, expectedBinaryPath: binaryPath)
        #expect(tomlStatus.present)
        #expect(tomlStatus.matchesBinary)

        let removedTOML = try MCPClientConfigMerger.removeTOMLConfig(existing: mergedTOML)
        #expect(!MCPClientConfigMerger.inspectTOMLServerConfigured(existing: removedTOML, expectedBinaryPath: binaryPath).present)
        #expect(removedTOML.contains("[mcp_servers.other]"))

        // Duplicate primary TOML sections fail closed
        let duplicateTOML = """
        [mcp_servers.glassgrid-you]
        command = "a"
        [mcp_servers.glassgrid-you]
        command = "b"
        """
        #expect(throws: MCPConfigMergeError.duplicateTOMLSection) {
            _ = try MCPClientConfigMerger.mergeTOMLConfig(existing: duplicateTOML, binaryPath: binaryPath)
        }
    }

    // MARK: - 5. POSIX O_NOFOLLOW & Atomic Symlink Replacement Invariants

    @Test("POSIX lstat and O_NOFOLLOW detect symlinks and atomic rename replaces symlinks safely")
    func posixSymlinkAndAtomicRenameInvariants() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("glassgrid-oneshot-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let targetA = tempDir.appendingPathComponent("bin-a")
        let targetB = tempDir.appendingPathComponent("bin-b")
        try Data("a".utf8).write(to: targetA)
        try Data("b".utf8).write(to: targetB)

        let linkURL = tempDir.appendingPathComponent("glassgrid")
        #expect(Darwin.symlink(targetA.path, linkURL.path) == 0)

        // O_RDONLY | O_NOFOLLOW must refuse symlinks with ELOOP
        let fd = Darwin.open(linkURL.path, O_RDONLY | O_NOFOLLOW)
        #expect(fd == -1)
        #expect(errno == ELOOP)

        // lstat must identify S_IFLNK without following
        var st = stat()
        #expect(lstat(linkURL.path, &st) == 0)
        #expect((st.st_mode & S_IFMT) == S_IFLNK)

        // Atomic temp symlink + rename replaces link target without touching targetA
        let tmpLink = tempDir.appendingPathComponent(".glassgrid.tmp-\(UUID().uuidString)")
        #expect(Darwin.symlink(targetB.path, tmpLink.path) == 0)
        #expect(Darwin.rename(tmpLink.path, linkURL.path) == 0)

        var buf = [CChar](repeating: 0, count: Int(PATH_MAX) + 1)
        let len = Darwin.readlink(linkURL.path, &buf, buf.count - 1)
        #expect(len > 0)
        buf[len] = 0
        let resolved = buf.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
        #expect(resolved == targetB.path)
        #expect(FileManager.default.fileExists(atPath: targetA.path))
    }
}
