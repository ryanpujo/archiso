#!/bin/bash
# --- 0. Safety Settings ---
set -e          # Exit immediately if a command fails
set -u          # Treat unset variables as an error
set -o pipefail # Capture failures in piped commands (e.g., git | tee)

# 1. Identify Drive

# Pick the largest physical disk that is not the installation media
DRIVE=$(lsblk -ndo NAME,TYPE,SIZE,ROTA,RM | \
    awk '$2=="disk" && $5=="0" {print "/dev/"$1, $3}' | \
    sort -h -k2 | tail -n1 | awk '{print $1}')

if [ -z "$DRIVE" ]; then
    printf "\e[1;31m[ERROR]\e[0m Could not automatically detect a target drive.\n"
    exit 1
fi

printf "\e[1;34m[INFO]\e[0m Detected target drive: %s\n" "$DRIVE"
# Confirm with user (optional, but recommended for safety)
read -p "Install Arch on $DRIVE? (y/n): " confirm
[[ $confirm != [yY] ]] && exit 1


# --- 2. The Global Cleanup Function ---
# This function runs ONLY if something fails
cleanup_failure() {
    local exit_code=$?
    if [ $exit_code -ne 0 ]; then
        printf "\n\e[1;31m[FATAL ERROR]\e[0m A script failed at line $1. Cleaning up everything...\n"

        # 1. Turn off Swap
        swapoff /mnt/var/btrfs/swapfile 2>/dev/null || true

        # 2. Unmount everything recursively
        umount -R /mnt 2>/dev/null || true

        # 3. Wipe the drive partition table to prevent partial installs
        printf "\e[1;33m[CLEANUP]\e[0m Wiping partition table on $DRIVE...\n"
        sgdisk --zap-all "$DRIVE"

        printf "\e[1;32m[DONE]\e[0m System wiped. Fix the error and try again.\n"
    fi
    exit $exit_code
}

# Link the trap to the cleanup function
trap 'cleanup_failure $LINENO' ERR

# Optimizing for Singapore mirrors (good choice for SE Asia)
reflector -c Singapore -a 2 --protocol https --latest 10 --sort country --save /etc/pacman.d/mirrorlist

if [[ $DRIVE == *"nvme"* ]]; then PART="p"; else PART=""; fi

# 2. Partitioning (EFI and Root Only)
sgdisk -Z $DRIVE
sgdisk -n 1:0:+1024M -t 1:ef00 $DRIVE  # 1G EFI for safety
sgdisk -n 2:0:0      -t 2:8300 $DRIVE  # Root

# 3. Formatting
mkfs.fat -F32 "${DRIVE}${PART}1"
mkfs.btrfs -f -L "ARCH_ROOT" "${DRIVE}${PART}2"

# 4. Btrfs Subvolume Configuration
mount "${DRIVE}${PART}2" /mnt
btrfs subvolume create /mnt/@
btrfs subvolume create /mnt/@home
btrfs subvolume create /mnt/@log
btrfs subvolume create /mnt/@pkg
btrfs subvolume create /mnt/@snapshots
umount /mnt

# 5. Mounting with Optimization
MOUNT_OPTS="noatime,compress=zstd:3,space_cache=v2,discard=async,subvol="

# Mount Root first
mount -o ${MOUNT_OPTS}@ "${DRIVE}${PART}2" /mnt

# Create mount points
mkdir -p /mnt/{boot,home,var/log,var/cache/pacman/pkg,var/btrfs,.snapshots}

# Mount others
mount -o ${MOUNT_OPTS}@home "${DRIVE}${PART}2" /mnt/home
mount -o ${MOUNT_OPTS}@snapshots "${DRIVE}${PART}2" /mnt/.snapshots
mount -o ${MOUNT_OPTS}@log "${DRIVE}${PART}2" /mnt/var/log
mount -o ${MOUNT_OPTS}@pkg "${DRIVE}${PART}2" /mnt/var/cache/pacman/pkg
mount "${DRIVE}${PART}1" /mnt/boot

# --- 5b. Btrfs Swapfile Logic (Bulletproof Version) ---
# Applying NoCoW to the folder ensures the file inherits the correct properties
btrfs filesystem mkswapfile --size 4G /mnt/var/btrfs/swapfile

# Finalize permissions and activation
chmod 600 /mnt/var/btrfs/swapfile
mkswap /mnt/var/btrfs/swapfile
swapon --priority 10 /mnt/var/btrfs/swapfile

# 6. Base Installation
pacstrap /mnt base linux linux-firmware git vim

# 7. System Config
genfstab -U /mnt >> /mnt/etc/fstab
# Manually inject swapfile with lower priority than ZRAM (which will be 100)
echo "/var/btrfs/swapfile none swap defaults,pri=10 0 0" >> /mnt/etc/fstab

# --- 8. Execution Chain ---
chmod +x *.sh
./base.sh
./user.sh
#./snapper-init.sh
./yay.sh
./hw-det.sh
./aur-packages.sh
./p10k.sh
./kde-rc1.sh
#./pacman-hook.sh
./zram-conf.sh
./boot-conf.sh


trap - ERR
printf "\n\e[1;32m--------------------------------------------------\e[0m\n"
printf "\e[1;32m       DEPLOYMENT COMPLETE - READY FOR REBOOT     \e[0m\n"
printf "\e[1;32m--------------------------------------------------\e[0m\n"
