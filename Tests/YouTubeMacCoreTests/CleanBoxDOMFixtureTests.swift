import AppKit
import Foundation
import WebKit
import XCTest
@testable import YouTubeMacCore

@MainActor
final class CleanBoxDOMFixtureTests: XCTestCase {
    private final class OfflineFixtureHost: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        let window: NSWindow
        let webView: WKWebView
        private let captureBridgeMessages: Bool
        private(set) var bridgeMessages: [[String: Any]] = []
        private var didAllowInitialMainLoad = false
        private var loadContinuation: CheckedContinuation<Void, Error>?

        init(size: NSSize, config: DistractionFreeConfig, captureBridgeMessages: Bool = false, allowsAirPlay: Bool = false) {
            _ = NSApplication.shared
            self.captureBridgeMessages = captureBridgeMessages
            let wkConfig = WKWebViewConfiguration()
            wkConfig.allowsAirPlayForMediaPlayback = allowsAirPlay
            wkConfig.userContentController.addUserScript(
                WKUserScript(
                    source: EnhancementScript.bootstrapScript(config: config),
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true
                )
            )
            let wv = WKWebView(frame: NSRect(origin: .zero, size: size), configuration: wkConfig)
            let win = NSWindow(
                contentRect: NSRect(x: -4000, y: -4000, width: size.width, height: size.height),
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
            if captureBridgeMessages {
                wkConfig.userContentController.add(self, name: "ytmacBridge")
            }
            wv.navigationDelegate = self
        }

        func loadFixture(html: String, baseURL: URL) async throws {
            didAllowInitialMainLoad = false
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                self.loadContinuation = cont
                self.webView.loadHTMLString(html, baseURL: baseURL)
            }
            // Allow one layout frame after document-end script runs.
            try await Task.sleep(for: .milliseconds(80))
        }

        func resizeViewport(to size: NSSize) async throws {
            window.setContentSize(size)
            webView.frame = NSRect(origin: .zero, size: size)
            try await Task.sleep(for: .milliseconds(60))
        }

        func eval(_ script: String) async throws -> Any? {
            try await webView.evaluateJavaScript(script)
        }

        func callAsync(_ script: String) async throws -> Any? {
            try await webView.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .page)
        }

        func teardown() {
            if captureBridgeMessages {
                webView.configuration.userContentController.removeScriptMessageHandler(forName: "ytmacBridge")
            }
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

    private func makeTileConfig(bypassed: Bool = false) -> DistractionFreeConfig {
        DistractionFreeConfig(
            multiviewTileActive: true,
            cleanBoxStreamingPlayers: true,
            cleanBoxBypassed: bypassed
        )
    }

    func testCrunchyrollVilosIframeFillsTileWithNoAttributeClobberOrWrapperShrinkage() async throws {
        let host = OfflineFixtureHost(size: NSSize(width: 640, height: 360), config: makeTileConfig())
        defer { host.teardown() }

        let html = """
        <!DOCTYPE html>
        <html>
        <head><style>
          body { margin: 0; background: #111; color: #fff; }
          header { height: 60px; background: #222; }
          .page-stage { max-width: 1280px; margin: 0 auto; padding-top: 20px; }
          .erc-watch-episode-player { max-width: 900px; max-height: 70vh; margin: 0 auto; }
          .aspect-box { position: relative; width: 100%; height: 0; padding-top: 56.25%; }
          .aspect-box iframe { position: absolute; top: 50%; left: 50%; width: 100%; height: 100%; transform: translate(-50%, -50%); border: 0; }
        </style></head>
        <body>
          <header id="cr-nav">Simulcast Nav</header>
          <main>
            <div class="page-stage">
              <div class="erc-watch-episode-player">
                <div class="aspect-box">
                  <iframe id="player0" src="https://static.crunchyroll.com/vilos-v2/web/vilos/player.html"></iframe>
                </div>
              </div>
              <section id="episode-meta"><h1>Gachiakuta E5</h1></section>
            </div>
          </main>
        </body>
        </html>
        """

        try await host.loadFixture(
            html: html,
            baseURL: URL(string: "https://www.crunchyroll.com/watch/GX9U34054/raiders")!
        )

        let raw = try await host.eval("""
        (() => {
            const iframe = document.getElementById('player0');
            const r = iframe.getBoundingClientRect();
            const topHit = document.elementFromPoint(320, 12);
            return {
                active: document.documentElement.dataset.ytmacCleanBox,
                attr: iframe.getAttribute('data-ytmac-cb'),
                x: Math.round(r.left),
                y: Math.round(r.top),
                w: Math.round(r.width),
                h: Math.round(r.height),
                topHitId: topHit ? topHit.id : ''
            };
        })()
        """) as? [String: Any]

        XCTAssertEqual(raw?["active"] as? String, "true")
        XCTAssertEqual(raw?["attr"] as? String, "player")
        XCTAssertEqual((raw?["x"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual((raw?["y"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual((raw?["w"] as? NSNumber)?.intValue, 640)
        XCTAssertEqual((raw?["h"] as? NSNumber)?.intValue, 360)
        XCTAssertEqual(raw?["topHitId"] as? String, "player0")
    }

    func testCrunchyrollKatamariInlineVideoFillsTileWithVisibleControlsAndSubtitleCanvas() async throws {
        let host = OfflineFixtureHost(size: NSSize(width: 640, height: 360), config: makeTileConfig())
        defer { host.teardown() }

        let html = """
        <!DOCTYPE html>
        <html>
        <head><style>
          body { margin: 0; background: #111; color: #fff; }
          nav { height: 60px; }
          .erc-watch-episode-player { max-width: 1200px; max-height: 60vh; margin: 0 auto; }
          [data-testid="vilos-player"] { display: flex; flex-direction: column; width: 420px; height: 220px; background: #000; position: relative; }
          .ratio-wrap { position: relative; flex: 1 1 auto; aspect-ratio: 16 / 9; max-height: 200px; overflow: hidden; }
          video { position: absolute; top: 50%; left: 50%; width: 100%; height: 100%; transform: translate(-50%, -50%); }
          #sub-canvas { position: absolute; inset: 0; pointer-events: none; width: 100%; height: 100%; }
          .controls-bar { height: 40px; flex-shrink: 0; display: flex; align-items: center; z-index: 2; }
        </style></head>
        <body>
          <nav>Simulcast</nav>
          <div class="erc-watch-episode-player">
            <div data-testid="vilos-player" id="katamari-root">
              <div class="ratio-wrap" id="ratio-wrap">
                <video id="cr-vid" aria-hidden="true" src="https://cdn.example.invalid/stream.mp4"></video>
              </div>
              <canvas id="sub-canvas"></canvas>
              <div class="controls-bar">
                <button id="play-btn" type="button" style="width:80px;height:32px;">Pause</button>
              </div>
            </div>
          </div>
          <script>
            const v = document.getElementById('cr-vid');
            Object.defineProperty(v, 'readyState', { value: 4, configurable: true });
            Object.defineProperty(v, 'duration', { value: 1440, configurable: true });
          </script>
        </body>
        </html>
        """

        try await host.loadFixture(
            html: html,
            baseURL: URL(string: "https://www.crunchyroll.com/watch/GX9U34054/raiders")!
        )

        let raw = try await host.eval("""
        (() => {
            window.__ytmacSyncCleanBox('test');
            const root = document.getElementById('katamari-root');
            const wrap = document.getElementById('ratio-wrap');
            const vid = document.getElementById('cr-vid');
            const btn = document.getElementById('play-btn');
            const sub = document.getElementById('sub-canvas');
            const rr = root.getBoundingClientRect();
            const vr = vid.getBoundingClientRect();
            const br = btn.getBoundingClientRect();
            const sr = sub.getBoundingClientRect();
            const btnHit = document.elementFromPoint(br.left + br.width / 2, br.top + br.height / 2);
            return {
                active: document.documentElement.dataset.ytmacCleanBox,
                rootAttr: root.getAttribute('data-ytmac-cb'),
                wrapAttr: wrap.getAttribute('data-ytmac-cb'),
                vidAttr: vid.getAttribute('data-ytmac-cb'),
                rw: Math.round(rr.width),
                rh: Math.round(rr.height),
                vx: Math.round(vr.left),
                vy: Math.round(vr.top),
                vw: Math.round(vr.width),
                vh: Math.round(vr.height),
                btnVisible: br.height > 20 && br.bottom <= 361 && br.top >= 0,
                btnHitId: btnHit ? btnHit.id : '',
                subVisible: sr.width > 100 && sr.height > 100
            };
        })()
        """) as? [String: Any]

        XCTAssertEqual(raw?["active"] as? String, "true")
        XCTAssertEqual(raw?["rootAttr"] as? String, "player")
        XCTAssertEqual(raw?["wrapAttr"] as? String, "chain")
        XCTAssertEqual(raw?["vidAttr"] as? String, "video")
        XCTAssertEqual((raw?["rw"] as? NSNumber)?.intValue, 640)
        XCTAssertEqual((raw?["rh"] as? NSNumber)?.intValue, 360)
        // Video with centered translate(-50%,-50%) must align cleanly at (0,0) and stay inside 640x360.
        XCTAssertEqual((raw?["vx"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual((raw?["vy"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual((raw?["vw"] as? NSNumber)?.intValue, 640)
        XCTAssertEqual(raw?["btnVisible"] as? Bool, true)
        XCTAssertEqual(raw?["btnHitId"] as? String, "play-btn")
        XCTAssertEqual(raw?["subVisible"] as? Bool, true)
    }

    func testTallPortraitTilePreservesSymmetricLetterboxedPlayerWhileRejectingAsymmetricDocWrapper() async throws {
        let host = OfflineFixtureHost(size: NSSize(width: 500, height: 700), config: makeTileConfig())
        defer { host.teardown() }

        let html = """
        <!DOCTYPE html>
        <html>
        <head><style>
          body { margin: 0; }
          .asymmetric-doc-wrap { width: 500px; height: 900px; padding-top: 20px; }
          .sym-player { width: 500px; height: 700px; display: flex; flex-direction: column; justify-content: center; background: #000; position: relative; }
          video { width: 500px; height: 281px; }
        </style></head>
        <body>
          <div class="erc-watch-episode-player asymmetric-doc-wrap" id="outer-doc">
            <div data-testid="vilos-player" class="sym-player" id="sym-player">
              <video id="v" src="https://cdn.example.invalid/stream.mp4"></video>
            </div>
            <h1>Show Title Below Player</h1>
          </div>
          <script>
            Object.defineProperty(document.getElementById('v'), 'readyState', { value: 4, configurable: true });
            Object.defineProperty(document.getElementById('v'), 'duration', { value: 1200, configurable: true });
          </script>
        </body>
        </html>
        """

        // Using asymmetric first order won't happen since crunchyroll selectors check sym-player before erc-watch-episode-player;
        // verify specifically that sym-player at 500x700 wrapping 500x281 centered video IS kept, while if a profile put .erc-watch-episode-player alone it stays safe.
        try await host.loadFixture(
            html: html,
            baseURL: URL(string: "https://www.crunchyroll.com/watch/GX9U34054/raiders")!
        )

        let raw = try await host.eval("""
        (() => {
            window.__ytmacSyncCleanBox('test');
            return {
                active: document.documentElement.dataset.ytmacCleanBox,
                symAttr: document.getElementById('sym-player').getAttribute('data-ytmac-cb'),
                docAttr: document.getElementById('outer-doc').getAttribute('data-ytmac-cb')
            };
        })()
        """) as? [String: Any]

        XCTAssertEqual(raw?["active"] as? String, "true")
        XCTAssertEqual(raw?["symAttr"] as? String, "player")
        XCTAssertEqual(raw?["docAttr"] as? String, "ancestor")
    }

    func testSecurityNegativeFixturesModalRecoveryAndBypassTeardown() async throws {
        let host = OfflineFixtureHost(size: NSSize(width: 640, height: 360), config: makeTileConfig())
        defer { host.teardown() }

        // 1. srcdoc iframe MUST be rejected even when __ytmacSubframeMediaActive === true
        let srcdocHTML = """
        <!DOCTYPE html><html><body style="margin:0">
          <div data-testid="vilos-player" style="width:640px;height:360px">
            <iframe id="evil" srcdoc="<video></video>" style="width:640px;height:360px"></iframe>
            <iframe id="ad" src="https://doubleclick.net/ad.html" style="width:640px;height:360px"></iframe>
          </div>
        </body></html>
        """
        try await host.loadFixture(
            html: srcdocHTML,
            baseURL: URL(string: "https://www.crunchyroll.com/watch/GX9U34054/raiders")!
        )
        let srcdocRes = try await host.eval("""
        (() => {
            window.__ytmacSubframeMediaActive = true;
            window.__ytmacSyncCleanBox('subframe');
            return {
                active: document.documentElement.dataset.ytmacCleanBox,
                taggedCount: document.querySelectorAll('[data-ytmac-cb]').length
            };
        })()
        """) as? [String: Any]
        XCTAssertNotEqual(srcdocRes?["active"] as? String, "true")
        XCTAssertEqual((srcdocRes?["taggedCount"] as? NSNumber)?.intValue, 0)

        // 2. Discover browse ambient trailer MUST be rejected
        let discoverHTML = """
        <!DOCTYPE html><html><body style="margin:0">
          <video id="trailer" muted loop style="width:640px;height:360px" src="https://cdn.example.invalid/trailer.mp4"></video>
          <script>
            Object.defineProperty(document.getElementById('trailer'), 'readyState', { value: 4 });
            Object.defineProperty(document.getElementById('trailer'), 'duration', { value: 30 });
          </script>
        </body></html>
        """
        try await host.loadFixture(
            html: discoverHTML,
            baseURL: URL(string: "https://www.crunchyroll.com/discover")!
        )
        let discoverActive = try await host.eval("document.documentElement.dataset.ytmacCleanBox") as? String
        XCTAssertNotEqual(discoverActive, "true")

        // 3. Non-modal #onetrust-banner-sdk does NOT block; aria-modal="true" DOES block & recovers on dismiss; bypass tears down cleanly.
        let modalHTML = """
        <!DOCTYPE html><html><body style="margin:0">
          <div id="onetrust-banner-sdk" role="dialog" style="position:fixed;bottom:0;left:0;width:640px;height:140px;background:#333;">Cookie Bar</div>
          <div id="gate" role="dialog" aria-modal="true" style="position:fixed;inset:0;width:640px;height:360px;background:#222;">Age Gate</div>
          <div class="aspect-box" style="width:640px;height:360px">
            <iframe id="player0" src="https://static.crunchyroll.com/vilos-v2/player.html" style="width:640px;height:360px"></iframe>
          </div>
        </body></html>
        """
        try await host.loadFixture(
            html: modalHTML,
            baseURL: URL(string: "https://www.crunchyroll.com/watch/GX9U34054/raiders")!
        )
        let blocked = try await host.eval("document.documentElement.dataset.ytmacCleanBox") as? String
        XCTAssertNotEqual(blocked, "true")

        // Hide aria-modal dialog (OneTrust banner remains) and trigger click recovery
        _ = try await host.eval("""
        (() => {
            document.getElementById('gate').style.display = 'none';
            document.body.click();
        })()
        """)
        try await Task.sleep(for: .milliseconds(220))
        let recovered = try await host.eval("document.documentElement.dataset.ytmacCleanBox") as? String
        XCTAssertEqual(recovered, "true")

        // Toggle bypass -> clean teardown
        _ = try await host.eval(EnhancementScript.applyConfigScript(makeTileConfig(bypassed: true), triggerResize: false))
        let afterBypass = try await host.eval("""
        (() => ({
            active: document.documentElement.dataset.ytmacCleanBox,
            tagged: document.querySelectorAll('[data-ytmac-cb]').length
        }))()
        """) as? [String: Any]
        XCTAssertEqual(afterBypass?["active"] as? String, "false")
        XCTAssertEqual((afterBypass?["tagged"] as? NSNumber)?.intValue, 0)
    }

    func testDisneyPlusAndHBOMaxAuthBailoutWatchFillAndSPAAuthExitRecovery() async throws {
        let host = OfflineFixtureHost(size: NSSize(width: 640, height: 360), config: makeTileConfig())
        defer { host.teardown() }

        // 1. Disney+ /identity/login/enter-password must bail out completely
        let disneyAuthHTML = """
        <!DOCTYPE html><html><body style="margin:0">
          <div data-testid="video-player" style="width:640px;height:360px">
            <video id="login-bg" muted loop src="https://cdn.example.invalid/bg.mp4" style="width:640px;height:360px"></video>
          </div>
          <script>
            Object.defineProperty(document.getElementById('login-bg'), 'readyState', { value: 4 });
            Object.defineProperty(document.getElementById('login-bg'), 'duration', { value: 300 });
          </script>
        </body></html>
        """
        try await host.loadFixture(
            html: disneyAuthHTML,
            baseURL: URL(string: "https://www.disneyplus.com/identity/login/enter-password")!
        )
        let disneyAuthInit = try await host.eval("typeof window.__ytmacInitialized") as? String
        XCTAssertEqual(disneyAuthInit, "undefined")

        // 2. Simulate SPA pushState exit from Disney+ auth -> Shadow DOM /en-us/play/123 + bootstrap injection (twice for idempotency)
        let bootstrapJS = EnhancementScript.bootstrapScript(config: makeTileConfig())
        _ = try await host.eval("""
        (() => {
            history.pushState({}, '', '/en-us/play/123');
            document.body.innerHTML = '';
            const header = document.createElement('header');
            header.textContent = 'Disney Nav';
            document.body.appendChild(header);
            const player = document.createElement('disney-web-player');
            player.id = 'd-player';
            player.style.cssText = 'width:400px;height:200px;display:block;';
            const sr = player.attachShadow({ mode: 'open' });
            const v = document.createElement('video');
            v.src = 'https://cdn.example.invalid/ep.mp4';
            Object.defineProperty(v, 'readyState', { value: 4, configurable: true });
            Object.defineProperty(v, 'duration', { value: 1800, configurable: true });
            sr.appendChild(v);
            document.body.appendChild(player);
        })()
        """)
        _ = try await host.eval(bootstrapJS)
        _ = try await host.eval(bootstrapJS)

        let spaRecovered = try await host.eval("""
        (() => {
            const p = document.getElementById('d-player');
            const r = p.getBoundingClientRect();
            return {
                init: Boolean(window.__ytmacInitialized),
                active: document.documentElement.dataset.ytmacCleanBox ?? '',
                hasAttr: p.hasAttribute('data-ytmac-cb'),
                styleEl: document.getElementById('ytmac-cleanbox-style') !== null,
                mainVideo: Boolean(window.__ytmacGetMainVideo && window.__ytmacGetMainVideo()),
                w: Math.round(r.width),
                h: Math.round(r.height)
            };
        })()
        """) as? [String: Any]
        XCTAssertEqual(spaRecovered?["init"] as? Bool, true)
        XCTAssertEqual(spaRecovered?["active"] as? String, "false")
        XCTAssertEqual(spaRecovered?["hasAttr"] as? Bool, false)
        XCTAssertEqual(spaRecovered?["styleEl"] as? Bool, false)
        XCTAssertEqual(spaRecovered?["mainVideo"] as? Bool, true)
        XCTAssertEqual((spaRecovered?["w"] as? NSNumber)?.intValue, 400)
        XCTAssertEqual((spaRecovered?["h"] as? NSNumber)?.intValue, 200)

        // 3. HBO Max auth page must bail out, and play.hbomax.com/video/watch/123 must fill 640x360
        try await host.loadFixture(
            html: disneyAuthHTML,
            baseURL: URL(string: "https://www.hbomax.com/auth/login")!
        )
        let hboAuthInit = try await host.eval("typeof window.__ytmacInitialized") as? String
        XCTAssertEqual(hboAuthInit, "undefined")

        let hboWatchHTML = """
        <!DOCTYPE html><html><body style="margin:0">
          <nav style="height:60px">HBO Max</nav>
          <div style="max-width:900px;max-height:220px">
            <div data-testid="player-ux-wrapper" id="hbo-root" style="width:480px;height:200px">
              <div style="aspect-ratio:16/9;max-height:180px">
                <video id="hbo-v" src="https://cdn.example.invalid/hbo.mp4"></video>
              </div>
            </div>
          </div>
          <script>
            Object.defineProperty(document.getElementById('hbo-v'), 'readyState', { value: 4, configurable: true });
            Object.defineProperty(document.getElementById('hbo-v'), 'duration', { value: 3600, configurable: true });
          </script>
        </body></html>
        """
        try await host.loadFixture(
            html: hboWatchHTML,
            baseURL: URL(string: "https://play.hbomax.com/video/watch/123")!
        )
        let hboRes = try await host.eval("""
        (() => {
            window.__ytmacSyncCleanBox('test');
            const r = document.getElementById('hbo-root').getBoundingClientRect();
            return {
                active: document.documentElement.dataset.ytmacCleanBox,
                attr: document.getElementById('hbo-root').getAttribute('data-ytmac-cb'),
                w: Math.round(r.width),
                h: Math.round(r.height)
            };
        })()
        """) as? [String: Any]
        XCTAssertEqual(hboRes?["active"] as? String, "true")
        XCTAssertEqual(hboRes?["attr"] as? String, "player")
        XCTAssertEqual((hboRes?["w"] as? NSNumber)?.intValue, 640)
        XCTAssertEqual((hboRes?["h"] as? NSNumber)?.intValue, 360)
    }

    func testNetflixAndHuluPassthroughLeaveWatchPlayerUntouched() async throws {
        let config = makeTileConfig()
        let bootstrap = EnhancementScript.bootstrapScript(config: config)
        let audioScript = EnhancementScript.setAudioLevelScript(muted: false, volumePercent: 45)
        for snippet in [bootstrap, audioScript] {
            XCTAssertFalse(snippet.contains(":has("))
            XCTAssertFalse(snippet.contains("MutationObserver"))
            XCTAssertFalse(snippet.contains("AudioContext"))
            XCTAssertFalse(snippet.contains("ytInitialPlayerResponse"))
        }

        let host = OfflineFixtureHost(size: NSSize(width: 640, height: 360), config: config, captureBridgeMessages: true)
        defer { host.teardown() }

        // 1. Netflix /watch/80057281 with [data-uia="watch-video"] / .NFPlayer + <video>
        let netflixHTML = """
        <!DOCTYPE html>
        <html>
        <head><style>
          body { margin: 0; background: #000; }
          .watch-video[data-uia="watch-video"] { width: 480px; height: 270px; position: relative; }
          .NFPlayer { width: 100%; height: 100%; }
          video { width: 100%; height: 100%; }
        </style></head>
        <body>
          <div class="watch-video" data-uia="watch-video" id="nflx-wrap">
            <div class="NFPlayer" id="nflx-player">
              <video id="nflx-v" src="https://cdn.example.invalid/nflx.mp4"></video>
            </div>
          </div>
          <script>
            const v = document.getElementById('nflx-v');
            Object.defineProperty(v, 'readyState', { value: 4, configurable: true });
            Object.defineProperty(v, 'duration', { value: 2400, configurable: true });
          </script>
        </body>
        </html>
        """

        try await host.loadFixture(
            html: netflixHTML,
            baseURL: URL(string: "https://www.netflix.com/watch/80057281")!
        )

        let netflixRes = try await host.eval("""
        (() => ({
            active: document.documentElement.dataset.ytmacCleanBox ?? '',
            taggedCount: document.querySelectorAll('[data-ytmac-cb]').length,
            styleEl: document.getElementById('ytmac-cleanbox-style') !== null,
            foundVideoId: (window.__ytmacGetMainVideo && window.__ytmacGetMainVideo()?.id) || ''
        }))()
        """) as? [String: Any]
        XCTAssertEqual(netflixRes?["active"] as? String, "false")
        XCTAssertEqual((netflixRes?["taggedCount"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual(netflixRes?["styleEl"] as? Bool, false)
        XCTAssertEqual(netflixRes?["foundVideoId"] as? String, "nflx-v")

        let appliedAudio = try await host.eval(audioScript) as? Bool
        XCTAssertEqual(appliedAudio, true)
        try await Task.sleep(for: .milliseconds(40))

        let netflixAudioState = try await host.eval("""
        (() => {
            const v = document.getElementById('nflx-v');
            return {
                muted: Boolean(v.muted),
                volumePercent: Math.round(v.volume * 100)
            };
        })()
        """) as? [String: Any]
        XCTAssertEqual(netflixAudioState?["muted"] as? Bool, false)
        XCTAssertEqual((netflixAudioState?["volumePercent"] as? NSNumber)?.intValue, 45)
        XCTAssertEqual(host.bridgeMessages.last?["volumePercent"] as? Int, 45)
        XCTAssertEqual(host.bridgeMessages.last?["isMuted"] as? Bool, false)

        // 2. Hulu /watch/123 with #dash-player-container + <video>
        let huluHTML = """
        <!DOCTYPE html>
        <html>
        <head><style>
          body { margin: 0; background: #000; }
          #dash-player-container { width: 480px; height: 270px; position: relative; }
          video { width: 100%; height: 100%; }
        </style></head>
        <body>
          <div id="dash-player-container">
            <video id="hulu-v" src="https://cdn.example.invalid/hulu.mp4"></video>
          </div>
          <script>
            const v = document.getElementById('hulu-v');
            Object.defineProperty(v, 'readyState', { value: 4, configurable: true });
            Object.defineProperty(v, 'duration', { value: 1800, configurable: true });
          </script>
        </body>
        </html>
        """

        try await host.loadFixture(
            html: huluHTML,
            baseURL: URL(string: "https://www.hulu.com/watch/123")!
        )

        let huluRes = try await host.eval("""
        (() => ({
            active: document.documentElement.dataset.ytmacCleanBox ?? '',
            taggedCount: document.querySelectorAll('[data-ytmac-cb]').length,
            styleEl: document.getElementById('ytmac-cleanbox-style') !== null,
            foundVideoId: (window.__ytmacGetMainVideo && window.__ytmacGetMainVideo()?.id) || ''
        }))()
        """) as? [String: Any]
        XCTAssertEqual(huluRes?["active"] as? String, "false")
        XCTAssertEqual((huluRes?["taggedCount"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual(huluRes?["styleEl"] as? Bool, false)
        XCTAssertEqual(huluRes?["foundVideoId"] as? String, "hulu-v")

        let appliedHuluAudio = try await host.eval(audioScript) as? Bool
        XCTAssertEqual(appliedHuluAudio, true)
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertEqual(host.bridgeMessages.last?["volumePercent"] as? Int, 45)
        XCTAssertEqual(host.bridgeMessages.last?["isMuted"] as? Bool, false)
    }

    func testV140TranscriptExtractionDOMAndTextTracksAndContentFilterRules() async throws {
        // 1. Static script invariant check for v1.4.0 scripts
        let filterConfig = DistractionFreeConfig(
            contentFilterKeywords: ["clickbait", "spoiler"],
            contentFilterChannels: ["NoiseChannel"]
        )
        let filterBootstrap = EnhancementScript.bootstrapScript(config: filterConfig)
        let suppressScript = EnhancementScript.suppressSponsorTimeScript(fromTime: 42.0, seekBack: true)
        for snippet in [
            filterBootstrap,
            EnhancementScript.extractTranscriptScript,
            suppressScript
        ] {
            XCTAssertFalse(snippet.contains(":has("))
            XCTAssertFalse(snippet.contains("MutationObserver"))
            XCTAssertFalse(snippet.contains("AudioContext"))
            XCTAssertFalse(snippet.contains("ytInitialPlayerResponse"))
        }

        // 2. Active DOM ytd-transcript-segment-renderer extraction + Content Filter rules on watch/home fixture
        let host = OfflineFixtureHost(size: NSSize(width: 960, height: 640), config: filterConfig)
        defer { host.teardown() }

        let domTranscriptHTML = """
        <!DOCTYPE html>
        <html>
        <head><title>GlassGrid Architecture - YouTube</title></head>
        <body>
          <ytd-watch-metadata><h1><yt-formatted-string>GlassGrid Architecture</yt-formatted-string></h1></ytd-watch-metadata>
          <ytd-transcript-segment-renderer>
            <div class="segment-timestamp">0:05</div>
            <div class="segment-text">Welcome to the native macOS player.</div>
          </ytd-transcript-segment-renderer>
          <ytd-transcript-segment-renderer>
            <div class="segment-timestamp">1:02:15</div>
            <div class="segment-text">Liquid Glass chrome alignment.</div>
          </ytd-transcript-segment-renderer>
          <div id="cards">
            <ytd-rich-item-renderer id="card-keyword">
              <a id="video-title">Huge SPOILER Warning</a>
              <ytd-channel-name><a>Clean Tech</a></ytd-channel-name>
            </ytd-rich-item-renderer>
            <ytd-rich-item-renderer id="card-channel">
              <a id="video-title">Normal Review</a>
              <ytd-channel-name><a>NoiseChannel Official</a></ytd-channel-name>
            </ytd-rich-item-renderer>
            <ytd-rich-item-renderer id="card-keep">
              <a id="video-title">Swift 6 Concurrency Talk</a>
              <ytd-channel-name><a>Apple Developer</a></ytd-channel-name>
            </ytd-rich-item-renderer>
          </div>
        </body>
        </html>
        """

        try await host.loadFixture(
            html: domTranscriptHTML,
            baseURL: URL(string: "https://www.youtube.com/watch?v=testVid1234")!
        )

        let domResult = try await host.callAsync(EnhancementScript.extractTranscriptScript) as? [String: Any]
        XCTAssertEqual(domResult?["status"] as? String, "ok")
        XCTAssertEqual(domResult?["source"] as? String, "dom")
        XCTAssertEqual(domResult?["videoId"] as? String, "testVid1234")
        XCTAssertEqual(domResult?["title"] as? String, "GlassGrid Architecture")
        let domSegs = try XCTUnwrap(domResult?["segments"] as? [[String: Any]])
        XCTAssertEqual(domSegs.count, 2)
        XCTAssertEqual((domSegs[0]["startSeconds"] as? NSNumber)?.doubleValue, 5.0)
        XCTAssertEqual(domSegs[0]["text"] as? String, "Welcome to the native macOS player.")
        XCTAssertEqual((domSegs[1]["startSeconds"] as? NSNumber)?.doubleValue, 3735.0)

        // Verify content filter hid keyword + channel cards and kept non-matching card visible
        let filterState = try await host.eval("""
        (() => ({
            keywordHidden: document.getElementById('card-keyword').classList.contains('ytmac-filtered-hidden'),
            channelHidden: document.getElementById('card-channel').classList.contains('ytmac-filtered-hidden'),
            keepHidden: document.getElementById('card-keep').classList.contains('ytmac-filtered-hidden'),
            keywordDisplay: getComputedStyle(document.getElementById('card-keyword')).display,
            keepDisplay: getComputedStyle(document.getElementById('card-keep')).display
        }))()
        """) as? [String: Any]
        XCTAssertEqual(filterState?["keywordHidden"] as? Bool, true)
        XCTAssertEqual(filterState?["channelHidden"] as? Bool, true)
        XCTAssertEqual(filterState?["keepHidden"] as? Bool, false)
        XCTAssertEqual(filterState?["keywordDisplay"] as? String, "none")
        XCTAssertNotEqual(filterState?["keepDisplay"] as? String, "none")

        // Clearing filter rules removes .ytmac-filtered-hidden
        _ = try await host.eval(EnhancementScript.applyConfigScript(DistractionFreeConfig(), triggerResize: false))
        let remainingHidden = try await host.eval("document.querySelectorAll('.ytmac-filtered-hidden').length") as? NSNumber
        XCTAssertEqual(remainingHidden?.intValue, 0)

        // 3. Fallback to <track> / video.textTracks cues when no transcript panel DOM is open
        let trackHTML = """
        <!DOCTYPE html>
        <html>
        <head><title>Caption Track Video - YouTube</title></head>
        <body>
          <div id="movie_player">
            <video class="html5-main-video" id="yt-v"></video>
          </div>
          <script>
            const v = document.getElementById('yt-v');
            const t = v.addTextTrack('captions', 'English', 'en');
            t.mode = 'showing';
            t.addCue(new VTTCue(2.0, 5.5, 'First textTrack cue'));
            t.addCue(new VTTCue(6.0, 9.0, 'Second textTrack cue'));
          </script>
        </body>
        </html>
        """

        try await host.loadFixture(
            html: trackHTML,
            baseURL: URL(string: "https://www.youtube.com/watch?v=trackVid999")!
        )

        let trackResult = try await host.callAsync(EnhancementScript.extractTranscriptScript) as? [String: Any]
        XCTAssertEqual(trackResult?["status"] as? String, "ok")
        XCTAssertEqual(trackResult?["source"] as? String, "textTracks")
        XCTAssertEqual(trackResult?["videoId"] as? String, "trackVid999")
        XCTAssertEqual(trackResult?["languageCode"] as? String, "en")
        let trackSegs = try XCTUnwrap(trackResult?["segments"] as? [[String: Any]])
        XCTAssertEqual(trackSegs.count, 2)
        XCTAssertEqual((trackSegs[0]["startSeconds"] as? NSNumber)?.doubleValue, 2.0)
        XCTAssertEqual((trackSegs[0]["durationSeconds"] as? NSNumber)?.doubleValue, 3.5)
        XCTAssertEqual(trackSegs[0]["text"] as? String, "First textTrack cue")
        XCTAssertEqual(trackSegs[1]["text"] as? String, "Second textTrack cue")
    }

    func testManagedMediaSourceSourceOpenAndRemotePlaybackPreservation() async throws {
        let host = OfflineFixtureHost(
            size: NSSize(width: 1280, height: 800),
            config: DistractionFreeConfig(),
            allowsAirPlay: true
        )
        defer { host.teardown() }

        // Cases A & B: Real Apple TV+ Shadow-DOM ManagedMediaSource with disableRemotePlayback = true
        // must reach `sourceopen`, stay `disableRemotePlayback === true`, avoid `x-webkit-airplay="allow"`,
        // and return `mse_unsupported` from `showAirPlayPickerScript` without invoking the native picker.
        let appleTVHTML = """
        <!DOCTYPE html>
        <html>
        <head><title>Watch Show - Apple TV</title></head>
        <body>
          <apple-tv-plus-player>
            <amp-video-player-internal id="amp-internal"></amp-video-player-internal>
          </apple-tv-plus-player>
          <script>
            const hostEl = document.getElementById('amp-internal');
            const shadow = hostEl.attachShadow({ mode: 'open' });
            const v = document.createElement('video');
            v.id = 'apple-music-video-player';
            shadow.appendChild(v);

            window.__mmsSupported = typeof window.ManagedMediaSource === 'function';
            window.__mmsOpenFired = false;
            window.__pickerCalls = 0;

            if (window.__mmsSupported) {
                const mms = new ManagedMediaSource();
                window.__mms = mms;
                mms.addEventListener('sourceopen', () => {
                    window.__mmsOpenFired = true;
                });
                v.disableRemotePlayback = true;
                const src = document.createElement('source');
                src.src = URL.createObjectURL(mms);
                v.appendChild(src);
                v.load();
            }
            window.__ytmacTestVideo = v;
            v.webkitShowPlaybackTargetPicker = () => {
                window.__pickerCalls += 1;
            };
          </script>
        </body>
        </html>
        """

        try await host.loadFixture(
            html: appleTVHTML,
            baseURL: URL(string: "https://tv.apple.com/us/show/small-prophets/umc.cmc.1")!
        )

        let mmsResult = try await host.callAsync("""
        window.__ytmacApplyRuntime && window.__ytmacApplyRuntime();
        const v = window.__ytmacTestVideo;
        v.dispatchEvent(new Event('loadedmetadata', { bubbles: false }));
        const deadline = Date.now() + 3000;
        while (!window.__mmsOpenFired && Date.now() < deadline) {
            await new Promise((r) => setTimeout(r, 30));
        }
        return {
            mmsSupported: window.__mmsSupported,
            openFired: window.__mmsOpenFired,
            mmsReadyState: window.__mms ? window.__mms.readyState : 'missing',
            disableRemotePlayback: v.disableRemotePlayback,
            airPlayAttr: v.getAttribute('x-webkit-airplay')
        };
        """) as? [String: Any]

        XCTAssertEqual(mmsResult?["mmsSupported"] as? Bool, true)
        XCTAssertEqual(mmsResult?["openFired"] as? Bool, true)
        XCTAssertEqual(mmsResult?["mmsReadyState"] as? String, "open")
        XCTAssertEqual(mmsResult?["disableRemotePlayback"] as? Bool, true)
        XCTAssertNil(mmsResult?["airPlayAttr"] as? String)

        let pickerBlockedResult = try await host.eval(EnhancementScript.showAirPlayPickerScript) as? String
        XCTAssertEqual(pickerBlockedResult, "mse_unsupported")

        let postPickerState = try await host.eval("""
        (() => ({
            pickerCalls: window.__pickerCalls,
            disableRemotePlayback: window.__ytmacTestVideo.disableRemotePlayback,
            airPlayAttr: window.__ytmacTestVideo.getAttribute('x-webkit-airplay'),
            mmsReadyState: window.__mms ? window.__mms.readyState : 'missing'
        }))()
        """) as? [String: Any]

        XCTAssertEqual((postPickerState?["pickerCalls"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual(postPickerState?["disableRemotePlayback"] as? Bool, true)
        XCTAssertNil(postPickerState?["airPlayAttr"] as? String)
        XCTAssertEqual(postPickerState?["mmsReadyState"] as? String, "open")

        // Case C: ManagedMediaSource with disableRemotePlayback = false + alternate HTTPS <source>
        // invokes picker, returns `ok`, and still does NOT mutate `x-webkit-airplay`.
        let altSourceHTML = """
        <!DOCTYPE html>
        <html>
        <body>
          <video id="alt-v"></video>
          <script>
            const v = document.getElementById('alt-v');
            v.disableRemotePlayback = false;
            const mms = new ManagedMediaSource();
            v.srcObject = mms;
            const alt = document.createElement('source');
            alt.type = 'application/vnd.apple.mpegurl';
            alt.src = 'https://example.invalid/alt.m3u8';
            v.appendChild(alt);
            window.__pickerCalls = 0;
            v.webkitShowPlaybackTargetPicker = () => {
                window.__pickerCalls += 1;
            };
            Object.defineProperty(v, 'webkitWirelessVideoPlaybackDisabled', {
                value: true,
                configurable: true
            });
            window.__ytmacAltVideo = v;
          </script>
        </body>
        </html>
        """

        try await host.loadFixture(
            html: altSourceHTML,
            baseURL: URL(string: "https://tv.apple.com/us/show/small-prophets/umc.cmc.1")!
        )

        let altPickerResult = try await host.eval(EnhancementScript.showAirPlayPickerScript) as? String
        let altPostState = try await host.eval("""
        (() => ({
            pickerCalls: window.__pickerCalls,
            airPlayAttr: window.__ytmacAltVideo.getAttribute('x-webkit-airplay')
        }))()
        """) as? [String: Any]

        XCTAssertEqual(altPickerResult, "ok")
        XCTAssertEqual((altPostState?["pickerCalls"] as? NSNumber)?.intValue, 1)
        XCTAssertNil(altPostState?["airPlayAttr"] as? String)

        // Case D: Explicit `x-webkit-airplay="deny"` is preserved and picker returns `mse_unsupported` with 0 calls.
        let denyHTML = """
        <!DOCTYPE html>
        <html>
        <body>
          <video id="deny-v" x-webkit-airplay="deny" src="https://example.invalid/stream.mp4"></video>
          <script>
            const v = document.getElementById('deny-v');
            window.__pickerCalls = 0;
            v.webkitShowPlaybackTargetPicker = () => {
                window.__pickerCalls += 1;
            };
            window.__ytmacDenyVideo = v;
          </script>
        </body>
        </html>
        """

        try await host.loadFixture(
            html: denyHTML,
            baseURL: URL(string: "https://tv.apple.com/us/show/small-prophets/umc.cmc.1")!
        )

        let denyPickerResult = try await host.eval(EnhancementScript.showAirPlayPickerScript) as? String
        let denyPostState = try await host.eval("""
        (() => ({
            pickerCalls: window.__pickerCalls,
            airPlayAttr: window.__ytmacDenyVideo.getAttribute('x-webkit-airplay')
        }))()
        """) as? [String: Any]

        XCTAssertEqual(denyPickerResult, "mse_unsupported")
        XCTAssertEqual((denyPostState?["pickerCalls"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual(denyPostState?["airPlayAttr"] as? String, "deny")

        // Case E: Standard YouTube non-MMS <video> still receives `x-webkit-airplay="allow"` and opens picker.
        let standardYTHTML = """
        <!DOCTYPE html>
        <html>
        <head><title>Standard Video - YouTube</title></head>
        <body>
          <div id="movie_player">
            <video class="html5-main-video" id="std-v" src="https://example.invalid/stream.mp4"></video>
          </div>
          <script>
            const v = document.getElementById('std-v');
            window.__pickerCalls = 0;
            v.webkitShowPlaybackTargetPicker = () => {
                window.__pickerCalls += 1;
            };
            Object.defineProperty(v, 'webkitWirelessVideoPlaybackDisabled', {
                value: true,
                configurable: true
            });
            window.__ytmacStdVideo = v;
          </script>
        </body>
        </html>
        """

        try await host.loadFixture(
            html: standardYTHTML,
            baseURL: URL(string: "https://www.youtube.com/watch?v=dQw4w9WgXcQ")!
        )

        _ = try await host.eval("""
        (() => {
            window.__ytmacApplyRuntime && window.__ytmacApplyRuntime();
            window.__ytmacStdVideo.dispatchEvent(new Event('loadedmetadata', { bubbles: false }));
        })()
        """)
        let stdPickerResult = try await host.eval(EnhancementScript.showAirPlayPickerScript) as? String
        let stdPostState = try await host.eval("""
        (() => ({
            pickerCalls: window.__pickerCalls,
            airPlayAttr: window.__ytmacStdVideo.getAttribute('x-webkit-airplay')
        }))()
        """) as? [String: Any]

        XCTAssertEqual(stdPickerResult, "ok")
        XCTAssertEqual((stdPostState?["pickerCalls"] as? NSNumber)?.intValue, 1)
        XCTAssertEqual(stdPostState?["airPlayAttr"] as? String, "allow")

        // Also verify under real WebKit `allowsAirPlay: false` (where native `webkitWirelessVideoPlaybackDisabled === true`)
        // that standard YouTube non-MMS <video> still receives `x-webkit-airplay="allow"` and opens the picker.
        let airPlayDisabledHost = OfflineFixtureHost(
            size: NSSize(width: 1280, height: 800),
            config: DistractionFreeConfig(),
            allowsAirPlay: false
        )
        defer { airPlayDisabledHost.teardown() }

        try await airPlayDisabledHost.loadFixture(
            html: standardYTHTML,
            baseURL: URL(string: "https://www.youtube.com/watch?v=dQw4w9WgXcQ")!
        )
        _ = try await airPlayDisabledHost.eval("""
        (() => {
            window.__ytmacApplyRuntime && window.__ytmacApplyRuntime();
            window.__ytmacStdVideo.dispatchEvent(new Event('loadedmetadata', { bubbles: false }));
        })()
        """)
        let airPlayOffPickerResult = try await airPlayDisabledHost.eval(EnhancementScript.showAirPlayPickerScript) as? String
        let airPlayOffPostState = try await airPlayDisabledHost.eval("""
        (() => ({
            pickerCalls: window.__pickerCalls,
            airPlayAttr: window.__ytmacStdVideo.getAttribute('x-webkit-airplay')
        }))()
        """) as? [String: Any]

        XCTAssertEqual(airPlayOffPickerResult, "ok")
        XCTAssertEqual((airPlayOffPostState?["pickerCalls"] as? NSNumber)?.intValue, 1)
        XCTAssertEqual(airPlayOffPostState?["airPlayAttr"] as? String, "allow")

        // Case F: Explicit `x-webkit-wirelessvideoplaybackdisabled` DOM attribute is preserved
        // and picker returns `mse_unsupported` with 0 calls.
        let wirelessDisabledHTML = """
        <!DOCTYPE html>
        <html>
        <body>
          <video id="wireless-attr-v" x-webkit-wirelessvideoplaybackdisabled src="https://example.invalid/stream.mp4"></video>
          <script>
            const v = document.getElementById('wireless-attr-v');
            window.__pickerCalls = 0;
            v.webkitShowPlaybackTargetPicker = () => {
                window.__pickerCalls += 1;
            };
            window.__ytmacWirelessDisabledVideo = v;
          </script>
        </body>
        </html>
        """

        try await host.loadFixture(
            html: wirelessDisabledHTML,
            baseURL: URL(string: "https://tv.apple.com/us/show/small-prophets/umc.cmc.1")!
        )

        _ = try await host.eval("""
        (() => {
            window.__ytmacApplyRuntime && window.__ytmacApplyRuntime();
            window.__ytmacWirelessDisabledVideo.dispatchEvent(new Event('loadedmetadata', { bubbles: false }));
        })()
        """)
        let wirelessDisabledPickerResult = try await host.eval(EnhancementScript.showAirPlayPickerScript) as? String
        let wirelessDisabledPostState = try await host.eval("""
        (() => ({
            pickerCalls: window.__pickerCalls,
            hasWirelessDisabledAttr: window.__ytmacWirelessDisabledVideo.hasAttribute('x-webkit-wirelessvideoplaybackdisabled'),
            airPlayAttr: window.__ytmacWirelessDisabledVideo.getAttribute('x-webkit-airplay')
        }))()
        """) as? [String: Any]

        XCTAssertEqual(wirelessDisabledPickerResult, "mse_unsupported")
        XCTAssertEqual((wirelessDisabledPostState?["pickerCalls"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual(wirelessDisabledPostState?["hasWirelessDisabledAttr"] as? Bool, true)
        XCTAssertNil(wirelessDisabledPostState?["airPlayAttr"] as? String)
    }
}
