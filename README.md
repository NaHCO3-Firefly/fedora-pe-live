# Fedora 45 PE

轻量、开箱即用的简体中文 Linux Live 与可安装系统，基于 **Fedora 45**（内核 `7.3.11-300.fc45.x86_64`）与 **XFCE 4.20** 桌面，搭配完整 **Papirus** 亮/暗双图标主题与自定义玻璃壁纸。

## 当前版本：`v7.0.2`（本地构建验证）

### 核心特性
- **XFCE 4.20 轻量桌面（从 MATE 完整迁移）**
  - 原生 `xfwm4` 窗口装饰（窗口左上角真实应用图标 + 右上角平直 `— □ ×`）
  - 统一 `42px` 任务栏、`WhiskerMenu` 开始菜单（`Super_L` 唤起，带搜索与收藏夹）
  - `Windows-10` / `Windows-10-Dark` GTK3 主题 + 完整 `Papirus` / `Papirus-Light` / `Papirus-Dark` 图标 + `switch-theme` 一键无感切换亮/暗模式（联动壁纸、Firefox、Mousepad、终端、`fcitx` 皮肤）
- **简体中文开箱即用**
  - 全量 `zh_CN` 语言包（`%_install_langs C:en:en_US:zh:zh_CN:zh_CN.UTF-8`）
  - `fcitx` v4 拼音亮/暗双皮肤 + 蓝底圆角 `[中]` / `[EN]` 托盘图标，`Ctrl+Space` 一键切换
  - 桌面右键 **`在此打开终端`**；`设置管理器` 整合 **`声音`**、**`蓝牙管理器`**、**`网络连接`**、**`系统备份与还原`** 与 **`文件管理设置`**，隐藏技术向 `设置编辑器`
  - 内置 **`装机必备`**（GTK3 原生界面，13 款国内 Flathub 常用软件）
  - 预装图标首次登录自动标记受信任（安全白名单校验 SHA-256），双击零弹窗直开
- **直压 `zstd -12 1M` SquashFS + Btrfs 快照与回滚**
  - 直接从 `/target` 生成 `LiveOS/squashfs.img`（`zstd -12 -b 1M`），取消嵌套 `ext4` 镜像
  - Calamares `unpackfs` 直接解包 `squashfs.img`；全盘 Btrfs 自动划分独立子卷 `/@`、`/@home`、`/@snapshots`（回滚系统不丢 `/@home` 个人文件）
  - 预装 `snapper` + `grub-btrfs` + 自定义 **GRUB2** 中文主题 + **`dnf5-snapper-hook`**（每次 `dnf5` 自动成对创建 `pre`/`post` 快照，优先走 D-Bus 同步 `snapperd`）
  - `grub-btrfs` 自动注入 **`systemd.volatile=overlay`**，重启进入只读快照可直进完整可写 XFCE 桌面且不污染原快照
  - 安装时自动识别笔记本/台式机，仅在笔记本启用 `xfce4-power-manager` 电池托盘

## 实测数据（VMware UEFI）
| 指标 | MATE `v6.4.3` | XFCE `v7.0` | XFCE `v7.0.2` |
| --- | --- | --- | --- |
| ISO 大小 | `1213.22 MiB` | `1099.76 MiB` | **`1099.77 MiB`** |
| 硬盘冷启动 | `12.85s` | `12.69s` | **`10.72s`（回滚后）/ `12.25s`** |
| 失败服务 | `0` | `0` | **`0`** |

- 当前本地 ISO：`fedora-pe-live-x86_64.iso`（`1153189888` bytes）
- SHA256：`bd3ffb37c0eb30c5fcff592cb075021fc36fd835c8ce7ffe045a53a9607e2d1a`

## 目录说明
- `config/`：XFCE4、Thunar、Calamares、LightDM、fcitx、应用菜单、桌面白名单脚本、主题 CSS 覆写、`dnf5-snapper-hook`、`grub-btrfs` 配置等
- `assets/`：亮/暗壁纸、GRUB2 主题、`fcitx` 皮肤与 `[中]` 托盘图标
- `scripts/`：ISO 构建脚本（`02_build_iso_v644.sh`）及迁移与维护脚本（`xfce_02_*.sh` ~ `snap_fix_rootfs_v702.sh`）

> 本仓库仅记录本地构建配置，不含镜像文件与任何凭证。
