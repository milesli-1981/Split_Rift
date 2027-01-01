"""The only copies Godot can edit live under .rift-work. No export or editor API."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
WORK = ROOT / ".rift-work" / "balance-lab"
HIDDEN = getattr(subprocess, "CREATE_NO_WINDOW", 0)


def engine():
    choices = (os.environ.get("RIFT_GODOT"), ROOT / ".rift-work/godot.exe",
               shutil.which("godot4"), shutil.which("godot"))
    for path in choices:
        if path and Path(path).is_file():
            return str(Path(path).resolve())
    raise ValueError("未找到 Godot 4.5，请将 RIFT_GODOT 指向本机 Godot 可执行文件。")


def write(path, text):
    """Keep mtimes stable when possible. Replace only fully written files."""
    data = text.encode("utf-8")
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() and path.read_bytes() == data:
        return
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        f.write(data)
    tmp = Path(f.name)
    try:
        os.replace(tmp, path)
    finally:
        tmp.unlink(missing_ok=True)


def save_json(path, obj):
    write(path, json.dumps(obj, ensure_ascii=False, allow_nan=False, indent=2) + "\n")


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def sandbox(path):
    """Never accept an HTTP-supplied path. Refuse to adopt an unrelated project."""
    path = path.resolve()
    if not path.is_relative_to((ROOT / ".rift-work").resolve()) or path == (ROOT / ".rift-work").resolve():
        raise ValueError("试玩目录必须位于本项目 .rift-work 内。")
    marker = path / ".rift-balance"
    if path.exists() and not marker.is_file() and any(path.iterdir()):
        raise ValueError("试玩目录已有其他项目，请先检查 " + str(path))
    path.mkdir(parents=True, exist_ok=True)
    marker.touch()
    return path


def command(path, *args):
    # godot.exe is the actual child process, not its Windows console wrapper.
    return [engine(), "--path", str(path), "--log-file", str(path / "godot.log"), *args]


def run(path, *args, timeout=45):
    res = subprocess.run(command(path, *args), cwd=path, timeout=timeout,
                         stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                         stderr=subprocess.STDOUT, encoding="utf-8", errors="replace",
                         creationflags=HIDDEN)
    out = res.stdout
    errors = [s.strip() for s in out.splitlines() if "ERROR:" in s]
    if res.returncode or errors:
        raise RuntimeError("Godot 运行失败 · " + (" / ".join(errors[:3]) or out[-300:]))
    return out


def prepare(path, status=lambda text: None, overrides=None):
    """Mirror the playable game, never the full authoring repository or build."""
    path = sandbox(path)
    overrides = overrides or {}
    status("同步当前工程")
    sources = [ROOT / "scripts/character_manager.gd", ROOT / "scripts/character_manager.gd.uid"]
    for folder in ("rift", "addons/duet"):
        sources.extend(p for p in (ROOT / folder).rglob("*") if p.is_file())
    sources = {p.relative_to(ROOT).as_posix(): p for p in sources if p.exists()}
    manifest = path / ".mirror.json"
    old = read_json(manifest) if manifest.exists() else {}
    records = {}
    refresh = not (path / ".godot/imported").is_dir() or not old
    for rel, source in sources.items():
        target = path / rel
        if rel in overrides:
            write(target, overrides[rel])
            records[rel] = "tuned"
            continue
        stat = source.stat()
        records[rel] = [stat.st_mtime_ns, stat.st_size]
        if old.get(rel) != records[rel] or not target.is_file():
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
            refresh |= source.suffix not in {".gd", ".uid"}
    for rel in old.keys() - sources.keys():
        target = (path / rel).resolve()
        if target.is_relative_to(path) and rel.startswith(("rift/", "addons/duet/")) and target.is_file():
            target.unlink()
            refresh = True
    project = (ROOT / "project.godot").read_text(encoding="utf-8")
    project = project.replace('config/name="Split Rift"', 'config/name="Split Rift Balance Lab"')
    if 'config/name="Split Rift Balance Lab"' not in project:
        raise ValueError("项目名称已变更，请检查试玩副本的存档隔离。")
    write(path / "project.godot", project)
    if refresh:
        status("首次导入美术和音频资源，稍候会自动开局")
        manifest.unlink(missing_ok=True)
        run(path, "--headless", "--import", timeout=300)
    save_json(manifest, records)
    return path
