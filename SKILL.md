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

### 使用官方脚本（推荐）

项目提供了官方启动脚本 `qemu_run.sh`，位于 `scripts` 目录中。该脚本会自动完成以下步骤：

1. **创建 MMC 镜像**：如果不存在，则创建 100MB 镜像文件
2. **分区设置**：使用 parted 创建三个 FAT32 分区（rootfs、userfs、数据分区）
3. **格式化分区**：将分区格式化为 FAT32
4. **复制文件系统**：将 rootfs 和 userfs 复制到对应分区
5. **写入启动参数**：将 bootargs 写入镜像
6. **启动 QEMU**：使用正确的参数启动系统

使用脚本启动：
```bash
cd /home/volcano/myws/ohos_small_4
# 首次运行（需要 root 权限创建镜像）
sudo ../skills/run_oh_qemu/scripts/qemu_run.sh

# 后续运行（直接启动）
../skills/run_oh_qemu/scripts/qemu_run.sh

# 带网络启动
../skills/run_oh_qemu/scripts/qemu_run.sh no no no no no yes

# 强制重建镜像
../skills/run_oh_qemu/scripts/qemu_run.sh yes
```

脚本支持的参数：
- $1: elf_file (内核镜像文件)
- $2: rebuild_image (强制重建镜像 yes/no)
- $3: vnc_enable (VNC 启用 yes/no)
- $4: add_boot_args (添加启动参数 yes/no)
- $5: boot_args (额外的 boot args)
- $6: net_enable (启用网络 yes/no)
- $7: gdb_enable (启用 GDB yes/no)
- $8: qemu_test (测试模式 test/其他)
- $9: test_file (测试文件)
- $10: qemu_help (显示帮助 yes)

## 系统验证

系统启动后，会自动打印以下关键信息：

### 启动信息
- **处理器信息**：显示 `Processor: Cortex-A7`，确认 CPU 类型
- **GIC 版本**：显示 `GIC Rev: GICv2`，确认中断控制器版本
- **内核版本**：显示 `Kernel: Huawei LiteOS X.X.X`，确认内核版本
- **构建时间**：`build time:`，确认镜像构建时间

### 系统就绪标志
- **DeviceManager**：显示 `DeviceManagerStart end ...` 表示设备管理就绪
- **根文件系统**：`OsMountRootfs end ...` 表示根文件系统挂载成功
- **Shell 提示符**：显示 `OHOS:/$` 表示系统启动完成，可以输入命令

### 常见启动错误（可忽略）
- `[ERR][KProcess:SystemInit]virtio-mmio ID=X device not found` - VirtIO 设备未配置，不影响启动
- `[ERR]Unsupported API tcgetpgrp` - 终端功能不支持，不影响启动
- `warning: /dev/mmcblk0 lost` - MMC 设备临时不可用

### 启动后的基本检查命令
```bash
# 查看系统版本
cat /proc/version

# 查看内存状态
cat /proc/meminfo

# 查看进程列表
ps

# 查看文件系统挂载情况
mount
```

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

### 错误：Cannot find bootargs / parse bootargs error / mount rootfs error

如果启动时出现以下错误：
```
[ERR][KProcess:SystemInit]Cannot find bootargs!
[ERR][KProcess:SystemInit]parse bootargs error!
[ERR][KProcess:SystemInit]Cannot find root!
[ERR][KProcess:SystemInit]mount rootfs error!
```

这是因为 MMC 镜像中缺少 bootargs 配置。需要手动写入 bootargs 到 MMC 镜像。

#### 解决方法 1：使用 Docker（推荐）

```bash
cd /home/volcano/myws/ohos_small

docker run --rm -v /home/volcano/myws/ohos_small:/home/openharmony -w /home/openharmony swr.cn-south-1.myhuaweicloud.com/openharmony-docker/docker_oh_small:3.2 bash -c "echo -ne 'bootargs=root=emmc fstype=vfat rootaddr=10M rootsize=20M useraddr=30M usersize=50M\0' > out/arm_virt/qemu_small_system_demo/bootargs && dd if=out/arm_virt/qemu_small_system_demo/bootargs of=vendor/ohemu/qemu_small_system_demo/out/smallmmc.img conv=notrunc seek=512k oflag=seek_bytes 2>&1"
```

#### 解决方法 2：直接使用命令

```bash
cd /home/volcano/myws/ohos_small

# 写入 bootargs 到文件
echo -ne "bootargs=root=emmc fstype=vfat rootaddr=10M rootsize=20M useraddr=30M usersize=50M\0" > out/arm_virt/qemu_small_system_demo/bootargs

# 将 bootargs 写入 MMC 镜像（偏移 512KB）
sudo dd if=out/arm_virt/qemu_small_system_demo/bootargs of=vendor/ohemu/qemu_small_system_demo/out/smallmmc.img conv=notrunc seek=512k oflag=seek_bytes 2>&1
```

#### 验证 bootargs 是否写入成功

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

#### Bootargs 参数说明

- `root=emmc`：根文件系统存储在 eMMC 设备上
- `fstype=vfat`：文件系统类型为 VFAT
- `rootaddr=10M`：根文件系统在 MMC 中的起始地址（10MB）
- `rootsize=20M`：根文件系统大小（20MB）
- `useraddr=30M`：用户文件系统起始地址（30MB）
- `usersize=50M`：用户文件系统大小（50MB）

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
