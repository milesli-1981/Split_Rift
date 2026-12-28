// Optional integration test. Run from the project root with Playwright installed.
// GODOT, PLAYWRIGHT_MODULE and CHROMIUM_PATH may override locally installed tools.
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
    browser = await pw[engine].launch({headless:true,executablePath:engine === "chromium" ? process.env.CHROMIUM_PATH : undefined});
    const context = await browser.newContext({viewport:engine === "chromium" ? {width:360,height:740} : {width:390,height:844},
      isMobile:true,hasTouch:true,deviceScaleFactor:2,locale:"zh-CN"});
    page = await context.newPage();
    page.setDefaultTimeout(8000);
    page.on("pageerror",e=>errors.push(String(e)));
    page.on("console",m=>{
      if(m.type()==="error") errors.push(m.text()+" "+(state?.phase||"join")+" @ "+state?.tick);
    });
    page.on("websocket",ws=>{
      ws.on("framereceived",f=>{
        const d = JSON.parse(f.payload);
        if(d.op==="state") {
          if (d.phase==="pause" && state?.phase!=="pause") console.log(engine,"paused",d.tick,d.reason);
          prior = state;
          state = d;
          peakBytes = Math.max(peakBytes,Buffer.byteLength(f.payload));
        }
      });
      ws.on("framesent",f=>{ if(JSON.parse(f.payload).op==="input") inputCount++; });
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
      lane.data.pieces=[[5,"ex",300,115,25,60,[0,90]]];
      lane.paint(lane.time);
      return {visible,labels};
    });
    assert.deepEqual(messages,{visible:true,labels:["危"]});
    const hero = engine === "chromium" ? 1 : 0;
    await page.locator("#heroes button").nth(hero).tap();
    await until(()=>state?.hero===hero,"selection");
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
    await page.tap("#pause");
    await until(()=>state.phase==="pause","pause");
    await wait(400);
    assert.equal(prior.tick,state.tick);
    await until(()=>state.phase==="battle","resume");
    if (engine==="webkit") {
      const frozen = state.tick;
      await page.reload();
      await until(()=>state.phase==="pause","reload rejoined paused game");
      await until(()=>state.phase==="battle" && state.tick>frozen,"continue original match");
      assert.equal(state.me.casts,1);
    }
    const small = {width:320,height:568};
    await page.setViewportSize(small);
    await wait(150);
    await shot("small");
    for (const id of ["#base","#hold","#stop","#bomb"]) {
      const r = await page.locator(id).boundingBox();
      assert.ok(r.y >= 0 && r.y + r.height <= small.height+1 && r.x >= -1 && r.x + r.width <= small.width+1, id+" visible");
    }
    await page.setViewportSize({width:414,height:820});
    await until(()=>state.phase==="result","natural end of game",139000);
    await shot("result");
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
