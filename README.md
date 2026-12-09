# Cyan1de Linux

An Arch-based live desktop built from the [cyan1de](https://github.com/vxperson/cyan1de)
configuration. The desktop configuration is a git submodule at `desktop/`, so the
ISO can be pinned to a known-good config commit.

The live ISO boots straight into a custom terminal (TUI) installer on tty1.
The installer and its desktop launcher are live-only; they are removed from
the installed system. Installation is a netinstall: the target is built from
the Arch mirrors, then the Cyan1de desktop configuration is fetched.

## Build

Requirements: `archiso`, `squashfs-tools`, `libisoburn`, `mtools`, `dosfstools`.

```sh
git clone --recurse-submodules https://github.com/vxperson/cyan1de-linux
cd cyan1de-linux
./build.sh
```

The ISO is written to `out/cyan1de-linux-<version>-x86_64.iso` with a sha256
next to it in the build output. The live image is self-contained (including
the live desktop), but installation downloads the target packages from the
Arch mirrors and the desktop configuration from GitHub, so it needs internet.

## What is included

- Hyprland + Quickshell (topbar, launcher, emoji, notifications, OSD, settings,
  welcome, wallpaper, glass effects)
- NetworkManager, PipeWire, BlueZ, UPower, portals, polkit agent
- Default applications: Alacritty, Nautilus, Firefox, GNOME Text Editor, Loupe,
  Papers
- The cyan1de default theme, unified + wrap top bar, and the `eclipse` wallpaper
- `fastfetch` with the Cyan1de logo and branded OS name
- Custom terminal installer with language, network, timezone, keyboard, disk,
  account and review steps, plus a live package/command log
- Live user `live`, autologin on tty1, starts the terminal installer

## Installation

The installer is a netinstall:

1. Connect on the **Network** step (Ethernet is automatic, Wi-Fi is scanned
   and joined with `nmcli`).
2. Partition the selected disk. **Automatic (best effort)** uses GPT, a 1 GiB
   ESP and an ext4 root. **Custom layout** opens `cfdisk` to create the
   partitions, then lets you select the EFI, root, optional swap and optional
   `/home` partitions, choose ext4/btrfs/xfs for root, and enable LUKS root
   encryption.
3. `pacstrap` the target package set from the Arch mirrors.
4. Create the user, set locale/timezone/keyboard/hostname, enable
   NetworkManager and Bluetooth, enable tty1 autologin.
5. Install systemd-boot and the Cyan1de boot entry.
6. Fetch the latest desktop configuration from the
   [cyan1de repository](https://github.com/vxperson/cyan1de), then apply the
   distro-specific Settings/bootloader pages, top bar, lockscreen and idle
   overrides from this repository.
7. Reboot.

If GitHub is unreachable but the Arch mirrors work, the desktop configuration
falls back to the snapshot bundled on the ISO. The Arch package installation
itself always requires a working internet connection.

## Live ISO differences

- The Quickshell lockscreen is removed; `lock.sh` is a no-op and the lock keybind
  is bound to nothing.
- Idle locking is disabled by default.
- tty1 autologins and starts the terminal installer. After it exits, a shell
  remains available; run `start-hyprland` there for the live desktop. The
  installed system is a fresh netinstall, not a copy of this live session.
- Changes made in the live session are not persistent.
- The terminal installer and its top-bar launcher are removed after
  installation.

## Test in QEMU

```sh
sudo pacman -S qemu-desktop edk2-ovmf
./scripts/run-qemu.sh
```
