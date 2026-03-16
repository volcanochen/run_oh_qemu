---
name: run_oh_qemu
description: 在 QEMU 模拟器中运行 OpenHarmony small 系统。该技能提供完整的运行流程，包括系统启动、配置和验证。当用户需要以下操作时使用：(1) 在 QEMU 模拟中运行 OpenHarmony small 系统，(2) 构建后验证系统功能，(3) 测试系统启动和基本操作，(4) 访问系统 shell 并运行命令
---

# 在 QEMU 中运行 OpenHarmony Small 系统

## 概述

该技能提供在 QEMU 模拟器中运行 OpenHarmony small 系统的完整流程。系统使用 `build_oh_small` 技能构建，在 ARM virt 平台上运行。

## 前置条件

- **已安装 QEMU（推荐版本 5.1 或更高）**
- 已使用 `build_oh_small` 技能构建 OpenHarmony small 系统

## 安装 QEMU

如果系统没有安装 QEMU，请安装：

```bash
# Ubuntu/Debian
sudo apt-get update
sudo apt-get install -y qemu-system-arm

# 验证安装
qemu-system-arm --version
```

## 重要说明

### 问题分析

之前启动时出现以下错误是正常的：
- `virtio-mmio ID=X device not found` - 因为没有添加 VirtIO 设备参数
- `data abort` - 尝试访问不存在的设备导致的异常

**系统实际上是可以启动的**，以上错误不会阻止系统运行到 shell。

### 关键参数

必须添加以下 QEMU 参数：
- `-global virtio-mmio.force-legacy=false` - 启用新版本 VirtIO 支持
- `-device virtio-blk-device,drive=mmc` - 块设备驱动
- `-device virtio-gpu-device` - 图形设备
- `-device virtio-rng-device` - 随机数设备

## 在 QEMU 中运行系统

### 快速启动命令（推荐）

**注意**：需要先创建 MMC 镜像文件（见下文）。

```bash
cd /home/volcano/myws/ohos_small

qemu-system-arm \
  -M virt,gic-version=2,secure=on \
  -cpu cortex-a7 \
  -smp cpus=1 \
  -m 1G \
  -bios out/arm_virt/qemu_small_system_demo/OHOS_Image.bin \
  -global virtio-mmio.force-legacy=false \
  -drive if=none,file=out/smallmmc.img,format=raw,id=mmc \
  -device virtio-blk-device,drive=mmc \
  -device virtio-gpu-device,xres=960,yres=480 \
  -device virtio-tablet-device \
  -device virtio-rng-device \
  -nographic
```

### 无 MMC 镜像时的备用启动方式

如果没有 init MMC 镜像，可以使用rd 方式启动（根文件系统在内存中）：

```bash
cd /home/volcano/myws/ohos_small

qemu-system-arm \
  -M virt,gic-version=2,secure=on \
  -cpu cortex-a7 -smp cpus=1 -m 1G \
  -kernel out/arm_virt/qemu_small_system_demo/OHOS_Image \
  -initrd out/arm_virt/qemu_small_system_demo/obj/kernel/liteos_a/make_out/rootfs_vfat.img \
  -append "console=ttyAMA0 root=/dev/ram0" \
  -nographic
```

### 参数说明

- `-M virt,gic-version=2,secure=on`：ARM virt 机器，带 GICv2 和安全模式
- `-cpu cortex-a7`：使用 Cortex-A7 CPU
- `-smp cpus=1`：单 CPU 核心
- `-m 1G`：1GB 内存
- `-bios`：使用 BIOS 方式加载内核镜像
- `-global virtio-mmio.force-legacy=false`：VirtIO 兼容参数
- `-drive if=none,file=...,id=mmc`：MMC 镜像文件
- `-device virtio-blk-device,drive=mmc`：VirtIO 块设备
- `-nographic`：禁用图形，使用终端

### 图形模式

如果需要图形界面（VNC），去掉 `-nographic` 参数：

```bash
qemu-system-arm \
  -M virt,gic-version=2,secure=on \
  -cpu cortex-a7 -smp cpus=1 -m 1G \
  -bios out/arm_virt/qemu_small_system_demo/OHOS_Image.bin \
  -global virtio-mmio.force-legacy=false \
  -drive if=none,file=out/smallmmc.img,format=raw,id=mmc \
  -device virtio-blk-device,drive=mmc \
  -device virtio-gpu-device,xres=960,yres=480 \
  -device virtio-tablet-device \
  -device virtio-rng-device
```

然后使用 VNC 客户端连接 `127.0.0.1:5920`。

## 创建 MMC 镜像（需要 root 权限）

MMC 镜像包含分区，需要使用 root 权限创建：

```bash
cd /home/volcano/myws/ohos_small

# 1. 创建 100MB 镜像
dd if=/dev/zero of=out/smallmmc.img bs=100M count=1

# 2. 设置循环设备并分区
sudo losetup /dev/loop0 out/smallmmc.img
sudo parted -s /dev/loop0 -- mklabel msdos \
  mkpart primary fat32 10MiB 30MiB \
  mkpart primary fat32 30MiB 80MiB \
  mkpart primary fat32 80MiB -1s

# 3. 格式化分区
sudo losetup -o 10MiB /dev/loop1 /dev/loop0
sudo losetup -o 30MiB /dev/loop2 /dev/loop0
sudo mkfs.vfat /dev/loop1
sudo mkfs.vfat /dev/loop2

# 4. 复制文件系统
sudo mount /dev/loop1 /mnt
sudo cp -r out/arm_virt/qemu_small_system_demo/rootfs/* /mnt
sudo umount /mnt

sudo mount /dev/loop2 /mnt
sudo cp -r out/arm_virt/qemu_small_system_demo/userfs/* /mnt
sudo umount /mnt

# 5. 清理
sudo losetup -d /dev/loop2 /dev/loop1 /dev/loop0
```

或者使用 OpenHarmony 提供的脚本：

```bash
cd /home/volcano/myws/ohos_small
sudo ./vendor/ohemu/qemu_small_system_demo/qemu_run.sh "" yes
```

## 系统验证

系统启动后，验证以下内容：

### 内存检查
查找：`system memcheck over, all passed!`

### CPU 使用率
查找：`allCpu(%): 100.00 sys, 0.00 idle`

### Shell 提示符
查找：`OHOS #` 或类似提示符

## 停止 QEMU

要停止 QEMU：
1. 按 `Ctrl+C` 中断
2. 或杀死进程：`pkill qemu-system-arm`

## 文件位置

- 内核镜像：`out/arm_virt/qemu_small_system_demo/OHOS_Image.bin`
- rootfs 目录：`out/arm_virt/qemu_small_system_demo/rootfs/`
- userfs 目录：`out/arm_virt/qemu_small_system_demo/userfs/`
- initrd 镜像：`out/arm_virt/qemu_small_system_demo/obj/kernel/liteos_a/make_out/rootfs_vfat.img`

## 故障排查

### 错误：virtio-mmio device not found

这是正常现象，不影响系统启动。可以忽略。

### 错误：data abort

这是因为内核尝试访问不存在的 VirtIO 设备。系统仍然可以启动。

### 权限问题

如果遇到权限错误：
```bash
sudo qemu-system-arm ...
```

### QEMU 未安装

如果提示 `qemu-system-arm: command not found`：
```bash
sudo apt-get install qemu-system-arm
```
