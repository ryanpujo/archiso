#!/bin/bash
set -e

# Define the mount point
TARGET="/mnt"

status_msg() {
    printf "\n\e[1;35m>> [SNAPPER-INIT]\e[0m %s...\n" "$1"
}

if [ ! -d "$TARGET/etc" ]; then
    printf "\e[1;31m[ERROR]\e[0m /mnt does not look like an Arch installation.\n"
    exit 1
fi

status_msg "Initializing Snapper configuration for Root"

# We run this inside the chroot
arch-chroot "$TARGET" /bin/bash -c '
    # 1. Clean up /.snapshots to satisfy Snapper
    umount -l /.snapshots 2>/dev/null || true
    rm -rf /.snapshots

    # 2. Create the configuration
    # We add a check to see if it already exists to avoid errors on re-runs
    if [ ! -f "/etc/snapper/configs/root" ]; then
        echo "Creating new Snapper config..."
        snapper -c root create-config /
    fi

    # --- CRITICAL CHECK ---
    # Ensure the file actually exists before running sed
    if [ -f "/etc/snapper/configs/root" ]; then
        echo "Optimizing Snapper config settings..."
        sed -i "s/NUMBER_LIMIT=\"2-10\"/NUMBER_LIMIT=\"5-10\"/" /etc/snapper/configs/root
        sed -i "s/NUMBER_LIMIT_IMPORTANT=\"4-10\"/NUMBER_LIMIT_IMPORTANT=\"5-10\"/" /etc/snapper/configs/root
        sed -i "s/TIMELINE_LIMIT_HOURLY=\"10\"/TIMELINE_LIMIT_HOURLY=\"5\"/" /etc/snapper/configs/root
        sed -i "s/TIMELINE_LIMIT_DAILY=\"10\"/TIMELINE_LIMIT_DAILY=\"5\"/" /etc/snapper/configs/root
        sed -i "s/TIMELINE_LIMIT_WEEKLY=\"0\"/TIMELINE_LIMIT_WEEKLY=\"2\"/" /etc/snapper/configs/root
        sed -i "s/TIMELINE_LIMIT_MONTHLY=\"10\"/TIMELINE_LIMIT_MONTHLY=\"2\"/" /etc/snapper/configs/root
        sed -i "s/TIMELINE_LIMIT_YEARLY=\"10\"/TIMELINE_LIMIT_YEARLY=\"0\"/" /etc/snapper/configs/root
    else
        echo "ERROR: Snapper config was not created. Sed cannot proceed."
        exit 1
    fi

    # 3. Restore the link to the Btrfs @snapshots subvolume
    # We recreate the folder so mount -a can find it
    mkdir -p /.snapshots
    mount -a

    # 4. Final Permissions and Services
    chmod 750 /.snapshots
    systemctl enable snapper-timeline.timer
    systemctl enable snapper-cleanup.timer
'

status_msg "Snapper is now linked to the @snapshots subvolume and active."
