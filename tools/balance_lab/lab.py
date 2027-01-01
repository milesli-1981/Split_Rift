"""Local-only tuning desk. Run with Python 3.10+ or the project launcher."""
import argparse
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
import secrets
import socket
import sys
import threading
import time
import traceback
from urllib.request import build_opener, ProxyHandler
import webbrowser

from catalog import Catalog, settings
from profiles import Profiles, parse, MAX_BYTES
from runtime import ROOT, HERE, WORK, engine, write
from sessions import Session, compare, formation

PORT = 18642
INSTANCE = hashlib.sha256(str(ROOT).encode("utf-8")).hexdigest()[:18]
ASSETS = {"/": ("text/html; charset=utf-8", HERE / "index.html"),
          "/lab.css": ("text/css", HERE / "lab.css"),
          "/lab.js": ("text/javascript", HERE / "lab.js"),
          "/mark.svg": ("image/svg+xml", ROOT / "rift/ui/mark.svg")}
for key in ("jian", "bride", "seal", "beast", "forge", "qin"):
    ASSETS["/"+key+".png"] = ("image/png", ROOT / ("rift/ui/"+key+".png"))
for key in ("clouds", "gates", "wood", "haze"):
    ASSETS["/"+key+".jpg"] = ("image/jpeg", ROOT / ("rift/stages/"+key+".jpg"))


class Desk:
    def __init__(self, work=WORK, profiles=None, headless=False):
        self.work = work
        self.profiles = profiles or Profiles()
        self.session = Session(work, headless)
        self.token = secrets.token_hex(24)
        self.benchmark = threading.Lock()
        self.last_seen = time.monotonic()

    def get(self, route):
        if route == "/api/ping":
            return {"project": INSTANCE}
        self.last_seen = time.monotonic()
        if route == "/api/status":
            return self.session.status()
        if route == "/api/config":
            catalog = Catalog()
            try:
                engine()
                available = True
            except ValueError:
                available = False
            return dict(token=self.token, engine=available, **catalog.describe(),
                        **self.profiles.initial(catalog))
        raise LookupError

    def post(self, route, body):
        self.last_seen = time.monotonic()
        if route == "/api/stop":
            return self.session.enqueue()
        catalog = Catalog()
        if body.get("rev") != catalog.rev:
            raise ValueError("工程已更新。请导出当前方案后刷新页面，按新默认值复核。")
        if route == "/api/import":
            changes, options = parse(catalog, body.get("profile"))
            return {"changes": changes, "settings": options}
        if route == "/api/remove":
            return self.profiles.remove(catalog, body.get("id"))
        if route in ("/api/draft", "/api/save"):
            return self.profiles.put(catalog, body, draft=route.endswith("/draft"))
        changes = catalog.validate(body.get("changes"))
        options = settings(body.get("settings"))
        if route == "/api/play":
            engine()
            return self.session.enqueue(catalog, changes, options)
        if route in ("/api/compare", "/api/formation"):
            if not self.benchmark.acquire(blocking=False):
                raise ValueError("正在进行另一组对比，请稍后重试")
            try:
                job = compare if route == "/api/compare" else formation
                return job(catalog, changes, options, self.work)
            finally:
                self.benchmark.release()
        raise LookupError


class LocalServer(ThreadingHTTPServer):
    allow_reuse_address = False
    daemon_threads = True

    def __init__(self, port, desk):
        self.desk = desk
        super().__init__(("127.0.0.1", port), Handler)
        self.host = "127.0.0.1:%d" % self.server_port
        self.url = "http://" + self.host

    def server_bind(self):
        if hasattr(socket, "SO_EXCLUSIVEADDRUSE"):
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, obj, code=200, media=None):
        if media is None:
            media = "application/json; charset=utf-8"
            obj = json.dumps(obj, ensure_ascii=False, allow_nan=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", media)
        self.send_header("Content-Length", str(len(obj)))
        self.send_header("Cache-Control", "no-cache" if media.startswith("image/") else "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        self.send_header("Content-Security-Policy", "default-src 'self'; style-src 'self' 'unsafe-inline'; "
                         "object-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'")
        self.end_headers()
        self.wfile.write(obj)

    def do_GET(self):
        try:
            if (self.headers.get("Host") != self.server.host or
                    self.headers.get("Origin", self.server.url) != self.server.url):
                return self.reply({"error": "仅限本机页面"}, 403)
            route = self.path.partition("?")[0]
            if self.command == "POST":
                if (self.headers.get("Content-Type", "").split(";")[0] != "application/json" or
                        self.headers.get("X-Rift-Lab") != self.server.desk.token):
                    return self.reply({"error": "页面会话已更新，请刷新"}, 403)
                n = int(self.headers.get("Content-Length", "-1"))
                if n < 1 or n > MAX_BYTES:
                    return self.reply({"error": "请求体积不合法"}, 413)
                body = json.loads(self.rfile.read(n).decode("utf-8"))
                if not isinstance(body, dict):
                    raise ValueError("请求格式错误")
                return self.reply(self.server.desk.post(route, body))
            if route in ASSETS:
                media, path = ASSETS[route]
                return self.reply(path.read_bytes(), media=media)
            return self.reply(self.server.desk.get(route))
        except (ConnectionError, BrokenPipeError):
            pass
        except LookupError:
            self.reply({"error": "没有这个资源"}, 404)
        except (ValueError, RuntimeError, OSError) as exc:
            self.reply({"error": str(exc)}, 400)
        except Exception:
            write(WORK / "error.log", traceback.format_exc())
            self.reply({"error": "服务异常，请检查 .rift-work/balance-lab/error.log"}, 500)

    do_POST = do_GET


def existing(port):
    url = f"http://127.0.0.1:{port}"
    try:
        with build_opener(ProxyHandler({})).open(url+"/api/ping", timeout=1) as resp:
            if json.loads(resp.read(200)).get("project") == INSTANCE:
                return url
    except (OSError, ValueError, AttributeError):
        pass
    return None


def show(url, browser):
    if sys.stdout:
        print(url, flush=True)
    if browser and not webbrowser.open(url, new=2):
        raise RuntimeError("浏览器无法打开，请访问 " + url)


def main():
    parser = argparse.ArgumentParser(description="裂隙斗法 · 数值调试")
    parser.add_argument("--no-browser", action="store_true", help="只打印本机地址")
    parser.add_argument("--port", type=int, default=PORT)
    parser.add_argument("--headless-game", action="store_true", help="无窗口试玩，供自动测试使用")
    args = parser.parse_args()
    desk = Desk(headless=args.headless_game)
    try:
        server = LocalServer(args.port, desk)
    except OSError:
        url = existing(args.port)
        if url:
            show(url, not args.no_browser)
            return
        server = LocalServer(0, desk)
    with server:
        server.timeout = 2
        show(server.url, not args.no_browser)
        while True:
            server.handle_request()
            # Allow reopening from the launcher. Keep a running child under supervision.
            if time.monotonic()-desk.last_seen > 300 and not desk.benchmark.locked():
                state = desk.session.status()
                if not state["busy"] and not state["active"]:
                    return


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
    except Exception as exc:
        if os.name == "nt" and not sys.stderr:
            import ctypes
            ctypes.windll.user32.MessageBoxW(0, str(exc), "裂隙斗法 · 调试页启动失败", 16)
        else:
            raise
