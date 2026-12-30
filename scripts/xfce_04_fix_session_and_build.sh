#!/usr/bin/env bash
set -euo pipefail
WORK=/home/yxl/distro-work
R=$WORK/rootfs

echo "=== [1/3] Checking & restoring original xfce4-session.xml from cached RPM ==="
sudo podman run --rm --network=host \
  -v "$WORK/ustc.repo:/tmp/ustc.repo:ro" \
  -v "$WORK/fedora-cache:/var/cache/libdnf5:rw" \
  -v "$R:/target:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
set -euo pipefail
rm -f /etc/yum.repos.d/*.repo
cp /tmp/ustc.repo /etc/yum.repos.d/ustc.repo
mkdir -p /etc/rpm
echo "%_install_langs C:en:en_US:zh:zh_CN:zh_CN.UTF-8" > /etc/rpm/macros.image-language-conf
rm -f /target/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-session.xml
rm -f /target/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-keyboard-shortcuts.xml
dnf5 -y --installroot=/target --releasever=45 --use-host-config \
  --setopt=keepcache=True --setopt=install_weak_deps=False reinstall \
  xfce4-session xfce4-settings libxfce4ui 2>&1 | tail -n 15
echo "--- RESTORED xfce4-session.xml ---"
cat /target/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-session.xml
'

echo "=== [2/3] Merging SaveOnExit=false + Super_L WhiskerMenu cleanly (preserving Failsafe!) ==="
sudo python3 - <<'PY'
import xml.etree.ElementTree as ET

# Merge xfce4-session.xml cleanly
sp = "/home/yxl/distro-work/rootfs/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-session.xml"
with open(sp, "r", encoding="utf-8") as f:
    raw = f.read()
if 'name="SaveOnExit"' not in raw:
    raw = raw.replace(
        '<property name="general" type="empty">',
        '<property name="general" type="empty">\n    <property name="SaveOnExit" type="bool" value="false"/>\n    <property name="PromptOnLogout" type="bool" value="true"/>',
        1
    )
if 'name="shutdown"' not in raw:
    raw = raw.replace(
        '</channel>',
        '  <property name="shutdown" type="empty">\n    <property name="ShowHibernate" type="bool" value="false"/>\n    <property name="ShowHybridSleep" type="bool" value="false"/>\n  </property>\n</channel>',
        1
    )
with open(sp, "w", encoding="utf-8") as f:
    f.write(raw)
ET.parse(sp)
print("xfce4-session.xml valid XML OK")

# Merge Super_L -> whiskermenu into shipped xfce4-keyboard-shortcuts.xml
kp = "/home/yxl/distro-work/rootfs/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-keyboard-shortcuts.xml"
with open(kp, "r", encoding="utf-8") as f:
    kraw = f.read()
if 'xfce4-popup-whiskermenu' not in kraw:
    kraw = kraw.replace(
        '<property name="commands" type="empty">\n    <property name="default" type="empty">',
        '<property name="commands" type="empty">\n    <property name="default" type="empty">\n      <property name="Super_L" type="string" value="xfce4-popup-whiskermenu"/>\n      <property name="Print" type="string" value="xfce4-screenshooter"/>\n      <property name="&lt;Primary&gt;&lt;Shift&gt;Escape" type="string" value="xfce4-taskmanager"/>',
        1
    )
with open(kp, "w", encoding="utf-8") as f:
    f.write(kraw)
ET.parse(kp)
print("xfce4-keyboard-shortcuts.xml valid XML OK")
PY
# Also verify all XMLs parse cleanly
python3 - <<'PY'
import glob, xml.etree.ElementTree as ET
for f in sorted(glob.glob("/home/yxl/distro-work/rootfs/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/*.xml")):
    ET.parse(f)
    print("XML_OK", f)
PY
echo "--- Check desktop menu xml exists ---"
ls -la "$R/etc/xdg/menus/"

echo "=== [3/3] Rebuilding XFCE v7.0 ISO ==="
SCRATCH=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch
tr -d '\r' < "$SCRATCH/02_build_iso_v644.sh" > /tmp/02_build_iso_v70.sh
chmod +x /tmp/02_build_iso_v70.sh
bash /tmp/02_build_iso_v70.sh
rm -f /tmp/02_build_iso_v70.sh
