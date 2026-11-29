# GlassGrid You for Stream Deck

Official TypeScript Stream Deck & Stream Deck+ plugin (`SDKVersion: 2`, macOS 13+, Node 20) for **GlassGrid You v1.5.0+**. Communicates directly with GlassGrid You's local Streamable HTTP MCP server (`MCP-Protocol-Version: 2025-06-18`) over native `fetch`.

## 1-Click Install (Zero Token Copy-Paste)

1. Open **GlassGrid You → Settings → AI & Automation** and turn on **AI & Automation** and **Local Streamable HTTP MCP**.
2. Click **Install Stream Deck Plugin** in Settings (or double-click `GlassGrid-You-StreamDeck-v1.5.0.streamDeckPlugin`).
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
