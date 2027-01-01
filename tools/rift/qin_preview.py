"""Build a self-contained rehearsal using the matching Godot web release.

The .pck and engine are taken unchanged from that release. The live
paintings, original duet recording and attack samples are supplied here.
"""
import argparse
import hashlib
import json
from tempfile import TemporaryDirectory
import re
from pathlib import Path
from zipfile import ZipFile
from web_offline import build, once

ROOT = Path(__file__).resolve().parents[2]
WEB = ROOT / 'rift/network/web'


def qin_board(dense):
    source = (WEB / 'board.js').read_text('utf8')
    source = re.sub(r'skin\("/(\w+)\.png"\)', r'skin("/\1.webp")', source)
    source = source.replace('skin("/stage.jpg")', 'skin("/night.webp")')
    if dense:
        # Twice the gesture sampling frequency, one simulation clock.
        source = once(source, 'const w=ensemble.naturalWidth/10,h=ensemble.naturalHeight/10;',
                      'const w=ensemble.naturalWidth/12,h=ensemble.naturalHeight/17;')
        source = once(source, 'frame%10*w+.5,Math.floor(frame/10)*h+.5',
                      'frame%12*w+.5,Math.floor(frame/12)*h+.5')
        source = once(source,'Math.min(99,Math.floor(age/100))','Math.min(199,Math.floor(age/50))')
    return source.replace("'Kaiti SC',KaiTi,serif", "Rift,'Kaiti SC',KaiTi,serif")


def cover(page):
    page = once(page,'裂隙斗法 · 鉴光阵','裂隙斗法 · 沧浪引')
    page = once(page,'id="fight" class="ink primary" disabled>单人论剑',
                'id="attack" class="ink primary" disabled>琴笛合奏')
    return once(page,'id="attack" disabled>放鉴光阵','id="fight" disabled>单人论剑')


def rehearse(trial):
    # The portable rehearsal has its own controls and audio preferences.
    trial = trial.replace('"rift."+name','"rift.chamber."+name')
    trial = once(trial,'selected=get("hero",4),rival=get("rival",-1)',
                 'selected=5,rival=get("rival",1)')
    trial = once(trial,'automatic=get("auto",true)','automatic=get("auto",false)')
    guide=(ROOT/'tools/rift/qin_practice.js').read_text('utf8')
    trial=once(trial,'function poll(){',guide+'\nfunction poll(){')
    trial=once(trial,'const use=rank; rank=0;', 'const one=axes(0),use=rehearseQin(one,rank); rank=0;')
    trial=once(trial,'["play",...axes(0),...axes(1),use]', '["play",...one,...axes(1),use]')
    trial=once(trial,'clearInput();current=null;phase="start";', 'rehearsal=null;clearInput();current=null;phase="start";')
    trial=once(trial,'by("practice").onclick=()=>start("practice");',
               'by("practice").onclick=()=>start("practice",selected===5?1:0);')
    return once(trial,'by("attack").textContent="放"+roster.bosses[index];',
                'by("practice").textContent=index===5?"试穿弦":"演武试招";by("attack").textContent=index===5?"琴笛合奏":"放"+roster.bosses[index];')


def pack(archive, out, dense=False):
    if out.suffix.lower()!='.html' or out.resolve()==archive.resolve():
        raise ValueError('Choose an HTML file separate from the original web release')
    out.parent.mkdir(exist_ok=True, parents=True)
    with TemporaryDirectory(dir=out.parent) as tmp:
        prepared=Path(tmp)/'duet.zip'
        prepare(archive,prepared,dense)
        build(prepared,out)


def prepare(archive,prepared,dense):
    atlas=ROOT/'build/qin_detail.webp' if dense else WEB/'qin_duet.webp'
    if not atlas.is_file():
        raise FileNotFoundError('Run duet_sheet.gd with -- --duet-hd to create '+str(atlas))
    with ZipFile(archive) as game, ZipFile(prepared, 'w') as trial:
        # The same scripts may accompany a different combat simulation.
        # Check the actual shipped core, independent of ZIP metadata.
        if hashlib.sha256(game.read("duel.pck")).hexdigest()!="6d082cd73c77239802abb0bbd833dd1143e8cab68f17ed7602d0aad0b6292eec":
            raise ValueError("Use the supplied crossing rehearsal web core for this build")
        for key in ('index.html','trial.js','battlefield.js','trial.css'):
            expected=(ROOT/'tools/rift/web'/key).read_text('utf8')
            if key=="trial.css":expected+="\n"+(WEB/"epilogue.css").read_text("utf8")
            if expected!=game.read(key).decode('utf8').replace('\r\n','\n'):
                raise ValueError('Use the matching web release for '+key)
        toc=json.loads(game.read("sounds.js").decode("utf8").split("=",1)[1].strip().removesuffix(";"))
        bank=bytearray(game.read("effects.bin"))
        for key in ["qin_poem","qin_clean","qin_pick","qin_harmonic"]:
            sample=(ROOT/"rift/music/foley"/(key+".wav")).read_bytes()
            if key in toc:
                off,size=toc[key]
                if bank[off:off+size]==sample:continue
            toc[key]=[len(bank),len(sample)]
            bank.extend(sample)
        changed={'index.html':cover(game.read('index.html').decode('utf8')),
                 'trial.js':rehearse(game.read('trial.js').decode('utf8')),
                 'board.js':qin_board(dense),
                 'effects.bin':bank,
                 'sounds.js':'export const clips='+json.dumps(toc)+';\n',
                 'sound.js':(ROOT/'tools/rift/web/sound.js').read_text('utf8'),
                 'qin_duet.webp':atlas.read_bytes()}
        if not changed.keys()<=set(game.namelist()):
            raise ValueError('The selected release has no duet')
        for key in game.namelist():
            trial.writestr(key,changed[key] if key in changed else game.read(key))


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--zip',type=Path,default=ROOT/'build/SplitRift-Web.zip')
    cli.add_argument('--out',type=Path,default=ROOT/'build/QinDuet/琴笛入境.html')
    cli.add_argument("--hd",action="store_true",help="Use build/qin_detail.webp from duet_sheet.gd -- --duet-hd")
    args=cli.parse_args()
    pack(args.zip,args.out,args.hd)
