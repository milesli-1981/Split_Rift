"""Play the editor's serialized rules through Godot's actual physics clock."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import play
from catalog import LOGIC
from runtime import engine, run, write


CASES = {
    "routes": {
        "normal": dict(count=3, path="fan", speed=600, spread=90, damage=5, style=2),
        "charge": dict(count=3, path="straight", tier=2, speed=600),
        "extra": dict(count=1, path="wave", speed=420),
        "boss": dict(count=5, path="ring"),
        "bomb": dict(count=7, path="ring"),
    },
    "conditions": {
        "normal": dict(count=2, every=2, cooldown=.5),
        "bomb": dict(enabled=False),
    },
    "contacts": {
        "hit": dict(count=1),
        "kill": dict(count=2),
        "reflect": dict(count=3),
    },
    "homing": {"normal": dict(count=1, speed=600, homing=180)},
    "summon": {"normal": dict(count=1, summon=2)},
    "limits": {"hit": dict(count=9, summon=4, speed=300)},
}
# Keep all contact triggers enabled. A secondary hit, kill or return must still
# score normally without firing another generation of editor actions.
for effect, values in (("blast", dict(blast=90)), ("chain", dict(chain=2, reach=110)),
                       ("combined", dict(blast=90, chain=1, reach=175, split=2)),
                       ("split", dict(split=3))):
    CASES[effect] = {**CASES["contacts"],
                     "normal": dict(count=1, speed=600, damage=4, path="straight", **values)}


class LogicCombatTests(unittest.TestCase):
    def test_rules_in_godot(self):
        try:
            engine()
        except ValueError as exc:
            self.skipTest(str(exc))
        catalog = play.Catalog()
        root = play.ROOT / ".rift-work"
        root.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="skill-test-", dir=root) as folder:
            path = Path(folder)
            write(path / "project.godot", 'config_version=5\n[application]\nconfig/name="Skill tests"\n')
            write(path / "check.gd", Path(__file__).with_name("logic_combat.gd").read_text(encoding="utf8"))
            for case, rules in CASES.items():
                with self.subTest(case=case):
                    doc, options = play.validate(dict(base="beast", logic=rules),
                                                 dict(right="jian", energy=30, bombs=2))
                    sources = play.render(catalog, doc, options)
                    for rel in LOGIC:
                        write(path / rel, sources[rel])
                    result = run(path, "--headless", "--quit-after", "5", "--script", "res://check.gd",
                                 "--", case)
                    self.assertIn("SKILL_OK " + case, result)


if __name__ == "__main__":
    unittest.main()
