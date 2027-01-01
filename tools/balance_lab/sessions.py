"""Single-tenant local sessions for the real duel and the two headless bots."""
from concurrent.futures import ThreadPoolExecutor
import json
import subprocess
import threading
import time

from catalog import Catalog, LOGIC
from runtime import HERE, HIDDEN, WORK, command, prepare, read_json, run, sandbox, save_json, write


def scripts(path, runner, options):
    for name in ("snapshot.gd", runner):
        write(path / name, (HERE / name).read_text(encoding="utf-8"))
    save_json(path / "setup.json", options)


def simulate(catalog, changes, options, path, runner, prefix):
    path = sandbox(path)
    write(path / "project.godot", 'config_version=5\n[application]\nconfig/name="Rift Lab Benchmark"\n')
    sources = catalog.render(changes, options)
    for rel in LOGIC:
        write(path / rel, sources[rel])
    scripts(path, runner, options)
    output = run(path, "--headless", "--script", "res://"+runner)
    for line in output.splitlines():
        if line.startswith(prefix):
            return json.loads(line[len(prefix):])
    raise RuntimeError("模拟没有返回统计，请检查 " + str(path / "godot.log"))


def measure(catalog, changes, options, path):
    return simulate(catalog, changes, options, path, "benchmark.gd", "RIFT_BENCH ")


def formation(catalog, changes, options, work=WORK):
    return simulate(catalog, changes, options | {"scenario": 0}, work / "formation",
                    "formation.gd", "RIFT_PATHS ")


def compare(catalog, changes, options, work=WORK):
    with ThreadPoolExecutor(max_workers=2) as pool:
        default = pool.submit(measure, catalog, {}, options, work / "base")
        current = pool.submit(measure, catalog, changes, options, work / "current")
        return {"base": default.result(), "current": current.result()}


class Session:
    def __init__(self, work=WORK, headless=False):
        self.path = work / "runtime"
        self.headless = headless
        self.lock = threading.RLock()
        self.game = None
        self.phase = "idle"
        self.note = "尚未启动"
        self.live = {}
        self.applied = None
        self.started_at = 0
        self.busy = False

    def _status(self, note, phase="preparing"):
        with self.lock:
            self.phase, self.note = phase, note

    def status(self):
        with self.lock:
            if self.game and not self.busy:
                code = self.game.poll()
                if code is not None:
                    self.game = None
                    if code or not self.live:
                        self._status("未能进入对局，请检查 runtime/godot.log", "error")
                    else:
                        self._status("试玩已结束", "closed")
                else:
                    try:
                        self.live = read_json(self.path / "live.json")
                        self._status("试玩中", "running")
                    except (OSError, ValueError):
                        if time.monotonic() - self.started_at > 90:
                            self._status("启动较慢，请查看 runtime/godot.log", "starting")
            return dict(phase=self.phase, note=self.note, live=self.live,
                        applied=self.applied, busy=self.busy, active=bool(self.game))

    def enqueue(self, catalog=None, changes=None, options=None):
        with self.lock:
            if self.busy:
                raise ValueError("正在准备上一项操作")
            self.busy = True
            self._status("正在收起试玩窗口" if self.game else "准备数值试玩")
            threading.Thread(target=self._update, args=(catalog, changes, options), daemon=True).start()
            return self.status()

    def _update(self, catalog, changes, options):
        try:
            path = self.path
            if self.game:
                if self.game.poll() is None:
                    write(path / "stop.flag", "stop")
                    try:
                        self.game.wait(timeout=18)
                    except subprocess.TimeoutExpired:
                        raise ValueError("试玩窗口还在载入，请稍后重试。")
                self.game = None
            if catalog is None:
                self._status("试玩已结束", "closed")
                return
            self.live = {}
            self.applied = None
            prepare(path, self._status, catalog.render(changes, options))
            if Catalog().rev != catalog.rev:
                raise ValueError("同步期间工程已更新，请刷新页面再启动。")
            scripts(path, "playtest.gd", options)
            (path / "stop.flag").unlink(missing_ok=True)
            (path / "live.json").unlink(missing_ok=True)
            args = ["--headless"] if self.headless else []
            args.extend(["--script", "res://playtest.gd", "--", "--test"])
            self._status("正在加载场景", "starting")
            with (path / "console.log").open("wb") as output:
                self.game = subprocess.Popen(command(path, *args), cwd=path,
                        stdin=subprocess.DEVNULL, stdout=output, stderr=subprocess.STDOUT,
                        creationflags=HIDDEN)
            self.started_at = time.monotonic()
            self.applied = {"changes": changes, "settings": options, "rev": catalog.rev}
        except Exception as e:
            self._status(str(e), "error")
        finally:
            with self.lock:
                self.busy = False
