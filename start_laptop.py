"""Build and serve the project's Flutter app on the laptop's loopback interface."""
import argparse
import http.client
import shutil
import subprocess
import threading
import webbrowser
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PROJECT = Path(__file__).resolve().parent
APP = PROJECT / "plant_detect_pro"
WEB = APP / "build" / "web"
HOST, PORT = "127.0.0.1", 5175
ORIGIN = f"http://{HOST}:{PORT}"
MODEL = "assets/assets/model.onnx"
REQUIRED = (
    "index.html", "main.dart.js", "flutter_bootstrap.js", "offline.js", MODEL,
    "canvaskit/canvaskit.wasm", "ort/ort.wasm.min.js",
    "ort/ort-wasm-simd-threaded.mjs", "ort/ort-wasm-simd-threaded.wasm",
)
TENSOR_BYTES = 3 * 224 * 224 * 4


def needs_build(app):
    web = app / "build" / "web"
    if any(not (web / name).is_file() for name in REQUIRED):
        return True
    built = (web / "main.dart.js").stat().st_mtime_ns
    inputs = [app / "pubspec.yaml", app / "pubspec.lock"]
    for directory in ("lib", "assets", "web"):
        inputs.extend(p for p in (app / directory).rglob("*") if p.is_file())
    return any(p.is_file() and p.stat().st_mtime_ns > built for p in inputs)


def build(target):
    flutter = shutil.which("flutter")
    if not flutter:
        raise SystemExit("Install Flutter and add it to PATH to build the app.")
    def run(*args):
        subprocess.run([flutter, *args], cwd=APP, check=True)

    packages = APP / ".dart_tool/package_config.json"
    if not packages.exists() or any(
        path.stat().st_mtime_ns > packages.stat().st_mtime_ns
        for path in (APP / "pubspec.yaml", APP / "pubspec.lock") if path.exists()
    ):
        run("pub", "get")
    if target == "web":
        run("build", "web", "--no-pub", "--no-web-resources-cdn")
        if not all((WEB / name).is_file() for name in REQUIRED):
            raise SystemExit("Incomplete laptop build. Check Flutter's build output.")
    else:
        run("build", "apk", "--no-pub", "--release")
        apk = APP / "build/app/outputs/flutter-apk/app-release.apk"
        print("Install this APK on Android:", apk)


def load_predictor():
    try:
        import cv2
        import numpy as np
    except (ImportError, OSError):
        return None
    try:
        model = cv2.dnn.readNetFromONNX(str(WEB / MODEL))
    except cv2.error:
        return None
    lock = threading.Lock()

    def predict(data):
        pixels = np.frombuffer(data, dtype="<f4").reshape(1, 3, 224, 224)
        if not np.isfinite(pixels).all() or np.abs(pixels).max() > 1.001:
            raise ValueError("Invalid image data")
        with lock:
            model.setInput(pixels)
            return model.forward().astype("<f4").tobytes()

    return predict


class AppServer(ThreadingHTTPServer):
    # Windows can otherwise bind multiple listeners to the same port.
    allow_reuse_address = False


class AppFiles(SimpleHTTPRequestHandler):
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map,
                      ".wasm": "application/wasm", ".mjs": "text/javascript"}

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def do_POST(self):
        if self.path != "/api/offline/predict":
            return self.send_error(404)
        if (self.headers.get("Host") != f"{HOST}:{PORT}" or
                self.headers.get("Origin", ORIGIN) != ORIGIN):
            return self.send_error(403)
        if self.server.predict is None:
            return self.send_error(503)
        if (self.headers.get_content_type() != "application/octet-stream" or
                self.headers.get("Content-Length") != str(TENSOR_BYTES)):
            return self.send_error(400)
        data = self.rfile.read(TENSOR_BYTES)
        if len(data) != TENSOR_BYTES:
            return self.send_error(400)
        try:
            result = self.server.predict(data)
        except ValueError:
            return self.send_error(400)
        self.send_response(200)
        self.send_header("Content-Type", "application/octet-stream")
        self.send_header("Content-Length", str(len(result)))
        self.end_headers()
        self.wfile.write(result)


def running():
    connection = http.client.HTTPConnection(HOST, PORT, timeout=3)
    try:
        connection.request("GET", "/offline.js")
        response = connection.getresponse()
        return response.status == 200 and b"/api/offline/predict" in response.read(8192)
    except (OSError, http.client.HTTPException):
        return False
    finally:
        connection.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--no-browser", action="store_true")
    parser.add_argument("--build", choices=["web", "android", "all"],
                        help="Build from the shared project and exit")
    args = parser.parse_args()
    if args.build:
        for target in (["web", "android"] if args.build == "all" else [args.build]):
            build(target)
        return
    if needs_build(APP):
        print("Preparing the laptop app from the Flutter project...", flush=True)
        build("web")
    if running():
        print("Already running at", ORIGIN)
        if not args.no_browser:
            webbrowser.open(ORIGIN)
        return
    try:
        server = AppServer((HOST, PORT), partial(AppFiles, directory=str(WEB)))
    except OSError as error:
        raise SystemExit(f"Cannot start {ORIGIN}. {error}") from error
    with server:
        server.predict = load_predictor()
        print("Plant Disease Detection:", ORIGIN, "Keep this window open. Ctrl+C stops it.", flush=True)
        if not args.no_browser:
            webbrowser.open(ORIGIN)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
