import socket, json, sys, time
s = socket.create_connection(("127.0.0.1", 4455)); f = s.makefile("rw"); f.readline()
def cmd(c, **a):
    f.write(json.dumps({"execute": c, "arguments": a} if a else {"execute": c}) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r: return r
cmd("qmp_capabilities")
def ev(evs): 
    r = cmd("input-send-event", events=evs)
    if "error" in r: print(r); sys.exit(1)
def pos(x, y): return [{"type":"abs","data":{"axis":"x","value":int(x*32767)}},{"type":"abs","data":{"axis":"y","value":int(y*32767)}}]
def btn(d): return [{"type":"btn","data":{"down":d,"button":"left"}}]
x0,y0,x1,y1 = map(float, sys.argv[1:5]); steps = 40
ev(pos(x0,y0)); time.sleep(0.05); ev(btn(True)); time.sleep(0.05)
for i in range(1, steps+1):
    ev(pos(x0+(x1-x0)*i/steps, y0+(y1-y0)*i/steps)); time.sleep(0.015)
ev(btn(False)); time.sleep(float(sys.argv[5]) if len(sys.argv)>5 else 2.5)
print(cmd("screendump", filename=sys.argv[6] if len(sys.argv)>6 else "D:/github/vphone-windows/_work/shot3.png", format="png"))
