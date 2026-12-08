# Cyan1de Linux

An Arch-based live desktop built from the [cyan1de](https://github.com/lnxperson/cyan1de)
configuration. The desktop configuration is a git submodule at `desktop/`, so the
ISO can be pinned to a known-good config commit.

The live ISO includes a Calamares installer, launched from the **Install
Cyan1de** pill next to the workspace switcher. The installer and its launcher
are live-only; they are removed from the installed system.

## Build

Requirements: `archiso`, `squashfs-tools`, `libisoburn`, `mtools`, `dosfstools`.
The first build also compiles Calamares from the pinned recipe in
`installer/aur/calamares/`; `scripts/build-calamares.sh` installs the required
build dependencies with `sudo` if they are missing.

```sh
git clone --recurse-submodules https://github.com/lnxperson/cyan1de-linux
cd cyan1de-linux
./build.sh
```

The ISO is written to `out/cyan1de-linux-<version>-x86_64.iso` with a sha256
next to it in the build output. Building downloads packages from the Arch
repositories; the resulting image is fully offline.

## What is included

- Hyprland + Quickshell (topbar, launcher, emoji, notifications, OSD, settings,
  welcome, wallpaper, glass effects)
- NetworkManager, PipeWire, BlueZ, UPower, portals, polkit agent
- Default applications: Alacritty, Nautilus, Firefox, GNOME Text Editor, Loupe,
  Papers
- The cyan1de default theme, unified + wrap top bar, and the `eclipse` wallpaper
- `fastfetch` with the Cyan1de logo and branded OS name
- Calamares installer with a liquid-glass Quickshell launcher, custom
  Cyan1de branding and an animated install slideshow
- Live user `live`, autologin on tty1, `start-hyprland`

The installer pulls the latest desktop configuration from the
[cyan1de repository](https://github.com/lnxperson/cyan1de) during installation.
If the network is unavailable it falls back to the configuration bundled on
the ISO.

## Live ISO differences

- The Quickshell lockscreen is removed; `lock.sh` is a no-op and the lock keybind
  is bound to nothing.
- Idle locking is disabled by default.
- Changes made in the live session are not persistent.
- Calamares, its configuration and the Quickshell installer launcher are
  removed after installation.

## Test in QEMU

```sh
sudo pacman -S qemu-desktop edk2-ovmf
./scripts/run-qemu.sh
```
