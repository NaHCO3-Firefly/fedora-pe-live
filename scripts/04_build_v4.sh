#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
CACHE=$WORK/fedora-cache
ISO_OUT=$WORK/iso-out
WIN_OUT=/mnt/c/Users/Administrator/.gemini/antigravity/scratch/fedora-pe-live-x86_64.iso

echo "=== [1/5] Preparing clean Fedora 45 v4 rootfs ==="
sudo rm -rf "$ROOTFS"
sudo mkdir -p "$ROOTFS"

cat > "$WORK/ustc.repo" << 'EOF'
[fedora]
name=Fedora $releasever - $basearch (USTC)
baseurl=https://mirrors.ustc.edu.cn/fedora/releases/$releasever/Everything/$basearch/os/
enabled=1
gpgcheck=1
gpgkey=file:///usr/share/pki/rpm-gpg/RPM-GPG-KEY-fedora-$releasever-$basearch

[updates]
name=Fedora $releasever - $basearch - Updates (USTC)
baseurl=https://mirrors.ustc.edu.cn/fedora/updates/$releasever/Everything/$basearch/
enabled=1
gpgcheck=1
gpgkey=file:///usr/share/pki/rpm-gpg/RPM-GPG-KEY-fedora-$releasever-$basearch
EOF

echo "=== [2/5] Installing lean Fedora 45 v4 packages ==="
sudo podman run --rm --privileged --network=host \
  -v "$WORK/ustc.repo:/tmp/ustc.repo:ro" \
  -v "$CACHE:/var/cache/libdnf5:rw" \
  -v "$ROOTFS:/target:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
set -euo pipefail
rm -f /etc/yum.repos.d/*.repo
cp /tmp/ustc.repo /etc/yum.repos.d/ustc.repo

mkdir -p /target/etc/yum.repos.d /target/usr/share/pki/rpm-gpg
cp -a /usr/share/pki/rpm-gpg/RPM-GPG-KEY-fedora-45-* /target/usr/share/pki/rpm-gpg/ || true
cp /tmp/ustc.repo /target/etc/yum.repos.d/ustc.repo

PKGS=(
  # Core OS & Fedora native Live suite
  basesystem fedora-release systemd systemd-udev systemd-pam kbd tzdata
  dracut dracut-live dracut-squash dracut-config-generic livesys-scripts
  kernel kernel-modules linux-firmware
  e2fsprogs dosfstools ntfs-3g exfatprogs squashfs-tools zstd util-linux
  zram-generator chrony
  sudo passwd shadow-utils

  # Core CLI & Network
  iproute net-tools procps-ng psmisc usbutils pciutils htop
  curl wget2-wget 7zip unzip tar gzip xz bzip2 rsync
  vim-minimal bash-completion openssh-clients less which findutils grep sed gawk
  polkit dbus-broker dbus-x11 gnome-keyring
  NetworkManager NetworkManager-wifi network-manager-applet wpa_supplicant rfkill

  # VMware & Xorg graphics
  open-vm-tools-desktop
  xorg-x11-server-Xorg xorg-x11-drv-libinput xorg-x11-drv-qxl
  xorg-x11-drv-amdgpu xorg-x11-drv-intel xorg-x11-drv-nouveau xorg-x11-drv-vmware
  xorg-x11-xinit xinput xdpyinfo xrandr mesa-dri-drivers
  xdg-utils xdg-user-dirs xterm

  # MATE desktop core (ubuntu-pe base, lean — no mate-themes/mate-user-guide bloat)
  mate-session-manager marco caja caja-open-terminal engrampa
  mate-terminal pluma eom mate-system-monitor mate-calc
  mate-control-center mate-settings-daemon mate-notification-daemon
  mate-desktop mate-screenshot mate-media mate-polkit mate-menus
  lightdm lightdm-gtk
  gtk3 libwnck3 harfbuzz gtk-murrine-engine gtk2-engines
  hicolor-icon-theme adwaita-icon-theme libcanberra-gtk3 sound-theme-freedesktop zenity

  # Papirus icons (Light + Dark)
  papirus-icon-theme papirus-icon-theme-dark

  # Chinese locale, lean fonts (WenQuanYi), and ultra-light fcitx v4 IME (saves 350+ MiB over qt6-qtwebengine!)
  glibc-langpack-zh glibc-langpack-en
  wqy-microhei-fonts wqy-zenhei-fonts
  fcitx fcitx-pinyin fcitx-table fcitx-gtk2 fcitx-gtk3 fcitx-qt5 fcitx-configtool fcitx-ui-light

  # Audio
  pipewire wireplumber pipewire-pulseaudio alsa-utils pavucontrol

  # Extra lightweight apps & ubuntu-pe tool deps
  geany alacritty gparted viewnior mtpaint mpv
  gvfs gvfs-mtp gvfs-gphoto2 gvfs-afc
  libmtp libimobiledevice-utils ifuse libgphoto2
  python3 python3-gobject python3-cairo python3-hivex

  # Calamares graphical installer & bootloader tools
  calamares grub2-pc grub2-efi-x64 grub2-tools shim-x64 efibootmgr os-prober btrfs-progs
)

dnf5 -y \
  --installroot=/target \
  --releasever=45 \
  --use-host-config \
  --setopt=keepcache=True \
  --setopt=install_weak_deps=False \
  --setopt=tsflags=nodocs \
  --exclude=google-noto-sans-cjk-fonts \
  --exclude=qt6-qtwebengine \
  --exclude=qt6-qtpdf \
  --exclude=webkitgtk6.0 \
  --exclude=yelp \
  --exclude=yelp-libs \
  --exclude=mate-user-guide \
  --exclude=mate-themes \
  --exclude=f40-backgrounds-base \
  --exclude=f45-backgrounds-base \
  install "${PKGS[@]}" || {
    echo "Strict exclude retry without optional excludes..."
    dnf5 -y \
      --installroot=/target \
      --releasever=45 \
      --use-host-config \
      --setopt=keepcache=True \
      --setopt=install_weak_deps=False \
      --setopt=tsflags=nodocs \
      install "${PKGS[@]}"
  }

# Remove unneeded bloat if pulled weakly
dnf5 -y --installroot=/target --releasever=45 remove yelp yelp-libs mate-user-guide f40-backgrounds-base f45-backgrounds-base google-noto-sans-cjk-fonts 2>/dev/null || true

rm -rf /target/var/cache/libdnf5/* /target/var/cache/dnf/* /target/tmp/*
echo "=== V4 ROOTFS SIZE AFTER DNF ==="
du -sh /target
echo "=== CHECK TOP 20 LARGEST RPMS ==="
rpm --root=/target -qa --qf "%{SIZE} %{NAME}\n" | sort -rn | head -n 20 | awk "{printf \"%6.1f MiB  %s\n\", \$1/1048576, \$2}"
'

echo "=== [3/5] Installing patched vala-panel2, Win10 Light/Dark themes, wallpapers, and China-friendly configs ==="
# Patched vala-panel2 (no pkill pipewire loop, fixed sound menu, fcitx-configtool)
sudo cp -a "$WORK/vala-panel2-out/install-root/." "$ROOTFS/"
sudo rm -f "$ROOTFS/usr/share/glib-2.0/schemas/org.mate.vala-compat.gschema.xml"

# Win10 Light & Dark ready-made GTK3/GTK2/Marco themes (strip .git and unused DE folders)
sudo mkdir -p "$ROOTFS/usr/share/themes"
for th in Windows-10 Windows-10-Dark; do
  sudo rm -rf "$ROOTFS/usr/share/themes/$th"
  sudo cp -a "$WORK/win10-themes/$th" "$ROOTFS/usr/share/themes/$th"
  sudo rm -rf "$ROOTFS/usr/share/themes/$th/.git" \
              "$ROOTFS/usr/share/themes/$th/cinnamon" \
              "$ROOTFS/usr/share/themes/$th/gnome-shell" \
              "$ROOTFS/usr/share/themes/$th/openbox-3" \
              "$ROOTFS/usr/share/themes/$th/unity" \
              "$ROOTFS/usr/share/themes/$th/xfce-notify-4.0" \
              "$ROOTFS/usr/share/themes/$th/xfwm4" \
              "$ROOTFS/usr/share/themes/$th/extra-icons"
done

# Fix index.theme metadata to match our installed Papirus icons & DMZ cursors
sudo tee "$ROOTFS/usr/share/themes/Windows-10/index.theme" > /dev/null << 'EOF'
[Desktop Entry]
Type=X-GNOME-Metatheme
Name=Windows-10
Comment=Windows 10 Light Theme
Encoding=UTF-8

[X-GNOME-Metatheme]
GtkTheme=Windows-10
MetacityTheme=Windows-10
IconTheme=Papirus
CursorTheme=DMZ-Black
ButtonLayout=menu:minimize,maximize,close
EOF

sudo tee "$ROOTFS/usr/share/themes/Windows-10-Dark/index.theme" > /dev/null << 'EOF'
[Desktop Entry]
Type=X-GNOME-Metatheme
Name=Windows-10-Dark
Comment=Windows 10 Dark Theme
Encoding=UTF-8

[X-GNOME-Metatheme]
GtkTheme=Windows-10-Dark
GtkColorScheme=prefer-dark
MetacityTheme=Windows-10-Dark
IconTheme=Papirus-Dark
CursorTheme=DMZ-White
ButtonLayout=menu:minimize,maximize,close
EOF

# DMZ cursors only (tiny ~3.6M total, skip heavy Humanity/ubuntu-mono/Ambiance!)
sudo mkdir -p "$ROOTFS/usr/share/icons"
for cur in DMZ-Black DMZ-White; do
  if [ -d "$WORK/themes-ext/root/usr/share/icons/$cur" ]; then
    sudo cp -a "$WORK/themes-ext/root/usr/share/icons/$cur" "$ROOTFS/usr/share/icons/"
  fi
done

# Dual generated Win10-inspired Light & Dark wallpapers
sudo mkdir -p "$ROOTFS/usr/share/backgrounds"
sudo cp -f "$WORK/v4-assets/backgrounds/win10-dark.jpg" "$ROOTFS/usr/share/backgrounds/win10-dark.jpg"
sudo cp -f "$WORK/v4-assets/backgrounds/win10-light.jpg" "$ROOTFS/usr/share/backgrounds/win10-light.jpg"
sudo chmod 0644 "$ROOTFS/usr/share/backgrounds/win10-dark.jpg" "$ROOTFS/usr/share/backgrounds/win10-light.jpg"

# Port ubuntu-pe lightweight tools & assets
GFC="$WORK/deb-inspect/gfc_ext"
sudo mkdir -p "$ROOTFS/etc/fonts/conf.d" "$ROOTFS/usr/share/ubuntu-classic" "$ROOTFS/usr/share/sounds/midi" "$ROOTFS/usr/share/locale/zh_CN/LC_MESSAGES"
sudo cp -a "$GFC/etc/fonts/conf.d/65-classic-fonts.conf" "$ROOTFS/etc/fonts/conf.d/"
sudo cp -a "$GFC/usr/share/ubuntu-classic/." "$ROOTFS/usr/share/ubuntu-classic/"
sudo cp -a "$GFC/usr/share/sounds/midi/." "$ROOTFS/usr/share/sounds/midi/"
sudo cp -a "$GFC/usr/share/icons/hicolor/." "$ROOTFS/usr/share/icons/hicolor/"
sudo cp -a "$GFC/usr/share/locale/zh_CN/LC_MESSAGES/gparted-ui.mo" "$ROOTFS/usr/share/locale/zh_CN/LC_MESSAGES/"

# Ported ubuntu-pe scripts
for bin in apply-system-theme classic-player imageviewer mount.ios mspaint mtpfs-mount regedit upower-manager volctl xscreensaver-command; do
  sudo cp -a "$GFC/usr/bin/$bin" "$ROOTFS/usr/bin/"
  sudo chmod 0755 "$ROOTFS/usr/bin/$bin"
done
sudo ln -sf /usr/bin/apply-system-theme "$ROOTFS/usr/bin/update-system-theme"

# Clean classic-player (use mpv directly)
sudo tee "$ROOTFS/usr/bin/classic-player" > /dev/null << 'EOF'
#!/bin/bash
if [ -z "$1" ]; then
  exec mpv --player-operation-mode=pseudo-gui
fi
exec mpv --player-operation-mode=pseudo-gui "$1"
EOF
sudo chmod 0755 "$ROOTFS/usr/bin/classic-player"

# Hardened volctl (handles [MUTED] and missing sinks cleanly)
sudo tee "$ROOTFS/usr/bin/volctl" > /dev/null << 'EOF'
#!/bin/bash
SOUND=/usr/share/sounds/freedesktop/stereo/audio-volume-change.oga
if command -v wpctl >/dev/null 2>&1; then
  SINK='@DEFAULT_AUDIO_SINK@'
  if ! wpctl get-volume "$SINK" >/dev/null 2>&1; then
    [ "$#" -eq 0 ] && echo "Volume Scale: 0"
    exit 0
  fi
  if [ "$#" -eq 0 ]; then
    VAL=$(wpctl get-volume "$SINK" 2>/dev/null | awk '{printf "%.0f", $2 * 100}')
    echo "Volume Scale: ${VAL:-0}"
  elif [ "$1" = "+" ]; then
    wpctl set-mute "$SINK" 0 >/dev/null 2>&1 || true
    wpctl set-volume "$SINK" '10%+' >/dev/null 2>&1 || true
    paplay "$SOUND" >/dev/null 2>&1 || true
  elif [ "$1" = "-" ]; then
    wpctl set-mute "$SINK" 0 >/dev/null 2>&1 || true
    wpctl set-volume "$SINK" '10%-' >/dev/null 2>&1 || true
    paplay "$SOUND" >/dev/null 2>&1 || true
  elif [ "$1" = ":" ]; then
    wpctl set-mute "$SINK" 0 >/dev/null 2>&1 || true
  fi
  exit 0
fi
exit 0
EOF
sudo chmod 0755 "$ROOTFS/usr/bin/volctl"

# Win10 taskbar CSS for Dark & Light modes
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
.-panel-icon-button,
.-panel-button,
button {
    color: #f0f4f9;
    border-radius: 2px;
}
.-panel-launch-button:hover,
.-panel-icon-button:hover,
.-panel-button:hover {
    background-color: rgba(255, 255, 255, 0.12);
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
.-panel-icon-button,
.-panel-button,
button {
    color: #18202c;
    border-radius: 2px;
}
.-panel-launch-button:hover,
.-panel-icon-button:hover,
.-panel-button:hover {
    background-color: rgba(0, 120, 212, 0.14);
}
EOF

# 1-Click Light / Dark theme switcher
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
if [ "$TARGET" = "light" ]; then
  gsettings set org.mate.interface gtk-theme 'Windows-10'
  gsettings set org.mate.interface icon-theme 'Papirus'
  gsettings set org.mate.Marco.general theme 'Windows-10'
  gsettings set org.mate.peripherals-mouse cursor-theme 'DMZ-Black'
  gsettings set org.mate.background picture-filename '/usr/share/backgrounds/win10-light.jpg'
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
  if [ -f "$VP_CONF" ]; then
    sed -i "s|^is-dark=.*|is-dark=true|; s|^css=.*|css='/usr/share/ubuntu-classic/panel-dark.css'|; s|^font-color=.*|font-color='rgb(240,244,249)'|; s|^background-color=.*|background-color='rgb(20,26,36)'|" "$VP_CONF"
  fi
  echo "dark" > "$STATE_FILE"
fi
marco-message reload-theme >/dev/null 2>&1 || true
if pgrep -x vala-panel >/dev/null 2>&1; then
  pkill -x vala-panel || true
  sleep 0.3
  nohup vala-panel >/dev/null 2>&1 &
fi
command -v notify-send >/dev/null 2>&1 && notify-send "主题已切换" "当前模式：$([ "$TARGET" = "dark" ] && echo "暗色 Win10" || echo "亮色 Win10")" || true
EOF
sudo chmod 0755 "$ROOTFS/usr/bin/switch-theme"

# Port desktop entries (skip dead/browser-only entries)
for df in classic-player.desktop imageviewer.desktop mspaint.desktop notepad.desktop regedit.desktop sound-test.desktop; do
  if [ -f "$GFC/usr/share/applications/$df" ]; then
    sudo cp -a "$GFC/usr/share/applications/$df" "$ROOTFS/usr/share/applications/"
  fi
done

sudo tee "$ROOTFS/usr/share/applications/switch-theme.desktop" > /dev/null << 'EOF'
[Desktop Entry]
Type=Application
Name=Switch Light/Dark Theme
Name[zh_CN]=切换亮/暗主题
Comment=Toggle between Windows-10 Light and Dark themes
Comment[zh_CN]=在亮色与暗色 Win10 主题间一键切换
Exec=/usr/bin/switch-theme
Icon=preferences-desktop-theme
Categories=Settings;DesktopSettings;
EOF

# /etc/skel configs (China-friendly, Win10 Dark default, Fedora logo!)
sudo mkdir -p "$ROOTFS/etc/skel/.config/alacritty" "$ROOTFS/etc/skel/.config/geany" "$ROOTFS/etc/skel/.config/mpv/scripts" "$ROOTFS/etc/skel/.config/viewnior" "$ROOTFS/etc/skel/.config/vala-panel" "$ROOTFS/etc/skel/.config/fcitx/conf" "$ROOTFS/etc/xdg/vala-panel"
sudo cp -a "$GFC/etc/skel/.config/alacritty/alacritty.toml" "$ROOTFS/etc/skel/.config/alacritty/"
sudo cp -a "$GFC/etc/skel/.config/geany/geany.conf" "$ROOTFS/etc/skel/.config/geany/"
sudo cp -a "$GFC/etc/skel/.config/mpv/scripts/visualizer.lua" "$ROOTFS/etc/skel/.config/mpv/scripts/"
sudo cp -a "$GFC/etc/skel/.config/viewnior/viewnior.conf" "$ROOTFS/etc/skel/.config/viewnior/"
sudo cp -a "$GFC/etc/skel/.config/user-dirs.dirs" "$ROOTFS/etc/skel/.config/"
echo "dark" | sudo tee "$ROOTFS/etc/skel/.config/fedora-pe-theme" > /dev/null

# fcitx v4 profile: English default, Ctrl+Space toggles Pinyin!
sudo tee "$ROOTFS/etc/skel/.config/fcitx/profile" > /dev/null << 'EOF'
[Profile]
IMName=fcitx-keyboard-us
EnabledIMList=fcitx-keyboard-us:True,pinyin:True
EOF
sudo tee "$ROOTFS/etc/skel/.config/fcitx/config" > /dev/null << 'EOF'
[Hotkey]
TriggerKey=CTRL_SPACE
EOF

# Win10-style vala-panel2 config with Fedora logo!
sudo tee "$ROOTFS/etc/skel/.config/vala-panel/default" > /dev/null << 'EOF'
[core-version-1]
units=['sep3', 'sep2', 'toplevel1', 'sep1', 'sound', 'clock', 'menu', 'tlist', 'launcher', 'monitor', 'showdesk']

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
height=34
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
size=4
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
size=10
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

[monitor]
object-type='applet'
plugin-type='org.valapanel.monitors'
toplevel-id='toplevel1'
pack-type='end'
position=1
display-cpu-monitor=true
display-swap-monitor=false
ram-width=20
cpu-width=20
click-action='mate-system-monitor'

[sound]
object-type='applet'
plugin-type='org.valapanel.sound'
toplevel-id='toplevel1'
pack-type='end'
position=2

[clock]
toplevel-id='toplevel1'
plugin-type='org.valapanel.clock'
clock-format=' %m/%d %a %H:%M '
tooltip-format='%Y-%m-%d %A %H:%M:%S'
bold-font=false
position=3
object-type='applet'
pack-type='end'

[showdesk]
icon='desktop'
toplevel-id='toplevel1'
plugin-type='org.valapanel.wincmd'
position=4
left-button-command='iconify'
middle-button-command='shade'
toggle-iconify-and-shade=true
object-type='applet'
pack-type='end'
EOF
sudo cp -a "$ROOTFS/etc/skel/.config/vala-panel/default" "$ROOTFS/etc/xdg/vala-panel/default"

# Move vala-panel out of required-components so mate-session NEVER hangs 30s waiting for SM register!
sudo tee "$ROOTFS/usr/share/applications/org.valapanel.application.desktop" > /dev/null << 'EOF'
[Desktop Entry]
Type=Application
Name=Vala Panel
GenericName[zh_CN]=桌面面板
GenericName[zh_TW]=桌面面板
GenericName=Desktop Panel
Categories=System;Monitor;
Exec=vala-panel
Icon=vala-panel
NoDisplay=true
EOF

sudo mkdir -p "$ROOTFS/etc/xdg/autostart"
sudo tee "$ROOTFS/etc/xdg/autostart/vala-panel.desktop" > /dev/null << 'EOF'
[Desktop Entry]
Type=Application
Name=Vala Panel
Exec=vala-panel
OnlyShowIn=MATE;
NoDisplay=true
X-MATE-Autostart-Phase=Applications
X-MATE-Autostart-Notify=false
X-MATE-AutoRestart=true
EOF

sudo cp -a "$GFC/etc/xdg/autostart/apply-system-theme.desktop" "$ROOTFS/etc/xdg/autostart/"
sudo cp -a "$GFC/etc/xdg/autostart/upower-manager.desktop" "$ROOTFS/etc/xdg/autostart/"
# Start lightweight fcitx v4 cleanly on login (only 1 autostart entry!)
sudo tee "$ROOTFS/etc/xdg/autostart/fcitx-autostart.desktop" > /dev/null << 'EOF'
[Desktop Entry]
Type=Application
Name=Fcitx Input Method
Exec=fcitx -d
OnlyShowIn=MATE;
NoDisplay=true
EOF

# Do NOT duplicate caja! mate-session launches /usr/bin/caja once via required-components.filemanager='caja'.
sudo rm -f "$ROOTFS/etc/xdg/autostart/caja-desktop.desktop"

# GSchema defaults (Win10 Dark + Papirus-Dark + GBK/UTF-8 auto-detect + panel='' to avoid 30s hang!)
sudo tee "$ROOTFS/usr/share/glib-2.0/schemas/90_fedora-pe-win10.gschema.override" > /dev/null << 'EOF'
[org.mate.sound]
event-sounds=true
theme-name="freedesktop"

[org.mate.session.required-components]
panel=''
filemanager='caja'
windowmanager='marco'

[org.mate.NotificationDaemon]
theme='coco'

[org.mate.Marco.global-keybindings]
panel-main-menu='<Alt>F3'
run-command-1='<Alt>F1'
run-command-2='<Alt>9'
run-command-3='<Alt>0'

[org.mate.Marco.keybinding-commands]
command-1='vala-panel -c menu'
command-2='volctl -'
command-3='volctl +'
command-window-screenshot='mate-screenshot -a'

[org.mate.eom.ui]
sidebar=false

[org.gnome.desktop.interface]
font-name="WenQuanYi Micro Hei 10"
document-font-name="WenQuanYi Micro Hei 10"
monospace-font-name="WenQuanYi Micro Hei Mono 10"

[org.mate.interface]
gtk-theme='Windows-10-Dark'
icon-theme='Papirus-Dark'
font-name='WenQuanYi Micro Hei 10'
document-font-name='WenQuanYi Micro Hei 10'
monospace-font-name='WenQuanYi Micro Hei Mono 10'
gtk-decoration-layout='menu:minimize,maximize,close'

[org.mate.Marco.general]
num-workspaces=1
compositing-manager=false
center-new-windows=true
button-layout='menu:minimize,maximize,close'
titlebar-font='WenQuanYi Micro Hei 10'
theme='Windows-10-Dark'
show-tab-border=true

[org.mate.terminal.profile]
allow-bold=true

[org.mate.pluma]
create-backup-copy=false
tabs-size=4
auto-indent=true
display-line-numbers=true
display-right-margin=false
bracket-matching=true
highlight-current-line=true
use-default-font=true
color-scheme='oblivion'
wrap-mode='GTK_WRAP_NONE'
enable-space-drawer-tab='show-all'
auto-detected-encodings=['UTF-8', 'GB18030', 'GBK', 'GB2312', 'BIG5', 'CURRENT', 'ISO-8859-15']

[org.mate.background]
primary-color='#0b1a2e'
secondary-color='#122b4a'
picture-options='zoom'
picture-filename='/usr/share/backgrounds/win10-dark.jpg'

[org.mate.caja.preferences]
use-iec-units=true

[org.mate.caja.desktop]
volumes-visible=true
trash-icon-visible=false
home-icon-visible=true
computer-icon-visible=false
font='WenQuanYi Micro Hei 10'

[org.mate.engrampa.general]
compression-level='maximum'

[org.mate.peripherals-mouse]
cursor-theme='DMZ-White'
EOF

# Environment for fcitx v4
sudo tee "$ROOTFS/etc/profile.d/fcitx.sh" > /dev/null << 'EOF'
export GTK_IM_MODULE=fcitx
export QT_IM_MODULE=fcitx
export XMODIFIERS=@im=fcitx
EOF
sudo mkdir -p "$ROOTFS/etc/X11/xinit/xinitrc.d"
sudo tee "$ROOTFS/etc/X11/xinit/xinitrc.d/95-fcitx.sh" > /dev/null << 'EOF'
#!/bin/sh
export GTK_IM_MODULE=fcitx
export QT_IM_MODULE=fcitx
export XMODIFIERS=@im=fcitx
EOF
sudo chmod 0755 "$ROOTFS/etc/X11/xinit/xinitrc.d/95-fcitx.sh"

# LightDM config (Win10 Dark + Papirus-Dark + live autologin)
sudo mkdir -p "$ROOTFS/etc/lightdm/lightdm-gtk-greeter.conf.d" "$ROOTFS/etc/lightdm/lightdm.conf.d"
sudo tee "$ROOTFS/etc/lightdm/lightdm-gtk-greeter.conf.d/90_fedora-pe.conf" > /dev/null << 'EOF'
[greeter]
background=/usr/share/backgrounds/win10-dark.jpg
theme-name = Windows-10-Dark
icon-theme-name = Papirus-Dark
font-name = WenQuanYi Micro Hei 10
indicators = ~host;~spacer;~session;~clock;~power
cursor-theme-name = DMZ-White
xft-dpi = 96
EOF
sudo tee "$ROOTFS/etc/lightdm/lightdm.conf.d/40-base.conf" > /dev/null << 'EOF'
[Seat:*]
allow-guest=false
greeter-show-manual-login=true
greeter-hide-users=false
user-session=mate
EOF
sudo tee "$ROOTFS/etc/lightdm/lightdm.conf.d/50-live-autologin.conf" > /dev/null << 'EOF'
[Seat:*]
allow-guest=false
greeter-show-manual-login=true
greeter-hide-users=false
autologin-user=live
autologin-user-timeout=0
autologin-session=mate
user-session=mate
EOF

# China-friendly system defaults (USTC dnf5, LOCAL RTC for Windows dual-boot/VMware, Aliyun NTP, zram!)
sudo tee "$ROOTFS/etc/dnf/dnf.conf" > /dev/null << 'EOF'
[main]
gpgcheck=True
installonly_limit=3
clean_requirements_on_remove=True
best=False
skip_if_unavailable=True
fastestmirror=True
max_parallel_downloads=10
EOF

echo "fedora-live" | sudo tee "$ROOTFS/etc/hostname" > /dev/null
sudo tee "$ROOTFS/etc/hosts" > /dev/null << 'EOF'
127.0.0.1   localhost localhost.localdomain fedora-live
::1         localhost localhost.localdomain fedora-live
EOF
sudo tee "$ROOTFS/etc/locale.conf" > /dev/null << 'EOF'
LANG=zh_CN.UTF-8
EOF
sudo tee "$ROOTFS/etc/vconsole.conf" > /dev/null << 'EOF'
KEYMAP=us
EOF
# LOCAL hardware clock so Windows dual-boot and VMware never drift +8 hours!
sudo tee "$ROOTFS/etc/adjtime" > /dev/null << 'EOF'
0.0 0 0.0
0
LOCAL
EOF
# China NTP servers
sudo tee "$ROOTFS/etc/chrony.conf" > /dev/null << 'EOF'
server ntp.aliyun.com iburst
server cn.pool.ntp.org iburst
driftfile /var/lib/chrony/drift
makestep 1.0 3
EOF
# Low-RAM compressed swap via zram-generator (great for 1-2GB RAM PCs!)
sudo tee "$ROOTFS/etc/systemd/zram-generator.conf" > /dev/null << 'EOF'
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100
EOF
sudo tee "$ROOTFS/etc/selinux/config" > /dev/null << 'EOF'
SELINUX=disabled
SELINUXTYPE=targeted
EOF
: | sudo tee "$ROOTFS/etc/fstab" > /dev/null
sudo tee "$ROOTFS/etc/sudoers.d/live" > /dev/null << 'EOF'
live ALL=(ALL) NOPASSWD: ALL
EOF
sudo chmod 0440 "$ROOTFS/etc/sudoers.d/live"

# Disable livesys-scripts so our 'live' user and Win10 configs stay untouched
sudo rm -f "$ROOTFS/etc/systemd/system/multi-user.target.wants/livesys.service" \
           "$ROOTFS/etc/systemd/system/multi-user.target.wants/livesys-late.service"
sudo touch "$ROOTFS/.liveimg-configured"

# Ensure /boot/vmlinuz-<kver> exists
KVER=$(ls -1 "$ROOTFS/lib/modules" | head -n 1)
sudo cp -f "$ROOTFS/lib/modules/$KVER/vmlinuz" "$ROOTFS/boot/vmlinuz-$KVER"

# Calamares wrapper with QT_STYLE_OVERRIDE=Fusion (fixes pure-black sidebar hiding steps!)
sudo tee "$ROOTFS/usr/bin/calamares-live" > /dev/null << 'EOF'
#!/bin/bash
export QT_QPA_PLATFORM=xcb
export QT_STYLE_OVERRIDE=Fusion
export QT_IM_MODULE=fcitx
export XMODIFIERS=@im=fcitx
exec sudo --preserve-env=DISPLAY,XAUTHORITY,DBUS_SESSION_BUS_ADDRESS,LANG,LC_ALL,QT_QPA_PLATFORM,QT_STYLE_OVERRIDE,QT_IM_MODULE,XMODIFIERS /usr/bin/calamares "$@"
EOF
sudo chmod 0755 "$ROOTFS/usr/bin/calamares-live"
sudo sed -i 's|^Exec=.*|Exec=/usr/bin/calamares-live|' "$ROOTFS/usr/share/applications/calamares.desktop"

# External post-install script (fixes Calamares shellprocess $kv/$kver variable bug permanently!)
sudo tee "$ROOTFS/usr/libexec/fedora-pe-postinstall.sh" > /dev/null << 'EOF'
#!/bin/bash
set -euo pipefail
rm -f /.liveimg-configured
rm -f /etc/sudoers.d/live
rm -f /etc/lightdm/lightdm.conf.d/50-live-autologin.conf
rm -f /usr/share/applications/calamares.desktop /usr/bin/calamares-live
rm -rf /etc/calamares
systemctl disable livesys.service livesys-late.service 2>/dev/null || true
systemctl enable chronyd.service 2>/dev/null || true

# Ensure LOCAL RTC for Windows dual-boot / China users
cat > /etc/adjtime << 'ADJ'
0.0 0 0.0
0
LOCAL
ADJ

# Copy kernel and regenerate clean non-live initramfs for target disk
for kv in /lib/modules/*; do
  if [ -f "$kv/vmlinuz" ]; then
    kver=$(basename "$kv")
    cp -f "$kv/vmlinuz" "/boot/vmlinuz-$kver"
    dracut -f --no-hostonly "/boot/initramfs-$kver.img" "$kver"
  fi
done
rm -f /usr/libexec/fedora-pe-postinstall.sh
EOF
sudo chmod 0755 "$ROOTFS/usr/libexec/fedora-pe-postinstall.sh"

# Calamares configs + custom readable branding (no black sidebar!)
sudo mkdir -p "$ROOTFS/etc/calamares/modules" "$ROOTFS/etc/calamares/branding/fedora-pe"
sudo cp -a "$ROOTFS/usr/share/calamares/branding/auto/show.qml" "$ROOTFS/etc/calamares/branding/fedora-pe/" || true
sudo tee "$ROOTFS/etc/calamares/branding/fedora-pe/branding.desc" > /dev/null << 'EOF'
---
componentName: fedora-pe
welcomeStyleCalamares: true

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
   sidebarBackground:    "#1B2838"
   sidebarText:          "#E6EEF8"
   sidebarTextSelect:    "#1B2838"
   sidebarTextHighlight: "#0078D4"
EOF

sudo tee "$ROOTFS/etc/calamares/settings.conf" > /dev/null << 'EOF'
---
modules-search: [ local ]

instances:
- id:       livecleanup
  module:   shellprocess
  config:   shellprocess-livecleanup.conf

sequence:
- show:
  - welcome
  - locale
  - keyboard
  - partition
  - users
  - summary
- exec:
  - partition
  - mount
  - unpackfs
  - machineid
  - locale
  - keyboard
  - localecfg
  - luksbootkeyfile
  - dracutlukscfg
  - fstab
  - users
  - removeuser
  - displaymanager
  - networkcfg
  - services-systemd
  - shellprocess@livecleanup
  - grubcfg
  - bootloader
  - umount
- show:
  - finished

branding: fedora-pe
prompt-install: false
dont-chroot: false
oem-setup: false
disable-cancel: false
disable-cancel-during-exec: false
hide-back-and-next-during-exec: false
quit-at-end: false
EOF

sudo tee "$ROOTFS/etc/calamares/modules/locale.conf" > /dev/null << 'EOF'
---
region: "Asia"
zone: "Shanghai"
geoip:
    style: "none"
EOF

sudo tee "$ROOTFS/etc/calamares/modules/unpackfs.conf" > /dev/null << 'EOF'
---
unpack:
    -   source: "/dev/mapper/live-base"
        sourcefs: "ext4"
        destination: ""
EOF

sudo tee "$ROOTFS/etc/calamares/modules/removeuser.conf" > /dev/null << 'EOF'
---
username: live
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
    nonempty: true
    minLength: -1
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

sudo tee "$ROOTFS/etc/calamares/modules/displaymanager.conf" > /dev/null << 'EOF'
---
displaymanagers:
  - lightdm
basicSetup: false
sysconfigSetup: false
lightdm:
  preferred_greeters: ["lightdm-gtk-greeter.desktop"]
EOF

sudo tee "$ROOTFS/etc/calamares/modules/grubcfg.conf" > /dev/null << 'EOF'
---
overwrite: true
prefer_grub_d: false
keep_distributor: false
kernel_params: [ "quiet", "selinux=0" ]
defaults:
    GRUB_TIMEOUT: 5
    GRUB_DEFAULT: "saved"
    GRUB_DISABLE_SUBMENU: true
    GRUB_TERMINAL_OUTPUT: "console"
    GRUB_DISABLE_RECOVERY: false
always_use_defaults: true
EOF

sudo tee "$ROOTFS/etc/calamares/modules/bootloader.conf" > /dev/null << 'EOF'
---
efiBootLoader: "grub"
kernelSearchPath: "/usr/lib/modules"
kernelPattern: "^vmlinuz.*"
loaderEntries:
  - "timeout 5"
  - "console-mode keep"
kernelParams: [ "quiet", "selinux=0" ]
grubInstall: "grub2-install"
grubMkconfig: "grub2-mkconfig"
grubCfg: "/boot/grub2/grub.cfg"
grubProbe: "grub2-probe"
efiBootMgr: "efibootmgr"
efiBootloaderId: "FedoraPE"
installEFIFallback: true
EOF

sudo tee "$ROOTFS/etc/calamares/modules/shellprocess-livecleanup.conf" > /dev/null << 'EOF'
---
dontChroot: false
timeout: 300
script:
    - "/usr/libexec/fedora-pe-postinstall.sh"
EOF

sudo tee "$ROOTFS/etc/calamares/modules/services-systemd.conf" > /dev/null << 'EOF'
---
units:
  - name: "NetworkManager"
    action: "enable"
    mandatory: false
  - name: "lightdm"
    action: "enable"
    mandatory: false
  - name: "vmtoolsd"
    action: "enable"
    mandatory: false
  - name: "livesys"
    action: "disable"
    mandatory: false
  - name: "livesys-late"
    action: "disable"
    mandatory: false
EOF

echo "=== [4/5] Configuring inside chroot (user live, caches, services, speed/YAML/ldd checks) ==="
sudo podman run --rm --privileged --network=none \
  -v "$ROOTFS:/target:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
set -euo pipefail
mount --rbind /dev /target/dev && mount --make-rslave /target/dev
mount -t proc proc /target/proc
mount -t sysfs sys /target/sys
cleanup() {
  umount -R /target/dev 2>/dev/null || true
  umount /target/proc 2>/dev/null || true
  umount /target/sys 2>/dev/null || true
}
trap cleanup EXIT

chroot /target /bin/bash -c "
set -euo pipefail
id live >/dev/null 2>&1 || useradd -m -G wheel -s /bin/bash -c \"Live User\" live
echo \"live:live\" | chpasswd
echo \"root:live\" | chpasswd
cp -a /etc/skel/. /home/live/
cp -f /usr/share/applications/calamares.desktop /home/live/calamares.desktop
cp -f /usr/share/applications/switch-theme.desktop /home/live/switch-theme.desktop
chmod 0755 /home/live/calamares.desktop /home/live/switch-theme.desktop
chown -R live:live /home/live

ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime
ldconfig
touch /etc/.updated /var/.updated
systemd-hwdb update || true
glib-compile-schemas /usr/share/glib-2.0/schemas
fc-cache -f || true
for d in /usr/share/icons/Papirus /usr/share/icons/Papirus-Dark /usr/share/icons/hicolor; do
  if [ -f \"\$d/index.theme\" ]; then gtk-update-icon-cache -f -q \"\$d\" || true; fi
done
[ -e /usr/share/locale/zh_CN/LC_MESSAGES/gparted.mo ] || ln -sf gparted-ui.mo /usr/share/locale/zh_CN/LC_MESSAGES/gparted.mo

systemctl set-default graphical.target
systemctl enable lightdm.service NetworkManager.service vmtoolsd.service || true
# Trim unnecessary background services for low RAM & fast boot!
systemctl disable systemd-homed.service systemd-homed-activate.service systemd-oomd.service systemd-oomd.socket remote-cryptsetup.target remote-veritysetup.target chronyd.service 2>/dev/null || true

echo \"=== VERIFY GSETTINGS ===\"
gsettings get org.mate.interface gtk-theme
gsettings get org.mate.interface icon-theme
gsettings get org.mate.Marco.general theme
gsettings get org.mate.background picture-filename
gsettings get org.mate.session.required-components panel
echo \"=== VERIFY LDD ===\"
ldd /usr/bin/vala-panel /usr/lib64/libvalapanel.so.0.5.1 /usr/lib64/vala-panel/applets/*.so 2>&1 | grep \"not found\" || echo \"ALL_VP2_LIBS_OK\"
echo \"=== VERIFY PYTHON ===\"
python3 -c \"import gi, cairo, hivex; gi.require_version(\\\"Gtk\\\", \\\"3.0\\\"); from gi.repository import Gtk, Gdk, GdkPixbuf, Pango, PangoCairo; print(\\\"ALL_PY_OK\\\")\"
echo \"=== VERIFY TOOLS ===\"
which mate-session marco caja lightdm vala-panel fcitx fcitx-configtool calamares grub2-install efibootmgr mount.ntfs-3g mkfs.exfat switch-theme
"
rm -rf /target/var/cache/libdnf5/* /target/var/cache/dnf/* /target/tmp/*
echo "=== FINAL V4 ROOTFS SIZE ==="
du -sh /target
'

echo "=== [5/5] Validating Calamares YAML ==="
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

echo "=== NOW BUILDING V4 HYBRID LIVE ISO ==="
bash -c "sed 's/\r$//' /mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch/02_build_iso.sh | bash"
