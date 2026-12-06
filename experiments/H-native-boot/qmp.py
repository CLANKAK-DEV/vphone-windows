import socket, json, sys
s = socket.create_connection(("127.0.0.1", 4455)); f = s.makefile("rw")
f.readline(); 
def cmd(c, **a):
    f.write(json.dumps({"execute": c, "arguments": a} if a else {"execute": c}) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r: return r
cmd("qmp_capabilities")
c = sys.argv[1]; a = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}
print(json.dumps(cmd(c, **a))[:1500])
