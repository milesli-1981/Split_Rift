// Exercises the portable rehearsal on desktop and portrait touch layouts.
// Usage: node tests/duel/qin_scroll.cjs build/QinDuet/琴笛入境.html [capture-directory]
const assert=require("node:assert/strict");
const path=require("node:path");
const {pathToFileURL}=require("node:url");
const pw=require(process.env.PLAYWRIGHT_MODULE || "playwright");
const link=pathToFileURL(path.resolve(process.argv[2]||"build/QinDuet/琴笛入境.html")).href;
const folder=process.argv[3];
async function run(engine){
  const phone=engine==="webkit",errors=[];
  const browser=await pw[engine].launch({headless:true,executablePath:phone?process.env.WEBKIT_PATH:process.env.CHROMIUM_PATH});
  try{
    const page=await browser.newPage({viewport:phone?{width:390,height:844}:{width:1366,height:768},
      isMobile:phone,hasTouch:phone,locale:"zh-CN"});
    page.setDefaultTimeout(40000);
    page.on("pageerror",e=>errors.push(e.message.slice(0,150)));
    page.on("console",m=>{if(m.type()==="error" || /SCRIPT ERROR|Uncaught/.test(m.text()))errors.push(m.text().slice(0,160));});
    page.on("request",r=>{if(/^https?:/.test(r.url()))errors.push("remote "+r.url().slice(0,80));});
    if(phone)await page.context().route(/^https?:/,route=>route.abort("internetdisconnected"));
    else await page.context().setOffline(true);
    await page.goto(link,{timeout:70000});
    await page.waitForSelector("#attack:enabled",{timeout:60000});
    const practice=page.locator("#practice");
    assert.equal(await practice.innerText(),"试穿弦");
    await page.evaluate(()=>{
      const deliver=window.RiftWeb.frame;
      const data=window.crossTest={states:[],events:[],width:0,side:0,score:0,tick:0,shots:[],strikes:[],silent:false,armour:false,used:[],tickOfFirstKill:-1};
      window.RiftWeb.frame=raw=>{
        const [[lane],events]=JSON.parse(raw);
        window.lastMe=lane.me;
        data.tick=lane.tick;data.score=lane.me.kills;
        const strings=lane.me.strings||[];
        if(data.score && data.tickOfFirstKill<0)data.tickOfFirstKill=lane.tick;
        if(lane.tick>88 && lane.tick<113 && strings.length===2 && strings.every(s=>s[7]===3&&s[8]) && !data.shots.length && !data.score)data.silent=true;
        if(data.score===1 && lane.pieces.some(q=>q[1]==="foe"&&q[2]===540&&q[6][1]===false&&q[6][2]===1))data.armour=true;
        for(const s of strings)if(s[4]===0 && s[3]>=0 && !data.used.includes(s[7]))data.used.push(s[7]);
        for(const [name,,x,y,key] of events){
          if(name==="resonate" && key)data.events.push(key);
          if(name==="shoot")data.shots.push([key,lane.tick]);
          if(name==="resonate")data.strikes.push([key,lane.tick]);
        }
        for(const [,name,,,r,,wave] of lane.pieces){
          if(name==="shot" && !data.states.length)data.states.push(0);
          if(name!=="sound" || wave[0]!==0)continue;
          if(!data.states.includes(wave[2]))data.states.push(wave[2]);
          if(wave[2]===1)data.width=Math.max(r,data.width);
          if(wave[2]===3)data.side=Math.max(data.side,wave[5]);
        }
        return deliver(raw);
      };
    });
    if(phone)await practice.tap();else await practice.click();
    await page.waitForFunction(()=>window.crossTest.tick>=234);
    const crossed=await page.evaluate(()=>window.crossTest);
    console.log(engine,"piercing strings",JSON.stringify(crossed));
    assert.deepEqual(crossed.states,[0,1,3]);
    assert.deepEqual(crossed.events,[1,2,1,2,1,3]);
    assert.ok(crossed.silent && crossed.armour);
    assert.deepEqual(crossed.used,[2,1,0]);
    assert.equal(crossed.tickOfFirstKill,crossed.strikes[0][1]);
    assert.equal(crossed.shots.length,3);
    assert(crossed.strikes.length===6 && crossed.strikes[0][1]>crossed.shots[0][1]);
    assert(crossed.width>=160 && crossed.width<=164 && crossed.side>=72 && crossed.score===5);
    // Real input after the guided run. One beat must not be confused
    // with a charge tap, even on a touch layout or a slower render frame.
    let button=null;
    if(phone){
      button=await page.locator("#charge").boundingBox();
      await page.mouse.move(button.x+button.width/2,button.y+button.height/2);
      await page.mouse.down();
    }else await page.keyboard.down("KeyZ");
    await page.waitForFunction(()=>window.lastMe.stringSet && window.lastMe.focus);
    if(phone)await page.mouse.up();else await page.keyboard.up("KeyZ");
    await page.waitForFunction(()=>!window.lastMe.focus && window.lastMe.strings?.length===1);
    const stamp=await page.evaluate(()=>crossTest.tick);
    await page.waitForFunction(t=>crossTest.tick>t+22,stamp);
    assert.deepEqual(await page.evaluate(()=>[crossTest.shots.length,lastMe.strings[0][7],lastMe.strings[0][8]]),[3,3,1]);
    if(phone)await page.locator("#fire").tap();else await page.keyboard.press("KeyC");
    await page.waitForFunction(()=>crossTest.shots.length>=4 && lastMe.strings?.[0]?.[7]===2);
    assert.equal(await page.evaluate(()=>crossTest.events.at(-1)),1);
    console.log(engine,"manual single-string pluck passed");
    await page.reload({timeout:60000});
    await page.waitForSelector("#attack:enabled",{timeout:60000});
    const attack=page.locator("#attack");
    assert.equal(await attack.innerText(),"琴笛合奏");
    assert.equal(await page.locator(".pick[aria-pressed=true]").innerText(),"老琴师");
    if(folder)await page.screenshot({path:path.join(folder,engine+"-qin-home.png"),scale:"css"});
    await page.evaluate(()=>{
      const deliver=window.RiftWeb.frame,draw=CanvasRenderingContext2D.prototype.drawImage;
      window.qtest={sheets:[],beats:[],deck:0,moon:0,recordings:[],strums:[],stops:[],rings:[],age:-1,warnings:0,expired:false};
      window.RiftWeb.frame=raw=>{
        const [lanes,sounds]=JSON.parse(raw);
        const q=lanes[1].pieces.find(p=>p[1]==="boss"&&p[6][2]===5);
        const live=lanes[0].me.strings||[];
        if(live.length===2 && !qtest.stops.length && live.every(row=>row[2]===155 && row[3]===-1))
          qtest.stops=live.map(row=>row[0]);
        for(const row of live)if(row[3]>=0&&!qtest.rings.includes(row[4]))qtest.rings.push(row[4]);
        for(const e of sounds)if(e[0]==="shoot" && e[1]===0)qtest.strums.push(lanes[0].tick);
        if(q){
          qtest.age=q[9];
          if(q[6].length>3)++qtest.warnings;
        }else if(qtest.age>9000)qtest.expired=true;
        for(const e of sounds)if(e[0]==="volley"&&e[4]===5)qtest.beats.push(e[6]);
        deliver(raw);
      };
      if(window.AudioBufferSourceNode){
        const start=AudioBufferSourceNode.prototype.start;
        AudioBufferSourceNode.prototype.start=function(...params){
          if(this.buffer && Math.abs(this.buffer.duration-9.985)<.009 && this.buffer.numberOfChannels===2)
            qtest.recordings.push({engine:"Web Audio",age:qtest.age,offset:params[1]||0});
          return start.apply(this,params);
        };
      }else{
        const start=HTMLMediaElement.prototype.play;
        HTMLMediaElement.prototype.play=function(...params){
          if(this.src.startsWith("blob:")||this.src.startsWith("file:"))this.addEventListener("playing",()=>{
            if(Math.abs(this.duration-9.985)<.02 && !this.__seen){
              this.__seen=true;
              qtest.recordings.push({engine:"HTML Audio",age:qtest.age,offset:this.currentTime});
            }
          });
          return start.apply(this,params);
        };
      }
      CanvasRenderingContext2D.prototype.drawImage=function(img,...args){
        if((img.naturalWidth===3360&&img.naturalHeight===2400)||(img.naturalWidth===4032&&img.naturalHeight===4080)){
          if(!qtest.sheets.includes(img.naturalWidth))qtest.sheets.push(img.naturalWidth);
          if(args[6]===336&&args[7]===240)++qtest.deck;
          if(args[6]===174&&args[7]===174)++qtest.moon;
        }
        return draw.call(this,img,...args);
      };
    });
    if(phone)await attack.tap();else await attack.click();
    await page.waitForFunction(()=>window.qtest.age>2100);
    if(phone){
      assert.ok(await page.locator("#switchView").isVisible());
      assert.ok(await page.locator("#fields.swap").count());
    }
    if(folder)await page.screenshot({path:path.join(folder,engine+"-qin-play.png"),scale:"css"});
    await page.waitForFunction(()=>window.qtest.expired,null,{timeout:55000});
    const t=await page.evaluate(()=>window.qtest);
    assert.deepEqual(t.beats,[0,1,2,3,4,5,6]);
    assert(t.sheets.length===1&&t.warnings>0&&t.deck>40&&t.moon>40);
    assert(t.recordings.length===1 && Math.abs(t.recordings[0].offset*1000-t.recordings[0].age)<(t.recordings[0].engine==="HTML Audio"?240:45),JSON.stringify(t));
    assert.ok(t.strums.length===3 && t.strums[0]>=274 && t.strums[1]-t.strums[0]>=30 && t.strums[2]-t.strums[1]>=30);
    assert.deepEqual(t.stops,[244,556]);
    assert.deepEqual(t.rings,[0,1]);
    assert.deepEqual(errors,[]);
    console.log(engine,"offline rehearsal passed",JSON.stringify(t));
  }catch(e){
    console.error(engine,errors.slice(0,3),await browser.contexts()[0]?.pages()[0]?.evaluate(()=>window.qtest).catch(()=>null));
    throw e;
  }finally{await browser.close();}
}
(async()=>{
  for(const engine of ["chromium","webkit"]){
    try{await run(engine);}catch(e){console.error(e);process.exitCode=1;}
  }
})();
