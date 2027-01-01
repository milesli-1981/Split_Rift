"""Portable GLB tests. A fixture only needs one triangle and two translation keys."""
import json
from pathlib import Path
import struct
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import appearance


def triangle(change=None):
    doc = {
        "asset": {"version": "2.0"},
        "nodes": [{"mesh": 0}], "scenes": [{"nodes": [0]}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}],
        "buffers": [{"byteLength": 68}],
        "bufferViews": [{"buffer": 0, "byteOffset": start, "byteLength": length}
                        for start, length in ((0, 36), (36, 8), (44, 24))],
        "accessors": [
            {"componentType": 5126, "type": "VEC3", "count": 3, "bufferView": 0,
             "min": [0, 0, 0], "max": [1, 1, 0]},
            {"componentType": 5126, "type": "SCALAR", "count": 2, "bufferView": 1,
             "min": [0], "max": [1]},
            {"componentType": 5126, "type": "VEC3", "count": 2, "bufferView": 2}],
        "animations": [{
            "name": "舞/一",
            "channels": [{"sampler": 0, "target": {"path": "translation", "node": 0}}],
            "samplers": [{"input": 1, "output": 2}]}]
    }
    if change:
        change(doc)
    scene = json.dumps(doc).encode()
    scene += b" " * (-len(scene) % 4)
    binary = struct.pack("<17f", 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, .2, 0, 0)
    return (struct.pack("<4sIII4s", b"glTF", 2, 28 + len(scene) + len(binary), len(scene), b"JSON")
            + scene + struct.pack("<I4s", len(binary), b"BIN\x00") + binary)


class AppearanceTests(unittest.TestCase):
    def test_data_only(self):
        data = triangle(lambda doc: doc["nodes"][0].update(extras={"script": "not used"}))
        stats, safe = appearance._read(data)
        self.assertEqual(stats["animations"], ["舞/一"])
        self.assertEqual(stats["triangles"], 1)
        self.assertNotIn(b"script", safe)
        self.assertIn(b"clip_0", safe)

    def test_untrusted_model(self):
        for mutate in (
            lambda doc: doc["buffers"][0].update(uri="file.bin"),
            lambda doc: doc.update(images=[{"uri": "other.png"}]),
            lambda doc: doc["nodes"][0].update(children=[0]),
            lambda doc: doc["accessors"][0].update(count=10**12),
            lambda doc: doc["bufferViews"][1].update(byteOffset=-2),
            lambda doc: doc["animations"][0]["channels"][0]["target"].update(path="method"),
        ):
            with self.assertRaises(ValueError):
                appearance.inspect_glb(triangle(mutate))
        for data in (b"", triangle()[:-4], triangle() + b"tail"):
            with self.assertRaises(ValueError):
                appearance.inspect_glb(data)

    def test_options(self):
        self.assertEqual(appearance.normalize(3, {})["model"], 3)
        for config in ({"source": "script"}, {"scale": float("nan")}, {"offset": [0]},
                       {"model": 6}, {"source": "glb", "animations": {"idle": "absent"}}):
            with self.assertRaises(ValueError):
                appearance.normalize(0, config, ["舞/一"])
        with self.assertRaises(ValueError):
            appearance.install(Path(__file__).parents[3], 0, {})


if __name__ == "__main__":
    unittest.main()
