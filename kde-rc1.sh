#!/bin/bash

# --- 0. Configuration ---
TARGET="/mnt"

# Safety Check: Ensure the drive is mounted
if [ ! -d "$TARGET/etc" ]; then
    printf "\e[1;31m[!] Error:\e[0m $TARGET is not a valid Arch mount. Mount your root partition first!\n"
    exit 1
fi

status_msg() {
    printf "\n\e[1;36m>> [ISO-PROCESS]\e[0m %s...\n" "$1"
    sleep 1
}

# --- 1. Identify the User on the TARGET ---
status_msg "Identifying primary system user on $TARGET"
# We check the /etc/passwd file INSIDE the mounted partition
TARGET_USER=$(awk -F: -v prefix="$TARGET" '$3 >= 1000 && $3 != 65534 {print $1}' "$TARGET/etc/passwd" | head -n 1)
USER_HOME="$TARGET/home/$TARGET_USER"

if [ -z "$TARGET_USER" ]; then
    printf "\e[1;31m[!] Error:\e[0m No human user found on $TARGET. Create one first!\n"
    exit 1
fi

printf "\e[1;32m[OK]\e[0m Target User: %s\n" "$TARGET_USER"

# --- 2. Graphics, Desktop & Core Apps ---
status_msg "Installing Plasma Desktop and Apps to $TARGET"
# --sysroot redirects the installation to the mounted disk
pacman -S --noconfirm --sysroot "$TARGET" \
    xorg xorg-xinit kio-extras kio-fuse plasma-desktop ffmpegthumbs \
    dolphin-plugins konsole sddm firefox vlc docker docker-compose \
    jdk21-openjdk go ark kwrite p7zip unrar xz libreoffice-still dolphin kio zsh

# --- 3. Wine & Gaming (Multilib) ---
status_msg "Deploying Wine and Gaming dependencies"
pacman -S --noconfirm --sysroot "$TARGET" \
    wine steam lutris gamemode innoextract lib32-giflib lib32-gnutls \
    lib32-v4l-utils lib32-libpulse alsa-plugins lib32-alsa-plugins \
    lib32-alsa-lib lib32-libxcomposite lib32-libxinerama lib32-opencl-icd-loader \
    lib32-gst-plugins-base-libs lib32-sdl2 libgphoto2 sane samba dosbox

# --- 4. Fonts & Themes ---
status_msg "Installing system fonts and themes"
pacman -S --noconfirm --sysroot "$TARGET" \
    papirus-icon-theme archlinux-wallpaper noto-fonts-emoji \
    noto-fonts-extra ttf-fira-code ttf-jetbrains-mono

# --- 5. Konsole Profile Automation ---
status_msg "Customizing Konsole profile for $TARGET_USER"
KONSOLE_DIR="$USER_HOME/.local/share/konsole"

# Create directories and files directly on the mounted path
mkdir -p "$KONSOLE_DIR"
cat <<EOF > "$KONSOLE_DIR/Arch.profile"
[General]
Name=Arch
Parent=FALLBACK/

[Appearance]
Font=MesloLGS NF,12,-1,5,50,0,0,0,0,0
ColorScheme=BreezeDark
EOF

mkdir -p "$USER_HOME/.config"
echo -e "[Desktop Entry]\nDefaultProfile=Arch.profile" > "$USER_HOME/.config/konsolerc"

# Fix permissions on the target home (using IDs since the ISO doesn't know the user)
status_msg "Finalizing file permissions"
chown -R 1000:1000 "$USER_HOME"

# --- 6. Services & Shell (via Chroot) ---
status_msg "Configuring services and shell"
# These commands must run "inside" the system to see the correct environment
arch-chroot "$TARGET" bash -c "
    systemctl enable sddm
    systemctl enable docker
    usermod -aG docker $TARGET_USER
    chsh -s /bin/zsh $TARGET_USER
"

printf "\n\e[1;32m--------------------------------------------------\e[0m\n"
printf "\e[1;32m       KDE PLASMA SETUP ON DISK COMPLETE!         \e[0m\n"
printf "\e[1;32m--------------------------------------------------\e[0m\n"
