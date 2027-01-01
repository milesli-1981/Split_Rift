"""Package the already built Godot application. Run from the project root."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from shutil import copyfile
import mmap
import sys

root=Path(__file__).resolve().parents[2]
out=root/'build'
out.mkdir(exist_ok=True)

def pack(label,base,items,overrides=None):
    dest=out/(label+'.zip')
    archive={}
    for n in items:
        path=base/n
        if not path.exists():raise FileNotFoundError(path)
        files=sorted(path.rglob('*')) if path.is_dir() else [path]
        for p in files:
            if p.is_file() and '__pycache__' not in p.parts and not p.name.endswith(('.pyc','.blend1','.tmp')):
                archive[p.relative_to(base).as_posix()]=p
    overrides=overrides or {}
    assert overrides.keys()<=archive.keys()
    with ZipFile(dest,'w',ZIP_DEFLATED,compresslevel=6) as z:
        for key in sorted(archive):
            if key in overrides:z.writestr(key,overrides[key])
            else:z.write(archive[key],key)
    with ZipFile(dest) as z:
        assert z.testzip() is None
        print(label,len(z.namelist()),'files',dest.stat().st_size,'bytes',flush=True)

preview_name='看木棺与走马灯.cmd'
focus_name='看剑仙蓄力.cmd'
previews={'碰撞测试.cmd':'--test --hitboxes',preview_name:'--lanterns',focus_name:'--test --sword-focus',
          '琴师五音.cmd':'--test --qin-notes','琴师穿弦.cmd':'--test --qin-cross',
          '试琴师.cmd':'--test --qin-tide','看琴笛合奏.cmd':'--test --qin-duet',
          '看白狐吞月.cmd':'--test --moon-fox',
          '连爆练习.cmd':'--test --formations',
          '看胜负十二幕.cmd':'--test --endings',
          '试六人绝技.cmd':'--test --six-arts',
          '试炼器师.cmd':'--test --forge',
          '看女鬼冥灯.cmd':'--test --mourning',
          '看女鬼蓄力.cmd':'--test --paper-bride',
          '看女鬼赤线劫.cmd':'--test --red-thread'}
licenses=['Godot-LICENSE.txt','MaShanZheng-OFL.txt']

def check_exe(path):
    # Release EXEs have an embedded PCK. Check the shipped resource names
    # before replacing playable packages with an accidental older export.
    with path.open('rb') as file, mmap.mmap(file.fileno(),0,access=mmap.ACCESS_READ) as image:
        for marker in (b"rift/network/online.gdc",b"rift/network/wire.gdc"):
            if image.find(marker)<0:
                raise SystemExit(f"{path.name} missing {marker.decode()}")
        # Explicit-resource exports can omit even a nested preload. Check
        # both the art loaded by name and the controllers which present it.
        for key in ('jian','bride','seal','beast','forge','qin'):
            for prefix in ('fate_','tumble_'):
                name=f'rift/visions/{prefix}{key}.png.import'.encode()
                if image.find(name)<0:raise SystemExit(f'{path.name} 缺少 {name.decode()}')
        for marker in (b'epilogue.gdc',b'reversal.gdc',b'epilogue.gdshader',b'falling.gdshader',
                       b'sedan.gdshader',b'phoenix_silk.png.import',b'sedan.webp',
                       b'epilogue.js',b'epilogue.css',b'verdict5.webp',b'tumble5.webp',
                       b'mourning.gdc',b'mourning_paper.gdshader',b'mourning_fog.gdshader',
                       b'mourning_ash.gdshader',b'mourning_fire.gdshader',b'veil_shadow.svg.import',
                       b'veil_arrival.wav.import',b'veil_knock.wav.import',b'veil_open.wav.import',
                       b'veil_snuff.wav.import',b'network/mourning.png.import',
                       b'mirror_array.gdc',b'bronze_mirror.gdc',b'mirror_glass.gdshader',b'refraction.gdshader',
                       b'forge.gdc',b'forge_fire.gdshader',b'forge_metal.gdshader',
                       b'network/forge.png.import',b'arts.gdc',b'sword_formation.gdc',b'sword_ink.gdshader',b'sword_shade.gdshader',
                       b'thunder_script.gdc',b'cinnabar.gdshader',b'written_charm.gdshader',
                       b'jian_pair.wav.import',b'jian_crest.wav.import',
                       b'sword_focus.gdc',b'condense.gdshader',b'jian_hum.wav.import',
                       b'paper_guide.gdc',b'ghost_attendant.gdc',b'attendant.gdshader',
                       b'ghost_mist.gdshader',b'attendant.png.import',
                       b'ruyi_bride.res',b'ruyi_seal.res',b'ruyi_qin.res',
                       b'leigong.scn',b'leigong.gdc',b'leigong.gdshader',b'leigong.png.import',
                       b'moon_fox.gdc',b'moon_fox.gdshader',b'moon_fox.png.import',
                       b'moon_motion.gdshaderinc',b'fox_vapour.gdshader',
                       b'moon_eclipse.gdshader',b'fox_cloud.gdshader',
                       b'moon_form.gdshaderinc',b'fox_silk.gdshader',
                       b'moon_guardian.glb.import',b'fox_pelt.png.import',b'tamer.glb.import',
                       b'bridal_focus.gdc',b'bridal_focus.gdshader',
                       b'paper_drift.gdc',b'ash.gdshader',b'paper_cut.svg.import',b'soul_bell.wav.import',
                       b'sword_resonance.gdc',b'jian_steel.wav.import',b'jian_quiver.wav.import',
                       b'jian_draw.wav.import',b'blow0.wav.import',
                       b'spider_lily.gdc',b'lycoris.gdshader',b'red_knot.gdshader',b'fate_silk.gdshader',
                       b'lantern_play.svg.import',b'wedding_chest.glb.import',
                       b'qin_seated.glb.import',b'drapery.gdc',b'bride_sleeves.res',b'qin_sleeves.res',
                       b'soul_paper.gdshader',b'returning_soul.gdc',b'formation.gdc',b'qin_strings.gdc',b'qin_strings.gdshader',b'sky_qin.gdc',
                       b'qin_gongche.svg.import',b'song_cel.gdshader',b'sky_qin.gdshader',
                       b'qin_scroll/listen.png.import',b'qin_scroll/pluck.png.import',b'qin_scroll/lift.png.import',
                       b'qin_scroll/reed.png.import',b'qin_scroll/still.png.import',b'qin_scroll/breath.png.import',
                       b'qin_scroll/high.png.import',b'qin_scroll/crossing.png.import',
                       b'duet_player.gdc',b'qin_duet.glb.import',b'network/web/qin_duet.webp',
                       b'qin_pick.wav.import',b'qin_clean.wav.import',b'qin_harmonic.wav.import',b'qin_poem.wav.import',b'qin_call.wav.import',b'qin_slide.wav.import',b'qin_press.wav.import',b'dizi_reply.wav.import',b'dizi_join.wav.import',b'dizi_turn.wav.import',b'dizi_fall.wav.import',b'dizi_home.wav.import',b'sky_lacquer.gdshader',b'qin_seven.glb.import',b'duet/browser.js'):
            if image.find(marker)<0:
                raise SystemExit(f'{path} 缺少 {marker.decode()}，请重新导出 Windows Desktop')
        for name in ('bride_sleeves.res','qin_sleeves.res','mourning_light.res','forge_chisel.res','forge_hammer.res',
                     'forge_ding.res','forge_lid.res','forge_anvil.res','forge_ring.res'):
            if image.find((root/'rift/models'/name).read_bytes())<0:
                raise SystemExit(f'{path} 的 {name} 与工程不一致，请重新导出 Windows Desktop')

def shortcut(folder,app):
    for name,flags in previews.items():
        script=f'@echo off\r\npushd "%~dp0"\r\nstart "" "%~dp0{app}" -- {flags}\r\npopd\r\n'
        (folder/name).write_bytes(script.encode('ascii'))

def sync_file(src,dst):
    if not dst.exists() or not src.samefile(dst):copyfile(src,dst)

if '--qin' in sys.argv:
    preview=out/'老琴师·试玩'
    app='SplitRift-Qin.exe'
    if not (preview/app).is_file():
        raise SystemExit(f'先把 Windows Desktop 导出到 {preview/app}')
    start='@echo off\r\npushd "%~dp0"\r\nstart "" "%~dp0'+app+'" -- --test --qin --study\r\npopd\r\n'
    (preview/'看琴师.cmd').write_bytes(start.encode('ascii'))
    intro="""裂隙斗法 · 老琴师    云上抚琴  |  elevenlabs.io

解压整个文件夹，双击「看琴师.cmd」。这个入口直接进入老琴师待机，不读取或写入玩家存档。
按 Q 看指法，按 E 返回斜前。按 W 或 S 换动作，按 H 收起界面。
空格暂停或继续，左右方向键逐帧。暂停时用鼠标拖动时间轴可直接查看落弦的位置。
按 V 回到选角，再按 F3 试「一弦沧海」。按 X 立即起手，横扫时清场。
在选角页按 F5 试飞，按 2 看低空穿过月夜河道。按 Esc 返回。

直接双击 SplitRift-Qin.exe 会正常读写游戏存档。下方为通用试玩说明。

"""
    text=(root/'docs/3D版试玩说明.txt').read_text(encoding='utf-8-sig')
    (preview/'试玩说明.txt').write_text(intro+text.replace('SplitRift.exe',app),encoding='utf-8-sig')
    copyfile(out/'Godot-LICENSE.txt',preview/'Godot-LICENSE.txt')
    copyfile(root/'rift/ui/MaShanZheng-OFL.txt',preview/'MaShanZheng-OFL.txt')
    pack("SplitRift-Qin-Windows-x64",preview,[app,"看琴师.cmd","试玩说明.txt","Godot-LICENSE.txt","MaShanZheng-OFL.txt"])
    raise SystemExit(0)

guide=(root/'docs/3D版试玩说明.txt').read_text(encoding='utf-8-sig')
bride_intro="""裂隙斗法 · 引魂伞  |  elevenlabs.io
双击 SplitRift-Bride.exe，先看八秒待机。木棺叩响两次，伞会把手柄递回来。
按 P 近看伞面，再按两次 S 看走马灯。按 F3 试大招，按 1 看收魂，Esc 回到选角。
本版单独保存进度。也可以直接双击「看木棺与走马灯.cmd」，该入口不读写存档。

"""
if '--bride' in sys.argv:
    folder=out/'引魂伞/Windows'
    app='SplitRift-Bride.exe'
    check_exe(folder/app)
    shortcut(folder,app)
    (folder/'试玩说明.txt').write_text(bride_intro+guide.replace('SplitRift.exe',app),encoding='utf-8-sig')
    copyfile(out/licenses[0],folder/licenses[0])
    copyfile(root/'rift/ui'/licenses[1],folder/licenses[1])
    shots=[p for p in ['实战·双伞.jpg','观招·引魂伞.jpg'] if (folder/p).is_file()]
    pack('引魂伞/引魂伞·Windows试玩',folder,[app,*previews,'试玩说明.txt',*licenses,*shots])
    raise SystemExit(0)

if '--android-source' not in sys.argv:
    copyfile(root/'docs/3D版试玩说明.txt',out/'试玩说明.txt')
    copyfile(root/'rift/ui/MaShanZheng-OFL.txt',out/'MaShanZheng-OFL.txt')
if '--source' not in sys.argv and '--android-source' not in sys.argv:
    check_exe(out/'SplitRift.exe')
    shortcut(out,'SplitRift.exe')
    start='手机对战-开房.cmd'
    (out/start).write_bytes(b'@echo off\r\npushd "%~dp0"\r\nstart "" "%~dp0SplitRift.exe" -- --lan\r\npopd\r\n')
    if not (out/"rift-online.cfg").exists():
        copyfile(root/"rift-online.cfg",out/"rift-online.cfg")
    copyfile(root/"docs/在线对战.md",out/"在线对战.md")
    pack("SplitRift-Windows-x64",out,["SplitRift.exe",start,*previews,"试玩说明.txt",*licenses,"rift-online.cfg","在线对战.md"],
         {"rift-online.cfg":(root/"rift-online.cfg").read_bytes()})
    if '--sync-windows' in sys.argv:
        fire_preview=b'@echo off\r\npushd "%~dp0"\r\nstart "" "%~dp0SplitRift.exe" -- --test --fire-drill --river\r\npopd\r\n'
        fire=out/'火球重做·试玩'
        if (fire/'看火球.cmd').exists():
            for name in ['SplitRift.exe','试玩说明.txt',*previews,*licenses]:sync_file(out/name,fire/name)
            pack('SplitRift-Fire-Windows-x64',fire,['SplitRift.exe','看火球.cmd',*previews,'先看这里.txt','试玩说明.txt',*licenses])
        else:
            (out/'看火球.cmd').write_bytes(fire_preview)
            pack('SplitRift-Fire-Windows-x64',out,['SplitRift.exe','看火球.cmd',*previews,'试玩说明.txt',*licenses])
    if '--skip-blender' not in sys.argv and (out/"动作源文件").exists():
        copyfile(root/"docs/动作索引.txt",out/"动作源文件/动作索引.txt")
        clips=["动作源文件/老剑修 · 六式.blend","动作源文件/嫁衣女鬼 · 六式.blend","动作源文件/动作索引.txt"]
        musician="动作源文件/老琴师 · 六式.blend"
        if (out/musician).is_file():clips.append(musician)
        pack("SplitRift-Blender",out,clips)

source=[
    "project.godot","export_presets.cfg",".gitignore","README.md","rift","addons/duet",
    "scripts/character_manager.gd","scripts/character_manager.gd.uid",
    "tests/duel","tools/rift","tools/bake_phone.gd","tools/.gdignore","docs/.gdignore",
    "docs/3D版开发与验证.md","docs/火球设计.md","docs/火焰山俯视地景.md","docs/立体航线与高低空.md","docs/墨梅底景.md","docs/雷法与法相.md","docs/身段与光影.md","docs/声音设计.md","docs/3D版试玩说明.txt","docs/动作索引.txt","build/.gdignore",
    "docs/art_direction/嫁衣女鬼·舞蹈与伞.md","docs/art_direction/符笔、铜铃与灵狐.md",
    "docs/art_direction/character_refs/moon_fox_v2.png",
    "docs/手机对战.md","docs/百鬼送嫁.md","build/Godot-LICENSE.txt","build/试玩说明.txt",
]
source.extend(["rift-online.cfg","docs/在线对战.md"])
source.append("docs/Mac试玩.md")
source.append("docs/安卓试玩.md")
source.append("docs/六人招式.md")
source.append("docs/琴笛入境.md")
source.append("docs/角色技能与梦幻小精灵对照.md")
source.append("docs/网页试玩.md")
sync_file(root/"tools/rift/网页试玩.cmd", out/"网页试玩.cmd")
source.append("build/网页试玩.cmd")
source.append("docs/御兽师三套试招.md")
# Keep the portable tuning tools with the editable project. Saved profiles
# and local test or signing folders never belong to the source archive.
lab=root/'tools/balance_lab'
if (lab/'catalog.py').is_file():
    source.extend(['数值调试.cmd','tools/balance_lab/profiles/.gitignore'])
    for folder in (lab,lab/'tests'):
        source.extend(p.relative_to(root).as_posix() for p in folder.iterdir()
                      if p.is_file() and p.suffix in {'.md','.py','.gd','.js','.cjs','.css','.html'})
studio=root/'tools/character_editor'
if (studio/'studio.py').is_file() and '--android-source' not in sys.argv:
    sync_file(root/'人物编辑器.cmd',out/'人物编辑器.cmd')
    source.extend(['人物编辑器.cmd','build/人物编辑器.cmd','mods/.gdignore','mods/characters/.gitignore'])
    source.extend('tools/character_editor/examples/'+name for name in ('赤绡.riftmod','赤绡·流火.riftmod','群狐引火.riftskill'))
    source.extend(p.relative_to(root).as_posix() for p in studio.rglob('*')
                  if p.is_file() and p.suffix in {'.md','.py','.gd','.js','.cjs','.css','.html','.txt','.webp'})
if '--android-source' in sys.argv:
    from android import android_files
    source.remove('build/试玩说明.txt')
    pack("SplitRift-Android-Godot",root,source,android_files(root))
    raise SystemExit(0)

pack("SplitRift-Godot3D",root,source)
if '--bride-source' in sys.argv:
    # Both editions are derived from one working tree. Only startup and
    # local save directory differ. Never hand-edit a second game branch.
    project=(root/'project.godot').read_text(encoding='utf-8')
    preset=(root/'export_presets.cfg').read_text(encoding='utf-8')
    profile='Split Rift - Spirit Parasol'
    project=project.replace('config/name="Split Rift"',f'config/name="{profile}"\nconfig/bride_edition=true')
    preset=preset.replace('build/SplitRift.exe','build/SplitRift-Bride.exe').replace('product_name="Split Rift"',f'product_name="{profile}"')
    assert 'config/bride_edition=true' in project and 'build/SplitRift-Bride.exe' in preset
    (out/'引魂伞').mkdir(exist_ok=True)
    pack('引魂伞/引魂伞·Godot工程',root,source,{'project.godot':project,'export_presets.cfg':preset,
        'build/试玩说明.txt':(bride_intro+guide.replace('SplitRift.exe','SplitRift-Bride.exe')).encode('utf-8-sig')})
