#!/usr/bin/env bash
# Assemble the live ISO profile: stage the installer, the desktop config
# snapshot, the distro QML overrides and the live-user skeleton.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SUB="$ROOT/desktop"
PAYLOAD="$ROOT/payload"
BUILD="$ROOT/build/profile"
STAGE="$BUILD/airootfs/usr/share/cyan1de"

if [ ! -f "$SUB/config/quickshell/shell.qml" ]; then
    git -C "$ROOT" submodule update --init --recursive
fi

rm -rf "$BUILD"
cp -a "$ROOT/profile" "$BUILD"

SKEL="$BUILD/airootfs/etc/skel"
SNAPSHOT="$STAGE/config-snapshot"
QML="$STAGE/quickshell"
EXTRAS="$STAGE/installed-extras"

install -d "$SKEL/Pictures/Wallpapers" "$SNAPSHOT" "$QML" "$EXTRAS"

# ---------------------------------------------------------------------------
# Full config snapshot. Used when GitHub is unreachable, and copied into skel.
# ---------------------------------------------------------------------------
cp -a "$SUB/config/quickshell" "$SNAPSHOT/quickshell"
cp -a "$PAYLOAD/quickshell/." "$SNAPSHOT/quickshell/"
cp -a "$SUB/config/hypr" "$SNAPSHOT/hypr"
install -m 0644 "$PAYLOAD/defaults/settings.json" "$SNAPSHOT/quickshell/settings.json"
install -m 0644 "$PAYLOAD/defaults/welcome.json" "$SNAPSHOT/quickshell/welcome.json"
install -m 0644 "$SUB/config/hypr/hypridle.conf" "$SNAPSHOT/hypr/hypridle.conf"
install -m 0644 "$PAYLOAD/defaults/autostart-installed.lua" \
    "$SNAPSHOT/hypr/hyprland/autostart.lua"
install -m 0644 "$SUB/config/hypr/hyprland/keybindings.lua" \
    "$SNAPSHOT/hypr/hyprland/keybindings.lua"
install -Dm0644 "$PAYLOAD/defaults/distro.json" "$SNAPSHOT/cyan1de/distro.json"
rm -f "$SNAPSHOT/quickshell/notification-history.json" \
      "$SNAPSHOT/quickshell/nightlight.json" \
      "$SNAPSHOT/quickshell/soft-brightness.json" \
      "$SNAPSHOT/quickshell/themes.json"

# ---------------------------------------------------------------------------
# Distro QML overrides. Applied on top of the fetched config by the installer.
# ---------------------------------------------------------------------------
cp -a "$PAYLOAD/quickshell/." "$QML/"

# Desktop entries for the installed desktop.
if [ -d "$SUB/config/applications" ]; then
    cp -a "$SUB/config/applications" "$EXTRAS/applications"
fi

# ---------------------------------------------------------------------------
# Installed-only extras that replace the portable config defaults.
# ---------------------------------------------------------------------------
cp -a "$SUB/config/quickshell/lockscreen" "$EXTRAS/lockscreen"
install -m 0644 "$SUB/config/hypr/hypridle.conf" "$EXTRAS/hypridle.conf"
install -m 0644 "$PAYLOAD/defaults/autostart-installed.lua" "$EXTRAS/autostart.lua"
install -m 0644 "$SUB/config/hypr/hyprland/keybindings.lua" "$EXTRAS/keybindings.lua"

# ---------------------------------------------------------------------------
# Installer backend, TUI, system info helper and target package list.
# ---------------------------------------------------------------------------
LIB="$BUILD/airootfs/usr/local/lib/cyan1de"
install -Dm0755 "$ROOT/installer/install.sh" "$LIB/install.sh"
install -Dm0755 "$ROOT/installer/sync-config.sh" "$LIB/sync-config.sh"
install -Dm0755 "$ROOT/installer/tui.sh" "$LIB/tui.sh"
install -Dm0755 "$ROOT/installer/sysinfo.sh" "$LIB/sysinfo.sh"
install -Dm0644 "$ROOT/installer/packages.target" "$STAGE/packages.target"

# Marker used by the live session.
install -m 0644 "$ROOT/profile/airootfs/etc/cyan1de/live-installer" \
    "$BUILD/airootfs/etc/cyan1de/live-installer"

# Any absolute home path from the author's machine becomes $HOME.
while IFS= read -r file; do
    sed -i 's|/home/fish|$HOME|g' "$file"
done < <(grep -rl '/home/fish' "$SNAPSHOT" "$QML" "$EXTRAS" 2>/dev/null || true)

# Wallpaper used by the installed desktop and copied to the target.
install -m 0644 "$PAYLOAD/defaults/wallpapers/eclipse.png" \
    "$SKEL/Pictures/Wallpapers/eclipse.png"

printf 'NAME="Cyan1de Linux"\nVERSION="%s"\nCONFIG_COMMIT="%s"\nBUILD_DATE="%s"\n' \
    "$(date -u +%Y.%m.%d)" \
    "$(git -C "$SUB" rev-parse --short HEAD)" \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    > "$BUILD/airootfs/etc/cyan1de-release"

echo "Staged live profile in $BUILD"
