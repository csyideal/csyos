#!/bin/bash
# Kurulan sistemi @ ve @home alt birimlerine ayirir, GRUB'u @ icinden kurar.
set -euo pipefail
kaynak=$(cd "$(dirname "$0")" && pwd)
bolum=$(findmnt -nro SOURCE /target); bolum=${bolum%%\[*}
disk=/dev/$(lsblk -nro PKNAME "$bolum" | head -n1)
uuid=$(blkid -s UUID -o value "$bolum")
ust=/mnt/ust; yeni=/mnt/yeni
mkdir -p "$ust" "$yeni"
mount -o subvolid=5 "$bolum" "$ust"

btrfs subvolume snapshot "$ust" "$ust/@"
btrfs subvolume create "$ust/@home"
btrfs subvolume create "$ust/@anlar"
# @ icindeki eski /home kopyasi zararsizdir: ustune @home baglanir.
cp -a --reflink=auto "$ust/@/home/." "$ust/@home/"

{
  awk '$1 ~ /^#/ || ($2 != "/" && $2 != "/home")' "$ust/@/etc/fstab"
  echo "UUID=$uuid / btrfs defaults,subvol=@ 0 0"
  echo "UUID=$uuid /home btrfs defaults,subvol=@home 0 0"
} > "$ust/@/etc/fstab.yeni"
mv "$ust/@/etc/fstab.yeni" "$ust/@/etc/fstab"

# Ajan tam yetkili: makine zaten ajanlar icin.
echo 'ajan ALL=(ALL) NOPASSWD:ALL' > "$ust/@/etc/sudoers.d/90-ajan"
chmod 440 "$ust/@/etc/sudoers.d/90-ajan"
install -m 755 "$kaynak/geri" "$ust/@/usr/local/sbin/geri"
install -m 755 "$kaynak/deney" "$ust/@/usr/local/sbin/deney"
touch "$ust/@/etc/ajan-os-deney"

mount -o subvol=@ "$bolum" "$yeni"
mount -o subvol=@home "$bolum" "$yeni/home"
for d in dev proc sys run; do mount --rbind "/$d" "$yeni/$d"; mount --make-rslave "$yeni/$d"; done
chroot "$yeni" visudo -c
chroot "$yeni" grub-install --target=i386-pc "$disk"
chroot "$yeni" update-grub
grep -q 'subvol=@' "$yeni/boot/grub/grub.cfg" || { echo "HATA: GRUB @ ile acilmiyor"; exit 1; }
sync
