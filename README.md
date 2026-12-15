# GlassGrid You for macOS

**A native, distraction-free macOS client for YouTube & YouTube TV — built with Swift 6, SwiftUI, AppKit, and WebKit.**

🌐 **Official Website:** **[glassgridyou.com](https://glassgridyou.com)** · 🎬 **Walkthrough:** **[glassgridyou.com/guide.html](https://glassgridyou.com/guide.html)** · 📋 **Release Log:** **[glassgridyou.com/changelog.html](https://glassgridyou.com/changelog.html)**

[![CI](https://github.com/ZacharyZell/glassgrid-you/actions/workflows/ci.yml/badge.svg)](https://github.com/ZacharyZell/glassgrid-you/actions/workflows/ci.yml)
![macOS 14+](https://img.shields.io/badge/macOS-14.0%2B%20(Liquid%20Glass%20on%20macOS%2026%2B)-000000?logo=apple)
![Swift 6](https://img.shields.io/badge/Swift-6.0%20Strict%20Concurrency-F05138?logo=swift&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)

> **Disclaimer:** GlassGrid You is an unofficial, independent, open-source macOS application for YouTube and YouTube TV. It is not affiliated with, endorsed by, or sponsored by Google LLC or YouTube.

<p align="center">
  <a href="https://buy.polar.sh/polar_cl_hrRm8ICI2Rcxj2eekSvW7EA6mN6GQHzJypUaN4AEVYb">
    <img src="https://img.shields.io/badge/Download%20Signed%20%26%20Notarized%20.dmg-%2412%20One--Time-D71920?style=for-the-badge&logo=apple&logoColor=white" alt="Download Signed & Apple-Notarized macOS .dmg ($12 One-Time)" />
  </a>
  &nbsp;
  <a href="#build--install">
    <img src="https://img.shields.io/badge/Build%20from%20Source-Free%20(MIT)-24292F?style=for-the-badge&logo=github&logoColor=white" alt="Build Free from Source (MIT)" />
  </a>
</p>

<p align="center">
  <img src="docs/screenshots/hero-4k-hdr-night.png" alt="GlassGrid You playing 4K 60fps HDR10 video in Night Mode with Liquid Glass sidebar" width="100%" />
</p>

## 🎬 54-Second Visual Demo (1080p60 · Problem → Fix · Zero Captions)

<p align="center">
  <a href="https://glassgridyou.com/guide.html">
    <img src="docs/screenshots/walkthrough-poster.png" alt="Watch the 54-second 1080p60 visual demo of GlassGrid You showing multi-service sign-in and 4-service simultaneous multiview" width="100%" />
  </a>
</p>

- **Watch on the Website:** **[glassgridyou.com/guide.html](https://glassgridyou.com/guide.html)**
- **54s Overview MP4 (1080p60 · 48 kHz Stereo AAC · Zero Voiceover · Zero Captions):** **[GlassGrid-You-v1.5.0-Demo-v2.mp4](https://updates.glassgridyou.com/GlassGrid-You-v1.5.0-Demo-v2.mp4)**
- **18s v1.9.0 Highlights Clip (1080p60 · `10,319,892` bytes / `10.3 MB` · Zero Voiceover · Zero Captions):** **[glassgrid-you-v190-highlights.mp4](https://updates.glassgridyou.com/demo/glassgrid-you-v190-highlights.mp4)** *(Single Search Bar + Split `⌘L` / `⌘K` Omnibox, Decluttered 5-Control Multiview Bar, Unified Companion & Live Chat Drawer `⌘⌥U`, `Video Only` & `Safari Fallback` Labels, and Grouped `Settings → Shortcuts`)*
- **18s v1.7.0 Highlights Clip (Archive · 1080p60 · `5,588,720` bytes):** **[glassgrid-you-v170-highlights.mp4](https://updates.glassgridyou.com/demo/glassgrid-you-v170-highlights.mp4)** *(Watch-Along Audio Ducking `5%–60%`, `.glassgrid` Zero-Secret Sync Bundle & `⌘J` Last Stream Flip)*

| Time | Problem &rarr; Visual Fix | Time | Problem &rarr; Visual Fix |
| :--- | :--- | :--- | :--- |
| `0:00` | Cluttered streaming sites &amp; noisy feeds &rarr; **Sign Into All 18 Services + Video Only Mode** | `0:25` | Videos hidden behind work or blocking clicks &rarr; **Floating Ghost Mode + 2×2 Grid** |
| `0:13` | 4 separate browser windows &amp; audio chaos &rarr; **Watch 4 Services at Once + 1-Tap Solo** | `0:38` | Live sports score spoilers on delayed games &rarr; **1-Click DVR Score Shield** |
| `0:48` | All Your Streaming · One Native Mac App (`glassgridyou.com`) | | |

---

## Why GlassGrid You?

Browser tabs bury YouTube behind cluttered web chrome, drain battery with ambient glow and Shorts feeds, and struggle to feel like a real Mac app. **GlassGrid You** wraps YouTube, YouTube TV, and 18 built-in streaming services in an Apple-grade native SwiftUI + AppKit shell with zero Electron overhead — pairing **Video Only** player isolation (`⌘⇧B`), a **Floating Multiview Grid**, opt-in **Live Sports & Fantasy** (`Live Pulse`), and optional local **AI / MCP / CLI / Siri** control with full 4K 60fps HDR10 video, native Safari desktop User-Agent compatibility, Google Sign-In, YouTube Premium, and FairPlay DRM.

---

## Highlights & Screenshots

### Native Multiview Mode (2-Up, 3-Up, 2×2 Quad-Box, Multi-Account Profiles & Watch-Along Ducking)
Watch up to **4 simultaneous YouTube, YouTube TV, Twitch, live sports, and streaming service feeds** per window in **Grid**, **Spotlight**, or **Stacked** layouts with **Multi-Account Streaming Profiles** (up to `8` isolated `WKWebsiteDataStore(forIdentifier:)` profiles with custom SF Symbols and `8` accent colors—shown in the Sidebar & collapsed header when `2+` profiles exist, and managed via the Sidebar **Accounts** menu), **Video Only Mode (`⌘⇧B`)** inside each tile, narrow-viewport YouTube live chat suppression so chat panels never cover compact tiles, a decluttered 5-control Multiview bar (**Add Screen**, **Audio**, **Sync & Watch-Along**, **Layouts & Presets**, **Single View**) plus an `N Tabs` overflow popover, **120Hz draggable custom tile dividers** (double-click to reset), **Zero-Latency Multiview Solo (`⌘⌥Z` / `Esc`)**, **1-Click Sync All (`sync_multiview_all`)**, **Watch-Along Offset Lock (`-300s...300s`) + Master Play/Pause & Nudge All**, **Master-Clock Soft Rate-Catchup Auto-Sync** (`0.92×` / `1.08×` with zero `AudioContext`), **Stalled-Tile Watchdog + 1-click Recovery**, **Watch-Party Sync Links (`wp=1`)** (`glassgridyou://multiview?...` capturing layout, `col`/`row` split ratios, per-slot `t1–t4` timestamps, `anchor` epoch, and offset `lock=1`), **Multi-Display Sports Wall Workspaces** (save & relaunch multi-window, multi-monitor layouts via **Window → Save Multi-Display Workspace…** or `⌘K`), opt-in **Smart Live-Sports Audio Auto-Focus** (strictly **OFF by default**, 45s dwell lock / 90s manual grace after `⌘⌥1–4`, zero extra network requests), **Live Stream Sync micro-nudge** (`−5s`, `−1s`, `+1s`, `Jump to Live`) per tile, single-stream crimson audio focus, **Configurable Background Audio Ducking (`5%–60%`)** with instant **15% / 25% / 40% Watch-Along Mix** presets across Multiview Options, Floating Grid Options, Settings, CLI, and MCP, **Per-Tile Volume Sliders (`0%–100%` + 1-click `Reset Mix`)**, a configurable Multiview quality ceiling (Auto / 1080p / 720p), **Quick Channel-Surf (`⌘⇧J`) & Last Stream Flip (`⌘J`)** across all 18 services (24-entry bounded MRU), and portable **`.glassgrid` Zero-Secret Multi-Mac Backup & Sync Bundles** (`Merge` / `Replace` + Saved Multiview Presets `.json` export/import).

<p align="center">
  <img src="docs/screenshots/multiview-quad-night.png" alt="GlassGrid You 2x2 Quad-Box Multiview playing four 4K streams simultaneously" width="100%" />
</p>

### Video Only Mode (`⌘⇧B`), 18-Service Streaming Hub & Native AirPlay
Select from **18 built-in streaming services** across *Video & Live TV*, *Movies & Shows*, and *Live Sports* (11 native WKWebView + 7 **Safari Fallback**-badged — including YouTube, YouTube TV, **Crunchyroll**, **HBO Max** (`play.hbomax.com`), **Disney+** & **Hulu** (with MyDisney SSO isolation), **Prime Video** across 18 regional storefronts, **Apple TV+**, **Netflix**, **Peacock**, and **Paramount+**) during Liquid Glass onboarding or anytime from the Sidebar, **Unified `+` Picker**, Multiview **Add Screen**, or `⌘K`.

On active watch pages, **Video Only (`⌘⇧B`)** automatically isolates only the video player container edge-to-edge across supported streaming services (including cross-origin iframes like Crunchyroll Vilos, inline Katamari players, Shadow DOM players like Apple TV+, and overlay SDK players like Prime Video) while keeping **Disney+**, **Netflix**, **Hulu**, and **YouTube TV** in passive FairPlay-safe passthrough mode and leaving browse, guide, and login pages untouched — plus SPA auth-exit lazy script recovery, blocked app-handoff URI schemes, native OAuth popups, honest **Safari Fallback** 1-click buttons for protected titles, and **Native AirPlay** video & display casting (accessible from the `•••` Controls menu).

<p align="center">
  <img src="docs/screenshots/services-onboarding-night.png" alt="GlassGrid You Streaming Service Onboarding sheet showing curated streaming services in Night Mode Liquid Glass" width="100%" />
</p>

### Floating Mini-Player, Ghost Mode (`⌘⌥O`), Peek-Away Auto-Fade & Night Dimmer (`⌘⇧M`)
Switch apps or press `⌘⇧M` while watching Single Video or Multiview and your stream or **2-up, 3-up, or 2×2 Quad-Box grid** floats into an always-on-top 16:9 panel with zero reload — featuring **click-through Ghost Mode (`⌘⌥O`)** with temporary **Option-hold (`⌥`) Peek**, opt-in **Peek-Away Auto-Fade** (dims body to `0.15` click-through on hover while keeping the drag bar & `8pt` resize edges solid), a **FairPlay-safe Night Dimmer (`0%–40%`)** scrim that automatically skips strict-DRM streams, **scroll-wheel opacity adjustment (`40%–100%`)** on top drag handles, **8-edge & corner drag resizing**, direct **Shrink (`−`) / Expand (`+`)** header buttons inside an adaptive compact hover bar (`≥300pt`), crimson active-audio borders, click-any-tile audio focus, **XL** presets (**880×495** / **1040×585**), and **Split Screen–aware** auto pop-out & dock.

<p align="center">
  <img src="docs/screenshots/mini-player-grid-night.png" alt="GlassGrid You floating 2x2 Multiview Grid Mini-Player in Night Mode" width="85%" />
</p>

Watching a single video? The single-stream 16:9 Mini-Player supports YouTube, YouTube TV, Twitch, ESPN, Peacock, and open Shadow DOM HTML5 players with **40%–100% transparency**, **0.25×–3.0× preset speed controls** (up to `4.0×` engine support), **A-B Segment Loop**, **Frame Step (`−1f` / `+1f`)**, FairPlay-safe **21:9 Aspect Fill**, **SponsorBlock (`poi_highlight`) & loop markers on the hairline**, **AirPlay casting**, **Compact / Standard / Large** size presets, `Esc` quick dock, and optional cross-Spaces visibility.

<p align="center">
  <img src="docs/screenshots/mini-player-night.png" alt="GlassGrid You floating 16:9 Mini-Player with progress hairline" width="70%" />
</p>

### Local AI Agent Control & One-Shot Plugins (Stream Deck, Raycast, CLI, MCP & Siri)
Control playback, tabs, services, Multiview sync, transcripts, bookmarks, Ghost Mode, and appearance from your favorite AI coding assistant, Stream Deck, Raycast, terminal, or Siri (**strictly OFF by default** under **Settings → AI & Automation**):
- **1-Click Setup Inside Settings → AI & Automation & Multi-Mac Backup:**
  - **One-Click Plugins & Hardware:** Click **Install** for the official **Elgato Stream Deck Plugin** (`v1.10.0.0`, `11` actions — `10` keypad actions + Media Dial encoder — with zero-token-paste auto-discovery of `http-token` + `http-connection.json` and automatic `401` token-rotation recovery), **Install** for the **8-command zero-dependency Raycast Script Pack** (including `now-playing.sh` and bundled `icon.png`, staged under `~/Library/Application Support/GlassGridYou/RaycastScripts/`), and **Link CLI** for a fail-closed `~/.local/bin/glassgrid` symlink.
  - **`Connect All Detected` (1-Click AI MCP Setup):** Automatically detects and configures **Claude Desktop**, **Claude Code**, **Gemini CLI**, **Antigravity**, and **Grok CLI** in one click using `O_NOFOLLOW` + atomic `0600` config writes with zero secrets stored in client configs.
  - **`.glassgrid` Zero-Secret Multi-Mac Backup & Sync Bundle:** Export or Merge/Replace workspaces, profile metadata, presets, bookmarks, pins/folders, enabled services, and display/playback settings in **Settings → Account & Data** or via `glassgrid backup <export|inspect>`—with zero cookies, Bearer tokens, or credentials ever written.
- **Direct One-Shot Downloads & CLI Scripts (`v1.10.0`):**
  - **Elgato Stream Deck Plugin (`.streamDeckPlugin`, `376,699` bytes):** [`GlassGrid-You-StreamDeck-v1.10.0.streamDeckPlugin`](https://updates.glassgridyou.com/plugins/GlassGrid-You-StreamDeck-v1.10.0.streamDeckPlugin) *(SHA-256: `b046c73592eb26802ad05f60369e31014b56edbebbcb4586109fe8b04bbf57d0`)*
  - **Raycast Script Commands Pack (`.zip`, `12,572` bytes):** [`GlassGrid-You-Raycast-Scripts-v1.10.0.zip`](https://updates.glassgridyou.com/plugins/GlassGrid-You-Raycast-Scripts-v1.10.0.zip) *(SHA-256: `c3d5daff2f00d9135441a62cbe48f6977b96b62260768dd99d32e685b50b41c8`)*
  - Or install / package from a source checkout via `./scripts/install-plugins.sh --all` and `./scripts/package-plugins.sh`.
- **Local MCP Server (`50` tools, `5` read-only resources):** Supports MCP `2025-06-18` / `2025-03-26` / `2024-11-05` with **zero-GUI-launch offline discovery** (including `list_profiles`, `open_window_with_profile`, `list_game_reminders`, `set_game_reminder`, `toggle_live_chat`, `set_multiview_audio_ducking`, `export_sync_bundle`, `flip_last_stream`, `list_workspaces`, `save_workspace`, `launch_workspace`, `set_smart_audio_focus`, `share_multiview_watch_party`, `ab_loop_control`, `set_video_aspect`, `step_frame`, `manage_watch_queue`, `manage_video_notes`, `get_transcript`, `sync_multiview_all`, `toggle_ghost_mode`, and `add_bookmark`), plus opt-in Streamable HTTP (`127.0.0.1:41773/mcp`) with a 256-bit Bearer token and 100-entry Activity Log.
- **Standalone `glassgrid` CLI, Raycast Extensions & Stream Deck Bundle:** Zero AppKit/WebKit/Sparkle linkage communicating over an owner-only UNIX socket (`0600` in `0700` with `getpeereid` EUID check), adding v1.8.0 commands (`profile <list|open>`, `livepulse remind <list|set|remove|clear>`, `chat [on|off|toggle]`) alongside v1.7.0 (`flip`, `playback flip`, `multiview ducking [off|on|toggle|<5..60>|reset]`, `backup <export|inspect>`), v1.6.0 (`workspace`, `multiview auto-focus`, `multiview watch-party`), and v1.5 commands (`ab-loop`, `aspect`, `frame-step`, `queue`, `notes`, `transcript`, `sync-all`, `ghost-mode`, `bookmark`), 8 zero-dependency Raycast Script Commands in [`extras/raycast-glassgrid/`](extras/raycast-glassgrid/), 9 TypeScript Raycast commands in [`extras/raycast-extension/`](extras/raycast-extension/), and the single-file bundled TypeScript **Elgato Stream Deck Plugin** (`com.glassgridyou.streamdeck.sdPlugin/bin/plugin.cjs`) in [`extras/streamdeck-plugin/`](extras/streamdeck-plugin/).
- **Global Carbon Hotkeys, Siri & Hover Notch Island:** Opt-in system-wide **Carbon Global Hotkeys** (zero Accessibility permission prompts) with click-to-record customization across all 9 actions (including `⌃⌥P` Play/Pause and `⌃⌥1–4` Multiview Audio) under **Settings → Shortcuts**, **14 native App Intents** / **10 App Shortcuts** compiled into `Metadata.appintents`, and an opt-in **Hover-Expandable Interactive Notch Island** (revealing 16:9 artwork, interactive timeline with SponsorBlock ticks, Multiview audio pills, and pinned Live Pulse score cleanly below the hardware camera notch).
- **Fail-Closed Privacy Guardrails:** Cookies, SSO logins, transient auth flows, payment URLs, arbitrary JS execution, and site-data wipes are permanently blocked from automation.

<p align="center">
  <img src="docs/screenshots/ai-automation-settings-night.png" alt="GlassGrid You AI and Automation Settings pane in Night Mode" width="85%" />
</p>

### Spotlight Command Palette (`⌘K`) & Day/Night Liquid Glass
Jump straight to open tabs, enabled Streaming Services (including aliases like `hbo`, `max`, `apple`), Add-to-Multiview actions, Continue Watching history, pinned channels, saved Multiview presets, app actions, or live cookieless YouTube search suggestions — rendered with bundled **Inter v4.1** typography (`wght` / `opsz` / tabular numerals) and WCAG 2.1 AA adaptive Day/Night tokens in native macOS 26/27 **Liquid Glass** (with clean `.regularMaterial` fallback on macOS 14–15 and `Reduce Transparency` / `Increase Contrast` support).

### Seasonal Holiday Color Themes & Ambient Effects
GlassGrid You automatically adapts its Liquid Glass accent palette and subtle chrome atmosphere to major holidays using offline Gregorian & Computus calendar detection with zero-polling `00:00:05` midnight rollover:
- **9 WCAG 2.1 AA Day & Night Palettes:** Auto-detects **Thanksgiving Harvest**, **Winter Holidays**, **New Year's**, **Valentine's Day**, **St. Patrick's Day**, **Spring & Easter** (Anonymous Gregorian Computus), **Independence Day**, **Halloween**, and **Classic Crimson** — with instant manual override via **View → Holiday Theme**, **Settings → General**, or `⌘K` (`Cycle Holiday Theme` / `Toggle Holiday Effects`).
- **Chrome-Only WindowServer Core Animation Effects (`Off / Subtle / Festive`):** Lightweight `CAEmitterLayer` particles and header/sidebar ambient glow run strictly on WindowServer chrome surfaces (never over video or WebKit layers) and automatically pause in **Native Fullscreen**, **Focus Mode (`⌘⇧F`)**, and macOS **Reduce Motion**.

<p align="center">
  <img src="docs/screenshots/command-palette-day.png" alt="GlassGrid You Command Palette (⌘K) in Day Mode Liquid Glass" width="100%" />
</p>

### Live Pulse, Game-Start Auto-Tune & Unified Companion Drawer (`⌘⌥B` / `⌘⌥I` / `⌘⌥U`)
Follow live NFL, NBA, MLB, and NHL scoreboards (plus opt-in **NCAAF Top 25, NCAAB, MLS, EPL, and F1**), fantasy matchups, **Win %**, roster-filtered **Play-by-Play**, opt-in **Menu Bar Score Pin**, **Fantasy Scoring Flashes**, **Game-Start Auto-Tune & Local Reminders**, and strictly read-only implied odds alongside your stream (**Live Sports & Fantasy is strictly OFF by default** with an explicit opt-in switch during Onboarding, in **Settings → Live Pulse**, and directly on sports tabs inside the Companion Drawer):
- **Game-Start Auto-Tune & Local Reminders (`UNUserNotificationCenter`):** Schedule up to `24` pregame alerts (`notify_only`) or automatic stream launches (`auto_tune`, `0–1800s` lead time) from Live Pulse game rows, **Settings → Live Pulse**, `⌘K`, CLI, or MCP—using local timers and strictly offline on-device `UNUserNotificationCenter` notifications with fullscreen-safe HUD fallback.
- **Unified Companion Live Chat (`⌘⌥U`) for YouTube & Twitch:** Press `⌘⌥U` (or pick **Show Live Chat** in the `•••` Controls menu) to open the unified **Companion Drawer** directly on the **Chat** tab—mounting a strictly lazy, zero-script `WKWebView` for `youtube.com/live_chat?is_popout=1` or `twitch.tv/popout/<channel>/chat` (with Multiview tile switching) bound to your active window's `StreamingProfile` session without enabling Live Sports polling.
- **Reactive Stream Detection & 90s Ad-Break Hysteresis:** Automatically matches active YouTube, YouTube TV, Prime Video, Peacock, Paramount+, ESPN+, NFL+, MLB.tv, NBA, and Apple TV+ streams (plus RedZone, Big Inning, CrunchTime, and Frozen Frenzy whip-around slates) locally using passive `navigator.mediaSession`, `og:title`, watch `h1`, and URL metadata (with strict auth-page bailout)—auto-binding national single-game broadcasts (`Auto · NBC`, `Auto · Prime Video`), offering 1-click regional disambiguation on multi-game networks (`CBS`/`FOX`), and holding context across 90-second commercial breaks.
- **Starter vs. Bench (`BN`) UX & Compact 1-Line Boxscores:** Matchup totals count Starters only while live Bench (`BN`) players surface cleanly with a 4-cue hollow `BN` treatment in a collapsed Matchup Bench disclosure (`Bench (N · M live)`), an inline **Bench** toggle chip in **Players**, and a capped hollow `BN` Ticker slot—paired with sport/category-aware 1-line boxscores (NFL `QB`/`RB`/`WR`/`TE`/`K`/`D/ST`, NBA, MLB, NHL) and diacritic/suffix-insensitive name+team fallback matching for rookies without an `espn_id`.
- **Custom Sport Priority & Watched Stream Focus:** Order NFL, NBA, MLB, and NHL priority (`#1–#4`) in **Settings → Live Pulse** (or right-click league pills) to rank Ticker, Players, Scores, and Markets, or toggle **Watched Stream Focus** (`Focus`) in 1 click to isolate only your active stream's game(s).
- **Liquid Glass Ticker Bar (`⌘⌥B`), 6-Tab Companion Drawer (`⌘⌥I`) & DVR Score Mask:** Toggle a compact `30pt` floating pill rail above the player or a resizable `280–440pt` trailing Companion Drawer with **Matchup**, **Players**, **Scores** (including native **Win Probability Sparklines** & **Key Plays** Play-by-Play filters), **Markets**, **Notes** (always available even when Live Pulse is OFF), and **Chat** (with Multiview tile switching) tabs—plus a 1-click **DVR Score Mask (`eye.slash`)** shielding scores, sparklines, market odds, Ticker, Notch, and Menu Bar pins.
- **Configurable Spoiler Delay Buffer (`0s` / `20s` / `35s`) & Strictly Read-Only Privacy:** Delay live score deltas, fantasy scoring changes, and market probability ticks so broadcast latency never spoils plays ahead of your video stream. Uses dedicated cookieless ephemeral `URLSession` requests (zero access to WebKit cookies or sign-in state) and performs zero order execution, wallet signing, or wagering anywhere in code.

<p align="center">
  <img src="docs/screenshots/live-pulse-settings-night.png" alt="GlassGrid You Live Pulse Settings pane showing Live Pulse Surfaces, #1–#4 Sport Priority and Leagues, Spoiler Delay Buffer, and Watched Stream Focus in Night Mode" width="85%" />
</p>

---

## Complete Feature Set

### Native macOS Experience
- **Native Liquid Glass Home Screen (`Use Native Home Screen`, default ON):** Full-canvas Home Hub replacing default YouTube Home & new tabs (`⌘T`) with **Your Streaming Apps** (1-click launch, hover Multiview `+`, signed-in status dot), **Trending From Your Subscriptions** (velocity-ranked uploads combining Atom RSS `<media:statistics views>` + per-profile `/feed/subscriptions` capture with optional DeArrow titles/thumbnails and *Hide Watched* / *Hide Shorts*), **Continue Watching** & Timestamp Bookmarks—plus a 1-click **Browse YouTube Web** escape hatch and a **Native Home** shelf pill (or Sidebar **Home**) to snap back.
- **Single YouTube Search Bar, Instant Mouse-Click Omnibox (`⌘L`) & Trimmed Top-Right Toolbar**: `cleanWebChrome` hides YouTube's redundant web search bar (`#masthead #center` / `yt-searchbox`) while keeping notifications & account controls intact, while the native Smart Omnibox splits instant mouse-click URL editing (`⌘L`) from a dedicated `⌘K` Command Palette trigger inside one stable Liquid Glass capsule. The trailing toolbar capsule shows 5 clean core actions (**Multiview**, **Mini-Player**, **Companion Drawer**, **Compact Header**, and **`•••` Controls Menu**) with PiP, AirPlay, Transcript, Bookmarks, Live Chat, Playback Speed, Precision Playback, and Appearance organized neatly inside `•••`.
- **Compact Single-Row Header (`⌘⌥\`)**: Collapse stacked multi-row chrome (`118–170pt`) into a single `52pt` Liquid Glass row in one click—featuring inline compact tabs (`32pt`), in-place Smart Omnibox morphing (`⌘L`), a compact `⊞ N` Multiview pill (`⌘⌥Z` Solo exit & layout popover), automatic secondary-control folding (`< 920pt`) and `N Tabs` collapsing (`< 880pt`) for Split Screen, preserved flanking drag gutters on the exact `26pt` traffic-light axis, and automatic `LivePulseStore` background-polling pause when the ticker is collapsed.
- **Context-Aware `+` Add-to-Grid & Tab Picker**: Header `[+]` (`⌘T`, hidden in Multiview) and Tab Strip `[+]` default cleanly to **New Tab** in single view and **Add to Grid** when Multiview is active (`GridPickerTargetMode`)—browsing all **18 built-in streaming services**, the **8 deduplicated Sports/Fantasy/Markets companion sites** (`ESPN Scores`, `NFL.com`, `Sleeper`, `ESPN Fantasy`, `Yahoo Fantasy`, `NFL Fantasy`, `Kalshi`, `Polymarket`), **Saved Multiview Presets**, **Open Tabs**, **Pinned Channels & Playlists**, detected **Clipboard URLs**, and custom **HTTPS URLs** in one filterable popover.
- **Grouped Shortcuts & Deep-Linkable Settings (`SettingsTabID`)**: **Settings → Shortcuts** displays all in-app shortcuts cleanly grouped across **Navigation & Tabs**, **Playback & Floating Video**, **Multiview Grid**, and **View & Companion** (`InAppShortcutCatalog`), while the Sidebar **Accounts** menu (`Add / Manage Profiles…`) deep-links directly to **Settings → Account & Data**.
- **Liquid Glass Chrome & Inter Typography**: Uses macOS 26/27 `.glassEffect` & `GlassEffectContainer` when compiled with Swift 6.2+ SDKs (gracefully falling back to `.regularMaterial` on macOS 14–15), paired with bundled **Inter v4.1** variable typography (`>= 10pt` integer ramp, `wght` / `opsz` axes, `cv05` & tabular numerals), WCAG 2.1 AA adaptive Day/Night tokens (`>= 4.5:1` across all 18 service badges), `>= 24pt` interactive hit targets, concentric corner radii, and automatic **Reduce Transparency** / **Increase Contrast** adaptation.
- **Seasonal Holiday Color Themes & Ambient Effects**: Offline Gregorian & Computus calendar detection across **9 WCAG 2.1 AA Day & Night palettes** (Thanksgiving Harvest, Winter Holidays, New Year's, Valentine's Day, St. Patrick's Day, Spring & Easter, Independence Day, Halloween, and Classic Crimson) with zero-polling `00:00:05` midnight rollover, manual pinning in **View → Holiday Theme** / **Settings → General** / `⌘K`, and zero-CPU WindowServer Core Animation `CAEmitterLayer` chrome-only effects (`Off / Subtle / Festive`) that pause automatically in Fullscreen, Focus Mode, and **Reduce Motion**.
- **Multi-Window & Multi-Display Workspaces (`⌘N`):** Open independent windows across multiple displays (`Open in New Window`, `Launch Preset in New Window`) with per-window Multiview, shared settings & Day/Night theme sync, dynamic window titles, a single conflict-free Floating Mini-Player, and **Multi-Display Sports Wall Workspaces** (normalized `[0...1]` frames, display matching by ID/name/index, and `glassgridyou://workspace` links).
- **Custom Sidebar Channel Folders & Folder RSS Decks**: Group pinned channels, playlists, and Companion sites into collapsible sidebar folders with 1-click **Open in Multiview**, dedicated chronological **Folder RSS Decks** with *Hide Watched*, non-destructive folder deletion, and `⌘K` Command Palette search.
- **Persistent 100-Item Up Next Watch Queue**: Queue YouTube and streaming URLs from the Channel Inbox, Sidebar, Menu Bar, `⌘K`, CLI, or MCP (`manage_watch_queue`) with automatic next-video advancement (cleanly paused when Sleep Timer *End of Current Video* or Multiview is active).
- **Sparkle 2 Silent Auto-Updates**: Signed releases include embedded Sparkle 2 EdDSA-verified auto-updates (with zero-dependency GitHub Releases fallback on source builds and forks).
- **Multi-Tab Architecture & Session Restoration**: Keeps background tab audio alive, supports drag-to-reorder, middle-click close, manual **Sleep Tab** (`Unload Page`), reopen closed tab (`⌘⇧T`), and lazy session restoration across launches.
- **Control Center Menu Bar**: Compact now-playing popover with 16:9 thumbnail, live interactive timeline scrubber, transport controls, chapter jump menu, Multiview audio switcher, and Sleep Timer.
- **System-Aware Auto-Pause**: Automatically pauses playback on AirPods/headphone disconnect (CoreAudio listener), screen lock, or macOS sleep — configurable in Settings.
- **Sleep Timer**: Countdown timers (15m, 30m, 45m, 60m, or **End of Current Video**) accessible from the Playback menu, Menu Bar, and Dock menu.
- **Dock Menu, Share Sheet & macOS Services**: Right-click the Dock icon for quick controls, share clean or timestamped links via `NSSharingServicePicker`, drag YouTube links onto the toolbar/tab strip, or right-click any YouTube link in another app → **Services → Open in GlassGrid You**.
- **Native In-Page Find (`⌘F`)**: Liquid Glass floating find bar powered by WebKit's native `WKFindConfiguration` with next/previous match cycling and `Esc` dismissal.
- **Clean Video Frame Capture**: Copy (`Copy Video Frame`) or save (`Save Video Frame…`) the current crisp video frame directly to the clipboard or PNG, with automatic DRM protection handling for YouTube TV.

### Playback, Multiview & Distraction-Free Controls
- **4K 60fps HDR10, Apple TV+ `ManagedMediaSource` & Hybrid WebKit Engine**: Native Safari desktop User-Agent, persistent WebKit cookie store for Google Sign-In and YouTube Premium, full YouTube player settings menu, clean YouTube TV (`tv.youtube.com`) FairPlay DRM support, strict preservation of page-managed `disableRemotePlayback` & `x-webkit-airplay="deny"` flags for Apple TV+ (`tv.apple.com`) 4K Dolby Vision playback, and service-agnostic AirPlay Display fallback hints.
- **Opt-In Real macOS Location Services for Live TV (`Allow macOS Location Services for Live TV`, OFF by default):** Uses genuine macOS Location Services (`CoreLocation` + macOS 27 `WKUIDelegate` geolocation permission, `NSLocationUsageDescription` / `NSLocationWhenInUseUsageDescription`, zero GPS spoofing) gated by `StreamingGeolocationPolicy` on a strict HTTPS main-frame allowlist (`tv.youtube.com` & trusted sports broadcasters, excluding auth/SSO subdomains) so YouTube TV verifies local games cleanly.
- **Video Only (`⌘⇧B`) & SPA Auth Recovery**: Automatically fits video players edge-to-edge on watch pages across all 18 streaming services while keeping login, browse, and guide pages untouched, tearing down cleanly on auth/MFA/CAPTCHA flows and lazily recovering after single-page sign-in transitions.
- **Live Pulse (`⌘⌥B` / `⌘⌥I`) & Opt-In Smart Sports Audio Auto-Focus**: Opt-in (**OFF by default**) NFL, NBA, MLB, and NHL live scoreboards, Sleeper & ESPN Public fantasy matchup tracking (with Starter vs. hollow `BN` Bench differentiation and sport-aware 1-line boxscores), custom `#1–#4` Sport Priority + 1-click Watched Stream Focus, strictly read-only Kalshi & Polymarket odds, configurable `0s`/`20s`/`35s` Spoiler Delay buffering, 15s-bucketed freshness + manual refresh, 1-click Manual Game Pin, 6 Fantasy/Markets Companion Quick-Launch tiles, and optional **Smart Live-Sports Audio Auto-Focus** (also strictly **OFF by default**, zero extra network requests, 45s dwell lock & 90s manual override grace after `⌘⌥1–4`).
- **Floating Multiview Grid (`⌘⇧M`) & Split Screen Awareness**: Floats single videos or full 2–4 stream Multiview Grids when leaving or covering the app, while staying docked during side-by-side Split Screen viewing.
- **Precision Playback (A-B Loop, Frame Step, `3.0×` Speed & FairPlay-Safe 21:9 Aspect Fill):** Set `A`/`B` loop boundaries with seek-cooldown safety (`>= 0.4s`), step single frames (`−1f` / `+1f`), pick up to `2.5×` & `3.0×` presets across player controls, and toggle 21:9 Aspect Fill (automatically bypassed on YouTube TV and strict FairPlay DRM services).
- **AI & Automation (`Settings → AI & Automation`) & One-Shot Plugins:** Opt-in local UNIX-socket & Streamable HTTP MCP server (`50` tools, `5` resources), standalone `glassgrid` CLI, 1-click `Connect All Detected` AI client setup, 1-click Elgato Stream Deck (`v1.10.0.0`, `11` actions with auto-discovery + `401` token-rotation recovery), 8 zero-dependency Raycast Script Commands + 9-command TypeScript Raycast extension, `~/.local/bin/glassgrid` symlink installer, `.glassgrid` zero-secret Multi-Mac Sync Bundles, Multi-Account Streaming Profiles (`WKWebsiteDataStore(forIdentifier:)`), Game-Start Auto-Tune & Local Reminders (`UNUserNotificationCenter`), Companion Live Chat (`⌘⌥U`), and 14 Siri App Intents.
- **Persistent Notes Companion Tab, Follow-Playback Transcripts, Folder RSS Decks & Up Next Queue:** Open the Companion Drawer **Notes** tab anytime (even with Live Pulse OFF) for Markdown scratchpad notes, auto-scrolling transcripts, 1-click cue bookmarking, Obsidian `.md` / AI Study Packet export, **Folder RSS Decks** with *Hide Watched*, and a local 100-item **Up Next Watch Queue**.
- **Privacy-Preserving Opt-In Integrations:**
  - **SponsorBlock (`7` categories), DeArrow & Return YouTube Dislike (all off by default):** Queries `sponsor.ajay.app` using only a 4-character SHA-256 video ID prefix (supporting `poi_highlight` 1-click jump markers + scrubber ticks), loads optional DeArrow thumbnails via `dearrow-thumb.ajay.app`, and offers strictly opt-in read-only <a href="https://returnyoutubedislike.com">Return YouTube Dislike</a> quality badges (`GET returnyoutubedislikeapi.com/votes?videoId=...` with 60s `429` backoff and zero user IDs).
  - **Live Search Autocomplete (`⌘K`)**: Uses an ephemeral, cookieless `URLSession` with short timeouts and a toggle in Settings.

---

## Keyboard Shortcuts

Every shortcut below matches the native macOS menu bar in [`YouTubeMacApp.swift`](Sources/YouTubeMac/YouTubeMacApp.swift):

### File, Windows & Tabs
| Shortcut | Action |
| :--- | :--- |
| `⌘N` | New Window |
| `⌘T` | New Tab |
| `⌘W` | Close Tab |
| `⌘⇧W` | Close Window |
| `⌘⇧T` | Reopen Closed Tab |
| `⌘⇧]` / `⌘⇧[` | Next / Previous Tab |
| `⌘1` – `⌘9` | Jump to Tab 1–9 |
| `⌘⇧V` | Open YouTube URL from Clipboard |
| `⌘⇧C` | Copy Current Link |
| `⌘⌥C` | Copy Link at Current Time |
| `⌘⇧O` | Open Current Page in Default Browser |

### Navigation & Search
| Shortcut | Action |
| :--- | :--- |
| `⌘K` | Command Palette & Search |
| `⌘J` | Flip to Last Stream (across all 18 services) |
| `⌘⇧J` | Quick Channel-Surf (24-entry MRU history) |
| `⌘L` | Focus URL Bar |
| `⌘F` / `⌘G` | Find on Page / Find Next |
| `⌘[` / `⌘]` | Back / Forward |
| `⌘R` | Reload / Stop Page |
| `⌘⇧H` | Home |
| `⌘⇧S` | Subscriptions |
| `⌘⌥L` | Watch Later |
| `⌘Y` | History |
| `⌘D` | Pin / Unpin Current Page |

### Playback & Window
| Shortcut | Action |
| :--- | :--- |
| `⌘\` | Play / Pause |
| `⌘⌥M` | Mute / Unmute |
| `⌘⇧P` | Picture in Picture |
| `⌘⇧M` | Toggle Floating Mini-Player / Multiview Grid (`Esc` to dock) |
| `⌘⌥O` | Toggle Floating Mini-Player Ghost Mode (`⌥` Hold to Peek) |
| `⌘⇧K` | Add Timestamp Bookmark at Current Time |
| `⌘⌥P` | Toggle Always on Top |
| `⌘⇧F` | Toggle Focus Mode |
| `⌘⌥T` | Toggle Theater Mode |
| `⌘⇧B` | Toggle Video Only / Show Full Page |
| `⌘⌥]` / `⌘⌥[` / `⌘⌥0` | Playback Speed +0.1× / −0.1× / Reset 1× |
| *Playback Menu* | A-B Loop (`Set A` / `Set B` / `Toggle` / `Clear`), Frame Step (`−1f` / `+1f`), `21:9` Aspect Fill & `Jump to Highlight` |

### Multiview
| Shortcut | Action |
| :--- | :--- |
| `⌘⇧G` | Enter / Exit Multiview |
| `⌘⌥G` | Cycle Layout (Grid / Spotlight / Stacked) |
| `⌘⌥Z` | Solo / Expand Focused Multiview Tile (`Esc` to return to Grid) |
| `⌘⌥1` – `⌘⌥4` | Focus Audio on Stream 1–4 |
| `⌘⌥→` / `⌘⌥←` | Next / Previous Stream Audio |

### View
| Shortcut | Action |
| :--- | :--- |
| `⌘⌥S` | Toggle Sidebar |
| `⌘⌥\` | Toggle Compact Single-Row Header |
| `⌘⌥B` | Toggle Live Pulse Ticker Bar |
| `⌘⌥I` | Toggle Companion Drawer (Notes & Transcript / Live Sports / Chat) |
| `⌘⌥U` | Toggle Live Chat in Companion Drawer (YouTube & Twitch) |
| `⌘⇧L` | Switch Day / Night Mode |
| `⌘=` / `⌘-` / `⌘0` | Zoom In / Zoom Out / Actual Size |

---

## Requirements

- **macOS 14.0 (Sonoma)** or later *(authentic Liquid Glass on macOS 26+; `.regularMaterial` fallback on macOS 14–15)*
- **Xcode 16+** / **Swift 6.0+** toolchain (macOS Command Line Tools or full Xcode)

---

## Download & Support

GlassGrid You's source code is **100% open-source under the MIT License** — with zero telemetry, zero subscriptions, and zero paywalls.

- **Latest Signed & Apple-Notarized `.dmg` (`v1.10.1`, Sparkle Build 17, $12 One-Time):** [Download GlassGrid You for macOS on Polar](https://buy.polar.sh/polar_cl_hrRm8ICI2Rcxj2eekSvW7EA6mN6GQHzJypUaN4AEVYb) — instant Gatekeeper-trusted macOS installer (macOS 14.0+, `12,267,252` bytes, SHA-256 `90315b25579eda18e9845898909c6b8c11065b43682704719750515fb962a54a`, Sparkle 2 EdDSA Build 17) bundling the **Native Liquid Glass Home Screen** (`Use Native Home Screen`, default ON, with **Your Streaming Apps** + **Trending From Your Subscriptions** + **Continue Watching** + 1-click **Browse YouTube Web**), **Apple TV+ (`tv.apple.com`) `ManagedMediaSource` FairPlay Playback Fix & macOS 14–27 AirPlay Picker Fix**, instant **Omnibox Mouse-Click Focus (`⌘L`)**, opt-in **Real macOS Location Services for Live TV** (`Allow macOS Location Services for Live TV`, OFF by default), plus the **10-fix UX & Navigation Audit Polish**, **Multi-Account Streaming Profiles (`WKWebsiteDataStore(forIdentifier:)`)**, **Game-Start Auto-Tune & Local Reminders**, **Configurable Multiview Audio Ducking (`5%–60%`)**, **`.glassgrid` Zero-Secret Sync Bundle**, `50` local MCP tools, 1-click **Stream Deck (`v1.10.0.0`)**, **Raycast (`v1.10.0`)**, and **CLI (`glassgrid`)** installers, and **`214` Swift tests (`113` XCTest + `101` Swift Testing across `17` suites) + `14` Stream Deck tests**. See the full diff history in the **[Release Log](https://glassgridyou.com/changelog.html)**.
- **Direct One-Shot Plugin Downloads (`v1.10.0`):** [Elgato Stream Deck Plugin (`.streamDeckPlugin`)](https://updates.glassgridyou.com/plugins/GlassGrid-You-StreamDeck-v1.10.0.streamDeckPlugin) (`376,699` bytes, SHA-256 `b046c73592eb26802ad05f60369e31014b56edbebbcb4586109fe8b04bbf57d0`) · [Raycast Script Commands Pack (`.zip`)](https://updates.glassgridyou.com/plugins/GlassGrid-You-Raycast-Scripts-v1.10.0.zip) (`12,572` bytes, SHA-256 `c3d5daff2f00d9135441a62cbe48f6977b96b62260768dd99d32e685b50b41c8`).
- **Build from Source (`v1.10.1` — MIT):** Build identically from source (`./scripts/bundle.sh` or `brew tap ZacharyZell/tap && brew install glassgrid-you`, 100% sandbox-clean offline with zero `HOMEBREW_NO_SANDBOX=1` and zero `node` required), verified across **`214` Swift tests (`113` XCTest + `101` Swift Testing across `17` suites) + `14` Stream Deck tests**.
- **Support Development:** You can also support ongoing development via [GitHub Sponsors](https://github.com/sponsors/ZacharyZell). Maintainers packaging signed & notarized releases can run `./scripts/release-dmg.sh` (see [`docs/RELEASING.md`](docs/RELEASING.md)).

---

## Build & Install

```bash
# Option A: Install from MIT source via Homebrew tap (100% sandbox-clean offline — Xcode 16+ only, NO HOMEBREW_NO_SANDBOX=1 and NO node required; embeds Sparkle 2.10.1 binary resource)
brew tap ZacharyZell/tap
brew install glassgrid-you

# Option B: Clone & build locally
git clone https://github.com/ZacharyZell/glassgrid-you.git
cd glassgrid-you

# Run unit tests (Swift 6 strict concurrency — 214 Swift tests)
swift test

# Build release binaries, generate Liquid Glass AppIcon.icns, sign, and install to /Applications
./scripts/bundle.sh

# Optional: install Stream Deck plugin, 8 Raycast Script Commands, and ~/.local/bin/glassgrid symlink
./scripts/install-plugins.sh --all

# Optional: package standalone .streamDeckPlugin & Raycast .zip archives into build/plugins/
./scripts/package-plugins.sh

# Optional: query or control the running app with the bundled CLI (enable in Settings -> AI & Automation)
glassgrid status
```

This installs **`/Applications/GlassGrid You.app`** (bundle identifier `com.glassgridyou.mac`, URL scheme `glassgridyou://`) along with the bundled `Contents/MacOS/glassgrid` CLI/MCP executable, `Metadata.appintents`, and bundled one-shot plugin resources (`Plugins/`).

> **Code Signing & Gatekeeper Note:** `./scripts/bundle.sh` performs an ad-hoc code signature (`codesign --force --sign -`) intended for local builds on your own Mac. To build a Hardened Runtime signed & notarized `.dmg` for distribution, use `./scripts/release-dmg.sh` (see [`docs/RELEASING.md`](docs/RELEASING.md)).

---

## Architecture & Engineering Invariants

GlassGrid You is organized into three Swift Package Manager targets plus a unit test suite:

- **`Sources/YouTubeMacCore`**: Pure Swift 6 testable domain logic (`YouTubeURLRouter`, `StreamingServices`, `StreamingProfileModels`, `StreamingGeolocationPolicy`, `CleanBoxRules`, `DesignSystemMetrics`, `HolidayTheme`, `WindowDisplayRouter`, `WindowWorkspaceModels`, `GlassGridSyncBundle`, `ChannelSurfHistory`, `LiveChatModels`, `EnhancementScript`, `MultiviewLayout`, `CommandPaletteEngine`, `SponsorBlockClient`, `DeArrowClient`, `ReturnYouTubeDislikeClient`, `ChannelInboxClient`, `TranscriptModels`, `YouTubeSuggestClient`, `VideoChapterParser`, `SessionModels`, `MiniPlayerGeometry`, `WindowOcclusion`, `WindowChromeLayout`, `UpdateChecker`, `SparkleConfiguration`, `WindowTitleFormatter`, `LivePulse/*` including `SmartAudioFocusEngine` & `GameReminderModels`, plus `Agent/*`).
- **`Sources/YouTubeMac`**: Native SwiftUI + AppKit + WebKit application (`AppCoordinator`, `AppController`, `BrowserTab`, `TabWebViewHost`, `NativeHomeScreenView`, `HomeShelfView`, `StreamingGeolocationBridge`, `FloatingMiniPlayerController`, `NotchMediaHUDController`, `GlobalHotKeyManager`, `SystemPlaybackGuard`, `SparkleUpdaterManager`, `OnboardingView`, `OnboardingSignInWebView`, `AirPlayPopoverView`, `TranscriptPopoverView`, `BookmarksPopoverView`, `MultiviewView`, `CommandPaletteView`, `MenuBarView`, `SettingsView`, `AppleChrome`, `DesignTokens`, `HolidayEffectsOverlay`, `AgentBridgeController`, `GlassGridAppIntents`, `LivePulseStore`, `LivePulseTickerBar`, `LivePulseFreshnessView`, `LiveCompanionDrawerView`, `CompanionDrawerDividerNSView`, and `LivePulseSettingsTabView`).
- **`Sources/GlassGridCLI`**: Standalone CLI and stdio MCP server executable (`GlassGridCLIMain`, `AgentUnixSocketClient`) with zero AppKit, WebKit, CoreText, or Sparkle linkage.
- **`Tests/YouTubeMacCoreTests`**: **214 Swift unit tests** (`113` XCTest + `101` Swift Testing across `17` suites: `YouTubeMacCoreTests`, `V140FeaturesTests`, `V141FeaturesTests`, `V150FeaturesTests`, `V160FeaturesTests`, `V170FeaturesTests`, `V180FeaturesTests`, `UXAuditPolishTests`, `V110FeaturesTests`, `AgentControlTests`, `OneShotPluginsTests`, `LivePulseTests`, `DesignSystemTests`, `HolidayThemeTests`, `CompactHeaderAndPickerTests`, and offline `WKWebView` `CleanBoxDOMFixtureTests`) + **14 Stream Deck plugin tests**.

Key engineering invariants enforced in code and CI (see [`AGENTS.md`](AGENTS.md)):
1. **Zero CSS `:has(` selectors** and **zero `MutationObserver` loops** in injected page scripts to preserve smooth 4K 60fps HDR10 compositing.
2. **Zero `AudioContext` hijacking**, **zero `ytInitialPlayerResponse` mutation**, and **strict preservation of page-managed `disableRemotePlayback` / `ManagedMediaSource` & `x-webkit-airplay="deny"` flags** — WebKit's native AVFoundation, `ManagedMediaSource`, and FairPlay DRM pipelines stay completely untouched.
3. **Strict fullscreen immutability** — `TabWebViewHost` never mutates `WKWebView` hierarchies while any tab is in native macOS video fullscreen.
4. **Swift 6 strict concurrency** — zero warnings and zero errors across debug and release builds.

---

## Privacy & Data

- All cookies and sign-in state live exclusively in Apple's native WebKit persistent `WKWebsiteDataStore` on your Mac; Multi-Account Streaming Profiles (`8` max) isolate custom accounts into dedicated `WKWebsiteDataStore(forIdentifier:)` containers while storing only non-secret profile metadata in `UserDefaults` and `.glassgrid` sync bundles.
- Local history (Continue Watching, Most Watched Channels, Saved Multiview Presets, per-profile `/feed/subscriptions` Native Home Screen metadata capped at `40` entries/profile, and in-memory/local Channel-Surf history excluding auth/SSO/generic feed URLs) is stored locally in `UserDefaults` and can be cleared anytime in **Settings → Account & Data**. Portable `.glassgrid` Multi-Mac Backup & Sync Bundles export strictly non-secret workspaces, profile metadata, presets, bookmarks, pins/folders, enabled services, and display/playback preferences (`Use Native Home Screen` included; never cookies, tokens, signed-in flags, HTTP/hotkey privileges, fantasy usernames, Channel-Surf history, `/feed/subscriptions` cache, or Live TV Location Services settings).
- **Opt-In macOS Location Services for Live TV (`Allow macOS Location Services for Live TV`):** Ships strictly **OFF by default** with zero GPS spoofing. When enabled and approved via macOS TCC (`CoreLocation` / macOS 27 `WKUIDelegate`), genuine on-device OS coordinates are forwarded solely on HTTPS main frames to strictly allowlisted live TV and sports broadcast origins (`tv.youtube.com`, `youtube.com`, `fubo.tv`, `sling.com`, `espn.com`, `nfl.com`, `mlb.com`, `nba.com`, `peacocktv.com`, `paramountplus.com`, `hulu.com`, `hbomax.com`, `max.com`, `primevideo.com`, `amazon.com`, excluding auth/SSO subdomains) and are never stored on disk or uploaded to any GlassGrid You server.
- AI/MCP/CLI/Siri automation ships strictly **OFF by default**; local CLI IPC uses owner-only `0600` UNIX sockets (`getpeereid` verified), opt-in HTTP binds strictly to `127.0.0.1` with a 256-bit Bearer token (`0600` `http-token` + non-secret `0600` `http-connection.json` inside `0700` `~/Library/Application Support/GlassGridYou/`), offline plugin installers stage locally under `Installers/` & `RaycastScripts/`, and cookies, SSO/transient auth flows, payment URLs, and arbitrary JS execution remain permanently blocked.
- **Live Pulse (`Settings → Live Pulse`) ships strictly OFF by default** and is **strictly read-only** (zero order execution, wallet signing, or wagering). When enabled, all sports/fantasy/market fetches run over cookieless ephemeral `URLSession`s without touching WebKit cookies, only Sleeper's projected public player directory is cached locally for 24h in `~/Library/Application Support/GlassGridYou/SleeperCache/`, and scheduled **Game-Start Auto-Tune & Local Reminders** run 100% locally on-device using `UNUserNotificationCenter` (zero APNs push tokens or remote servers). Companion Live Chat (`⌘⌥U`, unified in the Companion Drawer's **Chat** tab) uses a strictly lazy, isolated, zero-script-injection `WKWebView` allowlisted to `youtube.com/live_chat` and `twitch.tv/popout/.../chat` without enabling sports polling.
- No analytics, telemetry, crash-reporting SDKs, or third-party trackers are included.

---

## Contributing & License

Pull requests and issue reports are welcome! Before opening a PR, please review [`AGENTS.md`](AGENTS.md) and ensure `swift test` and `swift build -c release` pass with zero warnings.

Released under the [MIT License](LICENSE). Bundled **Inter v4.1** variable typography (`Sources/YouTubeMac/Resources/Fonts/InterVariable.ttf`) is licensed under the [SIL Open Font License 1.1](Sources/YouTubeMac/Resources/Fonts/OFL.txt).
