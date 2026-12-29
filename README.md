# Fedora 45 PE Live

轻量级自定义 **Fedora 45 (`x86_64`)** Live 与可安装桌面系统构建工作区（WSL + Podman 容器构建，原生 `dracut-live` + `grub2` UEFI/BIOS 混合引导 + `Calamares 3.3.14` 图形安装器）。

## 主要特性

- **底层与引导**：Fedora 45 + USTC 镜像源 + `dracut-live` + `LiveOS/squashfs.img` (`zstd -6`) + `grub2` UEFI/BIOS 混合 ISO（约 `1197 MiB`）。
- **轻量桌面**：MATE 核心 + 原生编译的补丁版 `vala-panel2`（移除 `pipewire`/`wireplumber`/`caja` 抢占循环、修复 `sound.vala` 菜单与 `volctl`）。
- **双套主题与图标**：亮/暗双主题一键切换（`/usr/bin/switch-theme`）、完整 `Papirus` / `Papirus-Light` / `Papirus-Dark` 图标与双套自定义壁纸。
- **经典任务栏与托盘**：双行居中时钟（`HH:MM / YYYY/MM/DD`）；轻量 `stalonetray`（89 KiB）显示 **`fcitx` 输入法指示器**、**网络图标**，在存在蓝牙适配器时自动显示 `blueman`；安装时自动探测是否为笔记本（检查电池与 DMI `chassis_type`），仅笔记本启用 `mate-power-manager` 电量图标。
- **面向中国用户默认配置**：`zh_CN.UTF-8`、`Asia/Shanghai`、`LOCAL` 硬件时钟、USTC `dnf5` 源、轻量 `fcitx` v4 拼音（`Ctrl+Space`）、8 个中文标准 XDG 用户目录（`桌面/下载/模板/公共/文档/音乐/图片/视频`）、`ntfs-3g` / `exfatprogs`、`zram-generator`（`ram/2`, `zstd`）、`chrony` 国内 NTP（安装后启用）。
- **精简实用软件**：
  - 浏览器：**Firefox**（含 `zh-CN` 简体中文语言包，桌面与任务栏直达）
  - 常用工具：`MATE 终端`、`Pluma` 编辑器、`eom` 看图、`mpv` 影音、`pavucontrol` 音量控制
  - 硬件与加速：`bluez` / `blueman` 蓝牙、`libva-intel-media-driver` Intel 视频硬解
  - **`装机必备`（`fedora-pe-apps`）**：基于 `flatpak` + 上海交大 Flathub 国内镜像 + `zenity`，一键勾选安装微信、QQ、WPS Office 365、VS Code
- **Btrfs 独立子卷、Snapper 快照与开机回滚**：
  - 安装器默认文件系统：`Btrfs`（`compress=zstd:1,noatime`）
  - 独立子卷：`@` → `/`、`@home` → `/home`、`@snapshots` → `/.snapshots`
  - 集成 `snapper`、`btrfs-assistant`、`libdnf5-plugin-actions`（`dnf5` 事务前后自动拍快照）与 **`grub-btrfs`**（`grub-btrfsd` 监控 `/.snapshots` 自动更新 `/boot/grub2/grub-btrfs.cfg`，在开机 GRUB 菜单提供「Fedora 45 PE 快照回滚」）
  - 安装后脚本先生成非 Live `initramfs`（含 `btrfs` 驱动）再拍初始快照 `#1`，确保初始快照可正常引导
  - GRUB 关闭 `BLSCFG`（`GRUB_ENABLE_BLSCFG=false`），确保内核菜单项直接生成并携带 `rootflags=subvol=@`。

## 目录结构

- `scripts/`：各阶段构建与审计脚本（`build_vp2.sh`、`02_build_iso.sh`、`04_build_v4.sh`、`05_patch_v5.sh`、`06_build_v6.sh`、`06b_build_v6_1.sh`、`07_build_v6_2.sh`、`08_build_v6_3.sh`、`08b_patch_v6_3_1.sh`、`08c_patch_v6_3_2.sh` 等）。
- `config/`：Calamares 配置与品牌主题、`vala-panel2` 面板配置/CSS、`stalonetrayrc`、`fcitx` 配置、`firefox` 中文策略、`grub-btrfs` 配置、`autostart`、`装机必备` (`fedora-pe-apps`)、`switch-theme`、`dnf5` Snapper 钩子、安装后脚本。
- `assets/backgrounds/`：暗色与亮色双套桌面壁纸。
- `vala-panel2-src/`：适配 Fedora 45 并打好补丁的 `vala-panel2 0.5.1` 源码。

## 说明

- 本仓库仅包含构建脚本、配置、壁纸与补丁源码，不包含构建缓存（`fedora-cache/`）、`rootfs/`、VM 磁盘和 `.iso` 成品。
- 图标主题、桌面 GTK 主题、Firefox `zh-CN` 语言包及 `grub-btrfs` 在构建时从上游或 Fedora 源获取。
