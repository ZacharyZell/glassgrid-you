#!/usr/bin/env bash
set -euo pipefail

PLUGIN_VERSION="${PLUGIN_VERSION:-1.10.0}"
GLASSGRID_APP_PATH="${GLASSGRID_APP_PATH:-/Applications/GlassGrid You.app}"
GLASSGRID_CLI_BIN="$GLASSGRID_APP_PATH/Contents/MacOS/glassgrid"

STREAMDECK_DOWNLOAD_URL="https://updates.glassgridyou.com/plugins/GlassGrid-You-StreamDeck-v${PLUGIN_VERSION}.streamDeckPlugin"
RAYCAST_DOWNLOAD_URL="https://updates.glassgridyou.com/plugins/GlassGrid-You-Raycast-Scripts-v${PLUGIN_VERSION}.zip"

SCRIPT_PATH="${BASH_SOURCE[0]:-}"
REPO_ROOT=""
if [[ -n "$SCRIPT_PATH" && -f "$SCRIPT_PATH" ]]; then
    CANDIDATE_ROOT="$(cd "$(dirname "$SCRIPT_PATH")/.." && pwd)"
    if [[ -d "$CANDIDATE_ROOT/extras/raycast-glassgrid" ]]; then
        REPO_ROOT="$CANDIDATE_ROOT"
    fi
fi

print_usage() {
    cat <<'EOF'
GlassGrid You Plugin & CLI Installer

Usage:
  install-plugins.sh [options]

Options:
  --all         Install Stream Deck plugin, Raycast Script Commands, and CLI symlink (default)
  --streamdeck  Install the Elgato Stream Deck plugin
  --raycast     Install Raycast Script Commands to ~/Library/Application Support/GlassGridYou/RaycastScripts
  --cli         Symlink the GlassGrid You CLI binary into ~/.local/bin/glassgrid
  -h, --help    Show this help message

Examples:
  ./scripts/install-plugins.sh --all
  ./scripts/install-plugins.sh --raycast --cli
EOF
}

DO_STREAMDECK=0
DO_RAYCAST=0
DO_CLI=0

if [[ $# -eq 0 ]]; then
    DO_STREAMDECK=1
    DO_RAYCAST=1
    DO_CLI=1
else
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --all)
                DO_STREAMDECK=1
                DO_RAYCAST=1
                DO_CLI=1
                ;;
            --streamdeck)
                DO_STREAMDECK=1
                ;;
            --raycast)
                DO_RAYCAST=1
                ;;
            --cli)
                DO_CLI=1
                ;;
            -h|--help)
                print_usage
                exit 0
                ;;
            *)
                echo "Unknown option: $1" >&2
                print_usage >&2
                exit 1
                ;;
        esac
        shift
    done
fi

TMP_WORK_DIR="$(mktemp -d)"
cleanup() {
    rm -rf "$TMP_WORK_DIR"
}
trap cleanup EXIT

assert_not_symlink_or_foreign_owner() {
    local path="$1"
    if [[ -L "$path" ]]; then
        echo "Error: Refusing symlink at $path" >&2
        return 1
    fi
    if [[ -e "$path" ]]; then
        local owner_uid
        owner_uid="$(stat -f '%u' "$path")"
        if [[ "$owner_uid" != "$(id -u)" ]]; then
            echo "Error: Path $path is not owned by current user." >&2
            return 1
        fi
    fi
    return 0
}

install_cli_symlink() {
    echo "==> Installing GlassGrid CLI symlink..."
    if [[ ! -x "$GLASSGRID_CLI_BIN" ]]; then
        echo "Error: GlassGrid You CLI not found at $GLASSGRID_CLI_BIN." >&2
        echo "Install GlassGrid You in /Applications first." >&2
        return 1
    fi

    local local_dir="$HOME/.local"
    local bin_dir="$local_dir/bin"
    assert_not_symlink_or_foreign_owner "$local_dir"
    assert_not_symlink_or_foreign_owner "$bin_dir"
    mkdir -p "$bin_dir"

    local target_link="$bin_dir/glassgrid"
    if [[ -L "$target_link" ]]; then
        local current_target
        current_target="$(readlink "$target_link")"
        if [[ "$current_target" != "$GLASSGRID_CLI_BIN" && "$current_target" != */GlassGrid\ You.app/Contents/MacOS/glassgrid ]]; then
            echo "Error: Refusing to overwrite existing symlink at $target_link -> $current_target" >&2
            return 1
        fi
    elif [[ -e "$target_link" ]]; then
        echo "Error: Refusing to overwrite existing non-symlink file at $target_link" >&2
        return 1
    fi

    local link_stage
    link_stage="$(mktemp -d "$bin_dir/.glassgrid-link.XXXXXX")"
    ln -s "$GLASSGRID_CLI_BIN" "$link_stage/glassgrid"
    mv -f "$link_stage/glassgrid" "$target_link"
    rmdir "$link_stage"

    echo "    Linked $target_link -> $GLASSGRID_CLI_BIN"
    case ":$PATH:" in
        *":$bin_dir:"*) ;;
        *)
            echo "    Note: Add ~/.local/bin to your PATH to invoke 'glassgrid' directly from your shell:"
            echo "      export PATH=\"\$HOME/.local/bin:\$PATH\""
            ;;
    esac
}

install_raycast_scripts() {
    echo "==> Installing Raycast Script Commands..."
    local app_support_dir="$HOME/Library/Application Support/GlassGridYou"
    local dest_dir="$app_support_dir/RaycastScripts"

    assert_not_symlink_or_foreign_owner "$app_support_dir"
    mkdir -p "$app_support_dir"
    chmod 0700 "$app_support_dir"

    assert_not_symlink_or_foreign_owner "$dest_dir"
    if [[ -e "$dest_dir" && ! -d "$dest_dir" ]]; then
        echo "Error: Expected directory at $dest_dir" >&2
        return 1
    fi
    mkdir -p "$dest_dir"
    chmod 0755 "$dest_dir"

    local src_dir=""
    if [[ -n "$REPO_ROOT" && -d "$REPO_ROOT/extras/raycast-glassgrid" ]]; then
        src_dir="$REPO_ROOT/extras/raycast-glassgrid"
    elif [[ -n "$REPO_ROOT" && -d "$REPO_ROOT/build/plugins/RaycastScripts" ]]; then
        src_dir="$REPO_ROOT/build/plugins/RaycastScripts"
    else
        local downloaded_zip="$TMP_WORK_DIR/raycast-scripts.zip"
        local extracted_dir="$TMP_WORK_DIR/raycast-extracted"
        echo "    Downloading Raycast Script Commands from $RAYCAST_DOWNLOAD_URL..."
        curl -fsSL "$RAYCAST_DOWNLOAD_URL" -o "$downloaded_zip"
        mkdir -p "$extracted_dir"
        ditto -x -k "$downloaded_zip" "$extracted_dir"
        if [[ -d "$extracted_dir/RaycastScripts" ]]; then
            src_dir="$extracted_dir/RaycastScripts"
        else
            src_dir="$extracted_dir"
        fi
    fi

    local count=0
    for src_file in "$src_dir"/*.sh "$src_dir/icon.png" "$src_dir/README.md"; do
        [[ -f "$src_file" ]] || continue
        local base_name
        base_name="$(basename "$src_file")"
        local dest_file="$dest_dir/$base_name"
        if [[ -L "$dest_file" ]]; then
            echo "Error: Refusing to overwrite symlink at $dest_file" >&2
            return 1
        fi
        local mode="0644"
        if [[ "$base_name" == *.sh ]]; then
            mode="0755"
        fi
        local tmp_file
        tmp_file="$(mktemp "$dest_dir/.${base_name}.XXXXXX")"
        install -m "$mode" "$src_file" "$tmp_file"
        mv -f "$tmp_file" "$dest_file"
        count=$((count + 1))
    done

    echo "    Installed $count Raycast files to $dest_dir"
    echo "    In Raycast Settings -> Extensions -> Script Commands, add: $dest_dir"
}

install_streamdeck_plugin() {
    echo "==> Installing Elgato Stream Deck plugin..."
    local sd_support_dir="$HOME/Library/Application Support/com.elgato.StreamDeck"
    local sd_plugins_dir="$sd_support_dir/Plugins"

    if [[ ! -d "/Applications/Elgato Stream Deck.app" && ! -d "$sd_support_dir" ]]; then
        echo "Error: Elgato Stream Deck does not appear to be installed." >&2
        echo "Install Elgato Stream Deck (v6.5+) first, then re-run --streamdeck." >&2
        return 1
    fi

    assert_not_symlink_or_foreign_owner "$sd_support_dir"
    mkdir -p "$sd_plugins_dir"
    assert_not_symlink_or_foreign_owner "$sd_plugins_dir"

    local staged_sd="$TMP_WORK_DIR/sd-stage/com.glassgridyou.streamdeck.sdPlugin"
    mkdir -p "$TMP_WORK_DIR/sd-stage"

    if [[ -n "$REPO_ROOT" && -f "$REPO_ROOT/build/plugins/com.glassgridyou.streamdeck.streamDeckPlugin" ]]; then
        ditto -x -k "$REPO_ROOT/build/plugins/com.glassgridyou.streamdeck.streamDeckPlugin" "$TMP_WORK_DIR/sd-stage"
    elif [[ -n "$REPO_ROOT" && -f "$REPO_ROOT/extras/streamdeck-plugin/com.glassgridyou.streamdeck.sdPlugin/bin/plugin.cjs" ]]; then
        ditto "$REPO_ROOT/extras/streamdeck-plugin/com.glassgridyou.streamdeck.sdPlugin" "$staged_sd"
    else
        local downloaded_sd="$TMP_WORK_DIR/glassgrid.streamDeckPlugin"
        echo "    Downloading Stream Deck plugin from $STREAMDECK_DOWNLOAD_URL..."
        curl -fsSL "$STREAMDECK_DOWNLOAD_URL" -o "$downloaded_sd"
        ditto -x -k "$downloaded_sd" "$TMP_WORK_DIR/sd-stage"
    fi

    if [[ ! -f "$staged_sd/manifest.json" || ! -f "$staged_sd/bin/plugin.cjs" ]]; then
        echo "Error: Stream Deck bundle is incomplete (missing manifest.json or bin/plugin.cjs)." >&2
        return 1
    fi

    local dest_sd="$sd_plugins_dir/com.glassgridyou.streamdeck.sdPlugin"
    assert_not_symlink_or_foreign_owner "$dest_sd"

    local backup_sd=""
    if [[ -e "$dest_sd" ]]; then
        backup_sd="$TMP_WORK_DIR/backup.sdPlugin"
        mv "$dest_sd" "$backup_sd"
    fi

    if mv "$staged_sd" "$dest_sd"; then
        rm -rf "$backup_sd"
        echo "    Installed Stream Deck plugin to $dest_sd"
        echo "    Restart Elgato Stream Deck (or open Settings -> AI & Automation) to activate."
    else
        if [[ -n "$backup_sd" && -e "$backup_sd" ]]; then
            mv "$backup_sd" "$dest_sd" || true
        fi
        echo "Error: Failed to install Stream Deck plugin to $dest_sd" >&2
        return 1
    fi
}

FAILURES=0

if [[ "$DO_CLI" == "1" ]]; then
    install_cli_symlink || FAILURES=$((FAILURES + 1))
fi

if [[ "$DO_RAYCAST" == "1" ]]; then
    install_raycast_scripts || FAILURES=$((FAILURES + 1))
fi

if [[ "$DO_STREAMDECK" == "1" ]]; then
    install_streamdeck_plugin || FAILURES=$((FAILURES + 1))
fi

if [[ "$FAILURES" -gt 0 ]]; then
    exit 1
fi

echo "==> Done."
