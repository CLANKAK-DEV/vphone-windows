import socket, json, sys, time
s = socket.create_connection(("127.0.0.1", 4455)); f = s.makefile("rw"); f.readline()
def cmd(c, **a):
    f.write(json.dumps({"execute": c, "arguments": a} if a else {"execute": c}) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r: return r
cmd("qmp_capabilities")
x, y = float(sys.argv[1]), float(sys.argv[2])
cmd("input-send-event", events=[{"type":"abs","data":{"axis":"x","value":int(x*32767)}},{"type":"abs","data":{"axis":"y","value":int(y*32767)}}])
time.sleep(0.05)
cmd("input-send-event", events=[{"type":"btn","data":{"down":True,"button":"left"}}]); time.sleep(0.08)
cmd("input-send-event", events=[{"type":"btn","data":{"down":False,"button":"left"}}])
time.sleep(float(sys.argv[3]))
print(cmd("screendump", filename=sys.argv[4], format="png"))
