#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

PLUGIN_VERSION="${PLUGIN_VERSION:-1.10.0}"
STREAMDECK_DIR="$ROOT_DIR/extras/streamdeck-plugin"
SD_PLUGIN_DIR="$STREAMDECK_DIR/com.glassgridyou.streamdeck.sdPlugin"
RAYCAST_SCRIPTS_SRC="$ROOT_DIR/extras/raycast-glassgrid"
OUT_DIR="$ROOT_DIR/build/plugins"

# Ensure Node >= 20 is available on PATH (fallback to ~/.local/node22/bin when missing).
NEED_NODE_FALLBACK=0
if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
    NEED_NODE_FALLBACK=1
else
    NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)"
    if [[ "$NODE_MAJOR" -lt 20 ]]; then
        NEED_NODE_FALLBACK=1
    fi
fi
if [[ "$NEED_NODE_FALLBACK" == "1" ]]; then
    for candidate_bin in "$HOME/.local/node22/bin" "/opt/homebrew/bin" "/usr/local/bin"; do
        if [[ -x "$candidate_bin/node" && -x "$candidate_bin/npm" ]]; then
            export PATH="$candidate_bin:$PATH"
            break
        fi
    done
fi

if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
    echo "Error: Node.js (>= 20) and npm are required to package plugins." >&2
    exit 1
fi

echo "==> Rebuilding & testing Stream Deck plugin..."
(
    cd "$STREAMDECK_DIR"
    if [[ ! -d node_modules ]]; then
        npm install --no-audit --no-fund
    fi
    npm run typecheck
    npm run build
    npm test
)

echo "==> Verifying $SD_PLUGIN_DIR bundle integrity..."
MANIFEST_PATH="$SD_PLUGIN_DIR/manifest.json"
if [[ ! -f "$MANIFEST_PATH" ]]; then
    echo "Error: Missing manifest.json at $MANIFEST_PATH" >&2
    exit 1
fi

if [[ -d "$SD_PLUGIN_DIR/node_modules" ]] || find "$SD_PLUGIN_DIR" -name "node_modules" -print -quit | grep -q .; then
    echo "Error: Unexpected node_modules directory inside $SD_PLUGIN_DIR" >&2
    exit 1
fi

if find "$SD_PLUGIN_DIR" \( -name "*.node" -o -name "*.dylib" -o -name "*.so" -o -name "*.wasm" \) -print -quit | grep -q .; then
    echo "Error: Unexpected native addon or binary artifact inside $SD_PLUGIN_DIR" >&2
    exit 1
fi

while IFS= read -r -d '' file_path; do
    file_desc="$(file -b "$file_path" 2>/dev/null || true)"
    if [[ "$file_desc" == *"Mach-O"* ]]; then
        echo "Error: Unexpected Mach-O binary inside $SD_PLUGIN_DIR: $file_path ($file_desc)" >&2
        exit 1
    fi
done < <(find "$SD_PLUGIN_DIR" -type f -print0)

node - "$SD_PLUGIN_DIR" <<'EOF'
const fs = require("node:fs");
const path = require("node:path");

const sdPluginDir = process.argv[2];
const manifestPath = path.join(sdPluginDir, "manifest.json");
const raw = fs.readFileSync(manifestPath, "utf8");
const manifest = JSON.parse(raw);

if (manifest.CodePath !== "bin/plugin.cjs") {
  console.error(`Error: manifest.json CodePath must be "bin/plugin.cjs", got ${JSON.stringify(manifest.CodePath)}`);
  process.exit(1);
}

const codeFile = path.join(sdPluginDir, manifest.CodePath);
if (!fs.existsSync(codeFile) || fs.statSync(codeFile).size === 0) {
  console.error(`Error: Missing or empty CodePath artifact at ${codeFile}`);
  process.exit(1);
}

function hasDebugKey(obj) {
  if (!obj || typeof obj !== "object") return false;
  if (Object.prototype.hasOwnProperty.call(obj, "Debug")) return true;
  return Object.values(obj).some(hasDebugKey);
}

if (hasDebugKey(manifest) || raw.includes('"Debug"')) {
  console.error('Error: manifest.json must not contain "Debug" in release builds.');
  process.exit(1);
}

function assertIconExists(relPath, label, allowedExts) {
  if (typeof relPath !== "string" || relPath.trim() === "") {
    console.error(`Error: Missing required ${label} in manifest.json`);
    process.exit(1);
  }
  const hasExt = /\.[a-z0-9]+$/i.test(relPath);
  const candidates = hasExt
    ? [relPath]
    : allowedExts.map((ext) => `${relPath}${ext}`);
  const found = candidates.some((cand) => fs.existsSync(path.join(sdPluginDir, cand)));
  if (!found) {
    console.error(`Error: Missing icon file for ${label}: tried ${candidates.join(", ")}`);
    process.exit(1);
  }
}

assertIconExists(manifest.Icon, "manifest.Icon", [".png"]);
if (manifest.CategoryIcon !== undefined) {
  assertIconExists(manifest.CategoryIcon, "manifest.CategoryIcon", [".png", ".svg"]);
}

if (!Array.isArray(manifest.Actions) || manifest.Actions.length === 0) {
  console.error("Error: manifest.json Actions array is missing or empty.");
  process.exit(1);
}

manifest.Actions.forEach((action, idx) => {
  const prefix = `Actions[${idx}] (${action.UUID || "unknown"})`;
  assertIconExists(action.Icon, `${prefix}.Icon`, [".png", ".svg"]);
  if (!Array.isArray(action.States) || action.States.length === 0) {
    console.error(`Error: ${prefix}.States must be non-empty.`);
    process.exit(1);
  }
  action.States.forEach((state, sIdx) => {
    assertIconExists(state.Image, `${prefix}.States[${sIdx}].Image`, [".png", ".svg", ".gif"]);
  });
  if (action.Encoder) {
    if (action.Encoder.Icon !== undefined) {
      assertIconExists(action.Encoder.Icon, `${prefix}.Encoder.Icon`, [".png", ".svg"]);
    }
    if (action.Encoder.background !== undefined) {
      assertIconExists(action.Encoder.background, `${prefix}.Encoder.background`, [".png", ".svg"]);
    }
  }
});

console.log(`    Verified manifest.json (${manifest.Actions.length} actions, CodePath=${manifest.CodePath})`);
EOF

echo "==> Packaging Stream Deck archives..."
mkdir -p "$OUT_DIR"

STAGE_DIR="$(mktemp -d)"
cleanup() {
    rm -rf "$STAGE_DIR"
}
trap cleanup EXIT

STAGED_SD="$STAGE_DIR/com.glassgridyou.streamdeck.sdPlugin"
mkdir -p "$STAGED_SD"
rsync -a \
    --exclude=".DS_Store" \
    --exclude="._*" \
    --exclude="__MACOSX" \
    --exclude="node_modules" \
    "$SD_PLUGIN_DIR/" "$STAGED_SD/"
xattr -cr "$STAGED_SD" 2>/dev/null || true

CANONICAL_SD_PKG="$OUT_DIR/com.glassgridyou.streamdeck.streamDeckPlugin"
VERSIONED_SD_PKG="$OUT_DIR/GlassGrid-You-StreamDeck-v${PLUGIN_VERSION}.streamDeckPlugin"
rm -f "$CANONICAL_SD_PKG" "$VERSIONED_SD_PKG"

COPYFILE_DISABLE=1 ditto -c -k --norsrc --keepParent "$STAGED_SD" "$CANONICAL_SD_PKG"
cp -f "$CANONICAL_SD_PKG" "$VERSIONED_SD_PKG"

verify_zip_clean() {
    local archive_path="$1"
    local listing
    listing="$(unzip -l "$archive_path")"
    if echo "$listing" | grep -qE "(\.DS_Store|__MACOSX/|node_modules/)"; then
        echo "Error: Archive $archive_path contains forbidden entries:" >&2
        echo "$listing" >&2
        exit 1
    fi
}

verify_zip_clean "$CANONICAL_SD_PKG"
verify_zip_clean "$VERSIONED_SD_PKG"

echo "==> Packaging Raycast Script Commands..."
RAYCAST_OUT_DIR="$OUT_DIR/RaycastScripts"
rm -rf "$RAYCAST_OUT_DIR"
mkdir -p "$RAYCAST_OUT_DIR"

for sh_file in "$RAYCAST_SCRIPTS_SRC"/*.sh; do
    if [[ -f "$sh_file" ]]; then
        install -m 0755 "$sh_file" "$RAYCAST_OUT_DIR/$(basename "$sh_file")"
    fi
done

if [[ ! -f "$RAYCAST_SCRIPTS_SRC/icon.png" ]]; then
    echo "Error: Missing $RAYCAST_SCRIPTS_SRC/icon.png" >&2
    exit 1
fi
install -m 0644 "$RAYCAST_SCRIPTS_SRC/icon.png" "$RAYCAST_OUT_DIR/icon.png"

if [[ -f "$RAYCAST_SCRIPTS_SRC/README.md" ]]; then
    install -m 0644 "$RAYCAST_SCRIPTS_SRC/README.md" "$RAYCAST_OUT_DIR/README.md"
fi

xattr -cr "$RAYCAST_OUT_DIR" 2>/dev/null || true

RAYCAST_ZIP="$OUT_DIR/GlassGrid-You-Raycast-Scripts-v${PLUGIN_VERSION}.zip"
rm -f "$RAYCAST_ZIP"
COPYFILE_DISABLE=1 ditto -c -k --norsrc --keepParent "$RAYCAST_OUT_DIR" "$RAYCAST_ZIP"
verify_zip_clean "$RAYCAST_ZIP"

echo "==> Packaged plugins successfully:"
ls -lh "$CANONICAL_SD_PKG" "$VERSIONED_SD_PKG" "$RAYCAST_ZIP"
