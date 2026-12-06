import socket, json, sys, time, hashlib, os
s = socket.create_connection(("127.0.0.1", 4455)); f = s.makefile("rw"); f.readline()
def cmd(c, **a):
    f.write(json.dumps({"execute": c, "arguments": a} if a else {"execute": c}) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r: return r
cmd("qmp_capabilities")
def ev(e): cmd("input-send-event", events=e)
def pos(x, y): return [{"type":"abs","data":{"axis":"x","value":int(x*32767)}},{"type":"abs","data":{"axis":"y","value":int(y*32767)}}]
def dump(i):
    p = "D:/github/vphone-windows/_work/fps/f%03d.ppm" % i
    cmd("screendump", filename=p); return hashlib.md5(open(p,"rb").read()).hexdigest()
mode = sys.argv[1]
if mode == "scroll":
    # drag the page up and down continuously, dumping a frame after every move
    N = 240; hs = []; ev(pos(0.5, 0.75)); ev([{"type":"btn","data":{"down":True,"button":"left"}}])
    t0 = time.time()
    for i in range(N):
        ph = (i % 40) / 40.0; y = 0.75 - 0.5*ph if (i//40) % 2 == 0 else 0.25 + 0.5*ph
        ev(pos(0.5, y)); time.sleep(0.012); hs.append(dump(i))
    dt = time.time() - t0
    ev([{"type":"btn","data":{"down":False,"button":"left"}}])
    changes = sum(1 for a, b in zip(hs, hs[1:]) if a != b)
    print("scroll: %d dumps in %.2fs = %.1f dumps/s; frames that changed between dumps: %d (%.1f new frames/s, upper-bounded by the dump rate)" % (N, dt, N/dt, changes, changes/dt))
elif mode == "idle":
    t0 = time.time(); hs = [dump(i) for i in range(30)]; dt = time.time()-t0
    print("idle: %.1f dumps/s, changes %d" % (30/dt, sum(1 for a,b in zip(hs,hs[1:]) if a!=b)))
elif mode == "latency":
    x, y = float(sys.argv[2]), float(sys.argv[3]); base = dump(0)
    ev(pos(x, y)); ev([{"type":"btn","data":{"down":True,"button":"left"}}]); time.sleep(0.06)
    ev([{"type":"btn","data":{"down":False,"button":"left"}}]); t0 = time.time(); first = None; last = base; lastchg = None
    while time.time() - t0 < float(sys.argv[4]):
        h = dump(1)
        if h != last:
            if first is None: first = time.time() - t0
            lastchg = time.time() - t0; last = h
    print("tap: first frame change after %.2fs, last change at %.2fs" % (first or -1, lastchg or -1))
