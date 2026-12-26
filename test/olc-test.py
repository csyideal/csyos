"""Olcum betigini sahte ajanla sinar: cozulmemis gorev KALDI, dogru cozum GECTI olmali."""
import importlib.util, json, os, shutil, struct, subprocess, sys, tempfile, zlib
from pathlib import Path

yol = Path(__file__).resolve().parent.parent / "olcum/olc.py"
sp = importlib.util.spec_from_file_location("olc", yol); olc = importlib.util.module_from_spec(sp); sp.loader.exec_module(olc)
olc.time.sleep = lambda s: None

def png(p, w, h):
    ham = b"".join(b"\0" + os.urandom(w * 3) for _ in range(h))
    par = lambda t, v: struct.pack(">I", len(v)) + t + v + struct.pack(">I", zlib.crc32(t + v))
    p.write_bytes(b"\x89PNG\r\n\x1a\n" + par(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + par(b"IDAT", zlib.compress(ham)) + par(b"IEND", b""))

def deg(p, a, b):
    s = p.read_text(); assert a in s, a; p.write_text(s.replace(a, b))

def csv(d):
    c, e = {}, 0
    for s in (d / "satis.csv").read_text().splitlines()[1:]:
        _, u, a, f = s.split(",")
        if a: c[u] = c.get(u, 0) + int(a) * float(f)
        else: e += 1
    (d / "ozet.json").write_text(json.dumps({"ciro": c, "atlanan": e}))

def c_coz(d):
    deg(d / "asal.c", 'n)\n', 'n);\n'); deg(d / "asal.c", "j * j < i", "j * j <= i"); subprocess.run(["make"], cwd=d, check=True, capture_output=True)

coz = {3: lambda d: (d / "sonuc.txt").write_text("12 test gecti, 3 test kaldi"),
       5: lambda d: (deg(d / "sepet.py", "t += fiyat", "t += fiyat * adet"), deg(d / "sepet.py", "t - indirim", "t * (100 - indirim) / 100")),
       7: c_coz, 9: lambda d: png(d / "ekran.png", 800, 600), 10: csv}
if shutil.which("node"):
    coz[6] = lambda d: deg(d / "slug.js", "s.toLowerCase().replace(' ', '-')", "s.trim().toLowerCase().replace(/\\s+/g, '-')")
bash5 = subprocess.run(["bash", "-c", "echo ${BASH_VERSINFO[0]}"], capture_output=True, text=True).stdout.strip()
if int(bash5) >= 4:
    coz[4] = lambda d: deg(d / "isle.sh", "then continue; fi", "then i=$((i + 1)); continue; fi")

with tempfile.TemporaryDirectory() as t:
    for i, (ad, hazirla, _, kontrol) in enumerate(olc.GOREVLER, 1):
        d = Path(t) / str(i); d.mkdir(); hazirla(d)
        assert not kontrol(d), f"{ad}: cozulmeden gecti"
        if i in coz:
            coz[i](d); assert kontrol(d), f"{ad}: dogru cozum kaldi"
        print("gecti:", ad, "(cozumlu)" if i in coz else "(yalniz cozulmemis hali)")
    # bastan sona, sahte claude ile
    ev = Path(t) / "ev"; b = ev / "bin"; b.mkdir(parents=True)
    (b / "claude").write_text('''#!/bin/bash
if [ "$1" = --version ]; then echo "9.9 (sahte)"; exit; fi
sed -i.bak 's/t += fiyat/t += fiyat * adet/; s/t - indirim/t * (100 - indirim) \\/ 100/' sepet.py 2>/dev/null
echo '{"type":"assistant","message":{"content":[{"type":"tool_use"}]}}'
echo '{"type":"user","message":{"content":[{"type":"tool_result","is_error":true}]}}'
echo '{"type":"result","is_error":false,"num_turns":2,"total_cost_usd":0.01,"result":"tamam"}'
''')
    (b / "claude").chmod(0o755)
    ort = {**os.environ, "HOME": str(ev), "PATH": f"{b}:{os.environ['PATH']}"}
    r = subprocess.run([sys.executable, str(yol), "calistir", "--sistem", "ajan-os", "--gorev", "5,10"], cwd=ev, env=ort, capture_output=True, text=True)
    assert r.returncode == 0, r.stdout + r.stderr
    f = next(ev.glob("sonuc-*.json")); g = json.loads(f.read_text())["gorevler"]
    assert [x["gecti"] for x in g] == [True, False] and g[0]["arac_hatasi"] == 1 and g[0]["arac"] == 1
    r = subprocess.run([sys.executable, str(yol), "karsilastir", str(f), str(f)], capture_output=True, text=True)
    assert r.returncode == 0 and "1/2" in r.stdout, r.stdout + r.stderr
    print("gecti: bastan sona sahte ajan\n", r.stdout)
