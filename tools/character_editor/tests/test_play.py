"""Bindings and optional real Godot combat checks without importing any art."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import play
from catalog import LOGIC
from runtime import engine, run, write


DOC = {
    "base": "jian", "name": '风"无\\痕', "title": "千山暮雪", "color": "#aabbcc",
    "skills": dict(normal="forge", charge="bride", extra="qin", boss="forge", bomb="beast"),
    "names": dict(charge="千灯", extra="月弦", boss="流光", bomb="雪"),
    "changes": {"jian.hp": 9, "forge.power": 5, "bride.damage": 7, "qin.pursuits": 1, "aspect.bride": 2,
                "bomb.power": 10, "bomb.duration": 2.5},
}


class TestPlay(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog = play.Catalog()

    def test_fields_follow_equipped_skills(self):
        fields = play.fields(self.catalog, DOC["base"], DOC["skills"])
        ids = {f["id"]: f["slot"] for f in fields}
        self.assertEqual(len(fields), len(ids))
        for name, slot in (("jian.hp", "base"), ("forge.power", "normal"),
                           ("bride.silk", "charge"), ("aspect.bride", "charge"), ("qin.pursuits", "extra"),
                           ("glass.power", "boss"), ("bomb.duration", "bomb")):
            self.assertEqual(ids[name], slot)
        self.assertFalse(ids.keys() & {"jian.charge", "forge.damage", "bride.bloom", "bolt.seal"})

    def test_keep_mod_when_health_is_retired(self):
        legacy = {"boss.forge": 21, "glass.hp": 4, "boss.jian": 14}
        doc, _ = play.validate(DOC | {"changes": DOC["changes"] | legacy})
        self.assertEqual(doc["changes"], DOC["changes"])
        with self.assertRaises(ValueError):
            play.validate(DOC | {"changes": {"aspect.forge": 3}})

    def test_reject_bad_recipe(self):
        for params in ({"name": "  "}, {"title": "换\n行"}, {"names": {"bomb": "x"*9}},
                       {"color": "aaa"}, {"skills": {"bomb": 5}}, {"changes": {"jian.power": 7}},
                       {"changes": {"bomb.power": 1.1}}, {"changes": {"bomb.duration": float("nan")}}):
            with self.assertRaises(ValueError):
                play.validate(DOC | params)
        for opt in ({"mode": "custom"}, {"right": "jian"}, {"seconds": 301}, {"tier": True}):
            with self.assertRaises(ValueError):
                play.validate(DOC, opt)

    def test_reject_shared_stat_only_at_launch(self):
        doc, opt = play.validate(DOC, {"right": "bride"})
        with self.assertRaisesRegex(ValueError, "对手"):
            play.Session().enqueue(doc, opt)

    def test_all_prototypes(self):
        for hero in self.catalog.keys:
            doc, opt = play.validate({"base": hero}, {"tier": 3})
            self.assertEqual(opt["tier"], 0)
            self.assertEqual(set(doc["skills"].values()), {hero})
            self.assertEqual(set(doc["names"]), set(play.SLOTS))
            generated = play.render(self.catalog, doc, opt)
            self.assertIn("func mod_charge()", generated[play.D])
        self.assertNotIn("func mod_charge()", self.catalog.source[play.D])

    def test_combat(self):
        try:
            engine()
        except ValueError as exc:
            self.skipTest(str(exc))
        target = play.ROOT / ".rift-work"
        target.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="character-test-", dir=target) as folder:
            path = Path(folder)
            write(path/"project.godot", 'config_version=5\n[application]\nconfig/name="Character tests"\n')
            write(path/"check.gd", Path(__file__).with_name("combat.gd").read_text(encoding="utf8"))
            for mode in play.MODES:
                doc, opt = play.validate(DOC, dict(mode=mode, right="seal", seconds=10, energy=27, bombs=3))
                sources = play.render(self.catalog, doc, opt)
                for rel in LOGIC:
                    write(path/rel, sources[rel])
                result = run(path, "--headless", "--quit-after", "5", "--script", "res://check.gd",
                             "--", mode)
                self.assertIn("CHARACTER_OK " + mode, result)


if __name__ == "__main__":
    unittest.main()
