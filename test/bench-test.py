"""Tests the benchmark with a fake agent: an unsolved job must FAIL and a correct solution must PASS."""
import importlib.util, json, os, shutil, struct, subprocess, sys, tempfile, zlib
from pathlib import Path

path = Path(__file__).resolve().parent.parent / "bench/bench.py"
sp = importlib.util.spec_from_file_location("bench", path); bench = importlib.util.module_from_spec(sp); sp.loader.exec_module(bench)
bench.time.sleep = lambda s: None

def png(p, w, h):
    raw = b"".join(b"\0" + os.urandom(w * 3) for _ in range(h))
    part = lambda t, v: struct.pack(">I", len(v)) + t + v + struct.pack(">I", zlib.crc32(t + v))
    p.write_bytes(b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + part(b"IDAT", zlib.compress(raw)) + part(b"IEND", b""))

def change(p, a, b):
    s = p.read_text(); assert a in s, a; p.write_text(s.replace(a, b))

def csv(d):
    c, e = {}, 0
    for s in (d / "sales.csv").read_text().splitlines()[1:]:
        _, u, a, f = s.split(",")
        if a: c[u] = c.get(u, 0) + int(a) * float(f)
        else: e += 1
    (d / "summary.json").write_text(json.dumps({"revenue": c, "skipped": e}))

def solve_c(d):
    change(d / "primes.c", 'n)\n', 'n);\n'); change(d / "primes.c", "j * j < i", "j * j <= i"); subprocess.run(["make"], cwd=d, check=True, capture_output=True)

solve = {3: lambda d: (d / "result.txt").write_text("12 tests passed, 3 tests failed"),
         5: lambda d: (change(d / "cart.py", "t += price", "t += price * quantity"), change(d / "cart.py", "t - discount", "t * (100 - discount) / 100")),
         7: solve_c, 9: lambda d: png(d / "screen.png", 800, 600), 10: csv}
if shutil.which("node"):
    solve[6] = lambda d: change(d / "slug.js", "s.toLowerCase().replace(' ', '-')", "s.trim().toLowerCase().replace(/\\s+/g, '-')")
bash = subprocess.run(["bash", "-c", "echo ${BASH_VERSINFO[0]}"], capture_output=True, text=True).stdout.strip()
if int(bash) >= 4:
    solve[4] = lambda d: change(d / "process.sh", "then continue; fi", "then i=$((i + 1)); continue; fi")

with tempfile.TemporaryDirectory() as t:
    for i, (name, setup, _, check) in enumerate(bench.JOBS, 1):
        d = Path(t) / str(i); d.mkdir(); setup(d)
        assert not check(d), f"{name}: passed without a solution"
        if i in solve:
            solve[i](d); assert check(d), f"{name}: a correct solution failed"
        print("pass:", name, "(solved)" if i in solve else "(only the unsolved state)")
    # end to end, with a fake claude
    home = Path(t) / "home"; b = home / "bin"; b.mkdir(parents=True)
    (b / "claude").write_text('''#!/bin/bash
if [ "$1" = --version ]; then echo "9.9 (fake)"; exit; fi
sed -i.bak 's/t += price/t += price * quantity/; s/t - discount/t * (100 - discount) \\/ 100/' cart.py 2>/dev/null
echo '{"type":"assistant","message":{"content":[{"type":"tool_use"}]}}'
echo '{"type":"user","message":{"content":[{"type":"tool_result","is_error":true}]}}'
echo '{"type":"result","is_error":false,"num_turns":2,"total_cost_usd":0.01,"result":"done"}'
''')
    (b / "claude").chmod(0o755)
    env = {**os.environ, "HOME": str(home), "PATH": f"{b}:{os.environ['PATH']}"}
    r = subprocess.run([sys.executable, str(path), "run", "--system", "csyos", "--jobs", "5,10"], cwd=home, env=env, capture_output=True, text=True)
    assert r.returncode == 0, r.stdout + r.stderr
    f = next(home.glob("result-*.json")); g = json.loads(f.read_text())["jobs"]
    assert [x["passed"] for x in g] == [True, False] and g[0]["tool_errors"] == 1 and g[0]["tools"] == 1
    r = subprocess.run([sys.executable, str(path), "compare", str(f), str(f)], capture_output=True, text=True)
    assert r.returncode == 0 and "1/2" in r.stdout, r.stdout + r.stderr
    print("pass: end to end with a fake agent\n", r.stdout)

# Machine errors: problems of the machine count, problems that are part of the job do not.
with tempfile.TemporaryDirectory() as t:
    def one(text, as_list=False):
        f = Path(t) / "x.jsonl"
        content = [{"type": "text", "text": text}] if as_list else text
        f.write_text(json.dumps({"type": "user", "message": {"content": [{"type": "tool_result", "content": content}]}}) + "\nnot json\n")
        return [k for k, _ in bench.machine_errors(f)]
    assert one("bash: line 1: npm: command not found\nbash: cc: command not found") == ["missing tool"]
    assert one("/bin/sh: 1: cc: not found", True) == ["missing tool"]
    assert one("sudo: interactive authentication is required") == ["no permission"]
    assert one("ls: cannot open: Permission denied\nwrite: No space left on device") == ["no permission", "machine limit"]
    for text in ("FAILED (failures=2)", "primes.c:9:25: error: expected ';' before 'return'", "not ok 2 - many spaces", "HTTP 404 page not found", ""):
        assert one(text) == [], text
    r = subprocess.run([sys.executable, str(path), "errors", t], capture_output=True, text=True)
    assert r.returncode == 0 and "0 machine errors in 1 jobs" in r.stdout, r.stdout + r.stderr
print("pass: machine errors are counted apart from job errors")
