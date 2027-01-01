import {closingImage} from "./board.js";

// Shared by the offline trial and the second seat of a LAN duel. Sides,
// not character ids, identify the selected performance in a mirror match.
// Decode only the selected seat's animation frames. The final painting
// is an independent fallback on slow phones or with reduced motion enabled.
function trip(scene,picture,hero,caption,prepare) {
  if(matchMedia("(prefers-reduced-motion: reduce)").matches)return;
  const sheet=closingImage(hero,true);
  const play=prepare?.();
  const duration=[3120,2480,1840,1840,1840,1840][hero];
  const columns=hero<2?8:7, count=hero===0?56:hero===1?48:35;
  const cues=[
    [500,["jian_draw","cloth","crackle","strike","iron","qin_press"][hero],.31,[1.34,1.54,1.18,1.22,1.28,.81][hero]],
    [500+(duration-500)*[.57,.39,.176,.473,.637,.407][hero],
     ["sheath","veil_open","thunder","soul_bell","sword_wind","break"][hero],.28,[1.61,1.35,1.22,1.36,.84,1.41][hero]],
    [duration,["frost","wave","fall","leaf","iron","qin_slide"][hero],.44,[.78,1.28,1.42,1.14,.71,1.5][hero]]
  ];
  if(hero===0)cues.push([1310,"jian_pair",.18,1.29],[2190,"break",.14,1.43]);
  if(hero===5)for(let j=0;j<3;j++)cues.push([1382+j*97,"pluck",.17,1.39-.27*j]);
  const canvas=document.createElement("canvas");
  const c=canvas.getContext("2d",{alpha:false});
  if(!c)return;
  canvas.width=272;canvas.height=306;
  canvas.setAttribute("aria-hidden","true");
  scene.append(canvas);
  canvas.style.visibility="hidden";
  caption.hidden=true;
  const requested=performance.now();
  let begun=0;
  let last=-1;
  function frame(now) {
    if(!canvas.isConnected||!scene.getClientRects().length) return;
    // Starting the clock before the atlas decodes skips the very blow
    // which explains the rest of the gag on a slower device.
    if(!begun && sheet.naturalWidth)begun=now;
    const elapsed=begun?Math.max(0,now-begun):0, n=Math.min(count-1,Math.floor(elapsed*count/duration));
    if(play)for(const cue of cues)if(!cue.done && elapsed>=cue[0]){
      cue.done=true;
      if(elapsed-cue[0]<210)play(cue[1],cue[2],cue[3]);
    }
    if((elapsed>=duration && picture.complete) || elapsed>=duration+710 ||
       (!begun && now-requested>1150) || (sheet.complete&&!sheet.naturalWidth)){
      canvas.remove();caption.hidden=false;
      return;
    }
    if (n!==last && sheet.naturalWidth) {
      c.drawImage(sheet,(n%columns)*272,Math.floor(n/columns)*306,272,306,0,0,272,306);
      canvas.style.visibility="";
      last=n;
    }
    requestAnimationFrame(frame);
  }
  requestAnimationFrame(frame);
}
export function showClosing(container,title,roster,players,winner,initial,seats,finish,prepare) {
  const draw=winner===2;
  const timed=!draw && finish==="time";
  const loss=timed?"惜败":"惨败";
  const page=container.parentElement;
  page.classList.add("coda");
  const node=(tag,css,value)=>{
    const n=document.createElement(tag);
    if(css)n.className=css;
    if(value!=null)n.textContent=value;
    return n;
  };
  const scene=node("figure","last-scene"),caption=node("figcaption");
  const lineup=node("div","duelists");
  const ledger=node("dl","fight-ledger");
  const options=players.map((p,i)=>{
    const target=node(draw?"span":"button","portrait-choice");
    if(!draw){
      target.type="button";
      target.addEventListener("click",()=>choose(i));
      target.setAttribute("aria-label",seats[i]+" · "+roster.names[p.id]+" · "+(winner===i?"胜":loss));
    }
    target.classList.toggle("won",i===winner);
    target.append(node("small","",seats[i]+(i===winner?" · 胜":"")),node("span","",roster.names[p.id]));
    lineup.append(target);
    return target;
  });
  lineup.setAttribute("aria-label","切换结局");
  for(const [label,read] of [
    ["总分",p=>p.score], ["连爆加分",p=>"+"+(p.bonus??0)], ["剩余生命",p=>p.hp],
    ["击破",p=>p.kills], ["最高连击",p=>p.best], ["最高连爆",p=>p.depth>1?p.depth+" 重":"—"],
    ["反弹 / 转化",p=>p.returns+" / "+(p.converted??0)], ["施法",p=>p.casts]
  ]) {
    const row=node("div");
    row.append(node("dt","",label),...players.map(p=>node("dd","",read(p))));
    ledger.append(row);
  }
  title.setAttribute("aria-live","polite");
  page.classList.toggle("draw",draw);
  page.classList.remove("outscored");
  container.replaceChildren(scene,lineup,ledger);
  if(!draw) container.append(node("div","other-ending","轻点名字，查看另一方的结局"));
  let selected=-1;
  function choose(index) {
    if (selected===index) return;
    selected=index;
    const hero=players[index].id,won=index===winner;
    const who=roster.names[hero];
    page.classList.toggle("elegy",!won && !draw);
    if(draw) {
      title.textContent="平分秋色";
      title.removeAttribute("data-seat");
      scene.replaceChildren(node("span","harmony","和"));
      return;
    }
    options.forEach((option,i)=>option.setAttribute("aria-pressed",String(index===i)));
    title.textContent=won?"胜":loss;
    page.classList.toggle("outscored",timed && !won);
    title.setAttribute("data-seat",seats[index]);
    scene.classList.toggle("plain",!won&&!timed);
    const picture=closingImage(hero);
    picture.alt=who+" · "+title.textContent;
    const line=(won?roster.salute:timed?roster.timeLoss:roster.farewell)?.[hero];
    caption.textContent=line||who;
    caption.hidden=false;
    scene.replaceChildren(picture,caption);
    scene.onclick=null;
    if(won || timed)prepare?.();
    if(!won&&!timed){
      scene.onclick=()=>{ if(!scene.querySelector("canvas"))trip(scene,picture,hero,caption,prepare); };
      trip(scene,picture,hero,caption,prepare);
    }
    // The actual score and navigation stay usable if a deployed host
    // serves an old asset bundle or the player goes offline.
    const lost=()=>{
      if(scene.firstChild===picture){
        caption.hidden=false;
        scene.onclick=null;
        scene.replaceChildren(node("span","harmony",who),caption);
      }
    };
    picture.onerror=lost;
    if(picture.complete&&!picture.naturalWidth)lost();
  }
  choose(initial);
}
