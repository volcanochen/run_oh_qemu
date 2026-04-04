---
name: run_oh_qemu
description: 在 QEMU 模拟器中运行 OpenHarmony 系统（支持 Mini、Small 和 Standard 三种系统类型）。该技能提供完整的运行流程，包括系统启动、配置和验证。当用户需要以下操作时使用：(1) 在 QEMU 模拟中运行 OpenHarmony 系统，(2) 构建后验证系统功能，(3) 测试系统启动和基本操作，(4) 访问系统 shell 并运行命令，(5) 验证应用程序在 OpenHarmony 环境中的执行效果
---

# 在 QEMU 中运行 OpenHarmony 系统

## 概述

该技能提供在 QEMU 模拟器中运行 OpenHarmony 系统的完整流程。支持三种系统类型：

| 系统类型 | 架构 | 内核 | QEMU 命令 | 适用场景 |
|---------|------|------|----------|---------|
| **Mini** | ARM 32-bit (Cortex-M4) | LiteOS-M | `qemu-system-arm -M mps2-an386` | 轻量级物联网设备、MCU |
| **Small** | ARM 32-bit (Cortex-A7) | LiteOS-A | `qemu-system-arm -M virt` | 轻量级物联网设备 |
| **Standard** | ARM 64-bit (Cortex-A57) | Linux | `qemu-system-aarch64 -M virt` | 标准设备、手机、平板 |

## 系统选择指南

根据您的需求选择合适的系统：

- **Mini 系统**：适用于 MCU 级别设备，资源极度受限，无 MMU
- **Small 系统**：适用于轻量级物联网设备，有 MMU，支持多进程
- **Standard 系统**：适用于标准设备，完整 Linux 内核，支持丰富功能

---

# Mini 系统运行指南

## 系统特性

| 属性 | 值 |
|------|-----|
| 内核 | LiteOS-M |
| 架构 | ARM Cortex-M4 |
| QEMU 机器 | mps2-an386 |
| 内存 | 16MB |
| 目标产品 | qemu_mini_system_demo |

## 前置条件

- 已安装 QEMU ARM 32-bit
- 已使用 `build_oh_mini` skill 构建 OpenHarmony mini 系统

## 安装 QEMU

```bash
# Ubuntu/Debian
sudo apt-get update
sudo apt-get install -y qemu-system-arm

# 验证安装
qemu-system-arm --version
```

## 运行 Mini 系统

### 基本启动命令

```bash
cd /path/to/ohos_mini

qemu-system-arm -M mps2-an386 -m 16M \
  -kernel out/arm_mps2_an386/qemu_mini_system_demo/OHOS_Image \
  -nographic
```

### 参数说明

| 参数 | 说明 |
|------|------|
| `-M mps2-an386` | 模拟 ARM MPS2 AN386 开发板 (Cortex-M4) |
| `-m 16M` | 分配 16MB 内存 |
| `-kernel OHOS_Image` | 加载内核镜像文件 |
| `-nographic` | 无图形界面，使用串口控制台 |

### 运行带测试的镜像

```bash
qemu-system-arm -M mps2-an386 -m 16M \
  -kernel out/arm_mps2_an386/qemu_mini_system_demo/OHOS_Image_with_test \
  -nographic
```

### 自动超时运行

```bash
# 60秒后自动退出
timeout 60s qemu-system-arm -M mps2-an386 -m 16M \
  -kernel out/arm_mps2_an386/qemu_mini_system_demo/OHOS_Image \
  -nographic
```

## Mini 系统验证

### 启动成功标志

```
entering kernel init...
Entering scheduler
OHOS # 
```

### Shell 命令

系统启动后可用命令：

| 命令 | 说明 |
|------|------|
| `help` | 查看所有命令 |
| `task` | 查看任务信息 |
| `free` | 查看内存使用 |
| `free -k` | 查看内存使用 (KB) |
| `free -m` | 查看内存使用 (MB) |
| `memusage` | 查看内存水位线 |

### 测试套件运行

如果使用带测试的镜像，系统启动后会自动运行测试：

```
***********************BEGIN ATOMIC TEST**********************
  [Passed]-ItLosAtomic001-LOS-ATO-LEVEL0-FUNCTION
  ...
***********************BEGIN POSIX TEST**********************
  [Passed]-ItLosTestPthread001-LOS-TASK-LEVEL0-FUNCTION
  ...
```

## 停止 Mini 系统 QEMU

- 按 `Ctrl+A` 然后按 `X`
- 或使用 `Ctrl+C` 中断
- 或使用 `pkill qemu-system-arm`

## Mini 系统文件位置

```
out/arm_mps2_an386/qemu_mini_system_demo/
├── OHOS_Image           # 内核镜像（ELF格式）
├── OHOS_Image.bin       # 内核镜像（二进制格式）
├── OHOS_Image_with_test # 带测试套件的镜像
└── OHOS_Image_no_test   # 基础镜像
```

## Mini 系统常见问题

### QEMU Lockup 错误

**症状**: `qemu: fatal: Lockup: can't escalate 3 to HardFault`

**解决方案**: 参考 `build_oh_mini` skill 中的修复方法，禁用 UNALIGNFAULT。

### 镜像不存在

**解决方案**: 先使用 `build_oh_mini` skill 构建系统。

---

# Small 系统运行指南

## 系统特性

| 属性 | 值 |
|------|-----|
| 内核 | LiteOS-A |
| 架构 | ARM 32-bit (Cortex-A7) |
| QEMU 机器 | virt |
| 内存 | 1GB |
| 目标产品 | qemu_small_system_demo |

## 前置条件

- 已安装 QEMU ARM 32-bit（推荐版本 5.1 或更高）
- 已使用 `build_oh_small` 技能构建 OpenHarmony small 系统

## 重要说明

### 必须使用脚本启动

**⚠️ 重要：必须使用本 skill 提供的 `scripts/qemu_run.sh` 脚本启动系统，不要自己组装 QEMU 命令！**

原因：
1. MMC 镜像创建需要复杂的分区和格式化操作
2. bootargs 配置需要写入特定位置
3. 脚本已经处理了所有必要的参数和配置

## 运行 Small 系统

### 使用启动脚本（推荐）

```bash
cd /path/to/ohos_small

# 首次运行（需要 root 权限创建镜像）
sudo ../skills/run_oh_qemu/scripts/qemu_run.sh

# 后续运行（直接启动）
../skills/run_oh_qemu/scripts/qemu_run.sh

# 带网络启动
../skills/run_oh_qemu/scripts/qemu_run.sh no no no no no yes

# 强制重建镜像
../skills/run_oh_qemu/scripts/qemu_run.sh yes
```

## Small 系统验证

### 启动成功标志

```
Processor: Cortex-A7
GIC Rev: GICv2
Kernel: Huawei LiteOS X.X.X
OHOS:/$
```

### 基本检查命令

```bash
cat /proc/version
cat /proc/meminfo
ps
mount
```

## 停止 Small 系统 QEMU

- 按 `Ctrl+C` 中断
- 或使用 `pkill qemu-system-arm`

## Small 系统文件位置

- 内核镜像：`out/arm_virt/qemu_small_system_demo/OHOS_Image.bin`
- rootfs 目录：`out/arm_virt/qemu_small_system_demo/rootfs/`
- userfs 目录：`out/arm_virt/qemu_small_system_demo/userfs/`

---

# Standard 系统运行指南

## 系统特性

| 属性 | 值 |
|------|-----|
| 内核 | Linux |
| 架构 | ARM 64-bit (Cortex-A57) |
| QEMU 机器 | virt |
| 内存 | 1GB |
| CPU | 4核 |
| 目标产品 | qemu-arm-linux |

## 前置条件

- 已安装 QEMU ARM 64-bit（推荐版本 5.1 或更高）
- 已使用 `build_oh_standard` 技能构建 OpenHarmony standard 系统

## 运行 Standard 系统

### 使用启动脚本（推荐）

```bash
cd /path/to/ohos_standard

# 基本启动（无网络）
../skills/run_oh_qemu/scripts/qemu_run_standard.sh

# 带网络启动（需要 sudo）
../skills/run_oh_qemu/scripts/qemu_run_standard.sh -n

# 指定镜像路径
../skills/run_oh_qemu/scripts/qemu_run_standard.sh -e out/qemu-arm-linux/packages/phone/images

# 启用 GDB 调试
../skills/run_oh_qemu/scripts/qemu_run_standard.sh -g

# 显示帮助
../skills/run_oh_qemu/scripts/qemu_run_standard.sh -h
```

### 脚本参数说明

| 参数 | 说明 |
|------|------|
| `-e, --exec` | 指定镜像路径 |
| `-g, --gdb` | 启用 GDB 调试 |
| `-n, --network` | 启用网络（需要 sudo） |
| `-i, --instance` | 多实例模式，指定实例 ID (01-99) |
| `-f` | 强制覆盖实例镜像 |
| `-h, --help` | 显示帮助信息 |

## Standard 系统验证

### 启动成功标志

```
Start init first stage
Start init second stage
boot init finish
```

### 基本检查命令

```bash
cat /proc/version
cat /proc/meminfo
ps -ef
mount
param get
```

### 网络配置

```bash
# 配置 IP 地址和网关
ifconfig eth0 10.0.2.15 netmask 255.255.255.0
route add default gw 10.0.2.2

# 验证网络
ping -c 2 10.0.2.2
```

## 停止 Standard 系统 QEMU

- 按 `Ctrl+C` 中断
- 或使用 `pkill qemu-system-aarch64`

## Standard 系统文件位置

- 内核镜像：`out/qemu-arm-linux/packages/phone/images/Image`
- initrd 镜像：`out/qemu-arm-linux/packages/phone/images/ramdisk.img`
- 系统分区：`out/qemu-arm-linux/packages/phone/images/system.img`
- 厂商分区：`out/qemu-arm-linux/packages/phone/images/vendor.img`
- 用户数据：`out/qemu-arm-linux/packages/phone/images/userdata.img`

---

# 故障排查

遇到问题时，请参考 [故障排查指南](references/troubleshooting.md)。

## 通用问题

### QEMU 未安装

```bash
# Ubuntu/Debian
sudo apt-get install -y qemu-system-arm

# 验证
qemu-system-arm --version
qemu-system-aarch64 --version
```

### 镜像不存在

根据系统类型使用对应的构建 skill：
- Mini 系统：`build_oh_mini`
- Small 系统：`build_oh_small`
- Standard 系统：`build_oh_standard`

### 权限问题

```bash
# 修复镜像权限
sudo chmod 644 out/*/images/*.img
```
