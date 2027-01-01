// Presentation only. Damage, targeting and the start/end of every effect are
// owned by Godot. The sprite sheet uses the same poses as the host.
const TAU = 2 * Math.PI;
const mint = "#93ffdd", gold = "#ffdc89", red = "#ff6348";
const skin = (src) => {
  const img = new Image();
  img.src = new URL(src.slice(1),import.meta.url).href;
  return img;
};
export function closingImage(hero,roll=false) { return skin((roll?"/tumble":"/verdict")+hero+".webp"); }
let procession;
function wedding(c, pilot) {
  if (!procession) procession=skin("/sedan.webp");
  if (!procession.naturalWidth || pilot.guard<=0) return;
  const age=3-pilot.guard*.001, frame=Math.floor((age-.46)*21);
  if (frame<0 || frame>=42) return;
  const opening=Math.min(1,Math.max(0,(age-.51)/.43));
  const opacity=Math.min(opening,(2.39-age)*3.3);
  if(opacity<=0)return;
  c.save();
  c.globalAlpha=.5*opacity;
  const haze=c.createRadialGradient(400,359,30,400,359,434);
  haze.addColorStop(0,"#ba2016");haze.addColorStop(.65,"#991310b9");haze.addColorStop(1,"#300e1500");
  c.fillStyle=haze;c.fillRect(0,0,800,900);
  c.globalAlpha=1;
  // The atlas starts near the opening coffin. Anchor it to the caster
  // until the palanquin has moved into its own space in the lane.
  const drift=(1-opening);
  c.drawImage(procession,(frame%7)*352,Math.floor(frame/7)*396,352,396,
      (pilot.x-400)*drift,(pilot.y-660)*drift,800,900);
  c.restore();
}
const actors = skin("/actors.png");
const paper = skin("/paper.png");
const charm = skin("/charm.png");
let scarlet, sealLight;
charm.onload = () => {
  function tint(color) {
    const src=document.createElement("canvas");
    src.width=charm.naturalWidth; src.height=charm.naturalHeight;
    const brush=src.getContext("2d");
    brush.drawImage(charm,0,0);
    brush.globalCompositeOperation="source-in";
    brush.fillStyle=color;brush.fillRect(0,0,src.width,src.height);
    return src;
  }
  scarlet=tint("#a21c0e");sealLight=tint("#ffdf94");
};

function thunderSlip(c,x,y,width,tilt,progress=null) {
  if (!scarlet) return;
  const h=width*2.4;
  c.save(); c.translate(x,y); c.rotate(tilt);
  if (progress==null) {
    c.fillStyle="#ffe28b"; c.fillRect(-width/2,-h/2,width,h);
    c.drawImage(scarlet,-width/2,-h/2,width,h);
  } else {
    c.beginPath();c.rect(-width/2-1,-h/2,width+2,h*progress);c.clip();
    c.drawImage(scarlet,-width/2+1,-h/2+1,width,h);
    c.drawImage(sealLight,-width/2,-h/2,width,h);
  }
  c.restore();
}
const attendant = skin("/attendant.png");
const thunderLord = skin("/leigong.png");
const moonFox = skin("/moon_fox.png");
const smith = skin("/forge.png");
const lantern = skin("/mourning.png");
const ensemble = skin("/qin_duet.webp");
const cairn = skin("/sword_peak.webp");
const stage = skin("/stage.jpg");

// A 4 x 2 plate taken directly from the bronze meshes. The hammer's
// pivot is the striking head, not the centre of the handle.
function tool(c,id,x,y,size,angle=0) {
  if (!smith.naturalWidth) { arc(c,x,y,size*.17,gold,4);return; }
  c.save();
  c.translate(x,y);c.rotate(angle);
  const cell=smith.naturalWidth/4;
  c.drawImage(smith,id%4*cell,Math.floor(id/4)*cell,cell,cell,
    -size/2,(-.5+(id===2 ? .237 : 0))*size,size,size);
  c.restore();
}
function bronzePot(c,size,openness,fire,enemy,t) {
  const k=enemy?6:0;
  tool(c,k,0,0,size);
  tool(c,k+1,0,-openness*size*.093,size);
  if (openness>.03) {
    const y=-size*(.161+.033*openness);
    glow(c,0,y,size*.21*(.6+openness),enemy?"#ff551cdb":"#39c8ffce");
    for (let i=-1;i<=1;i++) {
      line(c,i*size*.078,y,i*size*.093+size*.019*Math.sin(12*t+i),y-size*.053*openness,
        enemy?gold:"#c0f7ff",size*.016);
    }
  }
  if (fire>0) glow(c,0,-size*.176,size*.225*fire,"#ffc04cff");
}
function ironSpark(c,t,uid,r,hostile) {
  for(let j=-2;j<=2;j++) {
    const u=(t*2.16+.38*j+uid+10)%1;
    const h=r*(1.1+u*2);
    line(c,-.24*h,j*1.28,-h,j*(1+u*2.4),"#ffb944a8",1+1.72*(1-u));
  }
  glow(c,0,0,r*1.83,"#ff7925e6");
  arc(c,0,0,r*.38,"#fff3bd");
  if(hostile)arc(c,0,0,r+3,red,3);
}
function foxLight(c,x,y,r,t) {
  c.save();c.translate(x,y);
  glow(c,0,0,r*2.7,"#5cbde6a9");
  for (let i=0;i<3;i++) {
    const bend=(Math.sin(t*6.1+i*.4)*.8+i-.8)*r;
    c.beginPath();c.moveTo(-r*.9,1);
    c.bezierCurveTo(-r,-r*2,bend-r,-r*2.2,bend,-r*(4+i*.46));
    c.bezierCurveTo(bend+r*.15,-r*2.5,r*1.1,-r*1.8,r,0);
    c.bezierCurveTo(r,r*1.1,-r,r*1.1,-r*.9,1);
    c.fillStyle=["#265c8ca8","#7ac3da89","#c1f6ffb2"][i];c.fill();
  }
  arc(c,0,0,r,"#a4f3ff",2.2);
  arc(c,0,0,r*.69,"#ff6d2bf6");
  glow(c,0,0,r*.61,"#fff7c9");c.restore();
}

function thunderOmen(c,x,y,r,f) {
  c.save();
  c.translate(x,y);
  arc(c,0,0,r,"#94122942");
  arc(c,0,0,r,"#460821bc",5);
  arc(c,0,0,r,"#ff7848e8",2.7);
  if (sealLight) c.drawImage(sealLight,-12,-26,24,52);
  c.rotate(.27*(1-f));
  const inner=r*(.91-.45*f);
  for (const code of [7,6,2,4,0,1,5,3]) {
    arc(c,0,0,r-4,"#ffe3a0ac",1.8,-.28,.28);
    for (let n=0;n<3;n++) {
      const d=inner-n*4.1;
      if (code & (1<<n)) line(c,d,-7,d,7,gold,2);
      else for (const s of [-1,1]) line(c,d,2*s,d,7*s,gold,2);
    }
    c.rotate(TAU/8);
  }
  c.restore();
}

function fallingThunder(c,uid,y,ms,r) {
  // Age and centre always come from the last host tick, even during a pause.
  c.save();
  const pulse=Math.max(0,1-ms/180)+.51*Math.max(0,1-Math.abs(ms-87)/61);
  c.globalAlpha*=Math.min(1,Math.max(0,(330-ms)/170));
  glow(c,0,0,r*1.4,"#7666ffa8");
  sigil(c,0,0,r,"#ffe39b",.11);
  arc(c,0,0,r*Math.sqrt(ms/320),"#bed7ffcc",3);
  if (pulse>0) {
    let state=uid*613+907;
    const draw=()=>((state=(Math.imul(1664525,state)+1013904223)>>>0)/4294967296-.5);
    const points=[[0,0]];
    for(let i=1;i<=32;i++) {
      const dx=Math.sin(i*.68+uid)*21+Math.sin(i*.29-uid)*39+draw()*29;
      points.push([dx*Math.min(i/4,1),-i*(y+8)/32]);
    }
    c.globalAlpha*=Math.min(1,pulse*1.13);
    for(const [tone,width] of [["#5456ff51",18],["#9a9bffc2",7],["#f4ffff",3.3]]) {
      c.beginPath();c.moveTo(0,0);
      for(const [x1,y1] of points)c.lineTo(x1,y1);
      c.lineWidth=width;c.strokeStyle=tone;c.stroke();
    }
    for(let i=5;i<31;i+=5) {
      let [x1,y1]=points[i];
      for(let j=0;j<7;j++) {
        const a=x1+((i%2)?7:-7)+draw()*21,b=y1+draw()*12+7;
        line(c,x1,y1,a,b,"#e4edffba",2-j*.23);
        x1=a;y1=b;
      }
    }
    glow(c,0,0,r*.66,"#fffaff");
  }
  c.restore();
}

// Join the foot of one landscape to the clouds above the next once. Scrolling
// then needs only two blits per frame and every building stays upright.
let scroll;
stage.onload = () => {
  const overlap = 184;
  const h = Math.max(900+overlap, Math.round(800*stage.height/stage.width));
  const w = Math.round(h*stage.width/stage.height);
  const x = (800-w)/2;
  scroll = document.createElement("canvas");
  scroll.width = 800;
  scroll.height = h-overlap;
  const c = scroll.getContext("2d");
  c.drawImage(stage,x,-scroll.height,w,h);
  c.globalCompositeOperation = "destination-in";
  const fade = c.createLinearGradient(0,0,0,overlap);
  fade.addColorStop(0,"white");
  fade.addColorStop(1,"transparent");
  c.fillStyle=fade;
  c.fillRect(0,0,800,overlap);
  c.globalCompositeOperation="destination-over";
  c.drawImage(stage,x,0,w,h);
};

function arc(c,x,y,r,color,width=0,start=0,end=TAU) {
  c.beginPath();
  c.arc(x,y,Math.max(0,r),start,end);
  if (width) {
    c.strokeStyle = color;
    c.lineWidth = width;
    c.stroke();
  } else {
    c.fillStyle = color;
    c.fill();
  }
}
function line(c,x,y,a,b,color,width) {
  c.beginPath(); c.moveTo(x,y); c.lineTo(a,b);
  c.strokeStyle = color; c.lineWidth = width; c.stroke();
}
function label(c,text,x,y,size,color) {
  c.font = "bold " + size + "px 'Kaiti SC',KaiTi,serif";
  c.lineWidth = 5;
  c.strokeStyle = "#0f222bd6";
  c.strokeText(text,x,y);
  c.fillStyle = color;
  c.fillText(text,x,y);
}
function glow(c,x,y,r,color) {
  const brush = c.createRadialGradient(x,y,0,x,y,r);
  brush.addColorStop(0,color);
  brush.addColorStop(1,"transparent");
  arc(c,x,y,r,brush);
}
function sprite(c,id,row,size) {
  if (!actors.naturalWidth) {
    arc(c,0,0,25,row === 4 ? red : mint);
    return;
  }
  c.drawImage(actors,id*240,row*240,240,240,-size/2,-size/2,size,size);
}
function sigil(c,x,y,r,color,phase) {
  arc(c,x,y,r,color,3);
  for (let i=0;i<6;i++) {
    const a = phase + TAU * i / 6;
    arc(c,x,y,r+8,color,4,a,a+.42);
  }
}

// Warm core, torn leading edge and a trailing wisp. The heading is the
// current tangent sent by the host, even before the flame begins to drop.
const fireColors = [
  ["#e62c08","#ff7820","#fff4a4"], ["#8713cb","#ec47ff","#ffeedf"],
  ["#078b69","#40ed83","#f6ffc5"], ["#ed7005","#ffcc38","#ffffce"],
  ["#087ca1","#28f2f5","#edffff"]
];
function flame(c,r,detail,phase) {
  const [rally,owner,heading] = detail;
  const [edge,body,core] = fireColors[rally ? 1+rally : owner];
  const bend = .43*Math.sin(phase), lift = .37*Math.sin(1.33*phase);
  c.rotate(heading*Math.PI/180-Math.PI/2);
  c.scale(r,r);
  glow(c,0,-.15,2.1,body+"91");
  const heat = c.createLinearGradient(0,.96,0,-3.9);
  heat.addColorStop(0,edge);
  heat.addColorStop(.26,body);
  heat.addColorStop(.61,edge);
  heat.addColorStop(1,edge+"00");
  c.fillStyle = heat;
  c.beginPath();
  c.moveTo(-.16,.98);
  c.bezierCurveTo(-1.18,.52,-1.11,-.35,-.97+bend*.3,-1.85-lift);
  c.quadraticCurveTo(-.78,-1.04,-.53,-.83);
  c.bezierCurveTo(-.82,-2.13,bend+.19,-2.2,bend-.31,-4.08);
  c.bezierCurveTo(.72+bend,-2.41,.11,-2.22,.56,-1.06);
  c.quadraticCurveTo(.94,-1.63,.89-bend*.42,-2.21+lift);
  c.bezierCurveTo(1.42,-.37,.91,.86,-.16,.98);
  c.fill();
  c.fillStyle=core;
  c.beginPath();
  c.moveTo(.08,.76);
  c.bezierCurveTo(-.56,.35,-.31,-.21,-.49,-.74-lift);
  c.lineTo(-.12,-.38);
  c.quadraticCurveTo(.01+bend,-.86,bend*.67,-1.66-lift);
  c.bezierCurveTo(.37,-.77,.77,.28,.08,.76);
  c.fill();
}

function blade(c,x,y,angle,span,i,ghost,u,ring,hidden=0) {
  const size=span/76;
  c.save();
  c.translate(x,y); c.rotate(angle);
  if (hidden>0) {
    c.beginPath(); c.rect(-44,(hidden-.5)*span,88,span+60); c.clip();
  }
  if (ghost) c.globalAlpha*=.68;
  glow(c,0,-8*size,11+24*size,"#38ffdf74");
  c.scale(Math.min(1.2,size),size);
  for (const d of [-1,1]) {
    c.beginPath(); c.moveTo(d*4,-14);
    c.quadraticCurveTo(d*6,9,d*(13+6*Math.sin(12*u+i+d)),49);
    c.strokeStyle="#82fff096"; c.lineWidth=1.6; c.stroke();
  }
  c.beginPath(); c.moveTo(0,-39); c.lineTo(5,-26); c.lineTo(4,19);
  c.lineTo(-4,19); c.lineTo(-5,-26); c.closePath();
  c.fillStyle=ghost || u<.5 ? mint : "#166c70"; c.fill();
  c.strokeStyle="#84ffeb"; c.lineWidth=2; c.stroke();
  line(c,-2,16,0,-33,"#dfffee",2.3);
  line(c,0,19,0,35,ghost?mint:"#162732",5);
  line(c,-10,19,10,19,ghost?mint:gold,3);
  line(c,-3,36,3,36,ghost?mint:gold,3);
  glow(c,0,-38,8+19*ring,"#befff8");
  c.restore();
}

function tear(c,x,y,a,t,side,laneX=x) {
  c.save();c.translate(x,y);c.rotate(a);
  const open=Math.min(1,Math.max(0,t/.17),Math.max(0,(.55-t)/.16));
  const edge=(Math.min(laneX,800-laneX)-3)/85;
  const ceiling=y>65 ? (y-58)/(85*Math.max(.1,Math.abs(Math.sin(a)))) : 1;
  c.scale(side*open*Math.min(1,edge,ceiling),open);
  c.beginPath(); c.moveTo(-83,1);
  c.quadraticCurveTo(-23,-21,19,-12); c.lineTo(36,-6); c.lineTo(41,-8);
  c.lineTo(83,0);c.quadraticCurveTo(16,24,-20,11); c.lineTo(-43,4);c.closePath();
  c.fillStyle="#021325ed";c.fill();c.strokeStyle=mint;c.lineWidth=2.5;c.stroke();
  line(c,-71,-5,-25,-14,"#efffff",2);line(c,37,7,80,0,mint,1.6);
  glow(c,0,0,18+28*open,"#31fbc336"); c.restore();
}

// World-space silk trails stay fixed when the lantern drifts.
function silkWarning(c,shot,ox,oy) {
  const [x0,y0,x1,y1,...curve]=shot;
  const xs=curve.length===3 ? [x0,...curve,x1] : [x0,x1];
  let x=x0-ox,y=y0-oy;
  let angle=0;
  for (let j=1;j<xs.length;j++) {
    const u=j/(xs.length-1),a=xs[j]-ox,b=y0+(y1-y0)*u-oy;
    const near=Math.min(1,Math.max(.08,(Math.hypot((x+a)/2,(y+b)/2)-30)/39));
    c.save();
    c.globalAlpha*=near;
    line(c,x,y,a,b,"#1c0306a7",3.9);
    line(c,x,y,a,b,"#ff6245ba",1.8);
    c.restore();
    angle=Math.atan2(b-y,a-x);
    x=a; y=b;
  }
  c.save(); c.translate(x,y); c.rotate(angle);
  c.beginPath(); c.moveTo(-7,0); c.lineTo(0,-3); c.lineTo(6,0); c.lineTo(0,3);
  c.closePath(); c.fillStyle="#f53524e5"; c.fill();
  line(c,-2,0,4,0,"#ffe1bed5",1.8);
  c.restore();
}

// Frame positions come from the host. Only the rock and each sword's
// material are baked, so the drawn blade can meet its real projectile.
function peakRelic(c,i,x,y,angle,size,lit,bank,trail) {
  c.save();
  c.translate(x,y);
  c.rotate(angle);
  c.scale(size,size);
  if(trail>0) {
    const mist=c.createLinearGradient(0,-96,0,14);
    mist.addColorStop(0,"#43ebea00"); mist.addColorStop(.73,"#42f8dc77"); mist.addColorStop(1,"#b7ffee00");
    c.save();
    c.globalAlpha*=trail;
    c.fillStyle=mist;
    c.beginPath(); c.moveTo(-6,8); c.quadraticCurveTo(-13,-34,0,-96);
    c.quadraticCurveTo(13,-34,6,8); c.closePath(); c.fill();
    line(c,0,-75,0,4,mist,2);
    glow(c,0,2,24,"#46e8e59e");
    c.restore();
  }
  if(cairn.naturalWidth) {
    const col=6*i+(lit?3+Math.round(2*bank):0);
    c.drawImage(cairn,80*col,1536,80,144,-40/1.2,-80,80/1.2,120);
  } else blade(c,0,-11,Math.PI,58,i,false,1,0);
  c.restore();
}
const peakSockets=[[-46.7,4.2,.765,1.19,53],[-24.3,7.4,.276,1.351,22],
                   [5.1,1.2,-.076,1.425,0],[31,3.8,-.353,1.13,36],[54.1,5.2,-.717,1.14,69]];
function swordPeak(c,q,x,y) {
  const d=q[6],age=q[7]??(d[1]-d[0]),left=q[8]??1280,beat=q[9]??0;
  const ease=(a,b,n)=>{const z=Math.max(0,Math.min(1,(n-a)/(b-a)));return z*z*(3-2*z);};
  const mix=(a,b,f)=>a+(b-a)*f;
  const frame=Math.min(79,Math.max(0,Math.floor(age*.008)));
  if(cairn.naturalWidth) {
    c.drawImage(cairn,frame%10*240,Math.floor(frame/10)*192,240,192,-200,-160,400,320);
  } else glow(c,0,2,102,"#6bf9d59b");
  if(beat>=7)return;
  const t=age*.001,after=beat?1280-left:2000,lock=d.length===8;
  const seat=.83+.17*ease(44,654,age);
  for(let i=0;i<5;i++) {
    const [sx,sy,tilt,length,wait]=peakSockets[i],arrival=ease(238+wait,553+wait,after);
    if(!arrival)continue;
    const s=lock?460-left-wait:0,lift=ease(0,160,s);
    const spread=ease(58,309+(69-wait)*.56,s),turn=ease(151,365+(69-wait)*.5,s);
    let a=-tilt-.025*Math.sin(3.144*t);
    const h=mix(-13.6,4.3,arrival)+24.9*lift;
    let px=seat*sx+h*Math.sin(a)-6*Math.sin(1.67*t),py=seat*sy-h*Math.cos(a)-1.7*Math.sin(4.146*t)+3;
    if(lock) {
      const [x0,y0,x1,y1]=d[3+i],mid=d[5],slide=ease(94,380,460-left);
      const arc=Math.sin(Math.PI*spread);
      px=mix(px,x0-mid[0],spread)+17.2*(i-2)*arc+slide*(mid[0]-x);
      py=mix(py,y0-mid[1],spread)-17.4*arc+slide*(mid[1]-y);
      const delta=Math.atan2(y1-y0,x1-x0)-Math.PI/2-a;
      a+=turn*Math.atan2(Math.sin(delta),Math.cos(delta));
    }
    const bank=Math.sin(Math.PI*turn)*Math.cos(i*3);
    peakRelic(c,i,px,py,a,mix(seat*length*(.39+.61*arrival),1,turn),s>110,bank,.68*turn);
  }
}

function jadeTrace(c,x,y,a,b,t) {
  const wash=c.createLinearGradient(x,y,a,b);
  wash.addColorStop(0,"#87ecdc0a");
  wash.addColorStop(.14,"#87ecdc5d");
  wash.addColorStop(.78,"#87ecdc4b");
  wash.addColorStop(1,"#87ecdc00");
  line(c,x,y,a,b,wash,1.55);
  const frac=.1+.78*(t*2.5%1),len=Math.hypot(a-x,b-y);
  if (len<2) return;
  const from=Math.max(0,frac-25/len);
  line(c,x+(a-x)*from,y+(b-y)*from,x+(a-x)*frac,y+(b-y)*frac,"#d5fff367",1.32);
}

function bridalWicks(c,wicks,t) {
  if (!wicks) return;
  wicks.forEach(([x,y,size,flare],i)=>{
    const wind=3.1*Math.sin(7.4*t+i*2.31), f=flare*.01;
    c.save();c.translate(x,y);c.scale(size/100,size/100);
    glow(c,0,2,26+f*7,"#34fbe984");
    c.beginPath();c.moveTo(0,14);
    c.bezierCurveTo(-16,9,-14,-5,wind-4,-10);
    c.quadraticCurveTo(wind-1,-15,wind-3,-23);
    c.bezierCurveTo(wind+9,-10,3,-8,11,-3);
    c.bezierCurveTo(15,3,8,13,0,14);
    c.fillStyle="#12dadfe6";c.fill();
    c.strokeStyle="#04495c";c.lineWidth=1.2;c.stroke();
    c.beginPath();c.moveTo(0,13);c.bezierCurveTo(-10,8,wind,-1,wind-2,-8);
    c.bezierCurveTo(4,-1,11,9,0,13);c.fillStyle="#e8fffc";c.fill();
    c.restore();
  });
}

function swordPassage(c,packet) {
  const [x,y,gx,gy,angle,clip,ms,side]=packet;
  tear(c,gx,gy,angle/1000,ms/1000,side);
  if (clip<1000) blade(c,x,y,angle/1000,98,side+4,false,3+ms/1000,0,clip/1000);
}

// The client uses the host's paid tier and promotion clock. A long hold at
// low energy never produces false rifts, including while the meter resets.
function swords(c,p,front) {
  if (!p.blades) return;
  const u=p.blades[0]/1000, release=p.blades[1]/100, t=1.3*u;
  const [meter,rank,ms]=p.formation || [10*p.charge,p.tier,1300*(u-1)];
  const smooth=n=>{const v=Math.min(1,Math.max(0,n));return v*v*(3-2*v);};
  const lerp=(a,b,q)=>a+(b-a)*q;
  const split=smooth((meter-1670)/326), peak=smooth((meter-2660)/338);
  const ring=rank ? 1-smooth((ms-26)/199) : 0;
  const early=Math.min(u-1,0);
  const phase=TAU*early-.36*Math.sin(TAU*early)+3.14*Math.max(0,u-1);
  const edge=1-smooth((Math.min(p.x,800-p.x)-46)/110);
  const move=Math.sign(400-p.x)*76*edge, squeeze=1-.37*edge;
  const head=smooth((p.y-143)/102), h=.645+.355*head, down=37.2*(1-head);
  const fold=1-smooth(release/.97);

  if (!front && ((rank===2 && fold>.015) || rank===3)) {
    for (const side of [-1,1]) {
      if (rank===2) {
        c.save();
        c.translate(move+103*side*squeeze,down-10*h);
        c.rotate(-.32*side);
        c.scale(side*fold*squeeze*(1-.65*peak),h*fold*(.77+.23*smooth(ms/97)));
        c.beginPath(); c.moveTo(6,-95); c.quadraticCurveTo(-37,-10,-7,95);
        c.quadraticCurveTo(34,20,6,-95); c.fillStyle="#021325e6"; c.fill();
        c.strokeStyle="#20aba5b0"; c.lineWidth=2; c.stroke();
        c.beginPath(); c.moveTo(-7,94); c.quadraticCurveTo(35,20,6,-95);
        c.strokeStyle="#89fff0"; c.lineWidth=2.3; c.stroke();
        c.restore();
      } else {
        const lift=.48+.52*smooth(ms/142);
        const x=move+(83+26*lift)*side*squeeze,y=down-35*h;
        const [gx,gy,ga]=p.gates?.[side<0?0:1] || [x,y,764*side];
        blade(c,lerp(x,gx,release),lerp(y,gy,release),lerp(.764*side,ga/1000,release),
              lerp(93*h*lift,98,release),side+4,!p.gates,u,ring);
      }
    }
  }
  const poses=[0,1,2].map(i=>{
    const a=phase-TAU*(.25+i/3), x=Math.cos(a), z=Math.sin(a), slot=1-i;
    const g=smooth((u-.027*i)/(1-.027*i));
    const r=37.8+30.2*smooth(u*2.71)+18.1*g;
    const drift=Math.sin(t*3.69+1.97*i);
    const sx=move+lerp(102.6+4.2*drift,60.1+2.2*drift,peak)*slot*squeeze;
    const sy=down-(lerp(slot?10.5:98,slot?78.3:108.1,peak)+4.8*drift)*h;
    const ox=lerp(r*x*(1-.43*edge)+.397*move,sx,split);
    const oy=lerp((r-14.6)*z*.707-6.3-3.6*Math.sin(3.87*t+2.16*i)+13.7*(1-head),sy,split);
    const tilt=slot*lerp(-.25,.316,peak)+.042*Math.sin(4.1*t+2*i);
    const angle=lerp(.27*x-.91*z,tilt,split);
    const span=lerp(9.5+55.6*g,h*lerp(slot?85.5:77.8,slot?101:129,peak),split);
    return {i,ox,oy,angle,span,fore:z>0 && split<.5};
  });
  poses.sort((a,b)=>a.ox-b.ox || a.i-b.i);
  poses.forEach(({i,ox,oy,angle,span,fore},index)=>{
    if (fore!==front || u<.013*i) return;
    const lane=[1,0,2][index]; // the host sends centre, left, right
    const dx=(p.plan?.[lane]?.[0] ?? Math.min(770,Math.max(30,p.x+95*(index-1))))-p.x;
    blade(c,lerp(ox,dx,release),lerp(oy,-33,release),angle*(1-release),
          lerp(span,42,release),i,false,u,ring);
  });
}

// Same projection, scale and wrist poses as the Godot attendant. Draw the
// rear half of its orbit under the bride and leave the core on top.
function escort(c,p,tick,behind) {
  if (!p.guide || !attendant.naturalWidth || !!p.guide[4]!==behind) return;
  const [x,y,frame,side,,alpha]=p.guide;
  const unit=attendant.naturalWidth/4;
  if (alpha<=0) return;
  c.save();
  c.translate(x,y);
  c.scale(side,1);
  c.globalAlpha=alpha*.01;
  const turn= Math.sin(tick*.099), wave=c.createLinearGradient(0,4,0,46);
  wave.addColorStop(0,"#91ebf242");
  wave.addColorStop(.45,"#68eee553");
  wave.addColorStop(1,"#52d9f000");
  c.beginPath();
  c.moveTo(-5,5);
  c.bezierCurveTo(-10+7*turn,23,7-9*turn,27,-6,46);
  c.bezierCurveTo(10-9*turn,28,7+7*turn,19,6,5);
  c.fillStyle=wave;
  c.fill();
  c.drawImage(attendant,(frame%4)*unit,Math.floor(frame/4)*unit,unit,unit,-34,-34,68,68);
  c.restore();
}

// Each handful has its own launch tick and fixed palm offset. Once
// released it no longer follows either the attendant or the player.
function paperDrift(c,p,tick) {
  if (!p.guide || !p.paper || !paper.naturalWidth || !Array.isArray(p.paper[0])) return;
  const frac=v=>v-Math.floor(v);
  const ease=v=>{v=Math.max(0,Math.min(1,v));return v*v*(3-2*v);};
  const sheet=paper.naturalHeight;
  for (const [x,y,age,g,dx,dy] of p.paper) {
    const outward=dx<0 ? -1 : 1;
    const t=age/60, pickup=g===1;
    const count=pickup ? 14 : 18+g;
    const height=Math.min(112.5+5*g-(pickup ? 19.5 : 0),y-98);
    const breath=(tick-age)*.013+1.67;
    const wind=Math.sin(g*2.03+.47+breath);
    for (let i=0;i<count;i++) {
      const seed=frac(.618034*i+.241*g+.053), grain=frac(.3731*i+.173*g+.195);
      const salt=frac(.819*i+.577*g+.316), phase=frac(i*i*.1733+g*.3772+.25);
      const end=1.32+.52*seed-(pickup ? .12:0);
      if (t>=end) continue;
      const phi=6.283185*grain, dt=Math.max(0,t-.006*(i%3)-.006*grain);
      const apex=pickup ? .240:.291, u=Math.min(1,dt/apex);
      const from=p.guide[6]*.01, open=from+(1-from)*ease(dt/.168);
      const rise=u*(1.3+u*(.4-.7*u));
      const air=Math.max(0,dt-apex+.116-.159*salt);
      const fan=1-Math.exp(-4.5*air), spread=ease(air/.185);
      const sway=Math.sin(air*(5.1+grain*3.5)+phi);
      const flutter=Math.sin(air*(7.6+salt*3.7)+seed*6.283185);
      const range=(seed-.5)*239+16*Math.cos(phi+breath);
      const gust=(8.1+26*air)*wind+16.7*sway+6.4*flutter;
      const descent=Math.max(0,air-.032), drop=(113+124*grain)*descent*descent/(descent+.39);
      const loft=(98*(phase-.42)+18.7*flutter+8.6*sway)*fan;
      let px=x+dx+outward*(rise*(-14.7+7.8*wind)+(range+gust-41.3)*fan)
             +(grain-.5)*8.8*(1-spread)*open*open;
      let py=y+dy*(1-rise)-height*rise+drop-loft-(seed-.5)*13.3*(1-spread)*open*open;
      px+=outward*Math.max(0,121-height)*fan*(seed-.5);
      if (py<97) py=97-17*Math.exp((py-97)/17);
      const gap=Math.min(px-12,788-px);
      if (px<36) px=12+24*Math.exp((px-36)/24);
      if (px>764) px=788-24*Math.exp((764-px)/24);
      const clear=Math.hypot(px-p.x,(p.y-py-18)*.72);
      const human=i===3 || i===8 || i===14;
      const frame=human?(grain>.50?3:2):(salt>.72?1:0);
      const far=i>=16 || (pickup && i>=11);
      const size=(human ? 15.4+2.5*salt : 7.3+7.3*seed)*(.94+.085*spread)*(far ? .77 : 1)*open;
      const alpha=ease((end-t)/.32)*ease((gap+41)/52)*ease((861-py)/26)
          *(1-spread+spread*ease((clear-18.5)/22.1))*(.48+(.125+.268*phase)*spread)*(far ? .83 : 1);
      if (alpha<.01) continue;
      let turn=(outward*.24-.45*dt)*(1-spread)+(3.45*(grain-.5)+(seed-.5)*4.8*air+.32*sway)*spread;
      const wobble=Math.sin(air*5.53+breath+2.7*phi);
      const fall=1.43+2.76*(seed-.5)+wobble*.62+(grain>.49?1:-1)*(2.63+2.9*salt)*air;
      let pitch=(1.19+.14*grain+.061*rise)*(1-spread)+fall*spread;
      if (human) {
        turn+=(.90*sway+.59*flutter-turn)*.8*spread;
        pitch+=(.87*Math.sin(4.2*air+phi)-pitch)*spread*.87;
      }
      const tilt=(.73+.53*grain)*Math.sin(4.9*air+phi)+.26*flutter;
      c.save();
      c.translate(px,py);
      c.rotate(-turn);
      c.transform(Math.cos(tilt*spread*(human ? .73 : 1)),0,.21*Math.sin(pitch),Math.cos(pitch),0,0);
      c.globalAlpha=Math.min(.94,alpha*(human?1.08:.92));
      c.drawImage(paper,frame*sheet,0,sheet,sheet,-size*.5,-size*.5,size,size);
      c.restore();
    }
  }
}

// Red thread from the same host clock as the native flower. Use broad
// curved strokes at the small LAN viewport, with the anthers opening last.
function lily(c,q) {
  const [ms,since,x,y,caught,wing,tail,trace,alpha]=q[7];
  const arcing=Array.isArray(tail);
  if (arcing && trace.length>1) {
    c.save();c.globalAlpha=alpha*.007;
    c.beginPath();c.moveTo(...trace[0]);
    for (const point of trace.slice(1)) c.lineTo(...point);
    c.lineWidth=4;c.strokeStyle="#460b21";c.stroke();
    c.lineWidth=2;c.strokeStyle="#ff9380";c.stroke();c.restore();
  }
  if (x < (arcing ? -250 : -145)) return;
  const t=ms*.001, a=since*.001, side=q[1]==="sent" ? -1 : 1;
  const ease=v=>{v=Math.max(0,Math.min(1,v));return v*v*(3-2*v);};
  const open=ease((a+.013)/.31), tips=ease((a-.114)/.213);
  const moving=ease((a-.4)/.38), phase=5*Math.max(0,a-.4);
  const flying=1-ease((a+.10)/.26);
  c.save(); c.translate(x,y);
  if (arcing) {
    c.save();c.globalAlpha=ease(t/.126);
    let prev=[0,0];
    for (let j=0;j<tail.length;j++) {
      const at=tail[j], opacity=1-j/tail.length;
      c.globalAlpha=ease(t/.126)*opacity;
      line(c,...prev,...at,"#b40e29",(caught?13:9)*opacity+2);
      line(c,...prev,...at,"#ff5337",(caught?6:4)*opacity+1);
      prev=at;
    }
    c.restore();c.scale(.88,.88);
  }
  if (!arcing && q[1]==="ex" && !q[5]) {
    for (let i=4;i<q[6].length;i++) {
      const b=q[6][i-1], e=q[6][i];
      line(c,b[0]-x,b[1]-y,e[0]-x,e[1]-y,"#ffa597cb",3);
    }
  }
  const length=ease(t/.20);
  const end=-side*(210*flying+60)*(1-moving) + 76*(Math.sin(phase-2.4)-Math.sin(phase))*moving;
  const drop=length*(100-250*moving);
  if (!arcing) for (const k of [-1,1]) {
    c.beginPath(); c.moveTo(0,7);
    c.bezierCurveTo(length*(end*.31+31*k),drop*.38,length*(end*.77-20*k),drop*.8,end*length,drop);
    const stroke=c.createLinearGradient(0,0,end*length||.01,drop);
    stroke.addColorStop(0,k<0?"#f41c2f":"#ff664c");
    stroke.addColorStop(1,"#bf083000");
    c.strokeStyle=stroke;c.lineWidth=k<0?6:3;c.stroke();
  }
  glow(c,0,0,76,"#8a0017ba");
  if (caught && t<.21) {
    c.save();
    c.globalAlpha=1-ease((t-.035)/.157);
    glow(c,0,0,57,"#39fcff");
    arc(c,0,0,31*(1-t/.21),"#bfffff");
    c.restore();
    for (const d of [-1,1]) {
      c.beginPath(); c.moveTo(-69,28*d);
      c.bezierCurveTo(-24,58*d,22,-50*d,61,-29*d);
      c.strokeStyle="#ff3543";c.lineWidth=7*(1-t/.21);c.stroke();
    }
  }
  if (arcing && !caught) {
    const [dx,dy]=tail[0]||[0,0];
    const lean=dy/Math.max(1,Math.hypot(dx,dy));
    c.rotate(-side*(.17*wing+.16*Math.sin(5.3*t+.85*wing)+ease(t/.23)*(.42*lean-.09)));
  } else c.rotate(arcing ? -side*(.22*wing+.056*Math.sin(7.4*t)) : side*1.13*flying+.13*Math.sin(phase));
  const tone=c.createLinearGradient(-32,21,20,-28);
  tone.addColorStop(0,"#771028");tone.addColorStop(.48,"#e51b30");tone.addColorStop(1,"#ff4937");
  c.globalAlpha=ease(t/.11);
  for (const d of [-1,1]) {
    for (let i=0;i<7;i++) {
      c.save();c.scale(d,1);
      const u=i/6;
      c.rotate((.19+2.55*u)*open-.16);
      c.beginPath();c.moveTo(-1,16-12*open);
      c.bezierCurveTo(-29,-2,-12-14*open,-20-18*open,4-14*open,-34-11*open);
      c.bezierCurveTo(-4,-19,34*open+14,3,0,16-12*open);
      c.fillStyle=tone;c.fill();c.strokeStyle="#ff775492";c.lineWidth=1.8;c.stroke();
      c.restore();
    }
    if (tips>0) for (let j=0;j<6;j++) {
      const angle=-1.42+.385*j+.04*Math.sin(t*7+j);
      const ex=d*65*tips*Math.cos(angle), ey=54*tips*Math.sin(angle)+3;
      c.beginPath(); c.moveTo(d*4,2);
      c.quadraticCurveTo(ex,ey*.29+22*tips,ex,ey);
      c.strokeStyle="#ff652d";c.lineWidth=2.4;c.stroke();
      arc(c,ex,ey,2.8*tips,"#ffe59f");
    }
  }
  glow(c,0,3,12,"#ffb22a");
  c.restore();
}

// Draw from the signed age and the head fraction sent by the host. A thin
// sight line never hits. Past hops are just a cool, fading trace.
const clamp01 = x => Math.max(0,Math.min(1,x));
function reflection(c,detail,t) {
  c.save();
  for (let j=3;j<detail.length;j++) {
    const [ax,ay,bx,by,age,permille,live,marker]=detail[j];
    if (!Number.isFinite(age)) continue;
    const dx=bx-ax,dy=by-ay,length=Math.hypot(dx,dy);
    if(length<.01) continue;
    c.save();
    c.translate(ax,ay);c.rotate(Math.atan2(dy,dx));
    if (age<0) {
      const near=clamp01(1+age/440);
      line(c,0,0,length,0,"#1a191f7a",5);
      line(c,0,0,length,0,"#ffcd8369",2);
      c.lineDashOffset=-t*81;
      c.setLineDash([13,8]);
      line(c,0,0,length,0,"#ffe0a0",1.7+near);
      c.setLineDash([]);
      const bead=length*marker*.01;
      if(marker>0 && marker<100) {
        glow(c,bead,0,21,"#ff8a0cee");arc(c,bead,0,4.2,"#fffacf");
      }
    } else if(live) {
      const head=length*permille*.001;
      if(head<length) line(c,head,0,length,0,"#ffda8685",2);
      c.globalCompositeOperation="lighter";
      for(const [w,col] of [[36,"#ff60051c"],[24,"#fb590b59"],[17,"#ff801597"],[10,"#ffc15cf4"],[5,"#fffde6"]])
        line(c,0,0,head,0,col,w);
      glow(c,head,0,43,"#ffb236e6");
      for (let i=0;i<head/24;i++) {
        const x=(i*51.3+age*.8)%head,y=10*Math.sin(5*i+age*.009);
        line(c,x,y,x+Math.min(9,head-x),y*.94,"#fff8c9b9",1.7);
      }
    } else {
      c.globalAlpha=.9-.64*clamp01((age-211)/420);
      line(c,0,0,length,0,"#92f5ee9d",2.1);
    }
    c.restore();
  }
  c.restore();
}

function bronzeMirror(c,q) {
  const [uid,kind,,,,,,time,angle,diff,slot]=q;
  const main=kind==="boss", t=time/1000;
  const pulse=clamp01(1-Math.abs(diff-42)/155), open=clamp01((time-(main?306:420))/280);
  const n=angle*.001, tilt=(1-open)*6.24+open*(main?1.13:1.22);
  const width=Math.max(.10,Math.abs(Math.cos(tilt)));
  const appear=clamp01((time-slot*47)/146)*clamp01((10000-time)/320);
  if (!appear) return;
  const r=(main?51:33)*(1+pulse*.09);
  c.save();
  c.scale(appear,appear);
  glow(c,0,0,r*(2.05+pulse*.65),pulse>.04?"#ffaf36e8":"#e9822885");
  const dy=Math.hypot(width*Math.sin(n),Math.cos(n));
  c.save(); c.translate(r*(width*width-1)*Math.sin(n)*Math.cos(n)/dy,r*dy);c.rotate(.17*Math.sin(t*5+uid));
  line(c,0,-4,0,r*.32,"#6a2214",6);arc(c,0,r*.14,4.5,"#dd3220");
  arc(c,0,r*.34,3.4,gold);
  for(const side of [-1,1]) line(c,0,r*.41,side*4,r*(.73+.1*side),"#e6432a",3.5);
  c.restore();
  c.save();
  c.rotate(n);
  for(let j=5;j>0;j--){
    c.save();c.translate(-j*r*.05*Math.sin(tilt),0);c.scale(width,1);
    arc(c,0,0,r,j===5?"#592913":j===3?"#ffc66b":"#a45721");c.restore();
  }
  c.scale(width,1);
  arc(c,0,3,r+2,"#532016");arc(c,0,0,r,"#bd6122");
  arc(c,0,0,r*.96,"#ffda84",3);
  arc(c,0,0,r*.86,"#793f15",4);
  const face=c.createLinearGradient(-r*.38,-r,r*.26,r);
  face.addColorStop(0,"#141b24");face.addColorStop(.25,"#3c6e74");
  face.addColorStop(.46,"#99d5cc");face.addColorStop(.48,"#e0f4d9");
  face.addColorStop(.52,"#aad9d0");face.addColorStop(.72,"#306c78");
  face.addColorStop(1,"#112c3c");
  arc(c,0,0,r*.8,face);
  arc(c,0,0,r*.803,"#ffd787",1.9);
  for(let j=0;j<8;j++){
    c.rotate(TAU/8);
    const d=r*(j%2?.129:.187);
    c.beginPath();c.moveTo(-d,-r*.95);c.lineTo(0,-r-1.5*d);c.lineTo(d,-r*.95);c.lineTo(0,-r+d);
    c.closePath();c.fillStyle="#ffc36e";c.fill();
    arc(c,0,-r,d*.44,j%2?"#b43117":"#80e8d7");
  }
  const x=r*.38, y=0;
  glow(c,x,y,r*.68,"#e8fff9db");arc(c,x,y,r*.139,"#fffef5");
  arc(c,0,0,r*.63,"#fffde5c9",1.6,n+.16,n+1.75);
  // A bronze rosette is the back of the vessel. The polished surface is
  // revealed only as it finishes turning toward the player.
  if (open<1) {
    c.save();c.globalAlpha=1-open;
    arc(c,0,0,.79*r,"#673d1e");
    arc(c,0,0,.63*r,"#d49452",2);
    for(let i=0;i<6;i++){
      c.rotate(TAU/6);
      arc(c,0,-r*.28,r*.21,"#e4b26b",1.9);
    }
    arc(c,0,0,r*.14,gold);
    c.restore();
  }
  if (pulse>.0) {
    c.globalAlpha=clamp01(pulse);
    arc(c,0,0,r*.82,"#fff4b5");
    glow(c,0,0,r*1.6,"#ffc250db");
  }
  c.restore();
  c.restore();
}

// Only the host advances the clock. A reconnect gets the ringing strings
// and the moving target, including the rest after the third pluck.
// Original seal-inspired forms. 宮 商 角 徵 羽
const gongche=["M50 7V16 M10 66Q9 36 20 26Q30 16 50 16T80 26Q91 36 90 66 M29 32 Q50 28 71 32 L69 48 Q50 51 31 48Z M53 50Q53 58 44 63 M24 64Q50 60 76 64L74 86Q50 91 26 86Z", "M50 7V16 M13 17 Q50 14 87 17 M28 20Q31 32 44 36 M72 20Q69 32 56 36 M12 89V39Q50 33 88 39V89 M42 38Q42 52 23 58 M58 38Q58 52 77 58 M32 65Q50 61 68 65V82Q50 86 32 82Z", "M40 8 Q36 21 13 32 M37 15 L71 12Q68 21 53 32 M10 90 Q23 80 23 59L23 34 Q52 29 82 33V78Q82 91 66 89 M52 34V85 M23 50Q53 47 82 49 M22 68Q53 65 82 67", "M23 11Q21 21 6 29 M24 32Q21 43 6 52 M17 44V89 M32 15V29H57V15 M45 8V29 M30 41H58 M45 42V80 M33 53V83 M45 59H55 M26 85L58 78 M76 10Q76 26 63 39 M71 28H94 M87 29Q87 71 59 91 M67 46Q72 76 94 88", "M9 21Q21 12 43 12V73Q43 87 28 90 M12 36Q21 40 25 51 M9 76Q31 65 43 41 M56 21Q68 12 90 12V73Q90 87 75 90 M59 36Q68 40 72 51 M56 76Q78 65 90 41"].map(path=>new Path2D(path));
function qinPick(c,note,t,age=-1) {
  if(age>=.158)return;
  const ease=x=>{x=Math.min(1,Math.max(0,x));return x*x*(3-2*x)};
  const u=ease(age/.145),size=.79+.21*ease(t/.047);
  c.save();
  c.globalAlpha*=1-ease((age-.016)/.138);
  const w=13*Math.sin(note*4+4-t*8);
  c.beginPath();c.moveTo(-8,11);c.quadraticCurveTo(-w,29,w,55);c.quadraticCurveTo(5-w,32,8,11);
  c.fillStyle="#05282288";c.fill();
  c.translate(0,u*10);
  c.transform(size*(.49+2.17*u),0,-.018-.23*u,size*(.62-.40*u),0,0);
  c.translate(-50,-50);
  const ink=c.createLinearGradient(0,0,22,95);
  ink.addColorStop(0,"#ffe8a8");ink.addColorStop(.44,"#ffd78b");ink.addColorStop(1,"#89edcc");
  c.lineJoin=c.lineCap="round";c.lineWidth=note===3?5:6.4;
  c.strokeStyle="#04241f";c.shadowColor="#031d19";c.shadowBlur=6;c.lineWidth+=5;
  c.stroke(gongche[note]);c.shadowBlur=0;c.lineWidth-=5;c.strokeStyle=ink;c.stroke(gongche[note]);c.restore();
}

function qinStops(c,p) {
  for (const [x,y,span,age,i,chord,contact=0,left=0,ready=1] of p.strings || []) {
    const wave=age<0?0:Math.exp(-age*.114),bend=wave*19*Math.sin(age*1.1+.93);
    const hot=chord || p.beat?.[2], dye=chord?"#ffe1a6":i?"#79edf3":"#ffc375";
    c.save(); c.translate(x,y); c.globalAlpha=age===-2?.54:ready||age<0?.94:.44+.5*Math.min(1,3*wave);
    if(wave) {
      c.save();
      c.beginPath();c.rect(-span,-28,span*2,56);c.clip();
      c.globalAlpha*=wave;
      c.fillStyle=dye+"35";c.fillRect(-span,-28,span*2,56);
      const ripple=Math.min(26,age*2.85);
      for(const side of [-1,1])line(c,-span,side*ripple,span,side*ripple,dye+"a6",1.8);
      c.restore();
    }
    c.beginPath();
    for(let k=0;k<=32;k++){
      const u=k/16-1;
      const y=(1-u*u)*(bend+5*wave*Math.sin(8*u+age*1.97));
      if(k===0)c.moveTo(-span,y);else c.lineTo(span*u,y);
    }
    c.lineWidth=8+7*wave;c.strokeStyle=dye+"38";c.stroke();
    c.lineWidth=hot?2.8:2.2;c.strokeStyle=dye;c.stroke();
    for(const x0 of [-span,span]){
      c.save();c.translate(x0,0);c.rotate(Math.PI/4);
      c.fillStyle=dye;c.fillRect(-3.8,-3.8,7.6,7.6);c.restore();
    }
    for(let n=0;n<left;n++){
      const u=-.865+.066*n;
      arc(c,u*span,(1-u*u)*(bend+5*wave*Math.sin(8*u+age*1.97)),3.15,"#fff6d8");
    }
    if(wave){
      c.globalAlpha*=wave;
      for(const s of [-1,1]){
        const at=contact+s*age*17.5;
        if(Math.abs(at)<=span)arc(c,at,bend*(1-(at/Math.max(span,1))**2),5,"#fff2db");
      }
      glow(c,contact,0,28,"#fffad8ff");
    }
    c.restore();
  }
  if (p.tide!=null) {
    const dt=p.tide/60;
    c.save(); c.globalAlpha=.52*Math.min(1,(.64-dt)*2.2);
    for (let k=0;k<7;k++) {
      const span=Math.max(0,Math.min(389,(dt+.58-k*.045)*1000));
      const h=260+68*k-1000*Math.max(0,dt)**2;
      line(c,400-span,h,400+span,h,"#d0ffff",2.3);
    }
    c.restore();
  }
}
// This small corner of the flight is time-indexed by the authoritative
// age. The moon always has a fixed centre above the prow and unscaled contact edge.
function duet(c,q,x,y,me) {
  const [,ms,age]=q.slice(7);
  const frame=Math.min(99,Math.floor(age/100));
  const r=q[4], lit=Math.exp(-ms*.005);
  if(ensemble.naturalWidth){
    const w=ensemble.naturalWidth/10,h=ensemble.naturalHeight/10;
    if(frame>0){
      const d=Math.hypot((me.x-153)/199,(me.y-145)/140);
      const u=Math.min(1,Math.max(0,(d-.74)/.60));
      c.save();c.globalAlpha*=.23+.77*u*u*(3-2*u);
      c.drawImage(ensemble,frame%10*w+.5,Math.floor(frame/10)*h+.5,w-1,h-1,-x,-y,336,240);
      c.restore();
    }
    // Cell zero contains just the disc. Keep its radius and continuous
    // centre independent of the other exposures of the skiff.
    const a=Math.min(1,age/520,Math.max(0,(9930-age)/600)), span=r*174/53;
    c.save();
    c.globalAlpha*=a;
    if(lit>.01)glow(c,0,0,69+lit*7,"#ffcf8026");
    c.drawImage(ensemble,(w-h)/2,0,h,h,-span/2,-span/2,span,span);
    c.restore();
  }else{
    arc(c,0,0,r,"#ffe7b6");
    arc(c,0,0,r,"#d79b57",2);
  }
}
// The server sends a fixed line or a circular lip, never a client timer.
function songOmen(c,shot,bx,by){
  const [sx,sy,direction,voice,stage,mx,my,shape,r]=shot;
  const charge=stage/100, angle=direction*.001, cut=voice===1;
  c.save();c.translate(-bx,-by);
  const color=cut?"#93eaff":"#ffcf83";
  if(voice)arc(c,sx,sy,2.6+1.3*charge,color+"c6");
  if(!voice){
    const gap=shape*.001;
    arc(c,sx,sy,r,"#ff996aca",2.6,angle+gap,angle+TAU-gap);
    arc(c,sx,sy,4+13*(1-charge),"#ffdfb5ce",1.65);
    for(const u of [angle+gap,angle-gap]){
      const x=Math.cos(u),y=Math.sin(u),l=r+17+39*charge;
      line(c,sx+r*x,sy+r*y,sx+l*x,sy+l*y,"#adffddad",2.1);
      arc(c,sx+r*x,sy+r*y,3.45,"#ffe8c5");
    }
  }else{
    c.beginPath();c.moveTo(sx,sy);
    for(let i=9;i+1<shot.length;i+=2)c.lineTo(shot[i],shot[i+1]);
    c.strokeStyle=color+"94";c.lineWidth=1.75;c.stroke();
    arc(c,mx,my,3.6,color+"c8");
    const j=9+2*Math.round((shot.length-11)*.5*(.03+.25*charge));
    c.translate(shot[j],shot[j+1]);c.rotate(angle-Math.PI/2);
    c.globalAlpha*=.45+.36*charge;
    c.beginPath();c.moveTo(-shape*.001,-5);c.quadraticCurveTo(0,5,shape*.001,-5);
    c.strokeStyle="#ff856e";c.lineWidth=4.7;c.stroke();
    c.strokeStyle="#ffe7b4";c.lineWidth=1.9;c.stroke();
  }
  c.restore();
}
function songHead(c,d,px){
  const [heading,,r,voice,ms,mouth,amplitude]=d;
  const angle=heading*Math.PI/180, t=ms*.001;
  c.save();c.lineCap="round";
  if(!voice){
    const gap=mouth*.001,a=angle+gap,b=angle+TAU-gap;
    const wash=c.createLinearGradient(-r,0,r,0);
    wash.addColorStop(0,"#68d7ff86");wash.addColorStop(1,"#ffc567ab");
    arc(c,0,0,r-6,wash,18,a,b);
    for(let j=0;j<2;j++){
      c.beginPath();
      for(let n=0;n<=84;n++){
        const u=a+(b-a)*n/84;
        const radius=r-12-j*10+4*Math.sin(u*11-t*6+j);
        c.lineTo(Math.cos(u)*radius,Math.sin(u)*radius);
      }
      c.strokeStyle=wash;c.lineWidth=j?1.6:2.8;c.stroke();
    }
    arc(c,0,0,r,"#ff5649",6,a,b);arc(c,0,0,r,"#fff0d5",2.2,a,b);
    for(const u of [a,b]){
      const x=Math.cos(u)*r,y=Math.sin(u)*r;
      glow(c,x,y,23,"#ffae56eb");arc(c,x,y,4,"#fff0c6");
    }
  }else{
    if(voice===-1){
      const length=Math.min(158,t*664);
      const f=x=>39*amplitude*.001*Math.sin((x-17)*TAU/766);
      for(let j=-1;j<=1;j++){
        c.beginPath();c.moveTo(0,0);
        for(let k=1;k<=26;k++){
          const u=k/26, x=-length*u*Math.cos(angle);
          c.lineTo(x,f(px+x)-f(px)+u*16*Math.sin(u*7-9*t+j*1.8));
        }
        c.strokeStyle=j?"#ffd279bd":"#ffeabece";c.lineWidth=j?1.6:2.8;c.stroke();
      }
    }
    c.rotate(angle-Math.PI/2);
    c.translate(0,-9);
    c.save();c.globalAlpha*=.56;qinCrest(c,r*.89,voice===1?"#83d4ff":"#ffb758");c.restore();
    c.translate(0,9);
    qinCrest(c,r,"#ff5449");
  }
  c.restore();
}

// The hit-test and the native renderer use this same parabolic front.
// Offsets, trail and half-width are sampled by the duel, never by a timer.
function qinWave(c,r,d) {
  const [note,lit,mask=0,offset,lag,wing,age=1000]=d;
  const ink=mask===3?"#4fefd8":mask===2?"#66c9f0":mask?"#ffbb51":["#cb8aff","#ba94ff","#91b7f2"][note];
  const gleam=mask===3?"#e4fff5":mask===2?"#d8f5ff":mask?"#fff3c7":lit?"#f7ecd8":"#e9ddff";
  function front(cx,cy,a,side){
    if(a<1)return;
    c.save();c.translate(cx,cy);
    const curve=.0011*a*a;
    const color=side?"#5ed9f9":ink;
    const ribbon=(y,width,tone)=>{
      c.beginPath();
      c.moveTo(-a,y+curve);c.quadraticCurveTo(0,y-curve,a,y+curve);
      c.lineWidth=width;c.strokeStyle=tone;c.stroke();
    };
    ribbon(5,22,color+"39");ribbon(0,9,color+"8a");
    ribbon(14,2,color+"bb");ribbon(7,2.3,color+"e0");
    ribbon(0,mask?4.4:3.2,gleam);
    if(mask)for(const s of [-1,1]){
      const u=s*Math.min(.87,age*.0058)*a;
      glow(c,u,.0011*u*u,14,"#fffbd7eb");
    }
    c.restore();
  }
  if(d.length>=9 && d[8]<158)qinPick(c,d[7],d[8]*.001+.06,d[8]*.001);
  front(0,0,r,false);
  if(mask===3)for(const s of [-1,1])front(s*offset,lag,wing,true);
}

function qinCrest(c,span,color) {
  c.beginPath();c.moveTo(-span,-7);c.quadraticCurveTo(0,7,span,-7);
  c.lineWidth=17;c.strokeStyle=color+"68";c.stroke();
  c.lineWidth=6;c.strokeStyle=color;c.stroke();
  c.lineWidth=2.6;c.strokeStyle="#fff3cc";c.stroke();
  arc(c,0,0,5,"#fff5dd");
}

export class Lane {
  constructor(canvas) {
    const c = this.c = canvas.getContext("2d", {alpha:false});
    c.textAlign = "center";
    c.textBaseline = "middle";
    c.lineCap = "round";
    this.data = null;
    this.previous = new Map();
    this.loop = t => {
      if (!this.data) return;
      this.paint(t);
      this.raf = requestAnimationFrame(this.loop);
    };
  }

  clear() {
    cancelAnimationFrame(this.raf);
    this.data = null;
    this.previous.clear();
  }

  pilot(c,p,t) {
    // The LAN client pushes packets and the standalone player renders
    // immediately. Both arrive here. Load only the performer in this lane.
    if (this.restId !== p.id) {
      this.restId = p.id;
      this.rest = skin("/idle"+p.id+".webp");
    }
    const pose = p.guard > 2390 ? 3 : p.cast ? 2 : p.charge > 0 ? 1 : 0;
    const img = this.rest;
    const mix = p.idle && !pose && !p.focus && !p.hurt && !p.stun && img?.naturalWidth
      ? p.idle[1]/100 : 0;
    const size = this.paintActor ? 243 : 233;
    const normal = ctx => {
      if (!this.paintActor || !this.paintActor(ctx,p,t)) sprite(ctx,p.id,pose,size);
    };
    if (!mix) return normal(c);
    // A row holds one second. The same host tick can be drawn many times.
    const cell = img.naturalWidth/12;
    const n = Math.floor(p.idle[0]/5) % (12*img.naturalHeight/cell);
    const kick = p.recoil ? 1.8*Math.sin(Math.PI*p.recoil/130) : 0;
    const rest = ctx => ctx.drawImage(img,n%12*cell,Math.floor(n/12)*cell,cell,cell,
      -size/2,kick-size/2,size,size);
    if (mix===1) return rest(c);
    // Blend premultiplied layers offscreen so the body stays opaque.
    if (!this.blend) {
      const layer=document.createElement("canvas");
      layer.width=layer.height=288;
      this.blend=layer.getContext("2d");
    }
    const b=this.blend;
    b.clearRect(0,0,288,288); b.save(); b.translate(144,144);
    b.globalAlpha=1-mix; normal(b);
    b.globalCompositeOperation="lighter"; b.globalAlpha=mix; rest(b);
    b.restore();
    c.drawImage(b.canvas,-144,-144);
  }

  push(next) {
    const last = this.data;
    this.previous.clear();
    this.time = performance.now();
    if (last && last.epoch === next.epoch && next.tick > last.tick) {
      this.dt = (next.tick - last.tick) * 1000 / 60;
      for (const obj of last.pieces) this.previous.set(obj[0],obj);
    }
    this.data = next;
    if (!last) this.raf = requestAnimationFrame(this.loop);
  }

  paint(now) {
    const c = this.c, s = this.data, p = s.me;
    // Smooth in-flight objects for at most one extra simulation tick. The
    // player's core and all warning markers stay exactly at the last snapshot.
    const elapsed = Math.max(0,Math.min(16,now-this.time));
    const t = s.tick / 60 + elapsed / 1000;
    const ink = this.roster.palette[p.id];
    c.fillStyle = "#1b4346"; c.fillRect(0,0,800,900);
    if (this.paintStage) this.paintStage(c,s,t);
    else if (scroll) {
      const drift = Math.floor(s.tick * .83) % scroll.height;
      c.drawImage(scroll,0,drift);
      c.drawImage(scroll,0,drift-scroll.height);
      c.fillStyle = "#09273180"; c.fillRect(0,0,800,900);
    }
    const wash = c.createLinearGradient(0,0,0,900);
    wash.addColorStop(0,"#081c27ad"); wash.addColorStop(.23,"#1037400c");
    wash.addColorStop(.72,"#1b373305"); wash.addColorStop(1,"#011d26c9");
    c.fillStyle = wash; c.fillRect(0,0,800,900);
    for (let i=0;i<28;i++) {
      const x = (i*263 + 29*Math.sin(t*.42+i)+800)%800;
      const y = (i*147 + t*(24+8*(i%5)))%910;
      arc(c,x,y,i%4+1,"#f6e6ab71");
    }
    if (this.paintSpell && p.id!==4) this.paintSpell(c,s,t);
    else if (p.guard > 1800) {
      const r = (3000-p.guard)*.84;
      arc(c,p.x,p.y,r,"#ffcc6617");
      arc(c,p.x,p.y,r,gold,5);
      if(p.id===4) {
        const u=(3000-p.guard)/1000,after=u-.60;
        const down=Math.max(0,Math.min(1,(u-.38)/.22)),rise=Math.min(1,u/.34);
        c.save();c.translate(400,515);
        bronzePot(c,533*rise,Math.min(1,Math.max(0,after*5)),0,false,t);
        if(u<.98)tool(c,2,-145*(1-down),-262-41*(1-down),262*rise*(1-Math.max(0,after/.38)),-Math.PI*.5-.71*(1-down));
        if(after>0)glow(c,0,-178,193*(1-after/.75),"#ffbb46dd");
        c.restore();
      } else label(c,this.roster.bombs[p.id],400,237,52,gold);
    }
    if (p.id===1) wedding(c,p);
    if (p.passages) for (const slot of p.passages) swordPassage(c,slot);
    // Same release points and active line segment as on the host.
    if (p.silk) for (const [x,y,a,b] of p.silk) {
      line(c,x,y,a,b,"#620927",7);
      line(c,x,y,a,b,"#ff7288",3);
      const f=(t*1.02)%1;
      arc(c,x+(a-x)*f,y+(b-y)*f,5,"#a0fff9");
    }
    if (p.plan) {
      if (p.id===0) for (const [x,y] of p.plan) {
        jadeTrace(c,x,y-47,x,Math.max(67,y-139),t);
      }
      if (p.id===2) for (const [x,y] of p.plan) {
        arc(c,x,y,14,"#811815be");
        arc(c,x,y,14,"#ffe998",2.5);
        line(c,x,y-9,x,y+9,"#fff3be",2.5);
        line(c,x-6,y-2,x+6,y-2,"#fff3be",2.5);
      }
      if (p.id===4 && p.forge) {
        const [x,y]=p.plan[0],rank=p.forge[1];
        if(rank===1) line(c,x,y,x,p.y-67,"#adeaff92",2);
        if(rank===2) for(let j=-4;j<=4;j++) {
          const spread=j*(Math.abs(j)===1?.092:.217);
          line(c,x,y,x+94*Math.sin(spread),y-94*Math.cos(spread),"#ffd584bd",2);
        }
        if(rank===3) {
          for(let j of [-1,1]) line(c,x+j*73,y,x+j*73,y+46,"#85e3ffb2",3);
          if(p.plan[1] && y-p.plan[1][1]>42) {
            for(let i=0;i<3;i++) arc(c,...p.plan[1],22,"#ffcf89ca",2,i*TAU/3,i*TAU/3+.9);
            arc(c,...p.plan[1],4,gold);
          }
        }
        arc(c,x,y,8,gold,3);
      }
    }
    if (p.call) for (const side of [-1,1]) arc(c,p.x+side*27,p.y-72,5,"#baff8f");
    if (p.hunt) arc(c,...p.hunt,44,"#baff8f",4);
    if (p.strings || p.tide!=null) qinStops(c,p);
    if (p.beat) {
      const [phase,interval,flash]=p.beat;
      const y=p.y+50;
      line(c,p.x-89,y,p.x+89,y,flash?"#fffde9":"#cb9bfc",flash?5:2.5);
      for (const side of [-1,1]) arc(c,p.x+side*(15+74*(1-phase/interval)),y,flash?9:5,flash?"#fffde9":"#cb9bfc");
    }
    for (const q of s.pieces) {
      if (q[1]==="boss" && q[6][2]===4) reflection(c,q[6],t);
    }
    for (const [x,y,direction] of p.entrances || []) {
      c.save();
      c.translate(x,y);
      c.rotate(-direction*Math.PI/2);
      c.fillStyle=gold;
      c.beginPath();c.moveTo(-9,-8);c.lineTo(9,-8);c.lineTo(0,10);c.closePath();c.fill();
      c.restore();
    }
    const threats = [];
    for (const q of s.pieces) {
      if (Array.isArray(q[7])) {
        if (q[5] && Math.abs(q[7][2]-q[2])>78) this.warning(q);
        threats.push(q);
      }
      else if (q[5] && q[1] !== "orb" && q[1] !== "return") this.warning(q);
      else if (["orb","return","ex","bolt","fiend","thunderfall"].includes(q[1])) threats.push(q);
      else this.item(q,t,ink,elapsed);
    }
    c.save();
    c.translate(p.x,p.y);
    if (p.immune) sigil(c,0,0,80,gold,-t*2);
    swords(c,p,false);
    if (p.id===2 && p.charge>20) {
      const room=Math.min(1,Math.max(0,(p.y-143)/120));
      thunderSlip(c,Math.min(740-p.x,26+62*(1-room)),-40-63*room,
        40+14*room,-.07,Math.min(1,(p.charge-20)/80));
    }
    escort(c,p,s.tick,true);
    if (p.hurt && s.tick%6 < 3) c.globalAlpha = .48;
    c.save();
    c.translate(0,3*Math.sin(t*3));
    this.pilot(c,p,t);
    c.restore();
    if(p.forge && !p.charge) {
      if (p.forge[0]===2) tool(c,2,61,-74,79,-.36);
      else if(p.forge[0]) glow(c,-51,-61,18,gold);
    }
    escort(c,p,s.tick,false);
    bridalWicks(c,p.wicks,t);
    swords(c,p,true);
    c.restore();
    paperDrift(c,p,s.tick);
    for (const q of threats) this.item(q,t,ink,elapsed);
    if (p.stun) label(c,"挣脱",p.x,p.y-70,26,gold);
    if (p.hurt) {
      c.strokeStyle = "#ff6d5ba8"; c.lineWidth = 14; c.strokeRect(0,0,800,900);
    }
  }

  warning(q) {
    const c = this.c;
    const [,kind,x,y,r,percent] = q;
    if (kind==="ex" && q[6][0]===0) {
      const side=x<400?-1:1;
      tear(c,x,y,q[6][1]*Math.PI/180-Math.PI/2,.18*(1-percent/100),side);
      return;
    }
    arc(c,x,y,r+9,"#431c23bc");
    arc(c,x,y,r+10,red,4,-Math.PI/2,-Math.PI/2+TAU*percent/100);
    label(c,kind==="ex" ? "危" : "↓",x,y,32,gold);
  }

  item(q,t,ink,elapsed) {
    const c = this.c;
    if (Array.isArray(q[7])) {lily(c,q); return;}
    const [uid,k,x,y,r,,d] = q;
    const prev = this.previous.get(uid);
    let dx=0,dy=0;
    if (prev && (!prev[5] || k === "orb" || k === "return") && prev[1] === k && Math.abs(x-prev[2])+Math.abs(y-prev[3]) < 110) {
      dx = (x-prev[2])*elapsed/this.dt;
      dy = (y-prev[3])*elapsed/this.dt;
    }
    c.save();
    c.translate(x+dx,y+dy);
    switch (k) {
      case "foe":
      case "fiend": {
        const big = k === "fiend";
        const id = big ? 4 : (this.roster.stage + [0,2,3,1][d[0]]) % 4;
        arc(c,0,4,r+10,big ? "#681922d0" : "#14262b9d");
        c.rotate(.09*Math.sin(4*t+uid)+(big ? 0 : (d[3] || 0)*.0068));
        if (!big) {
          const hp=Math.min(5,Math.max(1,d[2]||1));
          const aura=["#ff6741","#ffbf52","#45edaa","#489cff","#cf85ff"][hp-1];
          c.save();
          c.shadowColor=aura;
          c.shadowBlur=4+hp*3;
          sprite(c,id,4,r*5.1);
          c.restore();
        } else sprite(c,id,4,144);
        if (d[1] || big) sigil(c,0,0,r+14,big ? red : "#98d7ff",t*1.4);
        if (big) label(c,"危",0,-69,28,red);
        else if (d[0] === 3) arc(c,21,-17,7,gold);
        break;
      }
      case "shot": case "cinder": case "fox": case "bolt":
        if(k==="bolt" && d[1]===0) {
          const roll=Math.sin(.01213*d[3]+d[2])*Math.min(1,d[3]/150);
          peakRelic(c,d[2],0,0,d[0]*Math.PI/180-Math.PI/2,1,true,roll,1);
          break;
        }
        if (d[1]===5) {
          if(k==="bolt")songHead(c,d,x+dx);
          else qinPick(c,d[4]??Math.max(0,Math.min(4,Math.floor(x/160))),(d[3]??0)*.001);
          break;
        }
        if(d[1]===4) {
          c.rotate(d[0]*Math.PI/180);
          if(k!=="shot")ironSpark(c,t,uid,k==="cinder" && !d[2]?r*.76:r,k==="bolt");
          else {
            const heavy=d[2]===2;
            line(c,-r*.23,0,-r*3.3,0,d[3]?"#ffab57b4":"#87dbff88",r*.61);
            if (d[3]) glow(c,0,0,r*2.3,"#ffae48bf");
            tool(c,heavy?2:4,0,0,(heavy?80:56)*(d[3]?1.19:1),Math.PI*.5+(heavy ? .4*Math.sin(t*12) : 0));
          }
          break;
        }
        if(k==="bolt" && d[1]===3) {
          c.rotate((d[0]-90)*Math.PI/180);
          foxLight(c,0,0,r,t+uid*.3);
          break;
        }
        if (d[1]===2 && scarlet) {
          if (k==="bolt") arc(c,0,0,r,red,3);
          thunderSlip(c,0,0,k==="bolt"?19:17,d[0]*Math.PI/180+Math.PI/2);
          break;
        }
        c.rotate(d[0]*Math.PI/180);
        line(c,-r*2.9,0,r,0,k === "bolt" ? "#ff502d" : ink,r*1.2);
        line(c,-r*1.4,0,r,0,k === "bolt" ? "#fff498" : "#fffef3",r*.47);
        if (k === "bolt") arc(c,0,0,r+4,red,3);
        if (k === "fox") arc(c,0,0,r,mint,4);
        break;
      case "orb": case "return": case "sent":
        if (d.length) flame(c,r,d,t*8+uid*2.4);
        else glow(c,0,0,r*1.5,mint);
        break;
      case "ex":
        if (d[0] === 0) {
          if (d.length>=4) {
            jadeTrace(c,d[2][0]-x,d[2][1]-y,d[3][0]-x,d[3][1]-y,t);
            tear(c,0,0,d[1]*Math.PI/180-Math.PI/2,.22,1,x);
          }
          blade(c,0,0,d[1]*Math.PI/180+Math.PI/2,115,uid,false,t+1,0);
          break;
        }
        for (let i=3;i<d.length;i++) line(c,d[i-1][0]-x,d[i-1][1]-y,d[i][0]-x,d[i][1]-y,"#ffd79ab5",5);
        if (d[0]===5) {
          c.rotate(d[1]*Math.PI/180-Math.PI/2);
          qinCrest(c,38,"#ff5684");break;
        }
        if (d[0]===4) {
          arc(c,0,0,r+8,red,4);
          tool(c,5,0,0,94,t*6);
          break;
        }
        if (d[0]===2 && scarlet) {
          arc(c,0,0,r,red,4);thunderSlip(c,0,0,34,.075*Math.sin(8*t));break;
        }
        arc(c,0,0,r,"#7f2026"); sigil(c,0,0,r,red,4*t);
        label(c,["剑","劫","雷","狐","刃","弦"][d[0]],0,0,31,gold);
        break;
      case "thunderfall": fallingThunder(c,uid,y,d[0],d[1]); break;
      case "blast": case "stamp":
        glow(c,0,0,r,gold+"a0");
        sigil(c,0,0,r,k === "stamp" ? gold : "#ffe7baba",t);
        if (k === "stamp") {
          if (scarlet) thunderSlip(c,0,0,35,.095*Math.sin(uid),d[0]>220?1:null);
          else label(c,"雷",0,0,53,"#ffe295");
        }
        break;
      case "fan":
        for (const point of d) {
          line(c,0,0,point[0]-x,point[1]-y,"#fa656c",9);
          arc(c,point[0]-x,point[1]-y,17,gold,4);
        }
        arc(c,0,0,r,"#bc2529b3");
        for (let i=0;i<12;i++) line(c,0,0,r*Math.cos(i*TAU/12+t),r*Math.sin(i*TAU/12+t),"#ffd1808c",3);
        arc(c,0,0,r,gold,4); arc(c,0,0,9,"#f5c979"); break;
      case "sword": {
        const tail=d.length ? Math.max(0,Math.min(180,.63*d[0])) : 180;
        if (tail>0) line(c,0,tail,0,-42,"#53dcdc48",r*.96);
        blade(c,0,.5*tail-21,0,42+tail,uid,false,1+t,0);
        break;
      }
      case "sound":
        qinWave(c,r,d);break;
      case "relic": {
        const [rank,step,ms,flash,life]=d;
        if (rank===0) {
          const up=Math.min(1,ms/140);
          bronzePot(c,(111+8*flash/140)*up,up,flash/140,false,t);
        } else if(rank===4) {
          const u=Math.min(1,ms/200), arcUp=4*u*(1-u);
          const age=Math.max(0,ms-200), bounce=Math.sin(Math.PI*Math.min(1,age/260));
          const fade=Math.max(0,1-Math.max(0,age-105)/204);
          const x0=-34*arcUp,y0=-29*arcUp-17*bounce;
          if(step) {
            c.globalAlpha*=Math.max(0,1-age/340);
            arc(c,0,0,Math.max(1,r*Math.min(1,age/116)),"#f5a646cc",4);
            glow(c,0,0,r*.85,"#f6a341bb");
          }
          glow(c,x0,y0,43*fade,"#ffc362c0");
          tool(c,2,x0,y0,(86+137*Math.min(1,u/.6))*fade,-1.91*(1-u*u*(3-2*u))-.56*bounce);
        } else if (rank===1) {
          const p=this.data.me;
          line(c,0,0,p.x-x,p.y-y-38,"#ffda883e",2);
          arc(c,0,0,48,step?gold:"#7feaff",2);
          tool(c,2,0,0,145,-ms*.015);
        } else if(rank===2) {
          const u=Math.min(1,ms/183),f=Math.max(0,1-(ms-353)/270);
          tool(c,3,0,8,186*f);
          tool(c,2,43*(1-u),-52-86*(1-u),158*f,-Math.PI*(1-.5*u));
          if (step)glow(c,0,0,132*f,"#ff9b32cd");
        } else {
          bronzePot(c,192,Math.min(1,ms/180,life/750),flash/132,false,t);
          for (const i of [-1,1]) arc(c,i*r,0,5,gold);
        }
        break;
      }
      case "mirror":
        bronzeMirror(c,q); break;
      case "boss": {
        if (d[2]===4) { bronzeMirror(c,q); break; }
        const sheet=d[2]===1?lantern:d[2]===2?thunderLord:d[2]===3?moonFox:null;
        if(d[2]===0) swordPeak(c,q,x+dx,y+dy);
        else if(d[2]===5) duet(c,q,x+dx,y+dy,this.data.me);
        else if (sheet && sheet.naturalWidth) {
          const frame=q[7] ?? 0,columns=d[2]===1?10:d[2]===3?8:5,unit=sheet.naturalWidth/columns;
          const size=d[2]===1?384:d[2]===3?416:366;
          c.drawImage(sheet,(frame%columns)*unit,Math.floor(frame/columns)*unit,unit,unit,-size/2,-size/2,size,size);
        } else {
          arc(c,0,0,r,"#321926e0"); sigil(c,0,0,r,red,t);
          label(c,["冢","灯","雷","月","镜","琴"][d[2]],0,0,52,gold);
        }
        for (const shot of d.slice(3)) {
          const [x0,y0,x1,y1]=shot;
          if (d[2]===0) {
            c.save();
            c.globalAlpha*=shot===d[5] ? .89 : .7;
            jadeTrace(c,x0-x-dx,y0-y-dy,x1-x-dx,y1-y-dy,.399*Math.max(0,1-(q[8]??0)/460));
            c.restore();
          }
          else if (d[2]===1) silkWarning(c,shot,x+dx,y+dy);
          else if (d[2]===2) {
            // Only the body drifts between snapshots, never a locked mark.
            thunderOmen(c,x0-x-dx,y0-y-dy,x1,y1*.01);
          } else if(d[2]===5) {
            songOmen(c,shot,x+dx,y+dy);
          } else if(d[2]===3) {
            line(c,x0-x-dx,y0-y-dy,x1-x-dx,y1-y-dy,"#a2e5e968",1.9);
          } else line(c,x0-x,y0-y,x1-x,y1-y,"#ffab7190",2.1);
        }
        if(d[2]===3 && d.length===9) {
          for(const i of [3,6])foxLight(c,d[i][0]-x-dx,d[i][1]-y-dy,6+.69*(q[7]%20||4),t+i);
        }
        break;
      }
      case "moon": case "coin":
        arc(c,0,0,r,"#644422"); sigil(c,0,0,r,gold,t);
        label(c,k === "coin" ? "符" : "月",0,0,29,gold); break;
    }
    c.restore();
  }
}
