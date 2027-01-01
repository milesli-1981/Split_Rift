"""Build a self-contained Split Rift web edition from the native game sources.
Requires Godot 4.5.1 + single-threaded Web template. No Godot editor cache,
credentials, external servers, or unrelated files go into the web directory.
"""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import re
import sys
import shutil
import subprocess
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "tools/rift/web"
LOGIC = ("game/duel.gd", "game/formation.gd", "game/roster.gd", "game/opponent.gd",
         "game/paper_guide.gd", "game/mirror_array.gd", "network/board.gd")
VERSION = re.search('config/version="([^"]+)"', (ROOT/"project.godot").read_text("utf8"))[1]
PROJECT = """config_version=5
[application]
config/name="Split Rift Web"
config/version="{version}"
run/main_scene="res://play.tscn"
config/features=PackedStringArray("4.5", "GL Compatibility")
[display]
window/size/viewport_width=8
window/size/viewport_height=8
window/vsync/vsync_mode=0
[physics]
common/physics_ticks_per_second=60
common/max_physics_steps_per_frame=8
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
"""
SCENE = """[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://runner.gd" id="1"]
[node name="Rift" type="Node"]
script = ExtResource("1")
"""
PRESET = """[preset.0]
name="Web"
platform="Web"
runnable=true
advanced_options=true
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="duel.html"
script_export_mode=2
[preset.0.options]
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=false
html/canvas_resize_policy=0
html/focus_canvas_on_start=false
progressive_web_app/enabled=false
"""

def copy(src, dst):
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(src, dst)

def run(args, log):
    print("Running", *args, flush=True)
    with log.open("wb") as f:
        status = subprocess.call(args, cwd=ROOT, stdout=f, stderr=subprocess.STDOUT)
    lines = log.read_text("utf8", errors="replace").splitlines()
    if status or any("ERROR:" in line or "SCRIPT ERROR" in line for line in lines):
        print("\n".join([x for x in lines if "ERROR" in x][:18]+lines[-6:]))
        raise RuntimeError(f"Build failed ({status}): {log}")

def runtime(opts):
    project = opts.work/"core"
    build = opts.work/"export"
    for directory in (project, build):
        directory.mkdir(parents=True, exist_ok=True)
    for name, content in (("project.godot", PROJECT.format(version=VERSION)),
                          ("play.tscn", SCENE), ("export_presets.cfg", PRESET)):
        (project/name).write_text(content, encoding="utf8")
    for name in LOGIC:
        copy(ROOT/"rift"/name, project/"rift"/name)
    copy(SRC/"runner.gd", project/"runner.gd")
    base = [opts.godot, "--headless", "--path", str(project)]
    run(base+["--editor", "--import"], opts.work/"core-import.log")
    run(base+["--export-release", "Web", str(build/"duel.html")], opts.work/"core-build.log")
    js = (build/"duel.js").read_text("utf8")
    # This Godot build only loads its module and main pack. Pass a compiled
    # module directly, avoiding an unread branch of Response.clone() on iOS.
    def patch(start, end, code):
        nonlocal js
        if js.count(start) != 1:
            raise RuntimeError("Unexpected Godot web template: " + start)
        a = js.index(start)
        b = js.index(end, a)
        js = js[:a] + code + js[b:]
    patch("return retry(loadFetch.bind", ";", "return globalThis.RiftWeb.load(file, raw)")
    # Propagate rejected initialization promises to startGame(). The stock
    # wrapper only forwards success, leaving the caller waiting on failures.
    patch("function doInit(promise)", "preloader.setProgressFunc", """
        async function doInit(promise) {
            const compiled = await promise;
            const module = await Godot(me.config.getModuleConfig(loadPath, compiled));
            await module['initFS'](me.config.persistentPaths);
            me.rtenv = module;
            if (me.config.unloadAfterInit) Engine.unload();
        }
    """)
    patch("if (typeof (WebAssembly.instantiateStreaming)", "r = null;",
          "const compiled = r; WebAssembly.instantiate(compiled, imports)"
          ".then(instance => done({instance, module:compiled})).catch(globalThis.RiftWeb.fail); ")
    (opts.out/"duel.js").write_text(js, encoding="utf8")
    raw = (build/"duel.wasm").read_bytes()
    (opts.out/"core.bin").write_bytes(gzip.compress(raw, compresslevel=9, mtime=0))
    for filename in ("duel.pck","duel.audio.worklet.js","duel.audio.position.worklet.js"):
        copy(build/filename,opts.out/filename)
    sizes = {name:(build/name).stat().st_size for name in ("duel.wasm","duel.pck")}
    (opts.out/"sizes.js").write_text("export const sizes="+json.dumps(sizes)+";\n",encoding="utf8")
    copy(ROOT/"build/Godot-LICENSE.txt",opts.out/"Godot-LICENSE.txt")
    print("Logic", sizes, "compressed engine",(opts.out/"core.bin").stat().st_size,flush=True)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--out", type=Path, default=ROOT/"build/Web")
    parser.add_argument("--work", type=Path, default=ROOT/".rift-work/web")
    parser.add_argument("--part", choices=("all","core","art","audio","front","zip"), default="all")
    parser.add_argument("--zip", type=Path, default=ROOT/"build/SplitRift-Web.zip")
    opts=parser.parse_args()
    opts.out = opts.out.resolve()
    opts.work = opts.work.resolve()
    if opts.work==opts.out or opts.work.is_relative_to(opts.out) or ROOT.is_relative_to(opts.out):
        raise ValueError("Use a dedicated static output directory and a separate work directory.")
    opts.work.mkdir(parents=True,exist_ok=True)
    opts.out.mkdir(parents=True,exist_ok=True)
    (opts.work/".gdignore").touch()
    if opts.part in ("all","core"): runtime(opts)
    if opts.part in ("all","art"): media(opts)
    if opts.part=="audio": audio(opts)
    if opts.part in ("all","front"): frontend(opts)
    if opts.part in ("all","zip"): archive(opts)

TRACKS = ("river","nuptial","grove","basalt")
SAMPLES = {
    "": "ok hit hurt pop return focus tier finish warn thunder string boss".split()
        +[f"{base}{i}" for i in range(6) for base in ("shot","cast")],
    "foley": "jian_draw cloth crackle sheath leaf frost wave pluck fall ratchet iron guard shell strike spark reverse break gong soul_bell veil_knock veil_open veil_arrival veil_snuff rift open jian_pair jian_crest jian_hum casket_lid sword_wind qin_pick qin_clean qin_harmonic qin_poem qin_call qin_slide qin_press dizi_reply dizi_join dizi_turn dizi_fall dizi_home".split()
             +[f"blow{i}" for i in range(6)],
    "lines": ["jian_call","jian_again","jian_years"]
}

def media(opts):
    # Stage only the listed audio, never the editor's source or import cache.
    mode = "Hidden" if sys.platform=="win32" else ""
    args = [opts.godot, "--path", str(ROOT), "--resolution", "160x160",
            "--audio-driver","Dummy", "--script","res://tools/rift/web_media.gd",
            "--","--web-media="+str(opts.out)]
    if mode:
        # The GPU capture is an offline step, so keep its render window hidden.
        si = subprocess.STARTUPINFO()
        si.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        si.wShowWindow = subprocess.SW_HIDE
        subprocess.run(args, cwd=ROOT, startupinfo=si, check=True)
    else:
        run(args, opts.work/"art.log")
    audio(opts)

def audio(opts):
    bank = bytearray()
    toc = {}
    music=ROOT/"rift/music"
    for subfolder, names in SAMPLES.items():
        for key in names:
            sample = (music/subfolder/(key+".wav")).read_bytes()
            toc[key]=[len(bank),len(sample)]
            bank.extend(sample)
    (opts.out/"effects.bin").write_bytes(bank)
    (opts.out/"sounds.js").write_text("export const clips="+json.dumps(toc)+";\n",encoding="utf8")
    for i, name in enumerate(TRACKS):
        # Re-encode supplied tracks for Safari as well as desktop browsers.
        subprocess.run(["ffmpeg","-v","error","-y","-i",str(music/"score"/(name+".ogg")),
                        "-map_metadata","-1","-codec:a","libmp3lame","-b:a","128k",
                        str(opts.out/f"song{i}.mp3")],check=True)

def frontend(opts):
    for name in ("index.html","fflate.js","trial.css","trial.js","battlefield.js","sound.js","loader.js"):
        copy(SRC/name, opts.out/name)
    for name in ("sedan.webp","epilogue.js"):
        copy(ROOT/"rift/network/web"/name,opts.out/name)
    # Serve the exact same scoreboard on the phone client and offline.
    with (opts.out/"trial.css").open("a",encoding="utf8") as css:
        css.write("\n"+(ROOT/"rift/network/web/epilogue.css").read_text("utf8"))
    copy(ROOT/"rift/network/web/qin_duet.webp",opts.out/"qin_duet.webp")
    copy(ROOT/"rift/network/web/sword_peak.webp",opts.out/"sword_peak.webp")
    for i in range(6):
        copy(ROOT/f"rift/network/web/verdict{i}.webp",opts.out/f"verdict{i}.webp")
        copy(ROOT/f"rift/network/web/tumble{i}.webp",opts.out/f"tumble{i}.webp")
        copy(ROOT/f"rift/network/web/idle{i}.webp",opts.out/f"idle{i}.webp")
    # Pre-rendered sheets have the same cell sizes as the LAN originals.
    board=(ROOT/"rift/network/web/board.js").read_text("utf8")
    board=re.sub(r'skin\("/(\w+)\.png"\)', r'skin("/\1.webp")', board)
    board=board.replace('skin("/stage.jpg")','skin("/night.webp")')
    board=board.replace("'Kaiti SC',KaiTi,serif","Rift,'Kaiti SC',KaiTi,serif")
    (opts.out/"board.js").write_text(board,encoding="utf8")
    copy(ROOT/"rift/ui/mark.svg",opts.out/"mark.svg")
    copy(ROOT/"rift/ui/MaShanZheng-OFL.txt",opts.out/"MaShanZheng-OFL.txt")
    # The modified subset is served under a different family name.
    from fontTools import subset
    from fontTools.ttLib import TTFont
    chars=''.join(file.read_text("utf8") for file in list(SRC.glob("*.*"))+
                  [ROOT/"rift/game/roster.gd",ROOT/"rift/game/duel.gd",opts.out/"board.js",opts.out/"epilogue.js"])
    chars+=''.join(map(chr,range(32,127)))
    font=TTFont(ROOT/"rift/ui/MaShanZheng-Regular.ttf")
    selector=subset.Subsetter()
    selector.populate(text=chars)
    selector.subset(font)
    for item in font["name"].names:
        if item.nameID in (1,3,4,6,16):
            item.string=("RiftBrush" if item.nameID==6 else "Rift Brush").encode(item.getEncoding())
    font.flavor="woff2"
    font.save(opts.out/"brush.woff2")
    print("Web UI",VERSION,"font bytes",(opts.out/"brush.woff2").stat().st_size)

def archive(opts):
    allowed = set("fflate.js duel.pck duel.js core.bin duel.audio.worklet.js duel.audio.position.worklet.js sizes.js Godot-LICENSE.txt MaShanZheng-OFL.txt brush.woff2 mark.svg effects.bin sounds.js board.js epilogue.js index.html trial.css trial.js loader.js sound.js battlefield.js".split())
    allowed.update(x+".webp" for x in "mirror actors attendant forge leigong moon_fox mourning qin_duet sword_peak sedan peak night grove chasm plum charm brush emblems paper".split())
    allowed.update(f"{name}{n}.webp" for name in ("flight","hero","face","art","idle","verdict","tumble") for n in range(6))
    allowed.update(f"song{i}.mp3" for i in range(4))
    files={p.name for p in opts.out.iterdir()}
    if files!=allowed:raise ValueError(f"Unexpected or missing files: {files^allowed}")
    opts.zip.parent.mkdir(parents=True,exist_ok=True)
    with ZipFile(opts.zip,"w",ZIP_DEFLATED,compresslevel=6) as z:
        for name in sorted(allowed):
            file=opts.out/name
            assert file.is_file() and not file.is_symlink() and 0<file.stat().st_size<25_000_000
            z.write(file,name)
    with ZipFile(opts.zip) as z:assert z.testzip() is None
    if opts.zip.resolve()==(ROOT/"build/SplitRift-Web.zip").resolve():
        from web_offline import build as standalone
        copy(ROOT/"tools/rift/网页试玩.cmd",ROOT/"build/网页试玩.cmd")
        standalone(opts.zip, ROOT/"build/裂隙斗法-网页试玩.html")
    print("Web release", VERSION, len(allowed), "files",opts.zip.stat().st_size,"bytes",hashlib.sha256(opts.zip.read_bytes()).hexdigest())

if __name__=="__main__":
    main()
