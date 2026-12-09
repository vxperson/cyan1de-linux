#!/usr/bin/env bash
set -euo pipefail

# Live desktop user. useradd -m copies /etc/skel, which the build stage filled
# with the Cyan1de configuration.
useradd -m -G wheel,video,render,input,audio,storage,power -s /bin/bash live
passwd -d live
install -d -o live -g live /home/live/{Desktop,Documents,Downloads,Music,Pictures,Videos}
chown -R live:live /home/live

# Branding after pacstrap so the filesystem package cannot overwrite it.
cat > /usr/lib/os-release <<'BRAND'
NAME="Cyan1de Linux"
PRETTY_NAME="Cyan1de Linux"
ID=cyan1de
ID_LIKE=arch
BUILD_ID=rolling
ANSI_COLOR="38;2;124;199;245"
HOME_URL="https://github.com/lnxperson/cyan1de-linux"
DOCUMENTATION_URL="https://github.com/lnxperson/cyan1de"
SUPPORT_URL="https://github.com/lnxperson/cyan1de-linux/issues"
BUG_REPORT_URL="https://github.com/lnxperson/cyan1de-linux/issues"
BRAND
cat > /etc/issue <<'BRAND'
Welcome to Cyan1de Linux \r (\l)
BRAND

# Generate the locale used by locale.conf.
if [ -f /etc/locale.gen ]; then
    sed -i 's/^#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
    locale-gen
fi

# Passwordless administration in the live session.
printf '%%wheel ALL=(ALL:ALL) NOPASSWD: ALL\n' > /etc/sudoers.d/10-live
chmod 0440 /etc/sudoers.d/10-live

# NetworkManager replaces the releng profile's systemd-networkd setup.
systemctl disable systemd-networkd.service systemd-networkd.socket systemd-resolved.service 2>/dev/null || true
printf '# Managed by NetworkManager\n' > /etc/resolv.conf
systemctl enable NetworkManager.service
systemctl enable bluetooth.service

# No display manager: getty@tty1 autologins and .bash_profile starts the installer.
systemctl set-default multi-user.target
