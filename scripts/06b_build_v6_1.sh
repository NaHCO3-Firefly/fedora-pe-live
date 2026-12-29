#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs

echo "=== [1/3] Applying v6.1 fixes (capital Btrfs, luks2, stalonetray delay) ==="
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
defaultFileSystemType: "Btrfs"
availableFileSystemTypes: [ "Btrfs", "ext4" ]
luksGeneration: "luks2"
EOF

sudo tee "$ROOTFS/etc/xdg/autostart/stalonetray.desktop" > /dev/null << 'EOF'
[Desktop Entry]
Type=Application
Name=System Tray (stalonetray)
Exec=sh -c "sleep 4; exec stalonetray"
OnlyShowIn=MATE;
NoDisplay=true
X-MATE-Autostart-Phase=Applications
X-MATE-Autostart-Notify=false
X-MATE-AutoRestart=true
EOF

# Confirm window_type dock in both skel and live
sudo sed -i 's/^window_type .*/window_type dock/' "$ROOTFS/etc/skel/.stalonetrayrc" "$ROOTFS/home/live/.stalonetrayrc"
sudo chown 1000:1000 "$ROOTFS/home/live/.stalonetrayrc"

# Ensure mount/fstab handle both "btrfs" and "Btrfs" from kpmcore 26.12 cleanly
sudo sed -i 's/fstype == "btrfs"/fstype.lower() == "btrfs"/g' "$ROOTFS/usr/lib64/calamares/modules/mount/main.py"
sudo sed -i 's/partition\["fs"\] == "btrfs"/partition["fs"].lower() == "btrfs"/g; s/filesystem == "btrfs"/filesystem.lower() == "btrfs"/g' "$ROOTFS/usr/lib64/calamares/modules/fstab/main.py"

# Also check if mount/main.py checks lowercase "btrfs" — ensure Calamares partition.conf passes both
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

echo "=== [3/3] Building v6.1 Hybrid Live ISO (keeping zstd -6 & full Papirus icons) ==="
bash -c "sed 's/\r$//' /mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch/02_build_iso.sh | bash"
