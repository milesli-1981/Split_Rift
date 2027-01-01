// After python tools/rift/beast/study.py, run node tests/duel/beast_study.cjs
// Browser checks read the generated self-contained page directly from disk.
"use strict";
const fs=require("node:fs");
const path=require("node:path");
const {pathToFileURL}=require("node:url");
const vm=require("node:vm");
const assert=require("node:assert/strict");
const root=path.resolve(__dirname,"../.."),entry=path.join(root,"output","御兽师三套试招.html");
const txt=fs.readFileSync(path.join(root,"tools/rift/beast/logic.js"),"utf8");
const {makeCast,foe,charge,seals,volley,beats}=vm.runInNewContext(txt+"\n;({makeCast,foe,charge,seals,volley,beats})");
for(const rank of [0,1,2,3])assert.equal(charge(1.15*rank),rank);
for(const rank of [1,2,3])assert.equal(charge(1.15*rank-.001),rank-1);
for(const [i,t] of beats.entries()){
  assert.equal(volley(t).frame,20*i+15);
  assert.equal(volley(t-.12).k,i);
  assert.equal(volley(t+.21).k,i);
}
const flutter=makeCast(1,0,50),marks=seals(flutter,2);
assert.equal(marks.length,3);
assert.equal(seals(flutter,2,5).length,0);
assert.equal(seals(flutter,.1,1).length,0);
assert.equal(seals(flutter,2,3.8).length,2);
const first=marks[0],target=makeCast(1,1,350,{marks});
assert.equal(target.flights[0].dest,first);
assert.notEqual(makeCast(1,1,350).flights[0].dest,first);
assert.equal(makeCast(1,2,350,{marks}).hits.length,3);
assert.ok(makeCast(1,2,200).hits.length>3);
assert.ok(makeCast(0,2,200).hits.every(v=>[2,5].includes(v.i)));
for(const form of [0,1,2]){
  for(const level of [0,1,2]){
    for(const x of [40,71,200,310,360]){
      const h=makeCast(form,level,x);
      assert.equal(h.waves.filter(z=>z.kind==="special").length,level===1?3:0);
      assert.equal(h.waves.filter(z=>z.kind==="orb").length,level===1?1:0);
      assert.equal(h.waves.filter(z=>z.kind==="chase").length,level===2?2:0);
      assert.equal(h.waves.filter(z=>["lane","fan","gate"].includes(z.kind)).length,level===2?3:0);
      for(const hit of h.hits){
        assert.ok(hit.i>=0&&hit.i<8&&hit.t>=0&&hit.t<h.duration);
        assert.ok(Number.isFinite(foe(h,hit.i,hit.t).hp));
      }
    }
  }
}
for(let n=0;n<=3;n++){
  assert.equal(makeCast(2,0,200,{bounces:n}).waves[0].convert,n===3);
  assert.equal(makeCast(2,0,276,{bounces:n}).waves[0].caught,false);
}
const red=makeCast(2,1,200,{returnX:72});
assert.equal(red.flights[1].q.x,72);
assert.ok(red.hits.some(v=>v.t>1.05&&v.i===0));
console.log("9 skills, 5 lanes, 3 beats, mark expiry, bounce threshold and return path OK");
if(process.argv.includes("--logic"))process.exit(0);
const pw=require(process.env.PLAYWRIGHT_MODULE||"playwright");
async function test(engine){
  const browser=await pw[engine].launch({headless:true,executablePath:engine==="chromium"?process.env.CHROMIUM_PATH:process.env.WEBKIT_PATH});
  try{
    const phone=engine==="webkit";
    const page=await browser.newPage({viewport:phone?{width:390,height:844}:{width:1366,height:790},hasTouch:phone});
    page.setDefaultTimeout(14000);
    const errors=[],requests=[];
    page.on("pageerror",e=>errors.push(String(e).slice(0,110)));
    page.on("request",r=>{if(/^https?:/.test(r.url()))requests.push(r.url())});
    await page.goto(pathToFileURL(entry).href);
    await page.waitForFunction(()=>!document.getElementById("loading"));
    await page.evaluate(()=>document.fonts.ready);
    const setTime=ms=>page.evaluate(v=>{
      const bar=document.getElementById("seek");
      bar.value=v;bar.dispatchEvent(new Event("input"));
    },ms);
    const action=sel=>phone?page.tap(sel):page.click(sel);
    for(let i=0;i<3;i++){
      await action('[data-plan="'+i+'"]');
      for(let j=0;j<3;j++){
        await action('[data-level="'+j+'"]');
        for(const s of [141,332,643,909])await setTime(s);
        const cell=await page.evaluate(()=>[h.key,h.waves.length,paused,
          document.querySelectorAll(".skill[aria-pressed=true]").length]);
        assert.equal(cell[0],i*3+j);assert.equal(cell[2],true);assert.equal(cell[3],1);
      }
    }
    await page.keyboard.press("b");
    await setTime(700);
    await page.keyboard.press("2");
    assert.equal(await page.evaluate(()=>h.marks.length),3);
    await setTime(318);
    await page.keyboard.press("2");
    assert.ok(await page.evaluate(()=>h.options.stop));
    await page.keyboard.press("a");
    await setTime(165);
    await page.keyboard.press("1");
    assert.ok(await page.evaluate(()=>h.options.recall));
    await page.keyboard.press("c");await setTime(320);
    await action('[data-level="0"]');
    assert.equal(await page.evaluate(()=>h.waves[0].convert),true);
    await action("#speed");await action("#sound");
    assert.ok(await page.evaluate(()=>speed===.5&&audioOn));
    await page.keyboard.down("Space");
    await page.waitForFunction(()=>charge(held)===1);
    await page.keyboard.up("Space");
    assert.equal(await page.evaluate(()=>h.level),0);
    const bb=await page.locator("#stage").boundingBox();
    await page.mouse.move(bb.x+bb.width*.25,bb.y+bb.height*.74);
    await page.mouse.down();
    await page.mouse.move(bb.x+bb.width*.412,bb.y+bb.height*.75);
    await page.mouse.up();
    assert.ok(await page.evaluate(()=>hero>300));
    await page.keyboard.press("2");await setTime(257);
    await page.mouse.click(bb.x+bb.width*.144,bb.y+bb.height*.72);
    assert.ok(await page.evaluate(()=>h.flights[1].q.x<137));
    await action("#replay");await action("#pause");
    assert.ok(await page.evaluate(()=>paused&&!auto));
    for(const [width,height] of [[320,680],[393,852],[780,1100],[844,390],[1280,720]]){
      await page.setViewportSize({width,height});
      const spill=await page.evaluate(()=>document.documentElement.scrollWidth-innerWidth);
      assert.ok(spill<=1,"clipped viewport at "+width);
    }
    assert.deepEqual(errors,[]);assert.deepEqual(requests,[]);
    console.log(engine,"offline, all casts, keyboard, movement, hold, cancel, replay and responsive layout OK");
  }finally{await browser.close()}
}
(async()=>{for(const e of ["chromium","webkit"])await test(e)})().catch(err=>{console.error(String(err.stack||err).slice(0,670));process.exit(1)});
