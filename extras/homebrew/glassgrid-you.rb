class GlassgridYou < Formula
  desc "Native macOS Multiview client for YouTube, YouTube TV & 18 streaming services"
  homepage "https://glassgridyou.com"
  url "https://github.com/ZacharyZell/glassgrid-you/archive/refs/tags/v1.8.0.tar.gz"
  # Update sha256 with `curl -fsSL https://github.com/ZacharyZell/glassgrid-you/archive/refs/tags/v1.8.0.tar.gz | shasum -a 256` after pushing tag v1.8.0
  sha256 "cb96437127d9e8e0501352ffbfa4a361d21ad4ab40d8560fb0682cc4110e0841"
  license "MIT"
  head "https://github.com/ZacharyZell/glassgrid-you.git", branch: "main"

  depends_on macos: :sonoma
  depends_on xcode: ["16.0", :build]

  resource "sparkle" do
    url "https://github.com/sparkle-project/Sparkle/releases/download/2.10.1/Sparkle-for-Swift-Package-Manager.zip"
    sha256 "4c2e48a3e50ebcc2c88a58a4c7264a1a99c3c31857ce754357afb9cdb323022a"
  end

  def install
    # Stage Sparkle.xcframework locally inside buildpath so SwiftPM builds offline inside Homebrew's sandbox.
    resource("sparkle").stage(buildpath/"Vendor/Sparkle")
    # Remove pinned remote Sparkle Package.resolved so SwiftPM uses local BinaryTarget offline.
    rm_f buildpath/"Package.resolved"

    # Build GlassGrid You.app + glassgrid CLI from source using the repo bundler.
    # SKIP_INSTALL=1 outputs to build/GlassGrid You.app instead of writing directly to /Applications.
    ENV["APP_VERSION"] = version.to_s
    ENV["APP_BUILD"] = "14"
    ENV["SKIP_INSTALL"] = "1"
    ENV["SKIP_BUNDLED_PLUGINS"] = "1"
    ENV["GLASSGRID_SPARKLE_LOCAL_PATH"] = "Vendor/Sparkle/Sparkle.xcframework"
    ENV["CODESIGN_IDENTITY"] = "-"

    system "bash", "./scripts/bundle.sh"

    prefix.install "build/GlassGrid You.app"
    bin.install_symlink prefix/"GlassGrid You.app/Contents/MacOS/glassgrid"
  end

  def caveats
    <<~EOS
      GlassGrid You.app has been built from MIT source (ad-hoc signed) at:
        #{opt_prefix}/GlassGrid You.app

      To launch from Spotlight or /Applications, create a symlink or copy it:
        ln -sf "#{opt_prefix}/GlassGrid You.app" "/Applications/GlassGrid You.app"

      Note: The `glassgrid` CLI binary is linked at #{HOMEBREW_PREFIX}/bin/glassgrid.
      If you prefer the Apple-notarized, Sparkle 2 auto-updating .dmg installer,
      download it at https://glassgridyou.com ($12 one-time via Polar).
    EOS
  end

  test do
    assert_path_exists prefix/"GlassGrid You.app/Contents/MacOS/GlassGridYou"
    assert_path_exists bin/"glassgrid"
    output = shell_output("#{bin}/glassgrid --help 2>&1", 0)
    assert_match "glassgrid", output.downcase
  end
end
