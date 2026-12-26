#!/bin/bash
# Proxmox sunucusunda root olarak calisir: YENI bir VM acar, var olanlara dokunmaz.
# Kullanim: [DUZ=1] [RAM=4096] [DISK=40] bash kur.sh ANAHTAR.pub [VM_DISK_DEPOSU]
# DUZ=1: karsilastirma icin duz Ubuntu Server kurar.
set -euo pipefail
dur() { echo "kur: $*" >&2; exit 1; }
burasi=$(cd "$(dirname "$0")" && pwd)
anahtar=${1:-}; depo=${2:-local-lvm}
ram=${RAM:-4096}; boyut=${DISK:-40}; vmad=ajan-os-deney; sablon_dosya=user-data.sablon
if [ "${DUZ:-0}" = 1 ]; then vmad=duz-ubuntu-deney; sablon_dosya=duz-user-data.sablon; fi
[[ "$ram" =~ ^[0-9]+$ && "$boyut" =~ ^[0-9]+$ ]] || dur "RAM (MB) ve DISK (GB) sayi olmali"
iso=ubuntu-26.04.1-live-server-amd64.iso; isoyol=/var/lib/vz/template/iso
[ "$(id -u)" = 0 ] || dur "root ile calistir"
for k in qm pvesh genisoimage openssl; do command -v $k >/dev/null || dur "$k yok; Proxmox sunucusunda misin?"; done
[ -f "$anahtar" ] || dur "SSH acik anahtar dosyasini ver"
grep -qE '^(ssh-|ecdsa-|sk-)' "$anahtar" || dur "$anahtar acik anahtar degil"
[ -f "$isoyol/$iso" ] || dur "$isoyol/$iso yok; once Proxmox panelinden indir"
pvesm status --storage "$depo" >/dev/null || dur "$depo deposu yok"

read -rsp "VM konsolu icin yeni parola: " p1; echo
read -rsp "Tekrar: " p2; echo
[ -n "$p1" ] && [ "$p1" = "$p2" ] || dur "parolalar bos ya da farkli"
ozet=$(printf '%s' "$p1" | openssl passwd -6 -stdin)

id=$(pvesh get /cluster/nextid | tr -d '"')
gecici=$(mktemp -d /tmp/ajan-os.XXXXXX); trap 'rm -rf "${gecici:?}"' EXIT
cp "$burasi"/tohum/{on-kontrol.sh,btrfs-duzen.sh,geri,deney} "$gecici/"
sablon=$(cat "$burasi/tohum/$sablon_dosya")
sablon=${sablon//@PAROLA_OZETI@/"$ozet"}
sablon=${sablon//@SSH_ANAHTARI@/"$(head -n1 "$anahtar" | tr -d '"\r')"}
printf '%s\n' "$sablon" > "$gecici/user-data"
echo "instance-id: ajan-os-$id" > "$gecici/meta-data"
tohum="ajan-os-tohum-$id.iso"
(umask 077; genisoimage -quiet -V CIDATA -J -r -o "$isoyol/$tohum" "$gecici")

# cpulimit 2: isinmaya karsi en cok iki cekirdeklik islemci.
qm create "$id" --name "$vmad" --ostype l26 --memory "$ram" --cores 4 --cpulimit 2 --cpu host \
  --scsihw virtio-scsi-single --scsi0 "$depo:$boyut" --net0 virtio,bridge=vmbr0 --agent 1 \
  --ide2 "local:iso/$iso,media=cdrom" --ide3 "local:iso/$tohum,media=cdrom" --boot 'order=scsi0;ide2'
qm start "$id"
cat <<S
VM $id acildi. Proxmox konsolunda kurulum onay sorarsa "yes" yaz (yalniz bu VM'nin diskini siler).
Bitince VM kapanir. Sonra:
  qm set $id --delete ide2,ide3
  qm start $id
En son $tohum dosyasini Proxmox panelinden (local, ISO Images) sil: icinde parola ozeti var.
S
