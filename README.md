# Fedora 45 PE

轻量、开箱即用的简体中文 Linux Live 与可安装系统，基于 **Fedora 45**（内核 `7.3.11-300.fc45.x86_64`）与 **XFCE 4.20** 桌面，搭配完整 **Papirus** 亮/暗双图标主题与自定义玻璃壁纸。

## 当前版本：`v7.0.1`（本地构建验证）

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
- **直压 `zstd -12 1M` SquashFS + Btrfs 快照安装**
  - 直接从 `/target` 生成 `LiveOS/squashfs.img`（`zstd -12 -b 1M`），取消嵌套 `ext4` 镜像
  - Calamares `unpackfs` 直接解包 `squashfs.img`；全盘 Btrfs 自动划分独立子卷 `/@`、`/@home`、`/@snapshots`
  - 预装 `snapper` + `grub-btrfs` + 自定义 **GRUB2** 中文主题，安装即生成可启动初始快照 `#1`
  - 安装时自动识别笔记本/台式机，仅在笔记本启用 `xfce4-power-manager` 电池托盘

## 实测数据（VMware UEFI）
| 指标 | MATE `v6.4.3` | XFCE `v7.0` | XFCE `v7.0.1` |
| --- | --- | --- | --- |
| ISO 大小 | `1213.22 MiB` | `1099.76 MiB` | **`1099.77 MiB`** |
| 硬盘冷启动 | `12.85s` | `12.69s` | **`12.25s`** |
| 内存占用（2G 虚拟机） | `601 MiB` | `567 MiB` | `616 MiB`（冷启刚进桌面） |
| 失败服务 | `0` | `0` | **`0`** |

- 当前本地 ISO：`fedora-pe-live-x86_64.iso`（`1153189888` bytes）
- SHA256：`aa01764d2a639683da09c9f26f541d3c2557296174f3fde12bfd097a7c33dc15`

## 目录说明
- `config/`：XFCE4、Thunar、Calamares、LightDM、fcitx、应用菜单、桌面白名单脚本、主题 CSS 覆写等配置
- `assets/`：亮/暗壁纸、GRUB2 主题、`fcitx` 皮肤与 `[中]` 托盘图标
- `scripts/`：ISO 构建脚本（`02_build_iso_v644.sh`）及迁移与维护脚本（`xfce_02_*.sh` ~ `xfce_07_maintain_v701.sh`）

> 本仓库仅记录本地构建配置，不含镜像文件与任何凭证。
