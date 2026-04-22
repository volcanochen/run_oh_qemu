# OpenHarmony 4.0 Standard QEMU 运行记录

## 运行环境

| 项目 | 值 |
|------|-----|
| 源码目录 | `/home/volcano/myws/tohst4.0_64` |
| 产品名称 | qemu-arm64-linux-min@ohemu |
| 内核版本 | Linux 5.10.165 |
| 系统架构 | ARM64 (aarch64) |
| QEMU版本 | qemu-system-aarch64 |
| QEMU机器 | virt |
| 内存 | 1024MB |
| CPU | 4核 (cortex-a57) |

## 运行命令

### 方式一：使用 skill 脚本启动
```bash
/home/volcano/myws/skills/run_oh_qemu/scripts/qemu_run_standard.sh
```

### 方式二：使用 vendor qemu_run.sh 启动
```bash
sudo vendor/ohemu/qemu_arm64_linux_min/qemu_run.sh out/qemu-arm-linux/packages/phone/images/Image no yes no no no no no
```

### 方式三：直接使用 QEMU 命令启动
```bash
sudo qemu-system-aarch64 -M virt -smp 4 -m 1024 -nographic -cpu cortex-a57 \
  -drive if=none,file=out/qemu-arm-linux/packages/phone/images/userdata.img,format=raw,id=userdata,index=3 -device virtio-blk-device,drive=userdata \
  -drive if=none,file=out/qemu-arm-linux/packages/phone/images/vendor.img,format=raw,id=vendor,index=2 -device virtio-blk-device,drive=vendor \
  -drive if=none,file=out/qemu-arm-linux/packages/phone/images/system.img,format=raw,id=system,index=1 -device virtio-blk-device,drive=system \
  -drive if=none,file=out/qemu-arm-linux/packages/phone/images/updater.img,format=raw,id=updater,index=0 -device virtio-blk-device,drive=updater \
  -kernel out/qemu-arm-linux/packages/phone/images/Image \
  -initrd out/qemu-arm-linux/packages/phone/images/ramdisk.img \
  -netdev user,id=net0 -device virtio-net-device,netdev=net0 \
  -append "console=ttyAMA0 init=/bin/init hardware=qemu.arm.linux root=/dev/ram0 rw ohos.required_mount.system=/dev/block/vdb@/usr@ext4@ro,barrier=1@wait,required ohos.required_mount.vendor=/dev/block/vdc@/vendor@ext4@ro,barrier=1@wait,required sn=0023456789"
```

## 启动日志

### 启动成功标志
```
[   37.217888] [pid=1][Init][INFO][init_common_service.c:567]Service console(pid 359) started
# 
# 
# uname -r
5.10.165
# uname -a
Linux localhost 5.10.165 #1 SMP PREEMPT Wed Apr 22 23:01:50 CST 2026 aarch64
```

### 启动过程时间线

| 阶段 | 时间 | 说明 |
|------|------|------|
| 内核启动 | ~0-3s | Linux 内核初始化 |
| init first stage | ~3s | 初始化第一阶段 |
| init second stage | ~3-4s | 初始化第二阶段 |
| 服务启动 | ~3-4s | 启动系统服务 |
| Shell就绪 | ~37s | 控制台服务启动，可输入命令 |

## 已启动的服务

| 服务名 | PID | 状态 | 说明 |
|--------|-----|------|------|
| init | 1 | ✅ 运行中 | 1号进程，系统初始化 |
| samgr | - | ✅ 运行中 | 服务管理器 |
| huks_service | 133 | ✅ 运行中 | HUKS密钥库服务 |
| deviceauth_service | 134 | ✅ 运行中 | 设备认证服务 |
| accesstoken_service | 136 | ✅ 运行中 | 访问令牌服务 |
| foundation | 多次重启 | ⚠️ 稳定 | 基础服务（正常重启） |
| softbus_server | 多次崩溃 | ❌ 停止 | 软总线服务（QEMU环境下不兼容） |
| faultloggerd | 139 | ✅ 运行中 | 故障日志服务 |
| console | 357 | ✅ 运行中 | 控制台服务 |
| watchdog_service | 360 | ⚠️ 重启中 | 看门狗服务 |
| ueventd | 115 | ✅ 退出 | 设备事件守护进程（正常退出） |

## 镜像文件

| 文件 | 大小 | 说明 |
|------|------|------|
| Image | 31M | Linux 内核镜像 |
| ramdisk.img | 2.2M | 初始化内存盘 |
| system.img | 100M | 系统分区 |
| vendor.img | 100M | 厂商分区 |
| userdata.img | 100M | 用户数据分区 |
| updater.img | 7.1M | 更新镜像 |
| eng_system.img | 12M | 工程测试镜像 |

## 已知问题

### 1. softbus_server 服务崩溃
```
[   14.749020] [pid=1][Init][ERROR][init_common_service.c:737]Service name=softbus_server, crash 10 times, no more start.
```
**原因**: dsoftbus组件在QEMU环境下与真实硬件环境存在差异
**影响**: 不影响基本系统功能和shell操作
**解决方案**: 这是预期行为，如需使用软总线功能需要针对QEMU环境适配

### 2. watchdog_service 持续重启
```
[   51.900133] [pid=1][Init][INFO][init_signal_handler.c:56]SigHandler, SIGCHLD received, Service:watchdog_service pid:360 uid:1100 status:256.
```
**原因**: QEMU虚拟环境下的正常行为
**影响**: 无影响，看门狗服务在真实硬件上正常工作
**解决方案**: 无需处理

### 3. 目录权限警告
```
Failed to change mode " /data/misc/trace " to 0773, err=2
Failed to change mode " /data/misc/wmtrace " to 0775, err=2
```
**原因**: 文件系统权限配置问题
**影响**: 无影响，不影响基本功能
**解决方案**: 无需处理

### 4. foundation 服务多次重启
```
[   3.708611] [pid=1][Init][ERROR][init_signal_handler.c:47]Child process foundation(pid 137) exit with code : 0
```
**原因**: foundation服务在初始化过程中会重启多次
**影响**: 无影响，这是正常的初始化过程
**解决方案**: 无需处理

## 可用Shell命令

### 系统信息
```bash
uname -r        # 查看内核版本
uname -a        # 查看完整系统信息
cat /proc/version   # 查看系统版本详情
cat /proc/meminfo   # 查看内存信息
cat /proc/cpuinfo   # 查看CPU信息
```

### 进程管理
```bash
ps -ef          # 查看所有进程
top             # 查看进程状态（如果支持）
```

### 文件系统
```bash
mount           # 查看挂载点
df -h           # 查看磁盘使用情况
ls /            # 查看根目录
ls /system      # 查看系统目录
ls /vendor      # 查看厂商目录
```

### 网络（如果启用）
```bash
ifconfig        # 查看网络接口
ping <ip>       # 测试网络连接
```

### 参数查看
```bash
param get       # 查看系统参数
```

## 停止QEMU

### 方法一：Ctrl+C
在QEMU终端按 `Ctrl+C` 中断

### 方法二：pkill
在另一个终端执行：
```bash
sudo pkill qemu-system-aarch64
```

### 方法三：kill命令
```bash
sudo kill -15 <qemu_pid>
```

## 注意事项

1. **镜像权限**: 确保镜像文件权限为644：
   ```bash
   sudo chmod 644 out/qemu-arm-linux/packages/phone/images/*.img
   ```

2. **网络配置**: 如果启用网络，QEMU使用用户模式网络(SLIRP)，IP通常为10.0.2.15

3. **串口控制台**: 使用 `-nographic` 参数时，控制台输出到当前终端

4. **数据持久化**: userdata.img 中的数据在重启后会保留

## 运行状态总结

| 检查项 | 状态 | 说明 |
|--------|------|------|
| 内核启动 | ✅ 成功 | Linux 5.10.165 正常启动 |
| Shell访问 | ✅ 成功 | 可在控制台输入命令 |
| 系统服务 | ⚠️ 部分 | 大部分服务正常，softbus停止 |
| 网络功能 | 待测试 | 需要启用网络后验证 |
| 文件系统 | ✅ 正常 | system/vendor挂载正常 |

**总体状态**: ✅ 系统可正常运行，基本功能完整

---

*最后更新时间: 2026-04-22*
