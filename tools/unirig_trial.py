from pathlib import Path

from unirig_cli import run


if __name__ == "__main__":
    run(Path(__file__).resolve().parents[1] / "resources/符师.glb", "Fushi_UniRig_Test")
