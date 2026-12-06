# Continuous up/down flick scrolling for N seconds, no screenshots.
import socket, json, sys, time
s = socket.create_connection(("127.0.0.1", 4455)); f = s.makefile("rw"); f.readline()
def cmd(c, **a):
    f.write(json.dumps({"execute": c, "arguments": a} if a else {"execute": c}) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r: return r
cmd("qmp_capabilities")
def ev(e): cmd("input-send-event", events=e)
def pos(x, y): return [{"type":"abs","data":{"axis":"x","value":int(x*32767)}},{"type":"abs","data":{"axis":"y","value":int(y*32767)}}]
def btn(d): return [{"type":"btn","data":{"down":d,"button":"left"}}]
def flick(y0, y1, steps=24):
    ev(pos(0.5, y0)); time.sleep(0.03); ev(btn(True)); time.sleep(0.03)
    for i in range(1, steps+1):
        ev(pos(0.5, y0+(y1-y0)*i/steps)); time.sleep(0.012)
    ev(btn(False))
dur = float(sys.argv[1]) if len(sys.argv) > 1 else 10
end = time.time() + dur; k = 0
while time.time() < end:
    a, b = (0.75, 0.35) if (k // 3) % 2 == 0 else (0.35, 0.75)
    flick(a, b); time.sleep(0.45); k += 1
