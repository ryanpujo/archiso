#!/bin/bash
TARGET="/mnt"

status_msg() {
    printf "\n\e[1;33m>> [PERFORMANCE]\e[0m %s...\n" "$1"
}

# 1. Install ZRAM Generator
status_msg "Installing ZRAM Generator"
pacman -S --noconfirm --sysroot "$TARGET" zram-generator

# 2. Configure ZRAM
# This creates a compressed swap in RAM that is half the size of your total RAM
cat <<EOF > "$TARGET/etc/systemd/zram-generator.conf"
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100
fs-type = swap
EOF

status_msg "Memory optimization and resilience hooks complete."
