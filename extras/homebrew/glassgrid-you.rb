class GlassgridYou < Formula
  desc "Native macOS Multiview client for YouTube, YouTube TV & 18 streaming services"
  homepage "https://glassgridyou.com"
  url "https://github.com/ZacharyZell/glassgrid-you/archive/refs/tags/v1.7.0.tar.gz"
  # Update sha256 with `curl -fsSL https://github.com/ZacharyZell/glassgrid-you/archive/refs/tags/v1.7.0.tar.gz | shasum -a 256` after pushing tag v1.7.0
  sha256 "2733df4bd8477adbaf4538177bcdd8cacf893b63eb55028b2dafc9c60dcab1a5"
  license "MIT"
  head "https://github.com/ZacharyZell/glassgrid-you.git", branch: "main"

  depends_on macos: :sonoma
  depends_on xcode: ["16.0", :build]
  depends_on "node" => :build

  def install
    # Build GlassGrid You.app + glassgrid CLI from source using the repo bundler.
    # SKIP_INSTALL=1 outputs to build/GlassGrid You.app instead of writing directly to /Applications.
    ENV["APP_VERSION"] = version.to_s
    ENV["APP_BUILD"] = "13"
    ENV["SKIP_INSTALL"] = "1"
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
