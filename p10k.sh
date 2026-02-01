#!/bin/bash

TARGET="/mnt"
# Find the first real user on the target system
TARGET_USER=$(awk -F: -v prefix="$TARGET" '$3 >= 1000 && $3 != 65534 {print $1}' "$TARGET/etc/passwd" | head -n 1)

if [ -z "$TARGET_USER" ]; then
    echo "Error: No target user found on $TARGET."
    exit 1
fi

status_msg() {
    printf "\n\e[1;36m>> [ISO-ZSH-SETUP]\e[0m %s...\n" "$1"
}

# --- 1. Prerequisites ---
status_msg "Ensuring git and zsh are installed on target"
pacman -S --needed --noconfirm --sysroot "$TARGET" git zsh curl

# --- 2. Run Oh My Zsh Setup inside Chroot ---
status_msg "Installing Oh My Zsh and Plugins for $TARGET_USER"

# We execute the entire block as the TARGET_USER to ensure file ownership is correct
arch-chroot "$TARGET" /usr/bin/sudo -u "$TARGET_USER" bash -c '
    # Define paths inside the chroot
    USER_HOME=$(eval echo "~$USER")
    ZSH_CUSTOM="$USER_HOME/.oh-my-zsh/custom"

    # Install Oh My Zsh (Unattended)
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended

    # Clone Plugins & Theme
    echo "Cloning Zsh extensions..."
    git clone --depth 1 https://github.com/zsh-users/zsh-autosuggestions.git "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
    git clone --depth 1 https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
    git clone --depth 1 https://github.com/zdharma-continuum/fast-syntax-highlighting.git "$ZSH_CUSTOM/plugins/fast-syntax-highlighting"
    git clone --depth 1 https://github.com/marlonrichert/zsh-autocomplete.git "$ZSH_CUSTOM/plugins/zsh-autocomplete"
    git clone --depth 1 https://github.com/romkatv/powerlevel10k.git "$ZSH_CUSTOM/themes/powerlevel10k"

    # Update .zshrc Theme
    sed -i "s/^ZSH_THEME=\"robbyrussell\"/ZSH_THEME=\"powerlevel10k\/powerlevel10k\"/" "$USER_HOME/.zshrc"

    # Update .zshrc Plugins
    sed -i "s/plugins=(git)/plugins=(git zsh-autosuggestions zsh-syntax-highlighting fast-syntax-highlighting zsh-autocomplete)/" "$USER_HOME/.zshrc"

    # Add P10K source line
    echo "[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh" >> "$USER_HOME/.zshrc"
'

status_msg "Zsh configuration complete for $TARGET_USER on $TARGET!"
