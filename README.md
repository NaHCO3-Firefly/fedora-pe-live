# Fedora 45 PE Live

轻量级自定义 **Fedora 45 (`x86_64`)** Live 与可安装桌面系统构建工作区（WSL + Podman 容器构建，原生 `dracut-live` + `grub2` UEFI/BIOS 混合引导 + `Calamares 3.3.14` 图形安装器）。

## 主要特性

- **底层与引导**：Fedora 45 + USTC 镜像源 + `dracut-live` + `LiveOS/squashfs.img` (`zstd -6`) + `grub2` UEFI/BIOS 混合 ISO（约 `1071 MiB`）。
- **轻量桌面**：MATE 核心 + 原生编译的补丁版 `vala-panel2`（移除 `pipewire`/`wireplumber`/`caja` 抢占循环、修复 `sound.vala` 菜单与 `volctl`）。
- **双套主题与图标**：亮/暗双主题一键切换（`/usr/bin/switch-theme`）、完整 `Papirus` / `Papirus-Light` / `Papirus-Dark` 图标与双套自定义壁纸。
- **系统托盘**：轻量 `stalonetray`（89 KiB，贴在音量图标左侧），显示 **`fcitx` 输入法指示器** 与 **网络图标**，并随亮/暗主题自动换色。
- **面向中国用户默认配置**：`zh_CN.UTF-8`、`Asia/Shanghai`、`LOCAL` 硬件时钟、USTC `dnf5` 源、轻量 `fcitx` v4 拼音（`Ctrl+Space`）、`ntfs-3g` / `exfatprogs`、`zram-generator`（`ram/2`, `zstd`）、`chrony` 国内 NTP（安装后启用）。
- **Btrfs 独立子卷与 Snapper 快照**：
  - 安装器默认文件系统：`Btrfs`（`compress=zstd:1,noatime`）
  - 独立子卷：`@` → `/`、`@home` → `/home`、`@snapshots` → `/.snapshots`
  - 集成 `snapper`、`btrfs-assistant` 与 `libdnf5-plugin-actions`（`dnf5` 事务前后自动拍快照）
  - GRUB 关闭 `BLSCFG`（`GRUB_ENABLE_BLSCFG=false`），确保内核菜单项直接生成并携带 `rootflags=subvol=@`。

## 目录结构

- `scripts/`：各阶段构建与审计脚本（`build_vp2.sh`、`02_build_iso.sh`、`04_build_v4.sh`、`05_patch_v5.sh`、`06_build_v6.sh`、`06b_build_v6_1.sh` 等）。
- `config/`：Calamares 配置与品牌主题、`vala-panel2` 面板配置/CSS、`stalonetrayrc`、`fcitx` 配置、`switch-theme`、`dnf5` Snapper 钩子、安装后脚本。
- `assets/backgrounds/`：暗色与亮色双套桌面壁纸。
- `vala-panel2-src/`：适配 Fedora 45 并打好补丁的 `vala-panel2 0.5.1` 源码。

## 说明

- 本仓库仅包含构建脚本、配置、壁纸与补丁源码，不包含构建缓存（`fedora-cache/`）、`rootfs/`、VM 磁盘和 `.iso` 成品。
- 图标主题与桌面 GTK 主题在构建时从 Fedora 源及上游仓库获取，未直接打包冗余缓存。
