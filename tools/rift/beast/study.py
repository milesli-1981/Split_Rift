"""Build the offline three-school skill sketch from the game's own resources.

Run with Python 3.10+ from any directory. No server or third-party dependencies.
"""
from base64 import b64encode
from pathlib import Path
from struct import unpack
import re

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
GAME = ROOT / "rift"
OUT = ROOT / "output" / "御兽师三套试招.html"


def inline(path, mime, size=None):
    content = (GAME / path).read_bytes()
    if size and (content[:8] != b"\x89PNG\r\n\x1a\n" or unpack(">II", content[16:24]) != size):
        raise ValueError(f"Regenerate the pose sheet before packing {path}")
    return f"data:{mime};base64," + b64encode(content).decode("ascii")


def read(name):
    return (HERE / name).read_text(encoding="utf-8")


def build():
    sounds = ["soul_bell", "moon", "art3", "choose", "strike", "guard", "repel", "pass_water", "rank"]
    audio = []
    for name in sounds:
        data = inline(f"music/foley/{name}.wav", "audio/wav")
        audio.append(f'<audio id="snd-{name}" src="{data}" preload="none"></audio>')
    assets = {
        "style": read("study.css"),
        "logic": read("logic.js"),
        "ink": read("ink.js"),
        "play": read("stage.js") + "\n" + read("study.js"),
        "night": inline("stages/night.png", "image/png"),
        "sprites": inline("network/actors.png", "image/png", (1440, 1200)),
        "fox": inline("network/moon_fox.png", "image/png", (1792, 1792)),
        "font": inline("ui/MaShanZheng-Regular.ttf", "font/ttf"),
        "license": (GAME / "ui/MaShanZheng-OFL.txt").read_text(encoding="utf-8-sig"),
        "audio": "\n  ".join(audio),
    }
    html = re.sub(r"@@([a-z]+)@@", lambda m: assets[m[1]], read("index.html"))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(html, encoding="utf-8", newline="\n")
    print(OUT, OUT.stat().st_size)


if __name__ == "__main__":
    build()
