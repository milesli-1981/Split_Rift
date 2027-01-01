"""Build a private, no-save Godot play session from a character recipe.

All source substitutions are against the packaged scripts in this checkout.
Recipes supply only bounded numbers, existing prototype IDs and escaped text.
"""
from copy import deepcopy
from decimal import Decimal
import json
import io
import math
from pathlib import Path
import re
import subprocess
import sys
import time
import unicodedata

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
LAB = ROOT / "tools/balance_lab"
if str(LAB) not in sys.path:
    sys.path.insert(0, str(LAB))

from catalog import Catalog, D, R, HUD, settings
from runtime import HIDDEN, command, prepare, save_json, write
from sessions import Session as LabSession
import appearance
import skill_rules

SLOTS = ("normal", "charge", "extra", "boss", "bomb")
MODES = ("duel", "practice", "challenge", "survival")
BATTLE = "rift/presentation/battle.gd"
AUDIO = "rift/presentation/sound.gd"
ARTS = "rift/game/arts.gd"
DEFAULT_NORMAL = ["飞剑", "冥火", "灵符", "灵弹", "两錾一锤", "琴音"]
OPTIONS = dict(level=(0, 2, 1), stage=(0, 3, 0), seed=(1, 999999999, 402),
               seconds=(10, 300, 120), wave=(0, 15, 0), energy=(0, 30, 0),
               bombs=(0, 3, 2), tier=(0, 4, 0))


def _parts(base, skills, catalog):
    if base not in catalog.keys or not isinstance(skills, dict) or skills.keys() - set(SLOTS):
        raise ValueError("人物原型或技能槽无效")
    merged = dict.fromkeys(SLOTS, base) | skills
    if any(v not in catalog.keys for v in merged.values()):
        raise ValueError("所选技能原型不存在")
    return merged


def fields(catalog, base, skills):
    """Only the active skill donors contribute editable fields."""
    parts = {"base": base, **_parts(base, skills, catalog)}
    grouped = {key: [] for key in parts}
    for key, f in catalog.fields.items():
        hero, _, prop = key.partition(".")
        if hero in catalog.keys:
            if prop in ("hp", "speed"):
                slot = "base"
            elif prop in ("fire", "power", "shot", "size", "third", "splash"):
                slot = "normal"
            elif prop in ("pursuits", "pursuit", "bloom", "flower"):
                slot = "extra"
            elif prop == "peak":
                slot = "boss"
            else:
                slot = "charge"
        elif hero == "aspect" and prop in catalog.keys:
            slot, hero = "charge", prop
        elif hero in ("boss", "bolt") and prop in catalog.keys:
            slot, hero = "boss", prop
        elif hero in ("glass", "lightning"):
            slot, hero = "boss", "forge" if hero == "glass" else "seal"
        else:
            continue
        if parts[slot] == hero:
            field = dict(f, slot=slot)
            if prop == "pursuits":
                field["hint"] = "二档共四次跨场攻击，除专属追击外，其余为普通火球。"
            grouped[slot].append(field)
    for key, label, default, lo, hi, step, unit in [
            ("power", "清场伤害", 8, 1, 25, 1, "点"),
            ("duration", "无敌时间", 3.0, 1.1, 8, .05, "秒")]:
        grouped["bomb"].append(dict(slot="bomb", page=parts["bomb"], group="清场与护身",
            id="bomb."+key, label=label, base=default, min=lo, max=hi, step=step,
            unit=unit, hint="只作用于本角色，不改变对手的大招。", choices=None))
    return [f for row in grouped.values() for f in row]


def _label(text, maximum):
    if not isinstance(text, str) or not 1 <= len(text.strip()) <= maximum or any(
            unicodedata.category(ch) in ("Cc", "Cf", "Cs", "Zl", "Zp") for ch in text):
        raise ValueError(f"名称需为 1 到 {maximum} 个可见字符")
    return text.strip()


def validate(doc, options=None, data=None):
    c = Catalog()
    if not isinstance(doc, dict):
        raise ValueError("人物数据无效")
    base = doc.get("base")
    parts = _parts(base, doc.get("skills", {}), c)
    doc = dict(doc, logic=skill_rules.validate(doc.get("logic", {})))
    index = c.keys.index(base)
    names = doc.get("names", {})
    if not isinstance(names, dict) or names.keys() - set(SLOTS):
        raise ValueError("技能名数据无效")
    labels = dict(zip(SLOTS, [DEFAULT_NORMAL, c.meta["skills"], c.meta["ex"],
                             c.meta["bosses"], c.meta["bombs"]]))
    names = {s: _label(names.get(s, labels[s][c.keys.index(parts[s])]), 8) for s in SLOTS}
    colors = re.findall(r'Color\("([0-9a-fA-F]{6})"\)', c.match(R, r"^const COLORS = .*").group())
    color = doc.get("color", "#" + colors[index])
    if not isinstance(color, str) or not re.fullmatch(r"#[0-9a-fA-F]{6}", color):
        raise ValueError("主色必须为六位十六进制颜色")
    allowed = {f["id"]: f for f in fields(c, base, parts)}
    changes = c.active_settings(doc.get("changes", {}))
    if not isinstance(changes, dict) or changes.keys() - allowed.keys():
        raise ValueError("数值包含未装备技能的参数")
    changes = dict(changes)
    bomb = {}
    for k in ("bomb.duration", "bomb.power"):
        if k not in changes:
            continue
        f, x = allowed[k], changes.pop(k)
        if (type(x) not in (float, int) or not f["min"] <= x <= f["max"] or not math.isfinite(x)
                or (Decimal(str(x))-Decimal(str(f["min"]))) % Decimal(str(f["step"]))):
            raise ValueError(f["label"]+"超出范围或步长不符")
        if x != f["base"]:
            bomb[k] = type(f["base"])(x)
    doc = dict(doc, name=_label(doc.get("name", c.names[index]), 12),
               title=_label(doc.get("title", c.meta["titles"][index]), 12),
               skills=parts, names=names, color=color, changes=c.validate(changes) | bomb)
    if options is None:
        options = {}
    if not isinstance(options, dict) or options.keys() - OPTIONS.keys() - {"mode", "right", "auto"}:
        raise ValueError("试玩设置无效")
    right = options.get("right", c.keys[(index+1) % len(c.keys)])
    mode = options.get("mode", "duel")
    auto = options.get("auto", True)
    if right not in c.keys or right == base:
        raise ValueError("请为对手选择与原型不同的人物")
    if mode not in MODES or type(auto) is not bool:
        raise ValueError("玩法或自动射击设置无效")
    opt = dict(right=right, mode=mode, auto=auto)
    for key, (low, high, default) in OPTIONS.items():
        v = options.get(key, default)
        if type(v) is not int or not low <= v <= high:
            raise ValueError("试玩设置 "+key+" 超出范围")
        opt[key] = v
    if mode != "practice":
        opt["tier"] = 0
    return doc, opt


def _replace(source, anchor, replacement):
    if source.count(anchor) != 1:
        raise ValueError("游戏脚本已更新，无法绑定 " + anchor[:64])
    return source.replace(anchor, replacement)


def _span(source, begin, end, before, after):
    # Never interpolate tags or field names supplied by the browser.
    i = source.index(begin)
    j = source.index(end, i)
    if before not in source[i:j]:
        raise ValueError("游戏脚本已更新，无法绑定 " + begin)
    return source[:i] + source[i:j].replace(before, after) + source[j:]


def _gameplay(src, doc, opt, slots, base):
    # Pilot.hero stays the actor/save id. A method per equipped slot avoids
    # mutable hero swaps during callbacks, simultaneous hit resolution and AI.
    changes = doc["changes"]
    guard = changes.get("bomb.duration", 3.)
    damage = changes.get("bomb.power", 8)
    roles = "".join(f"\tfunc mod_{key}()->int:\n\t\treturn {value} if hero=={base} and side==0 else hero\n"
                    for key, value in slots.items())
    roles += f"\tfunc mod_guard()->float:\n\t\treturn {guard} if hero=={base} and side==0 else BOMB_TIME\n"
    roles += f"\tfunc mod_power()->int:\n\t\treturn {damage} if hero=={base} and side==0 else BOMB_POWER\n"
    src = _replace(src, "\tfunc winding()", roles+"\tfunc winding()")
    for old, new in [
        ("func aspect_role()->int:\n\t\treturn hero", "func aspect_role()->int:\n\t\treturn mod_charge()"),
        ("CONTACT[hero]", "CONTACT[mod_bomb()]"),
        ("blast_age<BOMB_TIME-", "blast_age<mod_guard()-"),
        ("charge / R.CHARGE[hero]", "charge / R.CHARGE[mod_charge()]"),
        ("return hero==R.QIN and tier", "return mod_charge()==R.QIN and tier"),
        ("pilots[side].hero==R.SWORD", "pilots[side].mod_normal()==R.SWORD"),
        ("pilots[i].hero==R.BRIDE:", "pilots[i].mod_charge()==R.BRIDE:"),
        ("p.immune=BOMB_TIME", "p.immune=p.mod_guard()"),
        ("_hit(obj,BOMB_POWER,p", "_hit(obj,p.mod_power(),p"),
        ("o.shots_left(p.hero)", "o.shots_left(p.mod_normal())"),
        ('"hero":hitter.hero', '"hero":hitter.mod_extra()'),
        ("const LIMIT = 120.0", f"const LIMIT = {opt['seconds']}.0"),
        ("p.hp = 5", f'p.hp = {changes.get(doc["base"]+".hp", 5)} if p.side==0 else 5'),
        ("\tformation_start = ", f"\tpilots[0].bombs={opt['bombs']}\n\tpilots[0].energy={opt['energy']}\n\tformation_start = "),
    ]:
        src = _replace(src, old, new)
    for start, end, role in [
        ("static func cast_points(", "func advance(", "charge"),
        ("if p.hero==R.BEAST:", "if not p.charging and p.cast_level==0:", "charge"),
        ("p.fire_timer +=", "func _bomb(", "normal"),
        ("func _bomb(", "func _hurt(", "bomb"),
        ("func cast(", "var count:int=R.SECOND_EX", "charge"),
        ("var count:int=R.SECOND_EX", "static func silk_launch(", "extra"),
        ("func _stoke(", "func _open_kiln(", "charge"),
        ("func send(", "static func extra_path(", "extra"),
        ("func summon(", "func _unfold_mirrors(", "boss"),
    ]:
        src = _span(src, start, end, "p.hero", f"p.mod_{role}()")
    src = src.replace("CONTACT[p.hero]", "CONTACT[p.mod_bomb()]")
    src = _replace(src, "ACCENTS[p.hero]", "ACCENTS[p.mod_bomb()]")
    src = _replace(src, "bomb_accent.emit(p.side,p.hero", "bomb_accent.emit(p.side,p.mod_bomb()")
    src = _replace(src, "if p.hero==R.BRIDE:p.parasol_pose", "if p.mod_charge()==R.BRIDE:p.parasol_pose")
    # The two escort rings were removed from the mirror array specifically.
    src = _replace(src, "(0 if p.mod_extra()==R.FORGE else 2)", "(0 if p.mod_boss()==R.FORGE else 2)")
    if opt["mode"] == "challenge":
        src = _replace(src, "var diff = a.hp - b.hp\n\t\tif diff == 0: diff = a.score - b.score",
                       "var diff = a.score - b.score\n\t\tif diff == 0: diff = a.hp - b.hp")
    elif opt["mode"] == "survival":
        src = _replace(src, "if p.guarded() or (p.immune>0 and source!=FIEND):return",
                       "if p.side==1 or p.guarded() or (p.immune>0 and source!=FIEND):return")
        src = _replace(src, """var a = pilots[0]
		var b = pilots[1]
		var diff = a.hp - b.hp
		if diff == 0: diff = a.score - b.score
		_finish(0 if diff>0 else (1 if diff<0 else 2), &"time")""", '_finish(0, &"time")')
    return src


def _view(out):
    def read(file):
        return (ROOT/file).read_text(encoding="utf8")

    battle = read(BATTLE)
    battle = _replace(battle, "Bomb.new(p.side,p.hero)", "Bomb.new(p.side,p.mod_bomb())")
    battle = _replace(battle, "if vision.visible and a.chest:", "if vision.visible and a.chest and vision.procession:")
    battle = _replace(battle, "if p.hero!=R.BRIDE:arts[i].show_at(p,reduced)",
        """if p.hero!=R.BRIDE:
			arts[i].show_at(p,reduced)
			if arts[i].visible and arts[i].procession:
				arts[i].procession.flood(p.blast_age,p.pos,p.pos,reduced)""")
    battle = _replace(battle, "Bomb.INK[p.hero]", "Bomb.INK[p.mod_bomb()]")
    battle = _span(battle, '&"cast":', '&"hurt":', "p.hero", "p.mod_charge()")
    battle = _replace(battle, "not reduced and p.hero!=R.BRIDE:", "not reduced and p.mod_normal()!=R.BRIDE:")
    for role in ("SWORD", "SEAL"):
        for begin, end in (("var dye=R.COLORS[p.hero]", "if sim.touring:"), ("var spin=local_clock*2", "if p.hero==R.BRIDE:")):
            battle = _span(battle, begin, end, "p.hero==R."+role, "p.mod_charge()==R."+role)
    battle = _replace(battle, "QinStrings.new() if p.hero==R.QIN else null",
                      "QinStrings.new() if R.QIN in [p.mod_charge(),p.mod_bomb()] else null")
    battle = _replace(battle, "strings[i].play(p,sim.tick,reduced)", "strings[i].play(p,sim.tick,reduced,p.mod_bomb()==R.QIN)")
    out[BATTLE] = battle
    arts = _replace(read(ARTS), "var hero:int", "var hero:int\nvar actor:int\nvar response:int")
    arts = _replace(arts, "hero=sim.pilots[0].hero", """actor=sim.pilots[0].hero
	hero=sim.pilots[0].mod_charge()
	response=sim.pilots[0].mod_boss() if rank==3 else sim.pilots[0].mod_extra()""")
    arts = _span(arts, "func reply(", "func tip(", "match hero:", "match response:")
    arts = _span(arts, "func reply(", "func tip(", "hero!=R.BRIDE", "response!=R.BRIDE")
    out[ARTS] = _replace(arts, "var dt=tick-release", """var dt=tick-release
	if actor!=hero or response!=actor:
		if rank==1 or dt<0:return R.SKILLS[actor]+"  ·  "+R.ART_HINT[hero]
		if rank==2:return "破界  ·  "+R.EX[actor]
		return "法相  ·  "+R.BOSSES[actor]""")
    out[AUDIO] = _replace(read(AUDIO), "var hero=ids[lane]", """var hero=ids[lane]
	var game=timeline.get_ref() if timeline else null
	if game:
		var actor=game.pilots[lane]
		if kind==&"shoot":hero=actor.mod_normal()
		elif kind in [&"cast",&"tier",&"focus",&"release"]:hero=actor.mod_charge()
		elif kind==&"bomb":hero=actor.mod_bomb()""")
    out[AUDIO] = _replace(out[AUDIO], "if p.hero==R.SWORD and p.charging", "if p.mod_charge()==R.SWORD and p.charging")
    hud = _span(out[HUD], "func _cast_marks(", "func _pilot(", "p.hero", "p.mod_charge()")
    hud = _replace(hud, "var who=e.info.hero", "var who=app.sim.pilots[e.lane].hero")
    hud = hud.replace("p.blast_age/D.BOMB_TIME", "p.blast_age/p.mod_guard()")
    hud = _replace(hud, "R.BOMBS_DESC[p.hero]", "R.BOMBS_DESC[p.mod_bomb()]")
    hud = _replace(hud, "var spoken=p.hero==R.SWORD", "var spoken=p.mod_bomb()==R.SWORD")
    hud = _replace(hud, 'var hero=e.info.get("hero",p.hero)', 'var hero=p.hero')
    hud = _span(hud, "func _bomb_name(", "func _gauge(", "for j in 4:", """var count=R.BOMBS[p.hero].length()
		var step_y=minf(83.,330./count)
		for j in count:""")
    hud = _replace(hud, "y+83.*j+drift*.62", "y+step_y*j+drift*.62")
    hud = _replace(hud, "at.y,124,89,Color(col,ink)", "at.y,124,roundi(step_y*1.07),Color(col,ink)")
    out[HUD] = hud


def _roster(catalog, text, doc, index):
    names = doc["names"]
    for key, value in [("NAMES", doc["name"]), ("TITLES", doc["title"]),
                       ("SKILLS", names["charge"]), ("EX", names["extra"]),
                       ("BOMBS", names["bomb"]), ("BOSSES", names["boss"])]:
        m, items = catalog.array(R, key)
        items[index] = value
        text = _replace(text, m.group(), "const "+key+" = "+json.dumps(items, ensure_ascii=False))
    m = catalog.match(R, r'^const COLORS = .*')
    values = re.findall(r'Color\("[0-9a-fA-F]{6}"\)', m.group())
    values[index] = f'Color("{doc["color"][1:]}")'
    return _replace(text, m.group(), "const COLORS = ["+", ".join(values)+"]")


def render(catalog, doc, opt):
    """Apply the five slots to validated data, leaving production files alone."""
    left = catalog.keys.index(doc["base"])
    right = catalog.keys.index(opt["right"])
    values = {key: v for key, v in doc["changes"].items() if not key.startswith("bomb.")}
    slots = {key: catalog.keys.index(value) for key, value in doc["skills"].items()}
    setup = settings(dict(left=left, right=right, level=opt["level"], stage=opt["stage"],
                          wave=opt["wave"], seed=opt["seed"], auto=int(opt["auto"])))
    out = catalog.render(values, setup)
    out[D] = _gameplay(out[D], doc, opt, slots, left)
    if any(rule["enabled"] for rule in doc.get("logic",{}).values()):
        import logic_runtime
        out[D] = logic_runtime.install(out[D], doc["logic"])
    out[R] = _roster(catalog, out[R], doc, left)
    _view(out)
    ink = "rift/ui/ink.gd"
    out[ink] = _replace((ROOT/ink).read_text(encoding="utf8"),"const PORTRAITS=[","static var PORTRAITS=[")
    return out


class Session(LabSession):
    def __init__(self, work=ROOT / ".rift-work/character-editor", headless=False):
        super().__init__(work, headless)

    def enqueue(self, doc=None, settings=None, data=None):
        if doc is None:
            return super().enqueue()
        doc, opt = validate(deepcopy(doc), settings)
        # Donor tuning edits a per-archetype entry, shared by the opponent.
        # Unmodified slots and player-specific bomb values are always safe.
        for f in fields(Catalog(), doc["base"], doc["skills"]):
            if (f["id"] in doc["changes"] and f["slot"] not in ("base", "bomb")
                    and doc["skills"][f["slot"]] == opt["right"]):
                raise ValueError("对手也使用调过数值的「"+f["label"]+"」，请换一个陪练，避免影响对手。")
        return super().enqueue(doc, opt, data)

    def _update(self, doc, opt, data):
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
            self.live = {}
            self.applied = None
            if doc is None:
                self._status("试玩已结束", "closed")
                return
            catalog = Catalog()
            prepare(path, self._status, render(catalog, doc, opt))
            if Catalog().rev != catalog.rev:
                raise ValueError("同步期间工程已更新，请刷新页面再启动。")
            left = catalog.keys.index(doc["base"])
            appearance.install(path, left, doc.get("appearance", {}), data)
            face = appearance.portrait(io.BytesIO(data)) if data else b""
            portrait = path / ".character_portrait.png"
            portrait.unlink(missing_ok=True)
            if face:
                with portrait.open("xb") as f:
                    f.write(face)
            write(path / "snapshot.gd", (LAB / "snapshot.gd").read_text(encoding="utf8"))
            write(path / "playtest.gd", (HERE / "playtest.gd").read_text(encoding="utf8"))
            save_json(path / "setup.json", dict(opt, left=left, right=catalog.keys.index(opt["right"]),
                      name=doc["name"], title=doc["title"], names=doc["names"], skills=doc["skills"]))
            (path / "stop.flag").unlink(missing_ok=True)
            (path / "live.json").unlink(missing_ok=True)
            args = ["--headless"] if self.headless else []
            args.extend(["--script", "res://playtest.gd", "--", "--test"])
            self._status("正在加载角色与场景", "starting")
            with (path / "console.log").open("wb") as output:
                self.game = subprocess.Popen(command(path, *args), cwd=path,
                        stdin=subprocess.DEVNULL, stdout=output, stderr=subprocess.STDOUT,
                        creationflags=HIDDEN)
            self.started_at = time.monotonic()
            self.applied = dict(doc=doc, settings=opt, rev=catalog.rev)
        except Exception as e:
            self._status(str(e), "error")
        finally:
            with self.lock:
                self.busy = False
