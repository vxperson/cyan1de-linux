#!/usr/bin/env bash
# Machine-readable system information for Settings -> System.
set -u

field() { printf '%s|%s\n' "$1" "$2"; }

pretty="Cyan1de Linux"
version=""
if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    pretty="${PRETTY_NAME:-$pretty}"
fi
if [ -r /etc/cyan1de-release ]; then
    # shellcheck disable=SC1091
    . /etc/cyan1de-release
    version="${VERSION:-}"
fi
field os "$pretty${version:+ $version}"
field kernel "$(uname -r 2>/dev/null)"
field arch "$(uname -m 2>/dev/null)"

cpu="$(awk -F': ' '/model name/{print $2; exit}' /proc/cpuinfo 2>/dev/null)"
[ -n "$cpu" ] || cpu="Unknown CPU"
field cpu "$cpu"
field cores "$(nproc 2>/dev/null || echo "?")"

gpu=""
if command -v lspci >/dev/null 2>&1; then
    gpu="$(lspci 2>/dev/null | awk -F': ' '/VGA compatible controller|3D controller|Display controller/{print $2; exit}')"
fi
[ -n "$gpu" ] || gpu="Unknown GPU"
field gpu "$gpu"

mem="$(awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END {if (t > 0) printf "%.1f|%.1f|%d", (t-a)/1048576, t/1048576, ((t-a)*100/t)}' /proc/meminfo 2>/dev/null)"
field memory "$mem"

disk="$(df -P -B1 / 2>/dev/null | awk 'NR==2 {printf "%.0f|%.0f|%s", $3/1073741824, $2/1073741824, $5}')"
field disk "$disk"

battery=""
for bat in /sys/class/power_supply/BAT*; do
    [ -e "$bat/capacity" ] || continue
    capacity="$(cat "$bat/capacity" 2>/dev/null)"
    state="$(cat "$bat/status" 2>/dev/null)"
    battery="${capacity}%${state:+ ($state)}"
    break
done
field battery "${battery:-No battery}"

field uptime "$(awk '{s=int($1); printf "%dd %dh %dm", s/86400, (s%86400)/3600, (s%3600)/60}' /proc/uptime 2>/dev/null)"

hypr=""
if command -v hyprctl >/dev/null 2>&1; then
    hypr="$(hyprctl version 2>/dev/null | head -1 | awk '{print $2}')"
fi
field hyprland "${hypr:-unknown}"

qsver=""
if command -v qs >/dev/null 2>&1; then
    qsver="$(qs --version 2>/dev/null | head -1 | awk '{print $2}')"
fi
field quickshell "${qsver:-unknown}"

field session "${XDG_SESSION_TYPE:-unknown}"
field load "$(awk '{print $1", "$2", "$3}' /proc/loadavg 2>/dev/null)"
