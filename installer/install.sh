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
disk_cfg = data.get("disk", {}) or {}
if isinstance(disk_cfg, dict):
    part_mode = disk_cfg.get("mode", "auto")
    esp_mib = disk_cfg.get("espMiB", 1024)
    root_fs = disk_cfg.get("rootFs", "ext4")
    swap_mib = disk_cfg.get("swapMiB", 0)
    encrypt = "yes" if disk_cfg.get("encrypt", False) else "no"
    separate_home = "yes" if disk_cfg.get("separateHome", False) else "no"
    home_mib = disk_cfg.get("homeMiB", 0)
    esp_part = disk_cfg.get("esp", "")
    root_part = disk_cfg.get("root", "")
    swap_part = disk_cfg.get("swap", "")
    home_part = disk_cfg.get("home", "")
else:
    part_mode = "auto"
    esp_mib = 1024
    root_fs = "ext4"
    swap_mib = 0
    encrypt = "no"
    separate_home = "no"
    home_mib = 0
    esp_part = ""
    root_part = ""
    swap_part = ""
    home_part = ""

print("USERNAME=" + q(primary.get("username"), "cyan"))
print("FULLNAME=" + q(primary.get("fullName"), ""))
print("ADMIN=" + ("yes" if primary.get("admin", True) else "no"))
print("AUTOLOGIN=yes")
print("LOCALE=" + q(language.get("locale"), "en_US.UTF-8"))
print("TIMEZONE=" + q(language.get("timezone"), "UTC"))
print("KEYBOARD=" + q(language.get("keyboard"), "us"))
print("HOSTNAME=" + q(system.get("hostname"), "cyan1de"))
print("PART_MODE=" + q(part_mode, "auto"))
print("ESP_MIB=" + q(esp_mib, "1024"))
print("ROOT_FS=" + q(root_fs, "ext4"))
print("SWAP_MIB=" + q(swap_mib, "0"))
print("ENCRYPT=" + q(encrypt, "no"))
print("SEPARATE_HOME=" + q(separate_home, "no"))
print("HOME_MIB=" + q(home_mib, "0"))
print("ESP_PART=" + q(esp_part, ""))
print("ROOT_PART_CFG=" + q(root_part, ""))
print("SWAP_PART_CFG=" + q(swap_part, ""))
print("HOME_PART_CFG=" + q(home_part, ""))
print("PASSWORD_HASH=" + q(primary.get("passwordHash"), ""))
print("BOOT_DEFAULT=" + q(boot.get("defaultEntry"), "cyan1de-linux"))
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
BOOT_DEFAULT="${BOOT_DEFAULT%.conf}"
BOOT_DEFAULT="${BOOT_DEFAULT:-cyan1de-linux}"
[ -n "$HASH" ] || fail "no password hash supplied"
[ -e "/usr/share/zoneinfo/$TIMEZONE" ] || fail "unknown timezone: $TIMEZONE"
[[ "$LOCALE" =~ ^[A-Za-z_]+\.UTF-8$ ]] || fail "invalid locale: $LOCALE"
[[ "$HOSTNAME" =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ ]] || fail "invalid hostname: $HOSTNAME"

case "$PART_MODE" in auto|manual) ;; *) fail "invalid partitioning mode: $PART_MODE" ;; esac
case "$ROOT_FS" in ext4|btrfs|xfs) ;; *) fail "invalid root filesystem: $ROOT_FS" ;; esac
case "$ENCRYPT" in yes|no) ;; *) fail "invalid encryption setting" ;; esac
LUKS_KEY="/tmp/cyan1de-luks.key"

if [ "$PART_MODE" = auto ]; then
    ESP_MIB=1024
    ROOT_FS=ext4
    SWAP_MIB=0
    ENCRYPT=no
    SEPARATE_HOME=no
    HOME_MIB=0
else
    [ -n "$ESP_PART" ] || fail "no EFI partition selected"
    [ -n "$ROOT_PART_CFG" ] || fail "no root partition selected"
    [ -b "$ESP_PART" ] || fail "not a block device: $ESP_PART"
    [ -b "$ROOT_PART_CFG" ] || fail "not a block device: $ROOT_PART_CFG"
    case "$ESP_PART" in "$DISK"*) ;; *) fail "EFI partition is not on $DISK" ;; esac
    case "$ROOT_PART_CFG" in "$DISK"*) ;; *) fail "root partition is not on $DISK" ;; esac
    [ "$ESP_PART" != "$ROOT_PART_CFG" ] || fail "EFI and root partitions must differ"
    if [ -n "$SWAP_PART_CFG" ]; then
        [ -b "$SWAP_PART_CFG" ] || fail "not a block device: $SWAP_PART_CFG"
        case "$SWAP_PART_CFG" in "$DISK"*) ;; *) fail "swap partition is not on $DISK" ;; esac
        [ "$SWAP_PART_CFG" != "$ESP_PART" ] &&
            [ "$SWAP_PART_CFG" != "$ROOT_PART_CFG" ] ||
            fail "swap partition overlaps another selection"
    fi
    if [ -n "$HOME_PART_CFG" ]; then
        [ -b "$HOME_PART_CFG" ] || fail "not a block device: $HOME_PART_CFG"
        case "$HOME_PART_CFG" in "$DISK"*) ;; *) fail "/home partition is not on $DISK" ;; esac
        [ "$HOME_PART_CFG" != "$ESP_PART" ] &&
            [ "$HOME_PART_CFG" != "$ROOT_PART_CFG" ] &&
            { [ -z "$SWAP_PART_CFG" ] || [ "$HOME_PART_CFG" != "$SWAP_PART_CFG" ]; } ||
            fail "/home partition overlaps another selection"
    fi
    ESP_BYTES=$(lsblk -bno SIZE "$ESP_PART" 2>/dev/null || echo 0)
    ROOT_BYTES=$(lsblk -bno SIZE "$ROOT_PART_CFG" 2>/dev/null || echo 0)
    [ "$ESP_BYTES" -ge $((256 * 1024 * 1024)) ] || fail "EFI partition must be at least 256 MiB"
    [ "$ROOT_BYTES" -ge $((4096 * 1024 * 1024)) ] || fail "root partition must be at least 4 GiB"
    if [ "$ENCRYPT" = yes ]; then
        [ -f "$LUKS_KEY" ] || fail "disk encryption passphrase is missing"
    fi
fi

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

if [ "$PART_MODE" = auto ]; then
    DISK_MIB=$(( $(lsblk -b -dn -o SIZE "$DISK" 2>/dev/null || echo 0) / 1048576 ))
    [ "$DISK_MIB" -ge 6144 ] || fail "the selected disk is too small"
    ROOT_MIB=$((DISK_MIB - ESP_MIB - SWAP_MIB - HOME_MIB))
    [ "$ROOT_MIB" -ge 4096 ] || fail "not enough space left for the root filesystem"

    step "Partitioning $DISK"
    log "parted -s $DISK mklabel gpt (esp=${ESP_MIB}MiB root=${ROOT_FS} swap=${SWAP_MIB}MiB home=${HOME_MIB}MiB)"
    parted -s "$DISK" mklabel gpt
    START=1
    ESP_END=$((START + ESP_MIB))
    parted -s "$DISK" mkpart ESP fat32 ${START}MiB ${ESP_END}MiB set 1 esp on
    INDEX=1
    if [ "$SWAP_MIB" -gt 0 ]; then
        INDEX=$((INDEX + 1))
        SWAP_START=$ESP_END
        SWAP_END=$((SWAP_START + SWAP_MIB))
        parted -s "$DISK" mkpart SWAP linux-swap ${SWAP_START}MiB ${SWAP_END}MiB
        START=$SWAP_END
    fi
    if [ "$SEPARATE_HOME" = yes ]; then
        ROOT_END=$((DISK_MIB - HOME_MIB))
        INDEX=$((INDEX + 1))
        parted -s "$DISK" mkpart ROOT ext4 ${START}MiB ${ROOT_END}MiB
        INDEX=$((INDEX + 1))
        parted -s "$DISK" mkpart HOME ext4 ${ROOT_END}MiB 100%
    else
        INDEX=$((INDEX + 1))
        parted -s "$DISK" mkpart ROOT ext4 ${START}MiB 100%
    fi
    partprobe "$DISK" 2>/dev/null || true
    udevadm settle

    mapfile -t PARTS < <(lsblk -lnpo NAME,TYPE "$DISK" | awk '$2=="part"{print $1}')
    ESP="${PARTS[0]}"
    IDX=1
    SWAP_PART=""
    if [ "$SWAP_MIB" -gt 0 ]; then
        SWAP_PART="${PARTS[1]}"
        IDX=2
    fi
    ROOT_PART="${PARTS[$IDX]}"
    IDX=$((IDX + 1))
    HOME_PART=""
    if [ "$SEPARATE_HOME" = yes ]; then
        HOME_PART="${PARTS[$IDX]}"
    fi
    [ -n "$ESP" ] || fail "could not create the EFI partition"
    [ -n "$ROOT_PART" ] || fail "could not create the root partition"
    if [ -n "$HOME_PART" ]; then
        [ -n "$HOME_PART" ] || fail "could not create the /home partition"
    fi
    log "EFI partition: $ESP"
    log "Root partition: $ROOT_PART"
    [ -n "$SWAP_PART" ] && log "Swap partition: $SWAP_PART"
    [ -n "$HOME_PART" ] && log "Home partition: $HOME_PART"
else
    ESP="$ESP_PART"
    ROOT_PART="$ROOT_PART_CFG"
    SWAP_PART="$SWAP_PART_CFG"
    HOME_PART="$HOME_PART_CFG"
    step "Using the custom partition layout"
    log "EFI partition: $ESP"
    log "Root partition: $ROOT_PART"
    [ -n "$SWAP_PART" ] && log "Swap partition: $SWAP_PART"
    [ -n "$HOME_PART" ] && log "Home partition: $HOME_PART"
fi
progress 8

step "Formatting the target"
log "mkfs.fat -F32 -n ESP $ESP"
mkfs.fat -F32 -n ESP "$ESP" >/dev/null
if [ -n "$SWAP_PART" ]; then
    log "mkswap $SWAP_PART"
    mkswap "$SWAP_PART" >/dev/null
    swapon "$SWAP_PART"
fi

ROOT_DEV="$ROOT_PART"
LUKS_UUID=""
if [ "$ENCRYPT" = yes ]; then
    step "Encrypting the root filesystem"
    log "cryptsetup luksFormat $ROOT_PART"
    cryptsetup luksFormat --batch-mode --type luks2 --key-file "$LUKS_KEY" "$ROOT_PART"
    cryptsetup luksOpen --key-file "$LUKS_KEY" "$ROOT_PART" cyan1de
    ROOT_DEV="/dev/mapper/cyan1de"
    LUKS_UUID=$(blkid -s UUID -o value "$ROOT_PART")
    [ -n "$LUKS_UUID" ] || fail "could not read the LUKS UUID"
fi

log "mkfs.$ROOT_FS -L cyan1de $ROOT_DEV"
case "$ROOT_FS" in
    ext4) mkfs.ext4 -F -L cyan1de "$ROOT_DEV" >/dev/null ;;
    btrfs) mkfs.btrfs -f -L cyan1de "$ROOT_DEV" >/dev/null ;;
    xfs) mkfs.xfs -f -L cyan1de "$ROOT_DEV" >/dev/null ;;
esac
if [ -n "$HOME_PART" ]; then
    log "mkfs.$ROOT_FS -L home $HOME_PART"
    case "$ROOT_FS" in
        ext4) mkfs.ext4 -F -L home "$HOME_PART" >/dev/null ;;
        btrfs) mkfs.btrfs -f -L home "$HOME_PART" >/dev/null ;;
        xfs) mkfs.xfs -f -L home "$HOME_PART" >/dev/null ;;
    esac
fi
progress 14

mkdir -p /mnt
mount "$ROOT_DEV" /mnt
mkdir -p /mnt/boot
mount "$ESP" /mnt/boot
if [ -n "$HOME_PART" ]; then
    mkdir -p /mnt/home
    mount "$HOME_PART" /mnt/home
fi

if [ "$ENCRYPT" = yes ]; then
    BOOT_ROOT="root=/dev/mapper/cyan1de"
    CRYPT_OPT="cryptdevice=UUID=${LUKS_UUID}:cyan1de"
else
    ROOT_UUID=$(blkid -s UUID -o value "$ROOT_PART")
    [ -n "$ROOT_UUID" ] || fail "could not read the root filesystem UUID"
    BOOT_ROOT="root=UUID=${ROOT_UUID}"
    CRYPT_OPT=""
fi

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
install -Dm0644 /etc/cyan1de-release /mnt/etc/cyan1de-release
install -Dm0644 /etc/issue /mnt/etc/issue
install -Dm0644 /etc/pacman.d/mirrorlist /mnt/etc/pacman.d/mirrorlist
printf '\n  Welcome to Cyan1de Linux\n\n' > /mnt/etc/motd
install -Dm0644 /etc/fastfetch/config.jsonc /mnt/etc/fastfetch/config.jsonc
install -Dm0644 "$STAGE/fastfetch/logo.txt" /mnt/usr/share/cyan1de/fastfetch/logo.txt
install -Dm0755 /usr/local/lib/cyan1de/sysinfo.sh /mnt/usr/local/lib/cyan1de/sysinfo.sh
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

# Encryption initramfs hook
if [ "$ENCRYPT" = yes ]; then
    if ! grep -q '^HOOKS=.*encrypt' /etc/mkinitcpio.conf; then
        sed -i '/^HOOKS=/ s/\bfilesystems\b/encrypt filesystems/' /etc/mkinitcpio.conf
    fi
fi

# Kernel and initramfs
mkinitcpio -P

# systemd-boot
bootctl --esp-path=/boot install
cat > /boot/loader/loader.conf <<EOF
default ${BOOT_DEFAULT}.conf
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
options ${CRYPT_OPT} ${BOOT_ROOT} rw${BOOT_OPTIONS_EXTRA}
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
rm -rf /mnt/usr/share/cyan1de/config-snapshot \
       /mnt/usr/share/cyan1de/quickshell \
       /mnt/usr/share/cyan1de/installed-extras
rm -f /mnt/usr/share/cyan1de/packages.target
rm -f /mnt/usr/local/lib/cyan1de/sync-config.sh
rm -f /mnt/usr/local/lib/cyan1de/install.sh
rm -f /mnt/usr/local/lib/cyan1de/tui.sh
rm -f /tmp/cyan1de-install.json
rm -f "$LUKS_KEY"
rm -rf "/mnt/home/$USERNAME/.config/quickshell/installer"
rm -rf /mnt/etc/skel/.config/quickshell/installer
progress 90

step "Finishing up"
sync
umount -R /mnt 2>/dev/null || true
progress 100
printf 'DONE\n'
