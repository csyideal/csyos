#!/bin/bash
# Splits the installed system into the subvolumes @ and @home, and installs GRUB from inside @.
set -euo pipefail
src=$(cd "$(dirname "$0")" && pwd)
part=$(findmnt -nro SOURCE /target); part=${part%%\[*}
disk=/dev/$(lsblk -nro PKNAME "$part" | head -n1)
uuid=$(blkid -s UUID -o value "$part")
top=/mnt/top; new=/mnt/new
mkdir -p "$top" "$new"
mount -o subvolid=5 "$part" "$top"

btrfs subvolume snapshot "$top" "$top/@"
btrfs subvolume create "$top/@home"
btrfs subvolume create "$top/@snapshots"
# The old copy of /home inside @ is harmless: @home is mounted over it.
cp -a --reflink=auto "$top/@/home/." "$top/@home/"

{
  awk '$1 ~ /^#/ || ($2 != "/" && $2 != "/home")' "$top/@/etc/fstab"
  echo "UUID=$uuid / btrfs defaults,subvol=@ 0 0"
  echo "UUID=$uuid /home btrfs defaults,subvol=@home 0 0"
} > "$top/@/etc/fstab.new"
mv "$top/@/etc/fstab.new" "$top/@/etc/fstab"

# The agent has full control. That is what this machine is for.
echo 'agent ALL=(ALL) NOPASSWD:ALL' > "$top/@/etc/sudoers.d/90-agent"
chmod 440 "$top/@/etc/sudoers.d/90-agent"
install -m 755 "$src/csyos-snap" "$top/@/usr/local/sbin/csyos-snap"
install -m 755 "$src/csyos-selftest" "$top/@/usr/local/sbin/csyos-selftest"
touch "$top/@/etc/csyos-vm"
bash "$src/csyos/agent/first-boot.sh" "$top/@"

mount -o subvol=@ "$part" "$new"
mount -o subvol=@home "$part" "$new/home"
for d in dev proc sys run; do mount --rbind "/$d" "$new/$d"; mount --make-rslave "$new/$d"; done
chroot "$new" visudo -c
chroot "$new" grub-install --target=i386-pc "$disk"
chroot "$new" update-grub
grep -q 'subvol=@' "$new/boot/grub/grub.cfg" || { echo "ERROR: GRUB does not start from @"; exit 1; }
sync
