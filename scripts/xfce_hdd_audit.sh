#!/usr/bin/env bash
exec >/tmp/xfce_hdd_audit.txt 2>&1
echo "=== WHOAMI ==="
whoami
echo "=== FSTAB ==="
cat /etc/fstab
echo "=== FINDMNT ==="
findmnt -o TARGET,SOURCE,FSTYPE,OPTIONS / /home /.snapshots /boot/efi 2>/dev/null || grep -E 'sda|/home|snapshots' /proc/mounts
echo "=== ANALYZE ==="
systemd-analyze
echo "=== FAILED ==="
systemctl --failed --no-pager
echo "=== GRUB-BTRFSD ==="
systemctl is-active grub-btrfsd || true
echo "=== POWER MGR ==="
pgrep -a xfce4-power-manager || echo "NOT_RUNNING (expected on desktop/VM)"
echo "=== FREE ==="
free -m
echo "=== GRUB THEME & SNAPSHOT ==="
echo "1234" | sudo -S grep -E 'fedora-pe|submenu|Fedora 45 PE' /boot/grub2/grub.cfg | head -n 12
echo "1234" | sudo -S grep -E 'menuentry|linux|initrd' /boot/grub2/grub-btrfs.cfg | head -n 10
echo "=== HOME XDG ==="
ls -1 /home/user/
echo "=== FCITX PROFILE ==="
grep -E '^IMName=|^EnabledIMList=' /home/user/.config/fcitx/profile | cut -c1-140
echo "=== INSTALL XDOTOOL ==="
echo "1234" | sudo -S dnf5 -y --setopt=install_weak_deps=False install xdotool >/tmp/xd_hdd.log 2>&1 || true
which xdotool || echo NO_XDOTOOL
