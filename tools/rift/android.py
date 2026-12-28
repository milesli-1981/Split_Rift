"""Create an isolated phone project from the desktop resource list.

Run 'python tools/rift/package.py --android-source' in the desktop tree.
Only the source ZIP receives these overrides. Full-resolution art, desktop
export settings and saved games stay in their original locations.
"""
from pathlib import Path
import re
from zipfile import ZipFile

ENTRY = 'res://rift/mobile/Handset.tscn'
MODELS = ('rift/models/bridal_paper.jpg.import', 'rift/models/bridal_silk.jpg.import')
BUILD_CODE = 1040202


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
            ('[rendering]', '[rendering]\n\ntextures/vram_compression/import_etc2_astc=true\n'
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
            'assets/rift/network/web/index.html', 'assets/rift/mobile/emblems.png.import'
        }
        for src in (root/'rift').rglob('*.gd'):
            required.add('assets/'+src.relative_to(root).as_posix()+'c')
        if required - files:
            raise ValueError('Missing APK assets: ' + str(sorted(required-files)))
        if ENTRY.encode() not in bundle.read('assets/project.binary'):
            raise ValueError('Incorrect Android entry point')
        for key in MODELS:
            name = Path(key).name[:-7]
            if not any('/'+name+'-' in path and path.endswith('.etc2.ctex') for path in files):
                raise ValueError('Reimport ETC2: '+name)
        if any(name.lower().endswith(('.jks','.p12','.keystore','.pem','.key')) for name in files):
            raise ValueError('Unexpected signing files in the APK')
        print(f'{apk.name} {len(files)} files, {apk.stat().st_size:,} bytes. Android resources OK.')


if __name__ == '__main__':
    import argparse
    parser = argparse.ArgumentParser(description='Check a Split Rift Android APK before distribution')
    parser.add_argument('apk', type=Path)
    args = parser.parse_args()
    check_apk(args.apk, Path(__file__).resolve().parents[2])
