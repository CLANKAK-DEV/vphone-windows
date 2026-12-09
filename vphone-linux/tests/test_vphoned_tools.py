"""Run tools/vphoned.sh and tools/vphoned-update.sh against fakes. Linux/WSL only.

No VM, no socat: vphoned.sh gets a fake `socat` that records what it was sent, and
vphoned-update.sh talks to a fake guest on the Unix socket it uses for `VSOCK=uds`.
"""
import os
import shutil
import socket
import subprocess
import tempfile
import threading
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[1] / "tools"


@unittest.skipUnless(shutil.which("bash") and shutil.which("sha256sum"), "needs bash")
class VphonedToolTests(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="vphoned-tools-")
        self.addCleanup(shutil.rmtree, self.dir, ignore_errors=True)

    # ---- vphoned.sh: Content-Length must count bytes, not characters ----
    def test_content_length_counts_bytes(self):
        fake = Path(self.dir, "bin")
        fake.mkdir()
        sent = Path(self.dir, "sent")
        socat = fake / "socat"
        socat.write_text(f'#!/bin/bash\ncat > "{sent}"\nprintf \'HTTP/1.1 200 OK\\r\\n\\r\\nok\'\n')
        socat.chmod(0o755)
        body = '{"text":"héllo ✓"}'
        env = dict(os.environ, PATH=f"{fake}:{os.environ['PATH']}", LANG="C.UTF-8", LC_ALL="C.UTF-8",
                   VSOCK_DIR=self.dir)
        done = subprocess.run(["bash", str(TOOLS / "vphoned.sh"), "POST", "/v1/rpc", body],
                              env=env, capture_output=True, timeout=20)
        self.assertEqual(done.returncode, 0, done.stderr)
        raw = sent.read_bytes()
        head, _, payload = raw.partition(b"\r\n\r\n")
        length = int(next(line.split(b":")[1] for line in head.split(b"\r\n")
                          if line.lower().startswith(b"content-length")))
        self.assertEqual(payload, body.encode("utf-8"))
        self.assertEqual(length, len(payload))

    # ---- vphoned-update.sh: a guest that hangs up early must not hang the tool ----
    def serve(self, reply):
        path = os.path.join(self.dir, "3.sock")
        server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        server.bind(path)
        server.listen(1)
        self.addCleanup(server.close)

        def run():
            conn, _ = server.accept()
            with conn:
                buf = b""
                while not buf.endswith(b"\n"):
                    buf += conn.recv(1)
                conn.sendall(b"OK 1\n")
                buf = b""
                while b"\r\n\r\n" not in buf:
                    buf += conn.recv(65536)
                head, _, rest = buf.partition(b"\r\n\r\n")
                need = int(next(line.split(b":")[1] for line in head.split(b"\r\n")
                                if line.lower().startswith(b"content-length")))
                while len(rest) < need:
                    rest += conn.recv(65536)
                conn.sendall(reply)

        threading.Thread(target=run, daemon=True).start()

    def run_update(self):
        binary = Path(self.dir, "vphoned")
        binary.write_bytes(b"binary" * 100)
        fake = Path(self.dir, "bin")
        fake.mkdir(exist_ok=True)
        socat = fake / "socat"
        socat.write_text("#!/bin/bash\ncat > /dev/null\nprintf 'HTTP/1.1 200 OK\\r\\n\\r\\n{}'\n")
        socat.chmod(0o755)
        env = dict(os.environ, PATH=f"{fake}:{os.environ['PATH']}", VSOCK_DIR=self.dir)
        proc = subprocess.Popen(["bash", str(TOOLS / "vphoned-update.sh"), "-c", "3", str(binary)],
                                env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                start_new_session=True)
        try:
            out, err = proc.communicate(timeout=25)
        except subprocess.TimeoutExpired:
            os.killpg(proc.pid, 9)  # also the python3 child, which would spin forever
            proc.communicate()
            raise
        return subprocess.CompletedProcess(proc.args, proc.returncode, out, err)

    def test_update_succeeds_on_full_reply(self):
        self.serve(b'HTTP/1.1 200 OK\r\nContent-Length: 11\r\n\r\n{"ok":true}')
        done = self.run_update()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn(b"uploaded 600 bytes", done.stdout)

    def test_update_fails_when_guest_closes_before_headers(self):
        self.serve(b"")
        try:
            done = self.run_update()
        except subprocess.TimeoutExpired:
            self.fail("vphoned-update.sh hung after the guest closed the connection")
        self.assertNotEqual(done.returncode, 0)

    def test_update_fails_when_guest_closes_mid_body(self):
        self.serve(b"HTTP/1.1 200 OK\r\nContent-Length: 50\r\n\r\nabc")
        try:
            done = self.run_update()
        except subprocess.TimeoutExpired:
            self.fail("vphoned-update.sh hung after the guest closed the connection")
        self.assertNotEqual(done.returncode, 0)


if __name__ == "__main__":
    unittest.main()
