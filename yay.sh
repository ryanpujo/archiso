#!/bin/bash
set -e

TARGET="/mnt"
TARGET_USER=$(awk -F: -v prefix="$TARGET" '$3 >= 1000 && $3 != 65534 {print $1}' "$TARGET/etc/passwd" | head -n 1)

status_msg() {
    printf "\n\e[1;36m>> [YAY-INSTALL]\e[0m %s...\n" "$1"
}

# 1. Ensure dependencies are there
pacman -S --needed --noconfirm --sysroot "$TARGET" base-devel git curl tar

# 2. Build Process
status_msg "Attempting to acquire yay-bin..."

arch-chroot "$TARGET" /usr/bin/sudo -u "$TARGET_USER" bash -c '
    BUILD_DIR="/home/$USER/yay-build"
    rm -rf "$BUILD_DIR"
    mkdir -p "$BUILD_DIR"
    cd "$BUILD_DIR"

    # METHOD 1: Try Git Clone first
    echo "Trying Git Clone..."
    if git clone --depth 1 https://aur.archlinux.org/yay-bin.git . ; then
        echo "Git clone successful."
    else
        # METHOD 2: Fallback to AUR Snapshot (More stable on bad networks)
        echo "Git failed. Falling back to AUR Snapshot download..."
        rm -rf *
        curl -L -O https://aur.archlinux.org/cgit/aur.git/snapshot/yay-bin.tar.gz
        tar -xvf yay-bin.tar.gz --strip-components=1
        rm yay-bin.tar.gz
    fi

    # Final check: Do we have a PKGBUILD now?
    if [ ! -f "PKGBUILD" ]; then
        echo "Error: Could not obtain PKGBUILD via Git or Curl."
        exit 1
    fi

    makepkg -si --noconfirm

    cd ~
    rm -rf "$BUILD_DIR"
'

status_msg "yay-bin installation complete!"
