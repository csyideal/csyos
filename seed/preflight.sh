#!/bin/bash
# Before the install starts: is this a VM, and is the disk empty?
set -eu
systemd-detect-virt --vm --quiet || { echo "STOP: this is not a virtual machine."; exit 1; }
[ ! -d /sys/firmware/efi ] || { echo "STOP: csyOS needs SeaBIOS, but this VM started with UEFI."; exit 1; }
disks=$(lsblk -dnpo NAME,TYPE | awk '$2=="disk"{print $1}')
[ "$(printf '%s\n' "$disks" | grep -c .)" = 1 ] || { echo "STOP: there must be exactly one disk."; exit 1; }
old=$(wipefs -n "$disks") || { echo "STOP: cannot read $disks."; exit 1; }
if [ -n "$old" ]; then echo "STOP: $disks is not empty."; exit 1; fi
