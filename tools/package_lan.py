"""Package a previously exported Windows build and the independent Godot module."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import sys

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
MODULE = ROOT / "addons" / "duet"
EXE = BUILD / "SplitRift-LAN.exe"
LAUNCHER = BUILD / "手机对战-开房.cmd"
TRIAL = BUILD / "SplitRift-LAN-Windows-x64.zip"
LIBRARY = BUILD / "Duet-Godot-4.5.zip"


def verify(archive: Path) -> None:
    with ZipFile(archive) as zf:
        bad = zf.testzip()
        if bad:
            raise RuntimeError(f"Unreadable member {bad}")
        print(archive.name, archive.stat().st_size, "bytes", len(zf.namelist()), "files")


def main() -> None:
    if not EXE.is_file():
        sys.exit("Export the Windows Desktop preset to build/SplitRift-LAN.exe first.")
    # Both the local shortcut and the portable zip start in their own folder.
    # This keeps an unrelated project.godot in a caller's cwd out of the game.
    LAUNCHER.write_bytes(
        b'@echo off\r\npushd "%~dp0"\r\nstart "" "SplitRift-LAN.exe" -- --lan\r\npopd\r\n'
    )
    with ZipFile(LIBRARY, "w", ZIP_DEFLATED) as zf:
        for path in sorted(MODULE.iterdir()):
            if path.suffix in {".gd", ".uid", ".js", ".md"}:
                zf.write(path, path.relative_to(ROOT).as_posix())
    verify(LIBRARY)

    with ZipFile(TRIAL, "w", ZIP_DEFLATED, compresslevel=3) as zf:
        for path in (EXE, LAUNCHER, BUILD / "Godot-LICENSE.txt", ROOT / "rift/ui/MaShanZheng-OFL.txt"):
            zf.write(path, path.name)
        instructions = (ROOT / "docs/3D版试玩说明.txt").read_text(encoding="utf-8-sig")
        instructions = instructions.replace(
            "双击 SplitRift.exe 即可开始，局域网试玩包请使用 SplitRift-LAN.exe。",
            "双击 SplitRift-LAN.exe 先选人，或双击「手机对战-开房.cmd」直接显示二维码。"
        )
        zf.writestr("试玩说明.txt", instructions.replace("\n", "\r\n").encode("utf-8-sig"))
    verify(TRIAL)


if __name__ == "__main__":
    main()
