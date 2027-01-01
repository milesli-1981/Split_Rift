"""Portable trigger rules never accept script, path, or resource expressions."""
import sys
from pathlib import Path
import unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import skill_rules as rules
import studio


class LogicTests(unittest.TestCase):
    def test_all_events(self):
        all_events = rules.validate({k:{} for k in rules.EVENTS})
        self.assertEqual(len(all_events),8)
        self.assertEqual(all_events["normal"]["every"],1)
        self.assertEqual(all_events["normal"]["path"],"fan")
        self.assertEqual(all_events,rules.validate(all_events))
        all_events["normal"]["count"]=9
        self.assertEqual(all_events["hit"]["count"],3)
        self.assertEqual(rules.validate({}),{})

    def test_untrusted_input(self):
        for value in (None, 1, "code", [], {"title":{}}, {"kill":None}):
            with self.assertRaises(ValueError):
                rules.validate(value)
        for params in ({"tier":1},{"enabled":1},{"every":0},{"every":True},{"every":.5},
                       {"path":"../foo"},{"script":"return 1"},{"style":-1},{"spread":500},
                       {"cooldown":float("nan")},{"damage":float("inf")},{"count":300},
                       {"blast":221},{"summon":-1},{"chain":15},{"speed":801},{"split":6},
                       {"homing":40.001},{"reach":0},{"cooldown":.051}):
            with self.assertRaises(ValueError):
                rules.validate({"normal":params})
        with self.assertRaises(ValueError):
            rules.skill(dict(format=rules.FORMAT,event="kill",rule={},extra=True))

    def test_share(self):
        studio_app=studio.Studio()
        request=dict(format=rules.FORMAT,event="charge",rule=dict(tier=3,path="ring",count=8,
                     speed=810,damage=4,chain=3,homing=120,blast=104,summon=1,cooldown=.55))
        response=studio_app.request("/check-skill",studio.encode(request))
        self.assertEqual(response["rule"],rules.DEFAULT|request["rule"])
        row=studio_app.templates[3]
        char=dict(format=studio.MOD,doc=row["doc"]|{"logic":{"charge":response["rule"]}},options=row["options"])
        self.assertEqual(studio.read_pack(studio.pack(char,b""))[0],char)
        del char["doc"]["logic"]
        self.assertEqual(studio.read_pack(studio.pack(char,b""))[0]["doc"]["logic"],{})

    def test_sample(self):
        path=studio.HERE/"examples/赤绡·流火.riftmod"
        item,info,raw=studio.read_pack(path.read_bytes())
        self.assertEqual(set(item["doc"]["logic"]),{"normal","charge","reflect"})
        self.assertEqual(item["doc"]["logic"]["normal"]["every"],3)
        self.assertEqual(info["triangles"],7300)
        exported=rules.skill(studio.obj((path.parent/"群狐引火.riftskill").read_bytes()))
        self.assertEqual(exported["rule"],item["doc"]["logic"]["charge"])

