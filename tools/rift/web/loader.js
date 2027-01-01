import {sizes} from "./sizes.js";

// Static sites fetch bytes. The standalone build reads its embedded bytes.
async function bytes(name) {
  const response=await fetch(name);
  if(!response.ok)throw Error(name+" HTTP "+response.status);
  return new Uint8Array(await response.arrayBuffer());
}

export function boot(canvas, receiver, progress, failed) {
  let ready=false, stopped=false, engine, handle;
  let stage="读取游戏资源";
  const fail=err=>{
    if (stopped) return;
    stopped=true;
    clearTimeout(handle);
    console.warn(stage,err);
    const code=err?.name==="CompileError"?"无法编译 WebAssembly":err?.message||String(err);
    failed(stage+" · "+code.slice(0,32));
  };
  function step(name,fraction) {
    if(ready||stopped)return;
    stage=name;
    progress(fraction,name);
    clearTimeout(handle);
    handle=setTimeout(()=>fail("超时，请重新加载"),90000);
  }
  globalThis.RiftWeb = {
    fail,
    async load(file,raw) {
      try {
        if(!raw) {
          const pack=await bytes(file);
          if(pack.length!==sizes[file])throw Error("战斗数据不完整");
          return pack.buffer;
        }
        if(typeof WebAssembly==="undefined")throw Error("当前浏览器禁用了 WebAssembly");
        step("读取对战核心",.12);
        const data=await bytes("core.bin");
        step("解压对战核心",.35);
        await new Promise(resolve=>setTimeout(resolve,0));
        const length=sizes["duel.wasm"];
        // Some hosts transparently decode the .bin as HTTP gzip.
        const wasm=data[0]===0x1f && data[1]===0x8b ?
          globalThis.fflate.gunzipSync(data,{out:new Uint8Array(length)}):data;
        if(wasm.length!==length || wasm[0]!==0 || wasm[1]!==97)
          throw Error("核心数据不完整");
        step("编译对战核心",.57);
        const compiled=await WebAssembly.compile(wasm);
        step("初始化战场",.92);
        return compiled;
      } catch(err) {
        fail(err);
        throw err;
      }
    },
    boot(data) {
      if(stopped)return;
      clearTimeout(handle);
      ready = true;
      receiver.boot(JSON.parse(data));
    },
    poll() { return receiver.poll(); },
    frame(data) { receiver.frame(JSON.parse(data)); }
  };
  try {
    step("读取游戏资源",.04);
    engine = new Engine({
      canvas, executable:"duel", mainPack:"duel.pck", fileSizes:sizes,
      canvasResizePolicy:0, focusCanvas:false, persistentPaths:[],
      args:["--headless", "--audio-driver", "Dummy"],
      onExit(code) { if (!ready || code) fail("对战核心已退出"); },
      onPrintError(...args) {
        const msg = args.join(" ");
        if (msg.includes("SCRIPT ERROR") || msg.includes("FATAL")) fail(msg);
        else console.warn(msg);
      },
    });
    engine.startGame().catch(fail);
  } catch (err) { fail(err); }
}
