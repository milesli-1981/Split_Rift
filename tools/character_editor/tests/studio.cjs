// Run through tests/browser.py with a temporary library and a private Godot instance.
const pw=require(process.env.PLAYWRIGHT_MODULE||"playwright");
const assert=require('node:assert/strict');
const dir=process.env.STUDIO_DIR;
const path=require("node:path");
(async()=>{
 const browser=await pw.chromium.launch({executablePath:process.env.CHROMIUM_PATH||undefined,
   headless:true,args:["--enable-unsafe-swiftshader"]});
 const page=await browser.newPage({viewport:{width:1440,height:900}});
 const errors=[];
 const waitFor=(expr,timeout=15000)=>page.waitForFunction(expr,null,{timeout});
 const click=s=>page.click(s,{timeout:8000});
 const tab=k=>click('[data-tab='+k+']');
 const input=async(s,v)=>{await page.fill(s,v);await page.locator(s).blur()};
 const save=async(first=false)=>{
  await click('#save');
  if(first)await click('#commit');
  await waitFor(()=>document.querySelector('#dirty').textContent.includes("已保存")&&!document.querySelector('#popup').open);
 };
 const data=async()=>await page.evaluate(()=>structuredClone(recipe));
 const exportAs=async(el,file)=>{
  const evt=page.waitForEvent('download',{timeout:15000});
  await click(el);
  await (await evt).saveAs(path.join(dir,file));
 };
 const demo=async(skill=false)=>{
  await click(skill?"#trySkill":"#play");
  if(skill)await click("#confirm");
  await waitFor(()=>document.querySelector("#status").textContent.includes('试玩中')||document.querySelector('#status.error,#notice.err:not([hidden])'),360000);
  assert.match(await page.innerText('#status'),/试玩中/);
  const live=await page.evaluate(async()=>(await api("status")).live);
  assert.equal(live.name,"寒江客");
  assert.deepEqual(live.slots,[4,1,5,2,4]);
  assert.equal(live.mode,skill?"practice":"survival");
  if(skill)assert.equal(live.tier,3);
  else assert.equal(live.pilots[0].hp,8);
  console.log("Godot live",live.name,live.mode,live.tier);
  await click("#stop");
  await waitFor(()=>document.querySelector("#status").textContent.includes('已结束'));
 };
 page.setDefaultTimeout(10000);
 page.on("pageerror",e=>{errors.push(e.message);console.error(e.stack)});
 page.on("console",e=>{if(e.type()==="error")errors.push(e.text().slice(0,220))});
 try {
  await page.goto(process.env.STUDIO_URL);
  await page.waitForSelector('#name');
  await page.waitForTimeout(650);
  await page.screenshot({path:path.join(dir,'overview.png')});
  await require('./combos.cjs')(page,dir);
  for(let i=5;i>=0;i--){
   await click('[data-key="'+i+'"]');
   for(const slot of ["bomb","boss","extra","charge","normal"]){
    await click('[data-slot='+slot+']');
    assert.ok(await page.locator('.range').count()>0);
    assert.equal(await page.inputValue('#donor'),(await data()).doc.base);
   }
   await click('[data-pose="charge"]');
   await tab("base");
  }
  await page.setViewportSize({width:1366,height:768});
  await page.screenshot({path:path.join(dir,'home.png')});
  await click('#new');await input('#nameNew','寒江客');await click('#create');
  await input('#s0n','8');await click('#undo');assert.equal(await page.inputValue("#s0n"),"5");
  await click('#redo');assert.equal(await page.inputValue("#s0n"),"8");
  await save(true);
  for(const [k,v] of Object.entries({normal:"forge",charge:"bride",extra:"qin",boss:"seal",bomb:"forge"})){
   await click('[data-slot='+k+']');await page.selectOption('#donor',v);
  }
  await input('#skillName','金轮伏魔');
  await input('#s0n','15');assert.equal((await data()).doc.changes['bomb.power'],15);
  await page.screenshot({path:path.join(dir,'skills.png')});
  await tab("mode");await click('[data-mode=survival]');await page.selectOption('#right','beast');
  await input('#s0n','10');await click('#keepMode');await input('#modeName','十秒生存');await click('#modeOk');
  await page.waitForSelector('[data-apply]');
  await click('#shareMode');await exportAs('#modeOk','trial.riftmode');
  await click('[data-mode=duel]');await page.setInputFiles('#importFile',path.join(dir,'trial.riftmode'));
  await page.waitForSelector('[data-mode=survival].on');assert.equal((await data()).options.seconds,10);
  await save();await exportAs('#export','trial.riftmod');
  const expected=await data();
  await click('[data-key="1"]');
  await page.setInputFiles('#importFile',path.join(dir,'trial.riftmod'));
  await waitFor(()=>document.querySelector('#bigName').textContent==='寒江客');
  assert.deepEqual(await data(),expected);
  console.log("All skills, undo, save, mode and mod roundtrips OK");
  await demo();
  await tab("mode");await page.selectOption('#right','bride');
  await click('[data-slot=charge]');
  await input('#s1n','0.10');await input('#s2n','0.35');
  assert.equal(await page.isDisabled('#play'),true);
  await input('#s1n','0.8');await page.selectOption('#skillTier','3');
  await demo(true);
  assert.equal((await data()).options.right,'bride');
  await tab('mode');await page.selectOption('#right','beast');
  await tab('visual');await click('[data-face="2"]');
  assert.equal((await data()).doc.appearance.model,2);
  await page.setInputFiles('#modelFile','rift/models/jian_jue.glb');
  await page.waitForSelector('#glb canvas',{timeout:30000});
  await waitFor(()=>document.querySelector('#mapidle')!=null);
  await input('#s0n','1.15');await page.waitForTimeout(450);
  await page.screenshot({path:path.join(dir,'model.png')});
  await save(true);await exportAs('#export','custom.riftmod');
  await click('[data-key="3"]');await page.setInputFiles('#importFile',path.join(dir,'custom.riftmod'));
  await page.waitForSelector('#glb canvas');
  assert.equal((await data()).doc.appearance.scale,1.15);
  await demo();
  await save(true);await page.reload();await click('.entry');
  await page.waitForSelector('#glb canvas');await click('#archive');await click('#confirm');
  await waitFor(()=>document.querySelector('#bigName').textContent==="老剑修");
  assert.deepEqual(errors,[]);
  console.log("GLB save/import, Godot, reload and archive OK");
 }catch(e){
  console.error(errors,e.message,await page.textContent('#notice'),await page.textContent('#status'),await page.textContent('#content'));
  await page.screenshot({path:path.join(dir,'failure.png')});throw e;
 }finally{await browser.close()}
})().catch(e=>{console.error(e.stack);process.exitCode=1});
