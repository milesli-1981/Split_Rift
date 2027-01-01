import {Lane} from "./board.js";

const turn=Math.PI*2, clamp=x=>Math.max(0,Math.min(1,x));
const images=new Map();
function texture(file) {
  if (!images.has(file)) {
    const img=new Image();
    img.src=file+".webp";
    images.set(file,img);
  }
  return images.get(file);
}
const stages=["peak","night","grove","chasm"];
export function assets(stage,heroes) {
  const files=[stages[stage],"actors","emblems",...heroes.flatMap(h=>["face"+h,"flight"+h,"art"+h])];
  return Promise.allSettled(files.map(name=>texture(name).decode()));
}
function line(c,x,y,a,b,tint,width=1) {
  c.beginPath();c.moveTo(x,y);c.lineTo(a,b);c.lineWidth=width;c.strokeStyle=tint;c.stroke();
}
function orb(c,x,y,r,color,w=0,a=0,b=turn) {
  c.beginPath();c.arc(x,y,Math.max(.01,r),a,b);
  if (w) {c.strokeStyle=color;c.lineWidth=w;c.stroke();}
  else {c.fillStyle=color;c.fill();}
}
function words(c,txt,x,y,height,color="#fff4d3",font="Rift") {
  c.font=height+"px "+font+",serif";
  c.strokeStyle="#001116be";c.lineWidth=5;c.lineJoin="round";c.strokeText(txt,x,y);
  c.fillStyle=color;c.fillText(txt,x,y);
}
function scrollFor(img) {
  const sheet=document.createElement("canvas");
  const height=Math.max(1290,Math.floor(948*img.naturalHeight/img.naturalWidth)), width=Math.round(height*img.naturalWidth/img.naturalHeight);
  const seam=246;
  sheet.width=width;sheet.height=height-seam;
  const ctx=sheet.getContext("2d");
  ctx.drawImage(img,0,-sheet.height,width,height);
  const fade=ctx.createLinearGradient(0,0,0,seam);
  fade.addColorStop(0,"white");fade.addColorStop(1,"transparent");
  ctx.globalCompositeOperation="destination-in";
  ctx.fillStyle=fade;ctx.fillRect(0,0,width,seam);
  ctx.globalCompositeOperation="destination-over";
  ctx.drawImage(img,0,0,width,height);
  return sheet;
}

export class Battlefield extends Lane {
  constructor(canvas,side) {
    super(canvas);
    this.side=side;
    this.resizeView=()=>this.resize();
    new ResizeObserver(this.resizeView).observe(canvas);
  }
  resize() {
    const c=this.c,canvas=c.canvas;
    const size=canvas.clientWidth;
    if (!size) return;
    // The same 800 x 900 projection at a different backing resolution.
    // A phone's small preview never needs a second full-size raster.
    const ratio=Math.min(1.5,window.devicePixelRatio||1);
    const width=Math.max(200,Math.min(800,8*Math.ceil(size*ratio/8)));
    if(canvas.width===width)return;
    canvas.width=width;canvas.height=width/8*9;
    c.setTransform(width/800,0,0,width/800,0,0);
    c.textAlign="center";c.textBaseline="middle";c.lineCap="round";
    c.imageSmoothingQuality="low";
    if(this.data){
      this.paint(this.time);this.traces(this.data.tick);this.status(this.data);
    }
  }
  begin(roster,stage,mode) {
    this.clear();
    this.resize();
    this.roster={...roster,stage};
    this.mode=mode;
    this.sparks=[];
    this.back=texture(stages[stage]);
    this.scroll=null;
    this.c.clearRect(0,0,800,900);
  }
  render(frame,cues,now) {
    this.time=now;
    this.data=frame;
    for (const [kind,side,x,y,v] of cues) {
      if(side!==this.side) continue;
      const count=({pop:7,reflect:14,hit:4,glass:8,depart:12,cast:10,
        hurt:12,temper:5,stoke:4,sweep:31,thunder:11,strike:v===4?18:10,summon:17})[kind];
      if(!count) continue;
      const color=kind==="hurt"?"#ff654b":
        ["glass","strike","temper","summon","pop"].includes(kind)?"#ffc067":this.roster.palette[frame.me.id];
      this.sparks.push({kind,count,x,y,color,t:frame.tick,value:v});
    }
    this.paint(now);
    this.traces(frame.tick);
    this.status(frame);
  }
  paintStage(c,s,t) {
    if (!this.scroll && this.back.naturalWidth) this.scroll=scrollFor(this.back);
    if (!this.scroll)return;
    const stage=this.roster.stage, img=this.scroll;
    const wx=Math.cos(t*.13+.48*this.side),dz=.56*Math.sin(t*.71+.9)+.44*Math.sin(t*.24+.93*this.side);
    const scale=1.01+.085*(1+dz);
    const dy=(t*86+12*Math.sin(t*.71))%img.height;
    const dx=(800-img.width)/2+wx*54;
    c.save();c.translate(400,450);c.scale(scale,scale);c.translate(-400,-450);
    c.drawImage(img,Math.floor(dx),Math.floor(dy-img.height));
    c.drawImage(img,Math.floor(dx),Math.floor(dy));
    c.restore();
    c.fillStyle=["#102e40a4","#0a1c3783","#0b292c89","#210f1e69"][stage];
    c.fillRect(0,0,800,900);
    const p=s.me;
    for(let j=0;j<38;j++) {
      let y=(j*178+t*(175+17*(j%12)))%955-33;
      let x=(j*193+18*Math.sin(t*.76+j)+800)%800;
      c.save();c.translate(x,y);
      if (stage===1) line(c,0,0,-4,23,"#e6f8ff48",1.25);
      else {
        c.rotate(t*1.85+j*37);
        c.scale(1,.41);
        orb(c,0,0,j%4+2,["#e1faff60","","#caec80ba","#ff924891"][stage]);
      }
      c.restore();
    }
    const wake=stage===1?"#9dcdeb47":"#fbf6db50";
    c.save();c.translate(p.x,p.y);c.rotate(p.move[0]*.0025);
    for(let j=0;j<11;j++) {
      const u=(t*2.3+j*.21)%1;
      const x=(j%2?-1:1)*(12+46*u+(j%3)*9);
      c.globalAlpha=1-u;
      line(c,x,26+112*u,x*1.12,39+133*u,wake,1+j%3);
    }
    if (stage===1 && dz>.28) {
      c.scale(1,.44);
      for (let j=0;j<3;j++){
        const f=(t*1.61+j/3)%1;
        c.globalAlpha=(1-f)*(dz-.28)*1.25;
        orb(c,0,68+136*f,45+96*f,"#91e1eb94",3,-2.83,-.312);
      }
    }
    c.restore();
  }
  paintActor(c,p,t) {
    const img=texture("flight"+p.id);
    if (!img.naturalWidth) return false;
    const elapsed=3000-p.guard;
    let row=0,u=t/1.9%1;
    if(p.guard>1720){row=3;u=elapsed/1280;}
    else if(p.swing<630){row=2;u=p.swing/630;}
    else if(p.focus){row=1;u=clamp((p.charge-34)/266);}
    else if(p.recoil>0){row=4;u=1-p.recoil/130;}
    c.save();c.rotate(p.move[0]*.0017);
    const size=243;
    c.drawImage(img,224*row,224*Math.min(9,Math.floor(10*u)),224,224,-size/2,-size/2,size,size);
    c.restore();
    if (p.focus) {
      // Lamps, seal script and blades have their own posture in the shared
      // painter. The three beads under the body are always legible.
      for(let i=0;i<p.max;i++){
        const x=(i-(p.max-1)*.5)*23;
        orb(c,x,87,8,"#0a152cd6");
        orb(c,x,87,6.5,i<p.tier?"#fff1b8":"#496c70");
        orb(c,x,87,7,["#6affc3","#ffcf78","#bafcff"][i],3,-turn*.25,turn*(clamp(p.charge*.01-i)-.25));
      }
    }
    return true;
  }
  paintSpell(c,s,t) {
    const p=s.me;
    if (p.guard<=0)return;
    const id=p.id, age=(3000-p.guard)*.001,contact=this.roster.contact[id]/60;
    const after=age-contact;
    const hue=this.roster.palette[id],bg=texture("art"+id);
    if (id===1) {
      // Leave the stage to the actual procession in the shared lane.
      if (after>=0 && after<.72) {
        c.save();c.globalAlpha=1-after/.72;
        orb(c,p.x,p.y,after*1040,hue,6);c.restore();
      }
      orb(c,p.x,p.y,83+Math.sin(age*11)*5,hue,2.6);
      if(age<1.25)words(c,this.roster.bombs[id],400,116,50);
      return;
    }
    if(age<1.68) {
      const rise=clamp(age/Math.max(.2,contact-.14));
      const fade=clamp((1.68-age)*1.63);
      c.save();
      const h=730*(.79+.21*rise+.12*Math.max(0,after));
      c.globalAlpha=rise*.75*fade;
      if(bg.naturalWidth){
        c.save();c.translate(400,398+106*(1-rise));
        c.beginPath();c.arc(0,0,h*.481,0,turn);c.clip();
        c.drawImage(bg,-h/2,-h/2,h,h);c.restore();
      }
      orb(c,400,398+106*(1-rise),h*.48,"#f4c272",3);
      orb(c,400,398+106*(1-rise),h*.49,hue,1.5);
      if(after>=0){
        c.globalAlpha=clamp(1-after);
        for(let i=0;i<2;i++) {
          const r=(after+.03*i)*1050;
          orb(c,p.x,p.y,r,hue,7-i*4);
        }
        c.translate(400,380);
        c.rotate([-.53,.12,.25,-.24,-.12,.06][id]);
        for(let i=0;i<[1,9,5,9,18,7][id];i++) {
          c.save();
          if(id===0 || id===5){
            const y=92*(i-2)-after*510+(id===0?354:85);
            line(c,-570,y,570,y,hue,id===0?40:6);
            line(c,-570,y,570,y,"#fff7d6",id===0?12:3);
          } else if(id===2) {
            c.translate(-330+165*i,0);
            for(let j=0;j<7;j++) {
              const x=k=>35*Math.sin(i*23+k*13+Math.floor(t*25));
              line(c,x(j),-500+j*144,x(j+1),-356+j*144,"#fff5c4",7);
            }
          } else {
            c.rotate(turn*i/(id===4?18:9)+t);
            const end=after*950;
            c.beginPath();c.moveTo(0,0);c.quadraticCurveTo(end*.32,end*.53,end,0);
            c.lineWidth=(id===4?8:24)*clamp(1-after)+1;c.strokeStyle=id===4?"#ffc052":hue;c.stroke();
          }
          c.restore();
        }
      }
      c.restore();
      if(age<1.41)words(c,this.roster.bombs[id],400,169,51);
    }
    orb(c,p.x,p.y,83+Math.sin(age*11)*5,hue,2.6);
  }
  traces(now) {
    this.sparks=this.sparks.filter(b=>now-b.t<28);
    const c=this.c;
    c.save();c.globalCompositeOperation="lighter";
    for (const fx of this.sparks) {
      const k=(now-fx.t)/28;
      const reach=fx.count*3.8+9;
      c.globalAlpha=Math.max(0,.96-1.44*k);
      if(fx.count>=12)orb(c,fx.x,fx.y,12+reach*k,fx.color,3);
      for(let j=0;j<fx.count;j++) {
        const a=turn*j/fx.count+fx.t;
        const r=reach*(.18+k*1.23)*(.73+.24*Math.sin(j*37));
        const x=Math.sin(a),y=Math.cos(a);
        line(c,fx.x+x*r,fx.y+y*r,fx.x+x*(r+12),fx.y+y*(r+12),j%3?fx.color:"#fff7c1",2.35);
      }
    }
    c.restore();
  }
  status(s) {
    const c=this.c,p=s.me,hero=texture("face"+p.id);
    const hud=texture("emblems");
    c.save();
    const left=this.side===0,sign=left?1:-1;
    c.translate(left?55:745,52);
    orb(c,0,0,42,"#08212bca");
    if(hero.naturalWidth) {
      c.save();c.beginPath();c.arc(0,0,38,0,turn);c.clip();
      c.drawImage(hero,-40,-40,80,80);c.restore();
    }
    orb(c,0,0,39,"#e4c188",2.5);
    if(p.aspect) {
      const [points,goal,left,total]=p.aspect, hue=this.roster.palette[p.id];
      const begin=-turn/4;
      if(left>0 && total>0) {
        const end=begin+turn*left/total;
        orb(c,0,0,42,"#081a25cf",6);
        orb(c,0,0,42,hue,3.5,begin,end);
        orb(c,42*Math.cos(end),42*Math.sin(end),3.6,"#fff2d1");
      } else {
        for(let i=0;i<goal;i++){
          const a=begin+turn*i/goal,b=begin+turn*(i+1)/goal;
          orb(c,0,0,42,"#081a25db",6,a+.04,b-.04);
          orb(c,0,0,42,i<points?hue:"#fff5d065",i<points?4:2,a+.05,b-.05);
        }
      }
    }
    if(p.focus)for(let k=0;k<3;k++){
      const progress=clamp(.01*p.charge-k);
      if(progress>0)orb(c,0,0,48,["#62ffa3","#ffd67c","#b8fffc"][k],5,-turn/4+turn*k/3,-turn/4+turn*(k+progress)/3);
    }
    for(let i=0;i<5;i++) {
      const x=sign*(75+i*38);
      if(hud.naturalWidth)c.drawImage(hud,(p.hp>i?0:2)*128,0,128,128,x-24,-39,48,48);
      else orb(c,x,-16,12,i<p.hp?"#ff5f49":"#367781");
    }
    for(let k=0;k<3;k++) {
      const a=sign*(59+k*62),b=a+sign*54;
      line(c,a,17,b,17,"#10212cd9",13);
      const f=clamp(p.energy/10-k);
      if(f>0)line(c,a,17,a+(b-a)*f,17,["#62ffa3","#ffd67c","#b8fffc"][k],8);
    }
    for(let k=0;k<p.bombs;k++){
      const x=sign*(273+33*k);
      if(hud.naturalWidth)c.drawImage(hud,384,0,128,128,x-26,-36,52,52);
      else orb(c,x,-10,10,"#f1cb59");
    }
    const practice=this.mode==="mirror" || this.mode==="practice";
    const label=practice ? (this.mode==="mirror" && left ? "中招 "+p.hits : this.roster.names[p.id]) :
      p.score.toString().padStart(5,"0");
    words(c,label,sign*331,22,23,"#ffe6ae",practice?"Rift":"Georgia");
    if (p.chain>1)words(c,p.chain+" 连",sign*32,70,30,"#ffe698");
    if(this.mode==="mirror" && !left)words(c,"鉴光阵",sign*129,71,31,"#ffdc8e");
    c.restore();
  }
}
