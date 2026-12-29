#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
SCR=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch

echo "=== [1/3] Checking & making GRUB logo.png inner 'f' crisp white (matching official Fedora badge) ==="
sudo python3 - "$ROOTFS/usr/share/grub/themes/fedora-pe/logo.png" << 'PY'
import sys, struct, zlib
p = sys.argv[1]
d = open(p, "rb").read()
pos = 8; idat = b""
while pos < len(d):
    ln = struct.unpack(">I", d[pos:pos+4])[0]; ct = d[pos+4:pos+8]; ch = d[pos+8:pos+8+ln]; pos += 12+ln
    if ct == b"IHDR": w, h, bd, ctype = struct.unpack(">IIBB", ch[:10])
    elif ct == b"IDAT": idat += ch
print(f"logo.png: {w}x{h} bd={bd} ctype={ctype}")
assert bd == 8 and ctype == 6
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

# Pixels inside the badge (flood-fill from border to mark outside alpha=0, remaining alpha<255 inside -> white)
from collections import deque
outside = [[False]*w for _ in range(h)]
q = deque()
for x in range(w):
    for y in (0, h-1):
        if rows[y][x*4+3] < 200 and not outside[y][x]:
            outside[y][x] = True; q.append((x, y))
for y in range(h):
    for x in (0, w-1):
        if rows[y][x*4+3] < 200 and not outside[y][x]:
            outside[y][x] = True; q.append((x, y))
while q:
    x, y = q.popleft()
    for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
        nx, ny = x+dx, y+dy
        if 0 <= nx < w and 0 <= ny < h and not outside[ny][nx] and rows[ny][nx*4+3] < 200:
            outside[ny][nx] = True; q.append((nx, ny))

changed = 0
for y in range(h):
    row = rows[y]
    for x in range(w):
        if not outside[y][x]:
            idx = x*4
            r, g, b, a = row[idx], row[idx+1], row[idx+2], row[idx+3]
            if a < 250:
                # Blend blue badge edge vs white 'f' stroke: inner cutout is pure transparent inside blue
                wa = (255 - a) / 255.0
                row[idx]   = int(round(r * (1 - wa) + 255 * wa))
                row[idx+1] = int(round(g * (1 - wa) + 255 * wa))
                row[idx+2] = int(round(b * (1 - wa) + 255 * wa))
                row[idx+3] = 255
                changed += 1
print(f"Whitened {changed} inner 'f' pixels")

def chunk(ct, data):
    c = ct + data
    return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xffffffff)
out_raw = bytearray()
for row in rows:
    out_raw.append(0); out_raw.extend(row)
ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(out_raw), 9)) + chunk(b"IEND", b"")
open(p, "wb").write(png)
PY
# Also keep rootfs /boot/grub2/themes/fedora-pe in sync!
sudo cp -f "$ROOTFS/usr/share/grub/themes/fedora-pe/logo.png" "$ROOTFS/boot/grub2/themes/fedora-pe/logo.png" 2>/dev/null || true

echo "=== [2/3] Generating 02_build_iso_v641.sh with fedora-pe GRUB2 theme on Live ISO ==="
sed 's/\r$//' "$SCR/02_build_iso.sh" > /tmp/02_build_iso_v641.sh
python3 - /tmp/02_build_iso_v641.sh << 'PY'
import sys
p = sys.argv[1]
s = open(p, "r", encoding="utf-8").read()

old_cfg = '''cat > /tmp/isowork/boot/grub2/grub.cfg << EOF
set default=0
set timeout=5
terminal_output console

menuentry "Start Fedora 45 PE Live (简体中文)" {
    linux /images/pxeboot/vmlinuz root=live:CDLABEL=${VOLID} rd.live.image quiet selinux=0 LANG=zh_CN.UTF-8
    initrd /images/pxeboot/initrd.img
}

menuentry "Start Fedora 45 PE Live (English)" {
    linux /images/pxeboot/vmlinuz root=live:CDLABEL=${VOLID} rd.live.image quiet selinux=0 LANG=en_US.UTF-8
    initrd /images/pxeboot/initrd.img
}

menuentry "Start Fedora 45 PE Live (Safe Graphics / nomodeset)" {
    linux /images/pxeboot/vmlinuz root=live:CDLABEL=${VOLID} rd.live.image nomodeset selinux=0 LANG=zh_CN.UTF-8
    initrd /images/pxeboot/initrd.img
}

menuentry "Reboot" {
    reboot
}

menuentry "Power Off" {
    halt
}
EOF'''

new_cfg = '''mkdir -p /tmp/isowork/boot/grub2/fonts /tmp/isowork/boot/grub2/themes/fedora-pe
[ -f /rootfs/usr/share/grub/unicode.pf2 ] && cp -f /rootfs/usr/share/grub/unicode.pf2 /tmp/isowork/boot/grub2/fonts/unicode.pf2
[ -d /rootfs/usr/share/grub/themes/fedora-pe ] && cp -af /rootfs/usr/share/grub/themes/fedora-pe/. /tmp/isowork/boot/grub2/themes/fedora-pe/

cat > /tmp/isowork/boot/grub2/grub.cfg << EOF
insmod all_video
insmod gfxterm
insmod gfxmenu
insmod png
insmod jpeg
insmod font
set gfxmode=1280x720,auto
set gfxpayload=keep
loadfont (\\$root)/boot/grub2/fonts/unicode.pf2
terminal_output gfxterm
set theme=(\\$root)/boot/grub2/themes/fedora-pe/theme.txt
export theme
set default=0
set timeout=5

menuentry "启动 Fedora 45 PE Live (简体中文)" --class fedora --class gnu-linux --class gnu --class os {
    linux /images/pxeboot/vmlinuz root=live:CDLABEL=${VOLID} rd.live.image quiet selinux=0 LANG=zh_CN.UTF-8
    initrd /images/pxeboot/initrd.img
}

menuentry "Start Fedora 45 PE Live (English)" --class fedora --class gnu-linux --class gnu --class os {
    linux /images/pxeboot/vmlinuz root=live:CDLABEL=${VOLID} rd.live.image quiet selinux=0 LANG=en_US.UTF-8
    initrd /images/pxeboot/initrd.img
}

menuentry "安全显卡模式 (nomodeset)" --class fedora --class gnu-linux --class gnu --class os {
    linux /images/pxeboot/vmlinuz root=live:CDLABEL=${VOLID} rd.live.image nomodeset selinux=0 LANG=zh_CN.UTF-8
    initrd /images/pxeboot/initrd.img
}

menuentry "重启计算机" {
    reboot
}

menuentry "关闭计算机" {
    halt
}
EOF'''

assert old_cfg in s, "old_cfg not found"
s = s.replace(old_cfg, new_cfg)

# Add graphical modules to BIOS El Torito image too
old_mods = "biosdisk iso9660 part_gpt part_msdos ext2 fat squash4 normal boot linux configfile search search_label search_fs_uuid test echo cat ls halt reboot"
new_mods = "biosdisk iso9660 part_gpt part_msdos ext2 fat squash4 normal boot linux configfile search search_label search_fs_uuid test echo cat ls halt reboot all_video vbe vga gfxterm gfxmenu png jpeg font"
assert old_mods in s, "old_mods not found"
s = s.replace(old_mods, new_mods)

# Output to fedora-pe-live-x86_64-v6.4.1.iso cleanly
s = s.replace(
    'WIN_OUT="/mnt/c/Users/Administrator/.gemini/antigravity/scratch/fedora-pe-live-x86_64.iso"',
    'WIN_OUT="/mnt/c/Users/Administrator/.gemini/antigravity/scratch/fedora-pe-live-x86_64-v6.4.1.iso"'
)
open(p, "w", encoding="utf-8").write(s)
print("Patched 02_build_iso_v641.sh successfully!")
PY
cp -f /tmp/02_build_iso_v641.sh "$SCR/02_build_iso_v641.sh"

echo "=== [3/3] Building v6.4.1 Hybrid Live ISO (with Live GRUB2 theme + crisp white logo 'f') ==="
bash /tmp/02_build_iso_v641.sh
