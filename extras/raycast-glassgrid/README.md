# Raycast Script Commands for GlassGrid You

Lightweight, zero-dependency Raycast Script Commands wrapping the local `glassgrid` CLI helper (`/Applications/GlassGrid You.app/Contents/MacOS/glassgrid`).

## Prerequisites

1. Install **GlassGrid You v1.5.0+** in `/Applications/GlassGrid You.app`.
2. Enable **Settings → AI & Automation → Enable AI & Automation** (Read-Only allows `now-playing.sh` and `get-transcript.sh`; **Playback & Navigation** enables playback/sync/ghost-mode/search; **Full Control** enables `bookmark-timestamp.sh`).

## Included Commands

| Script | Description | Mode |
| --- | --- | --- |
| `now-playing.sh` | Show active video title, channel, and timestamp | `compact` |
| `play-pause.sh` | Toggle play/pause on the active video | `silent` |
| `toggle-mini-player.sh` | Toggle Floating Mini-Player / Multiview Grid | `silent` |
| `toggle-ghost-mode.sh` | Toggle click-through Mini-Player Ghost Mode | `compact` |
| `sync-all-streams.sh` | Sync all Multiview tiles to live edge / primary tile | `compact` |
| `search-youtube.sh` | Search YouTube in a new GlassGrid You tab | `silent` |
| `bookmark-timestamp.sh` | Save a timestamped bookmark with optional note | `compact` |
| `get-transcript.sh` | Extract on-demand captions for the active YouTube video | `fullOutput` |

## 1-Click Install (Recommended)

1. Open **GlassGrid You → Settings → AI & Automation**.
2. Under **One-Click Plugins & Hardware**, click **Install Raycast Scripts** (copies scripts to `~/Library/Application Support/GlassGridYou/RaycastScripts/` and opens Raycast).
3. In **Raycast Settings → Extensions → Script Commands**, click **Add Script Directory** and select `~/Library/Application Support/GlassGridYou/RaycastScripts/`.

Or install from Terminal via:

```bash
./scripts/install-plugins.sh --raycast
```

## Manual Setup from Repository

1. Open **Raycast Settings → Extensions → Script Commands**.
2. Click **Add Script Directory** and select this `extras/raycast-glassgrid` folder (or the installed `~/Library/Application Support/GlassGridYou/RaycastScripts` folder).
3. Optional: click **Install CLI Symlink** in GlassGrid You Settings (or run `./scripts/install-plugins.sh --cli`) to symlink `glassgrid` into `~/.local/bin/glassgrid`. Each script also prepends `/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin` and falls back to `/Applications/GlassGrid You.app/Contents/MacOS/glassgrid`.
