#!/bin/bash

TARGET="/mnt"

# Safety Check
if [ ! -d "$TARGET/etc" ]; then
    echo "Error: $TARGET is not mounted. Mount your root partition first!"
    exit 1
fi

status_msg() {
    printf "\n\e[1;36m>> [ISO-HW-DET]\e[0m %s...\n" "$1"
}

# --- 1. CPU Microcode (Physical Only) ---
status_msg "Detecting CPU for microcode..."
if grep -q "GenuineIntel" /proc/cpuinfo; then
    echo "Intel CPU detected. Installing to $TARGET..."
    pacman -S --noconfirm --sysroot "$TARGET" intel-ucode
elif grep -q "AuthenticAMD" /proc/cpuinfo; then
    echo "AMD CPU detected. Installing to $TARGET..."
    pacman -S --noconfirm --sysroot "$TARGET" amd-ucode
fi

# --- 2. Virtualization Detection ---
VIRT=$(systemd-detect-virt)

if [ "$VIRT" != "none" ]; then
    status_msg "Virtual Environment Detected: $VIRT"
    case "$VIRT" in
        kvm|qemu)
            echo "Installing QEMU/KVM Guest Tools to $TARGET..."
            pacman -S --noconfirm --sysroot "$TARGET" qemu-guest-agent spice-vdagent xf86-video-qxl mesa
            arch-chroot "$TARGET" systemctl enable qemu-guest-agent
            ;;
        oracle|virtualbox)
            echo "Installing VirtualBox Guest Tools to $TARGET..."
            pacman -S --noconfirm --sysroot "$TARGET" virtualbox-guest-utils
            arch-chroot "$TARGET" systemctl enable vboxservice
            ;;
        *)
            echo "Generic VM detected, installing Mesa to $TARGET..."
            pacman -S --noconfirm --sysroot "$TARGET" mesa
            ;;
    esac
else
    # --- 3. Physical GPU Drivers ---
    status_msg "Physical Hardware Detected. Scanning GPU..."
    GPU_TYPE=$(lspci | grep -E "VGA|3D" | tr '[:upper:]' '[:lower:]')

    # Note: We use --sysroot for all pacman calls to target the installed system
    if echo "$GPU_TYPE" | grep -q "nvidia"; then
        echo "NVIDIA GPU detected."
        pacman -S --noconfirm --sysroot "$TARGET" nvidia-open nvidia-utils lib32-nvidia-utils nvidia-settings
    elif echo "$GPU_TYPE" | grep -q "amd"; then
        echo "AMD GPU detected."
        pacman -S --noconfirm --sysroot "$TARGET" xf86-video-amdgpu mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon
    elif echo "$GPU_TYPE" | grep -q "intel"; then
        echo "Intel GPU detected."
        pacman -S --noconfirm --sysroot "$TARGET" mesa lib32-mesa vulkan-intel lib32-vulkan-intel
    fi
fi

status_msg "Hardware detection and driver installation complete on $TARGET."
