#!/bin/bash
# geri mantigini sahte btrfs (cp) ile sinar. Gercek Btrfs ya da acilis sinamasi degildir.
set -euo pipefail
g=$(cd "$(dirname "$0")/../tohum" && pwd)/geri; t=$(mktemp -d /tmp/geri-test.XXXXXX); trap 'rm -rf "${t:?}"' EXIT
mkdir -p "$t/bin" "$t/u/@" "$t/u/@anlar" "$t/u/@home" "$t/cop"
cat > "$t/bin/btrfs" <<'S'
#!/bin/bash
[ -z "${BTRFS_BOZ:-}" ] || exit 1
case "$2" in snapshot) shift 2; [ "$1" != -r ] || shift; cp -R "$1" "$2";; delete) mv "$3" "$COP/";; esac
S
chmod +x "$t/bin/btrfs"; export PATH="$t/bin:$PATH" COP="$t/cop"
r() { bash "$g" --ust "$t/u" "$@"; }
ok() { echo "gecti: $1"; }
echo iyi > "$t/u/@/s"; echo eski > "$t/u/@home/p"
r kaydet temiz >/dev/null
echo bozuk > "$t/u/@/s"; echo yeni > "$t/u/@home/p"
if BTRFS_BOZ=1 r don temiz 2>/dev/null; then exit 1; fi
[ "$(cat "$t/u/@/s")" = bozuk ]; ok "kopya hatasinda sisteme dokunulmadi"
r don temiz >/dev/null
[ "$(cat "$t/u/@/s")" = iyi ]; ok "sistem geri dondu"
[ "$(cat "$t/u/@home/p")" = yeni ]; ok "proje korundu"
[ "$(cat "$t"/u/@bozuk-*/s)" = bozuk ]; ok "bozuk sistem saklandi"
if r kaydet temiz 2>/dev/null; then exit 1; fi; ok "ayni ad reddedildi"
if r sil ../@home 2>/dev/null; then exit 1; fi; [ -d "$t/u/@home" ]; ok "kotu ad reddedildi"
if r don yok 2>/dev/null; then exit 1; fi; ok "olmayan kayit reddedildi"
r sil temiz >/dev/null; [ -z "$(r liste)" ]; ok "silme"
# --- otomatik kayit ---
sayi() { r liste | grep -c '^oto-' || true; }
r kaydet elle >/dev/null
for i in $(seq 10 29); do mkdir "$t/u/@anlar/oto-202001$i-000000"; done
mkdir "$t/u/@anlar/oto-benim"
c=$(r oto); [ -z "$c" ]; ok "oto cikti yazmiyor"
[ "$(r liste | grep -cE '^oto-[0-9]')" = 20 ]; ok "en yeni 20 otomatik kayit kaldi"
[ ! -e "$t/u/@anlar/oto-20200110-000000" ]; [ -e "$t/u/@anlar/oto-20200111-000000" ]; ok "yalniz en eskisi silindi"
[ -d "$t/u/@anlar/elle" ] && [ -d "$t/u/@anlar/oto-benim" ]; ok "elle alinan kayitlar duruyor"
n=$(sayi); sleep 1; r oto; [ "$(sayi)" = "$n" ]; [ -e "$t/u/@anlar/oto-20200111-000000" ]; ok "aralik dolmadan ikinci kayit yok"
GERI_OTO_ARALIK=0 r oto; [ ! -e "$t/u/@anlar/oto-20200111-000000" ]; ok "sure dolunca yeni kayit var"
if BTRFS_BOZ=1 GERI_OTO_ARALIK=0 bash -c 'sleep 1; bash "$0" --ust "$1" oto' "$g" "$t/u" 2>/dev/null; then exit 1; fi; ok "kayit alinamazsa hata veriyor"
# --- istek notu ve geri son ---
command -v timeout >/dev/null || { printf '#!/bin/bash\nshift; exec "$@"\n' > "$t/bin/timeout"; chmod +x "$t/bin/timeout"; }
sleep 1; echo saglam > "$t/u/@/s"
printf '%s' '{"prompt":"git paketini\nkaldir"}' | GERI_OTO_ARALIK=0 bash "$g" --ust "$t/u" oto --istek
l=$(r liste); grep -q "git paketini kaldir" <<<"$l"; ok "istek metni listede"
printf '%s' '{"prompt":"ikinci is"}' | GERI_OTO_ARALIK=99 bash "$g" --ust "$t/u" oto --istek
l=$(r liste); grep -q "git paketini kaldir + ikinci is" <<<"$l"; ok "yakin istek ayni kayda yazildi"
sleep 1; printf 'bozuk json' | GERI_OTO_ARALIK=0 bash "$g" --ust "$t/u" oto --istek; ok "bozuk girdi kaydi engellemiyor"
echo bozuldu > "$t/u/@/s"; r son >/dev/null
[ "$(cat "$t/u/@/s")" = saglam ]; ok "geri son en yeni kayda dondu"
