#!/usr/bin/env bash
set -euo pipefail
WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
SCR=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch

echo "=== [1/2] Restoring KPMCore-required 'Btrfs' in partition.conf (keeping .lower() in fstab/main.py!) ==="
sudo sed -i 's/defaultFileSystemType: "btrfs"/defaultFileSystemType: "Btrfs"/' "$ROOTFS/etc/calamares/modules/partition.conf"
sudo sed -i 's/availableFileSystemTypes: \[ "btrfs", "ext4" \]/availableFileSystemTypes: [ "Btrfs", "ext4" ]/' "$ROOTFS/etc/calamares/modules/partition.conf"
echo "--- partition.conf ---"
grep -E 'FileSystemType' "$ROOTFS/etc/calamares/modules/partition.conf"
echo "--- fstab/main.py check ---"
grep -n 'lower() ==' "$ROOTFS/usr/lib64/calamares/modules/fstab/main.py"
grep -n 'lower() !=' "$ROOTFS/usr/lib64/calamares/modules/fstab/main.py"

echo "=== [2/2] Rebuilding v6.4.3 Hybrid Live ISO ==="
bash "$SCR/02_build_iso_v641.sh"
echo "=== V6.4.3 BUILD COMPLETE ==="
