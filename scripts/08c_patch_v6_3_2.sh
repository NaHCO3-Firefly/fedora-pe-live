#!/usr/bin/env bash
set -euo pipefail

ROOTFS=/home/yxl/distro-work/rootfs
REPO=/home/yxl/fedora-pe-live-repo
SCR=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch

echo "=== [1/3] Fixing fedora-pe-postinstall.sh order: dracut BEFORE initial snapper snapshot #1 ==="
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
    printf "Hidden=false\nX-MATE-Autostart-enabled=true\n" >> /etc/xdg/autostart/mate-power-manager.desktop
    echo "=== Laptop detected: enabled mate-power-manager battery tray ==="
  else
    printf "Hidden=true\nX-MATE-Autostart-enabled=false\n" >> /etc/xdg/autostart/mate-power-manager.desktop
    echo "=== Desktop/VM detected (no battery): keeping mate-power-manager disabled ==="
  fi
fi

# Copy kernel and regenerate clean non-live initramfs FIRST so snapshot #1 is bootable!
echo "=== Generating non-live initramfs (with btrfs driver) ==="
for kv in /lib/modules/*; do
  if [ -f "$kv/vmlinuz" ]; then
    kver=$(basename "$kv")
    cp -f "$kv/vmlinuz" "/boot/vmlinuz-$kver"
    dracut -f --no-hostonly --add-drivers "btrfs" "/boot/initramfs-$kver.img" "$kver"
  fi
done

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

rm -f /usr/libexec/fedora-pe-postinstall.sh
EOF
sudo chmod +x "$ROOTFS/usr/libexec/fedora-pe-postinstall.sh"
bash -n "$ROOTFS/usr/libexec/fedora-pe-postinstall.sh"

echo "=== [2/3] Syncing v6.3 / v6.3.1 / v6.3.2 files to local repo ==="
mkdir -p "$REPO/config/firefox/distribution" \
         "$REPO/config/firefox/defaults/pref" \
         "$REPO/config/grub-btrfs" \
         "$REPO/config/applications"
for f in 08_build_v6_3.sh 08b_patch_v6_3_1.sh 08c_patch_v6_3_2.sh; do
  if [ -f "$SCR/$f" ]; then
    sed 's/\r$//' "$SCR/$f" > "$REPO/scripts/$f"
    chmod +x "$REPO/scripts/$f"
  fi
done
sudo cp -f "$ROOTFS/usr/bin/fedora-pe-apps" "$REPO/config/bin/fedora-pe-apps"
sudo cp -f "$ROOTFS/usr/share/applications/fedora-pe-apps.desktop" "$REPO/config/applications/fedora-pe-apps.desktop"
sudo cp -f "$ROOTFS/usr/libexec/fedora-pe-postinstall.sh" "$REPO/config/libexec/fedora-pe-postinstall.sh"
sudo cp -f "$ROOTFS/etc/skel/.stalonetrayrc" "$REPO/config/stalonetrayrc"
sudo cp -f "$ROOTFS/usr/lib64/firefox/distribution/policies.json" "$REPO/config/firefox/distribution/policies.json"
sudo cp -f "$ROOTFS/usr/lib64/firefox/defaults/pref/local-zh.js" "$REPO/config/firefox/defaults/pref/local-zh.js"
sudo cp -f "$ROOTFS/etc/default/grub-btrfs/config" "$REPO/config/grub-btrfs/config"
sudo cp -f "$ROOTFS/etc/xdg/autostart/mate-power-manager.desktop" "$REPO/config/autostart/mate-power-manager.desktop"
sudo chown -R yxl:yxl "$REPO/config" "$REPO/scripts"

echo "=== [3/3] Rebuilding final v6.3.2 Hybrid Live ISO ==="
bash -c "sed 's/\r$//' $SCR/02_build_iso.sh | bash"
