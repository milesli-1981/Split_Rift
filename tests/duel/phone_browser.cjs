// Optional integration test. Run from the project root with Playwright installed.
// GODOT, PLAYWRIGHT_MODULE, CHROMIUM_PATH and WEBKIT_PATH can select local test tools.
const { spawn } = require("node:child_process");
const { once } = require("node:events");
const fs = require("node:fs");
const path = require("node:path");
const assert = require("node:assert/strict");
const pw = require(process.env.PLAYWRIGHT_MODULE || "playwright");
const wait = ms => new Promise(resolve => setTimeout(resolve,ms));
const capture = process.argv.includes("--capture");
const packaged = process.argv.includes("--packaged");
const output = ".rift-work";
fs.mkdirSync(output,{ recursive:true });
const godot = path.resolve(process.env.GODOT || (packaged ? "build/SplitRift-LAN.exe" : ".rift-work/godot_console.exe"));

async function until(test,label,ms=9000) {
  const deadline = Date.now()+ms;
  while (!test()) {
    if (Date.now()>deadline) throw new Error(label);
    await wait(25);
  }
}

async function play(engine) {
  let log = "";
  const logfile = path.resolve(output,"browser-"+engine+"-"+process.pid+"-"+Date.now()+".log");
  const ticket = logfile+".local";
  const script = "tests/duel/phone_browser.gd";
  const args = ["--log-file",logfile,"--audio-driver","Dummy",
    "--script",packaged ? path.resolve(script) : "res://"+script,"--","--test","--lan-local"];
  if (!packaged) args.unshift("--path",".");
  else args.push("--ticket="+ticket);
  if (capture) args.push("--capture");
  else args.unshift("--headless");
  const host = spawn(godot,args,{windowsHide:true,cwd:packaged ? path.dirname(godot) : process.cwd()});
  host.on("error",err=>console.error(err.message));
  for (const pipe of [host.stdout,host.stderr]) pipe.on("data",chunk=>{log += chunk.toString()});
  const exit = once(host,"exit");
  let browser, page, state, prior, inputCount=0, peakBytes=0;
  let connection=0, rejoined=null;
  const errors = [];
  try {
    await until(()=>{
      if (packaged && fs.existsSync(ticket)) log = fs.readFileSync(ticket,"utf8");
      else if (packaged && fs.existsSync(logfile)) log = fs.readFileSync(logfile,"utf8");
      return log.includes("LOCAL_TEST ") || host.exitCode !== null;
    }, "host startup",35000);
    const invite = log.match(/http:\/\/127\.0\.0\.1:\d+\/#\d{6}/)?.[0];
    assert.ok(invite,log.slice(-1300));
    const url = invite.split("#")[0];
    const code = invite.split("#")[1];
    const start = await fetch(url);
    assert.ok(start.ok && (await start.text()).includes("手机对战"));
    assert.equal((await fetch(url+"project.godot")).status,404);
    const charm=await fetch(url+"charm.png");
    assert.equal(charm.status,200);
    assert.ok(charm.headers.get("Content-Type").startsWith("image/png"));
    browser = await pw[engine].launch({headless:true,executablePath:engine === "chromium" ? process.env.CHROMIUM_PATH : process.env.WEBKIT_PATH});
    const context = await browser.newContext({viewport:engine === "chromium" ? {width:360,height:740} : {width:390,height:844},
      isMobile:true,hasTouch:true,deviceScaleFactor:2,locale:"zh-CN"});
    page = await context.newPage();
    page.setDefaultTimeout(8000);
    page.on("pageerror",e=>errors.push(String(e)));
    page.on("console",m=>{
      if(m.type()==="error") errors.push(m.text()+" "+(state?.phase||"join")+" @ "+state?.tick);
    });
    page.on("websocket",ws=>{
      const link=++connection;
      ws.on("framereceived",f=>{
        const d = JSON.parse(f.payload);
        if(d.op==="state") {
          if (d.phase==="pause" && state?.phase!=="pause") console.log(engine,"paused",d.tick,d.reason);
          if(d.phase==="pause" && d.reason==="手机已重连")rejoined={link,tick:d.tick,casts:d.me.casts};
          prior = state;
          state = d;
          peakBytes = Math.max(peakBytes,Buffer.byteLength(f.payload));
        }
      });
      ws.on("framesent",f=>{
        const sent = JSON.parse(f.payload);
        if(sent.op==="input") {
          if ("stop" in sent) errors.push("obsolete input flag");
          inputCount++;
        }
      });
    });
    const shot = async name=>{
      if (!process.argv.includes("--shots")) return;
      await page.screenshot({path:output+"/lan-"+engine+"-"+name+".png",scale:"css",caret:"initial"});
    };
    if(engine === "chromium") {
      await page.goto(url);
      await shot("pin");
      await page.fill("#pin",code==="100000" ? "000000" : "100000");
      await page.tap("#join button");
      await page.getByText("房间码不正确",{exact:false}).waitFor();
      await page.fill("#pin",code);
      await page.tap("#join button");
    } else await page.goto(invite);
    await page.locator("#lobby").waitFor();
    await page.locator("#heroes img").nth(5).waitFor();
    await page.waitForFunction(()=>[...document.images].every(i=>i.complete && i.naturalWidth));
    // Exercise the served canvas renderer, including the part of the flight
    // where the old client substituted a countdown and a downward arrow.
    const messages = await page.evaluate(async () => {
      const {Lane} = await import("./board.js");
      const sheet = document.createElement("canvas");
      sheet.width=800; sheet.height=900;
      const lane = new Lane(sheet), labels=[];
      lane.roster={palette:["#80ddec"]};
      lane.c.fillText = text => labels.push(String(text));
      lane.time=performance.now();
      lane.data={tick:48,me:{id:0,x:400,y:770},pieces:[
        [1,"orb",100,350,27,60,[0,0,0]],
        [2,"return",300,350,32,0,[1,1,90]],
        [3,"return",500,350,37,0,[2,0,90]],
        [4,"return",700,350,42,0,[3,1,90]]
      ]};
      lane.paint(lane.time);
      const visible=lane.data.pieces.every(q => lane.c.getImageData(q[2],q[3],1,1).data[0]>185);
      lane.data.pieces=[[5,"ex",300,746,25,17,[0,-90]]];
      lane.paint(lane.time);
      const crop=(x,y,w,h)=>lane.c.getImageData(x,y,w,h).data;
      const diff=(a,b)=>a.reduce((n,v,i)=>n+Number(Math.abs(v-b[i])>17),0);
      const slit=crop(216,728,168,36);
      lane.data.pieces=[];
      lane.paint(lane.time);
      if (diff(slit,crop(216,728,168,36))<480) return {missing:"upward gate"};
      const corridor=crop(271,400,58,225);
      lane.data.pieces=[[5,"ex",300,746,30,0,[0,-90,[300,681],[300,307]]]];
      lane.paint(lane.time);
      const stroke=diff(corridor,crop(271,400,58,225));
      if (stroke<100 || stroke>2400) return {stroke};
      const atlas=new Image();atlas.src="/leigong.png";await atlas.decode();
      if (atlas.naturalWidth!==1120 || atlas.naturalHeight!==896) return {missing:"drum poses"};
      const pose=(frame,style=2,marks=[])=>{
        lane.data.pieces=[[7,"boss",397,169,53,0,[14,16,style,...marks],frame]];
        lane.paint(lane.time);
        return crop(241,79,312,190);
      };
      const rest=pose(0),lift=pose(9),impact=pose(15);
      if (diff(rest,lift)<4000 || diff(lift,impact)<7000) return {missing:"hammer strike"};
      const lantern=new Image();lantern.src="/mourning.png";await lantern.decode();
      if(lantern.naturalWidth!==1920 || lantern.naturalHeight!==1920) return {missing:"wedding lantern"};
      const stamp=pose(8,1),veil=pose(12,1),palm=pose(14,1);
      if(Math.min(diff(stamp,veil),diff(veil,palm))<6000) return {missing:"seal, veil and hand"};
      pose(12,1);
      const pathBlank=crop(335,263,140,110);
      pose(12,1,[[397,169,429,323,411,422,429]]);
      const pathInk=diff(pathBlank,crop(335,263,140,110));
      if(pathInk<180 || pathInk>2000) return {missing:"locked silk path",pathInk};
      const metal=new Image();metal.src="/forge.png";await metal.decode();
      if(metal.naturalWidth!==1024 || metal.naturalHeight!==512) return {missing:"bronze tools"};
      const foundry=(...pieces)=>{
        lane.data.pieces=pieces;
        lane.paint(lane.time);
        return crop(265,267,270,254);
      };
      const none=foundry();
      const cold=foundry([41,"relic",400,414,73,0,[3,2,550,0,4100]]);
      const hot=foundry([41,"relic",400,414,73,0,[3,2,550,132,4100]]);
      const swing=foundry([42,"relic",400,414,42,0,[1,0,125,0,720]]);
      const strike=foundry([42,"relic",400,414,67,0,[2,1,222,0,380]]);
      const hub=(...rays)=>[43,"boss",400,414,46,0,[0,0,4,...rays],1650,1300,80,0,0];
      const shard=[53,"mirror",400,414,31,0,[0,0,4],1650,600,410,3,0];
      const masterFace=foundry(hub());
      const satellite=foundry(shard);
      const sightline=foundry(hub([400,414,498,657,-312,0,0,43]));
      const volley=foundry(hub([400,414,498,657,136,1000,1,100]));
      if(diff(masterFace,satellite)<6500 || diff(satellite,none)<3400 || diff(sightline,volley)<1800) return {missing:"mirrors"};
      const tooling=[diff(none,cold),diff(cold,hot),diff(none,swing),
                     diff(swing,strike),diff(none,masterFace),diff(masterFace,volley)];
      if(tooling.some((n,i)=>n<[5800,780,1100,3700,7600,2900][i])) return {tooling};
      const shot=(beat,hot)=>foundry([44,"shot",400,414,13,0,[-90,4,beat,hot]]);
      const light=shot(0,0),heavy=shot(2,0),tempered=shot(2,1);
      if(diff(light,heavy)<900 || diff(heavy,tempered)<1100) return {missing:"forge cadence / temper"};
      const fox=new Image();fox.src="/moon_fox.png";await fox.decode();
      if(fox.naturalWidth!==1792 || fox.naturalHeight!==1792) return {missing:"fox poses"};
      // Count pixels in a real pose in addition to checking the new layout.
      // Verify the moonlit body, the translucent tails and the bright moon.
      const panel=document.createElement("canvas");
      panel.width=panel.height=224;
      const mask=panel.getContext("2d");
      mask.drawImage(fox,0,0);
      const rgba=mask.getImageData(0,0,224,224).data;
      let silver=0,mist=0,lunar=0;
      for(let j=0;j<rgba.length;j+=4){
        const x=(j/4)%224,y=Math.floor(j/896),a=rgba[j+3];
        if(a>210 && rgba[j+2]>165 && rgba[j+2]>rgba[j])silver++;
        if(a>28 && a<190)mist++;
        if(x>131 && x<169 && y>57 && y<99 && a>196 && rgba[j]>195 && rgba[j+1]>190)lunar++;
      }
      if(silver<700 || mist<4500 || lunar<38) return {missing:"white fox and crescent",silver,mist,lunar};
      const watching=pose(0,3),ready=pose(9,3),leap=pose(15,3);
      if(diff(watching,ready)<4000 || diff(ready,leap)<7000) return {missing:"fox pounce"};
      const sweep=pose(35,3),plunge=pose(55,3);
      if(Math.min(diff(leap,sweep),diff(leap,plunge),diff(sweep,plunge))<3500)
        return {missing:"three distinct moon fox gestures"};
      const strikes=[[120,659,92,90],[320,393,92,90],[522,666,92,90],[700,412,92,90]];
      const spots=()=>strikes.map(([x,y,r])=>crop(x-r-3,y-r-3,2*r+6,2*r+6));
      pose(10);
      const ground=spots();
      pose(10,2,strikes);
      const warnings=spots().map((pixels,i)=>diff(ground[i],pixels));
      if(warnings.some(n=>n<1800)) return {missing:"four warning seals",warnings};
      lane.data.pieces=strikes.map(([x,y,r],i)=>[11+i,"thunderfall",x,y,r-12,0,[37,r]]);
      lane.paint(lane.time);
      const flashes=spots().map((pixels,i)=>diff(ground[i],pixels));
      if(flashes.some(n=>n<1800)) return {missing:"four bolts",flashes};
      lane.data.pieces=[];
      lane.data.me={id:1,x:400,y:561};
      lane.paint(lane.time);
      const wicks=[[-57,-23,100,0],[57,-23,100,0],[-6,-63,123,0]];
      const sampleFlames=()=>wicks.map(([x,y])=>crop(386+x,545+y,28,32));
      const bare=sampleFlames();
      lane.data.me.wicks=wicks;
      lane.paint(lane.time);
      const counts=sampleFlames().map((v,i)=>diff(v,bare[i]));
      if (counts.some(n=>n<350)) return {missing:"cold flames",counts};
      // Both wings open on the sender's side. An incoming pair should
      // retain its open corollas even with no top-entry warning.
      const swatch=(kind,phase,px,py)=>{
        lane.data.pieces=[[6,kind,px,py,34,0,kind==="sent"?[]:[1,90],phase]];
        lane.paint(lane.time);
        let petals=0;
        const pixels=lane.c.getImageData(px-72,py-64,144,128).data;
        for(let i=0;i<pixels.length;i+=4){
          if (pixels[i]>156 && pixels[i+1]<103 && pixels[i+2]<113) petals++;
        }
        return petals;
      };
      const bud=swatch("sent",[116,14,455,385,1,-1,[[25,15],[32,38]],[],0],455,385);
      const flower=swatch("sent",[501,399,455,385,1,-1,[[25,15],[32,38]],[],0],455,385);
      const incoming=swatch("ex",[966,827,355,260,1,1,[[-85,35],[-155,48]],[[465,260],[550,310]],66],355,260);
      const normal=swatch("ex",[1183,353,355,260,0],355,260);
      // The second charge keeps its arcing cord with no converted-fire bit.
      // A custom one-flower loadout has wing zero and must follow it too.
      lane.data.pieces=[];
      lane.paint(lane.time);
      const leftCord=crop(200,289,60,33), rightArc=crop(478,254,73,66);
      for (const wing of [-1,0,1]) {
        const head=swatch("ex",[416,516,355,260,0,wing,[[-85,35],[-155,48]],[[465,260],[550,310]],88],355,260);
        const cord=diff(leftCord,crop(200,289,60,33)), line=diff(rightArc,crop(478,254,73,66));
        if(head<800 || cord<120 || line<90) return {missing:"cast flower",wing,head,cord,line};
      }
      const image=new Image();image.src="/paper.png";await image.decode();
      const guide=new Image();guide.src="/attendant.png";await guide.decode();
      lane.data.pieces=[];
      lane.data.tick=53;
      lane.data.me={id:1,x:400,y:570,guide:[-92,-26,11,1,0,100,63]};
      lane.paint(lane.time);
      const spiritSample=()=>lane.c.getImageData(270,505,73,73).data;
      const carrying=spiritSample();
      delete lane.data.me.guide;
      lane.paint(lane.time);
      const empty=spiritSample();
      let spirit=0;
      for(let i=0;i<empty.length;i+=4) if(Math.abs(carrying[i+1]-empty[i+1])>30) spirit++;
      if(guide.naturalWidth!==512 || guide.naturalHeight!==512 || spirit<75 || spirit>1500) return {spirit};
      // Sample a real handoff, then a dodge. The stack spreads above the
      // release point and keeps descending there instead of following her.
      const paperAt=(age,x)=>{
        lane.data.tick=54+age;
        lane.data.me={id:1,x,y:570,guide:[-92,-26,13,1,0,100,63],paper:[[400,570,age,2,-78,-43]]};
        const sample=()=>lane.c.getImageData(100,310,700,440).data;
        lane.paint(lane.time);
        const open=sample();
        delete lane.data.me.paper;
        lane.paint(lane.time);
        const closed=sample();
        let pixels=0,y=0,left=800,right=0,stuck=0;
        for(let i=0;i<open.length;i+=4) if(Math.abs(open[i]-closed[i])>30){
          const px=(i/4)%700+100;
          pixels++; y+=Math.floor(i/2800)+310;
          left=Math.min(left,px);right=Math.max(right,px);
          if(px>630) stuck++;
        }
        return {pixels,width:right-left,y:y/Math.max(1,pixels),stuck};
      };
      const stack=paperAt(8,400), high=paperAt(35,400), drifting=paperAt(72,709);
      const paper=image.naturalWidth===4*image.naturalHeight && stack.pixels>8 &&
        high.width>stack.width+94 && high.pixels>72 && high.pixels<1850 &&
        drifting.pixels>42 && drifting.stuck===0 && drifting.y>high.y+25;
      if(!paper) return {paper,stack,high,drifting};
      // A valid packet alone is not enough. Check the actual lane pixels
      // at each new hint, with the same actor pose and clock on both passes.
      lane.roster.palette=Array(6).fill("#80ddec");
      const plans=[
        [{plan:[[392,640],[245,640],[535,640]]},245,552],
        [{silk:[[200,303,400,701]]},300,502],
        [{plan:[[130,630],[200,490],[280,300],[400,265],[540,355]]},280,300],
        [{hunt:[485,262]},485,218],
        [{plan:[[400,545],[400,381]],forge:[0,3]},327,570],
        [{beat:[2,39,true]},450,752],
      ];
      for(const [id,[extra,x,y]] of plans.entries()){
        const crop=()=>lane.c.getImageData(x-24,y-24,48,48).data;
        lane.data.me={id,x:400,y:702};
        lane.paint(lane.time);
        const before=crop();
        Object.assign(lane.data.me,extra);
        lane.paint(lane.time);
        const after=crop();
        let changed=0;
        for(let k=0;k<before.length;k++) if(Math.abs(before[k]-after[k])>15) changed++;
        if(changed<30) return {missingHint:id,changed};
      }
      return {visible,labels,bloom:bud>200 && flower>bud*1.15 && incoming>800 && normal>800,paper};
    });
    assert.deepEqual(messages,{visible:true,labels:[],bloom:true,paper:true});
    const hero = engine === "chromium" ? 1 : 0;
    await page.locator("#heroes button").nth(hero).tap();
    await until(()=>state?.hero===hero,"selection");
    assert.match(await page.locator("#desc").innerText(),hero===1?/木棺.*冥灯/:/贯穿.*剑冢/);
    await shot("lobby");
    await page.tap("#ready");
    await until(()=>state?.phase==="battle" && state.tick>5,"host started duel",16000);
    const center = async id => {
      const r = await page.locator(id).boundingBox();
      return {x:r.x+r.width/2,y:r.y+r.height/2};
    };
    const hold = await center("#hold"), stick = await center("#base");
    stick.x -= 26;
    if (engine === "chromium") {
      const session = await context.newCDPSession(page);
      const gesture = (type,points)=>session.send("Input.dispatchTouchEvent",{type,touchPoints:points});
      await gesture("touchStart",[{...stick,id:1}]);
      await gesture("touchStart",[{...stick,id:1},{...hold,id:2}]);
      await until(()=>state.me.x<360 && state.me.charge>9,"real two-finger input");
      await gesture("touchEnd",[]);
      await until(()=>state.me.charge===0,"both released");
    } else {
      await page.mouse.move(stick.x,stick.y);
      await page.mouse.down();
      await until(()=>state.me.x<365,"move");
      await page.mouse.up();
    }
    await page.mouse.move(hold.x,hold.y);
    await page.mouse.down();
    await until(()=>state.me.tier===1,"charged");
    if (hero===0) {
      assert.ok(state.me.blades[0]>=1000 && state.me.blades[1]===0);
      const stamp=state.me.blades[0];
      await until(()=>state.me.blades?.[0]>stamp+65,"orbit moves while held");
    } else assert.equal(state.me.blades,undefined);
    // A screenshot can block the input driver while the game keeps playing.
    const charging = shot("charge");
    await page.mouse.up();
    await until(()=>state.me.casts>0,"release");
    await until(()=>!state.me.blades,"blades handed to projectiles");
    await charging;
    await until(()=>state.phase==="battle" && state.tick>160 && state.pieces.length>2,"mobile pieces");
    await shot("play");
    await until(()=>state.phase==="battle","resume before bomb");
    await page.tap("#bomb");
    await until(()=>state.me.bombs===1 && state.me.guard>0,"one bomb");
    await until(()=>state.me.aspect?.[2]>0 && state.foe.aspect?.[2]>0,"both host timers");
    // A real sword pass can already have completed both marks before
    // the scripted casts. The earlier timer can belong to either side.
    console.log(engine,"host clocks",state.tick,state.me.aspect,state.foe.aspect);
    assert.ok(state.me.aspect[2]<=state.me.aspect[3] && state.foe.aspect[2]<=state.foe.aspect[3]);
    assert.deepEqual(state.pieces.find(q=>q[1]==="boss")[6].slice(0,2),state.foe.aspect.slice(2));
    await page.getByText(/灵力.*法相.*秒/).waitFor();
    await shot("two");
    await page.tap("#pause");
    await until(()=>state.phase==="pause","pause");
    const frozenTimes=[state.tick,state.me.aspect[2],state.foe.aspect[2]];
    await wait(400);
    assert.equal(prior.tick,state.tick);
    assert.deepEqual([state.tick,state.me.aspect[2],state.foe.aspect[2]],frozenTimes);
    await until(()=>state.phase==="battle","resume");
    if (engine==="webkit") {
      // A slow reload can finish after the host's brief, deliberate
      // reconnect pause. Require its actual packet from the *new* socket.
      const frozen = state.tick, oldLink=connection;
      await page.reload({waitUntil:"commit"});
      await until(()=>rejoined?.link>oldLink,"reload rejoined paused game");
      assert.ok(rejoined.tick>=frozen && rejoined.casts===1,"same duel at rejoin");
      await until(()=>state.phase==="battle" && state.tick>rejoined.tick,"continue original match");
      assert.equal(state.me.casts,1);
    }
    const lost=(state.tick-frozenTimes[0])*1000/60;
    assert.ok(Math.abs(state.me.aspect[2]+lost-frozenTimes[1])<2);
    assert.ok(Math.abs(state.foe.aspect[2]+lost-frozenTimes[2])<2);
    const small = {width:320,height:568};
    await page.setViewportSize(small);
    await wait(150);
    await shot("small");
    assert.equal(await page.locator("#actions button").count(),2);
    for (const id of ["#base","#hold","#bomb"]) {
      const r = await page.locator(id).boundingBox();
      assert.ok(r.y >= 0 && r.y + r.height <= small.height+1 && r.x >= -1 && r.x + r.width <= small.width+1, id+" visible");
    }
    await page.setViewportSize({width:414,height:820});
    await until(()=>state.phase==="result","natural end of game",139000);
    if(state.winner<2){
      const painted=()=>page.waitForFunction(()=>document.querySelector(".last-scene img")?.naturalWidth===2016
        && !document.querySelector(".last-scene canvas"));
      await painted();
      const seats=page.locator("#result .portrait-choice");
      assert.equal(await seats.first().getAttribute("aria-pressed"),"true");
      assert.equal(await page.locator("#verdict").textContent(),state.winner===1?"胜":state.end==="time"?"惜败":"惨败");
      await shot("result");
      await seats.last().tap();
      await painted();
      assert.equal(await page.locator("#verdict").textContent(),state.winner===0?"胜":state.end==="time"?"惜败":"惨败");
      await shot("opponent-end");
    }else await shot("result");
    assert.ok([0,1,2].includes(state.winner));
    assert.deepEqual(errors,[]);
    assert.ok(inputCount>60);
    console.log(engine,browser.version(),{tick:state.tick,win:state.winner,casts:state.me.casts,inputs:inputCount,peakBytes});
    await page.tap("#exit");
    await until(()=>host.exitCode!==null,"shutdown",16000);
    await exit;
    assert.equal(host.exitCode,0);
    if (packaged) log = fs.readFileSync(logfile,"utf8");
    assert.doesNotMatch(log,/SCRIPT ERROR|ERROR:|leaked at exit/);
  } catch(error) {
    console.error("browser",engine,"phase",state?.phase,"tick",state?.tick,errors.slice(0,4),log.slice(-1100));
    if (page) await page.screenshot({path:output+"/lan-"+engine+"-failure.png",scale:"css"}).catch(()=>{});
    throw error;
  } finally {
    if (browser) await browser.close();
    if (host.exitCode===null) host.kill();
  }
}

(async()=>{
  const target = process.argv.find(a=>["chromium","webkit"].includes(a));
  for (const engine of target ? [target] : ["chromium","webkit"]) await play(engine);
})().catch(e=>{console.error(e);process.exitCode=1;});
