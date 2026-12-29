#!/usr/bin/env bash
set -euo pipefail
ROOTFS=/home/yxl/distro-work/rootfs

echo "=== [1/3] Checking upower-manager & fixing mate-power-manager Hidden=true ==="
ls -la "$ROOTFS/usr/bin/upower-manager" "$ROOTFS/usr/local/bin/upower-manager" 2>&1 || true
cat "$ROOTFS/usr/bin/upower-manager" 2>/dev/null | head -n 30 || true

# Use freedesktop Hidden=true (universal) so mate-session truly skips mate-power-manager on Live/desktops
sudo sed -i '/^Hidden=/d; /^X-MATE-Autostart-enabled=/d' "$ROOTFS/etc/xdg/autostart/mate-power-manager.desktop"
sudo tee -a "$ROOTFS/etc/xdg/autostart/mate-power-manager.desktop" > /dev/null << 'EOF'
Hidden=true
X-MATE-Autostart-enabled=false
EOF

# Also fix fedora-pe-postinstall.sh to toggle Hidden=true/false
sudo sed -i \
  -e 's|echo "X-MATE-Autostart-enabled=true" >>|printf "Hidden=false\\nX-MATE-Autostart-enabled=true\\n" >>|' \
  -e 's|echo "X-MATE-Autostart-enabled=false" >>|printf "Hidden=true\\nX-MATE-Autostart-enabled=false\\n" >>|' \
  "$ROOTFS/usr/libexec/fedora-pe-postinstall.sh"

# Check if mate-power-manager is also inside gschema required-components
grep -n 'mate-power-manager\|upower' "$ROOTFS/etc/xdg/autostart/"*.desktop 2>/dev/null || true

echo "=== [2/3] Bumping fedora-pe-apps zenity height to 420 so all 4 apps show without scrolling ==="
sudo sed -i 's|--width=540 --height=320|--width=560 --height=420|' "$ROOTFS/usr/bin/fedora-pe-apps"

echo "=== [3/3] Building final v6.3.1 ISO ==="
bash -c "sed 's/\r$//' /mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch/02_build_iso.sh | bash"
