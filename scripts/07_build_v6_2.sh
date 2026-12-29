#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
CACHE=$WORK/fedora-cache

echo "=== [1/5] Replacing epiphany (if installed) and removing duplicates/Win-PE tools, installing Firefox ==="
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
  remove epiphany epiphany-runtime alacritty xterm geany geany-libgeany viewnior mtpaint python3-hivex hivex-libs || true

dnf5 -y \
  --installroot=/target \
  --releasever=45 \
  --use-host-config \
  --setopt=keepcache=True \
  --setopt=install_weak_deps=False \
  --setopt=tsflags=nodocs \
  install firefox

rm -rf /target/var/cache/libdnf5/* /target/var/cache/dnf/* /target/tmp/*

chroot /target /bin/bash -c "
set -euo pipefail
which firefox mate-terminal pluma eom mpv pavucontrol caja vala-panel stalonetray fcitx calamares lightdm mate-session mate-system-monitor btrfs snapper btrfs-assistant mount.ntfs-3g mkfs.exfat
"
'

echo "=== [2/5] Removing ubuntu-pe Win/duplicate scripts & leftover dotconfigs ==="
sudo rm -f \
  "$ROOTFS/usr/bin/regedit" "$ROOTFS/usr/share/applications/regedit.desktop" \
  "$ROOTFS/usr/bin/notepad" "$ROOTFS/usr/share/applications/notepad.desktop" \
  "$ROOTFS/usr/bin/imageviewer" "$ROOTFS/usr/share/applications/imageviewer.desktop" \
  "$ROOTFS/usr/bin/mspaint" "$ROOTFS/usr/share/applications/mspaint.desktop" \
  "$ROOTFS/usr/bin/classic-player" "$ROOTFS/usr/share/applications/classic-player.desktop" \
  "$ROOTFS/usr/share/applications/sound-test.desktop" \
  "$ROOTFS/usr/share/ubuntu-classic/supaplex.html"
sudo rm -rf \
  "$ROOTFS/etc/skel/.config/alacritty" "$ROOTFS/home/live/.config/alacritty" \
  "$ROOTFS/etc/skel/.config/geany" "$ROOTFS/home/live/.config/geany" \
  "$ROOTFS/etc/skel/.config/viewnior" "$ROOTFS/home/live/.config/viewnior"

echo "=== [3/5] Fixing XDG user directories & desktop shortcuts ==="
XDG_DIRS='XDG_DESKTOP_DIR="$HOME/桌面"
XDG_DOWNLOAD_DIR="$HOME/下载"
XDG_TEMPLATES_DIR="$HOME/模板"
XDG_PUBLICSHARE_DIR="$HOME/公共"
XDG_DOCUMENTS_DIR="$HOME/文档"
XDG_MUSIC_DIR="$HOME/音乐"
XDG_PICTURES_DIR="$HOME/图片"
XDG_VIDEOS_DIR="$HOME/视频"
'
for base in "$ROOTFS/etc/skel" "$ROOTFS/home/live"; do
  sudo mkdir -p "$base/.config" "$base/桌面" "$base/下载" "$base/模板" "$base/公共" "$base/文档" "$base/音乐" "$base/图片" "$base/视频"
  printf '%s' "$XDG_DIRS" | sudo tee "$base/.config/user-dirs.dirs" > /dev/null
  echo "zh_CN" | sudo tee "$base/.config/user-dirs.locale" > /dev/null
done

# Put Firefox + Switch Theme on desktop for ALL users (/etc/skel/桌面 and /home/live/桌面)
FF_DESKTOP=$(find "$ROOTFS/usr/share/applications" -iname '*firefox*.desktop' | head -n 1)
echo "Found browser desktop: $FF_DESKTOP"
EPI_BASE=$(basename "$FF_DESKTOP")

for base in "$ROOTFS/etc/skel" "$ROOTFS/home/live"; do
  sudo rm -f "$base/桌面/"*epiphany*.desktop
  sudo cp -f "$FF_DESKTOP" "$base/桌面/$EPI_BASE"
  sudo chmod +x "$base/桌面/$EPI_BASE"
done

# Move stray .desktop files from /home/live root into /home/live/桌面 and copy switch-theme to /etc/skel/桌面
if [ -f "$ROOTFS/home/live/switch-theme.desktop" ]; then
  sudo mv -f "$ROOTFS/home/live/switch-theme.desktop" "$ROOTFS/home/live/桌面/switch-theme.desktop"
  sudo cp -f "$ROOTFS/home/live/桌面/switch-theme.desktop" "$ROOTFS/etc/skel/桌面/switch-theme.desktop"
  sudo chmod +x "$ROOTFS/etc/skel/桌面/switch-theme.desktop" "$ROOTFS/home/live/桌面/switch-theme.desktop"
fi
if [ -f "$ROOTFS/home/live/calamares.desktop" ]; then
  sudo mv -f "$ROOTFS/home/live/calamares.desktop" "$ROOTFS/home/live/桌面/calamares.desktop"
  sudo chmod +x "$ROOTFS/home/live/桌面/calamares.desktop"
fi

echo "=== [4/5] Updating vala-panel taskbar launchers (browser + trimmed apps + two-line clock) ==="
sudo tee "$ROOTFS/etc/skel/.config/vala-panel/default" > /dev/null << EOF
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
launch-buttons=['$EPI_BASE', 'caja-browser.desktop', 'pluma.desktop', 'mate-terminal.desktop', 'eom.desktop', 'mate-calc.desktop', 'switch-theme.desktop']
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
clock-format='   %H:%M%n%Y/%m/%d'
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
sudo cp -f "$ROOTFS/etc/skel/.config/vala-panel/default" "$ROOTFS/home/live/.config/vala-panel/default"
sudo chown -R 1000:1000 "$ROOTFS/home/live"

echo "=== [5/5] Double-checking rootfs desktop & building v6.2 ISO (keeping Papirus + zstd -6) ==="
sudo ls -la "$ROOTFS/etc/skel/桌面" "$ROOTFS/home/live/桌面"
bash -c "sed 's/\r$//' /mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch/02_build_iso.sh | bash"
