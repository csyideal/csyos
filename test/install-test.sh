#!/bin/bash
# Runs install.sh against a fake Proxmox server and checks what it creates, detaches and removes.
set -euo pipefail
r=$(cd "$(dirname "$0")/.." && pwd); t=$(mktemp -d /tmp/csyos-test.XXXXXX); trap 'rm -rf "${t:?}"' EXIT
mkdir "$t/bin" "$t/iso" "$t/boot"; export T=$t CSYOS_ISO_DIR=$t/iso CSYOS_BOOT_DIR=$t/boot CSYOS_PAUSE=0 CSYOS_UUID=ours PATH="$t/bin:$PATH"
fake() { printf '#!/bin/bash\n%s\n' "$2" > "$t/bin/$1"; chmod +x "$t/bin/$1"; }
fake id 'echo 0'; fake pvesh 'echo "\"120\""'; fake pvesm 'exit 0'; fake openssl 'cat >/dev/null; echo HASH'; fake umount 'exit 0'; fake flock 'exit 0'; fake sha256sum 'cat >/dev/null; exit ${BADISO:-0}'
fake genisoimage 'while [ $# -gt 1 ]; do [ "$1" != -o ] || out=$2; shift; done; cp -R "$1" "$T/seed-copy"; echo iso > "$out"'
fake mount 'mkdir -p "${@: -1}/casper"; echo k > "${@: -1}/casper/vmlinuz"; echo i > "${@: -1}/casper/initrd"'
fake qm 'echo "qm $*" >> "$T/log"
case "$1" in
  create) printf "name: %s\nide3: local:iso/csyos-seed-120.iso,media=cdrom\nargs: -kernel $T/boot/120/vmlinuz -initrd x\nsmbios1: uuid=ours\n" "$4" > "$T/config" ;;
  set) case "$*" in *ide3*) grep -v "^ide3" "$T/config" > "$T/c2"; mv "$T/c2" "$T/config" ;; esac ;;
  start) echo 1 > "$T/n" ;;
  config) [ "$2" = 120 ] && cat "$T/config" ;;
  status) n=$(cat "$T/n" 2>/dev/null || echo 9); echo $((n+1)) > "$T/n"; [ $n -lt 3 ] && echo "status: running" || echo "status: stopped" ;;
  guest) case "$*" in *hostname*) echo "{\"out-data\" : \"10.0.0.7 \\n\"}" ;; *"test -e"*) echo "{\"exitcode\" : ${READY:-0}}" ;; *is-failed*) echo "{\"exitcode\" : ${BROKEN:-1}}" ;; esac ;;
esac'
ok() { echo "pass: $1"; }; bad() { echo "FAIL: $1"; cat "$t/log" 2>/dev/null; exit 1; }
echo ubuntu > "$t/iso/ubuntu-26.04.1-live-server-amd64.iso"
key='ssh-ed25519 AAAAC3Nz me@example'
go() { printf 'pw\npw\n' | bash "$r/install.sh" "$@" > "$t/out" 2>&1; }

if go "no-key-file"; then bad "a wrong key is refused"; fi; [ ! -e "$t/log" ] || bad "a wrong key creates nothing"; ok "a wrong key is refused before anything is created"
go "$key" || { cat "$t/out"; bad "install"; }
grep -q 'ssh agent@10.0.0.7' "$t/out" || bad "the address is shown"; ok "one command goes on until the agents are ready"
grep -q "append autoinstall" "$t/log" || bad "autoinstall"; ok "the installer does not ask for a yes"
order=$(grep -nE 'qm (create|start|set 120 --delete (args|ide2,ide3))' "$t/log" | sed 's/^[0-9]*://' | awk '{print $2 $5}' | tr '\n' ' ')
[ "$order" = "createcsyos start setargs setide2,ide3 start " ] || bad "order: $order"; ok "the ISOs are taken out before the second start"
[ ! -e "$t/iso/csyos-seed-120.iso" ] && [ ! -e "$t/boot/120" ] || bad "leftovers"; [ -e "$t/iso/ubuntu-26.04.1-live-server-amd64.iso" ] || bad "Ubuntu ISO"; ok "the password file is removed, the Ubuntu ISO stays"
grep -qF "$key" "$t/seed-copy/user-data" && ! grep -q '@[A-Z_]*@' "$t/seed-copy/user-data" || bad "user-data"
for f in csyos/VERSION csyos/agent/first-boot.sh csyos/seed/csyos-snap btrfs-layout.sh; do [ -e "$t/seed-copy/$f" ] || bad "seed: $f"; done; ok "the VM gets the whole package"
mkdir -p "$t/boot/120"; echo 'smbios1: uuid=ours' > "$t/boot/120/vm"
printf 'description: uses csyos-seed-120.iso\nname: home-server\nide3: local:iso/csyos-seed-120.iso\nsmbios1: uuid=other\n' > "$t/config"; : > "$t/log"
if bash "$r/install.sh" finish 120 >/dev/null 2>&1; then bad "finish took another VM"; fi; ! grep -qE 'qm (set|start)' "$t/log" || bad "finish changed another VM"; ok "finish does not touch another VM"
rm -f "${t:?}/n"; mkdir -p "$t/root"; rm -rf "${t:?}/seed-copy"
if READY=1 BROKEN=0 go "$key"; then bad "a failed setup is hidden"; fi; grep -q "journalctl -u csyos-setup" "$t/out" || bad "no hint"; ok "a failed agent install is reported"
: > "$t/log"; bash "$r/install.sh" finish 120 > "$t/out" 2>&1 || { cat "$t/out"; bad "finish goes on"; }
grep -q 'ssh agent@10.0.0.7' "$t/out" && ! grep -q 'qm set' "$t/log" && [ ! -e "$t/boot/120" ] || bad "finish after the ISOs are out"; ok "finish also goes on while the agents are being installed"
mkdir -p "$t/boot/120"; echo 'smbios1: uuid=ours' > "$t/boot/120/vm"; rm -f "${t:?}/n"; : > "$t/log"
printf 'name: csyos\nide3: local:iso/csyos-seed-120.iso,media=cdrom\nsmbios1: uuid=ours\n' > "$t/config"
bash "$r/install.sh" finish 120 > "$t/out" 2>&1 || { cat "$t/out"; bad "finish starts it"; }
[ "$(grep -nE 'qm (start|set)' "$t/log" | head -n1 | sed 's/^[0-9]*://')" = "qm start 120" ] || bad "an install that never started"; ok "finish starts an install that never started, before it takes out the ISOs"
: > "$t/log"; if BADISO=1 go "$key"; then bad "a changed Ubuntu ISO is used"; fi; ! grep -q 'qm create' "$t/log" || bad "VM from a changed ISO"; ok "an Ubuntu ISO that is not the official file is refused"
printf '#!/bin/bash\nexit 0\n' > "$t/bin/systemd-detect-virt"; printf '#!/bin/bash\necho "/dev/sda disk"\n' > "$t/bin/lsblk"; printf '#!/bin/bash\nexit 1\n' > "$t/bin/wipefs"; chmod +x "$t"/bin/*
if bash "$r/seed/preflight.sh" >/dev/null; then bad "a disk that cannot be read"; fi; ok "a disk that cannot be read stops the install"
bash "$r/agent/first-boot.sh" "$t/root"
[ -x "$t/root/usr/local/lib/csyos/package/agent/install-agents.sh" ] && [ -L "$t/root/etc/systemd/system/multi-user.target.wants/csyos-setup.service" ] && [ -L "$t/root/etc/systemd/system/tmp.mount" ] || bad "first boot"; ok "the first start is prepared"
