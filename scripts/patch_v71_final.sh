#!/usr/bin/env bash
set -euo pipefail
R=/home/yxl/distro-work/rootfs

echo "=== [1/5] Add missing parity RPMs to /etc/fedora-pe/packages.list ==="
cat >> "$R/etc/fedora-pe/packages.list" << 'PKGS'
fedora-logos
fuse
iputils
jq
ncurses
ntfsprogs
urw-base35-d050000l-fonts
urw-base35-fonts-common
urw-base35-standard-symbols-ps-fonts
PKGS
sort -u "$R/etc/fedora-pe/packages.list" -o "$R/etc/fedora-pe/packages.list"
echo "NEW_PACKAGES_COUNT=$(wc -l < "$R/etc/fedora-pe/packages.list")"

echo "=== [2/5] Add qml symlink for calamares -c /etc/calamares-online ==="
ln -sfn /usr/share/calamares/qml "$R/etc/calamares-online/qml"

echo "=== [3/5] Fix shellprocess-netinstall.conf macro (\${ROOT}) & fallback ==="
cat > "$R/etc/calamares-online/modules/shellprocess-netinstall.conf" << 'NPCONF'
---
dontChroot: true
timeout: 3600
script:
  - "/usr/libexec/fedora-pe-netinstall.sh ${ROOT}"
NPCONF

python3 - << 'PY'
from pathlib import Path
p = Path("/home/yxl/distro-work/rootfs/usr/libexec/fedora-pe-netinstall.sh")
t = p.read_text(encoding="utf-8")
old = '''ROOT="${1:-}"
if [ -z "$ROOT" ] || ! [ -d "$ROOT" ]; then
  echo "ERROR: Invalid target root directory: '$ROOT'" >&2
  exit 1
fi'''
new = '''ROOT="${1:-}"
if [ -z "$ROOT" ] || [ "$ROOT" = '${ROOT}' ] || [ "$ROOT" = '@@ROOT@@' ] || ! [ -d "$ROOT" ]; then
  ROOT=$(awk '$2 ~ "^/tmp/calamares-root-" {print $2; exit}' /proc/mounts)
fi
if [ -z "$ROOT" ] || ! [ -d "$ROOT" ]; then
  echo "ERROR: Invalid target root directory: '${1:-}' (detected='$ROOT')" >&2
  exit 1
fi'''
if old in t:
    p.write_text(t.replace(old, new, 1), encoding="utf-8")
    print("PATCHED_NETINSTALL_FALLBACK")
else:
    print("NETINSTALL_FALLBACK_ALREADY_OK")
PY

echo "=== [4/5] Clean harmless livesys disable warnings in calamares-online services-systemd.conf ==="
cat > "$R/etc/calamares-online/modules/services-systemd.conf" << 'SVCEOF'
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
SVCEOF

echo "=== [5/5] Add Calamares icon to fedora-pe-install-chooser window ==="
python3 - << 'PY'
from pathlib import Path
p = Path("/home/yxl/distro-work/rootfs/usr/bin/fedora-pe-install-chooser")
t = p.read_text(encoding="utf-8")
if 'set_icon_name' not in t:
    t = t.replace('self.set_border_width(16)\n', 'self.set_border_width(16)\n        self.set_icon_name("calamares")\n', 1)
    p.write_text(t, encoding="utf-8")
    print("PATCHED_CHOOSER_ICON")
PY
python3 -c 'import ast; ast.parse(open("/home/yxl/distro-work/rootfs/usr/bin/fedora-pe-install-chooser", encoding="utf-8").read()); print("CHOOSER_AST_OK")'
bash -n "$R/usr/libexec/fedora-pe-netinstall.sh" && echo "NETINSTALL_SH_OK"
echo "=== DONE PATCH v7.1 FINAL ==="
