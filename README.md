# Fedora 45 PE Live

轻量级自定义 **Fedora 45 (`x86_64`)** Live 与可安装桌面系统构建工作区（WSL + Podman 容器构建，原生 `dracut-live` + `grub2` UEFI/BIOS 混合引导 + `Calamares 3.3.14` 图形安装器）。

## 主要特性

- **底层与引导**：Fedora 45 + USTC 镜像源 + `dracut-live` + `LiveOS/squashfs.img` (`zstd -6`) + `grub2` UEFI/BIOS 混合 ISO（约 `1213 MiB`）。
- **自定义 GRUB2 主题**：基于 `catppuccin/grub` 改造的 `fedora-pe` 主题（暗色玻璃壁纸、纯白 `f` Logo、蓝条高亮、`Unifont` 中文菜单与倒计时），**Live ISO 与安装后的硬盘系统共用**；修复 `/etc/grub.d/10_linux` 使主菜单显示 `Fedora 45 PE`。
- **轻量桌面与完整中文**：MATE 核心 + 原生编译的补丁版 `vala-panel2`（菜单标题 `Fedora 45 PE`、全中文音量/网络菜单、置顶保活 `stalonetray` 不被点击压盖）；修复容器基础镜像 `%_install_langs en_US` 限制，补齐桌面与核心 RPM 简体中文翻译（`zh_CN` `.mo` 文件 `3 → 65` 个）。
- **双套主题、图标与输入法皮肤**：
  - 亮/暗双主题一键切换（`/usr/bin/switch-theme`），**切换时不杀 Caja 文件管理器窗口**，同步 GTK3/GTK4、Firefox `color-scheme`、Pluma 配色、亮色白底通知弹窗、`.caja-desktop` 图标文字高对比度与输入法皮肤。
  - 完整 `Papirus` / `Papirus-Light` / `Papirus-Dark` 图标与双套自定义壁纸。
  - 自定义 **`fcitx` v4 拼音皮肤**（`fedora-pe-dark` / `fedora-pe-light`，含自定义 `[拼]`/`[EN]` 托盘图标、`文泉驿微米黑` 14pt、实心 `1px` 细边框适配非合成 X11 无黑角），默认精简输入法列表使 `Ctrl+Space` 一次切换中/英。
- **经典任务栏与托盘**：双行居中时钟（`HH:MM / YYYY/MM/DD`）；轻量 `stalonetray` 显示输入法、网络、蓝牙图标；安装时自动探测是否为笔记本（电池 / DMI `chassis_type`），仅笔记本启用 `mate-power-manager`。
- **面向中国用户默认配置**：`zh_CN.UTF-8`、`Asia/Shanghai`、`LOCAL` 硬件时钟、USTC `dnf5` 源、8 个中文标准 XDG 用户目录、`ntfs-3g` / `exfatprogs`、`zram-generator`（`ram/2`, `zstd`）、`chrony` 国内 NTP（安装后启用）。
- **精简实用软件**：
  - **Firefox**（`zh-CN` 语言包，秒开 `about:home`，移除首次隐私声明页签与默认外文书签，内置 `常用网站` 书签夹与百度搜索）
  - `MATE 终端`、`Pluma`、`eom`、`mpv`、`pavucontrol`、`bluez` / `blueman`、`libva-intel-media-driver`、`application/pdf` 默认 Firefox 打开
  - **`装机必备`（`fedora-pe-apps`）**：基于 `flatpak` + 上海交大 Flathub 国内镜像 + `zenity`（中文「安装/取消」按钮），一键勾选微信、QQ、WPS Office 365、VS Code
- **Btrfs 独立子卷、Snapper 快照与开机回滚**：
  - 默认 `Btrfs`（`compress=zstd:1,noatime`），独立子卷 `@` → `/`、`@home` → `/home`、`@snapshots` → `/.snapshots`（修复 Calamares 3.3.14 `fstab/main.py` 区分 `Btrfs`/`btrfs` 大小写导致漏写子卷的 bug）
  - 集成 `snapper`、`btrfs-assistant`、`libdnf5-plugin-actions` 与 **`grub-btrfs`**（「Fedora 45 PE 快照回滚」）
  - 安装后先执行 `dracut` 生成非 Live `initramfs`（含 `btrfs` 驱动），再拍初始快照 `#1`，确保初始快照可直接引导

## 目录结构

- `scripts/`：各阶段构建与审计脚本（`build_vp2.sh`、`02_build_iso.sh`、`02_build_iso_v641.sh`、`gen_fcitx_skins.py`、`09_build_v6_4.sh`、`09b_finish_v6_4.sh`、`10_polish_v6_4_1.sh`、`11_add_live_grub_theme.sh` 等）。
- `config/`：Calamares 配置与品牌主题、`vala-panel2` 配置/CSS、`stalonetrayrc`、`fcitx` 配置、`firefox` 策略、`grub` (`10_linux`)、`grub-btrfs`、`rpm` 语言宏、`applications`、`autostart`、`fedora-pe-apps`、`switch-theme`、`dnf5` Snapper 钩子、安装后脚本。
- `assets/`：双套桌面壁纸（`backgrounds/`）、双套 `fcitx` 皮肤（`fcitx-skins/`）、GRUB2 主题（`grub-theme-fedora-pe/`）。
- `vala-panel2-src/`：适配 Fedora 45 并打好补丁的 `vala-panel2 0.5.1` 源码。

## 说明

- 本仓库仅包含构建脚本、配置、素材与补丁源码，不包含构建缓存（`fedora-cache/`）、`rootfs/`、VM 磁盘和 `.iso` 成品。
