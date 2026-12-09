#!/usr/bin/env bash
# Cyan1de Linux installer backend.
#
# Partitions the selected disk, installs a fresh Arch system from the network,
# creates the configured account, pulls the latest desktop config, regenerates
# the initramfs and installs systemd-boot. It is driven by the Cyan1de TUI and
# a generated JSON file.
#
# Output is line oriented so the UI can render it:
#   PROGRESS <0-100>
#   STEP <text>
#   LOG <text>
#   ERROR <text>
#   DONE
set -euo pipefail

DISK=""
CONFIG="${CYAN1DE_CONFIG:-}"
HASH=""

step() { printf 'STEP %s\n' "$*"; }
log() { printf 'LOG %s\n' "$*"; }
progress() { printf 'PROGRESS %s\n' "$*"; }
fail() { printf 'ERROR %s\n' "$*"; exit 1; }
trap 'printf "ERROR installation failed near line %s\n" "$LINENO"' ERR

while [ $# -gt 0 ]; do
    case "$1" in
        --disk) DISK="${2:-}"; shift 2 ;;
        --config) CONFIG="${2:-}"; shift 2 ;;
        *) shift ;;
    esac
done

[ "$(id -u)" -eq 0 ] || fail "the installer must run as root"
[ -n "$DISK" ] || fail "no target disk selected"
[ -b "$DISK" ] || fail "not a block device: $DISK"
[ -d /sys/firmware/efi ] || fail "systemd-boot requires UEFI; boot the live ISO in UEFI mode"
command -v rsync >/dev/null || fail "rsync is missing"
command -v genfstab >/dev/null || fail "arch-install-scripts is missing"
command -v parted >/dev/null || fail "parted is missing"
command -v pacstrap >/dev/null || fail "arch-install-scripts is missing"
PACKAGES="/usr/share/cyan1de/packages.target"
STAGE="/usr/share/cyan1de"
[ -f "$PACKAGES" ] || fail "target package list is missing"
curl -fsSL --max-time 15 -o /dev/null https://archlinux.org ||
    fail "no internet connection; use the Network section first"

# ---------------------------------------------------------------------------
# Distro settings
# ---------------------------------------------------------------------------
if [ ! -f "$CONFIG" ]; then
    fail "distro settings not found: $CONFIG"
fi

eval "$(python3 - "$CONFIG" <<'PY'
import json, shlex, sys

def q(value, default=""):
    if value is None or value == "":
        value = default
    return shlex.quote(str(value))

try:
    data = json.load(open(sys.argv[1], encoding="utf-8"))
except Exception:
    data = {}

language = data.get("language", {}) or {}
accounts = data.get("accounts", {}) or {}
primary = accounts.get("primary", {}) or {}
boot = data.get("bootloader", {}) or {}
system = data.get("system", {}) or {}

print("USERNAME=" + q(primary.get("username"), "cyan"))
print("FULLNAME=" + q(primary.get("fullName"), ""))
print("ADMIN=" + ("yes" if primary.get("admin", True) else "no"))
print("AUTOLOGIN=yes")
print("LOCALE=" + q(language.get("locale"), "en_US.UTF-8"))
print("TIMEZONE=" + q(language.get("timezone"), "UTC"))
print("KEYBOARD=" + q(language.get("keyboard"), "us"))
print("HOSTNAME=" + q(system.get("hostname"), "cyan1de"))
print("PASSWORD_HASH=" + q(primary.get("passwordHash"), ""))
print("BOOT_TIMEOUT=" + q(boot.get("timeout"), "3"))
print("BOOT_EDITOR=" + ("yes" if boot.get("editor", False) else "no"))
print("BOOT_CONSOLE=" + q(boot.get("consoleMode"), "auto"))
print("BOOT_AUTO_ENTRIES=" + ("yes" if boot.get("autoEntries", True) else "no"))
print("BOOT_AUTO_FIRMWARE=" + ("yes" if boot.get("autoFirmware", True) else "no"))
print("BOOT_QUIET=" + ("yes" if boot.get("quiet", False) else "no"))
PY
)"

[[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]*$ ]] || fail "invalid username: $USERNAME"
HASH="$PASSWORD_HASH"
[ -n "$HASH" ] || fail "no password hash supplied"
[ -e "/usr/share/zoneinfo/$TIMEZONE" ] || fail "unknown timezone: $TIMEZONE"
[[ "$LOCALE" =~ ^[A-Za-z_]+\.UTF-8$ ]] || fail "invalid locale: $LOCALE"
[[ "$HOSTNAME" =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ ]] || fail "invalid hostname: $HOSTNAME"

GROUPS="video,render,input,audio,storage,power"
[ "$ADMIN" = "yes" ] && GROUPS="wheel,$GROUPS"

if [ "$BOOT_QUIET" = "yes" ]; then
    BOOT_OPTIONS_EXTRA=" quiet"
else
    BOOT_OPTIONS_EXTRA=""
fi

# ---------------------------------------------------------------------------
# Safety checks and disk preparation
# ---------------------------------------------------------------------------
LIVE_SOURCE="$(findmnt -n -o SOURCE /run/archiso/bootmnt 2>/dev/null || true)"
LIVE_DISK=""
if [ -n "$LIVE_SOURCE" ]; then
    LIVE_DISK="$(lsblk -no PKNAME "$LIVE_SOURCE" 2>/dev/null | head -1 || true)"
fi
if [ -n "$LIVE_DISK" ] && [ "$(basename "$DISK")" = "$LIVE_DISK" ]; then
    fail "the selected disk is the live medium"
fi

for partition in $(lsblk -lnpo NAME "$DISK" | tail -n +2); do
    umount -R "$partition" 2>/dev/null || true
done
swapoff -a 2>/dev/null || true

step "Partitioning $DISK"
log "parted -s $DISK mklabel gpt mkpart ESP fat32 1MiB 1025MiB mkpart ROOT ext4 1025MiB 100%"
parted -s "$DISK" mklabel gpt \
    mkpart ESP fat32 1MiB 1025MiB set 1 esp on \
    mkpart ROOT ext4 1025MiB 100%
partprobe "$DISK" 2>/dev/null || true
udevadm settle
progress 8

ESP="$(lsblk -lnpo NAME,TYPE "$DISK" | awk '$2=="part"{print $1}' | sed -n '1p')"
ROOT="$(lsblk -lnpo NAME,TYPE "$DISK" | awk '$2=="part"{print $1}' | sed -n '2p')"
[ -n "$ESP" ] || fail "could not create the EFI partition"
[ -n "$ROOT" ] || fail "could not create the root partition"
log "EFI partition: $ESP"
log "Root partition: $ROOT"

step "Formatting $ESP and $ROOT"
log "mkfs.fat -F32 -n ESP $ESP"
log "mkfs.ext4 -F -L cyan1de $ROOT"
mkfs.fat -F32 -n ESP "$ESP" >/dev/null
mkfs.ext4 -F -L cyan1de "$ROOT" >/dev/null
progress 14

mkdir -p /mnt
mount "$ROOT" /mnt
mkdir -p /mnt/boot
mount "$ESP" /mnt/boot

ROOT_UUID="$(blkid -s UUID -o value "$ROOT")"
[ -n "$ROOT_UUID" ] || fail "could not read the root filesystem UUID"

# ---------------------------------------------------------------------------
# Install the target system from the network
# ---------------------------------------------------------------------------
step "Installing packages from the network"
progress 15
mapfile -t TARGET_PKGS < <(grep -vE '^[[:space:]]*(#|$)' "$PACKAGES")
[ ${#TARGET_PKGS[@]} -gt 0 ] || fail "target package list is empty"
log "pacstrap -K /mnt (${#TARGET_PKGS[@]} packages)"
if ! pacstrap -K /mnt "${TARGET_PKGS[@]}" 2>&1 |
    while IFS= read -r line; do log "$line"; done; then
    fail "could not install the base system"
fi
progress 50

step "Writing fstab"
log "genfstab -U /mnt > /mnt/etc/fstab"
genfstab -U /mnt > /mnt/etc/fstab

step "Installing Cyan1de branding"
install -Dm0644 /usr/lib/os-release /mnt/usr/lib/os-release
install -Dm0644 /etc/issue /mnt/etc/issue
install -Dm0644 /etc/pacman.d/mirrorlist /mnt/etc/pacman.d/mirrorlist
printf '\n  Welcome to Cyan1de Linux\n\n' > /mnt/etc/motd
install -Dm0644 /etc/fastfetch/config.jsonc /mnt/etc/fastfetch/config.jsonc
install -Dm0644 "$STAGE/fastfetch/logo.txt" /mnt/usr/share/cyan1de/fastfetch/logo.txt
install -d /mnt/etc/skel/Pictures
if [ -d /etc/skel/Pictures/Wallpapers ]; then
    rsync -a /etc/skel/Pictures/Wallpapers /mnt/etc/skel/Pictures/
fi

# Keep the network connection used during the install.
if [ -d /etc/NetworkManager/system-connections ]; then
    install -d /mnt/etc/NetworkManager/system-connections
    rsync -a /etc/NetworkManager/system-connections/ /mnt/etc/NetworkManager/system-connections/
fi

UCODE_LINES=""
if [ -f /mnt/boot/intel-ucode.img ]; then
    UCODE_LINES+="initrd /intel-ucode.img"$'\n'
fi
if [ -f /mnt/boot/amd-ucode.img ]; then
    UCODE_LINES+="initrd /amd-ucode.img"$'\n'
fi

# ---------------------------------------------------------------------------
# Accounts and home directory
# ---------------------------------------------------------------------------
step "Creating $USERNAME"
log "useradd -m -G $GROUPS -s /bin/bash $USERNAME"
for group in wheel video render input audio storage power; do
    groupadd -R /mnt -f "$group" 2>/dev/null || true
done
useradd -R /mnt -u 1000 -m -G "$GROUPS" -s /bin/bash -c "$FULLNAME" \
    -p "$HASH" "$USERNAME"
install -d -m0750 /mnt/etc/sudoers.d
printf '%%wheel ALL=(ALL:ALL) ALL\n' > /mnt/etc/sudoers.d/10-wheel
chmod 0440 /mnt/etc/sudoers.d/10-wheel
progress 60

# ---------------------------------------------------------------------------
# Target system configuration
# ---------------------------------------------------------------------------
step "Configuring the installed system"
if [ "$AUTOLOGIN" = "yes" ]; then
    install -d /mnt/etc/systemd/system/getty@tty1.service.d
    cat > /mnt/etc/systemd/system/getty@tty1.service.d/autologin.conf <<EOF
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --noreset --noclear --autologin $USERNAME - \${TERM}
EOF
fi

printf '# Managed by NetworkManager\n' > /mnt/etc/resolv.conf
printf '%s\n' "$HOSTNAME" > /mnt/etc/hostname
if [ ! -f /mnt/etc/hosts ]; then
    printf '127.0.0.1 localhost\n::1 localhost\n' > /mnt/etc/hosts
fi
if ! grep -qF " $HOSTNAME" /mnt/etc/hosts 2>/dev/null; then
    printf '127.0.1.1 %s\n' "$HOSTNAME" >> /mnt/etc/hosts
fi
step "Finalizing the system"
progress 70
log "arch-chroot /mnt (locale, timezone, keyboard, services, bootloader)"
arch-chroot /mnt /bin/bash -s <<CHROOT
set -euo pipefail

# Locale
if grep -q "^#${LOCALE} UTF-8" /etc/locale.gen; then
    sed -i "s/^#${LOCALE} UTF-8/${LOCALE} UTF-8/" /etc/locale.gen
elif ! grep -q "^${LOCALE} UTF-8" /etc/locale.gen; then
    printf '%s UTF-8\n' "${LOCALE}" >> /etc/locale.gen
fi
locale-gen
printf 'LANG=%s\n' "${LOCALE}" > /etc/locale.conf

# Time and keyboard
ln -sf "/usr/share/zoneinfo/${TIMEZONE}" /etc/localtime
hwclock --systohc 2>/dev/null || true
printf 'KEYMAP=%s\n' "${KEYBOARD}" > /etc/vconsole.conf
mkdir -p /etc/X11/xorg.conf.d
cat > /etc/X11/xorg.conf.d/00-keyboard.conf <<EOF
Section "InputClass"
    Identifier "system-keyboard"
    MatchIsKeyboard "on"
    Option "XkbLayout" "${KEYBOARD}"
EndSection
EOF

# Networking and services
printf '# Managed by NetworkManager\n' > /etc/resolv.conf
systemctl disable systemd-networkd.service systemd-networkd.socket systemd-resolved.service 2>/dev/null || true
systemctl enable NetworkManager.service bluetooth.service
systemctl enable systemd-timesyncd.service 2>/dev/null || true
systemctl set-default multi-user.target
systemd-machine-id-setup

# Kernel and initramfs
mkinitcpio -P

# systemd-boot
bootctl --esp-path=/boot install
cat > /boot/loader/loader.conf <<EOF
default cyan1de-linux.conf
timeout ${BOOT_TIMEOUT}
console-mode ${BOOT_CONSOLE}
editor ${BOOT_EDITOR}
auto-entries ${BOOT_AUTO_ENTRIES}
auto-firmware ${BOOT_AUTO_FIRMWARE}
EOF
mkdir -p /boot/loader/entries
cat > /boot/loader/entries/cyan1de-linux.conf <<EOF
title Cyan1de Linux
linux /vmlinuz-linux
${UCODE_LINES}initrd /initramfs-linux.img
options root=UUID=${ROOT_UUID} rw${BOOT_OPTIONS_EXTRA}
EOF
CHROOT

AUTOLOGIN_USER=""
[ "$AUTOLOGIN" = "yes" ] && AUTOLOGIN_USER="$USERNAME"

step "Pulling the latest Cyan1de configuration"
log "sync-config.sh /mnt $USERNAME"
progress 80
if ! /usr/local/lib/cyan1de/sync-config.sh /mnt "$USERNAME" "$AUTOLOGIN_USER" 2>&1 \
    | while IFS= read -r line; do log "$line"; done; then
    fail "could not install the desktop configuration"
fi

step "Cleaning installer files"
rm -f /mnt/etc/cyan1de/live-installer
rm -rf /mnt/usr/share/cyan1de/clean-config \
       /mnt/usr/share/cyan1de/overrides \
       /mnt/usr/share/cyan1de/full-config
rm -f /mnt/usr/share/cyan1de/logo.png
rm -f /mnt/usr/local/lib/cyan1de/sync-config.sh
rm -f /mnt/usr/local/lib/cyan1de/install.sh
rm -f /mnt/usr/local/lib/cyan1de/tui.sh
rm -f /tmp/cyan1de-install.json
rm -rf "/mnt/home/$USERNAME/.config/quickshell/installer"
rm -rf /mnt/etc/skel/.config/quickshell/installer
rm -f "/mnt/home/$USERNAME/.config/quickshell/topbar/components/InstallPill.qml"
rm -f /mnt/etc/skel/.config/quickshell/topbar/components/InstallPill.qml
progress 90

step "Finishing up"
sync
umount -R /mnt 2>/dev/null || true
progress 100
printf 'DONE\n'
