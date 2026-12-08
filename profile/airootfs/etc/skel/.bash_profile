# Cyan1de Linux live session: the tty1 autologin starts the desktop directly.
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty)" = "/dev/tty1" ]; then
    exec start-hyprland
fi
