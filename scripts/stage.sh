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

install -d "$SKEL/.config" "$SKEL/Pictures/Wallpapers"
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

# ---------------------------------------------------------------------------
# Live session configuration
# ---------------------------------------------------------------------------
cp -a "$SUB/config/quickshell" "$SKEL/.config/quickshell"
cp -a "$SUB/config/hypr" "$SKEL/.config/hypr"
cp -a "$ROOT/overrides/quickshell/." "$SKEL/.config/quickshell/"
cp -a "$ROOT/overrides-live/quickshell/." "$SKEL/.config/quickshell/"
install -d "$SKEL/.config/cyan1de"
install -m 0644 "$ROOT/defaults/distro.json" "$SKEL/.config/cyan1de/distro.json"

# Full desktop config used by the installer on the target system. The live
# payload stays stripped, so a live session never locks.
rm -rf "$FULL"
install -d "$FULL"
cp -a "$SUB/config/quickshell/lockscreen" "$FULL/lockscreen"
install -m 0644 "$SUB/config/hypr/hypridle.conf" "$FULL/hypridle.conf"
install -m 0644 "$ROOT/defaults/autostart-installed.lua" "$FULL/autostart.lua"
install -m 0644 "$SUB/config/hypr/hyprland/keybindings.lua" "$FULL/keybindings.lua"

# Installer backend and configuration.
install -Dm0755 "$ROOT/installer/sysinfo.sh" \
    "$BUILD/airootfs/usr/local/lib/cyan1de/sysinfo.sh"
install -Dm0755 "$ROOT/installer/install.sh" \
    "$BUILD/airootfs/usr/local/lib/cyan1de/install.sh"
install -Dm0755 "$ROOT/installer/scripts/sync-config.sh" \
    "$BUILD/airootfs/usr/local/lib/cyan1de/sync-config.sh"
install -Dm0755 "$ROOT/installer/tui.sh" \
    "$BUILD/airootfs/usr/local/lib/cyan1de/tui.sh"
install -Dm0644 "$ROOT/installer/packages.target" \
    "$BUILD/airootfs/usr/share/cyan1de/packages.target"
install -Dm0644 "$ROOT/installer/assets/logo.png" \
    "$BUILD/airootfs/usr/share/cyan1de/logo.png"

# Live-only installer launcher and top bar pill are already in the skel via
# overrides-live. The marker file tells the running shell this is the live ISO.
install -m 0644 "$ROOT/profile/airootfs/etc/cyan1de/live-installer" \
    "$BUILD/airootfs/etc/cyan1de/live-installer"

# ---------------------------------------------------------------------------
# Live ISO overrides
# ---------------------------------------------------------------------------
rm -rf "$SKEL/.config/quickshell/lockscreen"
install -d "$SKEL/.config/quickshell/lockscreen"
install -m 0755 "$ROOT/defaults/lock.sh" "$SKEL/.config/quickshell/lockscreen/lock.sh"
install -m 0644 "$ROOT/defaults/settings.json" "$SKEL/.config/quickshell/settings.json"
install -m 0644 "$ROOT/defaults/welcome.json" "$SKEL/.config/quickshell/welcome.json"
install -m 0644 "$ROOT/defaults/autostart.lua" "$SKEL/.config/hypr/hyprland/autostart.lua"
install -m 0644 "$ROOT/defaults/monitors.lua" "$SKEL/.config/hypr/hyprland/monitors.lua"
install -m 0644 "$ROOT/defaults/hypridle.conf" "$SKEL/.config/hypr/hypridle.conf"

# Runtime state from the author's machine must never be shipped.
rm -f "$SKEL/.config/quickshell/notification-history.json" \
      "$SKEL/.config/quickshell/nightlight.json" \
      "$SKEL/.config/quickshell/soft-brightness.json" \
      "$SKEL/.config/quickshell/themes.json"

# The lock keybind becomes a no-op on the live ISO.
python3 - "$SKEL/.config/hypr/hyprland/keybindings.lua" <<'PY'
import sys

path = sys.argv[1]
with open(path, encoding="utf-8") as handle:
    lines = handle.readlines()

out = []
for line in lines:
    if "hl.bind" in line and "lockscreen/lock.sh" in line:
        out.append('hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("true"), '
                   '{ description = "Lock screen (disabled in live ISO)" })')
        if line.endswith("\n"):
            out[-1] += "\n"
    else:
        out.append(line)

with open(path, "w", encoding="utf-8") as handle:
    handle.writelines(out)
PY

# Any absolute home path from the author's machine becomes $HOME.
while IFS= read -r file; do
    sed -i 's|/home/fish|$HOME|g' "$file"
done < <(grep -rl '/home/fish' "$SKEL/.config" "$CLEAN" 2>/dev/null || true)

# Wallpaper: same file in the user's Pictures and in the system backgrounds.
install -m 0644 "$ROOT/defaults/wallpapers/eclipse.png" "$SKEL/Pictures/Wallpapers/eclipse.png"
install -d "$BUILD/airootfs/usr/share/backgrounds/cyan1de"
install -m 0644 "$ROOT/defaults/wallpapers/eclipse.png" \
    "$BUILD/airootfs/usr/share/backgrounds/cyan1de/eclipse.png"

printf 'NAME="Cyan1de Linux"\nVERSION="%s"\nCONFIG_COMMIT="%s"\nBUILD_DATE="%s"\n' \
    "$(date -u +%Y.%m.%d)" \
    "$(git -C "$SUB" rev-parse --short HEAD)" \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    > "$BUILD/airootfs/etc/cyan1de-release"

echo "Staged live profile in $BUILD"
