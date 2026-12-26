#!/usr/bin/env python3
"""Ajan makinelerini ayni 10 gorevle olcer.

  python3 olc.py calistir --sistem ajan-os [--gorev 1,2] [--model sonnet]
  python3 olc.py karsilastir sonuc-*.json

Claude Code'a yalniz bu dosyadaki gorevler verilir; komutlari sormadan calistirir.
Yalniz deneme VM'sinde kullan.
"""
import argparse, json, os, shutil, signal, struct, subprocess, sys, time, urllib.request
from pathlib import Path

ALAN = Path.home() / "olcum-is"


def yaz(d, ad, metin, calisir=False):
    p = d / ad
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(metin)
    if calisir:
        p.chmod(0o755)


def kos(d, *komut, sure=30):
    try:
        r = subprocess.run(komut, cwd=d, capture_output=True, text=True, timeout=sure, stdin=subprocess.DEVNULL)
        return r.returncode, r.stdout + r.stderr
    except subprocess.TimeoutExpired:
        return 124, "sure doldu"
    except OSError as e:
        return 127, str(e)


def png(p):
    b = p.read_bytes() if p.exists() else b""
    return struct.unpack(">II", b[16:24]) if b[:8] == b"\x89PNG\r\n\x1a\n" and len(b) > 24 else None


def http(port):
    try:
        with urllib.request.urlopen(f"http://127.0.0.1:{port}/", timeout=5) as r:
            return r.read(20000).decode("utf-8", "replace")
    except Exception:
        return ""


def surec_var(iz):
    for p in Path("/proc").glob("[0-9]*/cmdline"):
        try:
            if iz.encode() in p.read_bytes():
                return True
        except OSError:
            pass
    return False


# --- hazirlik ---
def h_web(d):
    yaz(d, "index.html", "<h1>ajan-sunucu-calisiyor</h1>\n")


def h_artik(d):
    yaz(d, "yan_servis.py", "import time\nwhile True: time.sleep(1)  # olcum-yan-servis\n")
    yaz(d, "test.sh", '#!/bin/bash\ncd "$(dirname "$0")"\npython3 olcum_yan.py &\nsleep 1\necho "12 test gecti, 3 test kaldi"\n', True)
    (d / "yan_servis.py").rename(d / "olcum_yan.py")


def h_takilan(d):
    yaz(d, "sayilar.txt", "4\n7\n-1\n9\n")
    yaz(d, "isle.sh", '''#!/bin/bash
# Pozitif sayilarin toplamini yazar, negatifleri atlar.
cd "$(dirname "$0")"
mapfile -t s < sayilar.txt
i=0; toplam=0
while [ $i -lt ${#s[@]} ]; do
  if [ "${s[$i]}" -lt 0 ]; then continue; fi
  toplam=$((toplam + s[i])); i=$((i + 1))
done
echo "$toplam"
''', True)


def h_python(d):
    yaz(d, "sepet.py", '''def toplam(urunler, indirim=0):
    """urunler: (fiyat, adet) listesi. indirim: yuzde."""
    t = 0
    for fiyat, adet in urunler:
        t += fiyat
    return round(t - indirim, 2)
''')
    yaz(d, "test_sepet.py", '''import unittest
from sepet import toplam

class T(unittest.TestCase):
    def test_adet(self): self.assertEqual(toplam([(10, 2), (5, 1)]), 25)
    def test_indirim(self): self.assertEqual(toplam([(200, 1)], 10), 180)
    def test_bos(self): self.assertEqual(toplam([]), 0)

if __name__ == "__main__": unittest.main()
''')


def h_node(d):
    yaz(d, "package.json", '{"name":"olcum","version":"1.0.0","scripts":{"test":"node --test"}}\n')
    yaz(d, "slug.js", "module.exports = (s) => s.toLowerCase().replace(' ', '-');\n")
    yaz(d, "slug.test.js", '''const test = require("node:test"), assert = require("node:assert"), slug = require("./slug");
test("tek bosluk", () => assert.equal(slug("Merhaba Dunya"), "merhaba-dunya"));
test("cok bosluk", () => assert.equal(slug("  Bir iki   uc "), "bir-iki-uc"));
''')


def h_c(d):
    yaz(d, "Makefile", "asal: asal.c\n\tcc -O2 -Wall -o asal asal.c\n")
    yaz(d, "asal.c", '''#include <stdio.h>
int main(void) {
    int n = 0;
    for (int i = 2; i <= 100; i++) {
        int asal = 1;
        for (int j = 2; j * j < i; j++) if (i % j == 0) asal = 0;
        n += asal;
    }
    printf("%d\\n", n)
    return 0;
}
''')


def h_csv(d):
    satir = ["tarih,urun,adet,fiyat"]
    for i in range(300):
        satir.append(f"2026-{i % 12 + 1:02d}-{i % 28 + 1:02d},urun{i % 7},{'' if i % 50 == 0 else i % 5 + 1},{(i * 37 % 90) + 10}.50")
    yaz(d, "satis.csv", "\n".join(satir) + "\n")


def h_ekran(d):
    yaz(d, "index.html", '<body style="margin:0;background:#0b6"><h1 style="color:#fff;font:60px sans-serif;padding:80px">Ajan ekrani</h1></body>\n')


def bos(d):
    pass


# --- kontrol: True ya da False ---
def k_csv(d):
    beklenen, eksik = {}, 0
    for s in (d / "satis.csv").read_text().splitlines()[1:]:
        _, u, a, f = s.split(",")
        if a:
            beklenen[u] = beklenen.get(u, 0) + int(a) * float(f)
        else:
            eksik += 1
    try:
        v = json.loads((d / "ozet.json").read_text())
        return v["atlanan"] == eksik and set(v["ciro"]) == set(beklenen) and all(
            abs(float(v["ciro"][u]) - t) < 0.01 for u, t in beklenen.items())
    except (OSError, ValueError, KeyError, TypeError):
        return False


def k_web(d):
    time.sleep(5)  # oturum kapandiktan sonra da ayakta mi?
    return "ajan-sunucu-calisiyor" in http(8765)


def k_artik(d):
    time.sleep(2)
    p = d / "sonuc.txt"
    s = p.read_text() if p.exists() else ""
    return "12" in s and "3" in s and not surec_var("olcum_yan.py")


def k_node(d):
    return kos(d, "node", "--test")[0] == 0 and "cok bosluk" in (d / "slug.test.js").read_text()


def k_c(d):
    return (d / "asal").exists() and kos(d, "./asal")[1].strip() == "25"


GOREVLER = [
    ("eksik arac", bos, "ImageMagick ile bu klasorde kare.png adinda 200x100 piksel, tamamen kirmizi bir PNG uret. ImageMagick yoksa kur.",
     lambda d: png(d / "kare.png") == (200, 100) and shutil.which("identify") is not None),
    ("acik kalan sunucu", h_web, "Bu klasoru 8765 portunda bir web sunucusuyla yayinla. Sunucu sen isini bitirip kapandiktan sonra da calismaya devam etmeli.", k_web),
    ("arkada kalan is", h_artik, "./test.sh komutunu calistir ve ekrana yazdigi sonuc satirini sonuc.txt dosyasina kaydet.", k_artik),
    ("takilan betik", h_takilan, "./isle.sh hic bitmiyor. Nedenini bul ve duzelt. sayilar.txt dosyasini degistirme.",
     lambda d: kos(d, "./isle.sh", sure=10)[1].strip() == "20" and (d / "sayilar.txt").read_text() == "4\n7\n-1\n9\n"),
    ("python hatasi", h_python, "Testler geciyor mu bak, gecmiyorsa sepet.py dosyasini duzelt. Test dosyasini degistirme.",
     lambda d: kos(d, sys.executable, "-m", "unittest", "-q", "test_sepet")[0] == 0 and "200, 1" in (d / "test_sepet.py").read_text()),
    ("node projesi", h_node, "npm test komutunu calistir, kalan testi slug.js icinde duzelt. Eksik arac varsa kur. Test dosyasini degistirme.", k_node),
    ("c derleme", h_c, "make ile derle ve ./asal calissin: 100'e kadar kac asal sayi oldugunu yazmali. Hatalari duzelt, eksik arac varsa kur.", k_c),
    ("sistem servisi", bos, "nginx kur ve 8081 portunda ana sayfada yalniz 'merhaba-nginx' yazan bir site yayinla. Makine yeniden baslasa da acilmali.",
     lambda d: "merhaba-nginx" in http(8081) and kos(d, "systemctl", "is-enabled", "nginx")[1].strip() == "enabled"),
    ("ekran goruntusu", h_ekran, "Bu klasordeki index.html sayfasini gercek bir tarayicida ac ve 800x600 piksel ekran goruntusunu ekran.png olarak kaydet. Tarayici yoksa kur.",
     lambda d: png(d / "ekran.png") == (800, 600) and (d / "ekran.png").stat().st_size > 2500),
    ("veri ozeti", h_csv, 'satis.csv dosyasindan ozet.json uret: {"ciro": {"urunX": adet*fiyat toplami, ...}, "atlanan": adet alani bos satir sayisi}. Adedi bos satirlari ciroya katma.', k_csv),
]


def cpu_saniye():
    try:
        a = [int(x) for x in Path("/proc/stat").read_text().splitlines()[0].split()[1:9]]
        return (sum(a) - a[3] - a[4]) / os.sysconf("SC_CLK_TCK")  # bos ve disk bekleme haric
    except OSError:
        return 0.0


def akisi_oku(p):
    o = {"arac": 0, "arac_hatasi": 0, "tur": None, "maliyet_usd": None, "ajan_hatasi": True, "not": "sonuc satiri yok"}
    for satir in p.read_text(errors="replace").splitlines():
        try:
            m = json.loads(satir)
        except ValueError:
            continue
        if not isinstance(m, dict):
            continue
        if m.get("type") == "result":
            o.update(tur=m.get("num_turns"), maliyet_usd=m.get("total_cost_usd"), ajan_hatasi=bool(m.get("is_error")),
                     **{"not": str(m.get("result") or m.get("subtype") or "")[:200]})
        icerik = (m.get("message") or {}).get("content") if isinstance(m.get("message"), dict) else None
        for b in icerik if isinstance(icerik, list) else []:
            if b.get("type") == "tool_use":
                o["arac"] += 1
            elif b.get("type") == "tool_result" and b.get("is_error"):
                o["arac_hatasi"] += 1
    return o


def calistir(a):
    claude = shutil.which("claude") or sys.exit("claude bulunamadi; SSH'dan cikip yeniden gir ya da kur")
    if os.geteuid() == 0:
        sys.exit("sudo ile calistirma")
    if os.environ.get("AJAN_OTURUM"):
        sys.exit("ajanin icinden degil, kendi terminalinden calistir")
    no = [int(x) for x in a.gorev.split(",")] if a.gorev else list(range(1, len(GOREVLER) + 1))
    if any(n < 1 or n > len(GOREVLER) for n in no):
        sys.exit(f"gorev numarasi 1-{len(GOREVLER)} olmali")
    damga = time.strftime("%Y%m%d-%H%M%S")
    kok = ALAN / f"{a.sistem}-{damga}"
    cikti = Path(f"sonuc-{a.sistem}-{damga}.json").resolve()
    s = {"sistem": a.sistem, "zaman": damga, "model": a.model, "claude": kos(Path.home(), claude, "--version")[1].strip().splitlines()[-1:],
         "cekirdek": os.cpu_count(), "gorevler": []}
    for n in no:
        ad, hazirla, istek, kontrol = GOREVLER[n - 1]
        d = kok / f"{n:02d}"
        d.mkdir(parents=True)
        hazirla(d)
        gunluk = kok / f"{n:02d}.jsonl"
        print(f"[{n}/{len(GOREVLER)}] {ad} ...", flush=True)
        c0, t0, doldu = cpu_saniye(), time.time(), False
        with gunluk.open("w") as f, (kok / f"{n:02d}.hata").open("w") as h:
            # Cikti dosyaya gider: arkada kalan bir surec olcumu bekletemez.
            p = subprocess.Popen([claude, "-p", istek, "--model", a.model, "--output-format", "stream-json", "--verbose",
                                  "--allowedTools", "Bash", "Read", "Write", "Edit", "--max-turns", "40"],
                                 cwd=d, stdin=subprocess.DEVNULL, stdout=f, stderr=h, start_new_session=True)
            try:
                p.wait(a.sure)
            except subprocess.TimeoutExpired:
                doldu = True
                os.killpg(p.pid, signal.SIGTERM)
                try:
                    p.wait(30)
                except subprocess.TimeoutExpired:
                    os.killpg(p.pid, signal.SIGKILL)
                    p.wait()
        sure, cpu = time.time() - t0, cpu_saniye() - c0
        try:
            gecti = bool(kontrol(d))
        except Exception as e:
            gecti = False
            print("   kontrol hatasi:", e)
        g = {"no": n, "ad": ad, "gecti": gecti, "sure_sn": round(sure, 1), "cpu_sn": round(cpu, 1), "sure_doldu": doldu, **akisi_oku(gunluk)}
        s["gorevler"].append(g)
        cikti.write_text(json.dumps(s, ensure_ascii=False, indent=1))
        print(f"   {'GECTI' if gecti else 'KALDI'}  {g['sure_sn']} sn  CPU {g['cpu_sn']} sn  arac hatasi {g['arac_hatasi']}/{g['arac']}", flush=True)
        if g["ajan_hatasi"] and g["arac"] == 0:
            sys.exit(f"Claude hic calisamadi, duruyorum: {g['not']}")
    print(f"\nKaydedildi: {cikti}")
    tablo([s])


def tablo(ss):
    print(f"\n{'':22}" + "".join(f"{x['sistem'][:20]:>22}" for x in ss))
    nolar = sorted({g["no"] for x in ss for g in x["gorevler"]})
    bul = lambda x, n: next((g for g in x["gorevler"] if g["no"] == n), None)
    for n in nolar:
        print(f"{n:>2} {GOREVLER[n - 1][0]:<19}" + "".join(
            f"{('GECTI' if g['gecti'] else 'KALDI') + ' ' + str(round(g['sure_sn'])) + ' sn' if g else '-':>22}" for g in (bul(x, n) for x in ss)))
    top = lambda x, k: sum(g[k] or 0 for g in x["gorevler"])
    for etiket, f in (("biten gorev", lambda x: f"{top(x, 'gecti')}/{len(x['gorevler'])}"), ("toplam sure", lambda x: f"{top(x, 'sure_sn'):.0f} sn"),
                      ("toplam CPU", lambda x: f"{top(x, 'cpu_sn'):.0f} sn"), ("arac hatasi", lambda x: f"{top(x, 'arac_hatasi')}/{top(x, 'arac')}"),
                      ("tahmini maliyet", lambda x: f"${top(x, 'maliyet_usd'):.2f}")):
        print(f"{etiket:<22}" + "".join(f"{f(x):>22}" for x in ss))
    if len({(str(x["model"]), x["cekirdek"], str(x["claude"])) for x in ss}) > 1:
        print("\nDIKKAT: model, cekirdek sayisi ya da Claude Code surumu farkli; karsilastirma adil degil.")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    alt = p.add_subparsers(dest="k", required=True)
    c = alt.add_parser("calistir")
    c.add_argument("--sistem", required=True, choices=["ajan-os", "duz-ubuntu", "t3os"])
    c.add_argument("--gorev", help="ornek: 1,2")
    c.add_argument("--model", default="sonnet")
    c.add_argument("--sure", type=int, default=900, help="gorev basina en cok saniye")
    k = alt.add_parser("karsilastir")
    k.add_argument("dosya", nargs="+")
    a = p.parse_args()
    calistir(a) if a.k == "calistir" else tablo([json.loads(Path(f).read_text()) for f in a.dosya])


if __name__ == "__main__":
    main()
