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

---

# OpenHarmony Standard 系统 QEMU 运行故障排查

本节包含运行 OpenHarmony Standard 系统时可能遇到的常见问题及解决方案。

## 目录

1. [镜像权限问题](#standard-系统镜像权限问题)
2. [镜像文件不存在](#standard-系统镜像文件不存在)
3. [QEMU 未安装](#standard-系统qemu-未安装)
4. [服务崩溃问题](#standard-系统服务崩溃问题)
5. [网络配置问题](#standard-系统网络配置问题)

---

## Standard 系统：镜像权限问题

### 问题现象

启动时出现以下错误：
```
qemu-system-aarch64: -device virtio-blk-device,drive=userdata: Could not open 'out/qemu-arm-linux/packages/phone/images/userdata.img': Permission denied
```

### 根本原因

镜像文件由 root 用户创建，当前用户没有读取权限。即使文件权限是 644（所有人可读），QEMU 也可能因为文件所有者是 root 而无法访问。

### 解决方法 1：使用脚本自动修复（推荐）

`qemu_run_standard.sh` 脚本会自动修复权限和所有者：
```bash
cd /home/volcano/myws/ohos_standard
../skills/run_oh_qemu/scripts/qemu_run_standard.sh
```

脚本会自动执行：
- `sudo chmod 644 *.img` - 修改文件权限
- `sudo chown $USER:$USER *.img` - 修改文件所有者

### 解决方法 2：手动修复权限

如果脚本修复失败，可以手动执行：
```bash
cd /home/volcano/myws/ohos_standard

# 修改权限
sudo chmod 644 out/qemu-arm-linux/packages/phone/images/*.img
sudo chmod 644 out/qemu-arm-linux/packages/phone/images/Image

# 修改所有者（重要！）
sudo chown $USER:$USER out/qemu-arm-linux/packages/phone/images/*.img
sudo chown $USER:$USER out/qemu-arm-linux/packages/phone/images/Image
```

### 解决方法 3：使用 sudo 运行 QEMU

如果不想修改文件所有者，可以使用 sudo 运行：
```bash
sudo qemu-system-aarch64 ...
```

或者使用脚本的 sudo 模式（需要网络时自动使用 sudo）：
```bash
../skills/run_oh_qemu/scripts/qemu_run_standard.sh -n
```

---

## Standard 系统：镜像文件不存在

### 问题现象

启动时提示缺少镜像文件：
```
ERROR: Missing required images in out/qemu-arm-linux/packages/phone/images:
  - Image
  - ramdisk.img
  - system.img
  - vendor.img
  - userdata.img
```

### 根本原因

系统尚未构建或构建失败。

### 解决方法

使用 `build_oh_standard` skill 构建系统：
```bash
cd /home/volcano/myws/ohos_standard
# 参考 build_oh_standard skill 的说明进行构建
```

---

## Standard 系统：QEMU 未安装

### 问题现象

提示 `qemu-system-aarch64: command not found`

### 解决方法

安装 QEMU ARM 64-bit：
```bash
# Ubuntu/Debian
sudo apt-get update
sudo apt-get install -y qemu-system-arm

# 验证安装
qemu-system-aarch64 --version
```

---

## Standard 系统：服务崩溃问题

### 问题现象

系统启动后，部分服务崩溃：
```
[pid=1][Init][ERROR][init_signal_handler.c:44]Child process softbus_server(pid 137) exit with signal : 11
[pid=1][Init][ERROR][init_signal_handler.c:47]Child process foundation(pid 177) exit with code : 0
```

### 根本原因

1. **softbus_server 崩溃 (signal 11)**：QEMU 虚拟化环境兼容性问题
2. **foundation 服务崩溃**：相关依赖服务未正常运行

### 说明

这是已知问题，不影响基本系统功能测试。核心系统已正常运行：
- ✅ 内核启动成功
- ✅ Init 进程运行
- ✅ 文件系统挂载
- ⚠️ 部分服务在虚拟化环境下不稳定

### 解决方法

1. **忽略错误**：如果只是测试基本功能，可以忽略这些服务崩溃
2. **调试服务**：如果需要特定服务，可以启用 GDB 调试：
   ```bash
   ../skills/run_oh_qemu/scripts/qemu_run_standard.sh -g
   ```
3. **调整配置**：考虑使用更精简的系统配置

---

## Standard 系统：网络配置问题

### 问题现象

启用网络时失败：
```
Network config...
ip: RTNETLINK answers: File exists
```

### 根本原因

网桥 br0 已存在或网络配置冲突。

### 解决方法

1. **删除现有网桥**：
   ```bash
   sudo ip link delete br0
   ```

2. **重新运行**：
   ```bash
   ../skills/run_oh_qemu/scripts/qemu_run_standard.sh -n
   ```

3. **手动配置网络**：
   ```bash
   sudo modprobe tun tap
   sudo ip link add br0 type bridge
   sudo ip address add 192.168.100.1/24 dev br0
   sudo ip link set dev br0 up
   ```

---

## Standard 系统：多实例冲突

### 问题现象

运行多个 QEMU 实例时出现冲突：
```
qemu-system-aarch64: -drive if=none,file=...userdata01.img: File exists
```

### 解决方法

使用不同的实例 ID：
```bash
# 实例 1
../skills/run_oh_qemu/scripts/qemu_run_standard.sh -i 01

# 实例 2
../skills/run_oh_qemu/scripts/qemu_run_standard.sh -i 02
```

或者强制覆盖：
```bash
../skills/run_oh_qemu/scripts/qemu_run_standard.sh -i 01 -f
```

---

## Standard 系统：网络配置详解

### QEMU 网络模式说明

QEMU 支持多种网络模式，本 skill 默认使用 **用户模式网络 (User Mode Network)**。

#### 用户模式网络特性

| 特性 | 说明 |
|------|------|
| IP 地址范围 | 10.0.2.0/24 |
| 虚拟机 IP | 10.0.2.15（默认） |
| 网关 | 10.0.2.2 |
| DNS | 10.0.2.3 |
| SAMBA | 10.0.2.4 |
| 优点 | 无需 root 权限，配置简单 |
| 缺点 | ICMP (ping) 可能受限，部分端口不可达 |

#### 桥接模式（需要 sudo）

如需完整网络功能，可使用桥接模式：
```bash
../skills/run_oh_qemu/scripts/qemu_run_standard.sh -n
```

这会创建 br0 网桥，配置为 192.168.100.1/24。

---

### 网络配置步骤

系统启动后需要手动配置网络（用户模式）：

#### 步骤 1：配置 IP 和网关

```bash
ifconfig eth0 10.0.2.15 netmask 255.255.255.0
route add default gw 10.0.2.2
```

#### 步骤 2：验证网络

```bash
# 验证网关连通性
ping -c 2 10.0.2.2

# 验证外部 IP 连通性
ping -c 3 8.8.8.8

# 查看网络配置
ifconfig eth0
route -n
```

#### 预期结果

```
eth0      Link encap:Ethernet  HWaddr 52:54:00:12:34:56
          inet addr:10.0.2.15  Bcast:10.0.2.255  Mask:255.255.255.0
          UP BROADCAST RUNNING MULTICAST  MTU:1500  Metric:1
          ...

Kernel IP routing table
Destination     Gateway         Genmask         Flags Metric Ref    Use Iface
0.0.0.0         10.0.2.2        0.0.0.0         UG    0      0        0 eth0
10.0.2.0        0.0.0.0         255.255.255.0   U     0      0        0 eth0
```

---

### 网络验证命令

#### 基本连通性验证

```bash
# 1. 检查网络接口
ifconfig -a
# 应该看到 eth0 和 lo

# 2. 检查 IP 配置
ifconfig eth0
# 应该显示 inet addr:10.0.2.15

# 3. 检查路由表
route -n
# 应该有一行：0.0.0.0  10.0.2.2  0.0.0.0  UG  ...

# 4. ping 网关
ping -c 2 10.0.2.2
# 应该显示 packets transmitted, 2 received, 0% packet loss
```

#### 完整网络测试

```bash
# 测试 TCP 连接到外部服务
# 由于 /etc 是只读的，无法配置 DNS
# 可以直接测试 IP  connectivity

ping -c 3 8.8.8.8    # Google DNS
ping -c 3 114.114.114.114  # 百度 DNS
```

---

### 网络配置经验总结

#### 经验 1：用户模式网络限制

QEMU 用户模式网络通过 SLIRP 实现，对 ICMP 支持有限。如果 ping 失败但其他服务正常，这是正常的。

#### 经验 2：eth0 没有自动获取 IP

系统启动后 eth0 不会自动获取 IP，需要手动配置：
```bash
ifconfig eth0 10.0.2.15 netmask 255.255.255.0
route add default gw 10.0.2.2
```

#### 经验 3：/etc 是只读的

在 OpenHarmony 标准系统中，/etc 目录是只读的，无法创建或修改 resolv.conf。如果需要 DNS 解析，需要在构建时配置或使用其他方法。

#### 经验 4：网络配置参数

脚本中的网络配置参数：
```
-netdev user,id=net0
```
- `user`：用户模式网络
- `id=net0`：网络设备 ID

对应的虚拟机内部网卡通过 `-device virtio-net-device,netdev=net0` 连接。

#### 经验 5：选择网络模式

| 场景 | 推荐模式 | 说明 |
|------|---------|------|
| 基本测试 | 用户模式（默认） | 无需 sudo，简单快捷 |
| 需要 ping | 桥接模式 (-n) | 需要 sudo，但功能完整 |
| 多实例通信 | 桥接模式 | 用户模式不支持实例间通信 |

---

### 常见网络问题排查

#### 问题 1：eth0 不存在

**检查**：在 QEMU 启动参数中是否包含网络设备
```bash
-device virtio-net-device,netdev=net0
```

**解决**：确保启动命令包含网络参数

#### 问题 2：无法 ping 网关

**检查**：
1. IP 和网关是否在同一网段
2. 网卡是否 UP

**解决**：
```bash
ifconfig eth0 up
ifconfig eth0 10.0.2.15 netmask 255.255.255.0
route add default gw 10.0.2.2
```

#### 问题 3：ping 显示 "Network unreachable"

**原因**：路由表为空或默认网关未设置

**解决**：
```bash
route add default gw 10.0.2.2
```

#### 问题 4：网络配置后仍然无法访问外网

**说明**：QEMU 用户模式网络对某些协议有限制，这是正常的。如需完整功能，请使用桥接模式。

---

### 让网络配置自动化

如果需要每次启动自动配置网络，可以：

1. **创建初始化脚本**：在 userdata.img 中添加启动脚本
2. **修改系统配置**：在构建时修改 init 脚本添加网络配置命令

但这需要重新构建镜像，简单测试可以直接手动配置。
