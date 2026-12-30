#!/usr/bin/env bash
set -euo pipefail
WORK=/home/yxl/distro-work
R=$WORK/rootfs
SCRATCH=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch

echo "=== [1/8] Reinstalling XFCE 4.20 RPMs WITH zh_CN translations ==="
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
cp -f /etc/rpm/macros.image-language-conf /target/etc/rpm/macros.image-language-conf
dnf5 -y --installroot=/target --releasever=45 --use-host-config \
  --setopt=keepcache=True --setopt=install_weak_deps=False \
  --setopt=tsflags=repackage reinstall \
  xfwm4 xfdesktop xfce4-session xfce4-settings xfce4-panel \
  xfce4-whiskermenu-plugin xfce4-pulseaudio-plugin xfce4-power-manager \
  xfce4-notifyd xfce4-screenshooter xfce4-taskmanager \
  Thunar thunar-archive-plugin thunar-volman \
  xfce4-terminal mousepad ristretto xarchiver galculator \
  exo garcon libxfce4ui libxfce4util tumbler 2>&1 | tail -n 20
' || true

# Note: dnf5 may not recognize tsflags=repackage; verify and fallback cleanly without tsflags
if ! ls "$R/usr/share/locale/zh_CN/LC_MESSAGES/" 2>/dev/null | grep -qi 'xfce4-panel\|xfwm4\|thunar'; then
  echo "Retrying reinstall cleanly without tsflags=repackage..."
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
  dnf5 -y --installroot=/target --releasever=45 --use-host-config \
    --setopt=keepcache=True --setopt=install_weak_deps=False reinstall \
    xfwm4 xfdesktop xfce4-session xfce4-settings xfce4-panel \
    xfce4-whiskermenu-plugin xfce4-pulseaudio-plugin xfce4-power-manager \
    xfce4-notifyd xfce4-screenshooter xfce4-taskmanager \
    Thunar thunar-archive-plugin thunar-volman \
    xfce4-terminal mousepad ristretto xarchiver galculator \
    exo garcon libxfce4ui libxfce4util tumbler 2>&1 | tail -n 15
  '
fi
echo -n "zh_CN .mo count after XFCE reinstall: "
find "$R/usr/share/locale/zh_CN/LC_MESSAGES" -name '*.mo' | wc -l
ls "$R/usr/share/locale/zh_CN/LC_MESSAGES/" | grep -iE 'xfce|xfwm|xfdesktop|thunar|mousepad|whisker|ristretto|xarchiver|galculator' | head -n 30

echo "=== [2/8] Installing Windows-10 / Windows-10-Dark xfwm4 & xfce-notify-4.0 assets ==="
for t in Windows-10 Windows-10-Dark; do
  sudo rm -rf "$R/usr/share/themes/$t/xfwm4" "$R/usr/share/themes/$t/xfce-notify-4.0"
  sudo cp -af "$WORK/win10-themes/$t/xfwm4" "$R/usr/share/themes/$t/xfwm4"
  sudo cp -af "$WORK/win10-themes/$t/xfce-notify-4.0" "$R/usr/share/themes/$t/xfce-notify-4.0"
done
# Make unfocused titlebar text readable on Light theme
sudo sed -i 's|^inactive_text_color=.*|inactive_text_color=#64748b|' "$R/usr/share/themes/Windows-10/xfwm4/themerc"
# Ensure both themes show real app icon on top-left and left-aligned title
for t in Windows-10 Windows-10-Dark; do
  sudo sed -i 's|^show_app_icon=.*|show_app_icon=true|' "$R/usr/share/themes/$t/xfwm4/themerc"
done

# Add XfdesktopIconView rules directly to both themes for instant theme toggle
sudo python3 - <<'PY'
rules = {
    "/home/yxl/distro-work/rootfs/usr/share/themes/Windows-10/gtk-3.20/gtk.css": """
/* === FEDORA_PE_XFCE_DESKTOP === */
XfdesktopIconView.view {
  color: #18202c;
  background-color: transparent;
  text-shadow: 0 1px 2px rgba(255, 255, 255, 0.95), 0 0 3px rgba(255, 255, 255, 0.85);
}
XfdesktopIconView.view:selected,
XfdesktopIconView.view:active {
  color: #ffffff;
  background-color: rgba(0, 120, 212, 0.45);
  text-shadow: none;
}
""",
    "/home/yxl/distro-work/rootfs/usr/share/themes/Windows-10-Dark/gtk-3.20/gtk.css": """
/* === FEDORA_PE_XFCE_DESKTOP === */
XfdesktopIconView.view {
  color: #f4f7fb;
  background-color: transparent;
  text-shadow: 0 1px 2px rgba(0, 0, 0, 0.88);
}
XfdesktopIconView.view:selected,
XfdesktopIconView.view:active {
  color: #ffffff;
  background-color: rgba(59, 130, 246, 0.45);
  text-shadow: none;
}
"""
}
marker = "/* === FEDORA_PE_XFCE_DESKTOP === */"
for path, add in rules.items():
    with open(path, "r", encoding="utf-8") as f:
        s = f.read()
    if marker in s:
        s = s.split(marker)[0].rstrip() + "\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(s + add)
print("Patched XfdesktopIconView CSS in both themes.")
PY

echo "=== [3/8] Creating XFCE 4.20 system-wide xfconf defaults ==="
XFCONF="$R/etc/xdg/xfce4/xfconf/xfce-perchannel-xml"
PANEL_DIR="$R/etc/xdg/xfce4/panel"
sudo mkdir -p "$XFCONF" "$PANEL_DIR" \
  "$PANEL_DIR/launcher-2" "$PANEL_DIR/launcher-3" "$PANEL_DIR/launcher-4" \
  "$PANEL_DIR/launcher-5" "$PANEL_DIR/launcher-6"

# Copy exact pinned desktop entries into launcher dirs (XFCE reads desktop files inside launcher-N/)
sudo cp -f "$R/usr/share/applications/org.mozilla.firefox.desktop" "$PANEL_DIR/launcher-2/firefox.desktop"
sudo cp -f "$R/usr/share/applications/thunar.desktop" "$PANEL_DIR/launcher-3/thunar.desktop"
sudo cp -f "$R/usr/share/applications/org.xfce.mousepad.desktop" "$PANEL_DIR/launcher-4/mousepad.desktop"
sudo cp -f "$R/usr/share/applications/xfce4-terminal.desktop" "$PANEL_DIR/launcher-5/terminal.desktop"
sudo cp -f "$R/usr/share/applications/switch-theme.desktop" "$PANEL_DIR/launcher-6/switch-theme.desktop"

# WhiskerMenu config (clean Win10-style Start Menu with search box)
sudo tee "$PANEL_DIR/whiskermenu-1.rc" >/dev/null <<'EOF'
favorites=org.mozilla.firefox.desktop,thunar.desktop,org.xfce.mousepad.desktop,xfce4-terminal.desktop,fedora-pe-apps.desktop,switch-theme.desktop,btrfs-assistant.desktop
recent=
button-icon=fedora-logo-icon
button-title=
show-button-title=false
show-button-icon=true
launcher-show-name=true
launcher-show-description=false
launcher-show-tooltip=true
item-icon-size=2
category-icon-size=1
hover-switch-category=true
category-show-name=true
sort-categories=false
view-mode=0
default-category=0
position-search-alternate=true
position-commands-alternate=true
position-categories-alternate=true
position-categories-horizontal=false
stay-on-focus-out=false
profile-shape=0
confirm-session-command=true
menu-width=520
menu-height=520
menu-opacity=100
command-settings=xfce4-settings-manager
show-command-settings=true
command-lockscreen=
show-command-lockscreen=false
command-switchuser=
show-command-switchuser=false
command-logoutuser=
show-command-logoutuser=false
command-restart=xfce4-session-logout --reboot
show-command-restart=true
command-shutdown=xfce4-session-logout --halt
show-command-shutdown=true
command-suspend=
show-command-suspend=false
command-hibernate=
show-command-hibernate=false
command-logout=xfce4-session-logout
show-command-logout=true
command-menueditor=
show-command-menueditor=false
command-profile=
show-command-profile=false
search-actions=0
EOF

# Panel layout (single 40px bottom Win10 taskbar)
sudo tee "$XFCONF/xfce4-panel.xml" >/dev/null <<'EOF'
<?xml version="1.1" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="dark-mode" type="bool" value="true"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=8;x=640;y=780"/>
      <property name="length" type="double" value="100"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="icon-size" type="uint" value="22"/>
      <property name="size" type="uint" value="40"/>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/>
        <value type="int" value="2"/>
        <value type="int" value="3"/>
        <value type="int" value="4"/>
        <value type="int" value="5"/>
        <value type="int" value="6"/>
        <value type="int" value="7"/>
        <value type="int" value="8"/>
        <value type="int" value="9"/>
        <value type="int" value="10"/>
        <value type="int" value="11"/>
        <value type="int" value="12"/>
        <value type="int" value="13"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu"/>
    <property name="plugin-2" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="firefox.desktop"/>
      </property>
    </property>
    <property name="plugin-3" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="thunar.desktop"/>
      </property>
    </property>
    <property name="plugin-4" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="mousepad.desktop"/>
      </property>
    </property>
    <property name="plugin-5" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="terminal.desktop"/>
      </property>
    </property>
    <property name="plugin-6" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="switch-theme.desktop"/>
      </property>
    </property>
    <property name="plugin-7" type="string" value="separator">
      <property name="style" type="uint" value="0"/>
      <property name="expand" type="bool" value="false"/>
    </property>
    <property name="plugin-8" type="string" value="tasklist">
      <property name="flat-buttons" type="bool" value="true"/>
      <property name="show-handle" type="bool" value="false"/>
      <property name="show-labels" type="bool" value="true"/>
      <property name="grouping" type="bool" value="false"/>
      <property name="include-all-workspaces" type="bool" value="false"/>
    </property>
    <property name="plugin-9" type="string" value="separator">
      <property name="style" type="uint" value="0"/>
      <property name="expand" type="bool" value="true"/>
    </property>
    <property name="plugin-10" type="string" value="systray">
      <property name="square-icons" type="bool" value="true"/>
      <property name="icon-size" type="int" value="20"/>
      <property name="single-row" type="bool" value="true"/>
      <property name="menu-is-primary" type="bool" value="true"/>
    </property>
    <property name="plugin-11" type="string" value="pulseaudio">
      <property name="enable-keyboard-shortcuts" type="bool" value="true"/>
      <property name="show-notifications" type="bool" value="true"/>
      <property name="mixer-command" type="string" value="pavucontrol"/>
    </property>
    <property name="plugin-12" type="string" value="clock">
      <property name="mode" type="uint" value="2"/>
      <property name="digital-layout" type="uint" value="3"/>
      <property name="digital-time-format" type="string" value="%H:%M"/>
      <property name="digital-date-format" type="string" value="%Y/%m/%d"/>
      <property name="digital-time-font" type="string" value="WenQuanYi Micro Hei 9"/>
      <property name="digital-date-font" type="string" value="WenQuanYi Micro Hei 8"/>
      <property name="tooltip-format" type="string" value="%Y-%m-%d %A %H:%M:%S"/>
    </property>
    <property name="plugin-13" type="string" value="showdesktop"/>
  </property>
</channel>
EOF

# xfwm4 config (Win10 Dark, real app icon top-left!)
sudo tee "$XFCONF/xfwm4.xml" >/dev/null <<'EOF'
<?xml version="1.1" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme" type="string" value="Windows-10-Dark"/>
    <property name="button_layout" type="string" value="O|HMC"/>
    <property name="title_alignment" type="string" value="left"/>
    <property name="title_font" type="string" value="WenQuanYi Micro Hei 10"/>
    <property name="workspace_count" type="int" value="1"/>
    <property name="use_compositing" type="bool" value="false"/>
    <property name="snap_to_border" type="bool" value="true"/>
    <property name="snap_to_windows" type="bool" value="true"/>
    <property name="tile_on_move" type="bool" value="true"/>
  </property>
</channel>
EOF

# xsettings config
sudo tee "$XFCONF/xsettings.xml" >/dev/null <<'EOF'
<?xml version="1.1" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Windows-10-Dark"/>
    <property name="IconThemeName" type="string" value="Papirus-Dark"/>
    <property name="DoubleClickTime" type="int" value="400"/>
    <property name="EnableEventSounds" type="bool" value="true"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="FontName" type="string" value="WenQuanYi Micro Hei 10"/>
    <property name="MonospaceFontName" type="string" value="WenQuanYi Micro Hei Mono 10"/>
    <property name="CursorThemeName" type="string" value="DMZ-White"/>
    <property name="CursorThemeSize" type="int" value="24"/>
    <property name="DecorationLayout" type="string" value="menu:minimize,maximize,close"/>
    <property name="ButtonImages" type="bool" value="true"/>
    <property name="MenuImages" type="bool" value="true"/>
  </property>
  <property name="Xft" type="empty">
    <property name="Antialias" type="int" value="1"/>
    <property name="Hinting" type="int" value="1"/>
    <property name="HintStyle" type="string" value="hintslight"/>
    <property name="RGBA" type="string" value="rgb"/>
  </property>
</channel>
EOF

# xfdesktop config (custom dark wallpaper + computer/home/trash/removable)
sudo tee "$XFCONF/xfce4-desktop.xml" >/dev/null <<'EOF'
<?xml version="1.1" encoding="UTF-8"?>
<channel name="xfce4-desktop" version="1.0">
  <property name="backdrop" type="empty">
    <property name="screen0" type="empty">
      <property name="monitor0" type="empty">
        <property name="workspace0" type="empty">
          <property name="color-style" type="int" value="0"/>
          <property name="image-style" type="int" value="5"/>
          <property name="last-image" type="string" value="/usr/share/backgrounds/win10-dark.jpg"/>
        </property>
      </property>
      <property name="monitorVirtual1" type="empty">
        <property name="workspace0" type="empty">
          <property name="color-style" type="int" value="0"/>
          <property name="image-style" type="int" value="5"/>
          <property name="last-image" type="string" value="/usr/share/backgrounds/win10-dark.jpg"/>
        </property>
      </property>
    </property>
  </property>
  <property name="desktop-icons" type="empty">
    <property name="style" type="int" value="2"/>
    <property name="icon-size" type="uint" value="48"/>
    <property name="show-tooltips" type="bool" value="true"/>
    <property name="use-custom-font-size" type="bool" value="true"/>
    <property name="font-size" type="double" value="10"/>
    <property name="file-icons" type="empty">
      <property name="show-home" type="bool" value="true"/>
      <property name="show-filesystem" type="bool" value="true"/>
      <property name="show-trash" type="bool" value="true"/>
      <property name="show-removable" type="bool" value="true"/>
    </property>
  </property>
</channel>
EOF

# notifyd & session
sudo tee "$XFCONF/xfce4-notifyd.xml" >/dev/null <<'EOF'
<?xml version="1.1" encoding="UTF-8"?>
<channel name="xfce4-notifyd" version="1.0">
  <property name="theme" type="string" value="Windows-10-Dark"/>
  <property name="notify-location" type="uint" value="2"/>
  <property name="do-fadeout" type="bool" value="true"/>
  <property name="expire-timeout" type="int" value="5"/>
</channel>
EOF

sudo tee "$XFCONF/xfce4-session.xml" >/dev/null <<'EOF'
<?xml version="1.1" encoding="UTF-8"?>
<channel name="xfce4-session" version="1.0">
  <property name="general" type="empty">
    <property name="SaveOnExit" type="bool" value="false"/>
    <property name="PromptOnLogout" type="bool" value="true"/>
  </property>
  <property name="shutdown" type="empty">
    <property name="ShowHibernate" type="bool" value="false"/>
    <property name="ShowHybridSleep" type="bool" value="false"/>
  </property>
</channel>
EOF

# Keyboard shortcuts (Windows key opens WhiskerMenu, Print opens screenshot)
sudo tee "$XFCONF/xfce4-keyboard-shortcuts.xml" >/dev/null <<'EOF'
<?xml version="1.1" encoding="UTF-8"?>
<channel name="xfce4-keyboard-shortcuts" version="1.0">
  <property name="commands" type="empty">
    <property name="default" type="empty">
      <property name="Super_L" type="string" value="xfce4-popup-whiskermenu"/>
      <property name="Print" type="string" value="xfce4-screenshooter"/>
      <property name="&lt;Alt&gt;F1" type="string" value="xfce4-popup-whiskermenu"/>
      <property name="&lt;Primary&gt;&lt;Alt&gt;t" type="string" value="xfce4-terminal"/>
      <property name="&lt;Primary&gt;&lt;Shift&gt;Escape" type="string" value="xfce4-taskmanager"/>
    </property>
  </property>
  <property name="xfwm4" type="empty">
    <property name="default" type="empty">
      <property name="&lt;Alt&gt;F4" type="string" value="close_window_key"/>
      <property name="&lt;Alt&gt;F10" type="string" value="maximize_window_key"/>
      <property name="&lt;Alt&gt;F9" type="string" value="hide_window_key"/>
      <property name="&lt;Alt&gt;Tab" type="string" value="cycle_windows_key"/>
      <property name="&lt;Super&gt;d" type="string" value="show_desktop_key"/>
      <property name="&lt;Super&gt;Left" type="string" value="tile_left_key"/>
      <property name="&lt;Super&gt;Right" type="string" value="tile_right_key"/>
      <property name="&lt;Super&gt;Up" type="string" value="maximize_window_key"/>
    </property>
  </property>
</channel>
EOF

# Copy exact /etc/xdg/xfce4/panel default.xml? Actually xfce4-panel reads xfce-perchannel-xml/xfce4-panel.xml!
# Clean /etc/xdg/xfce4/panel/default.xml out of the way only if it overrides; no, xfce4-panel only falls back to default.xml when xfconf is empty.

echo "=== [4/8] Updating LightDM, Postinstall (xfce4-power-manager), switch-theme, and fedora-pe-apps ==="
sudo tee "$R/etc/lightdm/lightdm.conf.d/40-base.conf" >/dev/null <<'EOF'
[Seat:*]
allow-guest=false
greeter-show-manual-login=true
greeter-hide-users=false
user-session=xfce
EOF

sudo tee "$R/etc/lightdm/lightdm.conf.d/50-live-autologin.conf" >/dev/null <<'EOF'
[Seat:*]
allow-guest=false
greeter-show-manual-login=true
greeter-hide-users=false
autologin-user=live
autologin-user-timeout=0
autologin-session=xfce
user-session=xfce
EOF

# Update laptop battery power-manager detection to xfce4-power-manager
sudo python3 - <<'PY'
p = "/home/yxl/distro-work/rootfs/usr/libexec/fedora-pe-postinstall.sh"
with open(p, "r", encoding="utf-8") as f:
    s = f.read()
s = s.replace("mate-power-manager.desktop", "xfce4-power-manager.desktop")
s = s.replace("mate-power-manager", "xfce4-power-manager")
s = s.replace("X-MATE-Autostart-enabled", "X-XFCE-Autostart-enabled")
with open(p, "w", encoding="utf-8") as f:
    f.write(s)
PY
# Default xfce4-power-manager autostart clean in Live (only enabled on laptops after install)
sudo sed -i '/^Hidden=/d; /^X-XFCE-Autostart-enabled=/d' "$R/etc/xdg/autostart/xfce4-power-manager.desktop"
printf "Hidden=true\nX-XFCE-Autostart-enabled=false\n" | sudo tee -a "$R/etc/xdg/autostart/xfce4-power-manager.desktop" >/dev/null

# Install XFCE switch-theme
tr -d '\r' < "$SCRATCH/switch-theme-xfce" | sudo tee "$R/usr/bin/switch-theme" >/dev/null
sudo chmod 0755 "$R/usr/bin/switch-theme"

# Update fedora-pe-apps terminal from mate-terminal to xfce4-terminal
sudo sed -i 's|"mate-terminal", "--title=正在安装常用软件...", "--", "bash", "-c", script|"xfce4-terminal", "--title=正在安装常用软件...", "-x", "bash", "-c", script|' "$R/usr/bin/fedora-pe-apps"
python3 - <<PY
with open("$R/usr/bin/fedora-pe-apps", "r", encoding="utf-8") as f:
    compile(f.read(), "fedora-pe-apps", "exec")
print("FEDORA_PE_APPS_XFCE_OK")
PY

echo "=== [5/8] Setting /etc/skel terminal, panel/desktop CSS, and mimeapps.list ==="
sudo mkdir -p "$R/etc/skel/.config/xfce4/terminal" "$R/etc/skel/.config/gtk-3.0"
sudo tee "$R/etc/skel/.config/xfce4/terminal/terminalrc" >/dev/null <<'EOF'
[Configuration]
FontName=WenQuanYi Micro Hei Mono 10
ColorBackground=#141a24
ColorForeground=#e2e8f0
ScrollingBar=TERMINAL_SCROLLBAR_RIGHT
MiscAlwaysShowTabs=FALSE
MiscMenubarDefault=TRUE
EOF

sudo tee "$R/etc/skel/.config/gtk-3.0/gtk.css" >/dev/null <<'EOF'
.xfce4-panel {
    background-color: rgba(20, 26, 36, 0.96);
    color: #f0f4f9;
    border-top: 1px solid #263244;
}
.xfce4-panel button {
    color: #f0f4f9;
    border-radius: 3px;
}
.xfce4-panel button:hover {
    background-color: rgba(59, 130, 246, 0.16);
}
#whiskermenu-window {
    background-color: rgba(20, 26, 36, 0.96);
    color: #f0f4f9;
}
EOF

sudo tee "$R/etc/skel/.config/mimeapps.list" >/dev/null <<'EOF'
[Default Applications]
x-scheme-handler/http=org.mozilla.firefox.desktop
x-scheme-handler/https=org.mozilla.firefox.desktop
text/html=org.mozilla.firefox.desktop
application/pdf=org.mozilla.firefox.desktop
inode/directory=thunar.desktop
text/plain=org.xfce.mousepad.desktop
image/png=org.xfce.ristretto.desktop
image/jpeg=org.xfce.ristretto.desktop
image/gif=org.xfce.ristretto.desktop
image/webp=org.xfce.ristretto.desktop
video/mp4=mpv.desktop
video/x-matroska=mpv.desktop
audio/mpeg=mpv.desktop
application/zip=xarchiver.desktop
application/x-tar=xarchiver.desktop
application/x-7z-compressed=xarchiver.desktop
EOF

echo "=== [6/8] Polishing Chinese .desktop names & hiding duplicates ==="
set_df() {
  local file="$1" key="$2" val="$3"
  [ -f "$file" ] || return 0
  sudo python3 - "$file" "$key" "$val" <<'PY'
import sys
path, key, val = sys.argv[1], sys.argv[2], sys.argv[3]
with open(path, "r", encoding="utf-8", errors="ignore") as f:
    lines = f.read().splitlines()
prefix = key + "="
found = False
in_entry = False
out = []
for line in lines:
    if line.strip() == "[Desktop Entry]":
        in_entry = True
        out.append(line)
        continue
    if line.startswith("[") and line.strip().endswith("]") and line.strip() != "[Desktop Entry]":
        if in_entry and not found:
            out.append(prefix + val)
            found = True
        in_entry = False
    if in_entry and line.startswith(prefix):
        if not found:
            out.append(prefix + val)
            found = True
        continue
    out.append(line)
if not found:
    out.append(prefix + val)
with open(path, "w", encoding="utf-8") as f:
    f.write("\n".join(out) + "\n")
PY
}

set_df "$R/usr/share/applications/org.xfce.mousepad.desktop" "Name[zh_CN]" "记事本"
set_df "$R/usr/share/applications/thunar.desktop" "Name[zh_CN]" "文件管理器"
set_df "$R/usr/share/applications/org.xfce.ristretto.desktop" "Name[zh_CN]" "看图"
set_df "$R/usr/share/applications/xarchiver.desktop" "Name[zh_CN]" "压缩与解压"
set_df "$R/usr/share/applications/galculator.desktop" "Name[zh_CN]" "计算器"
set_df "$R/usr/share/applications/xfce4-terminal.desktop" "Name[zh_CN]" "终端"
set_df "$R/usr/share/applications/xfce4-taskmanager.desktop" "Name[zh_CN]" "任务管理器"
set_df "$R/usr/share/applications/xfce4-screenshooter.desktop" "Name[zh_CN]" "截图"
set_df "$R/usr/share/applications/btrfs-assistant.desktop" "Name[zh_CN]" "系统备份与还原"
set_df "$R/usr/share/applications/fcitx-configtool.desktop" "Name[zh_CN]" "输入法设置"
set_df "$R/usr/share/applications/fedora-pe-network.desktop" "Categories" "GTK;Settings;X-XFCE-SettingsDialog;X-XFCE-NetworkSettings;Network;"
set_df "$R/usr/share/applications/fcitx.desktop" "NoDisplay" "true"
set_df "$R/usr/share/applications/htop.desktop" "NoDisplay" "true"
set_df "$R/usr/share/applications/blueman-adapters.desktop" "NoDisplay" "true"
set_df "$R/usr/share/applications/xfce4-about.desktop" "NoDisplay" "true"
set_df "$R/usr/share/applications/thunar-bulk-rename.desktop" "NoDisplay" "true"
set_df "$R/usr/share/applications/org.xfce.mousepad-settings.desktop" "NoDisplay" "true"
set_df "$R/usr/share/applications/org.pulseaudio.pavucontrol.desktop" "NoDisplay" "true"

echo "=== [7/8] Adding XFCE gschema override (Mousepad dark + line numbers, GTK4 dark) ==="
sudo tee "$R/usr/share/glib-2.0/schemas/99-fedora-pe-xfce.gschema.override" >/dev/null <<'EOF'
[org.gnome.desktop.interface]
color-scheme='prefer-dark'
gtk-theme='Windows-10-Dark'
icon-theme='Papirus-Dark'
font-name='WenQuanYi Micro Hei 10'
document-font-name='WenQuanYi Micro Hei 10'
monospace-font-name='WenQuanYi Micro Hei Mono 10'

[org.xfce.mousepad.preferences.view]
color-scheme='oblivion'
show-line-numbers=true
auto-indent=true
highlight-current-line=true
match-braces=true
tab-width=4
font-name='WenQuanYi Micro Hei Mono 10'
use-default-monospace-font=false
EOF

sudo podman run --rm --network=none -v "$R:/target:rw" registry.fedoraproject.org/fedora:45 \
  chroot /target glib-compile-schemas /usr/share/glib-2.0/schemas/

echo "=== [8/8] Verifying live/skel desktop files ==="
ls -la "$R/etc/skel/桌面/" "$R/usr/share/applications/switch-theme.desktop" "$R/usr/share/applications/fedora-pe-apps.desktop"
echo "XFCE_CONFIG_DONE"
