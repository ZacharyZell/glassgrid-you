import CoreGraphics
import Foundation

/// Normalized `[0...1]` window frame relative to a display's `visibleFrame`, invariant across display scaling and multi-monitor origins.
public struct WorkspaceNormalizedRect: Equatable, Hashable, Codable, Sendable {
    public static let minExtent: CGFloat = 0.15
    public static let defaultCentered = WorkspaceNormalizedRect(x: 0.10, y: 0.10, width: 0.80, height: 0.80)

    public let x: CGFloat
    public let y: CGFloat
    public let width: CGFloat
    public let height: CGFloat

    enum CodingKeys: String, CodingKey {
        case x
        case y
        case width
        case height
    }

    public init(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        let clampedW: CGFloat = width.isFinite ? min(max(width, Self.minExtent), 1.0) : 0.80
        let clampedH: CGFloat = height.isFinite ? min(max(height, Self.minExtent), 1.0) : 0.80
        let clampedX: CGFloat = x.isFinite ? min(max(x, 0.0), 1.0 - clampedW) : ((1.0 - clampedW) / 2.0)
        let clampedY: CGFloat = y.isFinite ? min(max(y, 0.0), 1.0 - clampedH) : ((1.0 - clampedH) / 2.0)

        self.x = clampedX
        self.y = clampedY
        self.width = clampedW
        self.height = clampedH
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawX = try container.decodeIfPresent(CGFloat.self, forKey: .x) ?? 0.10
        let rawY = try container.decodeIfPresent(CGFloat.self, forKey: .y) ?? 0.10
        let rawWidth = try container.decodeIfPresent(CGFloat.self, forKey: .width) ?? 0.80
        let rawHeight = try container.decodeIfPresent(CGFloat.self, forKey: .height) ?? 0.80
        self.init(x: rawX, y: rawY, width: rawWidth, height: rawHeight)
    }

    /// Computes a clamped normalized rect for `windowFrame` inside `displayVisibleFrame`, supporting negative monitor origins.
    public static func from(windowFrame: CGRect, in displayVisibleFrame: CGRect) -> WorkspaceNormalizedRect {
        guard displayVisibleFrame.minX.isFinite,
              displayVisibleFrame.minY.isFinite,
              displayVisibleFrame.width.isFinite,
              displayVisibleFrame.height.isFinite,
              displayVisibleFrame.width > 0,
              displayVisibleFrame.height > 0,
              windowFrame.minX.isFinite,
              windowFrame.minY.isFinite,
              windowFrame.width.isFinite,
              windowFrame.height.isFinite,
              windowFrame.width > 0,
              windowFrame.height > 0 else {
            return .defaultCentered
        }

        let normX = (windowFrame.minX - displayVisibleFrame.minX) / displayVisibleFrame.width
        let normY = (windowFrame.minY - displayVisibleFrame.minY) / displayVisibleFrame.height
        let normW = windowFrame.width / displayVisibleFrame.width
        let normH = windowFrame.height / displayVisibleFrame.height
        return WorkspaceNormalizedRect(x: normX, y: normY, width: normW, height: normH)
    }

    /// Resolves an integral window frame inside `displayVisibleFrame`, enforcing GlassGrid You's minimum window dimensions (`780×520`) bounded to the display.
    public func resolvedFrame(in displayVisibleFrame: CGRect) -> CGRect {
        guard displayVisibleFrame.minX.isFinite,
              displayVisibleFrame.minY.isFinite,
              displayVisibleFrame.width.isFinite,
              displayVisibleFrame.height.isFinite,
              displayVisibleFrame.width > 0,
              displayVisibleFrame.height > 0 else {
            return .zero
        }

        let minWidth = min(780.0, displayVisibleFrame.width)
        let minHeight = min(520.0, displayVisibleFrame.height)
        let targetWidth = min(max(width * displayVisibleFrame.width, minWidth), displayVisibleFrame.width)
        let targetHeight = min(max(height * displayVisibleFrame.height, minHeight), displayVisibleFrame.height)

        let rawX = displayVisibleFrame.minX + (x * displayVisibleFrame.width)
        let rawY = displayVisibleFrame.minY + (y * displayVisibleFrame.height)
        let clampedX = min(max(rawX, displayVisibleFrame.minX), displayVisibleFrame.maxX - targetWidth)
        let clampedY = min(max(rawY, displayVisibleFrame.minY), displayVisibleFrame.maxY - targetHeight)

        return CGRect(x: clampedX, y: clampedY, width: targetWidth, height: targetHeight).integral
    }
}

/// Snapshot of a single GlassGrid You window, its target display metadata, and its active stream/Multiview configuration.
public struct WorkspaceWindowSnapshot: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: UUID
    public let displayID: UInt32
    public let displayName: String
    public let displayIndex: Int
    public let isPrimaryDisplay: Bool
    public let normalizedFrame: WorkspaceNormalizedRect
    public let maximizeOnDisplay: Bool
    public let urlStrings: [String]
    public let isMultiview: Bool
    public let layoutMode: MultiviewLayoutMode
    public let splitRatios: MultiviewSplitRatios?
    public let activeAudioSlot: Int?
    public let profileID: UUID?

    enum CodingKeys: String, CodingKey {
        case id
        case displayID
        case displayName
        case displayIndex
        case isPrimaryDisplay
        case normalizedFrame
        case maximizeOnDisplay
        case urlStrings
        case isMultiview
        case layoutMode
        case splitRatios
        case activeAudioSlot
        case profileID
    }

    public init(
        id: UUID = UUID(),
        displayID: UInt32 = 0,
        displayName: String = "",
        displayIndex: Int = 0,
        isPrimaryDisplay: Bool = false,
        normalizedFrame: WorkspaceNormalizedRect = .defaultCentered,
        maximizeOnDisplay: Bool = false,
        urlStrings: [String],
        isMultiview: Bool = false,
        layoutMode: MultiviewLayoutMode = .auto,
        splitRatios: MultiviewSplitRatios? = nil,
        activeAudioSlot: Int? = nil,
        profileID: UUID? = nil
    ) {
        self.id = id
        self.displayID = displayID
        self.displayName = displayName
        self.displayIndex = max(0, displayIndex)
        self.isPrimaryDisplay = isPrimaryDisplay
        self.normalizedFrame = normalizedFrame
        self.maximizeOnDisplay = maximizeOnDisplay
        self.urlStrings = Array(urlStrings.prefix(WindowWorkspaceCodec.maxURLsPerWindow))
        self.isMultiview = isMultiview
        self.layoutMode = layoutMode
        self.splitRatios = splitRatios.map {
            MultiviewSplitRatios(
                columnRatio: $0.columnRatio,
                rowRatio: $0.rowRatio,
                spotlightRatio: $0.spotlightRatio,
                stackedWeights: $0.stackedWeights
            )
        }
        self.activeAudioSlot = activeAudioSlot.map { min(max($0, 0), 3) }
        self.profileID = profileID.flatMap { StreamingProfileCatalog.isAllZeroUUID($0) ? nil : $0 }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        let displayID = try container.decodeIfPresent(UInt32.self, forKey: .displayID) ?? 0
        let displayName = try container.decodeIfPresent(String.self, forKey: .displayName) ?? ""
        let displayIndex = try container.decodeIfPresent(Int.self, forKey: .displayIndex) ?? 0
        let isPrimaryDisplay = try container.decodeIfPresent(Bool.self, forKey: .isPrimaryDisplay) ?? false
        let normalizedFrame = try container.decodeIfPresent(WorkspaceNormalizedRect.self, forKey: .normalizedFrame) ?? .defaultCentered
        let maximizeOnDisplay = try container.decodeIfPresent(Bool.self, forKey: .maximizeOnDisplay) ?? false
        let urlStrings = try container.decodeIfPresent([String].self, forKey: .urlStrings) ?? []
        let isMultiview = try container.decodeIfPresent(Bool.self, forKey: .isMultiview) ?? false
        let layoutMode = try container.decodeIfPresent(MultiviewLayoutMode.self, forKey: .layoutMode) ?? .auto
        let splitRatios = try container.decodeIfPresent(MultiviewSplitRatios.self, forKey: .splitRatios)
        let activeAudioSlot = try container.decodeIfPresent(Int.self, forKey: .activeAudioSlot)
        let profileID = try container.decodeIfPresent(UUID.self, forKey: .profileID)

        self.init(
            id: id,
            displayID: displayID,
            displayName: displayName,
            displayIndex: displayIndex,
            isPrimaryDisplay: isPrimaryDisplay,
            normalizedFrame: normalizedFrame,
            maximizeOnDisplay: maximizeOnDisplay,
            urlStrings: urlStrings,
            isMultiview: isMultiview,
            layoutMode: layoutMode,
            splitRatios: splitRatios,
            activeAudioSlot: activeAudioSlot,
            profileID: profileID
        )
    }
}

/// Named multi-display "Sports Wall" workspace storing 1–8 window snapshots for one-click cross-monitor restoration.
public struct WindowWorkspace: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: UUID
    public let name: String
    public let createdAt: Date
    public let updatedAt: Date
    public let windows: [WorkspaceWindowSnapshot]

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case createdAt
        case updatedAt
        case windows
    }

    public init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        windows: [WorkspaceWindowSnapshot]
    ) {
        self.id = id
        self.name = WindowWorkspaceCodec.sanitizeName(name)
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.windows = Array(windows.prefix(WindowWorkspaceCodec.maxWindowsPerWorkspace))
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        let name = try container.decode(String.self, forKey: .name)
        let createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        let updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt
        let windows = try container.decodeIfPresent([WorkspaceWindowSnapshot].self, forKey: .windows) ?? []
        self.init(id: id, name: name, createdAt: createdAt, updatedAt: updatedAt, windows: windows)
    }

    public func renamed(to newName: String, updatedAt: Date = Date()) -> WindowWorkspace {
        WindowWorkspace(
            id: id,
            name: newName,
            createdAt: createdAt,
            updatedAt: updatedAt,
            windows: windows
        )
    }
}

/// Resolved target display and window frame computed by `WorkspaceDisplayMatcher`.
public struct WorkspaceWindowPlacement: Equatable, Sendable {
    public let snapshot: WorkspaceWindowSnapshot
    public let targetDisplay: ConnectedDisplayDescriptor
    public let targetFrame: CGRect
    public let usedFallbackDisplay: Bool

    public init(
        snapshot: WorkspaceWindowSnapshot,
        targetDisplay: ConnectedDisplayDescriptor,
        targetFrame: CGRect,
        usedFallbackDisplay: Bool
    ) {
        self.snapshot = snapshot
        self.targetDisplay = targetDisplay
        self.targetFrame = targetFrame
        self.usedFallbackDisplay = usedFallbackDisplay
    }
}

/// Pure multi-display matcher resolving saved workspace windows onto currently connected displays with safe collision cascading.
public enum WorkspaceDisplayMatcher {
    private static let collisionThresholdPoints: CGFloat = 16.0
    private static let cascadeOffsetPoints: CGFloat = 28.0

    public static func resolvePlacements(
        for workspace: WindowWorkspace,
        displays: [ConnectedDisplayDescriptor]
    ) -> [WorkspaceWindowPlacement] {
        guard !displays.isEmpty else { return [] }

        let primaryFallback = displays.first(where: { $0.isPrimary }) ?? displays[0]
        var placedFramesByDisplayID: [UInt32: [CGRect]] = [:]
        var placements: [WorkspaceWindowPlacement] = []
        placements.reserveCapacity(min(workspace.windows.count, WindowWorkspaceCodec.maxWindowsPerWorkspace))

        for snapshot in workspace.windows.prefix(WindowWorkspaceCodec.maxWindowsPerWorkspace) {
            let (targetDisplay, usedFallback) = matchDisplay(
                for: snapshot,
                displays: displays,
                primaryFallback: primaryFallback
            )

            let visible = targetDisplay.visibleFrame
            let baseFrame: CGRect
            if snapshot.maximizeOnDisplay, visible.width > 0, visible.height > 0 {
                baseFrame = visible.integral
            } else {
                baseFrame = snapshot.normalizedFrame.resolvedFrame(in: visible)
            }

            var resolvedFrame = baseFrame
            let existingFrames = placedFramesByDisplayID[targetDisplay.id] ?? []

            if usedFallback && hasFrameCollision(resolvedFrame, against: existingFrames) {
                var step = 1
                let maxSteps = WindowWorkspaceCodec.maxWindowsPerWorkspace
                while step <= maxSteps {
                    let candidate = cascadedFrame(
                        from: baseFrame,
                        in: visible,
                        step: step
                    )
                    resolvedFrame = candidate
                    if !hasFrameCollision(candidate, against: existingFrames) {
                        break
                    }
                    step += 1
                }
            }

            placedFramesByDisplayID[targetDisplay.id, default: []].append(resolvedFrame)
            placements.append(
                WorkspaceWindowPlacement(
                    snapshot: snapshot,
                    targetDisplay: targetDisplay,
                    targetFrame: resolvedFrame,
                    usedFallbackDisplay: usedFallback
                )
            )
        }

        return placements
    }

    private static func matchDisplay(
        for snapshot: WorkspaceWindowSnapshot,
        displays: [ConnectedDisplayDescriptor],
        primaryFallback: ConnectedDisplayDescriptor
    ) -> (display: ConnectedDisplayDescriptor, usedFallback: Bool) {
        if snapshot.displayID != 0,
           let byID = displays.first(where: { $0.id == snapshot.displayID }) {
            return (byID, false)
        }

        let trimmedName = snapshot.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedName.isEmpty,
           let byName = displays.first(where: {
               $0.name.trimmingCharacters(in: .whitespacesAndNewlines)
                   .caseInsensitiveCompare(trimmedName) == .orderedSame
           }) {
            return (byName, false)
        }

        if displays.indices.contains(snapshot.displayIndex) {
            return (displays[snapshot.displayIndex], true)
        }

        return (primaryFallback, true)
    }

    private static func hasFrameCollision(_ candidate: CGRect, against existing: [CGRect]) -> Bool {
        existing.contains { prior in
            abs(prior.minX - candidate.minX) <= collisionThresholdPoints
                && abs(prior.minY - candidate.minY) <= collisionThresholdPoints
        }
    }

    private static func cascadedFrame(
        from baseFrame: CGRect,
        in visibleFrame: CGRect,
        step: Int
    ) -> CGRect {
        guard visibleFrame.width > 0, visibleFrame.height > 0 else {
            return baseFrame
        }

        let delta = cascadeOffsetPoints * CGFloat(step)
        let minWidth = min(780.0, visibleFrame.width)
        let minHeight = min(520.0, visibleFrame.height)

        let maxAllowedOffsetX = max(0, visibleFrame.width - minWidth)
        let maxAllowedOffsetY = max(0, visibleFrame.height - minHeight)
        let appliedX = min(delta, maxAllowedOffsetX)
        let appliedY = min(delta, maxAllowedOffsetY)

        let targetWidth = (baseFrame.minX + appliedX + baseFrame.width > visibleFrame.maxX)
            ? max(minWidth, visibleFrame.maxX - (baseFrame.minX + appliedX))
            : baseFrame.width
        let targetHeight = (baseFrame.maxY - appliedY - baseFrame.height < visibleFrame.minY)
            ? max(minHeight, (baseFrame.maxY - appliedY) - visibleFrame.minY)
            : baseFrame.height

        let rawX = baseFrame.minX + appliedX
        let rawY = baseFrame.maxY - appliedY - targetHeight

        let clampedX = min(max(rawX, visibleFrame.minX), visibleFrame.maxX - targetWidth)
        let clampedY = min(max(rawY, visibleFrame.minY), visibleFrame.maxY - targetHeight)

        return CGRect(x: clampedX, y: clampedY, width: targetWidth, height: targetHeight).integral
    }
}

/// Bounded JSON codec and security sanitizer for persisted `WindowWorkspace` collections.
public enum WindowWorkspaceCodec {
    public static let maxWorkspaces = 16
    public static let maxWindowsPerWorkspace = 8
    public static let maxURLsPerWindow = 4
    public static let maxNameLength = 80

    public static func sanitizeName(_ raw: String) -> String {
        let stripped = AgentSecurity.sanitizeWebText(raw, maxLength: maxNameLength * 4).text
        let collapsed = stripped
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard collapsed.count > maxNameLength else {
            return collapsed
        }
        let endIdx = collapsed.index(collapsed.startIndex, offsetBy: maxNameLength)
        return String(collapsed[..<endIdx]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func validatedURLStrings(
        _ raw: [String],
        tier: AgentPermissionLevel = .fullControl
    ) -> [String] {
        var validated: [String] = []
        validated.reserveCapacity(min(raw.count, maxURLsPerWindow))
        for item in raw {
            if case .success(let url) = AgentSecurity.validateURL(item, tier: tier) {
                validated.append(url.absoluteString)
                if validated.count >= maxURLsPerWindow {
                    break
                }
            }
        }
        return validated
    }

    public static func encodeWorkspaces(_ workspaces: [WindowWorkspace]) -> Data? {
        let bounded = workspaces.prefix(maxWorkspaces).map { workspace in
            let safeName = sanitizeName(workspace.name)
            let finalName = safeName.isEmpty ? "Workspace" : safeName
            let safeWindows = workspace.windows.prefix(maxWindowsPerWorkspace).map { win in
                WorkspaceWindowSnapshot(
                    id: win.id,
                    displayID: win.displayID,
                    displayName: sanitizeName(win.displayName),
                    displayIndex: win.displayIndex,
                    isPrimaryDisplay: win.isPrimaryDisplay,
                    normalizedFrame: win.normalizedFrame,
                    maximizeOnDisplay: win.maximizeOnDisplay,
                    urlStrings: Array(win.urlStrings.prefix(maxURLsPerWindow)),
                    isMultiview: win.isMultiview,
                    layoutMode: win.layoutMode,
                    splitRatios: win.splitRatios,
                    activeAudioSlot: win.activeAudioSlot,
                    profileID: win.profileID
                )
            }
            return WindowWorkspace(
                id: workspace.id,
                name: finalName,
                createdAt: workspace.createdAt,
                updatedAt: workspace.updatedAt,
                windows: safeWindows
            )
        }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try? encoder.encode(Array(bounded))
    }

    public static func decodeWorkspaces(
        from data: Data,
        tier: AgentPermissionLevel = .fullControl
    ) -> [WindowWorkspace] {
        guard !data.isEmpty else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let decoded = try? decoder.decode([WindowWorkspace].self, from: data) else {
            return []
        }

        var sanitized: [WindowWorkspace] = []
        sanitized.reserveCapacity(min(decoded.count, maxWorkspaces))

        for workspace in decoded.prefix(maxWorkspaces) {
            let safeName = sanitizeName(workspace.name)
            let finalName = safeName.isEmpty ? "Workspace" : safeName

            var validWindows: [WorkspaceWindowSnapshot] = []
            validWindows.reserveCapacity(min(workspace.windows.count, maxWindowsPerWorkspace))

            for window in workspace.windows.prefix(maxWindowsPerWorkspace) {
                let validURLs = validatedURLStrings(window.urlStrings, tier: tier)
                guard !validURLs.isEmpty else { continue }

                let safeAudioSlot = window.activeAudioSlot.flatMap { slot -> Int? in
                    let clamped = min(max(slot, 0), maxURLsPerWindow - 1)
                    return clamped < validURLs.count ? clamped : nil
                }

                validWindows.append(
                    WorkspaceWindowSnapshot(
                        id: window.id,
                        displayID: window.displayID,
                        displayName: sanitizeName(window.displayName),
                        displayIndex: window.displayIndex,
                        isPrimaryDisplay: window.isPrimaryDisplay,
                        normalizedFrame: window.normalizedFrame,
                        maximizeOnDisplay: window.maximizeOnDisplay,
                        urlStrings: validURLs,
                        isMultiview: window.isMultiview && validURLs.count >= 2,
                        layoutMode: window.layoutMode,
                        splitRatios: window.splitRatios,
                        activeAudioSlot: safeAudioSlot,
                        profileID: window.profileID
                    )
                )
            }

            guard !validWindows.isEmpty else { continue }
            sanitized.append(
                WindowWorkspace(
                    id: workspace.id,
                    name: finalName,
                    createdAt: workspace.createdAt,
                    updatedAt: workspace.updatedAt,
                    windows: validWindows
                )
            )
        }

        return sanitized
    }
}
