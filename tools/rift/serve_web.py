"""Local play from the static archive. Serve only packed game resources."""
import argparse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
import webbrowser
import zipfile

TYPES = {".html": "text/html; charset=utf-8", ".css": "text/css; charset=utf-8",
         ".js": "text/javascript; charset=utf-8", ".mp3": "audio/mpeg",
         ".woff2": "font/woff2", ".txt": "text/plain; charset=utf-8",
         ".webp": "image/webp", ".svg": "image/svg+xml", ".pck": "application/octet-stream",
         ".bin": "application/octet-stream"}


class Play(BaseHTTPRequestHandler):
    def do_HEAD(self):
        self._reply(False)

    def do_GET(self):
        self._reply(True)

    def _reply(self, body):
        try:
            path = urlsplit(self.path).path
        except ValueError:
            self.send_error(400)
            return
        key = path[1:] or "index.html"
        extension = Path(key).suffix.lower()
        if (extension not in TYPES or "/" in key or "\\" in key or
                key not in self.server.rom.NameToInfo):
            self.send_error(404)
            return
        length = self.server.rom.getinfo(key).file_size
        self.send_response(200)
        self.send_header("Content-Type", TYPES[extension])
        self.send_header("Content-Length", str(length))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        if body:
            try:
                self.wfile.write(self.server.rom.read(key))
            except (ConnectionResetError, BrokenPipeError):
                pass

    def log_message(self, *_):
        pass


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port",type=int,default=0)
    parser.add_argument("--no-browser",action="store_true")
    args = parser.parse_args()
    path = Path(__file__).resolve().parents[2] / "build/SplitRift-Web.zip"
    if not path.is_file():
        raise SystemExit("请先将 SplitRift-Web.zip 放到工程的 build 文件夹。")
    with zipfile.ZipFile(path) as rom, ThreadingHTTPServer(("127.0.0.1",args.port),Play) as game:
        game.rom = rom
        url = f"http://127.0.0.1:{game.server_port}/"
        print("裂隙斗法  "+url+"   结束试玩请按 Ctrl+C",flush=True)
        if not args.no_browser:
            webbrowser.open(url)
        try:
            game.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
