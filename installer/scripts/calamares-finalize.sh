#!/usr/bin/env bash
# Arch-specific finalization for Cyan1de Linux. Calamares handles the UI,
# partitioning and the user account; this script installs the kernel,
# initramfs, systemd-boot and removes everything that belongs only to the
# live ISO.
set -uo pipefail

ROOT="${1:?target root missing}"
USER_NAME="${2:?username missing}"
AUTOLOGIN="${3:-}"
FAILED=0

log() { printf 'cyan1de-finalize: %s\n' "$*"; }
warn() { printf 'cyan1de-finalize: %s\n' "$*" >&2; }

finish() {
    if [ "$FAILED" -ne 0 ]; then
        exit 1
    fi
    sync
}

trap finish EXIT

if [ ! -d "$ROOT/etc" ]; then
    log "target root is not usable: $ROOT"
    exit 1
fi

# --- Live-only cleanup -----------------------------------------------------
log "removing live-only installer pieces"
rm -f "$ROOT/etc/cyan1de/live-installer"
arch-chroot "$ROOT" userdel -r live >/dev/null 2>&1 || true
rm -rf "$ROOT/home/live"
rm -rf "$ROOT/home/$USER_NAME/.config/quickshell/installer-launcher"
rm -f "$ROOT/home/$USER_NAME/.config/quickshell/topbar/components/InstallPill.qml"
rm -rf "$ROOT/etc/skel/.config/quickshell/installer-launcher"
rm -f "$ROOT/etc/skel/.config/quickshell/topbar/components/InstallPill.qml"
rm -rf "$ROOT/usr/share/cyan1de/live-overrides"
rm -rf "$ROOT/opt/cyan1de-repo"
if grep -q '^\[cyan1de-local\]' "$ROOT/etc/pacman.conf" 2>/dev/null; then
    sed -i '/^\[cyan1de-local\]/,/^$/d' "$ROOT/etc/pacman.conf"
fi
rm -f "$ROOT/usr/local/lib/cyan1de/calamares-sync-config.sh"
rm -f "$ROOT/usr/local/lib/cyan1de/calamares-finalize.sh"

if [ -x "$ROOT/usr/bin/pacman" ]; then
    arch-chroot "$ROOT" pacman -Rns --noconfirm calamares >/dev/null 2>&1 || true
fi
rm -rf "$ROOT/etc/calamares" "$ROOT/usr/share/calamares" "$ROOT/usr/lib/calamares"
rm -f "$ROOT/usr/bin/calamares" "$ROOT/usr/share/applications/calamares.desktop"

# --- Account, locale and services -----------------------------------------
if [ -n "$AUTOLOGIN" ] && [ "$AUTOLOGIN" != '${gs[autoLoginUser]}' ]; then
    install -d "$ROOT/etc/systemd/system/getty@tty1.service.d"
    cat > "$ROOT/etc/systemd/system/getty@tty1.service.d/autologin.conf" <<AUTOLOGIN
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --noreset --noclear --autologin $AUTOLOGIN - \${TERM}
AUTOLOGIN
else
    rm -f "$ROOT/etc/systemd/system/getty@tty1.service.d/autologin.conf"
fi

rm -f "$ROOT/etc/mkinitcpio.conf.d/archiso.conf"
rm -f "$ROOT/etc/systemd/system/pacman-init.service" \
      "$ROOT/etc/systemd/system/etc-pacman.d-gnupg.mount" \
      "$ROOT/etc/systemd/system/choose-mirror.service" \
      "$ROOT/etc/systemd/system/livecd-alsa-unmuter.service" \
      "$ROOT/etc/systemd/system/livecd-talk.service"
rm -f "$ROOT/etc/systemd/system/multi-user.target.wants/pacman-init.service" \
      "$ROOT/etc/systemd/system/multi-user.target.wants/choose-mirror.service" \
      "$ROOT/etc/systemd/system/multi-user.target.wants/livecd-talk.service" \
      "$ROOT/etc/systemd/system/sound.target.wants/livecd-alsa-unmuter.service"
rm -f "$ROOT/etc/sudoers.d/10-live"
rm -f "$ROOT/etc/polkit-1/rules.d/49-live.rules"
printf '# Managed by NetworkManager\n' > "$ROOT/etc/resolv.conf"

if [ -f "$ROOT/etc/hostname" ]; then
    :
else
    printf 'cyan1de\n' > "$ROOT/etc/hostname"
fi

arch-chroot "$ROOT" systemctl set-default multi-user.target >/dev/null 2>&1 || true
arch-chroot "$ROOT" systemctl enable NetworkManager.service bluetooth.service \
    power-profiles-daemon.service >/dev/null 2>&1 || true
arch-chroot "$ROOT" systemd-machine-id-setup >/dev/null 2>&1 || true

LOCALE="$(sed -n 's/^LANG=//p' "$ROOT/etc/locale.conf" 2>/dev/null | tail -1)"
if [ -n "$LOCALE" ]; then
    arch-chroot "$ROOT" /bin/bash -c "
        grep -q '^${LOCALE} UTF-8' /etc/locale.gen || printf '%s UTF-8\n' '${LOCALE}' >> /etc/locale.gen
        locale-gen
    " >/dev/null 2>&1 || true
fi

# --- Kernel, initramfs and systemd-boot -----------------------------------
log "installing the kernel and initramfs"
KERNEL_SRC="$(find /run/archiso/bootmnt -path '*/arch/boot/x86_64/vmlinuz-linux' -print -quit 2>/dev/null || true)"
if [ -n "$KERNEL_SRC" ]; then
    install -Dm0644 "$KERNEL_SRC" "$ROOT/boot/vmlinuz-linux"
else
    warn "live kernel image not found"
    FAILED=1
fi

UCODE_SRC="$(find /run/archiso/bootmnt -name 'intel-ucode.img' -print -quit 2>/dev/null || true)"
[ -n "$UCODE_SRC" ] && install -Dm0644 "$UCODE_SRC" "$ROOT/boot/intel-ucode.img"

arch-chroot "$ROOT" mkinitcpio -P >/dev/null 2>&1 || {
    warn "mkinitcpio failed"
    FAILED=1
}

ROOT_SRC="$(findmnt -n -o SOURCE --target "$ROOT" 2>/dev/null | head -1)"
ROOT_UUID="$(blkid -s UUID -o value "$ROOT_SRC" 2>/dev/null || true)"

if [ -n "$ROOT_UUID" ]; then
    arch-chroot "$ROOT" bootctl --esp-path=/boot install >/dev/null 2>&1 || \
        arch-chroot "$ROOT" bootctl --path=/boot install >/dev/null 2>&1 || {
            warn "systemd-boot installation failed"
            FAILED=1
        }

    install -d "$ROOT/boot/loader/entries"
    cat > "$ROOT/boot/loader/loader.conf" <<LOADER
default cyan1de-linux.conf
timeout 3
console-mode auto
editor no
auto-entries yes
auto-firmware yes
LOADER
    cat > "$ROOT/boot/loader/entries/cyan1de-linux.conf" <<ENTRY
title Cyan1de Linux
linux /vmlinuz-linux
initrd /intel-ucode.img
initrd /initramfs-linux.img
options root=UUID=$ROOT_UUID rw
ENTRY
    # Drop the microcode line if the system does not ship it.
    if [ ! -f "$ROOT/boot/intel-ucode.img" ]; then
        sed -i '\|^initrd /intel-ucode.img$|d' \
            "$ROOT/boot/loader/entries/cyan1de-linux.conf"
    fi
else
    warn "could not determine the root filesystem UUID"
    FAILED=1
fi

# The build-time config snapshot and live-only installer assets are not
# needed on the installed system.
rm -rf "$ROOT/usr/share/cyan1de/clean-config"
rm -rf "$ROOT/usr/share/cyan1de/overrides"
rm -rf "$ROOT/usr/share/cyan1de/full-config"
rm -f "$ROOT/usr/share/cyan1de/logo.png"
rm -f "$ROOT/usr/local/lib/cyan1de/install.sh"

log "finalization complete"
