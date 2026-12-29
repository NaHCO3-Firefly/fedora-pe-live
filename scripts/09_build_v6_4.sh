#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
CACHE=$WORK/fedora-cache
VP2=$WORK/vala-panel2-src/vala-panel2-0.5.1
SCR=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch

echo "=== [1/7] Generating custom fcitx Light & Dark skins + fixing default IM list ==="
sed 's/\r$//' "$SCR/gen_fcitx_skins.py" > /tmp/gen_fcitx_skins.py
sudo python3 /tmp/gen_fcitx_skins.py "$ROOTFS/usr/share/fcitx/skin"
rm -f /tmp/gen_fcitx_skins.py
# Overlay image-generator light IME card (and matched dark glass card) onto input.png / bar.png / menu.png
for fn in input.png bar.png menu.png; do
  sudo cp -f "$SCR/ime_light_card.png" "$ROOTFS/usr/share/fcitx/skin/fedora-pe-light/$fn"
  sudo cp -f "$SCR/ime_dark_card.png" "$ROOTFS/usr/share/fcitx/skin/fedora-pe-dark/$fn"
done
for uhome in "$ROOTFS/etc/skel" "$ROOTFS/home/live"; do
  sudo mkdir -p "$uhome/.config/fcitx/conf"
  sudo tee "$uhome/.config/fcitx/conf/fcitx-classic-ui.config" > /dev/null << 'EOF'
[ClassicUI]
VerticalList=False
MainWindowHideMode=Hide
SkinType=fedora-pe-dark
Font=文泉驿微米黑
FontSize=14
MenuFontSize=12
EOF
  sudo tee "$uhome/.config/fcitx/profile" > /dev/null << 'EOF'
[Profile]
IMName=fcitx-keyboard-us
EnabledIMList=fcitx-keyboard-us:True,pinyin:True
EOF
done
sudo chown -R 1000:1000 "$ROOTFS/home/live/.config/fcitx"

echo "=== [2/7] Patching & rebuilding vala-panel2 (menu title, Chinese sound menu, keep stalonetray above panel) ==="
# 2a. Start Menu header -> Fedora 45 PE
python3 - "$VP2/applets/core/menumodel/menu-maker.c" << 'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
old = 'g_menu_append(menu, _("Vala Panel - " VERSION), "foo.improper-action");'
new = 'g_menu_append(menu, "Fedora 45 PE", "foo.improper-action");'
if old in s:
    s = s.replace(old, new)
    open(p, 'w', encoding='utf-8').write(s)
    print("Patched menu-maker.c header")
elif new in s:
    print("menu-maker.c header already patched")
else:
    raise SystemExit("menu-maker.c pattern not found!")
PY

# 2b. Localize sound.vala popup menu
python3 - "$VP2/applets/core/sound/sound.vala" << 'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
reps = [
    ('"Network Connections(_W)"', '"网络连接(_W)"'),
    ('"Network Setup (TUI)(_P)"', '"网络设置 (命令行)(_P)"'),
    ('"Network Refresh(_R)"', '"刷新当前网络(_R)"'),
    ('"Battery Remain:"', '"电量剩余："'),
    ('"  - Not detected"', '"  - 未检测到电池"'),
    ('"Input Method Preference(_I)"', '"输入法设置(_I)"'),
    ('"Volume Down => Alt + 9"', '"音量调小：Alt + 9"'),
    ('"Volume Up => Alt + 0"', '"音量调大：Alt + 0"'),
    ('"Sound Preference(_S)"', '"声音首选项(_S)"'),
]
for a, b in reps:
    s = s.replace(a, b)
open(p, 'w', encoding='utf-8').write(s)
print("Patched sound.vala Chinese strings")
PY

# 2c. Keep stalonetray strictly above vala-panel via XSetTransientForHint + XRaiseWindow (zero extra deps/CMake changes)
python3 - "$VP2/ui/toplevel.c" << 'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
marker = 'vp_keep_stalonetray_above'
if marker not in s:
    helper = '''
#include <dlfcn.h>
#include <gdk/gdkx.h>
#include <string.h>

typedef unsigned long X11ID;
typedef struct {
    void *handle;
    unsigned long (*intern_atom)(void *, const char *, int);
    int (*get_prop)(void *, X11ID, unsigned long, long, long, int, unsigned long,
                    unsigned long *, int *, unsigned long *, unsigned long *, unsigned char **);
    int (*get_wm_class)(void *, X11ID, char **, char **);
    int (*set_transient)(void *, X11ID, X11ID);
    int (*raise_win)(void *, X11ID);
    int (*xfree)(void *);
    int (*xflush)(void *);
    int (*xfree_class)(void *);
    int (*error_noop)(void *, void *);
    void *(*set_err)(void *);
    int (*sync)(void *, int);
} X11Api;

static int vp_x11_err_ignore(void *d, void *e) { (void)d; (void)e; return 0; }

static gboolean vp_keep_stalonetray_above(gpointer user_data)
{
    GtkWidget *w = GTK_WIDGET(user_data);
    if (!GTK_IS_WINDOW(w) || !gtk_widget_get_realized(w))
        return G_SOURCE_CONTINUE;
    GdkDisplay *gdpy = gtk_widget_get_display(w);
    if (!GDK_IS_X11_DISPLAY(gdpy))
        return G_SOURCE_REMOVE;
    GdkWindow *gw = gtk_widget_get_window(w);
    if (!gw)
        return G_SOURCE_CONTINUE;

    static X11Api api = {0};
    static int tried = 0;
    if (!tried) {
        tried = 1;
        api.handle = dlopen("libX11.so.6", RTLD_LAZY);
        if (api.handle) {
            api.intern_atom = dlsym(api.handle, "XInternAtom");
            api.get_prop = dlsym(api.handle, "XGetWindowProperty");
            api.set_transient = dlsym(api.handle, "XSetTransientForHint");
            api.raise_win = dlsym(api.handle, "XRaiseWindow");
            api.xfree = dlsym(api.handle, "XFree");
            api.xflush = dlsym(api.handle, "XFlush");
            api.set_err = dlsym(api.handle, "XSetErrorHandler");
            api.sync = dlsym(api.handle, "XSync");
        }
    }
    if (!api.handle || !api.intern_atom || !api.get_prop || !api.set_transient || !api.raise_win || !api.xfree || !api.xflush)
        return G_SOURCE_REMOVE;

    void *dpy = GDK_DISPLAY_XDISPLAY(gdpy);
    X11ID root = GDK_WINDOW_XID(gdk_screen_get_root_window(gdk_display_get_default_screen(gdpy)));
    X11ID panel_xid = GDK_WINDOW_XID(gw);

    unsigned long stack_atom = api.intern_atom(dpy, "_NET_CLIENT_LIST_STACKING", 0);
    unsigned long wm_class_atom = api.intern_atom(dpy, "WM_CLASS", 0);
    unsigned long actual_type = 0;
    int actual_fmt = 0;
    unsigned long nitems = 0, bytes_after = 0;
    unsigned char *data = NULL;

    void *old_h = api.set_err ? api.set_err(vp_x11_err_ignore) : NULL;
    if (api.get_prop(dpy, root, stack_atom, 0, 1024, 0, 0,
                     &actual_type, &actual_fmt, &nitems, &bytes_after, &data) == 0 && data && actual_fmt == 32) {
        unsigned long *wins = (unsigned long *)data;
        long panel_idx = -1, tray_idx = -1;
        X11ID tray_xid = 0;
        for (unsigned long i = 0; i < nitems; i++) {
            if (wins[i] == panel_xid) {
                panel_idx = (long)i;
            } else {
                unsigned long ct = 0, cn = 0, cb = 0;
                int cf = 0;
                unsigned char *cd = NULL;
                if (api.get_prop(dpy, wins[i], wm_class_atom, 0, 64, 0, 0,
                                 &ct, &cf, &cn, &cb, &cd) == 0 && cd) {
                    if (cn > 0 && strstr((const char *)cd, "stalonetray") != NULL) {
                        tray_idx = (long)i;
                        tray_xid = wins[i];
                    }
                    api.xfree(cd);
                }
            }
        }
        if (tray_xid && panel_idx >= 0 && tray_idx < panel_idx) {
            api.set_transient(dpy, tray_xid, panel_xid);
            api.raise_win(dpy, tray_xid);
            api.xflush(dpy);
        } else if (tray_xid) {
            static X11ID last_linked = 0;
            if (last_linked != tray_xid) {
                api.set_transient(dpy, tray_xid, panel_xid);
                api.xflush(dpy);
                last_linked = tray_xid;
            }
        }
        api.xfree(data);
    }
    if (api.sync) api.sync(dpy, 0);
    if (api.set_err && old_h) api.set_err(old_h);
    return G_SOURCE_CONTINUE;
}
'''
    anchor = 'static void init_actions(ValaPanelToplevel *self, bool use_internal_values)'
    assert anchor in s, "anchor not found in toplevel.c"
    s = s.replace(anchor, helper + "\n" + anchor)
    # Add forward declaration right before start_ui so start_ui can reference vp_keep_stalonetray_above
    s = s.replace('static void start_ui(ValaPanelToplevel *self)', 'static gboolean vp_keep_stalonetray_above(gpointer user_data);\nstatic void start_ui(ValaPanelToplevel *self)', 1)
    hook_anchor = 'self->initialized = true;'
    assert hook_anchor in s, "hook_anchor not found in toplevel.c"
    hook = '''self->initialized = true;
	g_timeout_add(400, vp_keep_stalonetray_above, self);
	g_signal_connect_swapped(self, "button-press-event", G_CALLBACK(vp_keep_stalonetray_above), self);
	g_signal_connect_swapped(self, "button-release-event", G_CALLBACK(vp_keep_stalonetray_above), self);'''
    s = s.replace(hook_anchor, hook, 1)
    open(p, 'w', encoding='utf-8').write(s)
    print("Patched toplevel.c with vp_keep_stalonetray_above")
else:
    print("toplevel.c already patched")
PY

bash -c "sed 's/\r$//' $SCR/build_vp2.sh | bash"
sudo cp -a "$WORK/vala-panel2-out/install-root/usr/"* "$ROOTFS/usr/"
sudo ldconfig -r "$ROOTFS" || true

echo "=== [3/7] Restoring zh_CN translations across installed RPMs (fixing macros.image-language-conf) ==="
echo '%_install_langs C:en:en_US:zh:zh_CN:zh_CN.UTF-8' | sudo tee "$ROOTFS/etc/rpm/macros.image-language-conf" > /dev/null
sudo podman run --rm --privileged --network=host \
  -v "$WORK/ustc.repo:/tmp/ustc.repo:ro" \
  -v "$CACHE:/var/cache/libdnf5:rw" \
  -v "$ROOTFS:/target:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
set -euo pipefail
rm -f /etc/yum.repos.d/*.repo
cp /tmp/ustc.repo /etc/yum.repos.d/ustc.repo
echo "%_install_langs C:en:en_US:zh:zh_CN:zh_CN.UTF-8" > /etc/rpm/macros.image-language-conf

# Collect installed desktop/UI/core packages (skip huge non-translation packages like kernel/firmware/papirus/firefox)
PKGS=$(rpm --root=/target -qa --qf "%{NAME}\n" | grep -E "^(caja|mate-|libmate|pluma|eom|engrampa|marco|zenity|gtk3|gtk4|glib2|libadwaita|blueman|bluez|gparted|xdg-user-dirs|coreutils|util-linux|sudo|NetworkManager|nm-connection-editor|network-manager-applet|pavucontrol|mpv|calamares|fcitx|shared-mime-info|yelp|gvfs|polkit|libwnck3|gtksourceview|atril|xarchiver|tar|gzip|findutils|grep|sed|gawk|bash|flatpak|btrfs-progs|snapper|chrony|htop|nano|curl|wget|dnf5|libdnf5|rpm|systemd)" | grep -vE "papirus|firefox|kernel|firmware" | sort -u)
echo "Reinstalling $(echo "$PKGS" | wc -w) packages with zh_CN translations..."
dnf5 -y \
  --installroot=/target \
  --releasever=45 \
  --use-host-config \
  --setopt=keepcache=True \
  --setopt=install_weak_deps=False \
  --setopt=tsflags=nodocs \
  --setopt=override_install_langs=C:en:en_US:zh:zh_CN:zh_CN.UTF-8 \
  reinstall $PKGS
rm -rf /target/var/cache/libdnf5/* /target/var/cache/dnf/* /target/tmp/*
'
echo "zh_CN .mo count NOW: $(ls "$ROOTFS/usr/share/locale/zh_CN/LC_MESSAGES/" | wc -l)"
ls "$ROOTFS/usr/share/locale/zh_CN/LC_MESSAGES/" | grep -E 'caja|pluma|zenity|mate-terminal|eom|gtk30|gtk40|engrampa|blueman' || true

echo "=== [4/7] Polishing switch-theme (don't kill Caja, sync GTK4/Firefox/Pluma/Notify/fcitx skin) ==="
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
  cat > "$HOME/.config/gtk-3.0/gtk.css" << 'CSS'
.caja-desktop-window .caja-canvas-item {
    color: #18202c;
    text-shadow: 0 1px 2px rgba(255, 255, 255, 0.92);
}
CSS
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
  cat > "$HOME/.config/gtk-3.0/gtk.css" << 'CSS'
.caja-desktop-window .caja-canvas-item {
    color: #f4f7fb;
    text-shadow: 0 1px 2px rgba(0, 0, 0, 0.88);
}
CSS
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
# Reload fcitx skin live
command -v fcitx-remote >/dev/null 2>&1 && fcitx-remote -r >/dev/null 2>&1 || true

# Note: do NOT kill Caja so open file manager windows stay alive!
# Restart vala-panel + stalonetray cleanly to apply panel CSS & tray background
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
sudo chmod +x "$ROOTFS/usr/bin/switch-theme"

# Set matching default gsettings overrides for new users (GTK4 prefer-dark, notification standard, pluma oblivion)
sudo tee "$ROOTFS/usr/share/glib-2.0/schemas/99-fedora-pe-v64.gschema.override" > /dev/null << 'EOF'
[org.gnome.desktop.interface]
color-scheme='prefer-dark'
gtk-theme='Windows-10-Dark'
icon-theme='Papirus-Dark'

[org.mate.pluma]
color-scheme='oblivion'

[org.mate.NotificationDaemon]
theme='standard'
EOF
sudo chroot "$ROOTFS" glib-compile-schemas /usr/share/glib-2.0/schemas/

echo "=== [5/7] Polishing apps dialog, Start Menu cleanup, Firefox China defaults, PDF MIME ==="
# 5a. fedora-pe-apps Chinese OK/Cancel buttons
sudo sed -i 's|--width=560 --height=420|--width=560 --height=420 --ok-label="安装" --cancel-label="取消"|' "$ROOTFS/usr/bin/fedora-pe-apps"

# 5b. Hide duplicates (removes orphan '其他' category too!)
for f in fcitx-light.desktop mate-user-guide.desktop; do
  if [ -f "$ROOTFS/usr/share/applications/$f" ]; then
    sudo sed -i '/^NoDisplay=/d' "$ROOTFS/usr/share/applications/$f"
    echo "NoDisplay=true" | sudo tee -a "$ROOTFS/usr/share/applications/$f" > /dev/null
  fi
done

# 5c. Add crisp Chinese names for English menu entries
sudo python3 - "$ROOTFS/usr/share/applications" << 'PY'
import os, re, sys
base = sys.argv[1]
mapping = {
    "caja-browser.desktop": "文件管理器",
    "btrfs-assistant.desktop": "Btrfs 快照管理",
    "mate-system-info.desktop": "系统信息",
    "gparted.desktop": "分区编辑器",
}
for fn, zh in mapping.items():
    p = os.path.join(base, fn)
    if not os.path.exists(p):
        continue
    s = open(p, 'r', encoding='utf-8').read()
    s = re.sub(r'^Name\[zh_CN\]=.*\n?', '', s, flags=re.M)
    s = re.sub(r'(\[Desktop Entry\]\n)', rf'\1Name[zh_CN]={zh}\n', s, count=1)
    open(p, 'w', encoding='utf-8').write(s)
    print(f"Updated {fn} -> {zh}")
PY

# 5d. Firefox policies: instant about:home, no welcome tab, China-friendly bookmarks, zh-CN langpack
sudo tee "$ROOTFS/usr/lib64/firefox/distribution/policies.json" > /dev/null << 'EOF'
{
  "policies": {
    "RequestedLocales": ["zh-CN", "en-US"],
    "OverrideFirstRunPage": "",
    "OverridePostUpdatePage": "",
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

# 5e. Set default PDF handler to Firefox
sudo tee "$ROOTFS/usr/share/applications/mimeapps.list" > /dev/null << 'EOF'
[Default Applications]
text/html=org.mozilla.firefox.desktop
x-scheme-handler/http=org.mozilla.firefox.desktop
x-scheme-handler/https=org.mozilla.firefox.desktop
application/pdf=org.mozilla.firefox.desktop
text/plain=pluma.desktop
image/png=eom.desktop
image/jpeg=eom.desktop
video/mp4=mpv.desktop
audio/mpeg=mpv.desktop
inode/directory=caja-folder-handler.desktop
EOF

echo "=== [6/7] Installing custom Fedora 45 PE GRUB2 theme + gfxterm font ==="
sudo mkdir -p "$ROOTFS/usr/share/grub/themes/fedora-pe" "$ROOTFS/boot/grub2/themes/fedora-pe"
sudo cp -a "$SCR/grub-theme-fedora-pe/"* "$ROOTFS/usr/share/grub/themes/fedora-pe/"
sudo cp -a "$SCR/grub-theme-fedora-pe/"* "$ROOTFS/boot/grub2/themes/fedora-pe/"
sudo chmod -R a+rX "$ROOTFS/usr/share/grub/themes/fedora-pe" "$ROOTFS/boot/grub2/themes/fedora-pe"

sudo tee "$ROOTFS/etc/calamares/modules/grubcfg.conf" > /dev/null << 'EOF'
---
overwrite: true
prefer_grub_d: false
keep_distributor: true
kernel_params: [ "quiet", "selinux=0" ]
defaults:
    GRUB_TIMEOUT: 5
    GRUB_DEFAULT: "0"
    GRUB_DISABLE_SUBMENU: true
    GRUB_TERMINAL_OUTPUT: "gfxterm"
    GRUB_FONT: "/boot/grub2/fonts/unicode.pf2"
    GRUB_GFXMODE: "1280x720,auto"
    GRUB_THEME: "/boot/grub2/themes/fedora-pe/theme.txt"
    GRUB_DISTRIBUTOR: "Fedora 45 PE"
    GRUB_DISABLE_RECOVERY: false
    GRUB_ENABLE_BLSCFG: false
always_use_defaults: true
EOF

# Also ensure /etc/default/grub in installed target keeps theme + gfxterm + unicode.pf2 + Fedora 45 PE
sudo python3 - "$ROOTFS/usr/libexec/fedora-pe-postinstall.sh" << 'PY'
import sys
p = sys.argv[1]
s = open(p, 'r', encoding='utf-8').read()
if 'GRUB_THEME' not in s:
    addon = '''
# Ensure GRUB2 theme + Chinese font + Fedora 45 PE branding
mkdir -p /boot/grub2/fonts /boot/grub2/themes/fedora-pe
[ -f /usr/share/grub/unicode.pf2 ] && cp -f /usr/share/grub/unicode.pf2 /boot/grub2/fonts/unicode.pf2
[ -d /usr/share/grub/themes/fedora-pe ] && cp -af /usr/share/grub/themes/fedora-pe/. /boot/grub2/themes/fedora-pe/
if [ -f /etc/default/grub ]; then
  sed -i '/^GRUB_DISTRIBUTOR=/d; /^GRUB_TERMINAL_OUTPUT=/d; /^GRUB_FONT=/d; /^GRUB_GFXMODE=/d; /^GRUB_THEME=/d' /etc/default/grub
fi
cat >> /etc/default/grub << 'GRUBEOF'
GRUB_DISTRIBUTOR="Fedora 45 PE"
GRUB_TERMINAL_OUTPUT="gfxterm"
GRUB_FONT="/boot/grub2/fonts/unicode.pf2"
GRUB_GFXMODE="1280x720,auto"
GRUB_THEME="/boot/grub2/themes/fedora-pe/theme.txt"
GRUBEOF
'''
    anchor = 'rm -f /usr/libexec/fedora-pe-postinstall.sh'
    assert anchor in s
    s = s.replace(anchor, addon + "\n" + anchor)
    open(p, 'w', encoding='utf-8').write(s)
    print("Updated fedora-pe-postinstall.sh with GRUB2 theme + gfxterm + unicode.pf2")
PY
bash -n "$ROOTFS/usr/libexec/fedora-pe-postinstall.sh"

# Ensure Caja/GTK themes reload cleanly & remove stale switch-theme comment referencing Win10
sudo sed -i 's|Win10 主题|亮/暗主题|' "$ROOTFS/usr/share/applications/switch-theme.desktop" || true

echo "=== [7/7] Building v6.4 Hybrid Live ISO (keeping full Papirus + zstd -6) ==="
bash -c "sed 's/\r$//' $SCR/02_build_iso.sh | bash"
