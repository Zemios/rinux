"""Host runner tests. These fixtures never count as a guest boot."""
import contextlib
import io
import os
import shutil
import subprocess as sp
import sys
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[2] / "scripts"
sys.path.insert(0, str(SCRIPTS))
from run_guest import check_http


class EnvironmentTests(unittest.TestCase):
    def test_missing_kernel_blocks_guest_instead_of_passing(self):
        with tempfile.TemporaryDirectory() as root:
            env = dict(os.environ, RINUX_HOME=root, RINUX_ACCEL="tcg")
            result = sp.run([sys.executable, "-B", SCRIPTS / "run_guest.py", "netlink-newaddr"],
                            capture_output=True, text=True, env=env)
            self.assertEqual(result.returncode, 2)
            self.assertIn("BLOCKED: missing build/kernel.elf", result.stderr)
            self.assertNotIn("PASS", result.stdout)

    def test_invalid_repro_is_not_a_path(self):
        result = sp.run(["bash", SCRIPTS / "repro.sh", "../elsewhere"],
                        capture_output=True, text=True)
        self.assertEqual(result.returncode, 2)
        self.assertIn("Unknown kernel regression", result.stderr)


@unittest.skipUnless(shutil.which("curl"), "curl unavailable for loopback fixtures")
class HttpTests(unittest.TestCase):
    def run_http(self, responses):
        class Handler(BaseHTTPRequestHandler):
            def do_GET(self):
                code, body = responses.pop(0)
                self.send_response(code)
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *args):
                pass

        with HTTPServer(("127.0.0.1", 0), Handler) as server, tempfile.TemporaryDirectory() as tmp:
            thread = threading.Thread(target=server.serve_forever, args=(0.02,))
            thread.start()
            try:
                with contextlib.redirect_stdout(io.StringIO()):
                    check_http(server.server_port, Path(tmp))
            finally:
                server.shutdown()
                thread.join()

    def test_two_successes(self):
        responses = [(200, b"HTTP_BODY_OK\n")] * 2
        self.run_http(responses)
        self.assertFalse(responses)

    def test_one_success_is_not_enough(self):
        ok = (200, b"HTTP_BODY_OK\n")
        for bad in ((503, ok[1]), (200, b"other"), (200, b"HTTP_BODY_OK\n\n")):
            for pair in ([bad, ok], [ok, bad]):
                with self.subTest(responses=pair), self.assertRaises(ValueError):
                    self.run_http(pair.copy())


if __name__ == "__main__":
    unittest.main()
