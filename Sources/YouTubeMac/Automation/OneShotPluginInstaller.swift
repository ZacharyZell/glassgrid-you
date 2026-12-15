import AppKit
import Darwin
import Foundation
import YouTubeMacCore

/// Fail-closed one-click installer and status inspector for bundled Stream Deck plugin,
/// Raycast Script Pack, and `glassgrid` CLI PATH symlink.
/// Uses POSIX `lstat`, `O_NOFOLLOW`, UID/permission checks, and atomic `rename(2)` updates.
public enum OneShotPluginInstaller {
    public static let bundledStreamDeckVersion = "1.10.0.0"
    public static let bundledRaycastPackVersion = "1.10.0"

    public static var hasBundledStreamDeckPlugin: Bool {
        bundledStreamDeckPackageURL() != nil
    }

    public static var hasBundledRaycastScriptPack: Bool {
        bundledRaycastScriptsDirectoryURL() != nil
    }

    private static let streamDeckBundleID = "com.elgato.StreamDeck"
    private static let raycastBundleID = "com.raycast.macos"

    // MARK: - Bundled Resource Resolution

    public static func bundledStreamDeckPackageURL() -> URL? {
        if let bundled = Bundle.main.resourceURL?
            .appendingPathComponent("Plugins/\(PluginDistributionCatalog.streamDeckPackageName)", isDirectory: false),
           isRegularFileNoFollow(at: bundled) {
            return bundled
        }

        if !Bundle.main.bundlePath.hasSuffix(".app"),
           let root = devWorkspaceRootURL() {
            let devPackage = root.appendingPathComponent("build/plugins/\(PluginDistributionCatalog.streamDeckPackageName)", isDirectory: false)
            if isRegularFileNoFollow(at: devPackage) {
                return devPackage
            }
        }
        return nil
    }

    public static func bundledRaycastScriptsDirectoryURL() -> URL? {
        if let bundled = Bundle.main.resourceURL?
            .appendingPathComponent("Plugins/RaycastScripts", isDirectory: true),
           isDirectoryNoFollow(at: bundled) {
            return bundled
        }

        if !Bundle.main.bundlePath.hasSuffix(".app"),
           let root = devWorkspaceRootURL() {
            let builtDir = root.appendingPathComponent("build/plugins/RaycastScripts", isDirectory: true)
            if isDirectoryNoFollow(at: builtDir) {
                return builtDir
            }
            let extrasDir = root.appendingPathComponent("extras/raycast-glassgrid", isDirectory: true)
            if isDirectoryNoFollow(at: extrasDir) {
                return extrasDir
            }
        }
        return nil
    }

    // MARK: - Elgato Stream Deck

    public static func isStreamDeckAppInstalled() -> Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: streamDeckBundleID) != nil
    }

    public static func streamDeckInstalledBundleURL(homeDirectory: String = NSHomeDirectory()) -> URL {
        URL(fileURLWithPath: homeDirectory)
            .appendingPathComponent(PluginDistributionCatalog.streamDeckInstalledRelativePath, isDirectory: true)
    }

    public static func streamDeckStatus(
        homeDirectory: String = NSHomeDirectory(),
        checkHostApp: Bool = true
    ) -> PluginInstallStatus {
        let sdPluginDir = streamDeckInstalledBundleURL(homeDirectory: homeDirectory)
        var dirStat = stat()
        if lstat(sdPluginDir.path, &dirStat) == 0 {
            if (dirStat.st_mode & S_IFMT) == S_IFLNK || (dirStat.st_mode & S_IFMT) != S_IFDIR {
                return .conflict(
                    path: sdPluginDir.path,
                    detail: "Existing Stream Deck plugin path is a symlink or non-directory. Refused to inspect or overwrite."
                )
            }
        }

        let manifestURL = sdPluginDir.appendingPathComponent("manifest.json", isDirectory: false)
        do {
            if let (data, _) = try AgentSecureFileIO.readFileNoFollow(at: manifestURL, maxBytes: 262_144) {
                if let installedVersion = PluginInstallPlanner.parseStreamDeckManifestVersion(from: data) {
                    if PluginInstallPlanner.compareVersions(installedVersion, bundledStreamDeckVersion) == .orderedAscending {
                        return .updateAvailable(
                            installedVersion: installedVersion,
                            bundledVersion: bundledStreamDeckVersion,
                            path: sdPluginDir.path
                        )
                    }
                    return .installed(version: installedVersion, path: sdPluginDir.path)
                }
                return .updateAvailable(
                    installedVersion: nil,
                    bundledVersion: bundledStreamDeckVersion,
                    path: sdPluginDir.path
                )
            }
        } catch let fileErr as AgentFileIOError {
            if case .symlinkDetected(let path) = fileErr {
                return .conflict(path: path, detail: fileErr.localizedDescription)
            }
            return .error(fileErr.localizedDescription)
        } catch {
            return .error(error.localizedDescription)
        }

        if checkHostApp && !isStreamDeckAppInstalled() {
            return .hostAppNotInstalled(detail: "Elgato Stream Deck app was not found.")
        }
        return .notInstalled
    }

    public static func installStreamDeckPlugin(
        homeDirectory: String = NSHomeDirectory(),
        didAutoEnableAutomation: Bool = false,
        didAutoEnableHTTP: Bool = false
    ) -> PluginInstallOutcome {
        guard let packageURL = bundledStreamDeckPackageURL() else {
            return PluginInstallOutcome(
                kind: .streamDeck,
                succeeded: false,
                message: "Bundled Stream Deck plugin package was not found. Download it from updates.glassgridyou.com.",
                resolvedPath: nil,
                fallbackURL: PluginDistributionCatalog.streamDeckDownloadURL,
                didAutoEnableAutomation: didAutoEnableAutomation,
                didAutoEnableHTTP: didAutoEnableHTTP
            )
        }

        do {
            let stagedURL = try stageStreamDeckPackage(from: packageURL, homeDirectory: homeDirectory)
            if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: streamDeckBundleID) {
                NSWorkspace.shared.open(
                    [stagedURL],
                    withApplicationAt: appURL,
                    configuration: NSWorkspace.OpenConfiguration()
                )
                return PluginInstallOutcome(
                    kind: .streamDeck,
                    succeeded: true,
                    message: "Sent GlassGrid You v\(bundledStreamDeckVersion) plugin to Elgato Stream Deck (auto-connect enabled).",
                    resolvedPath: stagedURL.path,
                    fallbackURL: nil,
                    didAutoEnableAutomation: didAutoEnableAutomation,
                    didAutoEnableHTTP: didAutoEnableHTTP
                )
            }

            NSWorkspace.shared.activateFileViewerSelecting([stagedURL])
            return PluginInstallOutcome(
                kind: .streamDeck,
                succeeded: true,
                message: "Elgato Stream Deck app not detected. Staged and revealed \(PluginDistributionCatalog.streamDeckPackageName) in Finder.",
                resolvedPath: stagedURL.path,
                fallbackURL: PluginDistributionCatalog.streamDeckDownloadURL,
                didAutoEnableAutomation: didAutoEnableAutomation,
                didAutoEnableHTTP: didAutoEnableHTTP
            )
        } catch {
            return PluginInstallOutcome(
                kind: .streamDeck,
                succeeded: false,
                message: "Stream Deck install failed: \(error.localizedDescription)",
                resolvedPath: nil,
                fallbackURL: PluginDistributionCatalog.streamDeckDownloadURL,
                didAutoEnableAutomation: didAutoEnableAutomation,
                didAutoEnableHTTP: didAutoEnableHTTP
            )
        }
    }

    public static func revealStreamDeckPlugin(homeDirectory: String = NSHomeDirectory()) -> PluginInstallOutcome {
        let installedDir = streamDeckInstalledBundleURL(homeDirectory: homeDirectory)
        if isDirectoryNoFollow(at: installedDir) {
            NSWorkspace.shared.activateFileViewerSelecting([installedDir])
            return PluginInstallOutcome(
                kind: .streamDeck,
                succeeded: true,
                message: "Revealed installed Stream Deck plugin in Finder.",
                resolvedPath: installedDir.path
            )
        }

        if let packageURL = bundledStreamDeckPackageURL() {
            if let stagedURL = try? stageStreamDeckPackage(from: packageURL, homeDirectory: homeDirectory) {
                NSWorkspace.shared.activateFileViewerSelecting([stagedURL])
                return PluginInstallOutcome(
                    kind: .streamDeck,
                    succeeded: true,
                    message: "Revealed \(PluginDistributionCatalog.streamDeckPackageName) in Finder.",
                    resolvedPath: stagedURL.path
                )
            }
            NSWorkspace.shared.activateFileViewerSelecting([packageURL])
            return PluginInstallOutcome(
                kind: .streamDeck,
                succeeded: true,
                message: "Revealed bundled Stream Deck plugin package in Finder.",
                resolvedPath: packageURL.path
            )
        }

        return PluginInstallOutcome(
            kind: .streamDeck,
            succeeded: false,
            message: "Stream Deck plugin package was not found locally.",
            fallbackURL: PluginDistributionCatalog.streamDeckDownloadURL
        )
    }

    private static func stageStreamDeckPackage(from packageURL: URL, homeDirectory: String) throws -> URL {
        let appSupportDir = URL(fileURLWithPath: homeDirectory)
            .appendingPathComponent("Library/Application Support/GlassGridYou", isDirectory: true)
        try AgentSecureFileIO.ensurePrivateDirectory(appSupportDir)

        let installersDir = URL(fileURLWithPath: homeDirectory)
            .appendingPathComponent(PluginDistributionCatalog.installersStagingRelativePath, isDirectory: true)
        try AgentSecureFileIO.ensurePrivateDirectory(installersDir)

        let packageData = try readBoundedRegularFile(at: packageURL, maxBytes: 32 * 1024 * 1024)
        let stagedURL = installersDir.appendingPathComponent(PluginDistributionCatalog.streamDeckPackageName, isDirectory: false)
        try AgentSecureFileIO.writeAtomicSecureFile(data: packageData, to: stagedURL, mode: 0o644)
        return stagedURL
    }

    // MARK: - Raycast Script Pack

    public static func raycastScriptsDirectoryURL(homeDirectory: String = NSHomeDirectory()) -> URL {
        URL(fileURLWithPath: homeDirectory)
            .appendingPathComponent(PluginDistributionCatalog.raycastScriptsRelativePath, isDirectory: true)
    }

    public static func raycastPackStatus(homeDirectory: String = NSHomeDirectory()) -> PluginInstallStatus {
        let appSupportDir = URL(fileURLWithPath: homeDirectory)
            .appendingPathComponent("Library/Application Support/GlassGridYou", isDirectory: true)
        var parentStat = stat()
        if lstat(appSupportDir.path, &parentStat) == 0 {
            if (parentStat.st_mode & S_IFMT) == S_IFLNK || (parentStat.st_mode & S_IFMT) != S_IFDIR {
                return .conflict(path: appSupportDir.path, detail: "Refused symlink or non-directory at \(appSupportDir.path).")
            }
            if parentStat.st_uid != getuid() {
                return .conflict(path: appSupportDir.path, detail: "Directory not owned by current user at \(appSupportDir.path).")
            }
        }

        let targetDir = raycastScriptsDirectoryURL(homeDirectory: homeDirectory)
        var targetStat = stat()
        if lstat(targetDir.path, &targetStat) != 0 {
            if errno == ENOENT {
                return .notInstalled
            }
            return .error("Unable to inspect \(targetDir.path) (errno \(errno)).")
        }
        if (targetStat.st_mode & S_IFMT) == S_IFLNK || (targetStat.st_mode & S_IFMT) != S_IFDIR {
            return .conflict(path: targetDir.path, detail: "RaycastScripts path is a symlink or non-directory.")
        }
        if targetStat.st_uid != getuid() {
            return .conflict(path: targetDir.path, detail: "RaycastScripts directory is not owned by the current user.")
        }

        guard let bundledDir = bundledRaycastScriptsDirectoryURL(),
              let bundledFiles = collectRaycastPackFiles(in: bundledDir) else {
            let existingScripts = (try? FileManager.default.contentsOfDirectory(atPath: targetDir.path))?
                .filter { $0.hasSuffix(".sh") } ?? []
            return existingScripts.isEmpty
                ? .notInstalled
                : .installed(version: nil, path: targetDir.path)
        }

        var anyInstalled = false
        var needsUpdate = false

        for srcURL in bundledFiles {
            let fileName = srcURL.lastPathComponent
            let dstURL = targetDir.appendingPathComponent(fileName, isDirectory: false)
            do {
                guard let (installedData, mode) = try AgentSecureFileIO.readFileNoFollow(at: dstURL, maxBytes: 1_048_576) else {
                    needsUpdate = true
                    continue
                }
                anyInstalled = true
                let bundledData = try readBoundedRegularFile(at: srcURL, maxBytes: 1_048_576)
                if installedData != bundledData {
                    needsUpdate = true
                } else if fileName.hasSuffix(".sh") && (mode & 0o111) == 0 {
                    needsUpdate = true
                }
            } catch let fileErr as AgentFileIOError {
                if case .symlinkDetected(let path) = fileErr {
                    return .conflict(path: path, detail: fileErr.localizedDescription)
                }
                if case .wrongOwner(let path) = fileErr {
                    return .conflict(path: path, detail: fileErr.localizedDescription)
                }
                return .error(fileErr.localizedDescription)
            } catch {
                return .error(error.localizedDescription)
            }
        }

        if !anyInstalled {
            return .notInstalled
        }
        if needsUpdate {
            return .updateAvailable(installedVersion: nil, bundledVersion: bundledRaycastPackVersion, path: targetDir.path)
        }
        return .installed(version: bundledRaycastPackVersion, path: targetDir.path)
    }

    public static func installRaycastScriptPack(
        homeDirectory: String = NSHomeDirectory(),
        didAutoEnableAutomation: Bool = false
    ) -> PluginInstallOutcome {
        guard let bundledDir = bundledRaycastScriptsDirectoryURL(),
              let bundledFiles = collectRaycastPackFiles(in: bundledDir),
              !bundledFiles.isEmpty else {
            return PluginInstallOutcome(
                kind: .raycastScripts,
                succeeded: false,
                message: "Bundled Raycast Script Pack was not found.",
                resolvedPath: nil,
                fallbackURL: PluginDistributionCatalog.raycastScriptsDownloadURL,
                didAutoEnableAutomation: didAutoEnableAutomation
            )
        }

        let appSupportDir = URL(fileURLWithPath: homeDirectory)
            .appendingPathComponent("Library/Application Support/GlassGridYou", isDirectory: true)
        let targetDir = raycastScriptsDirectoryURL(homeDirectory: homeDirectory)

        do {
            try AgentSecureFileIO.ensurePrivateDirectory(appSupportDir)
            try ensureSafeDirectory(targetDir, mode: 0o755)

            var scriptCount = 0
            for srcURL in bundledFiles {
                let fileName = srcURL.lastPathComponent
                let dstURL = targetDir.appendingPathComponent(fileName, isDirectory: false)
                let data = try readBoundedRegularFile(at: srcURL, maxBytes: 1_048_576)
                let mode: mode_t = fileName.hasSuffix(".sh") ? 0o755 : 0o644
                try AgentSecureFileIO.writeAtomicSecureFile(data: data, to: dstURL, mode: mode)
                if fileName.hasSuffix(".sh") {
                    scriptCount += 1
                }
            }

            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(targetDir.path, forType: .string)

            NSWorkspace.shared.activateFileViewerSelecting([targetDir])
            if let raycastAppURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: raycastBundleID) {
                NSWorkspace.shared.openApplication(
                    at: raycastAppURL,
                    configuration: NSWorkspace.OpenConfiguration()
                )
            }

            return PluginInstallOutcome(
                kind: .raycastScripts,
                succeeded: true,
                message: "Installed \(scriptCount) Raycast scripts to \(targetDir.path) (folder path copied).",
                resolvedPath: targetDir.path,
                fallbackURL: nil,
                didAutoEnableAutomation: didAutoEnableAutomation
            )
        } catch {
            return PluginInstallOutcome(
                kind: .raycastScripts,
                succeeded: false,
                message: "Raycast Script Pack install failed: \(error.localizedDescription)",
                resolvedPath: nil,
                fallbackURL: PluginDistributionCatalog.raycastScriptsDownloadURL,
                didAutoEnableAutomation: didAutoEnableAutomation
            )
        }
    }

    public static func openRaycastScriptsFolder(homeDirectory: String = NSHomeDirectory()) -> PluginInstallOutcome {
        let targetDir = raycastScriptsDirectoryURL(homeDirectory: homeDirectory)
        guard isDirectoryNoFollow(at: targetDir) else {
            return PluginInstallOutcome(
                kind: .raycastScripts,
                succeeded: false,
                message: "Raycast scripts folder has not been installed yet.",
                resolvedPath: targetDir.path,
                fallbackURL: PluginDistributionCatalog.raycastScriptsDownloadURL
            )
        }
        NSWorkspace.shared.activateFileViewerSelecting([targetDir])
        return PluginInstallOutcome(
            kind: .raycastScripts,
            succeeded: true,
            message: "Opened Raycast scripts folder in Finder.",
            resolvedPath: targetDir.path
        )
    }

    private static func collectRaycastPackFiles(in dirURL: URL) -> [URL]? {
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: dirURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }
        let filtered = entries.filter { url in
            let name = url.lastPathComponent
            guard name.hasSuffix(".sh") || name == "icon.png" || name == "README.md" else {
                return false
            }
            return isRegularFileNoFollow(at: url)
        }
        return filtered.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    // MARK: - Terminal CLI Symlink (`glassgrid`)

    public static func defaultCLICandidateDirectories(homeDirectory: String = NSHomeDirectory()) -> [String] {
        [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            (homeDirectory as NSString).appendingPathComponent(".local/bin")
        ]
    }

    public static func cliSymlinkStatus(
        homeDirectory: String = NSHomeDirectory(),
        targetBinaryPath: String? = nil,
        candidateDirectories: [String]? = nil
    ) -> PluginInstallStatus {
        let expectedBinary = standardizePath(targetBinaryPath ?? MCPClientInstaller.resolvedCLIBinaryPath())
        let dirs = candidateDirectories ?? defaultCLICandidateDirectories(homeDirectory: homeDirectory)
        let inspections = dirs.map { inspectCLICandidate(in: $0, expectedBinaryPath: expectedBinary) }

        if let conflict = inspections.first(where: { if case .conflict = $0 { return true }; return false }),
           case .conflict(let path, let detail) = conflict {
            return .conflict(path: path, detail: detail)
        }
        if let matched = inspections.first(where: { if case .matchesCurrent = $0 { return true }; return false }),
           case .matchesCurrent(let path) = matched {
            return .installed(version: nil, path: path)
        }
        if let outdated = inspections.first(where: { if case .anotherGlassGrid = $0 { return true }; return false }),
           case .anotherGlassGrid(let path) = outdated {
            return .updateAvailable(installedVersion: nil, bundledVersion: GlassGridSyncBundleCodec.currentAppVersion, path: path)
        }
        if let err = inspections.first(where: { if case .error = $0 { return true }; return false }),
           case .error(let detail) = err {
            return .error(detail)
        }
        return .notInstalled
    }

    public static func installCLISymlink(
        homeDirectory: String = NSHomeDirectory(),
        targetBinaryPath: String? = nil,
        candidateDirectories: [String]? = nil,
        environmentPATH: String? = ProcessInfo.processInfo.environment["PATH"]
    ) -> PluginInstallOutcome {
        let expectedBinary = standardizePath(targetBinaryPath ?? MCPClientInstaller.resolvedCLIBinaryPath())
        guard FileManager.default.isExecutableFile(atPath: expectedBinary) else {
            return PluginInstallOutcome(
                kind: .cliSymlink,
                succeeded: false,
                message: "Bundled glassgrid CLI executable was not found at \(expectedBinary)."
            )
        }

        let dirs = candidateDirectories ?? defaultCLICandidateDirectories(homeDirectory: homeDirectory)
        let inspections = dirs.map { inspectCLICandidate(in: $0, expectedBinaryPath: expectedBinary) }

        // Fail closed if ANY candidate path holds a non-symlink file/dir or foreign symlink.
        if let conflict = inspections.first(where: { if case .conflict = $0 { return true }; return false }),
           case .conflict(let path, let detail) = conflict {
            return PluginInstallOutcome(
                kind: .cliSymlink,
                succeeded: false,
                message: detail,
                resolvedPath: path
            )
        }
        if let err = inspections.first(where: { if case .error = $0 { return true }; return false }),
           case .error(let detail) = err {
            return PluginInstallOutcome(
                kind: .cliSymlink,
                succeeded: false,
                message: detail
            )
        }

        if let matched = inspections.first(where: { if case .matchesCurrent = $0 { return true }; return false }),
           case .matchesCurrent(let linkPath) = matched {
            let parentDir = (linkPath as NSString).deletingLastPathComponent
            let message = pathAdvisoryMessage(
                base: "CLI symlink already linked at \(linkPath).",
                directory: parentDir,
                homeDirectory: homeDirectory,
                environmentPATH: environmentPATH
            )
            return PluginInstallOutcome(kind: .cliSymlink, succeeded: true, message: message, resolvedPath: linkPath)
        }

        if let outdated = inspections.first(where: { if case .anotherGlassGrid = $0 { return true }; return false }),
           case .anotherGlassGrid(let linkPath) = outdated {
            let parentDir = (linkPath as NSString).deletingLastPathComponent
            guard isWritableRealDirectory(parentDir) else {
                return PluginInstallOutcome(
                    kind: .cliSymlink,
                    succeeded: false,
                    message: "No write permission to update symlink at \(linkPath).",
                    resolvedPath: linkPath
                )
            }
            do {
                try createOrReplaceSymlinkAtomically(target: expectedBinary, linkPath: linkPath)
                let message = pathAdvisoryMessage(
                    base: "Updated CLI symlink at \(linkPath).",
                    directory: parentDir,
                    homeDirectory: homeDirectory,
                    environmentPATH: environmentPATH
                )
                return PluginInstallOutcome(kind: .cliSymlink, succeeded: true, message: message, resolvedPath: linkPath)
            } catch {
                return PluginInstallOutcome(
                    kind: .cliSymlink,
                    succeeded: false,
                    message: "Failed to update symlink at \(linkPath): \(error.localizedDescription)",
                    resolvedPath: linkPath
                )
            }
        }

        // Neither installed nor outdated: pick first writable existing system bin dir, else user-owned fallback.
        let fallbackDir = dirs.last ?? (homeDirectory as NSString).appendingPathComponent(".local/bin")
        var chosenDir: String?
        for dir in dirs.dropLast() {
            if isWritableRealDirectory(dir) {
                chosenDir = dir
                break
            }
        }
        if chosenDir == nil {
            do {
                try ensureSafeDirectory(URL(fileURLWithPath: fallbackDir, isDirectory: true), mode: 0o755)
                chosenDir = fallbackDir
            } catch {
                return PluginInstallOutcome(
                    kind: .cliSymlink,
                    succeeded: false,
                    message: "Could not prepare \(fallbackDir): \(error.localizedDescription)",
                    resolvedPath: fallbackDir
                )
            }
        }

        guard let targetDir = chosenDir else {
            return PluginInstallOutcome(kind: .cliSymlink, succeeded: false, message: "No writable bin directory found.")
        }
        let linkPath = (targetDir as NSString).appendingPathComponent("glassgrid")
        do {
            try createOrReplaceSymlinkAtomically(target: expectedBinary, linkPath: linkPath)
            let message = pathAdvisoryMessage(
                base: "Linked glassgrid CLI at \(linkPath).",
                directory: targetDir,
                homeDirectory: homeDirectory,
                environmentPATH: environmentPATH
            )
            return PluginInstallOutcome(kind: .cliSymlink, succeeded: true, message: message, resolvedPath: linkPath)
        } catch {
            return PluginInstallOutcome(
                kind: .cliSymlink,
                succeeded: false,
                message: "Failed to create symlink at \(linkPath): \(error.localizedDescription)",
                resolvedPath: linkPath
            )
        }
    }

    public static func removeCLISymlink(
        homeDirectory: String = NSHomeDirectory(),
        targetBinaryPath: String? = nil,
        candidateDirectories: [String]? = nil
    ) -> PluginInstallOutcome {
        let expectedBinary = standardizePath(targetBinaryPath ?? MCPClientInstaller.resolvedCLIBinaryPath())
        let dirs = candidateDirectories ?? defaultCLICandidateDirectories(homeDirectory: homeDirectory)
        var removedPaths: [String] = []
        var conflicts: [String] = []

        for dir in dirs {
            let inspection = inspectCLICandidate(in: dir, expectedBinaryPath: expectedBinary)
            switch inspection {
            case .matchesCurrent(let linkPath), .anotherGlassGrid(let linkPath):
                // Re-verify S_IFLNK right before unlinking.
                var st = stat()
                if lstat(linkPath, &st) == 0, (st.st_mode & S_IFMT) == S_IFLNK {
                    if Darwin.unlink(linkPath) == 0 {
                        removedPaths.append(linkPath)
                    } else {
                        conflicts.append("Failed to remove \(linkPath) (errno \(errno)).")
                    }
                }
            case .conflict(let path, let detail):
                conflicts.append("\(path): \(detail)")
            case .error(let detail):
                conflicts.append(detail)
            case .absent:
                break
            }
        }

        if !removedPaths.isEmpty {
            return PluginInstallOutcome(
                kind: .cliSymlink,
                succeeded: true,
                message: "Removed glassgrid CLI symlink from \(removedPaths.joined(separator: ", ")).",
                resolvedPath: removedPaths.first
            )
        }
        if !conflicts.isEmpty {
            return PluginInstallOutcome(
                kind: .cliSymlink,
                succeeded: false,
                message: conflicts.joined(separator: " ")
            )
        }
        return PluginInstallOutcome(
            kind: .cliSymlink,
            succeeded: true,
            message: "No glassgrid CLI symlink was present."
        )
    }

    private enum CLICandidateInspection {
        case absent
        case matchesCurrent(String)
        case anotherGlassGrid(String)
        case conflict(String, String)
        case error(String)
    }

    private static func inspectCLICandidate(in directory: String, expectedBinaryPath: String) -> CLICandidateInspection {
        let linkPath = (directory as NSString).appendingPathComponent("glassgrid")
        var st = stat()
        if lstat(linkPath, &st) != 0 {
            if errno == ENOENT || errno == ENOTDIR {
                return .absent
            }
            return .error("Cannot inspect \(linkPath) (errno \(errno)).")
        }

        guard (st.st_mode & S_IFMT) == S_IFLNK else {
            return .conflict(
                linkPath,
                "Existing non-symlink file or directory at \(linkPath). Refused to overwrite."
            )
        }

        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX) + 1)
        let len = Darwin.readlink(linkPath, &buffer, buffer.count - 1)
        guard len >= 0 else {
            return .error("Failed to read symlink target at \(linkPath) (errno \(errno)).")
        }
        buffer[len] = 0
        let rawTarget = buffer.withUnsafeBufferPointer { ptr -> String in
            guard let base = ptr.baseAddress else { return "" }
            return String(cString: base)
        }
        let resolvedTarget: String
        if rawTarget.hasPrefix("/") {
            resolvedTarget = standardizePath(rawTarget)
        } else {
            let combined = (directory as NSString).appendingPathComponent(rawTarget)
            resolvedTarget = standardizePath(combined)
        }

        if resolvedTarget == expectedBinaryPath {
            return .matchesCurrent(linkPath)
        }
        if resolvedTarget.hasSuffix("/Contents/MacOS/glassgrid") {
            return .anotherGlassGrid(linkPath)
        }
        return .conflict(
            linkPath,
            "Existing symlink at \(linkPath) points to another program (\(resolvedTarget)). Refused to overwrite."
        )
    }

    private static func createOrReplaceSymlinkAtomically(target: String, linkPath: String) throws {
        let url = URL(fileURLWithPath: linkPath)
        let parent = url.deletingLastPathComponent()
        let tmpPath = parent.appendingPathComponent(".\(url.lastPathComponent).tmp-\(UUID().uuidString)").path
        guard Darwin.symlink(target, tmpPath) == 0 else {
            throw AgentFileIOError.writeFailed(tmpPath, errno)
        }
        if Darwin.rename(tmpPath, linkPath) != 0 {
            let err = errno
            _ = Darwin.unlink(tmpPath)
            throw AgentFileIOError.renameFailed(linkPath, err)
        }
    }

    private static func pathAdvisoryMessage(
        base: String,
        directory: String,
        homeDirectory: String,
        environmentPATH: String?
    ) -> String {
        if PluginInstallPlanner.isDirectoryInPATH(directory, environmentPATH: environmentPATH) {
            return base
        }
        let localBin = standardizePath((homeDirectory as NSString).appendingPathComponent(".local/bin"))
        if standardizePath(directory) == localBin {
            return "\(base) Add to ~/.zshrc: export PATH=\"$HOME/.local/bin:$PATH\""
        }
        return "\(base) Add \(directory) to your PATH to run glassgrid directly."
    }

    // MARK: - POSIX & Workspace Helpers

    private static func ensureSafeDirectory(_ dirURL: URL, mode: mode_t) throws {
        let path = dirURL.path
        var st = stat()
        if lstat(path, &st) == 0 {
            if (st.st_mode & S_IFMT) == S_IFLNK || (st.st_mode & S_IFMT) != S_IFDIR {
                throw AgentFileIOError.symlinkDetected(path)
            }
            if st.st_uid != getuid() {
                throw AgentFileIOError.wrongOwner(path)
            }
            if (st.st_mode & 0o777) != mode {
                guard chmod(path, mode) == 0 else {
                    throw AgentFileIOError.unsafeDirectoryPermissions(path)
                }
            }
            return
        }

        try FileManager.default.createDirectory(
            at: dirURL,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: NSNumber(value: mode)]
        )
        guard lstat(path, &st) == 0,
              (st.st_mode & S_IFMT) != S_IFLNK,
              (st.st_mode & S_IFMT) == S_IFDIR else {
            throw AgentFileIOError.symlinkDetected(path)
        }
        guard st.st_uid == getuid() else {
            throw AgentFileIOError.wrongOwner(path)
        }
        if (st.st_mode & 0o777) != mode {
            guard chmod(path, mode) == 0 else {
                throw AgentFileIOError.unsafeDirectoryPermissions(path)
            }
        }
    }

    private static func isWritableRealDirectory(_ path: String) -> Bool {
        var st = stat()
        guard lstat(path, &st) == 0 else { return false }
        guard (st.st_mode & S_IFMT) == S_IFDIR else { return false }
        return Darwin.access(path, W_OK | X_OK) == 0
    }

    private static func isRegularFileNoFollow(at url: URL) -> Bool {
        var st = stat()
        guard lstat(url.path, &st) == 0 else { return false }
        return (st.st_mode & S_IFMT) == S_IFREG
    }

    private static func isDirectoryNoFollow(at url: URL) -> Bool {
        var st = stat()
        guard lstat(url.path, &st) == 0 else { return false }
        return (st.st_mode & S_IFMT) == S_IFDIR
    }

    private static func readBoundedRegularFile(at url: URL, maxBytes: Int) throws -> Data {
        let path = url.path
        var lst = stat()
        guard lstat(path, &lst) == 0 else {
            throw AgentFileIOError.openFailed(path, errno)
        }
        if (lst.st_mode & S_IFMT) == S_IFLNK || (lst.st_mode & S_IFMT) != S_IFREG {
            throw AgentFileIOError.symlinkDetected(path)
        }
        let fd = Darwin.open(path, O_RDONLY | O_NOFOLLOW)
        guard fd >= 0 else {
            throw AgentFileIOError.openFailed(path, errno)
        }
        defer { Darwin.close(fd) }

        var fst = stat()
        guard fstat(fd, &fst) == 0 else {
            throw AgentFileIOError.openFailed(path, errno)
        }
        if (fst.st_mode & S_IFMT) != S_IFREG {
            throw AgentFileIOError.symlinkDetected(path)
        }
        if fst.st_size > Int64(maxBytes) {
            throw AgentFileIOError.fileTooLarge(path)
        }

        var data = Data()
        var buf = [UInt8](repeating: 0, count: 16_384)
        while true {
            let n = Darwin.read(fd, &buf, buf.count)
            if n < 0 {
                if errno == EINTR { continue }
                throw AgentFileIOError.openFailed(path, errno)
            }
            if n == 0 { break }
            if data.count + n > maxBytes {
                throw AgentFileIOError.fileTooLarge(path)
            }
            data.append(buf, count: n)
        }
        return data
    }

    private static func standardizePath(_ path: String) -> String {
        URL(fileURLWithPath: (path as NSString).expandingTildeInPath).standardizedFileURL.path
    }

    private static func devWorkspaceRootURL() -> URL? {
        var dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        for _ in 0..<6 {
            let packageSwift = dir.appendingPathComponent("Package.swift", isDirectory: false)
            if FileManager.default.fileExists(atPath: packageSwift.path) {
                return dir
            }
            let parent = dir.deletingLastPathComponent()
            if parent.path == dir.path { break }
            dir = parent
        }
        return nil
    }
}
