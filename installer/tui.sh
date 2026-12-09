#!/usr/bin/env bash
# Cyan1de Linux terminal installer.
#
# A linear gum wizard. Each step is a single screen: pick a value and the
# installer advances. Esc goes back, Ctrl-C quits. The account step collects
# the user details and the review step starts the install backend.
set -u
export TERM="${TERM:-linux}"

CONFIG="/tmp/cyan1de-install.json"
LOG="/tmp/cyan1de-install.log"
BACKEND="/usr/local/lib/cyan1de/install.sh"

language_label=""
locale=""
timezone=""
timezone_label=""
keyboard_label=""
keyboard=""
disk=""
disk_line=""
username=""
full_name=""
hostname=""
hostname_input=""
password_hash=""
CHOOSE_SELECTED=""

# 0 = next step, 1 = back, 2 = cancel. Every form sets this before returning.
FORM_RESULT=0

# The live ISO runs this on tty1. The console needs a Unicode font for the
# borders, arrows and progress bar; this is a no-op in a terminal emulator.
if [ -t 0 ] && command -v setfont >/dev/null 2>&1; then
    setfont Lat2-Terminus16 2>/dev/null || true
fi

export GUM_CHOOSE_HEIGHT=14
export GUM_FILTER_HEIGHT=12
export GUM_CHOOSE_SHOW_HELP=false
export GUM_CONFIRM_SHOW_HELP=false
export GUM_INPUT_SHOW_HELP=false
export GUM_FILTER_SHOW_HELP=false
export GUM_TABLE_SHOW_HELP=false

ACCENT=6
MUTED=7
INK=0

COLS=$(tput cols 2>/dev/null || echo 80)
ROWS=$(tput lines 2>/dev/null || echo 25)
UI_WIDTH=62
[ "$COLS" -lt 70 ] && UI_WIDTH=$((COLS - 6))
[ "$UI_WIDTH" -lt 30 ] && UI_WIDTH=30
PAD=$(( (COLS - UI_WIDTH) / 2 ))
[ "$PAD" -lt 0 ] && PAD=0
CONTENT_PAD=$((PAD + 2))
TOP=$(( (ROWS - 36) / 2 ))
[ "$TOP" -lt 1 ] && TOP=1
if [ "$ROWS" -lt 34 ]; then
    TOP=0
    GUM_CHOOSE_HEIGHT=$((ROWS - 18))
    [ "$GUM_CHOOSE_HEIGHT" -lt 5 ] && GUM_CHOOSE_HEIGHT=5
    GUM_FILTER_HEIGHT=$GUM_CHOOSE_HEIGHT
fi

TOTAL_STEPS=6

trap 'tput cnorm 2>/dev/null || true' EXIT
trap 'cancel' INT

header() {
    clear
    gum style --border normal --border-foreground "$ACCENT" \
        --foreground "$ACCENT" --bold --padding "1 4" --margin "$TOP $PAD 1 $PAD" \
        --width "$UI_WIDTH" --align center "Cyan1de Linux"
}

clip() {
    local value="$1" max="$2"
    if [ ${#value} -gt "$max" ]; then
        printf '%s...' "${value:0:$((max - 3))}"
    else
        printf '%s' "$value"
    fi
}

summary() {
    gum style --foreground "$MUTED" --margin "0 $PAD" \
        "Language  $(clip "${language_label:--}" 22)    Keyboard  $(clip "${keyboard_label:--}" 14)"
    gum style --foreground "$MUTED" --margin "0 $PAD" \
        "Timezone  $(clip "${timezone_label:--}" 22)    Disk  $(clip "${disk:--}" 15)"
    gum style --foreground "$MUTED" --margin "0 $PAD" \
        "User  $(clip "${username:--}" 16)    Host  $(clip "${hostname:-cyan1de}" 20)"
}

section() {
    local number="$1" title="$2" hint="${3:-}"
    header
    gum style --foreground "$ACCENT" --bold --margin "1 $PAD" \
        "$number/$TOTAL_STEPS  $title"
    [ -n "$hint" ] && gum style --foreground "$MUTED" --margin "0 $PAD" "$hint"
    echo
    summary
    echo
}

keys() {
    local back="$1" action="${2:-select}" layout="${3:-list}"
    printf '%*s' "$CONTENT_PAD" ""
    if [ "$layout" != "form" ]; then
        printf '\033[36m↑/↓\033[0m move    '
    fi
    printf '\033[36mEnter\033[0m %s    \033[36mEsc\033[0m %s    \033[36mCtrl-C\033[0m quit\n' \
        "$action" "$back"
    [ "$layout" = "form" ] && echo
    return 0
}

note() {
    gum style --foreground "$MUTED" --margin "0 $CONTENT_PAD" "$1"
}

fail() {
    gum style --foreground 1 --margin "1 $PAD" "$1"
    echo
    read -r -p "Press Enter to close..." _ 2>/dev/null || true
    exit 1
}

cancel() {
    tput cnorm 2>/dev/null || true
    echo
    gum style --foreground 1 --margin "1 $PAD" "Installation cancelled."
    exit 130
}

choose() {
    local header="$1"
    shift
    local args=(--cursor.foreground "$ACCENT"
        --header.foreground "$ACCENT" --selected.foreground "$INK"
        --selected.background "$ACCENT" --cursor-prefix "› "
        --selected-prefix "* " --unselected-prefix "  "
        --padding "0 0 0 $CONTENT_PAD")
    [ -n "$header" ] && args+=(--header "$header")
    [ -n "$CHOOSE_SELECTED" ] && args+=(--selected "$CHOOSE_SELECTED")
    gum choose "${args[@]}" "$@"
}

input() {
    local prompt="$1" placeholder="$2" value="${3:-}"
    local args=(--prompt "$prompt" --placeholder "$placeholder"
        --prompt.foreground "$ACCENT" --cursor.foreground "$ACCENT"
        --placeholder.foreground "$MUTED" --padding "0 0 0 $CONTENT_PAD")
    [ -n "$value" ] && args+=(--value "$value")
    gum input "${args[@]}"
}

password_input() {
    local prompt="$1"
    gum input --password --prompt "$prompt" --placeholder "At least 6 characters" \
        --prompt.foreground "$ACCENT" --cursor.foreground "$ACCENT" \
        --placeholder.foreground "$MUTED" --padding "0 0 0 $CONTENT_PAD"
}

rule() {
    local line="" i
    for ((i = 0; i < UI_WIDTH; i++)); do line+="─"; done
    gum style --foreground "$MUTED" --margin "1 $PAD 0 $PAD" "$line"
}

language_form() {
    section 1 "Language" "Choose the language for the installed system."
    keys quit
    local choice rc
    CHOOSE_SELECTED="$language_label"
    choice=$(choose " " \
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
        "Turkish")
    rc=$?
    CHOOSE_SELECTED=""
    if [ "$rc" -eq 130 ]; then FORM_RESULT=2; return; fi
    if [ "$rc" -ne 0 ] || [ -z "$choice" ]; then FORM_RESULT=1; return; fi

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
    FORM_RESULT=0
}

COMMON_TIMEZONES=(
    "UTC"
    "Europe/London"
    "Europe/Berlin"
    "Europe/Paris"
    "Europe/Madrid"
    "Europe/Rome"
    "Europe/Warsaw"
    "Europe/Istanbul"
    "America/New_York"
    "America/Chicago"
    "America/Denver"
    "America/Los_Angeles"
    "America/Sao_Paulo"
    "Asia/Tokyo"
    "Asia/Shanghai"
    "Asia/Kolkata"
    "Australia/Sydney"
)

timezone_form() {
    local choice rc options zone known
    while true; do
        section 2 "Timezone" "Set the clock. Choose Other to search every timezone."
        keys back

        options=("${COMMON_TIMEZONES[@]}")
        if [ -n "$timezone" ]; then
            known=0
            for zone in "${COMMON_TIMEZONES[@]}"; do
                [ "$zone" = "$timezone" ] && known=1 && break
            done
            [ "$known" -eq 0 ] && options=("$timezone" "${options[@]}")
        fi
        options+=("Other (search all timezones)")

        CHOOSE_SELECTED="$timezone"
        choice=$(choose " " "${options[@]}")
        rc=$?
        CHOOSE_SELECTED=""
        if [ "$rc" -eq 130 ]; then FORM_RESULT=2; return; fi
        if [ "$rc" -ne 0 ] || [ -z "$choice" ]; then FORM_RESULT=1; return; fi

        if [ "$choice" = "Other (search all timezones)" ]; then
            choice=$(timedatectl list-timezones 2>/dev/null |
                gum filter --header "Search timezones" --height 12 \
                    --placeholder "Type to search, e.g. Europe/Berlin" \
                    --padding "0 0 0 $CONTENT_PAD" \
                    --header.foreground "$ACCENT" --match.foreground "$ACCENT" \
                    --prompt.foreground "$ACCENT")
            rc=$?
            if [ "$rc" -eq 130 ]; then FORM_RESULT=2; return; fi
            # Esc in the search returns to the timezone list.
            [ "$rc" -ne 0 ] && continue
            [ -n "$choice" ] || continue
        fi

        timezone="$choice"
        timezone_label="$choice"
        FORM_RESULT=0
        return
    done
}

keyboard_form() {
    section 3 "Keyboard" "This layout is used by the console and the Hyprland session."
    keys back
    local choice rc
    CHOOSE_SELECTED="$keyboard_label"
    choice=$(choose " " \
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
        "Turkish")
    rc=$?
    CHOOSE_SELECTED=""
    if [ "$rc" -eq 130 ]; then FORM_RESULT=2; return; fi
    if [ "$rc" -ne 0 ] || [ -z "$choice" ]; then FORM_RESULT=1; return; fi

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
    FORM_RESULT=0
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
    section 4 "Target disk" "Everything on the selected disk will be erased."
    keys back
    local root live line device options=() choice rc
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
    CHOOSE_SELECTED="$disk_line"
    choice=$(choose " " "${options[@]}")
    rc=$?
    CHOOSE_SELECTED=""
    if [ "$rc" -eq 130 ]; then FORM_RESULT=2; return; fi
    if [ "$rc" -ne 0 ] || [ -z "$choice" ]; then FORM_RESULT=1; return; fi

    disk_line="$choice"
    disk=${choice%% *}
    FORM_RESULT=0
}

user_form() {
    section 5 "Account" "This user owns the installed desktop."
    keys back confirm form
    local value rc password password_confirm

    while true; do
        value=$(input "Username> " "e.g. cyan" "$username")
        rc=$?
        [ "$rc" -eq 130 ] && { FORM_RESULT=2; return; }
        [ "$rc" -ne 0 ] && { FORM_RESULT=1; return; }
        if [ -z "$value" ]; then
            note "A username is required."
            continue
        fi
        if [[ "$value" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
            username="$value"
            break
        fi
        note "Use lowercase letters, numbers, underscores or dashes."
    done

    full_name=$(input "Full name> " "Optional" "$full_name")
    rc=$?
    [ "$rc" -eq 130 ] && { FORM_RESULT=2; return; }
    [ "$rc" -ne 0 ] && { FORM_RESULT=1; return; }

    while true; do
        hostname_input=$(input "Hostname> " "cyan1de" "$hostname_input")
        rc=$?
        [ "$rc" -eq 130 ] && { FORM_RESULT=2; return; }
        [ "$rc" -ne 0 ] && { FORM_RESULT=1; return; }
        hostname=${hostname_input:-cyan1de}
        if [[ "$hostname" =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ ]]; then
            break
        fi
        note "Hostname must start with a letter or number and contain only letters, numbers, dots and dashes."
    done

    while true; do
        password=$(password_input "Password> ")
        rc=$?
        [ "$rc" -eq 130 ] && { FORM_RESULT=2; return; }
        [ "$rc" -ne 0 ] && { FORM_RESULT=1; return; }
        password_confirm=$(password_input "Confirm> ")
        rc=$?
        [ "$rc" -eq 130 ] && { FORM_RESULT=2; return; }
        [ "$rc" -ne 0 ] && { FORM_RESULT=1; return; }
        if [ ${#password} -ge 6 ] && [ "$password" = "$password_confirm" ]; then
            password_hash=$(printf '%s' "$password" | openssl passwd -6 -stdin) ||
                fail "Could not hash the password."
            [ -n "$password_hash" ] || fail "Could not hash the password."
            password=""
            password_confirm=""
            break
        fi
        if [ ${#password} -lt 6 ]; then
            note "The password must have at least 6 characters."
        else
            note "The passwords do not match."
        fi
    done

    FORM_RESULT=0
}

review_table() {
    {
        printf 'Setting\tValue\n'
        printf 'Language\t%s\n' "$language_label"
        printf 'Timezone\t%s\n' "$timezone"
        printf 'Keyboard\t%s\n' "$keyboard_label"
        printf 'Disk\t%s\n' "$disk"
        printf 'Username\t%s\n' "$username"
        printf 'Full name\t%s\n' "${full_name:--}"
        printf 'Hostname\t%s\n' "$hostname"
        printf 'Desktop login\tAutomatic\n'
    } | gum table -s $'\t' -p --border normal \
        --border.foreground "$ACCENT" --header.foreground "$ACCENT" \
        --cell.foreground 252 |
        sed "s/^/$(printf '%*s' "$CONTENT_PAD" '')/"
    echo
}

review_form() {
    section 6 "Review" "Check the choices before writing to disk."
    review_table
    keys back
    local action rc
    CHOOSE_SELECTED=""
    action=$(choose " " "Install Cyan1de" "←  Back" "Cancel")
    rc=$?
    if [ "$rc" -eq 130 ]; then FORM_RESULT=2; return; fi
    if [ "$rc" -ne 0 ] || [ -z "$action" ]; then FORM_RESULT=1; return; fi
    case "$action" in
        "Install Cyan1de") FORM_RESULT=0 ;;
        "←  Back") FORM_RESULT=1 ;;
        *) FORM_RESULT=2 ;;
    esac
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
    local pct=$1 label=$2
    local width=$((UI_WIDTH - 18))
    local maxbar=$((COLS - CONTENT_PAD - 28))
    [ "$width" -gt "$maxbar" ] && width=$maxbar
    [ "$width" -lt 12 ] && width=12
    local labelmax=$((COLS - CONTENT_PAD - width - 10))
    [ "$labelmax" -lt 8 ] && labelmax=8
    local filled=$((pct * width / 100))
    local empty=$((width - filled))
    local bar="" i
    for ((i = 0; i < filled; i++)); do bar+="█"; done
    for ((i = 0; i < empty; i++)); do bar+="░"; done
    [ ${#label} -gt "$labelmax" ] && label="${label:0:$((labelmax - 1))}…"
    printf '\r\033[2K%*s\033[36m%s\033[90m%s\033[0m  %3d%%  %s' \
        "$CONTENT_PAD" "" "$bar" "" "$pct" "$label"
}

install_system() {
    write_config || fail "Could not write the installer configuration."

    header
    gum style --foreground "$ACCENT" --bold --margin "1 $PAD" "Installing Cyan1de Linux"
    gum style --foreground "$MUTED" --margin "0 $PAD" \
        "$language_label · $timezone · $keyboard_label"
    gum style --foreground "$MUTED" --margin "0 $PAD" \
        "Erasing $disk · user $username · host $hostname"
    gum style --foreground "$MUTED" --margin "0 $PAD" "Log: $LOG"
    echo
    printf '\033[?25l'
    : >"$LOG"

    if [ "$(id -u)" -eq 0 ]; then
        "$BACKEND" --disk "$disk" --config "$CONFIG" >"$LOG" 2>&1 &
    else
        sudo -n "$BACKEND" --disk "$disk" --config "$CONFIG" >"$LOG" 2>&1 &
    fi
    local pid=$!
    local pct=0 label="Starting" value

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
        gum style --foreground 1 --margin "0 $PAD" "Installation failed."
        local error
        error=$(grep '^ERROR ' "$LOG" 2>/dev/null | tail -n1 | cut -d' ' -f2-)
        [ -n "$error" ] && gum style --foreground 1 --margin "0 $PAD" "$error"
        note "See $LOG for details."
        read -r -p "Press Enter to close..." _ 2>/dev/null || true
        exit 1
    fi

    echo
    gum style --foreground 2 --bold --margin "0 $PAD" "Installation complete"
    gum style --foreground "$MUTED" --margin "0 $PAD" \
        "Cyan1de Linux is installed on $disk. Reboot to start it."
    local action
    CHOOSE_SELECTED=""
    action=$(choose " " "Reboot now" "Close") || cancel
    if [ "$action" = "Reboot now" ]; then
        sudo -n systemctl reboot
    else
        read -r -p "Press Enter to close..." _ 2>/dev/null || true
    fi
}

main() {
    local step=0
    while true; do
        case "$step" in
            0) language_form ;;
            1) timezone_form ;;
            2) keyboard_form ;;
            3) disk_form ;;
            4) user_form ;;
            5) review_form ;;
        esac

        case "$FORM_RESULT" in
            0)
                [ "$step" -eq 5 ] && break
                step=$((step + 1))
                ;;
            1)
                if [ "$step" -eq 0 ]; then
                    cancel
                else
                    step=$((step - 1))
                fi
                ;;
            *) cancel ;;
        esac
    done
    install_system
}

main
