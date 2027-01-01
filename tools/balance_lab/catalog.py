"""Type-checked bindings to the current combat scripts. Only edit private copies.

A binding records the exact source span and its rendering function. No regex is
applied to user input, and a replaced number cannot be matched a second time.
"""
import ast
import hashlib
import json
import math
import re
from decimal import Decimal

from runtime import ROOT

D = "rift/game/duel.gd"
R = "rift/game/roster.gd"
GUIDE = "rift/game/paper_guide.gd"
AI = "rift/game/opponent.gd"
HUD = "rift/ui/interface.gd"
MAIN = "rift/main.gd"
GLASS = "rift/game/mirror_array.gd"
FORMATION = "rift/game/formation.gd"
LOGIC = (D, R, GUIDE, AI, GLASS, FORMATION)
NUM = r"(?<![\w.])(\d+(?:\.\d*)?|\.\d+)(?![\d.])"
PX = "像素"
VEL = "像素/秒"
ACC = "像素/秒²"
SEC = "秒"
PTS = "分"
FLIGHTS = ["直线", "蛇行", "折返", "回旋", "俯冲", "月牙", "雁回", "盘涡",
           "合流", "游龙", "分燕", "横渡", "探海"]
OPTIONS = dict(left=(0, 5, 0), right=(0, 5, 1), level=(0, 2, 1), stage=(0, 3, 0),
               seed=(1, 999999999, 402), wave=(0, 15, 0), mode=(0, 2, 0),
               auto=(0, 1, 1), scenario=(0, 3, 0), seconds=(10, 300, 30))


def settings(data):
    if not isinstance(data, dict) or data.keys() - OPTIONS.keys():
        raise ValueError("试玩设置无效")
    out = {}
    for key, (lo, hi, default) in OPTIONS.items():
        x = data.get(key, default)
        if type(x) is not int or not lo <= x <= hi:
            raise ValueError(f"试玩设置 {key} 超出范围")
        out[key] = x
    return out


def literal(value):
    if isinstance(value, list):
        return json.dumps(value, separators=(",", ":"), allow_nan=False)
    return str(value)


class Catalog:
    def __init__(self, root=ROOT):
        self.source = {f: (root / f).read_text(encoding="utf-8")
                       for f in (*LOGIC, HUD, MAIN, "project.godot")}
        self.rev = hashlib.sha256(json.dumps(self.source).encode()).hexdigest()[:12]
        self.version = self.match("project.godot", r'^config/version="([^"]+)"').group(1)
        self.keys = self.array(R, "KEYS")[1]
        self.names = self.array(R, "NAMES")[1]
        self.meta = {key.lower(): self.array(R, key)[1] for key in
                     ("TITLES", "BOSSES", "ASPECT_MARKS", "SKILLS", "BOMBS", "EX", "STAGES", "DIFFICULTIES")}
        self.meta["glass_first"] = float(self.match(GLASS, r"^const FIRST=([0-9.]+)$").group(1))
        self.pages = []
        self.fields = {}
        self.edits = {}
        self.rules = []
        self.heroes()
        self.monsters()
        self.common()
        self.waves()
        self.defaults = {k: f["base"] for k, f in self.fields.items()}
        self.validate(self.defaults)

    def describe(self):
        return dict(version=self.version, rev=self.rev, keys=self.keys, names=self.names,
                    meta=self.meta, pages=self.pages, fields=list(self.fields.values()),
                    rules=self.rules, settings=settings({}))

    def match(self, file, pattern):
        hits = list(re.finditer(pattern, self.source[file], re.M))
        if len(hits) != 1:
            raise ValueError(f"工程数值结构已变动 · {file} · {pattern[:72]} 匹配 {len(hits)} 处")
        return hits[0]

    def array(self, file, name):
        m = self.match(file, r"^const\s+" + name + r"[ \t]*=[ \t]*(\[[^\n]*\])")
        return m, ast.literal_eval(m.group(1))

    def page(self, tab, key, title, info, icon):
        self.pages.append(dict(tab=tab, id=key, title=title, info=info, icon=icon))

    def field(self, group, key, label, default, lo, hi, step, unit="", hint="", choices=None):
        if key in self.fields:
            raise ValueError("重复参数 " + key)
        self.fields[key] = dict(page=self.pages[-1]["id"], group=group, id=key, label=label,
                                base=default, min=lo, max=hi, step=step, unit=unit,
                                hint=hint, choices=choices)
        return key

    def edit(self, file, span, keys, renderer):
        self.edits.setdefault(file, []).append((*span, tuple(keys), renderer))

    def bind(self, group, key, label, anchor, lo, hi, step, unit="", hint="", *,
             file=D, index=0, choices=None):
        if "@" in anchor:
            pattern = NUM.join(re.escape(part) for part in anchor.split("@"))
        else:
            pattern = r"^const\s+" + anchor + r"[ \t]*=[ \t]*" + NUM
        m = self.match(file, pattern)
        n = index + 1
        base = ast.literal_eval(m.group(n))
        self.field(group, key, label, base, lo, hi, step, unit, hint, choices)
        self.edit(file, m.span(n), [key], lambda v: literal(v[key]))
        return key

    def item(self, group, key, label, file, name, i, lo, hi, step, unit="", hint=""):
        match, array = self.array(file, name)
        self.field(group, key, label, array[i], lo, hi, step, unit, hint)
        start = match.start(1)
        values = list(re.finditer(NUM, match.group(1)))
        if len(values) != len(array):
            raise ValueError(name + " 数组格式有变")
        a, b = values[i].span(1)
        self.edit(file, (a + start, b + start), [key], lambda v: literal(v[key]))

    def rule(self, a, b, msg, strict=False):
        self.rules.append(dict(a=a, b=b, msg=msg, strict=strict))

    def per_hero(self, ids, anchor, who):
        m = self.match(D, re.escape(anchor))
        self.edit(D, m.span(), ids, lambda v: literal([v[k] for k in ids]) + "[" + who + "]")

    def heroes(self):
        def pair(anchor):
            m = self.match(D, NUM.join(re.escape(p) for p in anchor.split("@")))
            return [int(m.group(1))] + [int(m.group(2))] * 5

        power = pair("return @ if hero==R.SWORD else @")
        size = pair("shot.radius = @ if p.hero == R.SWORD else @")
        hp = self.match(D, r"^\tvar hp = (\d+)\n\tvar energy")
        normal = self.match(D, r"^const SHOT_SPEED\s*=\s*" + NUM)
        sword = self.match(D, r"^const SWORD_SHOT_SPEED\s*=\s*" + NUM)
        for i, hero in enumerate(self.keys):
            self.page("hero", hero, self.names[i], self.meta["titles"][i], hero)
            k = hero + "."
            self.field("身法与普攻", k+"hp", "初始生命", int(hp.group(1)), 1, 20, 1, "点")
            self.item("身法与普攻", k+"speed", "移动速度", R, "SPEED", i, 150, 1000, 5, VEL)
            self.item("身法与普攻", k+"fire", "普攻间隔", R, "FIRE", i, .05, 1, .01, SEC,
                      "数值越小，连续射击越快")
            self.field("身法与普攻", k+"power", "普攻伤害", power[i], 1, 12, 1, "点",
                       "对小怪、火球与首领生效")
            self.field("身法与普攻", k+"shot", "弹道速度", float((normal if i else sword).group(1)),
                       300, 2200, 10, VEL)
            self.field("身法与普攻", k+"size", "普攻判定半径", size[i], 3, 48, 1, PX)
            group = "蓄力 · " + self.meta["skills"][i]
            self.item(group, k+"charge", "每层蓄力", R, "CHARGE", i, .95 if i == 1 else .3,
                      4, .01, SEC, "每层耗时相同，层数仍取决于灵力")
            self.item(group, k+"recovery", "施法冷却", R, "RECOVERY", i, .1, 3, .01, SEC)
            self.item(group, k+"release", "出招延时", R, "RELEASE", i, .015 if i == 1 else .025, .5, .005, SEC,
                      "松开到技能判定出现的时间")
            self.rule(k+"release", k+"recovery", self.names[i]+"的冷却不能短于出招延时")
            self.item(group, k+"pursuits", "二档专属追击数", R, "SECOND_EX", i, 1, 3, 1, "次",
                      "二档共四次跨场攻击，剩余为普通火球。三档仍带两道追击")
            damage = ["sword.damage = @", "fan.damage = @", "stamp.damage = @", "fox.damage = @",
                      "cinder.damage = @", "WAVE_DAMAGE"][i]
            self.bind(group, k+"damage", ["单剑伤害", "伞与红绫伤害", "单次雷击伤害", "单次扑击伤害",
                                          "首束铁花伤害", "单重音浪伤害"][i], damage, 1, 25, 1, "点")
            if i == 0:
                self.bind(group, k+"width", "剑气半宽", "sword.radius = @", 15, 115, 1, PX)
                self.bind(group, k+"tight", "前推剑距", "SWORD_TIGHT", 18, 65, 1, PX)
                self.bind(group, k+"middle", "平飞剑距", "SWORD_NORMAL", 66, 125, 1, PX)
                self.bind(group, k+"wide", "后退剑距", "SWORD_WIDE", 126, 240, 1, PX)
                self.bind(group, k+"initial", "飞剑初速", "SWORD_INITIAL", 100, 1600, 10, VEL)
                self.bind(group, k+"accel", "飞剑加速度", "SWORD_ACCELERATION", 0, 9000, 50, ACC)
                self.bind(group, k+"cap", "飞剑速度上限", "SWORD_LIMIT", 400, 3000, 10, VEL)
                self.rule(k+"initial", k+"cap", "飞剑初速不能超过速度上限")
                self.bind("追风剑与剑冢", k+"pursuit", "追风剑速度", "PURSUIT_SPEED", 300, 2200, 10, VEL)
                self.bind("追风剑与剑冢", k+"peak", "剑冢加速倍率", "PEAK_SPEED", 1, 2, .01, "倍",
                          "剑冢在场时作用于普攻、蓄力剑、追风剑和剑阵")
            elif i == 1:
                self.bind(group, k+"silk", "红绫判定半径", "SILK_RADIUS", 8, 65, 1, PX)
                self.bind(group, k+"hit", "重复命中间隔", "@ if q.kind==FAN else 5.0", .06, .9, .01, SEC)
                self.bind("反击 · 赤线劫", k+"bloom", "双花飞行速度", "BLOOM_SPEED", 350, 2200, 10, VEL)
                self.bind(group, k+"thread", "拉出红线的横向距离", "THREAD_REACH", 80, 420, 1, PX)
                self.bind("反击 · 赤线劫", k+"flower", "单花判定半径", "q.radius=@", 10, 65, 1, PX)
                for level in (1, 2, 3):
                    title = "引魂伞 · " + "一二三"[level-1] + "层"
                    self.item(title, k+"time"+str(level), "驻留时间", R, "PARASOL_SECONDS", level, 1.5, 9, .1, SEC)
                    self.item(title, k+"flying"+str(level), "升空半径", D, "FLYING", level, 24, 160, 1, PX)
                    self.item(title, k+"canopy"+str(level), "开伞半径", D, "CANOPY", level, 60, 260, 1, PX)
                    self.rule(k+"flying"+str(level), k+"canopy"+str(level), title+"开伞半径不能小于升空半径")
            elif i == 2:
                self.bind(group, k+"radius", "落雷半径", "stamp.radius = @", 30, 260, 1, PX)
                self.bind(group, k+"span", "成符的横向跨度", "INK_SPAN", 70, 260, 1, PX)
                self.bind(group, k+"ink", "保留笔迹长度", "INK_LENGTH", 280, 760, 1, PX)
                self.bind(group, k+"gap", "落雷间隔", "stamp.age = -j*@", .04, .35, .001, SEC)
            elif i == 3:
                self.bind(group, k+"radius", "灵狐判定半径", "fox.radius = @", 8, 65, 1, PX)
                self.bind(group, k+"reach", "合猎选敌半宽", "HUNT_REACH", 50, 280, 1, PX)
                self.bind(group, k+"run", "灵狐速度", "fox.velocity = Vector2.UP.rotated((j-1.5)*0.46)*@", 200, 1400, 10, VEL)
                self.bind(group, k+"hits", "每只命中上限", "if q.step>=@: q.dead = true", 1, 6, 1, "次")
            elif i == 4:
                basic = "身法与普攻"
                self.bind(basic, k+"third", "第三击锤头附加伤害", "HAMMER_BONUS", 1, 8, 1, "点")
                self.bind(basic, k+"splash", "第三击震荡半径", "HAMMER_SPLASH", 35, 134, 1, PX)
                self.bind(group, k+"stoke", "小炉吐火间隔", "BRAZIER_PERIOD", 12, 60, 1, "帧",
                          "战斗每秒 60 帧，第一发仍在按住蓄力 0.4 秒后射出")
                self.bind(group, k+"ember", "小炉单发伤害", "BRAZIER_DAMAGE", 1, 5, 1, "点")
                self.bind(group, k+"back", "回山锤单程伤害", "HAMMER_DAMAGE", 1, 16, 1, "点")
                self.bind(group, k+"reach", "回山锤判定半径", "HAMMER_REACH", 15, 86, 1, PX)
                self.bind(group, k+"speedHammer", "回山锤速度", "HAMMER_SPEED", 820, 1650, 10, VEL)
                self.bind(group, k+"radius", "铁花判定半径", "cinder.radius = @", 5, 60, 1, PX)
                self.bind(group, k+"strike", "落砧震荡半径", "ANVIL_RADIUS", 54, 160, 1, PX)
                self.bind(group, k+"flowers", "打铁花单目标上限", "FLOWER_LIMIT", 1, 5, 1, "束",
                          "同一次打铁花，每多中一束，伤害减少 1 点，最低为 1 点")
                self.bind(group, k+"run", "铁花速度", "CINDER_SPEED", 510, 1900, 5, VEL)
                self.bind(group, k+"sunder", "开炉重锤伤害", "SUNDER_DAMAGE", 1, 10, 1, "点")
                self.bind(group, k+"shock", "开炉重锤震荡半径", "SUNDER_RADIUS", 64, 156, 1, PX)
                self.bind(group, k+"mouth", "三昧炉炉口半宽", "KILN_MOUTH", 38, 122, 1, PX)
                self.bind(group, k+"duration", "留炉时间", "KILN_SPAN", 1, 10, .1, SEC)
                self.bind(group, k+"heat", "过炉附加伤害", "TEMPER_BONUS", 1, 6, 1, "点")
            else:
                self.bind(group, k+"span", "留弦半长", "STRING_SPAN", 88, 225, 1, PX)
                self.bind(group, k+"band", "留弦拨动半宽", "STRING_BAND", 12, 46, 1, PX)
                self.bind(group, k+"gap", "演奏动作间隔", "QIN_INTERVAL", .06, .45, .005, SEC)
                self.bind(group, k+"recoveryFrames", "留弦回弹时间", "STRING_RECOVERY", 1, 120, 1, "帧")
                self.bind(group, k+"run", "音浪速度", "WAVE_SPEED", 200, 1500, 10, VEL)
                self.bind(group, k+"max", "最大半宽", "SOUND_WIDTH", 90, 400, 5, PX)
                self.bind(group, k+"beat", "合拍判定时间", "RESONANCE_WINDOW", 3, 15, 1, "帧",
                          "战斗每秒 60 帧，从弦亮开始计算")
                self.bind(group, k+"splitDamage", "双弦追加伤害", "STRING_POWER", 0, 20, 1, "点")
        ids = lambda key: [h+"."+key for h in self.keys]
        self.per_hero(ids("power"), self.match(D, r"return (\d+ if hero==R.SWORD else \d+)").group(1), "hero")
        self.per_hero(ids("size"), self.match(D, r"shot.radius = (\d+ if p.hero == R.SWORD else \d+)").group(1), "p.hero")
        self.per_hero(ids("shot"), "SWORD_SHOT_SPEED if hero==R.SWORD else SHOT_SPEED", "hero")
        init = self.match(D, r"^\t\thero = character$")
        hp_ids = ids("hp")
        self.edit(D, init.span(), hp_ids, lambda v: init.group() + "\n\t\thp = " +
                  literal([v[k] for k in hp_ids]) + "[hero]")
        life = self.match(HUD, r"^\t\tfor k in 5:_vital\(pos.*$")
        self.edit(HUD, life.span(), hp_ids, lambda v:
                  "\t\tvar capacity=" + literal([v[k] for k in hp_ids]) + "[p.hero]\n"
                  "\t\tif capacity>5:\n"
                  "\t\t\t_vital(pos+Vector2(49*d,-11),p.hp>0,glow)\n"
                  '\t\t\ttxt("%d / %d"%[p.hp,capacity],pos.x+103*d-44,pos.y-11,88,22,PAPER,1,latin,4)\n'
                  "\t\telse:\n\t" + life.group().replace("in 5:", "in capacity:"))
        reserve = self.match(GUIDE, r"^const RESERVE\s*=\s*" + NUM)
        self.edit(GUIDE, reserve.span(1), ["bride.speed"], lambda v:
                  str(round(float(reserve.group(1))+(v["bride.speed"]-self.defaults["bride.speed"])*14/60, 3)))

    def monsters(self):
        b = self.bind
        self.page("enemy", "foe", "小怪", "队列与俯冲", "foe")
        # Preserve existing profile IDs for the first three health settings.
        hp_keys = ["first", "hp", "dive", "hp4", "hp5"]
        size_keys = ["size1", "size", "size3", "size4", "big"]
        for i, (hp, size) in enumerate(zip(hp_keys, size_keys)):
            tier = f"第 {i+1} 档"
            self.item(tier, "foe."+hp, "生命", D, "FOE_HP", i, 1, 30, 1, "点",
                      "爆炸按初始生命选档，超过 5 点按第五档计算")
            self.item(tier, "foe."+size, "碰撞半径", D, "FOE_RADIUS", i, 8, 55, 1, PX)
            self.item(tier, f"foe.blast{i+1}", "爆炸半径", D, "FOE_BLAST", i, 30, 280, 1, PX)
        b("生命与碰撞", "foe.hit", "撞击伤害", "_hurt(p, @ if item.kind == FOE else @, item.kind)", 1, 12, 1, "点")
        b("飞行轨迹", "foe.dash", "俯冲末段速度", "maxf(0,t-1.62)*@", 120, 1100, 2, VEL)
        b("飞行轨迹", "foe.turn", "俯冲横移距离", "o.target+Vector2(d*@*minf", 0, 270, 5, PX)
        b("飞行轨迹", "foe.snake", "蛇行频率", "o.phase*sin(@*t)\n\t\t2:", .5, 6, .01, "弧度/秒")
        b("飞行轨迹", "foe.zig", "折返频率", "o.phase*asin(sin(@*t))", .5, 6, .01, "弧度/秒")
        self.page("enemy", "boss", "召唤法相", "六种专属触发", "boss")
        shots = ["VOLLEY_SPEED", ".118*sign_)*@,sign_]", "THUNDER_DANGER", "dir.rotated(j*.219)*@,d]",
                 "RADIUS", "src.direction_to(target)*@,QIN_CUT"]
        for i, (h, name, hero, shot) in enumerate(zip(self.keys, self.meta["bosses"], self.names, shots)):
            title = name + " · " + hero
            self.item(title, "aspect."+h, "自动召唤所需"+self.meta["aspect_marks"][i],
                      R, "ASPECT_GOALS", i, 1, 24, 1, "次", "双方各有一尊，存续时不重置计时")
            if h == "seal":
                b(title, "lightning.radius", "落雷判定半径", shot, 28, 102, 1, PX, "四道雷各自的危险范围")
            elif h == "forge":
                b(title, "glass.width", "折光半径", shot, 4, 18, 1, PX,
                  "铜镜不可击破。仅亮光能击中，玩家的判定半径另计", file=GLASS)
                b(title, "glass.power", "每道折光伤害", "POWER", 1, 5, 1, "点",
                  "同一轮穿过多段时只结算一次", file=GLASS)
                b(title, "glass.warn", "光路预警", "WARNING", .4, .87, .01, SEC,
                  "镜片落稳后锁定目标，预警期间可走出光路", file=GLASS)
                b(title, "glass.hop", "逐镜折射间隔", "HOP", .11, .23, .001, SEC, file=GLASS)
            else:
                b(title, "bolt."+h, "弹幕基础速度", shot, 100, 1100, 1, VEL,
                  "实速还会乘以剑冢倍率" if h == "jian" else "")
        b("通用节奏", "boss.size", "法相碰撞半径", "boss.radius = @", 18, 95, 1, PX)
        b("通用节奏", "boss.start", "首轮攻击", "boss.next_hit = @", .8, 4, .01, SEC)
        b("通用节奏", "boss.period", "基础攻击周期", "PERIOD", .45, 4, .01, SEC,
          "首轮后按各法相的长短拍调整，实际间隔至少留出预警和一帧")
        b("通用节奏", "boss.windup", "预警时长", "WINDUP", .1, 1.5, .01, SEC)
        b("通用节奏", "boss.bolt", "弹幕判定半径", "bolt.radius=@\n\t\t\tbolt.life", 4, 30, 1, PX)
        self.rule("boss.windup", "boss.period", "法相预警必须短于攻击周期", True)
        self.rule("boss.windup", "boss.start", "法相首轮攻击不能早于预警结束")
        self.page("enemy", "moon", "月轮", "连爆引燃后进入狂热", "moon")
        b("月轮", "moon.at", "出现时间", "not moon_sent and time>=@", 0, 240, 1, SEC)
        b("月轮", "moon.hp", "月轮生命", "moon.scale_hp(@)", 1, 30, 1, "点")
        b("月轮", "moon.size", "判定半径", "moon.radius=@", 10, 65, 1, PX)
        b("月轮", "moon.speed", "下落速度", "moon.velocity.y=@", 40, 450, 2, VEL)
        b("击破增益", "moon.time", "连续送火时长", "p.fever = @", 1, 35, 1, SEC)
        b("击破增益", "moon.energy", "增益期击杀回灵", "p.energy+(@ if p.fever>0 else @)", 0, 30, 1, "点")
        ring = self.match(HUD, r"p\.fever/(\d+\.)")
        self.edit(HUD, ring.span(1), ["moon.time"], lambda v: str(float(v["moon.time"])))
        self.page("enemy", "fiend", "死神", "终局追猎", "fiend")
        b("登场条件", "fiend.at", "最迟登场", "not death_sent and (time>=@", 0, 300, 1, SEC,
          "大于对局时长时，仅能通过双方停火提前登场")
        wait = self.match(D, r"pilots\[0\]\.idle_fire>=(\d+\.)-\.000001 and pilots\[1\]\.idle_fire>=(\d+\.)-\.000001")
        if wait.group(1) != wait.group(2):
            raise ValueError("死神停火计时已分离")
        self.field("登场条件", "fiend.idle", "双方停火", float(wait.group(1)), 3, 180, 1, SEC)
        for n in (1, 2):
            self.edit(D, wait.span(n), ["fiend.idle"], lambda v: literal(v["fiend.idle"]))
        b("追猎", "fiend.life", "存续时长", "fiend.life=@", 3, 120, 1, SEC)
        b("追猎", "fiend.size", "判定半径", "fiend.radius=@", 10, 100, 1, PX)
        chase = "pilots[o.side].pos,(@+minf(t*@,@))*STEP"
        b("追猎", "fiend.speed", "起步速度", chase, 30, 600, 2, VEL)
        b("追猎", "fiend.accel", "追击加速度", chase, 0, 100, 1, ACC, index=1)
        b("追猎", "fiend.extra", "附加速度上限", chase, 0, 700, 2, VEL, index=2)
        b("追猎", "fiend.lock", "放逐保护", "o.phase = @\n\t\t_transfer", .2, 4, .05, SEC)

    def common(self):
        b = self.bind
        self.page("general", "match", "对局规则", "开局与受击", "duel")
        b("开局", "match.time", "对局时长", "LIMIT", 10, 300, 1, SEC)
        b("开局", "match.bombs", "初始大招", "var bombs = @", 0, 3, 1, "次")
        b("开局", "match.energy", "初始灵力", "var energy = @", 0, 30, 1, "点", "20 点可蓄两层，30 点可蓄三层")
        b("开局", "match.energyGain", "击杀回灵", "p.energy+(@ if p.fever>0 else @)", 0, 30, 1, "点", index=1)
        b("受击与保护", "match.bomb", "大招无敌", "BOMB_TIME", 1.1, 8, .05, SEC, "清场仍在各自的动作接触帧触发")
        b("受击与保护", "match.radius", "人物判定半径", "HURT_RADIUS", 2, 45, 1, PX)
        b("受击与保护", "match.stun", "受击硬直", "p.stun = @", 0, 3, .05, SEC)
        b("受击与保护", "match.immune", "受击无敌", "p.immune = @", .1, 6, .05, SEC)
        b("受击与保护", "match.hit", "法术碰撞伤害", "_hurt(p, @ if item.kind == FOE else @, item.kind)",
          1, 20, 1, "点", "火球、专属反击、首领及弹幕共用", index=1)
        b("普攻", "match.shotTime", "普攻存续时间", "shot.life = @", .3, 4, .05, SEC)
        self.page("general", "fireball", "火球反击", "弹速与逐级强化", "fire")
        b("火球核心", "fireball.hp", "非连爆初发耐久", "obj.scale_hp(@)", 1, 15, 1, "点",
          "最后一击决定归属，第三次反弹后再打破即转化")
        b("火球核心", "fireball.size", "基础半径", "BASE_RADIUS", 10, 60, 1, PX)
        b("火球核心", "fireball.grow", "每次反弹增大", "RADIUS_GAIN", 0, 14, 1, PX)
        b("火球核心", "fireball.score", "每次击破得分", "hitter.score+=@", 0, 2000, 10, PTS)
        for i, group in enumerate(["初发火球", "第一次反弹", "第二次反弹", "第三次反弹"]):
            k = "fireball."+str(i)+"."
            self.item(group, k+"cross", "跨屏时间", D, "FLIGHT_TIME", i, .2, 2, .01, SEC)
            self.item(group, k+"speed", "下落初速", D, "FALL_SPEED", i, 100, 1000, 1, VEL)
            self.item(group, k+"accel", "下落加速度", D, "FALL_ACCEL", i, 0, 1500, 1, ACC)
        self.page("general", "combo", "连击与连爆", "伤害与积分", "blast")
        b("连击", "combo.time", "续连时限", "STREAK_TIME", .3, 6, .05, SEC)
        points = "p.score += @+mini(@,p.chain-1)*@+bonus"
        b("连击", "combo.score", "单只基础分", points, 0, 2000, 5, PTS)
        b("连击", "combo.gain", "每连额外得分", points, 0, 500, 5, PTS, index=2)
        b("连击", "combo.cap", "额外计分层数上限", points, 0, 60, 1, "层", index=1)
        b("连爆", "combo.start", "送火起始连爆", "CASCADE_START", 2, 30, 1, "连",
          "同一串爆炸达到门槛后，在间隔的整数倍送火")
        b("连爆", "combo.every", "送火间隔", "CASCADE_INTERVAL", 1, 10, 1, "连")
        b("连爆", "combo.feverStart", "狂热送火起始连爆", "CASCADE_FEVER_START", 2, 30, 1, "连")
        b("连爆", "combo.damage", "首爆伤害", "FIRST_BLAST", 1, 20, 1, "点")
        b("连爆", "combo.depth", "伤害与奖励上限", "BLAST_CAP", 1, 15, 1, "重", "每多一重伤害加 1，最高连爆记录仍能增加")
        b("连爆", "combo.bonus", "每重额外得分", "BLAST_BONUS_STEP", 0, 1000, 5, PTS)
        b("来球与月轮", "combo.radius", "接爆基础半径", "RELAY_RADIUS", 30, 280, 1, PX)
        b("来球与月轮", "combo.grow", "每重半径增量", "RELAY_GROWTH", 0, 25, 1, PX,
          "从首爆算起，最多累计六次")
        self.page("general", "spawn", "出怪节奏", "波次间隔", "wave")
        pace = "next_wave += maxf(@,@-wave*@)"
        b("出怪时间", "spawn.start", "首波预警时间", "var next_wave = @", 0, 10, .05, SEC)
        b("出怪时间", "spawn.lead", "预警到入场", "foe.age = -@-j*", .1, 3, .01, SEC)
        b("出怪时间", "spawn.base", "初始间隔基数", pace, 1, 14, .05, SEC, "首次间隔会扣除一次递减值", index=1)
        b("出怪时间", "spawn.step", "每波缩短", pace, 0, .6, .001, SEC, index=2)
        b("出怪时间", "spawn.min", "最短间隔", pace, 1, 12, .05, SEC)
        self.rule("spawn.min", "spawn.base", "最短出怪间隔不能大于初始基数")

    def waves(self):
        lines = self.match(D, r"^const WAVES\s*=\s*(\[\n[\s\S]+?^\])")
        self.formation = ast.literal_eval(lines.group(1))
        if len(self.formation) != 16:
            raise ValueError("波次数量已变更，请同步试玩范围")
        for i, wave in enumerate(self.formation):
            page = f"wave{i+1}"
            self.page("wave", page, f"第 {i+1:02d} 波", f"{len(wave)} 组", "wave")
            for j, row in enumerate(wave):
                if len(row) != 7:
                    raise ValueError("波次数组结构已变更")
                k = f"{page}.{j+1}."
                g = f"第 {j+1} 组"
                self.field(g, k+"style", "移动方式", row[0], 0, len(FLIGHTS)-1, 1, choices=FLIGHTS)
                self.field(g, k+"x", "出生横坐标", row[1], 30, 770, 1, PX, "单侧宽 800。横渡从侧边入场，建议填 30 或 770")
                self.field(g, k+"count", "每侧数量", row[2], 1, 24, 1, "只")
                self.field(g, k+"speed", "队列速度", row[3], 80, 700, 1, VEL, "编队越快，走完路线越早。俯冲只改变出场间隔")
                self.field(g, k+"gap", "前后间距", row[4], 0, 250, 1, PX, "间距除以队列速度是出场时差。转弯减速时会靠拢")
                self.field(g, k+"swing", "横摆幅度", row[5], -340, 340, 1, PX, "正值向右，负值向左。直线与俯冲不使用")
                self.field(g, k+"elite", "护甲怪序号", row[6]+1, 0, 24, 1, "号", "从 1 开始，0 表示无护甲怪")
                self.rule(k+"elite", k+"count", f"第 {i+1} 波{g}的护甲序号超出数量")
        self.edit(D, lines.span(1), [k for k in self.fields if k.startswith("wave")],
                  lambda v: literal(self.wave_rows(v)))

    def wave_rows(self, values):
        def group(k):
            return [values[k+name] for name in ("style", "x", "count", "speed", "gap", "swing")] + [values[k+"elite"]-1]
        return [[group(f"wave{i+1}.{j+1}.") for j in range(len(w))] for i, w in enumerate(self.formation)]

    def active_settings(self, changes):
        # Retired durability, kill rewards and rapid-return counters have no
        # equivalent. Keep all unrelated settings in both profiles and mods.
        if not isinstance(changes, dict):
            return changes
        removed = {"glass.hp", "boss.score", "boss.energy", "fireball.rapid", "fireball.count", "qin.bonus"}
        removed.update("boss."+h for h in self.keys)
        return {k: v for k, v in changes.items() if k not in removed}

    def validate(self, changes):
        changes = self.active_settings(changes)
        if not isinstance(changes, dict) or changes.keys() - self.fields.keys():
            raise ValueError("方案包含未知参数，请核对版本")
        out = {}
        for key, x in changes.items():
            f = self.fields[key]
            if (type(x) not in (float, int) or not f["min"] <= x <= f["max"] or not math.isfinite(x)
                    or (x != f["base"] and (Decimal(str(x))-Decimal(str(f["min"]))) % Decimal(str(f["step"])))):
                raise ValueError(f'{f["label"]} 需在 {f["min"]} 到 {f["max"]} 之间，步长 {f["step"]}')
            value = float(x) if type(f["base"]) is float or f["step"] < 1 else int(x)
            if value != f["base"]:
                out[key] = value
        v = self.defaults | out
        for rule in self.rules:
            a, b = v[rule["a"]], v[rule["b"]]
            if a > b or (rule["strict"] and a == b):
                raise ValueError(rule["msg"])
        return out

    def render(self, changes, setup=None):
        changes = self.validate(changes)
        v = self.defaults | changes
        out = {}
        for file in (*LOGIC, HUD, MAIN):
            src = self.source[file]
            start = len(src)
            for a, b, ids, render in sorted(self.edits.get(file, []), reverse=True, key=lambda e: e[0]):
                if b > start:
                    raise ValueError(f"参数重复绑定 {file} · {ids[0]}")
                start = a
                if not changes.keys().isdisjoint(ids):
                    src = src[:a] + render(v) + src[b:]
            out[file] = src
        if setup is not None:
            setup = settings(setup)
            seed = setup["seed"]
            anchor = "var sim_key=randi() if not spectator or replay_ticket<0 else 402+replay_ticket"
            if out[MAIN].count(anchor) != 1:
                raise ValueError("试玩种子位置已变更，请检查 main.gd")
            out[MAIN] = out[MAIN].replace(anchor, f"var sim_key={seed}")
            # Use identical starts for tests, the windowed game and its replay.
            init = "\tdifficulty = clampi(level,0,2)"
            schedule = "\tif waves:\n\t\t_schedule()"
            if out[D].count(init) != 1 or out[D].count(schedule) != 1:
                raise ValueError("开局结构已变更，请检查 duel.gd")
            extra = f"\n\tformation_start = {setup['wave']}"
            if setup["scenario"] == 1:
                extra += "\n\tfor p in pilots:p.energy=30"
            elif setup["scenario"] == 2:
                extra += "\n\tsummon(pilots[1])"
            elif setup["scenario"] == 3:
                extra += "\n\twaves=false"
                out[D] = out[D].replace(schedule, schedule +
                    "\n\tif tick%150==30:\n\t\tfor p in pilots:send(p,ORB,p.pos+Vector2.UP*28.)")
            out[D] = out[D].replace(init, init+extra)
        return out
