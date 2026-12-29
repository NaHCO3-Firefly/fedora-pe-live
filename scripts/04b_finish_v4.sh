#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
CACHE=$WORK/fedora-cache

echo "=== [1/3] Restoring lightdm, lightdm-gtk, and mate-system-monitor (minimal deps) ==="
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
  install lightdm lightdm-gtk mate-system-monitor
rm -rf /target/var/cache/libdnf5/* /target/var/cache/dnf/* /target/tmp/*

# Remove f45 wallpaper jpgs? (leave package intact so rpm db stays clean, tiny)
chroot /target /bin/bash -c "
set -euo pipefail
systemctl enable lightdm.service
systemctl set-default graphical.target
glib-compile-schemas /usr/share/glib-2.0/schemas
which lightdm mate-system-monitor mate-session marco caja vala-panel fcitx fcitx-configtool calamares grub2-install efibootmgr mount.ntfs-3g mkfs.exfat switch-theme
"
echo "=== FINAL V4 ROOTFS SIZE ==="
du -sh /target
'

echo "=== [2/3] Validating Calamares YAML ==="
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

echo "=== [3/3] Building V4 Hybrid Live ISO ==="
bash -c "sed 's/\r$//' /mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch/02_build_iso.sh | bash"
