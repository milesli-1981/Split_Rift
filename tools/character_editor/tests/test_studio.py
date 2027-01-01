"""Library, file-format and transport checks for the local editor."""
import io
from pathlib import Path
import sys
import tempfile
import unittest
import zipfile

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import studio
from test_appearance import triangle


class StudioTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.server = studio.Studio(Path(self.folder.name).resolve())
        row = self.server.templates[1]
        self.hero = dict(format=studio.MOD, doc=row["doc"], options=row["options"])

    def test_round_trip(self):
        for row in self.server.templates:
            value = dict(format=studio.MOD, doc=row["doc"], options=row["options"])
            package = self.server.request("/export", studio.wire(dict(recipe=value)))
            item, data = studio.unpack(self.server.request("/import", package))
            self.assertEqual(item["recipe"], value)
            self.assertEqual(data, b"")

    def test_embedded_model(self):
        item = self.hero
        item["doc"]["appearance"].update(source="glb", animations={"attack":"舞/一"})
        data = triangle()
        payload = studio.wire(dict(recipe=item), data)
        saved = self.server.request("/save", payload)
        self.assertEqual(saved["library"][0]["name"], item["doc"]["name"])
        row, binary = studio.unpack(self.server.request("/load", studio.encode(dict(id=saved["id"]))))
        self.assertEqual(binary, data)
        self.assertEqual(row["info"]["animations"], ["舞/一"])
        self.assertEqual(row["recipe"]["doc"]["appearance"]["animations"]["attack"], "舞/一")
        with self.assertRaises(ValueError):
            studio.validate(item, b"")
        with self.assertRaises(ValueError):
            studio.validate(item, triangle(lambda d:d["animations"][0].update(name="two")))

    def test_invalid_packages(self):
        for name, compression in [("../character.json",0),("script.gd",0),("character.json",8)]:
            raw = io.BytesIO()
            with zipfile.ZipFile(raw,"w",compression=compression) as z:
                z.writestr(name, studio.encode(self.hero))
            with self.assertRaises(ValueError):
                studio.read_pack(raw.getvalue())
        for bad in [None, 5, {}, {"format":"newer"}, self.hero | {"script":"bad"},
                    self.hero | {"doc":self.hero["doc"] | {"bad":True}}]:
            with self.assertRaises(ValueError):
                studio.validate(bad, b"")
        for bad in (b'x',b'\xff'*9, b'\x07\x00\x00\x00{}'):
            with self.assertRaises(ValueError):
                studio.unpack(bad)

    def test_modify_and_archive(self):
        store = self.server.library
        key = store.put("", studio.pack(self.hero, b""))
        self.hero["doc"]["name"] = "无名"
        store.put(key, studio.pack(self.hero, b""))
        self.assertEqual([i["name"] for i in store.items()], ["无名"])
        for ident in ("../x", "A"*24, "/", "1"*25, -1):
            with self.assertRaises(ValueError):
                store.load(ident)
        store.archive(key, False)
        self.assertEqual(store.items(), [])
        self.assertEqual(len(list((store.path/"archive").glob("*.riftmod"))),1)
        with self.assertRaises(ValueError):
            store.put(key,b"x")

    def test_fox_example(self):
        mod = (studio.HERE/"examples/赤绡.riftmod").read_bytes()
        item, meta, model = studio.read_pack(mod)
        self.assertEqual(item["doc"]["name"], "赤绡")
        self.assertEqual(meta["triangles"], 7300)
        self.assertEqual(len(meta["animations"]),12)
        self.assertTrue(studio.appearance.portrait(io.BytesIO(model)).startswith(b"\x89PNG"))
        self.assertEqual(studio.appearance.portrait(io.BytesIO(triangle())), b"")
        library = self.server.library
        library.put(None,mod)
        self.assertTrue(library.items()[0]["portrait"])
        self.assertEqual(item["doc"]["changes"]["beast.charge"], .95)

    def test_mode(self):
        data = dict(format=studio.MODE,name="练功",options=dict(mode="practice",tier=4))
        saved = self.server.request("/mode",studio.encode(data))["library"][0]
        self.assertTrue(saved["mode"])
        self.assertEqual(saved["options"]["tier"],4)
        self.assertNotIn("right",saved["options"])
        for invalid in ({"right":"jian"},{"seconds":0},{"seed":-1},{"wave":16},{"path":"/"}):
            with self.assertRaises(ValueError):
                studio.check_mode(data | {"options":invalid})


if __name__ == "__main__":
    unittest.main()
