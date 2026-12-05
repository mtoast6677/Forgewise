"""Run Forgewise's test suite (Lua run in Python through lupa, against stubs of the WoW API).

    pip install lupa luaparser
    python3 tests/run_all.py            # all
    python3 tests/run_all.py run70 run71 # some

Each runN.py was written against an absolute addon path; this copies them to a temp
folder pointed at this repo's Forgewise/ folder and runs them there. A test fails if it
prints a line starting with "FAIL " or raises.
"""
import os, re, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.abspath(os.path.join(HERE, "..", "Forgewise"))
OLD = "/home/claude/WoWForDummies"

def main(names):
    tmp = tempfile.mkdtemp(prefix="fwtests_")
    for f in os.listdir(HERE):
        src = os.path.join(HERE, f)
        if f.endswith(".py") or f.endswith(".lua"):
            txt = open(src, encoding="utf-8").read().replace(OLD, ADDON)
            open(os.path.join(tmp, f), "w", encoding="utf-8").write(txt)
    tests = sorted((f for f in os.listdir(tmp) if re.match(r"run\d+\.py$", f)), key=lambda f: int(re.findall(r"\d+", f)[0]))
    if names:
        tests = [t for t in tests if t[:-3] in names]
    bad = []
    for t in tests:
        p = subprocess.run([sys.executable, t], cwd=tmp, capture_output=True, text=True, timeout=300)
        out = p.stdout + p.stderr
        fails = [l for l in out.splitlines() if l.startswith("FAIL ")]
        if p.returncode != 0 or "Traceback" in out or fails:
            bad.append(t)
            print(f"FAIL {t}")
            for l in (fails or out.strip().splitlines()[-6:]):
                print("     " + l)
        else:
            print(f"ok   {t}")
    shutil.rmtree(tmp, ignore_errors=True)
    print(f"\n{len(tests) - len(bad)}/{len(tests)} test files passed")
    return 1 if bad else 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
