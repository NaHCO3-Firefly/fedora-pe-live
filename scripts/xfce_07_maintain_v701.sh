#!/usr/bin/env bash
set -euo pipefail
R=/home/yxl/distro-work/rootfs

echo "=== [1/6] Fix untrusted desktop launcher popup (safe allowlist autostart) ==="
cat > "$R/usr/libexec/fedora-pe-trust-desktop.sh" << 'EOF'
#!/bin/bash
set -u

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"

DESK=""
if command -v xdg-user-dir >/dev/null 2>&1; then
  DESK="$(xdg-user-dir DESKTOP 2>/dev/null || true)"
fi
[ -z "$DESK" ] || [ ! -d "$DESK" ] && DESK="$HOME/桌面"
[ ! -d "$DESK" ] && DESK="$HOME/Desktop"
[ ! -d "$DESK" ] && exit 0

ALLOWLIST="fedora-pe-apps.desktop org.mozilla.firefox.desktop switch-theme.desktop calamares.desktop"
STAMP="$HOME/.config/fedora-pe-desktop-trusted-v1"
mkdir -p "$HOME/.config"

# Skip quickly if already completed and checksums still match
if [ -f "$STAMP" ]; then
  ALL_OK=1
  for name in $ALLOWLIST; do
    f="$DESK/$name"
    [ -f "$f" ] || continue
    cur_meta=$(gio info -a metadata::xfce-exe-checksum "$f" 2>/dev/null | awk -F': ' '/metadata::xfce-exe-checksum/{print $2}' | tr -d '[:space:]')
    sum=$(sha256sum "$f" | awk '{print $1}')
    if [ "$cur_meta" != "$sum" ]; then
      ALL_OK=0
      break
    fi
  done
  [ "$ALL_OK" -eq 1 ] && exit 0
fi

# Wait briefly for gvfsd-metadata to come up on first login
OK=0
for _ in $(seq 1 20); do
  ALL_DONE=1
  for name in $ALLOWLIST; do
    f="$DESK/$name"
    [ -f "$f" ] || continue
    chmod +x "$f" 2>/dev/null || true
    sum=$(sha256sum "$f" | awk '{print $1}')
    gio set -t string "$f" metadata::xfce-exe-checksum "$sum" 2>/dev/null || true
    cur_meta=$(gio info -a metadata::xfce-exe-checksum "$f" 2>/dev/null | awk -F': ' '/metadata::xfce-exe-checksum/{print $2}' | tr -d '[:space:]')
    if [ "$cur_meta" != "$sum" ]; then
      ALL_DONE=0
    fi
  done
  if [ "$ALL_DONE" -eq 1 ]; then
    OK=1
    break
  fi
  sleep 0.5
done

[ "$OK" -eq 1 ] && touch "$STAMP"
exit 0
EOF
chmod 0755 "$R/usr/libexec/fedora-pe-trust-desktop.sh"

cat > "$R/etc/xdg/autostart/fedora-pe-trust-desktop.desktop" << 'EOF'
[Desktop Entry]
Type=Application
Name=Trust Preinstalled Desktop Launchers
Name[zh_CN]=标记预装桌面图标为受信任
Exec=/usr/libexec/fedora-pe-trust-desktop.sh
OnlyShowIn=XFCE;
Terminal=false
NoDisplay=true
StartupNotify=false
X-GNOME-Autostart-enabled=true
X-XFCE-Autostart-enabled=true
EOF
chmod 0644 "$R/etc/xdg/autostart/fedora-pe-trust-desktop.desktop"

echo "=== [2/6] Translate Thunar desktop right-click 'Open Terminal Here' ==="
cat > "$R/etc/xdg/Thunar/uca.xml" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE actions [
<!ELEMENT actions (action)+>
<!ELEMENT action (icon | patterns | name | unique-id | command | description | directories | audio-files | image-files | other-files | text-files | video-files)*>
<!ELEMENT icon (#PCDATA)>
<!ELEMENT command (#PCDATA)>
<!ELEMENT patterns (#PCDATA)>
<!ELEMENT name (#PCDATA)>
<!ATTLIST name xml:lang CDATA #IMPLIED>
<!ELEMENT unique-id (#PCDATA)>
<!ELEMENT description (#PCDATA)>
<!ATTLIST description xml:lang CDATA #IMPLIED>
<!ELEMENT startup-notify EMPTY>
<!ELEMENT directories EMPTY>
<!ELEMENT audio-files EMPTY>
<!ELEMENT image-files EMPTY>
<!ELEMENT other-files EMPTY>
<!ELEMENT text-files EMPTY>
<!ELEMENT video-files EMPTY>
]>
<actions>
  <action>
    <icon>utilities-terminal</icon>
    <patterns>*</patterns>
    <range/>
    <name>在此打开终端</name>
    <name xml:lang="zh_CN">在此打开终端</name>
    <name xml:lang="en">Open Terminal Here</name>
    <command>exo-open --working-directory %f --launch TerminalEmulator</command>
    <description>在当前目录打开终端</description>
    <description xml:lang="zh_CN">在当前目录打开终端</description>
    <description xml:lang="en">Open terminal in the current directory</description>
    <startup-notify/>
    <directories/>
  </action>
</actions>
EOF
chmod 0644 "$R/etc/xdg/Thunar/uca.xml"

echo "=== [3/6] Organize XFCE Settings Manager entries & Chinese names ==="
python3 - << 'PY'
from pathlib import Path

apps = Path("/home/yxl/distro-work/rootfs/usr/share/applications")

def patch_desktop(filename, updates):
    p = apps / filename
    if not p.exists():
        print(f"SKIP missing: {filename}")
        return
    lines = p.read_text(encoding="utf-8").splitlines()
    out = []
    in_entry = False
    done_keys = set()
    for line in lines:
        if line.strip() == "[Desktop Entry]":
            in_entry = True
            out.append(line)
            continue
        if line.startswith("[") and line.endswith("]"):
            if in_entry:
                for k, v in updates.items():
                    if k not in done_keys and v is not None:
                        out.append(f"{k}={v}")
                        done_keys.add(k)
            in_entry = False
            out.append(line)
            continue
        if in_entry and "=" in line:
            key = line.split("=", 1)[0]
            if key in updates:
                if updates[key] is None:
                    done_keys.add(key)
                    continue
                out.append(f"{key}={updates[key]}")
                done_keys.add(key)
                continue
        out.append(line)
    if in_entry:
        for k, v in updates.items():
            if k not in done_keys and v is not None:
                out.append(f"{k}={v}")
                done_keys.add(k)
    p.write_text("\n".join(out) + "\n", encoding="utf-8")
    print(f"PATCHED: {filename}")

# 1. Show Bluetooth in Settings Manager -> Hardware
patch_desktop("blueman-manager.desktop", {
    "Categories": "GTK;GNOME;Settings;HardwareSettings;X-XFCE-SettingsDialog;X-XFCE-HardwareSettings;"
})

# 2. Show Sound (pavucontrol) in Settings Manager -> Hardware with clear name
patch_desktop("org.pulseaudio.pavucontrol.desktop", {
    "Name[zh_CN]": "声音",
    "Comment[zh_CN]": "调节扬声器、麦克风和应用音量",
    "NoDisplay": "false",
    "Categories": "AudioVideo;Audio;Mixer;GTK;Settings;X-XFCE-SettingsDialog;X-XFCE-HardwareSettings;"
})

# 3. Show Btrfs Assistant (System Backup & Restore) in Settings Manager -> System
patch_desktop("btrfs-assistant.desktop", {
    "Name[zh_CN]": "系统备份与还原",
    "Comment[zh_CN]": "管理 Btrfs 系统快照与还原",
    "Categories": "System;Settings;X-XFCE-SettingsDialog;X-XFCE-SystemSettings;"
})

# 4. Move Network Connections from 'Other' -> 'System'
patch_desktop("fedora-pe-network.desktop", {
    "Categories": "GTK;Settings;X-XFCE-SettingsDialog;X-XFCE-SystemSettings;Network;"
})

# 5. Hide technical Settings Editor from Settings Manager (removes 'Other' section!)
patch_desktop("xfce4-settings-editor.desktop", {
    "NoDisplay": "true"
})

# 6. Clear Chinese name for Thunar Preferences
patch_desktop("thunar-settings.desktop", {
    "Name[zh_CN]": "文件管理设置"
})

# 7. Give Desktop settings a distinct wallpaper icon (separate from Panel)
patch_desktop("xfce-backdrop-settings.desktop", {
    "Icon": "preferences-desktop-wallpaper"
})
PY

echo "=== [4/6] Improve muted speaker icon contrast in Papirus themes ==="
for rel in \
  Papirus-Light/16x16/panel/audio-volume-muted.svg \
  Papirus-Light/22x22/panel/audio-volume-muted.svg \
  Papirus-Light/24x24/panel/audio-volume-muted.svg \
  Papirus-Dark/16x16/panel/audio-volume-muted.svg \
  Papirus-Dark/22x22/panel/audio-volume-muted.svg \
  Papirus-Dark/24x24/panel/audio-volume-muted.svg \
  Papirus/16x16/panel/audio-volume-muted.svg \
  Papirus/22x22/panel/audio-volume-muted.svg \
  Papirus/24x24/panel/audio-volume-muted.svg; do
  f="$R/usr/share/icons/$rel"
  if [ -f "$f" ] && [ ! -L "$f" ]; then
    sed -i 's/opacity:\.35/opacity:.75/g; s/opacity:0\.35/opacity:0.75/g' "$f"
    echo "UPDATED opacity: $rel"
  fi
done

echo "=== [5/6] Polish Light & Dark GTK3 switches and menu separators ==="
python3 - << 'PY'
from pathlib import Path

MARKER = "/* === FEDORA_PE_XFCE_V701_POLISH === */"

light_css = f"""
{MARKER}
switch {{
  font-size: 0;
  color: transparent;
  outline-offset: -4px;
  margin: 4px 2px;
  border: 2px solid #94a3b8;
  border-radius: 16px;
  background-color: #f1f5f9;
  min-width: 42px;
  min-height: 20px;
}}
switch:backdrop {{
  border-color: #94a3b8;
  background-color: #f1f5f9;
}}
switch:checked {{
  border-color: #0067c0;
  background-color: #0067c0;
  box-shadow: none;
}}
switch slider {{
  min-width: 12px;
  min-height: 12px;
  margin: 3px 4px;
  border: none;
  border-radius: 100%;
  background-color: #64748b;
}}
switch:backdrop slider {{
  background-color: #64748b;
}}
switch:checked slider {{
  background-color: #ffffff;
}}
menu, .menu {{
  background-color: #f8fafc;
  color: #18202c;
  border: 1px solid #cbd5e1;
  box-shadow: none;
}}
menu menuitem:hover, .menu menuitem:hover {{
  background-color: rgba(0, 103, 192, 0.12);
  color: #18202c;
}}
menu separator, .menu separator, menuitem separator {{
  min-height: 1px;
  margin: 4px 10px;
  padding: 0;
  border: none;
  background-color: rgba(15, 23, 42, 0.14);
  color: rgba(15, 23, 42, 0.14);
}}
"""

dark_css = f"""
{MARKER}
switch {{
  font-size: 0;
  color: transparent;
  outline-offset: -4px;
  margin: 4px 2px;
  border: 2px solid #94a3b8;
  border-radius: 16px;
  background-color: transparent;
  min-width: 42px;
  min-height: 20px;
}}
switch:backdrop {{
  border-color: #94a3b8;
}}
switch:checked {{
  border-color: #2563eb;
  background-color: #2563eb;
  box-shadow: none;
}}
switch slider {{
  min-width: 12px;
  min-height: 12px;
  margin: 3px 4px;
  border: none;
  border-radius: 100%;
  background-color: #cbd5e1;
}}
switch:backdrop slider {{
  background-color: #cbd5e1;
}}
switch:checked slider {{
  background-color: #ffffff;
}}
menu, .menu {{
  background-color: #1b2432;
  color: #f0f4f9;
  border: 1px solid #334155;
  box-shadow: none;
}}
menu menuitem, .menu menuitem {{
  background-color: transparent;
  color: #f0f4f9;
}}
menu menuitem:hover, .menu menuitem:hover {{
  background-color: rgba(59, 130, 246, 0.22);
  color: #ffffff;
}}
menu separator, .menu separator, menuitem separator {{
  min-height: 1px;
  margin: 4px 10px;
  padding: 0;
  border: none;
  background-color: rgba(255, 255, 255, 0.14);
  color: rgba(255, 255, 255, 0.14);
}}
"""

for theme, snippet in [("Windows-10", light_css), ("Windows-10-Dark", dark_css)]:
    p = Path(f"/home/yxl/distro-work/rootfs/usr/share/themes/{theme}/gtk-3.20/gtk.css")
    txt = p.read_text(encoding="utf-8")
    if MARKER in txt:
        txt = txt.split(MARKER, 1)[0].rstrip() + "\n"
    p.write_text(txt + snippet, encoding="utf-8")
    print(f"POLISHED: {p}")
PY

echo "=== [6/6] Brighten fcitx dark [拼] icon & refresh desktop database ==="
python3 - << 'PY'
import struct, zlib
from pathlib import Path

def brighten_png_red(path: Path):
    raw = path.read_bytes()
    assert raw[:8] == b'\x89PNG\r\n\x1a\n', f"not png: {path}"
    pos = 8
    chunks = []
    idat = bytearray()
    w = h = bd = ct = 0
    while pos < len(raw):
        ln = struct.unpack(">I", raw[pos:pos+4])[0]
        typ = raw[pos+4:pos+8]
        dat = raw[pos+8:pos+8+ln]
        pos += 12 + ln
        if typ == b'IHDR':
            w, h, bd, ct = struct.unpack(">IIBB", dat[:10])
            chunks.append((typ, dat))
        elif typ == b'IDAT':
            idat.extend(dat)
        elif typ == b'IEND':
            break
        else:
            chunks.append((typ, dat))
    if bd != 8 or ct != 6:
        print(f"SKIP {path.name}: bd={bd} ct={ct}")
        return
    dec = bytearray(zlib.decompress(bytes(idat)))
    stride = 1 + w * 4
    # Defilter
    img = bytearray(h * w * 4)
    def paeth(a, b, c):
        p = a + b - c
        pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
        if pa <= pb and pa <= pc: return a
        if pb <= pc: return b
        return c
    for y in range(h):
        flt = dec[y * stride]
        row = dec[y * stride + 1 : (y + 1) * stride]
        out_off = y * w * 4
        prev_off = (y - 1) * w * 4
        for x in range(w * 4):
            val = row[x]
            a = img[out_off + x - 4] if x >= 4 else 0
            b = img[prev_off + x] if y > 0 else 0
            c = img[prev_off + x - 4] if (y > 0 and x >= 4) else 0
            if flt == 1: val = (val + a) & 255
            elif flt == 2: val = (val + b) & 255
            elif flt == 3: val = (val + ((a + b) >> 1)) & 255
            elif flt == 4: val = (val + paeth(a, b, c)) & 255
            img[out_off + x] = val
    # Brighten dark crimson/red strokes -> crisp coral-red #ff6b6b on dark panel
    changed = 0
    for i in range(0, len(img), 4):
        r, g, b, a = img[i], img[i+1], img[i+2], img[i+3]
        if a > 20 and r > 80 and r > g + 30 and r > b + 30:
            img[i] = min(255, max(r, 255))
            img[i+1] = min(255, int(g * 0.4 + 92))
            img[i+2] = min(255, int(b * 0.4 + 92))
            changed += 1
    print(f"FCITX {path.name}: {w}x{h} brightened {changed} red pixels")
    if changed == 0:
        return
    enc = bytearray()
    for y in range(h):
        enc.append(0)
        enc.extend(img[y*w*4:(y+1)*w*4])
    def make_chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    out = bytearray(b'\x89PNG\r\n\x1a\n')
    for t, d in chunks:
        out.extend(make_chunk(t, d))
    out.extend(make_chunk(b'IDAT', zlib.compress(bytes(enc), 9)))
    out.extend(make_chunk(b'IEND', b''))
    path.write_bytes(bytes(out))

skin = Path("/home/yxl/distro-work/rootfs/usr/share/fcitx/skin/fedora-pe-dark")
for n in ("pinyin.png", "active.png", "cn.png", "logo.png"):
    p = skin / n
    if p.exists():
        brighten_png_red(p)
PY

sudo podman run --rm --network=none -v "$R:/target:rw" registry.fedoraproject.org/fedora:45 \
  chroot /target update-desktop-database /usr/share/applications 2>&1 || true

echo "=== VERIFY PATCHED FILES ==="
for f in blueman-manager.desktop org.pulseaudio.pavucontrol.desktop btrfs-assistant.desktop fedora-pe-network.desktop thunar-settings.desktop xfce4-settings-editor.desktop xfce-backdrop-settings.desktop; do
  echo "--- $f ---"
  grep -E '^Name\[zh_CN\]|^Icon=|^Categories=|^NoDisplay=' "$R/usr/share/applications/$f" || true
done
echo "=== DONE v7.0.1 PATCH ==="
