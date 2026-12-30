#!/bin/bash
set -euo pipefail

ROOT="${1:-}"
if [ -z "$ROOT" ] || [ "$ROOT" = '${ROOT}' ] || [ "$ROOT" = '@@ROOT@@' ] || ! [ -d "$ROOT" ]; then
  ROOT=$(awk '$2 ~ "^/tmp/calamares-root-" {print $2; exit}' /proc/mounts)
fi
if [ -z "$ROOT" ] || ! [ -d "$ROOT" ]; then
  echo "ERROR: Invalid target root directory: '${1:-}' (detected='$ROOT')" >&2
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
tar -xJpf /etc/fedora-pe/overlay.tar.xz -C "$ROOT"

echo "=== [4/4] Rebuilding schemas/desktop DB & cleaning dnf5 cache ==="
chroot "$ROOT" glib-compile-schemas /usr/share/glib-2.0/schemas 2>/dev/null || true
chroot "$ROOT" update-desktop-database /usr/share/applications 2>/dev/null || true
chroot "$ROOT" systemctl set-default graphical.target 2>/dev/null || true
chroot "$ROOT" fc-cache -f >/dev/null 2>&1 || true
chroot "$ROOT" /usr/sbin/usermod -aG wheel root 2>/dev/null || true
rm -rf "$ROOT/var/cache/libdnf5"/*
echo "=== Fedora 45 PE online package installation complete ==="
