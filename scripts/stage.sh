#!/usr/bin/env bash
# Assemble the live ISO profile: copy the desktop config from the submodule,
# apply the live defaults, stage the installer, and strip personal state.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SUB="$ROOT/desktop"
BUILD="$ROOT/build/profile"

if [ ! -f "$SUB/config/quickshell/shell.qml" ]; then
    git -C "$ROOT" submodule update --init --recursive
fi

rm -rf "$BUILD"
cp -a "$ROOT/profile" "$BUILD"

SKEL="$BUILD/airootfs/etc/skel"
CLEAN="$BUILD/airootfs/usr/share/cyan1de/clean-config"
FULL="$BUILD/airootfs/usr/share/cyan1de/full-config"
OVERRIDES="$BUILD/airootfs/usr/share/cyan1de/overrides"

install -d "$SKEL/Pictures/Wallpapers"
install -d "$CLEAN" "$FULL" "$OVERRIDES"

# ---------------------------------------------------------------------------
# Clean installed configuration (used when GitHub is unreachable)
# ---------------------------------------------------------------------------
cp -a "$SUB/config/quickshell" "$CLEAN/quickshell"
cp -a "$ROOT/overrides/quickshell/." "$CLEAN/quickshell/"
cp -a "$SUB/config/hypr" "$CLEAN/hypr"
install -m 0644 "$ROOT/defaults/settings.json" "$CLEAN/quickshell/settings.json"
install -m 0644 "$ROOT/defaults/welcome.json" "$CLEAN/quickshell/welcome.json"
install -m 0644 "$SUB/config/hypr/hypridle.conf" "$CLEAN/hypr/hypridle.conf"
install -m 0644 "$ROOT/defaults/autostart-installed.lua" \
    "$CLEAN/hypr/hyprland/autostart.lua"
install -m 0644 "$SUB/config/hypr/hyprland/keybindings.lua" \
    "$CLEAN/hypr/hyprland/keybindings.lua"
install -Dm0644 "$ROOT/defaults/distro.json" "$CLEAN/cyan1de/distro.json"
rm -f "$CLEAN/quickshell/notification-history.json" \
      "$CLEAN/quickshell/nightlight.json" \
      "$CLEAN/quickshell/soft-brightness.json" \
      "$CLEAN/quickshell/themes.json"

# Distro-only common overrides, staged separately for the installer.
cp -a "$ROOT/overrides/quickshell" "$OVERRIDES/quickshell"

# Runtime state from the author's machine must never be shipped.
while IFS= read -r file; do
    sed -i 's|/home/fish|$HOME|g' "$file"
done < <(grep -rl '/home/fish' "$CLEAN" "$OVERRIDES" "$FULL" 2>/dev/null || true)

# Wallpaper used by the installed desktop and copied to the target by the installer.
install -m 0644 "$ROOT/defaults/wallpapers/eclipse.png" "$SKEL/Pictures/Wallpapers/eclipse.png"

printf 'NAME="Cyan1de Linux"\nVERSION="%s"\nCONFIG_COMMIT="%s"\nBUILD_DATE="%s"\n' \
    "$(date -u +%Y.%m.%d)" \
    "$(git -C "$SUB" rev-parse --short HEAD)" \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    > "$BUILD/airootfs/etc/cyan1de-release"

echo "Staged live profile in $BUILD"
