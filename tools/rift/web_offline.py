"""Pack the verified Web release into a standalone HTML file.

Only the asset paths and loader change. Keep the combat pack, engine, audio,
textures and licenses together so the user can play offline from file://.
"""
import argparse
from base64 import b64encode
import json
from pathlib import Path
import re
from zipfile import ZipFile

BUILD = Path(__file__).resolve().parents[2] / "build"
MEDIA = {".webp":"image/webp", ".bin":"application/octet-stream",
         ".pck":"application/octet-stream", ".mp3":"audio/mpeg",
         ".woff2":"font/woff2", ".svg":"image/svg+xml", ".js":"text/javascript"}
SCRIPTS = ["sizes.js","sounds.js","board.js","epilogue.js","battlefield.js","loader.js","sound.js","trial.js"]

RUNTIME = r"""
const RiftInline = (() => {
  const objects = new Map();
  function read(name,raw=false) {
    const node = document.getElementById("packed-"+name);
    if (!node) throw Error("找不到内嵌资源 "+name);
    const data=decode(node.textContent);
    node.remove();
    return raw ? data : new Blob([data],{type:node.dataset.type});
  }
  function decode(text) {
    if (typeof Uint8Array.fromBase64==="function") return Uint8Array.fromBase64(text);
    const bytes=new Uint8Array(text.length/4*3-(text.endsWith("==")?2:text.endsWith("=")?1:0));
    for(let at=0,pos=0;at<text.length;at+=65536){
      const raw=atob(text.slice(at,at+65536));
      for(let i=0;i<raw.length;i++)bytes[pos++]=raw.charCodeAt(i);
    }
    return bytes;
  }
  function url(name) {
    if (!objects.has(name)) objects.set(name, URL.createObjectURL(read(name)));
    return objects.get(name);
  }
  async function response(name) {
    return new Response(read(name), {status:200});
  }
  return {url,response,bytes:name=>read(name,true)};
})();
const sheet = document.createElement("style");
sheet.textContent = STYLES.replace(/url\(([\w.]+)\)/g, (_,key) => "url("+RiftInline.url(key)+")");
document.head.append(sheet);
const favicon = document.createElement("link");
favicon.rel="icon"; favicon.href=RiftInline.url("mark.svg"); document.head.append(favicon);
document.querySelector("#hero").src=RiftInline.url("hero4.webp");
"""

def once(data, old, new):
    if data.count(old)!=1:
        raise ValueError("Web template changed: "+old[:100])
    return data.replace(old, new, 1)

def bundle(name, source):
    # The application has a fixed acyclic set of named modules.
    source = re.sub(r'^import \{[^}]+\} from "\./[\w.]+\.js";[ \t]*\r?$', '', source, flags=re.M)
    names = re.findall(r'^export (?:class|function|const) (\w+)',source,re.M)
    source = re.sub('^export ', '', source, flags=re.M)
    if name=='board.js':
        source = once(source, 'new URL(src.slice(1),import.meta.url).href',
                      'RiftInline.url(src.slice(1))')
    if name=='loader.js':
        source=once(source,source[source.index('  const response=await fetch(name);'):source.index('\n}',source.index('async function bytes'))],"  return RiftInline.bytes(name);")
    if name=='sound.js':
        source = once(source, 'fetch("', 'RiftInline.response("')
    if name in ('trial.js','sound.js','battlefield.js'):
        source = re.sub(r'\.src=([^;]+);',r'.src=RiftInline.url(\1);',source)
    if name=='trial.js':
        source = once(source,'scenes[stage]+".webp)"','RiftInline.url(scenes[stage]+".webp")+")"')
    if re.search(r'^import |import\.meta|^export |</script',source,re.M|re.I):
        raise ValueError("Unsupported module: "+name)
    exports = '{'+','.join(names)+'}'
    prefix = ('const '+exports+' = ') if names else ''
    return prefix+'(() => {\n'+source+'\nreturn '+exports+';\n})();\n'

def build(archive, out):
    if out.suffix.lower()!='.html' or archive.resolve()==out.resolve():
        raise ValueError("Select an HTML file as the output.")
    out.parent.mkdir(exist_ok=True,parents=True)
    with ZipFile(archive) as z:
        def read(name):
            return z.read(name).decode('utf8')
        web,css = read('index.html'),read('trial.css')
        head = re.search(r'<link rel="icon".*?</script>\s*<script type="module".*?</script>',web,re.S)[0]
        web = once(web,head,'<style>html{background:#e8ddc9}</style>')
        web = once(web,'src="hero4.webp"','')
        web = once(web,'</body>','<!--INLINE-->\n</body>')
        engine = read('fflate.js')+'\n'+read('duel.js')
        # file:// has no PWA registration. Chromium exposes the API but
        # rejects the engine's asynchronous update check for opaque origins.
        engine = once(engine, 'if("serviceWorker"in navigator){',
                      'if(location.protocol==="https:"&&"serviceWorker"in navigator){')
        for suffix in ('audio.worklet.js','audio.position.worklet.js'):
            engine = once(engine,'return '+chr(96)+'$'+'{loadPath}.'+suffix+chr(96)+';',
                          'return RiftInline.url("duel.'+suffix+'");')
        if '</script' in engine.lower() or '</script' in css.lower():
            raise ValueError('Unsupported engine or styles')
        scripts = ''.join(bundle(n,read(n)) for n in SCRIPTS)
        body,tail = web.split('<!--INLINE-->')
        used = {'index.html','trial.css','duel.js','fflate.js',*SCRIPTS}
        # Windows WebKit file pages need ordinary WAV files for HTML Audio.
        if "sounds.js" in z.namelist():
            clips=json.loads(z.read("sounds.js").decode().split("=",1)[1].strip().removesuffix(";"))
            bank=z.read("effects.bin")
            for key,name in (("qin_poem","SongFengRuXian"),("qin_pick","pick"),("qin_clean","press"),("qin_harmonic","harmonic")):
                if key not in clips:continue
                offset,size=clips[key]
                sample=bank[offset:offset+size]
                if not sample.startswith(b"RIFF") or len(sample)!=size:raise ValueError(key)
                target=out.parent/"soundtrack"/(name+".wav")
                target.parent.mkdir(exist_ok=True)
                if target.exists():
                    if target.read_bytes()!=sample:raise FileExistsError(target)
                else:
                    target.write_bytes(sample)
        with out.open('w',encoding='utf8',newline='\n') as f:
            def resource(key):
                if not re.fullmatch(r'[a-zA-Z0-9_.-]+',key) or key in used:
                    raise ValueError(key)
                used.add(key)
                payload = z.read(key)
                if key.endswith('.txt'):
                    text=payload.decode('utf8')
                    if '</script' in text.lower():raise ValueError(key)
                    f.write(f'<script type="text/plain" id="{key}">\n{text}\n</script>\n')
                else:
                    mime = MEDIA[Path(key).suffix]
                    f.write(f'<script type="application/octet-stream" id="packed-{key}" data-type="{mime}">')
                    f.write(b64encode(payload).decode('ascii'))
                    f.write('</script>\n')
            f.write(body)
            for key in sorted(set(re.findall(r'url\(([\w.]+)\)',css))|{'mark.svg','hero4.webp'}):
                resource(key)
            f.write('<script>\n'+once(RUNTIME,'STYLES',json.dumps(css,ensure_ascii=False))+'\n</script>\n')
            for key in sorted(set(z.namelist())-used):resource(key)
            f.write('<script>\n'+engine+'\n</script>\n')
            f.write('<script>\n"use strict";\n(() => {\n'+scripts+'\n})();\n</script>'+tail)
    print('Portable',out.name,out.stat().st_size,'bytes')

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--zip',type=Path,default=BUILD/'SplitRift-Web.zip')
    parser.add_argument('--out',type=Path,default=BUILD/'裂隙斗法-网页试玩.html')
    args=parser.parse_args()
    build(args.zip,args.out)
