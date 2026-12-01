# GlassGrid You for Stream Deck

Official TypeScript Stream Deck & Stream Deck+ plugin (`SDKVersion: 2`, macOS 13+, Node 20) for **GlassGrid You v1.5.0+**. Communicates directly with GlassGrid You's local Streamable HTTP MCP server (`MCP-Protocol-Version: 2025-06-18`) over native `fetch`.

## 1-Click Install (Zero Token Copy-Paste)

1. Open **GlassGrid You → Settings → AI & Automation** and turn on **AI & Automation** and **Local Streamable HTTP MCP**.
2. Click **Install Stream Deck Plugin** in Settings (or double-click `GlassGrid-You-StreamDeck-v1.5.1.streamDeckPlugin`).
3. Drag any GlassGrid You action onto your Stream Deck or Stream Deck+ — no Bearer token or port copy-paste required!

Leaving **HTTP Port** and **Bearer Token** blank in the Stream Deck Property Inspector (`ui/settings.html`) keeps **Auto-Connect** active. If GlassGrid You rotates `http-token` or changes its local port, the plugin refreshes automatically from `~/Library/Application Support/GlassGridYou/` and retries once.

## Security Model

- **Strict loopback only**: `buildLoopbackMCPEndpoint` accepts only `127.0.0.1` or `localhost` on ports `1024–65535` and rejects all remote hosts.
- **Hardened local auto-discovery (`src/local-discovery.ts`)**: Reads `~/Library/Application Support/GlassGridYou/http-connection.json` (`<= 4096` bytes) and `http-token` (`<= 512` bytes) using `lstatSync` + `O_RDONLY | O_NOFOLLOW` + `fstatSync`, enforcing private directory (`0700`) and file (`0600`) ownership with zero `child_process` or shell spawning.
- **Bearer token + session lifecycle**: Authenticates every request with `Authorization: Bearer <token>`, negotiates `Mcp-Session-Id` via `initialize` + `notifications/initialized`, re-initializes automatically on `404` expired sessions, refreshes once on `401` token rotation in auto-connect mode, and backs off cleanly on `429`.
- **Single-file self-contained bundle**: `esbuild` bundles all dependencies into `com.glassgridyou.streamdeck.sdPlugin/bin/plugin.cjs` (zero `node_modules/` or native `.node` binaries inside `.sdPlugin`).

## Actions

| Action | Controller | MCP Tool |
| --- | --- | --- |
| Play / Pause | Keypad | `playback_control` (`toggle_play_pause`) |
| Mute / Unmute | Keypad | `playback_control` (`toggle_mute`) |
| Mini-Player | Keypad | `mini_player_control` (`toggle`) |
| Ghost Mode | Keypad | `toggle_ghost_mode` |
| Multiview | Keypad | `multiview_control` (`toggle`) |
| Sync All | Keypad | `sync_multiview_all` |
| Solo Tile | Keypad | `multiview_control` (`solo`, slot 1–4) |
| Focus Audio | Keypad | `multiview_control` (`focus_audio`, slot 1–4) |
| Add Bookmark | Keypad | `add_bookmark` (requires Full Control) |
| Toggle A-B Loop | Keypad | `ab_loop_control` (`toggle` / `set_a` / `set_b` / `clear`) |
| Media Dial | Stream Deck+ Encoder | `seek_playback`, `set_volume`, `step_frame`, `playback_control` |

## Development & Verification

```bash
cd extras/streamdeck-plugin
npm install
npm run typecheck
npm run build
npm test
```

## Elgato Marketplace Submission Checklist

1. **Release Package (`v1.5.1`)**:
   - Archive: `GlassGrid-You-StreamDeck-v1.5.1.streamDeckPlugin` (`376,699` bytes)
   - R2 URL: `https://updates.glassgridyou.com/plugins/GlassGrid-You-StreamDeck-v1.5.1.streamDeckPlugin`
   - SHA-256: `bf2aeac828ec2d9b1c1fde7896a263be6c4ad812e4e817ebe13c1eab1b46f8ad`
2. **Manifest & Bundle Hygiene (`com.glassgridyou.streamdeck.sdPlugin`)**:
   - `manifest.json` sets `"Version": "1.5.1.0"`, `"SDKVersion": 2`, `"Software.MinimumVersion": "6.5"`, `"OS": [{ "Platform": "mac", "MinimumVersion": "13" }]`, `"Nodejs.Version": "20"`, and `"CodePath": "bin/plugin.cjs"`.
   - Zero `"Debug"` keys anywhere in `manifest.json`.
   - Zero `node_modules/`, `.node`, `.dylib`, `.so`, `.wasm`, or `Mach-O` binaries inside `com.glassgridyou.streamdeck.sdPlugin/`.
   - All plugin, category, and action icons verified under `imgs/` (`plugin-icon.png` 256×256, `plugin-icon@2x.png` 512×512, `category-icon.svg`, and 23 action SVGs under `imgs/actions/`).
3. **Security & Verification**:
   - Zero shell spawning (`child_process` / `exec` / `spawn`) and zero secrets stored in plugin settings or manifests.
   - Local loopback-only HTTP MCP (`127.0.0.1` / `localhost`, ports `1024–65535`) with `lstatSync` + `O_RDONLY | O_NOFOLLOW` + `0700`/`0600` validation for `~/Library/Application Support/GlassGridYou/`.
   - Verified `npm run typecheck`, `npm run build` (`248.7kb` single-file `bin/plugin.cjs`), and `npm test` (`14/14` passing).
4. **Maker Console Upload (`maker.elgato.com`)**:
   - Upload `GlassGrid-You-StreamDeck-v1.5.1.streamDeckPlugin` under Maker Console (`com.glassgridyou.streamdeck`), attach store screenshots and `plugin-icon@2x.png`, confirm macOS-only support (`macOS 13+`, Stream Deck `6.5+`), and note local GlassGrid You (`v1.5.1+`) prerequisite.
