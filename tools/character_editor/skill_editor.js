"use strict";
// A character owns at most one extra cast per event. The diagram is illustrative.
// Validation, defaults and numeric limits come from the same schema as the simulator.
const triggers={normal:"普攻发射",charge:"蓄力释放",extra:"二档追击",boss:"三档法相",bomb:"大招清场",hit:"武器命中",kill:"击杀小怪",reflect:"火球反击"};
const triggerNotes={
 normal:"按普攻发射次数计数，长按连射也生效。",charge:"按实际放出的档位计数。二档与三档也可分别触发追击与法相连招。",
 extra:"二档蓄力放出时，在自己这边追加一次出招。",boss:"三档蓄力放出时触发，原有法相保留。",
 bomb:"等大招清场动作命中时触发。",hit:"原招式每命中一个有效目标计一次，包含破甲。",
 kill:"击杀普通小怪时触发，连招自身造成的击杀不会再触发。",reflect:"击破火球并将其打回或转化时触发。可用自由演武练习。"
};
const pathNames={straight:"平行",fan:"扇形",ring:"环形",wave:"波形"};
const logicTabs={when:"触发",flight:"弹道",impact:"命中",more:"招式库"};
const shotNames=["飞剑","冥火","灵符","灵弹","錾击","琴音"];
const combos=[
 ["萤火追风","每三次普攻追加三枚追踪冥火","normal",{every:3,style:1,count:3,spread:40,speed:820,homing:210}],
 ["青丘逐月","蓄力后扇射五枚灵弹，唤两只灵狐合猎","charge",{style:3,count:5,spread:74,homing:90,summon:2,chain:2,reach:210,cooldown:1}],
 ["霜刃分光","二档并发两柄飞剑，命中各分裂三柄","extra",{path:"straight",style:0,count:2,damage:2,split:3,speed:1150}],
 ["焚天环","大招清场时环射九枚爆裂符","bomb",{path:"ring",style:2,count:9,damage:3,speed:620,blast:142}],
 ["回澜","反弹火球后追加三重曲折琴音","reflect",{path:"wave",style:5,count:3,chain:3,reach:230,speed:760}]
];
let logicEvent="normal",logicTab="flight";
function logicBase(event){
 return {...conf.skill_defaults,enabled:false,style:templates.indexOf(template(hero().skills[event]||hero().skills.normal))};
}
function combo(){return hero().logic[logicEvent]||logicBase(logicEvent)}
function logicOpen(event,part="flight"){
 logicEvent=event;logicTab=part;tab("logic");
}
function setCombo(event,rule){
 track();hero().logic[event]=rule;logicOpen(event);
}
function offerCombo(event,rule){
 const apply=()=>setCombo(event,rule);
 if(Object.hasOwn(hero().logic,event))confirmAction("这会替换「"+triggers[event]+"」下已有的连招，其他招式不受影响。",apply,"替换这条");
 else apply();
}
function editRule(k,v){
 // The calling control took a history snapshot before this mutation.
 const logic=hero().logic;
 if(!logic[logicEvent])logic[logicEvent]={...logicBase(logicEvent),enabled:true};
 logic[logicEvent][k]=v;
}
function summarizeRule(r){
 const hit=[r.homing&&"追踪",r.split&&"分裂 ×"+r.split,r.blast&&"爆炸",r.chain&&"连锁 ×"+r.chain,r.summon&&"召狐 ×"+r.summon].filter(Boolean);
 const when=(logicEvent==="charge"&&r.tier?["","一档","二档","三档"][r.tier]:"")+triggers[logicEvent];
 return (r.every>1?"每 "+r.every+" 次":"")+when+" → "+r.count+" 枚"+pathNames[r.path]+shotNames[r.style]+(hit.length?" · "+hit.join(" · "):"");
}
function syncLogic(){
 if(page!=="logic"||!$("diagram"))return;
 const r=combo(), saved=hero().logic;
 $("logicOn").checked=r.enabled;
 $("enabledCount").textContent=Object.values(saved).filter(x=>x.enabled).length+" / 8 已启用";
 $("logicSummary").textContent=summarizeRule(r);
 $("logicPreview").classList.toggle("off",!r.enabled);
 $("logicOff").textContent=saved[logicEvent]?"当前连招已关闭":"开启或调节参数可添加连招";
 $("trySkill").disabled||=!r.enabled;
 $("eraseCombo").disabled=!saved[logicEvent];
 $("saveCombo").disabled=!saved[logicEvent];
 for(const o of $("event").options)o.textContent=(saved[o.value]?.enabled?"◆  ":"")+triggers[o.value];
 if($("rangeReach"))$("rangeReach").hidden=!r.chain;
 if($("rangeSpread"))$("rangeSpread").hidden=r.path!=="fan"||r.count<2;
 window.skillDiagram?.update({...r});
}
function logicEditor(ed){
 const event=logicEvent,r=combo();
 const knob=(k,label,unit="",tip="")=>{
  const [lo,hi,step,def]=conf.skill_limits[k];
  return range(label,r[k],v=>editRule(k,v),lo,hi,step,unit,def,tip);
 };
 const numberList=(k,label,items)=>select("logic_"+k,label,items.map((name,n)=>[n,name]),r[k]);
 let settings="";
 if(logicTab==="when"){
  settings=hint(triggerNotes[event])+
   (event==="charge"?numberList("tier","适用档位",["任意档位","仅一档","仅二档","仅三档"]):"")+
   knob("every","每几次触发","次","1 为每次，3 为第 3、6、9 次")+
   knob("cooldown","冷却时间","秒")+knob("summon","召唤灵狐","只")+
   hint("连招会随原招一同施放。召唤数量设为 0 即关闭。");
 }else if(logicTab==="flight"){
  settings=pill(pathNames,r.path,"paths")+
   numberList("style","弹体外观",shotNames)+knob("count","每次数量","枚")+
   '<div id="rangeSpread">'+knob("spread","扇形开角","°")+'</div>'+
   knob("speed","飞行速度","px/s")+knob("homing","追踪转速","°/s","0 为不追踪，越大转弯越快")+
   hint("追踪转速为 0 时按原方向飞行。伤害、分裂和连锁在「命中」调整。");
 }else if(logicTab==="impact"){
  settings=knob("damage","单发伤害","点")+knob("split","分裂数量","枚")+
   knob("blast","爆炸半径","px")+knob("chain","连锁目标","个")+
   '<div id="rangeReach">'+knob("reach","连锁距离","px")+'</div>'+
   hint("分裂、爆炸和连锁可同时开启，设为 0 即关闭。衍生攻击不会反复触发连招。");
 }else{
  settings=hint("选择一种搭配，套用到相应触发时机。可以再改参数。")+
   combos.map(([name,note,event],i)=>'<button class="formula light" data-formula="'+i+'"><b>'+name+'</b><small>'+triggers[event]+'</small><span>'+note+'</span></button>').join("");
 }
 ed.innerHTML='<div class="line logicBar"><select id="event" aria-label="连招触发时机">'+Object.entries(triggers).map(([k,n])=>'<option value="'+k+'" '+(k===event?'selected':'')+'>'+n+'</option>').join("")+
  '</select><label class="switch"><input id="logicOn" type="checkbox">启用</label><button class="primary" id="trySkill">'+icon("play")+'试招</button></div>'+
  '<div id="logicPreview"><canvas id="diagram" aria-label="连招弹道示意"></canvas><span id="logicOff"></span><div id="logicSummary"></div></div>'+
  '<div class="line layoutHint"><small>弹道示意</small><small id="enabledCount"></small></div>'+
  pill(logicTabs,logicTab,"ruleTabs")+'<div id="logicSettings">'+settings+'</div>'+
  '<div class="line logicTools"><button class="subtle" id="saveCombo">'+icon("out")+'导出连招</button><button id="eraseCombo" class="warn">移除此条</button></div>';
 $("event").onchange=e=>logicOpen(e.target.value,logicTab==="more"?"flight":logicTab);
 $("logicOn").onchange=e=>{track();editRule("enabled",e.target.checked);refresh()};
 $("trySkill").onclick=()=>start({mode:"practice",tier:({charge:combo().tier||1,extra:2,boss:3,bomb:4})[event]||0,auto:true});
 bindPill("ruleTabs",k=>{logicTab=k;tab("logic")});
 if($("paths"))bindPill("paths",k=>{
  track();editRule("path",k);
  all("button",$("paths")).forEach(b=>b.classList.toggle("on",b.dataset.value===k));
  refresh();
 });
 for(const k of ["style","tier"])if($("logic_"+k))$("logic_"+k).onchange=e=>{track();editRule(k,+e.target.value);refresh()};
 for(const b of all("[data-formula]",ed))b.onclick=()=>{
  const [,,which,values]=combos[+b.dataset.formula];offerCombo(which,{...conf.skill_defaults,...values});
 };
 $("eraseCombo").onclick=()=>confirmAction("移除「"+triggers[event]+"」的附加连招？原有技能会保留。",()=>{
  track();delete hero().logic[event];editor();refresh();
 },"移除");
 $("saveCombo").onclick=async()=>{
  try{
   const value=await api("check-skill",{format:"split-rift.skill/1",event,rule:combo()});
   download(new Blob([JSON.stringify(value,null,2)]),hero().name+"·"+triggers[event]+".riftskill");
   toast("已导出，可从顶栏导入到其他人物");
  }catch(e){report(e)}
 };
 window.skillDiagram?.mount($("diagram"),{...r});
}
