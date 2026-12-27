#!/bin/bash
# Runs inside the csyOS VM as the user `agent` (not with sudo). Installs the tools and the agents.
set -euo pipefail
die() { echo "install-agents: $*" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
[ "$(id -un)" = agent ] || die "run this as the user agent, without sudo"
[ -e /etc/csyos-vm ] || die "this is not a csyOS VM"
sudo -n true || die "sudo without a password does not work"
for f in /etc/claude-code/managed-settings.json /etc/codex/hooks.json; do
  if [ -e "$f" ] && ! grep -q 'csyos-snap auto' "$f"; then die "$f already exists, not overwriting it"; fi
done

echo "== snapshot before the install"
sudo install -m 755 "$here/../seed/csyos-snap" /usr/local/sbin/csyos-snap
sudo csyos-snap save "before-agents-$(date +%Y%m%d-%H%M%S)"

echo "== tools"
sudo apt-get -o DPkg::Lock::Timeout=600 update -q
sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y -q \
  build-essential curl git gh jq ripgrep tmux unzip python3-pip python3-venv nodejs npm

echo "== Claude Code (official installer)"
curl -fsSL https://claude.ai/install.sh -o /tmp/claude-install.sh && bash /tmp/claude-install.sh
echo "== Codex (official installer)"
curl -fsSL https://chatgpt.com/codex/install.sh -o /tmp/codex-install.sh && CODEX_NON_INTERACTIVE=1 sh /tmp/codex-install.sh

mkdir -p "$HOME/projects"
export PATH="$HOME/.local/bin:$PATH"
echo "== check"
s=0
for k in claude codex git node npm rg jq gh; do
  if v=$("$k" --version 2>/dev/null | head -n1); then echo "PASS  $k  $v"; else echo "FAIL  $k"; s=1; fi
done
[ $s = 0 ] || die "look at the lines with FAIL"
bash "$here/update.sh"
