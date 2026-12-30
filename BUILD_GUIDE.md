# 从零制作自定义 Linux Live 发行版（通用步骤 + Fedora 45 PE v7.1 实例）

> 这是一份**纯制作步骤**蓝图（不含测试与发版）。人能快速扫完，丢给 AI 也能直接照做。
> 想换名字、换桌面或换底座时，只需先改下面 6 行参数表。

## 0. 先填这 6 个参数（做新发行版改这里）

| 参数 | 本次实例（Fedora 45 PE v7.1） | 你的新项目填什么 |
| --- | --- | --- |
| 发行版名称 | `Fedora 45 PE` | 如 `MyLinux 1.0` |
| 底座镜像 | `registry.fedoraproject.org/fedora:45` | 同系容器镜像 |
| 镜像源 | 中科大 USTC（`mirrors.ustc.edu.cn`） | 离你最近的源 |
| 桌面环境 | `XFCE 4.20` + `LightDM` | `XFCE` / `KDE` / `GNOME` / `LXQt` |
| Live 用户名 | `live`（免密 sudo + 自动登录） | 自定义 |
| 光盘卷标 `VOLID` | `FEDORA_PE_LIVE` | 大写字母数字下划线（**全处必须一致**） |

---

## 总流程一眼看完

```mermaid
flowchart LR
    A["1. 准备容器环境"] --> B["2. 安装 rootfs"]
    B --> C["3. 桌面/中文/外观定制"]
    C --> D["4. Btrfs 快照(可选)"]
    D --> E["5. 接入安装器"]
    E --> F["6. 压 SquashFS 出 ISO"]
```

### 换底座速查（主线用 Fedora）

| 底座系 | 装包进 `rootfs` | Live 启动引擎 | 常见图形安装器 |
| --- | --- | --- | --- |
| **Fedora / RHEL 系（主线）** | `Podman` + `dnf5 --installroot` | `dracut-live` + `dracut-squash` + `livesys-scripts` | `Calamares` |
| **Debian / Ubuntu 系** | `debootstrap` / `mmdebstrap` + `apt` | `live-boot` + `live-config` + `initramfs-tools` | `Calamares` |
| **Arch Linux 系** | `pacstrap`（或 `archiso`） | `mkinitcpio-archiso` | `Calamares` |

---

## 第 1 步：准备构建环境与目录

**干什么**：建工作目录，准备国内镜像源，避免在宿主机直接装乱依赖。

- 环境建议：Linux 或 WSL2（Ubuntu）+ `podman`（不需要宿主机是 Fedora）。
- 目录结构：
  ```text
  $WORK/
  ├── rootfs/          # 目标系统的完整根目录（所有修改都在这里做）
  ├── fedora-cache/    # dnf5 缓存（挂载复用，省得反复下载）
  ├── iso-out/         # 生成的 .iso 输出目录
  └── ustc.repo        # 国内镜像源配置
  ```
- 镜像源要点：同时写 `[fedora]` 和 `[updates]`，GPG 校验指向容器/目标里的 `/usr/share/pki/rpm-gpg/RPM-GPG-KEY-fedora-$releasever-$basearch`。

---

## 第 2 步：灌入基础系统 + 桌面到 `rootfs`

**干什么**：用官方容器把精简、带桌面和驱动的系统装进 `$WORK/rootfs`。

**关键命令（Fedora 路线）**：
```bash
sudo podman run --rm --privileged --network=host \
  -v "$WORK/ustc.repo:/tmp/ustc.repo:ro" \
  -v "$WORK/fedora-cache:/var/cache/libdnf5:rw" \
  -v "$WORK/rootfs:/target:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
    rm -f /etc/yum.repos.d/*.repo && cp /tmp/ustc.repo /etc/yum.repos.d/ustc.repo
    mkdir -p /target/etc/rpm /target/etc/yum.repos.d /target/usr/share/pki/rpm-gpg
    printf "%%_install_langs C:en:en_US:zh:zh_CN:zh_CN.UTF-8\n" > /target/etc/rpm/macros.image-language-conf
    cp -a /usr/share/pki/rpm-gpg/RPM-GPG-KEY-fedora-45-* /target/usr/share/pki/rpm-gpg/
    cp /tmp/ustc.repo /target/etc/yum.repos.d/ustc.repo
    dnf5 -y --installroot=/target --releasever=45 \
      --setopt=keepcache=True --setopt=install_weak_deps=False --setopt=tsflags=nodocs \
      install "${PKGS[@]}"
  '
```

**包清单按 6 组选（本例共 162 个顶级包）**：
1. **底座与 Live 套件**：`basesystem`、`fedora-release`、`fedora-logos`、`systemd`、`kernel`、`kernel-modules`、`linux-firmware`、`dracut`、`dracut-live`、`dracut-squash`、`dracut-config-generic`、`livesys-scripts`、`squashfs-tools`、`zstd`
2. **文件与命令行工具**：`btrfs-progs`、`e2fsprogs`、`dosfstools`、`exfatprogs`、`ntfs-3g`、`ntfsprogs`、`fuse`、`jq`、`iputils`、`ncurses`、`curl`、`7zip`、`unzip`、`htop`、`rsync`、`sudo`
3. **网络与显卡驱动**：`NetworkManager`、`NetworkManager-wifi`、`network-manager-applet`、`wpa_supplicant`、`xorg-x11-server-Xorg`、`xorg-x11-drv-{intel,amdgpu,nouveau,qxl,vmware,libinput}`、`mesa-dri-drivers`、`open-vm-tools-desktop`、`gvfs-smb`
4. **桌面与默认软件（XFCE 4.20）**：`lightdm`、`lightdm-gtk`、`xfwm4`、`xfdesktop`、`xfce4-session`、`xfce4-settings`、`xfce4-panel`、`xfce4-whiskermenu-plugin`、`xfce4-pulseaudio-plugin`、`xfce4-power-manager`、`xfce4-notifyd`、`xfce4-screenshooter`、`xfce4-taskmanager`、`xfce4-terminal`、`Thunar`、`thunar-archive-plugin`、`thunar-volman`、`mousepad`、`ristretto`、`xarchiver`、`galculator`、`xfce-polkit`、`firefox`、`mpv`、`gparted`、`flatpak`
5. **中文与声音**：`glibc-langpack-{zh,en}`、`wqy-microhei-fonts`、`wqy-zenhei-fonts`、`urw-base35-*`、`fcitx` + `fcitx-pinyin` + `fcitx-{gtk2,gtk3,qt5,configtool,ui-light}`、`pipewire`、`wireplumber`、`pipewire-pulseaudio`、`pavucontrol`
6. **安装器与引导**：`calamares`、`grub2-pc`、`grub2-efi-x64`、`grub2-efi-x64-modules`、`shim-x64`、`efibootmgr`、`os-prober`、`snapper`、`btrfs-assistant`、`inotify-tools`、`libdnf5-plugin-actions`

> **瘦身关键**：`macros.image-language-conf` 只留中英文语言包 + `install_weak_deps=False` + `tsflags=nodocs`，能省几百 MB。

---

## 第 3 步：定制桌面、主题、中文与系统体验

**干什么**：让新用户一开机就是成品，不用自己折腾。

- **语言与时区/时间**：
  - `/etc/locale.conf` 写 `LANG=zh_CN.UTF-8`
  - `/etc/adjtime` 写 `LOCAL`（防 Windows 双系统差 8 小时），启用 `chronyd`
  - `/etc/systemd/zram-generator.conf` 开 `zram` 压缩内存交换（低配机更流畅）
- **Live 自动登录与免密**：
  - 创建用户 `live` + `/etc/sudoers.d/live`
  - `/etc/lightdm/lightdm.conf.d/40-base.conf` 设 `user-session=xfce`
  - `/etc/lightdm/lightdm.conf.d/50-live-autologin.conf` 设 Live 自动登录（**装机后要删掉**）
- **主题与视觉（亮/暗双套）**：
  - 主题：`Windows-10` / `Windows-10-Dark`（`gtk-3.20/gtk.css` 追加细分隔线、柔和开关边框）
  - 图标：完整 `Papirus` / `Papirus-Light` / `Papirus-Dark`（可微调 `audio-volume-muted.svg` 提高静音图标可见度）
  - 壁纸：准备亮/暗两张放 `/usr/share/backgrounds/`
  - 写一键切换脚本 `/usr/bin/switch-theme`，联动壁纸、GTK 主题、图标、终端、Mousepad、Firefox 和输入法皮肤
  - 桌面布局配置放 `/etc/xdg/xfce4/`（面板高度 `42px`、`WhiskerMenu`、`Super_L` 唤起、双行时钟 `HH:MM / YYYY/MM/DD`）和 `/etc/skel/`
- **中文输入法与小细节**：
  - `/etc/profile.d/fcitx.sh` 导出 `GTK_IM_MODULE` / `QT_IM_MODULE` / `XMODIFIERS`
  - 皮肤放 `/usr/share/fcitx/skin/`；把 `/usr/share/fcitx/imicon/pinyin.png` 换成蓝底圆角白字 `[中]` 图标
  - 桌面预装图标信任：写开机脚本 `/usr/libexec/fedora-pe-trust-desktop.sh`（配 `/etc/xdg/autostart/`），仅对白名单 `.desktop` 执行 `chmod +x` 和 `gio set -t string <文件> metadata::xfce-exe-checksum <sha256>`
  - 右键汉化：改 `/etc/xdg/Thunar/uca.xml` 为 `在此打开终端`
  - 设置管理器整理：把声音、蓝牙、网络、系统备份与还原的 `.desktop` 分类调顺，隐藏不需要的 `xfce4-settings-editor.desktop`
  - Firefox 默认政策：`/usr/lib64/firefox/distribution/policies.json`（国内首页/禁遥测/跟随主题）
  - **按需功能**：`/usr/share/grub/themes/fedora-pe/` 放自定义 GRUB2 主题；安装时在 `postinstall.sh` 探测 `/sys/class/power_supply/BAT*` 与 DMI `chassis_type`，只有笔记本才启用电源托盘图标。

---

## 第 4 步（可选）：加上 Btrfs 三子卷与快照回滚

**干什么**：装完系统自动分好独立子卷，升级出错能一键回滚，且不丢个人文件。

1. **规划独立子卷**（Calamares `mount.conf`）：
   - `/` → `/@`
   - `/home` → `/@home`
   - `/.snapshots` → `/@snapshots`
   - 挂载选项：`defaults,compress=zstd:1,noatime`
   - 默认文件系统（`partition.conf`）：`defaultFileSystemType: "Btrfs"`
2. **修复 Calamares 大小写 Bug**：确认 `/usr/lib64/calamares/modules/fstab/main.py` 判断 `btrfs` 时都用 `partition["fs"].lower()`（否则首字母大写的 `"Btrfs"` 会漏写子卷参数）。
3. **安装后初始化 Snapper（放 `postinstall.sh`）**：
   - **先**生成带 `btrfs` 驱动的非 Live `initramfs`（确保 `#1` 号快照可启动）
   - 跑 `snapper --no-dbus -c root create-config /`
   - 删掉 snapper 自动创建的嵌套 `/.snapshots`，改挂独立 `/@snapshots` 子卷
   - 启用 `snapper-timeline.timer`、`snapper-cleanup.timer`、`grub-btrfsd.service`
   - 创建初始快照 `#1`
4. **装包前自动拍快照**（`/usr/libexec/dnf5-snapper-hook` + `/etc/dnf/libdnf5-plugins/actions.d/snapper.actions`）：
   - `pre` 时**必须加 `--print-number`** 存下编号；`post` 时用 `--pre-number "$pre"` 配对
   - 系统 D-Bus 可用时**优先走 D-Bus**，不要无脑加 `--no-dbus`（否则缓存不同步）
5. **允许从 GRUB 启动只读快照**（`grub-btrfs` 源码安装的文件要进覆盖包）：
   - 在 `/etc/default/grub-btrfs/config` 设置：
     ```bash
     GRUB_BTRFS_SNAPSHOT_KERNEL_PARAMETERS="systemd.volatile=overlay"
     ```
   - 作用：重启进只读快照时可直进完整可写桌面，且原快照保持只读干净。

---

## 第 5 步：接入安装器（离线解包 + 可选在线下包）

### 5A. 离线解包模式（默认 · 快）
- `/etc/calamares/modules/unpackfs.conf` 直接解包 `squashfs.img`（省掉嵌套 ext4）：
  ```yaml
  unpack:
      - source: "/run/initramfs/live/LiveOS/squashfs.img"
        sourcefs: "squashfs"
        destination: ""
  ```
- `/etc/calamares/settings.conf` 的 `exec` 流程里放：`partition → mount → unpackfs → ... → fstab → users → removeuser → displaymanager → networkcfg → services-systemd → shellprocess@livecleanup → grubcfg → bootloader → umount`。
- `/usr/libexec/fedora-pe-postinstall.sh` 负责装完清理 Live 自动登录、`/etc/sudoers.d/live`、`calamares`、禁用 `livesys`，重建普通 `initramfs`，写 GRUB 主题，并自删。

### 5B. 在线下包模式（可选 · 效果一致、包最新）
1. **导出清单与覆盖包**：
   - 导出顶级 RPM 列表到 `/etc/fedora-pe/packages.list`（剔除 `calamares`、`livesys-scripts`、`dracut-live`、`dracut-squash`，并补回 `fedora-logos`、`Thunar`、`lightdm`、`snapper`、`grub2-*`、`iputils`、`jq`、`fuse`、`ncurses`、`ntfsprogs`、`urw-base35-*` 等基础/弱依赖包）。
   - 用 `tar -cJpf /etc/fedora-pe/overlay.tar.xz` 打包全部非 RPM 自定义文件与改过的配置（主题、壁纸、GRUB 主题、`grub-btrfs`、hook、桌面配置、`etc/skel`、`policies.json` 等，本例约 `13 MiB`）。
2. **建独立配置目录 `/etc/calamares-online/`**：
   - **必建软链**：`ln -sfn /usr/share/calamares/qml /etc/calamares-online/qml`（否则 `-c` 启动直接退出）。
   - 把 `unpackfs` 和 `removeuser` 去掉，换成 `shellprocess@netinstall`。
   - `shellprocess-netinstall.conf` 必须写 **`${ROOT}`**（不是 `@@ROOT@@`！）：
     ```yaml
     dontChroot: true
     timeout: 3600
     script:
       - "/usr/libexec/fedora-pe-netinstall.sh ${ROOT}"
     ```
   - 去掉 `services-systemd.conf` 里的 `livesys` / `livesys-late`（在线装机本来没装这两个包）。
3. **写下载脚本 `/usr/libexec/fedora-pe-netinstall.sh`**：
   - 兜底检测 `/proc/mounts` 里 `/tmp/calamares-root-*`。
   - **缓存放目标盘**：`--setopt=cachedir="$ROOT/var/cache/libdnf5"`（放内存里 2G 机器必爆）。
   - 先拷语言过滤宏与 `ustc.repo` → `dnf5 install "${PKGS[@]}"` → 解压 `overlay.tar.xz` → 重建 schemas/desktop 数据库 → 清缓存。
4. **二选一入口**：`/usr/bin/fedora-pe-install-chooser`（GTK3 弹窗，带 USTC 连通性预检 + `set_icon_name("calamares")`），分别调用 `calamares-live --offline` 或 `calamares-live --online`（底层执行 `calamares -c /etc/calamares-online`）。

---

## 第 6 步：生成 Live initramfs、直压 SquashFS、打包双启动 ISO

在 Fedora 45 构建容器内完成 4 件事（本例脚本：`scripts/02_build_iso_v644.sh`）：

1. **生成通用 Live `initramfs`**（不绑宿主机硬件，补齐常见硬盘/虚拟化驱动）：
   ```bash
   chroot /target dracut --force --no-hostonly --kver "$KVER" --compress zstd \
     --add "dmsquash-live pollcdrom" \
     --add-drivers "squashfs overlay ext4 loop iso9660 vfat usb_storage uas sd_mod sr_mod cdrom ata_piix ahci nvme virtio_pci virtio_blk virtio_scsi vmw_pvscsi vmxnet3 vmwgfx ehci_pci xhci_pci" \
     /tmp/initrd-live.img
   ```
   复制 `vmlinuz` 与 `initrd.img` 到 `isowork/images/pxeboot/`。

2. **直压 `/target` 为 `LiveOS/squashfs.img`**（不用嵌套 ext4，体积小且省步骤）：
   ```bash
   mksquashfs /target isowork/LiveOS/squashfs.img \
     -comp zstd -Xcompression-level 12 -b 1M -noappend -no-progress -processors $(nproc) -mem 1800M
   ```

3. **写 GRUB2 菜单与 UEFI/BIOS 引导文件**：
   - `early.cfg` 按卷标 `search --no-floppy --set=root --label $VOLID` 找盘。
   - `grub.cfg` 内核启动参数必须带：
     ```text
     root=live:CDLABEL=FEDORA_PE_LIVE rd.live.image rd.live.overlay.overlayfs=1 quiet selinux=0 LANG=zh_CN.UTF-8
     ```
   - BIOS：`grub2-mkimage -O i386-pc-eltorito ...` 生成 `eltorito.img` 并拷出 `boot_hybrid.img`。
   - UEFI：用 `truncate -s 16M` + `mkfs.vfat -F 12` + `mmd`/`mcopy`（**无需 loop 挂载**）做成 `images/efiboot.img`，放入 `BOOTX64.EFI`（来自 `gcdx64.efi` 或 `grubx64.efi`）和 `grub.cfg`。

4. **用 `xorriso` 合成混合 ISO（BIOS + UEFI + U 盘直写都通）**：
   ```bash
   xorriso -as mkisofs -iso-level 3 -full-iso9660-filenames -volid "$VOLID" \
     -joliet -joliet-long -rational-rock \
     -eltorito-boot boot/grub2/i386-pc/eltorito.img \
       -no-emul-boot -boot-load-size 4 -boot-info-table \
       --grub2-boot-info --grub2-mbr /tmp/boot_hybrid.img \
     -eltorito-alt-boot -e images/efiboot.img -no-emul-boot -isohybrid-gpt-basdat \
     -output /out/fedora-pe-live-x86_64.iso isowork
   ```

---

## 复用改造成自己的发行版：改哪里？

| 想改什么 | 改这几个地方 |
| --- | --- |
| 改名字 / 品牌 | `VOLID`、`grub.cfg`、`etc/default/grub`、`calamares/branding/`、`README` |
| 换壁纸 | 替换 `assets/backgrounds/`（亮/暗各一张）和 `assets/grub-theme-fedora-pe/background.png` |
| 换图标 / 主题 | 第 2 步包清单换主题包，同步改 `etc/xdg/xfce4/xfconf/xsettings.xml` 与 `switch-theme` |
| 换桌面（如 KDE） | 换第 2 步桌面组包、改 `lightdm` `user-session`、替换 `etc/xdg/` 桌面配置 |
| 增减预装软件 | 改第 2 步 `PKGS` + 同步更新在线版 `/etc/fedora-pe/packages.list` |

---

## 最容易踩的 10 个坑（直接避雷）

1. **卷标不一致直接进不了 Live**：`xorriso -volid`、`early.cfg`、`grub.cfg` 里的 `CDLABEL=` 必须一字不差。
2. **直压 `squashfs.img` 忘记 `rd.live.overlay.overlayfs=1`**：启动会因为没有可写层失败。
3. **Calamares `partition.conf` 写了 `"Btrfs"` 大写**：旧版 `fstab/main.py` 只认小写，必须加 `.lower()` 补丁。
4. **`dnf5-snapper-hook` 漏 `--print-number` 或死锁 `--no-dbus`**：会导致 `post` 快照建不出来或列表缓存不同步。
5. **只读快照启动崩溃**：不加 `GRUB_BTRFS_SNAPSHOT_KERNEL_PARAMETERS="systemd.volatile=overlay"`，进只读快照 `lightdm` 等服务全崩。
6. **XFCE 桌面图标弹“未受信任”警告**：首次登录必须由开机脚本写 `metadata::xfce-exe-checksum`（SHA-256）。
7. **输入法托盘图标覆盖**：`/usr/share/fcitx/imicon/pinyin.png` 优先级高于皮肤目录，改图标要改这里。
8. **`calamares -c /etc/calamares-online` 闪退**：必须软链 `qml -> /usr/share/calamares/qml`。
9. **在线安装 `shellprocess` 报错找不到目标目录**：Calamares 3.3.x 占位符是 `${ROOT}`，不是 `@@ROOT@@`。
10. **在线安装把 2G Live 内存撑爆 / 少图标**：`dnf5` 缓存必须放到 `$ROOT/var/cache/libdnf5`；`install_weak_deps=False` 会漏掉 `fedora-logos` 等包，要显式补进 `packages.list`。

---

## 当前仓库文件对应关系（对照着查）

- 核心配置文件：`config/calamares/`、`config/calamares-online/`、`config/fedora-pe/`、`config/xfce4/`、`config/Thunar/`、`config/grub-btrfs/`、`config/dnf5-actions/`、`config/libexec/`
- 静态美术资源：`assets/backgrounds/`、`assets/grub-theme-fedora-pe/`、`assets/fcitx-skins/`、`assets/fcitx-imicon/`
- 关键参考脚本：`scripts/02_build_iso_v644.sh`（出 ISO）、`scripts/xfce_07_maintain_v701.sh`（桌面打磨）、`scripts/snap_fix_rootfs_v702.sh`（快照修复）、`scripts/build_dual_mode_v71.sh` + `scripts/patch_v71_final.sh`（双模式安装）
