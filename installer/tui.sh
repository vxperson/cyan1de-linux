#!/usr/bin/env bash
# Cyan1de Linux terminal installer.
#
# A compact full-screen wizard. Tab toggles the left step explorer. Esc goes
# back, Enter confirms. Text and password fields are drawn in place; errors
# appear in a red box instead of scrolling the screen.
set -u
export TERM="${TERM:-linux}"

CONFIG="/tmp/cyan1de-install.json"
LOG="/tmp/cyan1de-install.log"
BACKEND="/usr/local/lib/cyan1de/install.sh"

# Remove config/log files left by a previous run under another user.
for stale in "$CONFIG" "$LOG"; do
    if [ -e "$stale" ] && [ ! -w "$stale" ]; then
        sudo -n rm -f "$stale" 2>/dev/null || true
    fi
done

language_label=""
locale=""
timezone=""
timezone_label=""
keyboard_label=""
keyboard=""
disk=""
disk_line=""
DISK_MODE="auto"
DISK_ESP=1024
DISK_FS="ext4"
DISK_SWAP=0
DISK_ENCRYPT=0
DISK_HOME=0
DISK_HOME_SIZE=0
DISK_ESP_PART=""
DISK_ROOT_PART=""
DISK_SWAP_PART=""
DISK_HOME_PART=""
LUKS_KEY="/tmp/cyan1de-luks.key"
username=""
full_name=""
hostname=""
hostname_input=""
password_hash=""
CHOOSE_SELECTED=""
MENU_SELECTED=""
MENU_RESULT=""
INPUT_RESULT=""
SEARCH_RESULT=""
FORM_RESULT=0

CURRENT_NUMBER=1
CURRENT_TITLE=""
CURRENT_HINT=""
TOP_RIGHT=""
NO_SUMMARY=0
ERROR=""
FOCUS=main
EXPLORER_CUR=0
JUMP_STEP=-1
SQ=""
SCUR=0
SRESULTS=()
WIDGET_MODE="list"
FOOTER_ESC="back"
FOOTER_ACTION="select"

# The live ISO runs this on tty1. The console needs a Unicode font for the
# borders, arrows and cursor; this is a no-op in a terminal emulator.
if [ -t 0 ] && command -v setfont >/dev/null 2>&1; then
    setfont Lat2-Terminus16 2>/dev/null || true
fi

read -r ROWS COLS < <(stty size < /dev/tty 2>/dev/null || echo "24 80")
case "${ROWS:-}" in ''|*[!0-9]*) ROWS=24 ;; esac
case "${COLS:-}" in ''|*[!0-9]*) COLS=80 ;; esac

exec 3>/dev/tty
R=$'\033[0m'
B=$'\033[1m'
C=$'\033[36m'
G=$'\033[90m'
RED=$'\033[31m'
BG=$'\033[46m'
FG=$'\033[30m'

TOTAL_STEPS=7
STEP_NAMES=(Language Network Timezone Keyboard Disk Account Review)
REVIEW_STEP=6
NETWORK_OK=0
NETWORK_INTERNET=0
NETWORK_IFACE=""
WIFI_LIST=()

if [ "$ROWS" -ge 28 ]; then
    R_TITLE=4
    R_HINT=5
    R_SUM=7
else
    R_TITLE=3
    R_HINT=4
    R_SUM=6
fi

trap 'rm -f "$LUKS_KEY" 2>/dev/null || true; printf "\033[?25h" >&3 2>/dev/null; tput cnorm 2>/dev/null || true' EXIT
trap 'cancel' INT
printf '\033[?25l' >&3

bar() {
    local count="$1" text=""
    while [ "$count" -gt 0 ]; do
        text+="─"
        count=$((count - 1))
    done
    printf '%s' "$text"
}

clip() {
    local value="$1" max="$2"
    if [ ${#value} -gt "$max" ]; then
        printf '%s...' "${value:0:$((max - 3))}"
    else
        printf '%s' "$value"
    fi
}

layout() {
    BOX_W=$((COLS - 4))
    [ "$BOX_W" -gt 118 ] && BOX_W=118
    BOX_H=$((ROWS - 4))
    [ "$BOX_H" -gt 28 ] && BOX_H=28
    [ "$BOX_H" -gt $((BOX_W - 6)) ] && BOX_H=$((BOX_W - 6))
    [ "$BOX_H" -lt 14 ] && BOX_H=14
    BOX_X=$(( (COLS - BOX_W) / 2 + 1 ))
    BOX_Y=$(( (ROWS - BOX_H) / 2 + 1 ))
    INNER_X=$((BOX_X + 1))
    INNER_W=$((BOX_W - 2))
    INNER_RIGHT=$((BOX_X + BOX_W - 2))
    if [ "$COLS" -ge 74 ]; then
        SIDEBAR=1
        MAIN_X=$((BOX_X + 23))
        CONTENT_W=$((INNER_RIGHT - MAIN_X + 1))
        [ "$CONTENT_W" -gt 72 ] && CONTENT_W=72
    else
        SIDEBAR=0
        MAIN_X=$((BOX_X + 3))
        CONTENT_W=$((INNER_W - 4))
    fi
    [ "$CONTENT_W" -lt 30 ] && CONTENT_W=30
    COL_W=$(( (CONTENT_W - 1) / 2 ))
    R_TITLE=$((BOX_Y + 3))
    R_HINT=$((R_TITLE + 1))
    R_SUM=$((R_TITLE + 3))
    R_FOOT=$((BOX_Y + BOX_H - 2))
    local base=$((R_SUM + 5))
    [ "$NO_SUMMARY" = 1 ] && base=$R_SUM
    R_ERR=$base
    if [ -n "$ERROR" ]; then
        R_LIST=$((R_ERR + 4))
    else
        R_LIST=$base
    fi
}

clear_screen() {
    printf '\033[2J\033[H' >&3
}

draw_topbar() {
    local y
    printf '\033[%d;%dH%s┌%s┐%s' "$BOX_Y" "$BOX_X" "$G" "$(bar $((BOX_W - 2)))" "$R" >&3
    for ((y = BOX_Y + 1; y < BOX_Y + BOX_H - 1; y++)); do
        printf '\033[%d;%dH%s│%s' "$y" "$BOX_X" "$G" "$R" >&3
        printf '\033[%d;%dH%s│%s' "$y" "$((BOX_X + BOX_W - 1))" "$G" "$R" >&3
    done
    printf '\033[%d;%dH%s└%s┘%s' "$((BOX_Y + BOX_H - 1))" "$BOX_X" "$G" "$(bar $((BOX_W - 2)))" "$R" >&3
    printf '\033[%d;%dH%s%s  Cyan1de Linux%s' "$((BOX_Y + 1))" "$((BOX_X + 2))" "$C" "$B" "$R" >&3
    local right="${TOP_RIGHT:-$CURRENT_NUMBER/$TOTAL_STEPS  $CURRENT_TITLE}"
    local col=$((INNER_RIGHT - ${#right} - 1))
    [ "$col" -lt $((BOX_X + 18)) ] && col=$((BOX_X + 18))
    printf '\033[%d;%dH%s%s%s' "$((BOX_Y + 1))" "$col" "$G" "$right" "$R" >&3
    printf '\033[%d;%dH%s%s%s' "$((BOX_Y + 2))" "$INNER_X" "$G" "$(bar $((BOX_W - 2)))" "$R" >&3
}

draw_sidebar() {
    [ "$SIDEBAR" = 1 ] || return 0
    local i row mark color name text pad locked=0
    for ((i = 0; i < TOTAL_STEPS; i++)); do
        row=$((R_TITLE + i))
        name="${STEP_NAMES[$i]}"
        locked=0
        if [ "$i" -eq "$REVIEW_STEP" ] && ! review_ready; then
            locked=1
            mark="·"; color="$G"
        elif step_done "$i"; then
            mark="*"; color="$C"
        else
            mark="·"; color="$G"
        fi
        if [ "$i" -eq $((CURRENT_NUMBER - 1)) ] && [ "$locked" = 0 ]; then
            mark="›"; color="$B$C"
        fi
        if [ "$FOCUS" = explorer ] && [ "$i" -eq "$EXPLORER_CUR" ]; then
            if [ "$locked" = 1 ]; then
                text="> $name"
                pad=$((18 - ${#text}))
                [ "$pad" -lt 0 ] && pad=0
                printf '\033[%d;%dH%s%s%*s%s' "$row" "$((BOX_X + 2))" "$G" "$text" "$pad" "" "$R" >&3
            else
                text="> $name"
                pad=$((18 - ${#text}))
                [ "$pad" -lt 0 ] && pad=0
                printf '\033[%d;%dH%s%s%s%*s%s' "$row" "$((BOX_X + 2))" "$BG" "$FG" "$text" "$pad" "" "$R" >&3
            fi
        else
            text="$mark $name"
            pad=$((18 - ${#text}))
            [ "$pad" -lt 0 ] && pad=0
            printf '\033[%d;%dH%s%s%s %s%s%s%*s' "$row" "$((BOX_X + 2))" "$color" "$mark" "$R" "$color" "$name" "$R" "$pad" "" >&3
        fi
    done
    for ((row = R_TITLE; row < R_FOOT; row++)); do
        printf '\033[%d;%dH%s│%s' "$row" "$((BOX_X + 20))" "$G" "$R" >&3
    done
}

draw_summary_row() {
    local row=$1 l1=$2 v1=$3 l2=$4 v2=$5
    local val1 val2 n
    val1=$(clip "$v1" $((COL_W - 12)))
    printf '\033[%d;%dH%s%-9s%s  %s' "$row" "$MAIN_X" "$G" "$l1" "$R" "$val1" >&3
    n=$((COL_W - 9 - 2 - ${#val1}))
    [ "$n" -lt 0 ] && n=0
    printf '%*s' "$n" "" >&3
    printf '%s│%s ' "$G" "$R" >&3
    val2=$(clip "$v2" $((CONTENT_W - COL_W - 14)))
    printf '%s%-9s%s  %s' "$G" "$l2" "$R" "$val2" >&3
}

draw_summary() {
    [ "$NO_SUMMARY" = 1 ] && return 0
    draw_summary_row "$R_SUM" Language "${language_label:--}" Keyboard "${keyboard_label:--}"
    local disk_desc="$disk"
    if [ "$DISK_MODE" = manual ]; then
        disk_desc="$disk (manual, $DISK_FS"
        [ "$DISK_ENCRYPT" = 1 ] && disk_desc+=", LUKS"
        [ -n "$DISK_HOME_PART" ] && disk_desc+=", /home"
        disk_desc+=")"
    fi
    draw_summary_row "$((R_SUM + 1))" Timezone "${timezone_label:--}" Disk "$disk_desc"
    draw_summary_row "$((R_SUM + 2))" User "${username:--}" Host "${hostname:-cyan1de}"
    draw_summary_row "$((R_SUM + 3))" Network "${NETWORK_IFACE:--}" Internet "$([ "$NETWORK_INTERNET" = 1 ] && echo yes || echo no)"
}

draw_error() {
    local w=$((CONTENT_W - 2)) msg
    [ "$w" -gt 62 ] && w=62
    msg=$(clip "$ERROR" $((w - 4)))
    printf '\033[%d;%dH%s┌─ Error %s┐%s' "$R_ERR" "$MAIN_X" "$RED" "$(bar $((w - 10)))" "$R" >&3
    printf '\033[%d;%dH%s│%s %-*s %s│%s' "$((R_ERR + 1))" "$MAIN_X" "$RED" "$R" "$((w - 4))" "$msg" "$RED" "$R" >&3
    printf '\033[%d;%dH%s└%s┘%s' "$((R_ERR + 2))" "$MAIN_X" "$RED" "$(bar $((w - 2)))" "$R" >&3
}

draw_footer() {
    local hint
    if [ "$FOCUS" = explorer ]; then
        if [ "$EXPLORER_CUR" -eq "$REVIEW_STEP" ] && ! review_ready; then
            hint="Review locked   finish the other sections   Tab Switch menus"
        else
            hint="↑↓ select   Enter open   Tab Switch menus"
        fi
    else
        case "$WIDGET_MODE" in
            form) hint="Enter $FOOTER_ACTION   Esc $FOOTER_ESC   Tab Switch menus" ;;
            search) hint="Type to search   Enter $FOOTER_ACTION   Esc $FOOTER_ESC   Tab Switch menus" ;;
            simple) hint="Enter reboot" ;;
            *) hint="↑↓ move   Enter $FOOTER_ACTION   Esc $FOOTER_ESC   Tab Switch menus" ;;
        esac
    fi
    local max=$((BOX_W - 6))
    [ ${#hint} -gt "$max" ] && hint="${hint:0:$((max - 3))}..."
    printf '\033[%d;%dH%*s' "$R_FOOT" "$((BOX_X + 2))" "$((BOX_W - 4))" "" >&3
    printf '\033[%d;%dH%s%s%s' "$R_FOOT" "$((BOX_X + 2))" "$G" "$hint" "$R" >&3
}

draw_page() {
    layout
    clear_screen
    draw_topbar
    draw_sidebar
    local hint_text
    hint_text=$(clip "$CURRENT_HINT" $((CONTENT_W - 2)))
    printf '\033[%d;%dH%s%s%s%s' "$R_TITLE" "$MAIN_X" "$B$C" "$CURRENT_TITLE" "$R" "" >&3
    printf '\033[%d;%dH%s%s%s' "$R_HINT" "$MAIN_X" "$G" "$hint_text" "$R" >&3
    draw_summary
    [ -n "$ERROR" ] && draw_error
    draw_footer
}

section() {
    CURRENT_NUMBER="$1"
    CURRENT_TITLE="$2"
    CURRENT_HINT="${3:-}"
    NO_SUMMARY=0
    ERROR=""
    TOP_RIGHT=""
    draw_page
}

keys() {
    FOOTER_ESC="$1"
    FOOTER_ACTION="${2:-select}"
    WIDGET_MODE="${3:-list}"
}

toggle_focus() {
    [ "$SIDEBAR" = 1 ] || return 0
    if [ "$FOCUS" = explorer ]; then
        FOCUS=main
    else
        FOCUS=explorer
        EXPLORER_CUR=$((CURRENT_NUMBER - 1))
    fi
}

step_done() {
    case "$1" in
        0) [ -n "$language_label" ] ;;
        1) [ "$NETWORK_OK" = 1 ] ;;
        2) [ -n "$timezone" ] ;;
        3) [ -n "$keyboard_label" ] ;;
        4) [ -n "$disk" ] ;;
        5) [ -n "$username" ] && [ -n "$password_hash" ] ;;
        6) review_ready ;;
        *) return 1 ;;
    esac
}

review_ready() {
    step_done 0 && step_done 1 && step_done 2 && step_done 3 && step_done 4 && step_done 5
}

first_incomplete_step() {
    local i
    for i in 0 1 2 3 4 5; do
        step_done "$i" || { printf '%s' "$i"; return; }
    done
    printf '%s' "$REVIEW_STEP"
}

explorer_handle() {
    case "$KEY" in
        UP) [ "$EXPLORER_CUR" -gt 0 ] && EXPLORER_CUR=$((EXPLORER_CUR - 1)); return 1 ;;
        DOWN) [ "$EXPLORER_CUR" -lt $((TOTAL_STEPS - 1)) ] && EXPLORER_CUR=$((EXPLORER_CUR + 1)); return 1 ;;
        TAB|ESC) FOCUS=main; return 1 ;;
        ENTER)
            if [ "$EXPLORER_CUR" -eq "$REVIEW_STEP" ] && ! review_ready; then
                return 1
            fi
            JUMP_STEP="$EXPLORER_CUR"
            return 2
            ;;
        *) return 1 ;;
    esac
}

note() {
    ERROR="$1"
}

fail() {
    rm -f "$LUKS_KEY" 2>/dev/null || true
    printf '\033[?25h' >&3 2>/dev/null || true
    printf '%s%s%s\n' "$RED" "$1" "$R"
    echo
    read -r -p "Press Enter to close..." _ 2>/dev/null || true
    exit 1
}

cancel() {
    rm -f "$LUKS_KEY" 2>/dev/null || true
    printf '\033[?25h' >&3 2>/dev/null || true
    echo
    printf '%sInstallation cancelled.%s\n' "$RED" "$R"
    exit 130
}

flush_input() {
    local k
    while IFS= read -rsn1 -t 0.01 k < /dev/tty; do :; done
}

read_key() {
    local k rest
    KEY=""
    IFS= read -rsn1 k < /dev/tty || { KEY=OTHER; return; }
    if [ -z "$k" ]; then
        KEY=ENTER
        return
    fi
    case "$k" in
        $'\r'|$'\n') KEY=ENTER ;;
        $'\t') KEY=TAB ;;
        $'\x7f'|$'\b') KEY=BACKSPACE ;;
        $'\x1b')
            IFS= read -rsn2 -t 0.05 rest < /dev/tty || rest=""
            case "$rest" in
                "[A") KEY=UP ;;
                "[B") KEY=DOWN ;;
                "[C") KEY=RIGHT ;;
                "[D") KEY=LEFT ;;
                "") KEY=ESC ;;
                *) KEY=OTHER ;;
            esac
            ;;
        $'\x03') KEY=CTRL_C ;;
        *) KEY=CHAR; CHAR="$k" ;;
    esac
}

option_offset() {
    local cur=$1 visible=$2 offset=0
    [ "$cur" -ge "$visible" ] && offset=$((cur - visible + 1))
    printf '%s' "$offset"
}

draw_option_row() {
    local row=$1 idx=$2 cur=$3 opt=$4
    local text pad bg fg
    if [ "$idx" -eq "$cur" ] && [ "$FOCUS" != explorer ]; then
        text="› $opt"
        bg="$BG"; fg="$FG"
    else
        text="  $opt"
        bg=""; fg=""
    fi
    if [ ${#text} -gt "$CONTENT_W" ]; then
        text="${text:0:$((CONTENT_W - 3))}..."
    fi
    pad=$((CONTENT_W - ${#text}))
    [ "$pad" -lt 0 ] && pad=0
    printf '\033[%d;%dH%s%s%s%*s%s' "$row" "$MAIN_X" "$bg" "$fg" "$text" "$pad" "" "$R" >&3
}

draw_options() {
    local start=$1 cur=$2
    shift 2
    local -a opts=("$@")
    local n=${#opts[@]}
    local visible=$((R_FOOT - start - 1))
    [ "$visible" -lt 3 ] && visible=3
    local offset=0
    [ "$cur" -ge "$visible" ] && offset=$((cur - visible + 1))
    local i idx row
    for ((row = start - 1; row < R_FOOT; row++)); do
        [ "$row" -lt 1 ] && continue
        printf '\033[%d;%dH%*s' "$row" "$MAIN_X" "$CONTENT_W" "" >&3
    done
    for ((i = 0; i < visible; i++)); do
        idx=$((offset + i))
        [ "$idx" -ge "$n" ] && break
        draw_option_row "$((start + i))" "$idx" "$cur" "${opts[$idx]}"
    done
    if [ "$offset" -gt 0 ]; then
        printf '\033[%d;%dH%s↑ more%s' "$((start - 1))" "$MAIN_X" "$G" "$R" >&3
    fi
    if [ $((offset + visible)) -lt "$n" ]; then
        printf '\033[%d;%dH%s↓ more%s' "$((start + visible))" "$MAIN_X" "$G" "$R" >&3
    fi
}

choose() {
    local header="$1"
    shift
    local -a opts=("$@")
    local n=${#opts[@]} cur=0 i visible old off oldoff newoff
    if [ -n "$MENU_SELECTED" ]; then
        for ((i = 0; i < n; i++)); do
            [ "${opts[$i]}" = "$MENU_SELECTED" ] && cur=$i && break
        done
        MENU_SELECTED=""
    fi
    [ "$WIDGET_MODE" = "simple" ] || WIDGET_MODE=list
    visible=$((R_FOOT - R_LIST - 1))
    [ "$visible" -lt 3 ] && visible=3
    draw_page
    draw_options "$R_LIST" "$cur" "${opts[@]}"
    flush_input
    while true; do
        read_key
        if [ "$FOCUS" = explorer ]; then
            explorer_handle
            [ "$?" -eq 2 ] && return 2
            draw_sidebar
            draw_footer
            if [ "$FOCUS" = main ]; then
                off=$(option_offset "$cur" "$visible")
                draw_option_row "$((R_LIST + cur - off))" "$cur" "$cur" "${opts[$cur]}"
            fi
            continue
        fi
        case "$KEY" in
            UP)
                if [ "$cur" -gt 0 ]; then
                    old=$cur
                    off=$(option_offset "$old" "$visible")
                    cur=$((cur - 1))
                    newoff=$(option_offset "$cur" "$visible")
                    if [ "$off" -eq "$newoff" ]; then
                        draw_option_row "$((R_LIST + old - off))" "$old" "$cur" "${opts[$old]}"
                        draw_option_row "$((R_LIST + cur - newoff))" "$cur" "$cur" "${opts[$cur]}"
                    else
                        draw_options "$R_LIST" "$cur" "${opts[@]}"
                    fi
                fi
                ;;
            DOWN)
                if [ "$cur" -lt $((n - 1)) ]; then
                    old=$cur
                    off=$(option_offset "$old" "$visible")
                    cur=$((cur + 1))
                    newoff=$(option_offset "$cur" "$visible")
                    if [ "$off" -eq "$newoff" ]; then
                        draw_option_row "$((R_LIST + old - off))" "$old" "$cur" "${opts[$old]}"
                        draw_option_row "$((R_LIST + cur - newoff))" "$cur" "$cur" "${opts[$cur]}"
                    else
                        draw_options "$R_LIST" "$cur" "${opts[@]}"
                    fi
                fi
                ;;
            ENTER) MENU_RESULT="${opts[$cur]}"; return 0 ;;
            ESC)
                if [ "$CURRENT_NUMBER" -eq 1 ]; then
                    toggle_focus
                    draw_sidebar
                    draw_footer
                    off=$(option_offset "$cur" "$visible")
                    draw_option_row "$((R_LIST + cur - off))" "$cur" "$cur" "${opts[$cur]}"
                else
                    return 1
                fi
                ;;
            TAB)
                toggle_focus
                draw_sidebar
                draw_footer
                off=$(option_offset "$cur" "$visible")
                draw_option_row "$((R_LIST + cur - off))" "$cur" "$cur" "${opts[$cur]}"
                ;;
            CTRL_C) return 130 ;;
        esac
    done
}

draw_input() {
    local label=$1 value=$2 placeholder=$3 mask=${4:-0}
    local shown="$value"
    [ "$mask" = 1 ] && shown=$(printf '%*s' "${#value}" "" | tr ' ' '*')
    printf '\033[%d;%dH%*s' "$R_LIST" "$MAIN_X" "$CONTENT_W" "" >&3
    printf '\033[%d;%dH%s%s%s  ' "$R_LIST" "$MAIN_X" "$B$C" "$label" "$R" >&3
    if [ -z "$value" ]; then
        printf '%s%s%s' "$G" "$placeholder" "$R" >&3
    else
        printf '%s' "$shown" >&3
    fi
    [ "$FOCUS" = explorer ] || printf '\033[7m \033[0m' >&3
}

ask_input() {
    local label=$1 placeholder=$2 value="${3:-}"
    local buf="$value"
    WIDGET_MODE=form
    draw_page
    draw_input "$label" "$buf" "$placeholder"
    flush_input
    while true; do
        read_key
        if [ "$FOCUS" = explorer ]; then
            explorer_handle
            [ "$?" -eq 2 ] && return 2
            draw_sidebar
            draw_footer
            draw_input "$label" "$buf" "$placeholder"
            continue
        fi
        case "$KEY" in
            ENTER) INPUT_RESULT="$buf"; return 0 ;;
            ESC) return 1 ;;
            TAB) toggle_focus; draw_sidebar; draw_footer; draw_input "$label" "$buf" "$placeholder" ;;
            CTRL_C) return 130 ;;
            BACKSPACE) buf="${buf%?}" ;;
            CHAR) buf+="$CHAR" ;;
        esac
        if [ -n "$ERROR" ]; then
            ERROR=""
            draw_page
        fi
        draw_input "$label" "$buf" "$placeholder"
    done
}

ask_password() {
    local label=$1 placeholder="${2:-At least 6 characters}"
    local buf=""
    WIDGET_MODE=form
    draw_page
    draw_input "$label" "$buf" "$placeholder" 1
    flush_input
    while true; do
        read_key
        if [ "$FOCUS" = explorer ]; then
            explorer_handle
            [ "$?" -eq 2 ] && return 2
            draw_sidebar
            draw_footer
            draw_input "$label" "$buf" "$placeholder" 1
            continue
        fi
        case "$KEY" in
            ENTER) INPUT_RESULT="$buf"; return 0 ;;
            ESC) return 1 ;;
            TAB) toggle_focus; draw_sidebar; draw_footer; draw_input "$label" "$buf" "$placeholder" 1 ;;
            CTRL_C) return 130 ;;
            BACKSPACE) buf="${buf%?}" ;;
            CHAR) buf+="$CHAR" ;;
        esac
        if [ -n "$ERROR" ]; then
            ERROR=""
            draw_page
        fi
        draw_input "$label" "$buf" "$placeholder" 1
    done
}

input() {
    ask_input "$1" "$2" "${3:-}"
}

password_input() {
    ask_password "$1"
}

draw_search_line() {
    printf '\033[%d;%dH%*s' "$R_LIST" "$MAIN_X" "$CONTENT_W" "" >&3
    printf '\033[%d;%dH%sSearch%s  %s%s' "$R_LIST" "$MAIN_X" "$B$C" "$R" "$SQ" >&3
    [ "$FOCUS" = explorer ] || printf '\033[7m \033[0m' >&3
}

search_build() {
    SRESULTS=()
    local tz priority
    priority=${timezone:-$DEFAULT_TZ}
    if [ -n "$priority" ] && { [ -z "$SQ" ] || [[ "${priority,,}" == *"${SQ,,}"* ]]; }; then
        SRESULTS+=("$priority")
    fi
    for tz in "${TZ_ALL[@]}"; do
        [ "$tz" = "$priority" ] && continue
        if [ -z "$SQ" ] || [[ "${tz,,}" == *"${SQ,,}"* ]]; then
            SRESULTS+=("$tz")
        fi
    done
    [ "$SCUR" -ge "${#SRESULTS[@]}" ] && SCUR=0
}

search_refresh() {
    search_build
    draw_search_line
    draw_options "$((R_LIST + 2))" "$SCUR" "${SRESULTS[@]}"
}

search_select() {
    SQ=""
    SCUR=0
    local visible old off oldoff newoff
    WIDGET_MODE=search
    visible=$((R_FOOT - (R_LIST + 2) - 1))
    [ "$visible" -lt 3 ] && visible=3
    draw_page
    search_refresh
    flush_input
    while true; do
        read_key
        if [ "$FOCUS" = explorer ]; then
            explorer_handle
            [ "$?" -eq 2 ] && return 2
            draw_sidebar
            draw_footer
            if [ "$FOCUS" = main ]; then
                draw_search_line
                off=$(option_offset "$SCUR" "$visible")
                draw_option_row "$((R_LIST + 2 + SCUR - off))" "$SCUR" "$SCUR" "${SRESULTS[$SCUR]:-}"
            fi
            continue
        fi
        case "$KEY" in
            CHAR) SQ+="$CHAR"; SCUR=0; search_refresh ;;
            BACKSPACE) SQ="${SQ%?}"; SCUR=0; search_refresh ;;
            UP)
                if [ "$SCUR" -gt 0 ]; then
                    old=$SCUR
                    off=$(option_offset "$old" "$visible")
                    SCUR=$((SCUR - 1))
                    newoff=$(option_offset "$SCUR" "$visible")
                    if [ "$off" -eq "$newoff" ]; then
                        draw_option_row "$((R_LIST + 2 + old - off))" "$old" "$SCUR" "${SRESULTS[$old]}"
                        draw_option_row "$((R_LIST + 2 + SCUR - newoff))" "$SCUR" "$SCUR" "${SRESULTS[$SCUR]}"
                    else
                        draw_options "$((R_LIST + 2))" "$SCUR" "${SRESULTS[@]}"
                    fi
                fi
                ;;
            DOWN)
                if [ "$SCUR" -lt $((${#SRESULTS[@]} - 1)) ]; then
                    old=$SCUR
                    off=$(option_offset "$old" "$visible")
                    SCUR=$((SCUR + 1))
                    newoff=$(option_offset "$SCUR" "$visible")
                    if [ "$off" -eq "$newoff" ]; then
                        draw_option_row "$((R_LIST + 2 + old - off))" "$old" "$SCUR" "${SRESULTS[$old]}"
                        draw_option_row "$((R_LIST + 2 + SCUR - newoff))" "$SCUR" "$SCUR" "${SRESULTS[$SCUR]}"
                    else
                        draw_options "$((R_LIST + 2))" "$SCUR" "${SRESULTS[@]}"
                    fi
                fi
                ;;
            ENTER)
                if [ ${#SRESULTS[@]} -gt 0 ]; then
                    SEARCH_RESULT="${SRESULTS[$SCUR]}"
                    return 0
                fi
                ;;
            ESC) return 1 ;;
            TAB)
                toggle_focus
                draw_sidebar
                draw_footer
                draw_search_line
                off=$(option_offset "$SCUR" "$visible")
                draw_option_row "$((R_LIST + 2 + SCUR - off))" "$SCUR" "$SCUR" "${SRESULTS[$SCUR]:-}"
                ;;
            CTRL_C) return 130 ;;
        esac
    done
}

language_form() {
    section 1 "Language" "Choose the language for the installed system."
    keys explorer
    local choice
    MENU_SELECTED="$language_label"
    choose "" \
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
        "Turkish"
    case $? in
        130) FORM_RESULT=2; return ;;
        2) FORM_RESULT=3; return ;;
        0) ;;
        *) FORM_RESULT=1; return ;;
    esac
    choice="$MENU_RESULT"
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

is_live() {
    [ -d /run/archiso ]
}

net_cmd() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    else
        sudo -n "$@"
    fi
}

network_check() {
    local state iface
    state=$(net_cmd nmcli -t -f STATE general 2>/dev/null | head -1)
    case "$state" in
        connected*) NETWORK_OK=1 ;;
        *) NETWORK_OK=0; NETWORK_INTERNET=0; NETWORK_IFACE=""; return 1 ;;
    esac
    iface=$(net_cmd nmcli -t -f DEVICE,STATE,CONNECTION device status 2>/dev/null |
        awk -F: '$2=="connected" && $1!="lo" {print $1; exit}')
    NETWORK_IFACE="${iface:-connected}"
    if curl -fsSL --max-time 8 -o /dev/null https://archlinux.org 2>/dev/null; then
        NETWORK_INTERNET=1
    else
        NETWORK_INTERNET=0
    fi
    return 0
}

wifi_scan() {
    net_cmd rfkill unblock wifi >/dev/null 2>&1 || true
    net_cmd nmcli device wifi rescan >/dev/null 2>&1 || true
    sleep 1
    WIFI_LIST=()
    mapfile -t WIFI_LIST < <(net_cmd nmcli -t -f SSID device wifi list 2>/dev/null |
        sed 's/\\:/:/g' | awk 'NF && $0!="--" && !seen[$0]++')
}

wifi_connect() {
    local ssid="$1" pass="$2" out
    if ! is_live; then
        ERROR="Preview mode: network changes are disabled."
        return 1
    fi
    if [ -n "$pass" ]; then
        out=$(net_cmd nmcli device wifi connect "$ssid" password "$pass" 2>&1 | tr '\n' ' ')
    else
        out=$(net_cmd nmcli device wifi connect "$ssid" 2>&1 | tr '\n' ' ')
    fi
    if [ $? -ne 0 ]; then
        ERROR="${out:-Could not connect to $ssid}"
        return 1
    fi
    sleep 1
    if network_check; then
        return 0
    fi
    ERROR="Could not establish a connection to $ssid."
    return 1
}

wifi_form() {
    section 2 "Wi-Fi" "Choose a network to join."
    keys back
    local choice ssid pass sec
    while true; do
        wifi_scan
        ERROR=""
        local -a opts=()
        [ ${#WIFI_LIST[@]} -gt 0 ] && opts+=("${WIFI_LIST[@]}")
        opts+=("Rescan" "Join hidden network")
        [ ${#WIFI_LIST[@]} -eq 0 ] && ERROR="No Wi-Fi networks found. Try rescanning."
        choose "" "${opts[@]}"
        case $? in
            130) FORM_RESULT=2; return ;;
            2) FORM_RESULT=3; return ;;
            1) return 1 ;;
        esac
        choice="$MENU_RESULT"
        case "$choice" in
            Rescan) continue ;;
            "Join hidden network")
                ask_input "Network name" "SSID" ""
                case $? in
                    130) FORM_RESULT=2; return ;;
                    2) FORM_RESULT=3; return ;;
                    1) return 1 ;;
                esac
                ssid="$INPUT_RESULT"
                if [ -z "$ssid" ]; then
                    ERROR="Enter a network name."
                    continue
                fi
                ask_password "Wi-Fi password" "Password"
                case $? in
                    130) FORM_RESULT=2; return ;;
                    2) FORM_RESULT=3; return ;;
                    1) return 1 ;;
                esac
                pass="$INPUT_RESULT"
                if wifi_connect "$ssid" "$pass"; then
                    return 0
                fi
                continue
                ;;
            *) ssid="$choice" ;;
        esac

        sec=$(net_cmd nmcli -t -f SSID,SECURITY device wifi list 2>/dev/null |
            sed 's/\\:/:/g' | awk -F: -v s="$ssid" '$1==s {print $2; exit}')
        pass=""
        if [[ "$sec" == *802.1X* ]]; then
            ERROR="Enterprise Wi-Fi is not supported by this installer."
            continue
        fi
        if [[ "$sec" == *WPA* || "$sec" == *WEP* ]]; then
            ask_password "Wi-Fi password" "Password"
            case $? in
                130) FORM_RESULT=2; return ;;
                2) FORM_RESULT=3; return ;;
                1) return 1 ;;
            esac
            pass="$INPUT_RESULT"
        fi
        if wifi_connect "$ssid" "$pass"; then
            return 0
        fi
    done
}

network_form() {
    section 2 "Network" "Connect to the internet to install packages."
    keys back
    network_check
    local choice
    while true; do
        local -a opts=()
        [ "$NETWORK_OK" = 1 ] && opts+=("Continue")
        opts+=("Wi-Fi")
        choose "" "${opts[@]}"
        case $? in
            130) FORM_RESULT=2; return ;;
            2) FORM_RESULT=3; return ;;
            1) FORM_RESULT=1; return ;;
        esac
        choice="$MENU_RESULT"
        case "$choice" in
            Continue)
                if network_check; then
                    FORM_RESULT=0
                    return
                fi
                ERROR="No network connection. Choose Wi-Fi or plug in Ethernet."
                ;;
            Wi-Fi)
                ERROR=""
                wifi_form
                case "$FORM_RESULT" in
                    2|3) return ;;
                esac
                network_check
                if [ "$NETWORK_OK" != 1 ]; then
                    ERROR="Still offline. Check the cable or join Wi-Fi."
                fi
                ;;
        esac
        CURRENT_NUMBER=2
        CURRENT_TITLE="Network"
        CURRENT_HINT="Connect to the internet to install packages."
        NO_SUMMARY=0
    done
}

timezone_form() {
    section 3 "Timezone" "Type to search, or accept the current zone."
    keys back select search
    local choice
    search_select
    case $? in
        130) FORM_RESULT=2; return ;;
        2) FORM_RESULT=3; return ;;
        0) ;;
        *) FORM_RESULT=1; return ;;
    esac
    choice="$SEARCH_RESULT"
    timezone="$choice"
    timezone_label="$choice"
    FORM_RESULT=0
}

keyboard_form() {
    section 4 "Keyboard" "Used by the console and the Hyprland session."
    keys back
    local choice
    MENU_SELECTED="$keyboard_label"
    choose "" \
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
        "Turkish"
    case $? in
        130) FORM_RESULT=2; return ;;
        2) FORM_RESULT=3; return ;;
        0) ;;
        *) FORM_RESULT=1; return ;;
    esac
    choice="$MENU_RESULT"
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

disk_manual_layout() {
    local part_choice rc esp_bytes root_bytes
    section 5 "Custom layout" "cfdisk opens full-screen. Create EFI and root partitions."
    keys back
    choose "" "Open cfdisk" "Cancel"
    rc=$?
    case $rc in
        130) return 130 ;;
        2) return 2 ;;
        1) return 1 ;;
    esac
    [ "$MENU_RESULT" = "Open cfdisk" ] || return 1

    printf '\033[?25h' >&3
    tput cnorm 2>/dev/null || true
    clear
    if [ "$(id -u)" -eq 0 ]; then
        cfdisk "$disk"
    else
        sudo -n cfdisk "$disk"
    fi
    clear
    printf '\033[?25l' >&3
    flush_input

    local -a parts=()
    mapfile -t parts < <(lsblk -lnpo NAME,TYPE,SIZE,FSTYPE "$disk" 2>/dev/null |
        awk '$2=="part"{fs=($4==""?"-":$4); print $1" "$3" "fs}')
    if [ ${#parts[@]} -lt 2 ]; then
        ERROR="Create at least an EFI partition and a root partition with cfdisk."
        return 1
    fi

    while true; do
        section 5 "EFI partition" "Select the EFI system partition."
        keys back
        choose "" "${parts[@]}"
        rc=$?
        case $rc in 130) return 130 ;; 2) return 2 ;; 1) return 1 ;; esac
        DISK_ESP_PART="${MENU_RESULT%% *}"
        esp_bytes=$(lsblk -bno SIZE "$DISK_ESP_PART" 2>/dev/null || echo 0)
        if [ "$esp_bytes" -ge $((256 * 1024 * 1024)) ]; then
            break
        fi
        ERROR="The EFI partition must be at least 256 MiB."
    done

    while true; do
        section 5 "Root partition" "Select the root filesystem partition."
        keys back
        local -a root_opts=()
        for part_choice in "${parts[@]}"; do
            [ "${part_choice%% *}" = "$DISK_ESP_PART" ] && continue
            root_opts+=("$part_choice")
        done
        choose "" "${root_opts[@]}"
        rc=$?
        case $rc in 130) return 130 ;; 2) return 2 ;; 1) return 1 ;; esac
        DISK_ROOT_PART="${MENU_RESULT%% *}"
        root_bytes=$(lsblk -bno SIZE "$DISK_ROOT_PART" 2>/dev/null || echo 0)
        if [ "$root_bytes" -ge $((4096 * 1024 * 1024)) ]; then
            break
        fi
        ERROR="The root partition must be at least 4 GiB."
    done

    section 5 "Swap partition" "Optional swap partition."
    keys back
    local -a swap_opts=("None")
    for part_choice in "${parts[@]}"; do
        [ "${part_choice%% *}" = "$DISK_ESP_PART" ] && continue
        [ "${part_choice%% *}" = "$DISK_ROOT_PART" ] && continue
        swap_opts+=("$part_choice")
    done
    choose "" "${swap_opts[@]}"
    rc=$?
    case $rc in 130) return 130 ;; 2) return 2 ;; 1) return 1 ;; esac
    if [ "$MENU_RESULT" = "None" ]; then
        DISK_SWAP_PART=""
    else
        DISK_SWAP_PART="${MENU_RESULT%% *}"
    fi

    section 5 "Home partition" "Optional separate /home partition."
    keys back
    local -a home_opts=("None")
    for part_choice in "${parts[@]}"; do
        [ "${part_choice%% *}" = "$DISK_ESP_PART" ] && continue
        [ "${part_choice%% *}" = "$DISK_ROOT_PART" ] && continue
        [ -n "$DISK_SWAP_PART" ] && [ "${part_choice%% *}" = "$DISK_SWAP_PART" ] && continue
        home_opts+=("$part_choice")
    done
    choose "" "${home_opts[@]}"
    rc=$?
    case $rc in 130) return 130 ;; 2) return 2 ;; 1) return 1 ;; esac
    if [ "$MENU_RESULT" = "None" ]; then
        DISK_HOME_PART=""
    else
        DISK_HOME_PART="${MENU_RESULT%% *}"
    fi

    section 5 "Root filesystem" "Choose the filesystem for /."
    keys back
    MENU_SELECTED="$DISK_FS"
    choose "" "ext4" "btrfs" "xfs"
    rc=$?
    case $rc in 130) return 130 ;; 2) return 2 ;; 1) return 1 ;; esac
    DISK_FS="$MENU_RESULT"

    section 5 "Encryption" "Encrypt the root partition with LUKS."
    keys back
    choose "" "No encryption" "LUKS (root)"
    rc=$?
    case $rc in 130) return 130 ;; 2) return 2 ;; 1) return 1 ;; esac
    if [ "$MENU_RESULT" = "LUKS (root)" ]; then
        local pass confirm
        while true; do
            section 5 "Encryption" "Set the disk encryption passphrase."
            keys back confirm form
            ask_password "Encryption password" "Passphrase"
            rc=$?
            case $rc in 130) return 130 ;; 2) return 2 ;; 1) return 1 ;; esac
            pass="$INPUT_RESULT"
            ask_password "Confirm password" "Passphrase"
            rc=$?
            case $rc in 130) return 130 ;; 2) return 2 ;; 1) return 1 ;; esac
            confirm="$INPUT_RESULT"
            if [ ${#pass} -ge 8 ] && [ "$pass" = "$confirm" ]; then
                if printf '%s' "$pass" > "$LUKS_KEY" && chmod 600 "$LUKS_KEY"; then
                    pass=""
                    confirm=""
                    DISK_ENCRYPT=1
                    break
                fi
                ERROR="Could not write the encryption key."
            elif [ ${#pass} -lt 8 ]; then
                ERROR="The passphrase must have at least 8 characters."
            else
                ERROR="The passphrases do not match."
            fi
        done
    else
        DISK_ENCRYPT=0
        rm -f "$LUKS_KEY" 2>/dev/null || true
    fi
    return 0
}

disk_form() {
    section 5 "Target disk" "Everything on the selected disk will be erased."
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
    MENU_SELECTED="$disk_line"
    choose "" "${options[@]}"
    rc=$?
    case $rc in
        130) FORM_RESULT=2; return ;;
        2) FORM_RESULT=3; return ;;
        1) FORM_RESULT=1; return ;;
    esac
    choice="$MENU_RESULT"
    disk_line="$choice"
    disk=${choice%% *}

    while true; do
        section 5 "Disk layout" "Choose how to use $disk."
        keys back
        choose "" "Automatic (best effort)" "Custom layout (cfdisk)"
        rc=$?
        case $rc in
            130) FORM_RESULT=2; return ;;
            2) FORM_RESULT=3; return ;;
            1) FORM_RESULT=1; return ;;
        esac
        choice="$MENU_RESULT"
        case "$choice" in
            "Automatic (best effort)")
                DISK_MODE=auto
                DISK_ESP=1024
                DISK_FS=ext4
                DISK_SWAP=0
                DISK_ENCRYPT=0
                DISK_HOME=0
                DISK_HOME_SIZE=0
                DISK_ESP_PART=""
                DISK_ROOT_PART=""
                DISK_SWAP_PART=""
                DISK_HOME_PART=""
                rm -f "$LUKS_KEY" 2>/dev/null || true
                FORM_RESULT=0
                return
                ;;
            "Custom layout (cfdisk)")
                disk_manual_layout
                rc=$?
                case $rc in
                    130) FORM_RESULT=2; return ;;
                    2) FORM_RESULT=3; return ;;
                    1) continue ;;
                esac
                DISK_MODE=manual
                FORM_RESULT=0
                return
                ;;
        esac
    done
}

user_form() {
    section 6 "Account" "This user owns the installed desktop."
    keys back confirm form
    local value rc

    while true; do
        input "Username" "e.g. cyan" "$username"
        rc=$?
        case $rc in
            130) FORM_RESULT=2; return ;;
            2) FORM_RESULT=3; return ;;
            0) value="$INPUT_RESULT" ;;
            *) FORM_RESULT=1; return ;;
        esac
        if [ -z "$value" ]; then
            ERROR="A username is required."
            continue
        fi
        if [[ "$value" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
            username="$value"
            break
        fi
        ERROR="Use lowercase letters, numbers, underscores or dashes."
        username="$value"
    done

    input "Full name" "Optional" "$full_name"
    rc=$?
    case $rc in
        130) FORM_RESULT=2; return ;;
        2) FORM_RESULT=3; return ;;
        0) value="$INPUT_RESULT" ;;
        *) FORM_RESULT=1; return ;;
    esac
    full_name="$value"

    while true; do
        input "Hostname" "cyan1de" "$hostname_input"
        rc=$?
        case $rc in
            130) FORM_RESULT=2; return ;;
            2) FORM_RESULT=3; return ;;
            0) value="$INPUT_RESULT" ;;
            *) FORM_RESULT=1; return ;;
        esac
        hostname_input="$value"
        hostname=${value:-cyan1de}
        if [[ "$hostname" =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ ]]; then
            break
        fi
        ERROR="Hostname must start with a letter or number, and use only letters, numbers, dots and dashes."
    done

    while true; do
        local password password_confirm
        password_input "Password"
        rc=$?
        case $rc in
            130) FORM_RESULT=2; return ;;
            2) FORM_RESULT=3; return ;;
            0) password="$INPUT_RESULT" ;;
            *) FORM_RESULT=1; return ;;
        esac
        if [ ${#password} -lt 6 ]; then
            ERROR="Password must be at least 6 characters."
            continue
        fi
        password_input "Confirm password"
        rc=$?
        case $rc in
            130) FORM_RESULT=2; return ;;
            2) FORM_RESULT=3; return ;;
            0) password_confirm="$INPUT_RESULT" ;;
            *) FORM_RESULT=1; return ;;
        esac
        if [ "$password" != "$password_confirm" ]; then
            ERROR="Passwords do not match."
            continue
        fi
        password_hash=$(printf '%s' "$password" | openssl passwd -6 -stdin) ||
            fail "Could not hash the password."
        [ -n "$password_hash" ] || fail "Could not hash the password."
        break
    done

    ERROR=""
    FORM_RESULT=0
}

review_form() {
    section 7 "Review" "Check the choices before writing to disk."
    keys back
    local action
    CHOOSE_SELECTED=""
    choose "" "Install Cyan1de" "←  Back" "Cancel"
    case $? in
        130) FORM_RESULT=2; return ;;
        2) FORM_RESULT=3; return ;;
        0) ;;
        *) FORM_RESULT=1; return ;;
    esac
    action="$MENU_RESULT"
    case "$action" in
        "Install Cyan1de") FORM_RESULT=0 ;;
        "←  Back") FORM_RESULT=1 ;;
        *) FORM_RESULT=2 ;;
    esac
}

write_config() {
    python3 - "$CONFIG" "$locale" "$timezone" "$keyboard" "$disk" \
        "$DISK_MODE" "$DISK_ESP" "$DISK_FS" "$DISK_SWAP" "$DISK_ENCRYPT" \
        "$DISK_HOME" "$DISK_HOME_SIZE" \
        "$DISK_ESP_PART" "$DISK_ROOT_PART" "$DISK_SWAP_PART" "$DISK_HOME_PART" \
        "$username" "$full_name" "$hostname" "$password_hash" <<'PY'
import json
import sys

(path, locale, timezone, keyboard, disk, disk_mode, disk_esp, disk_fs,
 disk_swap, disk_encrypt, disk_home, disk_home_size, esp_part, root_part,
 swap_part, home_part, username, full_name, hostname, password_hash) = sys.argv[1:]

data = {
    "disk": {
        "device": disk,
        "mode": disk_mode,
        "espMiB": int(disk_esp),
        "rootFs": disk_fs,
        "swapMiB": int(disk_swap),
        "encrypt": bool(int(disk_encrypt)),
        "separateHome": bool(int(disk_home)),
        "homeMiB": int(disk_home_size),
        "esp": esp_part,
        "root": root_part,
        "swap": swap_part,
        "home": home_part,
    },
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

draw_log_box() {
    local -a lines=()
    local height=6
    mapfile -t lines < <(grep -E '^(STEP|LOG|ERROR) ' "$LOG" 2>/dev/null |
        tail -n "$height" | tr -d '\r' | sed -e 's/\x1b\[[0-9;]*[A-Za-z]//g')
    local w=$((CONTENT_W - 2))
    [ "$w" -gt 66 ] && w=66
    local edge fill content n i text prefix
    edge=$(bar "$w")
    fill=$(bar $((w - 6)))
    printf '\033[%d;%dH%s┌─ Log %s┐%s' "$R_LOG" "$MAIN_X" "$C" "$fill" "$R" >&3
    for ((i = 0; i < height; i++)); do
        text="${lines[$i]:-}"
        prefix=""
        if [ -n "$text" ]; then
            case "$text" in
                "STEP "*) prefix="» "; text=${text#STEP } ;;
                "LOG "*) prefix="  "; text=${text#LOG } ;;
                "ERROR "*) prefix="! "; text=${text#ERROR } ;;
            esac
        fi
        content=" $prefix$text"
        if [ ${#content} -gt "$w" ]; then
            content="${content:0:$((w - 3))}..."
        fi
        n=$((w - ${#content}))
        [ "$n" -lt 0 ] && n=0
        printf '\033[%d;%dH%s│%s%s%*s%s│%s' "$((R_LOG + i + 1))" "$MAIN_X" "$C" "$R" "$content" "$n" "" "$C" "$R" >&3
    done
    printf '\033[%d;%dH%s└%s┘%s' "$((R_LOG + height + 1))" "$MAIN_X" "$C" "$edge" "$R" >&3
}

draw_progress() {
    local pct=$1 label=$2
    local width=$((CONTENT_W - 22))
    [ "$width" -lt 16 ] && width=16
    local labelmax=$((CONTENT_W - width - 8))
    [ "$labelmax" -lt 8 ] && labelmax=8
    local filled=$((pct * width / 100))
    local empty=$((width - filled))
    local bar="" i
    for ((i = 0; i < filled; i++)); do bar+="█"; done
    for ((i = 0; i < empty; i++)); do bar+="░"; done
    [ ${#label} -gt "$labelmax" ] && label="${label:0:$((labelmax - 3))}..."
    printf '\033[%d;%dH%s%s%s%s%s  %3d%%  %s%s' "$R_PROG" "$MAIN_X" "$C" "$bar" "$G" "" "$R" "$pct" "$label" "$R" >&3
}

render_install() {
    local pct=$1 label=$2
    FOCUS=main
    TOP_RIGHT="Installing"
    CURRENT_NUMBER=7
    CURRENT_TITLE="Installing Cyan1de Linux"
    CURRENT_HINT="Writing the system to $disk."
    NO_SUMMARY=1
    ERROR=""
    layout
    clear_screen
    draw_topbar
    draw_sidebar
    printf '\033[%d;%dH%s%s%s' "$R_TITLE" "$MAIN_X" "$B$C" "$CURRENT_TITLE" "$R" >&3
    printf '\033[%d;%dH%s%s · %s · %s%s' "$R_HINT" "$MAIN_X" "$G" "$language_label" "$timezone" "$keyboard_label" "$R" >&3
    R_LOG=$((R_HINT + 2))
    draw_log_box
    R_PROG=$((R_LOG + 9))
    draw_progress "$pct" "$label"
}

install_system() {
    write_config || fail "Could not write the installer configuration."
    : >"$LOG"
    if [ "$(id -u)" -eq 0 ]; then
        "$BACKEND" --disk "$disk" --config "$CONFIG" >"$LOG" 2>&1 &
    else
        sudo -n "$BACKEND" --disk "$disk" --config "$CONFIG" >"$LOG" 2>&1 &
    fi
    local pid=$!
    local pct=0 label="Starting" value last="" last_second=""
    render_install "$pct" "$label"
    while kill -0 "$pid" 2>/dev/null; do
        value=$(grep '^PROGRESS ' "$LOG" 2>/dev/null | tail -n1 | awk '{print $2}')
        [ -n "$value" ] && pct="$value"
        value=$(grep '^STEP ' "$LOG" 2>/dev/null | tail -n1 | cut -d' ' -f2-)
        [ -n "$value" ] && label="$value"
        value=$(grep -E '^(STEP|LOG|ERROR) ' "$LOG" 2>/dev/null | tail -n 6 | tr -d '\r')
        value="$pct|$label|$value"
        if [ "$value" != "$last" ] && [ "$SECONDS" != "$last_second" ]; then
            render_install "$pct" "$label"
            last="$value"
            last_second="$SECONDS"
        fi
        sleep 0.25
    done
    wait "$pid"
    local status=$?
    printf '\033[?25h' >&3

    if [ "$status" -ne 0 ] || grep -q '^ERROR ' "$LOG" 2>/dev/null; then
        render_install "$pct" "Failed"
        printf '\033[%d;%dH%sInstallation failed.%s' "$((R_PROG + 2))" "$MAIN_X" "$RED" "$R" >&3
        local error
        error=$(grep '^ERROR ' "$LOG" 2>/dev/null | tail -n1 | cut -d' ' -f2-)
        [ -n "$error" ] && printf '\033[%d;%dH%s%s%s' "$((R_PROG + 3))" "$MAIN_X" "$RED" "$error" "$R" >&3
        printf '\033[%d;%dH%sSee %s for details.%s' "$((R_PROG + 4))" "$MAIN_X" "$G" "$LOG" "$R" >&3
        read -r -p "Press Enter to close..." _ 2>/dev/null || true
        exit 1
    fi

    FOCUS=main
    NO_SUMMARY=1
    CURRENT_NUMBER=7
    CURRENT_TITLE="Installation complete"
    CURRENT_HINT="Cyan1de Linux is installed on $disk. Reboot to start it."
    TOP_RIGHT="Complete"
    ERROR=""
    draw_page
    CHOOSE_SELECTED=""
    WIDGET_MODE=simple
    local action
    choose "" "Reboot" || exit 0
    action="$MENU_RESULT"
    [ "$action" = "Reboot" ] || exit 0
    if [ -d /run/archiso ]; then
        if [ "$(id -u)" -eq 0 ]; then
            systemctl reboot
        else
            sudo -n systemctl reboot
        fi
    else
        printf '\033[%d;%dH%sPreview mode: reboot skipped.%s' "$((R_LIST + 2))" "$MAIN_X" "$RED" "$R" >&3
        read -r -p "Press Enter to close..." _ 2>/dev/null || true
    fi
}

main() {
    local step=0
    while true; do
        if [ "$step" -eq "$REVIEW_STEP" ] && ! review_ready; then
            step=$(first_incomplete_step)
        fi
        case "$step" in
            0) language_form ;;
            1) network_form ;;
            2) timezone_form ;;
            3) keyboard_form ;;
            4) disk_form ;;
            5) user_form ;;
            6) review_form ;;
        esac
        case "$FORM_RESULT" in
            0)
                [ "$step" -eq "$REVIEW_STEP" ] && break
                step=$((step + 1))
                while [ "$step" -le 5 ] && step_done "$step"; do
                    step=$((step + 1))
                done
                ;;
            1)
                if [ "$step" -eq 0 ]; then
                    cancel
                else
                    step=$((step - 1))
                fi
                ;;
            3)
                FOCUS=main
                step=$JUMP_STEP
                ;;
            *) cancel ;;
        esac
    done
    install_system
}

mapfile -t TZ_ALL < <(timedatectl list-timezones 2>/dev/null)
if [ ${#TZ_ALL[@]} -eq 0 ]; then
    TZ_ALL=(UTC)
fi
DEFAULT_TZ=$(timedatectl show -p Timezone --value 2>/dev/null || true)
[ -n "$DEFAULT_TZ" ] || DEFAULT_TZ="UTC"

main
