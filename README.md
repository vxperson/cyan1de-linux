# Cyan1de Linux

An Arch-based netinstall with a Hyprland and Quickshell desktop that is
already put together. The live ISO is a minimal text installer. The installed
system gets the full desktop from the [cyan1de](https://github.com/vxperson/cyan1de)
configuration, pinned as a submodule.

**Website:** <https://vxperson.github.io/cyan1de-linux/>
**Release:** <https://github.com/vxperson/cyan1de-linux/releases/tag/v1.0>

![The Cyan1de launcher over the eclipse wallpaper](website/assets/shots/launcher.png)

## Download

Version 1.0, 1.1 GB:

<https://github.com/vxperson/cyan1de-linux/releases/download/v1.0/cyan1de-linux-2026.12.10-x86_64.iso>

```
SHA-256  e61dad148a6605eb5f06c8cd521e198c9ff10db5b6f5382c13f6ca3c88843f91
```

```sh
sha256sum cyan1de-linux-2026.12.10-x86_64.iso
```

The ISO is not GPG-signed. UEFI only, systemd-boot, x86_64.

## Naming

- **Cyan1de Linux**: the distro, the ISO and the boot entry.
- **cyan1de**: the desktop configuration repository.
- **cyan1de-linux**: this repository, the ISO profile and the GitHub release.
- Runtime paths use one prefix: `/usr/share/cyan1de`, `/etc/cyan1de` and
  `~/.config/cyan1de`.
- The installed boot entry is `cyan1de-linux.conf`; `distro.json` stores the
  name without the extension.

## What it is

The live ISO boots to tty1 and starts a custom terminal installer. There is no
live desktop. The installer connects to the network, partitions a disk, runs
`pacstrap` against the Arch mirrors, installs the desktop configuration from
GitHub, and reboots into Hyprland.

The desktop configuration is a git submodule at `desktop/`, so the ISO can be
pinned to a known-good config commit. Distro-only pieces (settings pages,
bootloader page, bar overrides, lock screen, autostart) live in this repository
and are applied during installation.

## Installed system

- Hyprland on Wayland, Quickshell bar and popups
- Liquid glass drawn by Quickshell, or solid surfaces with one switch
- Settings for appearance, windows, effects, input, keybindings, monitors,
  notifications, autostart, programs, environment, rules and screen capturing
- Launcher with apps, files, calculator results, web search, clipboard history
  and an emoji picker
- Ten workspaces, a scratchpad and keyboard-driven window control
- Package store for pacman, AUR and Flatpak, with a terminal fallback for AUR
- Replay clips, screen recording and Discord rich presence
- NetworkManager, PipeWire, BlueZ, UPower, portals and a polkit agent
- Alacritty, Nautilus, Firefox, GNOME Text Editor, Loupe and Papers
- JetBrains Mono Nerd Font, the eclipse wallpaper and Cyan1de branding
- `fastfetch` with the Cyan1de logo and OS name

## Installer

The installer runs on tty1 and is removed from the installed system.

1. **Network.** Ethernet is automatic. Wi-Fi is scanned and joined with
   `nmcli`. Continue appears when the link is up.
2. **Disk.** Automatic best-effort partitioning, or a custom layout in
   `cfdisk`. Automatic uses GPT, a 1 GiB ESP and an ext4 root. Custom lets you
   pick the EFI, root, optional swap and optional `/home` partitions, choose
   ext4/btrfs/xfs for root, and enable LUKS on the root partition.
3. **Account.** Username, full name, hostname and password.
4. **Review.** Summary of every choice before anything is written.
5. **Install.** `pacstrap`, target configuration, user, services, bootloader.
6. **Reboot.** systemd-boot, tty1 autologin, Hyprland.

If GitHub is unreachable but the Arch mirrors work, the desktop configuration
falls back to the snapshot on the ISO. Installing Arch packages always needs a
working internet connection.

## Build

Requirements: `archiso`, `squashfs-tools`, `libisoburn`, `mtools`,
`dosfstools`.

```sh
git clone --recurse-submodules https://github.com/vxperson/cyan1de-linux
cd cyan1de-linux
./build.sh
```

The ISO is written to `out/cyan1de-linux-<version>-x86_64.iso`, with a
`sha256` file next to it. `scripts/stage.sh` copies the installer, the config snapshot and the
distro payload into the live profile before the ISO is built.

## Project layout

| Path | Contents |
| --- | --- |
| `installer/` | TUI, netinstall backend, config sync and system info helper |
| `installer/packages.target` | Packages installed on the target |
| `profile/` | Live ISO profile and live package list |
| `desktop/` | cyan1de configuration submodule |
| `payload/defaults/` | Settings, wallpapers, autostart and distro defaults |
| `payload/quickshell/` | Distro QML pages and patches applied on install |
| `scripts/` | Build staging and QEMU helper |
| `website/` | The static site published to GitHub Pages |

## Test in QEMU

```sh
sudo pacman -S qemu-desktop edk2-ovmf
./scripts/run-qemu.sh
```

## Live ISO notes

- tty1 autologins and starts the terminal installer. A shell remains after it
  exits.
- The live session has no desktop and is not persistent.
- The installer erases the selected disk. There is no dual-boot setup.
- LUKS encrypts the root partition only. A separate `/home` and swap are not
  encrypted.
- Enterprise Wi-Fi (802.1X) is not supported by the installer.
- The installer is keyboard driven.

## Links

- Website: <https://vxperson.github.io/cyan1de-linux/>
- Desktop configuration: <https://github.com/vxperson/cyan1de>
- Issues: <https://github.com/vxperson/cyan1de-linux/issues>
- Release: <https://github.com/vxperson/cyan1de-linux/releases/tag/v1.0>

Not affiliated with Arch Linux. JetBrains Mono is licensed under the SIL Open
Font License.
