// This is a deterministic skill sketch. It never imports or writes a match.
const TAU=Math.PI*2, W=400, H=500, PILOT=403, ENEMY=398;
const clamp=(x,a=0,b=1)=>Math.max(a,Math.min(x,b));
const mix=(a,b,t)=>a+(b-a)*t;
const ease=t=>clamp(t)**2*(3-2*clamp(t));
const planNames=["听铃换兽","群兽合猎","守势反击"];
const plans=[
 {line:"听场面换兽",how:"边路有漏怪就分猎，敌群压成一列再放白虎。",
  skills:[
   ["赤狐分猎","四狐追漏怪","fox","四路分猎","本档不过界","再点一档，四狐会放弃分猎，合扑正前方。"],
   ["双鹤交剪","合翼剪开中路","crane","双鹤剪开身前","三枚长翎交错落下","先移到精英脚下再放。双鹤在松手那一列交剪。"],
   ["白虎破阵","沿一列贯穿","tiger","白虎贯穿一列","白痕合拢后侧移","留意白虎两侧漏过的敌人。短蓄追散怪有时更合算。"]]},
 {line:"先点名，再追猎",how:"游隼留印五秒。接白虎逐个追，接白狐同时扑。",
  skills:[
   ["游隼点名","连点三道羽印","hawk","按顺序留下羽印","本档不过界","拖到一侧放隼，再换边放二档。白虎依然会先扑有印的目标。"],
   ["白虎循印","依羽印连扑","tiger","白虎循印连扑","三次爪风锁定脚下","连扑时再点二档可以收招。没有羽印时，白虎先扑离正前方最近的目标。"],
   ["九尾吞月","齐扑或扫扇面","moon","白狐扫清扇面","双火各放三枚","先放一档再接三档，比较有印和无印的落点。法相随后依次探爪、横扫、扑落。"]]},
 {line:"借来火还击",how:"看准来火接一枚，回翎跟着你飞，双蛟逼人走位。",
  skills:[
   ["灵龟听潮","只接正面一枚","turtle","甲面只接一枚","回击按火球归属结算","点一档切换已反弹次数。已弹三次的火球，再击中才转成你的专属进攻。"],
   ["朱鸟回翎","去回各扫一次","bird","回翎追随主人","三支赤翎先散后合","朱鸟出手后拖动御兽师，折返的火羽会斜穿另一列。"],
   ["双蛟夹江","双路斜掠","dragon","两岸同时扫过","跟着水痕间的缺口走","两首共用一条耐久。看两侧水痕收拢，安全处每轮都会平移。"]]}
];
const colors={fox:"#ffb06c",crane:"#ffe7bb",tiger:"#ffe0a0",hawk:"#b6edda",moon:"#a6e3ff",turtle:"#90f0c5",bird:"#ff8265",dragon:"#6de0d5"};
const ranks=[1.15,2.30,3.45], costs=[0,20,30];
const pack=[
 {x:71,y:272,id:3},{x:323,y:276,id:1},{x:203,y:180,id:4},
 {x:110,y:108,id:0},{x:295,y:114,id:2},{x:202,y:311,id:1},
 {x:58,y:194,id:2},{x:351,y:188,id:0}
];
const RELEASE=.26, DUR=[3.12,4.05,6.24], beats=[1.91,2.96,4.12];
const pt=(x,y)=>({x,y});
function atCurve(a,b,c,t) {
  t=clamp(t);
  return pt((1-t)**2*a.x+2*t*(1-t)*b.x+t*t*c.x,(1-t)**2*a.y+2*t*(1-t)*b.y+t*t*c.y);
}
function line(a,b,t){return pt(mix(a.x,b.x,t),mix(a.y,b.y,t))}
function bend(a,b,d=0,lift=0){return pt((a.x+b.x)/2+d,(a.y+b.y)/2+lift)}
function charge(time){
  return ranks.reduce((n,s)=>n+(time+1e-6>=s?1:0),0);
}
function orderAt(x){
  const weight=p=>Math.hypot(p.x-x,(p.y-382)*.54);
  return pack.map((p,i)=>i).sort((a,b)=>weight(pack[a])-weight(pack[b]));
}
function pulse(when,lo,hi){return ease(when/lo)*(1-ease((when-lo)/(hi-lo)))}
function volley(t){
  const wind=.46, recoil=.32;
  let k=0;
  while(k<2 && t>=beats[k+1]-wind)k++;
  const at=t-beats[k];
  let f=Math.floor(t*6)%4;
  if(at>=-wind && at<0)f=4+Math.min(10,Math.floor((at+wind)/wind*11));
  if(at>=0&&at<recoil)f=15+Math.min(4,Math.floor(at/.058));
  return {k,at,frame:k*20+f};
}
function makeCast(plan,level,x,options={}){
  const key=3*plan+level;
  const x0=clamp(x,40,360);
  const a=pt(x0,PILOT-30);
  const target=orderAt(x0);
  const marks=options.marks||[], ordered=marks.concat(target.filter(i=>!marks.includes(i))).slice(0,3);
  const flights=[],hits=[],sounds=[],waves=[];
  const skill=plans[plan].skills[level],ink=colors[skill[2]];
  function sound(t,id,v=.27){sounds.push({t,id,v})}
  sound(.04,"soul_bell",.26);
  sound(RELEASE,["art3","pass_water","moon"][level],.26);
  function hit(t,i,how="strike",color=ink,count=1){
    hits.push({t,i,how,color,count});
  }
  function fly(kind,t,len,p,q,dx,dy,scale=1,turn=0,dest=-1,alpha=1){
    const ctrl=bend(p,q,dx,dy);
    const f={t,len,kind,p,q,ctrl,scale,turn,dest,alpha};
    flights.push(f);
    return f;
  }
  function along(f,w){
    const seen=new Set();
    for(let s=0;s<=70;s++){
      const v=atCurve(f.p,f.ctrl,f.q,s/70);
      pack.forEach((p,i)=>{
        if(!seen.has(i)&&Math.hypot(p.x-v.x,p.y-v.y)<w+(i===2?14:0)){
          hit(f.t+f.len*s/70,i);
          seen.add(i);
        }
      });
    }
  }
  if(key===0){
    const aim=options.recall==null?[0,1,6,7]:[target[0],target[0],target[0],target[0]];
    for(let i=0;i<4;i++) {
      const j=aim[i],start=RELEASE+i*.045;
      const end=options.recall==null?.96+.158*i:1.12+.039*i;
      fly("fox",start,end-start,a,pack[j],[-84,84,-91,91][i],i<2?-58:3,.72,0,j);
      hit(end,j);
    }
  }else if(key===1){
    for(const s of [-1,1]){
      const hinge=pt(x0,193),open=pt(clamp(x0+s*164,19,381),262);
      const far=pt(clamp(x0-s*163,10,390),54);
      along(fly("crane",RELEASE,.49,a,open,s*59,23,1.12),42);
      along(fly("crane",.75,.43,open,hinge,s*7,-15,1.12),39);
      along(fly("crane",1.18,.52,hinge,far,-s*39,-6,1.12),42);
    }
  }else if(key===2){
    along(fly("tiger",.41,.89,a,pt(x0,18),0,0,1.74),61);
  }else if(key===3){
    let last=a;
    for(let i=0;i<3;i++){
      const j=target[i],start=RELEASE+i*.366;
      fly("hawk",start,.366,last,pack[j],i===0?-51:48*(i%2?1:-1),-71,1.07,0,j);
      hit(start+.366,j,"mark");
      last=pack[j];
    }
    fly("hawk",1.358,.65,last,pt(363,-24),57,31,.88);
  }else if(key===4){
    let last=a;
    for(let i=0;i<3;i++){
      const j=ordered[i],start=.36+i*.525;
      const f=fly("tiger",start,.46,last,pack[j],i===0?-31:49*(i%2?1:-1),-61,1.16,0,j);
      const offset=hits.length;
      along(f,29);
      // The pounce target takes one claw hit at landing. Other prey only take the pass-through.
      for(let k=hits.length-1;k>=offset;k--)if(hits[k].i===j)hits.splice(k,1);
      hit(start+.46,j,"claw",ink,2);
      last=pack[j];
    }
  }else if(key===5){
    if(marks.length){
      for(let i=0;i<marks.length;i++){
        const j=marks[i];
        fly("spirit",.43,.72,a,pack[j],76*(i-1),-51,.92,0,j);
        hit(1.15,j,"burst",ink,2);
      }
    }else{
      for(const s of [-1,0,1]){
        fly("spirit",.4,.93,a,pt(clamp(x0+s*213,-9,409),64),s*47,-73,1.15);
      }
      pack.forEach((p,i)=>{
        if(Math.abs(p.x-x0)<(PILOT-p.y)*.74+15)hit(.48+.9*(375-p.y)/338,i,"burst",ink,2);
      });
    }
  }else if(key===6){
    // The shield starts on release and tests the front only.
    const n=options.bounces??2;
    const contact=.689;
    const caught=Math.abs(x0-200)<=58 && contact>=RELEASE && contact<RELEASE+.55;
    waves.push({t:contact,kind:"ball",caught,n,convert:caught&&n>=3});
    if(caught)sound(contact,"repel",.28);
  }else if(key===7){
    along(fly("bird",RELEASE,.79,a,pt(x0,44),0,-1,1.23),39);
    const ret=fly("bird",1.05,1.12,pt(x0,44),pt(options.returnX??x0,PILOT-16),0,1,1.36);
    ret.ctrl.x=options.ctrlX??mix(x0,ret.q.x,.73);
    along(ret,39);
  }else if(key===8){
    for(const s of [-1,1]){
      along(fly("dragon",.34,.98,pt(clamp(x0+s*37,20,380),364),pt(200+s*153,43),s*118,8,1.16),52);
    }
  }
  if(level===1)for(const s of [-1,0,1])waves.push({t:.67+.244*(s+1),kind:"special",s});
  if(level===1)waves.push({t:1.41,kind:"orb"});
  if(level===2){
    for(const s of [-1,1])waves.push({t:.33+.186*(s+1),kind:"chase",s});
    beats.forEach((t,i)=>{
      waves.push({t,kind:["lane","fan","gate"][plan],i});
      sound(t,plan===2?"pass_water":plan===0?"guard":"moon",.19);
    });
  }
  hits.sort((a,b)=>a.t-b.t);
  let impact=-1;
  for(const h of hits)if(h.t-impact>.13){sound(h.t,"strike",.14);impact=h.t}
  return {plan,level,key,x:x0,skill,ink,marks,ordered,flights,waves,hits,sounds,options,duration:DUR[level]};
}
function seals(c,t,extra=0){
  if(c.key!==3)return [];
  return c.hits.filter(h=>h.t<=t&&t+extra<h.t+5).map(h=>h.i);
}
function foe(c,i,t){
  const life=i===2?4:1;
  const events=c.hits.filter(h=>h.i===i&&h.t<=t);
  let hp=life,died=Infinity,flash=0,mark=0;
  for(const h of events){
    if(hp<=0)break;
    if(h.how==="mark")mark=t+(c.markAge||0)<h.t+5?1+c.hits.indexOf(h):0;
    else hp-=h.count;
    flash=Math.max(flash,1-clamp((t-h.t)/.25));
    if(hp<=0)died=h.t;
  }
  if(c.marks.length&&t<2.1&&t<(c.options.markTime??5)&&!events.length)
    mark=1+c.marks.indexOf(i);
  return {hp,life,died,flash,mark};
}
