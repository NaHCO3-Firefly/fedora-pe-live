#!/usr/bin/env bash
set -euo pipefail
WORK=/home/yxl/distro-work
R=$WORK/rootfs
SCRATCH=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch

echo "=== [1/3] Overriding .xfce4-panel.background button.flat in BOTH Windows-10 & Windows-10-Dark ==="
sudo python3 - <<'PY'
marker = "/* === FEDORA_PE_XFCE_FLAT_FIX === */"
light_fix = """
/* === FEDORA_PE_XFCE_FLAT_FIX === */
.xfce4-panel.background,
.xfce4-panel.background .background,
.xfce4-panel.background box {
  background-color: #e9eff7;
  background-image: none;
  color: #18202c;
}
.xfce4-panel.background button,
.xfce4-panel.background button.flat,
.xfce4-panel.background button.sidebar-button,
.xfce4-panel.background .tasklist button,
.xfce4-panel.background #clock-button,
.xfce4-panel.background #pulseaudio-button,
.xfce4-panel.background #whiskermenu-button,
.xfce4-panel.background #sn-button {
  background-color: transparent;
  background-image: none;
  border: none;
  box-shadow: none;
  color: #18202c;
}
.xfce4-panel.background button:hover,
.xfce4-panel.background button.flat:hover,
.xfce4-panel.background .tasklist button:hover {
  background-color: rgba(0, 103, 192, 0.14);
  color: #18202c;
}
.xfce4-panel.background button:checked,
.xfce4-panel.background button.flat:checked,
.xfce4-panel.background .tasklist button:checked,
.xfce4-panel.background .tasklist button:active {
  background-color: rgba(0, 103, 192, 0.20);
  box-shadow: inset 0 -2px #0067c0;
  color: #18202c;
}
"""
dark_fix = """
/* === FEDORA_PE_XFCE_FLAT_FIX === */
.xfce4-panel.background,
.xfce4-panel.background .background,
.xfce4-panel.background box {
  background-color: #141a24;
  background-image: none;
  color: #f0f4f9;
}
.xfce4-panel.background button,
.xfce4-panel.background button.flat,
.xfce4-panel.background button.sidebar-button,
.xfce4-panel.background .tasklist button,
.xfce4-panel.background #clock-button,
.xfce4-panel.background #pulseaudio-button,
.xfce4-panel.background #whiskermenu-button,
.xfce4-panel.background #sn-button {
  background-color: transparent;
  background-image: none;
  border: none;
  box-shadow: none;
  color: #f0f4f9;
}
.xfce4-panel.background button:hover,
.xfce4-panel.background button.flat:hover,
.xfce4-panel.background .tasklist button:hover {
  background-color: rgba(255, 255, 255, 0.12);
  color: #ffffff;
}
.xfce4-panel.background button:checked,
.xfce4-panel.background button.flat:checked,
.xfce4-panel.background .tasklist button:checked,
.xfce4-panel.background .tasklist button:active {
  background-color: rgba(59, 130, 246, 0.25);
  box-shadow: inset 0 -2px #60a5fa;
  color: #ffffff;
}
"""
for path, add in [
    ("/home/yxl/distro-work/rootfs/usr/share/themes/Windows-10/gtk-3.20/gtk.css", light_fix),
    ("/home/yxl/distro-work/rootfs/usr/share/themes/Windows-10-Dark/gtk-3.20/gtk.css", dark_fix),
]:
    with open(path, "r", encoding="utf-8") as f:
        s = f.read()
    if marker in s:
        s = s.split(marker)[0].rstrip() + "\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(s + add)
print("Patched .xfce4-panel.background button.flat in both themes.")
PY

echo "=== [2/3] Disabling fcitx-notificationitem system-wide so custom [EN]/[拼] tray shows immediately ==="
if [ -f "$R/usr/share/fcitx/addon/fcitx-notificationitem.conf" ]; then
  sudo sed -i 's|^Enabled=True|Enabled=False|' "$R/usr/share/fcitx/addon/fcitx-notificationitem.conf"
  grep '^Enabled=' "$R/usr/share/fcitx/addon/fcitx-notificationitem.conf"
fi

echo "=== [3/3] Rebuilding XFCE v7.0 ISO ==="
tr -d '\r' < "$SCRATCH/02_build_iso_v644.sh" > /tmp/02_build_iso_v70.sh
chmod +x /tmp/02_build_iso_v70.sh
bash /tmp/02_build_iso_v70.sh
rm -f /tmp/02_build_iso_v70.sh
