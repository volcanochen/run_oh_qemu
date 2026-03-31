# OpenHarmony Small 系统 QEMU 运行故障排查

本文档包含运行 OpenHarmony small 系统时可能遇到的常见问题及解决方案。

## 目录

1. [MMC 镜像分区表问题](#错误mount-rootfs-error--failed-to-mount--errno-95)
2. [Bootargs 配置问题](#错误cannot-find-bootargs--parse-bootargs-error--mount-rootfs-error)
3. [VirtIO 设备问题](#错误virtio-mmio-device-not-found)
4. [权限问题](#权限问题)
5. [QEMU 安装问题](#qemu-未安装)

---

## 错误：mount rootfs error / Failed to mount / errno 95

### 问题现象

启动时出现以下错误：
```
[ERR][KProcess:SystemInit]Failed to mount /, rootDev /dev/mmcblk0p0, errno 95: Not supported
[ERR][KProcess:SystemInit]mount rootfs error!
```

### 根本原因

MMC 镜像文件存在但没有正确的分区表。

### 问题分析

检查 MMC 镜像分区表：
```bash
sudo parted /home/volcano/myws/ohos_small/vendor/ohemu/qemu_small_system_demo/out/smallmmc.img print
```

如果输出显示：
```
Error: unrecognised disk label
Partition Table: unknown
```

说明镜像文件存在但没有分区表。

### 为什么会出现这个问题？

`qemu_run.sh` 脚本中有以下逻辑：
```bash
if [ -f ${flash_name} ]; then
    existed=true
else
    existed=false
fi

# 只有在文件不存在时才创建分区
if [ $existed == false  ]; then
    sudo parted -s /dev/loop590 -- mklabel msdos mkpart ...
fi
```

如果之前创建了空的镜像文件但没有正确分区，脚本会跳过分区创建步骤，导致启动失败。

### 解决方法 1：强制重建镜像（推荐）

使用脚本的强制重建功能：
```bash
cd /home/volcano/myws/ohos_small/vendor/ohemu/qemu_small_system_demo
sudo ./qemu_run.sh "" yes
```

参数说明：
- 第一个参数 `""`：使用默认内核镜像
- 第二个参数 `yes`：强制重建镜像

### 解决方法 2：手动重建步骤

如果脚本重建失败，可以手动执行以下步骤：

```bash
cd /home/volcano/myws/ohos_small

# 1. 删除旧镜像
rm -f vendor/ohemu/qemu_small_system_demo/out/smallmmc.img

# 2. 创建新镜像
dd if=/dev/zero of=vendor/ohemu/qemu_small_system_demo/out/smallmmc.img bs=100M count=1

# 3. 设置循环设备并分区
sudo losetup /dev/loop590 vendor/ohemu/qemu_small_system_demo/out/smallmmc.img
sudo parted -s /dev/loop590 -- mklabel msdos \
  mkpart primary fat32 10MiB 30MiB \
  mkpart primary fat32 30MiB 80MiB \
  mkpart primary fat32 80MiB -1s

# 4. 创建分区映射
sudo losetup -o 10MiB /dev/loop591 /dev/loop590
sudo losetup -o 30MiB /dev/loop592 /dev/loop590
sudo losetup -o 80MiB /dev/loop593 /dev/loop590

# 5. 格式化分区
sudo mkfs.vfat /dev/loop591
sudo mkfs.vfat /dev/loop592
sudo mkfs.vfat /dev/loop593
sudo losetup -d /dev/loop593

# 6. 复制文件系统
sudo mount /dev/loop591 /mnt
sudo cp -r out/arm_virt/qemu_small_system_demo/rootfs/* /mnt
sudo umount /mnt

sudo mount /dev/loop592 /mnt
rm -rf out/arm_virt/qemu_small_system_demo/userfs/test/unittest/*/unstripped 2>/dev/null
sudo cp -r out/arm_virt/qemu_small_system_demo/userfs/* /mnt
sudo umount /mnt

# 7. 清理循环设备
sudo losetup -d /dev/loop592 /dev/loop591 /dev/loop590

# 8. 写入 bootargs
echo -ne "bootargs=root=emmc fstype=vfat rootaddr=10M rootsize=20M useraddr=30M usersize=50M\0" | \
  sudo tee out/arm_virt/qemu_small_system_demo/bootargs > /dev/null
sudo dd if=out/arm_virt/qemu_small_system_demo/bootargs \
  of=vendor/ohemu/qemu_small_system_demo/out/smallmmc.img \
  conv=notrunc seek=512k oflag=seek_bytes

# 9. 修改权限
sudo chown $USER:$USER vendor/ohemu/qemu_small_system_demo/out/smallmmc.img

# 10. 启动系统
cd vendor/ohemu/qemu_small_system_demo
./qemu_run.sh
```

---

## 错误：Cannot find bootargs / parse bootargs error / mount rootfs error

### 问题现象

启动时出现以下错误：
```
[ERR][KProcess:SystemInit]Cannot find bootargs!
[ERR][KProcess:SystemInit]parse bootargs error!
[ERR][KProcess:SystemInit]Cannot find root!
[ERR][KProcess:SystemInit]mount rootfs error!
```

### 根本原因

MMC 镜像中缺少 bootargs 配置。

### 解决方法 1：使用 Docker（推荐）

```bash
cd /home/volcano/myws/ohos_small

docker run --rm -v /home/volcano/myws/ohos_small:/home/openharmony -w /home/openharmony \
  swr.cn-south-1.myhuaweicloud.com/openharmony-docker/docker_oh_small:3.2 \
  bash -c "echo -ne 'bootargs=root=emmc fstype=vfat rootaddr=10M rootsize=20M useraddr=30M usersize=50M\0' > out/arm_virt/qemu_small_system_demo/bootargs && dd if=out/arm_virt/qemu_small_system_demo/bootargs of=vendor/ohemu/qemu_small_system_demo/out/smallmmc.img conv=notrunc seek=512k oflag=seek_bytes 2>&1"
```

### 解决方法 2：直接使用命令

```bash
cd /home/volcano/myws/ohos_small

# 写入 bootargs 到文件
echo -ne "bootargs=root=emmc fstype=vfat rootaddr=10M rootsize=20M useraddr=30M usersize=50M\0" > out/arm_virt/qemu_small_system_demo/bootargs

# 将 bootargs 写入 MMC 镜像（偏移 512KB）
sudo dd if=out/arm_virt/qemu_small_system_demo/bootargs of=vendor/ohemu/qemu_small_system_demo/out/smallmmc.img conv=notrunc seek=512k oflag=seek_bytes 2>&1
```

### 验证 bootargs 是否写入成功

```bash
# 读取 MMC 镜像偏移 512KB 处的 100 字节
dd if=/home/volcano/myws/ohos_small/vendor/ohemu/qemu_small_system_demo/out/smallmmc.img bs=1 skip=524288 count=100 2>/dev/null | xxd
```

预期输出应该显示：
```
00000000: 626f 6f74 6172 6773 3d72 6f6f 743d 656d  bootargs=root=em
00000010: 6d63 2066 7374 7970 653d 7666 6174 2072  mc fstype=vfat r
00000020: 6f6f 7461 6464 723d 3130 4d20 726f 6f74  ootaddr=10M root
00000030: 7369 7a65 3d32 304d 2075 7365 7261 6464  size=20M useradd
00000040: 723d 3330 4d20 7573 6572 7369 7a65 3d35  r=30M usersize=5
00000050: 304d 0000 0000 0000 0000 0000 0000 0000  0M..............
00000060: 0000 0000                                ....
```

### Bootargs 参数说明

- `root=emmc`：根文件系统存储在 eMMC 设备上
- `fstype=vfat`：文件系统类型为 VFAT
- `rootaddr=10M`：根文件系统在 MMC 中的起始地址（10MB）
- `rootsize=20M`：根文件系统大小（20MB）
- `useraddr=30M`：用户文件系统起始地址（30MB）
- `usersize=50M`：用户文件系统大小（50MB）

---

## 错误：virtio-mmio device not found

### 问题现象

启动时出现：
```
[ERR][KProcess:SystemInit]virtio-mmio ID=X device not found
```

### 说明

这是正常现象，不影响系统启动。可以忽略。

---

## 错误：data abort

### 问题现象

启动时出现 `data abort` 错误。

### 说明

这是因为内核尝试访问不存在的 VirtIO 设备。系统仍然可以启动，可以忽略。

---

## 权限问题

### 问题现象

遇到权限错误：
```
qemu-system-arm: Permission denied
```

### 解决方法

使用 sudo 运行：
```bash
sudo qemu-system-arm ...
```

或者修改文件权限：
```bash
sudo chown $USER:$USER /path/to/file
```

---

## QEMU 未安装

### 问题现象

提示 `qemu-system-arm: command not found`

### 解决方法

安装 QEMU：
```bash
# Ubuntu/Debian
sudo apt-get update
sudo apt-get install -y qemu-system-arm

# 验证安装
qemu-system-arm --version
```
