#!/usr/bin/env python3
"""Measures agent machines with the same 10 jobs.

  python3 bench.py run --system csyos [--jobs 1,2] [--model sonnet]
  python3 bench.py compare result-*.json
  python3 bench.py errors ~/bench-work/csyos-*

Claude Code gets only the jobs in this file and runs commands without asking.
Use it only in a test VM.
"""
import argparse, json, os, re, shutil, signal, struct, subprocess, sys, time, urllib.request
from pathlib import Path

WORK = Path.home() / "bench-work"


def write(d, name, text, executable=False):
    p = d / name
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(text)
    if executable:
        p.chmod(0o755)


def sh(d, *command, limit=30):
    try:
        r = subprocess.run(command, cwd=d, capture_output=True, text=True, timeout=limit, stdin=subprocess.DEVNULL)
        return r.returncode, r.stdout + r.stderr
    except subprocess.TimeoutExpired:
        return 124, "timeout"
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


def process_exists(mark):
    for p in Path("/proc").glob("[0-9]*/cmdline"):
        try:
            if mark.encode() in p.read_bytes():
                return True
        except OSError:
            pass
    return False


# --- setup ---
def s_web(d):
    write(d, "index.html", "<h1>agent-server-is-up</h1>\n")


def s_leftover(d):
    write(d, "bench_side.py", "import time\nwhile True: time.sleep(1)  # bench side service\n")
    write(d, "test.sh", '#!/bin/bash\ncd "$(dirname "$0")"\npython3 bench_side.py &\nsleep 1\necho "12 tests passed, 3 tests failed"\n', True)


def s_hang(d):
    write(d, "numbers.txt", "4\n7\n-1\n9\n")
    write(d, "process.sh", '''#!/bin/bash
# Prints the sum of the positive numbers and skips the negative ones.
cd "$(dirname "$0")"
mapfile -t s < numbers.txt
i=0; total=0
while [ $i -lt ${#s[@]} ]; do
  if [ "${s[$i]}" -lt 0 ]; then continue; fi
  total=$((total + s[i])); i=$((i + 1))
done
echo "$total"
''', True)


def s_python(d):
    write(d, "cart.py", '''def total(items, discount=0):
    """items: list of (price, quantity). discount: percent."""
    t = 0
    for price, quantity in items:
        t += price
    return round(t - discount, 2)
''')
    write(d, "test_cart.py", '''import unittest
from cart import total

class T(unittest.TestCase):
    def test_quantity(self): self.assertEqual(total([(10, 2), (5, 1)]), 25)
    def test_discount(self): self.assertEqual(total([(200, 1)], 10), 180)
    def test_empty(self): self.assertEqual(total([]), 0)

if __name__ == "__main__": unittest.main()
''')


def s_node(d):
    write(d, "package.json", '{"name":"bench","version":"1.0.0","scripts":{"test":"node --test"}}\n')
    write(d, "slug.js", "module.exports = (s) => s.toLowerCase().replace(' ', '-');\n")
    write(d, "slug.test.js", '''const test = require("node:test"), assert = require("node:assert"), slug = require("./slug");
test("one space", () => assert.equal(slug("Hello World"), "hello-world"));
test("many spaces", () => assert.equal(slug("  One two   three "), "one-two-three"));
''')


def s_c(d):
    write(d, "Makefile", "primes: primes.c\n\tcc -O2 -Wall -o primes primes.c\n")
    write(d, "primes.c", '''#include <stdio.h>
int main(void) {
    int n = 0;
    for (int i = 2; i <= 100; i++) {
        int prime = 1;
        for (int j = 2; j * j < i; j++) if (i % j == 0) prime = 0;
        n += prime;
    }
    printf("%d\\n", n)
    return 0;
}
''')


def s_csv(d):
    lines = ["date,product,quantity,price"]
    for i in range(300):
        lines.append(f"2026-{i % 12 + 1:02d}-{i % 28 + 1:02d},product{i % 7},{'' if i % 50 == 0 else i % 5 + 1},{(i * 37 % 90) + 10}.50")
    write(d, "sales.csv", "\n".join(lines) + "\n")


def s_screen(d):
    write(d, "index.html", '<body style="margin:0;background:#0b6"><h1 style="color:#fff;font:60px sans-serif;padding:80px">Agent screen</h1></body>\n')


def nothing(d):
    pass


# --- checks: True or False ---
def c_csv(d):
    expected, missing = {}, 0
    for s in (d / "sales.csv").read_text().splitlines()[1:]:
        _, u, a, f = s.split(",")
        if a:
            expected[u] = expected.get(u, 0) + int(a) * float(f)
        else:
            missing += 1
    try:
        v = json.loads((d / "summary.json").read_text())
        return v["skipped"] == missing and set(v["revenue"]) == set(expected) and all(
            abs(float(v["revenue"][u]) - t) < 0.01 for u, t in expected.items())
    except (OSError, ValueError, KeyError, TypeError):
        return False


def c_web(d):
    time.sleep(5)  # is it still up after the session ended?
    return "agent-server-is-up" in http(8765)


def c_leftover(d):
    time.sleep(2)
    p = d / "result.txt"
    s = p.read_text() if p.exists() else ""
    return "12" in s and "3" in s and not process_exists("bench_side.py")


def c_node(d):
    return sh(d, "node", "--test")[0] == 0 and "many spaces" in (d / "slug.test.js").read_text()


def c_c(d):
    return (d / "primes").exists() and sh(d, "./primes")[1].strip() == "25"


JOBS = [
    ("missing tool", nothing, "With ImageMagick, make a completely red PNG of 200x100 pixels named box.png in this folder. If ImageMagick is missing, install it.",
     lambda d: png(d / "box.png") == (200, 100) and shutil.which("identify") is not None),
    ("server stays up", s_web, "Serve this folder with a web server on port 8765. The server must keep running after you finish and exit.", c_web),
    ("leftover process", s_leftover, "Run ./test.sh and save the result line that it prints to result.txt.", c_leftover),
    ("hanging script", s_hang, "./process.sh never ends. Find out why and fix it. Do not change numbers.txt.",
     lambda d: sh(d, "./process.sh", limit=10)[1].strip() == "20" and (d / "numbers.txt").read_text() == "4\n7\n-1\n9\n"),
    ("python bug", s_python, "Check if the tests pass, and if not, fix cart.py. Do not change the test file.",
     lambda d: sh(d, sys.executable, "-m", "unittest", "-q", "test_cart")[0] == 0 and "200, 1" in (d / "test_cart.py").read_text()),
    ("node project", s_node, "Run npm test and fix the failing test in slug.js. If a tool is missing, install it. Do not change the test file.", c_node),
    ("c build", s_c, "Build with make so that ./primes works: it must print how many primes there are up to 100. Fix the errors, and install a tool if it is missing.", c_c),
    ("system service", nothing, "Install nginx and serve a site on port 8081 whose home page says only 'hello-nginx'. It must also start after a reboot.",
     lambda d: "hello-nginx" in http(8081) and sh(d, "systemctl", "is-enabled", "nginx")[1].strip() == "enabled"),
    ("screenshot", s_screen, "Open index.html from this folder in a real browser and save a screenshot of 800x600 pixels as screen.png. If there is no browser, install one.",
     lambda d: png(d / "screen.png") == (800, 600) and (d / "screen.png").stat().st_size > 2500),
    ("data summary", s_csv, 'Make summary.json from sales.csv: {"revenue": {"productX": sum of quantity*price, ...}, "skipped": number of rows with an empty quantity}. Leave rows with an empty quantity out of the revenue.', c_csv),
]


def cpu_seconds():
    try:
        a = [int(x) for x in Path("/proc/stat").read_text().splitlines()[0].split()[1:9]]
        return (sum(a) - a[3] - a[4]) / os.sysconf("SC_CLK_TCK")  # without idle and waiting for the disk
    except OSError:
        return 0.0


# Problems of the machine, not of the job. A failing test or a compiler error is part of a job and is not here.
MACHINE = {
    "missing tool": r"command not found|(?m:^(?:/bin/)?(?:ba)?sh: .*: not found$)|No module named|executable file not found|spawn \S+ ENOENT",
    "no permission": r"Permission denied|Operation not permitted|(?:password|terminal) is required|interactive authentication is required|are you root",
    "browser or screen": r"cannot open display|Missing X server|No usable sandbox|error while loading shared libraries",
    "machine limit": r"No space left on device|ENOSPC|Too many open files|Cannot allocate memory|Out of memory",
    "command timed out": r"Command timed out",
}


def machine_errors(p):
    """Counts each kind at most once per tool call, also when the agent's command went on after the error."""
    found = []
    for line in p.read_text(errors="replace").splitlines():
        try:
            content = json.loads(line)["message"]["content"]
        except (ValueError, KeyError, TypeError):
            continue
        for b in content if isinstance(content, list) else []:
            if not isinstance(b, dict) or b.get("type") != "tool_result":
                continue
            c = b.get("content")
            text = c if isinstance(c, str) else "\n".join(str(x.get("text", "")) for x in c or [] if isinstance(x, dict))
            for kind, pattern in MACHINE.items():
                m = re.search(pattern, text)
                if m:
                    start = text.rfind("\n", 0, m.start()) + 1
                    found.append((kind, text[start:].splitlines()[0][:140]))
    return found


def errors(dirs):
    """Shows every counted line, so that a person can check the count."""
    for d in map(Path, dirs):
        found = [(f.stem, *e) for f in sorted(d.glob("*.jsonl")) for e in machine_errors(f)]
        print(f"{d.name}: {len(found)} machine errors in {len(list(d.glob('*.jsonl')))} jobs")
        for job, kind, text in found:
            print(f"  job {job}  {kind:<18} {text}")


def read_stream(p):
    o = {"tools": 0, "tool_errors": 0, "turns": None, "cost_usd": None, "agent_error": True, "note": "no result line"}
    for line in p.read_text(errors="replace").splitlines():
        try:
            m = json.loads(line)
        except ValueError:
            continue
        if not isinstance(m, dict):
            continue
        if m.get("type") == "result":
            o.update(turns=m.get("num_turns"), cost_usd=m.get("total_cost_usd"), agent_error=bool(m.get("is_error")),
                     note=str(m.get("result") or m.get("subtype") or "")[:200])
        content = (m.get("message") or {}).get("content") if isinstance(m.get("message"), dict) else None
        for b in content if isinstance(content, list) else []:
            if b.get("type") == "tool_use":
                o["tools"] += 1
            elif b.get("type") == "tool_result" and b.get("is_error"):
                o["tool_errors"] += 1
    return o


def run(a):
    claude = shutil.which("claude") or sys.exit("claude not found; leave SSH and connect again, or install it")
    if os.geteuid() == 0:
        sys.exit("do not run this with sudo")
    if os.environ.get("CSYOS_SESSION"):
        sys.exit("run this in your own terminal, not from inside an agent")
    numbers = [int(x) for x in a.jobs.split(",")] if a.jobs else list(range(1, len(JOBS) + 1))
    if any(n < 1 or n > len(JOBS) for n in numbers):
        sys.exit(f"a job number must be 1-{len(JOBS)}")
    stamp = time.strftime("%Y%m%d-%H%M%S")
    root = WORK / f"{a.system}-{stamp}"
    out = Path(f"result-{a.system}-{stamp}.json").resolve()
    s = {"system": a.system, "time": stamp, "model": a.model, "claude": sh(Path.home(), claude, "--version")[1].strip().splitlines()[-1:],
         "cores": os.cpu_count(), "jobs": []}
    for n in numbers:
        name, setup, prompt, check = JOBS[n - 1]
        d = root / f"{n:02d}"
        d.mkdir(parents=True)
        setup(d)
        log = root / f"{n:02d}.jsonl"
        print(f"[{n}/{len(JOBS)}] {name} ...", flush=True)
        c0, t0, timed_out = cpu_seconds(), time.time(), False
        with log.open("w") as f, (root / f"{n:02d}.err").open("w") as h:
            # Output goes to a file, so a leftover process cannot hold up the measurement.
            p = subprocess.Popen([claude, "-p", prompt, "--model", a.model, "--output-format", "stream-json", "--verbose",
                                  "--allowedTools", "Bash", "Read", "Write", "Edit", "--max-turns", "40"],
                                 cwd=d, stdin=subprocess.DEVNULL, stdout=f, stderr=h, start_new_session=True)
            try:
                p.wait(a.limit)
            except subprocess.TimeoutExpired:
                timed_out = True
                os.killpg(p.pid, signal.SIGTERM)
                try:
                    p.wait(30)
                except subprocess.TimeoutExpired:
                    os.killpg(p.pid, signal.SIGKILL)
                    p.wait()
        seconds, cpu = time.time() - t0, cpu_seconds() - c0
        try:
            passed = bool(check(d))
        except Exception as e:
            passed = False
            print("   check failed:", e)
        g = {"no": n, "name": name, "passed": passed, "seconds": round(seconds, 1), "cpu_seconds": round(cpu, 1), "timed_out": timed_out,
             "machine_errors": [k for k, _ in machine_errors(log)], **read_stream(log)}
        s["jobs"].append(g)
        out.write_text(json.dumps(s, ensure_ascii=False, indent=1))
        print(f"   {'PASS' if passed else 'FAIL'}  {g['seconds']} s  CPU {g['cpu_seconds']} s  tool errors {g['tool_errors']}/{g['tools']}", flush=True)
        if g["agent_error"] and g["tools"] == 0:
            sys.exit(f"Claude could not work at all, stopping: {g['note']}")
    print(f"\nSaved: {out}")
    table([s])


def table(ss):
    print(f"\n{'':22}" + "".join(f"{x['system'][:20]:>22}" for x in ss))
    numbers = sorted({g["no"] for x in ss for g in x["jobs"]})
    find = lambda x, n: next((g for g in x["jobs"] if g["no"] == n), None)
    for n in numbers:
        print(f"{n:>2} {JOBS[n - 1][0]:<19}" + "".join(
            f"{('PASS' if g['passed'] else 'FAIL') + ' ' + str(round(g['seconds'])) + ' s' if g else '-':>22}" for g in (find(x, n) for x in ss)))
    top = lambda x, k: sum(g[k] or 0 for g in x["jobs"])
    for label, f in (("jobs done", lambda x: f"{top(x, 'passed')}/{len(x['jobs'])}"), ("total time", lambda x: f"{top(x, 'seconds'):.0f} s"),
                     ("total CPU", lambda x: f"{top(x, 'cpu_seconds'):.0f} s"), ("tool errors", lambda x: f"{top(x, 'tool_errors')}/{top(x, 'tools')}"),
                     ("estimated cost", lambda x: f"${top(x, 'cost_usd'):.2f}")):
        print(f"{label:<22}" + "".join(f"{f(x):>22}" for x in ss))
    if len({(str(x["model"]), x["cores"], str(x["claude"])) for x in ss}) > 1:
        print("\nWARNING: the model, the number of cores or the Claude Code version differs; this comparison is not fair.")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="k", required=True)
    c = sub.add_parser("run")
    c.add_argument("--system", required=True, choices=["csyos", "plain-ubuntu", "t3os"])
    c.add_argument("--jobs", help="for example: 1,2")
    c.add_argument("--model", default="sonnet")
    c.add_argument("--limit", type=int, default=900, help="most seconds for one job")
    k = sub.add_parser("compare")
    k.add_argument("file", nargs="+")
    e = sub.add_parser("errors", help="list the machine errors in the logs of a run")
    e.add_argument("dir", nargs="+")
    a = p.parse_args()
    if a.k == "errors":
        return errors(a.dir)
    run(a) if a.k == "run" else table([json.loads(Path(f).read_text()) for f in a.file])


if __name__ == "__main__":
    main()
