#!/usr/bin/env python3
"""Benchmark a running vphone-windows VM and print one table.

    python tools/bench.py [--label NAME] [--vm FOLDER] [--settle SECONDS] [--apps a,b,c] [--runs N]

Start the phone first with frame statistics on, so its log has one line per second:

    $env:REIMS_VGPU_STATS = '1'; app\\vphone.cmd -VM <folder>

What it measures:
  idle      host CPU cores QEMU uses on the home screen, over 30 s
  launch    seconds from apps.launch until the app appears and settles (quiet for 1.5 s),
            first for an app not started since boot, then again after terminating it
  scroll    frames per second iOS drew while a finger drags up and down in Settings for 10 s

Results go to stdout as a Markdown table and to _work/bench/<label>.json.
The screen is sampled through QEMU's screendump (target 20 samples/s), which itself costs some
CPU; it is the same in every run, so runs compare with each other.
"""
import argparse, ctypes, json, os, re, socket, subprocess, sys, threading, time
from ctypes import wintypes

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, "app"))
import vphoned  # noqa: E402

APPS = ["com.apple.Preferences", "com.apple.mobilesafari", "com.apple.mobilenotes",
        "com.apple.mobilecal", "com.apple.Maps"]


class Qmp:
    def __init__(self, port):
        self.f = socket.create_connection(("127.0.0.1", port)).makefile("rw")
        self.f.readline()
        self.cmd("qmp_capabilities")

    def cmd(self, name, **args):
        self.f.write(json.dumps({"execute": name, "arguments": args} if args else {"execute": name}) + "\n")
        self.f.flush()
        while True:
            r = json.loads(self.f.readline())
            if "return" in r or "error" in r:
                return r

    def touch(self, x, y, down=None):
        ev = [{"type": "abs", "data": {"axis": "x", "value": int(x * 32767)}},
              {"type": "abs", "data": {"axis": "y", "value": int(y * 32767)}}]
        self.cmd("input-send-event", events=ev)
        if down is not None:
            self.cmd("input-send-event", events=[{"type": "btn", "data": {"down": down, "button": "left"}}])


def screen_sample(q, path):
    """Read QEMU's binary RGB PPM and slice an 8-by-8 pixel grid."""
    q.cmd("screendump", filename=path)
    with open(path, "rb") as f:
        data = f.read()
    # Tokenize only the header: raster bytes can themselves be whitespace or '#'.
    header = re.match(rb'P6\s+(?:#[^\n]*\n\s*)*(\d+)\s+'
                      rb'(?:#[^\n]*\n\s*)*(\d+)\s+'
                      rb'(?:#[^\n]*\n\s*)*(\d+)(\r\n|\s)', data)
    if not header:
        raise ValueError("invalid P6 screendump header")
    width, height, maximum = map(int, header.group(1, 2, 3))
    if maximum != 255 or width <= 0 or height <= 0:
        raise ValueError("expected an 8-bit RGB screendump")
    pixels = memoryview(data)[header.end():]
    if len(pixels) != width * height * 3:
        raise ValueError("incomplete RGB screendump")
    channels = tuple(b''.join(bytes(pixels[y * width * 3 + c:(y + 1) * width * 3:24])
                              for y in range(0, height, 8)) for c in range(3))
    return width, height, channels


def changed_fraction(a, b, tolerance=12):
    """Fraction of sampled pixels with any RGB channel differing by > tolerance."""
    if a[:2] != b[:2]:
        return 1.0
    ar, ag, ab = a[2]
    br, bg, bb = b[2]
    changed = sum(abs(r - rr) > tolerance or abs(g - gg) > tolerance or abs(b - bbb) > tolerance
                  for r, g, b, rr, gg, bbb in zip(ar, ag, ab, br, bg, bb))
    return changed / len(ar)


def qemu_pid():
    out = subprocess.run(["tasklist", "/FI", "IMAGENAME eq qemu-system-aarch64.exe", "/FO", "CSV", "/NH"],
                         capture_output=True, text=True).stdout
    m = re.search(r'"qemu-system-aarch64.exe","(\d+)"', out)
    if not m:
        sys.exit("QEMU is not running; start the phone first")
    return int(m.group(1))


def cpu_seconds(pid):
    k = ctypes.windll.kernel32
    k.OpenProcess.restype = wintypes.HANDLE
    h = k.OpenProcess(0x1000, False, pid)
    t = [wintypes.FILETIME() for _ in range(4)]
    k.GetProcessTimes(wintypes.HANDLE(h), *[ctypes.byref(x) for x in t])
    k.CloseHandle(wintypes.HANDLE(h))
    return sum(((x.dwHighDateTime << 32) | x.dwLowDateTime) for x in t[2:]) / 1e7


def cores_over(pid, seconds):
    a, t0 = cpu_seconds(pid), time.time()
    time.sleep(seconds)
    return (cpu_seconds(pid) - a) / (time.time() - t0)


def rpc(method, params=None, timeout=60):
    try:
        return vphoned.rpc(method, params, timeout)
    except SystemExit as e:  # vphoned.py exits on errors; a benchmark step should not end the run
        return {"error": str(e)}


def home():
    rpc("input.button", {"name": "home"})
    time.sleep(3)


def launch(q, tmp, bundle, limit=45):
    """Time appearance, last significant change, and RPC completion independently."""
    reference = last = screen_sample(q, tmp)
    started = threading.Event()
    call = {}

    def send():
        # Only this RPC uses the worker; QMP stays on the sampling thread.
        call["start"] = time.monotonic()
        started.set()
        try:
            result = rpc("apps.launch", {"bundle_id": bundle})
            if isinstance(result, dict) and "error" in result:
                raise RuntimeError(str(result["error"]))
        except BaseException as exc:
            call["error"] = exc
        finally:
            call["rpc"] = time.monotonic() - call["start"]

    worker = threading.Thread(target=send)
    worker.start()
    started.wait()
    t0 = call["start"]
    appeared = changed = None
    quiet_since = 0.0
    settled = None
    try:
        while time.monotonic() - t0 < limit:
            sample_start = time.monotonic()
            frame = screen_sample(q, tmp)
            now = time.monotonic() - t0
            if appeared is None and changed_fraction(reference, frame) > 0.30:
                appeared = now
                quiet_since = now
            if changed_fraction(last, frame) > 0.005:
                changed = quiet_since = now
            last = frame
            # A quiet Home screen before the app appears is not a settled launch.
            if appeared is not None and now - quiet_since >= 1.5:
                settled = changed
                break
            time.sleep(max(0, 0.05 - (time.monotonic() - sample_start)))
    finally:
        # Do not let another measurement overlap an outstanding control call.
        worker.join()
    if "error" in call:
        raise call["error"]
    return {"rpc": round(call["rpc"], 2), "appeared": round(appeared if appeared is not None else -1, 2),
            "settled": round(settled if settled is not None else -1, 2)}


def stats_lines(log):
    try:
        with open(log, "r", errors="replace") as f:
            return [float(m.group(1)) for m in re.finditer(r"reims-vgpu stats: port 0: guest ([0-9.]+)/s", f.read())]
    except OSError:
        return []


def scroll(q, log, seconds=10):
    n0 = len(stats_lines(log))
    q.touch(0.5, 0.75, True)
    t0, i = time.time(), 0
    while time.time() - t0 < seconds:
        ph = (i % 40) / 40.0
        q.touch(0.5, 0.75 - 0.5 * ph if (i // 40) % 2 == 0 else 0.25 + 0.5 * ph)
        time.sleep(0.012)
        i += 1
    q.touch(0.5, 0.5, False)
    time.sleep(1.5)
    v = sorted(stats_lines(log)[n0 + 1:n0 + 1 + seconds - 1])
    if not v:
        return None
    return {"avg": round(sum(v) / len(v), 1), "median": v[len(v) // 2], "min": v[0], "max": v[-1], "seconds": len(v)}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--label", default=time.strftime("%Y%m%d-%H%M%S"))
    ap.add_argument("--vm", default=os.path.join(ROOT, "_work", "vm-ios27"))
    ap.add_argument("--qmp", type=int, default=4455)
    ap.add_argument("--settle", type=int, default=0, help="wait this long before measuring")
    ap.add_argument("--apps", default=",".join(APPS))
    ap.add_argument("--note", default="")
    ap.add_argument("--runs", type=int, default=1, help="number of scroll runs (default: 1)")
    a = ap.parse_args()
    if a.runs < 1:
        ap.error("--runs must be at least 1")

    out_dir = os.path.join(ROOT, "_work", "bench")
    os.makedirs(out_dir, exist_ok=True)
    tmp = os.path.join(out_dir, "frame.ppm").replace("\\", "/")
    log = os.path.join(a.vm, "qemu.err.log")
    pid, q = qemu_pid(), Qmp(a.qmp)
    if a.settle:
        print(f"waiting {a.settle} s", file=sys.stderr)
        time.sleep(a.settle)
    r = {"label": a.label, "note": a.note, "time": time.strftime("%Y-%m-%d %H:%M:%S"), "apps": {}}

    home()
    time.sleep(5)
    r["idle_cores"] = round(cores_over(pid, 30), 2)
    print(f"idle: {r['idle_cores']} cores", file=sys.stderr)

    busy0, t_busy = cpu_seconds(pid), time.time()
    for b in [x for x in a.apps.split(",") if x]:
        home()
        first = launch(q, tmp, b)
        home()
        rpc("apps.terminate", {"bundle_id": b})
        time.sleep(2)
        again = launch(q, tmp, b)
        r["apps"][b] = {"first": first, "again": again}
        print(f"{b}: first {first}  again {again}", file=sys.stderr)
    r["launch_cores"] = round((cpu_seconds(pid) - busy0) / (time.time() - t_busy), 2)

    home()
    rpc("apps.launch", {"bundle_id": "com.apple.Preferences"})
    time.sleep(6)
    c0, t0 = cpu_seconds(pid), time.time()
    r["scroll_runs"] = []
    for i in range(a.runs):
        s = scroll(q, log)
        r["scroll_runs"].append(s)
        print(f"scroll run {i + 1}: {s}", file=sys.stderr)
    valid = [s for s in r["scroll_runs"] if s is not None]
    # Keep the existing summary shape; raw measurements remain in scroll_runs.
    r["scroll"] = ({k: round(sum(s[k] for s in valid) / len(valid), 1)
                    for k in ("avg", "median", "min", "max", "seconds")} if valid else None)
    r["scroll_cores"] = round((cpu_seconds(pid) - c0) / (time.time() - t0), 2)
    home()

    with open(os.path.join(out_dir, a.label + ".json"), "w") as f:
        json.dump(r, f, indent=1)
    print(f"\n### {a.label}  ({r['time']}){'  ' + a.note if a.note else ''}\n")
    print("| App | First launch: appeared, s | First launch: settled, s | Again: appeared, s | Again: settled, s |\n|---|---|---|---|---|")
    for b, v in r["apps"].items():
        print(f"| {b} | {v['first']['appeared']} | {v['first']['settled']} | {v['again']['appeared']} | {v['again']['settled']} |")
    s = r["scroll"]
    print(f"\n- Idle on the home screen: {r['idle_cores']} host cores")
    print(f"- While launching apps: {r['launch_cores']} host cores on average")
    for i, run in enumerate(r["scroll_runs"], 1):
        print(f"- Scroll run {i}: " + (f"{run['avg']} frames/s average, min {run['min']}, "
              f"median {run['median']}, max {run['max']}" if run else "no frame statistics"))
    print("- Scrolling Settings mean: " + (f"{s['avg']} frames/s average, mean minimum {s['min']}; "
          f"{r['scroll_cores']} host cores ({len(valid)}/{a.runs} runs with statistics)" if s else
          "no frame statistics (start with REIMS_VGPU_STATS=1)"))


if __name__ == "__main__":
    main()
