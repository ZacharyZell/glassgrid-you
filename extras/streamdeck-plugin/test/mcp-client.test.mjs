import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import crypto from "node:crypto";
import fs from "node:fs";
import http from "node:http";
import os from "node:os";
import path from "node:path";
import { after, describe, it } from "node:test";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const pluginRoot = path.resolve(__dirname, "..");
const sdPluginDir = path.join(pluginRoot, "com.glassgridyou.streamdeck.sdPlugin");
const bundlePath = path.join(sdPluginDir, "bin", "plugin.cjs");

// Load the bundled CJS exports or compiled TypeScript via a lightweight dynamic check?
// Wait: plugin.cjs executes streamDeck.connect() at module load, so for unit tests of
// mcp-client and local-discovery we compile or import via esbuild's CJS/ESM or test helper.
// Let's bundle mcp-client + local-discovery into a temp test module or run tsc? Even cleaner:
// build a small in-test esbuild bundle in os.tmpdir() once (since esbuild is a devDependency),
// OR import directly if compiled. Using esbuild.buildSync into a temp dir keeps bin/ clean!
import * as esbuild from "esbuild";

const testBuildDir = fs.mkdtempSync(path.join(os.tmpdir(), "glassgrid-sd-test-"));
after(() => {
  fs.rmSync(testBuildDir, { recursive: true, force: true });
});

esbuild.buildSync({
  entryPoints: [
    path.join(pluginRoot, "src", "mcp-client.ts"),
    path.join(pluginRoot, "src", "local-discovery.ts")
  ],
  outdir: testBuildDir,
  bundle: false,
  platform: "node",
  target: "node20",
  format: "esm",
  outExtension: { ".js": ".mjs" }
});

// Rewrite local .js imports to .mjs for Node ESM execution in testBuildDir.
for (const file of fs.readdirSync(testBuildDir)) {
  if (file.endsWith(".mjs")) {
    const p = path.join(testBuildDir, file);
    const content = fs.readFileSync(p, "utf8").replace(/from "\.\/([^"]+)\.js"/g, 'from "./$1.mjs"');
    fs.writeFileSync(p, content, "utf8");
  }
}

const {
  GlassGridMCPClient,
  MCPError,
  buildLoopbackMCPEndpoint
} = await import(path.join(testBuildDir, "mcp-client.mjs"));

const {
  discoverLocalMCPConnection,
  readLocalBearerToken,
  readLocalConnectionMetadata
} = await import(path.join(testBuildDir, "local-discovery.mjs"));

function makePrivateDiscoveryDir() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "gg-discovery-"));
  fs.chmodSync(dir, 0o700);
  return dir;
}

function writeDiscoveryFiles(dir, { host = "127.0.0.1", port = 41773, enabled = true, token, schemaVersion = 1 }) {
  const connPath = path.join(dir, "http-connection.json");
  const tokenPath = path.join(dir, "http-token");
  fs.writeFileSync(
    connPath,
    JSON.stringify({ schemaVersion, host, port, enabled, updatedAt: "2026-11-29T00:00:00Z" }, null, 2),
    { mode: 0o600 }
  );
  fs.chmodSync(connPath, 0o600);
  fs.writeFileSync(tokenPath, `${token}\n`, { mode: 0o600 });
  fs.chmodSync(tokenPath, 0o600);
}

async function startMockMCPServer(initialToken) {
  let activeToken = initialToken;
  let validSessionId = null;
  let forceNextTool404 = false;
  let sessionCounter = 1;
  const requests = [];

  const server = http.createServer(async (req, res) => {
    const chunks = [];
    for await (const chunk of req) {
      chunks.push(chunk);
    }
    const rawBody = Buffer.concat(chunks).toString("utf8");
    const body = rawBody ? JSON.parse(rawBody) : {};
    const auth = req.headers["authorization"] ?? "";
    const sessionHeader = req.headers["mcp-session-id"] ?? null;

    requests.push({
      method: body.method,
      tool: body.params?.name,
      arguments: body.params?.arguments,
      auth,
      sessionHeader
    });

    if (auth !== `Bearer ${activeToken}`) {
      res.writeHead(401, { "Content-Type": "application/json" });
      res.end(JSON.stringify({ error: "unauthorized" }));
      return;
    }

    if (body.method === "initialize") {
      validSessionId = `sid-${sessionCounter++}`;
      res.writeHead(200, {
        "Content-Type": "application/json",
        "Mcp-Session-Id": validSessionId
      });
      res.end(JSON.stringify({
        jsonrpc: "2.0",
        id: body.id,
        result: { protocolVersion: "2025-06-18", capabilities: {} }
      }));
      return;
    }

    if (body.method === "notifications/initialized") {
      if (sessionHeader !== validSessionId) {
        res.writeHead(404);
        res.end();
        return;
      }
      res.writeHead(202);
      res.end();
      return;
    }

    if (body.method === "tools/call") {
      if (forceNextTool404 || !validSessionId || sessionHeader !== validSessionId) {
        forceNextTool404 = false;
        validSessionId = null;
        res.writeHead(404);
        res.end();
        return;
      }
      res.writeHead(200, {
        "Content-Type": "application/json",
        "Mcp-Session-Id": validSessionId
      });
      res.end(JSON.stringify({
        jsonrpc: "2.0",
        id: body.id,
        result: {
          isError: false,
          structuredContent: {
            message: `${body.params?.name ?? "tool"} ok`
          }
        }
      }));
      return;
    }

    res.writeHead(400);
    res.end();
  });

  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const address = server.address();
  const port = typeof address === "object" && address ? address.port : 0;

  return {
    port,
    requests,
    rotateToken(nextToken) {
      activeToken = nextToken;
      validSessionId = null;
    },
    expireNextSession() {
      forceNextTool404 = true;
    },
    async close() {
      await new Promise((resolve) => server.close(resolve));
    }
  };
}

function encodeWSFrame(text) {
  const payload = Buffer.from(text, "utf8");
  if (payload.length < 126) {
    return Buffer.concat([Buffer.from([0x81, payload.length]), payload]);
  }
  const header = Buffer.alloc(4);
  header[0] = 0x81;
  header[1] = 126;
  header.writeUInt16BE(payload.length, 2);
  return Buffer.concat([header, payload]);
}

function decodeWSFrames(buffer) {
  const messages = [];
  let offset = 0;
  while (offset + 2 <= buffer.length) {
    const firstByte = buffer[offset];
    const secondByte = buffer[offset + 1];
    const opcode = firstByte & 0x0f;
    const masked = (secondByte & 0x80) !== 0;
    let payloadLen = secondByte & 0x7f;
    let cursor = offset + 2;

    if (payloadLen === 126) {
      if (cursor + 2 > buffer.length) break;
      payloadLen = buffer.readUInt16BE(cursor);
      cursor += 2;
    } else if (payloadLen === 127) {
      break;
    }

    const maskLen = masked ? 4 : 0;
    if (cursor + maskLen + payloadLen > buffer.length) break;

    const mask = masked ? buffer.subarray(cursor, cursor + 4) : null;
    cursor += maskLen;
    const payload = Buffer.from(buffer.subarray(cursor, cursor + payloadLen));
    if (mask) {
      for (let i = 0; i < payload.length; i += 1) {
        payload[i] ^= mask[i % 4];
      }
    }
    offset = cursor + payloadLen;
    if (opcode === 0x1) {
      messages.push(JSON.parse(payload.toString("utf8")));
    }
  }
  return { messages, remaining: buffer.subarray(offset) };
}

describe("buildLoopbackMCPEndpoint", () => {
  it("accepts 127.0.0.1 and localhost within 1024..65535", () => {
    assert.equal(buildLoopbackMCPEndpoint("127.0.0.1", 41773), "http://127.0.0.1:41773/mcp");
    assert.equal(buildLoopbackMCPEndpoint("localhost", 1024), "http://localhost:1024/mcp");
    assert.equal(buildLoopbackMCPEndpoint("LOCALHOST", 65535), "http://localhost:65535/mcp");
  });

  it("rejects non-loopback hosts and invalid ports", () => {
    assert.throws(() => buildLoopbackMCPEndpoint("192.168.1.50", 41773), { errorCode: "invalid_loopback_host" });
    assert.throws(() => buildLoopbackMCPEndpoint("example.com", 41773), { errorCode: "invalid_loopback_host" });
    assert.throws(() => buildLoopbackMCPEndpoint("127.0.0.1", 80), { errorCode: "invalid_port" });
    assert.throws(() => buildLoopbackMCPEndpoint("127.0.0.1", 70000), { errorCode: "invalid_port" });
    assert.throws(() => buildLoopbackMCPEndpoint("127.0.0.1", 41773.5), { errorCode: "invalid_port" });
  });
});

describe("local-discovery security & validation", () => {
  it("loads valid private 0700 dir and 0600 connection + token files", () => {
    const dir = makePrivateDiscoveryDir();
    try {
      const token = "a".repeat(64);
      writeDiscoveryFiles(dir, { host: "127.0.0.1", port: 41888, enabled: true, token });
      const discovered = discoverLocalMCPConnection(dir);
      assert.deepEqual(discovered, { host: "127.0.0.1", port: 41888, bearerToken: token });
    } finally {
      fs.rmSync(dir, { recursive: true, force: true });
    }
  });

  it("fails cleanly with http_server_disabled when enabled is false", () => {
    const dir = makePrivateDiscoveryDir();
    try {
      writeDiscoveryFiles(dir, { enabled: false, token: "a".repeat(64) });
      assert.throws(() => discoverLocalMCPConnection(dir), (err) => {
        return err instanceof MCPError && err.errorCode === "http_server_disabled";
      });
    } finally {
      fs.rmSync(dir, { recursive: true, force: true });
    }
  });

  it("rejects symlink directory and symlink files", () => {
    const realDir = makePrivateDiscoveryDir();
    const parent = fs.mkdtempSync(path.join(os.tmpdir(), "gg-sym-parent-"));
    const symDir = path.join(parent, "GlassGridYou");
    try {
      const token = "b".repeat(64);
      writeDiscoveryFiles(realDir, { enabled: true, token });
      fs.symlinkSync(realDir, symDir);
      assert.throws(() => discoverLocalMCPConnection(symDir), { errorCode: "insecure_discovery_path" });

      // Replace http-token with symlink inside valid dir
      const realSecret = path.join(parent, "secret.txt");
      fs.writeFileSync(realSecret, token, { mode: 0o600 });
      fs.unlinkSync(path.join(realDir, "http-token"));
      fs.symlinkSync(realSecret, path.join(realDir, "http-token"));
      assert.throws(() => readLocalBearerToken(realDir), { errorCode: "insecure_discovery_path" });
    } finally {
      fs.rmSync(realDir, { recursive: true, force: true });
      fs.rmSync(parent, { recursive: true, force: true });
    }
  });

  it("rejects mode 0644 files and mode 0755 directory", () => {
    const dir = makePrivateDiscoveryDir();
    try {
      const token = "c".repeat(64);
      writeDiscoveryFiles(dir, { enabled: true, token });
      fs.chmodSync(path.join(dir, "http-token"), 0o644);
      assert.throws(() => readLocalBearerToken(dir), { errorCode: "insecure_discovery_permissions" });

      fs.chmodSync(path.join(dir, "http-token"), 0o600);
      fs.chmodSync(path.join(dir, "http-connection.json"), 0o644);
      assert.throws(() => readLocalConnectionMetadata(dir), { errorCode: "insecure_discovery_permissions" });

      fs.chmodSync(path.join(dir, "http-connection.json"), 0o600);
      fs.chmodSync(dir, 0o755);
      assert.throws(() => discoverLocalMCPConnection(dir), { errorCode: "insecure_discovery_permissions" });
    } finally {
      fs.chmodSync(dir, 0o700);
      fs.rmSync(dir, { recursive: true, force: true });
    }
  });

  it("rejects oversized files (>4096B json, >512B token) and short tokens", () => {
    const dir = makePrivateDiscoveryDir();
    try {
      writeDiscoveryFiles(dir, { enabled: true, token: "d".repeat(64) });

      // Oversized http-connection.json
      const bigJson = JSON.stringify({
        schemaVersion: 1,
        host: "127.0.0.1",
        port: 41773,
        enabled: true,
        pad: "x".repeat(4200)
      });
      fs.writeFileSync(path.join(dir, "http-connection.json"), bigJson, { mode: 0o600 });
      fs.chmodSync(path.join(dir, "http-connection.json"), 0o600);
      assert.throws(() => readLocalConnectionMetadata(dir), { errorCode: "discovery_file_too_large" });

      // Restore valid json, test oversized http-token
      writeDiscoveryFiles(dir, { enabled: true, token: "e".repeat(600) });
      assert.throws(() => readLocalBearerToken(dir), { errorCode: "discovery_file_too_large" });

      // Short token (< 32 chars)
      writeDiscoveryFiles(dir, { enabled: true, token: "short-token" });
      assert.throws(() => readLocalBearerToken(dir), { errorCode: "invalid_bearer_token" });
    } finally {
      fs.rmSync(dir, { recursive: true, force: true });
    }
  });

  it("contains zero child_process / exec / shell calls in src/local-discovery.ts", () => {
    const source = fs.readFileSync(path.join(pluginRoot, "src", "local-discovery.ts"), "utf8");
    assert.doesNotMatch(source, /child_process|\bexecSync\b|\bexecFile\b|\bspawn\b|\bshell\b/);
  });
});

describe("GlassGridMCPClient precedence, 401 rotation, and 404 session recovery", () => {
  it("manual PI bearerToken overrides auto-discovery", async () => {
    const manualToken = "m".repeat(48);
    const autoToken = "a".repeat(48);
    const server = await startMockMCPServer(manualToken);
    let discoveryCalled = 0;

    try {
      const client = new GlassGridMCPClient(
        { host: "127.0.0.1", port: server.port, bearerToken: manualToken },
        {
          discoverConnection: () => {
            discoveryCalled += 1;
            return { host: "127.0.0.1", port: server.port, bearerToken: autoToken };
          }
        }
      );

      const res = await client.callTool("playback_control", { action: "toggle_play_pause" });
      assert.equal(res.ok, true);
      assert.equal(discoveryCalled, 0);
      assert.equal(server.requests.at(-1).auth, `Bearer ${manualToken}`);
    } finally {
      await server.close();
    }
  });

  it("auto-discovers when bearerToken is blank and recovers once on 401 token rotation", async () => {
    const token1 = "1".repeat(48);
    const token2 = "2".repeat(48);
    const server = await startMockMCPServer(token1);
    let currentDiskToken = token1;
    let refreshCalls = 0;

    try {
      const client = new GlassGridMCPClient(
        { host: undefined, port: undefined, bearerToken: "" },
        {
          discoverConnection: () => ({ host: "127.0.0.1", port: server.port, bearerToken: currentDiskToken }),
          onUnauthorizedRefresh: () => {
            refreshCalls += 1;
            return { host: "127.0.0.1", port: server.port, bearerToken: currentDiskToken };
          }
        }
      );

      // Initial call establishes session with token1
      const first = await client.callTool("playback_control", { action: "toggle_play_pause" });
      assert.equal(first.ok, true);
      assert.equal(refreshCalls, 0);

      // Rotate token on server and disk -> client gets 401, refreshes once, re-inits, succeeds
      currentDiskToken = token2;
      server.rotateToken(token2);
      const second = await client.callTool("mini_player_control", { action: "toggle" });
      assert.equal(second.ok, true);
      assert.equal(refreshCalls, 1);
      assert.equal(server.requests.at(-1).auth, `Bearer ${token2}`);
    } finally {
      await server.close();
    }
  });

  it("caps 401 retry at 1 attempt and prevents loops when token/port is unchanged or manual override", async () => {
    const token1 = "1".repeat(48);
    const token2 = "2".repeat(48);
    const server = await startMockMCPServer("9".repeat(48)); // Server rejects both token1 and token2

    try {
      let refreshCount = 0;
      const client = new GlassGridMCPClient(
        { bearerToken: "" },
        {
          discoverConnection: () => ({ host: "127.0.0.1", port: server.port, bearerToken: token1 }),
          onUnauthorizedRefresh: () => {
            refreshCount += 1;
            return { host: "127.0.0.1", port: server.port, bearerToken: token2 };
          }
        }
      );

      await assert.rejects(
        () => client.callTool("playback_control", { action: "toggle_play_pause" }),
        (err) => err instanceof MCPError && err.statusCode === 401 && err.errorCode === "unauthorized"
      );
      // Tried token1 (401), refreshed once to token2, tried token2 (401), stopped!
      assert.equal(refreshCount, 1);
      assert.equal(server.requests.length, 2);

      // Same token returned by refresh hook -> does not even send a second HTTP request
      let sameRefreshCount = 0;
      const beforeCount = server.requests.length;
      const sameClient = new GlassGridMCPClient(
        { bearerToken: "" },
        {
          discoverConnection: () => ({ host: "127.0.0.1", port: server.port, bearerToken: token1 }),
          onUnauthorizedRefresh: () => {
            sameRefreshCount += 1;
            return { host: "127.0.0.1", port: server.port, bearerToken: token1 };
          }
        }
      );
      await assert.rejects(() => sameClient.callTool("toggle_ghost_mode", {}), { statusCode: 401 });
      assert.equal(sameRefreshCount, 1);
      assert.equal(server.requests.length - beforeCount, 1);

      // Manual bearerToken override -> never calls onUnauthorizedRefresh on 401
      let manualRefreshCount = 0;
      const manualClient = new GlassGridMCPClient(
        { host: "127.0.0.1", port: server.port, bearerToken: token1 },
        {
          onUnauthorizedRefresh: () => {
            manualRefreshCount += 1;
            return { host: "127.0.0.1", port: server.port, bearerToken: token2 };
          }
        }
      );
      await assert.rejects(() => manualClient.callTool("toggle_ghost_mode", {}), { statusCode: 401 });
      assert.equal(manualRefreshCount, 0);
    } finally {
      await server.close();
    }
  });

  it("re-initializes session automatically on 404", async () => {
    const token = "f".repeat(48);
    const server = await startMockMCPServer(token);
    try {
      const client = new GlassGridMCPClient({ host: "127.0.0.1", port: server.port, bearerToken: token });
      await client.callTool("playback_control", { action: "toggle_play_pause" });
      server.expireNextSession();

      const res = await client.callTool("sync_multiview_all", {});
      assert.equal(res.ok, true);
      const initCount = server.requests.filter((r) => r.method === "initialize").length;
      assert.equal(initCount, 2);
    } finally {
      await server.close();
    }
  });
});

describe("Bundled bin/plugin.cjs, Stream Deck WS runtime, and manifest/asset integrity", () => {
  it("spawns bin/plugin.cjs against a mock Stream Deck WebSocket server and dispatches an action", async () => {
    assert.equal(fs.existsSync(bundlePath), true, "Expected bin/plugin.cjs to be built");

    const token = "k".repeat(48);
    const mcpServer = await startMockMCPServer(token);

    let wsSocket = null;
    const receivedEvents = [];
    const wsServer = http.createServer();

    wsServer.on("upgrade", (req, socket) => {
      const key = req.headers["sec-websocket-key"];
      const accept = crypto
        .createHash("sha1")
        .update(`${key}258EAFA5-E914-47DA-95CA-C5AB0DC85B11`)
        .digest("base64");
      socket.write(
        "HTTP/1.1 101 Switching Protocols\r\n" +
        "Upgrade: websocket\r\n" +
        "Connection: Upgrade\r\n" +
        `Sec-WebSocket-Accept: ${accept}\r\n\r\n`
      );
      wsSocket = socket;

      let buf = Buffer.alloc(0);
      socket.on("data", (chunk) => {
        buf = Buffer.concat([buf, chunk]);
        const decoded = decodeWSFrames(buf);
        buf = decoded.remaining;
        for (const msg of decoded.messages) {
          receivedEvents.push(msg);
          if (msg.event === "getGlobalSettings") {
            socket.write(encodeWSFrame(JSON.stringify({
              event: "didReceiveGlobalSettings",
              payload: {
                settings: {
                  host: "127.0.0.1",
                  port: mcpServer.port,
                  bearerToken: token
                }
              }
            })));
            socket.write(encodeWSFrame(JSON.stringify({
              action: "com.glassgridyou.streamdeck.play-pause",
              event: "willAppear",
              context: "ctx-1",
              device: "dev-1",
              payload: {
                controller: "Keypad",
                settings: {},
                coordinates: { column: 0, row: 0 },
                isInMultiAction: false
              }
            })));
            socket.write(encodeWSFrame(JSON.stringify({
              action: "com.glassgridyou.streamdeck.play-pause",
              event: "keyDown",
              context: "ctx-1",
              device: "dev-1",
              payload: {
                controller: "Keypad",
                settings: {},
                coordinates: { column: 0, row: 0 },
                isInMultiAction: false
              }
            })));
          }
        }
      });
    });

    await new Promise((resolve) => wsServer.listen(0, "127.0.0.1", resolve));
    const wsPort = wsServer.address().port;

    const tempPluginCwd = fs.mkdtempSync(path.join(os.tmpdir(), "gg-sd-cwd-"));
    fs.copyFileSync(path.join(sdPluginDir, "manifest.json"), path.join(tempPluginCwd, "manifest.json"));

    const child = spawn(
      process.execPath,
      [
        bundlePath,
        "-port",
        String(wsPort),
        "-pluginUUID",
        "TEST_PLUGIN_UUID",
        "-registerEvent",
        "registerPlugin",
        "-info",
        JSON.stringify({
          application: { language: "en", platform: "mac", version: "6.5.0" },
          plugin: { uuid: "com.glassgridyou.streamdeck", version: "1.10.0.0" },
          devicePixelRatio: 2,
          devices: [
            {
              id: "dev-1",
              name: "Stream Deck",
              size: { columns: 5, rows: 3 },
              type: 0
            }
          ]
        })
      ],
      { cwd: tempPluginCwd, stdio: ["ignore", "pipe", "pipe"] }
    );

    let stdout = "";
    let stderr = "";
    child.stdout.on("data", (d) => {
      stdout += d.toString("utf8");
    });
    child.stderr.on("data", (d) => {
      stderr += d.toString("utf8");
    });

    try {
      const deadline = Date.now() + 8000;
      while (Date.now() < deadline) {
        const hasShowOk = receivedEvents.some((e) => e.event === "showOk");
        if (hasShowOk) {
          break;
        }
        await new Promise((r) => setTimeout(r, 50));
      }

      const readLogs = () => {
        const logDir = path.join(tempPluginCwd, "logs");
        if (!fs.existsSync(logDir)) return "";
        return fs.readdirSync(logDir).map((f) => `${f}: ${fs.readFileSync(path.join(logDir, f), "utf8")}`).join("\n");
      };

      assert.equal(
        receivedEvents.some((e) => e.event === "registerPlugin"),
        true,
        `Plugin should send registerPlugin; stdout=${stdout} stderr=${stderr} logs=${readLogs()}`
      );
      assert.equal(
        receivedEvents.some((e) => e.event === "showOk"),
        true,
        `Expected showOk from keyDown; events=${JSON.stringify(receivedEvents)} mcp=${JSON.stringify(mcpServer.requests)} stderr=${stderr} logs=${readLogs()}`
      );
      assert.equal(mcpServer.requests.some((r) => r.method === "tools/call" && r.tool === "playback_control"), true);
    } finally {
      child.kill("SIGTERM");
      wsSocket?.destroy();
      await new Promise((resolve) => wsServer.close(resolve));
      await mcpServer.close();
      fs.rmSync(tempPluginCwd, { recursive: true, force: true });
    }
  });

  it("verifies manifest.json, all icon/asset files, zero Debug flag, zero node_modules, and zero native binaries", () => {
    const manifestPath = path.join(sdPluginDir, "manifest.json");
    const manifest = JSON.parse(fs.readFileSync(manifestPath, "utf8"));

    assert.equal(manifest.CodePath, "bin/plugin.cjs");
    assert.equal(manifest.Author, "GlassGrid You");
    assert.equal(manifest.Nodejs?.Version, "20");
    assert.equal("Debug" in (manifest.Nodejs ?? {}), false);
    assert.equal(manifest.Software?.MinimumVersion, "6.5");

    const resolveAsset = (relWithoutExt) => {
      const candidates = [
        path.join(sdPluginDir, `${relWithoutExt}.svg`),
        path.join(sdPluginDir, `${relWithoutExt}.png`),
        path.join(sdPluginDir, `${relWithoutExt}@2x.png`)
      ];
      return candidates.some((p) => fs.existsSync(p));
    };

    assert.equal(resolveAsset(manifest.Icon), true, `Missing plugin Icon: ${manifest.Icon}`);
    assert.equal(fs.existsSync(path.join(sdPluginDir, `${manifest.Icon}.png`)), true);
    assert.equal(fs.existsSync(path.join(sdPluginDir, `${manifest.Icon}@2x.png`)), true);
    assert.equal(resolveAsset(manifest.CategoryIcon), true, `Missing CategoryIcon: ${manifest.CategoryIcon}`);
    assert.equal(manifest.Actions.length, 11);

    for (const actionDef of manifest.Actions) {
      assert.equal(resolveAsset(actionDef.Icon), true, `Missing action Icon for ${actionDef.UUID}`);
      for (const state of actionDef.States ?? []) {
        assert.equal(resolveAsset(state.Image), true, `Missing state Image for ${actionDef.UUID}`);
      }
      if (actionDef.Encoder) {
        assert.equal(resolveAsset(actionDef.Encoder.Icon), true, `Missing Encoder Icon for ${actionDef.UUID}`);
        assert.equal(resolveAsset(actionDef.Encoder.background), true, `Missing Encoder background for ${actionDef.UUID}`);
      }
    }

    // Walk .sdPlugin directory: zero node_modules, zero .node/.dylib, zero stale bin/plugin.js
    const walk = (dir) => {
      for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
        const full = path.join(dir, entry.name);
        assert.notEqual(entry.name, "node_modules", `Unexpected node_modules inside .sdPlugin at ${full}`);
        assert.equal(entry.name.endsWith(".node"), false, `Unexpected native .node binary: ${full}`);
        assert.equal(entry.name.endsWith(".dylib"), false, `Unexpected native .dylib binary: ${full}`);
        if (entry.isDirectory()) {
          walk(full);
        }
      }
    };
    walk(sdPluginDir);
    assert.equal(fs.existsSync(path.join(sdPluginDir, "bin", "plugin.js")), false, "Stale bin/plugin.js must be removed");
  });
});
