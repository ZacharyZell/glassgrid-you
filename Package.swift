// swift-tools-version: 6.0
import Foundation
import PackageDescription

private func resolveSparkleLocalPath() -> String? {
    guard let raw = ProcessInfo.processInfo.environment["GLASSGRID_SPARKLE_LOCAL_PATH"]?
        .trimmingCharacters(in: .whitespacesAndNewlines),
          !raw.isEmpty else {
        return nil
    }
    let expanded = (raw as NSString).expandingTildeInPath
    guard expanded.hasPrefix("/") else {
        return expanded
    }
    let packageRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .standardizedFileURL
        .path
    let standardizedInput = URL(fileURLWithPath: expanded).standardizedFileURL.path
    let rootPrefix = packageRoot.hasSuffix("/") ? packageRoot : packageRoot + "/"
    if standardizedInput.hasPrefix(rootPrefix) {
        return String(standardizedInput.dropFirst(rootPrefix.count))
    }
    return standardizedInput
}

let sparkleLocalPath = resolveSparkleLocalPath()
let sparkleUsesBinaryTarget = sparkleLocalPath?.lowercased().hasSuffix(".xcframework") == true

let packageDependencies: [Package.Dependency] = {
    if let sparkleLocalPath {
        if sparkleUsesBinaryTarget {
            return []
        }
        return [.package(path: sparkleLocalPath)]
    }
    return [.package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0")]
}()

let youTubeMacSparkleDependency: Target.Dependency = {
    if sparkleUsesBinaryTarget {
        return "Sparkle"
    }
    return .product(name: "Sparkle", package: "Sparkle")
}()

var packageTargets: [Target] = [
    .target(
        name: "YouTubeMacCore"
    ),
    .executableTarget(
        name: "YouTubeMac",
        dependencies: [
            "YouTubeMacCore",
            youTubeMacSparkleDependency
        ],
        resources: [
            .copy("Resources/Fonts")
        ]
    ),
    .executableTarget(
        name: "GlassGridCLI",
        dependencies: ["YouTubeMacCore"]
    ),
    .testTarget(
        name: "YouTubeMacCoreTests",
        dependencies: ["YouTubeMacCore"]
    )
]

if let sparkleLocalPath, sparkleUsesBinaryTarget {
    packageTargets.append(
        .binaryTarget(
            name: "Sparkle",
            path: sparkleLocalPath
        )
    )
}

let package = Package(
    name: "GlassGridYou",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "YouTubeMacCore",
            targets: ["YouTubeMacCore"]
        ),
        .executable(
            name: "YouTubeMac",
            targets: ["YouTubeMac"]
        ),
        .executable(
            name: "glassgrid",
            targets: ["GlassGridCLI"]
        )
    ],
    dependencies: packageDependencies,
    targets: packageTargets
)
