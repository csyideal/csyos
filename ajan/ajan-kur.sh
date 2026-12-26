#!/bin/bash
# Adim 2: test VM'sinin icinde `ajan` kullanicisiyla calisir (sudo ile degil).
set -euo pipefail
dur() { echo "ajan-kur: $*" >&2; exit 1; }
burasi=$(cd "$(dirname "$0")" && pwd)
[ "$(id -un)" = ajan ] || dur "ajan kullanicisiyla calistir, sudo yazma"
[ -e /etc/ajan-os-deney ] || dur "burasi ajan-os VM'si degil"
sudo -n true || dur "parolasiz sudo calismiyor"
for f in /etc/claude-code/managed-settings.json /etc/codex/hooks.json; do
  if [ -e "$f" ] && ! grep -q 'geri oto' "$f"; then dur "$f zaten var, uzerine yazmiyorum"; fi
done

echo "== geri guncelleniyor, kurulum oncesi kayit aliniyor"
sudo install -m 755 "$burasi/../tohum/geri" /usr/local/sbin/geri
sudo geri kaydet "ajan-oncesi-$(date +%Y%m%d-%H%M%S)"

echo "== temel araclar"
sudo apt-get update -q
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q \
  build-essential curl git gh jq ripgrep tmux unzip python3-pip python3-venv nodejs npm

echo "== Claude Code (resmi kurucu)"
curl -fsSL https://claude.ai/install.sh -o /tmp/claude-kur.sh && bash /tmp/claude-kur.sh
echo "== Codex (resmi kurucu)"
curl -fsSL https://chatgpt.com/codex/install.sh -o /tmp/codex-kur.sh && CODEX_NON_INTERACTIVE=1 sh /tmp/codex-kur.sh

mkdir -p "$HOME/projeler"
export PATH="$HOME/.local/bin:$PATH"
echo "== kontrol"
s=0
for k in claude codex git node npm rg jq gh; do
  if v=$("$k" --version 2>/dev/null | head -n1); then echo "GECTI  $k  $v"; else echo "KALDI  $k"; s=1; fi
done
[ $s = 0 ] || dur "KALDI yazan satirlara bak"
bash "$burasi/guncelle.sh"
