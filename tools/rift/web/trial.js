import {showClosing} from "./epilogue.js";
import {boot} from "./loader.js";
import {Battlefield, assets} from "./battlefield.js";
import {Sound} from "./sound.js";

const by=id=>document.getElementById(id);
const all=selector=>Array.from(document.querySelectorAll(selector));
const hidden=(id,state)=>{by(id).hidden=!!state;};
const get=(name,def)=>{try {const item=localStorage.getItem("rift."+name);return item===null?def:JSON.parse(item);}catch{return def;}};
const set=(name,value)=>{try {localStorage.setItem("rift."+name,JSON.stringify(value));}catch{}};
const sound=new Sound(get("sound",true));
const views=[new Battlefield(by("left"),0),new Battlefield(by("right"),1)];
const scenes=["peak","night","grove","chasm"];
const touch=()=>matchMedia("(pointer:coarse),(max-aspect-ratio:9/10)").matches;
const random=n=>Math.floor(Math.random()*n);
const option=(text,value)=>new Option(text,String(value));
const targets=["fight","pair","practice","attack","defend"];
let roster,selected=get("hero",4),rival=get("rival",-1),stage=get("stage",1),level=get("level",1);
let phase="loading",mode="solo",request="",current=null,popup="",automatic=get("auto",true);
let bombStock=-1,intro=0,toastTimer=0,appearance=0,battleID=0,previous="",openingRank=0;
let keys=new Set(),held=new Map(),stick=null,move=[0,0],taps=[0,0],bombs=[0,0],shake=[0,0],rank=0;
const scheme=[
  {left:["KeyA","ArrowLeft"],right:["KeyD","ArrowRight"],up:["KeyW","ArrowUp"],down:["KeyS","ArrowDown"],
   charge:["KeyZ","Space"],bomb:["KeyX"],shot:["KeyC"]},
  {left:["KeyJ"],right:["KeyL"],up:["KeyI"],down:["KeyK"],charge:["KeyU"],bomb:["KeyO"],shot:["KeyP"]}];

for(let j=0;j<19;j++){
  const el=document.createElement("i");
  el.style.cssText="left:"+((j*43)%106-9)+"%;animation-duration:"+(12+j%7*2.1)+"s;animation-delay:"+(-j*4.1)+"s";
  by("petals").append(el);
}
for(let i=0;i<4;i++) {
  const img=new Image();img.src="mirror.webp";img.alt="";by("discs").append(img);
}
function soundIcon(){
  by("sound").setAttribute("aria-pressed",String(sound.enabled));
  by("sound").querySelector("use").setAttribute("href",sound.enabled?"#i-sound":"#i-mute");
  by("sound").title=by("sound").ariaLabel=sound.enabled?"关闭声音":"打开声音";
}
function sync(){
  by("arena").textContent=roster.stages[stage];
  by("level").textContent=roster.levels[level];
  by("map").value=String(stage);
  by("difficulty").value=String(level);
  by("foe").value=String(rival);
  by("auto").checked=automatic;
  hidden("fire",automatic);
  by("duel").style.setProperty("--land","url("+scenes[stage]+".webp)");
}
function choose(index) {
  selected=index;
  set("hero",selected);
  all(".pick").forEach((b,i)=>b.setAttribute("aria-pressed",String(i===index)));
  by("hero").src="hero"+index+".webp";
  by("who").textContent=roster.names[index];
  by("epithet").textContent=roster.titles[index];
  by("special").textContent=roster.skills[index];
  by("avatar").textContent=roster.bosses[index];
  by("hint").textContent=roster.hint[index];
  hidden("discs",index!==4);
  by("figure").dataset.id=index;
  by("figure").classList.add("changing");
  clearTimeout(appearance);
  appearance=setTimeout(()=>by("figure").classList.remove("changing"),400);
  by("attack").textContent="放"+roster.bosses[index];
}
function reveal(data){
  if(phase==="error")return;
  roster=data;
  if(!roster.keys[selected])selected=4;
  if(!roster.stages[stage])stage=1;
  if(!roster.levels[level])level=1;
  if(!roster.names[rival])rival=-1;
  roster.names.forEach((name,i)=>{
    const el=document.createElement("button");
    const pic=new Image();pic.src="face"+i+".webp";pic.alt="";
    el.className="pick"; el.title=roster.tips[i]; el.append(pic,name);
    el.onclick=()=>choose(i);
    by("picks").append(el);
  });
  by("foe").add(option("随机",-1));
  for(const [field,items] of [["foe",roster.names],["map",roster.stages],["difficulty",roster.levels]])
    items.forEach((name,i)=>by(field).add(option(name,i)));
  choose(selected);sync();hidden("loading",true);
  targets.forEach(id=>by(id).disabled=false);
  phase="home";
}
function toast(text,ms=1700) {
  clearTimeout(toastTimer);
  by("toast").textContent=text;hidden("toast",!text);
  toastTimer=setTimeout(()=>hidden("toast",true),ms);
}
function clearMove() {
  move=[0,0];stick=null;
  by("stick").firstElementChild.style.transform="";
}
function clearInput(){
  clearMove();keys.clear();held.clear();rank=0;taps=[0,0];bombs=[0,0];shake=[0,0];
  all(".lit").forEach(el=>el.classList.remove("lit"));
}
function axes(i){
  const map=scheme[i],on=k=>map[k].some(code=>keys.has(code));
  const x=Number(on("right"))-Number(on("left")),y=Number(on("down"))-Number(on("up"));
  const charging=on("charge")||(i===0&&held.has("charge"));
  const shoot=automatic||taps[i]||on("shot")||(i===0&&held.has("fire"));
  const bits=(shoot?1:0)|(charging?2:0)|(bombs[i]?4:0)|(shake[i]?8:0);
  bombs[i]=shake[i]=taps[i]=0;
  return [x+(i?0:move[0]),y+(i?0:move[1]),bits];
}
function poll(){
  if(request){const payload=request;request="";return payload;}
  if(phase!=="play")return "";
  const use=rank; rank=0;
  return JSON.stringify(["play",...axes(0),...axes(1),use]);
}
function onFrame([lanes,fx]){
  if(!["start","play"].includes(phase))return;
  current=lanes;
  const stamp=performance.now(),s=lanes[0];
  for(let i=0;i<2;i++)views[i].render(lanes[i],fx,stamp);
  sound.cues(lanes,fx);
  if(phase==="start"){
    phase="play";
    if(openingRank){rank=openingRank;openingRank=0;}
  }
  if (intro && s.tick>=intro) {hidden("toast",true);intro=0;}
  const time=mode==="practice"||mode==="mirror"?"∞":s.seconds;
  if(previous!==time){by("clock").textContent=time;previous=time;}
  if(bombStock!==s.me.bombs){
    bombStock=s.me.bombs;
    by("bomb").disabled=bombStock===0;
    by("bomb").setAttribute("aria-label","大招，剩余 "+bombStock+" 次");
  }
  by("charge").classList.toggle("ready",s.me.tier>0);
  for(const v of fx)if(v[0]==="summon" && v[5] && (v[1]===1 || mode==="pair"))toast(roster.names[v[4]]+" · "+roster.bosses[v[4]],1050);
  if (s.winner>=0) {
    phase="end";clearInput();
    setTimeout(()=>{if(phase==="end"){sound.stop();show("end");}},610);
  }
}
function guide(){
  by("guide").innerHTML=mode==="pair"?
    "<i>左　WASD 移动　Z 蓄力　X 大招　C 射击</i><i>右　IJKL 移动　U 蓄力　O 大招　P 射击</i>":
    (mode==="practice"?"<i>点选招式</i>":"")+"<i><kbd>WASD</kbd> 移动</i><i><kbd>Z</kbd> 按住蓄力 · 松开出招</i>"+
    (automatic?"":"<i><kbd>C</kbd> 射击</i>")+"<i><kbd>X</kbd> 大招</i><i><kbd>Esc</kbd> 暂停</i>";
}
function start(kind,first=0,repeat=false){
  if (!roster || phase==="start")return;
  const id=++battleID;
  const other=kind==="mirror"?4:repeat && current?current[1].me.id:rival>=0?rival:(selected+1+random(5))%6;
  const heroes=[selected,other];
  popup="";by("dialog").close();hidden("top",true);hidden("home",true);hidden("duel",false);
  clearInput();current=null;phase="start";mode=kind;previous="";openingRank=first;
  by("duel").dataset.mode=mode;
  hidden("switchView",mode!=="practice");
  by("fields").classList.toggle("swap",mode==="practice" && first===3);
  hidden("skills",mode!=="practice");sync();guide();
  document.activeElement?.blur();
  for (const view of views)view.begin(roster,stage,mode);
  sound.start(stage,heroes);
  toast("布阵中",2600);
  const token=1+random(2147483646);
  Promise.race([assets(stage,heroes),new Promise(done=>setTimeout(done,1900))]).then(()=>{
    if(battleID!==id||phase!=="start")return;
    request=JSON.stringify(["start",selected,other,level,mode,token]);
    const lines={
      practice:first?roster.bosses[selected]+" · 三档":"点一、二、三试招",
      mirror:"金线锁定 · 横移避光",
      solo:roster.names[selected]+"　对　"+roster.names[other],
      pair:roster.names[selected]+"　对　"+roster.names[other]
    };
    toast(lines[mode],mode==="mirror"?1050:1460);
    intro=mode==="mirror"?61:87;
  });
}
function home(){
  battleID++;clearInput();sound.stop();request=JSON.stringify(["stop"]);phase="home";
  popup="";by("dialog").close();current=null;toast("");
  views.forEach(view=>view.clear());hidden("top",false);hidden("duel",true);hidden("home",false);sync();
}
function resume(){
  popup="";by("dialog").close();clearInput();sound.resume();phase="play";guide();
}
function paused(){
  if(phase==="play"){
    phase="pause";clearInput();sound.stop();show("pause");
  }
}
function dismiss(){
  if(popup==="pause")resume();
  else if(popup==="end")home();
  else {by("dialog").close();popup="";sync();}
}
function show(name){
  if(!roster)return;
  popup=name;
  const end=name==="end", pause=name==="pause", opts=name==="options";
  const hero=roster.names[selected],score=current?.[0],victor=score?.winner;
  by("dialog").classList.toggle("ending",end);
  by("paper").classList.toggle("coda",end);
  by("heading").textContent=pause?"暂歇":opts?"论剑设置":"斗法要诀";
  by("heading").removeAttribute("data-seat");
  hidden("options",!opts);hidden("autoline",!(opts||pause));
  hidden("musicline",!pause);by("music").checked=sound.enabled;
  const lines=by("instructions");
  const rule="<p><b>鉴光阵</b>　铜镜不可击破，弹道可以穿过。等金线锁定后离开光路。大招护身可躲光。两轮后自动收阵。</p>";
  const play=touch()?"拖动左边移动，长按蓄力，松开出招。点大招护身清场。":
    "方向键或 WASD 移动，按住 Z 或空格蓄力，松开出招。X 放大招，Esc 暂停。";
  const controls="<p>"+play+(automatic?" 已自动射击。":" 短按蓄力可普攻，"+(touch()?"按住射击连发。":"按住 C 连发。"))+"</p>";
  const hint="<p><b>"+hero+" · "+roster.skills[selected]+"</b>　"+roster.tips[selected]+" "+roster.rites[selected]+"</p>";
  if(opts)lines.innerHTML=touch()?"<p>触屏时拖动移动。关闭自动射击后，可以短按蓄力普攻，也可按住射击连发。</p>":"<p>同屏双人共用键盘。左方用 WASD 和 Z、X、C，右方用 IJKL 和 U、O、P。</p>";
  else if(end){
    const pair=mode==="pair";
    showClosing(lines,by("heading"),roster,[score.me,score.foe],victor,
      pair && victor<2?victor:0,pair?["左方","右方"]:["我方","对手"],score.end,()=>sound.ending());
  }else if(pause){
    lines.innerHTML=mode==="pair"?"<p>左方 WASD 移动，Z 蓄力，X 大招，C 射击。</p><p>右方 IJKL 移动，U 蓄力，O 大招，P 射击。</p>":
      (mode==="mirror"?rule:hint)+controls+(mode==="practice"?"<p>演武时体力、灵力和大招会回满。按 1、2、3 可直接试招。</p>":"");
  }else{
    lines.innerHTML=controls+"<p>击破精怪积累灵力，满 30 可蓄三档，也可点满头像外圈自动召唤。双方各一尊，无法击破或抵消，光环走完退场。火球反弹三次后，再次击破会化为最后出手者的专属攻击。</p>"+rule+hint+
      "<p><small>网页试玩 "+roster.version+"　·　老剑修配音 elevenlabs.io<br><a href='Godot-LICENSE.txt' target='_blank' rel='noopener'>Godot 许可</a>　<a href='MaShanZheng-OFL.txt' target='_blank' rel='noopener'>字体许可</a></small></p>";
  }
  const actions=by("commands");actions.replaceChildren();
  const button=(txt,run,bright=false)=>{
    const btn=document.createElement("button");
    btn.textContent=txt;btn.className="ink"+(bright?" primary":"");btn.onclick=run;actions.append(btn);
  };
  if(pause)button("继续",resume,true);
  if(pause||end){
    button(end?"再战":"重来",()=>start(mode,mode==="practice"?3:0,true),end);
    button("返回选角",home);
  }else button(opts?"确定":"知道了",dismiss,true);
  if(!by("dialog").open)by("dialog").showModal();
  actions.firstElementChild.focus({preventScroll:true});
}
function applyRank(tier){
  if(phase!=="play" || mode!=="practice")return;
  const p=current[0].me;
  if(p.cool>0 || p.stun || p.guard>0){toast("稍候再出招",630);return;}
  rank=tier;
  const button=by("skills").children[tier-1];button.classList.add("lit");
  setTimeout(()=>button.classList.remove("lit"),240);
}
function endedCharge(i) {
  if(!automatic && (!current || (!current[i].me.stringSet && current[i].me.tier===0)))taps[i]=1;
}
window.addEventListener("keydown",e=>{
  if(e.altKey||e.ctrlKey||e.metaKey)return;
  if(e.code==="Escape"){
    if(!e.repeat){if(popup)dismiss();else paused();}
    e.preventDefault();return;
  }
  if(popup==="end" && ["ArrowLeft","ArrowRight"].includes(e.code)){
    const target=by("instructions").querySelectorAll(".portrait-choice")[e.code==="ArrowLeft"?0:1];
    if(target){e.preventDefault();target.click();target.focus({preventScroll:true});}
    return;
  }
  if(phase!=="play"||popup)return;
  const code=e.code;
  if(/^Digit[123]$/.test(code)) {
    if(!e.repeat)applyRank(Number(code.at(-1)));
    e.preventDefault();return;
  }
  for (let i=0;i<(mode==="pair"?2:1);i++) {
    const map=scheme[i];
    if(!Object.values(map).some(keys=>keys.includes(code)))continue;
    e.preventDefault();
    if(e.repeat)return;
    keys.add(code);shake[i]=1;
    if(map.bomb.includes(code))bombs[i]=1;
    if(map.shot.includes(code))taps[i]=1;
  }
},true);
window.addEventListener("keyup",e=>{
  if(!keys.delete(e.code))return;
  e.preventDefault();
  scheme.forEach((map,i)=>{if(map.charge.includes(e.code))endedCharge(i);});
},true);
by("dialog").addEventListener("cancel",e=>{e.preventDefault();dismiss();});
by("dialog").onclick=e=>{if (e.target===by("dialog"))dismiss();};
by("close").onclick=dismiss;
by("setup").onclick=()=>show("options");
by("manual").onclick=()=>show("help");
by("retry").onclick=()=>location.reload();
by("fight").onclick=()=>start("solo");
by("pair").onclick=()=>start("pair");
by("practice").onclick=()=>start("practice");
by("attack").onclick=()=>start("practice",3);
by("defend").onclick=()=>start("mirror");
by("pause").onclick=paused;
by("switchView").onclick=()=>by("fields").classList.toggle("swap");
by("music").onchange=e=>{sound.set(e.target.checked);set("sound",sound.enabled);soundIcon();};
by("auto").onchange=e=>{automatic=e.target.checked;set("auto",automatic);sync();};
by("difficulty").onchange=e=>{level=Number(e.target.value);set("level",level);sync();};
by("map").onchange=e=>{stage=Number(e.target.value);set("stage",stage);sync();};
by("foe").onchange=e=>{rival=Number(e.target.value);set("rival",rival);sync();};
by("sound").onclick=()=>{sound.set(!sound.enabled);set("sound",sound.enabled);soundIcon();};
by("full").onclick=async()=>{
  try{
    if (document.fullscreenElement)await document.exitFullscreen();
    else await document.documentElement.requestFullscreen();
  }catch{hidden("full",true);}
};
document.addEventListener("fullscreenchange",()=>by("full").querySelector("use").setAttribute("href",document.fullscreenElement?"#i-small":"#i-full"));
hidden("full",!document.fullscreenEnabled);
by("duel").addEventListener("contextmenu",e=>e.preventDefault());
by("duel").addEventListener("pointerdown",e=>{
  if(phase!=="play"||e.target.closest("button")||stick||e.button!==0)return;
  stick={id:e.pointerId,x:e.clientX,y:e.clientY};
  by("duel").setPointerCapture(e.pointerId);
  shake[0]=1;e.preventDefault();
});
by("duel").addEventListener("pointermove",e=>{
  if(stick?.id!==e.pointerId)return;
  const dx=e.clientX-stick.x,dy=e.clientY-stick.y,dist=Math.hypot(dx,dy);
  const radius=Math.min(48,Math.max(24,by("left").clientWidth*.083));
  const extent=Math.max(radius,dist);
  move=[dx/extent,dy/extent];
  if(dist>radius) {stick.x=e.clientX-move[0]*radius;stick.y=e.clientY-move[1]*radius;}
  by("stick").firstElementChild.style.transform="translate("+(move[0]*84)+"%,"+(move[1]*84)+"%)";
});
for(const event of ["lostpointercapture","pointercancel","pointerup"])by("duel").addEventListener(event,e=>{
  if(stick?.id===e.pointerId)clearMove();
});
for(const key of ["bomb","fire","charge"]) {
  const button=by(key);
  button.onpointerdown=e=>{
    if(phase!=="play" || held.has(key))return;
    e.preventDefault();e.stopPropagation();
    held.set(key,e.pointerId);button.setPointerCapture(e.pointerId);
    button.classList.add("lit");shake[0]=1;
    if(key==="bomb")bombs[0]=1;
    if(key==="fire")taps[0]=1;
  };
  for(const event of ["lostpointercapture","pointercancel","pointerup"])button.addEventListener(event,e=>{
    if(held.get(key)!==e.pointerId)return;
    held.delete(key);button.classList.remove("lit");
    if(key==="charge" && event==="pointerup")endedCharge(0);
  });
}
all("#skills button").forEach(button=>button.onclick=()=>{applyRank(Number(button.dataset.rank));button.blur();});
window.addEventListener("blur",paused);
document.addEventListener("visibilitychange",()=>{if(document.hidden)paused();});
window.addEventListener("pagehide",()=>sound.stop());
soundIcon();targets.forEach(id=>by(id).disabled=true);
function error(message){
  console.error(message);
  phase="error";clearInput();sound.stop();
  by("dialog").close();hidden("duel",true);hidden("top",true);hidden("home",false);
  targets.forEach(id=>by(id).disabled=true);
  by("loading").className="err";hidden("loading",false);hidden("retry",false);
  by("loadingText").textContent=message;
  by("loading").querySelector("progress").hidden=true;
}
boot(by("engine"),{boot:reveal,poll,frame:onFrame},
  (fraction,label)=>{by("loadingText").textContent=label;by("loading").querySelector("progress").value=100*fraction;},error);
