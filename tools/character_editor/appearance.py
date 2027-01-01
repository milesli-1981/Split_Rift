"""Validate portable model data and install a visual override in a trial only."""
import base64
import json
from pathlib import Path
import struct

MAX_BYTES = 24 * 1024 * 1024
STATES = ("idle", "move", "charge", "attack", "bomb")
HERE = Path(__file__).resolve().parent
WORK = HERE.parents[1] / ".rift-work"


def _check(ok, message="GLB 数据结构不正确"):
    if not ok:
        raise ValueError(message)


def _number(value, low, high, label):
    _check(type(value) in (int, float) and low <= value <= high, f"{label}应在 {low} 到 {high} 之间")
    return float(value)


def normalize(hero, appearance, animations=None):
    """Canonical public format. All angles are degrees and offsets are model units."""
    _check(type(hero) is int and 0 <= hero < 6, "未识别的角色")
    if appearance is None:
        appearance = {}
    _check(isinstance(appearance, dict), "造型设置应为对象")
    source = appearance.get("source", "builtin")
    model = appearance.get("model", hero)
    _check(source in ("builtin", "glb"), "请选择内置造型或 GLB 模型")
    _check(type(model) is int and 0 <= model < 6, "未识别的内置造型")
    offset = appearance.get("offset", [0, 0, 0])
    _check(isinstance(offset, list) and len(offset) == 3, "请填写 X、Y、Z 三轴偏移")
    clips = appearance.get("animations", {})
    _check(isinstance(clips, dict) and all(k in STATES for k in clips), "未知的动作类型")
    mapping = {}
    for key in STATES:
        name = clips.get(key, "") if source == "glb" else ""
        _check(isinstance(name, str) and len(name) <= 128, "动作名称无效")
        if animations is not None:
            _check(not name or name in animations, f"当前模型中没有动作「{name}」")
        mapping[key] = name
    return {"source": source, "model": model, "animations": mapping,
            "scale": _number(appearance.get("scale", 1), .25, 4, "缩放"),
            "yaw": _number(appearance.get("yaw", 0), -360, 360, "转向"),
            "offset": [_number(x, -3, 3, "偏移") for x in offset]}


def _dimensions(buf, kind):
    if kind == "image/png" and buf[:8] == b"\x89PNG\r\n\x1a\n" and buf[12:16] == b"IHDR":
        return struct.unpack_from(">II", buf, 16)
    if kind == "image/jpeg" and buf[:2] == b"\xff\xd8":
        at = 2
        while at + 9 <= len(buf) and buf[at] == 255:
            marker = buf[at + 1]
            if marker == 255:
                at += 1
                continue
            if marker in (192, 193, 194):
                height, width = struct.unpack_from(">HH", buf, at + 5)
                return width, height
            size = struct.unpack_from(">H", buf, at + 2)[0]
            if size < 2:
                break
            at += size + 2
    raise ValueError("请使用嵌入 GLB 的 PNG 或 JPEG 贴图")


def _safe_object(obj):
    # No resource references, script metadata, physics or arbitrary extensions.
    _check("uri" not in obj, "模型含外链，请将网格和贴图全部嵌入 GLB")
    obj.pop("extras", None)
    obj.pop("extensions", None)
    return obj


def _ref(items, index):
    _check(type(index) is int and 0 <= index < len(items), "GLB 索引越界")
    return items[index]


def _decode(data):
    _check(isinstance(data, bytes) and 28 <= len(data) <= MAX_BYTES, "请提供不超过 24 MB 的 GLB 文件")
    magic, version, size, text_len, kind = struct.unpack_from("<4sIII4s", data)
    _check(magic == b"glTF" and version == 2 and size == len(data) and kind == b"JSON",
           "需要有效的二进制 glTF 2.0 文件（.glb）")
    end = text_len + 20
    _check(text_len <= 4 * 1024 * 1024 and text_len % 4 == 0 and end + 8 < size, "GLB 描述区异常")
    doc = json.loads(data[20:end].decode("utf8"), object_hook=_safe_object)
    _check(doc["asset"]["version"] == "2.0")
    binary_size, kind = struct.unpack_from("<I4s", data, end)
    _check(kind == b"BIN\0" and binary_size % 4 == 0 and end + 8 + binary_size == size)
    binary = memoryview(data)[end + 8:]
    _check(len(doc["buffers"]) == 1 and 0 <= binary_size - doc["buffers"][0]["byteLength"] <= 3)
    _check(not doc.get("extensionsRequired"), "请导出标准 GLB，关闭 Draco、Meshopt、KTX 等扩展压缩")
    doc.pop("extensionsUsed", None)
    doc.pop("cameras", None)
    for key, limit in {"nodes":1024, "skins":32, "meshes":128, "accessors":8192,
                       "bufferViews":8192, "images":32, "textures":64, "materials":128,
                       "animations":100, "scenes":16}.items():
        items = doc.get(key, [])
        _check(isinstance(items, list) and len(items) <= limit and all(isinstance(x, dict) for x in items),
               f"请精简模型的 {key}，最多支持 {limit} 个")
        for i, item in enumerate(items):
            if key != "animations" and "name" in item:
                item["name"] = f"{key}_{i}"
    views = doc["bufferViews"]
    for view in views:
        start, length = view.get("byteOffset", 0), view["byteLength"]
        _check(view["buffer"] == 0 and type(start) is int and type(length) is int and
               0 <= start < start + length <= binary_size)
    pixels = 0
    for image in doc.get("images", []):
        view = _ref(views, image["bufferView"])
        pos = view.get("byteOffset", 0)
        width, height = _dimensions(binary[pos:pos + view["byteLength"]], image["mimeType"])
        pixels += width * height
        _check(0 < width <= 4096 and 0 < height <= 4096 and pixels <= 24 * 1024**2,
               "单张贴图最长边 4096 像素，所有贴图合计不超过 2400 万像素")
    for tex in doc.get("textures", []):
        _ref(doc["images"], tex["source"])
    accessors = doc["accessors"]
    total = 0
    for acc in accessors:
        _check("sparse" not in acc, "请关闭稀疏访问器后导出 GLB")
        size = {5120:1,5121:1,5122:2,5123:2,5125:4,5126:4}[acc["componentType"]]
        width = size * {"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[acc["type"]]
        view = _ref(views, acc["bufferView"])
        start, step, count = acc.get("byteOffset", 0), view.get("byteStride", width), acc["count"]
        _check(all(type(n) is int for n in (start, step, count)) and 0 <= start and
               width <= step <= 252 and count > 0 and start + (count - 1)*step + width <= view["byteLength"])
        total += count*width
        _check(total <= 48*1024**2, "模型解码后过大，请减少顶点或关键帧")
    nodes = doc["nodes"]
    children = set()
    for node in nodes:
        node.pop("camera", None)
        for key, axes in (("matrix", 16), ("translation", 3), ("rotation", 4), ("scale", 3)):
            if key in node:
                values = node[key]
                _check(isinstance(values, list) and len(values) == axes and all(
                    type(x) in (float, int) and abs(x) <= 1e6 for x in values), "模型变换数值无效")
        for child in node.get("children", []):
            _ref(nodes, child)
            _check(child not in children, "节点不能同时挂在多个位置")
            children.add(child)
        if "skin" in node:
            _ref(doc["skins"], node["skin"])
    for skin in doc.get("skins", []):
        _check(0 < len(skin["joints"]) <= 512, "单个骨架最多 512 个关节")
        for joint in skin["joints"]:
            _ref(nodes, joint)
    active = set()
    seen = set()
    def visit(index, depth, output):
        node = _ref(nodes, index)
        _check(depth <= 96 and index not in output, "节点循环、重复或层级过深")
        output.add(index)
        for child in node.get("children", []):
            visit(child, depth + 1, output)
    for i in range(len(nodes)):
        if i not in children:
            visit(i, 0, seen)
    _check(len(seen) == len(nodes), "节点中存在循环")
    scene = _ref(doc["scenes"], doc.get("scene", 0))
    for i in scene["nodes"]:
        visit(i, 0, active)
    doc["scenes"], doc["scene"] = [scene], 0
    meshes = doc["meshes"]
    counts = []
    vertices = triangles = 0
    decoded_vertices = decoded_triangles = 0
    for mesh in meshes:
        verts = tris = 0
        _check(0 < len(mesh["primitives"]) <= 128, "单个网格最多 128 个分面组")
        for prim in mesh["primitives"]:
            _check(prim.get("mode", 4) == 4, "目前仅支持三角面网格")
            pos = _ref(accessors, prim["attributes"]["POSITION"])
            _check(pos["type"] == "VEC3" and pos["componentType"] == 5126)
            n = pos["count"]
            for idx in prim["attributes"].values():
                _check(_ref(accessors, idx)["count"] == n)
            n_indices = _ref(accessors, prim["indices"])["count"] if "indices" in prim else n
            _check(n_indices % 3 == 0)
            morphs = prim.get("targets", [])
            decoded_vertices += (1 + len(morphs)) * n
            decoded_triangles += n_indices // 3
            _check(len(morphs) <= 32 and decoded_vertices <= 1200000 and decoded_triangles <= 400000,
                   "请减少形态键或模型顶点")
            for morph in morphs:
                for idx in morph.values():
                    _check(_ref(accessors, idx)["count"] == n)
            if "indices" in prim:
                indices = accessors[prim["indices"]]
                _check(indices["type"] == "SCALAR")
                fmt, item_size = {5121: ("<B", 1), 5123: ("<H", 2), 5125: ("<I", 4)}[indices["componentType"]]
                view = views[indices["bufferView"]]
                first = indices.get("byteOffset", 0) + view.get("byteOffset", 0)
                _check(view.get("byteStride", item_size) == item_size)
                stream = binary[first:first + n_indices * item_size]
                _check(all(i < n for i, in struct.iter_unpack(fmt, stream)), "三角形引用了不存在的顶点")
            verts += n
            tris += n_indices // 3
        counts.append((verts, tris))
    for i in active:
        if "mesh" in nodes[i]:
            v, t = _ref(counts, nodes[i]["mesh"])
            vertices += v
            triangles += t
    _check(0 < vertices <= 350000 and 0 < triangles <= 400000 and sum(v for v,_ in counts) <= 350000,
           "请选择有可见网格、顶点不超过 35 万、三角面不超过 40 万的模型")
    names = []
    keys = 0
    for i, anim in enumerate(doc.get("animations", [])):
        name = anim.get("name") or f"动作 {i + 1}"
        _check(isinstance(name, str) and len(name) <= 128 and name not in names, "请使用唯一的动作名称，最多 128 字符")
        names.append(name)
        # Keep user labels out of node paths, animation libraries and code.
        anim["name"] = f"clip_{i}"
        _check(len(anim["channels"]) > 0, "动作没有关键帧")
        for channel in anim["channels"]:
            dst = channel["target"]
            _ref(nodes, dst["node"])
            _check(dst["path"] in ("translation","rotation","scale","weights"), "仅支持骨骼、位移和形态动画")
            sampler = _ref(anim["samplers"], channel["sampler"])
            times = _ref(accessors, sampler["input"])
            _check(times["type"] == "SCALAR" and times["componentType"] == 5126)
            view = _ref(views, times["bufferView"])
            first = times.get("byteOffset", 0) + view.get("byteOffset", 0)
            output = _ref(accessors, sampler["output"])
            mode = sampler.get("interpolation", "LINEAR")
            _check(mode in ("LINEAR", "STEP", "CUBICSPLINE"), "不支持的动画插值")
            count = times["count"] * (3 if mode == "CUBICSPLINE" else 1)
            if dst["path"] != "weights":
                _check(output["count"] == count and
                       output["type"] == ("VEC4" if dst["path"] == "rotation" else "VEC3"))
            else:
                _check(output["count"] % count == 0 and 1 <= output["count"] // count <= 32)
            keys += times["count"] + output["count"]
            _check(keys <= 1500000, "请减少动画关键帧")
            last = -1.
            for j in range(times["count"]):
                time = struct.unpack_from("<f", binary, first + j*view.get("byteStride", 4))[0]
                _check(last < time <= 600 and time >= 0, "每段动作最多 600 秒，关键帧必须按时间排列")
                last = time
    info = {"animations": names, "meshes": len(meshes), "vertices": vertices,
            "triangles": triangles, "bytes": len(data)}
    text = json.dumps(doc, ensure_ascii=True, allow_nan=False, separators=(",", ":")).encode("ascii")
    text += b" " * (-len(text) % 4)
    return info, struct.pack("<4sIII4s", b"glTF", 2, len(text) + 28 + binary_size,
                             len(text), b"JSON") + text + data[end:]


def _read(data):
    try:
        return _decode(data)
    except (KeyError, TypeError, AttributeError, IndexError, UnicodeError, RecursionError,
            OverflowError, struct.error, json.JSONDecodeError) as exc:
        raise ValueError("无法读取模型，请导出带网格、骨骼和内嵌贴图的标准 GLB 2.0") from exc


def inspect_glb(data):
    return _read(data)[0]


def portrait(stream):
    """Optional small PNG in GLB asset extras, independent of game texture paths."""
    try:
        tag, version, size, length, kind = struct.unpack("<4sIII4s", stream.read(20))
        if (tag, version, kind) != (b"glTF", 2, b"JSON") or size > MAX_BYTES or not 0 < length <= 4*1024*1024:
            return b""
        asset = json.loads(stream.read(length))["asset"]
        encoded = asset.get("extras", {}).get("riftPortrait", "")
        if not isinstance(encoded, str) or not 0 < len(encoded) <= 180000:
            return b""
        png = base64.b64decode(encoded, validate=True)
        width, height = _dimensions(png, "image/png")
        if 0 < width == height <= 512 and png[24:26] == bytes([8, 6]):
            return png
    except (ValueError, TypeError, KeyError, AttributeError, RecursionError, struct.error):
        pass
    return b""


def install(path, hero, appearance, data=None):
    """Patch only an isolated, prepared playtest copy, including on repeat launches."""
    path = Path(path).resolve()
    _check(path.is_relative_to(WORK.resolve()) and path != WORK.resolve() and
           (path / ".rift-balance").is_file(), "模型只能安装到专用试玩副本")
    fighter = path / "rift/presentation/fighter.gd"
    helper = fighter.with_name("character_appearance.gd")
    config = path / ".character_visual.json"
    payload = path / ".character_visual.bin"
    for target in (fighter, helper, config, payload):
        _check(target.resolve() == target and (not target.exists() or target.stat().st_nlink == 1),
               "试玩目录里存在外部链接")
    options = normalize(hero, appearance)
    model = None
    if options["source"] == "glb":
        info, model = _read(data)
        clips = info["animations"]
        options = normalize(hero, options, clips)
        # File labels are not propagated to Godot animation paths.
        options["animations"] = {key: f"clip_{clips.index(v)}" if v else ""
                                 for key, v in options["animations"].items()}
    source = fighter.read_text(encoding="utf8")
    # Strip just our own previous adapter, preserving any other trial patches.
    mount = ('\tif id == TrialVisual.selected():\n'
             '\t\ttrial_visual = TrialVisual.new()\n'
             '\t\tadd_child(trial_visual)\n'
             '\t\ttrial_visual.bind_actor(self, soft)\n')
    updates = [
        ("var hero:int\n", 'const TrialVisual = preload("res://rift/presentation/character_appearance.gd")\n'
         'var trial_visual\n'),
        ("\tpose(0)\n", mount),
        ("\nfunc relax_sleeves(t:float):", "\tif trial_visual:trial_visual.sample(self,t,travel,focus,age,pain,shot,bomb_age,delta,victory)\n"),
    ]
    for anchor, insertion in updates:
        source = source.replace(insertion, "")
        _check(source.count(anchor) == 1, "角色动作脚本已更新，请复核试玩适配器")
    if options != normalize(hero, {}):
        for anchor, insertion in updates:
            source = source.replace(anchor, insertion + anchor)
        options["hero"] = hero
        helper.write_bytes((HERE / "assets/character_appearance.gd").read_bytes())
        config.write_text(json.dumps(options, allow_nan=False), encoding="utf8")
    else:
        helper.unlink(missing_ok=True)
        config.unlink(missing_ok=True)
    if model is None:
        payload.unlink(missing_ok=True)
    else:
        payload.write_bytes(model)
    fighter.write_text(source, encoding="utf8", newline="\n")
