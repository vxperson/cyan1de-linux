# Cyan1de Linux live session: tty1 autologin starts the installer directly.
# After the installer exits, leave a shell so the live desktop can still be
# started manually with start-hyprland if needed.
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty)" = "/dev/tty1" ]; then
    sudo -n env TERM="${TERM:-linux}" /usr/local/lib/cyan1de/tui.sh
    exec bash
fi
