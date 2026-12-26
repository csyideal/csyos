#!/bin/bash
# csyos komutlarinin dogru alt komuta gittigini sahte sudo ve ajan ile sinar.
set -euo pipefail
c=$(cd "$(dirname "$0")/../ajan" && pwd)/csyos; t=$(mktemp -d /tmp/csyos-test.XXXXXX); trap 'rm -rf "${t:?}"' EXIT
printf '#!/bin/bash\necho "sudo $*"\n' > "$t/sudo"; printf '#!/bin/bash\necho "ajan $*"\n' > "$t/ajan"; chmod +x "$t/sudo" "$t/ajan"
export PATH="$t:$PATH"
bak() { local b=$1; shift; [ "$(bash "$c" "$@")" = "$b" ] || { echo "KALDI: $*"; exit 1; }; echo "gecti: $*"; }
bak "sudo geri son" undo
bak "sudo geri liste" list
bak "sudo geri kaydet a1" save a1
bak "sudo geri don a1" restore a1
bak "sudo geri sil a1" delete a1
bak "ajan durum" status
bak "ajan durdur a1" stop a1
bak "ajan acik web -- python3 -m http.server" keep web -- python3 -m http.server
bak "ajan gunluk web" logs web
for y in "" "undo x" "save" "keep web ls" "bilinmeyen"; do if bash "$c" $y 2>/dev/null; then echo "KALDI: '$y' kabul edildi"; exit 1; fi; done; echo "gecti: hatali kullanim reddedildi"
