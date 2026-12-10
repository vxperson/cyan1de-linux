#!/usr/bin/env bash
# shellcheck disable=SC2034

iso_name="cyan1de-linux"
iso_label="CYAN1DE_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="Cyan1de Linux <https://github.com/vxperson/cyan1de-linux>"
iso_application="Cyan1de Linux live installer"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="arch"
bootmodes=('bios.syslinux'
           'uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'xz' '-Xbcj' 'x86' '-b' '1M' '-Xdict-size' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
kernel_params="quiet"
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/root/.automated_script.sh"]="0:0:755"
  ["/root/.gnupg"]="0:0:700"
  ["/usr/local/bin/Installation_guide"]="0:0:755"
  ["/usr/local/bin/choose-mirror"]="0:0:755"
  ["/usr/local/bin/livecd-sound"]="0:0:755"
  ["/usr/local/lib/cyan1de/install.sh"]="0:0:755"
  ["/usr/local/lib/cyan1de/sync-config.sh"]="0:0:755"
  ["/usr/local/lib/cyan1de/sysinfo.sh"]="0:0:755"
  ["/usr/local/lib/cyan1de/tui.sh"]="0:0:755"
  ["/usr/share/cyan1de/config-snapshot/quickshell/store/askpass.sh"]="0:0:755"
)
