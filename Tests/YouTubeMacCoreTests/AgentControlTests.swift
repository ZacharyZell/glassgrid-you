import XCTest
@testable import YouTubeMacCore

final class AgentControlTests: XCTestCase {
    // MARK: - 1. URL Routing Self-Reentry Block & EnhancementScript Invariants

    func testWebKitNavigationBlocksCustomAppSchemes() {
        let youtubePage = URL(string: "https://www.youtube.com/watch?v=abc")!
        let companionPage = URL(string: "https://www.twitch.tv/live")!

        for schemeURL in [
            URL(string: "glassgridyou://action/pause")!,
            URL(string: "glassgridyou://watch?v=dQw4w9WgXcQ")!,
            URL(string: "youtubemac://action/play")!
        ] {
            XCTAssertEqual(
                YouTubeURLRouter.routeNavigation(
                    url: schemeURL,
                    currentPageURL: youtubePage,
                    isUserLinkClick: true,
                    openExternalLinksInBrowser: true,
                    redirectShortsToWatch: true,
                    routingMode: .youtube
                ),
                .block
            )
            XCTAssertEqual(
                YouTubeURLRouter.routeNavigation(
                    url: schemeURL,
                    currentPageURL: companionPage,
                    isUserLinkClick: false,
                    openExternalLinksInBrowser: true,
                    redirectShortsToWatch: true,
                    routingMode: .companion
                ),
                .block
            )
        }
    }

    func testEnhancementScriptPlayAndChapters() {
        XCTAssertTrue(EnhancementScript.playScript.contains("playVideo"))
        XCTAssertTrue(EnhancementScript.playScript.contains("v.play()"))
        let bootstrap = EnhancementScript.bootstrapScript(config: DistractionFreeConfig())
        XCTAssertTrue(bootstrap.contains("description: cappedDescription"))
        XCTAssertFalse(bootstrap.contains(":has("))
        XCTAssertFalse(bootstrap.contains("MutationObserver"))
        XCTAssertFalse(bootstrap.contains("AudioContext"))
        XCTAssertFalse(bootstrap.contains("ytInitialPlayerResponse"))
    }

    // MARK: - 2. Security, Constant-Time Compare, Sanitization & SSRF/URL Validation

    func testConstantTimeEqual() {
        XCTAssertTrue(AgentSecurity.constantTimeEqual("secret-token-123", "secret-token-123"))
        XCTAssertFalse(AgentSecurity.constantTimeEqual("secret-token-123", "secret-token-124"))
        XCTAssertFalse(AgentSecurity.constantTimeEqual("short", "much-longer-token"))
        XCTAssertTrue(AgentSecurity.constantTimeEqual("", ""))
    }

    func testSanitizeWebTextStripsControlAndBidiAndCapsLength() {
        let dirty = "Hello\u{0000}\u{0007} \u{202E}evil\u{2066}\n\n\n\nWorld"
        let (cleaned, truncated) = AgentSecurity.sanitizeWebText(dirty, maxLength: 100)
        XCTAssertFalse(truncated)
        XCTAssertEqual(cleaned, "Hello evil\n\nWorld")

        let long = String(repeating: "a", count: 4500)
        let (capped, wasTruncated) = AgentSecurity.sanitizeWebText(long, maxLength: AgentSecurity.maxVideoDescriptionLength)
        XCTAssertTrue(wasTruncated)
        XCTAssertEqual(capped.count, 4000)
    }

    func testValidateURLHardening() {
        // Blocked under all tiers
        let alwaysBlocked = [
            "",
            "http://www.youtube.com/watch?v=123",
            "file:///etc/passwd",
            "javascript:alert(1)",
            "data:text/html,hi",
            "https://user:pass@www.youtube.com/",
            "https://localhost/watch",
            "https://foo.localhost/",
            "https://mybox.local/",
            "https://metadata.internal/",
            "https://127.0.0.1/mcp",
            "https://169.254.169.254/latest/meta-data",
            "https://[::1]/",
            "https://2130706433/",
            "https://0x7f000001/",
            "https://www.youtube.com./watch?v=123",
            "https://foo..bar.com/",
            "https://accounts.google.com/ServiceLogin",
            "https://myaccount.google.com/",
            "https://www.youtube.com/redirect?q=https://evil.com",
            "https://www.youtube.com/logout",
            "https://www.twitch.tv/signout",
            "https://auth.hulu.com/web/login"
        ]
        for raw in alwaysBlocked {
            if case .success = AgentSecurity.validateURL(raw, tier: .fullControl) {
                XCTFail("Expected URL to be blocked even in fullControl: \(raw)")
            }
        }

        // YouTube & catalog streaming services allowed in playbackAndNavigation
        XCTAssertTrue((try? AgentSecurity.validateURL("https://www.youtube.com/watch?v=dQw4w9WgXcQ", tier: .playbackAndNavigation).get()) != nil)
        XCTAssertTrue((try? AgentSecurity.validateURL("https://tv.youtube.com/live", tier: .playbackAndNavigation).get()) != nil)
        XCTAssertTrue((try? AgentSecurity.validateURL("https://www.twitch.tv/esl", tier: .playbackAndNavigation).get()) != nil)

        // Arbitrary public HTTPS Companion domain blocked in playbackAndNavigation, allowed in fullControl
        if case .failure(let err) = AgentSecurity.validateURL("https://www.nasa.gov/", tier: .playbackAndNavigation) {
            XCTAssertEqual(err, .tierRestrictedCompanionDomain)
        } else {
            XCTFail("Expected arbitrary Companion domain to require fullControl")
        }
        XCTAssertTrue((try? AgentSecurity.validateURL("https://www.nasa.gov/", tier: .fullControl).get()) != nil)

        // Read-only rejects all URL navigation
        if case .success = AgentSecurity.validateURL("https://www.youtube.com/", tier: .readOnly) {
            XCTFail("readOnly must reject URLs")
        }
    }

    // MARK: - 3. MCP Protocol & Permission Matrix

    func testMCPProtocolDiscoveryAndToolsCall() async throws {
        let handler = MCPProtocolHandler()
        let executor = MockAgentExecutor(enabled: true, tier: .playbackAndNavigation)
        let ctx = AgentRequestContext(source: .mcpStdio, clientName: "test")

        // Initialize
        XCTAssertEqual(handler.serverVersion, "1.10.1")
        let initReq = Data(#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}"#.utf8)
        if case .reply(let replyData) = await handler.handleMessageData(initReq, context: ctx, executor: executor),
           let decoded = try? JSONValue.decode(from: replyData) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["protocolVersion"]?.stringValue, "2025-06-18")
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["serverInfo"]?.objectValue?["version"]?.stringValue, "1.10.1")
        } else {
            XCTFail("Expected initialize reply")
        }

        // Notification returns noResponse
        let notifReq = Data(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#.utf8)
        let notifRes = await handler.handleMessageData(notifReq, context: ctx, executor: executor)
        XCTAssertEqual(notifRes, .noResponse)

        // tools/list returns all 50 tools with annotations
        let listReq = Data(#"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#.utf8)
        if case .reply(let listData) = await handler.handleMessageData(listReq, context: ctx, executor: executor),
           let decoded = try? JSONValue.decode(from: listData),
           let tools = decoded.objectValue?["result"]?.objectValue?["tools"]?.arrayValue {
            XCTAssertEqual(tools.count, 50)
        } else {
            XCTFail("Expected 50 tools from tools/list")
        }

        // resources/list returns all 5 resources
        let resListReq = Data(#"{"jsonrpc":"2.0","id":3,"method":"resources/list"}"#.utf8)
        if case .reply(let resData) = await handler.handleMessageData(resListReq, context: ctx, executor: executor),
           let decoded = try? JSONValue.decode(from: resData),
           let resources = decoded.objectValue?["result"]?.objectValue?["resources"]?.arrayValue {
            XCTAssertEqual(resources.count, 5)
        } else {
            XCTFail("Expected 5 resources from resources/list")
        }

        // Tier 2 succeeds under playbackAndNavigation
        let playReq = Data(#"{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"playback_control","arguments":{"action":"pause"}}}"#.utf8)
        if case .reply(let playData) = await handler.handleMessageData(playReq, context: ctx, executor: executor),
           let decoded = try? JSONValue.decode(from: playData),
           let result = decoded.objectValue?["result"]?.objectValue {
            XCTAssertEqual(result["isError"]?.boolValue, false)
            XCTAssertEqual(result["structuredContent"]?.objectValue?["ok"]?.boolValue, true)
        } else {
            XCTFail("Expected tools/call reply")
        }

        // Tier 3 denied under playbackAndNavigation -> isError: true
        let closeReq = Data(#"{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"manage_tabs","arguments":{"action":"close"}}}"#.utf8)
        if case .reply(let closeData) = await handler.handleMessageData(closeReq, context: ctx, executor: executor),
           let decoded = try? JSONValue.decode(from: closeData),
           let result = decoded.objectValue?["result"]?.objectValue {
            XCTAssertEqual(result["isError"]?.boolValue, true)
            XCTAssertEqual(result["structuredContent"]?.objectValue?["errorCode"]?.stringValue, "permission_denied")
        } else {
            XCTFail("Expected permission_denied tool error")
        }

        // Batch rejected on 2025-06-18
        let batchReq = Data(#"[{"jsonrpc":"2.0","id":6,"method":"ping"}]"#.utf8)
        let batchRes = await handler.handleMessageData(batchReq, httpProtocolVersion: "2025-06-18", context: ctx, executor: executor)
        XCTAssertEqual(batchRes, .batchRejected)

        // Unknown resource returns -32002
        let readUnknown = Data(#"{"jsonrpc":"2.0","id":7,"method":"resources/read","params":{"uri":"glassgrid://nope"}}"#.utf8)
        if case .reply(let errData) = await handler.handleMessageData(readUnknown, context: ctx, executor: executor),
           let decoded = try? JSONValue.decode(from: errData) {
            XCTAssertEqual(decoded.objectValue?["error"]?.objectValue?["code"]?.intValue, -32002)
        } else {
            XCTFail("Expected -32002 JSON-RPC error")
        }
    }

    // MARK: - 4. IPC Framing & Socket Path Resolution

    func testIPCFrameCodecAndSocketPath() throws {
        let p1 = Data(#"{"hello":"world"}"#.utf8)
        let p2 = Data(#"{"second":2}"#.utf8)
        let f1 = try AgentIPCFrameCodec.encode(p1)
        let f2 = try AgentIPCFrameCodec.encode(p2)

        let combined = f1 + f2
        // Split across arbitrary chunk boundary
        var streamBuf = Data(combined.prefix(6))
        XCTAssertEqual(try AgentIPCFrameCodec.extractFrames(from: &streamBuf), [])
        streamBuf.append(combined.dropFirst(6))
        let extracted = try AgentIPCFrameCodec.extractFrames(from: &streamBuf)
        XCTAssertEqual(extracted, [p1, p2])
        XCTAssertTrue(streamBuf.isEmpty)

        // Reject 0-length frame
        var zeroBuf = Data([0, 0, 0, 0])
        XCTAssertThrowsError(try AgentIPCFrameCodec.extractFrames(from: &zeroBuf))

        // Reject > maxFrameBytes
        let oversized = Data(repeating: 0x41, count: AgentIPCFrameCodec.maxFrameBytes + 1)
        XCTAssertThrowsError(try AgentIPCFrameCodec.encode(oversized))

        // Normal path & long-HOME fallback
        let normal = AgentSocketPath.resolve(homeDirectory: "/Users/alice", darwinUserTempDir: "/var/folders/xx/T")
        XCTAssertFalse(normal.usedTempFallback)
        XCTAssertEqual(normal.socketPath, "/Users/alice/Library/Application Support/GlassGridYou/v1.sock")

        let longHome = "/Users/" + String(repeating: "longuser", count: 12)
        let fallback = AgentSocketPath.resolve(homeDirectory: longHome, darwinUserTempDir: "/var/folders/xx/T")
        XCTAssertTrue(fallback.usedTempFallback)
        XCTAssertEqual(fallback.socketPath, "/var/folders/xx/T/gg/v1.sock")
        XCTAssertLessThanOrEqual(fallback.socketPath.utf8.count, AgentSocketPath.maxSunPathUTF8Bytes)
    }

    // MARK: - 5. Streamable HTTP Parser, Security Validator, Session LRU & Rate Limiter

    func testHTTPParserAndSecurityValidator() {
        let token = "0123456789abcdef0123456789abcdef"
        let body = #"{"jsonrpc":"2.0","id":1,"method":"ping"}"#
        let validRaw = "POST /mcp HTTP/1.1\r\nHost: 127.0.0.1:41773\r\nAuthorization: Bearer \(token)\r\nContent-Type: application/json\r\nMCP-Protocol-Version: 2025-06-18\r\nContent-Length: \(body.utf8.count)\r\n\r\n\(body)"

        guard case .parsed(let parsed) = AgentHTTPParser.parse(buffer: Data(validRaw.utf8)) else {
            return XCTFail("Expected valid HTTP parse")
        }
        XCTAssertEqual(
            AgentHTTPRequestValidator.validate(parsed, expectedPort: 41773, expectedBearerToken: token),
            .valid(protocolVersion: "2025-06-18")
        )

        // Reject Origin header (CSRF)
        let originRaw = "POST /mcp HTTP/1.1\r\nHost: 127.0.0.1:41773\r\nOrigin: https://evil.com\r\nAuthorization: Bearer \(token)\r\nContent-Type: application/json\r\nContent-Length: \(body.utf8.count)\r\n\r\n\(body)"
        if case .parsed(let req) = AgentHTTPParser.parse(buffer: Data(originRaw.utf8)),
           case .rejected(let code, _, _) = AgentHTTPRequestValidator.validate(req, expectedPort: 41773, expectedBearerToken: token) {
            XCTAssertEqual(code, 403)
        } else {
            XCTFail("Expected 403 for Origin header")
        }

        // Reject DNS rebinding Host
        let badHostRaw = "POST /mcp HTTP/1.1\r\nHost: evil.com:41773\r\nAuthorization: Bearer \(token)\r\nContent-Type: application/json\r\nContent-Length: \(body.utf8.count)\r\n\r\n\(body)"
        if case .parsed(let req) = AgentHTTPParser.parse(buffer: Data(badHostRaw.utf8)),
           case .rejected(let code, _, _) = AgentHTTPRequestValidator.validate(req, expectedPort: 41773, expectedBearerToken: token) {
            XCTAssertEqual(code, 403)
        } else {
            XCTFail("Expected 403 for non-loopback Host")
        }

        // Reject bad Bearer token
        let badAuthRaw = "POST /mcp HTTP/1.1\r\nHost: localhost:41773\r\nAuthorization: Bearer wrong\r\nContent-Type: application/json\r\nContent-Length: \(body.utf8.count)\r\n\r\n\(body)"
        if case .parsed(let req) = AgentHTTPParser.parse(buffer: Data(badAuthRaw.utf8)),
           case .rejected(let code, _, _) = AgentHTTPRequestValidator.validate(req, expectedPort: 41773, expectedBearerToken: token) {
            XCTAssertEqual(code, 401)
        } else {
            XCTFail("Expected 401 for wrong Bearer")
        }

        // GET /mcp -> 405
        let getRaw = "GET /mcp HTTP/1.1\r\nHost: 127.0.0.1:41773\r\n\r\n"
        if case .parsed(let req) = AgentHTTPParser.parse(buffer: Data(getRaw.utf8)),
           case .rejected(let code, _, let extra) = AgentHTTPRequestValidator.validate(req, expectedPort: 41773, expectedBearerToken: token) {
            XCTAssertEqual(code, 405)
            XCTAssertEqual(extra["Allow"], "POST, DELETE")
        } else {
            XCTFail("Expected 405 on GET /mcp")
        }

        // Transfer-Encoding rejected (anti-smuggling)
        let teRaw = "POST /mcp HTTP/1.1\r\nHost: 127.0.0.1:41773\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n"
        if case .error(let code, _) = AgentHTTPParser.parse(buffer: Data(teRaw.utf8)) {
            XCTAssertEqual(code, 501)
        } else {
            XCTFail("Expected 501 for Transfer-Encoding")
        }

        // Duplicate protected header rejected
        let dupRaw = "POST /mcp HTTP/1.1\r\nHost: 127.0.0.1:41773\r\nHost: evil.com\r\n\r\n"
        if case .error(let code, _) = AgentHTTPParser.parse(buffer: Data(dupRaw.utf8)) {
            XCTAssertEqual(code, 400)
        } else {
            XCTFail("Expected 400 for duplicate Host")
        }
    }

    func testHTTPSessionStoreLRUAndRateLimiter() {
        var store = AgentHTTPSessionStore(capacity: 2, ttlSeconds: 3600)
        let s1 = store.createSession(idOverride: "s1")
        let s2 = store.createSession(idOverride: "s2")
        XCTAssertTrue(store.validateAndTouch(s1)) // s2 is now LRU
        let s3 = store.createSession(idOverride: "s3")
        XCTAssertFalse(store.validateAndTouch(s2))
        XCTAssertTrue(store.validateAndTouch(s1))
        XCTAssertTrue(store.validateAndTouch(s3))
        XCTAssertTrue(store.delete(s1))
        XCTAssertFalse(store.validateAndTouch(s1))

        var limiter = AgentRateLimiter(capacity: 2, requestsPerMinute: 60, now: Date(timeIntervalSince1970: 1000))
        XCTAssertTrue(limiter.tryConsume(now: Date(timeIntervalSince1970: 1000)))
        XCTAssertTrue(limiter.tryConsume(now: Date(timeIntervalSince1970: 1000)))
        XCTAssertFalse(limiter.tryConsume(now: Date(timeIntervalSince1970: 1000)))
        XCTAssertTrue(limiter.tryConsume(now: Date(timeIntervalSince1970: 1001.5)))
    }

    // MARK: - 6. URL Action Parser

    func testURLActionParserSafety() {
        XCTAssertTrue(AgentURLActionParser.isActionURL(URL(string: "glassgridyou://action/pause")!))
        XCTAssertFalse(AgentURLActionParser.isActionURL(URL(string: "glassgridyou://watch?v=abc")!))

        if case .success(let parsed) = AgentURLActionParser.parse(URL(string: "glassgridyou://action/seek?delta=-15")!) {
            XCTAssertEqual(parsed.toolName, "seek_playback")
            XCTAssertEqual(parsed.arguments["delta_seconds"]?.doubleValue, -15)
        } else {
            XCTFail("Expected valid seek action")
        }

        // Arbitrary open URL or Tier 3 verbs are blocked
        if case .success = AgentURLActionParser.parse(URL(string: "glassgridyou://action/open?url=https://evil.com")!) {
            XCTFail("open verb must not be exposed via URL action")
        }
        if case .success = AgentURLActionParser.parse(URL(string: "glassgridyou://action/manage_tabs?action=close")!) {
            XCTFail("Tier 3 verb must not be exposed via URL action")
        }

        // v1.4.0 Multiview sync_all and Ghost Mode URL actions
        if case .success(let syncAction) = AgentURLActionParser.parse(URL(string: "glassgridyou://action/multiview?action=sync_all")!) {
            XCTAssertEqual(syncAction.toolName, "sync_multiview_all")
            XCTAssertEqual(syncAction.arguments, [:])
        } else {
            XCTFail("Expected multiview?action=sync_all to parse")
        }

        if case .success(let ghostToggle) = AgentURLActionParser.parse(URL(string: "glassgridyou://action/ghost-mode")!) {
            XCTAssertEqual(ghostToggle.toolName, "toggle_ghost_mode")
            XCTAssertEqual(ghostToggle.arguments, [:])
        } else {
            XCTFail("Expected ghost-mode URL action to parse")
        }

        if case .success(let ghostEnable) = AgentURLActionParser.parse(URL(string: "glassgridyou://action/ghost-mode?enabled=true")!) {
            XCTAssertEqual(ghostEnable.toolName, "toggle_ghost_mode")
            XCTAssertEqual(ghostEnable.arguments["enabled"]?.boolValue, true)
        } else {
            XCTFail("Expected ghost-mode?enabled=true URL action to parse")
        }
    }

    // MARK: - 7. MCP Client Config Mergers (JSON & TOML)

    func testJSONMergerPreservesSiblingsAndFailsClosed() throws {
        let initial = Data(#"{"theme":"dark","mcpServers":{"other":{"command":"uvx"}}}"#.utf8)
        let mergedData = try MCPClientConfigMerger.mergeJSONConfig(
            existing: initial,
            serverObject: MCPClientConfigMerger.stdioServerObject(binaryPath: "/Applications/GlassGrid You.app/Contents/MacOS/glassgrid")
        )
        let mergedText = String(data: mergedData, encoding: .utf8)!
        XCTAssertTrue(mergedText.contains("/Applications/GlassGrid You.app/Contents/MacOS/glassgrid"))
        XCTAssertFalse(mergedText.contains("\\/"))
        XCTAssertTrue(mergedText.contains("\"other\""))
        XCTAssertTrue(mergedText.contains("\"theme\""))

        let removedData = try MCPClientConfigMerger.removeJSONConfig(existing: mergedData)
        XCTAssertNil(MCPClientConfigMerger.inspectJSONServer(existing: removedData))
        XCTAssertNotNil(MCPClientConfigMerger.inspectJSONServer(existing: removedData, serverKey: "other"))

        XCTAssertThrowsError(try MCPClientConfigMerger.mergeJSONConfig(existing: Data("{not json".utf8), serverObject: [:]))
    }

    func testTOMLMergerHandlesMultilineCommentsAndSubtables() throws {
        let existing = """
        # Grok CLI user config
        model = "grok-code-fast-1"

        [prompts]
        banner = \"\"\"
        [mcp_servers.glassgrid-you]
        this is inside a multiline string and must NOT be stripped!
        \"\"\"

        [mcp_servers.filesystem]
        command = "npx"
        args = ["-y", "fs"]

        [mcp_servers."glassgrid-you"]
        command = "/old/path"
        args = ["mcp"]

        [mcp_servers."glassgrid-you".headers]
        Authorization = "Bearer old"
        """

        let merged = try MCPClientConfigMerger.mergeTOMLConfig(
            existing: existing,
            mode: .stdio,
            binaryPath: "/Applications/GlassGrid You.app/Contents/MacOS/glassgrid"
        )
        XCTAssertTrue(merged.contains("# Grok CLI user config"))
        XCTAssertTrue(merged.contains("this is inside a multiline string and must NOT be stripped!"))
        XCTAssertTrue(merged.contains("[mcp_servers.filesystem]"))
        XCTAssertFalse(merged.contains("/old/path"))
        XCTAssertFalse(merged.contains("Bearer old"))
        XCTAssertTrue(merged.contains("command = \"/Applications/GlassGrid You.app/Contents/MacOS/glassgrid\""))

        let removed = try MCPClientConfigMerger.removeTOMLConfig(existing: merged)
        XCTAssertFalse(removed.contains("/Applications/GlassGrid You.app/Contents/MacOS/glassgrid"))
        XCTAssertTrue(removed.contains("[mcp_servers.filesystem]"))

        // Gemini HTTP uses httpUrl vs Antigravity url
        let geminiHTTP = MCPClientConfigMerger.generateSnippet(
            for: .geminiCLI,
            mode: .streamableHTTP,
            binaryPath: "/Applications/GlassGrid You.app/Contents/MacOS/glassgrid",
            httpPort: 41773,
            bearerToken: "tok"
        )
        XCTAssertTrue(geminiHTTP.contains("\"httpUrl\""))
    }

    // MARK: - 10. All-18-Services Security Matrix & Crunchyroll URL Actions

    func testAll18ServicesURLSecurityMatrixAndCrunchyrollURLAction() {
        for service in StreamingServiceCatalog.all {
            if case .failure(let err) = AgentSecurity.validateURL(service.homeURLString, tier: .playbackAndNavigation) {
                XCTFail("Expected homeURL to be allowed for \(service.id) (\(service.homeURLString)): \(err)")
            }
            if service.signInURL != service.homeURL {
                if case .failure(let err) = AgentSecurity.validateURL(service.signInURLString, tier: .fullControl) {
                    XCTAssertEqual(err, .blockedAuthOrLogoutRoute, "Unexpected error kind for \(service.id) signInURL")
                } else {
                    XCTFail("Expected signInURL to be blocked for \(service.id): \(service.signInURLString)")
                }
            }
        }

        let explicitAllowed = [
            "https://www.amazon.com/gp/video/storefront",
            "https://www.primevideo.com/storefront",
            "https://www.amazon.co.uk/gp/video/storefront",
            "https://www.netflix.com/browse",
            "https://www.crunchyroll.com/discover",
            "https://www.crunchyroll.com/watch/G12345/ep-1"
        ]
        for raw in explicitAllowed {
            if case .failure(let err) = AgentSecurity.validateURL(raw, tier: .playbackAndNavigation) {
                XCTFail("Expected URL to be allowed in playbackAndNavigation (\(raw)): \(err)")
            }
        }

        let explicitBlocked = [
            "https://www.amazon.com/ap/signin",
            "https://www.amazon.com/ap/signin?openid.mode=checkid_setup",
            "https://www.amazon.com/ax/claim?arb=test",
            "https://www.amazon.com/ap/mfa",
            "https://www.amazon.com/gp/cart/view.html",
            "https://www.amazon.com/gp/aws/cart/add.html?ASIN.1=B000",
            "https://www.amazon.com/gp/checkoutportal/enter-checkout.html",
            "https://www.amazon.com/cpe/managepaymentmethods",
            "https://www.amazon.com/gp/flex/sign-out.html",
            "https://www.amazon.com/gp/sign-in.html",
            "https://www.primevideo.com/region/na/ap/signin",
            "https://na.account.amazon.com/",
            "https://www.netflix.com/login",
            "https://www.crunchyroll.com/login",
            "https://www.crunchyroll.com/es-es/login",
            "https://www.crunchyroll.com/pt-br/login",
            "https://sso.crunchyroll.com/login",
            "https://www.twitch.tv/login",
            "https://www.peacocktv.com/signin"
        ]
        for raw in explicitBlocked {
            if case .failure(let err) = AgentSecurity.validateURL(raw, tier: .fullControl) {
                XCTAssertEqual(err, .blockedAuthOrLogoutRoute, "Expected blockedAuthOrLogoutRoute for \(raw)")
            } else {
                XCTFail("Expected URL to be blocked in fullControl: \(raw)")
            }
        }

        let parsedAction = AgentURLActionParser.parse(URL(string: "glassgridyou://action/service?id=crunchyroll")!)
        if case .success(let req) = parsedAction {
            XCTAssertEqual(req.toolName, "open_service")
            XCTAssertEqual(req.arguments["service_id"]?.stringValue, "crunchyroll")
        } else {
            XCTFail("Expected crunchyroll URL action to parse cleanly")
        }
    }

    func testMCPCatalogPreservesSurfaceAndExposesCleanBoxAndGridControls() {
        XCTAssertEqual(AgentToolCatalog.tools.count, 50)
        XCTAssertEqual(AgentToolCatalog.resources.count, 5)

        let transcriptTool = AgentToolCatalog.tool(named: "get_transcript")
        XCTAssertNotNil(transcriptTool)
        XCTAssertEqual(transcriptTool?.requiredTier, .readOnly)
        XCTAssertEqual(transcriptTool?.readOnlyHint, true)
        XCTAssertEqual(transcriptTool?.idempotentHint, true)

        let syncTool = AgentToolCatalog.tool(named: "sync_multiview_all")
        XCTAssertEqual(syncTool?.requiredTier, .playbackAndNavigation)

        let ghostTool = AgentToolCatalog.tool(named: "toggle_ghost_mode")
        XCTAssertEqual(ghostTool?.requiredTier, .playbackAndNavigation)

        let bookmarkTool = AgentToolCatalog.tool(named: "add_bookmark")
        XCTAssertEqual(bookmarkTool?.requiredTier, .fullControl)

        let miniTool = AgentToolCatalog.tool(named: "mini_player_control")
        XCTAssertNotNil(miniTool)
        let sizePresetSchema = miniTool?.inputSchema.objectValue?["properties"]?.objectValue?["size_preset"]?.objectValue
        let enumValues = sizePresetSchema?["enum"]?.arrayValue?.compactMap { $0.stringValue } ?? []
        XCTAssertEqual(enumValues, ["compact", "standard", "large", "extraLarge"])

        let prefsTool = AgentToolCatalog.tool(named: "set_distraction_free_preferences")
        XCTAssertNotNil(prefsTool)
        let cleanBoxProp = prefsTool?.inputSchema.objectValue?["properties"]?.objectValue?["clean_box_streaming_players"]?.objectValue
        XCTAssertEqual(cleanBoxProp?["type"]?.stringValue, "boolean")

        let multiviewTool = AgentToolCatalog.tool(named: "multiview_control")
        XCTAssertNotNil(multiviewTool)
        let multiviewActions = multiviewTool?.inputSchema.objectValue?["properties"]?.objectValue?["action"]?.objectValue?["enum"]?.arrayValue?.compactMap { $0.stringValue } ?? []
        XCTAssertTrue(multiviewActions.contains("reset_mixer"))

        let setVolumeTool = AgentToolCatalog.tool(named: "set_volume")
        XCTAssertNotNil(setVolumeTool)
        let setVolumeProps = setVolumeTool?.inputSchema.objectValue?["properties"]?.objectValue
        XCTAssertNotNil(setVolumeProps?["volume_percent"])
        XCTAssertNotNil(setVolumeProps?["muted"])
        XCTAssertNotNil(setVolumeProps?["tab_id"])
        XCTAssertNotNil(setVolumeProps?["slot"])
        XCTAssertNotNil(setVolumeProps?["window_id"])
        let setVolumeRequired = setVolumeTool?.inputSchema.objectValue?["required"]?.arrayValue?.compactMap { $0.stringValue } ?? []
        XCTAssertEqual(setVolumeRequired, ["volume_percent"])
    }

    func testConnectedServiceSecurityAliasResolutionAndMCPDiscovery() async throws {
        // 1. Alias resolution across CLI, URL actions, Siri & MCP tools
        XCTAssertEqual(StreamingServiceCatalog.resolveService(identifierOrAlias: "hbomax")?.id, "max")
        XCTAssertEqual(StreamingServiceCatalog.resolveService(identifierOrAlias: "HBO Max")?.id, "max")
        XCTAssertEqual(StreamingServiceCatalog.resolveService(identifierOrAlias: "disney+")?.id, "disneyplus")
        XCTAssertEqual(StreamingServiceCatalog.resolveService(identifierOrAlias: "Apple TV+")?.id, "appletv")
        XCTAssertEqual(StreamingServiceCatalog.resolveService(identifierOrAlias: "prime")?.id, "primevideo")

        let urlAction = AgentURLActionParser.parse(URL(string: "glassgridyou://action/service?id=hbomax&multiview=true")!)
        if case .success(let parsed) = urlAction {
            XCTAssertEqual(parsed.toolName, "open_service")
            XCTAssertEqual(parsed.arguments["service_id"]?.stringValue, "max")
            XCTAssertEqual(parsed.arguments["in_multiview"]?.boolValue, true)
        } else {
            XCTFail("Expected hbomax URL alias to resolve to max")
        }

        // 2. AgentSecurity URL hardening against newly discovered auth & corporate domains
        if case .failure(let err) = AgentSecurity.validateURL("https://www.disneyplus.com/identity/login/enter-password", tier: .fullControl) {
            XCTAssertEqual(err, .blockedAuthOrLogoutRoute)
        } else {
            XCTFail("Expected Disney+ /identity/login/enter-password to be blocked")
        }
        if case .failure(let err) = AgentSecurity.validateURL("https://www.hbomax.com/auth/password", tier: .fullControl) {
            XCTAssertEqual(err, .blockedAuthOrLogoutRoute)
        } else {
            XCTFail("Expected HBO Max /auth/password to be blocked")
        }
        if case .failure(let err) = AgentSecurity.validateURL("https://www.icloud.com/", tier: .playbackAndNavigation) {
            XCTAssertEqual(err, .tierRestrictedCompanionDomain)
        } else {
            XCTFail("Expected icloud.com to be blocked in playbackAndNavigation tier")
        }
        if case .success(let hboURL) = AgentSecurity.validateURL("https://play.hbomax.com/video/watch/123", tier: .playbackAndNavigation) {
            XCTAssertEqual(hboURL.host, "play.hbomax.com")
        } else {
            XCTFail("Expected play.hbomax.com watch URL in playbackAndNavigation tier")
        }

        // 3. MCP discovery-only handling avoids launching GUI app
        let handler = MCPProtocolHandler()
        let tplReq = Data(#"{"jsonrpc":"2.0","id":10,"method":"resources/templates/list"}"#.utf8)
        guard let tplRes = handler.handleDiscoveryOnly(tplReq), case .reply(let tplData) = tplRes else {
            return XCTFail("Expected resources/templates/list local reply")
        }
        let tplJSON = try JSONValue.decode(from: tplData)
        XCTAssertEqual(tplJSON.objectValue?["result"]?.objectValue?["resourceTemplates"]?.arrayValue, [])

        let promptsReq = Data(#"{"jsonrpc":"2.0","id":11,"method":"prompts/list"}"#.utf8)
        guard let promptsRes = handler.handleDiscoveryOnly(promptsReq), case .reply(let promptsData) = promptsRes else {
            return XCTFail("Expected prompts/list local error reply")
        }
        let promptsJSON = try JSONValue.decode(from: promptsData)
        XCTAssertEqual(promptsJSON.objectValue?["error"]?.objectValue?["code"]?.intValue, -32601)

        let notifReq = Data(#"{"jsonrpc":"2.0","method":"notifications/roots/list_changed"}"#.utf8)
        XCTAssertEqual(handler.handleDiscoveryOnly(notifReq), .noResponse)

        let notifIDReq = Data(#"{"jsonrpc":"2.0","method":"resources/templates/list"}"#.utf8)
        XCTAssertEqual(handler.handleDiscoveryOnly(notifIDReq), .noResponse)
    }

    func testV150ToolCatalogPermissionsAndURLActions() async throws {
        let expectedV150Tools: [(String, AgentPermissionLevel)] = [
            ("ab_loop_control", .playbackAndNavigation),
            ("set_video_aspect", .playbackAndNavigation),
            ("step_frame", .playbackAndNavigation),
            ("manage_watch_queue", .playbackAndNavigation),
            ("manage_video_notes", .fullControl)
        ]

        for (name, tier) in expectedV150Tools {
            let tool = try XCTUnwrap(AgentToolCatalog.tool(named: name), "Missing v1.5.0 tool: \(name)")
            XCTAssertEqual(tool.requiredTier, tier, "Unexpected permission tier for \(name)")
        }

        // Permission matrix enforcement for v1.5.0 tools via MCPProtocolHandler
        let handler = MCPProtocolHandler()
        let playbackExecutor = MockAgentExecutor(enabled: true, tier: .playbackAndNavigation)
        let readOnlyExecutor = MockAgentExecutor(enabled: true, tier: .readOnly)
        let ctx = AgentRequestContext(source: .mcpHTTP, clientName: "streamdeck")

        let abLoopCall = Data(#"{"jsonrpc":"2.0","id":20,"method":"tools/call","params":{"name":"ab_loop_control","arguments":{"action":"toggle"}}}"#.utf8)
        if case .reply(let data) = await handler.handleMessageData(abLoopCall, context: ctx, executor: playbackExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
        } else {
            XCTFail("Expected ab_loop_control to succeed in playbackAndNavigation")
        }

        if case .reply(let data) = await handler.handleMessageData(abLoopCall, context: ctx, executor: readOnlyExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, true)
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["structuredContent"]?.objectValue?["errorCode"]?.stringValue, "permission_denied")
        } else {
            XCTFail("Expected ab_loop_control to be denied in readOnly")
        }

        let notesCall = Data(#"{"jsonrpc":"2.0","id":21,"method":"tools/call","params":{"name":"manage_video_notes","arguments":{"action":"set","markdown":"Notes"}}}"#.utf8)
        if case .reply(let data) = await handler.handleMessageData(notesCall, context: ctx, executor: playbackExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, true)
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["structuredContent"]?.objectValue?["errorCode"]?.stringValue, "permission_denied")
        } else {
            XCTFail("Expected manage_video_notes to require fullControl")
        }

        // AgentURLActionParser v1.5.0 verbs
        if case .success(let abParsed) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/ab-loop?action=set_range&start=10&end=25&slot=2")!
        ) {
            XCTAssertEqual(abParsed.toolName, "ab_loop_control")
            XCTAssertEqual(abParsed.arguments["action"]?.stringValue, "set_range")
            XCTAssertEqual(abParsed.arguments["start_seconds"]?.doubleValue, 10)
            XCTAssertEqual(abParsed.arguments["end_seconds"]?.doubleValue, 25)
            XCTAssertEqual(abParsed.arguments["slot"]?.intValue, 2)
        } else {
            XCTFail("Expected ab-loop URL action to parse")
        }

        if case .success(let aspectParsed) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/aspect?mode=fill&slot=1")!
        ) {
            XCTAssertEqual(aspectParsed.toolName, "set_video_aspect")
            XCTAssertEqual(aspectParsed.arguments["mode"]?.stringValue, "fill")
            XCTAssertEqual(aspectParsed.arguments["slot"]?.intValue, 1)
        } else {
            XCTFail("Expected aspect URL action to parse")
        }

        if case .success(let stepParsed) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/frame-step?direction=back&fps=60")!
        ) {
            XCTAssertEqual(stepParsed.toolName, "step_frame")
            XCTAssertEqual(stepParsed.arguments["direction"]?.stringValue, "backward")
            XCTAssertEqual(stepParsed.arguments["fps"]?.doubleValue, 60)
        } else {
            XCTFail("Expected frame-step URL action to parse")
        }

        if case .success(let queueParsed) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/queue?action=add&url=https://www.youtube.com/watch?v=dQw4w9WgXcQ&title=Test")!
        ) {
            XCTAssertEqual(queueParsed.toolName, "manage_watch_queue")
            XCTAssertEqual(queueParsed.arguments["action"]?.stringValue, "add")
            XCTAssertEqual(queueParsed.arguments["url"]?.stringValue, "https://www.youtube.com/watch?v=dQw4w9WgXcQ")
            XCTAssertEqual(queueParsed.arguments["title"]?.stringValue, "Test")
        } else {
            XCTFail("Expected queue add URL action to parse")
        }

        // Unsafe URL in queue verb must fail closed
        if case .success = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/queue?action=add&url=http://127.0.0.1:41773/mcp")!
        ) {
            XCTFail("Loopback URL must be rejected by queue URL action")
        }
    }

    func testV160ToolCatalogPermissionsAnnotationsAndURLActions() async throws {
        struct ExpectedV160Tool {
            let name: String
            let tier: AgentPermissionLevel
            let readOnly: Bool
            let idempotent: Bool
            let destructive: Bool
        }

        let expectedV160Tools: [ExpectedV160Tool] = [
            ExpectedV160Tool(name: "list_workspaces", tier: .readOnly, readOnly: true, idempotent: true, destructive: false),
            ExpectedV160Tool(name: "save_workspace", tier: .fullControl, readOnly: false, idempotent: true, destructive: false),
            ExpectedV160Tool(name: "launch_workspace", tier: .playbackAndNavigation, readOnly: false, idempotent: false, destructive: false),
            ExpectedV160Tool(name: "set_smart_audio_focus", tier: .playbackAndNavigation, readOnly: false, idempotent: true, destructive: false),
            ExpectedV160Tool(name: "share_multiview_watch_party", tier: .readOnly, readOnly: true, idempotent: true, destructive: false)
        ]

        for expected in expectedV160Tools {
            let tool = try XCTUnwrap(AgentToolCatalog.tool(named: expected.name), "Missing v1.6.0 tool: \(expected.name)")
            XCTAssertEqual(tool.requiredTier, expected.tier, "Unexpected permission tier for \(expected.name)")
            XCTAssertEqual(tool.readOnlyHint, expected.readOnly, "Unexpected readOnlyHint for \(expected.name)")
            XCTAssertEqual(tool.idempotentHint, expected.idempotent, "Unexpected idempotentHint for \(expected.name)")
            XCTAssertEqual(tool.destructiveHint, expected.destructive, "Unexpected destructiveHint for \(expected.name)")

            let dict = tool.toMCPDictionary().objectValue
            let annotations = dict?["annotations"]?.objectValue
            XCTAssertEqual(annotations?["readOnlyHint"]?.boolValue, expected.readOnly)
            XCTAssertEqual(annotations?["idempotentHint"]?.boolValue, expected.idempotent)
            XCTAssertEqual(annotations?["destructiveHint"]?.boolValue, expected.destructive)
        }

        // Permission matrix enforcement via MCPProtocolHandler
        let handler = MCPProtocolHandler()
        let readOnlyExecutor = MockAgentExecutor(enabled: true, tier: .readOnly)
        let playbackExecutor = MockAgentExecutor(enabled: true, tier: .playbackAndNavigation)
        let fullExecutor = MockAgentExecutor(enabled: true, tier: .fullControl)
        let ctx = AgentRequestContext(source: .mcpHTTP, clientName: "streamdeck")

        for readOnlyTool in ["list_workspaces", "share_multiview_watch_party"] {
            let req = Data(#"{"jsonrpc":"2.0","id":30,"method":"tools/call","params":{"name":"\#(readOnlyTool)","arguments":{}}}"#.utf8)
            if case .reply(let data) = await handler.handleMessageData(req, context: ctx, executor: readOnlyExecutor),
               let decoded = try? JSONValue.decode(from: data) {
                XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
            } else {
                XCTFail("Expected \(readOnlyTool) to succeed in readOnly")
            }
        }

        let launchReq = Data(#"{"jsonrpc":"2.0","id":31,"method":"tools/call","params":{"name":"launch_workspace","arguments":{"name":"Sunday Wall"}}}"#.utf8)
        if case .reply(let data) = await handler.handleMessageData(launchReq, context: ctx, executor: readOnlyExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, true)
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["structuredContent"]?.objectValue?["errorCode"]?.stringValue, "permission_denied")
        } else {
            XCTFail("Expected launch_workspace to be denied in readOnly")
        }
        if case .reply(let data) = await handler.handleMessageData(launchReq, context: ctx, executor: playbackExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
        } else {
            XCTFail("Expected launch_workspace to succeed in playbackAndNavigation")
        }

        let smartFocusReq = Data(#"{"jsonrpc":"2.0","id":32,"method":"tools/call","params":{"name":"set_smart_audio_focus","arguments":{"enabled":true}}}"#.utf8)
        if case .reply(let data) = await handler.handleMessageData(smartFocusReq, context: ctx, executor: readOnlyExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, true)
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["structuredContent"]?.objectValue?["errorCode"]?.stringValue, "permission_denied")
        } else {
            XCTFail("Expected set_smart_audio_focus to be denied in readOnly")
        }
        if case .reply(let data) = await handler.handleMessageData(smartFocusReq, context: ctx, executor: playbackExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
        } else {
            XCTFail("Expected set_smart_audio_focus to succeed in playbackAndNavigation")
        }

        let saveWSReq = Data(#"{"jsonrpc":"2.0","id":33,"method":"tools/call","params":{"name":"save_workspace","arguments":{"name":"Sunday Wall"}}}"#.utf8)
        if case .reply(let data) = await handler.handleMessageData(saveWSReq, context: ctx, executor: playbackExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, true)
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["structuredContent"]?.objectValue?["errorCode"]?.stringValue, "permission_denied")
        } else {
            XCTFail("Expected save_workspace to be denied in playbackAndNavigation")
        }
        if case .reply(let data) = await handler.handleMessageData(saveWSReq, context: ctx, executor: fullExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
        } else {
            XCTFail("Expected save_workspace to succeed in fullControl")
        }

        // AgentURLActionParser v1.6.0 verbs: smart-audio-focus & workspace
        if case .success(let focusToggle) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/smart-audio-focus")!
        ) {
            XCTAssertEqual(focusToggle.toolName, "set_smart_audio_focus")
            XCTAssertEqual(focusToggle.arguments, [:])
        } else {
            XCTFail("Expected smart-audio-focus toggle URL action to parse")
        }

        if case .success(let focusEnable) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/smart-audio-focus?enabled=true")!
        ) {
            XCTAssertEqual(focusEnable.toolName, "set_smart_audio_focus")
            XCTAssertEqual(focusEnable.arguments["enabled"]?.boolValue, true)
        } else {
            XCTFail("Expected smart-audio-focus?enabled=true URL action to parse")
        }

        if case .success(let focusDisable) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/smart_audio_focus?enabled=false")!
        ) {
            XCTAssertEqual(focusDisable.toolName, "set_smart_audio_focus")
            XCTAssertEqual(focusDisable.arguments["enabled"]?.boolValue, false)
        } else {
            XCTFail("Expected smart_audio_focus?enabled=false URL action to parse")
        }

        if case .success(let wsByName) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/workspace?name=Sunday%20NFL%20Wall")!
        ) {
            XCTAssertEqual(wsByName.toolName, "launch_workspace")
            XCTAssertEqual(wsByName.arguments["name"]?.stringValue, "Sunday NFL Wall")
        } else {
            XCTFail("Expected workspace?name=... URL action to parse")
        }

        if case .success(let wsByID) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/workspace?id=11111111-2222-3333-4444-555555555555")!
        ) {
            XCTAssertEqual(wsByID.toolName, "launch_workspace")
            XCTAssertEqual(wsByID.arguments["id"]?.stringValue, "11111111-2222-3333-4444-555555555555")
        } else {
            XCTFail("Expected workspace?id=... URL action to parse")
        }

        if case .success = AgentURLActionParser.parse(URL(string: "glassgridyou://action/workspace")!) {
            XCTFail("Expected workspace URL action without id or name to fail")
        }
    }

    func testV170ToolCatalogPermissionsAnnotationsAndURLActions() async throws {
        struct ExpectedV170Tool {
            let name: String
            let tier: AgentPermissionLevel
            let readOnly: Bool
            let idempotent: Bool
            let destructive: Bool
        }

        let expectedV170Tools: [ExpectedV170Tool] = [
            ExpectedV170Tool(name: "set_multiview_audio_ducking", tier: .playbackAndNavigation, readOnly: false, idempotent: true, destructive: false),
            ExpectedV170Tool(name: "export_sync_bundle", tier: .readOnly, readOnly: true, idempotent: true, destructive: false),
            ExpectedV170Tool(name: "flip_last_stream", tier: .playbackAndNavigation, readOnly: false, idempotent: false, destructive: false)
        ]

        for expected in expectedV170Tools {
            let tool = try XCTUnwrap(AgentToolCatalog.tool(named: expected.name), "Missing v1.7.0 tool: \(expected.name)")
            XCTAssertEqual(tool.requiredTier, expected.tier, "Unexpected permission tier for \(expected.name)")
            XCTAssertEqual(tool.readOnlyHint, expected.readOnly, "Unexpected readOnlyHint for \(expected.name)")
            XCTAssertEqual(tool.idempotentHint, expected.idempotent, "Unexpected idempotentHint for \(expected.name)")
            XCTAssertEqual(tool.destructiveHint, expected.destructive, "Unexpected destructiveHint for \(expected.name)")

            let dict = tool.toMCPDictionary().objectValue
            let annotations = dict?["annotations"]?.objectValue
            XCTAssertEqual(annotations?["readOnlyHint"]?.boolValue, expected.readOnly)
            XCTAssertEqual(annotations?["idempotentHint"]?.boolValue, expected.idempotent)
            XCTAssertEqual(annotations?["destructiveHint"]?.boolValue, expected.destructive)
        }

        // Permission matrix enforcement via MCPProtocolHandler
        let handler = MCPProtocolHandler()
        let readOnlyExecutor = MockAgentExecutor(enabled: true, tier: .readOnly)
        let playbackExecutor = MockAgentExecutor(enabled: true, tier: .playbackAndNavigation)
        let ctx = AgentRequestContext(source: .mcpHTTP, clientName: "streamdeck")

        let exportReq = Data(#"{"jsonrpc":"2.0","id":40,"method":"tools/call","params":{"name":"export_sync_bundle","arguments":{}}}"#.utf8)
        if case .reply(let data) = await handler.handleMessageData(exportReq, context: ctx, executor: readOnlyExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
        } else {
            XCTFail("Expected export_sync_bundle to succeed in readOnly")
        }

        let duckingReq = Data(#"{"jsonrpc":"2.0","id":41,"method":"tools/call","params":{"name":"set_multiview_audio_ducking","arguments":{"enabled":true,"volume_percent":25}}}"#.utf8)
        if case .reply(let data) = await handler.handleMessageData(duckingReq, context: ctx, executor: readOnlyExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, true)
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["structuredContent"]?.objectValue?["errorCode"]?.stringValue, "permission_denied")
        } else {
            XCTFail("Expected set_multiview_audio_ducking to be denied in readOnly")
        }
        if case .reply(let data) = await handler.handleMessageData(duckingReq, context: ctx, executor: playbackExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
        } else {
            XCTFail("Expected set_multiview_audio_ducking to succeed in playbackAndNavigation")
        }

        let flipReq = Data(#"{"jsonrpc":"2.0","id":42,"method":"tools/call","params":{"name":"flip_last_stream","arguments":{}}}"#.utf8)
        if case .reply(let data) = await handler.handleMessageData(flipReq, context: ctx, executor: readOnlyExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, true)
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["structuredContent"]?.objectValue?["errorCode"]?.stringValue, "permission_denied")
        } else {
            XCTFail("Expected flip_last_stream to be denied in readOnly")
        }
        if case .reply(let data) = await handler.handleMessageData(flipReq, context: ctx, executor: playbackExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
        } else {
            XCTFail("Expected flip_last_stream to succeed in playbackAndNavigation")
        }

        // AgentURLActionParser v1.7.0 verbs: multiview-ducking & flip-last-stream
        if case .success(let duckParsed) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/multiview-ducking?enabled=true&percent=25&reset_mix=false")!
        ) {
            XCTAssertEqual(duckParsed.toolName, "set_multiview_audio_ducking")
            XCTAssertEqual(duckParsed.arguments["enabled"]?.boolValue, true)
            XCTAssertEqual(duckParsed.arguments["volume_percent"]?.intValue, 25)
            XCTAssertEqual(duckParsed.arguments["reset_custom_mix"]?.boolValue, false)
        } else {
            XCTFail("Expected multiview-ducking URL action to parse")
        }

        if case .success = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/multiview-ducking?percent=90")!
        ) {
            XCTFail("Expected multiview-ducking?percent=90 out-of-range value to be rejected")
        }

        if case .success(let flipParsed) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/flip-last-stream")!
        ) {
            XCTAssertEqual(flipParsed.toolName, "flip_last_stream")
            XCTAssertEqual(flipParsed.arguments, [:])
        } else {
            XCTFail("Expected flip-last-stream URL action to parse")
        }

        if case .success(let lastStreamAlias) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/last-stream")!
        ) {
            XCTAssertEqual(lastStreamAlias.toolName, "flip_last_stream")
            XCTAssertEqual(lastStreamAlias.arguments, [:])
        } else {
            XCTFail("Expected last-stream URL action alias to parse")
        }
    }

    func testV180ToolCatalogPermissionsAnnotationsAndURLActions() async throws {
        struct ExpectedV180Tool {
            let name: String
            let tier: AgentPermissionLevel
            let readOnly: Bool
            let idempotent: Bool
            let destructive: Bool
        }

        let expectedV180Tools: [ExpectedV180Tool] = [
            ExpectedV180Tool(name: "list_profiles", tier: .readOnly, readOnly: true, idempotent: true, destructive: false),
            ExpectedV180Tool(name: "open_window_with_profile", tier: .playbackAndNavigation, readOnly: false, idempotent: false, destructive: false),
            ExpectedV180Tool(name: "list_game_reminders", tier: .readOnly, readOnly: true, idempotent: true, destructive: false),
            ExpectedV180Tool(name: "set_game_reminder", tier: .playbackAndNavigation, readOnly: false, idempotent: true, destructive: false),
            ExpectedV180Tool(name: "toggle_live_chat", tier: .playbackAndNavigation, readOnly: false, idempotent: true, destructive: false)
        ]

        for expected in expectedV180Tools {
            let tool = try XCTUnwrap(AgentToolCatalog.tool(named: expected.name), "Missing v1.8.0 tool: \(expected.name)")
            XCTAssertEqual(tool.requiredTier, expected.tier, "Unexpected permission tier for \(expected.name)")
            XCTAssertEqual(tool.readOnlyHint, expected.readOnly, "Unexpected readOnlyHint for \(expected.name)")
            XCTAssertEqual(tool.idempotentHint, expected.idempotent, "Unexpected idempotentHint for \(expected.name)")
            XCTAssertEqual(tool.destructiveHint, expected.destructive, "Unexpected destructiveHint for \(expected.name)")

            let dict = tool.toMCPDictionary().objectValue
            let annotations = dict?["annotations"]?.objectValue
            XCTAssertEqual(annotations?["readOnlyHint"]?.boolValue, expected.readOnly)
            XCTAssertEqual(annotations?["idempotentHint"]?.boolValue, expected.idempotent)
            XCTAssertEqual(annotations?["destructiveHint"]?.boolValue, expected.destructive)
        }

        // Permission matrix enforcement via MCPProtocolHandler
        let handler = MCPProtocolHandler()
        let readOnlyExecutor = MockAgentExecutor(enabled: true, tier: .readOnly)
        let playbackExecutor = MockAgentExecutor(enabled: true, tier: .playbackAndNavigation)
        let ctx = AgentRequestContext(source: .mcpHTTP, clientName: "streamdeck")

        for readOnlyTool in ["list_profiles", "list_game_reminders"] {
            let req = Data(#"{"jsonrpc":"2.0","id":50,"method":"tools/call","params":{"name":"\#(readOnlyTool)","arguments":{}}}"#.utf8)
            if case .reply(let data) = await handler.handleMessageData(req, context: ctx, executor: readOnlyExecutor),
               let decoded = try? JSONValue.decode(from: data) {
                XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
            } else {
                XCTFail("Expected \(readOnlyTool) to succeed in readOnly")
            }
        }

        let openProfileReq = Data(#"{"jsonrpc":"2.0","id":51,"method":"tools/call","params":{"name":"open_window_with_profile","arguments":{"name":"Sports"}}}"#.utf8)
        if case .reply(let data) = await handler.handleMessageData(openProfileReq, context: ctx, executor: readOnlyExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, true)
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["structuredContent"]?.objectValue?["errorCode"]?.stringValue, "permission_denied")
        } else {
            XCTFail("Expected open_window_with_profile to be denied in readOnly")
        }
        if case .reply(let data) = await handler.handleMessageData(openProfileReq, context: ctx, executor: playbackExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
        } else {
            XCTFail("Expected open_window_with_profile to succeed in playbackAndNavigation")
        }

        let setReminderReq = Data(#"{"jsonrpc":"2.0","id":52,"method":"tools/call","params":{"name":"set_game_reminder","arguments":{"action":"set","game_id":"nfl-1","league":"nfl","matchup":"KC @ BUF","mode":"auto_tune"}}}"#.utf8)
        if case .reply(let data) = await handler.handleMessageData(setReminderReq, context: ctx, executor: readOnlyExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, true)
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["structuredContent"]?.objectValue?["errorCode"]?.stringValue, "permission_denied")
        } else {
            XCTFail("Expected set_game_reminder to be denied in readOnly")
        }
        if case .reply(let data) = await handler.handleMessageData(setReminderReq, context: ctx, executor: playbackExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
        } else {
            XCTFail("Expected set_game_reminder to succeed in playbackAndNavigation")
        }

        let toggleChatReq = Data(#"{"jsonrpc":"2.0","id":53,"method":"tools/call","params":{"name":"toggle_live_chat","arguments":{"enabled":true}}}"#.utf8)
        if case .reply(let data) = await handler.handleMessageData(toggleChatReq, context: ctx, executor: readOnlyExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, true)
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["structuredContent"]?.objectValue?["errorCode"]?.stringValue, "permission_denied")
        } else {
            XCTFail("Expected toggle_live_chat to be denied in readOnly")
        }
        if case .reply(let data) = await handler.handleMessageData(toggleChatReq, context: ctx, executor: playbackExecutor),
           let decoded = try? JSONValue.decode(from: data) {
            XCTAssertEqual(decoded.objectValue?["result"]?.objectValue?["isError"]?.boolValue, false)
        } else {
            XCTFail("Expected toggle_live_chat to succeed in playbackAndNavigation")
        }

        // SSRF / scheme validation enforced at playbackAndNavigation tier for v1.8.0 URL arguments
        for unsafeURL in [
            "http://www.youtube.com/watch?v=dQw4w9WgXcQ",
            "https://127.0.0.1:41773/mcp",
            "https://169.254.169.254/latest/meta-data",
            "https://accounts.google.com/ServiceLogin",
            "file:///etc/passwd"
        ] {
            if case .success = AgentSecurity.validateURL(unsafeURL, tier: .playbackAndNavigation) {
                XCTFail("Expected unsafe URL to fail validation in playbackAndNavigation: \(unsafeURL)")
            }
        }

        // AgentURLActionParser v1.8.0 verbs: profile, live-chat, game-reminder
        if case .success(let profileParsed) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/profile?name=Sports&url=https://tv.youtube.com/live")!
        ) {
            XCTAssertEqual(profileParsed.toolName, "open_window_with_profile")
            XCTAssertEqual(profileParsed.arguments["name"]?.stringValue, "Sports")
            XCTAssertEqual(profileParsed.arguments["url"]?.stringValue, "https://tv.youtube.com/live")
        } else {
            XCTFail("Expected profile URL action to parse")
        }

        if case .success(let profileByID) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/open-profile?profile_id=11111111-2222-3333-4444-555555555555")!
        ) {
            XCTAssertEqual(profileByID.toolName, "open_window_with_profile")
            XCTAssertEqual(profileByID.arguments["profile_id"]?.stringValue, "11111111-2222-3333-4444-555555555555")
        } else {
            XCTFail("Expected open-profile URL action to parse")
        }

        if case .success = AgentURLActionParser.parse(URL(string: "glassgridyou://action/profile")!) {
            XCTFail("Expected profile URL action without name/id to fail")
        }
        if case .success = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/profile?name=Sports&url=http://127.0.0.1:41773/mcp")!
        ) {
            XCTFail("Expected unsafe loopback URL in profile action to fail")
        }

        if case .success(let chatToggle) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/live-chat")!
        ) {
            XCTAssertEqual(chatToggle.toolName, "toggle_live_chat")
            XCTAssertEqual(chatToggle.arguments, [:])
        } else {
            XCTFail("Expected live-chat toggle URL action to parse")
        }

        if case .success(let chatEnable) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/chat?action=on&window_id=AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!
        ) {
            XCTAssertEqual(chatEnable.toolName, "toggle_live_chat")
            XCTAssertEqual(chatEnable.arguments["enabled"]?.boolValue, true)
            XCTAssertEqual(chatEnable.arguments["window_id"]?.stringValue, "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")
        } else {
            XCTFail("Expected chat?action=on URL action to parse")
        }

        if case .success = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/live-chat?action=bogus")!
        ) {
            XCTFail("Expected invalid live-chat action to fail")
        }

        if case .success(let reminderSet) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/game-reminder?action=set&game_id=401&league=nfl&matchup=KC%20@%20BUF&mode=auto_tune&service_id=yttv&stream_url=https://tv.youtube.com/live/redzone&lead_time_seconds=300")!
        ) {
            XCTAssertEqual(reminderSet.toolName, "set_game_reminder")
            XCTAssertEqual(reminderSet.arguments["action"]?.stringValue, "set")
            XCTAssertEqual(reminderSet.arguments["game_id"]?.stringValue, "401")
            XCTAssertEqual(reminderSet.arguments["league"]?.stringValue, "nfl")
            XCTAssertEqual(reminderSet.arguments["matchup"]?.stringValue, "KC @ BUF")
            XCTAssertEqual(reminderSet.arguments["mode"]?.stringValue, "auto_tune")
            XCTAssertEqual(reminderSet.arguments["service_id"]?.stringValue, "yttv")
            XCTAssertEqual(reminderSet.arguments["stream_url"]?.stringValue, "https://tv.youtube.com/live/redzone")
            XCTAssertEqual(reminderSet.arguments["lead_time_seconds"]?.intValue, 300)
        } else {
            XCTFail("Expected game-reminder set URL action to parse")
        }

        if case .success(let reminderRemove) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/remind?action=remove&game_id=401")!
        ) {
            XCTAssertEqual(reminderRemove.toolName, "set_game_reminder")
            XCTAssertEqual(reminderRemove.arguments["action"]?.stringValue, "remove")
            XCTAssertEqual(reminderRemove.arguments["game_id"]?.stringValue, "401")
        } else {
            XCTFail("Expected remind remove URL action to parse")
        }

        if case .success(let reminderClear) = AgentURLActionParser.parse(
            URL(string: "glassgridyou://action/game_reminder?action=clear")!
        ) {
            XCTAssertEqual(reminderClear.toolName, "set_game_reminder")
            XCTAssertEqual(reminderClear.arguments["action"]?.stringValue, "clear")
        } else {
            XCTFail("Expected game_reminder clear URL action to parse")
        }

        // Unsafe URLs & out-of-range fields in game-reminder must fail closed
        for badReminderURL in [
            "glassgridyou://action/game-reminder?action=set&game_id=401&stream_url=http://127.0.0.1:41773/mcp",
            "glassgridyou://action/game-reminder?action=set&game_id=401&stream_url=file:///etc/passwd",
            "glassgridyou://action/game-reminder?action=set&game_id=401&stream_url=https://accounts.google.com/ServiceLogin",
            "glassgridyou://action/game-reminder?action=set",
            "glassgridyou://action/game-reminder?action=set&game_id=401&lead_time_seconds=9999"
        ] {
            if case .success = AgentURLActionParser.parse(URL(string: badReminderURL)!) {
                XCTFail("Expected invalid/unsafe game-reminder URL action to fail: \(badReminderURL)")
            }
        }
    }
}

private struct MockAgentExecutor: AgentCommandExecutor {
    let enabled: Bool
    let tier: AgentPermissionLevel

    func isAutomationEnabled() async -> Bool { enabled }
    func currentPermissionLevel() async -> AgentPermissionLevel { tier }

    func execute(toolName: String, arguments: [String: JSONValue], context: AgentRequestContext) async -> AgentCommandOutcome {
        guard enabled else {
            return .failure(code: "automation_disabled", message: "Disabled")
        }
        guard let tool = AgentToolCatalog.tool(named: toolName) else {
            return .failure(code: "unknown_tool", message: "Unknown")
        }
        guard tier >= tool.requiredTier else {
            return .failure(code: "permission_denied", message: "Denied")
        }
        return .success("Executed \(toolName)")
    }

    func readResource(uri: String, context: AgentRequestContext) async -> AgentResourceOutcome {
        guard enabled else {
            return .failure(uri: uri, code: "automation_disabled", message: "Disabled")
        }
        if AgentToolCatalog.resource(forURI: uri) != nil {
            return .success(uri: uri, text: "{}")
        }
        return .failure(uri: uri, code: "resource_not_found", message: "Not found")
    }
}
