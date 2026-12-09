#!/usr/bin/env bash
# Cyan1de Linux terminal installer.
#
# A linear gum-based wizard. It collects the install settings, hashes the
# password, writes a JSON config, then runs the install backend and renders
# its PROGRESS/STEP/LOG/ERROR lines as a progress bar.
set -u
export TERM="${TERM:-linux}"

CONFIG="/tmp/cyan1de-install.json"
LOG="/tmp/cyan1de-install.log"
BACKEND="/usr/local/lib/cyan1de/install.sh"

language_label=""
keyboard_label=""
timezone=""
disk=""
username=""

# The live ISO runs this on tty1. Give the console a readable Unicode font
# before gum draws its borders and progress bar.
if [ -t 0 ] && command -v setfont >/dev/null 2>&1; then
    setfont Lat2-Terminus16 2>/dev/null || true
fi

export GUM_CHOOSE_HEIGHT=14
export GUM_FILTER_HEIGHT=14
export GUM_CHOOSE_SHOW_HELP=false
export GUM_CONFIRM_SHOW_HELP=false
export GUM_INPUT_SHOW_HELP=false
export GUM_FILTER_SHOW_HELP=false
export GUM_TABLE_SHOW_HELP=false

ACCENT=6
MUTED=8
INK=0

trap 'tput cnorm 2>/dev/null || true' EXIT
trap 'cancel' INT

header() {
    clear
    gum style --border normal --border-foreground "$ACCENT" \
        --foreground "$ACCENT" --bold --padding "1 4" --margin "1 2" \
        --width 68 --align center "Cyan1de Linux"
    gum style --foreground "$MUTED" --margin "0 2" "Terminal installer"
}

summary() {
    gum style --foreground "$MUTED" --margin "0 2" \
        "Language: ${language_label:--}   Keyboard: ${keyboard_label:--}"
    gum style --foreground "$MUTED" --margin "0 2" \
        "Timezone: ${timezone:--}   Disk: ${disk:--}   User: ${username:--}"
}

section() {
    clear
    header
    gum style --foreground "$ACCENT" --bold --margin "1 2" "> $1  $2"
    [ -n "${3:-}" ] && gum style --foreground "$MUTED" --margin "0 2" "$3"
    echo
    summary
    echo
}

note() {
    gum style --foreground "$MUTED" --margin "0 2" "$1"
}

fail() {
    gum style --foreground 1 --margin "1 2" "$1"
    echo
    read -r -p "Press Enter to close..." _ 2>/dev/null || true
    exit 1
}

cancel() {
    tput cnorm 2>/dev/null || true
    echo
    gum style --foreground 1 --margin "1 2" "Installation cancelled."
    exit 130
}

choose() {
    local header="$1"
    shift
    gum choose --header "$header" --cursor.foreground "$ACCENT" \
        --header.foreground "$ACCENT" --selected.foreground "$INK" \
        --selected.background "$ACCENT" --cursor-prefix "› " \
        --selected-prefix "* " --unselected-prefix "  " "$@"
}

input() {
    local prompt="$1"
    local placeholder="$2"
    shift 2
    gum input --prompt "$prompt" --placeholder "$placeholder" \
        --prompt.foreground "$ACCENT" --cursor.foreground "$ACCENT" \
        --placeholder.foreground "$MUTED" "$@"
}

password_input() {
    local prompt="$1"
    gum input --password --prompt "$prompt" --placeholder "At least 6 characters" \
        --prompt.foreground "$ACCENT" --cursor.foreground "$ACCENT" \
        --placeholder.foreground "$MUTED"
}

language_form() {
    section "1/6" "Language & region" "Choose how the installed system should speak."
    local choice
    choice=$(choose "Language" \
        "English (United States)" \
        "English (United Kingdom)" \
        "Deutsch (Deutschland)" \
        "Français (France)" \
        "Español (España)" \
        "Italiano (Italia)" \
        "Nederlands (Nederland)" \
        "Polski (Polska)" \
        "Português (Brasil)" \
        "Russian" \
        "Japanese" \
        "Chinese (Simplified)" \
        "Turkish") || cancel

    language_label="$choice"
    case "$choice" in
        "English (United States)") locale="en_US.UTF-8" ;;
        "English (United Kingdom)") locale="en_GB.UTF-8" ;;
        "Deutsch (Deutschland)") locale="de_DE.UTF-8" ;;
        "Français (France)") locale="fr_FR.UTF-8" ;;
        "Español (España)") locale="es_ES.UTF-8" ;;
        "Italiano (Italia)") locale="it_IT.UTF-8" ;;
        "Nederlands (Nederland)") locale="nl_NL.UTF-8" ;;
        "Polski (Polska)") locale="pl_PL.UTF-8" ;;
        "Português (Brasil)") locale="pt_BR.UTF-8" ;;
        "Russian") locale="ru_RU.UTF-8" ;;
        "Japanese") locale="ja_JP.UTF-8" ;;
        "Chinese (Simplified)") locale="zh_CN.UTF-8" ;;
        "Turkish") locale="tr_TR.UTF-8" ;;
        *) locale="en_US.UTF-8" ;;
    esac

    clear
    header
    gum style --foreground "$ACCENT" --bold --margin "1 2" "> 1/6  Language & region · Timezone"
    summary
    echo
    timezone=$(timedatectl list-timezones 2>/dev/null |
        gum filter --header "Select timezone" --height 12 \
            --value "Europe/Berlin" --header.foreground "$ACCENT" \
            --match.foreground "$ACCENT" --prompt.foreground "$ACCENT") || cancel
    [ -n "$timezone" ] || timezone="Europe/Berlin"
}

keyboard_form() {
    section "2/6" "Keyboard" "This layout is used by the console and the Hyprland session."
    local choice
    choice=$(choose "Keyboard layout" \
        "English (US)" \
        "English (UK)" \
        "German" \
        "French" \
        "Spanish" \
        "Italian" \
        "Dutch" \
        "Polish" \
        "Portuguese" \
        "Portuguese (Brazil)" \
        "Russian" \
        "Japanese" \
        "Chinese" \
        "Turkish") || cancel

    keyboard_label="$choice"
    case "$choice" in
        "English (US)") keyboard="us" ;;
        "English (UK)") keyboard="gb" ;;
        "German") keyboard="de" ;;
        "French") keyboard="fr" ;;
        "Spanish") keyboard="es" ;;
        "Italian") keyboard="it" ;;
        "Dutch") keyboard="nl" ;;
        "Polish") keyboard="pl" ;;
        "Portuguese") keyboard="pt" ;;
        "Portuguese (Brazil)") keyboard="br" ;;
        "Russian") keyboard="ru" ;;
        "Japanese") keyboard="jp" ;;
        "Chinese") keyboard="cn" ;;
        "Turkish") keyboard="tr" ;;
        *) keyboard="us" ;;
    esac
}

root_disk() {
    local source
    source=$(findmnt -n -o SOURCE / 2>/dev/null || true)
    [ -n "$source" ] || return 0
    lsblk -no PKNAME "$source" 2>/dev/null | head -1
}

live_disk() {
    local source
    source=$(findmnt -n -o SOURCE /run/archiso/bootmnt 2>/dev/null || true)
    [ -n "$source" ] || return 0
    lsblk -no PKNAME "$source" 2>/dev/null | head -1
}

disk_form() {
    section "3/6" "Target disk" "Everything on the selected disk will be erased."
    local root live line device options=()
    root=$(root_disk)
    live=$(live_disk)

    while IFS= read -r line; do
        [ -n "$line" ] || continue
        device=${line%% *}
        [[ "$device" =~ ^/dev/(sd|hd|vd|nvme|mmcblk|xv) ]] || continue
        [ -n "$live" ] && [ "$device" = "/dev/$live" ] && continue
        [ -n "$root" ] && [ "$device" = "/dev/$root" ] && continue
        options+=("$line")
    done < <(lsblk -dpno NAME,SIZE,MODEL 2>/dev/null)

    [ ${#options[@]} -gt 0 ] || fail "No installable disks found."
    local choice
    choice=$(choose "Select the disk to erase" "${options[@]}") || cancel
    disk=${choice%% *}
}

user_form() {
    section "4/6" "Create your account" "This user owns the installed desktop."

    while true; do
        username=$(input "Username> " "cyan") || cancel
        if [[ "$username" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
            break
        fi
        gum style --foreground 1 --margin "0 2" \
            "Use lowercase letters, numbers, underscores or dashes."
    done

    full_name=$(input "Full name> " "Optional") || cancel
    [ -n "$full_name" ] || full_name=""

    while true; do
        hostname=$(input "Hostname> " "cyan1de") || cancel
        if [ -z "$hostname" ]; then
            hostname="cyan1de"
            break
        fi
        if [[ "$hostname" =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ ]]; then
            break
        fi
        gum style --foreground 1 --margin "0 2" \
            "Hostname must start with a letter or number and contain only letters, numbers, dots and dashes."
    done

    while true; do
        password=$(password_input "Password> ") || cancel
        password_confirm=$(password_input "Confirm> ") || cancel
        if [ ${#password} -ge 6 ] && [ "$password" = "$password_confirm" ]; then
            break
        fi
        if [ ${#password} -lt 6 ]; then
            gum style --foreground 1 --margin "0 2" \
                "The password must have at least 6 characters."
        else
            gum style --foreground 1 --margin "0 2" \
                "The passwords do not match."
        fi
    done

    password_hash=$(printf '%s' "$password" | openssl passwd -6 -stdin) ||
        fail "Could not hash the password."
    [ -n "$password_hash" ] || fail "Could not hash the password."
    password=""
    password_confirm=""
}

review_form() {
    section "5/6" "Review" "Check the choices before writing to disk."
    {
        printf 'Field\tValue\n'
        printf 'Language\t%s\n' "$locale"
        printf 'Timezone\t%s\n' "$timezone"
        printf 'Keyboard\t%s\n' "$keyboard"
        printf 'Disk\t%s\n' "$disk"
        printf 'Username\t%s\n' "$username"
        printf 'Full name\t%s\n' "${full_name:--}"
        printf 'Hostname\t%s\n' "$hostname"
        printf 'Automatic start\tEnabled\n'
    } | gum table -s $'\t' -p --border normal \
        --border.foreground "$ACCENT" --header.foreground "$ACCENT" \
        --cell.foreground 252
    echo
}

write_config() {
    python3 - "$CONFIG" "$locale" "$timezone" "$keyboard" "$disk" \
        "$username" "$full_name" "$hostname" "$password_hash" <<'PY'
import json
import sys

path, locale, timezone, keyboard, disk, username, full_name, hostname, password_hash = sys.argv[1:]

data = {
    "disk": disk,
    "language": {
        "locale": locale,
        "timezone": timezone,
        "keyboard": keyboard,
    },
    "accounts": {
        "primary": {
            "username": username,
            "fullName": full_name,
            "admin": True,
            "autologin": True,
            "passwordHash": password_hash,
        },
    },
    "bootloader": {
        "timeout": 3,
        "defaultEntry": "cyan1de-linux.conf",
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
}

draw_progress() {
    local pct=$1
    local label=$2
    local width=40
    local filled=$((pct * width / 100))
    local empty=$((width - filled))
    local bar=""
    local i
    for ((i = 0; i < filled; i++)); do bar+="█"; done
    for ((i = 0; i < empty; i++)); do bar+="░"; done
    printf '\r\033[2K  \033[38;5;%sm%s\033[38;5;238m%s\033[0m  %3d%%  %s' \
        "$ACCENT" "${bar:0:filled}" "${bar:filled}" "$pct" "${label:0:64}"
}

install_system() {
    write_config || fail "Could not write the installer configuration."

    clear
    header
    gum style --foreground "$ACCENT" --bold --margin "1 2" "> 6/6  Installing Cyan1de Linux"
    gum style --foreground "$MUTED" --margin "0 2" "Log: $LOG"
    echo
    printf '\033[?25l'
    : >"$LOG"

    if [ "$(id -u)" -eq 0 ]; then
        "$BACKEND" --disk "$disk" --config "$CONFIG" >"$LOG" 2>&1 &
    else
        sudo -n "$BACKEND" --disk "$disk" --config "$CONFIG" >"$LOG" 2>&1 &
    fi
    local pid=$!
    local pct=0
    local label="Starting"
    local value

    while kill -0 "$pid" 2>/dev/null; do
        value=$(grep '^PROGRESS ' "$LOG" 2>/dev/null | tail -n1 | awk '{print $2}')
        [ -n "$value" ] && pct="$value"
        value=$(grep '^STEP ' "$LOG" 2>/dev/null | tail -n1 | cut -d' ' -f2-)
        [ -n "$value" ] && label="$value"
        draw_progress "$pct" "$label"
        sleep 0.25
    done
    wait "$pid"
    local status=$?
    draw_progress 100 "Finished"
    printf '\n\n\033[?25h'

    if [ "$status" -ne 0 ] || grep -q '^ERROR ' "$LOG" 2>/dev/null; then
        gum style --foreground 1 --margin "0 2" "Installation failed."
        local error
        error=$(grep '^ERROR ' "$LOG" 2>/dev/null | tail -n1 | cut -d' ' -f2-)
        [ -n "$error" ] && gum style --foreground 1 --margin "0 2" "$error"
        gum style --foreground "$MUTED" --margin "0 2" "See $LOG for details."
        read -r -p "Press Enter to close..." _ 2>/dev/null || true
        exit 1
    fi

    echo
    gum style --foreground 2 --bold --margin "0 2" "Installation complete"
    gum style --foreground "$MUTED" --margin "0 2" \
        "The live session is still running. Reboot to start the new system."
    local action
    action=$(choose "Reboot into Cyan1de Linux?" "Reboot now" "Close") || cancel
    if [ "$action" = "Reboot now" ]; then
        sudo -n systemctl reboot
    else
        read -r -p "Press Enter to close..." _ 2>/dev/null || true
    fi
}

main() {
    while true; do
        language_form
        keyboard_form
        disk_form
        user_form
        review_form
        if [ "$(choose "Erase $disk and install Cyan1de Linux?" \
                "Install Cyan1de" "Start over")" = "Install Cyan1de" ]; then
            break
        fi
    done
    install_system
}

main
