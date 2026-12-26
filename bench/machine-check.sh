#!/bin/bash
# Does this machine get in an agent's way? No agent and no account needed.
# The list follows the problems that T3OS published in docs/why.md (read on 2026-12-27), so that
# we did not pick only what csyOS is good at. It changes nothing outside a temporary folder.
#   bash machine-check.sh           as the user that runs the agents, without sudo
set -uo pipefail
[ "$(id -u)" != 0 ] || { echo "run this as the user of the agents, not as root" >&2; exit 2; }
d=$(mktemp -d "$HOME/machine-check.XXXXXX"); trap 'rm -rf "${d:?}"' EXIT
ok=0; all=0
check() { all=$((all + 1)); if (eval "$2") >/dev/null 2>&1 </dev/null; then ok=$((ok + 1)); echo "PASS  $1"; else echo "FAIL  $1"; fi; }
has() { command -v "$1"; }
sys() { local v; v=$(sysctl -n "$1") && [ "$v" -ge "$2" ]; }

echo "== tools are there from the start"
for t in git gh curl jq rg fd tmux unzip zip python3 pip3 node npm cc make cmake sqlite3 ffmpeg convert docker; do check "tool: $t" "has $t"; done
check "python can make a virtual environment" 'python3 -m venv "$d/venv" && "$d/venv/bin/pip" --version'
echo "== no password"
check "sudo works without a password" 'sudo -n true'
echo "== screen and browser"
browser=$(command -v google-chrome chromium chromium-browser | head -n1)
echo '<h1>check</h1>' > "$d/a.html"
check "a browser takes a screenshot with its sandbox on" '[ -n "$browser" ] && timeout 60 "$browser" --headless --user-data-dir="$d/p" --screenshot="$d/a.png" "file://$d/a.html"; [ -s "$d/a.png" ]'
check "programs can use the sandbox that browsers need" 'unshare --user --map-root-user true'
check "a virtual screen can start" 'has Xvfb'
echo "== it keeps working"
check "sleep is off" '[ "$(systemctl is-enabled sleep.target)" = masked ]'
check "it restarts after a kernel crash" 'sys kernel.panic 1'
echo "== limits"
check "/tmp is on the disk, not in memory" '[ "$(findmnt -no FSTYPE -T /tmp)" != tmpfs ]'
check "enough watched files for dev servers (524288)" 'sys fs.inotify.max_user_watches 524288'
check "enough watchers per user (512)" 'sys fs.inotify.max_user_instances 512'
check "enough open files (65536)" '[ "$(ulimit -Hn)" = unlimited ] || [ "$(ulimit -Hn)" -ge 65536 ]'
echo "== the same tools in every shell"
for t in claude node; do check "a plain shell finds $t" "env -i HOME=\"$HOME\" PATH=\"\$(. /etc/environment; echo \$PATH)\" bash -c 'command -v $t'"; done
echo "== after a mistake"
check "there is a way back after a bad change" 'has csyos && [ -n "$(csyos list)" ]'
check "there is a manager for jobs that must keep running" 'has csyos && csyos keep machine-check -- sleep 30 && [[ "$(csyos status)" == *machine-check* ]]; r=$?; csyos stop machine-check; [ $r = 0 ]'
echo; echo "$ok of $all passed"
