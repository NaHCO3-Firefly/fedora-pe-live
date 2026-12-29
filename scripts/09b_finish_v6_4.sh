#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
CACHE=$WORK/fedora-cache
SCR=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch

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
echo "%_install_langs C:en:en_US:zh:zh_CN:zh_CN.UTF-8" > /target/etc/rpm/macros.image-language-conf

PKGS=$(rpm --root=/target -qa --qf "%{NAME}\n" | grep -E "^(caja|mate-|libmate|pluma|eom|engrampa|marco|zenity|gtk3|gtk4|glib2|libadwaita|blueman|bluez|gparted|xdg-user-dirs|coreutils|util-linux|sudo|NetworkManager|nm-connection-editor|network-manager-applet|pavucontrol|mpv|calamares|fcitx|shared-mime-info|yelp|gvfs|polkit|libwnck3|gtksourceview|atril|xarchiver|tar|gzip|findutils|grep|sed|gawk|bash|flatpak|btrfs-progs|snapper|chrony|htop|nano|curl|wget|dnf5|libdnf5|rpm|systemd)" | grep -vE "papirus|firefox|kernel|firmware|devel|debug" | sort -u)
echo "Reinstalling $(echo "$PKGS" | wc -w) packages with zh_CN translations..."
dnf5 -y \
  --installroot=/target \
  --releasever=45 \
  --use-host-config \
  --setopt=keepcache=True \
  --setopt=install_weak_deps=False \
  --setopt=tsflags=nodocs \
  reinstall $PKGS
rm -rf /target/var/cache/libdnf5/* /target/var/cache/dnf/* /target/tmp/*
'
echo "zh_CN .mo count NOW: $(ls "$ROOTFS/usr/share/locale/zh_CN/LC_MESSAGES/" | wc -l)"
ls "$ROOTFS/usr/share/locale/zh_CN/LC_MESSAGES/" | grep -E 'caja|pluma|zenity|mate-terminal|eom|gtk30|gtk40|engrampa|blueman' || true

# Copy the newly built vala-panel2 artifacts? Already copied in task-1609! Verify!
echo "=== Verifying patched vala-panel2 strings ==="
strings "$ROOTFS/usr/lib64/vala-panel/applets/libmenumodel.so" | grep "Fedora 45 PE" || true
strings "$ROOTFS/usr/lib64/vala-panel/applets/libsound.so" | grep "网络连接" || true
strings "$ROOTFS/usr/lib64/libvalapanel.so" | grep "stalonetray" || true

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
sudo chmod +x "$ROOTFS/usr/bin/switch-theme"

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
sudo sed -i 's|--width=560 --height=420|--width=560 --height=420 --ok-label="安装" --cancel-label="取消"|' "$ROOTFS/usr/bin/fedora-pe-apps"

for f in fcitx-light.desktop mate-user-guide.desktop; do
  if [ -f "$ROOTFS/usr/share/applications/$f" ]; then
    sudo sed -i '/^NoDisplay=/d' "$ROOTFS/usr/share/applications/$f"
    echo "NoDisplay=true" | sudo tee -a "$ROOTFS/usr/share/applications/$f" > /dev/null
  fi
done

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
sudo sed -i 's|Win10 主题|亮/暗主题|' "$ROOTFS/usr/share/applications/switch-theme.desktop" || true

# Also note: since reinstalling caja/mate-*/etc. might overwrite desktop/autostart tweaks? No, desktop icons are in etc/skel/桌面 & home/live/桌面, and Step 5 runs AFTER reinstall!
# Re-apply mate-power-manager Hidden=true just in case reinstall reset /etc/xdg/autostart/mate-power-manager.desktop
if [ -f "$ROOTFS/etc/xdg/autostart/mate-power-manager.desktop" ]; then
  sudo sed -i '/^Hidden=/d; /^X-MATE-Autostart-enabled=/d' "$ROOTFS/etc/xdg/autostart/mate-power-manager.desktop"
  printf "Hidden=true\nX-MATE-Autostart-enabled=false\n" | sudo tee -a "$ROOTFS/etc/xdg/autostart/mate-power-manager.desktop" > /dev/null
fi

# Double-check vala-panel2 patches weren't overwritten (it's not in rpm)
echo "=== [7/7] Building v6.4 Hybrid Live ISO (keeping full Papirus + zstd -6) ==="
bash -c "sed 's/\r$//' $SCR/02_build_iso.sh | bash"
