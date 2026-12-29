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
