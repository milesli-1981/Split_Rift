"""Run from the repository root with python -B tools/balance_lab/tests/test_lab.py."""
import http.client
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
import unittest

TESTS = Path(__file__).resolve().parent
sys.path.insert(0, str(TESTS.parent))

from catalog import Catalog, D, R, settings
from lab import Desk, LocalServer
from profiles import Profiles, document, parse
from runtime import ROOT, read_json, run, sandbox, write
from sessions import compare, measure

PROBE = {
    "jian.hp": 12, "bride.hp": 4, "match.bombs": 1, "match.energy": 17,
    "jian.speed": 700, "bride.fire": .17, "jian.power": 7, "bride.shot": 930, "jian.size": 19,
    "combo.damage": 5, "combo.bonus": 75, "spawn.start": 0, "wave1.1.count": 6, "wave1.1.x": 444,
    "wave1.1.speed": 278, "wave1.1.elite": 3, "foe.first": 9, "foe.hp": 7,
    "jian.damage": 11, "aspect.bride": 8, "fireball.hp": 8, "fireball.0.cross": .9,
}


class Tests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        base = ROOT / ".rift-work"
        base.mkdir(exist_ok=True)
        cls.tmp = tempfile.TemporaryDirectory(prefix="test-balance-", dir=base)
        cls.work = Path(cls.tmp.name).resolve()
        assert cls.work.parent == base.resolve() and cls.work.name.startswith("test-balance-")
        cls.catalog = Catalog()
        cls.desk = Desk(cls.work, Profiles(cls.work / "profiles"), headless=True)
        cls.server = LocalServer(0, cls.desk)
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()
        session = cls.desk.session
        if session.game and session.game.poll() is None:
            session.enqueue()
            session.game.wait(timeout=25)
        cls.tmp.cleanup()

    def test_forge_charge(self):
        changes = {"forge.stoke": 24, "forge.ember": 2, "forge.flowers": 4,
                   "forge.sunder": 7, "forge.shock": 128}
        duel = self.catalog.render(changes)["rift/game/duel.gd"]
        for token in ("BRAZIER_PERIOD = 24", "BRAZIER_DAMAGE = 2", "FLOWER_LIMIT = 4",
                      "SUNDER_DAMAGE = 7", "SUNDER_RADIUS = 128"):
            self.assertIn(token, duel)
        self.assertRaises(ValueError, self.catalog.validate, {"forge.flowers": 0})

    def test_mirrors(self):
        changes = {"glass.hp": 6, "glass.power": 1, "glass.hop": .16,
                   "glass.width": 8, "glass.warn": .69, "boss.forge": 18}
        scripts = self.catalog.render(changes)
        self.assertNotIn("bolt.forge", self.catalog.fields)
        self.assertNotIn("glass.hp", self.catalog.fields)
        self.assertNotIn("boss.forge", self.catalog.fields)
        self.assertEqual(self.catalog.validate(changes), {"glass.power": 1, "glass.hop": .16,
                                                         "glass.width": 8, "glass.warn": .69})
        self.assertEqual(scripts["rift/game/roster.gd"], self.catalog.source["rift/game/roster.gd"])
        glass = scripts["rift/game/mirror_array.gd"]
        for token in ("POWER=1", "HOP=0.16", "WARNING=0.69", "RADIUS=8"):
            self.assertIn(token, glass)
        self.assertRaises(ValueError, self.catalog.validate, {"glass.hop": .05})

    def test_timed_manifestations(self):
        c = self.catalog
        legacy = {"boss."+h: 19 for h in c.keys}
        legacy.update({"glass.hp": 6, "boss.score": 500, "boss.energy": 12,
                       "fireball.rapid": 5, "fireball.count": 3})
        self.assertFalse(legacy.keys() & c.fields.keys())
        tuned = {"aspect."+h: c.defaults["aspect."+h]+1 for h in c.keys}
        self.assertEqual(c.validate(legacy | tuned), tuned)
        self.assertEqual(c.render(legacy | tuned), c.render(tuned))
        for invalid in [0, 25, 1.5]:
            self.assertRaises(ValueError, c.validate, {"aspect.jian": invalid})

    def test_cascade_and_qin_bindings(self):
        changes = {"qin.gap": .2, "qin.bonus": 12, "qin.recoveryFrames": 24,
                   "qin.run": 920, "qin.damage": 4, "combo.start": 6,
                   "combo.every": 3, "foe.hp5": 8}
        duel = self.catalog.render(changes)["rift/game/duel.gd"]
        for binding in ("QIN_INTERVAL = 0.2", "STRING_RECOVERY = 24",
                        "WAVE_SPEED = 920.0", "WAVE_DAMAGE = 4",
                        "CASCADE_START = 6", "CASCADE_INTERVAL = 3",
                        "FOE_HP=[1,2,3,4,8]"):
            self.assertIn("const "+binding, duel.splitlines())

    def test_bindings(self):
        c = self.catalog
        self.assertEqual(len(c.names), 6)
        self.assertEqual(len(c.formation), 16)
        self.assertEqual(c.fields["wave1.1.style"]["max"], 12)
        self.assertIn("横渡", c.fields["wave1.1.style"]["choices"])
        self.assertEqual({row[0] for w in c.formation for row in w}, set(range(4, 13)))
        self.assertEqual(c.wave_rows(c.defaults), c.formation)
        for path, value in c.render({}).items():
            self.assertEqual(c.source[path], value)
        self.assertTrue(all(f["page"] in {p["id"] for p in c.pages} for f in c.fields.values()))
        for key, field in c.fields.items():
            for candidate in (field["min"], field["max"], field["base"]+field["step"]):
                if candidate == field["base"]:
                    continue
                try:
                    out = c.render({key: candidate})
                except ValueError:
                    continue
                self.assertTrue(any(src != c.source[p] for p, src in out.items()), key)
                break
            else:
                self.fail(key+" cannot be varied")

    def test_safety(self):
        c = self.catalog
        self.assertRaises(ValueError, sandbox, ROOT)
        self.assertRaises(ValueError, sandbox, ROOT / "rift")
        for obj in (None, [], {"unknown": 1}, {"jian.fire": .122}, {"bride.hp": True},
                    {"foe.hp": float("nan")}, {"foe.size": float("inf")},
                    {"match.bombs": 4}, {"jian.power": "1"}, {"jian.shot": -8},
                    {"wave1.1.count": 3, "wave1.1.elite": 4}, {"spawn.base": 2, "spawn.min": 8},
                    {"boss.period": .5, "boss.windup": .5}, {"jian.initial": 1600, "jian.cap": 1200}):
            self.assertRaises(ValueError, c.validate, obj)
        for obj in ({"mode": 3}, {"seconds": 600}, {"left": True}, {"seed": "535"}, {"path": "."}):
            self.assertRaises(ValueError, settings, obj)
        self.assertEqual(c.validate(c.defaults), {})
        self.assertRaises(ValueError, parse, c, {"changes": {}})

    def test_profiles(self):
        c = self.catalog
        store = Profiles(self.work / "store")
        doc = document(c, PROBE, settings({"seed": 77}))
        self.assertEqual(parse(c, doc), (PROBE, settings({"seed": 77})))
        self.assertRaises(ValueError, store.put, c, {**doc, "name": "../bad"})
        payload = {**doc, "name": "蓄力"}
        result = store.put(c, payload)
        self.assertRaises(ValueError, store.put, c, payload)
        self.assertEqual(store.list(c)[0]["changes"], PROBE)
        store.put(c, {**payload, "id": result["id"], "changes": {"match.time": 88}})
        self.assertEqual(store.list(c)[0]["changes"], {"match.time": 88})
        store.put(c, payload, draft=True)
        self.assertEqual(store.initial(c)["draft"]["settings"]["seed"], 77)
        self.assertRaises(ValueError, store.remove, c, "..")
        self.assertEqual(store.remove(c, result["id"])["profiles"], [])
        self.assertTrue((store.folder / "archive" / (result["id"] + ".json")).exists())
        self.assertEqual(read_json(store.draft)["changes"], PROBE)

    def test_http(self):
        def request(route, body=None, **custom):
            client = http.client.HTTPConnection("127.0.0.1", self.server.server_port, timeout=5)
            headers = {"X-Rift-Lab": self.desk.token, "Content-Type": "application/json", **custom}
            client.request("POST" if body else "GET", route, json.dumps(body) if body else None, headers)
            resp = client.getresponse()
            resp.read()
            client.close()
            return resp.status
        self.assertEqual(request("/api/config"), 200)
        self.assertEqual(request("/project.godot"), 404)
        self.assertEqual(request("/../../project.godot"), 404)
        self.assertEqual(request("/api/config", Host="invalid"), 403)
        self.assertEqual(request("/api/play", {"test": 1}, Origin="https://example.org"), 403)
        self.assertEqual(request("/api/play", {"test": 1}, **{"X-Rift-Lab": ""}), 403)
        self.assertEqual(request("/api/play", {"rev": "old", "changes": {}, "settings": {}}), 400)
        self.assertIsNone(self.desk.session.game)

    def test_real_duel(self):
        c = self.catalog
        path = self.work / "probe"
        measure(c, PROBE, settings({}), path)
        write(path / "probe.gd", (TESTS / "probe.gd").read_text(encoding="utf-8"))
        self.assertIn("LAB_PROBE_COMPLETE", run(path, "--headless", "--script", "res://probe.gd", timeout=8))
        self.assertEqual((ROOT / D).read_text(encoding="utf-8"), c.source[D])
        self.assertEqual((ROOT / R).read_text(encoding="utf-8"), c.source[R])

    def test_deterministic(self):
        c = self.catalog
        options = settings({"seed": 885, "wave": 4, "seconds": 20})
        pair = compare(c, {}, options, self.work)
        self.assertEqual(pair["base"], pair["current"])
        # Unmodified original, same seed and opening formation as a regular match.
        opts = settings({"seconds": 30})
        base = measure(c, {}, opts, self.work / "base")
        write(self.work / "base" / D, c.source[D])
        raw = run(self.work / "base", "--headless", "--script", "res://benchmark.gd")
        sample = next(line[11:] for line in raw.splitlines() if line.startswith("RIFT_BENCH "))
        self.assertEqual(json.loads(sample), base)
        candidate = measure(c, {"match.time": 10, "jian.hp": 18}, opts, self.work / "current")
        self.assertLessEqual(candidate["tick"], 600)
        self.assertNotEqual(base, candidate)

    def test_ranges(self):
        c = self.catalog
        for bound in ("min", "max"):
            changes = {k: f[bound] for k, f in c.fields.items()}
            for i in range(3):
                opts = settings({"left": 2*i, "right": 2*i+1, "scenario": i+1, "seconds": 15})
                result = measure(c, changes, opts, self.work / "current")
                self.assertGreater(result["tick"], 0)

    @unittest.skipUnless(os.environ.get("RIFT_BROWSER_TEST"), "set RIFT_BROWSER_TEST to run Playwright")
    def test_browser(self):
        env = dict(os.environ, RIFT_URL=self.server.url, LAB_TEST_DIR=str(self.work))
        subprocess.run(["node", str(TESTS / "browser.cjs")], env=env, check=True, timeout=420)


if __name__ == "__main__":
    unittest.main(verbosity=2)
