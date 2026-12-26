#!/bin/bash
# Sistem dosyalarini yeniler ve gercek VM'de sinar. `ajan` kullanicisiyla, sudo'suz.
set -euo pipefail
dur() { echo "guncelle: $*" >&2; exit 1; }
burasi=$(cd "$(dirname "$0")" && pwd)
[ "$(id -un)" = ajan ] || dur "ajan kullanicisiyla calistir, sudo yazma"
[ -e /etc/ajan-os-deney ] || dur "burasi ajan-os VM'si degil"
[ -z "${AJAN_OTURUM:-}" ] || dur "ajanin icinden degil, kendi terminalinden calistir"

sudo install -m 755 "$burasi/../tohum/geri" /usr/local/sbin/geri
command -v jq >/dev/null || dur "jq yok; once ajan-kur.sh"
sudo geri kaydet "guncelleme-oncesi-$(date +%Y%m%d-%H%M%S)"

# Hazir tarayici: ilk olcumde ajan dakikalarca snap ile Chromium kurdu.
if ! command -v google-chrome >/dev/null; then
  deb=$(mktemp -d)/chrome.deb
  curl -fsSL https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb -o "$deb"
  chmod 755 "$(dirname "$deb")"
  sudo apt-get update -q
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q "$deb"
fi

sudo install -d -m 755 /etc/claude-code /etc/codex /etc/systemd/user /usr/local/lib/ajan-os/bin
sudo install -m 755 "$burasi/ajan" /usr/local/bin/ajan
sudo install -m 755 "$burasi/csyos" /usr/local/bin/csyos
for k in claude codex; do sudo install -m 755 "$burasi/sarici" "/usr/local/lib/ajan-os/bin/$k"; done
sudo install -m 644 "$burasi/etc/claude-managed-settings.json" /etc/claude-code/managed-settings.json
sudo install -m 644 "$burasi/etc/codex-hooks.json" /etc/codex/hooks.json
sudo install -m 644 "$burasi/etc/AJAN.md" /etc/claude-code/CLAUDE.md
# tmux'ta fare tekerlegi ok tusu yazmasin, gecmisi kaydirsin.
[ -e /etc/tmux.conf ] || printf 'set -g mouse on\nset -g history-limit 50000\n' | sudo tee /etc/tmux.conf >/dev/null
[ -e /etc/ajan-os.conf ] || sudo install -m 644 "$burasi/etc/ajan-os.conf" /etc/ajan-os.conf
# Toplam: cekirdeklerin yarisi, en az bir cekirdek.
toplam=$(( $(nproc) * 50 )); [ $toplam -ge 100 ] || toplam=100
sed "s/@TOPLAM_CPU@/$toplam%/" "$burasi/etc/ajan.slice" | sudo tee /etc/systemd/user/ajan.slice >/dev/null
# Eski ajan notunu yenile; kullanicinin kendi yazdigina dokunma.
mkdir -p "$HOME/.codex"
if [ ! -e "$HOME/.codex/AGENTS.md" ] || head -n1 "$HOME/.codex/AGENTS.md" | grep -q '^# Bu makine ajanlar içindir$'; then
  cp "$burasi/etc/AJAN.md" "$HOME/.codex/AGENTS.md"
fi

# claude ve codex yazinca sinirli surum calissin (hem giris hem tmux kabuklarinda).
satir='[ ! -d /usr/local/lib/ajan-os/bin ] || PATH="/usr/local/lib/ajan-os/bin:$PATH" # ajan-os'
grep -qF '# ajan-os' "$HOME/.profile" 2>/dev/null || printf '%s\n' "$satir" >> "$HOME/.profile"
if ! grep -qF '# ajan-os' "$HOME/.bashrc" 2>/dev/null; then
  yeni=$(mktemp); { printf '%s\n' "$satir"; cat "$HOME/.bashrc" 2>/dev/null || true; } > "$yeni"
  cat "$yeni" > "$HOME/.bashrc"
fi
sudo loginctl enable-linger ajan   # SSH kapansa da acik isler surer
systemctl --user daemon-reload

echo "== sinama"
s=0
sina() { if eval "$2"; then echo "GECTI  $1"; else echo "KALDI  $1"; s=1; fi; }
ajan calistir sinama -- bash -c 'setsid sleep 98761 & sudo -n setsid sleep 98762 & sleep 1' 2>/dev/null || true
sleep 1
sina "arkada kalan surec kapandi" '! pgrep -f "sleep 9876[1]" >/dev/null'
sina "sudo ile acilan surec kapandi" '! pgrep -f "sleep 9876[2]" >/dev/null'
k=0; ajan calistir sinama -- bash -c 'exit 7' || k=$?
sina "cikis kodu korunuyor" '[ $k = 7 ]'
ajan acik sinama -- bash -c 'while :; do :; done' >/dev/null; sleep 2
durum=$(ajan durum); echo "$durum"
yuzde=$(awk '$1=="sinama"{sub("%","",$3); print $3}' <<<"$durum")
sina "CPU siniri tutuyor (bir cekirdek)" '[ -n "$yuzde" ] && [ "$yuzde" -ge 20 ] && [ "$yuzde" -le 115 ]'
ajan durdur sinama >/dev/null
sina "acik is durduruldu" '! systemctl --user is-active -q ajan-acik-sinama.service'
k=0; ajan calistir sinama -- python3 -c 'b=bytearray(int(open("/proc/meminfo").readline().split()[1])*1024*6//10); [b.__setitem__(i,1) for i in range(0,len(b),4096)]' >/dev/null 2>&1 || k=$?
sina "RAM siniri asan is durduruldu" '[ $k != 0 ]'
sleep 11; echo '{"prompt":"kurulum sinamasi"}' | sudo geri oto --istek
kayitlar=$(sudo geri liste)
sina "kayitta istek metni var" 'grep -q "kurulum sinamasi" <<<"$kayitlar"'
sayfa=$(mktemp -d); echo '<h1>ajan</h1>' > "$sayfa/a.html"
timeout 60 google-chrome --headless --window-size=800,600 --screenshot="$sayfa/a.png" "file://$sayfa/a.html" >/dev/null 2>&1 || true
sina "tarayici ekran goruntusu aliyor" '[ -s "$sayfa/a.png" ]'
[ $s = 0 ] || dur "KALDI yazan satirlara bak"
sudo geri kaydet "adim3-hazir-$(date +%Y%m%d-%H%M%S)"
echo "Bitti. SSH'dan cikip yeniden gir."
