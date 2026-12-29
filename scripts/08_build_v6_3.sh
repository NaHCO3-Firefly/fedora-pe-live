#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
CACHE=$WORK/fedora-cache
SCR=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch

echo "=== [1/6] Installing blueman, bluez, libva-intel-media-driver, mate-power-manager, flatpak, inotify-tools ==="
sudo podman run --rm --privileged --network=host \
  -v "$WORK/ustc.repo:/tmp/ustc.repo:ro" \
  -v "$CACHE:/var/cache/libdnf5:rw" \
  -v "$ROOTFS:/target:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
set -euo pipefail
rm -f /etc/yum.repos.d/*.repo
cp /tmp/ustc.repo /etc/yum.repos.d/ustc.repo
dnf5 -y \
  --installroot=/target \
  --releasever=45 \
  --use-host-config \
  --setopt=keepcache=True \
  --setopt=install_weak_deps=False \
  --setopt=tsflags=nodocs \
  install blueman bluez libva-intel-media-driver mate-power-manager flatpak inotify-tools
rm -rf /target/var/cache/libdnf5/* /target/var/cache/dnf/* /target/tmp/*
'

echo "=== [2/6] Configuring Firefox zh-CN langpack (549 KB, exact 162.0.2 match) ==="
sudo mkdir -p "$ROOTFS/usr/lib64/firefox/browser/extensions" \
              "$ROOTFS/usr/lib64/firefox/distribution" \
              "$ROOTFS/usr/lib64/firefox/defaults/pref"
sudo cp -f "$SCR/langpack-zh-CN@firefox.mozilla.org.xpi" \
  "$ROOTFS/usr/lib64/firefox/browser/extensions/langpack-zh-CN@firefox.mozilla.org.xpi"
sudo chmod 0644 "$ROOTFS/usr/lib64/firefox/browser/extensions/langpack-zh-CN@firefox.mozilla.org.xpi"

sudo tee "$ROOTFS/usr/lib64/firefox/distribution/policies.json" > /dev/null << 'EOF'
{
  "policies": {
    "RequestedLocales": ["zh-CN", "en-US"],
    "ExtensionSettings": {
      "langpack-zh-CN@firefox.mozilla.org": {
        "installation_mode": "normal_installed",
        "install_url": "file:///usr/lib64/firefox/browser/extensions/langpack-zh-CN@firefox.mozilla.org.xpi"
      }
    }
  }
}
EOF
sudo tee "$ROOTFS/usr/lib64/firefox/defaults/pref/local-zh.js" > /dev/null << 'EOF'
pref("intl.locale.requested", "zh-CN,en-US");
pref("extensions.autoDisableScopes", 0);
EOF

echo "=== [3/6] Installing grub-btrfs (Fedora /boot/grub2 + Snapper /.snapshots) ==="
rm -rf /tmp/gb-build && mkdir -p /tmp/gb-build
tar -xzf "$SCR/grub-btrfs.tar.gz" -C /tmp/gb-build --strip-components=1
sudo install -Dm755 /tmp/gb-build/41_snapshots-btrfs "$ROOTFS/etc/grub.d/41_snapshots-btrfs"
sudo install -Dm755 /tmp/gb-build/grub-btrfsd "$ROOTFS/usr/bin/grub-btrfsd"
sudo install -Dm644 /tmp/gb-build/grub-btrfsd.service "$ROOTFS/usr/lib/systemd/system/grub-btrfsd.service"
sudo mkdir -p "$ROOTFS/etc/default/grub-btrfs"
sudo cp -f /tmp/gb-build/config "$ROOTFS/etc/default/grub-btrfs/config"
sudo tee -a "$ROOTFS/etc/default/grub-btrfs/config" > /dev/null << 'EOF'

# Fedora 45 PE overrides
GRUB_BTRFS_GRUB_DIRNAME="/boot/grub2"
GRUB_BTRFS_MKCONFIG=/usr/sbin/grub2-mkconfig
GRUB_BTRFS_SCRIPT_CHECK=grub2-script-check
GRUB_BTRFS_SUBMENUNAME="Fedora 45 PE 快照回滚"
EOF
rm -rf /tmp/gb-build

echo "=== [4/6] Adding '装机必备' lightweight app installer (SJTU Flathub mirror + zenity) ==="
sudo tee "$ROOTFS/usr/bin/fedora-pe-apps" > /dev/null << 'EOF'
#!/bin/bash
set -u

CHOICES=$(zenity --list --checklist \
  --title="装机必备 · 常用软件" \
  --text="勾选需要安装的软件（使用上海交大 Flathub 国内镜像，首次安装会拉取运行时）：" \
  --width=540 --height=320 \
  --column="选择" --column="ID" --column="软件" --column="说明" \
  --hide-column=2 --print-column=2 --separator=" " \
  FALSE "com.tencent.WeChat" "微信 (WeChat)" "腾讯微信 Linux 官方版" \
  FALSE "com.qq.QQ" "QQ" "腾讯 QQ Linux 官方版" \
  FALSE "cn.wps.wps_365" "WPS Office 365" "中文办公套件（文字/表格/演示）" \
  FALSE "com.visualstudio.code" "VS Code" "轻量代码编辑器" \
  2>/dev/null) || exit 0

[ -z "${CHOICES:-}" ] && exit 0

mate-terminal --title="正在安装所选软件..." -- bash -c "
set -e
echo '=== 正在配置上海交大 Flathub 国内镜像 ==='
if ! flatpak remotes | grep -q '^flathub'; then
  sudo flatpak remote-add --if-not-exists flathub https://mirror.sjtu.edu.cn/flathub/flathub.flatpakrepo
else
  sudo flatpak remote-modify flathub --url=https://mirror.sjtu.edu.cn/flathub
fi
echo '=== 正在安装: $CHOICES ==='
sudo flatpak install -y flathub $CHOICES
echo ''
echo '=== 全部完成！可在开始菜单中找到新安装的软件。==='
read -r -p '按回车键关闭窗口...' _
"
EOF
sudo chmod +x "$ROOTFS/usr/bin/fedora-pe-apps"

sudo tee "$ROOTFS/usr/share/applications/fedora-pe-apps.desktop" > /dev/null << 'EOF'
[Desktop Entry]
Type=Application
Name=装机必备
Name[zh_CN]=装机必备
Comment=一键勾选安装微信、QQ、WPS、VS Code（国内 Flathub 镜像）
Exec=/usr/bin/fedora-pe-apps
Icon=system-software-install
Categories=System;PackageManager;
Terminal=false
EOF

for base in "$ROOTFS/etc/skel/桌面" "$ROOTFS/home/live/桌面"; do
  sudo cp -f "$ROOTFS/usr/share/applications/fedora-pe-apps.desktop" "$base/fedora-pe-apps.desktop"
  sudo chmod +x "$base/fedora-pe-apps.desktop"
done
sudo chown -R 1000:1000 "$ROOTFS/home/live"

echo "=== [5/6] Configuring laptop-only mate-power-manager & updated postinstall script ==="
# Default off on Live & desktops (saves RAM!). Enabled automatically on install if battery/laptop detected.
if [ -f "$ROOTFS/etc/xdg/autostart/mate-power-manager.desktop" ]; then
  sudo sed -i '/^Hidden=/d; /^X-MATE-Autostart-enabled=/d' "$ROOTFS/etc/xdg/autostart/mate-power-manager.desktop"
  echo "X-MATE-Autostart-enabled=false" | sudo tee -a "$ROOTFS/etc/xdg/autostart/mate-power-manager.desktop" > /dev/null
fi

# Update fedora-pe-postinstall.sh: Snapper + grub-btrfsd + laptop detection + bluetooth
sudo tee "$ROOTFS/usr/libexec/fedora-pe-postinstall.sh" > /dev/null << 'EOF'
#!/bin/bash
set -euo pipefail
rm -f /.liveimg-configured
rm -f /etc/sudoers.d/live
rm -f /etc/lightdm/lightdm.conf.d/50-live-autologin.conf
rm -f /usr/share/applications/calamares.desktop /usr/bin/calamares-live
rm -rf /etc/calamares
systemctl disable livesys.service livesys-late.service 2>/dev/null || true
systemctl enable chronyd.service bluetooth.service 2>/dev/null || true

# Ensure LOCAL RTC for Windows dual-boot / China users
cat > /etc/adjtime << 'ADJ'
0.0 0 0.0
0
LOCAL
ADJ

# Detect laptop hardware: enable mate-power-manager battery tray ONLY on laptops!
IS_LAPTOP=0
for b in /sys/class/power_supply/BAT*; do
  if [ -e "$b" ]; then IS_LAPTOP=1; fi
done
if [ "$IS_LAPTOP" -eq 0 ] && [ -r /sys/class/dmi/id/chassis_type ]; then
  CT=$(cat /sys/class/dmi/id/chassis_type 2>/dev/null || echo 0)
  case "$CT" in
    8|9|10|11|14|30|31|32) IS_LAPTOP=1 ;;
  esac
fi
if [ -f /etc/xdg/autostart/mate-power-manager.desktop ]; then
  sed -i '/^Hidden=/d; /^X-MATE-Autostart-enabled=/d' /etc/xdg/autostart/mate-power-manager.desktop
  if [ "$IS_LAPTOP" -eq 1 ]; then
    echo "X-MATE-Autostart-enabled=true" >> /etc/xdg/autostart/mate-power-manager.desktop
    echo "=== Laptop detected: enabled mate-power-manager battery tray ==="
  else
    echo "X-MATE-Autostart-enabled=false" >> /etc/xdg/autostart/mate-power-manager.desktop
    echo "=== Desktop/VM detected (no battery): keeping mate-power-manager disabled ==="
  fi
fi

# Configure Snapper + grub-btrfsd cleanly when root filesystem is Btrfs
ROOT_FS=$(findmnt -n -o FSTYPE / || true)
ROOT_DEV=$(findmnt -n -o SOURCE / | sed 's/\[.*\]//' || true)
if [ "$ROOT_FS" = "btrfs" ] && command -v snapper >/dev/null 2>&1; then
  echo "=== Configuring Snapper + grub-btrfs on Btrfs ($ROOT_DEV) ==="
  if mountpoint -q /.snapshots; then
    umount /.snapshots
  fi
  rmdir /.snapshots 2>/dev/null || true
  snapper --no-dbus -c root create-config /
  # Replace nested .snapshots subvolume created by snapper with independent @snapshots
  btrfs subvolume delete /.snapshots 2>/dev/null || true
  mkdir -p /.snapshots
  mount -t btrfs -o subvol=/@snapshots,defaults,compress=zstd:1,noatime "$ROOT_DEV" /.snapshots
  chmod 750 /.snapshots
  sed -i \
    -e 's/^TIMELINE_CREATE=.*/TIMELINE_CREATE="yes"/' \
    -e 's/^TIMELINE_LIMIT_HOURLY=.*/TIMELINE_LIMIT_HOURLY="5"/' \
    -e 's/^TIMELINE_LIMIT_DAILY=.*/TIMELINE_LIMIT_DAILY="7"/' \
    -e 's/^TIMELINE_LIMIT_WEEKLY=.*/TIMELINE_LIMIT_WEEKLY="2"/' \
    -e 's/^TIMELINE_LIMIT_MONTHLY=.*/TIMELINE_LIMIT_MONTHLY="1"/' \
    -e 's/^TIMELINE_LIMIT_YEARLY=.*/TIMELINE_LIMIT_YEARLY="0"/' \
    -e 's/^NUMBER_LIMIT=.*/NUMBER_LIMIT="20"/' \
    -e 's/^NUMBER_LIMIT_IMPORTANT=.*/NUMBER_LIMIT_IMPORTANT="10"/' \
    /etc/snapper/configs/root
  systemctl enable snapper-timeline.timer snapper-cleanup.timer grub-btrfsd.service 2>/dev/null || true
  snapper --no-dbus -c root create -d "Base System (Fresh Install)" || true
fi

# Copy kernel and regenerate clean non-live initramfs (ensure btrfs driver included)
for kv in /lib/modules/*; do
  if [ -f "$kv/vmlinuz" ]; then
    kver=$(basename "$kv")
    cp -f "$kv/vmlinuz" "/boot/vmlinuz-$kver"
    dracut -f --no-hostonly --add-drivers "btrfs" "/boot/initramfs-$kver.img" "$kver"
  fi
done
rm -f /usr/libexec/fedora-pe-postinstall.sh
EOF
sudo chmod +x "$ROOTFS/usr/libexec/fedora-pe-postinstall.sh"

# Quick sanity check of stalonetray width: blueman-applet also uses tray on desktop, bump max_geometry cleanly to 7x1
sudo sed -i 's/^max_geometry .*/max_geometry 7x1/' "$ROOTFS/etc/skel/.stalonetrayrc" "$ROOTFS/home/live/.stalonetrayrc"
sudo chown 1000:1000 "$ROOTFS/home/live/.stalonetrayrc"

# Quick chroot verification
sudo chroot "$ROOTFS" /bin/bash -c "which firefox flatpak blueman-applet mate-power-manager grub-btrfsd inotifywait fedora-pe-apps"

echo "=== [6/6] Building v6.3 Hybrid Live ISO (keeping Papirus + zstd -6) ==="
bash -c "sed 's/\r$//' /mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch/02_build_iso.sh | bash"
