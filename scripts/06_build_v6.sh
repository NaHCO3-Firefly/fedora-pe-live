#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
CACHE=$WORK/fedora-cache

echo "=== [1/4] Installing snapper, libdnf5-plugin-actions, btrfs-assistant, stalonetray ==="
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
  install btrfs-progs snapper libdnf5-plugin-actions btrfs-assistant stalonetray
rm -rf /target/var/cache/libdnf5/* /target/var/cache/dnf/* /target/tmp/*
'

echo "=== [2/4] Configuring stalonetray (docked left of speaker for fcitx + nm-applet), fcitx tray, and switch-theme ==="
# Note: panel right cluster is ~148px wide (sound + clock + showdesk), panel height=38.
# stalonetray sits at bottom-right offset -152-6, icon_size 20, slot_size 26, grows leftward (gravity E).
sudo tee "$ROOTFS/etc/skel/.stalonetrayrc" > /dev/null << 'EOF'
background "#141a24"
decorations none
fuzzy_edges 0
geometry 2x1-152-6
max_geometry 6x1
grow_gravity E
icon_gravity E
icon_size 20
slot_size 26
kludges force_icons_size,fix_window_pos
no_shrink false
skip_taskbar true
sticky true
window_layer top
window_strut none
window_type dock
EOF

# Autostart stalonetray cleanly after vala-panel
sudo tee "$ROOTFS/etc/xdg/autostart/stalonetray.desktop" > /dev/null << 'EOF'
[Desktop Entry]
Type=Application
Name=System Tray (stalonetray)
Exec=sh -c "sleep 1; exec stalonetray"
OnlyShowIn=MATE;
NoDisplay=true
X-MATE-Autostart-Phase=Applications
X-MATE-Autostart-Notify=false
X-MATE-AutoRestart=true
EOF

# Ensure fcitx classic/light UI uses system tray icon and hides floating bar until typing
sudo mkdir -p "$ROOTFS/etc/skel/.config/fcitx/conf"
sudo tee "$ROOTFS/etc/skel/.config/fcitx/conf/fcitx-light-ui.config" > /dev/null << 'EOF'
[LightUI]
MainWindowHideMode=Hide
TrayIcon=True
EOF
sudo tee "$ROOTFS/etc/skel/.config/fcitx/conf/fcitx-classic-ui.config" > /dev/null << 'EOF'
[ClassicUI]
MainWindowHideMode=Hide
EOF

# Update switch-theme to also recolor stalonetray & remove "Win10" Edition labels
sudo tee "$ROOTFS/usr/bin/switch-theme" > /dev/null << 'EOF'
#!/bin/bash
set -e
STATE_FILE="$HOME/.config/fedora-pe-theme"
CUR=$(cat "$STATE_FILE" 2>/dev/null || echo "dark")
TARGET="${1:-toggle}"
if [ "$TARGET" = "toggle" ]; then
  if [ "$CUR" = "dark" ]; then TARGET="light"; else TARGET="dark"; fi
fi

VP_CONF="$HOME/.config/vala-panel/default"
TRAY_RC="$HOME/.stalonetrayrc"
mkdir -p "$HOME/.config/gtk-3.0"
if [ "$TARGET" = "light" ]; then
  gsettings set org.mate.interface gtk-theme 'Windows-10'
  gsettings set org.mate.interface icon-theme 'Papirus-Light'
  gsettings set org.mate.Marco.general theme 'Windows-10'
  gsettings set org.mate.peripherals-mouse cursor-theme 'DMZ-Black'
  gsettings set org.mate.background picture-filename '/usr/share/backgrounds/win10-light.jpg'
  cat > "$HOME/.config/gtk-3.0/gtk.css" << 'CSS'
.caja-desktop-window .caja-canvas-item {
    color: #18202c;
    text-shadow: 0 1px 2px rgba(255, 255, 255, 0.9);
}
CSS
  if [ -f "$VP_CONF" ]; then
    sed -i "s|^is-dark=.*|is-dark=false|; s|^css=.*|css='/usr/share/ubuntu-classic/panel-light.css'|; s|^font-color=.*|font-color='rgb(24,32,44)'|; s|^background-color=.*|background-color='rgb(233,239,247)'|" "$VP_CONF"
  fi
  if [ -f "$TRAY_RC" ]; then
    sed -i 's|^background .*|background "#e9eff7"|' "$TRAY_RC"
  fi
  echo "light" > "$STATE_FILE"
else
  gsettings set org.mate.interface gtk-theme 'Windows-10-Dark'
  gsettings set org.mate.interface icon-theme 'Papirus-Dark'
  gsettings set org.mate.Marco.general theme 'Windows-10-Dark'
  gsettings set org.mate.peripherals-mouse cursor-theme 'DMZ-White'
  gsettings set org.mate.background picture-filename '/usr/share/backgrounds/win10-dark.jpg'
  cat > "$HOME/.config/gtk-3.0/gtk.css" << 'CSS'
.caja-desktop-window .caja-canvas-item {
    color: #f4f7fb;
    text-shadow: 0 1px 2px rgba(0, 0, 0, 0.85);
}
CSS
  if [ -f "$VP_CONF" ]; then
    sed -i "s|^is-dark=.*|is-dark=true|; s|^css=.*|css='/usr/share/ubuntu-classic/panel-dark.css'|; s|^font-color=.*|font-color='rgb(240,244,249)'|; s|^background-color=.*|background-color='rgb(20,26,36)'|" "$VP_CONF"
  fi
  if [ -f "$TRAY_RC" ]; then
    sed -i 's|^background .*|background "#141a24"|' "$TRAY_RC"
  fi
  echo "dark" > "$STATE_FILE"
fi
marco-message reload-theme >/dev/null 2>&1 || true
if pgrep -x caja >/dev/null 2>&1; then
  caja -q >/dev/null 2>&1 || true
  sleep 0.2
  nohup caja --force-desktop -n >/dev/null 2>&1 &
fi
if pgrep -x vala-panel >/dev/null 2>&1; then
  pkill -x vala-panel || true
  sleep 0.2
  nohup vala-panel >/dev/null 2>&1 &
fi
if pgrep -x stalonetray >/dev/null 2>&1; then
  pkill -x stalonetray || true
  sleep 0.5
  nohup stalonetray >/dev/null 2>&1 &
fi
command -v notify-send >/dev/null 2>&1 && notify-send "主题已切换" "当前模式：$([ "$TARGET" = "dark" ] && echo "暗色主题" || echo "亮色主题")" || true
EOF
sudo chmod +x "$ROOTFS/usr/bin/switch-theme"

# Sync updated skel configs to /home/live
sudo cp -a "$ROOTFS/etc/skel/.stalonetrayrc" "$ROOTFS/home/live/.stalonetrayrc"
sudo mkdir -p "$ROOTFS/home/live/.config/fcitx/conf"
sudo cp -a "$ROOTFS/etc/skel/.config/fcitx/conf/." "$ROOTFS/home/live/.config/fcitx/conf/"
sudo chown -R 1000:1000 "$ROOTFS/home/live"

echo "=== [3/4] Configuring Calamares (Btrfs @ / @home / @snapshots, Snapper, GRUB BLSCFG=false, remove Win10 Edition) ==="
# 3a. partition.conf: default to btrfs + gpt
sudo tee "$ROOTFS/etc/calamares/modules/partition.conf" > /dev/null << 'EOF'
---
efiSystemPartition: "/boot/efi"
efiSystemPartitionSize: 300M
userSwapChoices:
    - none
    - small
    - suspend
    - file
drawNestedPartitions: false
alwaysShowPartitionLabels: true
defaultPartitionTableType: "gpt"
defaultFileSystemType: "btrfs"
availableFileSystemTypes: [ "btrfs", "ext4" ]
EOF

# 3b. mount.conf: independent Btrfs subvolumes @, @home, @snapshots with zstd:1 + noatime
sudo tee "$ROOTFS/etc/calamares/modules/mount.conf" > /dev/null << 'EOF'
---
extraMounts:
    - device: proc
      fs: proc
      mountPoint: /proc
    - device: sys
      fs: sysfs
      mountPoint: /sys
    - device: /dev
      mountPoint: /dev
      options: [ bind ]
    - device: tmpfs
      fs: tmpfs
      mountPoint: /run
    - device: /run/udev
      mountPoint: /run/udev
      options: [ bind ]
    - device: efivarfs
      fs: efivarfs
      mountPoint: /sys/firmware/efi/efivars
      efi: true

btrfsSubvolumes:
    - mountPoint: /
      subvolume: /@
    - mountPoint: /home
      subvolume: /@home
    - mountPoint: /.snapshots
      subvolume: /@snapshots

btrfsSwapSubvol: /@swap

mountOptions:
    - filesystem: default
      options: [ defaults ]
    - filesystem: btrfs
      options: [ defaults, compress=zstd:1, noatime ]
    - filesystem: btrfs_swap
      options: [ defaults, noatime ]
    - filesystem: efi
      options: [ defaults, umask=0077 ]
EOF

# 3c. grubcfg.conf: disable Fedora BLSCFG so 10_linux generates direct menuentry with rootflags=subvol=@
sudo tee "$ROOTFS/etc/calamares/modules/grubcfg.conf" > /dev/null << 'EOF'
---
overwrite: true
prefer_grub_d: false
keep_distributor: false
kernel_params: [ "quiet", "selinux=0" ]
defaults:
    GRUB_TIMEOUT: 5
    GRUB_DEFAULT: "0"
    GRUB_DISABLE_SUBMENU: true
    GRUB_TERMINAL_OUTPUT: "console"
    GRUB_DISABLE_RECOVERY: false
    GRUB_ENABLE_BLSCFG: false
always_use_defaults: true
EOF

# 3d. Remove ALL mentions of "Win10 Edition" in branding.desc & show.qml, improve sidebar footer contrast
sudo sed -i 's/ (Win10 Edition)//g; s/Win10 Edition//g' \
  "$ROOTFS/etc/calamares/branding/fedora-pe/branding.desc" \
  "$ROOTFS/etc/calamares/branding/fedora-pe/show.qml"
sudo sed -i 's|亮/暗双主题 · 中文开箱即用|亮/暗双主题 · Btrfs 快照 · 中文开箱即用|' \
  "$ROOTFS/etc/calamares/branding/fedora-pe/show.qml"

sudo tee "$ROOTFS/etc/calamares/branding/fedora-pe/stylesheet.qss" > /dev/null << 'EOF'
#sidebarMenuApp {
    color: #c8d6e5;
}
#aboutButton, #debugButton {
    color: #c8d6e5;
}
EOF

# 3e. Configure dnf5 snapper actions plugin via colon-free helper script
sudo tee "$ROOTFS/usr/libexec/dnf5-snapper-hook" > /dev/null << 'EOF'
#!/bin/bash
[ -f /etc/snapper/configs/root ] || exit 0
case "${1:-}" in
  pre)
    snapper --no-dbus -c root create -t pre -c number --cleanup-algorithm number -d "dnf5 transaction" > /run/dnf5-snapper-pre.id 2>/dev/null || true
    ;;
  post)
    if [ -f /run/dnf5-snapper-pre.id ]; then
      pre=$(cat /run/dnf5-snapper-pre.id 2>/dev/null || true)
      rm -f /run/dnf5-snapper-pre.id
      if [ -n "$pre" ]; then
        snapper --no-dbus -c root create -t post --pre-number "$pre" -c number --cleanup-algorithm number -d "dnf5 transaction" 2>/dev/null || true
      fi
    fi
    ;;
esac
exit 0
EOF
sudo chmod +x "$ROOTFS/usr/libexec/dnf5-snapper-hook"
sudo mkdir -p "$ROOTFS/etc/dnf/libdnf5-plugins/actions.d"
sudo tee "$ROOTFS/etc/dnf/libdnf5-plugins/actions.d/snapper.actions" > /dev/null << 'EOF'
pre_transaction::::/usr/libexec/dnf5-snapper-hook pre
post_transaction::::/usr/libexec/dnf5-snapper-hook post
EOF

# 3f. Ensure postinstall configures Snapper cleanly on independent @snapshots subvolume
sudo tee "$ROOTFS/usr/libexec/fedora-pe-postinstall.sh" > /dev/null << 'EOF'
#!/bin/bash
set -euo pipefail
rm -f /.liveimg-configured
rm -f /etc/sudoers.d/live
rm -f /etc/lightdm/lightdm.conf.d/50-live-autologin.conf
rm -f /usr/share/applications/calamares.desktop /usr/bin/calamares-live
rm -rf /etc/calamares
systemctl disable livesys.service livesys-late.service 2>/dev/null || true
systemctl enable chronyd.service 2>/dev/null || true

# Ensure LOCAL RTC for Windows dual-boot / China users
cat > /etc/adjtime << 'ADJ'
0.0 0 0.0
0
LOCAL
ADJ

# Configure Snapper cleanly when root filesystem is Btrfs with independent @snapshots subvolume
ROOT_FS=$(findmnt -n -o FSTYPE / || true)
ROOT_DEV=$(findmnt -n -o SOURCE / | sed 's/\[.*\]//' || true)
if [ "$ROOT_FS" = "btrfs" ] && command -v snapper >/dev/null 2>&1; then
  echo "=== Configuring Snapper on Btrfs ($ROOT_DEV) ==="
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
  # Tune snapshot retention limits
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
  systemctl enable snapper-timeline.timer snapper-cleanup.timer 2>/dev/null || true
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

# Make sure dracut-config in rootfs doesn't break anything; also verify zero Win10 Edition mentions
echo "=== Verifying zero Win10 Edition mentions in Calamares/branding ==="
if sudo grep -rni 'win10.*edition\|win10edition' "$ROOTFS/etc/calamares" "$ROOTFS/usr/bin/switch-theme" 2>/dev/null; then
  echo "ERROR: found remaining Win10 Edition mention!" >&2
  exit 1
fi
echo "OK: zero Win10 Edition mentions."

# Also verify dracut inside rootfs has btrfs & snapper binaries
sudo chroot "$ROOTFS" /bin/bash -c "which mkfs.btrfs btrfs snapper btrfs-assistant stalonetray"

echo "=== [4/4] Validating Calamares YAML ==="
python3 - << 'PY'
import glob, yaml
files = ["/home/yxl/distro-work/rootfs/etc/calamares/settings.conf",
         "/home/yxl/distro-work/rootfs/etc/calamares/branding/fedora-pe/branding.desc"] + \
        glob.glob("/home/yxl/distro-work/rootfs/etc/calamares/modules/*.conf")
for p in files:
    with open(p, "r", encoding="utf-8") as f:
        yaml.safe_load(f)
    print(f"YAML OK: {p}")
PY

echo "=== BUILDING V6 HYBRID LIVE ISO (keeping zstd -6 & full Papirus icons) ==="
bash -c "sed 's/\r$//' /mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch/02_build_iso.sh | bash"
