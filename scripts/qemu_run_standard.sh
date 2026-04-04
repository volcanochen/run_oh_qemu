#!/bin/bash

#Copyright (c) 2020-2024 Huawei Device Co., Ltd.
#Licensed under the Apache License, Version 2.0 (the "License");
#you may not use this file except in compliance with the License.
#You may obtain a copy of the License at
#
#    http://www.apache.org/licenses/LICENSE-2.0
#
#Unless required by applicable law or agreed to in writing, software
#distributed under the License is distributed on an "AS IS" BASIS,
#WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
#See the License for the specific language governing permissions and
#limitations under the License.

set -e

QEMU_OPTION="-M virt -smp 4 -m 1024 -nographic -cpu cortex-a57"
QEMU_NETWORK="-netdev user,id=net0 -device virtio-net-device,netdev=net0"
QEMU_SETUP_NETWORK=""
QEMU_INSTANCE_ID=""
IMG_COPY_OPTION="-n"

KERNEL_BOOTARGS="console=ttyAMA0 init=/bin/init hardware=qemu.arm.linux root=/dev/ram0 rw ohos.required_mount.system=/dev/block/vdb@/usr@ext4@ro,barrier=1@wait,required ohos.required_mount.vendor=/dev/block/vdc@/vendor@ext4@ro,barrier=1@wait,required"

ELF_FILE="out/qemu-arm-linux/packages/phone/images"
if [ -f "${PWD}/ramdisk.img" ]; then
  ELF_FILE="${PWD}"
fi

HELP_INFO=$(cat <<-END
Usage: qemu-run-standard [OPTION]...
Run a OHOS Standard System image in QEMU according to the options.
    -e,  --exec image_path    images path, including: Image, ramdisk.img, system.img, vendor.img, userdata.img, updater.img
    -g,  --gdb                enable gdb for kernel.
    -n,  --network            auto setup network for qemu (sudo required).
    -i,  --instance id        start qemu images with specified instance id (from 01 to 99).
                              it will also setup network when running in multiple instance mode.
         -f                   force override instance image with a new copy.
    -h,  --help               print this help info.

    If no image_path specified, it will find OHOS image in current working directory; then try ${ELF_FILE}.

    When setting up network, it will create br0 on the host PC with the following information:
        IP address: 192.168.100.1
        netmask: 255.255.255.0

    The default qemu device MAC address is [00:22:33:44:55:66], default serial number is [0023456789].
    When running in multiple instances mode, the MAC address and serial number will increase with specified instance ID as follow:
        MAC address:    {instanceID}:22:33:44:55:66
        Serial number:  {instanceID}23456789

    This script is for OpenHarmony STANDARD system (ARM64).
    For SMALL system, use qemu_run.sh instead.
END
)

function echo_help()
{
    echo "${HELP_INFO}"
    exit 0
}

function qemu_option_add()
{
    QEMU_OPTION+=" "
    QEMU_OPTION+="$1"
}

function kernel_bootargs_add()
{
    KERNEL_BOOTARGS+=" "
    KERNEL_BOOTARGS+="$1"
}

function setup_sn()
{
    if [ x"${QEMU_INSTANCE_ID}" != x ]; then
        kernel_bootargs_add "sn=${QEMU_INSTANCE_ID}23456789"
    else
        kernel_bootargs_add "sn=0023456789"
    fi
}

function parameter_verification()
{
    if [ $1 -eq 0 ] || [ x"$(echo $2 | cut -c 1)" = x"-" ]; then
        echo_help
    fi
}

function qemu_network()
{
    ifconfig br0 > /dev/null 2>&1
    if [ $? -ne 0 ]; then
        QEMU_INSTALL_PATH=`which qemu-system-aarch64`
        QEMU_INSTALL_PATH=`dirname ${QEMU_INSTALL_PATH}`
        QEMU_INSTALL_PATH=${QEMU_INSTALL_PATH}/../etc/qemu
        [ ! -d ${QEMU_INSTALL_PATH} ] && sudo mkdir -p ${QEMU_INSTALL_PATH}
        echo 'allow br0' | sudo tee -a ${QEMU_INSTALL_PATH}/bridge.conf
        [ ! -d /etc/qemu ] && sudo mkdir -p /etc/qemu
        echo 'allow br0' | sudo tee -a /etc/qemu/bridge.conf
        sudo modprobe tun tap
        sudo ip link add br0 type bridge
        sudo ip address add 192.168.100.1/24 dev br0
        sudo ip link set dev br0 up
    fi

    [ x"${QEMU_INSTANCE_ID}" != x ] && qemu_option_add "-netdev bridge,id=net0 -device virtio-net-device,netdev=net0,mac=${QEMU_INSTANCE_ID}:22:33:44:55:66"
    [ x"${QEMU_INSTANCE_ID}" == x ] && qemu_option_add "-netdev bridge,id=net0 -device virtio-net-device,netdev=net0,mac=00:22:33:44:55:66"
    qemu_option_add "-no-user-config"
}

function copy_img()
{
    cp ${IMG_COPY_OPTION} $ELF_FILE/userdata.img $ELF_FILE/userdata${QEMU_INSTANCE_ID}.img
    cp ${IMG_COPY_OPTION} $ELF_FILE/vendor.img $ELF_FILE/vendor${QEMU_INSTANCE_ID}.img
    cp ${IMG_COPY_OPTION} $ELF_FILE/system.img $ELF_FILE/system${QEMU_INSTANCE_ID}.img
    cp ${IMG_COPY_OPTION} $ELF_FILE/updater.img $ELF_FILE/updater${QEMU_INSTANCE_ID}.img
}

function check_images()
{
    local missing_images=()
    
    if [ ! -f "$ELF_FILE/Image" ]; then
        missing_images+=("Image")
    fi
    if [ ! -f "$ELF_FILE/ramdisk.img" ]; then
        missing_images+=("ramdisk.img")
    fi
    if [ ! -f "$ELF_FILE/system.img" ]; then
        missing_images+=("system.img")
    fi
    if [ ! -f "$ELF_FILE/vendor.img" ]; then
        missing_images+=("vendor.img")
    fi
    if [ ! -f "$ELF_FILE/userdata.img" ]; then
        missing_images+=("userdata.img")
    fi
    
    if [ ${#missing_images[@]} -gt 0 ]; then
        echo "ERROR: Missing required images in $ELF_FILE:"
        for img in "${missing_images[@]}"; do
            echo "  - $img"
        done
        echo ""
        echo "Please build the system first using build_oh_standard skill."
        exit 1
    fi
}

function fix_image_permissions()
{
    echo "Fixing image permissions..."
    sudo chmod 644 $ELF_FILE/*.img 2>/dev/null || true
    sudo chmod 644 $ELF_FILE/Image 2>/dev/null || true
    
    local current_user=$(whoami)
    if [ "$current_user" != "root" ]; then
        sudo chown $current_user:$current_user $ELF_FILE/*.img 2>/dev/null || true
        sudo chown $current_user:$current_user $ELF_FILE/Image 2>/dev/null || true
    fi
}

while [ $# -ne 0 ]
do
    case $1 in
        "-e")
            shift
            parameter_verification $# $1
            ELF_FILE="$1"
            ;;
        "-i")
            shift
            parameter_verification $# $1
            QEMU_INSTANCE_ID=$1
            QEMU_SETUP_NETWORK="y"
            ;;
        "-n")
            QEMU_SETUP_NETWORK="y"
            ;;
        "-g")
            qemu_option_add "-s -S"
            ;;
        "-f")
            IMG_COPY_OPTION=""
            ;;
        "-h")
            echo_help
            ;;
    esac

    shift
done

if [ ! -f $ELF_FILE/ramdisk.img ]; then
  echo_help
fi

check_images
fix_image_permissions

[ x"${QEMU_SETUP_NETWORK}" != x ] && qemu_network
[ x"${QEMU_INSTANCE_ID}" != x ] && copy_img

setup_sn

qemu_option_add "-drive if=none,file=$ELF_FILE/userdata${QEMU_INSTANCE_ID}.img,format=raw,id=userdata,index=3 -device virtio-blk-device,drive=userdata"
qemu_option_add "-drive if=none,file=$ELF_FILE/vendor${QEMU_INSTANCE_ID}.img,format=raw,id=vendor,index=2 -device virtio-blk-device,drive=vendor"
qemu_option_add "-drive if=none,file=$ELF_FILE/system${QEMU_INSTANCE_ID}.img,format=raw,id=system,index=1 -device virtio-blk-device,drive=system"
qemu_option_add "-drive if=none,file=$ELF_FILE/updater${QEMU_INSTANCE_ID}.img,format=raw,id=updater,index=0 -device virtio-blk-device,drive=updater"
qemu_option_add "-kernel $ELF_FILE/Image -initrd $ELF_FILE/ramdisk.img"

echo "=============================================="
echo "Starting OpenHarmony Standard System (ARM64)"
echo "=============================================="
echo "Image path: $ELF_FILE"
echo "Kernel: Image"
echo "RAMdisk: ramdisk.img"
echo "System: system.img"
echo "Vendor: vendor.img"
echo "Userdata: userdata.img"
echo "=============================================="
echo ""

if [ x"${QEMU_SETUP_NETWORK}" != x ]; then
    echo "Starting QEMU with bridge network (sudo required)..."
    sudo qemu-system-aarch64 ${QEMU_OPTION} ${QEMU_NETWORK} -append "${KERNEL_BOOTARGS}"
else
    echo "Starting QEMU with user network..."
    echo "Command: qemu-system-aarch64 ${QEMU_OPTION} ${QEMU_NETWORK} -append \"${KERNEL_BOOTARGS}\""
    qemu-system-aarch64 ${QEMU_OPTION} ${QEMU_NETWORK} -append "${KERNEL_BOOTARGS}"
fi
