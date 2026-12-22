#!/bin/sh
# tegami installer. Usage:
#   curl -fsSL https://raw.githubusercontent.com/binaryofbaaj/tegami/main/install.sh | sh
# Options (environment): PREFIX=~/.local (install location), TEGAMI_FROM_SOURCE=1 (build instead of download).
set -eu

REPO="${TEGAMI_REPO:-binaryofbaaj/tegami}"
PREFIX="${PREFIX:-$HOME/.local}"

say() { printf '\033[38;5;218mtegami\033[0m %s\n' "$1"; }
fail() { printf '\033[1;31mtegami\033[0m %s\n' "$1" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || fail "This installer is for macOS. On Windows, see install.ps1 in the README."
major=$(sw_vers -productVersion | cut -d. -f1)
[ "$major" -ge 13 ] || fail "tegami needs macOS 13 Ventura or later (this Mac runs $(sw_vers -productVersion))."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if [ "${TEGAMI_FROM_SOURCE:-0}" != "1" ] &&
   curl -fsSL "https://github.com/$REPO/releases/latest/download/tegami-macos.tar.gz" -o "$tmp/tegami.tar.gz" 2>/dev/null; then
    tar -xzf "$tmp/tegami.tar.gz" -C "$tmp"
    say "Downloaded the latest release."
else
    if ! xcrun --find swiftc >/dev/null 2>&1; then
        xcode-select --install 2>/dev/null || true
        fail "Building needs Apple's Command Line Tools. Finish their install, then run this again."
    fi
    say "Building from source..."
    curl -fsSL "https://github.com/$REPO/archive/refs/heads/main.tar.gz" | tar -xz -C "$tmp"
    src=$(find "$tmp" -maxdepth 1 -type d -name 'tegami*' | head -n 1)
    (cd "$src" && make -s .build/tegami) || fail "Build failed."
    mkdir -p "$tmp/tegami/bin" && cp "$src/.build/tegami" "$tmp/tegami/bin/"
fi

[ -x "$tmp/tegami/bin/tegami" ] || fail "The download didn't contain tegami."
mkdir -p "$PREFIX/bin"
cp "$tmp/tegami/bin/tegami" "$PREFIX/bin/tegami"
xattr -d com.apple.quarantine "$PREFIX/bin/tegami" 2>/dev/null || true
"$PREFIX/bin/tegami" --help >/dev/null || fail "Installed, but tegami didn't start. Try TEGAMI_FROM_SOURCE=1."

case ":$PATH:" in
    *":$PREFIX/bin:"*) ;;
    *)
        rc="$HOME/.zshrc"
        [ "${SHELL##*/}" = "bash" ] && rc="$HOME/.bash_profile"
        line="export PATH=\"$PREFIX/bin:\$PATH\""
        if ! grep -qsF "$line" "$rc"; then
            printf '\n# Added by the tegami installer\n%s\n' "$line" >> "$rc"
            say "Added $PREFIX/bin to your PATH in $rc. Open a new terminal tab to use it."
        fi
        ;;
esac

say "Installed. Run:  tegami"
say "Write your first letter:  tegami write"
say "Uninstall:  rm \"$PREFIX/bin/tegami\" && rm -rf ~/.local/state/tegami   (this throws away every letter)"
