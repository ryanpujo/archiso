#!/bin/bash

# Define the target mount point
TARGET="/mnt"

# Check if the target is actually mounted
if [ ! -f "$TARGET/etc/os-release" ]; then
    echo "Error: $TARGET does not contain an Arch installation. Please mount your partitions first."
    exit 1
fi

# --- 1. User Creation ---
read -p "Enter username: " NEW_USER

# Using arch-chroot to execute the useradd command inside the target system
# This ensures groups like 'wheel' and 'libvirt' are validated against the target's /etc/group
arch-chroot "$TARGET" useradd -m -G wheel,libvirt,storage,power -s /bin/zsh "$NEW_USER"

echo "Setting password for $NEW_USER..."
arch-chroot "$TARGET" passwd "$NEW_USER"

# --- 2. Root Password Logic ---
echo ""
read -p "Should the root password be the same as $NEW_USER's? (y/n): " SAME_PASS

if [[ "$SAME_PASS" =~ ^[Yy]$ ]]; then
    echo "Syncing root password with $NEW_USER..."

    # We must pull the hash from the TARGET'S shadow file, not the ISO's
    USER_HASH=$(grep "^$NEW_USER:" "$TARGET/etc/shadow" | cut -d: -f2)

    # Apply the hash to root inside the target system
    arch-chroot "$TARGET" usermod -p "$USER_HASH" root
else
    echo "Setting a unique password for root..."
    arch-chroot "$TARGET" passwd root
fi

# --- 3. Sudo Permissions ---
# We write directly to the path on the mounted drive
echo "%wheel ALL=(ALL:ALL) ALL" > "$TARGET/etc/sudoers.d/wheel"

# Ensure correct permissions for the sudoers file
chmod 440 "$TARGET/etc/sudoers.d/wheel"

printf "\n\e[1;32m[OK]\e[0m User $NEW_USER created and permissions set on $TARGET.\n"
