#!/bin/bash
# Tests the logic of csyos-snap with a fake btrfs (cp). Not a test of real Btrfs or of booting.
set -euo pipefail
g=$(cd "$(dirname "$0")/../seed" && pwd)/csyos-snap; t=$(mktemp -d /tmp/snap-test.XXXXXX); trap 'rm -rf "${t:?}"' EXIT
mkdir -p "$t/bin" "$t/u/@" "$t/u/@snapshots" "$t/u/@home" "$t/trash"
cat > "$t/bin/btrfs" <<'S'
#!/bin/bash
[ -z "${BTRFS_FAIL:-}" ] || exit 1
case "$2" in snapshot) shift 2; [ "$1" != -r ] || shift; cp -R "$1" "$2";; delete) mv "$3" "$TRASH/";; esac
S
chmod +x "$t/bin/btrfs"; export PATH="$t/bin:$PATH" TRASH="$t/trash"
r() { bash "$g" --root "$t/u" "$@"; }
ok() { echo "pass: $1"; }
echo good > "$t/u/@/s"; echo old > "$t/u/@home/p"
r save clean >/dev/null
echo broken > "$t/u/@/s"; echo new > "$t/u/@home/p"
if BTRFS_FAIL=1 r restore clean 2>/dev/null; then exit 1; fi
[ "$(cat "$t/u/@/s")" = broken ]; ok "a failed copy leaves the system alone"
r restore clean >/dev/null
[ "$(cat "$t/u/@/s")" = good ]; ok "the system went back"
[ "$(cat "$t/u/@home/p")" = new ]; ok "the project stayed"
[ "$(cat "$t"/u/@broken-*/s)" = broken ]; ok "the broken system is kept"
if r save clean 2>/dev/null; then exit 1; fi; ok "a used name is refused"
if r save auto-20990101-000000 2>/dev/null; then exit 1; fi; ok "a name for automatic snapshots is refused"
if r delete ../@home 2>/dev/null; then exit 1; fi; [ -d "$t/u/@home" ]; ok "a bad name is refused"
if r restore none 2>/dev/null; then exit 1; fi; ok "a missing snapshot is refused"
r delete clean >/dev/null; [ -z "$(r list)" ]; ok "delete"
# --- automatic snapshots ---
count() { r list | grep -c '^auto-' || true; }
r save manual >/dev/null
for i in $(seq 10 29); do mkdir "$t/u/@snapshots/auto-202001$i-000000"; done
mkdir "$t/u/@snapshots/auto-mine"
c=$(r auto); [ -z "$c" ]; ok "auto prints nothing"
[ "$(r list | grep -cE '^auto-[0-9]')" = 20 ]; ok "the newest 20 automatic snapshots stay"
[ ! -e "$t/u/@snapshots/auto-20200110-000000" ]; [ -e "$t/u/@snapshots/auto-20200111-000000" ]; ok "only the oldest one is deleted"
[ -d "$t/u/@snapshots/manual" ] && [ -d "$t/u/@snapshots/auto-mine" ]; ok "snapshots made by hand stay"
n=$(count); sleep 1; r auto; [ "$(count)" = "$n" ]; [ -e "$t/u/@snapshots/auto-20200111-000000" ]; ok "no second snapshot within the interval"
CSYOS_AUTO_INTERVAL=0 r auto; [ ! -e "$t/u/@snapshots/auto-20200111-000000" ]; ok "a new snapshot after the interval"
if BTRFS_FAIL=1 CSYOS_AUTO_INTERVAL=0 bash -c 'sleep 1; bash "$0" --root "$1" auto' "$g" "$t/u" 2>/dev/null; then exit 1; fi; ok "a failed snapshot gives an error"
# --- request notes and undo ---
command -v timeout >/dev/null || { printf '#!/bin/bash\nshift; exec "$@"\n' > "$t/bin/timeout"; chmod +x "$t/bin/timeout"; }
sleep 1; echo healthy > "$t/u/@/s"
printf '%s' '{"prompt":"remove the\ngit package"}' | CSYOS_AUTO_INTERVAL=0 bash "$g" --root "$t/u" auto --prompt
l=$(r list); grep -q "remove the git package" <<<"$l"; ok "the list shows the request"
printf '%s' '{"prompt":"second job"}' | CSYOS_AUTO_INTERVAL=99 bash "$g" --root "$t/u" auto --prompt
l=$(r list); grep -q "remove the git package + second job" <<<"$l"; ok "a close request joins the same note"
sleep 1; printf 'bad json' | CSYOS_AUTO_INTERVAL=0 bash "$g" --root "$t/u" auto --prompt; ok "bad input does not stop the snapshot"
l=$(r list); sleep 1; o=$(printf '%s' '{"prompt":"test"}' | CSYOS_SNAP_TEST=1 CSYOS_AUTO_INTERVAL=0 bash "$g" --root "$t/u" auto --prompt)
[[ "$o" == auto-*test ]] && [ "$(r list)" = "$l" ]; ok "the test of an update leaves no snapshot"
echo damaged > "$t/u/@/s"; r undo >/dev/null
[ "$(cat "$t/u/@/s")" = healthy ]; ok "undo went back to the newest snapshot"
