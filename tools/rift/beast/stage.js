const stage=el("stage"), g=stage.getContext("2d");
function scenery(c,t,right){
  const w=back.width,h=back.height;
  const srcW=Math.min(w,h*W/H*.93),srcH=srcW*H/W;
  const origin=(w-srcW)*.52;
  c.drawImage(back,origin,(h-srcH)*(.52+.42*cos(.21*t+.9*right)),srcW,srcH,0,0,W,H);
  c.fillStyle=grad(c,0,0,0,H,"#04142275",right?"#07111a60":"#061c2363","#0d172ccd");c.fillRect(0,0,W,H);
  for(let i=0;i<29;i++){
    const x=(i*113+21*sin(t+i)+157*right+60)%W;
    const y=(i*63+46*t+right*28)%H;
    ray(c,[pt(x,y),pt(x-1,y+3+(i%6))],i%7?"#c0d5e92d":"#ffe2a375",.9);
  }
}
function runner(c,id,row,x,y,sz){
  c.drawImage(actor,240*id,row*240,240,240,x-sz*.5,y-sz*.5,sz,sz);
}
function soul(c,x,y,angle,t,ink,sz,fire=false){
  c.save();c.translate(x,y);c.rotate(angle);c.scale(sz,sz);
  lamp(c,0,0,30,ink,.51);
  c.rotate(.07*sin(t*11));
  draw(c,"M0 10C-19 3 -9 -10 -11 -25Q-7 -19 -7 -15Q-2 -26 -4 -36C1 -28 4 -19 5 -15Q11 -18 11 -24C7 -8 17 4 0 10Z",
    grad(c,0,-37,0,6,ink+"05",ink+"91",ink));
  disc(c,0,-2,6.5,fire?"#ffaf68":"#fbdfaa");
  disc(c,.6,-.4,3.7,"#fffbd3");c.restore();
}
function petals(c,x,y,v,col,sz=1){
  if(v<0||v>.46)return;
  c.save();c.translate(x,y);c.scale(sz,sz);
  const u=v/.46;c.globalAlpha*=(1-u)**1.3;
  lamp(c,0,0,49,col,.66);
  disc(c,0,0,6+36*ease(u),"",col,2*(1-u)+.55,.8);
  for(let i=0;i<11;i++){
    const a=i*2.4+u*.37,r=13+Math.sqrt(u)*(26+19*sin(i*6.71));
    ray(c,[pt(r*cos(a),r*sin(a)),pt((r+8)*cos(a),(r+8)*sin(a))],i%4?col:"#fffae6",2.36-u*2);
  }
  c.restore();
}
function trail(c,f,a,b,color,width=4){
  if(b<=0||a>=1)return;
  c.save();c.lineCap="round";c.lineJoin="round";
  const start=clamp(a),end=clamp(b);
  const n=Math.max(2,Math.ceil((end-start)*25));
  for(let i=0;i<n;i++){
    const l=i/n,m=(i+1)/n;
    const p=atCurve(f.p,f.ctrl,f.q,mix(start,end,l)),q=atCurve(f.p,f.ctrl,f.q,mix(start,end,m));
    c.globalAlpha=m*.17;ray(c,[p,q],color,width*5*m);
    c.globalAlpha=.72*m;ray(c,[p,q],color,width*1.76*m);
    c.globalAlpha=.82*m;ray(c,[p,q],"#ffffe9",1.29);
  }
  c.restore();
}
function scroll(c,f,t,col){
  const u=(t-f.t)/f.len;if(u<0||u>1.45)return;
  const b=clamp(u),a=clamp(u-.496),p=atCurve(f.p,f.ctrl,f.q,b);
  const before=atCurve(f.p,f.ctrl,f.q,b-.025);
  const r=Math.atan2(p.x-before.x,before.y-p.y);
  trail(c,f,a,b,col,f.scale*5.39);
  if(u>1)return;
  lamp(c,p.x,p.y,61*f.scale,col,.39);
  beast(c,f.kind,p.x,p.y,f.scale*.792,t,r,0,f.alpha);
}
function slash(c,x,y,t,col,r=0){
  if(t<0||t>.48)return;
  c.save();c.translate(x,y);c.rotate(r);c.globalAlpha*=1-clamp(t/.48);
  for(const j of [-1,0,1]){
    c.translate(9,0);c.save();c.translate(-17,j*6);c.scale(.66,1.33);
    draw(c,"M-23 32Q6 8 12 -31Q14 10 -23 32",col,"#fff3cf",.9);c.restore();
  }
  c.restore();
}
function printMark(c,p,num,t){
  c.save();c.translate(p.x,p.y-24-3*cos(t*4.1));
  lamp(c,0,-2,26,"#387d70",.97);
  for(let j=0;j<num;j++){
    c.save();c.translate(8*(j-(num-1)/2),1);c.rotate(.38);
    draw(c,"M-2 -4 Q-3 -15 4 -16 L3 -10 L1 -8 L3 -8L-2 2Z","#a6ffdc","#064538",1.3);
    ray(c,[pt(-2,2),pt(-4,5)],"#e9ffd4",1.2);
    c.restore();
  }
  c.restore();
}
function fighter(c,id,x,t,pose,ink){
  const y=(id===3?PILOT:ENEMY)+3.5*sin(3*t+id);
  lamp(c,x,y,58,ink,.39);
  disc(c,x,y+11,33,"#14313955",ink+"80",1.2,.42);
  for(let s of [-1,1])ray(c,[pt(x+s*11,y+20),pt(x+s*6,y+36+7*sin(4*t))],ink+"75",1.3);
  runner(c,id,pose,x,y,136);
  disc(c,x,y,4.3,"#f9e29f","#102527",1.6);
}
function fireOrb(c,x,y,v,n,dir=0,hit=false){
  soul(c,x,y,dir,v,hit?"#8cf2e1":"#ff632b",1.42,true);
  c.save();c.translate(x,y);
  disc(c,0,0,18,"",hit?"#8cf2e1":"#ffae72",1.7);
  for(let i=0;i<3;i++){
    const a=i*TAU/3-.94;
    disc(c,19*cos(a),19*sin(a),3.8,i<n?"#fff2a7":"#252d32","#e69d5c",.92);
  }
  c.restore();
}
function leftSide(c,h,t,hero,held){
  scenery(c,t,0);
  const ink=h.ink;
  const pose=held>0?1:t<RELEASE?1:t<.88?2:0;
  if(h.key===2||h.key===7){
    c.fillStyle=grad(c,0,21,0,392,ink+"00",ink+"22",ink+"00");
    c.fillRect(h.x-(h.key===2?55:32),49,h.key===2?110:64,319);
  }
  if(h.key===5&&!h.marks.length&&t<1.29){
    c.save();c.globalAlpha*=pulse(t-.19,.38,1.16)*.32;
    c.beginPath();c.moveTo(h.x,375);c.arc(h.x,375,337,-2.22,-.92);c.closePath();
    c.fillStyle=grad(c,0,0,0,398,"#87c9f900",ink,"#e5faff10");c.fill();c.restore();
  }
  pack.forEach((p,i)=>{
    const state=foe(h,i,t);
    const y=p.y+2.85*sin(i*1.63+t*3);
    const life=1-clamp((t-state.died)/.29);
    if(life>0){
      const s=i===2?104:72;
      c.save();c.globalAlpha*=life;
      lamp(c,p.x,y,s*.44,"#040f1c",.94);
      runner(c,p.id,4,p.x,y,s*(.68+.32*life));
      if(state.mark>0)printMark(c,p,state.mark,t);
      if(state.life>1){
        for(let j=0;j<state.life;j++){
          c.fillStyle=j<state.hp?"#ffc896":"#221e24";c.fillRect(p.x-19+j*10,y+39,8,3);
        }
      }
      c.restore();
    }
  });
  fighter(c,3,hero,t,pose,"#77e1c9");
  if(t<.5||held){
    const r=held?22+16*clamp(held/3.45):26+8*sin(t*7);
    sigil(c,hero,PILOT,r,"#ffda82",t*2);
  }
  if(held){
    const next=clamp(charge(held)-1,0,2);
    const beastName=plans[h.plan].skills[next][2];
    const m=held<1.15?.43:.95;
    lamp(c,hero,PILOT-91,64,colors[beastName],.43);
    beast(c,beastName,hero,PILOT-91,.84,held,0,1,m);
  }
  for(const f of h.flights)scroll(c,f,t,h.ink);
  for(const v of h.hits){
    petals(c,pack[v.i].x,pack[v.i].y,t-v.t,v.color,v.how==="burst"?1.46:v.how==="mark"?.56:.87);
    if(v.how==="claw")slash(c,pack[v.i].x,pack[v.i].y,t-v.t,ink,-.35);
  }
  if(h.key===6){
    const z=h.waves[0],active=t-RELEASE;
    if(active>=0&&active<.55&&(!z.caught||t<z.t+.06)){
      c.save();c.translate(h.x,350);
      lamp(c,0,0,84,ink,.53);
      disc(c,0,0,62,"",ink,3,.58,PI,TAU);
      disc(c,0,0,67,"",ink+"78",1,.58,PI,TAU);
      beast(c,"turtle",0,0,.78,t);
      c.restore();
    }
    if(t<=z.t||!z.caught)fireOrb(c,200,53+261*t/z.t,t,z.n);
    else{
      const y=314-(t-z.t)*387;
      petals(c,200,315,t-z.t,ink);
      if(z.convert){if(y>74)soul(c,200,y,PI,t,ink,1.39)}
      else if(y>0)fireOrb(c,200,y,t,3,PI,true);
    }
  }
}
function foePos(h,t){
  if(h.key===1)return 200+117*sin(2.06*t+.76);
  if(h.key===2)return 201+92*sin(t*3.1);
  if(h.key===4)return 185+102*sin(t*1.98+.6);
  if(h.key===5)return 203+91*sin(2.57*t+.35);
  if(h.key===7)return 200+126*sin(t*2.22);
  if(h.key===8)return 126+148*ease((t-1.91)/.95)-80*ease((t-2.96)/1.03);
  return 198+21*sin(t*2);
}
function waveLine(c,x,y,r,t,col){
  for(let j=0;j<3;j++){
    const u=(t*1.5+j/3)%1;
    c.save();c.globalAlpha*=.65*(1-u);
    disc(c,x,y,r*(.5+u*.64),"",col,1.72,.62);c.restore();
  }
}
function keyGap(k,age){
  const x=[126,274,194];
  return k===0?x[0]:mix(x[k-1],x[k],ease((age+.46)/.24));
}
function stageBoss(c,h,t){
  const name=h.skill[2],ink=h.ink;
  const {k,at,frame}=volley(t);
  const ready=ease((at+.46)/.37)*(1-ease((at+.097)/.1));
  const rush=pulse(at+.113,.126,.48);
  const lane=i=>foePos(h,beats[i]-.46);
  const x=h.key===2?(k===2?mix(lane(1),lane(2),ease((at+.46)/.18)):lane(k)):200;
  const y=109-10*ready+23*rush+4*sin(2*t);
  const fade=ease((t-.61)/.437)*(1-ease((t-5.56)/.63));
  if(!fade)return;
  c.save();c.globalAlpha=fade;
  lamp(c,x,y,104,ink,.18);
  if(name==="moon"){
    seekFox(c,frame,183,129,343);
    if(ready>0)for(const s of [-1,1]){
      soul(c,200+s*92,147,0,t,ink,.59+.42*ready,true);
    }
  }else if(name==="dragon"){
    const mid=keyGap(k,at);
    const gap=66+13*ready+39*(1-rush);
    waveLine(c,mid,y+20,61,t,ink);
    for(const s of [-1,1]){
      const v=clamp(mid+s*gap,49,351);
      lamp(c,v,y,63,ink,.41);
      beast(c,"dragon",v,y+6*s,1.23,t,PI+s*(.64-.41*rush));
    }
  }else{
    sigil(c,x,y,57+5*ready,ink,t*.48);
    beast(c,"tiger",x,y,1.63+.25*rush,t,PI-.12*ready);
  }
  const lineX=name==="dragon"?keyGap(k,at):x;
  for(let j=0;j<14;j++){c.fillStyle="#f6bc82";c.fillRect(lineX-48+j*7,44,5.7,2.5)}
  c.restore();
}
function attack(c,h,z,t){
  const del=t-z.t,ink=h.ink;
  if(del<-.49||del>2.06)return;
  if(z.kind==="ball"){
    if(!z.caught||del<.65)return;
    const u=del-.65;
    if(z.convert){
      for(const s of [-1,0,1]){
        const f={p:pt(200,15),q:pt(191+s*59,469),ctrl:pt(202+s*144,233)};
        const p=atCurve(f.p,f.ctrl,f.q,u*.879);
        trail(c,f,u*.879-.23,u*.879,ink,3.4);
        if(u<=1.14)beast(c,"spirit",p.x,p.y,.59,t,PI,0,.94);
      }
    }else fireOrb(c,200,35+365*u,t,3);
    return;
  }
  if(z.kind==="orb"){
    if(del>0)fireOrb(c,292,12+260*del,t,0);return;
  }
  if(z.kind==="chase"){
    if(del<0)return;
    const from=pt(200+z.s*109,12),to=pt(203+z.s*48,488),ctrl=pt(200-z.s*159,312);
    const f={p:from,ctrl,q:to},u=del/1.64,p=atCurve(from,ctrl,to,u);
    trail(c,f,u-.13,u,ink,3.7);
    if(u<1)soul(c,p.x,p.y,.22*z.s,t,ink,1.16);
    return;
  }
  if(z.kind==="special"){
    if(h.key===4){
      const x=foePos(h,z.t);
      if(del>=0&&del<.84){
        c.save();c.globalAlpha*=1-.55*del;
        const r=46-28*del;
        disc(c,x,ENEMY,r,"#ffd28c1a",ink,1.5,.81);
        ray(c,[pt(x-10,ENEMY),pt(x+10,ENEMY)],ink,1);
        c.restore();
      }
      slash(c,x,ENEMY,del-.84,ink,.26*z.s);
      petals(c,x,ENEMY,del-.84,ink);
    }else if(del>=0){
      const red=h.key===7;
      const from=pt(200+z.s*(red?44:136),15);
      const ctrl=pt(200+z.s*(red?269:-52),224);
      const to=pt(200-z.s*(red?49:169),500);
      const f={p:from,ctrl,q:to},u=del/1.65,p=atCurve(from,ctrl,to,u);
      trail(c,f,u-.266,u,ink,3.5);
      if(u<=1){
        c.save();c.translate(p.x,p.y);c.rotate(z.s*(red?-.95+2*u:.59));
        lamp(c,0,0,28,ink,.56);
        draw(c,"M0 19Q-14 -8 3 -24L4 -11L8 -12L2 9Z",ink,"#fff2c7",1.23);
        ray(c,[pt(1,11),pt(2,-26)],"#fffce9",1);c.restore();
      }
    }
    return;
  }
  const warning=del<0?ease((del+.46)/.31):0;
  if(z.kind==="lane"){
    const x=foePos(h,z.t-.46);
    if(warning){
      c.save();c.globalAlpha=warning;
      c.fillStyle=grad(c,0,120,0,460,ink+"00",ink+"1e",ink+"26");c.fillRect(x-55,120,110,340);
      for(let s of [-1,1])ray(c,[pt(x+55*s,143),pt(x+(55+(1-warning)*18)*s,449)],ink,1.62);
      c.restore();
    }
    if(del>=0&&del<.76){
      const f={p:pt(x,109),ctrl:pt(x,266),q:pt(x,526)};
      const u=del/.64;
      trail(c,f,u-.43,u,ink,22);
      const p=atCurve(f.p,f.ctrl,f.q,u);
      beast(c,"tiger",x,p.y,1.35,t,PI,0,1-ease((u-.77)/.29));
      slash(c,x,ENEMY,del-.43,ink,.07);
    }
  }else if(z.kind==="fan"){
    for(const side of [-1,1]){
      const p=pt(200+side*92,147);
      const mid=Math.atan2(foePos(h,z.t-.46)-p.x,ENEMY-p.y);
      for(const j of [-1,0,1]){
        const a=mid+j*.298,dx=sin(a),dy=cos(a);
        if(warning){
          c.save();c.globalAlpha*=warning*.69;
          ray(c,[pt(p.x+dx*17,p.y+dy*17),pt(p.x+dx*76,p.y+dy*76)],"#ffdfa0",1.68);c.restore();
        }
        if(del>=0&&del<1.6)soul(c,p.x+dx*del*292,p.y+dy*del*292,-a,t,ink,.95,true);
      }
    }
  }else if(z.kind==="gate"){
    const mid=[126,274,194][z.i];
    for(const s of [-1,1]){
      const p=pt(mid+s*100,142),q=pt(mid+s*39,467);
      if(warning){
        c.save();c.globalAlpha=warning;
        c.fillStyle=grad(c,0,128,0,457,ink+"00",ink+"2f",ink+"09");
        c.beginPath();c.moveTo(p.x,p.y);c.lineTo(q.x,q.y);c.lineTo(q.x+300*s,q.y);c.lineTo(p.x+300*s,p.y);c.closePath();c.fill();
        ray(c,[p,q],ink,2);c.restore();
      }
      if(del>=0&&del<1.1){
        const u=clamp(del/.91),v=line(p,q,u);
        const f={p,q,ctrl:bend(p,q)};
        trail(c,f,u-.36,u,ink,13);
        for(let i=0;i<6;i++)soul(c,v.x+s*(i*42+16),v.y-6*sin(t*8+i),s*.18,t,ink,.97);
        beast(c,"dragon",v.x+38*s,v.y-13,.88,t,PI+s*.26,0,1-ease((u-.76)/.24));
      }
    }
  }
}
function rightSide(c,h,t){
  scenery(c,t,1);
  if(h.level!==2){
    for(let i=0;i<4;i++){
      const p=pack[[6,3,4,7][i]];
      c.save();c.globalAlpha=.73;runner(c,p.id,4,p.x,p.y+12*sin(1.8*t+i),73);c.restore();
    }
  }
  if(h.level===2)stageBoss(c,h,t);
  fighter(c,0,foePos(h,t),t,0,"#9fefed");
  h.waves.forEach(z=>attack(c,h,z,t));
}
function render(h,t,hero,held){
  const scale=stage.width/(W*2);
  g.setTransform(scale,0,0,scale,0,0);
  g.clearRect(0,0,800,500);
  for(let i=0;i<2;i++){
    g.save();g.translate(i*W,0);g.beginPath();g.rect(0,0,W,H);g.clip();
    g.lineJoin="round";g.lineCap="round";
    if(i)rightSide(g,h,t);else leftSide(g,h,t,hero,held);
    g.restore();
  }
}
