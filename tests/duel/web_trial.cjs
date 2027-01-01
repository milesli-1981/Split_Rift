// Integration check for the static release. No game hooks or networking in
// production. Observe the same frames and key events a player's canvas sees.
const assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),http=require("node:http");
const {once}=require("node:events");
const pw=require(process.env.PLAYWRIGHT_MODULE||"playwright");
const base=path.resolve(process.argv[2]||"build/Web");
const target=process.argv[3];
const standalone=base.endsWith(".html");
const types={".html":"text/html;charset=utf-8",".js":"application/javascript",".css":"text/css",
  ".webp":"image/webp",".svg":"image/svg+xml",".mp3":"audio/mpeg",".woff2":"font/woff2"};
const server=http.createServer((req,res)=>{
  const name=new URL(req.url,"http://localhost").pathname;
  const file=path.join(base,name==="/session/"?"index.html":name.slice("/session/".length));
  if(!name.startsWith("/session/") || !file.startsWith(base+path.sep) || !fs.statSync(file,{throwIfNoEntry:false})?.isFile()){
    res.writeHead(404);res.end();return;
  }
  res.writeHead(200,{"content-type":types[path.extname(file)]||"application/octet-stream","content-length":fs.statSync(file).size});
  fs.createReadStream(file).pipe(res);
});
async function play(engine){
  const errors=[],desktop=engine==="chromium";
  const browser=await pw[engine].launch({headless:true,executablePath:desktop?process.env.CHROMIUM_PATH:process.env.WEBKIT_PATH});
  try {
    const page=await browser.newPage({viewport:desktop?{width:1366,height:768}:{width:390,height:844},hasTouch:!desktop,isMobile:!desktop,locale:"zh-CN"});
    page.setDefaultTimeout(24000);
    page.on("pageerror",e=>errors.push(e.message));
    page.on("console",m=>{if(m.type()==="error" || /SCRIPT ERROR|Uncaught/.test(m.text()))errors.push(m.text().slice(0,190));});
    page.on("response",r=>{if (r.status()>=400)errors.push(r.status()+" "+path.basename(r.url()));});
    if(standalone && !desktop) {
      // Ensure the portable page also boots without Safari's stream APIs.
      await page.addInitScript(()=>{
        window.DecompressionStream=undefined;
        WebAssembly.instantiateStreaming=undefined;
        WebAssembly.compileStreaming=undefined;
        Uint8Array.fromBase64=undefined;
      });
    }
    if(standalone){
      // WebKit's simulated offline mode rejects even a file:// navigation.
      // Block HTTP at the context boundary and reject any attempted request.
      if(desktop)await page.context().setOffline(true);
      else await page.context().route(/^https?:/,route=>route.abort("internetdisconnected"));
      page.on("request",q=>{if(/^https?:/.test(q.url()))errors.push("External dependency "+q.url());});
    }
    const url=standalone?require("node:url").pathToFileURL(base).href:"http://127.0.0.1:"+server.address().port+"/session/";
    await page.goto(url,{timeout:60000});
    await page.waitForSelector("#fight:enabled",{timeout:45000}).catch(e=>{throw Error(errors.join(" / ")||e.message);});
    await page.waitForFunction(()=>document.querySelector("#hero").naturalWidth>0 && document.fonts.check("20px Rift"));
    const capture=async label=>{
      if (!process.env.RIFT_WEB_SHOTS) return;
      const name=path.join(process.env.RIFT_WEB_SHOTS,engine+"-"+label+".png");
      await page.screenshot({path:name,scale:"css"});
    };
    await capture("home");
    await page.evaluate(()=>{
      window.events=[];window.waves=[];window.frames=0;
      const show=window.RiftWeb.frame;
      window.RiftWeb.frame=raw=>{
        const [lanes,cues]=JSON.parse(raw);
        window.state=lanes;
        ++window.frames;
        if(window.flowers)for(const q of lanes[1].pieces){
          if(q[1]!=="ex"||!Array.isArray(q[7])||q[7].length!==9||q[7][4])continue;
          const local=lanes[0].pieces.find(r=>r[0]===q[0]&&r[1]==="sent");
          const [age,,x,y,,wing,tail,trace]=q[7];
          flowers.push({age,x:x+800,y,wing,tail:tail.length,trace:trace.length,
                        ox:lanes[0].me.x,oy:lanes[0].me.y,local:local?.[2]??null});
        }
        for(const cue of cues)events.push(cue);
        for (let i=0;i<2;i++){
          const hub=lanes[i].pieces.find(q=>q[1]==="boss"&&q[6][2]===4);
          if(hub && hub[6].length>3)waves.push({lane:i,n:hub[6].length-3,
            hot:hub[6].slice(3).some(r=>r[6]===1),tick:lanes[i].tick});
        }
        show(raw);
      };
    });
    const click=async name=>page.locator(name).click();
    const ready=async()=>page.waitForFunction(()=>window.state?.[0].tick>6&&window.state[0].tick<600);
    const menu=async()=>{
      await click("#pause");await page.waitForSelector("#dialog[open]");
      await click("#commands button:last-child");await page.waitForSelector("#fight:visible");
      await page.evaluate(()=>{window.state=null;events.length=waves.length=0;});
    };
    assert.equal(await page.locator(".pick").count(),6);
    await click("#attack");await ready();
    await page.waitForFunction(()=>waves.some(m=>m.hot));
    let result=await page.evaluate(()=>({n:waves[0].n,lane:waves[0].lane,start:waves[0].tick,hot:waves.find(q=>q.hot).tick,
      fire:events.some(e=>e[0]==="cast"&&e[1]===0),swap:document.querySelector("#fields").classList.contains("swap")}));
    assert.ok(result.n>=4 && result.n<=6 && result.lane===1 && result.fire && result.hot-result.start>=35);
    if (!desktop){
      assert.ok(result.swap && await page.locator("#switchView").isVisible());
      await page.locator("#switchView").tap();
      assert.ok(await page.locator("#fields:not(.swap)").count());
    }
    console.log(engine,"outbound",result);
    await capture("cast");
    await menu();
    await click("#setup");await page.locator("#auto").uncheck();await click("#commands button");
    await click("#defend");await ready();
    await page.waitForFunction(()=>waves.some(m=>m.hot&&m.lane===0));
    await page.waitForFunction(()=>window.state[0].me.hits>0);
    assert.equal(await page.evaluate(()=>events.filter(v=>v[0]==="shoot"&&v[1]===0).length),0);
    if(desktop) await page.keyboard.press("z");
    else await page.locator("#charge").tap();
    await page.waitForFunction(()=>!window.state[0].me.stun);
    if(desktop) await page.keyboard.press("z");
    else await page.locator("#charge").tap();
    await page.waitForFunction(()=>events.some(v=>v[0]==="shoot"&&v[1]===0));
    const anchors=await page.evaluate(()=>state[0].pieces.filter(q=>q[1]==="mirror"||q[1]==="boss").map(q=>q[0]));
    assert.ok(anchors.length>=4 && anchors.length<=6);
    if(desktop) await page.keyboard.press("x");
    else await page.locator("#bomb").tap();
    await page.waitForFunction(()=>events.some(v=>v[0]==="sweep"&&v[1]===0));
    assert.ok(await page.evaluate(()=>!events.some(v=>["shatter","glass_break"].includes(v[0])&&v[1]===0)&&state[0].me.guard>0));
    assert.deepEqual(await page.evaluate(()=>state[0].pieces.filter(q=>q[1]==="mirror"||q[1]==="boss").map(q=>q[0])),anchors);
    await page.waitForFunction(()=>events.filter(v=>v[0]==="volley"&&v[1]===0).length>=2);
    assert.ok(await page.evaluate(n=>waves.every(m=>m.n===n),anchors.length));
    await click("#pause");await page.waitForSelector("#dialog[open]");
    const tick=await page.evaluate(()=>state[0].tick);
    await page.waitForTimeout(290);
    assert.equal(await page.evaluate(()=>state[0].tick),tick);
    await click("#commands button:first-child");
    await page.waitForFunction(t=>state[0].tick>t+1,tick);
    if(desktop){
      // Charge in the quiet gap. The rival's second array arrives shortly
      // after ours. Both boards must agree, including after the first expiry.
      await page.waitForFunction(()=>state[0].tick>=320 && !state[0].me.stun && !state[0].foe.aspect[2]);
      await page.keyboard.down("Space");
      await page.waitForFunction(()=>state[0].me.tier===3);
      await page.keyboard.up("Space");
      await page.waitForFunction(()=>state[0].me.aspect[2]>0 && state[0].foe.aspect[2]>0);
      const clocks=await page.evaluate(()=>state.map(s=>[s.me.aspect,s.foe.aspect,s.pieces.find(q=>q[1]==="boss")[6].slice(0,2)]));
      for (const [side,[me,foe,boss]] of clocks.entries()){
        assert.deepEqual(me,clocks[1-side][1]);
        assert.deepEqual(boss,foe.slice(2));
        assert.ok(me[2]>0 && me[2]<=me[3]);
      }
      assert.ok(clocks[0][0][2]<clocks[0][1][2]);
      await capture("coexist");
      await page.waitForFunction(()=>!state[0].me.aspect[2] && state[0].foe.aspect[2]>0);
      assert.deepEqual(await page.evaluate(()=>state.map(s=>s.pieces.filter(q=>q[1]==="boss").length)),[1,0]);
      console.log(engine,"two independent arrays, first expires alone",clocks[0]);
    }
    await menu();
    console.log(engine,"defense, intact mirrors, next volley, manual tap, bomb, pause OK");
    await click("#practice");await ready();
    const t0=await page.evaluate(()=>[performance.now(),frames,state[0].tick]);
    if(!desktop){
      const c=await page.locator("#charge").boundingBox();
      await page.mouse.move(c.x+c.width/2,c.y+c.height/2);
      await page.mouse.down();
    }else await page.keyboard.down("Space");
    await page.waitForFunction(()=>state[0].me.tier===3);
    const rate=await page.evaluate(([ms,f,t])=>[(frames-f)*1e3/(performance.now()-ms),(state[0].tick-t)*1e3/(performance.now()-ms)],t0);
    console.log(engine,"render / physics",rate);
    if(!desktop)await page.mouse.up();else await page.keyboard.up("Space");
    await page.waitForFunction(()=>state[0].me.bosses===1);
    assert.ok(await page.evaluate(()=>events.filter(v=>v[0]==="tier"&&v[1]===0).length===3));
    await page.waitForFunction(()=>events.some(e=>e[0]==="strike"&&e[1]===0&&e[4]===4));
    const forge=await page.evaluate(()=>({
      embers:events.filter(e=>e[0]==="stoke"&&e[1]===0).length,
      strikes:events.filter(e=>e[0]==="strike"&&e[1]===0).map(e=>e[4]),
      basics:events.filter(e=>e[0]==="shoot"&&e[1]===0).length
    }));
    assert.ok(forge.embers>=8 && forge.basics===0);
    assert.deepEqual(forge.strikes,[3,4]);
    console.log(engine,"held charge, kiln, impact",forge);
    await menu();
    // Release an actual tier-two pair. Read both canvases: the same heads
    // must dip below the pilot, cross the seam and rise before the lock.
    await page.locator(".pick").nth(1).click();
    await click("#practice");await ready();
    // Verify the actual canvas samples different cells, even offline where
    // all images have blob: URLs. A packet alone does not prove it moved.
    await page.evaluate(()=>{
      window.idleCells=new Set();
      const paint=CanvasRenderingContext2D.prototype.drawImage;
      CanvasRenderingContext2D.prototype.drawImage=function(img,...args){
        if(img.naturalWidth===1920 && img.naturalHeight===1280 && args[2]===160)
          idleCells.add(args[0]+","+args[1]);
        return paint.call(this,img,...args);
      };
      window.restorePaint=()=>{CanvasRenderingContext2D.prototype.drawImage=paint;};
    });
    await page.waitForFunction(()=>state[0].me.idle?.[0]>=84 && idleCells.size>=10);
    assert.equal(await page.evaluate(()=>state[0].me.idle[1]),100);
    await capture("bride-idle");
    await page.evaluate(()=>{restorePaint();window.flowers=[];});
    if(!desktop){
      const c=await page.locator("#charge").boundingBox();
      await page.mouse.move(c.x+c.width/2,c.y+c.height/2);
      await page.mouse.down();
    }else await page.keyboard.down("Space");
    await page.waitForFunction(()=>state[0].me.tier===2);
    assert.ok(await page.evaluate(()=>!state[0].me.idle));
    if(!desktop)await page.mouse.up();else await page.keyboard.up("Space");
    await page.waitForFunction(()=>flowers.some(q=>q.x>=700));
    await capture("bride-drift");
    await page.waitForFunction(()=>flowers.some(q=>q.wing===1&&q.x>940));
    const paths=await page.evaluate(()=>{const result=flowers;window.flowers=null;return result;});
    const drops=[];
    for(const wing of [-1,1]){
      const arc=paths.filter(p=>p.wing===wing);
      const first=arc[0],low=Math.max(...arc.map(p=>p.y));
      assert.ok(first.age<=150 && first.y>=first.oy && Math.abs(first.ox-first.x)<170);
      assert.ok(arc.every((p,i)=>p.tail===7 && (p.local===null||Math.abs(p.local-p.x)<=1)
                && (!i || p.x>=arc[i-1].x)));
      assert.ok(arc.some(p=>p.trace>1) && low<=840 && low>arc.at(-1).y+2);
      drops.push(low-first.oy);
    }
    assert.ok(drops[0]>70 && drops[1]>36 && drops[0]>drops[1]+26);
    console.log(engine,"bride tier two, lower arc depth",drops);
    await page.evaluate(()=>{
      window.processionCells=new Set();
      const draw=CanvasRenderingContext2D.prototype.drawImage;
      CanvasRenderingContext2D.prototype.drawImage=function(img,...args){
        if(img.naturalWidth===2464&&img.naturalHeight===2376&&args[2]===352)
          processionCells.add(args[0]+","+args[1]);
        return draw.call(this,img,...args);
      };
      window.restorePaint=()=>{CanvasRenderingContext2D.prototype.drawImage=draw;};
    });
    if(desktop)await page.keyboard.press("x");
    else await page.locator("#bomb").tap();
    await page.waitForFunction(()=>processionCells.size>=7 && state[0].me.guard<1590);
    await capture("sedan");
    await page.evaluate(()=>restorePaint());
    await menu();
    for(const h of [0,1,2,3,5]){
      await page.locator(".pick").nth(h).click();
      await click("#attack");await ready();
      await page.waitForFunction(id=>state[1].pieces.some(q=>q[1]==="boss"&&q[6][2]===id),h);
        if(h===0){
          await page.waitForFunction(()=>state[1].pieces.some(q=>q[1]==="boss" && q[6][2]===0 &&
            q[6].length===8 && q[8]<=175 && q[6].slice(3).every(v=>v[2]>=1 && v[2]<=799 && v[3]>=94 && v[3]<=886)));
          await capture("peak-lock");
          await page.waitForFunction(()=>{
            const blades=state[1].pieces.filter(q=>q[1]==="bolt" && q[6][1]===0 && q[6][3]>=110 && q[6][3]<=440);
            return new Set(blades.map(q=>q[6][2])).size===5;
          });
          await capture("peak-flight");
        }
        if(h===5){
          await page.waitForFunction(()=>state[1].pieces.some(q=>q[1]==="bolt"&&q[6][1]===5&&q[6][3]===1));
          await capture("qin");
          await page.waitForFunction(()=>state[1].pieces.some(q=>q[1]==="bolt"&&q[6][1]===5&&q[6][3]===-1));
          await capture("dizi");
          await page.waitForFunction(()=>state[1].pieces.some(q=>q[1]==="bolt"&&q[6][1]===5&&q[6][3]===0&&q[6][2]>130));
          await capture("ripple");
          const bar=await page.evaluate(()=>events.filter(e=>e[0]==="volley"&&e[1]===1&&e[4]===5).map(e=>e.slice(5)));
          assert.deepEqual(bar.slice(0,3),[[0,0],[1,1],[2,2]]);
        }
      await menu();
    }
    console.log(engine,"real 3-tier release and all six manifestations OK");
    await click("#setup");await page.locator("#auto").check();await page.selectOption("#foe","4");await click("#commands button");
    if(desktop){
      await click("#pair");await ready();
      await page.keyboard.down("l");await page.keyboard.down("a");
      await page.waitForFunction(()=>state[0].me.x<346&&state[1].me.x>454);
      await page.keyboard.up("a");await page.keyboard.up("l");await menu();
    }
    await click("#fight");await ready();
    await page.waitForFunction(()=>state[0].tick>150&&events.some(v=>v[0]==="shoot"&&v[1]===1));
    if(!desktop){
      await page.setViewportSize({width:844,height:390});
      const box=await page.locator(".lane.mine").boundingBox();
      const right=await page.locator(".lane.rival").boundingBox();
      assert.ok(Math.abs(box.width-right.width)<2 && right.x>=box.x+box.width-1);
    }
    console.log(engine,await page.evaluate(()=>({frames,score:state[0].me.score,foe:state[1].me.id,events:events.length})));
    // Continue the real match to its natural end. The active side must
    // always be the player, even on a loss or a mirror match.
    await page.waitForSelector("#dialog.ending[open]",{timeout:154000});
    const closing=async()=>{
      await page.waitForFunction(()=>document.querySelector(".last-scene img")?.naturalWidth===2016
        && !document.querySelector(".last-scene canvas"));
      const size=await page.locator("#paper").boundingBox();
      const end=await page.locator("#commands").boundingBox();
      assert.ok(Math.abs(size.x*2+size.width-page.viewportSize().width)<3);
      assert.ok(end.y+end.height<=size.y+size.height+1);
    };
    if(await page.evaluate(()=>state[0].winner!==2)){
      if(!desktop)await page.setViewportSize({width:390,height:844});
      await closing();
      const entries=page.locator(".portrait-choice");
      assert.equal(await entries.first().getAttribute("aria-pressed"),"true");
      const result=await page.locator(".last-scene figcaption").textContent();
      await capture("result");
      if(desktop)await page.keyboard.press("ArrowRight");else await entries.last().tap();
      await closing();
      assert.equal(await entries.last().getAttribute("aria-pressed"),"true");
      assert.notEqual(result,await page.locator(".last-scene figcaption").textContent());
      await capture("result-other");
    }
    await click("#commands button:first-child");await ready();
    await menu();
    console.log(engine,"ending art, seat selection, rematch OK");
    assert.deepEqual(errors,[]);
  }finally{await browser.close();}
}
(async()=>{
  assert.ok(fs.existsSync(standalone?base:path.join(base,"duel.pck")));
  if(!standalone){server.listen(0,"127.0.0.1");await once(server,"listening");}
  try{for (const engine of (target?[target]:["chromium","webkit"]))await play(engine);}
  finally{if(server.listening)server.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
