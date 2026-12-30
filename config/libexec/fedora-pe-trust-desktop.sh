#!/bin/bash
set -u

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"

DESK=""
if command -v xdg-user-dir >/dev/null 2>&1; then
  DESK="$(xdg-user-dir DESKTOP 2>/dev/null || true)"
fi
[ -z "$DESK" ] || [ ! -d "$DESK" ] && DESK="$HOME/桌面"
[ ! -d "$DESK" ] && DESK="$HOME/Desktop"
[ ! -d "$DESK" ] && exit 0

ALLOWLIST="fedora-pe-apps.desktop org.mozilla.firefox.desktop switch-theme.desktop calamares.desktop"
STAMP="$HOME/.config/fedora-pe-desktop-trusted-v1"
mkdir -p "$HOME/.config"

# Skip quickly if already completed and checksums still match
if [ -f "$STAMP" ]; then
  ALL_OK=1
  for name in $ALLOWLIST; do
    f="$DESK/$name"
    [ -f "$f" ] || continue
    cur_meta=$(gio info -a metadata::xfce-exe-checksum "$f" 2>/dev/null | awk -F': ' '/metadata::xfce-exe-checksum/{print $2}' | tr -d '[:space:]')
    sum=$(sha256sum "$f" | awk '{print $1}')
    if [ "$cur_meta" != "$sum" ]; then
      ALL_OK=0
      break
    fi
  done
  [ "$ALL_OK" -eq 1 ] && exit 0
fi

# Wait briefly for gvfsd-metadata to come up on first login
OK=0
for _ in $(seq 1 20); do
  ALL_DONE=1
  for name in $ALLOWLIST; do
    f="$DESK/$name"
    [ -f "$f" ] || continue
    chmod +x "$f" 2>/dev/null || true
    sum=$(sha256sum "$f" | awk '{print $1}')
    gio set -t string "$f" metadata::xfce-exe-checksum "$sum" 2>/dev/null || true
    cur_meta=$(gio info -a metadata::xfce-exe-checksum "$f" 2>/dev/null | awk -F': ' '/metadata::xfce-exe-checksum/{print $2}' | tr -d '[:space:]')
    if [ "$cur_meta" != "$sum" ]; then
      ALL_DONE=0
    fi
  done
  if [ "$ALL_DONE" -eq 1 ]; then
    OK=1
    break
  fi
  sleep 0.5
done

[ "$OK" -eq 1 ] && touch "$STAMP"
exit 0
