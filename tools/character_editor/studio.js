"use strict";
const $=id=>document.getElementById(id), all=(s,p=document)=>[...p.querySelectorAll(s)];
const esc=x=>String(x??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const paths={
 undo:"M9 5 3 11l6 6M4 11h10q7 0 7 8",redo:"m15 5 6 6-6 6m5-6H10q-7 0-7 8",
 in:"M12 3v12m-5-5 5 5 5-5M4 15v5h16v-5",out:"M12 15V3M7 8l5-5 5 5M4 15v5h16v-5",
 plus:"M5 12h14M12 5v14",minus:"M5 12h14",x:"M6 6l12 12M6 18 18 6",
 save:"M4 3h13l4 4v14H3V3zM8 3v6h8V3M7 21v-8h10v8",play:"M6 4v16l14-8z",
 search:"M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0M15 15l6 6",
 help:"M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M9 9a3 3 0 1 1 4 3c-1 1-1 1-1 2m0 3h.01",
 reset:"M3 11a9 9 0 1 1 2 7M3 4v7h7",spin:"M7 7C-2 9 0 17 12 17S26 9 17 7M8 13l4 4-4 4M12 3v9",
 normal:"M3 21 9 15M4 12l8 8M8 14 18 3l4-1-1 5-11 9M13 11l4-4",
 charge:"M2 17C21 19 20 3 14 4c-6 0-7 9 0 8M3 12Q6 10 7 6M5 21Q19 22 22 10M5 15l5 2-3 3",
 extra:"M2 21 21 2M10 5l11-3-3 11M3 14l4-5m3 12 5-4M8 13l3 3",
 boss:"M2 18l6-10 2 3 3-8 9 15zM8 18l4-9 3 9m-9 3h12M3 5h3m13 3h3",
 bomb:"M12 2c4 7-3 8 1 12q4-1 5-7c10 20-22 20-13 2 0 6 4 5 4 5C7 9 13 8 12 2zM9 20l3-4 3 4",
 copy:"M8 8h12v13H8zM4 16H3V3h12v1",stop:"M5 5h14v14H5z"
};
const icon=k=>'<svg aria-hidden="true" viewBox="0 0 24 24" fill="'+(['play','stop'].includes(k)?'currentColor':'none')+'" stroke="currentColor" stroke-width="'+(slots.includes(k)?1.35:1.7)+'" stroke-linecap="round" stroke-linejoin="round"><path d="'+paths[k]+'"/></svg>';
const labels={normal:"普攻",charge:"蓄力",extra:"追击",boss:"法相",bomb:"大招"}, slots=Object.keys(labels);
const moves={idle:"待机",move:"移动",charge:"蓄力",attack:"出招",bomb:"大招"};
const modes={duel:"单人论剑",practice:"演武试招",challenge:"限时竞分",survival:"生存挑战"};
const notes={duel:"击倒对手取胜。时间耗尽时比较剩余生命，再比积分。",practice:"陪练不主动进攻，双方持续补满生命、灵气和大招。",challenge:"限时内争取更多积分。提前击倒对手也能取胜。",survival:"对手不会被击倒。坚持到倒计时结束即可取胜。"};
const MODE="split-rift.mode/1", MOD="split-rift.character/1";
let conf,templates,library=[],recipe,current="",saved="",page="base",slot="normal",anim="",spin=0,zoom=1;
let file=null,info=null,showing=null,busy=false,toastTimer,dirty=false,past=[],future=[],merge="",mergeAt=0,live=false,saving=false;
const hero=()=>recipe.doc, opts=()=>recipe.options, look=()=>hero().appearance;
const template=k=>templates.find(t=>t.doc.base===k);
const fields=key=>template(key==="base"?hero().base:hero().skills[key]).fields.filter(f=>f.slot===key);
const fieldValue=f=>hero().changes[f.id]??f.base;
const num=x=>Number(Number(x).toFixed(4));
const snap=()=>({recipe:structuredClone(recipe),file,info});
const marker=()=>JSON.stringify(recipe);
function toast(msg,err=false){
 clearTimeout(toastTimer);$("notice").textContent=msg;$("notice").className=err?"err":"";$("notice").hidden=false;
 toastTimer=setTimeout(()=>$("notice").hidden=true,err?6500:2800);
}
function report(e){toast(e.message||String(e),true)}
async function api(url,data,bin=false){
 const init=data?{method:"POST",headers:{"X-Rift-Studio":conf.token},body:data instanceof Blob?data:JSON.stringify(data)}:{};
 const res=await fetch("/"+url,init);
 if(!res.ok)throw Error((await res.json()).error||"操作失败");
 return bin?res.blob():res.json();
}
function binary(payload,data){
 const buf=new TextEncoder().encode(JSON.stringify(payload));
 const h=new DataView(new ArrayBuffer(4));h.setUint32(0,buf.length,true);
 return new Blob([h,buf,...(data?[data]:[])]);
}
async function read(blob){
 const n=new DataView(await blob.slice(0,4).arrayBuffer()).getUint32(0,true);
 const head=JSON.parse(await blob.slice(4,n+4).text());
 return {...head,file:head.info?blob.slice(n+4,blob.size,"model/gltf-binary"):null};
}
function download(blob,name){
 const a=document.createElement("a");a.href=URL.createObjectURL(blob);a.download=name.replace(/[<>:"/\\|?*]/g,"_");a.click();setTimeout(()=>URL.revokeObjectURL(a.href),4000);
}
function track(id=""){
 const now=performance.now();
 if(!id||merge!==id||now-mergeAt>850){
  past.push(snap());
  if(past.length>48)past.shift();
  while(new Set(past.map(s=>s.file).filter(Boolean)).size>3)past.shift();
 }
 merge=id;mergeAt=now;future=[];
}
function historyMove(back){
 const list=back?past:future;
 if(!list.length)return;
 (back?future:past).push(snap());
 ({recipe,file,info}=list.pop());merge="";render();
}
function opponents(){
 const blocked=new Set([hero().base]);
 for(const s of ["normal","charge","extra","boss"]){
  if(fields(s).some(f=>Object.hasOwn(hero().changes,f.id)))blocked.add(hero().skills[s]);
 }
 return templates.filter(t=>!blocked.has(t.doc.base)).map(t=>[t.doc.base,t.doc.name]);
}
function validNumbers(){
 const active=Object.fromEntries(["base",...slots].flatMap(fields).map(f=>[f.id,fieldValue(f)]));
 const clash=conf.rules.find(r=>r.strict?active[r.a]>=active[r.b]:active[r.a]>active[r.b]);
 $("warning").hidden=!clash;
 $("warning").textContent=clash?.msg||"";
 return !clash;
}
function refresh(){
 dirty=saved!==marker()||file!==savedFile;
 $("undo").disabled=!past.length;$("redo").disabled=!future.length;$("revert").disabled=!dirty;
 $("dirty").className=dirty?"active":"";
 $("dirty").textContent=dirty?"有未保存的改动":current?"已保存到本机":"内置原型 · 保存为新人物";
 $("bigName").textContent=hero().name;$("epithet").textContent=hero().title;
 $("bigName").style.fontSize=hero().name.length>5?"clamp(23px, "+(20/hero().name.length)+"vw, 40px)":"";
 $("epithet").style.fontSize=hero().title.length>8?"14px":"";
 const valid=validNumbers();
 $("save").disabled=saving||!valid;$("play").disabled=busy||saving||!valid;
 if($("trySkill"))$("trySkill").disabled=busy||saving||!valid;
 document.querySelector("[data-tab=logic]").classList.toggle("hasRules",Object.values(hero().logic).some(r=>r.enabled));
 syncLogic();
 if($("sendHint")){
  const v=fieldValue(fields("extra").find(f=>f.id.endsWith(".pursuits")));
  $("sendHint").textContent="二档送出 "+v+" 次专属追击和 "+(4-v)+" 枚普通火球";
 }
 if($("stats")){
  const get=(s,k)=>fieldValue(fields(s).find(f=>f.id.endsWith("."+k)));
  const rate=get("normal","fire"),power=get("normal","power");
  const dps=(power+(hero().skills.normal==="forge"?get("normal","third")/3:0))/rate;
  $("stats").innerHTML=[["普攻 / 秒",num((1/rate).toFixed(2))],["基础秒伤",num(dps.toFixed(1))],["三档蓄满",num(get("charge","charge")*3)+"s"]].map(([label,value])=>'<div><b>'+value+'</b><small>'+label+'</small></div>').join("");
 }
}
let savedFile=null,original;
function init(data,id="",fresh=false){
 recipe=data.recipe;file=data.file||null;info=data.info||null;current=id;
 saved=fresh?"":marker();savedFile=file;original=snap();past=[];future=[];merge="";spin=0;zoom=1;page="base";slot="normal";logicEvent="normal";logicTab="flight";anim="";
 render();$("editor").scrollTop=0;
}
function builtin(i){
 const {doc,options}=structuredClone(templates[i]);return {recipe:{format:MOD,doc,options}};
}
function dialog(html){
 $("content").innerHTML=html;
 if(!$("popup").open)$("popup").showModal();
}
function closeDialog(){$("popup").close()}
function confirmAction(msg,action,go="继续"){
 dialog('<h2>确认操作</h2><p>'+esc(msg)+'</p><div class="row"><button class="light" id="cancel">取消</button><button id="confirm" class="primary">'+go+'</button></div>');
 $("cancel").onclick=closeDialog;$("confirm").onclick=()=>{closeDialog();action()};
}
function change(action){
 if(dirty)confirmAction("当前改动还没有保存，继续会放弃这些改动。",action,"放弃改动并继续");
 else action();
}
function makeNew(){
 let index=templates.indexOf(template(hero().base));
 dialog('<h2>新建人物</h2><p>选择一个原型起步，之后可以自由组合造型与技能。</p><div class="faces">'+templates.map((t,i)=>'<button class="face '+(i===index?'on':'')+'" data-new="'+i+'"><img src="/art/hero'+i+'.webp">'+esc(t.doc.name)+'</button>').join("")+'</div><div class="grid">'+input("nameNew","人物名","")+input("titleNew","称号",templates[index].doc.title)+'</div><div class="row"><button id="cancel" class="light">取消</button><button id="create" class="primary">创建草稿</button></div>');
 $("nameNew").placeholder="为新人物取名";
 all("[data-new]").forEach(b=>b.onclick=()=>{index=+b.dataset.new;all("[data-new]").forEach(x=>x.classList.toggle("on",x===b));$("titleNew").value=templates[index].doc.title});
 $("cancel").onclick=closeDialog;
 $("create").onclick=()=>{
  const data=builtin(index),name=$("nameNew").value.trim(),title=$("titleNew").value.trim();
  if(!name||!title){$("nameNew").placeholder="请填写姓名与称号";(!name?$("nameNew"):$("titleNew")).focus();return}
  Object.assign(data.recipe.doc,{name,title});closeDialog();init(data,"",true);
 };
 $("nameNew").focus();
}
function shelf(){
 const query=$("find").value.toLowerCase().trim(),savedRows=library.filter(x=>!x.mode);
 const entry=(name,title,face,key,active,portrait)=>('<button class="entry'+(active?" on":"")+'" title="'+esc(name)+'" data-key="'+key+'"><img alt="" src="'+(portrait?"data:image/png;base64,"+esc(portrait):"/ui/"+face+".png")+'"><span><b>'+esc(name)+'</b><small>'+esc(title)+'</small></span></button>');
 const test=x=>[x.name,x.title].join(" ").toLowerCase().includes(query);
 const savedList=savedRows.filter(test).map(x=>entry(x.name,x.title,templates[x.model]?.doc.base||"jian",x.id,x.id===current,x.portrait)).join("");
 const stock=templates.map(({doc},i)=>test(doc)?entry(doc.name,doc.title,doc.base,i,!current&&hero().base===doc.base&&saved!==""):"").join("");
 $("library").innerHTML=(savedList?'<div class="group">我的人物</div>'+savedList:"")+(stock?'<div class="group">内置原型</div>'+stock:"")||'<div class="empty">没找到这位人物</div>';
 all(".entry").forEach(b=>b.onclick=()=>change(async()=>{
  const k=b.dataset.key;
  try{if(k.length===1)init(builtin(+k));else init(await read(await api("load",{id:k},true)),k)}
  catch(e){report(e)}
 }));
}
function loadout(){
 $("loadout").innerHTML=slots.map(s=>'<button class="medal '+(page==="skills"&&slot===s?"on":"")+'" data-slot="'+s+'"><span>'+icon(s)+'</span><small>'+labels[s]+'</small><b>'+esc(hero().names[s])+'</b></button>').join("");
 all("[data-slot]").forEach(b=>b.onclick=()=>{slot=b.dataset.slot;tab("skills")});
}
function tab(k){

 page=k;merge="";editor();loadout();refresh();$("editor").scrollTop=0;
 if(innerWidth<=700)document.querySelector(".panel").scrollIntoView({behavior:"smooth"});
}
function paint(){
 const a=look(),gl=a.source==="glb",view=$("sprite");
 $("glb").hidden=!gl;view.hidden=gl;
 $("view").classList.toggle("custom",gl);
 $("spin").textContent=gl?"拖动旋转 · 双击复位":anim?"动作预览 · 拖动返回定姿":"左右拖动旋转";
 $("spin").insertAdjacentHTML("afterbegin",icon("spin"));
 $("motion").innerHTML=Object.keys(moves).map(k=>'<button data-pose="'+k+'" class="'+(anim===k?"on":"")+'">'+(anim===k?"Ⅱ ":"")+moves[k]+'</button>').join("");
 all("[data-pose]").forEach(b=>b.onclick=()=>{anim=anim===b.dataset.pose?"":b.dataset.pose;spin=0;paint()});
 if(gl){
  if(showing!==file){
   showing=file;
   const watch=file;
   window.riftViewer.mount($("glb"),file,a).then(()=>{if(file===watch)paint()}).catch(e=>{if(file===watch)report(e)});
  }
  window.riftViewer.update({...a,scale:a.scale*zoom},anim||"idle");
 }else{
  if(showing){window.riftViewer.dispose();showing=null}
  view.style.height=(anim?108:[118,112,138,139,135,137][a.model])+"%";
  view.style.top=(anim?46:[44,54,44,49,43,46][a.model])+"%";
  view.style.backgroundImage='url("/art/'+(anim?"pose":"turn")+a.model+'.webp")';
  view.style.backgroundSize=anim?"800% 800%":"600% 400%";
  const [x,y,z]=a.offset;
  view.style.transform="translate(-50%,-50%) translate("+x*32+"%,"+(-y*31.6+z*5.3)+"%) scale("+zoom*a.scale+")";
  frame();
 }
}
function frame(){
 const a=look();
 if(a.source==="glb")return;
 const n=anim?Object.keys(moves).indexOf(anim)*12+Math.floor(performance.now()/120)%12:((Math.round((spin+a.yaw)/15)%24)+24)%24;
 const size=anim?8:6;
 $("sprite").style.backgroundPosition=((n%size)*100/(size-1))+"% "+Math.floor(n/size)*100/(anim?7:3)+"%";
}
setInterval(()=>{if(recipe&&anim&&!document.hidden)frame()},66);
let drag;
$("view").onpointerdown=e=>{
 if(!recipe||look().source==="glb"||e.button)return;
 drag=[e.clientX,spin];$("view").setPointerCapture(e.pointerId);
 if(anim){anim="";paint()}
};
$("view").onpointermove=e=>{if(drag){spin=drag[1]+(e.clientX-drag[0])*.65;frame()}};
$("view").onlostpointercapture=()=>drag=null;
$("zoomIn").onclick=()=>{zoom=Math.min(2,zoom+.15);paint()};
$("zoomOut").onclick=()=>{zoom=Math.max(.45,zoom-.15);paint()};
$("resetView").onclick=()=>{zoom=1;spin=0;anim="";if(showing){window.riftViewer.dispose();showing=null}paint()};
const input=(id,label,val,n=12)=>'<label class="field">'+label+'<input id="'+id+'" maxlength="'+n+'" value="'+esc(val)+'"></label>';
const select=(id,label,rows,val)=>'<label class="field">'+label+'<select id="'+id+'">'+rows.map(([v,k])=>'<option value="'+esc(v)+'" '+(v===val?'selected':'')+'>'+esc(k)+'</option>').join("")+'</select></label>';
const title=k=>'<h3>'+k+'</h3>';
const hint=k=>'<p class="hint">'+esc(k)+'</p>';
const pill=(dict,v,id)=>'<div class="pillset" id="'+id+'">'+Object.entries(dict).map(([key,label])=>'<button data-value="'+esc(key)+'" class="'+(key===v?"on":"")+'">'+esc(label)+'</button>').join("")+'</div>';
const bindPill=(id,fn)=>all("button",$(id)).forEach(b=>b.onclick=()=>fn(b.dataset.value));
let sliders=[];
function range(label,value,set,min,max,step,unit="",base=null,tip=""){
 const id="s"+sliders.length;
 sliders.push({id,set,min,max,step,base});
 return '<div class="range '+(base!=null&&value!==base?"changed":"")+'" title="'+esc((tip||"")+(base==null?"":"  默认 "+num(base)))+'"><label for="'+id+'">'+esc(label)+'</label><input id="'+id+'" type="range" value="'+value+'" min="'+min+'" max="'+max+'" step="'+step+'" style="--pct:'+((value-min)/(max-min)*100)+'%"><input aria-label="'+esc(label)+'数值" id="'+id+'n" type="number" min="'+min+'" max="'+max+'" step="'+step+'" value="'+num(value)+'"><small>'+esc(unit.replace("像素/秒²","px/s²").replace("像素/秒","px/s").replace("像素","px"))+'</small></div>';
}
function bindRanges(){
 for(const {id,set,min,max,step,base} of sliders){
  const bar=$(id),box=$(id+"n");
  const update=x=>{
   const next=x===base?base:Math.min(max,Math.max(min,Number((min+Math.round((x-min)/step)*step).toFixed(8))));
   track(id);set(next);box.value=num(next);bar.value=next;
   bar.style.setProperty("--pct",(next-min)/(max-min)*100+"%");
   bar.parentElement.classList.toggle("changed",base!=null&&next!==base);refresh();
  };
  bar.oninput=()=>update(+bar.value);
  box.onchange=()=>update(box.value===""?(base??+bar.value):Number(box.value));
  box.onkeydown=e=>{if(e.key==="Enter")box.blur()};
  if(base!=null)bar.parentElement.querySelector("label").ondblclick=()=>update(base);
 }
}
const tune=f=>range(f.label,fieldValue(f),v=>{if(v===f.base)delete hero().changes[f.id];else hero().changes[f.id]=v},f.min,f.max,f.step,f.unit||"",f.base,f.hint);
function skillRanges(){
 let last;
 return fields(slot).map(f=>{
  const section=last&&last!==f.group?title(esc(f.group)):"";
  last=f.group;
  return section+tune(f);
 }).join("");
}
function editor(){
 window.skillDiagram?.dispose();
 sliders=[];
 all("[data-tab]").forEach(b=>{b.classList.toggle("on",b.dataset.tab===page);b.setAttribute("aria-pressed",b.dataset.tab===page)});
 const d=hero(),a=look(),o=opts(),ed=$("editor");
 if(page==="base"){
  const colors=templates.map(t=>t.doc.color);
  ed.innerHTML=title("人物档案")+'<div class="grid">'+input("name","姓名",d.name)+input("title","称号",d.title)+'</div>'+
   '<div class="field">灵力主色<div class="colors"><input type="color" id="color" value="'+d.color+'" aria-label="自选主色">'+colors.map(c=>'<button class="patch" data-c="'+c+'" style="--c:'+c+'" aria-label="'+c+'"></button>').join("")+'<input id="hex" value="'+d.color.toUpperCase()+'" maxlength="7" aria-label="主色编码"></div></div>'+
   title("基础属性")+fields("base").map(tune).join("")+title("普攻 · "+esc(d.names.normal))+
   fields("normal").map(tune).join("")+'<div id="stats" class="stats"></div>'+
   '<div class="line"><small>原型 · '+esc(template(d.base).doc.name)+'</small><button class="subtle" id="copy">'+icon("copy")+'另存为</button></div>'+
   (current?'<button id="archive" class="warn wide">移入归档</button>':"");
  for(const key of ["name","title"])$(key).oninput=e=>{track(key);d[key]=e.target.value;refresh()};
  const color=v=>{
   if(!/^#[0-9a-f]{6}$/i.test(v)){ $("hex").value=d.color;return}
   if(v!==d.color){track("color");d.color=v;refresh()}
   $("color").value=v;$("hex").value=v.toUpperCase();
   all(".patch").forEach(b=>b.classList.toggle("on",b.dataset.c===v.toLowerCase()));
   $("ring").style.filter="drop-shadow(0 0 18px "+v+")";
  };
  color(d.color);$("color").oninput=e=>color(e.target.value);$("hex").onchange=e=>color(e.target.value);
  all(".patch").forEach(b=>b.onclick=()=>color(b.dataset.c));
  $("copy").onclick=()=>save(true);
  if(current)$("archive").onclick=()=>archive(current,false);
 }else if(page==="skills"){
  const origin=template(d.skills[slot]).doc;
  ed.innerHTML=title("招式配置")+pill(labels,slot,"slots")+
   '<button class="logicLink" id="editLogic"><span>编辑连招</span><small>'+(d.logic[slot]?.enabled?"已启用":"弹道 · 分裂 · 连锁 · 召唤")+'　›</small></button>'+title(labels[slot]+"设定")+
   select("donor","招式来源",templates.map(({doc:t})=>[t.base,t.name+" · "+t.names[slot]]),origin.base)+input("skillName","招式名称",d.names[slot],8)+
   hint(({normal:"发射节奏、伤害和判定随普攻原型生效。",charge:"修改每层蓄力会同时改变一至三档的释放节奏。",extra:"专属追击与普通火球共用四次跨场攻击。",boss:"三档释放时召唤法相，遇到敌方法相会优先对消。",bomb:"按 X 消耗一枚大招，清场效果跟随所选招式。"})[slot])+
   '<div class="line"><button class="subtle" id="resetSkill">'+icon("reset")+'还原此招</button><button id="trySkill" class="primary">'+icon("play")+'试招</button></div>'+
   (slot==="charge"?select("skillTier","试招档位",[[1,"一档 · 蓄力"],[2,"二档 · 蓄力与追击"],[3,"三档 · 蓄力与法相"]],1):"")+
   title("招式参数")+skillRanges()+
   (slot==="extra"?'<div id="sendHint" class="hint"></div>':"");
  $("editLogic").onclick=()=>logicOpen(slot);
  function changeSlot(key){
   track();for(const f of fields(slot))delete d.changes[f.id];
   d.skills[slot]=key;d.names[slot]=template(key).doc.names[slot];editor();loadout();refresh();
  }
  $("donor").onchange=e=>changeSlot(e.target.value);
  $("skillName").oninput=e=>{track("skillName");d.names[slot]=e.target.value;loadout();refresh()};
  bindPill("slots",s=>{slot=s;tab("skills")});
  $("resetSkill").onclick=()=>changeSlot(d.base);
  $("trySkill").onclick=()=>start({mode:"practice",tier:{normal:0,charge:Number($("skillTier")?.value),extra:2,boss:3,bomb:4}[slot]});
 }else if(page==="logic"){
  logicEditor(ed);
 }else if(page==="visual"){
  const gl=a.source==="glb";
  ed.innerHTML=title("人物造型")+'<div class="faces">'+templates.map(({doc:t},i)=>'<button class="face '+(!gl&&i===a.model?"on":"")+'" data-face="'+i+'"><img src="/ui/'+t.base+'.png">'+esc(t.name)+'</button>').join("")+'</div>'+
   '<button id="pickModel" class="light wide">'+icon("in")+(gl?"替换 GLB 模型":"导入 GLB 模型")+'</button>'+
   hint(gl?num(info.bytes/1048576).toFixed(2)+" MB · "+info.triangles+" 个三角面 · "+info.animations.length+" 段动作":"限 24 MB，贴图及动画需内嵌到 GLB。切换造型不改变已装备的招式。")+
   (gl?title("动作映射")+Object.keys(moves).map(k=>select("map"+k,moves[k],[["","使用默认姿态"],...info.animations.map(n=>[n,n])],a.animations[k])).join(""):"")+
   title("模型调整")+range("模型大小",a.scale,v=>{a.scale=v;paint()},.25,4,.05,"倍",1)+
   range("朝向",a.yaw,v=>{a.yaw=v;anim="";paint()},-360,360,1,"°",0)+
   ["左右 X","高低 Y","前后 Z"].map((label,i)=>range(label,a.offset[i],v=>{a.offset[i]=v;paint()},-3,3,.01,"",0)).join("")+
   hint(gl?"拖动预览可改变观察角度，实际朝向由滑块决定。":"定姿图按 15° 切换，动作使用固定机位。实际效果以试玩为准。")+
   '<button class="light wide" id="resetModel">重置位置与大小</button>';
  $("pickModel").onclick=()=>$("modelFile").click();
  all("[data-face]").forEach(b=>b.onclick=()=>{
   track();d.appearance=structuredClone(templates[+b.dataset.face].doc.appearance);file=info=null;spin=0;zoom=1;anim="";render();
  });
  $("resetModel").onclick=()=>{track();Object.assign(a,{scale:1,yaw:0,offset:[0,0,0]});spin=0;zoom=1;anim="";render()};
  if(gl)for(const k of Object.keys(moves))$("map"+k).onchange=e=>{track();a.animations[k]=e.target.value;anim=k;paint();refresh()};
 }else modeEditor(ed,d,o);
 bindRanges();
}
function modeEditor(ed,d,o){
 const practice=o.mode==="practice",list=library.filter(x=>x.mode);
 const rivals=opponents();
 if(!rivals.some(([id])=>id===o.right))rivals.unshift([o.right,template(o.right).doc.name+"（需更换）"]);
 const slider=(k,label,min,max,unit,def)=>range(label,o[k],v=>o[k]=v,min,max,1,unit,def);
 ed.innerHTML=title("玩法规则")+'<div class="grid">'+Object.entries(modes).map(([k,n])=>'<button data-mode="'+k+'" class="light '+(o.mode===k?"on":"")+'">'+n+'</button>').join("")+'</div>'+
  hint(notes[o.mode])+title("战场")+'<div class="grid">'+conf.meta.stages.map((n,i)=>'<button class="card '+(i===o.stage?"on":"")+'" data-stage="'+i+'"><img src="/scene/'+["peak","night","grove","chasm"][i]+'.png" alt="">'+n+'</button>').join("")+'</div>'+
  title("开局设置")+'<div class="grid">'+select("right","对手",rivals,o.right)+
  (practice?select("tier","演武内容",["自由试招","一档演示","二档演示","三档演示","大招演示"].map((n,i)=>[i,n]),o.tier):select("level","电脑难度",conf.meta.difficulties.map((n,i)=>[i,n]),o.level))+'</div>'+
  (opponents().length<5?hint("已排除与当前人物共用改动数值的陪练。"):"")+
  (!practice?slider("seconds","对局时长",10,300,"秒",120)+slider("energy","初始灵气",0,30,"点",0)+slider("bombs","大招次数",0,3,"枚",2):"")+
  range("起始波次",o.wave+1,v=>o.wave=v-1,1,16,1,"波",1)+
  '<div class="line"><label><input type="checkbox" id="auto" '+(o.auto?'checked':'')+'> 自动射击</label><label>种子 <input id="seed" type="number" value="'+o.seed+'" min="1" max="999999999" style="width:105px"></label></div>'+
  title("我的玩法")+'<div class="row"><button id="keepMode" class="light">保存玩法</button><button id="shareMode" class="light">导出玩法</button></div>'+
  hint("玩法可跨人物复用，保留当前对手。")+
  list.map(x=>'<div class="line"><button data-apply="'+x.id+'">'+esc(x.name)+'</button><button title="归档" class="warn" data-archive="'+x.id+'">'+icon("x")+'</button></div>').join("");
 for(const k of ["right","tier","level","seed","auto"])if($(k))$(k).onchange=e=>{
  track();o[k]=k==="right"?e.target.value:k==="auto"?e.target.checked:Number(e.target.value);refresh();
 };
 for(const k of ["mode","stage"])all("[data-"+k+"]").forEach(b=>b.onclick=()=>{
  track();o[k]=k==="mode"?b.dataset.mode:+b.dataset.stage;
  if(o.mode!=="practice")o.tier=0;editor();refresh();
 });
 $("keepMode").onclick=()=>modeSave(false);
 $("shareMode").onclick=()=>modeSave(true);
 all("[data-apply]").forEach(b=>b.onclick=()=>{track();Object.assign(o,list.find(x=>x.id===b.dataset.apply).options);editor();refresh();toast("已套用玩法")});
 all("[data-archive]").forEach(b=>b.onclick=()=>archive(b.dataset.archive,true));
}
function render(){shelf();loadout();paint();editor();refresh()}
function save(copy=false){
 if(saving||!validNumbers())return;
 if(!current||copy){
  dialog('<h2>保存为新人物</h2><p>保存到本机人物谱，内置原型保持不变。</p>'+input("saveName","姓名",copy?(hero().name.slice(0,9)+"·副本"):hero().name)+'<div id="saveError" class="warn"></div><div class="row"><button class="light" id="cancel">取消</button><button class="primary" id="commit">确认保存</button></div>');
  $("cancel").onclick=closeDialog;$("commit").onclick=()=>commit("",$("saveName").value);
  $("saveName").onkeydown=e=>{if(e.key==="Enter")$("commit").click()};
  $("saveName").select();
 }else commit(current,hero().name);
}
async function commit(id,name){
 if(saving)return;
 saving=true;refresh();
 try{
  const payload=structuredClone(recipe),at=marker(),asset=file;payload.doc.name=name;
  const res=await api("save",binary({id,recipe:payload},asset));
  if(at===marker()&&asset===file){
   current=res.id;recipe=res.recipe;saved=marker();savedFile=file;original=snap();
  }
  $("find").value="";library=res.library;closeDialog();render();toast("已保存「"+res.recipe.doc.name+"」");
 }catch(e){if($("popup").open)$("saveError").textContent=e.message;else report(e)}
 finally{saving=false;refresh()}
}
function modeSave(exporting){
 dialog('<h2>'+(exporting?"导出":"保存")+'玩法</h2>'+input("modeName","玩法名称",modes[opts().mode],24)+'<p id="modeError"></p><button class="primary wide" id="modeOk">确定</button>');
 $("modeOk").onclick=async()=>{
  const {right,...options}=opts(),val={format:MODE,options,name:$("modeName").value.trim()};
  try{
   if(!val.name)throw Error("请填写名称");
   if(exporting){
    const checked=await api("check-mode",val);download(new Blob([JSON.stringify(checked,null,2)]),val.name+".riftmode");
   }else{library=(await api("mode",val)).library;editor();toast("已保存独立玩法")}
   closeDialog();
  }catch(e){$("modeError").textContent=e.message}
 };
}
function archive(id,mode){
 confirmAction("将所选"+(mode?"玩法":"人物")+"移到 mods/characters/archive，文件会保留。",async()=>{
  try{
   library=(await api("archive",{id,mode})).library;
   if(mode)editor();else init(builtin(0));
  }catch(e){report(e)}
 },"移入归档");
}
async function importData(f){
 try{
  if(f.size>25*1024*1024)throw Error("人物包超过 25 MB");
  if(f.name.toLowerCase().endsWith(".riftskill")){
   if(f.size>65536)throw Error("连招文件过大");
   const r=await api("check-skill",JSON.parse(await f.text()));
   offerCombo(r.event,r.rule);
  }else if(f.name.toLowerCase().endsWith(".riftmode")){
   if(f.size>65536)throw Error("玩法文件过大");
   const r=await api("check-mode",JSON.parse(await f.text()));
   track();Object.assign(opts(),r.options);tab("mode");toast("已套用「"+r.name+"」，可保存为独立玩法");
  }else{
   const value=await read(await api("import",f,true));
   change(()=>{init(value,"",true);toast("人物包已载入，保存后可留在人物谱")});
  }
 }catch(e){report(e)}
}
async function modelData(f){
 try{
  if(f.size>24*1024*1024)throw Error("请使用不超过 24 MB 的自包含 GLB");
  const at=recipe,meta=await api("model",f);
  if(recipe!==at)return;
  track();file=f;info=meta;
  const animations={};
  const expr={idle:/idle|stand|待机/i,move:/run|walk|fly|move|移动/i,charge:/charge|蓄力/i,attack:/attack|slash|攻击/i,bomb:/ultimate|bomb|大招/i};
  for(const [k,r] of Object.entries(expr))animations[k]=info.animations.find(n=>r.test(n))||"";
  if(!animations.idle)animations.idle=info.animations[0]||"";
  hero().appearance={source:"glb",model:look().model,scale:1,yaw:0,offset:[0,0,0],animations};
  zoom=1;spin=0;anim="idle";render();toast("已导入模型 · "+info.animations.length+" 段动作");
 }catch(e){report(e)}
}
function status(s){
 live=s.active;busy=!!s.busy;
 const invalid=!$("warning").hidden;
 $("play").disabled=busy||saving||invalid;
 if($("trySkill"))$("trySkill").disabled=busy||saving||invalid||(page==="logic"&&!combo().enabled);
 $("play").innerHTML=icon("play")+(busy?"准备中":live?"应用并重开":"启动试玩");
 $("save").disabled=saving||invalid;
 $("status").hidden=s.phase==="idle";
 $("status").className=s.phase==="error"?"error":"";
 const hits=s.phase==="running"?Object.entries(s.live?.triggers||{}).filter(([k,v])=>v&&triggers[k]).map(([k,v])=>triggers[k]+" ×"+v):[];
 $("status").innerHTML='<span>'+esc(s.note)+(hits.length?" · "+esc(hits.join("，")):"")+'</span>' +(live&&!busy?'<button id="stop">'+icon("stop")+'结束</button>':"");
 if($("stop"))$("stop").onclick=()=>api("stop",{}).then(status).catch(report);
}
async function start(overrides={}){
 if(busy||saving||!validNumbers())return;
 const rivals=opponents(),right=overrides.right||opts().right;
 if(!rivals.some(([id])=>id===right)){
  const [id,name]=rivals[0];
  confirmAction("调过的技能数值会同时影响"+template(right).doc.name+"。本次改由"+name+"陪练，保存的玩法保持原样。",()=>start({...overrides,right:id}),"换人试玩");
  return;
 }
 try{
  busy=true;refresh();
  const value=structuredClone(recipe);Object.assign(value.options,overrides);
  status(await api("start",binary({recipe:value},file)));
  toast("已送入独立试玩窗口，首次导入资源需要一些时间");
 }catch(e){busy=false;refresh();report(e)}
}
function help(){
 dialog('<h2>编辑指南</h2><h4>人物与技能</h4><p>从内置原型新建，或导入 .riftmod。点击下方任一招式，可以换成其他人物的招式，独立调整数值。双击滑块左侧的参数名恢复默认值。</p><h4>连招逻辑</h4><p>在「连招」选择触发时机并启用，切换「触发」「弹道」「命中」调整细节，也可从「招式库」套用示例。连招随着人物保存，导出单条 .riftskill 可用于其他人物。试招时右下角显示连招触发次数。</p><h4>外观与动作</h4><p>左右拖动可转身，点动作名预览，再点一次回到定姿。内置动作使用游戏模型渲染的固定机位。自定义 GLB 需内嵌纹理和动画，建议用 WebGL 2 浏览器。</p><h4>玩法与试玩</h4><p>在玩法页选择对手和规则，玩法可单独保存为 .riftmode。试玩会打开本机 Godot 窗口。WASD 移动，按住 Z 蓄力，松开出招，X 开大招。若调过借用技能的数值，请换其他对手。</p><h4>本地存储</h4><p>Ctrl S 保存，Ctrl Z 撤销，Ctrl Y 重做。文件位于 mods/characters。人物包在编辑器中导入和试玩，不改变正式版角色，也不会修改游戏存档。</p>');
}
async function boot(){
 all("[data-icon]").forEach(el=>el.insertAdjacentHTML("afterbegin",icon(el.dataset.icon)));
 conf=await api("config");templates=conf.templates;library=conf.library;
 $("version").textContent="v"+conf.version;
 $("find").oninput=shelf;$("new").onclick=()=>change(makeNew);
 $("help").onclick=help;$("undo").onclick=()=>historyMove(true);$("redo").onclick=()=>historyMove(false);
 $("load").onclick=()=>$("importFile").click();
 for(const [el,fn] of [["importFile",importData],["modelFile",modelData]])$(el).onchange=e=>{const f=e.target.files[0];e.target.value="";if(f)fn(f)};
 $("save").onclick=()=>save();$("play").onclick=()=>start();
 $("revert").onclick=()=>confirmAction("还原到上一次保存或载入的状态？",()=>{track();recipe=structuredClone(original.recipe);file=original.file;info=original.info;render()},"还原");
 $("export").onclick=async()=>{
  try{const name=hero().name;download(await api("export",binary({recipe},file),true),name+".riftmod");toast("已导出人物、造型、技能与玩法")}
  catch(e){report(e)}
 };
 all("[data-tab]").forEach(b=>b.onclick=()=>{
  if(b.dataset.tab==="logic"&&page==="skills")logicOpen(slot);
  else tab(b.dataset.tab);
 });
 document.querySelector(".close").onclick=closeDialog;
 document.addEventListener("keydown",e=>{
  if($("popup").open||(!e.ctrlKey&&!e.metaKey))return;
  const k=e.key.toLowerCase();
  if(k==="s"){e.preventDefault();save(e.shiftKey)}
  if((k==="z"||k==="y")&&!e.target.matches("input:not([type=range])")){
   e.preventDefault();historyMove(k==="z"&&!e.shiftKey);
  }
 });
 window.addEventListener("beforeunload",e=>{if(dirty){e.preventDefault();e.returnValue=""}});
 const query=new URLSearchParams(location.search),target=query.get("character");
 const found=library.find(x=>!x.mode&&x.id===target);
 if(found){
  try{init(await read(await api("load",{id:found.id},true)),found.id)}
  catch(e){init(builtin(0));report(e)}
 }else init(builtin(0));
 if(Object.hasOwn(triggers,query.get("logic")))logicOpen(query.get("logic"));
 else if(slots.includes(query.get("skill"))){slot=query.get("skill");tab("skills")}
 async function poll(){
  try{status(await api("status"))}
  catch{if(live||busy)toast("连接已断开，请重新打开人物编辑器",true)}
  finally{setTimeout(poll,live||busy?1000:12000)}
 }
 poll();
}
boot().catch(report);

