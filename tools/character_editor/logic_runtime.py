"""Attach the skill editor's fixed combat hooks to a private Duel copy."""
import json
from pathlib import Path
import re


SCRIPT = Path(__file__).resolve().parent / "assets" / "skill_logic.gd"
EVENTS = ("normal", "charge", "extra", "boss", "bomb", "hit", "kill", "reflect")


def _replace(source, old, new):
    if source.count(old) != 1:
        raise ValueError("游戏版本已变化，无法安装连招规则：" + old[:42])
    return source.replace(old, new)


def install(source: str, logic: dict) -> str:
    """Called only with normalized rules. Text from a mod stays JSON data."""
    if not logic:
        return source
    enabled = {key: logic[key] for key in EVENTS if key in logic and logic[key]["enabled"]}
    if not enabled:
        return source
    # Serialize twice, so the only user data in the script is a quoted JSON
    # string. This stays safe even if a later editor adds free text fields.
    payload = json.dumps(enabled, allow_nan=False, ensure_ascii=False, separators=(",", ":"))
    data = json.dumps(payload, ensure_ascii=True)
    base = re.search(r"func mod_normal\(\)->int:\n\s*return \d+ if hero==(\d+) and side==0", source)
    actor = int(base[1]) if base else -1
    source = _replace(source, "class Piece:\n", """class Piece:
	var mod_custom = false
	var mod_event = ""
	var mod_split = false
""")
    for old, new in (
        # Add a volley only once the corresponding native action took place.
        ('\n\telif p.charging:\n\t\t# A brief cancelled charge',
         '\n\t\t\t_mod_fire("normal",p,shot.pos)\n\telif p.charging:\n\t\t# A brief cancelled charge'),
        ("\nstatic func silk_launch(", """
	_mod_fire("charge",p,p.pos,lv)
	if lv==2:_mod_fire("extra",p,p.pos)
	if lv==3:_mod_fire("boss",p,p.pos)

static func silk_launch("""),
        ("\nfunc _hurt(p:Pilot,", '\n\t_mod_fire("bomb",p,p.pos)\n\nfunc _hurt(p:Pilot,'),
        # A delayed jump is a friendly hit. Resolve after moving and firing,
        # before lane collisions can consume a successfully returned fireball.
        ("\tfor item in pieces:\n\t\tif item.dead or item.age < 0:continue\n\t\tif item.kind==BOSS",
         "\t_mod_jump()\n\tfor item in pieces:\n\t\tif item.dead or item.age < 0:continue\n\t\tif item.kind==BOSS"),
        ("func _weapon(q:Piece):", """func _weapon(q:Piece):
	if q.mod_custom and q.kind==SHOT:
		_mod_fly(q)
		return"""),
        # A projectile's chosen skin must not replace its edited damage.
        ("if q.kind == SHOT and obj.kind in", "if q.kind == SHOT and not q.mod_custom and obj.kind in"),
        ("_hit(obj,power,pilots[q.side],q.chain)", "_mod_weapon_hit(q,obj,power)"),
        ("_hit(obj,obj.hp,pilots[q.side],0)", "_mod_weapon_hit(q,obj,obj.hp)"),
        ("_hit(o,2 if q.tempered else 1,pilots[q.side],0)", "_mod_weapon_hit(q,o,2 if q.tempered else 1)"),
        ("depth:int, swept=false):", "depth:int, swept=false, mod_origin=false):"),
        ("\t\t\t_break_ember(o,p)", """			_break_ember(o,p)
			if not mod_origin:_mod_fire("reflect",p,o.pos)"""),
        ("\t\t\tb.swept = swept", """			b.swept = swept
			b.mod_custom = mod_origin"""),
        ("\nfunc _transfer(o:Piece,", """
			if not mod_origin and o.kind==FOE:_mod_fire("kill",p,o.pos)

func _transfer(o:Piece,"""),
    ):
        source = _replace(source, old, new)
    return (source + f"\nconst MOD_ACTOR = {actor}\nconst MOD_JSON = {data}\n"
            + SCRIPT.read_text(encoding="utf8"))
