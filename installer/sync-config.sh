#!/usr/bin/env bash
# Copy the latest Cyan1de desktop configuration into the target user's home.
# Called by the installer after the target user exists. Network is optional: if
# GitHub is unreachable, the configuration staged on the ISO is used instead.
set -euo pipefail

ROOT="${1:?target root missing}"
USER_NAME="${2:?username missing}"
AUTOLOGIN="${3:-}"
FULLNAME="${4:-}"

HOME_DIR="$ROOT/home/$USER_NAME"
CONFIG="$HOME_DIR/.config"
STAGE="${CYAN1DE_STAGE:-/usr/share/cyan1de}"
SNAPSHOT="$STAGE/config-snapshot"
OVERRIDES="$STAGE/quickshell"
EXTRAS="$STAGE/installed-extras"

log() { printf 'cyan1de-config: %s\n' "$*"; }

if [ ! -d "$HOME_DIR" ]; then
    log "home directory missing: $HOME_DIR"
    exit 1
fi

mkdir -p "$CONFIG" "$CONFIG/cyan1de"

LOCALE="$(sed -n 's/^LANG=//p' "$ROOT/etc/locale.conf" 2>/dev/null | tail -1)"
[ -n "$LOCALE" ] || LOCALE="en_US.UTF-8"

TIMEZONE="$(readlink "$ROOT/etc/localtime" 2>/dev/null | sed 's#.*/zoneinfo/##')"
[ -n "$TIMEZONE" ] || TIMEZONE="UTC"

KEYBOARD="$(sed -n 's/^KEYMAP=//p' "$ROOT/etc/vconsole.conf" 2>/dev/null | tail -1)"
[ -n "$KEYBOARD" ] || KEYBOARD="us"

HOSTNAME="$(cat "$ROOT/etc/hostname" 2>/dev/null || true)"
[ -n "$HOSTNAME" ] || HOSTNAME="cyan1de"

if [ -z "$FULLNAME" ] || [ "$FULLNAME" = '${gs[fullname]}' ]; then
    FULLNAME="$(awk -F: -v u="$USER_NAME" '$1==u {print $5}' "$ROOT/etc/passwd" 2>/dev/null |
        cut -d, -f1)"
fi

PULLED=0
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

log "fetching the latest cyan1de config"
if command -v curl >/dev/null 2>&1 && command -v tar >/dev/null 2>&1; then
    if curl --fail --location --silent --show-error --max-time 30 \
        --output "$TMP/cyan1de.tar.gz" \
        "https://github.com/vxperson/cyan1de/archive/refs/heads/main.tar.gz"; then
        mkdir -p "$TMP/src"
        if tar -xzf "$TMP/cyan1de.tar.gz" -C "$TMP/src" --strip-components=1 2>/dev/null; then
            if [ -d "$TMP/src/config/quickshell" ] && [ -d "$TMP/src/config/hypr" ]; then
                rsync -a --delete "$TMP/src/config/quickshell/" "$CONFIG/quickshell/"
                rsync -a --delete "$TMP/src/config/hypr/" "$CONFIG/hypr/"
                PULLED=1
                log "using the latest config from github.com/vxperson/cyan1de"
            fi
        fi
    fi
fi

if [ "$PULLED" -eq 0 ]; then
    log "network unavailable; using the config bundled on the ISO"
    rsync -a --delete "$SNAPSHOT/quickshell/" "$CONFIG/quickshell/"
    rsync -a --delete "$SNAPSHOT/hypr/" "$CONFIG/hypr/"
fi

# Distro-only settings pages, translations and top bar overrides.
if [ -d "$OVERRIDES" ]; then
    rsync -a "$OVERRIDES/" "$CONFIG/quickshell/"
fi

# Match the Hyprland input layout to the keyboard chosen in the installer.
python3 - "$CONFIG/hypr/hyprland/input.lua" "$KEYBOARD" <<'PY'
import re
import sys

path, layout = sys.argv[1:]
try:
    text = open(path, encoding="utf-8").read()
    text = re.sub(r'(kb_layout\s*=\s*")[^"]*(")', r'\g<1>' + layout + r'\g<2>',
                  text, count=1)
    open(path, "w", encoding="utf-8").write(text)
except Exception:
    pass
PY

# The live ISO has a no-op lock; installed systems get the real lockscreen.
if [ -d "$EXTRAS/lockscreen" ]; then
    rm -rf "$CONFIG/quickshell/lockscreen"
    cp -a "$EXTRAS/lockscreen" "$CONFIG/quickshell/lockscreen"
fi
for item in hypridle.conf keybindings.lua autostart.lua; do
    [ -f "$EXTRAS/$item" ] || continue
    case "$item" in
        hypridle.conf) dest="$CONFIG/hypr/hypridle.conf" ;;
        keybindings.lua) dest="$CONFIG/hypr/hyprland/keybindings.lua" ;;
        autostart.lua) dest="$CONFIG/hypr/hyprland/autostart.lua" ;;
    esac
    install -Dm0644 "$EXTRAS/$item" "$dest"
done

# Archives and rsync can drop the executable bit on shipped helper scripts.
if [ -d "$CONFIG/quickshell" ]; then
    find "$CONFIG/quickshell" -type f -name '*.sh' -exec chmod 0755 {} + 2>/dev/null || true
fi

# Install our fastfetch configuration for this user as well. The global
# /etc/fastfetch copy is already present; this makes it survive a user
# config directory reset and gives skel the same setup.
if [ -f "$ROOT/etc/fastfetch/config.jsonc" ]; then
    install -Dm0644 "$ROOT/etc/fastfetch/config.jsonc" \
        "$CONFIG/fastfetch/config.jsonc"
fi

# Never carry the live installer into the installed desktop.
rm -rf "$CONFIG/quickshell/installer"
rm -rf "$CONFIG/quickshell/installer-launcher"
rm -f "$CONFIG/quickshell/topbar/components/InstallPill.qml"

python3 - "$CONFIG/cyan1de/distro.json" "$USER_NAME" "$FULLNAME" \
    "$LOCALE" "$TIMEZONE" "$KEYBOARD" "$HOSTNAME" "$AUTOLOGIN" <<'PY'
import json
import sys

path, username, fullname, locale, timezone, keyboard, hostname, autologin = sys.argv[1:]

data = {
    "language": {
        "locale": locale,
        "timezone": timezone,
        "keyboard": keyboard,
    },
    "accounts": {
        "primary": {
            "username": username,
            "fullName": fullname,
            "admin": True,
            "autologin": bool(autologin and autologin == username),
            "passwordHash": "",
        },
    },
    "bootloader": {
        "timeout": 3,
        "defaultEntry": "cyan1de-linux",
        "editor": False,
        "consoleMode": "auto",
        "autoEntries": True,
        "autoFirmware": True,
        "quiet": False,
    },
    "system": {
        "hostname": hostname,
    },
}

with open(path, "w", encoding="utf-8") as handle:
    json.dump(data, handle, indent=2)
    handle.write("\n")
PY

# Installed systems log in on tty1 and start Hyprland from .bash_profile.
cat > "$HOME_DIR/.bash_profile" <<'PROFILE'
# Cyan1de Linux installed session: tty1 login starts the desktop directly.
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty)" = "/dev/tty1" ]; then
    # A session bus is required by portals, notifications and the tray.
    exec dbus-run-session -- start-hyprland
fi
PROFILE

UID_NUM="$(awk -F: -v u="$USER_NAME" '$1==u {print $3}' "$ROOT/etc/passwd")"
GID_NUM="$(awk -F: -v u="$USER_NAME" '$1==u {print $4}' "$ROOT/etc/passwd")"
[ -n "$UID_NUM" ] && [ -n "$GID_NUM" ] && chown -R "$UID_NUM:$GID_NUM" "$HOME_DIR"

# Keep /etc/skel clean for users created after installation.
SKEL="$ROOT/etc/skel"
if [ -d "$EXTRAS/applications" ]; then
    install -d "$HOME_DIR/.local/share/applications" "$SKEL/.local/share/applications"
    cp -a "$EXTRAS/applications/." "$HOME_DIR/.local/share/applications/"
    cp -a "$EXTRAS/applications/." "$SKEL/.local/share/applications/"
    chown -R "$UID_NUM:$GID_NUM" "$HOME_DIR/.local/share/applications"
fi
rm -rf "$SKEL/.config/quickshell" "$SKEL/.config/hypr" "$SKEL/.config/cyan1de"
mkdir -p "$SKEL/.config"
rsync -a "$SNAPSHOT/quickshell/" "$SKEL/.config/quickshell/"
rsync -a "$SNAPSHOT/hypr/" "$SKEL/.config/hypr/"
mkdir -p "$SKEL/.config/cyan1de"
cp "$SNAPSHOT/cyan1de/distro.json" "$SKEL/.config/cyan1de/distro.json"
if [ -f "$ROOT/etc/fastfetch/config.jsonc" ]; then
    install -Dm0644 "$ROOT/etc/fastfetch/config.jsonc" \
        "$SKEL/.config/fastfetch/config.jsonc"
fi
cp "$HOME_DIR/.bash_profile" "$SKEL/.bash_profile"

# Installed sessions use the real lockscreen and idle locking.
python3 - "$CONFIG/quickshell/settings.json" \
    "$SKEL/.config/quickshell/settings.json" <<'PY'
import json
import sys

for path in sys.argv[1:]:
    try:
        data = json.load(open(path, encoding="utf-8"))
    except Exception:
        data = {}
    idle = data.setdefault("idle", {})
    idle["enabled"] = True
    idle["lock"] = True
    json.dump(data, open(path, "w", encoding="utf-8"), indent=2)
PY

chown -R "$UID_NUM:$GID_NUM" "$SKEL"

[ -f "$CONFIG/quickshell/shell.qml" ] || {
    log "configuration copy is incomplete"
    exit 1
}
log "configuration installed for $USER_NAME"
