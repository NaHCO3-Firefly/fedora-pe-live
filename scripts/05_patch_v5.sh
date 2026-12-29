#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
CACHE=$WORK/fedora-cache

echo "=== [1/3] Installing grub2-efi-x64-modules and papirus-icon-theme-light ==="
sudo podman run --rm --privileged --network=host \
  -v "$WORK/ustc.repo:/tmp/ustc.repo:ro" \
  -v "$CACHE:/var/cache/libdnf5:rw" \
  -v "$ROOTFS:/target:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
set -euo pipefail
rm -f /etc/yum.repos.d/*.repo
cp /tmp/ustc.repo /etc/yum.repos.d/ustc.repo
dnf5 -y \
  --installroot=/target \
  --releasever=45 \
  --use-host-config \
  --setopt=keepcache=True \
  --setopt=install_weak_deps=False \
  --setopt=tsflags=nodocs \
  install grub2-efi-x64-modules papirus-icon-theme-light
rm -rf /target/var/cache/libdnf5/* /target/var/cache/dnf/* /target/tmp/*
ls -la /target/usr/lib/grub/x86_64-efi/modinfo.sh
'

echo "=== [2/3] Applying v5 UI, fcitx, Calamares, and taskbar fixes ==="
# 1. Remove duplicate fcitx autostart (let Fedora imsettings-start.desktop manage fcitx -D cleanly!)
sudo rm -f "$ROOTFS/etc/xdg/autostart/fcitx-autostart.desktop"

# 2. Remove unused Projects default dir from xdg-user-dirs
sudo sed -i '/^PROJECTS=/d' "$ROOTFS/etc/xdg/user-dirs.defaults" 2>/dev/null || true
sudo rm -rf "$ROOTFS/home/live/Projects"

# 3. Clean Win10 taskbar CSS (even icon spacing, crisp hover, no clutter!)
sudo tee "$ROOTFS/usr/share/ubuntu-classic/panel-dark.css" > /dev/null << 'EOF'
.-panel-transparent,
window.background.vala-panel,
.vala-panel {
    background-color: #141a24;
    background-image: none;
    color: #f0f4f9;
    border-top: 1px solid #263244;
}
.-panel-launch-button,
.-panel-icon-button {
    color: #f0f4f9;
    border-radius: 3px;
    margin-left: 3px;
    margin-right: 3px;
    padding: 2px 6px;
    min-width: 34px;
}
.-panel-button {
    color: #f0f4f9;
    border-radius: 3px;
    margin-left: 2px;
    margin-right: 2px;
    padding: 2px 5px;
}
.-panel-launch-button:hover,
.-panel-icon-button:hover,
.-panel-button:hover {
    background-color: rgba(255, 255, 255, 0.14);
}
EOF

sudo tee "$ROOTFS/usr/share/ubuntu-classic/panel-light.css" > /dev/null << 'EOF'
.-panel-transparent,
window.background.vala-panel,
.vala-panel {
    background-color: #e9eff7;
    background-image: none;
    color: #18202c;
    border-top: 1px solid #c6d3e3;
}
.-panel-launch-button,
.-panel-icon-button {
    color: #18202c;
    border-radius: 3px;
    margin-left: 3px;
    margin-right: 3px;
    padding: 2px 6px;
    min-width: 34px;
}
.-panel-button {
    color: #18202c;
    border-radius: 3px;
    margin-left: 2px;
    margin-right: 2px;
    padding: 2px 5px;
}
.-panel-launch-button:hover,
.-panel-icon-button:hover,
.-panel-button:hover {
    background-color: rgba(0, 120, 212, 0.14);
}
EOF

# 4. Update vala-panel/default: remove 'monitor' (the two red+green blocks next to speaker), Win10 spacing & height=38
sudo tee "$ROOTFS/etc/skel/.config/vala-panel/default" > /dev/null << 'EOF'
[core-version-1]
units=['sep3', 'sep2', 'toplevel1', 'sep1', 'sound', 'clock', 'menu', 'tlist', 'launcher', 'showdesk']

[global]
is-dark=true
is-custom=true
css='/usr/share/ubuntu-classic/panel-dark.css'
logout-command='mate-session-save --logout-dialog'
shutdown-command='mate-session-save --shutdown-dialog'
terminal-command='mate-terminal'
run-command='mate-terminal'
lock-command='mate-system-monitor'

[toplevel1]
object-type='toplevel'
strut=true
monitor=-1
background-type='color'
use-background-color=true
background-color='rgb(20,26,36)'
panel-gravity='south-center'
height=38
icon-size=22
auto-hide=false
enable-font-color=true
font-color='rgb(240,244,249)'
autohide=false

[menu]
toplevel-id='toplevel1'
plugin-type='org.valapanel.menumodel'
position=0
icon-name='fedora-logo-icon'
menu-name=nothing
is-internal-menu=true
is-system-menu=true
is-menu-bar=false
object-type='applet'

[sep1]
toplevel-id='toplevel1'
plugin-type='org.valapanel.separator'
size=8
position=1
show-separator=false
object-type='applet'

[launcher]
toplevel-id='toplevel1'
plugin-type='org.valapanel.launchbar'
launch-buttons=['caja-browser.desktop', 'pluma.desktop', 'notepad.desktop', 'mate-terminal.desktop', 'Alacritty.desktop', 'mate-calc.desktop', 'imageviewer.desktop', 'mspaint.desktop', 'switch-theme.desktop']
position=2
object-type='applet'

[sep2]
toplevel-id='toplevel1'
plugin-type='org.valapanel.separator'
size=14
show-separator=false
position=3
object-type='applet'

[tlist]
toplevel-id='toplevel1'
plugin-type='org.xfce.tasklist'
position=4
grouped-tasks=false
all-desktops=false
object-type='applet'

[sep3]
toplevel-id='toplevel1'
plugin-type='org.valapanel.separator'
size=10
show-separator=false
position=0
object-type='applet'
pack-type='end'

[sound]
object-type='applet'
plugin-type='org.valapanel.sound'
toplevel-id='toplevel1'
pack-type='end'
position=1

[clock]
toplevel-id='toplevel1'
plugin-type='org.valapanel.clock'
clock-format=' %m/%d %a %H:%M '
tooltip-format='%Y-%m-%d %A %H:%M:%S'
bold-font=false
position=2
object-type='applet'
pack-type='end'

[showdesk]
icon='desktop'
toplevel-id='toplevel1'
plugin-type='org.valapanel.wincmd'
position=3
left-button-command='iconify'
middle-button-command='shade'
toggle-iconify-and-shade=true
object-type='applet'
pack-type='end'
EOF
sudo cp -f "$ROOTFS/etc/skel/.config/vala-panel/default" "$ROOTFS/etc/xdg/vala-panel/default"
sudo cp -f "$ROOTFS/etc/skel/.config/vala-panel/default" "$ROOTFS/home/live/.config/vala-panel/default"

# 5. Desktop icon label contrast CSS (dark text on Light wallpaper, white text on Dark wallpaper)
sudo mkdir -p "$ROOTFS/etc/skel/.config/gtk-3.0" "$ROOTFS/home/live/.config/gtk-3.0"
sudo tee "$ROOTFS/etc/skel/.config/gtk-3.0/gtk.css" > /dev/null << 'EOF'
.caja-desktop-window .caja-canvas-item {
    color: #f4f7fb;
    text-shadow: 0 1px 2px rgba(0, 0, 0, 0.85);
}
EOF
sudo cp -f "$ROOTFS/etc/skel/.config/gtk-3.0/gtk.css" "$ROOTFS/home/live/.config/gtk-3.0/gtk.css"

# 6. Update switch-theme to use Papirus-Light + crisp desktop icon labels in Light mode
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
mkdir -p "$HOME/.config/gtk-3.0"
if [ "$TARGET" = "light" ]; then
  gsettings set org.mate.interface gtk-theme 'Windows-10'
  gsettings set org.mate.interface icon-theme 'Papirus-Light'
  gsettings set org.mate.Marco.general theme 'Windows-10'
  gsettings set org.mate.peripherals-mouse cursor-theme 'DMZ-Black'
  gsettings set org.mate.background picture-filename '/usr/share/backgrounds/win10-light.jpg'
  cat > "$HOME/.config/gtk-3.0/gtk.css" << 'CSS'
.caja-desktop-window .caja-canvas-item {
    color: #18202c;
    text-shadow: 0 1px 2px rgba(255, 255, 255, 0.9);
}
CSS
  if [ -f "$VP_CONF" ]; then
    sed -i "s|^is-dark=.*|is-dark=false|; s|^css=.*|css='/usr/share/ubuntu-classic/panel-light.css'|; s|^font-color=.*|font-color='rgb(24,32,44)'|; s|^background-color=.*|background-color='rgb(233,239,247)'|" "$VP_CONF"
  fi
  echo "light" > "$STATE_FILE"
else
  gsettings set org.mate.interface gtk-theme 'Windows-10-Dark'
  gsettings set org.mate.interface icon-theme 'Papirus-Dark'
  gsettings set org.mate.Marco.general theme 'Windows-10-Dark'
  gsettings set org.mate.peripherals-mouse cursor-theme 'DMZ-White'
  gsettings set org.mate.background picture-filename '/usr/share/backgrounds/win10-dark.jpg'
  cat > "$HOME/.config/gtk-3.0/gtk.css" << 'CSS'
.caja-desktop-window .caja-canvas-item {
    color: #f4f7fb;
    text-shadow: 0 1px 2px rgba(0, 0, 0, 0.85);
}
CSS
  if [ -f "$VP_CONF" ]; then
    sed -i "s|^is-dark=.*|is-dark=true|; s|^css=.*|css='/usr/share/ubuntu-classic/panel-dark.css'|; s|^font-color=.*|font-color='rgb(240,244,249)'|; s|^background-color=.*|background-color='rgb(20,26,36)'|" "$VP_CONF"
  fi
  echo "dark" > "$STATE_FILE"
fi
marco-message reload-theme >/dev/null 2>&1 || true
if pgrep -x caja >/dev/null 2>&1; then
  caja -q >/dev/null 2>&1 || true
  sleep 0.2
  nohup caja --force-desktop -n >/dev/null 2>&1 &
fi
if pgrep -x vala-panel >/dev/null 2>&1; then
  pkill -x vala-panel || true
  sleep 0.2
  nohup vala-panel >/dev/null 2>&1 &
fi
command -v notify-send >/dev/null 2>&1 && notify-send "主题已切换" "当前模式：$([ "$TARGET" = "dark" ] && echo "暗色 Win10" || echo "亮色 Win10")" || true
EOF
sudo chmod 0755 "$ROOTFS/usr/bin/switch-theme"

# 7. Fix ALL Calamares branding/config warnings found in full log audit!
sudo tee "$ROOTFS/etc/calamares/branding/fedora-pe/branding.desc" > /dev/null << 'EOF'
---
componentName: fedora-pe
welcomeStyleCalamares: true
welcomeExpandingLogo: true
windowExpanding: normal
windowSize: 800px,520px
windowPlacement: center
sidebar: widget
navigation: widget
slideshowAPI: 2

strings:
    productName:         "Fedora 45 PE"
    shortProductName:    "Fedora PE"
    version:             "45"
    shortVersion:        "45"
    versionedName:       "Fedora 45 PE (Win10 Edition)"
    shortVersionedName:  "Fedora 45 PE"
    bootloaderEntryName: "Fedora 45 PE"
    productUrl:          "https://fedoraproject.org/"
    supportUrl:          "https://ask.fedoraproject.org/"

images:
    productWelcome:      "/usr/share/pixmaps/fedora-logo.png"
    productLogo:         "/usr/share/pixmaps/fedora-logo-sprite.png"
    productIcon:         "/usr/share/icons/hicolor/48x48/apps/fedora-logo-icon.png"

slideshow:               "show.qml"

style:
   SidebarBackground:        "#1B2838"
   SidebarText:              "#E6EEF8"
   SidebarTextCurrent:       "#FFFFFF"
   SidebarBackgroundCurrent: "#0078D4"
EOF

: | sudo tee "$ROOTFS/etc/calamares/branding/fedora-pe/stylesheet.qss" > /dev/null

sudo tee "$ROOTFS/etc/calamares/branding/fedora-pe/show.qml" > /dev/null << 'EOF'
import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation
{
    id: presentation

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#F3F6FA"
        }
        Image {
            id: logo
            source: "/usr/share/pixmaps/fedora-logo.png"
            width: 180
            height: 180
            fillMode: Image.PreserveAspectFit
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -30
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: logo.bottom
            anchors.topMargin: 16
            width: parent.width - 80
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: "#1B2838"
            font.pixelSize: 16
            text: "正在安装 Fedora 45 PE (Win10 Edition)<br/>轻量桌面 · Papirus 图标 · 亮/暗双主题 · 中文开箱即用"
        }
    }
}
EOF

sudo tee "$ROOTFS/etc/calamares/modules/locale.conf" > /dev/null << 'EOF'
---
region: "Asia"
zone: "Shanghai"
EOF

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
defaultFileSystemType: "ext4"
availableFileSystemTypes: [ "ext4", "btrfs" ]
EOF

sudo tee "$ROOTFS/etc/calamares/modules/users.conf" > /dev/null << 'EOF'
---
defaultGroups:
    - wheel
autologinGroup:  autologin
doAutologin:     true
sudoersGroup:    wheel
sudoersConfigureWithGroup: true
setRootPassword: true
doReusePassword: true
passwordRequirements:
    minLength: 1
    libpwquality:
        - minlen=0
        - minclass=0
allowWeakPasswords: true
allowWeakPasswordsDefault: true
user:
  shell: "/bin/bash"
  forbidden_names: [ root, live ]
  home_permissions: "o700"
hostname:
  location: EtcFile
  writeHostsFile: true
  template: "${login}-fedora"
  forbidden_names: [ localhost ]
allowActiveDirectory: false
presets:
    fullName:
        editable: true
    loginName:
        editable: true
EOF

# Fix ownership & update Papirus-Light icon cache
sudo chown -R 1000:1000 "$ROOTFS/home/live"
sudo podman run --rm --privileged --network=none \
  -v "$ROOTFS:/target:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
chroot /target /bin/bash -c "
if [ -f /usr/share/icons/Papirus-Light/index.theme ]; then gtk-update-icon-cache -f -q /usr/share/icons/Papirus-Light || true; fi
"
'

echo "=== [3/3] Validating Calamares YAML ==="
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

echo "=== BUILDING V5 HYBRID LIVE ISO (keeping zstd -6 & full Papirus icons) ==="
bash -c "sed 's/\r$//' /mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch/02_build_iso.sh | bash"
