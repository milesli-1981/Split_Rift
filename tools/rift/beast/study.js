let plan=1,level=2,h=makeCast(plan,level,200),t=1.16,hero=200;
let auto=true, paused=false,speed=1,charging=false,held=0,markTime=0,marks=[];
let live=false,audioOn=false,dragging=null,moveDir=0,lastTime=0,opened=0;
const seek=el("seek"), bell=el("bell"), pause=el("pause"), autoBtn=el("auto");
const planButtons=[...document.querySelectorAll("[data-plan]")];
function show(note,string){if(note.textContent!==string)note.textContent=string}
function play(id,v){
  if(!audioOn)return;
  const src=el("snd-"+id);if(!src)return;
  src.volume=v;
  src.currentTime=0;
  src.play().catch(()=>{});
}
function press(b,is){b.setAttribute("aria-pressed",String(is))}
function setLoop(mode){auto=mode;press(autoBtn,auto)}
function freeze(state){
  paused=state;pause.classList.toggle("held",paused);
  pause.setAttribute("aria-label",paused?"继续":"暂停");
}
function buildCards(){
  const p=plans[plan];
  planButtons.forEach((b,i)=>press(b,i===plan));
  show(el("concept"),p.line);show(el("tactic"),p.how);
  el("skills").replaceChildren();
  p.skills.forEach(([name,what,kind],i)=>{
    const b=document.createElement("button");
    b.className="skill";
    b.setAttribute("data-level",i);
    b.setAttribute("aria-label",["一","二","三"][i]+"档 "+name+"　"+what);
    b.innerHTML="<canvas aria-hidden='true'></canvas><div><strong><i>"+["一","二","三"][i]+"</i>"+name+
      "</strong><em>"+what+"</em><small>"+ranks[i].toFixed(2)+" 秒　"+(i===0?"无消耗":costs[i]+" 灵力")+"</small></div>";
    el("skills").append(b);icon(b.querySelector("canvas"),kind);
    b.onclick=()=>choose(i);
  });
}
function syncCards(rank){
  [...el("skills").children].forEach((b,i)=>press(b,rank===i));
  show(el("tip"),plans[plan].skills[rank][5]);
}
function start(rank,options={}){
  if(charging)cancelHold();
  level=rank;
  if(plan===1&&level>0&&markTime>0&&marks.length){
    options={...options,marks:marks.slice(),markTime};
  }
  h=makeCast(plan,level,hero,options);
  marks=[];markTime=0;t=0;opened=0;
  freeze(false);syncCards(level);paint();
}
function select(i){
  if(!live)return;
  cancelHold();hero=200;plan=i;marks=[];markTime=0;moveDir=0;
  buildCards();setLoop(true);start(0);play("choose",.17);
}
function choose(i){
  if(!live)return;
  const same=i===level&&!auto;
  setLoop(false);
  if(same&&h.key===0&&t>.22&&t<.95&&!h.options.recall){
    const old=h;
    const next=makeCast(plan,level,h.x,{recall:t});
    for(let j=0;j<old.flights.length;j++){
      const f=old.flights[j],n=next.flights[j];
      const v=clamp((t-f.t)/f.len);
      const at=atCurve(f.p,f.ctrl,f.q,v);
      n.p=at;n.t=t;n.len=Math.max(.28,n.len+f.t-t);n.ctrl=bend(at,n.q,j*25-35,-38);
      next.hits[j].t=n.t+n.len;
    }
    h=next;freeze(false);play("soul_bell",.33);return;
  }
  if(same&&h.key===4&&t>.25&&t<1.87&&!h.options.stop){
    h.flights=h.flights.filter(f=>f.t+f.len<=t);
    h.hits=h.hits.filter(v=>v.t<=t);h.options.stop=true;
    h.sounds=h.sounds.filter(v=>v.t<=t);freeze(false);play("guard",.18);return;
  }
  if(same&&h.key===6){start(i,{bounces:h.waves[0].n===2?3:2});return}
  start(i);
}
function stateText(){
  let left=h.skill[3],right=h.skill[4];
  if(h.key===0&&h.options.recall)left="四狐合扑同一目标";
  if(h.key===3&&marks.length)left="羽印 × "+marks.length+"　"+markTime.toFixed(1)+" 秒";
  if(h.key===4&&!h.marks.length)left="无印 · 就近扑杀";
  if(h.key===4&&h.options.stop)left="收铃 · 停止余扑";
  if(h.key===5&&h.marks.length)left="同时扑向 "+h.marks.length+" 道印";
  if(h.key===5&&t>=1.4){
    const v=volley(t);
    right=t>4.49?"遮月后可反击":["探爪","横扫","双爪扑落"][v.k]+"　两侧各三枚";
  }
  if(h.key===6){
    const z=h.waves[0];
    left="来火已弹 "+z.n+" 次";
    if(t>z.t)left=z.caught?(z.convert?"第四击 · 转化":"第三击 · 反弹"):"甲面错开了";
    right=!z.caught?"未接到火球":z.convert?"专属追击越界":"仍是普通火球";
  }
  if(h.key===7&&t>1.04)left="收翅 · 回到主人身边";
  if(charging)left=held.toFixed(2)+" 秒　"+(charge(held)?plans[plan].skills[charge(held)-1][0]:"蓄力中");
  show(el("leftnote"),left);show(el("rightnote"),right);
}
function paint(){
  if(!live)return;
  if(h.key===3){
    marks=seals(h,t,opened);
    markTime=marks.length?Math.max(0,h.hits.find(v=>v.i===marks[0]).t+5-t-opened):0;
  }
  h.markAge=opened;
  render(h,t,hero,held);stateText();
  seek.value=Math.round(1000*t/h.duration);
  seek.style.setProperty("--pos",seek.value/10+"%");
  seek.setAttribute("aria-valuetext",t.toFixed(2)+" 秒");
}
function reposition(x){
  hero=clamp(x,40,360);
  if(h.key===7&&t<=2.17){
    const f=h.flights[1],oldX=f.q.x,alpha=clamp((t-f.t)/f.len);
    const old=h.hits.filter(it=>it.t<=t);
    // Re-aim the return leg without moving its current point. Recompute
    // future contacts on that exact path, keeping earlier hits intact.
    let ctrlX=mix(h.x,hero,.73);
    if(alpha>.015&&alpha<.972)
      ctrlX=clamp(f.ctrl.x-(hero-oldX)*alpha/(2*(1-alpha)),5,395);
    const next=makeCast(plan,level,h.x,{returnX:hero,ctrlX});
    const hit=new Set(old.filter(v=>v.t>=1.05).map(v=>v.i));
    next.hits=[...old,...next.hits.filter(v=>v.t>t&&!(v.t>=1.05&&hit.has(v.i)))];
    h=next;
  }
  paint();
}
function meter(){
  const rank=charge(held);
  bell.querySelector("i").style.width=clamp(held/3.45)*100+"%";
  show(bell.querySelector("b"),charging?(rank?["一","二","三"][rank-1]+"档 · 松手出招":"蓄力中"):"按住蓄力");
  [...el("charge").children].forEach((i,k)=>i.classList.toggle("hit",rank>k));
}
function beginHold(){
  if(!live||charging)return;
  charging=true;held=.0001;setLoop(false);meter();play("soul_bell",.18);
}
function cancelHold(){
  charging=false;held=0;meter();syncCards(level);
}
function release(){
  if(!charging)return;
  const n=charge(held);cancelHold();
  if(n)start(n-1);else{show(el("tip"),"短按保留给普攻。试招时按住到第一声铃响，或直接点选招式。");paint()}
}
function advance(dt){
  if(moveDir)reposition(hero+dt*moveDir*225);
  if(charging){
    const prev=charge(held);held=Math.min(3.45,held+dt);
    const rank=charge(held);
    if(rank!==prev){syncCards(rank-1);play("rank",.28)}
    if(h.key===3)opened+=dt;
    meter();paint();return;
  }
  if(paused)return;
  const before=t;
  t=Math.min(h.duration,t+dt*speed);
  if(auto&&h.key===7&&t>=.31&&t<=1.04)reposition(200+118*ease((t-.31)/.73));
  for(const s of h.sounds)if(s.t>before&&s.t<=t)play(s.id,s.v);
  if(t>=h.duration){
    if(auto){
      if(h.key===6&&!h.options.second){start(0,{bounces:3,second:true});return}
      if(h.key!==3){marks=[];markTime=0}
      hero=200;
      start((level+1)%3);return;
    }
    if(h.key===3&&markTime>0){
      opened+=dt*speed;
      if(!seals(h,t,opened).length){marks=[];freeze(true)}
    }else freeze(true);
  }
  paint();
}
function animate(clock){
  const dt=lastTime?Math.min(.1,(clock-lastTime)/1000):0;
  lastTime=clock;
  if(!document.hidden&&(charging||moveDir||!paused))advance(dt);
  requestAnimationFrame(animate);
}
function goBack(){
  if(charging)cancelHold();
  t=0;opened=0;freeze(false);paint();
}
planButtons.forEach((b,i)=>b.onclick=()=>select(i));
el("sound").onclick=()=>{audioOn=!audioOn;press(el("sound"),audioOn);play("soul_bell",.29)};
pause.onclick=()=>{if(t>=h.duration)goBack();else freeze(!paused)};
el("replay").onclick=()=>{setLoop(false);goBack()};
el("speed").onclick=()=>{speed=speed===1?.5:speed===.5?1.5:1;show(el("speed"),speed+"×")};
autoBtn.onclick=()=>{setLoop(!auto);if(auto){if(t>=h.duration)goBack();freeze(false)}};
seek.oninput=()=>{setLoop(false);freeze(true);t=Number(seek.value)*h.duration/1000;opened=0;paint()};
function point(e){
  const box=stage.getBoundingClientRect();
  return (e.clientX-box.left)/box.width*W*2;
}
stage.onpointerdown=e=>{
  if(point(e)>W)return;
  stage.setPointerCapture(e.pointerId);dragging=e.pointerId;
  setLoop(false);reposition(point(e));
};
stage.onpointermove=e=>{if(e.pointerId===dragging)reposition(point(e))};
stage.onlostpointercapture=()=>{dragging=null};
bell.onpointerdown=e=>{if(e.button!==0)return;e.preventDefault();bell.setPointerCapture(e.pointerId);beginHold()};
bell.onpointerup=release;bell.onpointercancel=cancelHold;
bell.onlostpointercapture=()=>{if(charging)cancelHold()};
bell.oncontextmenu=e=>e.preventDefault();
document.addEventListener("keydown",e=>{
  if(!live||e.ctrlKey||e.metaKey||e.altKey)return;
  if(e.code==="Space"){e.preventDefault();if(!e.repeat)beginHold();return}
  if(e.target===seek&&/Arrow/.test(e.code))return;
  if(e.code==="ArrowRight"||e.code==="ArrowLeft"){
    e.preventDefault();moveDir=e.code==="ArrowLeft"?-1:1;
    setLoop(false);return;
  }
  if(e.repeat)return;
  if(/^[123]$/.test(e.key))choose(Number(e.key)-1);
  if(["KeyA","KeyB","KeyC"].includes(e.code))select(e.code.charCodeAt(3)-65);
  if(e.code==="KeyP")pause.click();
});
document.addEventListener("keyup",e=>{
  if(e.code==="Space"){e.preventDefault();release()}
  if(e.code==="ArrowRight"||e.code==="ArrowLeft")moveDir=0;
});
window.addEventListener("blur",()=>{moveDir=0;if(charging)cancelHold()});
async function init(){
  await Promise.all([actor,sheet,back].map(img=>img.decode()));
  live=true;buildCards();syncCards(level);paint();
  el("loading").remove();
  requestAnimationFrame(animate);
}
init().catch(e=>{console.error(e);el("loading").textContent="图集读取失败，请重新生成试招页"});
