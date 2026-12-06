#!/usr/bin/env python3
"""Talk to vphoned, the control daemon inside the iPhone, from Windows.

QEMU's virtio-vsock-user-pci device listens on a local TCP port (4456 by
default). Each connection starts with "CONNECT <guest port>\\n"; QEMU answers
"OK <n>\\n" and then relays bytes to the guest. vphoned speaks HTTP/1.1 on
guest port 1339, one request per connection.

    vphoned.py health
    vphoned.py methods
    vphoned.py button home|power|volume-up|volume-down|mute|wake
    vphoned.py unlock
    vphoned.py clock                 # set the guest clock from this PC
    vphoned.py shutdown
    vphoned.py location 37.33 -122.03
    vphoned.py screenshot out.jpg
    vphoned.py top [seconds]         # busiest guest processes
    vphoned.py rpc <method> ['<json params>']
"""
import base64
import json
import os
import socket
import sys
import time

PORT = int(os.environ.get("VPHONE_VSOCK_PORT", "4456"))
GUEST_PORT = 1339


def connect(timeout):
    s = socket.create_connection(("127.0.0.1", PORT), timeout=timeout)
    s.sendall(b"CONNECT %d\n" % GUEST_PORT)
    line = b""
    while not line.endswith(b"\n"):
        c = s.recv(1)
        if not c:
            raise ConnectionError("the guest did not accept the connection (is vphoned up yet?)")
        line += c
    if not line.startswith(b"OK"):
        raise ConnectionError("bridge said: %r" % line)
    return s


def http(method, path, body=None, timeout=40):
    s = connect(timeout)
    head = "%s %s HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n" % (method, path)
    data = b""
    if body is not None:
        data = json.dumps(body).encode()
        head += "Content-Type: application/json\r\nContent-Length: %d\r\n" % len(data)
    # No half-close: vphoned drops a connection whose write side is shut.
    s.sendall(head.encode() + b"\r\n" + data)
    buf = b""
    while True:
        chunk = s.recv(65536)
        if not chunk:
            break
        buf += chunk
        if b"\r\n\r\n" in buf:
            h, rest = buf.split(b"\r\n\r\n", 1)
            n = [l.split(b":", 1)[1] for l in h.split(b"\r\n") if l.lower().startswith(b"content-length:")]
            if n and len(rest) >= int(n[0]):
                break
    s.close()
    h, _, rest = buf.partition(b"\r\n\r\n")
    status = int(h.split(b" ", 2)[1]) if h else 0
    try:
        return status, json.loads(rest)
    except ValueError:
        return status, rest


def rpc(method, params=None, timeout=40):
    status, r = http("POST", "/v1/rpc", {"method": method, "params": params or {}, "id": 1}, timeout)
    if not isinstance(r, dict):
        raise RuntimeError("HTTP %d: %r" % (status, r))
    if "error" in r:
        raise RuntimeError("%s: %s" % (method, json.dumps(r["error"])))
    return r.get("result", r)


def top(seconds):
    def snap():
        out, cursor = {}, None
        while True:
            p = {"limit": 500}
            if cursor:
                p["cursor"] = cursor
            r = rpc("processes.list", p)
            for x in r.get("processes", []):
                out[x["pid"]] = x
            cursor = r.get("next_cursor") or r.get("cursor")
            if not cursor:
                return out
    a = snap(); t0 = time.time(); time.sleep(seconds); b = snap(); dt = time.time() - t0
    rows = []
    for pid, x in b.items():
        if pid in a:
            rows.append(((x.get("cpu_seconds", 0) - a[pid].get("cpu_seconds", 0)) / dt * 100, x.get("name", "?"), pid))
    rows.sort(reverse=True)
    print("guest CPU over %.1f s (100 = one core)" % dt)
    for pct, name, pid in rows[:15]:
        print("%6.1f  %-32s %d" % (pct, name, pid))
    print("%6.1f  total" % sum(r[0] for r in rows))


def main(a):
    if not a:
        print(__doc__); return 2
    c = a[0]
    if c == "health":
        out = http("GET", "/v1/health")[1]
    elif c == "methods":
        out = [m["name"] for m in rpc("methods.list")["methods"]]
    elif c == "button":
        out = rpc("input.button", {"name": a[1]})
    elif c == "unlock":
        out = rpc("screen.unlock", {})
    elif c == "clock":
        out = rpc("time.clock", {"time": time.time()})
    elif c == "shutdown":
        out = rpc("system.shutdown", {"force": True})
    elif c == "location":
        out = rpc("location.set", {"latitude": float(a[1]), "longitude": float(a[2])})
    elif c == "screenshot":
        r = rpc("screen.screenshot", {})
        open(a[1], "wb").write(base64.b64decode(r["data"]))
        out = {k: v for k, v in r.items() if k != "data"}
    elif c == "top":
        top(float(a[1]) if len(a) > 1 else 5); return 0
    elif c == "rpc":
        out = rpc(a[1], json.loads(a[2]) if len(a) > 2 else {})
    else:
        print(__doc__); return 2
    sys.stdout.buffer.write(json.dumps(out, indent=1, ensure_ascii=False).encode() + b"\n")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except (OSError, RuntimeError) as e:
        print("vphoned: %s" % e, file=sys.stderr); sys.exit(1)
