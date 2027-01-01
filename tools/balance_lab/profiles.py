"""Portable, sparse presets. Runtime caches are safe to remove between sessions."""
from datetime import datetime
import os
from pathlib import Path
import re
import secrets
import threading

from catalog import settings
from runtime import HERE, read_json, save_json

FORMAT = "split-rift-balance/1"
MAX_BYTES = 98304


def parse(catalog, data):
    if not isinstance(data, dict) or data.get("format") != FORMAT or "changes" not in data:
        raise ValueError("请选择本工具导出的方案 JSON")
    return catalog.validate(data["changes"]), settings(data.get("settings", {}))


def document(catalog, changes, options):
    return dict(format=FORMAT, version=catalog.version, rev=catalog.rev,
                changes=catalog.validate(changes), settings=settings(options))


class Profiles:
    def __init__(self, folder=HERE / "profiles"):
        self.folder = Path(folder)
        self.lock = threading.RLock()
        self.folder.mkdir(parents=True, exist_ok=True)
        self.draft = self.folder / "_draft.json"

    def read(self, catalog, path):
        if path.stat().st_size > MAX_BYTES:
            raise ValueError("方案过大")
        obj = read_json(path)
        changes, options = parse(catalog, obj)
        return dict(name=str(obj.get("name", ""))[:32], changes=changes, settings=options,
                    rev=obj.get("rev"), updated=str(obj.get("updated", ""))[:19],
                    version=str(obj.get("version", ""))[:30])

    def list(self, catalog):
        with self.lock:
            result = []
            for path in self.folder.glob("*.json"):
                if not re.fullmatch("[a-f0-9]{16}", path.stem):
                    continue
                try:
                    result.append(dict(id=path.stem, **self.read(catalog, path)))
                except (ValueError, OSError, TypeError):
                    result.append(dict(id=path.stem, error=True, name=path.name, updated=""))
            return sorted(result, key=lambda x: x["updated"], reverse=True)

    def initial(self, catalog):
        with self.lock:
            warning = ""
            draft = None
            if self.draft.is_file():
                try:
                    draft = self.read(catalog, self.draft)
                    if draft["rev"] != catalog.rev:
                        warning = "工程已更新，草稿中未修改的参数已跟随新默认值。"
                except (ValueError, OSError, TypeError):
                    warning = "旧草稿无法读取，已保留副本。本次从默认值开始。"
                    os.replace(self.draft, self.folder / ("invalid-" + secrets.token_hex(5) + ".json"))
            return dict(draft=draft, profiles=self.list(catalog), warning=warning, format=FORMAT)

    def put(self, catalog, data, draft=False):
        obj = document(catalog, data.get("changes"), data.get("settings"))
        obj["updated"] = datetime.now().isoformat(timespec="seconds")
        with self.lock:
            if draft:
                save_json(self.draft, obj)
                return {"saved": True}
            name = data.get("name")
            if (not isinstance(name, str) or not 1 <= len(name.strip()) <= 32
                    or re.search(r'[\x00-\x1f<>:"/\\|?*]', name)):
                raise ValueError("方案名需为 1 到 32 个字，不能包含文件名特殊字符")
            name = name.strip()
            uid = data.get("id", "")
            rows = self.list(catalog)
            if uid and not any(item["id"] == uid for item in rows):
                raise ValueError("方案已不存在，请刷新后重试")
            if any(item["name"].casefold() == name.casefold() and item["id"] != uid for item in rows):
                raise ValueError("已有同名方案，请改名或选择覆盖")
            uid = uid or secrets.token_hex(8)
            obj["name"] = name
            save_json(self.folder / (uid + ".json"), obj)
            return {"profiles": self.list(catalog), "id": uid}

    def remove(self, catalog, uid):
        with self.lock:
            if type(uid) is not str or not re.fullmatch("[a-f0-9]{16}", uid):
                raise ValueError("不存在的方案")
            path = self.folder / (uid+".json")
            if path.is_file():
                archive = self.folder / "archive"
                archive.mkdir(exist_ok=True)
                os.replace(path, archive / path.name)
            return {"profiles": self.list(catalog)}
