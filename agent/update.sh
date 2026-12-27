#!/bin/bash
# Renews the csyOS files and tests them on the real VM. As the user `agent`, without sudo.
set -euo pipefail
die() { echo "update: $*" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
[ "$(id -un)" = agent ] || die "run this as the user agent, without sudo"
[ -e /etc/csyos-vm ] || die "this is not a csyOS VM"
[ -z "${CSYOS_SESSION:-}" ] || die "run this in your own terminal, not from inside an agent"

export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}

sudo install -m 755 "$here/../seed/csyos-snap" "$here/../seed/csyos-selftest" /usr/local/sbin/
command -v jq >/dev/null || die "jq is missing; run install-agents.sh first"
before="before-update-$(date +%Y%m%d-%H%M%S)"; sudo csyos-snap save "$before"
trap '[ $? = 0 ] || echo "The update did not finish. To go back: csyos restore $before && sudo reboot" >&2' EXIT

# A browser that is ready: in the first benchmark the agent spent minutes installing one.
if ! command -v google-chrome >/dev/null; then
  deb=$(mktemp -d)/chrome.deb
  curl -fsSL https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb -o "$deb"
  chmod 755 "$(dirname "$deb")"
  sudo apt-get -o DPkg::Lock::Timeout=600 update -q
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y -q "$deb"
fi

# Things that stop agents on a normal server. bench/machine-check.sh tests them.
missing=()
for p in fd-find zip cmake sqlite3 ffmpeg xvfb; do dpkg -s "$p" >/dev/null 2>&1 || missing+=("$p"); done
if [ ${#missing[@]} -gt 0 ]; then
  sudo apt-get -o DPkg::Lock::Timeout=600 update -q
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y -q "${missing[@]}"
fi
[ -e /usr/local/bin/fd ] || sudo ln -s /usr/bin/fdfind /usr/local/bin/fd # Ubuntu calls it fdfind
sudo install -m 644 "$here/etc/90-csyos.conf" /etc/sysctl.d/90-csyos.conf
sudo sysctl -q -p /etc/sysctl.d/90-csyos.conf
sudo systemctl -q mask sleep.target suspend.target hibernate.target hybrid-sleep.target
sudo systemctl -q mask tmp.mount # from the next start on, /tmp is on the disk and not in memory

sudo install -d -m 755 /etc/claude-code /etc/codex /etc/systemd/user /usr/local/lib/csyos/bin
sudo install -m 755 "$here/csyos-session" /usr/local/bin/csyos-session
sudo install -m 755 "$here/csyos" /usr/local/bin/csyos
for k in claude codex; do sudo install -m 755 "$here/wrapper" "/usr/local/lib/csyos/bin/$k"; sudo ln -sfn "/usr/local/lib/csyos/bin/$k" "/usr/local/bin/$k"; done # the link is for plain shells
sudo install -m 644 "$here/etc/claude-managed-settings.json" /etc/claude-code/managed-settings.json
sudo install -m 644 "$here/etc/codex-hooks.json" /etc/codex/hooks.json
sudo install -m 644 "$here/etc/MACHINE.md" /etc/claude-code/CLAUDE.md
# In tmux the mouse wheel scrolls back instead of typing arrow keys.
[ -e /etc/tmux.conf ] || printf 'set -g mouse on\nset -g history-limit 50000\n' | sudo tee /etc/tmux.conf >/dev/null
[ -e /etc/csyos.conf ] || sudo install -m 644 "$here/etc/csyos.conf" /etc/csyos.conf
# All agents together: half of the cores, at least one.
total=$(( $(nproc) * 50 )); [ $total -ge 100 ] || total=100
sed "s/@TOTAL_CPU@/$total%/" "$here/etc/csyos.slice" | sudo tee /etc/systemd/user/csyos.slice >/dev/null
# Renew our own note for Codex; leave a note that the user wrote.
mkdir -p "$HOME/.codex"
if [ ! -e "$HOME/.codex/AGENTS.md" ] || head -n1 "$HOME/.codex/AGENTS.md" | grep -q '^# This machine is for agents$'; then
  cp "$here/etc/MACHINE.md" "$HOME/.codex/AGENTS.md"
fi

# Typing claude or codex starts the limited version (in login shells and in tmux).
line='[ ! -d /usr/local/lib/csyos/bin ] || PATH="/usr/local/lib/csyos/bin:$PATH" # csyos'
grep -qF '# csyos' "$HOME/.profile" 2>/dev/null || printf '%s\n' "$line" >> "$HOME/.profile"
if ! grep -qF '# csyos' "$HOME/.bashrc" 2>/dev/null; then
  new=$(mktemp); { printf '%s\n' "$line"; cat "$HOME/.bashrc" 2>/dev/null || true; } > "$new"
  cat "$new" > "$HOME/.bashrc"
fi
sudo loginctl enable-linger agent   # kept jobs go on after SSH closes
systemctl --user daemon-reload

echo "== tests"
s=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; s=1; fi; }
csyos-session run check -- bash -c 'setsid sleep 98761 & sudo -n setsid sleep 98762 & sleep 1' 2>/dev/null || true
sleep 1
check "a leftover process is stopped" '! pgrep -f "sleep 9876[1]" >/dev/null'
check "a leftover process started with sudo is stopped" '! pgrep -f "sleep 9876[2]" >/dev/null'
k=0; csyos-session run check -- bash -c 'exit 7' || k=$?
check "the exit code is kept" '[ $k = 7 ]'
bare=$(env -i HOME="$HOME" PATH=/usr/local/bin:/usr/bin:/bin csyos-session run check -- cat /proc/self/cgroup 2>/dev/null || true)
check "a bare shell gets the limits too" '[[ "$bare" == *csyos.slice* ]]'
csyos keep check -- bash -c 'while :; do :; done' >/dev/null; sleep 2
status=$(csyos status); echo "$status"
percent=$(awk '$1=="check"{sub("%","",$3); print $3}' <<<"$status")
check "the CPU limit holds (one core)" '[ -n "$percent" ] && [ "$percent" -ge 20 ] && [ "$percent" -le 115 ]'
csyos stop check >/dev/null
check "a kept job stops" '! systemctl --user is-active -q csyos-keep-check.service'
k=0; csyos-session run check -- python3 -c 'b=bytearray(int(open("/proc/meminfo").readline().split()[1])*1024*6//10); [b.__setitem__(i,1) for i in range(0,len(b),4096)]' >/dev/null 2>&1 || k=$?
check "a job over the RAM limit is stopped" '[ $k != 0 ]'
sleep 11; echo '{"prompt":"install check"}' | sudo csyos-snap auto --prompt
snapshots=$(csyos list)
check "a snapshot shows its request" 'grep -q "install check" <<<"$snapshots"'
page=$(mktemp -d); echo '<h1>agent</h1>' > "$page/a.html"
timeout 60 google-chrome --headless --window-size=800,600 --screenshot="$page/a.png" "file://$page/a.html" >/dev/null 2>&1 || true
check "the browser takes a screenshot" '[ -s "$page/a.png" ]'
[ $s = 0 ] || die "look at the lines with FAIL"
sudo install -m 644 "$here/../VERSION" /usr/local/lib/csyos/VERSION # last: it means that all tests passed
sudo csyos-snap save "ready-$(date +%Y%m%d-%H%M%S)"
echo "csyOS $(cat "$here/../VERSION") is ready. Leave SSH and connect again."
