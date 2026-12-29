#!/bin/bash
set +e
{
  echo "=== HOSTNAME / USER / LIVE CHECK ==="
  hostname
  id user
  id live 2>&1
  ls -la /home
  ls -la /etc/sudoers.d/
  which calamares 2>&1
  echo "=== MOUNTS / FSTAB ==="
  df -h / /boot/efi
  cat /etc/fstab
  echo "=== BOOT / TIME ==="
  date
  timedatectl 2>&1
  systemd-analyze 2>&1
  echo "=== FAILED / COREDUMPS ==="
  systemctl --failed --no-pager 2>&1
  coredumpctl list --no-pager 2>&1 | tail -n 10
  echo "=== SERVICES ==="
  systemctl is-enabled chronyd NetworkManager lightdm vmtoolsd 2>&1
  systemctl is-active chronyd NetworkManager lightdm vmtoolsd 2>&1
  echo "=== MEMORY / SWAP ==="
  free -h
  swapon --show
  echo "=== PROCESSES (KEY) ==="
  pgrep -a -f "vala-panel|caja|fcitx|imsettings|pipewire|wireplumber|mate-settings"
  echo "=== THEME / PANEL ==="
  su - user -c 'DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus gsettings get org.mate.interface gtk-theme; DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus gsettings get org.mate.interface icon-theme; DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus gsettings get org.mate.background picture-filename' 2>&1
  ls -la /home/user
  echo "=== AUDIO ==="
  su - user -c 'XDG_RUNTIME_DIR=/run/user/1000 wpctl status' 2>&1 | head -n 25
  echo "=== DONE ==="
} > /tmp/hdd_audit.txt 2>&1
