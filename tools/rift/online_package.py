"""Pack the exported game. Optional Steam files are separate from guest builds."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from hashlib import sha256
root = Path(__file__).resolve().parents[2]
build = root / "build"
# These are preloaded by the local main scene even without an online match.
import mmap
with (build/"SplitRift.exe").open("rb") as app, mmap.mmap(app.fileno(),0,access=mmap.ACCESS_READ) as data:
    for entry in (b"rift/network/online.gdc", b"rift/network/wire.gdc"):
        if data.find(entry)<0:raise ValueError("Incomplete game export: "+entry.decode())
with ZipFile(build/"SplitRift-Online-Windows.zip","w",ZIP_DEFLATED,compresslevel=2) as z:
    for file in ["SplitRift.exe","Godot-LICENSE.txt","MaShanZheng-OFL.txt"]:
        z.write(build/file,file)
    z.write(root/"rift-online.cfg","rift-online.cfg")
    z.write(root/"docs/在线对战.md","在线对战.md")

steam = build/"steam"
if steam.is_dir():
    hashes = {"godotsteam.dll":"176a0cc3b9c8e0f29c58126a98f0ed28eb772d0c859aaa8f894011bd54c94873",
              "steam_api64.dll":"8de54d32508e216c9135b8bf025749243d44e404c1c22a8e5fe35acecabe7a9c"}
    for file, digest in hashes.items():
        if sha256((steam/file).read_bytes()).hexdigest() != digest:
            raise ValueError("Unexpected Steam runtime: "+file)
    manifest = '[configuration]\nentry_symbol="godotsteam_init"\ncompatibility_minimum="4.4"\n[libraries]\nwindows.x86_64="godotsteam.dll"\n'
    (steam/"godotsteam.gdextension").write_text(manifest, encoding="utf8")
    with ZipFile(build/"SplitRift-Steam-Windows.zip","w",ZIP_DEFLATED) as z:
        for file in [*hashes,"steam-license.md","godotsteam.gdextension"]:
            z.write(steam/file,"steam/"+file)
