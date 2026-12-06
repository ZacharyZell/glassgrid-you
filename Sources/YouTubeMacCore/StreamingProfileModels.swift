import Foundation

/// Pure Foundation accent token for a Streaming Profile badge and window tint.
public enum StreamingProfileAccent: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case crimson
    case blue
    case emerald
    case amber
    case violet
    case teal
    case indigo
    case slate

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .crimson: return "Crimson"
        case .blue: return "Blue"
        case .emerald: return "Emerald"
        case .amber: return "Amber"
        case .violet: return "Violet"
        case .teal: return "Teal"
        case .indigo: return "Indigo"
        case .slate: return "Slate"
        }
    }

    public var hexColor: String {
        switch self {
        case .crimson: return "#D71920"
        case .blue: return "#2563EB"
        case .emerald: return "#059669"
        case .amber: return "#D97706"
        case .violet: return "#7C3AED"
        case .teal: return "#0D9488"
        case .indigo: return "#4F46E5"
        case .slate: return "#475569"
        }
    }
}

/// Isolated streaming account profile mapped to a dedicated `WKWebsiteDataStore` identifier (or `.default()` when `isDefault`).
/// Contains strictly metadata — zero cookies, tokens, or session credentials.
public struct StreamingProfile: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: UUID
    public let name: String
    public let symbolName: String
    public let accent: StreamingProfileAccent
    public let isDefault: Bool
    public let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case symbolName
        case accent
        case isDefault
        case createdAt
    }

    public init(
        id: UUID = UUID(),
        name: String,
        symbolName: String = "person.crop.circle.fill",
        accent: StreamingProfileAccent = .blue,
        isDefault: Bool = false,
        createdAt: Date = Date()
    ) {
        if StreamingProfileCatalog.isAllZeroUUID(id) {
            self.id = isDefault ? StreamingProfileCatalog.defaultProfileID : UUID()
        } else {
            self.id = id
        }
        let cleaned = StreamingProfileCatalog.sanitizeName(name)
        self.name = cleaned.isEmpty ? (isDefault ? "Default" : "Profile") : cleaned
        self.symbolName = StreamingProfileCatalog.sanitizeSymbolName(symbolName)
        self.accent = accent
        self.isDefault = isDefault
        self.createdAt = createdAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let isDefault = try container.decodeIfPresent(Bool.self, forKey: .isDefault) ?? false
        let rawID = try container.decodeIfPresent(UUID.self, forKey: .id)
            ?? (isDefault ? StreamingProfileCatalog.defaultProfileID : UUID())
        let name = try container.decodeIfPresent(String.self, forKey: .name) ?? (isDefault ? "Default" : "Profile")
        let symbolName = try container.decodeIfPresent(String.self, forKey: .symbolName) ?? "person.crop.circle.fill"
        let accent = try container.decodeIfPresent(StreamingProfileAccent.self, forKey: .accent) ?? (isDefault ? .crimson : .blue)
        let createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()

        self.init(
            id: rawID,
            name: name,
            symbolName: symbolName,
            accent: accent,
            isDefault: isDefault,
            createdAt: createdAt
        )
    }
}

/// Pure catalog, UUID safety guards, normalization, lookup, and codec for `StreamingProfile`.
public enum StreamingProfileCatalog {
    public static let maxProfiles = 8
    public static let maxNameLength = 40

    private static let allZeroUUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!

    /// Fixed non-zero UUID representing the built-in Default profile (backed by `WKWebsiteDataStore.default()`).
    public static let defaultProfileID = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!

    public static let defaultProfile = StreamingProfile(
        id: defaultProfileID,
        name: "Default",
        symbolName: "person.crop.circle.fill",
        accent: .crimson,
        isDefault: true,
        createdAt: Date(timeIntervalSince1970: 0)
    )

    public static let allowedSymbolNames: [String] = [
        "person.crop.circle.fill",
        "person.2.fill",
        "tv.fill",
        "sportscourt.fill",
        "gamecontroller.fill",
        "film.fill",
        "star.fill",
        "bolt.fill",
        "flame.fill",
        "sparkles",
        "house.fill",
        "briefcase.fill"
    ]

    private static let allowedSymbolSet: Set<String> = Set(allowedSymbolNames)

    /// Returns `true` for the all-zero UUID, which throws an ObjC exception in `WKWebsiteDataStore(forIdentifier:)`.
    public static func isAllZeroUUID(_ id: UUID) -> Bool {
        id == allZeroUUID
    }

    public static func sanitizeName(_ raw: String) -> String {
        let stripped = AgentSecurity.sanitizeWebText(raw, maxLength: maxNameLength * 2).text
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

    public static func sanitizeSymbolName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return allowedSymbolSet.contains(trimmed) ? trimmed : "person.crop.circle.fill"
    }

    /// Normalizes a profile array: enforces a single Default profile first (fixed `defaultProfileID`),
    /// non-zero unique UUIDs, sanitized names/symbols, case-insensitive name deduplication, and `maxProfiles` (`8`).
    public static func normalize(_ raw: [StreamingProfile]) -> [StreamingProfile] {
        let existingDefault = raw.first { $0.isDefault || $0.id == defaultProfileID }
        let resolvedDefault = StreamingProfile(
            id: defaultProfileID,
            name: existingDefault.map { sanitizeName($0.name).isEmpty ? "Default" : sanitizeName($0.name) } ?? "Default",
            symbolName: existingDefault.map { sanitizeSymbolName($0.symbolName) } ?? defaultProfile.symbolName,
            accent: existingDefault?.accent ?? defaultProfile.accent,
            isDefault: true,
            createdAt: existingDefault?.createdAt ?? defaultProfile.createdAt
        )

        var result: [StreamingProfile] = [resolvedDefault]
        result.reserveCapacity(min(maxProfiles, raw.count + 1))

        var seenIDs: Set<UUID> = [defaultProfileID]
        var seenNames: Set<String> = [resolvedDefault.name.lowercased()]

        for candidate in raw {
            if result.count >= maxProfiles {
                break
            }
            guard !candidate.isDefault,
                  !isAllZeroUUID(candidate.id),
                  candidate.id != defaultProfileID else {
                continue
            }
            let cleanName = sanitizeName(candidate.name)
            guard !cleanName.isEmpty else { continue }
            let nameKey = cleanName.lowercased()
            guard seenIDs.insert(candidate.id).inserted else { continue }
            guard seenNames.insert(nameKey).inserted else {
                seenIDs.remove(candidate.id)
                continue
            }
            result.append(
                StreamingProfile(
                    id: candidate.id,
                    name: cleanName,
                    symbolName: sanitizeSymbolName(candidate.symbolName),
                    accent: candidate.accent,
                    isDefault: false,
                    createdAt: candidate.createdAt
                )
            )
        }

        return result
    }

    /// Resolves `id` inside `profiles`, always mapping `nil`, all-zero UUID, `defaultProfileID`,
    /// or deleted/unknown IDs cleanly back to the Default profile.
    public static func resolve(id: UUID?, in profiles: [StreamingProfile]) -> StreamingProfile {
        let normalized = normalize(profiles)
        let fallback = normalized.first ?? defaultProfile
        guard let id, !isAllZeroUUID(id), id != defaultProfileID else {
            return fallback
        }
        return normalized.first(where: { $0.id == id }) ?? fallback
    }

    /// Finds a profile by exact UUID string, exact case-insensitive name, prefix match, or substring match.
    public static func find(query rawQuery: String, in profiles: [StreamingProfile]) -> StreamingProfile? {
        let normalized = normalize(profiles)
        let trimmed = sanitizeName(rawQuery)
        guard !trimmed.isEmpty else { return nil }

        if let uuid = UUID(uuidString: trimmed) {
            if isAllZeroUUID(uuid) || uuid == defaultProfileID {
                return normalized.first
            }
            if let exactByID = normalized.first(where: { $0.id == uuid }) {
                return exactByID
            }
        }

        let lower = trimmed.lowercased()
        if let exactByName = normalized.first(where: { $0.name.lowercased() == lower }) {
            return exactByName
        }
        if let prefixMatch = normalized.first(where: { $0.name.lowercased().hasPrefix(lower) }) {
            return prefixMatch
        }
        return normalized.first(where: { $0.name.lowercased().contains(lower) })
    }

    public static func encode(_ profiles: [StreamingProfile]) -> Data? {
        let normalized = normalize(profiles)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try? encoder.encode(normalized)
    }

    public static func decode(from data: Data) -> [StreamingProfile] {
        guard !data.isEmpty else { return [defaultProfile] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let decoded = try? decoder.decode([StreamingProfile].self, from: data) else {
            return [defaultProfile]
        }
        return normalize(decoded)
    }
}

extension StreamingProfileCatalog {
    /// Shows the sidebar profile switcher only when two or more profiles are configured.
    public static func shouldShowProfileSwitcher(profiles: [StreamingProfile]) -> Bool {
        profiles.count > 1
    }
}
