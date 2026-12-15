import AppKit
import Foundation
import Testing
import WebKit
@testable import YouTubeMacCore

@Suite("v1.10.0 Features Tests — Omnibox, Streaming Geolocation, Subscription Trending & Sync")
struct V110FeaturesTests {

    // MARK: - 1. OmniboxEditState Transitions

    @Test("OmniboxEditState ignores pre-mount blur, handles select-all, and collapses on genuine blur")
    func omniboxBeginGainAndGenuineBlurTransitions() {
        var state = OmniboxEditState()
        #expect(!state.isEditing)
        #expect(!state.hasReceivedFieldFocus)
        #expect(!state.suppressNextBlurCollapse)
        #expect(!state.pendingSelectAll)

        // Click / beginEditing with clearInput: true
        state.beginEditing(clearInput: true)
        #expect(state.isEditing)
        #expect(!state.hasReceivedFieldFocus)
        #expect(!state.pendingSelectAll)

        // Transient pre-mount blur must be ignored and keep editing active
        #expect(state.fieldDidLoseFocus() == .ignore)
        #expect(state.isEditing)

        // Mounting field gains focus -> shouldSelectAll is false when cleared
        #expect(state.fieldDidGainFocus() == false)
        #expect(state.hasReceivedFieldFocus)
        #expect(state.isEditing)

        // Genuine blur after focus gained -> collapse and sync
        #expect(state.fieldDidLoseFocus() == .collapseAndSync)
        #expect(!state.isEditing)
        #expect(!state.hasReceivedFieldFocus)

        // beginEditing with clearInput: false requests select-all once on gain focus
        state.beginEditing(clearInput: false)
        #expect(state.isEditing)
        #expect(state.pendingSelectAll)
        #expect(state.fieldDidGainFocus() == true)
        #expect(!state.pendingSelectAll)
        #expect(state.fieldDidGainFocus() == false)
    }

    @Test("OmniboxEditState clearButtonTapped suppresses blur collapse once and allows subsequent collapse")
    func omniboxClearButtonAndResetActions() {
        var state = OmniboxEditState()
        state.clearButtonTapped() // No-op while not editing
        #expect(!state.suppressNextBlurCollapse)

        state.beginEditing(clearInput: false)
        #expect(state.fieldDidGainFocus() == true)

        // Inline clear button tapped -> transient blur requests refocus instead of collapsing
        state.clearButtonTapped()
        #expect(state.suppressNextBlurCollapse)
        #expect(!state.pendingSelectAll)
        #expect(state.fieldDidLoseFocus() == .refocusField)
        #expect(state.isEditing)
        #expect(!state.suppressNextBlurCollapse)

        // Re-focus followed by genuine blur collapses cleanly
        #expect(state.fieldDidGainFocus() == false)
        #expect(state.fieldDidLoseFocus() == .collapseAndSync)
        #expect(!state.isEditing)

        // submit(), cancel(), and commandPaletteOpened() all reset cleanly
        state.beginEditing(clearInput: false)
        _ = state.fieldDidGainFocus()
        state.clearButtonTapped()
        state.submit()
        #expect(state == OmniboxEditState())

        state.beginEditing(clearInput: true)
        _ = state.fieldDidGainFocus()
        state.cancel()
        #expect(state == OmniboxEditState())

        state.beginEditing(clearInput: false)
        state.commandPaletteOpened()
        #expect(state == OmniboxEditState())
    }

    // MARK: - 2. StreamingGeolocationPolicy Security & Allowlist

    @Test("StreamingGeolocationPolicy enforces disabled default, main-frame HTTPS, allowlist, auth exclusions, and IP rejections")
    func streamingGeolocationPolicyAllowlistAndSecurity() {
        #expect(StreamingLocationAuthStatus.authorized.isGranted)
        #expect(!StreamingLocationAuthStatus.notDetermined.isGranted)
        #expect(!StreamingLocationAuthStatus.denied.isGranted)
        #expect(!StreamingLocationAuthStatus.restricted.isGranted)
        #expect(StreamingLocationAuthStatus.allCases.count == 4)

        // Disabled by default -> denies even tv.youtube.com
        #expect(
            StreamingGeolocationPolicy.evaluate(
                urlString: "https://tv.youtube.com/",
                isMainFrame: true,
                isLocationFeatureEnabled: false
            ) == .denyDisabled
        )
        #expect(
            !StreamingGeolocationPolicy.isAllowedOrigin(
                scheme: "https",
                host: "tv.youtube.com",
                isMainFrame: true,
                isLocationFeatureEnabled: false
            )
        )

        // Subframe denied even when enabled on allowlisted host
        #expect(
            StreamingGeolocationPolicy.evaluate(
                urlString: "https://tv.youtube.com/",
                isMainFrame: false,
                isLocationFeatureEnabled: true
            ) == .denySubframe
        )

        // Insecure schemes denied
        for insecure in ["http://tv.youtube.com/", "file:///tmp/test.html", "about:blank", ""] {
            #expect(
                StreamingGeolocationPolicy.evaluate(
                    urlString: insecure,
                    isMainFrame: true,
                    isLocationFeatureEnabled: true
                ) == .denyInsecureScheme
            )
        }

        // Trusted live TV & sports hosts allowed
        let allowedPairs: [(String, String)] = [
            ("https://tv.youtube.com/", "tv.youtube.com"),
            ("https://www.youtube.com/", "www.youtube.com"),
            ("https://espn.com/", "espn.com"),
            ("https://www.espn.com/", "www.espn.com"),
            ("https://fubo.tv/", "fubo.tv"),
            ("https://peacocktv.com/", "peacocktv.com"),
            ("HTTPS://TV.YOUTUBE.COM./watch", "tv.youtube.com")
        ]
        for (urlString, expectedHost) in allowedPairs {
            let decision = StreamingGeolocationPolicy.evaluate(
                urlString: urlString,
                isMainFrame: true,
                isLocationFeatureEnabled: true
            )
            #expect(decision == .allow(originHost: expectedHost))
            #expect(decision.isAllowed)
        }

        // Auth subdomains, third-party origins, userinfo URLs, and IP literals rejected
        let rejectedURLs = [
            "https://accounts.google.com/",
            "https://accounts.youtube.com/",
            "https://auth.espn.com/",
            "https://login.peacocktv.com/",
            "https://sso.fubo.tv/",
            "https://id.nfl.com/",
            "https://evil.example.com/",
            "https://tv.youtube.com.evil.example/",
            "https://user:pass@tv.youtube.com/",
            "https://127.0.0.1/",
            "https://[::1]/",
            "https://0x7f000001/"
        ]
        for rejected in rejectedURLs {
            let decision = StreamingGeolocationPolicy.evaluate(
                urlString: rejected,
                isMainFrame: true,
                isLocationFeatureEnabled: true
            )
            #expect(decision == .denyUntrustedHost, "Expected \(rejected) to be rejected as untrusted")
            #expect(!decision.isAllowed)
        }
    }

    @Test("StreamingGeolocationPolicy.validatedRequestID strictly accepts bounded integers 1...1_000_000")
    func streamingGeolocationRequestIDValidation() {
        #expect(StreamingGeolocationPolicy.validatedRequestID(1) == 1)
        #expect(StreamingGeolocationPolicy.validatedRequestID(NSNumber(value: 1)) == 1)
        #expect(StreamingGeolocationPolicy.validatedRequestID(1.0) == 1)
        #expect(StreamingGeolocationPolicy.validatedRequestID(42) == 42)
        #expect(StreamingGeolocationPolicy.validatedRequestID(1_000_000) == 1_000_000)
        #expect(StreamingGeolocationPolicy.validatedRequestID(NSNumber(value: 7)) == 7)

        let invalidInputs: [Any?] = [
            nil,
            0,
            -1,
            1_000_001,
            "1",
            Double.nan,
            Double.infinity,
            1.5,
            true,
            false,
            NSNumber(value: true),
            NSNumber(value: false)
        ]
        for invalid in invalidInputs {
            #expect(StreamingGeolocationPolicy.validatedRequestID(invalid) == nil)
        }
    }

    // MARK: - 3. ChannelInboxClient RSS Parsing & SubscriptionTrendingRanker

    @Test("ChannelInboxClient parses media:statistics views, starRating count, and /shorts/ links")
    func channelInboxRSSMediaStatisticsAndShortsParsing() throws {
        let channelID = "UC_x5XG1OV2P6uZZ5FSM9Ttw"
        let atomXML = Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <feed xmlns:yt="http://www.youtube.com/xml/schemas/2015"
              xmlns:media="http://search.yahoo.com/mrss/"
              xmlns="http://www.w3.org/2005/Atom">
          <title>Google for Developers</title>
          <entry>
            <id>yt:video:dQw4w9WgXcQ</id>
            <yt:videoId>dQw4w9WgXcQ</yt:videoId>
            <yt:channelId>\(channelID)</yt:channelId>
            <title>Deep Dive Keynotes</title>
            <link rel="alternate" href="https://www.youtube.com/watch?v=dQw4w9WgXcQ"/>
            <author><name>Google for Developers</name></author>
            <published>2026-12-15T10:00:00+00:00</published>
            <media:group>
              <media:community>
                <media:starRating count="45000" average="4.95" min="1" max="5"/>
                <media:statistics views="1250000"/>
              </media:community>
            </media:group>
          </entry>
          <entry>
            <id>yt:video:shortVid999</id>
            <yt:videoId>shortVid999</yt:videoId>
            <yt:channelId>\(channelID)</yt:channelId>
            <title>Quick Tip #shorts</title>
            <link rel="alternate" href="https://www.youtube.com/shorts/shortVid999"/>
            <author><name>Google for Developers</name></author>
            <published>2026-12-15T09:00:00+00:00</published>
            <media:group>
              <media:community>
                <media:starRating count="320" average="4.8" min="1" max="5"/>
                <media:statistics views="9800"/>
              </media:community>
            </media:group>
          </entry>
          <entry>
            <id>yt:video:legacyNoStats</id>
            <yt:videoId>legacyNoStats</yt:videoId>
            <yt:channelId>\(channelID)</yt:channelId>
            <title>Legacy Entry</title>
            <link rel="alternate" href="https://www.youtube.com/watch?v=legacyNoStats"/>
            <author><name>Google for Developers</name></author>
            <published>2026-12-14T12:00:00+00:00</published>
          </entry>
        </feed>
        """.utf8)

        let entries = ChannelInboxClient.parseAtomFeed(from: atomXML, channelID: channelID, limit: 10)
        #expect(entries.count == 3)

        #expect(entries[0].videoID == "dQw4w9WgXcQ")
        #expect(entries[0].viewCount == 1_250_000)
        #expect(entries[0].ratingCount == 45_000)
        #expect(!entries[0].isShort)

        #expect(entries[1].videoID == "shortVid999")
        #expect(entries[1].viewCount == 9_800)
        #expect(entries[1].ratingCount == 320)
        #expect(entries[1].isShort)

        #expect(entries[2].videoID == "legacyNoStats")
        #expect(entries[2].viewCount == nil)
        #expect(entries[2].ratingCount == nil)
        #expect(!entries[2].isShort)

        // Backward-compatible JSON decoding without new keys
        let legacyJSON = Data(#"{"videoID":"abc123XYZ00","title":"Old Entry","channelName":"Test","channelID":"UC123456"}"#.utf8)
        let decoded = try JSONDecoder().decode(ChannelInboxEntry.self, from: legacyJSON)
        #expect(decoded.viewCount == nil)
        #expect(decoded.ratingCount == nil)
        #expect(!decoded.isShort)
    }

    @Test("SubscriptionTrendingRanker parses approximate view counts and relative age strings")
    func subscriptionTrendingParsers() {
        #expect(SubscriptionTrendingRanker.parseApproximateViewCount("1.2M views") == 1_200_000)
        #expect(SubscriptionTrendingRanker.parseApproximateViewCount("845K") == 845_000)
        #expect(SubscriptionTrendingRanker.parseApproximateViewCount("42,100 watching") == 42_100)
        #expect(SubscriptionTrendingRanker.parseApproximateViewCount("No views") == 0)
        #expect(SubscriptionTrendingRanker.parseApproximateViewCount("") == nil)

        let twentyMins = SubscriptionTrendingRanker.parseApproximateAgeHours("20 minutes ago")
        #expect(twentyMins != nil)
        if let twentyMins {
            #expect(abs(twentyMins - (20.0 / 60.0)) < 0.001)
        }
        #expect(SubscriptionTrendingRanker.parseApproximateAgeHours("3 hours ago") == 3.0)
        #expect(SubscriptionTrendingRanker.parseApproximateAgeHours("2 days ago") == 48.0)
        #expect(SubscriptionTrendingRanker.parseApproximateAgeHours("1 week ago") == 168.0)
        #expect(SubscriptionTrendingRanker.parseApproximateAgeHours("LIVE") == 0.0)
        #expect(SubscriptionTrendingRanker.parseApproximateAgeHours("") == nil)
    }

    @Test("SubscriptionTrendingRanker deduplicates, filters Shorts/watched/content rules, and ranks by velocity")
    func subscriptionTrendingRankingAndFiltering() {
        let now = Date(timeIntervalSince1970: 1_765_800_000)
        let channelID = "UC_x5XG1OV2P6uZZ5FSM9Ttw"

        let captured: [SubscriptionFeedItem] = [
            // Duplicate of RSS entry highVel1, with text badges
            SubscriptionFeedItem(
                videoID: "highVel1",
                title: "Breaking Highlight",
                channelName: "Sports Desk",
                channelURLString: "https://www.youtube.com/@SportsDesk",
                viewsText: "900K views",
                publishedText: "2 hours ago",
                isShort: false,
                source: .youtubeSubscriptionsCapture
            ),
            // Stale low-view video
            SubscriptionFeedItem(
                videoID: "staleLow1",
                title: "Weekly Archive",
                channelName: "Old Channel",
                publishedAt: now.addingTimeInterval(-14 * 24 * 3600),
                viewCount: 15_000,
                viewsText: "15K views",
                publishedText: "2 weeks ago",
                isShort: false,
                source: .youtubeSubscriptionsCapture
            ),
            // Short video (excluded when hideShorts == true)
            SubscriptionFeedItem(
                videoID: "shortCap1",
                title: "Fast Clip",
                channelName: "Clips",
                publishedAt: now.addingTimeInterval(-3600),
                viewCount: 5_000_000,
                viewsText: "5M views",
                publishedText: "1 hour ago",
                isShort: true,
                source: .youtubeSubscriptionsCapture
            ),
            // Watched video (excluded when hideWatched == true)
            SubscriptionFeedItem(
                videoID: "watched1",
                title: "Already Seen",
                channelName: "Daily Tech",
                publishedAt: now.addingTimeInterval(-1800),
                viewCount: 2_000_000,
                viewsText: "2M views",
                publishedText: "30 minutes ago",
                isShort: false,
                source: .youtubeSubscriptionsCapture
            ),
            // Blocked by ContentFilterConfig
            SubscriptionFeedItem(
                videoID: "blockedKw1",
                title: "Huge Spoiler Alert Breakdown",
                channelName: "Recap",
                publishedAt: now.addingTimeInterval(-1800),
                viewCount: 3_000_000,
                viewsText: "3M views",
                publishedText: "30 minutes ago",
                isShort: false,
                source: .youtubeSubscriptionsCapture
            )
        ]

        let rssEntries: [ChannelInboxEntry] = [
            ChannelInboxEntry(
                videoID: "highVel1",
                title: "Breaking Highlight",
                channelName: "Sports Desk",
                channelID: channelID,
                publishedAt: now.addingTimeInterval(-2 * 3600),
                viewCount: 1_200_000,
                ratingCount: 40_000,
                isShort: false
            ),
            ChannelInboxEntry(
                videoID: "mediumRss1",
                title: "Morning Analysis",
                channelName: "Analyst",
                channelID: channelID,
                publishedAt: now.addingTimeInterval(-10 * 3600),
                viewCount: 180_000,
                ratingCount: 5_200,
                isShort: false
            )
        ]

        let filter = ContentFilterConfig(
            isEnabled: true,
            blockedChannels: [],
            blockedKeywords: ["spoiler"]
        )

        let ranked = SubscriptionTrendingRanker.rank(
            captured: captured,
            rssEntries: rssEntries,
            watchedVideoIDs: ["watched1"],
            hideWatched: true,
            hideShorts: true,
            contentFilter: filter,
            now: now,
            limit: 24
        )

        // Deduplicated highVel1 + mediumRss1 + staleLow1 remain; short, watched, blocked removed
        #expect(ranked.map(\.videoID) == ["highVel1", "mediumRss1", "staleLow1"])
        // Merged item keeps RSS exact viewCount (1_200_000), canonical UC channel URL, and badges
        #expect(ranked[0].viewCount == 1_200_000)
        #expect(ranked[0].channelURLString == "https://www.youtube.com/channel/\(channelID)")
        #expect(ranked[0].formattedViewsBadge == "1.2M views")
        #expect(ranked[0].formattedAgeBadge(relativeTo: now) == "2h ago")

        // When hideShorts & hideWatched are false, those items reappear
        let unfiltered = SubscriptionTrendingRanker.rank(
            captured: captured,
            rssEntries: rssEntries,
            watchedVideoIDs: ["watched1"],
            hideWatched: false,
            hideShorts: false,
            contentFilter: .empty,
            now: now,
            limit: 24
        )
        #expect(unfiltered.contains { $0.videoID == "shortCap1" })
        #expect(unfiltered.contains { $0.videoID == "watched1" })
        #expect(unfiltered.contains { $0.videoID == "blockedKw1" })
    }

    // MARK: - 4. GlassGridSyncBundle & EnhancementScript v1.10.0 Contracts

    @Test("GlassGridSyncSettings encodes/decodes useNativeHomeScreen with true fallback and excludes location/feed")
    func syncBundleNativeHomeAndPrivacyBoundary() throws {
        #expect(GlassGridSyncBundleCodec.currentAppVersion == "1.10.0")
        #expect(GlassGridSyncSettings().useNativeHomeScreen == true)

        var customSettings = GlassGridSyncSettings()
        customSettings.useNativeHomeScreen = false
        let bundle = GlassGridSyncBundle(settings: customSettings)
        let encoded = try GlassGridSyncBundleCodec.encode(bundle)
        let decoded = try GlassGridSyncBundleCodec.decode(from: encoded)
        #expect(decoded.appVersion == "1.10.0")
        #expect(decoded.settings.useNativeHomeScreen == false)

        // Ensure sensitive location & subscription feed history never appear in sync exports
        let jsonString = String(data: encoded, encoding: .utf8) ?? ""
        #expect(!jsonString.contains("allowStreamingLocationServices"))
        #expect(!jsonString.contains("capturedSubscriptionFeedItems"))

        // Missing useNativeHomeScreen key in older sync JSON defaults cleanly to true
        let legacySettingsData = Data(#"{"appearance":"dark"}"#.utf8)
        let legacySettings = try JSONDecoder().decode(GlassGridSyncSettings.self, from: legacySettingsData)
        #expect(legacySettings.useNativeHomeScreen == true)
    }

    @Test("EnhancementScript.geolocationShimScript & bootstrapScript satisfy strict static invariants")
    func enhancementScriptStaticInvariants() {
        let scripts = [
            EnhancementScript.geolocationShimScript,
            EnhancementScript.bootstrapScript(config: DistractionFreeConfig())
        ]
        let bannedTokens = [
            ":has(",
            "MutationObserver",
            "AudioContext",
            "ytInitialPlayerResponse",
            "disableRemotePlayback = false"
        ]
        for script in scripts {
            for token in bannedTokens {
                #expect(!script.contains(token), "Found banned token '\(token)' in EnhancementScript")
            }
        }
    }

    @Test("Offline WKWebView: geolocationShimScript leaves untrusted origins untouched and forwards tv.youtube.com")
    @MainActor
    func offlineWKWebViewGeolocationShimBehavior() async throws {
        let host = OfflineGeolocationFixtureHost()
        defer { host.teardown() }

        // 1. Untrusted origin (https://example.com/) -> navigator.geolocation & window globals untouched
        try await host.loadFixture(
            html: "<!DOCTYPE html><html><body><p>Untrusted</p></body></html>",
            baseURL: URL(string: "https://example.com/")!
        )
        let untrustedState = try await host.eval("""
        (() => ({
            installed: window.__ytmacGeolocationShimInstalled === true,
            hasResolver: typeof window.__ytmacResolveGeolocation === 'function',
            hasGeo: Boolean(navigator.geolocation)
        }))()
        """) as? [String: Any]
        #expect(untrustedState?["installed"] as? Bool == false)
        #expect(untrustedState?["hasResolver"] as? Bool == false)
        #expect(untrustedState?["hasGeo"] as? Bool == true)
        #expect(host.bridgeMessages.isEmpty)

        // 2. Trusted origin (https://tv.youtube.com/) -> installs shim, forwards getCurrentPosition, resolves position & errors
        try await host.loadFixture(
            html: "<!DOCTYPE html><html><body><p>YouTube TV</p></body></html>",
            baseURL: URL(string: "https://tv.youtube.com/")!
        )
        let trustedState = try await host.eval("""
        (() => ({
            installed: window.__ytmacGeolocationShimInstalled === true,
            hasResolver: typeof window.__ytmacResolveGeolocation === 'function'
        }))()
        """) as? [String: Any]
        #expect(trustedState?["installed"] as? Bool == true)
        #expect(trustedState?["hasResolver"] as? Bool == true)

        _ = try await host.eval("""
        (() => {
            window.__geoSuccess = null;
            window.__geoError = null;
            navigator.geolocation.getCurrentPosition(
                (pos) => { window.__geoSuccess = { lat: pos.coords.latitude, lon: pos.coords.longitude, acc: pos.coords.accuracy }; },
                (err) => { window.__geoError = { code: err.code, message: err.message }; },
                { enableHighAccuracy: true, timeout: 5000 }
            );
        })()
        """)
        try await Task.sleep(for: .milliseconds(40))

        #expect(host.bridgeMessages.count == 1)
        let firstMsg = try #require(host.bridgeMessages.first)
        #expect(firstMsg["event"] as? String == "geolocationRequest")
        #expect(firstMsg["action"] as? String == "getCurrentPosition")
        #expect(firstMsg["enableHighAccuracy"] as? Bool == true)
        let firstRequestID = try #require(StreamingGeolocationPolicy.validatedRequestID(firstMsg["requestId"]))
        #expect(firstRequestID == 1)

        // Resolve first request with coordinates
        _ = try await host.eval("""
        window.__ytmacResolveGeolocation(1, {
            ok: true,
            coords: { latitude: 37.3346, longitude: -122.0090, accuracy: 12.5 },
            timestamp: 1765800000000
        });
        """)
        let resolvedSuccess = try await host.eval("window.__geoSuccess") as? [String: Any]
        #expect((resolvedSuccess?["lat"] as? NSNumber)?.doubleValue == 37.3346)
        #expect((resolvedSuccess?["lon"] as? NSNumber)?.doubleValue == -122.0090)
        #expect((resolvedSuccess?["acc"] as? NSNumber)?.doubleValue == 12.5)

        // Second request -> resolved with PERMISSION_DENIED (1)
        _ = try await host.eval("""
        navigator.geolocation.getCurrentPosition(
            () => {},
            (err) => { window.__geoError = { code: err.code, message: err.message }; }
        );
        """)
        try await Task.sleep(for: .milliseconds(40))
        #expect(host.bridgeMessages.count == 2)
        let secondRequestID = try #require(StreamingGeolocationPolicy.validatedRequestID(host.bridgeMessages[1]["requestId"]))
        #expect(secondRequestID == 2)

        _ = try await host.eval("""
        window.__ytmacResolveGeolocation(2, {
            ok: false,
            code: 1,
            message: 'Location permission denied.'
        });
        """)
        let resolvedError = try await host.eval("window.__geoError") as? [String: Any]
        #expect((resolvedError?["code"] as? NSNumber)?.intValue == 1)
        #expect(resolvedError?["message"] as? String == "Location permission denied.")

        // watchPosition + clearWatch posts clearWatch cleanly
        let watchID = try await host.eval("""
        (() => navigator.geolocation.watchPosition(() => {}, () => {}))()
        """) as? NSNumber
        let unwrappedWatchID = try #require(watchID?.intValue)
        try await Task.sleep(for: .milliseconds(40))
        #expect(host.bridgeMessages.count == 3)
        #expect(host.bridgeMessages[2]["action"] as? String == "watchPosition")

        _ = try await host.eval("navigator.geolocation.clearWatch(\(unwrappedWatchID));")
        try await Task.sleep(for: .milliseconds(40))
        #expect(host.bridgeMessages.count == 4)
        #expect(host.bridgeMessages[3]["action"] as? String == "clearWatch")
    }
}

@MainActor
private final class OfflineGeolocationFixtureHost: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    let window: NSWindow
    let webView: WKWebView
    private(set) var bridgeMessages: [[String: Any]] = []
    private var didAllowInitialMainLoad = false
    private var loadContinuation: CheckedContinuation<Void, Error>?

    override init() {
        _ = NSApplication.shared
        let wkConfig = WKWebViewConfiguration()
        wkConfig.userContentController.addUserScript(
            WKUserScript(
                source: EnhancementScript.geolocationShimScript,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        let wv = WKWebView(frame: NSRect(origin: .zero, size: NSSize(width: 640, height: 360)), configuration: wkConfig)
        let win = NSWindow(
            contentRect: NSRect(x: -4000, y: -4000, width: 640, height: 360),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        win.isReleasedWhenClosed = false
        win.contentView = wv
        win.orderBack(nil)
        self.window = win
        self.webView = wv
        super.init()
        wkConfig.userContentController.add(self, name: EnhancementScript.messageHandlerName)
        wv.navigationDelegate = self
    }

    func loadFixture(html: String, baseURL: URL) async throws {
        didAllowInitialMainLoad = false
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            self.loadContinuation = cont
            self.webView.loadHTMLString(html, baseURL: baseURL)
        }
        try await Task.sleep(for: .milliseconds(50))
    }

    func eval(_ script: String) async throws -> Any? {
        try await webView.evaluateJavaScript(script)
    }

    func teardown() {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: EnhancementScript.messageHandlerName)
        webView.navigationDelegate = nil
        webView.stopLoading()
        window.contentView = nil
        window.close()
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if let dict = message.body as? [String: Any] {
            bridgeMessages.append(dict)
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        let isMain = navigationAction.targetFrame?.isMainFrame ?? false
        if isMain && !didAllowInitialMainLoad {
            didAllowInitialMainLoad = true
            decisionHandler(.allow)
            return
        }
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loadContinuation?.resume()
        loadContinuation = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        loadContinuation?.resume(throwing: error)
        loadContinuation = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        loadContinuation?.resume(throwing: error)
        loadContinuation = nil
    }
}
