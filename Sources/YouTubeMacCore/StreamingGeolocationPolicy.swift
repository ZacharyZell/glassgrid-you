import Darwin
import Foundation

/// Mirrors macOS `CLLocationManager` authorization status without importing `CoreLocation` into `YouTubeMacCore`.
public enum StreamingLocationAuthStatus: String, Codable, Sendable, CaseIterable {
    case notDetermined
    case authorized
    case denied
    case restricted

    public var displayLabel: String {
        switch self {
        case .notDetermined:
            return "Not Determined"
        case .authorized:
            return "Authorized"
        case .denied:
            return "Denied"
        case .restricted:
            return "Restricted"
        }
    }

    public var isGranted: Bool {
        self == .authorized
    }
}

/// Decision returned by `StreamingGeolocationPolicy` before any OS Location Services prompt or coordinate fix occurs.
public enum StreamingGeolocationDecision: Equatable, Sendable {
    case allow(originHost: String)
    case denyDisabled
    case denyInsecureScheme
    case denySubframe
    case denyUntrustedHost

    public var isAllowed: Bool {
        if case .allow = self {
            return true
        }
        return false
    }
}

/// Strict zero-spoofing allowlist & origin policy for forwarding real macOS Location Services to trusted live TV
/// and regional sports streaming origins (such as `tv.youtube.com`).
public enum StreamingGeolocationPolicy {
    public static let maxRequestID = 1_000_000

    /// Trusted allowlisted live TV / sports broadcast root domains.
    public static let trustedRootDomains: [String] = [
        "tv.youtube.com",
        "youtube.com",
        "fubo.tv",
        "sling.com",
        "espn.com",
        "nfl.com",
        "mlb.com",
        "nba.com",
        "peacocktv.com",
        "paramountplus.com",
        "hulu.com",
        "hbomax.com",
        "max.com",
        "primevideo.com",
        "amazon.com"
    ]

    private static let blockedAuthSubdomainLabels: Set<String> = [
        "accounts",
        "account",
        "idmsa",
        "auth",
        "login",
        "signin",
        "sign-in",
        "sso",
        "identity",
        "id",
        "ids",
        "passport",
        "oauth",
        "myaccount",
        "consent",
        "passwords",
        "register"
    ]

    /// Evaluates whether a page URL is eligible to request genuine OS Location Services.
    public static func evaluate(
        urlString: String?,
        isMainFrame: Bool,
        isLocationFeatureEnabled: Bool
    ) -> StreamingGeolocationDecision {
        guard isLocationFeatureEnabled else {
            return .denyDisabled
        }
        guard isMainFrame else {
            return .denySubframe
        }
        guard let raw = urlString?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty,
              let url = URL(string: raw),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = components.scheme?.lowercased(),
              scheme == "https" else {
            return .denyInsecureScheme
        }
        if components.user != nil || components.password != nil || url.user != nil || url.password != nil {
            return .denyUntrustedHost
        }
        return evaluateOriginHost(components.host)
    }

    /// Convenience origin check using raw scheme & host (for `WKSecurityOrigin` and unit tests).
    public static func isAllowedOrigin(
        scheme: String?,
        host: String?,
        isMainFrame: Bool,
        isLocationFeatureEnabled: Bool
    ) -> Bool {
        evaluate(
            scheme: scheme,
            host: host,
            isMainFrame: isMainFrame,
            isLocationFeatureEnabled: isLocationFeatureEnabled
        ).isAllowed
    }

    /// Evaluates raw scheme and host components against the strict geolocation policy.
    public static func evaluate(
        scheme: String?,
        host: String?,
        isMainFrame: Bool,
        isLocationFeatureEnabled: Bool
    ) -> StreamingGeolocationDecision {
        guard isLocationFeatureEnabled else {
            return .denyDisabled
        }
        guard isMainFrame else {
            return .denySubframe
        }
        guard let normalizedScheme = scheme?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              normalizedScheme == "https" else {
            return .denyInsecureScheme
        }
        return evaluateOriginHost(host)
    }

    /// Validates a JS bridge `requestId`, strictly accepting integers in `1...1_000_000` and rejecting booleans/floats/strings.
    public static func validatedRequestID(_ raw: Any?) -> Int? {
        guard let raw, type(of: raw) != Bool.self else {
            return nil
        }
        if let number = raw as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return nil
            }
            let doubleValue = number.doubleValue
            guard doubleValue.isFinite,
                  floor(doubleValue) == doubleValue,
                  doubleValue >= 1.0,
                  doubleValue <= Double(maxRequestID) else {
                return nil
            }
            return Int(doubleValue)
        }
        if let intValue = raw as? Int,
           (1...maxRequestID).contains(intValue) {
            return intValue
        }
        return nil
    }

    private static func evaluateOriginHost(_ rawHost: String?) -> StreamingGeolocationDecision {
        guard let rawHost else {
            return .denyUntrustedHost
        }
        let trimmed = rawHost.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty,
              !trimmed.hasPrefix("."),
              !trimmed.hasPrefix("["),
              !trimmed.hasSuffix("]") else {
            return .denyUntrustedHost
        }

        let normalized = normalizeDomain(trimmed)
        guard !normalized.isEmpty else {
            return .denyUntrustedHost
        }

        // Reject IPv4 and IPv6 literals.
        var ipv4 = in_addr()
        var ipv6 = in6_addr()
        if inet_pton(AF_INET, normalized, &ipv4) == 1
            || inet_pton(AF_INET6, normalized, &ipv6) == 1 {
            return .denyUntrustedHost
        }

        // Validate DNS labels and alphabetic TLD (blocks hex/octal/integer IP encodings and malformed hosts).
        let labels = normalized.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard labels.count >= 2,
              labels.allSatisfy({ label in
                  !label.isEmpty
                      && !label.hasPrefix("-")
                      && !label.hasSuffix("-")
                      && label.unicodeScalars.allSatisfy { s in
                          (s.value >= 97 && s.value <= 122)
                              || (s.value >= 48 && s.value <= 57)
                              || s == "-"
                      }
              }),
              let tld = labels.last,
              tld.count >= 2,
              tld.unicodeScalars.allSatisfy({ $0.value >= 97 && $0.value <= 122 }) else {
            return .denyUntrustedHost
        }

        // Match against trusted root domains and reject any dedicated auth/SSO subdomain.
        guard let matchedRoot = trustedRootDomains.first(where: { root in
            normalized == root || normalized.hasSuffix("." + root)
        }) else {
            return .denyUntrustedHost
        }

        if normalized != matchedRoot {
            let suffix = "." + matchedRoot
            let prefixPart = String(normalized.dropLast(suffix.count))
            let subdomainLabels = prefixPart.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            if subdomainLabels.contains(where: { blockedAuthSubdomainLabels.contains($0) }) {
                return .denyUntrustedHost
            }
        }

        return .allow(originHost: normalized)
    }

    private static func normalizeDomain(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
    }
}
