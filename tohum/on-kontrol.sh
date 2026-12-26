#!/bin/bash
# Kurulum baslamadan once: VM mi, disk bos mu?
set -eu
systemd-detect-virt --vm --quiet || { echo "DUR: burasi sanal makine degil."; exit 1; }
[ ! -d /sys/firmware/efi ] || { echo "DUR: bu deney SeaBIOS ister, VM UEFI ile acilmis."; exit 1; }
diskler=$(lsblk -dnpo NAME,TYPE | awk '$2=="disk"{print $1}')
[ "$(printf '%s\n' "$diskler" | grep -c .)" = 1 ] || { echo "DUR: tam bir disk olmali."; exit 1; }
if [ -n "$(wipefs -n "$diskler")" ]; then echo "DUR: $diskler bos degil."; exit 1; fi
