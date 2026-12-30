#!/bin/bash
set -euo pipefail
rm -f /.liveimg-configured
rm -f /etc/sudoers.d/live
rm -f /etc/lightdm/lightdm.conf.d/50-live-autologin.conf
rm -f /usr/share/applications/calamares.desktop /usr/bin/calamares-live
rm -rf /etc/calamares /etc/calamares-online /etc/fedora-pe /usr/bin/fedora-pe-install-chooser /usr/libexec/fedora-pe-netinstall.sh
systemctl disable livesys.service livesys-late.service 2>/dev/null || true
systemctl enable chronyd.service bluetooth.service 2>/dev/null || true

# Ensure LOCAL RTC for Windows dual-boot / China users
cat > /etc/adjtime << 'ADJ'
0.0 0 0.0
0
LOCAL
ADJ

# Detect laptop hardware: enable xfce4-power-manager battery tray ONLY on laptops!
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
if [ -f /etc/xdg/autostart/xfce4-power-manager.desktop ]; then
  sed -i '/^Hidden=/d; /^X-XFCE-Autostart-enabled=/d' /etc/xdg/autostart/xfce4-power-manager.desktop
  if [ "$IS_LAPTOP" -eq 1 ]; then
    printf "Hidden=false\nX-XFCE-Autostart-enabled=true\n" >> /etc/xdg/autostart/xfce4-power-manager.desktop
    echo "=== Laptop detected: enabled xfce4-power-manager battery tray ==="
  else
    printf "Hidden=true\nX-XFCE-Autostart-enabled=false\n" >> /etc/xdg/autostart/xfce4-power-manager.desktop
    echo "=== Desktop/VM detected (no battery): keeping xfce4-power-manager disabled ==="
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


# Ensure GRUB2 theme + Chinese font + Fedora 45 PE branding
mkdir -p /boot/grub2/fonts /boot/grub2/themes/fedora-pe
[ -f /usr/share/grub/unicode.pf2 ] && cp -f /usr/share/grub/unicode.pf2 /boot/grub2/fonts/unicode.pf2
[ -d /usr/share/grub/themes/fedora-pe ] && cp -af /usr/share/grub/themes/fedora-pe/. /boot/grub2/themes/fedora-pe/
if [ -f /etc/default/grub ]; then
  sed -i '/^GRUB_DISTRIBUTOR=/d; /^GRUB_TERMINAL_OUTPUT=/d; /^GRUB_FONT=/d; /^GRUB_GFXMODE=/d; /^GRUB_THEME=/d' /etc/default/grub
fi
cat >> /etc/default/grub << 'GRUBEOF'
GRUB_DISTRIBUTOR="Fedora 45 PE"
GRUB_TERMINAL_OUTPUT="gfxterm"
GRUB_FONT="/boot/grub2/fonts/unicode.pf2"
GRUB_GFXMODE="1280x720,auto"
GRUB_THEME="/boot/grub2/themes/fedora-pe/theme.txt"
GRUBEOF

rm -f /usr/libexec/fedora-pe-postinstall.sh
