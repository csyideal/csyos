#!/bin/bash
# Packs csyOS into one file: dist/csyos.run. It takes the files as they are in the Git index (git add).
set -euo pipefail
cd "$(dirname "$0")"
version=$(git show :VERSION); [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "build: VERSION must look like 1.2.3" >&2; exit 1; }
mkdir -p dist; t=$(mktemp -d); trap 'rm -rf "${t:?}"' EXIT
git archive --format=tar "$(git write-tree)" VERSION LICENSE install.sh agent seed | gzip -n > "$t/files"
sum=$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$t/files")
cat > "$t/head" <<S
#!/bin/bash
# csyOS $version. On a Proxmox server this creates a VM. On a csyOS VM it updates csyOS.
{ set -euo pipefail
if [ "\${1:-}" = --version ]; then echo "$version"; exit 0; fi
d=\$(mktemp -d /tmp/csyos.XXXXXX); trap 'rm -rf "\${d:?}"' EXIT
sed '1,/^#FILES\$/d' "\$0" > "\$d/files"
echo "$sum  \$d/files" | sha256sum -c --quiet - || { echo "csyos.run is damaged; download it again" >&2; exit 1; }
tar -xzf "\$d/files" -C "\$d"
if [ ! -e /etc/csyos-vm ]; then bash "\$d/install.sh" "\$@"
elif [ -e /etc/claude-code/managed-settings.json ]; then bash "\$d/agent/update.sh"
else bash "\$d/agent/install-agents.sh"; fi
exit 0; }
#FILES
S
cat "$t/head" "$t/files" > dist/csyos.run
echo "dist/csyos.run  $version  $(wc -c < dist/csyos.run | tr -d ' ') bytes"
