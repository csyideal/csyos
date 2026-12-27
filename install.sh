#!/bin/bash
# Runs as root on a Proxmox server. Creates a NEW VM and leaves the others alone.
# Usage: [RAM=4096] [DISK=40] [KEYBOARD=us] [TIMEZONE=Etc/UTC] bash csyos.run KEY [VM_DISK_STORAGE]
#        bash csyos.run finish VM_ID     goes on after the terminal was closed
# KEY is your public SSH key: the file, or the text in quotes. PLAIN=1 installs plain Ubuntu Server, for comparison.
set -euo pipefail
die() { echo "install: $*" >&2; exit 1; }
isodir=${CSYOS_ISO_DIR:-/var/lib/vz/template/iso}; boot=${CSYOS_BOOT_DIR:-/var/lib/csyos-boot}
[ "$(id -u)" = 0 ] || die "run this as root"
for c in qm pvesh genisoimage openssl flock; do command -v $c >/dev/null || die "$c not found; is this the Proxmox server?"; done
pause() { sleep "${CSYOS_PAUSE:-10}"; }
inside() { qm guest exec "$id" -- "$@" 2>/dev/null; }   # prints JSON; the exit code is in it
address() { inside hostname -I | grep -oE '[0-9]+(\.[0-9]+){3}' | head -n1 || true; }

# The installer leaves a file with the identity of the VM that it made. `finish` changes no other VM.
ours() {
  config=$(qm config "$id") || die "there is no VM $id"
  local file; file=$(cat "$boot/$id/vm" 2>/dev/null || true); vm=${vm:-$file}
  [ -n "$vm" ] && [ "$file" = "$vm" ] && grep -qxF "$vm" <<<"$config" || die "VM $id is not waiting for a csyOS install"
}
waiting() { grep -qE "^ide3: [^ ]*iso/$seed(,|\$)" <<<"$config"; }   # the install ISOs are still in the VM
start() {
  local now; now=$(qm status "$id") || die "Proxmox does not tell the state of VM $id; run finish again"
  [ "$now" != "status: stopped" ] || qm start "$id"
  touch "$boot/$id/started"
}
finish() { # waits for the install, takes out the ISOs, starts the VM and waits for the agents
  id=$1; local config vm="" seed="csyos-seed-$1.iso" i ip=""
  [[ "$id" =~ ^[0-9]+$ ]] || die "give the number of the VM"
  ours
  if waiting; then
    [ -e "$boot/$id/started" ] || start   # stopped between creating the VM and starting it
    echo "Ubuntu is being installed on VM $id. This takes about 10 minutes."
    for ((i = 0; i < 360; i++)); do [ "$(qm status "$id")" != "status: stopped" ] || break; pause; done
    [ "$(qm status "$id")" = "status: stopped" ] || die "the install did not end in an hour; look at the console of VM $id"
    ours; waiting || die "somebody changed VM $id during the install; look at its hardware page"
    if grep -qF "args: -kernel $boot/$id/vmlinuz " <<<"$config"; then qm set "$id" --delete args >/dev/null; fi
    qm set "$id" --delete ide2,ide3 >/dev/null
  fi
  ours
  rm -f "${isodir:?}/${seed:?}"                         # it holds a hash of the password
  rm -f "${boot:?}/${id:?}/vmlinuz" "${boot:?}/${id:?}/initrd"
  [ "$(qm status "$id")" != "status: stopped" ] || qm start "$id"
  for ((i = 0; i < 60; i++)); do ip=$(address); [ -z "$ip" ] || break; pause; done
  [ -n "$ip" ] || die "VM $id runs, but it did not tell its address; look at its console"
  if grep -q '^name: csyos' <<<"$config"; then
    echo "Ubuntu is ready at $ip. Now it installs the agents and tests itself, about 15 minutes more."
    for ((i = 0; i < 360; i++)); do
      if inside test -e /usr/local/lib/csyos/VERSION | grep -qE '"exitcode" *: *0'; then break; fi
      if inside systemctl is-failed csyos-setup | grep -qE '"exitcode" *: *0'; then die "installing the agents failed; see: ssh agent@$ip journalctl -u csyos-setup"; fi
      pause
    done
    [ $i -lt 360 ] || die "still not ready; see: ssh agent@$ip journalctl -u csyos-setup"
  fi
  ours; rm -f "${boot:?}/${id:?}/vm" "${boot:?}/${id:?}/started"; rmdir "${boot:?}/${id:?}" 2>/dev/null || true
  echo; echo "Ready. Connect from your computer:  ssh agent@$ip"
}
if [ "${1:-}" = finish ]; then finish "${2:-}"; exit; fi

here=$(cd "$(dirname "$0")" && pwd)
key=${1:-}; storage=${2:-local-lvm}
ram=${RAM:-4096}; size=${DISK:-40}; keyboard=${KEYBOARD:-us}; timezone=${TIMEZONE:-Etc/UTC}
name=csyos; template_file=user-data.template
if [ "${PLAIN:-0}" = 1 ]; then name=plain-ubuntu; template_file=plain-user-data.template; fi
[[ "$ram" =~ ^[0-9]+$ && "$size" =~ ^[0-9]+$ ]] || die "RAM (MB) and DISK (GB) must be numbers"
[[ "$keyboard" =~ ^[a-z]+$ ]] || die "KEYBOARD must be a layout code such as us, de or tr"
[[ "$timezone" =~ ^[A-Za-z0-9_+/-]+$ ]] || die "TIMEZONE must look like Europe/Istanbul"
iso=ubuntu-26.04.1-live-server-amd64.iso
iso_sum=cc8a95cde20f6ced61a322420de00f10cc3c90ced545daa46cb9c1a117f1d927
[ -n "$key" ] || die "give your public SSH key: bash csyos.run KEY.pub"
if [ -f "$key" ]; then key=$(head -n1 "$key"); fi
key=$(tr -d '"\r' <<<"$key")
grep -qE '^(ssh-|ecdsa-|sk-)[^ ]+ [A-Za-z0-9+/=]+' <<<"$key" || die "this is not a public SSH key"
pvesm status --storage "$storage" >/dev/null || die "storage $storage not found"

read -rsp "New password for the VM console: " p1; echo
read -rsp "Again: " p2; echo
[ -n "$p1" ] && [ "$p1" = "$p2" ] || die "the passwords are empty or different"
hash=$(printf '%s' "$p1" | openssl passwd -6 -stdin)

# One install at a time downloads Ubuntu, picks a number and creates its VM; the files below carry that number.
mkdir -p "$boot"; exec 9>"$boot/lock"
flock -n 9 || { echo "Another csyOS install is creating its VM. Waiting for it."; flock -w 7200 9 || die "it did not end in two hours"; }
if [ ! -f "$isodir/$iso" ]; then
  echo "Downloading Ubuntu Server (2.9 GB)"
  mkdir -p "$isodir"
  curl -fL -C - --retry 3 -o "$isodir/$iso.part" "https://releases.ubuntu.com/26.04/$iso"
  if ! echo "$iso_sum  $isodir/$iso.part" | sha256sum -c --quiet -; then rm -f "${isodir:?}/${iso:?}.part"; die "the Ubuntu download is damaged; run this again"; fi
  mv "$isodir/$iso.part" "$isodir/$iso"
else
  echo "Checking the Ubuntu ISO that is already here"
  echo "$iso_sum  $isodir/$iso" | sha256sum -c --quiet - || die "$isodir/$iso is not the official file; move it away and run this again"
fi

id=$(pvesh get /cluster/nextid | tr -d '"')
work=$(mktemp -d /tmp/csyos.XXXXXX); trap 'rm -rf "${work:?}"' EXIT
rm -f "${boot:?}/${id:?}/vm" "${boot:?}/${id:?}/started"   # left by a VM that was deleted
mkdir "$work/seed"
cp "$here"/seed/{preflight.sh,btrfs-layout.sh,csyos-snap,csyos-selftest} "$work/seed/"
mkdir "$work/seed/csyos"; cp -R "$here/VERSION" "$here/agent" "$here/seed" "$work/seed/csyos/"
template=$(cat "$here/seed/$template_file")
template=${template//@PASSWORD_HASH@/"$hash"}
template=${template//@SSH_KEY@/"$key"}
template=${template//@KEYBOARD@/"$keyboard"}
template=${template//@TIMEZONE@/"$timezone"}
printf '%s\n' "$template" > "$work/seed/user-data"
echo "instance-id: csyos-$id" > "$work/seed/meta-data"
seed="csyos-seed-$id.iso"
(umask 077; genisoimage -quiet -V CIDATA -J -r -o "$isodir/$seed" "$work/seed")

# Start the installer directly from its kernel. With "autoinstall" there it does not ask for a "yes".
args=()
mkdir -p "$work/iso" "$boot/$id"
if mount -o loop,ro "$isodir/$iso" "$work/iso"; then
  if cp "$work/iso/casper/vmlinuz" "$work/iso/casper/initrd" "$boot/$id/"; then args=(--args "-kernel $boot/$id/vmlinuz -initrd $boot/$id/initrd -append autoinstall"); fi
  umount "$work/iso"
fi
[ ${#args[@]} -gt 0 ] || echo "Open the console of VM $id in Proxmox and type yes when the installer asks."

# The identity is on the disk before the VM exists, so that finish knows the VM even if this stops right after.
uuid=${CSYOS_UUID:-$(cat /proc/sys/kernel/random/uuid)}; echo "smbios1: uuid=$uuid" > "$boot/$id/vm"
# cpulimit 2: at most the work of two cores, so that a small server stays cool.
qm create "$id" --name "$name" --ostype l26 --memory "$ram" --cores 4 --cpulimit 2 --cpu host \
  --scsihw virtio-scsi-single --scsi0 "$storage:$size" --net0 virtio,bridge=vmbr0 --agent 1 \
  --smbios1 "uuid=$uuid" --ide2 "local:iso/$iso,media=cdrom" --ide3 "local:iso/$seed,media=cdrom" --boot 'order=scsi0;ide2' ${args[@]+"${args[@]}"}
flock -u 9; exec 9>&-
start
echo "If this terminal closes, the install goes on. Then run: bash csyos.run finish $id"
finish "$id"
