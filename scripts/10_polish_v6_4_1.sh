#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
SCR=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch

echo "=== [1/6] Firefox policies.json: remove privacy tab + Fedora default bookmarks ==="
sudo tee "$ROOTFS/usr/lib64/firefox/distribution/policies.json" > /dev/null << 'EOF'
{
  "policies": {
    "RequestedLocales": ["zh-CN", "en-US"],
    "OverrideFirstRunPage": "",
    "OverridePostUpdatePage": "",
    "NoDefaultBookmarks": true,
    "DontCheckDefaultBrowser": true,
    "Preferences": {
      "datareporting.policy.dataSubmissionPolicyBypassNotification": {
        "Value": true,
        "Status": "locked"
      },
      "datareporting.policy.firstRunURL": {
        "Value": "",
        "Status": "locked"
      },
      "browser.aboutwelcome.enabled": {
        "Value": false,
        "Status": "default"
      }
    },
    "Homepage": {
      "URL": "about:home",
      "StartPage": "homepage"
    },
    "ManagedBookmarks": [
      { "toplevel_name": "常用网站" },
      { "name": "必应搜索", "url": "https://cn.bing.com" },
      { "name": "哔哩哔哩", "url": "https://www.bilibili.com" },
      { "name": "中科大开源镜像站", "url": "https://mirrors.ustc.edu.cn" },
      { "name": "Fedora 45 PE 仓库", "url": "https://cnb.cool/yxlnotfound/fedora-live" }
    ],
    "ExtensionSettings": {
      "langpack-zh-CN@firefox.mozilla.org": {
        "installation_mode": "normal_installed",
        "install_url": "file:///usr/lib64/firefox/browser/extensions/langpack-zh-CN@firefox.mozilla.org.xpi"
      }
    }
  }
}
EOF
python3 -m json.tool "$ROOTFS/usr/lib64/firefox/distribution/policies.json" > /dev/null

echo "=== [2/6] Clean switch-theme.desktop across all 3 locations ==="
for df in \
  "$ROOTFS/usr/share/applications/switch-theme.desktop" \
  "$ROOTFS/etc/skel/桌面/switch-theme.desktop" \
  "$ROOTFS/home/live/桌面/switch-theme.desktop"; do
  if [ -f "$df" ]; then
    sudo tee "$df" > /dev/null << 'EOF'
[Desktop Entry]
Type=Application
Name=Switch Light/Dark Theme
Name[zh_CN]=切换亮/暗主题
Comment=Toggle between Light and Dark themes
Comment[zh_CN]=在亮色与暗色主题间一键切换
Exec=/usr/bin/switch-theme
Icon=preferences-desktop-theme
Categories=Settings;DesktopSettings;
EOF
  fi
done
sudo chmod 0755 "$ROOTFS/home/live/桌面/switch-theme.desktop" "$ROOTFS/etc/skel/桌面/switch-theme.desktop"
sudo chown 1000:1000 "$ROOTFS/home/live/桌面/switch-theme.desktop"

echo "=== [3/6] Hide extra Vala Panel launcher from System Tools menu ==="
if [ -f "$ROOTFS/usr/share/applications/org.valapanel.application.desktop" ]; then
  sudo sed -i '/^NoDisplay=/d' "$ROOTFS/usr/share/applications/org.valapanel.application.desktop"
  echo "NoDisplay=true" | sudo tee -a "$ROOTFS/usr/share/applications/org.valapanel.application.desktop" > /dev/null
fi

echo "=== [4/6] Fix switch-theme Caja desktop icon text contrast (.caja-desktop + write CSS before reload) ==="
sudo tee "$ROOTFS/usr/bin/switch-theme" > /dev/null << 'EOF'
#!/bin/bash
set -e
STATE_FILE="$HOME/.config/fedora-pe-theme"
CUR=$(cat "$STATE_FILE" 2>/dev/null || echo "dark")
TARGET="${1:-toggle}"
if [ "$TARGET" = "toggle" ]; then
  if [ "$CUR" = "dark" ]; then TARGET="light"; else TARGET="dark"; fi
fi

VP_CONF="$HOME/.config/vala-panel/default"
TRAY_RC="$HOME/.stalonetrayrc"
FCITX_UI="$HOME/.config/fcitx/conf/fcitx-classic-ui.config"
mkdir -p "$HOME/.config/gtk-3.0" "$HOME/.config/fcitx/conf"

if [ "$TARGET" = "light" ]; then
  cat > "$HOME/.config/gtk-3.0/gtk.css" << 'CSS'
@define-color desktop_item_fg #18202c;
@define-color desktop_item_text_shadow rgba(255, 255, 255, 0.95);

.caja-desktop,
.caja-desktop-window .caja-canvas-item,
.caja-desktop-window .view.caja-desktop {
    color: #18202c;
    text-shadow: 0 1px 2px rgba(255, 255, 255, 0.95);
}
.caja-desktop:selected,
.caja-desktop-window .caja-canvas-item:selected {
    color: #ffffff;
    text-shadow: none;
}
CSS
  gsettings set org.mate.interface gtk-theme 'Windows-10'
  gsettings set org.mate.interface icon-theme 'Papirus-Light'
  gsettings set org.mate.Marco.general theme 'Windows-10'
  gsettings set org.mate.peripherals-mouse cursor-theme 'DMZ-Black'
  gsettings set org.mate.background picture-filename '/usr/share/backgrounds/win10-light.jpg'
  gsettings set org.gnome.desktop.interface color-scheme 'default' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface gtk-theme 'Windows-10' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Light' 2>/dev/null || true
  gsettings set org.mate.pluma color-scheme 'classic' 2>/dev/null || true
  gsettings set org.mate.NotificationDaemon theme 'standard' 2>/dev/null || true
  if [ -f "$VP_CONF" ]; then
    sed -i "s|^is-dark=.*|is-dark=false|; s|^css=.*|css='/usr/share/ubuntu-classic/panel-light.css'|; s|^font-color=.*|font-color='rgb(24,32,44)'|; s|^background-color=.*|background-color='rgb(233,239,247)'|" "$VP_CONF"
  fi
  if [ -f "$TRAY_RC" ]; then
    sed -i 's|^background .*|background "#e9eff7"|' "$TRAY_RC"
  fi
  if [ -f "$FCITX_UI" ]; then
    sed -i 's|^SkinType=.*|SkinType=fedora-pe-light|' "$FCITX_UI"
  else
    printf "[ClassicUI]\nVerticalList=False\nMainWindowHideMode=Hide\nSkinType=fedora-pe-light\nFont=文泉驿微米黑\nFontSize=14\nMenuFontSize=12\n" > "$FCITX_UI"
  fi
  echo "light" > "$STATE_FILE"
else
  cat > "$HOME/.config/gtk-3.0/gtk.css" << 'CSS'
@define-color desktop_item_fg #f4f7fb;
@define-color desktop_item_text_shadow rgba(0, 0, 0, 0.88);

.caja-desktop,
.caja-desktop-window .caja-canvas-item,
.caja-desktop-window .view.caja-desktop {
    color: #f4f7fb;
    text-shadow: 0 1px 2px rgba(0, 0, 0, 0.88);
}
.caja-desktop:selected,
.caja-desktop-window .caja-canvas-item:selected {
    color: #ffffff;
    text-shadow: none;
}
CSS
  gsettings set org.mate.interface gtk-theme 'Windows-10-Dark'
  gsettings set org.mate.interface icon-theme 'Papirus-Dark'
  gsettings set org.mate.Marco.general theme 'Windows-10-Dark'
  gsettings set org.mate.peripherals-mouse cursor-theme 'DMZ-White'
  gsettings set org.mate.background picture-filename '/usr/share/backgrounds/win10-dark.jpg'
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface gtk-theme 'Windows-10-Dark' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark' 2>/dev/null || true
  gsettings set org.mate.pluma color-scheme 'oblivion' 2>/dev/null || true
  gsettings set org.mate.NotificationDaemon theme 'standard' 2>/dev/null || true
  if [ -f "$VP_CONF" ]; then
    sed -i "s|^is-dark=.*|is-dark=true|; s|^css=.*|css='/usr/share/ubuntu-classic/panel-dark.css'|; s|^font-color=.*|font-color='rgb(240,244,249)'|; s|^background-color=.*|background-color='rgb(20,26,36)'|" "$VP_CONF"
  fi
  if [ -f "$TRAY_RC" ]; then
    sed -i 's|^background .*|background "#141a24"|' "$TRAY_RC"
  fi
  if [ -f "$FCITX_UI" ]; then
    sed -i 's|^SkinType=.*|SkinType=fedora-pe-dark|' "$FCITX_UI"
  else
    printf "[ClassicUI]\nVerticalList=False\nMainWindowHideMode=Hide\nSkinType=fedora-pe-dark\nFont=文泉驿微米黑\nFontSize=14\nMenuFontSize=12\n" > "$FCITX_UI"
  fi
  echo "dark" > "$STATE_FILE"
fi

marco-message reload-theme >/dev/null 2>&1 || true
command -v fcitx-remote >/dev/null 2>&1 && fcitx-remote -r >/dev/null 2>&1 || true

# Do NOT kill Caja so open file manager windows stay alive!
if pgrep -x vala-panel >/dev/null 2>&1; then
  pkill -x vala-panel || true
  sleep 0.2
  nohup vala-panel >/dev/null 2>&1 &
fi
if pgrep -x stalonetray >/dev/null 2>&1; then
  pkill -x stalonetray || true
  sleep 0.6
  nohup stalonetray >/dev/null 2>&1 &
fi
command -v notify-send >/dev/null 2>&1 && notify-send "主题已切换" "当前模式：$([ "$TARGET" = "dark" ] && echo "暗色主题" || echo "亮色主题")" || true
EOF
sudo chmod 0755 "$ROOTFS/usr/bin/switch-theme"
bash -n "$ROOTFS/usr/bin/switch-theme"

echo "=== [5/6] Eliminate black alpha corners on non-composited X11 IME cards ==="
sudo python3 - "$ROOTFS/usr/share/fcitx/skin" << 'PY'
import os, struct, zlib, sys

def read_png_rgba(p):
    with open(p, 'rb') as f:
        d = f.read()
    pos = 8
    idat = b''
    while pos < len(d):
        ln = struct.unpack('>I', d[pos:pos+4])[0]
        ct = d[pos+4:pos+8]
        chunk = d[pos+8:pos+8+ln]
        pos += 12 + ln
        if ct == b'IHDR':
            w, h, bd, ctype = struct.unpack('>IIBB', chunk[:10])
        elif ct == b'IDAT':
            idat += chunk
    assert bd == 8 and ctype == 6, (p, bd, ctype)
    raw = zlib.decompress(idat)
    stride = w * 4
    rows = []
    i = 0
    for y in range(h):
        ft = raw[i]; i += 1
        row = bytearray(raw[i:i+stride]); i += stride
        if ft == 1:
            for x in range(4, stride): row[x] = (row[x] + row[x-4]) & 0xff
        elif ft == 2 and y > 0:
            prev = rows[-1]
            for x in range(stride): row[x] = (row[x] + prev[x]) & 0xff
        elif ft == 3:
            prev = rows[-1] if y > 0 else bytes(stride)
            for x in range(stride):
                a = row[x-4] if x >= 4 else 0
                row[x] = (row[x] + ((a + prev[x]) >> 1)) & 0xff
        elif ft == 4:
            prev = rows[-1] if y > 0 else bytes(stride)
            for x in range(stride):
                a = row[x-4] if x >= 4 else 0
                b = prev[x]
                c = prev[x-4] if x >= 4 else 0
                p0 = a + b - c
                pa, pb, pc = abs(p0-a), abs(p0-b), abs(p0-c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                row[x] = (row[x] + pr) & 0xff
        rows.append(row)
    return w, h, rows

def write_png_rgba(p, w, h, rows):
    def chunk(ctype, data):
        c = ctype + data
        return struct.pack('>I', len(data)) + c + struct.pack('>I', zlib.crc32(c) & 0xffffffff)
    raw = bytearray()
    for row in rows:
        raw.append(0)
        raw.extend(row)
    ihdr = struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)
    png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', ihdr) + chunk(b'IDAT', zlib.compress(bytes(raw), 9)) + chunk(b'IEND', b'')
    with open(p, 'wb') as f:
        f.write(png)

def flatten_to_opaque(p, bg_rgb, border_rgb):
    w, h, rows = read_png_rgba(p)
    for y in range(h):
        row = rows[y]
        for x in range(w):
            i = x * 4
            if x == 0 or x == w - 1 or y == 0 or y == h - 1:
                row[i], row[i+1], row[i+2], row[i+3] = border_rgb[0], border_rgb[1], border_rgb[2], 255
            else:
                a = row[i+3] / 255.0
                row[i] = int(round(row[i]*a + bg_rgb[0]*(1-a)))
                row[i+1] = int(round(row[i+1]*a + bg_rgb[1]*(1-a)))
                row[i+2] = int(round(row[i+2]*a + bg_rgb[2]*(1-a)))
                row[i+3] = 255
    write_png_rgba(p, w, h, rows)

skin_root = sys.argv[1]
for fn in ('input.png', 'bar.png', 'menu.png'):
    flatten_to_opaque(os.path.join(skin_root, 'fedora-pe-light', fn), (244, 247, 252), (176, 196, 222))
    flatten_to_opaque(os.path.join(skin_root, 'fedora-pe-dark', fn), (24, 32, 46), (59, 81, 112))
print("Flattened light/dark IME card PNGs to crisp opaque 1px-bordered cards.")
PY

echo "=== [6/6] GRUB2: show Fedora 45 PE menu title (keep_distributor: false + 10_linux) ==="
sudo sed -i 's/^keep_distributor: true/keep_distributor: false/' "$ROOTFS/etc/calamares/modules/grubcfg.conf"
sudo python3 - "$ROOTFS/etc/grub.d/10_linux" << 'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
old = 'OS_NAME="$(eval $(grep ^NAME= /etc/os-release) ; echo ${NAME})"'
new = 'if [ -n "${GRUB_DISTRIBUTOR:-}" ]; then OS_NAME="${GRUB_DISTRIBUTOR}"; OS_VERS=""; else OS_NAME="$(eval $(grep ^NAME= /etc/os-release) ; echo ${NAME})"; fi'
if old in s:
    s = s.replace(old, new)
    old_v = 'OS_VERS="$(eval $(grep ^VERSION= /etc/os-release) ; echo ${VERSION})"'
    s = s.replace(old_v, 'if [ -z "${GRUB_DISTRIBUTOR:-}" ]; then OS_VERS="$(eval $(grep ^VERSION= /etc/os-release) ; echo ${VERSION})"; fi')
    open(p, 'w', encoding='utf-8').write(s)
    print("Patched 10_linux to use GRUB_DISTRIBUTOR when set")
elif new in s:
    print("10_linux already patched")
else:
    raise SystemExit("10_linux pattern not found")
PY
sudo bash -n "$ROOTFS/etc/grub.d/10_linux"

echo "=== Rebuilding polished v6.4.1 Hybrid Live ISO to separate file (VM stays untouched) ==="
sed 's/\r$//' "$SCR/02_build_iso.sh" | sed 's|fedora-pe-live-x86_64\.iso"|fedora-pe-live-x86_64-v6.4.1.iso"|g' | sed 's|WIN_OUT=.*|WIN_OUT="/mnt/c/Users/Administrator/.gemini/antigravity/scratch/fedora-pe-live-x86_64-v6.4.1.iso"|' | bash
echo "=== V6.4.1 BUILD DONE ==="
