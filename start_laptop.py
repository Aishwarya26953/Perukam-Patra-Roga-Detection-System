"""Build and serve the project's Flutter app on the laptop's loopback interface."""
import argparse
import http.client
import shutil
import subprocess
import webbrowser
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PROJECT = Path(__file__).resolve().parent
APP = PROJECT / "plant_detect_pro"
WEB = APP / "build" / "web"
HOST, PORT = "127.0.0.1", 5175
ORIGIN = f"http://{HOST}:{PORT}"
REQUIRED = (
    "index.html", "main.dart.js", "flutter_bootstrap.js",
    "canvaskit/canvaskit.wasm",
)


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


class AppServer(ThreadingHTTPServer):
    # Windows can otherwise bind multiple listeners to the same port.
    allow_reuse_address = False


class AppFiles(SimpleHTTPRequestHandler):
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map,
                      ".wasm": "application/wasm", ".mjs": "text/javascript"}

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        self.send_header("X-Plant-Detect", "web")
        super().end_headers()


def running():
    connection = http.client.HTTPConnection(HOST, PORT, timeout=3)
    try:
        connection.request("GET", "/")
        response = connection.getresponse()
        return response.status == 200 and response.getheader("X-Plant-Detect") == "web"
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
        print("Plant Disease Detection:", ORIGIN, "Keep this window open. Ctrl+C stops it.", flush=True)
        if not args.no_browser:
            webbrowser.open(ORIGIN)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
