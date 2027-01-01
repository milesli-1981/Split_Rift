"""Split Rift local character workbench. No uploaded paths or executable content."""
import argparse
import base64
import hashlib
import io
import json
import os
from pathlib import Path
import re
import secrets
import socket
import struct
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.request import build_opener, ProxyHandler
import webbrowser
import zipfile

import play
import appearance
import skill_rules

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
WORK = ROOT / ".rift-work/character-editor"
LIBRARY = ROOT / "mods/characters"
PORT = 18643
INSTANCE = "studio-" + hashlib.sha256(str(ROOT).encode()).hexdigest()[:16]
MEDIA = {".html":"text/html; charset=utf-8", ".css":"text/css", ".js":"text/javascript",
         ".png":"image/png", ".svg":"image/svg+xml", ".webp":"image/webp", ".ttf":"font/ttf",
         ".txt":"text/plain; charset=utf-8"}
STATIC = {"/": HERE/"index.html"}
for name in ("studio.css", "studio.js", "viewer.js", "trajectory.js", "skill_editor.js", "vendor/scene.js", "vendor/THREE-LICENSE.txt"):
    STATIC["/"+name] = HERE/name
for path in (HERE/"art").glob("*.webp"):
    STATIC["/art/"+path.name] = path
for path in (ROOT/"rift/ui").iterdir():
    if path.suffix in (".png", ".svg", ".ttf"):
        STATIC["/ui/"+path.name] = path
for path in (ROOT/"rift/stages").glob("*.png"):
    STATIC["/scene/"+path.name] = path

MAX_META = 65536
MAX = appearance.MAX_BYTES + MAX_META + 1024
DOC = {"name","title","base","color","appearance","names","skills","changes","logic"}
MOD = "split-rift.character/1"
MODE = "split-rift.mode/1"


def encode(obj):
    return json.dumps(obj, ensure_ascii=False, allow_nan=False, separators=(",",":")).encode()


def obj(raw):
    if len(raw)>MAX_META:
        raise ValueError("配置过大")
    data = json.loads(raw.decode("utf-8-sig"))
    if not isinstance(data, dict):
        raise ValueError("需要对象格式")
    return data


def wire(body, data=b""):
    header=encode(body)
    return struct.pack("<I",len(header))+header+data


def unpack(raw):
    if len(raw)<4:
        raise ValueError("文件不完整")
    size=struct.unpack_from("<I",raw)[0]
    if not 0<size<=MAX_META or len(raw)<4+size:
        raise ValueError("配置长度有误")
    return obj(raw[4:4+size]),raw[4+size:]


def validate(recipe, model):
    if not isinstance(recipe,dict) or recipe.get("format")!=MOD or set(recipe)!={"format","doc","options"}:
        raise ValueError("需要裂隙斗法人物包 v1")
    doc=recipe["doc"]
    if not isinstance(doc,dict) or set(doc)-DOC:
        raise ValueError("未知人物字段")
    doc,options=play.validate(doc,recipe["options"])
    info=appearance.inspect_glb(model) if model else None
    visual=appearance.normalize(play.Catalog().keys.index(doc["base"]), doc.get("appearance",{}),
                                info["animations"] if info else [])
    if (visual["source"]=="glb") != bool(info):
        raise ValueError("模型与配置不匹配，请重新选择模型")
    return {"format":MOD,"doc":dict(doc,appearance=visual),"options":options},info


def pack(recipe,model):
    out=io.BytesIO()
    with zipfile.ZipFile(out,"w") as z:
        z.writestr("character.json",encode(recipe))
        if model:
            z.writestr("model.glb",model)
    return out.getvalue()


def read_pack(raw):
    # Stored entries only, never extract a supplied filename.
    if len(raw)>MAX:
        raise ValueError("人物包过大")
    try:
        with zipfile.ZipFile(io.BytesIO(raw)) as z:
            if sorted(z.namelist()) not in (["character.json"],["character.json","model.glb"]):
                raise ValueError("人物包只能包含 character.json 和可选的 model.glb")
            for entry in z.infolist():
                cap=MAX_META if entry.filename=="character.json" else appearance.MAX_BYTES
                if entry.compress_type!=zipfile.ZIP_STORED or entry.flag_bits&1 or not 0<entry.file_size<=cap:
                    raise ValueError("请使用编辑器导出的未压缩人物包")
            model=z.read("model.glb") if "model.glb" in z.namelist() else b""
            recipe,info=validate(obj(z.read("character.json")),model)
            return recipe,info,model
    except zipfile.BadZipFile as err:
        raise ValueError("不是有效的 .riftmod 文件") from err


def check_mode(data):
    if not isinstance(data,dict) or data.get("format")!=MODE or set(data)!={"format","name","options"}:
        raise ValueError("需要裂隙斗法玩法文件 v1")
    name=data["name"]
    if not isinstance(name,str) or not 1<=len(name.strip())<=24 or not name.isprintable():
        raise ValueError("玩法名称需为 1 至 24 个字符")
    opts=data["options"]
    if not isinstance(opts,dict) or "right" in opts:
        raise ValueError("独立玩法保留当前对手")
    _,values=play.validate({"base":"jian"},opts)
    del values["right"]
    return {"format":MODE,"name":name.strip(),"options":values}


class Library:
    def __init__(self,folder):
        self.path=folder
        self.lock=threading.Lock()

    def target(self,ident,mode=False):
        if not isinstance(ident,str) or not re.fullmatch("[a-f0-9]{24}",ident):
            raise ValueError("无效的存档编号")
        file=self.path/(ident+(".riftmode" if mode else ".riftmod"))
        if file.resolve()!=file or (file.exists() and (not file.is_file() or file.stat().st_nlink!=1)):
            raise ValueError("存档目录中有外部链接")
        return file

    def load(self,ident,mode=False):
        p=self.target(ident,mode)
        if p.stat().st_size>MAX:
            raise ValueError("文件过大")
        return p.read_bytes()

    def put(self,ident,data,mode=False):
        with self.lock:
            p=self.target(ident or secrets.token_hex(12),mode)
            if ident and not p.is_file():
                raise ValueError("该人物已移出，请另存为新人物")
            p.parent.mkdir(parents=True,exist_ok=True)
            tmp=p.with_suffix("."+secrets.token_hex(8)+".tmp")
            try:
                with tmp.open("xb") as f:
                    f.write(data)
                os.replace(tmp,p)
            finally:
                tmp.unlink(missing_ok=True)
            return p.stem

    def archive(self,ident,mode):
        with self.lock:
            p=self.target(ident,mode)
            folder=self.path/"archive"
            if folder.resolve()!=folder:
                raise ValueError("归档目录异常")
            folder.mkdir(exist_ok=True)
            p.rename(folder/(secrets.token_hex(6)+"-"+p.name))

    def items(self):
        result=[]
        for p in self.path.glob("*.riftmo*"):
            mode=p.suffix==".riftmode"
            if p.suffix not in (".riftmod",".riftmode"):
                continue
            try:
                p=self.target(p.stem,mode)
                if p.stat().st_size>MAX:
                    continue
                if mode:
                    row=check_mode(obj(p.read_bytes()))
                else:
                    with zipfile.ZipFile(p) as z:
                        f=z.getinfo("character.json")
                        if f.file_size>MAX_META or f.compress_type:
                            continue
                        d=obj(z.read(f))["doc"]
                        row=dict(name=d["name"],title=d["title"],base=d["base"],model=d["appearance"]["model"])
                        if "model.glb" in z.namelist() and not z.getinfo("model.glb").compress_type:
                            with z.open("model.glb") as stream:
                                face = appearance.portrait(stream)
                            if face:
                                row["portrait"] = base64.b64encode(face).decode("ascii")
                result.append(dict(row,id=p.stem,mode=mode,stamp=p.stat().st_mtime_ns))
            except (OSError,ValueError,LookupError,TypeError,zipfile.BadZipFile,RuntimeError):
                continue
        return sorted(result,key=lambda r:-r["stamp"])


class Studio:
    def __init__(self,library=LIBRARY,work=WORK,headless=False):
        self.library=Library(library)
        self.session=play.Session(work=work,headless=headless)
        self.token=secrets.token_hex(24)
        self.seen=time.monotonic()
        c=play.Catalog()
        self.templates=[]
        for key in c.keys:
            doc,opts=play.validate({"base":key})
            doc["appearance"]=appearance.normalize(c.keys.index(key),{})
            self.templates.append(dict(doc=doc,options=opts,fields=play.fields(c,key,doc["skills"])))

    def request(self,route,raw):
        self.seen=time.monotonic()
        if route=="/config":
            c=play.Catalog()
            return dict(token=self.token,templates=self.templates,meta=c.meta,version=c.version,
                        library=self.library.items(),rules=c.rules,skill_defaults=skill_rules.DEFAULT,
                        skill_limits=skill_rules.LIMITS)
        if route=="/status":
            s=self.session.status()
            return {k:s.get(k) for k in ("phase","active","busy","note","live")}
        if route=="/stop":
            self.session.enqueue()
            return self.request("/status",None)
        if route=="/model":
            return appearance.inspect_glb(raw)
        if route in ("/import","/load"):
            if route=="/load":
                raw=self.library.load(obj(raw)["id"])
            recipe,info,model=read_pack(raw)
            return wire(dict(recipe=recipe,info=info),model)
        if route=="/check-skill":
            return skill_rules.skill(obj(raw))
        if route=="/check-mode":
            return check_mode(obj(raw))
        if route in ("/mode","/archive"):
            v=obj(raw)
            if route=="/mode":
                self.library.put(None,encode(check_mode(v)),True)
            else:
                self.library.archive(v["id"],v.get("mode") is True)
            return {"library":self.library.items()}
        if route in ("/start","/save","/export"):
            payload,data=unpack(raw)
            recipe,info=validate(payload.get("recipe"),data)
            if route=="/start":
                self.session.enqueue(recipe["doc"],recipe["options"],data or None)
                return self.request("/status",None)
            packed=pack(recipe,data)
            if route=="/export":
                return packed
            key=self.library.put(payload.get("id"),packed)
            return dict(id=key,library=self.library.items(),recipe=recipe)
        raise ValueError("没有此操作")


class Server(ThreadingHTTPServer):
    allow_reuse_address=False
    daemon_threads=True
    def server_bind(self):
        if hasattr(socket,"SO_EXCLUSIVEADDRUSE"):
            self.socket.setsockopt(socket.SOL_SOCKET,socket.SO_EXCLUSIVEADDRUSE,1)
        super().server_bind()
        self.host="127.0.0.1:%d"%self.server_port
        self.url="http://"+self.host


class Handler(BaseHTTPRequestHandler):
    def log_message(self,*args):
        pass

    def reply(self,data,code=200,media=None):
        if not isinstance(data,bytes):
            data=encode(data)
            media="application/json; charset=utf-8"
        self.send_response(code)
        self.send_header("Content-Type",media or "application/octet-stream")
        self.send_header("Content-Length",str(len(data)))
        self.send_header("Cache-Control","private, max-age=180" if media and media.startswith("image/") else "no-store")
        self.send_header("Content-Security-Policy","default-src 'self'; connect-src 'self' blob:; img-src 'self' blob: data:; style-src 'self' 'unsafe-inline'; object-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'")
        self.send_header("Cross-Origin-Resource-Policy","same-origin")
        self.send_header("X-Content-Type-Options","nosniff")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        server=self.server
        url=self.path.partition("?")[0]
        try:
            if self.headers.get("Host")!=server.host or self.headers.get("Origin",server.url)!=server.url:
                return self.reply({"error":"仅限本机应用"},403)
            if self.command=="POST":
                if self.headers.get("X-Rift-Studio")!=server.desk.token:
                    return self.reply({"error":"会话已过期，刷新页面后重试"},403)
                n=int(self.headers.get("Content-Length","-1"))
                if not 1<=n<=MAX:
                    return self.reply({"error":"文件过大或为空"},413)
                return self.reply(server.desk.request(url,self.rfile.read(n)))
            if url=="/ping":
                return self.reply({"studio":INSTANCE})
            if url in ("/config","/status"):
                return self.reply(server.desk.request(url,None))
            if url in STATIC:
                p=STATIC[url]
                return self.reply(p.read_bytes(),media=MEDIA[p.suffix])
            self.reply({"error":"未找到资源"},404)
        except (ConnectionError,BrokenPipeError):
            return
        except (ValueError,LookupError,OSError,RuntimeError,TypeError,AttributeError,OverflowError,RecursionError) as exc:
            self.reply({"error":str(exc)[:360] or "文件格式有误"},400)

    do_POST=do_GET


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--no-browser",action="store_true")
    parser.add_argument("--headless-game",action="store_true")
    parser.add_argument("--port",type=int,default=PORT)
    args=parser.parse_args()
    try:
        server=Server(("127.0.0.1",args.port),Handler)
    except OSError:
        url="http://127.0.0.1:%d"%args.port
        try:
            with build_opener(ProxyHandler({})).open(url+"/ping",timeout=1) as r:
                if json.loads(r.read(180)).get("studio")==INSTANCE:
                    if not args.no_browser:
                        webbrowser.open(url)
                    if sys.stdout:
                        print(url,flush=True)
                    return
        except (OSError,ValueError,AttributeError):
            pass
        server=Server(("127.0.0.1",0),Handler)
    with server:
        server.desk=Studio(headless=args.headless_game)
        server.timeout=2
        if sys.stdout:
            print(server.url,flush=True)
        if not args.no_browser:
            webbrowser.open(server.url)
        while True:
            server.handle_request()
            if time.monotonic()-server.desk.seen>600:
                state=server.desk.session.status()
                if not state["busy"] and not state["active"]:
                    break


if __name__=="__main__":
    try:
        main()
    except Exception as err:
        if not sys.stderr and os.name=="nt":
            import ctypes
            ctypes.windll.user32.MessageBoxW(0,str(err),"裂隙斗法 · 编辑器启动失败",16)
        else:
            raise

