#!/usr/bin/env bash
set -euo pipefail

WORK=/home/yxl/distro-work
ROOTFS=$WORK/rootfs
CACHE=$WORK/fedora-cache
ISO_OUT=$WORK/iso-out
WIN_OUT=/mnt/c/Users/Administrator/.gemini/antigravity/scratch/fedora-pe-live-x86_64.iso

mkdir -p "$ISO_OUT"

sudo podman run --rm --privileged --network=host \
  -v "$WORK/ustc.repo:/tmp/ustc.repo:ro" \
  -v "$CACHE:/var/cache/libdnf5:rw" \
  -v "$ROOTFS:/target:rw" \
  -v "$ISO_OUT:/out:rw" \
  registry.fedoraproject.org/fedora:45 bash -c '
set -euo pipefail
rm -f /etc/yum.repos.d/*.repo
cp /tmp/ustc.repo /etc/yum.repos.d/ustc.repo

echo "=== [1/6] Installing ISO build tools into builder container ==="
dnf5 -y --setopt=keepcache=True --setopt=install_weak_deps=False install \
  xorriso mtools dosfstools e2fsprogs squashfs-tools zstd \
  grub2-pc grub2-pc-modules grub2-efi-x64 grub2-efi-x64-cdboot grub2-tools grub2-tools-extra

KVER=$(ls -1 /target/lib/modules | head -n 1)
echo "Kernel version: $KVER"
VOLID="FEDORA_PE_LIVE"

rm -rf /tmp/isowork /tmp/squashwork /out/fedora-pe-live-x86_64.iso
mkdir -p /tmp/isowork/images/pxeboot /tmp/isowork/LiveOS /tmp/isowork/boot/grub2/i386-pc /tmp/isowork/EFI/BOOT /tmp/squashwork/LiveOS

echo "=== [2/6] Building Fedora dracut live initramfs ==="
mount --rbind /dev /target/dev && mount --make-rslave /target/dev
mount -t proc proc /target/proc
mount -t sysfs sys /target/sys
cleanup() {
  umount -R /target/dev 2>/dev/null || true
  umount /target/proc 2>/dev/null || true
  umount /target/sys 2>/dev/null || true
}
trap cleanup EXIT

chroot /target dracut \
  --force \
  --no-hostonly \
  --kver "$KVER" \
  --compress "zstd" \
  --add "dmsquash-live pollcdrom" \
  --add-drivers "squashfs overlay ext4 loop iso9660 vfat usb_storage uas sd_mod sr_mod cdrom ata_piix ahci nvme virtio_pci virtio_blk virtio_scsi vmw_pvscsi vmxnet3 vmwgfx ehci_pci xhci_pci" \
  /tmp/initrd-live.img

umount -R /target/dev
umount /target/proc
umount /target/sys
trap - EXIT

cp -f "/target/lib/modules/$KVER/vmlinuz" /tmp/isowork/images/pxeboot/vmlinuz
chmod 0644 /tmp/isowork/images/pxeboot/vmlinuz
mv -f /target/tmp/initrd-live.img /tmp/isowork/images/pxeboot/initrd.img
chmod 0644 /tmp/isowork/images/pxeboot/initrd.img
ls -lh /tmp/isowork/images/pxeboot/

echo "=== [3/6] Creating LiveOS/rootfs.img (ext4) ==="
ROOTFS_MB=$(du -sm /target | awk "{print \$1}")
IMG_MB=$(( ROOTFS_MB + 1280 ))
echo "Rootfs raw size: ${ROOTFS_MB}M -> rootfs.img size: ${IMG_MB}M"
truncate -s "${IMG_MB}M" /tmp/squashwork/LiveOS/rootfs.img
mkfs.ext4 -F -L FedoraPE -m 0 -O ^has_journal -d /target /tmp/squashwork/LiveOS/rootfs.img
ls -lh /tmp/squashwork/LiveOS/rootfs.img

echo "=== [4/6] Compressing LiveOS/squashfs.img (zstd) ==="
mksquashfs /tmp/squashwork /tmp/isowork/LiveOS/squashfs.img \
  -comp zstd -Xcompression-level 6 -b 131072 -noappend -processors $(nproc)
rm -rf /tmp/squashwork
ls -lh /tmp/isowork/LiveOS/squashfs.img

echo "=== [5/6] Configuring GRUB2 (UEFI + BIOS) ==="
cat > /tmp/early.cfg << EOF
search --no-floppy --set=root --label ${VOLID}
set prefix=(\$root)/boot/grub2
configfile (\$root)/boot/grub2/grub.cfg
EOF

mkdir -p /tmp/isowork/boot/grub2/fonts /tmp/isowork/boot/grub2/themes/fedora-pe
cp -f /target/usr/share/grub/unicode.pf2 /tmp/isowork/boot/grub2/fonts/unicode.pf2
cp -af /target/usr/share/grub/themes/fedora-pe/. /tmp/isowork/boot/grub2/themes/fedora-pe/

cat > /tmp/isowork/boot/grub2/grub.cfg << EOF
insmod all_video
insmod gfxterm
insmod gfxmenu
insmod png
insmod jpeg
insmod font
set gfxmode=1280x720,auto
set gfxpayload=keep
loadfont (\$root)/boot/grub2/fonts/unicode.pf2
terminal_output gfxterm
set theme=(\$root)/boot/grub2/themes/fedora-pe/theme.txt
export theme
set default=0
set timeout=5

menuentry "启动 Fedora 45 PE Live (简体中文)" --class fedora --class gnu-linux --class gnu --class os {
    linux /images/pxeboot/vmlinuz root=live:CDLABEL=${VOLID} rd.live.image quiet selinux=0 LANG=zh_CN.UTF-8
    initrd /images/pxeboot/initrd.img
}

menuentry "Start Fedora 45 PE Live (English)" --class fedora --class gnu-linux --class gnu --class os {
    linux /images/pxeboot/vmlinuz root=live:CDLABEL=${VOLID} rd.live.image quiet selinux=0 LANG=en_US.UTF-8
    initrd /images/pxeboot/initrd.img
}

menuentry "安全显卡模式 (nomodeset)" --class fedora --class gnu-linux --class gnu --class os {
    linux /images/pxeboot/vmlinuz root=live:CDLABEL=${VOLID} rd.live.image nomodeset selinux=0 LANG=zh_CN.UTF-8
    initrd /images/pxeboot/initrd.img
}

menuentry "重启计算机" {
    reboot
}

menuentry "关闭计算机" {
    halt
}
EOF

# BIOS El Torito image + hybrid MBR
BIOS_DIR=$(find /usr/lib/grub -maxdepth 2 -type d -name "i386-pc" | head -n 1)
echo "BIOS grub dir: $BIOS_DIR"
grub2-mkimage -O i386-pc-eltorito \
  -d "$BIOS_DIR" \
  -o /tmp/isowork/boot/grub2/i386-pc/eltorito.img \
  -p /boot/grub2 \
  -c /tmp/early.cfg \
  biosdisk iso9660 part_gpt part_msdos ext2 fat squash4 normal boot linux configfile search search_label search_fs_uuid test echo cat ls halt reboot all_video vbe vga gfxterm gfxmenu png jpeg font

# UEFI cdboot image inside FAT efiboot.img
GCD=$(find /boot/efi /usr/lib/grub -name "gcdx64.efi" 2>/dev/null | head -n 1)
if [ -z "$GCD" ]; then
  GCD=$(find /boot/efi /usr/lib/grub -name "grubx64.efi" 2>/dev/null | head -n 1)
fi
echo "UEFI grub binary: $GCD"
cp -f "$GCD" /tmp/isowork/EFI/BOOT/BOOTX64.EFI
cp -f /tmp/early.cfg /tmp/isowork/EFI/BOOT/grub.cfg
cp -f /tmp/isowork/boot/grub2/grub.cfg /tmp/isowork/EFI/BOOT/grub-full.cfg

# Build 16MB FAT efiboot.img (no loop mount needed!)
truncate -s 16M /tmp/isowork/images/efiboot.img
mkfs.vfat -F 12 -n EFI /tmp/isowork/images/efiboot.img
mmd -i /tmp/isowork/images/efiboot.img ::/EFI ::/EFI/BOOT
mcopy -i /tmp/isowork/images/efiboot.img "$GCD" ::/EFI/BOOT/BOOTX64.EFI
mcopy -i /tmp/isowork/images/efiboot.img /tmp/early.cfg ::/EFI/BOOT/grub.cfg
# Also check fedora gcdx64 looks for EFI/fedora/grub.cfg just in case
mmd -i /tmp/isowork/images/efiboot.img ::/EFI/fedora
mcopy -i /tmp/isowork/images/efiboot.img /tmp/early.cfg ::/EFI/fedora/grub.cfg

# Copy BIOS modules just in case (optional, keep small)
mkdir -p /tmp/isowork/boot/grub2/i386-pc
cp -f "$BIOS_DIR"/boot_hybrid.img /tmp/boot_hybrid.img

echo "=== [6/6] Building hybrid ISO with xorriso ==="
xorriso -as mkisofs \
  -iso-level 3 \
  -full-iso9660-filenames \
  -volid "$VOLID" \
  -joliet -joliet-long \
  -rational-rock \
  -eltorito-boot boot/grub2/i386-pc/eltorito.img \
    -no-emul-boot -boot-load-size 4 -boot-info-table \
    --grub2-boot-info \
    --grub2-mbr /tmp/boot_hybrid.img \
  -eltorito-alt-boot \
    -e images/efiboot.img \
    -no-emul-boot \
    -isohybrid-gpt-basdat \
  -output /out/fedora-pe-live-x86_64.iso \
  /tmp/isowork

ls -lh /out/fedora-pe-live-x86_64.iso
xorriso -indev /out/fedora-pe-live-x86_64.iso -report_el_torito plain -report_system_area plain 2>&1 | head -n 40
'

echo "=== Copying ISO to Windows scratch directory ==="
sudo chmod 0644 "$ISO_OUT/fedora-pe-live-x86_64.iso"
cp -f "$ISO_OUT/fedora-pe-live-x86_64.iso" "$WIN_OUT"
ls -lh "$WIN_OUT"
echo "=== DONE ==="
