#!/usr/bin/env bash
set -euo pipefail
R=/home/yxl/distro-work/rootfs
WORK=/home/yxl/distro-work

echo "=== [1/6] Quick check of calamares CLI flag & extra /etc files ==="
sudo podman run --rm --network=none -v "$R:/target:ro" registry.fedoraproject.org/fedora:45 \
  env QT_QPA_PLATFORM=offscreen chroot /target /usr/bin/calamares --help 2>&1 | head -n 30 || true
echo "--- calamares-live refs ---"
grep -rn "calamares-live" "$R/etc" "$R/usr/share/applications" "$R/usr/libexec" "$R/var/lib/livesys" 2>/dev/null || true
echo "--- extra /etc files ---"
for f in etc/locale.conf etc/vconsole.conf etc/systemd/zram-generator.conf etc/lightdm/lightdm.conf.d/40-base.conf etc/dnf/dnf.conf etc/profile.d/fcitx.sh; do
  if [ -e "$R/$f" ]; then
    echo "=== $f ==="
    cat "$R/$f"
  else
    echo "MISSING: $f"
  fi
done
echo "--- flatpak remotes ---"
ls -la "$R/etc/flatpak/remotes.d/" "$R/var/lib/flatpak/repo/" 2>&1 || true

echo "=== [2/6] Generate /etc/fedora-pe/packages.list & repos.d/ustc.repo ==="
mkdir -p "$R/etc/fedora-pe/repos.d"
sudo podman run --rm --network=none -v "$R:/target:ro" registry.fedoraproject.org/fedora:45 bash -c '
  dnf5 --installroot=/target repoquery --userinstalled --qf "%{name}\n" 2>/dev/null \
    | grep -vxE "calamares|livesys-scripts|dracut-live|dracut-squash" \
    | sort -u > /tmp/pkg_raw.txt
  cat >> /tmp/pkg_raw.txt << '\''EXTRA'\''
Thunar
btrfs-assistant
btrfs-progs
dnf5
fedora-gpg-keys
firefox
grub2-common
grub2-efi-x64
grub2-pc
grub2-tools
inotify-tools
kernel-modules
libdnf5-plugin-actions
lightdm
open-vm-tools
snapper
xfce4-panel
EXTRA
  sort -u /tmp/pkg_raw.txt
' > "$R/etc/fedora-pe/packages.list"
echo "PACKAGES_COUNT=$(wc -l < "$R/etc/fedora-pe/packages.list")"

cp -f "$R/etc/yum.repos.d/ustc.repo" "$R/etc/fedora-pe/repos.d/ustc.repo"
# Also point gpgkey at Live host absolute path (works cleanly even on empty installroot!)
cat > "$R/etc/fedora-pe/repos.d/ustc.repo" << 'REPO'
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
REPO

echo "=== [3/6] Pack /etc/fedora-pe/overlay.tar.zst (all custom & modified non-RPM files) ==="
OVERLAY_LIST=/tmp/fedora_pe_overlay_files.txt
> "$OVERLAY_LIST"
for rel in \
  etc/skel \
  usr/share/themes/Windows-10 \
  usr/share/themes/Windows-10-Dark \
  usr/share/backgrounds \
  usr/share/grub/themes/fedora-pe \
  usr/share/fcitx/skin/fedora-pe-dark \
  usr/share/fcitx/skin/fedora-pe-light \
  usr/share/fcitx/imicon/pinyin.png \
  usr/share/fcitx/addon/fcitx-notificationitem.conf \
  usr/share/icons/Papirus/16x16/panel/audio-volume-muted.svg \
  usr/share/icons/Papirus/22x22/panel/audio-volume-muted.svg \
  usr/share/icons/Papirus/24x24/panel/audio-volume-muted.svg \
  usr/share/icons/Papirus-Light/16x16/panel/audio-volume-muted.svg \
  usr/share/icons/Papirus-Light/22x22/panel/audio-volume-muted.svg \
  usr/share/icons/Papirus-Light/24x24/panel/audio-volume-muted.svg \
  usr/share/icons/Papirus-Dark/16x16/panel/audio-volume-muted.svg \
  usr/share/icons/Papirus-Dark/22x22/panel/audio-volume-muted.svg \
  usr/share/icons/Papirus-Dark/24x24/panel/audio-volume-muted.svg \
  usr/share/glib-2.0/schemas/99-fedora-pe-xfce.gschema.override \
  usr/lib64/firefox/distribution/policies.json \
  usr/share/applications/fedora-pe-apps.desktop \
  usr/share/applications/fedora-pe-network.desktop \
  usr/share/applications/switch-theme.desktop \
  usr/share/applications/btrfs-assistant.desktop \
  usr/share/applications/fcitx-configtool.desktop \
  usr/share/applications/fcitx.desktop \
  usr/share/applications/fcitx-light.desktop \
  usr/share/applications/mimeapps.list \
  usr/share/applications/blueman-adapters.desktop \
  usr/share/applications/blueman-manager.desktop \
  usr/share/applications/org.pulseaudio.pavucontrol.desktop \
  usr/share/applications/gparted.desktop \
  usr/share/applications/htop.desktop \
  usr/share/applications/thunar-bulk-rename.desktop \
  usr/share/applications/thunar-settings.desktop \
  usr/share/applications/thunar.desktop \
  usr/share/applications/xfce-backdrop-settings.desktop \
  usr/share/applications/org.xfce.ristretto.desktop \
  usr/share/applications/xfce4-terminal.desktop \
  usr/share/applications/org.xfce.mousepad.desktop \
  usr/share/applications/galculator.desktop \
  usr/share/applications/xarchiver.desktop \
  usr/share/applications/xfce4-settings-editor.desktop \
  usr/bin/fedora-pe-apps \
  usr/bin/switch-theme \
  usr/bin/grub-btrfsd \
  usr/libexec/dnf5-snapper-hook \
  usr/libexec/fedora-pe-trust-desktop.sh \
  usr/libexec/fedora-pe-postinstall.sh \
  usr/lib/systemd/system/grub-btrfsd.service \
  etc/grub.d/10_linux \
  etc/grub.d/41_snapshots-btrfs \
  etc/default/grub-btrfs/config \
  etc/dnf/libdnf5-plugins/actions.d/snapper.actions \
  etc/dnf/dnf.conf \
  etc/xdg/Thunar/uca.xml \
  etc/xdg/xfce4 \
  etc/xdg/autostart/fedora-pe-trust-desktop.desktop \
  etc/xdg/autostart/xfce4-power-manager.desktop \
  etc/xdg/user-dirs.defaults \
  etc/lightdm/lightdm.conf.d/40-base.conf \
  etc/rpm/macros.image-language-conf \
  etc/yum.repos.d/ustc.repo \
  etc/chrony.conf \
  etc/profile.d/fcitx.sh \
  etc/systemd/zram-generator.conf \
  etc/locale.conf \
  etc/vconsole.conf \
  etc/flatpak/remotes.d; do
  if [ -e "$R/$rel" ] || [ -L "$R/$rel" ]; then
    echo "$rel" >> "$OVERLAY_LIST"
  else
    echo "SKIP_MISSING_OVERLAY: $rel"
  fi
done

rm -f "$R/etc/fedora-pe/overlay.tar.zst" "$R/etc/fedora-pe/overlay.tar.xz"
tar -cJpf "$R/etc/fedora-pe/overlay.tar.xz" -C "$R" -T "$OVERLAY_LIST"
ls -lh "$R/etc/fedora-pe/overlay.tar.xz"

echo "=== [4/6] Install /usr/libexec/fedora-pe-netinstall.sh, chooser UI, and /etc/calamares-online ==="
cat > "$R/usr/libexec/fedora-pe-netinstall.sh" << 'NETEOF'
#!/bin/bash
set -euo pipefail

ROOT="${1:-}"
if [ -z "$ROOT" ] || ! [ -d "$ROOT" ]; then
  echo "ERROR: Invalid target root directory: '$ROOT'" >&2
  exit 1
fi
if ! mountpoint -q "$ROOT"; then
  echo "ERROR: Target root '$ROOT' is not mounted!" >&2
  exit 1
fi

echo "=== [1/4] Preparing Fedora 45 USTC repo & zh_CN language macro in $ROOT ==="
mkdir -p "$ROOT/etc/rpm" "$ROOT/etc/yum.repos.d" "$ROOT/var/cache/libdnf5"
cp -f /etc/rpm/macros.image-language-conf "$ROOT/etc/rpm/macros.image-language-conf"
cp -f /etc/fedora-pe/repos.d/ustc.repo "$ROOT/etc/yum.repos.d/ustc.repo"

# Build package list cleanly
PKGS=()
while IFS= read -r line; do
  line="${line%%#*}"
  line="$(echo "$line" | tr -d '[:space:]')"
  [ -n "$line" ] && PKGS+=("$line")
done < /etc/fedora-pe/packages.list

echo "=== [2/4] Downloading & installing ${#PKGS[@]} Fedora 45 packages from USTC ==="
# Put dnf5 cache on target disk (NOT Live RAM!) so 2 GiB machines never OOM
dnf5 -y \
  --installroot="$ROOT" \
  --releasever=45 \
  --setopt=reposdir=/etc/fedora-pe/repos.d \
  --setopt=cachedir="$ROOT/var/cache/libdnf5" \
  --setopt=keepcache=False \
  --setopt=install_weak_deps=False \
  --setopt=max_parallel_downloads=8 \
  --setopt=timeout=30 \
  --setopt=retries=5 \
  install "${PKGS[@]}"

echo "=== [3/4] Applying Fedora 45 PE desktop/theme/Btrfs overlay ==="
tar -xpf /etc/fedora-pe/overlay.tar.* -C "$ROOT"

echo "=== [4/4] Rebuilding schemas/desktop DB & cleaning dnf5 cache ==="
chroot "$ROOT" glib-compile-schemas /usr/share/glib-2.0/schemas 2>/dev/null || true
chroot "$ROOT" update-desktop-database /usr/share/applications 2>/dev/null || true
rm -rf "$ROOT/var/cache/libdnf5"/*
echo "=== Fedora 45 PE online package installation complete ==="
NETEOF
chmod 0755 "$R/usr/libexec/fedora-pe-netinstall.sh"

cat > "$R/usr/bin/fedora-pe-install-chooser" << 'CHOOSEEOF'
#!/usr/bin/python3
import os
import subprocess
import sys
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, GLib

USTC_TEST_URL = "https://mirrors.ustc.edu.cn/fedora/releases/45/Everything/x86_64/os/repodata/repomd.xml"

def check_online():
    r = subprocess.run(
        ["curl", "-fsI", "--max-time", "6", USTC_TEST_URL],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return r.returncode == 0

class Chooser(Gtk.Dialog):
    def __init__(self):
        super().__init__(title="Fedora 45 PE · 安装方式")
        self.set_default_size(460, 260)
        self.set_position(Gtk.WindowPosition.CENTER)
        self.set_resizable(False)
        self.set_border_width(16)
        self.mode = None

        box = self.get_content_area()
        box.set_spacing(12)

        title = Gtk.Label()
        title.set_markup("<span size='large' weight='bold'>请选择系统安装方式</span>")
        title.set_xalign(0)
        box.pack_start(title, False, False, 0)

        sub = Gtk.Label(label="两种方式装完的系统、桌面、主题和快照功能完全一致：")
        sub.set_xalign(0)
        sub.set_line_wrap(True)
        box.pack_start(sub, False, False, 0)

        self.rb_offline = Gtk.RadioButton.new_with_label(None, "离线解包安装（推荐 · 快）")
        lbl_off = Gtk.Label(label="    直接解包镜像内置系统，无需联网，约 2~3 分钟完成。")
        lbl_off.set_xalign(0)
        lbl_off.get_style_context().add_class("dim-label")

        self.rb_online = Gtk.RadioButton.new_with_label_from_widget(self.rb_offline, "在线下包安装（需联网 · 最新包）")
        lbl_on = Gtk.Label(label="    从国内源（中科大 USTC）现场下载最新 RPM 安装，约 5~10 分钟。")
        lbl_on.set_xalign(0)
        lbl_on.get_style_context().add_class("dim-label")

        box.pack_start(self.rb_offline, False, False, 2)
        box.pack_start(lbl_off, False, False, 0)
        box.pack_start(self.rb_online, False, False, 2)
        box.pack_start(lbl_on, False, False, 0)

        self.status = Gtk.Label(label="")
        self.status.set_xalign(0)
        box.pack_start(self.status, False, False, 4)

        self.add_button("取消", Gtk.ResponseType.CANCEL)
        self.btn_ok = self.add_button("下一步", Gtk.ResponseType.OK)
        self.btn_ok.get_style_context().add_class("suggested-action")
        self.set_default_response(Gtk.ResponseType.OK)
        self.show_all()

win = Chooser()
while True:
    resp = win.run()
    if resp != Gtk.ResponseType.OK:
        win.destroy()
        sys.exit(1)
    if win.rb_online.get_active():
        win.status.set_markup("<span foreground='#3b82f6'>正在检测中科大 USTC 镜像源连接…</span>")
        while Gtk.events_pending():
            Gtk.main_iteration()
        if not check_online():
            win.status.set_markup("<span foreground='#ef4444'>无法连接中科大镜像源，请检查网络或改选离线解包安装。</span>")
            continue
        win.destroy()
        print("online")
        sys.exit(0)
    else:
        win.destroy()
        print("offline")
        sys.exit(0)
CHOOSEEOF
chmod 0755 "$R/usr/bin/fedora-pe-install-chooser"

cat > "$R/usr/bin/calamares-live" << 'CALEOF'
#!/bin/bash
export QT_QPA_PLATFORM=xcb
export QT_STYLE_OVERRIDE=Fusion
export QT_IM_MODULE=fcitx
export XMODIFIERS=@im=fcitx

MODE=""
EXTRA_ARGS=()
for arg in "$@"; do
  case "$arg" in
    --offline) MODE="offline" ;;
    --online)  MODE="online" ;;
    *) EXTRA_ARGS+=("$arg") ;;
  esac
done

if [ -z "$MODE" ]; then
  if [ -n "${DISPLAY:-}" ] && [ -x /usr/bin/fedora-pe-install-chooser ]; then
    MODE=$(/usr/bin/fedora-pe-install-chooser) || exit 0
  else
    MODE="offline"
  fi
fi

CONF_ARGS=()
if [ "$MODE" = "online" ]; then
  CONF_ARGS=(-c /etc/calamares-online)
fi

exec sudo --preserve-env=DISPLAY,XAUTHORITY,DBUS_SESSION_BUS_ADDRESS,LANG,LC_ALL,QT_QPA_PLATFORM,QT_STYLE_OVERRIDE,QT_IM_MODULE,XMODIFIERS \
  /usr/bin/calamares "${CONF_ARGS[@]}" "${EXTRA_ARGS[@]}"
CALEOF
chmod 0755 "$R/usr/bin/calamares-live"

# Build /etc/calamares-online (exact mirror of /etc/calamares, replacing unpackfs -> shellprocess@netinstall and skipping removeuser)
rm -rf "$R/etc/calamares-online"
cp -a "$R/etc/calamares" "$R/etc/calamares-online"
rm -f "$R/etc/calamares-online/modules/unpackfs.conf" "$R/etc/calamares-online/modules/removeuser.conf"

cat > "$R/etc/calamares-online/modules/shellprocess-netinstall.conf" << 'NPCONF'
---
dontChroot: true
timeout: 3600
script:
  - "/usr/libexec/fedora-pe-netinstall.sh @@ROOT@@"
NPCONF

cat > "$R/etc/calamares-online/settings.conf" << 'SETCONF'
---
modules-search: [ local ]

instances:
- id:       netinstall
  module:   shellprocess
  config:   shellprocess-netinstall.conf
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
  - shellprocess@netinstall
  - machineid
  - locale
  - keyboard
  - localecfg
  - luksbootkeyfile
  - dracutlukscfg
  - fstab
  - users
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
SETCONF

# Ensure postinstall cleans up online installer bits too
python3 - << 'PY'
from pathlib import Path
p = Path("/home/yxl/distro-work/rootfs/usr/libexec/fedora-pe-postinstall.sh")
txt = p.read_text(encoding="utf-8")
old = "rm -rf /etc/calamares\n"
new = "rm -rf /etc/calamares /etc/calamares-online /etc/fedora-pe /usr/bin/fedora-pe-install-chooser /usr/libexec/fedora-pe-netinstall.sh\n"
if old in txt and "/etc/calamares-online" not in txt:
    txt = txt.replace(old, new, 1)
    p.write_text(txt, encoding="utf-8")
    print("PATCHED postinstall cleanup")
else:
    print("postinstall already updated or pattern changed")
PY

echo "=== [5/6] Verify calamares.desktop Exec & clean dual-mode dry-run ==="
cat "$R/etc/skel/桌面/calamares.desktop" 2>/dev/null || true
ls -la "$R/etc/calamares-online/" "$R/etc/calamares-online/modules/"

echo "=== [6/6] Dry-run dnf5 dependency resolution against USTC mirror (no download!) ==="
sudo podman run --rm --network=host \
  -v "$R/etc/fedora-pe/repos.d/ustc.repo:/tmp/ustc.repo:ro" \
  -v "$R/etc/fedora-pe/packages.list:/tmp/packages.list:ro" \
  -v "$WORK/fedora-cache:/var/cache/libdnf5:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
    rm -f /etc/yum.repos.d/*.repo && cp /tmp/ustc.repo /etc/yum.repos.d/ustc.repo
    mkdir -p /tmp/dryroot
    mapfile -t PKGS < /tmp/packages.list
    echo "Resolving ${#PKGS[@]} packages..."
    dnf5 install --assumeno --installroot=/tmp/dryroot --releasever=45 --use-host-config \
      --setopt=install_weak_deps=False "${PKGS[@]}" 2>&1 | tail -n 30 || true
  '
echo "=== DONE BUILD DUAL-MODE v7.1 ==="
