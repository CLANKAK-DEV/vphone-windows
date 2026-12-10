#!/usr/bin/env python3
"""Boot the VM with -d int,unimp streamed through a FIFO and print the
exception log around the first N aborts/undefs after a trigger line.

  firstfault.py <vm-dir> [--after 'Guarded Execution Enter'] [--n 3] [--secs 150]
"""
import argparse, collections, os, re, select, shutil, subprocess, tempfile, signal

ap = argparse.ArgumentParser()
ap.add_argument("vm")
ap.add_argument("--after", default="Guarded Execution Enter")
ap.add_argument("--n", type=int, default=3)
ap.add_argument("--secs", type=int, default=150)
ap.add_argument("--ctx", type=int, default=40)
a = ap.parse_args()

d = tempfile.mkdtemp()
try:
    fifo = os.path.join(d, "int.fifo")
    os.mkfifo(fifo)
    env = dict(os.environ, LOG=fifo, DFLAGS=os.environ.get("DFLAGS", "int,unimp"),
               SMP=os.environ.get("SMP", "8"))
    p = subprocess.Popen(["timeout", str(a.secs), os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "run-vphone.sh"), a.vm],
                         env=env, stdout=open(os.path.join(a.vm, "ff.out"), "w"),
                         stderr=subprocess.STDOUT, start_new_session=True)

    # Opened for reading and writing, so that opening never waits for QEMU to open its end (it
    # never does when run-vphone.sh fails early); the loop ends when the process has exited and
    # everything it wrote has been read.
    fd = os.open(fifo, os.O_RDWR | os.O_NONBLOCK)

    def lines():
        buf = b""
        while True:
            if select.select([fd], [], [], 1.0)[0]:
                buf += os.read(fd, 1 << 16)
                while b"\n" in buf:
                    line, buf = buf.split(b"\n", 1)
                    yield line.decode(errors="replace") + "\n"
            elif p.poll() is not None:
                return

    hist = collections.deque(maxlen=a.ctx)
    started = False; count = 0; first = None
    it = lines()
    for line in it:
        if a.after in line:
            started = True
        if not started:
            continue
        hist.append(line.rstrip())
        if line.startswith("Taking exception") and re.search(r"Abort|Undefined", line):
            count += 1
            for _ in range(6):
                more = next(it, None)   # the log may end here
                if more is None:
                    break
                hist.append(more.rstrip())
            if count == 1:
                first = list(hist)
            if count >= a.n:
                break
    try:
        os.killpg(p.pid, signal.SIGTERM)
    except ProcessLookupError:
        pass   # it already exited
    print("\n".join(first or list(hist)))
finally:
    shutil.rmtree(d, ignore_errors=True)
