#!/bin/bash
set +e
{
  echo "=== BOOT / TIME ==="
  date
  timedatectl 2>&1
  systemd-analyze 2>&1
  systemd-analyze blame 2>&1 | head -n 15
  echo "=== FAILED / COREDUMPS ==="
  systemctl --failed --no-pager 2>&1
  coredumpctl list --no-pager 2>&1 | tail -n 10
  echo "=== MEMORY / SWAP ==="
  free -h
  swapon --show
  echo "=== USER DIRS ==="
  ls -la /home/live
  echo "=== PROCESSES (KEY) ==="
  pgrep -a -f "vala-panel|caja|fcitx|imsettings|pipewire|wireplumber|mate-settings"
  echo "=== IMSETTINGS LOG ==="
  cat /home/live/.cache/imsettings/log 2>&1 | tail -n 30
  echo "=== AUDIO ==="
  su - live -c 'XDG_RUNTIME_DIR=/run/user/1000 wpctl status' 2>&1 | head -n 30
  echo "=== THEME / PANEL ==="
  su - live -c 'DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus gsettings get org.mate.interface gtk-theme; DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus gsettings get org.mate.interface icon-theme; DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus gsettings get org.mate.background picture-filename' 2>&1
  cat /home/live/.config/vala-panel/default | grep -E "units|height|icon-size|css"
  echo "=== GRUB MODINFO ==="
  ls -la /usr/lib/grub/x86_64-efi/modinfo.sh
  echo "=== DONE ==="
} > /tmp/v5_audit.txt 2>&1
