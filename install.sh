#!/bin/bash
# String Pets installer — builds and installs StringPets.app + `string-pets` CLI locally.
# Usage (private repo via gh):
#   gh api repos/usestring/string-pets/contents/install.sh -H "Accept: application/vnd.github.raw" | bash
# Usage (public repo via curl):
#   curl -fsSL https://raw.githubusercontent.com/usestring/string-pets/main/install.sh | bash
# Options:
#   --no-launch   Install without launching StringPets.app afterwards
#   --me <id>     Set your default personal pet id (see `string-pets list`)
set -euo pipefail

REPO="${STRING_PETS_REPO:-usestring/string-pets}"
INSTALL_HOME="${STRING_PETS_HOME:-$HOME/.local/share/string-pets}"
APP_DIR="${STRING_PETS_APP_DIR:-$HOME/Applications}"
APP_PATH="$APP_DIR/StringPets.app"
NO_LAUNCH="${STRING_PETS_NO_LAUNCH:-0}"
ME_OVERRIDE="${STRING_PETS_ME:-}"

while [ $# -gt 0 ]; do
    case "$1" in
        --no-launch) NO_LAUNCH=1; shift ;;
        --me)        ME_OVERRIDE="${2:-}"; shift 2 ;;
        -h|--help)
            echo "Usage: install.sh [--no-launch] [--me <pet-id>]"
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 2
            ;;
    esac
done

if [ "$(uname -s)" != "Darwin" ]; then
    echo "error: String Pets is a native macOS app (requires macOS 11+)." >&2
    exit 1
fi

if ! command -v clang >/dev/null 2>&1 || ! command -v make >/dev/null 2>&1; then
    echo "error: Xcode Command Line Tools are required to compile String Pets." >&2
    echo "Run: xcode-select --install" >&2
    exit 1
fi

echo "==> Installing String Pets from $REPO"

# 1. Fetch or update source into $INSTALL_HOME
mkdir -p "$(dirname "$INSTALL_HOME")"
if [ -d "$INSTALL_HOME/.git" ]; then
    echo "==> Updating $INSTALL_HOME"
    git -C "$INSTALL_HOME" pull --ff-only
else
    rm -rf "$INSTALL_HOME"
    echo "==> Cloning $REPO into $INSTALL_HOME"
    if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
        gh repo clone "$REPO" "$INSTALL_HOME" -- --depth 1
    else
        git clone --depth 1 "https://github.com/$REPO.git" "$INSTALL_HOME"
    fi
fi

# 2. Build locally for this Mac architecture (fast ~1s compile, no Gatekeeper quarantine)
ARCH="$(uname -m)"
echo "==> Compiling native app ($ARCH)"
make -C "$INSTALL_HOME" ARCHS="-arch $ARCH" app >/dev/null
"$INSTALL_HOME/build/StringPets" --selftest
(cd "$INSTALL_HOME" && ./scripts/package_app.sh >/dev/null)

# 3. Stop any running instance before replacing the app bundle
WAS_RUNNING=0
if pgrep -x StringPets >/dev/null 2>&1; then
    WAS_RUNNING=1
    pkill -x StringPets || true
    sleep 0.3
fi

# 4. Install StringPets.app to ~/Applications (no sudo required)
mkdir -p "$APP_DIR"
rm -rf "$APP_PATH"
cp -R "$INSTALL_HOME/dist/StringPets.app" "$APP_PATH"
echo "==> Installed app: $APP_PATH"

# 5. Install `string-pets` CLI shim
BIN_DIR=""
if [ -n "${STRING_PETS_BIN_DIR:-}" ]; then
    BIN_DIR="$STRING_PETS_BIN_DIR"
elif [ -d "/opt/homebrew/bin" ] && [ -w "/opt/homebrew/bin" ]; then
    BIN_DIR="/opt/homebrew/bin"
elif [ -d "/usr/local/bin" ] && [ -w "/usr/local/bin" ]; then
    BIN_DIR="/usr/local/bin"
else
    BIN_DIR="$HOME/.local/bin"
fi
mkdir -p "$BIN_DIR"
cp "$INSTALL_HOME/scripts/string-pets" "$BIN_DIR/string-pets"
chmod +x "$BIN_DIR/string-pets"
echo "==> Installed CLI: $BIN_DIR/string-pets"

# 6. Auto-detect personal pet (`MePetId`) for "Cat + Me" preset
detect_me() {
    local email name gh_info candidates lower ids id
    email="$(git config --global user.email 2>/dev/null || true)"
    name="$(git config --global user.name 2>/dev/null || true)"
    gh_info=""
    if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
        gh_info="$(gh api user --jq '[.login, .name, .email] | join(" ")' 2>/dev/null || true)"
    fi
    candidates="$email $name $gh_info ${USER:-}"
    lower="$(printf '%s' "$candidates" | tr '[:upper:]' '[:lower:]')"
    ids="rohit logan bruce robert tufayl dias sergiy ashbin jonathan brian arya josh yash laika ashish brenna mark"
    for id in $ids; do
        if printf '%s' "$lower" | grep -Eiq "(^|[^a-z])${id}([^a-z]|$)"; then
            printf '%s' "$id"
            return 0
        fi
    done
    if printf '%s' "$lower" | grep -Eiq "(^|[^a-z])kram([^a-z]|$)"; then
        printf 'mark'
        return 0
    fi
    return 1
}

if [ -n "$ME_OVERRIDE" ]; then
    defaults write ai.string.pets MePetId "$ME_OVERRIDE"
    echo "==> Set personal pet: $ME_OVERRIDE"
elif ! defaults read ai.string.pets MePetId >/dev/null 2>&1; then
    if DETECTED="$(detect_me)"; then
        defaults write ai.string.pets MePetId "$DETECTED"
        echo "==> Auto-detected personal pet: $DETECTED (change anytime with: string-pets me <id>)"
    fi
fi

# 7. Launch (unless --no-launch)
if [ "$NO_LAUNCH" != "1" ]; then
    echo "==> Launching String Pets (look for the tiny cat icon in your menu bar)"
    open "$APP_PATH"
elif [ "$WAS_RUNNING" = "1" ]; then
    echo "==> Stopped previous instance (--no-launch set; run 'string-pets' to start)"
fi

case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *)
        echo ""
        echo "Note: $BIN_DIR is not on your PATH. Add it with:"
        echo "  export PATH=\"$BIN_DIR:\$PATH\""
        ;;
esac

echo ""
echo "Done! Try:"
echo "  string-pets           # launch in menu bar"
echo "  string-pets list      # list all 18 pets"
echo "  string-pets update    # pull latest sprites & rebuild"
echo "  string-pets uninstall # remove cleanly"
