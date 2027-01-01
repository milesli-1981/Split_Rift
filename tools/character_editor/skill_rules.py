"""Data-only combo rules shared by local play, the editor and portable Mods."""
import math

EVENTS = ("normal","charge","extra","boss","bomb","hit","kill","reflect")
PATHS = ("straight","fan","ring","wave")
# low, high, increment, default. Keep all client ranges synchronized with validation.
LIMITS = {
    "every": (1,20,1,1), "cooldown": (0,12,.05,0), "tier": (0,3,1,0),
    "count": (1,9,1,3), "spread": (5,180,1,60), "speed": (300,1800,10,900),
    "damage": (1,12,1,1), "style": (0,5,1,0), "homing": (0,540,5,0),
    "split": (0,5,1,0), "blast": (0,220,1,0), "chain": (0,5,1,0),
    "reach": (60,360,1,180), "summon": (0,4,1,0),
}
DEFAULT = {k: v[3] for k,v in LIMITS.items()} | {"enabled":True,"path":"fan"}
FORMAT = "split-rift.skill/1"


def validate(logic):
    if not isinstance(logic,dict) or logic.keys()-set(EVENTS):
        raise ValueError("未知的连招触发时机")
    result = {}
    for event in EVENTS:
        if event not in logic:
            continue
        fields = logic[event]
        if not isinstance(fields,dict) or fields.keys()-DEFAULT.keys():
            raise ValueError("连招包含未知参数")
        rule = DEFAULT | fields
        if type(rule["enabled"]) is not bool or rule["path"] not in PATHS:
            raise ValueError("连招开关或弹道类型无效")
        for key, (low,high,step,_) in LIMITS.items():
            x = rule[key]
            if (type(x) not in (int,float) or not low<=x<=high or not math.isfinite(x)
                    or not math.isclose(round((x-low)/step)*step+low,x,rel_tol=0,abs_tol=1e-8)):
                raise ValueError(f"连招参数 {key} 超出范围或步长不符")
            rule[key] = round(x,2) if key=="cooldown" else int(round(x))
        if event!="charge" and rule["tier"]!=0:
            raise ValueError("只有蓄力释放可限制档位")
        result[event] = rule
    return result


def skill(data):
    if (not isinstance(data,dict) or set(data)!={"format","event","rule"}
            or data["format"]!=FORMAT or data["event"] not in EVENTS):
        raise ValueError("需要裂隙斗法连招文件 v1")
    event = data["event"]
    return dict(format=FORMAT,event=event,rule=validate({event:data["rule"]})[event])
