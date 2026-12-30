# Fedora 45 PE

轻量、开箱即用的简体中文 Linux Live 与可安装系统，基于 **Fedora 45**（内核 `7.3.11-300.fc45.x86_64`）与 **XFCE 4.20** 桌面，搭配完整 **Papirus** 亮/暗双图标主题与自定义玻璃壁纸。

## 当前版本：`v7.1`（离线解包 + 在线下包双模式安装，本地已验证）

### 核心特性
- **双模式安装器（效果完全一致）**
  - 双击桌面 **`安装系统`** 弹出二选一窗口（带 USTC 连通性预检）：
    - **`离线解包安装（推荐 · 快）`**：Calamares `unpackfs` 直接解包 `LiveOS/squashfs.img`（`zstd -12 1M`），无需联网，约 2~3 分钟。
    - **`在线下包安装（需联网 · 最新包）`**：`calamares -c /etc/calamares-online` 现场从 **中科大 USTC** 下载安装最新 Fedora 45 RPM（`162` 个顶级包，缓存落在目标盘不占 Live 内存），再套用 `13 MiB` 定制覆盖包 `overlay.tar.xz`，约 6~7 分钟。
  - 两种模式装完后桌面、主题、中文语言包、图标、输入法、Btrfs 三子卷与快照功能一致，且自动清理安装器残留。
- **XFCE 4.20 轻量桌面**
  - 原生 `xfwm4` 窗口装饰（窗口左上角真实应用图标 + 右上角平直 `— □ ×`）
  - 统一 `42px` 任务栏、`WhiskerMenu` 开始菜单（`Super_L` 唤起）
  - `Windows-10` / `Windows-10-Dark` + 完整 `Papirus` 亮/暗双图标 + `switch-theme` 一键切换亮/暗模式
- **简体中文开箱即用**
  - 全量 `zh_CN` 语言包、`fcitx` v4 拼音亮/暗双皮肤与蓝底 `[中]` / `[EN]` 图标、`在此打开终端`、`设置管理器` 整合声音/蓝牙/网络/系统备份与还原、原生 GTK3 `装机必备`（13 款国内 Flathub 软件）、桌面预装图标首次登录自动标记受信任。
- **Btrfs 快照与回滚**
  - 独立子卷 `/@`、`/@home`、`/@snapshots` + `snapper` + `grub-btrfs` + `dnf5-snapper-hook`（成对 `pre`/`post` 快照，优先走 D-Bus 同步）
  - `grub-btrfs` 自动注入 `systemd.volatile=overlay`，重启进只读快照可直进完整可写 XFCE 桌面且不修改原快照，回滚系统不丢 `/@home` 个人文件。

## 实测数据（VMware UEFI）
| 指标 | 离线解包 `v7.0.2` | 在线下包 `v7.1` |
| --- | --- | --- |
| ISO 大小 | `1099.77 MiB` | **`1113 MiB`**（含 `overlay.tar.xz`） |
| 安装方式 | 解包 `squashfs.img` | **USTC `dnf5` 现下 817+ 包 + 覆盖包** |
| 安装耗时（2G 虚拟机） | ~3 分钟 | **6 分 40 秒** |
| 内存占用 | `567~616 MiB` | **`605 MiB`** |
| Btrfs 与快照 | `/@` `/@home` `/@snapshots` + `#1` | **完全一致** |

## 目录说明
- `config/`：XFCE4、Thunar、Calamares（离线 + 在线双套）、`fedora-pe` 包清单、LightDM、fcitx、主题 CSS 覆写、`dnf5-snapper-hook`、`grub-btrfs` 配置等
- `assets/`：亮/暗壁纸、GRUB2 主题、`fcitx` 皮肤与 `[中]` 托盘图标
- `scripts/`：ISO 构建脚本及迁移、维护、双模式构建脚本

> 本仓库仅记录本地构建配置，不含镜像文件与任何凭证。
