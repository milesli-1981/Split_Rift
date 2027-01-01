// Run from the source root with node tools/character_editor/tests/viewer.cjs.
// PLAYWRIGHT_MODULE and CHROMIUM_PATH may point to existing local installs.
const fs=require("node:fs");
const assert=require("node:assert/strict");
const http=require("node:http");
const path=require("node:path");
const pw=require(process.env.PLAYWRIGHT_MODULE||"playwright");

const fixtures={
  "/viewer.js":"tools/character_editor/viewer.js",
  "/vendor/scene.js":"tools/character_editor/vendor/scene.js",
  "/model.glb":"rift/models/jian.glb"
};
const server=http.createServer((req,res)=>{
  if(req.url==="/"){
    res.writeHead(200,{"Content-Type":"text/html; charset=utf-8",
      "Content-Security-Policy":"default-src 'self'; script-src 'self'; connect-src 'self' blob:; img-src 'self' blob:; style-src 'self' 'unsafe-inline'"});
    res.end('<body style="background:#d6d0bb"><div id="scene" style="width:440px;height:580px"></div><script src="/viewer.js"></script>');
  }else if(Object.hasOwn(fixtures,req.url)){
    res.writeHead(200,{"Content-Type":req.url.endsWith(".js")?"text/javascript":"model/gltf-binary"});
    fs.createReadStream(path.resolve(__dirname,"../../..",fixtures[req.url])).pipe(res);
  }else res.writeHead(404).end();
});

async function test(page) {
  const errors=[],external=[];
  const url="http://127.0.0.1:"+server.address().port+"/";
  page.on("pageerror",e=>errors.push(e.message));
  page.on("console",c=>{if(c.type()==="error")errors.push(c.text())});
  page.on("request",q=>{if(!q.url().startsWith(url)&&!q.url().startsWith("blob:"))external.push(q.url())});
  await page.goto(url);
  await page.evaluate(async()=>{
    window.model=await fetch("/model.glb").then(r=>r.blob());
    window.a={source:"glb",scale:1,yaw:0,offset:[0,0,0],animations:{}};
    await riftViewer.mount(scene,model,a);
  });
  await page.waitForFunction(()=>scene.firstChild?.toDataURL().length>12000);
  const frame=await page.screenshot();
  await page.mouse.move(180,200);
  await page.mouse.down();
  await page.mouse.move(250,200,{steps:6});
  await page.mouse.up();
  await page.waitForTimeout(150);
  assert(!frame.equals(await page.screenshot()),"drag rotates the model");
  const result=await page.evaluate(async()=>{
    const wait=()=>new Promise(done=>setTimeout(done,270));
    // A triangle with one linear translation clip and optional external dependency.
    function glb(external) {
      const floats=new Float32Array([-.5,-1,0,.5,-1,0,0,1,0,0,1,0,0,0,.9,0,0]);
      const json={
        asset:{version:"2.0"},scene:0,scenes:[{nodes:[0]}],nodes:[{mesh:0}],
        meshes:[{primitives:[{attributes:{POSITION:0}}]}],
        animations:[{name:"飞",channels:[{sampler:0,target:{node:0,path:"translation"}}],samplers:[{input:1,output:2}]}],
        buffers:[{byteLength:floats.byteLength,...(external?{uri:"https://example.invalid/a"}:{})}],
        bufferViews:[{buffer:0,byteLength:36},{buffer:0,byteOffset:36,byteLength:8},{buffer:0,byteOffset:44,byteLength:24}],
        accessors:[
          {bufferView:0,type:"VEC3",componentType:5126,count:3,min:[-.5,-1,0],max:[.5,1,0]},
          {bufferView:1,type:"SCALAR",componentType:5126,count:2,min:[0],max:[1]},
          {bufferView:2,type:"VEC3",componentType:5126,count:2}
        ]
      };
      const text=new TextEncoder().encode(JSON.stringify(json));
      const len=(text.length+3)&~3;
      const buf=new Uint8Array(len);
      buf.fill(32);
      buf.set(text);
      return new Blob([new Uint32Array([0x46546c67,2,len+28+floats.byteLength,len,0x4e4f534a]),
        buf,new Uint32Array([floats.byteLength,0x004e4942]),floats]);
    }
    a.animations.attack="飞";
    await riftViewer.mount(scene,glb(false),a);
    await wait();
    const c=scene.firstChild, before=c.toDataURL();
    riftViewer.update({...a,yaw:45,scale:.7,offset:[-.25,0,0]},"idle");
    await wait();
    const edited=c.toDataURL();
    riftViewer.update(a,"attack");
    await wait();
    const action=c.toDataURL();
    await wait();
    const next=c.toDataURL();
    let reject=false;
    try{await riftViewer.mount(scene,glb(true),a)}catch(err){reject=err.message.includes("外部")}
    await Promise.all([riftViewer.mount(scene,model,a),riftViewer.mount(scene,model,a)]);
    const count=scene.childElementCount;
    riftViewer.dispose();
    riftViewer.dispose();
    return [before!==edited,action!==next,reject,count,scene.childElementCount];
  });
  assert.deepEqual(result,[true,true,true,1,0]);
  assert.deepEqual(external,[]);
  assert.deepEqual(errors,[]);
  console.log("GLB: textured model, orbit, transform, animation, external URI refusal and disposal passed");
}

server.listen(0,"127.0.0.1",async()=>{
  let browser;
  try {
    browser=await pw.chromium.launch({headless:true,executablePath:process.env.CHROMIUM_PATH,
      args:["--enable-unsafe-swiftshader","--use-gl=angle","--use-angle=swiftshader"]});
    await test(await browser.newPage({viewport:{width:460,height:600}}));
  }catch(e){console.error(e);process.exitCode=1}
  finally{await browser?.close();server.close()}
});
