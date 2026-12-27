#!/bin/bash
# Checks with a fake sudo and csyos-session that each csyos command calls the right tool.
set -euo pipefail
c=$(cd "$(dirname "$0")/../agent" && pwd)/csyos; t=$(mktemp -d /tmp/csyos-test.XXXXXX); trap 'rm -rf "${t:?}"' EXIT
printf '#!/bin/bash\necho "sudo $*"\n' > "$t/sudo"; printf '#!/bin/bash\necho "session $*"\n' > "$t/csyos-session"; chmod +x "$t/sudo" "$t/csyos-session"
export PATH="$t:$PATH"
want() { local b=$1; shift; [ "$(bash "$c" "$@")" = "$b" ] || { echo "FAIL: $*"; exit 1; }; echo "pass: $*"; }
want "sudo csyos-snap undo" undo
want "sudo csyos-snap list" list
want "sudo csyos-snap save a1" save a1
want "sudo csyos-snap restore a1" restore a1
want "sudo csyos-snap delete a1" delete a1
want "session status" status
want "session stop a1" stop a1
want "session keep web -- python3 -m http.server" keep web -- python3 -m http.server
want "session logs web" logs web
for y in "" "undo x" "save" "keep web ls" "unknown"; do if bash "$c" $y 2>/dev/null; then echo "FAIL: '$y' was accepted"; exit 1; fi; done; echo "pass: wrong usage is refused"
for y in help -h --help; do bash "$c" $y | grep -q "csyos undo" || { echo "FAIL: $y"; exit 1; }; done; echo "pass: help ends without an error"
export CSYOS_VERSION_FILE="$t/VERSION"; unset CSYOS_SESSION; echo 0.2.0 > "$t/VERSION"; mkdir "$t/web"
want "0.2.0" version
printf '#!/bin/bash\nif [ "${1:-}" = --version ]; then echo 0.10.0; else echo installed; fi\n' > "$t/web/csyos.run"
export CSYOS_URL="file://$t/web"
want "csyOS 0.2.0 -> 0.10.0
installed" update
echo 0.10.0 > "$t/VERSION"; want "csyOS 0.10.0 is the newest version." update
want "csyOS 0.10.0 -> 0.10.0
installed" update "$t/web/csyos.run"
if CSYOS_SESSION=x bash "$c" update 2>/dev/null; then echo "FAIL: an agent could update"; exit 1; fi; echo "pass: update is refused inside an agent session"
printf '#!/bin/bash\nexit 1\n' > "$t/gh"; chmod +x "$t/gh"
if CSYOS_URL="file://$t/none" bash "$c" update 2>/dev/null; then echo "FAIL: a failed download"; exit 1; fi; echo "pass: a failed download is reported"
