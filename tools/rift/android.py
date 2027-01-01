"""Build the phone app from the main Godot project or validate an APK.

The Android renderer, touch settings and smaller textures are applied
only during export. Both platforms share one editable source tree.
"""
import shutil
import subprocess
import tempfile
from pathlib import Path
import re
from zipfile import ZipFile

ENTRY = 'res://rift/mobile/Handset.tscn'
MODELS = ('rift/models/bridal_paper.jpg.import', 'rift/models/bridal_silk.jpg.import')
BUILD_CODE = 1043800


def android_files(root: Path) -> dict:
    config = (root/'project.godot').read_text(encoding='utf-8')
    version = re.search(r'^config/version="([^"]+)"', config, re.M).group(1)
    mobile = {}
    # Work on a copy. Native Android sends true multitouch, an emulated
    # mouse would issue an unwanted second shot under the player's thumb.
    if ENTRY not in config:
        for old, new in [
            ('run/main_scene="res://rift/Rift.tscn"', f'run/main_scene="{ENTRY}"'),
            ('"Forward Plus"', '"Mobile"'),
            ('[application]', '[application]\n\nboot_splash/bg_color=Color(0.043137, 0.12549, 0.145098, 1)\n'
             'boot_splash/image="res://rift/mobile/arrival.png"\nboot_splash/fullsize=false'),
            ('window/stretch/mode="canvas_items"', 'window/stretch/mode="disabled"'),
            ('window/handheld/orientation=0', 'window/handheld/orientation=6\n'
             'window/frame_pacing/android/enable_frame_pacing=false'),
            ('anti_aliasing/quality/msaa_3d=1', 'anti_aliasing/quality/msaa_3d=0'),
            ('anti_aliasing/quality/screen_space_aa=1', 'anti_aliasing/quality/screen_space_aa=0'),
            ('[rendering]', '[rendering]\n\n'
             'renderer/rendering_method="mobile"\nrenderer/rendering_method.mobile="mobile"'),
        ]:
            if config.count(old) != 1:
                raise ValueError('Check Android config override for ' + old)
            config = config.replace(old, new)
        if '[input_devices]' in config:
            raise ValueError('Merge the touch override into the new input_devices section')
        config += '\n[input_devices]\n\npointing/emulate_mouse_from_touch=false\n'
    mobile['project.godot'] = config.encode('utf-8')

    preset = (root/'export_presets.cfg').read_text(encoding='utf-8')
    def read_setting(key):
        return next(line for line in preset.splitlines() if line.startswith(key+'='))
    windows = re.findall(r'"(res://[^"]+)"', read_setting('export_files'))
    if 'res://rift/Rift.tscn' not in windows:
        raise ValueError('Missing duel entry point')
    # Godot skips some nested script preloads with a selected-resource list.
    sources = sorted('res://'+path.relative_to(root).as_posix()
                     for path in (root/'rift').rglob('*')
                     if path.suffix in ['.gd', '.tscn', '.gdshader', '.gdshaderinc'])
    resources = list(dict.fromkeys(windows + sources + [
        'res://rift/mobile/arrival.png', 'res://rift/mobile/emblems.png']))
    assert ENTRY in resources and 'res://rift/mobile/sheet.gd' in resources
    items = ', '.join(f'"{path}"' for path in resources)
    android = f'''[preset.0]

name="Android"
platform="Android"
runnable=true
advanced_options=true
dedicated_server=false
custom_features=""
export_filter="resources"
export_files=PackedStringArray({items})
{read_setting('include_filter')}
exclude_filter=""
export_path="build/SplitRift-Android-unsigned.apk"
patches=PackedStringArray()
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

gradle_build/use_gradle_build=false
architectures/armeabi-v7a=false
architectures/arm64-v8a=true
architectures/x86=false
architectures/x86_64=true
version/code={BUILD_CODE}
version/name="{version}"
package/unique_name="org.splitrift.duel.preview"
package/name="裂隙斗法 · 11.ai"
package/signed=false
package/app_category=2
screen/immersive_mode=true
screen/edge_to_edge=false
screen/support_small=true
screen/support_normal=true
screen/support_large=true
screen/support_xlarge=true
screen/background_color=Color(0.0314,0.0941,0.1176,1)
permissions/internet=true
'''
    mobile['export_presets.cfg'] = android.encode('utf-8')
    # Limit only the two 4096px materials, keeping the source images intact.
    # ETC2 covers a wider range of phones than ASTC.
    for key in MODELS:
        data = (root/key).read_text(encoding='utf-8')
        data = re.sub(r'(?m)^process/size_limit=\d+', 'process/size_limit=2048', data)
        data = data.replace('compress/high_quality=true', 'compress/high_quality=false')
        mobile[key] = data.encode('utf-8')
    return mobile


def check_apk(apk: Path, root: Path) -> None:
    with ZipFile(apk) as bundle:
        files = set(bundle.namelist())
        if len(files) != len(bundle.namelist()):
            raise ValueError('Duplicate APK paths')
        corrupt = bundle.testzip()
        if corrupt:
            raise ValueError('Unreadable file in APK: ' + corrupt)
        required = {
            'AndroidManifest.xml', 'classes.dex', 'assets/project.binary',
            'lib/arm64-v8a/libgodot_android.so', 'lib/x86_64/libgodot_android.so',
            'assets/rift/mobile/Handset.tscn.remap', 'assets/rift/Rift.tscn.remap',
            'assets/rift/models/wedding_chest.glb.import', 'assets/rift/ui/MaShanZheng-OFL.txt',
            'assets/rift/models/qin_seated.glb.import', 'assets/rift/presentation/drapery.gdc',
            'assets/rift/models/bride_sleeves.res', 'assets/rift/models/qin_sleeves.res',
            'assets/rift/presentation/lycoris.gdshader', 'assets/rift/presentation/red_knot.gdshader',
            'assets/rift/presentation/fate_silk.gdshader',
            'assets/rift/presentation/ash.gdshader', 'assets/rift/presentation/attendant.gdshader',
            'assets/rift/presentation/ghost_mist.gdshader', 'assets/rift/network/attendant.png.import',
            'assets/rift/presentation/mourning.gdc', 'assets/rift/presentation/mourning.gdshaderinc',
            'assets/rift/presentation/mourning_paper.gdshader', 'assets/rift/presentation/mourning_fire.gdshader',
            'assets/rift/presentation/mourning_fog.gdshader', 'assets/rift/presentation/mourning_ash.gdshader',
            'assets/rift/models/veil_shadow.svg.import', 'assets/rift/network/mourning.png.import',
            'assets/rift/presentation/bridal_focus.gdc', 'assets/rift/presentation/bridal_focus.gdshader',
            'assets/rift/models/ruyi_bride.res', 'assets/rift/models/ruyi_seal.res', 'assets/rift/models/ruyi_qin.res',
            'assets/rift/presentation/leigong.gdc', 'assets/rift/presentation/leigong.gdshader',
            'assets/rift/models/leigong.scn', 'assets/rift/network/leigong.png.import',
            'assets/rift/presentation/moon_fox.gdc', 'assets/rift/presentation/moon_fox.gdshader',
            'assets/rift/presentation/moon_motion.gdshaderinc', 'assets/rift/presentation/fox_vapour.gdshader',
            'assets/rift/presentation/moon_eclipse.gdshader', 'assets/rift/presentation/fox_cloud.gdshader',
            'assets/rift/presentation/moon_form.gdshaderinc', 'assets/rift/presentation/fox_silk.gdshader',
            'assets/rift/models/moon_guardian.glb.import', 'assets/rift/network/moon_fox.png.import',
            'assets/rift/models/fox_pelt.png.import',
            'assets/rift/models/tamer.glb.import',
            'assets/rift/presentation/duet_player.gdc', 'assets/rift/models/qin_duet.glb.import',
            'assets/rift/music/foley/qin_slide.wav.import', 'assets/rift/music/foley/qin_press.wav.import',
            'assets/rift/music/foley/qin_pick.wav.import','assets/rift/music/foley/qin_clean.wav.import','assets/rift/music/foley/qin_harmonic.wav.import','assets/rift/music/foley/qin_poem.wav.import','assets/rift/music/foley/qin_call.wav.import', 'assets/rift/music/foley/dizi_reply.wav.import',
            'assets/rift/music/foley/dizi_join.wav.import',
            'assets/rift/music/foley/dizi_turn.wav.import',
            'assets/rift/music/foley/dizi_fall.wav.import',
            'assets/rift/music/foley/dizi_home.wav.import', 'assets/rift/network/web/qin_duet.webp',
            'assets/rift/presentation/qin_gongche.svg.import','assets/rift/presentation/song_cel.gdshader',
            'assets/rift/models/qin_scroll/listen.png.import', 'assets/rift/models/qin_scroll/pluck.png.import',
            'assets/rift/models/qin_scroll/lift.png.import', 'assets/rift/models/qin_scroll/reed.png.import',
            'assets/rift/models/qin_scroll/still.png.import', 'assets/rift/models/qin_scroll/breath.png.import',
            'assets/rift/models/qin_scroll/high.png.import', 'assets/rift/models/qin_scroll/crossing.png.import',
            'assets/rift/presentation/sky_qin.gdc', 'assets/rift/presentation/sky_qin.gdshader',
            'assets/rift/presentation/sky_lacquer.gdshader', 'assets/rift/presentation/qin_strings.gdc',
            'assets/rift/presentation/qin_strings.gdshader', 'assets/rift/models/qin_seven.glb.import',
            'assets/rift/game/arts.gdc', 'assets/rift/game/formation.gdc', 'assets/rift/network/forge.png.import',
            'assets/rift/game/mirror_array.gdc', 'assets/rift/presentation/bronze_mirror.gdc',
            'assets/rift/presentation/refraction.gdshader', 'assets/rift/presentation/mirror_glass.gdshader',
            'assets/rift/presentation/forge_fire.gdshader', 'assets/rift/presentation/forge_metal.gdshader',
            'assets/rift/presentation/sword_formation.gdc','assets/rift/presentation/sword_ink.gdshader',
            'assets/rift/presentation/sword_shade.gdshader',
            'assets/rift/presentation/thunder_script.gdc', 'assets/rift/presentation/cinnabar.gdshader',
            'assets/rift/presentation/written_charm.gdshader',
            'assets/rift/models/paper_cut.svg.import','assets/rift/music/foley/soul_bell.wav.import',
            'assets/rift/network/web/index.html', 'assets/rift/mobile/emblems.png.import'
        }
        for cue in ('jian_steel', 'jian_quiver', 'jian_hum', 'jian_pair', 'jian_crest', 'jian_draw', 'blow0', 'soul_bell',
                    'veil_arrival', 'veil_knock', 'veil_open', 'veil_snuff'):
            required.add(f'assets/rift/music/foley/{cue}.wav.import')
            if not any('/'+cue+'.wav-' in name and name.endswith('.sample') for name in files):
                raise ValueError('Missing sound data: '+cue)
        for src in (root/'rift').rglob('*.gd'):
            required.add('assets/'+src.relative_to(root).as_posix()+'c')
        for key in ('jian','bride','seal','beast','forge','qin'):
            for prefix in ('fate_','tumble_'):
                required.add(f'assets/rift/visions/{prefix}{key}.png.import')
        required.update({'assets/rift/presentation/epilogue.gdc','assets/rift/presentation/reversal.gdc',
                         'assets/rift/presentation/epilogue.gdshader','assets/rift/presentation/falling.gdshader',
                         'assets/rift/presentation/sedan.gdshader','assets/rift/models/phoenix_silk.png.import'})
        if required - files:
            raise ValueError('Missing APK assets: ' + str(sorted(required-files)))
        for mesh in ('bride_sleeves','qin_sleeves','mourning_light','forge_chisel','forge_hammer','forge_anvil',
                     'forge_ding','forge_lid','forge_ring'):
            path = f'rift/models/{mesh}.res'
            if bundle.read('assets/'+path) != (root/path).read_bytes():
                raise ValueError('Stale mesh in APK: '+path)
        if ENTRY.encode() not in bundle.read('assets/project.binary'):
            raise ValueError('Incorrect Android entry point')
        for key in MODELS:
            name = Path(key).name[:-7]
            if not any('/'+name+'-' in path and path.endswith('.etc2.ctex') for path in files):
                raise ValueError('Reimport ETC2: '+name)
        if any(name.lower().endswith(('.jks','.p12','.keystore','.pem','.key')) for name in files):
            raise ValueError('Unexpected signing files in the APK')
        print(f'{apk.name} {len(files)} files, {apk.stat().st_size:,} bytes. Android resources OK.')


def stage_android(root: Path, target: Path) -> None:
    """Prepare Android imports from the same working tree as the Windows build."""
    target = target.resolve()
    if target.exists() and any(target.iterdir()):
        raise ValueError('Android staging directory must be empty')
    target.mkdir(parents=True, exist_ok=True)
    # Only copy the runtime, its tests and the single gameplay autoload.
    # Leave the desktop .godot directory, user profiles and signing files out.
    for item in ('rift', 'addons/duet', 'tests/duel'):
        shutil.copytree(root / item, target / item,
                        ignore=shutil.ignore_patterns('__pycache__', '*.pyc', '*.tmp', '.godot'))
    (target / 'scripts').mkdir()
    for name in ('character_manager.gd', 'character_manager.gd.uid'):
        shutil.copyfile(root / 'scripts' / name, target / 'scripts' / name)
    for name, content in android_files(root).items():
        (target / name).write_bytes(content)
    (target / 'build').mkdir()
    (target / 'build' / '.gdignore').touch()


def export_apk(root: Path, executable: str, output: Path) -> None:
    """Use an isolated import cache so mobile materials never replace the PC art."""
    engine = shutil.which(executable)
    if not engine:
        raise FileNotFoundError('Godot executable not found: ' + executable)
    output = output.resolve()
    if output.suffix.lower() != '.apk':
        raise ValueError('An .apk output path is required')
    output.parent.mkdir(parents=True, exist_ok=True)
    build = (root / 'build').resolve()
    build.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='android-', dir=build) as tmp:
        stage = Path(tmp).resolve()
        if stage.parent != build:
            raise ValueError('Unexpected Android staging location')
        stage_android(root, stage)
        unsigned = stage / 'build' / 'SplitRift-Android-unsigned.apk'
        command = [str(Path(engine).resolve()), '--headless', '--path', str(stage)]
        subprocess.run(command + ['--import'], check=True)
        subprocess.run(command + ['--export-release', 'Android', str(unsigned)], check=True)
        check_apk(unsigned, root)
        shutil.copyfile(unsigned, output)
    print('Unsigned APK:', output)


if __name__ == '__main__':
    import argparse
    root = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description='Build or check the Android app from the main Godot project')
    parser.add_argument('apk', type=Path, nargs='?', help='APK to check or destination for --export')
    parser.add_argument('--export', action='store_true', help='Build an unsigned Android APK from this project')
    parser.add_argument('--godot', default='godot', help='Godot 4.5.1 executable')
    args = parser.parse_args()
    if args.export:
        export_apk(root, args.godot, args.apk or root / 'build' / 'SplitRift-Android-unsigned.apk')
    elif args.apk:
        check_apk(args.apk, root)
    else:
        parser.error('Supply an APK to check, or use --export to build one')
