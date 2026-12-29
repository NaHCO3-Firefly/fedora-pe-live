#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
SCR=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch

echo "=== [1/3] Fixing Calamares Btrfs case-sensitivity bug (partition.conf + fstab/main.py) ==="
sudo sed -i 's/defaultFileSystemType: "Btrfs"/defaultFileSystemType: "btrfs"/' "$ROOTFS/etc/calamares/modules/partition.conf"
sudo sed -i 's/availableFileSystemTypes: \[ "Btrfs", "ext4" \]/availableFileSystemTypes: [ "btrfs", "ext4" ]/' "$ROOTFS/etc/calamares/modules/partition.conf"
sudo python3 - "$ROOTFS/usr/lib64/calamares/modules/fstab/main.py" << 'PY'
import sys
p = sys.argv[1]
s = open(p, "r", encoding="utf-8").read()
old1 = 'if (partition["fs"] == "btrfs"'
new1 = 'if (partition["fs"].lower() == "btrfs"'
if old1 in s:
    s = s.replace(old1, new1)
old2 = 'elif partition["fs"] != "zfs":'
new2 = 'elif partition["fs"].lower() != "zfs":'
if old2 in s:
    s = s.replace(old2, new2)
open(p, "w", encoding="utf-8").write(s)
print("Patched fstab/main.py with .lower() check!")
PY
sudo python3 -m py_compile "$ROOTFS/usr/lib64/calamares/modules/fstab/main.py"
echo "partition.conf now:"
grep -E 'FileSystemType' "$ROOTFS/etc/calamares/modules/partition.conf"

echo "=== [2/3] Fixing Windows-10 light theme .caja-desktop icon text contrast ==="
sudo python3 - "$ROOTFS/usr/share/themes/Windows-10/gtk-3.20/gtk.css" << 'PY'
import sys
p = sys.argv[1]
s = open(p, "r", encoding="utf-8").read()
old = """.caja-desktop, .nemo-desktop.nemo-canvas-item, .nautilus-desktop.nautilus-canvas-item {
  color: #FFFFFF;
  text-shadow: 1px 1px rgba(0, 0, 0, 0.8); }
  .caja-desktop:active, .nemo-desktop.nemo-canvas-item:active, .nautilus-desktop.nautilus-canvas-item:active {
    color: #FFFFFF; }"""
new = """.caja-desktop, .nemo-desktop.nemo-canvas-item, .nautilus-desktop.nautilus-canvas-item {
  color: #18202c;
  text-shadow: 0 1px 2px rgba(255, 255, 255, 0.95); }
  .caja-desktop:active, .nemo-desktop.nemo-canvas-item:active, .nautilus-desktop.nautilus-canvas-item:active {
    color: #18202c; }"""
assert old in s, "Windows-10 caja-desktop block not found"
s = s.replace(old, new)
open(p, "w", encoding="utf-8").write(s)
print("Patched Windows-10/gtk-3.20/gtk.css .caja-desktop to dark #18202c!")
PY

# Also double-check switch-theme uses default dark on first boot cleanly; leave it as-is (already writes gtk.css too)
echo "=== [3/3] Rebuilding v6.4.2 Hybrid Live ISO (fixing fstab @home/@snapshots + light desktop labels) ==="
bash "$SCR/02_build_iso_v641.sh"
echo "=== V6.4.2 BUILD COMPLETE ==="
