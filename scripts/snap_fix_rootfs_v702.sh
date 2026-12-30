#!/usr/bin/env bash
set -euo pipefail
R=/home/yxl/distro-work/rootfs

echo "=== [1/3] Fix /usr/libexec/dnf5-snapper-hook (add --print-number + D-Bus sync) ==="
cat > "$R/usr/libexec/dnf5-snapper-hook" << 'HOOK'
#!/bin/bash
[ -f /etc/snapper/configs/root ] || exit 0
# Prefer D-Bus when system bus is active so snapperd stays in sync; fallback to --no-dbus
SNAP_ARGS=(-c root)
if ! [ -S /run/dbus/system_bus_socket ] || ! snapper -c root list >/dev/null 2>&1; then
  SNAP_ARGS=(--no-dbus -c root)
fi
case "${1:-}" in
  pre)
    pre=$(snapper "${SNAP_ARGS[@]}" create --print-number -t pre --cleanup-algorithm number -d "dnf5 transaction" 2>/dev/null || true)
    if [ -n "$pre" ]; then
      printf "%s\n" "$pre" > /run/dnf5-snapper-pre.id
    fi
    ;;
  post)
    if [ -f /run/dnf5-snapper-pre.id ]; then
      pre=$(cat /run/dnf5-snapper-pre.id 2>/dev/null || true)
      rm -f /run/dnf5-snapper-pre.id
      if [ -n "$pre" ]; then
        snapper "${SNAP_ARGS[@]}" create -t post --pre-number "$pre" --cleanup-algorithm number -d "dnf5 transaction" >/dev/null 2>&1 || true
      fi
    fi
    ;;
esac
exit 0
HOOK
chmod 0755 "$R/usr/libexec/dnf5-snapper-hook"

echo "=== [2/3] Enable systemd.volatile=overlay for read-only GRUB snapshot boots ==="
GB="$R/etc/default/grub-btrfs/config"
sed -i '/^GRUB_BTRFS_SNAPSHOT_KERNEL_PARAMETERS=/d' "$GB"
printf 'GRUB_BTRFS_SNAPSHOT_KERNEL_PARAMETERS="systemd.volatile=overlay"\n' >> "$GB"
grep -n 'GRUB_BTRFS_SNAPSHOT_KERNEL_PARAMETERS' "$GB"

echo "=== [3/3] Double-check postinstall doesn't overwrite grub-btrfs/config ==="
grep -n 'grub-btrfs\|dnf5-snapper' "$R/usr/libexec/fedora-pe-postinstall.sh" || true
echo "=== DONE PATCH v7.0.2 ==="
