#!/usr/bin/env python3
"""Generate crisp Windows-10 / Fluent-inspired fcitx skins (dark & light) using pure stdlib."""
import math
import os
import shutil
import struct
import zlib

def write_png(path, width, height, rgba_bytes):
    def chunk(ctype, data):
        c = ctype + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)

    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)  # filter type 0 (None)
        raw.extend(rgba_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)

def blend(dst, src):
    """Alpha-composite src (r,g,b,a float 0..255) over dst (r,g,b,a float 0..255)."""
    sa = src[3] / 255.0
    da = dst[3] / 255.0
    oa = sa + da * (1.0 - sa)
    if oa <= 1e-6:
        return (0.0, 0.0, 0.0, 0.0)
    r = (src[0] * sa + dst[0] * da * (1.0 - sa)) / oa
    g = (src[1] * sa + dst[1] * da * (1.0 - sa)) / oa
    b = (src[2] * sa + dst[2] * da * (1.0 - sa)) / oa
    return (r, g, b, oa * 255.0)

def rounded_rect_sdf(px, py, x0, y0, x1, y1, r):
    cx = 0.5 * (x0 + x1)
    cy = 0.5 * (y0 + y1)
    hx = 0.5 * (x1 - x0) - r
    hy = 0.5 * (y1 - y0) - r
    qx = abs(px - cx) - hx
    qy = abs(py - cy) - hy
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r

def make_panel_png(path, w, h, fill, border, radius=7.0, border_w=1.2, shadow=False):
    buf = bytearray(w * h * 4)
    for y in range(h):
        for x in range(w):
            px, py = x + 0.5, y + 0.5
            pad = 1.0 if not shadow else 2.0
            d = rounded_rect_sdf(px, py, pad, pad, w - pad, h - pad, radius)
            col = (0.0, 0.0, 0.0, 0.0)
            # soft outer AA edge for border
            outer_a = max(0.0, min(1.0, 0.5 - d))
            if outer_a > 0:
                inner_a = max(0.0, min(1.0, 0.5 - (d + border_w)))
                # draw border then fill
                col = (border[0], border[1], border[2], border[3] * outer_a)
                if inner_a > 0:
                    col = blend(col, (fill[0], fill[1], fill[2], fill[3] * inner_a))
            i = (y * w + x) * 4
            buf[i] = max(0, min(255, int(round(col[0]))))
            buf[i + 1] = max(0, min(255, int(round(col[1]))))
            buf[i + 2] = max(0, min(255, int(round(col[2]))))
            buf[i + 3] = max(0, min(255, int(round(col[3]))))
    write_png(path, w, h, buf)

def make_chevron_png(path, color, direction="right"):
    w, h = 10, 14
    buf = bytearray(w * h * 4)
    for y in range(h):
        for x in range(w):
            px, py = x + 0.5, y + 0.5
            # distance to two line segments forming < or >
            cy = h / 2.0
            if direction == "right":
                p0, p1, p2 = (3.0, 3.0), (7.0, cy), (3.0, h - 3.0)
            else:
                p0, p1, p2 = (7.0, 3.0), (3.0, cy), (7.0, h - 3.0)
            def seg_dist(ax, ay, bx, by):
                vx, vy = bx - ax, by - ay
                wx, wy = px - ax, py - ay
                t = max(0.0, min(1.0, (wx * vx + wy * vy) / (vx * vx + vy * vy)))
                return math.hypot(px - (ax + t * vx), py - (ay + t * vy))
            d = min(seg_dist(*p0, *p1), seg_dist(*p1, *p2))
            a = max(0.0, min(1.0, 1.35 - d)) * color[3]
            i = (y * w + x) * 4
            buf[i] = int(color[0])
            buf[i + 1] = int(color[1])
            buf[i + 2] = int(color[2])
            buf[i + 3] = int(round(a))
    write_png(path, w, h, buf)

GLYPH_ZH = [
    ".......#........",
    ".......#........",
    "..###########...",
    "..#....#....#...",
    "..#....#....#...",
    "..#....#....#...",
    "..#....#....#...",
    "..###########...",
    ".......#........",
    ".......#........",
    ".......#........",
    ".......#........",
]

GLYPH_EN = [
    "..####...#...#..",
    "..#......##..#..",
    "..#......###.#..",
    "..###....#.#.#..",
    "..#......#..##..",
    "..#......#...#..",
    "..####...#...#..",
]

def make_badge_png(path, bg, fg, border, glyph_rows, fill_bg=True, radius=5.0):
    w, h = 24, 24
    buf = bytearray(w * h * 4)
    for y in range(h):
        for x in range(w):
            px, py = x + 0.5, y + 0.5
            d = rounded_rect_sdf(px, py, 2.0, 2.0, w - 2.0, h - 2.0, radius)
            col = (0.0, 0.0, 0.0, 0.0)
            outer_a = max(0.0, min(1.0, 0.5 - d))
            if outer_a > 0:
                if fill_bg:
                    col = (bg[0], bg[1], bg[2], bg[3] * outer_a)
                    if border is not None:
                        inner_a = max(0.0, min(1.0, 0.5 - (d + 1.1)))
                        bcol = (border[0], border[1], border[2], border[3] * outer_a)
                        col = blend(bcol, (bg[0], bg[1], bg[2], bg[3] * inner_a))
                elif border is not None:
                    inner_a = max(0.0, min(1.0, 0.5 - (d + 1.3)))
                    ring = max(0.0, outer_a - inner_a)
                    col = (border[0], border[1], border[2], border[3] * ring)
            i = (y * w + x) * 4
            buf[i] = max(0, min(255, int(round(col[0]))))
            buf[i + 1] = max(0, min(255, int(round(col[1]))))
            buf[i + 2] = max(0, min(255, int(round(col[2]))))
            buf[i + 3] = max(0, min(255, int(round(col[3]))))

    gh = len(glyph_rows)
    gw = len(glyph_rows[0])
    ox = (w - gw) // 2
    oy = (h - gh) // 2
    for gy, row in enumerate(glyph_rows):
        for gx, ch in enumerate(row):
            if ch == "#":
                tx, ty = ox + gx, oy + gy
                if 0 <= tx < w and 0 <= ty < h:
                    i = (ty * w + tx) * 4
                    dst = (buf[i], buf[i + 1], buf[i + 2], buf[i + 3])
                    c = blend(dst, fg)
                    buf[i] = int(round(c[0]))
                    buf[i + 1] = int(round(c[1]))
                    buf[i + 2] = int(round(c[2]))
                    buf[i + 3] = int(round(c[3]))
    write_png(path, w, h, buf)

def build_skin(skin_root, name, zh_name, fallback_dir, theme):
    out = os.path.join(skin_root, name)
    os.makedirs(out, exist_ok=True)
    # Copy fallback icons first so no icon is ever missing
    for fn in os.listdir(fallback_dir):
        src = os.path.join(fallback_dir, fn)
        if os.path.isfile(src) and fn.endswith(".png"):
            shutil.copy2(src, os.path.join(out, fn))

    make_panel_png(os.path.join(out, "input.png"), 64, 48, theme["bg"], theme["border"], radius=6.0, border_w=1.2)
    make_panel_png(os.path.join(out, "bar.png"), 48, 32, theme["bg"], theme["border"], radius=6.0, border_w=1.2)
    make_panel_png(os.path.join(out, "menu.png"), 48, 48, theme["bg"], theme["border"], radius=6.0, border_w=1.2)
    make_chevron_png(os.path.join(out, "prev.png"), theme["arrow"], "left")
    make_chevron_png(os.path.join(out, "next.png"), theme["arrow"], "right")

    make_badge_png(os.path.join(out, "active.png"), theme["accent_bg"], (255, 255, 255, 255), None, GLYPH_ZH, fill_bg=True)
    make_badge_png(os.path.join(out, "cn.png"), theme["accent_bg"], (255, 255, 255, 255), None, GLYPH_ZH, fill_bg=True)
    make_badge_png(os.path.join(out, "pinyin.png"), theme["accent_bg"], (255, 255, 255, 255), None, GLYPH_ZH, fill_bg=True)
    make_badge_png(os.path.join(out, "logo.png"), theme["accent_bg"], (255, 255, 255, 255), None, GLYPH_ZH, fill_bg=True)
    make_badge_png(os.path.join(out, "inactive.png"), (0, 0, 0, 0), theme["en_fg"], theme["en_border"], GLYPH_EN, fill_bg=False)
    make_badge_png(os.path.join(out, "en.png"), (0, 0, 0, 0), theme["en_fg"], theme["en_border"], GLYPH_EN, fill_bg=False)

    conf = f"""[SkinInfo]
Name={name}
Name[zh_CN]={zh_name}
Version=1.0
Author=Fedora 45 PE
Desc=Clean Fluent-inspired theme for Fedora 45 PE
Desc[zh_CN]={zh_name}（匹配系统亮/暗主题）

[SkinFont]
FontSize=14
MenuFontSize=12
RespectDPI=True
TipColor={theme["tip"]}
InputColor={theme["input"]}
IndexColor={theme["index"]}
FirstCandColor={theme["first_cand"]}
UserPhraseColor={theme["user_phrase"]}
CodeColor={theme["code"]}
OtherColor={theme["other"]}
ActiveMenuColor={theme["active_menu"]}
InactiveMenuColor={theme["inactive_menu"]}

[SkinMainBar]
BackImg=bar.png
Logo=logo.png
Eng=en.png
Active=cn.png
MarginLeft=6
MarginRight=6
MarginTop=5
MarginBottom=5
UseCustomTextIconColor=True
ActiveTextIconColor={theme["first_cand"]}
InactiveTextIconColor={theme["tip"]}

[SkinInputBar]
BackImg=input.png
MarginLeft=14
MarginRight=32
MarginTop=10
MarginBottom=10
OverlayDock=TopRight
OverlayOffsetX=-28
OverlayOffsetY=4
CursorColor={theme["first_cand"]}
InputPos=0
OutputPos=6
BackArrow=prev.png
ForwardArrow=next.png
BackArrowX=22
BackArrowY=14
ForwardArrowX=11
ForwardArrowY=14

[SkinTrayIcon]
Active=active.png
Inactive=inactive.png

[SkinMenu]
BackImg=menu.png
MarginTop=6
MarginBottom=6
MarginLeft=6
MarginRight=6
ActiveColor={theme["menu_active_bg"]}
LineColor={theme["menu_line"]}

[SkinKeyboard]
KeyColor={theme["first_cand"]}
"""
    with open(os.path.join(out, "fcitx_skin.conf"), "w", encoding="utf-8") as f:
        f.write(conf)

def main():
    import sys
    skin_root = sys.argv[1]
    dark_fb = os.path.join(skin_root, "dark")
    light_fb = os.path.join(skin_root, "default")

    dark_theme = {
        "bg": (24, 32, 44, 246),
        "border": (56, 72, 94, 255),
        "arrow": (148, 163, 184, 240),
        "accent_bg": (37, 99, 235, 255),
        "en_fg": (226, 232, 240, 255),
        "en_border": (148, 163, 184, 220),
        "tip": "148 163 184",
        "input": "241 245 249",
        "index": "96 165 250",
        "first_cand": "96 165 250",
        "user_phrase": "74 222 128",
        "code": "148 163 184",
        "other": "226 232 240",
        "active_menu": "255 255 255",
        "inactive_menu": "148 163 184",
        "menu_active_bg": "37 99 235",
        "menu_line": "51 65 85",
    }
    light_theme = {
        "bg": (248, 250, 252, 248),
        "border": (203, 213, 225, 255),
        "arrow": (100, 116, 139, 240),
        "accent_bg": (0, 103, 192, 255),
        "en_fg": (30, 41, 59, 255),
        "en_border": (71, 85, 105, 220),
        "tip": "100 116 139",
        "input": "15 23 42",
        "index": "0 103 192",
        "first_cand": "0 103 192",
        "user_phrase": "22 163 74",
        "code": "100 116 139",
        "other": "30 41 59",
        "active_menu": "255 255 255",
        "inactive_menu": "71 85 105",
        "menu_active_bg": "0 103 192",
        "menu_line": "226 232 240",
    }

    build_skin(skin_root, "fedora-pe-dark", "Fedora PE 暗色", dark_fb, dark_theme)
    build_skin(skin_root, "fedora-pe-light", "Fedora PE 亮色", light_fb, light_theme)
    print("Generated fedora-pe-dark and fedora-pe-light successfully!")

if __name__ == "__main__":
    main()
