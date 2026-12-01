# Homebrew Tap & Source-Build Guide for GlassGrid You

This directory contains the Homebrew template for **GlassGrid You** (`v1.6.0`), licensed under the **MIT License**.

## Polar `$12` Signed `.dmg` vs. MIT Source Formula

GlassGrid You uses a transparent dual distribution model:

1. **Public MIT Source Formula (`glassgrid-you.rb` — Recommended for Public Tap):**
   - Compiles **GlassGrid You** locally on the user's Mac directly from the MIT-licensed GitHub release tarball (`https://github.com/ZacharyZell/glassgrid-you/archive/refs/tags/v1.6.0.tar.gz`; compute its SHA-256 after pushing `v1.6.0` with `curl -fsSL https://github.com/ZacharyZell/glassgrid-you/archive/refs/tags/v1.6.0.tar.gz | shasum -a 256`).
   - Preserves **100% of features** from the MIT source tree while **not bypassing** the `$12` Polar checkout for the pre-built, Developer ID–signed, Apple-notarized `.dmg`.
   - Requires Xcode 16+ (Swift 6.0) and Node 20+ (to bundle the embedded Stream Deck plugin during `./scripts/bundle.sh`).
   - Note on SwiftPM `Sparkle` dependency: because Swift Package Manager resolves `sparkle-project/Sparkle` from GitHub during the first build, Homebrew's strict build sandbox may block network access unless the tap formula vendors Sparkle or the user installs with `HOMEBREW_NO_SANDBOX=1` (or runs `./scripts/bundle.sh` directly from a git clone).

2. **Optional Direct `.dmg` Cask (Maintainer / Private Tap Only):**
   - **Do NOT publish** a public Cask pointing at `https://updates.glassgridyou.com/GlassGrid-You-1.6.0.dmg` if you intend to keep the signed & notarized `.dmg` gated behind Polar's `$12` one-time checkout (`https://buy.polar.sh/polar_cl_hrRm8ICI2Rcxj2eekSvW7EA6mN6GQHzJypUaN4AEVYb`).
   - Only publish a Cask if you decide to make the signed `.dmg` free/open-access or use a private tap for paying customers.

## Publishing `ZacharyZell/homebrew-tap`

1. Create a public GitHub repository named **`ZacharyZell/homebrew-tap`**.
2. Copy [`glassgrid-you.rb`](glassgrid-you.rb) into `Formula/glassgrid-you.rb` inside that repository:
   ```bash
   mkdir -p homebrew-tap/Formula
   cp extras/homebrew/glassgrid-you.rb homebrew-tap/Formula/glassgrid-you.rb
   ```
3. Validate Ruby syntax and Homebrew audit locally:
   ```bash
   ruby -c homebrew-tap/Formula/glassgrid-you.rb
   brew audit --strict --formula homebrew-tap/Formula/glassgrid-you.rb
   ```
4. Push `homebrew-tap` to GitHub. Users on macOS 14+ with Xcode 16+ can then build from MIT source with:
   ```bash
   brew tap ZacharyZell/tap
   HOMEBREW_NO_SANDBOX=1 brew install --build-from-source ZacharyZell/tap/glassgrid-you
   ```

## Updating for Future Releases

When tagging a new release `vX.Y.Z`:
1. Fetch the exact GitHub tag tarball SHA-256:
   ```bash
   curl -fsSL "https://github.com/ZacharyZell/glassgrid-you/archive/refs/tags/vX.Y.Z.tar.gz" | shasum -a 256
   ```
2. Update `url`, `sha256`, and `ENV["APP_BUILD"]` in `Formula/glassgrid-you.rb`.

## Optional Maintainer-Only Cask Template (Do Not Publish Publicly While Polar Checkout Is Active)

If you ever distribute the signed & Apple-notarized `.dmg` publicly via Homebrew Cask, place this in `Casks/glassgrid-you.rb` in `ZacharyZell/homebrew-tap`:

```ruby
cask "glassgrid-you" do
  version "1.6.0"
  sha256 "f502201e2d4d45f43a31f543cc2c6e3eab92176aab93c3bbab12996335fa965c"

  url "https://updates.glassgridyou.com/GlassGrid-You-#{version}.dmg",
      verified: "updates.glassgridyou.com/"
  name "GlassGrid You"
  desc "Native macOS Multiview client for YouTube, YouTube TV & 18 streaming services"
  homepage "https://glassgridyou.com"

  livecheck do
    url "https://glassgridyou.com/appcast.xml"
    strategy :sparkle, &:short_version
  end

  auto_updates true
  depends_on macos: ">= :sonoma"

  app "GlassGrid You.app"
  binary "#{appdir}/GlassGrid You.app/Contents/MacOS/glassgrid"

  zap trash: [
    "~/Library/Application Support/GlassGridYou",
    "~/Library/Preferences/com.glassgridyou.mac.plist",
    "~/Library/Caches/com.glassgridyou.mac",
  ]
end
```
