#!/usr/bin/env bash
set -euo pipefail
WORK=/home/yxl/distro-work
R=$WORK/rootfs
SCRATCH=/mnt/c/Users/Administrator/.gemini/antigravity/brain/94c94338-6624-4df4-8f00-c5a0375b4f1c/scratch
XFCONF="$R/etc/xdg/xfce4/xfconf/xfce-perchannel-xml"

echo "=== [1/5] Fixing xfce4-panel.xml (exact launcher filenames + 2-line clock + flat panel) ==="
sudo tee "$XFCONF/xfce4-panel.xml" >/dev/null <<'EOF'
<?xml version="1.1" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="dark-mode" type="bool" value="true"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=8;x=640;y=779"/>
      <property name="length" type="double" value="100"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="icon-size" type="uint" value="22"/>
      <property name="size" type="uint" value="42"/>
      <property name="background-style" type="uint" value="0"/>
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
        <value type="string" value="org.mozilla.firefox.desktop"/>
      </property>
    </property>
    <property name="plugin-3" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="thunar.desktop"/>
      </property>
    </property>
    <property name="plugin-4" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="org.xfce.mousepad.desktop"/>
      </property>
    </property>
    <property name="plugin-5" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="xfce4-terminal.desktop"/>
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
      <property name="digital-layout" type="uint" value="1"/>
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

# Remove unused mismatched launcher-* copy dirs so xfce4-panel uses /usr/share/applications/ directly
sudo rm -rf "$R/etc/xdg/xfce4/panel/launcher-"*

echo "=== [2/5] Hiding 21 GB volume icon on desktop & disabling fcitx-notificationitem for [EN]/[拼] ==="
sudo sed -i 's|<property name="show-removable" type="bool" value="true"/>|<property name="show-removable" type="bool" value="false"/>|' "$XFCONF/xfce4-desktop.xml"
sudo mkdir -p "$R/etc/skel/.config/fcitx/addon"
sudo tee "$R/etc/skel/.config/fcitx/addon/fcitx-notificationitem.conf" >/dev/null <<'EOF'
[Addon]
Name=fcitx-notificationitem
Enabled=False
EOF
# Also ensure MainWindowHideMode=Hide and fedora-pe-dark skin
sudo tee "$R/etc/skel/.config/fcitx/conf/fcitx-classic-ui.config" >/dev/null <<'EOF'
[ClassicUI]
VerticalList=False
MainWindowHideMode=Hide
SkinType=fedora-pe-dark
Font=文泉驿微米黑
FontSize=14
MenuFontSize=12
EOF

echo "=== [3/5] Fixing WhiskerMenu flat selection & uniform panel/tasklist CSS (dark + light) ==="
sudo python3 - <<'PY'
marker = "/* === FEDORA_PE_XFCE_PANEL_POLISH === */"
dark_css = """
/* === FEDORA_PE_XFCE_PANEL_POLISH === */
.xfce4-panel,
.xfce4-panel .background,
.xfce4-panel.background {
  background-color: #141a24;
  background-image: none;
  color: #f0f4f9;
  border-top: 1px solid #263244;
  box-shadow: none;
}
.xfce4-panel button,
.xfce4-panel .tasklist button {
  background-color: transparent;
  background-image: none;
  border: none;
  border-radius: 2px;
  box-shadow: none;
  color: #f0f4f9;
  padding: 0 6px;
}
.xfce4-panel button:hover,
.xfce4-panel .tasklist button:hover {
  background-color: rgba(255, 255, 255, 0.12);
}
.xfce4-panel .tasklist button:checked {
  background-color: rgba(59, 130, 246, 0.25);
  border-bottom: 2px solid #60a5fa;
}
#whiskermenu-window,
#whiskermenu-window scrolledwindow,
#whiskermenu-window viewport {
  background-color: #18202c;
  color: #f0f4f9;
  border-color: #2b3a4f;
}
#whiskermenu-window button {
  background-image: none;
  border: none;
  box-shadow: none;
}
#whiskermenu-window button:checked,
#whiskermenu-window button:active,
#whiskermenu-window treeview:selected {
  background-image: none;
  background-color: #2563eb;
  color: #ffffff;
}
#whiskermenu-window button:hover {
  background-image: none;
  background-color: rgba(59, 130, 246, 0.22);
}
"""
light_css = """
/* === FEDORA_PE_XFCE_PANEL_POLISH === */
.xfce4-panel,
.xfce4-panel .background,
.xfce4-panel.background {
  background-color: #e9eff7;
  background-image: none;
  color: #18202c;
  border-top: 1px solid #c6d3e3;
  box-shadow: none;
}
.xfce4-panel button,
.xfce4-panel .tasklist button {
  background-color: transparent;
  background-image: none;
  border: none;
  border-radius: 2px;
  box-shadow: none;
  color: #18202c;
  padding: 0 6px;
}
.xfce4-panel button:hover,
.xfce4-panel .tasklist button:hover {
  background-color: rgba(0, 120, 212, 0.14);
}
.xfce4-panel .tasklist button:checked {
  background-color: rgba(0, 120, 212, 0.18);
  border-bottom: 2px solid #0067c0;
}
#whiskermenu-window,
#whiskermenu-window scrolledwindow,
#whiskermenu-window viewport {
  background-color: #f3f7fc;
  color: #18202c;
  border-color: #c6d3e3;
}
#whiskermenu-window button {
  background-image: none;
  border: none;
  box-shadow: none;
}
#whiskermenu-window button:checked,
#whiskermenu-window button:active,
#whiskermenu-window treeview:selected {
  background-image: none;
  background-color: #0067c0;
  color: #ffffff;
}
#whiskermenu-window button:hover {
  background-image: none;
  background-color: rgba(0, 103, 192, 0.14);
}
"""
for path, add in [
    ("/home/yxl/distro-work/rootfs/usr/share/themes/Windows-10-Dark/gtk-3.20/gtk.css", dark_css),
    ("/home/yxl/distro-work/rootfs/usr/share/themes/Windows-10/gtk-3.20/gtk.css", light_css),
]:
    with open(path, "r", encoding="utf-8") as f:
        s = f.read()
    if marker in s:
        s = s.split(marker)[0].rstrip() + "\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(s + add)
print("Patched both themes with crisp flat panel & WhiskerMenu CSS.")
PY

echo "=== [4/5] Updating switch-theme to rely cleanly on theme CSS + clean panel restart ==="
sudo tee "$R/usr/bin/switch-theme" >/dev/null <<'EOF'
#!/bin/bash
set -e
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"

STATE_FILE="$HOME/.config/fedora-pe-theme"
CUR=$(cat "$STATE_FILE" 2>/dev/null || echo "dark")
TARGET="${1:-toggle}"
if [ "$TARGET" = "toggle" ]; then
  if [ "$CUR" = "dark" ]; then TARGET="light"; else TARGET="dark"; fi
fi

FCITX_UI="$HOME/.config/fcitx/conf/fcitx-classic-ui.config"
mkdir -p "$HOME/.config/fcitx/conf" "$HOME/.config/xfce4/terminal"
rm -f "$HOME/.config/gtk-3.0/gtk.css"

if [ "$TARGET" = "light" ]; then
  GTK_THEME="Windows-10"
  ICON_THEME="Papirus-Light"
  CURSOR_THEME="DMZ-Black"
  WALL="/usr/share/backgrounds/win10-light.jpg"
  COLOR_SCHEME="default"
  DARK_MODE="false"
  FCITX_SKIN="fedora-pe-light"
  MP_SCHEME="classic"
  TERM_BG="#ffffff"
  TERM_FG="#18202c"
  MSG="亮色主题"
else
  GTK_THEME="Windows-10-Dark"
  ICON_THEME="Papirus-Dark"
  CURSOR_THEME="DMZ-White"
  WALL="/usr/share/backgrounds/win10-dark.jpg"
  COLOR_SCHEME="prefer-dark"
  DARK_MODE="true"
  FCITX_SKIN="fedora-pe-dark"
  MP_SCHEME="oblivion"
  TERM_BG="#141a24"
  TERM_FG="#e2e8f0"
  MSG="暗色主题"
fi

# 1. Instant xfconf live updates (zero process kills for WM/desktop/apps!)
xfconf-query -c xsettings -p /Net/ThemeName -s "$GTK_THEME" --create -t string 2>/dev/null || true
xfconf-query -c xsettings -p /Net/IconThemeName -s "$ICON_THEME" --create -t string 2>/dev/null || true
xfconf-query -c xsettings -p /Gtk/CursorThemeName -s "$CURSOR_THEME" --create -t string 2>/dev/null || true
xfconf-query -c xfwm4 -p /general/theme -s "$GTK_THEME" --create -t string 2>/dev/null || true
xfconf-query -c xfce4-notifyd -p /theme -s "$GTK_THEME" --create -t string 2>/dev/null || true
xfconf-query -c xfce4-panel -p /panels/dark-mode -s "$DARK_MODE" --create -t bool 2>/dev/null || true

# 2. Switch all monitor wallpaper properties cleanly
for prop in $(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep 'last-image$' || true); do
  xfconf-query -c xfce4-desktop -p "$prop" -s "$WALL" 2>/dev/null || true
done

# 3. Sync GTK4 / Firefox prefers-color-scheme & Mousepad editor canvas
gsettings set org.gnome.desktop.interface color-scheme "$COLOR_SCHEME" 2>/dev/null || true
gsettings set org.gnome.desktop.interface gtk-theme "$GTK_THEME" 2>/dev/null || true
gsettings set org.gnome.desktop.interface icon-theme "$ICON_THEME" 2>/dev/null || true
gsettings set org.xfce.mousepad.preferences.view color-scheme "$MP_SCHEME" 2>/dev/null || true

# 4. Sync xfce4-terminal colors
TERM_RC="$HOME/.config/xfce4/terminal/terminalrc"
if [ -f "$TERM_RC" ]; then
  sed -i "s|^ColorBackground=.*|ColorBackground=$TERM_BG|; s|^ColorForeground=.*|ColorForeground=$TERM_FG|" "$TERM_RC"
else
  printf "[Configuration]\nFontName=WenQuanYi Micro Hei Mono 10\nColorBackground=%s\nColorForeground=%s\nScrollingBar=TERMINAL_SCROLLBAR_RIGHT\n" "$TERM_BG" "$TERM_FG" > "$TERM_RC"
fi

# 5. Sync fcitx skin
if [ -f "$FCITX_UI" ]; then
  sed -i "s|^SkinType=.*|SkinType=$FCITX_SKIN|" "$FCITX_UI"
else
  printf "[ClassicUI]\nVerticalList=False\nMainWindowHideMode=Hide\nSkinType=%s\nFont=文泉驿微米黑\nFontSize=14\nMenuFontSize=12\n" "$FCITX_SKIN" > "$FCITX_UI"
fi
command -v fcitx-remote >/dev/null 2>&1 && fcitx-remote -r >/dev/null 2>&1 || true

# 6. Refresh panel wrapper subprocesses so systray/pulseaudio/clock match theme seamlessly
if pgrep -x xfce4-panel >/dev/null 2>&1; then
  xfce4-panel -r >/dev/null 2>&1 || true
fi

echo "$TARGET" > "$STATE_FILE"
command -v notify-send >/dev/null 2>&1 && notify-send "主题已切换" "当前模式：$MSG" || true
EOF
sudo chmod 0755 "$R/usr/bin/switch-theme"
# Remove stale ~/.config/gtk-3.0/gtk.css from skel so theme CSS controls panel cleanly
sudo rm -f "$R/etc/skel/.config/gtk-3.0/gtk.css"

echo "=== [5/5] Rebuilding XFCE v7.0 ISO ==="
tr -d '\r' < "$SCRATCH/02_build_iso_v644.sh" > /tmp/02_build_iso_v70.sh
chmod +x /tmp/02_build_iso_v70.sh
bash /tmp/02_build_iso_v70.sh
rm -f /tmp/02_build_iso_v70.sh
