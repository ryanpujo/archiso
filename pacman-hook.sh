# Inside arch-chroot $TARGET
mkdir -p /etc/pacman.d/hooks
cat <<EOF > /etc/pacman.d/hooks/90-snapper.hook
[Trigger]
Operation = Install
Operation = Upgrade
Operation = Remove
Type = Package
Target = *

[Action]
Description = Creating Snapper snapshot before package transaction...
When = PreTransaction
Exec = /usr/bin/snapper create --type pre --print-number --description "Before Pacman transaction" --userdata "important=yes"
EOF
