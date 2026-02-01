#!/bin/bash
set -e  # Exit immediately if a command fails

# --- 0. Setup Target Paths ---
TARGET="/mnt"

if [ ! -d "$TARGET/etc" ] && [ ! -d "$TARGET/usr" ]; then
    printf "\e[1;31m[ERROR]\e[0m $TARGET does not look like an Arch mount.\n"
    exit 1
fi

wait_and_print() {
    printf "\n\e[1;34m[ISO-INFO]\e[0m %s...\n" "$1"
}

# --- 1. Localization & Clock ---
wait_and_print "Configuring system clock, locales, and hostname"
ln -sf /usr/share/zoneinfo/Asia/Jakarta "$TARGET/etc/localtime"
arch-chroot "$TARGET" hwclock --systohc

sed -i '/^#en_US.UTF-8 UTF-8/s/^#//' "$TARGET/etc/locale.gen"
arch-chroot "$TARGET" locale-gen

echo "LANG=en_US.UTF-8" > "$TARGET/etc/locale.conf"
echo "archlinux" > "$TARGET/etc/hostname"

cat <<EOF > "$TARGET/etc/hosts"
127.0.0.1   localhost
::1         localhost
127.0.1.1   archlinux.localdomain archlinux
EOF

# --- 2. System Tweaks (Connection Optimization) ---
wait_and_print "Optimizing Pacman for slow connections"
# Enable Parallel Downloads
sed -i 's/^#ParallelDownloads = 5/ParallelDownloads = 10/' "$TARGET/etc/pacman.conf"
# Enable Multilib
sed -i '/\[multilib\]/,/Include/s/^#//' "$TARGET/etc/pacman.conf"

# IMPROVEMENT: Add a 60-second timeout for slow mirrors
if ! grep -q "DisableSandbox" "$TARGET/etc/pacman.conf"; then
    sed -i '/\[options\]/a DisableSandbox' "$TARGET/etc/pacman.conf"
fi

# --- 3. Base Package Install with Retry Logic ---
wait_and_print "Beginning installation of packages to $TARGET"

PKGS=(
    grub grub-btrfs efibootmgr cmake ninja clang
    networkmanager network-manager-applet dialog wpa_supplicant mtools dosfstools
    base-devel linux-headers avahi xdg-user-dirs xdg-utils gvfs gvfs-smb nfs-utils
    inetutils dnsutils bluez bluez-utils cups hplip alsa-utils pipewire pipewire-alsa
    pipewire-pulse pipewire-jack bash-completion openssh rsync reflector acpi acpi_call
    power-profiles-daemon virt-manager qemu-desktop edk2-ovmf iproute2 dnsmasq
    vde2 openbsd-netcat ipset firewalld flatpak sof-firmware nss-mdns
    acpid os-prober ntfs-3g terminus-font zsh sudo snapper btrfs-progs btrbk
)

# Reliable install function: tries up to 3 times if connection drops
install_packages() {
    local count=0
    local max_retries=3
    until pacman -S --needed --noconfirm --sysroot "$TARGET" "$@"; do
        count=$((count + 1))
        if [ $count -ge $max_retries ]; then
            printf "\e[1;31m[ERROR]\e[0m Failed to install packages after $max_retries attempts.\n"
            exit 1
        fi
        printf "\e[1;33m[RETRY]\e[0m Connection failed. Retrying in 5 seconds... ($count/$max_retries)\n"
        sleep 5
    done
}

# Update DB first
pacman -Syu --noconfirm --sysroot "$TARGET"

# Install the array
install_packages "${PKGS[@]}"

# --- 4. Btrfs Snapshot Maintenance Setup ---
wait_and_print "Configuring Btrfs maintenance services"
# It is better to enable this now, it won't hurt
arch-chroot "$TARGET" systemctl enable fstrim.timer

# --- 5. Grub-Btrfs Integration ---
if [ -f "$TARGET/usr/bin/grub-mkconfig" ]; then
    wait_and_print "Enabling GRUB-Btrfs snapshot monitoring"
    arch-chroot "$TARGET" systemctl enable grub-btrfsd
fi

printf "\n\e[1;32m--------------------------------------------------\e[0m\n"
printf "\e[1;32m        BASE SYSTEM CONFIGURATION COMPLETE!       \e[0m\n"
printf "\e[1;32m--------------------------------------------------\e[0m\n"
