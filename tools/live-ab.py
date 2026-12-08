#!/usr/bin/env python3
"""Compare two ways of translating in one running phone, without a restart between them.

Start the phone with the switch, for example for the longer blocks:

    $env:VPHONE_AB_FILE = 'C:/temp/ab.txt'; $env:VPHONE_AB_WHAT = 'long_tb_off'; app\vphone.cmd -VM FOLDER
    python tools/live-ab.py C:/temp/ab.txt --order 01100110

The emulator reads the file twice a second; when it changes between 0 and 1, all translations are dropped
and VPHONE_AB_WHAT (include/qemu/vphone-ab.h in the QEMU fork) is switched. In arm 1 the named thing is
in effect, so here arm 1 is the old way. Each arm ends and opens three apps --warm times without counting
them and --reps times counted. Results go to stdout and _work/bench/live-ab.json.
Leave the PC alone while it runs.
"""
import argparse, ctypes, json, os, statistics as S, time
import bench as B

KEYS = ("appeared", "settled", "cpu_s", "gcycles")


def gcycles(pid):
    k = ctypes.windll.kernel32
    k.OpenProcess.restype = ctypes.c_void_p
    h = ctypes.c_void_p(k.OpenProcess(0x1000, False, pid))
    v = ctypes.c_ulonglong()
    k.QueryProcessCycleTime(h, ctypes.byref(v))
    k.CloseHandle(h)
    return v.value / 1e9


def line(name, rows):
    rows = [r for r in rows if r.get("settled", -1) > 0]
    if not rows:
        return f"{name}: no valid launches"
    return f"{name}: {len(rows)} launches, median " + ", ".join(
        f"{k} {S.median(r[k] for r in rows):.2f}" for k in KEYS)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("file")
    ap.add_argument("--order", default="01100110")
    ap.add_argument("--warm", type=int, default=1)
    ap.add_argument("--reps", type=int, default=3)
    ap.add_argument("--apps", default="com.apple.Preferences,com.apple.mobilecal,com.apple.mobilenotes")
    ap.add_argument("--out", default=os.path.join(B.ROOT, "_work", "bench", "live-ab.json"))
    a = ap.parse_args()
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    tmp = (os.path.abspath(a.out) + ".ppm").replace("\\", "/")
    q, pid, rows = B.Qmp(4455), B.qemu_pid(), []
    for n, arm in enumerate(a.order):
        with open(a.file, "w") as f:
            f.write(arm)
        time.sleep(3)
        for i in range(a.warm + a.reps):
            for app in a.apps.split(","):
                B.rpc("screen.unlock", {})
                B.home()
                B.rpc("apps.terminate", {"bundle_id": app})
                time.sleep(2)
                c = gcycles(pid)
                try:
                    r = B.launch(q, tmp, app, pid=pid)
                except (OSError, RuntimeError, ValueError) as e:
                    r = {"error": str(e)}
                r.update(n=n, arm=arm, app=app, warm=i < a.warm, gcycles=gcycles(pid) - c)
                rows.append(r)
        print(line(f"{n} arm {arm}", [r for r in rows if r["n"] == n and not r["warm"]]), flush=True)
        with open(a.out, "w") as f:
            json.dump(rows, f, indent=1)
    # The first arm follows the start and is usually the busiest; leave it out of the totals.
    for arm in "01":
        print(line(f"arm {arm}", [r for r in rows if r["arm"] == arm and r["n"] and not r["warm"]]))


if __name__ == "__main__":
    main()
