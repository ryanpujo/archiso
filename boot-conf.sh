#!/bin/bash

# Define the mount point
TARGET="/mnt"

# --- Helper Function for Pauses ---
wait_and_print() {
    printf "\n\e[1;34m[ISO-INFO]\e[0m %s...\n" "$1"
    sleep 2
}

# Ensure the target is actually mounted
if [ ! -d "$TARGET/etc" ]; then
    printf "\e[1;31m[ERROR]\e[0m /mnt does not look like an Arch installation. Mount your partitions first!\n"
    exit 1
fi

# --- 6. Bootloader Configuration ---
wait_and_print "Installing and configuring the GRUB bootloader"

# We execute this in a block inside arch-chroot
arch-chroot "$TARGET" /bin/bash -c '
    # Detect EFI directory inside the chroot
    EFI_DIR="/boot"
    if [ -d "/boot/efi" ]; then
        EFI_DIR="/boot/efi"
    elif [ -d "/efi" ]; then
        EFI_DIR="/efi"
    fi

    echo "Found EFI directory at: $EFI_DIR"

    grub-install --target=x86_64-efi --efi-directory="$EFI_DIR" --bootloader-id=GRUB

    # Enable OS Prober (for dual-booting detection)
    echo "GRUB_DISABLE_OS_PROBER=false" >> /etc/default/grub

    grub-mkconfig -o /boot/grub/grub.cfg
'

# --- 7. Enable System Services ---
wait_and_print "Enabling essential system services and daemons"

SERVICES=(NetworkManager bluetooth cups sshd avahi-daemon
          power-profiles-daemon reflector.timer fstrim.timer
          libvirtd firewalld acpid)

for service in "${SERVICES[@]}"; do
    echo "Enabling $service on target system..."
    # Running systemctl enable inside chroot creates the correct symlinks on the disk
    arch-chroot "$TARGET" systemctl enable "$service"
done

# --- Final Completion ---
printf "\n\e[1;32m--------------------------------------------------\e[0m\n"
printf "\e[1;32m       ARCH LINUX INSTALLATION COMPLETE!          \e[0m\n"
printf "\e[1;32m--------------------------------------------------\e[0m\n"
printf "Next steps: 'umount -R /mnt' then 'reboot'.\n"
