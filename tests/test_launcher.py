import http.client
import os
import sys
import tempfile
import threading
import unittest
from pathlib import Path
from unittest.mock import patch

import start_laptop as app


class LauncherTests(unittest.TestCase):
    def test_bundle_and_source_changes(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            web = root / "build/web"
            self.assertTrue(app.needs_build(root))
            for name in app.REQUIRED:
                file = web / name
                file.parent.mkdir(parents=True, exist_ok=True)
                file.touch()
            self.assertFalse(app.needs_build(root))
            source = root / "lib/main.dart"
            source.parent.mkdir()
            source.touch()
            later = (web / "main.dart.js").stat().st_mtime + 10
            os.utime(source, (later, later))
            self.assertTrue(app.needs_build(root))
            source.unlink()
            (web / app.MODEL).unlink()
            self.assertTrue(app.needs_build(root))

    @patch.object(sys, "argv", ["start_laptop.py", "--no-browser"])
    @patch.object(app, "needs_build", return_value=False)
    @patch.object(app, "running", return_value=True)
    @patch.object(app, "AppServer")
    def test_second_launch(self, server, running, needs_build):
        app.main()
        server.assert_not_called()

    def test_local_inference(self):
        with app.AppServer((app.HOST, 0), app.AppFiles) as server:
            server.predict = lambda data: b"scores"
            thread = threading.Thread(target=server.serve_forever)
            thread.start()

            def post(data, origin=app.ORIGIN):
                client = http.client.HTTPConnection(*server.server_address, timeout=5)
                try:
                    client.request("POST", "/api/offline/predict", data, {
                        "Host": f"{app.HOST}:{app.PORT}", "Origin": origin,
                        "Content-Type": "application/octet-stream",
                    })
                    response = client.getresponse()
                    return response.status, response.read()
                finally:
                    client.close()

            try:
                self.assertEqual(post(b"", "https://example.org")[0], 403)
                self.assertEqual(post(b"short")[0], 400)
                self.assertEqual(post(bytes(app.TENSOR_BYTES)), (200, b"scores"))
                server.predict = None
                self.assertEqual(post(b"")[0], 503)
            finally:
                server.shutdown()
                thread.join()
