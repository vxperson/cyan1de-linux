#!/usr/bin/env bash
# Assemble the live ISO profile: copy the desktop config from the submodule,
# apply the live defaults and strip the lockscreen and personal runtime state.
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
install -d "$SKEL/.config" "$SKEL/Pictures/Wallpapers"

# The desktop configuration, exactly as it is in the cyan1de repository.
cp -a "$SUB/config/quickshell" "$SKEL/.config/quickshell"
cp -a "$SUB/config/hypr" "$SKEL/.config/hypr"

# Live ISO overrides.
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
      "$SKEL/.config/quickshell/soft-brightness.json"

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
done < <(grep -rl '/home/fish' "$SKEL/.config" 2>/dev/null || true)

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
