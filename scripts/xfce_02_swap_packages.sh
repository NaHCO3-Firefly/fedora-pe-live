#!/usr/bin/env bash
set -euo pipefail
WORK=/home/yxl/distro-work
R=$WORK/rootfs

echo "=== [1/3] Installing XFCE 4.20 core + native plugins (with full zh_CN) ==="
sudo podman run --rm --network=host \
  -v "$WORK/ustc.repo:/tmp/ustc.repo:ro" \
  -v "$WORK/fedora-cache:/var/cache/libdnf5:rw" \
  -v "$R:/target:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
set -euo pipefail
rm -f /etc/yum.repos.d/*.repo
cp /tmp/ustc.repo /etc/yum.repos.d/ustc.repo
dnf5 -y --installroot=/target --releasever=45 --use-host-config \
  --setopt=keepcache=True --setopt=install_weak_deps=False install \
  xfwm4 xfdesktop xfce4-session xfce4-settings xfce4-panel \
  xfce4-whiskermenu-plugin xfce4-pulseaudio-plugin xfce4-power-manager \
  xfce4-notifyd xfce4-screenshooter xfce4-taskmanager \
  Thunar thunar-archive-plugin thunar-volman \
  xfce4-terminal mousepad ristretto xarchiver galculator xfce-polkit \
  gvfs gvfs-smb gvfs-mtp
'

echo "=== [2/3] Removing obsolete MATE packages & stalonetray (checking keep list) ==="
sudo podman run --rm --network=none \
  -v "$R:/target:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
set -euo pipefail
dnf5 -y --installroot=/target --releasever=45 --use-host-config remove \
  caja caja-core-extensions caja-extensions-common caja-open-terminal caja-schemas \
  engrampa eom marco marco-libs \
  mate-calc mate-control-center mate-control-center-filesystem \
  mate-desktop mate-desktop-configs mate-desktop-libs \
  mate-media mate-menus mate-menus-libs mate-notification-daemon \
  mate-panel mate-panel-libs mate-polkit mate-power-manager \
  mate-screenshot mate-session-manager mate-settings-daemon \
  mate-system-monitor mate-terminal mate-user-guide mate-utils-common \
  pluma pluma-data libmatekbd libmatemixer libmateweather libmateweather-data \
  stalonetray || true
'

echo "=== [3/3] Removing custom vala-panel2 & MATE leftovers, verifying core apps ==="
sudo rm -f "$R/usr/bin/vala-panel" "$R/usr/bin/vala-panel-runner" \
  "$R/usr/bin/volctl" "$R/usr/bin/upower-manager" "$R/usr/bin/apply-system-theme" \
  "$R/usr/lib64/libvalapanel.so"* "$R/etc/xdg/autostart/vala-panel.desktop" \
  "$R/etc/xdg/autostart/stalonetray.desktop" "$R/etc/xdg/autostart/apply-system-theme.desktop" \
  "$R/etc/xdg/autostart/upower-manager.desktop" "$R/etc/xdg/autostart/mate-power-manager.desktop" \
  "$R/etc/skel/.stalonetrayrc" \
  "$R/usr/share/glib-2.0/schemas/org.mate.vala-compat.gschema.xml" \
  "$R/usr/share/glib-2.0/schemas/90_fedora-pe-win10.gschema.override" \
  "$R/usr/share/glib-2.0/schemas/99-fedora-pe-v64.gschema.override" \
  "$R/usr/share/glib-2.0/schemas/99-fedora-pe-v644.gschema.override"
sudo rm -rf "$R/usr/lib64/vala-panel" "$R/usr/share/vala-panel" "$R/usr/share/ubuntu-classic" "$R/etc/skel/.config/vala-panel" "$R/usr/share/applications/org.valapanel.application.desktop"

echo "=== VERIFYING CRITICAL PACKAGES SURVIVED ==="
sudo podman run --rm --network=none -v "$R:/target:ro" registry.fedoraproject.org/fedora:45 \
  rpm --root=/target -q firefox calamares btrfs-assistant snapper fcitx fcitx-pinyin mpv pavucontrol blueman bluez lightdm open-vm-tools papirus-icon-theme wqy-microhei-fonts flatpak ntfs-3g exfatprogs zram-generator chrony libva-intel-media-driver xfwm4 xfce4-panel xfce4-whiskermenu-plugin xfce4-pulseaudio-plugin Thunar mousepad ristretto xfce4-terminal xfce4-taskmanager xarchiver galculator

echo "=== CHECKING ZH_CN MO COUNT & ROOTFS SIZE ==="
echo -n "zh_CN .mo count: "
find "$R/usr/share/locale/zh_CN/LC_MESSAGES" -name '*.mo' | wc -l
sudo du -sm "$R"
echo "XFCE_SWAP_DONE"
