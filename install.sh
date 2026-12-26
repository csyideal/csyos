#!/bin/bash
# Runs as root on a Proxmox server. Creates a NEW VM and leaves the others alone.
# Usage: [PLAIN=1] [RAM=4096] [DISK=40] [KEYBOARD=us] [TIMEZONE=Etc/UTC] bash install.sh KEY.pub [VM_DISK_STORAGE]
# PLAIN=1 installs plain Ubuntu Server, for comparison.
set -euo pipefail
die() { echo "install: $*" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
key=${1:-}; storage=${2:-local-lvm}
ram=${RAM:-4096}; size=${DISK:-40}; keyboard=${KEYBOARD:-us}; timezone=${TIMEZONE:-Etc/UTC}
name=csyos; template_file=user-data.template
if [ "${PLAIN:-0}" = 1 ]; then name=plain-ubuntu; template_file=plain-user-data.template; fi
[[ "$ram" =~ ^[0-9]+$ && "$size" =~ ^[0-9]+$ ]] || die "RAM (MB) and DISK (GB) must be numbers"
[[ "$keyboard" =~ ^[a-z]+$ ]] || die "KEYBOARD must be a layout code such as us, de or tr"
[[ "$timezone" =~ ^[A-Za-z0-9_+/-]+$ ]] || die "TIMEZONE must look like Europe/Istanbul"
iso=ubuntu-26.04.1-live-server-amd64.iso; isodir=/var/lib/vz/template/iso
[ "$(id -u)" = 0 ] || die "run this as root"
for c in qm pvesh genisoimage openssl; do command -v $c >/dev/null || die "$c not found; is this the Proxmox server?"; done
[ -f "$key" ] || die "give the path of your public SSH key"
grep -qE '^(ssh-|ecdsa-|sk-)' "$key" || die "$key is not a public key"
[ -f "$isodir/$iso" ] || die "$isodir/$iso not found; download it in the Proxmox panel first"
pvesm status --storage "$storage" >/dev/null || die "storage $storage not found"

read -rsp "New password for the VM console: " p1; echo
read -rsp "Again: " p2; echo
[ -n "$p1" ] && [ "$p1" = "$p2" ] || die "the passwords are empty or different"
hash=$(printf '%s' "$p1" | openssl passwd -6 -stdin)

id=$(pvesh get /cluster/nextid | tr -d '"')
work=$(mktemp -d /tmp/csyos.XXXXXX); trap 'rm -rf "${work:?}"' EXIT
cp "$here"/seed/{preflight.sh,btrfs-layout.sh,csyos-snap,csyos-selftest} "$work/"
template=$(cat "$here/seed/$template_file")
template=${template//@PASSWORD_HASH@/"$hash"}
template=${template//@SSH_KEY@/"$(head -n1 "$key" | tr -d '"\r')"}
template=${template//@KEYBOARD@/"$keyboard"}
template=${template//@TIMEZONE@/"$timezone"}
printf '%s\n' "$template" > "$work/user-data"
echo "instance-id: csyos-$id" > "$work/meta-data"
seed="csyos-seed-$id.iso"
(umask 077; genisoimage -quiet -V CIDATA -J -r -o "$isodir/$seed" "$work")

# cpulimit 2: at most the work of two cores, so that a small server stays cool.
qm create "$id" --name "$name" --ostype l26 --memory "$ram" --cores 4 --cpulimit 2 --cpu host \
  --scsihw virtio-scsi-single --scsi0 "$storage:$size" --net0 virtio,bridge=vmbr0 --agent 1 \
  --ide2 "local:iso/$iso,media=cdrom" --ide3 "local:iso/$seed,media=cdrom" --boot 'order=scsi0;ide2'
qm start "$id"
cat <<S
VM $id is running. If the installer asks for confirmation in the Proxmox console, type "yes"
(it erases only the disk of this VM). The VM turns off when it is done. Then run:
  qm set $id --delete ide2,ide3
  qm start $id
Last, delete $seed in the Proxmox panel (local, ISO Images). It holds a hash of the password.
S
