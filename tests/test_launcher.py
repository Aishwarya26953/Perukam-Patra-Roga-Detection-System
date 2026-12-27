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
            (web / "flutter_bootstrap.js").unlink()
            self.assertTrue(app.needs_build(root))

    @patch.object(sys, "argv", ["start_laptop.py", "--no-browser"])
    @patch.object(app, "needs_build", return_value=False)
    @patch.object(app, "running", return_value=True)
    @patch.object(app, "AppServer")
    def test_second_launch(self, server, running, needs_build):
        app.main()
        server.assert_not_called()

    def test_launcher_identity(self):
        with app.AppServer((app.HOST, 0), app.AppFiles) as server:

            thread = threading.Thread(target=server.serve_forever)
            thread.start()
            try:
                with patch.object(app, "PORT", server.server_port):
                    self.assertTrue(app.running())
            finally:
                server.shutdown()
                thread.join()
