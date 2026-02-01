#!/bin/bash

TARGET="/mnt"
TARGET_USER=$(awk -F: -v prefix="$TARGET" '$3 >= 1000 && $3 != 65534 {print $1}' "$TARGET/etc/passwd" | head -n 1)

if [ -z "$TARGET_USER" ]; then
    echo "Error: No target user found on $TARGET."
    exit 1
fi

status_msg() {
    printf "\n\e[1;36m>> [ISO-AUR-INSTALL]\e[0m %s...\n" "$1"
}

# --- 1. Pre-checks ---
status_msg "Checking for pacman database locks..."
# If yay.sh just finished, we wait a second for the DB lock to clear
while [ -f "$TARGET/var/lib/pacman/db.lck" ]; do
    echo "Pacman is busy... waiting 2 seconds"
    sleep 2
done

# --- 2. AUR Installation via Chroot ---
status_msg "Installing Microsoft and Nerd fonts for $TARGET_USER"

# We pass --gpgflags to yay to handle keyservers automatically
arch-chroot "$TARGET" /usr/bin/sudo -u "$TARGET_USER" bash -c '
    # 1. Ensure the user home is correctly identified
    export HOME="/home/$USER"
    cd "$HOME"

    # 2. Fix for GPG errors (common in ttf-ms-fonts)
    # This tells yay to try and import missing keys automatically

    yay -S --noconfirm \
        --gpgflags "--keyserver-options auto-key-retrieve" \
        ttf-ms-fonts \
        ttf-meslo-nerd-font-powerlevel10k
'

if [ $? -eq 0 ]; then
    printf "\e[1;32m[OK]\e[0m AUR packages installed successfully on $TARGET\n"
else
    printf "\e[1;31m[!]\e[0m AUR installation failed.\n"
    exit 1
fi
