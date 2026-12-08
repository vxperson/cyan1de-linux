# Cyan1de Linux live session: the tty1 autologin starts the desktop directly.
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty)" = "/dev/tty1" ]; then
    # A session bus is required by portals, notifications and the tray.
    exec dbus-run-session -- start-hyprland
fi
