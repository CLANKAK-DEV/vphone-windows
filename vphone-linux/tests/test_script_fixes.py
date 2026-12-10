"""Run the real scripts against fakes: no VM, no QEMU, no network, no Apple files. Linux/WSL only.

Each test copies a script into a throwaway tree with fake helpers (curl, sleep, vphoned.sh ...) on
PATH, so a script that would loop for ever or report success wrongly is caught by a short timeout.
"""
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def run(cmd, cwd, env=None, timeout=30):
    """Run in its own session; on a timeout kill the whole group and return code 124."""
    proc = subprocess.Popen(cmd, cwd=cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            start_new_session=True, text=True)
    try:
        out, _ = proc.communicate(timeout=timeout)
        return proc.returncode, out
    except subprocess.TimeoutExpired:
        os.killpg(proc.pid, 9)
        out, _ = proc.communicate()
        return 124, out


def write(path, text, mode=0o755):
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_text(text)
    Path(path).chmod(mode)


@unittest.skipUnless(shutil.which("bash"), "needs bash")
class ScriptFixTests(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp(prefix="vphone-script-tests-"))
        self.addCleanup(shutil.rmtree, self.dir, ignore_errors=True)
        self.bin = self.dir / "bin"
        write(self.bin / "sleep", "#!/bin/bash\nexit 0\n")  # no waiting in tests

    def env(self, **extra):
        return dict(os.environ, PATH=f"{self.bin}:{os.environ['PATH']}", **extra)

    # ---- create-vm.sh fetch(): a permanent error must end, a slow download must not ----
    def fetch(self, curl_body):
        text = (ROOT / "setup" / "create-vm.sh").read_text()
        block = re.search(r"^remote_size\(\) \{.*?^do_firmware\(\) \{", text, re.S | re.M).group(0)
        block = block.rsplit("do_firmware() {", 1)[0]
        write(self.dir / "harness.sh", 'log() { :; }\nwarn() { echo "WARN $*" >&2; }\n'
                                       'die() { echo "ERROR $*" >&2; exit 1; }\n' + block +
                                       '\nfetch "http://fake.invalid/f.ipsw" "$1"\necho FETCH-RETURNED\n')
        write(self.bin / "curl", curl_body)
        return run(["bash", str(self.dir / "harness.sh"), str(self.dir / "f.ipsw")], self.dir, self.env(), timeout=20)

    HEAD = ('#!/bin/bash\nfor a in "$@"; do [ "$a" = -sIL ] && { printf "HTTP/1.1 200 OK\\r\\nContent-Length: 100\\r\\n\\r\\n"; exit 0; }; done\n'
            'while [ $# -gt 0 ]; do [ "$1" = -o ] && out=$2; shift; done\n')

    def test_fetch_gives_up_on_a_permanent_error(self):
        code, out = self.fetch(self.HEAD + "exit 22\n")
        self.assertNotEqual(code, 124, "fetch() retried for ever on a 404/403")
        self.assertNotEqual(code, 0)
        self.assertNotIn("FETCH-RETURNED", out)

    def test_fetch_keeps_going_while_the_download_makes_progress(self):
        counter = self.dir / "count"
        body = self.HEAD + (
            f'n=$(cat "{counter}" 2>/dev/null || echo 0); n=$((n+1)); echo $n > "{counter}"\n'
            'head -c 5 /dev/zero >> "$out"\n'            # 5 bytes more every call
            '[ "$(stat -c %s "$out")" -ge 100 ] && exit 0\nexit 18\n')  # 20 calls, 19 of them "interrupted"
        code, out = self.fetch(body)
        self.assertEqual(code, 0, out)
        self.assertIn("FETCH-RETURNED", out)
        self.assertEqual((self.dir / "f.ipsw").stat().st_size, 100)

    # ---- boot-test.sh: exit codes and messages must tell the truth ----
    def boot_test(self, vphoned_mode):
        tree = self.dir / "tree"
        write(tree / "tools" / "boot-test.sh", (ROOT / "tools" / "boot-test.sh").read_text())
        write(tree / "run-vphone.sh", "#!/bin/bash\nexit 0\n")
        write(tree / "tools" / "vphoned.sh",
              '#!/bin/bash\nm=' + vphoned_mode + '\ncase "$2" in\n'
              '/v1/health) [ "$m" = down ] && exit 1; echo \'{"status":"ok"}\';;\n'
              '/v1/rpc) [ "$m" = ok ] && echo \'{"locked":false}\' || echo \'{"locked":true}\';;\nesac\n')
        return run(["bash", str(tree / "tools" / "boot-test.sh"), "t1", "3"], tree, self.env(VMDIR="vms/x"))

    def test_boot_test_vphoned_never_up_fails(self):
        code, out = self.boot_test("down")
        self.assertNotEqual(code, 0, out)
        self.assertNotIn("vphoned up", out)

    def test_boot_test_never_unlocked_fails(self):
        code, out = self.boot_test("locked")
        self.assertIn("not unlocked", out)
        self.assertNotEqual(code, 0, out)

    def test_boot_test_success(self):
        code, out = self.boot_test("ok")
        self.assertEqual(code, 0, out)
        self.assertIn("vphoned up", out)
        self.assertIn("unlocked", out)

    # ---- scroll-measure.sh: no data must not divide by zero; no /tmp/claude-1000 ----
    def test_scroll_measure_with_no_data(self):
        tree = self.dir / "tree"
        write(tree / "tools" / "scroll-measure.sh", (ROOT / "tools" / "scroll-measure.sh").read_text())
        write(tree / "tools" / "qmp.py", "#!/bin/bash\nexit 0\n")
        write(tree / "tools" / "thread-cpu.py", "")  # run as `python3 tools/thread-cpu.py`: prints nothing
        write(tree / "tools" / "screen-changed.py", '#!/bin/bash\necho "$@" >> "$(dirname "$0")/../screen-args.txt"\nexit 0\n')
        (tree / "runs" / "r1").mkdir(parents=True)
        (tree / "runs" / "r1" / "stderr.log").write_text("")
        code, out = run(["bash", str(tree / "tools" / "scroll-measure.sh"), "r1", "3"], tree, self.env(), timeout=30)
        self.assertNotIn("division by zero", out)
        self.assertEqual(code, 0, out)
        args = (tree / "screen-args.txt").read_text()
        self.assertNotIn("claude-1000", args)

    # ---- run-vphone.sh: a missing or unreadable config.plist must not end the script silently ----
    def test_run_vphone_without_config_plist_says_something(self):
        vm = self.dir / "vm"
        vm.mkdir()
        (vm / "ecid").write_text("0x1234\n")
        write(self.bin / "qemu-fake", '#!/bin/bash\necho "QEMU-STARTED $*"\n')
        code, out = run(["bash", str(ROOT / "run-vphone.sh"), str(vm)], self.dir,
                        self.env(QEMU=str(self.bin / "qemu-fake"), SMP="2", MEM="1G", CID="0"), timeout=30)
        self.assertIn("QEMU-STARTED", out, "the script ended before it reached QEMU; output: %r" % out)
        self.assertIn("AVPBooter.vresearch1.bin", out)  # the documented fallback ROM name

    # ---- import-vm.sh: a failed copy must not leave a folder that blocks the retry ----
    def import_vm(self, src, name="myphone"):
        tree = self.dir / "tree"
        write(tree / "tools" / "import-vm.sh", (ROOT / "tools" / "import-vm.sh").read_text())
        return run(["bash", str(tree / "tools" / "import-vm.sh"), str(src), name], tree, self.env(), timeout=60)

    def make_source(self, with_sep=True):
        src = self.dir / "src"
        src.mkdir(exist_ok=True)
        import plistlib
        ident = plistlib.dumps({"ECID": 0x1234})
        (src / "config.plist").write_bytes(plistlib.dumps({"machineIdentifier": ident, "romImages": {}}))
        for name in ("Disk.img", "nvram.bin", "AVPBooter.vresearch1.bin", "AVPSEPBooter.vresearch1.bin"):
            (src / name).write_bytes(b"x" * 100)
        if with_sep:
            (src / "SEPStorage").write_bytes(b"s" * 10)
        return src

    @unittest.skipUnless(shutil.which("rsync"), "needs rsync")
    def test_import_vm_a_failed_copy_can_be_retried(self):
        src = self.make_source(with_sep=False)
        (src / "AVPBooter.vresearch1.bin").unlink()  # a copy that fails halfway
        code, out = self.import_vm(src)
        self.assertNotEqual(code, 0, out)
        (src / "AVPBooter.vresearch1.bin").write_bytes(b"x" * 100)
        code, out = self.import_vm(src)
        self.assertNotIn("already exists", out)
        self.assertEqual(code, 0, out)
        self.assertTrue((self.dir / "tree" / "vms" / "myphone" / "ecid").exists())

    # ---- stuck.sh: with only a VM argument the VM path must not reach QEMU a second time ----
    def test_stuck_with_only_the_vm_argument(self):
        tree = self.dir / "tree"
        write(tree / "tools" / "stuck.sh", (ROOT / "tools" / "stuck.sh").read_text())
        write(tree / "run-vphone.sh", '#!/bin/bash\necho "$@" > "$(dirname "$0")/args.txt"\n')
        # A fake gdb: the real one would attach to whatever listens on the port and kill it.
        write(self.bin / "gdb", "#!/bin/bash\nexit 0\n")
        vm = self.dir / "vm"
        vm.mkdir()
        run(["bash", str(tree / "tools" / "stuck.sh"), str(vm)], tree, self.env(), timeout=20)
        args = (tree / "args.txt").read_text().split()
        self.assertEqual(args.count(str(vm)), 1, "the VM path was passed twice: %r" % args)

    # ---- dfu-diagnose.sh: the exporter that dfu-up.sh starts (absolute path) is "running" ----
    def test_dfu_diagnose_sees_the_exporter_started_with_an_absolute_path(self):
        exporter = self.dir / "tools" / "vusb-usbip.py"
        exporter.parent.mkdir(exist_ok=True)
        proc = subprocess.Popen(["bash", "-c", "sleep 30; true", "--", str(exporter)])  # cmdline names the exporter ("; true": no exec)
        self.addCleanup(proc.kill)
        tree = self.dir / "tree"
        write(tree / "tools" / "dfu-diagnose.sh", (ROOT / "tools" / "dfu-diagnose.sh").read_text())
        code, out = run(["bash", str(tree / "tools" / "dfu-diagnose.sh")], tree, os.environ.copy(), timeout=30)
        self.assertIn("USB/IP exporter: running", out)

    # ---- boot-test.sh: a run directory with a space reaches QEMU as one -qmp argument ----
    def test_boot_test_with_a_space_in_the_directory(self):
        tree = self.dir / "my tree"
        write(tree / "tools" / "boot-test.sh", (ROOT / "tools" / "boot-test.sh").read_text())
        write(tree / "run-vphone.sh", '#!/bin/bash\nprintf "%s\\n" "$@" > "$(dirname "$0")/args.txt"\n')
        write(tree / "tools" / "vphoned.sh", "#!/bin/bash\nexit 1\n")
        run(["bash", str(tree / "tools" / "boot-test.sh"), "t1", "3"], tree, self.env(VMDIR="vms/x"), timeout=20)
        args = (tree / "args.txt").read_text().splitlines()
        qmp = [a for a in args if a.startswith("unix:")]
        self.assertEqual(len(qmp), 1, "the -qmp value was split: %r" % args)
        self.assertTrue(qmp[0].endswith("qmp.sock,server,nowait"), qmp)

    # ---- install-ipa.py: the upload path in the URL must be percent-encoded ----
    def test_install_ipa_encodes_the_upload_path(self):
        import importlib.util
        import sys as _sys
        spec = importlib.util.spec_from_file_location("install_ipa", ROOT / "tools" / "install-ipa.py")
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        sent = []

        class FakeSocket:
            def __init__(self):
                self.buf = b""

            def sendall(self, data):
                self.buf += data
                sent.append(data)

            def recv(self, n):
                return b'HTTP/1.1 200 OK\r\nContent-Length: 13\r\n\r\n{"result":{}}'

            def close(self):
                pass

        mod.connect = lambda cid: FakeSocket()
        for name in ("My App.ipa", "Fish&Chips.ipa"):
            sent.clear()
            ipa = self.dir / name
            ipa.write_bytes(b"ipa")
            old = _sys.argv
            _sys.argv = ["install-ipa.py", str(ipa)]
            try:
                with self.subTest(name=name):
                    mod.main()
                    line = sent[0].split(b"\r\n", 1)[0].decode()
                    self.assertTrue(line.startswith("PUT /v1/files/content?path="), line)
                    target = line[len("PUT /v1/files/content?path="):-len(" HTTP/1.1")]
                    self.assertNotIn(" ", target, line)       # a space ends the request target
                    self.assertNotIn("&", target, line)       # an & would start another query parameter
                    from urllib.parse import unquote
                    self.assertEqual(unquote(target), "/var/root/Library/Caches/" + name)
            finally:
                _sys.argv = old

    # ---- make-bundle.py: ZERO_DISK=0 skips the placeholders, as its docstring says ----
    def test_make_bundle_zero_disk_skips_the_placeholders(self):
        for value, expect_disk in (("0", False), ("", True)):
            vm = self.dir / f"bundle-{value or 'unset'}"
            vm.mkdir()
            env = self.env(**({"ZERO_DISK": value} if value else {}))
            env.pop("ZERO_DISK", None) if not value else None
            code, out = run(["python3", "-I", str(ROOT / "setup" / "lib" / "make-bundle.py"), str(vm)], self.dir, env, timeout=30)
            self.assertEqual(code, 0, out)
            self.assertEqual((vm / "Disk.img").exists(), expect_disk, f"ZERO_DISK={value!r}: {out}")

    # ---- get-firmware.py: the cache name of an unrecognised cloudOS must not change per run ----
    def test_get_firmware_cache_name_is_stable(self):
        catalog = ('{"device": "iPhone17,3", "pairings": [{"ios": {"name": "iOS 27.0.1", "url": '
                   '"https://example.invalid/iPhone17,3_27.0.1_24A446_Restore.ipsw", "size": 1}, '
                   '"recommendedCloudOS": {"name": "something odd", "url": "https://example.invalid/opaque-hash-123", "size": 2}}]}')
        write(self.bin / "vc", "#!/bin/bash\necho '" + catalog + "'\n")
        names = set()
        for seed in ("1", "2", "3"):
            code, out = run(["python3", "-I", str(ROOT / "setup" / "lib" / "get-firmware.py"), str(self.bin / "vc"),
                             "iPhone17,3", "27.0.1"], self.dir, self.env(PYTHONHASHSEED=seed), timeout=30)
            self.assertEqual(code, 0, out)
            names.add([l for l in out.splitlines() if "cloudOS-unknown" in l][0].split("\t")[0])
        self.assertEqual(len(names), 1, "the cache name changes with every run: %r" % names)

    @unittest.skipUnless(shutil.which("rsync"), "needs rsync")
    def test_import_vm_works_without_sepstorage(self):
        code, out = self.import_vm(self.make_source(with_sep=False))
        self.assertEqual(code, 0, out)

    # ---- perf-tlb-share.sh: an empty perf.data must say so, not crash with a traceback ----
    def test_perf_tlb_share_with_no_samples(self):
        write(self.bin / "perf", "#!/bin/bash\nexit 0\n")  # `perf report` printing nothing
        data = self.dir / "perf.data"
        data.write_text("")
        code, out = run(["bash", str(ROOT / "tools" / "perf-tlb-share.sh"), str(data)], self.dir, self.env(), timeout=30)
        self.assertNotIn("Traceback", out)
        self.assertNotEqual(code, 0, out)
        self.assertIn("no samples", out)

    # ---- validate-run.sh: a missing validation.log must not print an empty error count ----
    def validate_run(self, log_text):
        tree = self.dir / "vtree"
        write(tree / "tools" / "validate-run.sh", (ROOT / "tools" / "validate-run.sh").read_text())
        write(tree / "tools" / "boot-test.sh", "#!/bin/bash\nexit 0\n")
        write(tree / "tools" / "vphoned.sh", "#!/bin/bash\necho '{}'\n")
        write(self.bin / "journalctl", "#!/bin/bash\nexit 0\n")
        if log_text is not None:
            write(tree / "runs" / "r1" / "validation.log", log_text, 0o644)
        return run(["bash", str(tree / "tools" / "validate-run.sh"), "r1", "3", "com.example.app"], tree, self.env(), timeout=30)

    def test_validate_run_without_a_log_says_so(self):
        code, out = self.validate_run(None)
        self.assertNotRegex(out, r"validation errors: *$", out)
        self.assertIn("validation.log", out.split("validation errors:")[-1])

    def test_validate_run_counts_errors(self):
        code, out = self.validate_run("Validation Error: a\nValidation Error: b\nnote\n")
        self.assertIn("validation errors: 2", out)

    # ---- set-scale.sh: a QEMU without guest-cid in its command line must not end the script silently ----
    def test_set_scale_without_guest_cid_in_the_command_line(self):
        import threading
        import time
        for cmd_extra, want in (("", "vsock CID 3"), (",guest-cid=5", "vsock CID 5")):
            with self.subTest(cmdline=cmd_extra or "no guest-cid"):
                tree = self.dir / ("stree" + str(len(cmd_extra)))
                vm = tree / "vms" / "x"
                vm.mkdir(parents=True)
                for name in ("nvram.bin", "Disk.img"):
                    (vm / name).write_bytes(b"")
                (vm / "gfx-res.3x").write_text("1290x2796\n")
                write(tree / "tools" / "set-scale.sh", (ROOT / "tools" / "set-scale.sh").read_text())
                write(tree / "tools" / "display-scale.py", "print('boot video (3x)')\n", 0o644)
                write(tree / "tools" / "guest-dt-scale.py", "", 0o644)
                pidfile = tree / "qemu.pid"
                write(tree / "tools" / "vphoned.sh",
                      f'#!/bin/bash\n[[ "$*" == *system.shutdown* ]] && kill $(cat "{pidfile}")\nexit 0\n')
                fake = self.dir / "fakebin"
                fake.mkdir(exist_ok=True)
                if not (fake / "qemu-system-aarch64").exists():
                    (fake / "qemu-system-aarch64").symlink_to(shutil.which("python3"))
                proc = subprocess.Popen([str(fake / "qemu-system-aarch64"), "-c", "import time; time.sleep(60)",
                                         f"file={vm}/Disk.img,format=raw{cmd_extra}"], start_new_session=True)
                threading.Thread(target=proc.wait, daemon=True).start()   # reap it, or kill -0 still sees a zombie
                pidfile.write_text(str(proc.pid))
                time.sleep(0.5)
                try:
                    code, out = run(["bash", str(tree / "tools" / "set-scale.sh"), "vms/x", "2"], tree, self.env(), timeout=30)
                finally:
                    if proc.poll() is None:
                        proc.kill()
                self.assertIn(want, out)
                self.assertEqual(code, 0, out)

    # ---- guest-get.py: a closed socket during the CONNECT handshake must end it, not spin ----
    def test_guest_get_stops_when_the_socket_closes_during_connect(self):
        import socket
        import threading
        vs = self.dir / "vs"
        vs.mkdir()
        srv = socket.socket(socket.AF_UNIX)
        srv.bind(str(vs / "7.sock"))
        srv.listen(1)

        def accept_and_close():
            c, _ = srv.accept()
            c.recv(64)          # take the CONNECT line, then close without answering
            c.close()
        threading.Thread(target=accept_and_close, daemon=True).start()
        self.addCleanup(srv.close)
        code, out = run(["python3", "-I", str(ROOT / "tools" / "guest-get.py"), "7", "/x", str(self.dir / "o")],
                        self.dir, self.env(VSOCK_DIR=str(vs)), timeout=8)
        self.assertNotEqual(code, 124, "guest-get.py spins on a closed connection")
        self.assertNotEqual(code, 0, out)

    # ---- restore-wait.sh: interrupting it must stop the restore tool it started ----
    def test_restore_wait_stops_the_tool_when_interrupted(self):
        import signal
        import time
        env = dict(os.environ)       # the real sleep: the tool must keep running until it is stopped
        proc = subprocess.Popen(["bash", str(ROOT / "tools" / "restore-wait.sh"), str(self.dir / "r.log"),
                                 "/bin/sleep", "7771"], env=env, start_new_session=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.addCleanup(subprocess.run, ["pkill", "-f", "^/bin/sleep 7771"])
        time.sleep(1.5)
        proc.send_signal(signal.SIGTERM)
        try:
            proc.wait(timeout=20)
        except subprocess.TimeoutExpired:
            proc.kill()
        time.sleep(1)
        left = subprocess.run(["pgrep", "-f", "^/bin/sleep 7771"], capture_output=True, text=True).stdout.split()
        self.assertEqual(left, [], "the restore tool is still running after the wrapper was terminated")

    # ---- dfu-stop.sh: a VM directory with a space in its name ----
    def test_dfu_stop_with_a_space_in_the_vm_path(self):
        import threading
        import time
        vm = self.dir / "my vm"
        vm.mkdir()
        (vm / "Disk.img").write_bytes(b"")
        fake = self.dir / "fakebin"
        fake.mkdir(exist_ok=True)
        if not (fake / "qemu-system-aarch64").exists():
            (fake / "qemu-system-aarch64").symlink_to(shutil.which("python3"))
        proc = subprocess.Popen([str(fake / "qemu-system-aarch64"), "-c", "import time; time.sleep(60)",
                                 f"file={vm}/Disk.img,format=raw"], start_new_session=True)
        threading.Thread(target=proc.wait, daemon=True).start()
        time.sleep(0.5)
        try:
            code, out = run(["bash", str(ROOT / "tools" / "dfu-stop.sh"), str(vm)], self.dir, self.env(), timeout=30)
            time.sleep(0.5)
            self.assertIsNotNone(proc.poll(), "the VM keeps running: " + out)
            self.assertIn("stopped QEMU", out)
        finally:
            if proc.poll() is None:
                proc.kill()

    # ---- new-vm.sh: bad arguments must not leave a half-made VM ----
    def test_new_vm_with_a_bad_ecid_leaves_nothing(self):
        tree = self.dir / "nvtree"
        write(tree / "tools" / "new-vm.sh", (ROOT / "tools" / "new-vm.sh").read_text())
        write(tree / "OpenAVB" / "OpenAVB.bin", "OpenBootROM: x\n", 0o644)
        write(tree / "OpenSEP" / "OpenSEP.bin", "sep\n", 0o644)
        for args, env in ((["zzzz"], {}), ([], {"MEM_GIB": "abc"})):
            vm = tree / ("vm-" + (args[0] if args else "mem"))
            code, out = run(["bash", str(tree / "tools" / "new-vm.sh"), str(vm)] + args, tree, self.env(**env), timeout=30)
            with self.subTest(args=args, env=env):
                self.assertNotEqual(code, 0, out)
                self.assertFalse(vm.exists(), "a half-made VM was left behind: " + out)

    # ---- scroll-bench.sh: a failed boot must stop it ----
    def test_scroll_bench_stops_when_the_boot_fails(self):
        tree = self.dir / "sbtree"
        write(tree / "tools" / "scroll-bench.sh", (ROOT / "tools" / "scroll-bench.sh").read_text())
        write(tree / "tools" / "boot-test.sh", "#!/bin/bash\necho 'fatal t=3'\nexit 1\n")
        write(tree / "tools" / "scroll-measure.sh", "#!/bin/bash\necho MEASURE-RAN\n")
        code, out = run(["bash", str(tree / "tools" / "scroll-bench.sh"), "r1", "3"], tree, self.env(), timeout=30)
        self.assertNotIn("MEASURE-RAN", out)
        self.assertNotEqual(code, 0, out)

    # ---- start-vm.sh: a launcher that dies at once is reported at once; --cid needs a value ----
    def test_start_vm_reports_a_dead_launcher_at_once(self):
        src = self.dir / "svsrc"
        write(src / "run-vphone.sh", "#!/bin/bash\necho 'ecid: No such file' >&2\nexit 1\n")
        dev = self.dir / "svdev"
        (dev / "a").mkdir(parents=True)
        (dev / "a" / "Disk.img").write_bytes(b"")
        sleeps = self.dir / "sleeps"
        write(self.bin / "sleep", f'#!/bin/bash\necho "$@" >> "{sleeps}"\nexit 0\n')
        env = self.env(VSETUP_SRC=str(src), VSETUP_DEVICES=str(dev))
        code, out = run(["bash", str(ROOT / "setup" / "start-vm.sh"), "--no-unlock", "a"], self.dir, env, timeout=30)
        self.assertNotEqual(code, 0, out)
        self.assertIn("QEMU did not start", out)
        waited = len(sleeps.read_text().split("\n")) - 1 if sleeps.exists() else 0
        self.assertLess(waited, 10, f"waited {waited} times for a launcher that had already exited")
        code, out = run(["bash", str(ROOT / "setup" / "start-vm.sh"), "--cid"], self.dir, env, timeout=30)
        self.assertNotIn("unbound variable", out)

    # ---- perf-apps.sh: no hard-wired /tmp/claude-1000 ----
    def test_perf_apps_default_output_dir_is_private(self):
        tree = self.dir / "patree"
        write(tree / "tools" / "perf-apps.sh", (ROOT / "tools" / "perf-apps.sh").read_text())
        write(tree / "tools" / "boot-test.sh", "#!/bin/bash\necho booted\n")
        tmp = self.dir / "tmp"
        tmp.mkdir()
        code, out = run(["bash", str(tree / "tools" / "perf-apps.sh"), "r1", "3"], tree,
                        self.env(TMPDIR=str(tmp), PERF_OUT=""), timeout=30)
        self.assertFalse(Path("/tmp/claude-1000/perf-apps").exists() and not list(tmp.iterdir()),
                         "the output went to the hard-wired /tmp/claude-1000")
        self.assertTrue(list(tmp.iterdir()), "no output folder was made under $TMPDIR: " + out)

    # ---- pin-threads.sh / json_query.py: say what is wrong ----
    def test_pin_threads_with_no_such_process(self):
        code, out = run(["bash", str(ROOT / "tools" / "pin-threads.sh"), "999999", "show"], self.dir, self.env(), timeout=30)
        self.assertNotEqual(code, 0, out)
        self.assertIn("no process", out)

    def test_json_query_without_arguments_prints_usage(self):
        code, out = run(["python3", "-I", str(ROOT / "setup" / "lib" / "json_query.py")], self.dir, self.env(), timeout=30)
        self.assertNotIn("Traceback", out)
        self.assertNotEqual(code, 0, out)

    # ---- im4p_payload.py: a failed LZFSE decode must not write an empty file and exit 0 ----
    def run_im4p(self, decoded):
        import ctypes
        import runpy
        import sys as _sys
        payload = b"bvx2" + b"\0" * 8
        buf = b"\x30" + bytes([2 + len(payload)]) + b"\x04" + bytes([len(payload)]) + payload
        src, dst = self.dir / "in.im4p", self.dir / "out.bin"
        src.write_bytes(buf)
        dst.unlink(missing_ok=True)

        class Lib:
            pass

        def decode(out, outlen, inp, inlen, scratch):
            if decoded:
                ctypes.memmove(out, decoded, len(decoded))
            return len(decoded)
        lib = Lib()
        lib.lzfse_decode_buffer = decode
        old_cdll, old_argv = ctypes.CDLL, _sys.argv
        ctypes.CDLL = lambda *a, **k: lib
        _sys.argv = ["im4p_payload.py", str(src), str(dst)]
        try:
            runpy.run_path(str(ROOT / "tools" / "im4p_payload.py"), run_name="__main__")
            return 0, dst
        except SystemExit as e:
            return (e.code if e.code is not None else 0), dst
        finally:
            ctypes.CDLL, _sys.argv = old_cdll, old_argv

    def test_im4p_payload_reports_a_failed_decode(self):
        code, dst = self.run_im4p(b"")
        self.assertNotEqual(code, 0)
        self.assertFalse(dst.exists() and dst.stat().st_size == 0, "an empty output file was written")

    def test_im4p_payload_writes_the_decoded_bytes(self):
        code, dst = self.run_im4p(b"hello world")
        self.assertEqual(code, 0)
        self.assertEqual(dst.read_bytes(), b"hello world")

    # ---- guest-read.py: the file must arrive intact and without holding five copies of it ----
    def run_guest_read(self, size):
        reply = self.dir / "reply.bin"
        data = os.urandom(size)
        import base64
        import json
        body = json.dumps({"id": 1, "result": {"content": base64.b64encode(data).decode(), "size": size}})
        body = body.replace("/", "\\/").encode()          # vphoned's JSON escapes slashes
        reply.write_bytes(b"HTTP/1.1 200 OK\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
        del body
        driver = self.dir / "driver.py"
        driver.write_text(
            "import resource, runpy, socket, sys\n"
            "reply = open(sys.argv[1], 'rb').read()\n"
            "class Fake:\n"
            "    pos = 0\n"
            "    def setsockopt(self, *a): pass\n"
            "    def connect(self, *a): pass\n"
            "    def settimeout(self, *a): pass\n"
            "    def sendall(self, *a): pass\n"
            "    def recv(self, n):\n"
            "        c = reply[self.pos:self.pos + n]; self.pos += n; return c\n"
            "socket.socket = lambda *a, **k: Fake()\n"
            "before = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss\n"
            "sys.argv = ['guest-read.py', '3', '/x', sys.argv[2]]\n"
            "runpy.run_path(sys.argv[0] if False else %r, run_name='__main__')\n"
            "print('PEAK_KB', resource.getrusage(resource.RUSAGE_SELF).ru_maxrss - before)\n"
            % str(ROOT / "tools" / "guest-read.py"))
        out = self.dir / "got.bin"
        code, text = run(["python3", "-I", str(driver), str(reply), str(out)], self.dir, self.env(), timeout=120)
        self.assertEqual(code, 0, text)
        self.assertEqual(out.read_bytes(), data)
        return int(re.search(r"PEAK_KB (\d+)", text).group(1)) * 1024

    def test_guest_read_keeps_the_file_and_the_memory_down(self):
        size = 48 << 20
        peak = self.run_guest_read(size)
        # The peak counted here is what the script adds on top of the reply the fake socket
        # already holds: 2.6x the file size before, 0.3x after (48 MiB file, WSL Ubuntu).
        print(f"\nguest-read.py: {size >> 20} MiB file, extra peak {peak / size:.1f}x its size")
        self.assertLess(peak / size, 1.5, "too many copies of the reply are held at once")

    # ---- vusb-usbip.py: the exporter must stop when QEMU closes the chardev ----
    def test_exporter_exits_when_the_chardev_closes(self):
        import socket
        import struct
        import threading
        import time
        sock_path = self.dir / "vusb.sock"
        srv = socket.socket(socket.AF_UNIX)
        srv.bind(str(sock_path))
        srv.listen(1)
        self.addCleanup(srv.close)
        close_now = threading.Event()
        dev = bytes([18, 1, 0, 2, 0, 0, 0, 64, 0xac, 0x05, 0xa8, 0x12, 0, 1, 1, 2, 3, 1])
        cfg = bytes([9, 2, 9, 0, 0, 1, 0, 0x80, 50])

        def fake_qemu():
            c, _ = srv.accept()

            def reply(code, ep, data=b""):
                m = bytes([code, ep]) + data
                c.sendall(struct.pack("<I", len(m)) + m)
            buf = b""
            while not close_now.is_set():
                c.settimeout(0.2)
                try:
                    d = c.recv(4096)
                except socket.timeout:
                    continue
                if not d:
                    break
                buf += d
                while len(buf) >= 6:
                    n, ep, typ = struct.unpack_from("<IBB", buf)
                    if len(buf) < 6 + n:
                        break
                    pl = buf[6:6 + n]
                    buf = buf[6 + n:]
                    if typ == 2:
                        reply(4, 0)
                    elif typ == 1 and ep == 0:
                        w = struct.unpack_from("<H", pl, 6)[0]
                        v = struct.unpack_from("<H", pl, 2)[0]
                        reply(1, 0, (dev if v == 0x100 else cfg)[:w])
            c.close()
        threading.Thread(target=fake_qemu, daemon=True).start()
        probe = socket.socket()
        probe.bind(("127.0.0.1", 0))
        port = probe.getsockname()[1]
        probe.close()
        proc = subprocess.Popen(["python3", "-I", "-u", str(ROOT / "tools" / "vusb-usbip.py"), str(sock_path),
                                 "--port", str(port)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                                start_new_session=True)
        self.addCleanup(lambda: proc.poll() is None and os.killpg(proc.pid, 9))
        up = threading.Event()
        lines = []

        def read():
            for line in proc.stdout:
                lines.append(line)
                if "listening" in line:
                    up.set()
        reader = threading.Thread(target=read, daemon=True)
        reader.start()
        self.assertTrue(up.wait(20), "the exporter did not come up against the fake QEMU: " + "".join(lines))
        close_now.set()
        deadline = time.time() + 10
        while proc.poll() is None and time.time() < deadline:
            time.sleep(0.2)
        self.assertIsNotNone(proc.poll(), "the exporter is still running after QEMU closed the chardev")
        # A real run (restore of a phone, 2026-12-10) ended in "BrokenPipeError" from the final
        # writer.wait_closed(): QEMU was gone, so closing the chardev's writer failed. Stopping
        # because QEMU left is the normal end, not an error.
        reader.join(5)
        output = "".join(lines)
        self.assertNotIn("Traceback", output, output)
        self.assertEqual(proc.returncode, 0, output)

    def test_exporter_closing_the_chardev_writer_survives_a_dead_qemu(self):
        # QEMU killed (SIGTERM) while the exporter still has data for its socket: closing the writer
        # raised BrokenPipeError and the exporter ended with a traceback (seen in a real restore).
        import asyncio
        import importlib.util
        spec = importlib.util.spec_from_file_location("vusb_usbip", ROOT / "tools" / "vusb-usbip.py")
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        class DeadWriter:
            closed = False

            def close(self):
                self.closed = True

            async def wait_closed(self):
                raise BrokenPipeError(32, "Broken pipe")
        writer = DeadWriter()
        asyncio.run(module.close_writer(writer))
        self.assertTrue(writer.closed)

    # ---- firstfault.py: no wait for a QEMU that never started; no temp folder left; a short log ----
    def firstfault(self, run_vphone):
        tree = self.dir / "fftree"
        write(tree / "tools" / "firstfault.py", (ROOT / "tools" / "firstfault.py").read_text())
        write(tree / "run-vphone.sh", run_vphone)
        vm = tree / "vm"
        vm.mkdir(exist_ok=True)
        tmp = self.dir / "fftmp"
        tmp.mkdir(exist_ok=True)
        code, out = run(["python3", "-I", str(tree / "tools" / "firstfault.py"), str(vm), "--n", "1"], tree,
                        self.env(TMPDIR=str(tmp)), timeout=20)
        return code, out, tmp

    def test_firstfault_does_not_wait_for_a_qemu_that_never_started(self):
        code, out, tmp = self.firstfault("#!/bin/bash\nexit 1\n")
        self.assertNotEqual(code, 124, "firstfault.py waits for ever for a FIFO nobody opens")
        self.assertEqual(list(tmp.iterdir()), [], "the temp folder was left behind")

    def test_firstfault_handles_a_log_that_ends_after_the_fault(self):
        code, out, tmp = self.firstfault('#!/bin/bash\n{ echo "Guarded Execution Enter"; echo "Taking exception 3 [Data Abort]"; echo x1; } > "$LOG"\n')
        self.assertEqual(code, 0, out)
        self.assertIn("Taking exception 3", out)
        self.assertNotIn("StopIteration", out)
        self.assertEqual(list(tmp.iterdir()), [])

    # ---- setup.sh --workdir: it must not point the sources at a folder nothing creates ----
    def test_setup_workdir_leaves_the_sources_alone(self):
        fake_src = self.dir / "fake-src"
        fake_src.mkdir()
        home = self.dir / "home"
        home.mkdir()
        code, out = run(["bash", str(ROOT / "setup" / "setup.sh"), "sources", "--workdir", str(self.dir / "wd")],
                        self.dir, self.env(HOME=str(home), VSETUP_SRC=str(fake_src)), timeout=60)
        self.assertNotIn("wd/src", out)
        self.assertIn(str(fake_src), out)

    # ---- create-vm.sh: a resume without --cid must keep the CID the VM was made with ----
    def create_vm_cid(self, existing, env_cid=None):
        text = (ROOT / "setup" / "create-vm.sh").read_text()
        block = re.search(r"^NAME=\$\{NAME:-vphone-.*?(?=^# iOS 27 does not)", text, re.S | re.M).group(0)
        dev = self.dir / f"cvdev-{existing}-{env_cid}"
        vm = dev / "vphone-iPhone17-3-270"
        vm.mkdir(parents=True)
        if existing:
            (vm / "cid").write_text(existing + "\n")
        defaults = re.search(r"^SCALE=\$\{SCALE:-1\}.*$", text, re.M).group(0)   # where CID gets its default
        write(self.dir / "cv.sh", 'DEVICE="iPhone17,3" IOS="27.0"\n' + defaults + '\n'
                                  f'VSETUP_DEVICES="{dev}"\n' + block + '\ncat "$VM/cid"\n')
        env = {k: v for k, v in self.env().items() if k not in ("CID", "NAME")}   # WSL exports NAME=<hostname>
        if env_cid:
            env["CID"] = env_cid
        code, out = run(["bash", str(self.dir / "cv.sh")], self.dir, env, timeout=30)
        self.assertEqual(code, 0, out)
        return out.strip()

    def test_create_vm_keeps_the_recorded_cid_on_a_resume(self):
        self.assertEqual(self.create_vm_cid("7"), "7")
        self.assertEqual(self.create_vm_cid("7", env_cid="9"), "9")   # an explicit one still wins
        self.assertEqual(self.create_vm_cid(None), "3")

    # ---- ssh-ramdisk-trustcache.py: a stock file with two strings is a clean error, not IndexError ----
    def test_trustcache_with_too_few_strings(self):
        import runpy
        import sys as _sys

        def tlv(tag, value):
            return bytes([tag, len(value)]) + value
        body = tlv(0x16, b"IM4P") + tlv(0x16, b"rtsc") + tlv(0x04, b"\0" * 24)
        stock = self.dir / "stock.im4p"
        stock.write_bytes(tlv(0x30, body))
        old = _sys.argv
        _sys.argv = ["ssh-ramdisk-trustcache.py", str(stock), str(self.dir), str(self.dir / "out.im4p")]
        try:
            with self.assertRaises(SystemExit) as caught:
                runpy.run_path(str(ROOT / "tools" / "ssh-ramdisk-trustcache.py"), run_name="__main__")
        finally:
            _sys.argv = old
        self.assertIn("unexpected stock rtsc DER shape", str(caught.exception.code))


if __name__ == "__main__":
    unittest.main()
