// Presentation only. Damage, targeting and the start/end of every effect are
// owned by Godot. The sprite sheet uses the same poses as the host.
const TAU = 2 * Math.PI;
const mint = "#93ffdd", gold = "#ffdc89", red = "#ff6348";
const skin = (src) => {
  const img = new Image();
  img.src = src;
  return img;
};
const actors = skin("/actors.png");
const stage = skin("/stage.jpg");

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

// The phone shares the host's hold phase and three release lanes. Split
// the draw around the baked actor so the rear blade passes behind him.
function swords(c,p,front) {
  if (!p.blades) return;
  const u=p.blades[0]/1000, release=p.blades[1]/100;
  const smooth = n => {
    const v=Math.min(1,Math.max(0,n));
    return v*v*(3-2*v);
  };
  const early=Math.min(u-1,0);
  const phase=TAU*early-.36*Math.sin(TAU*early)+3.14*Math.max(0,u-1);
  const a=[0,1,2].map(i=>phase-TAU*(.25+i/3));
  const order=[0,1,2].sort((i,j)=>Math.cos(a[i])-Math.cos(a[j]));
  for (let i=0;i<3;i++) {
    const z=Math.sin(a[i]), x=Math.cos(a[i]);
    if ((z>0)!==front || u<.013*i) continue;
    const g=smooth((u-.027*i)/(1-.027*i));
    const r=46+34*smooth(u*2.71)+18*g;
    const dx=Math.min(770,Math.max(30,p.x+95*(order.indexOf(i)-1)))-p.x;
    const ox=Math.max(19-p.x,Math.min(781-p.x,r*x));
    const oy=(r*.60-8)*z-8+4*Math.sin(u*5+2.16*i);
    const size=(.16+.84*g)*(1-.36*release);
    const ring=u>=1 ? 1-smooth((u-1)*6) : 0;
    c.save();
    c.translate(ox+(dx-ox)*release,oy+(-33-oy)*release);
    c.rotate((.27*x-.91*z)*(1-release));
    glow(c,0,-8*size,11+24*size,"#38ffdf74");
    c.scale(size,size);
    for (const d of [-1,1]) {
      c.beginPath(); c.moveTo(d*4,-14);
      c.quadraticCurveTo(d*6,9,d*(13+6*Math.sin(12*u+i+d)),49);
      c.strokeStyle="#82fff096"; c.lineWidth=1.6; c.stroke();
    }
    c.beginPath(); c.moveTo(0,-39); c.lineTo(5,-26); c.lineTo(4,19);
    c.lineTo(-4,19); c.lineTo(-5,-26); c.closePath();
    c.fillStyle=g>.5 ? "#166c70" : mint; c.fill();
    c.strokeStyle="#84ffeb"; c.lineWidth=2; c.stroke();
    line(c,-2,16,0,-33,"#dfffee",2.3);
    line(c,0,19,0,35,"#162732",5); line(c,-10,19,10,19,gold,3);
    line(c,-3,36,3,36,gold,3);
    glow(c,0,-38,8+19*ring,"#befff8");
    c.restore();
  }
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
    if (scroll) {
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
    if (p.guard > 1800) {
      const r = (3000-p.guard)*.84;
      arc(c,p.x,p.y,r,"#ffcc6617");
      arc(c,p.x,p.y,r,gold,5);
      label(c,this.roster.bombs[p.id],400,237,52,gold);
    }
    const threats = [];
    for (const q of s.pieces) {
      if (q[5] && q[1] !== "orb" && q[1] !== "return") this.warning(q);
      else if (["orb","return","ex","bolt","fiend"].includes(q[1])) threats.push(q);
      else this.item(q,t,ink,elapsed);
    }
    c.save();
    c.translate(p.x,p.y);
    if (p.immune) sigil(c,0,0,80,gold,-t*2);
    swords(c,p,false);
    if (p.hurt && s.tick%6 < 3) c.globalAlpha = .48;
    c.save();
    c.translate(0,3*Math.sin(t*3));
    const pose = p.guard > 2390 ? 3 : p.cast ? 2 : p.charge > 0 ? 1 : 0;
    sprite(c,p.id,pose,233);
    c.restore();
    swords(c,p,true);
    c.restore();
    for (const q of threats) this.item(q,t,ink,elapsed);
    if (p.stun) label(c,"挣脱",p.x,p.y-70,26,gold);
    if (p.charge) {
      const y=p.y+(p.y<793 ? 89 : -89);
      const w=(76-8*(p.max-1))/p.max;
      for (let i=0;i<p.max;i++) {
        const x=p.x-38+i*(w+8);
        const v=Math.min(1,Math.max(0,p.charge/100-i));
        line(c,x,y,x+w,y,"#07182cd9",8);
        line(c,x,y,x+w,y,"#fff8dd63",2);
        if (v) line(c,x,y,x+w*v,y,[ink,gold,red][i],4.5);
        if (p.tier>i) arc(c,x+w,y,3.3,"#fffde4");
      }
    }
    arc(c,p.x,p.y,15,"#0b1934");
    arc(c,p.x,p.y,12,p.immune ? gold : "#f4fff3");
    arc(c,p.x,p.y,7,"#097587");
    if (p.hurt) {
      c.strokeStyle = "#ff6d5ba8"; c.lineWidth = 14; c.strokeRect(0,0,800,900);
    }
  }

  warning(q) {
    const c = this.c;
    const [,kind,x,y,r,percent] = q;
    arc(c,x,y,r+9,"#431c23bc");
    arc(c,x,y,r+10,red,4,-Math.PI/2,-Math.PI/2+TAU*percent/100);
    label(c,kind==="ex" ? "危" : "↓",x,y,32,gold);
  }

  item(q,t,ink,elapsed) {
    const c = this.c;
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
        c.rotate(.09*Math.sin(4*t+uid));
        sprite(c,id,4,big ? 144 : r*5.1);
        if (d[1] || big) sigil(c,0,0,r+14,big ? red : "#98d7ff",t*1.4);
        if (big) label(c,"危",0,-69,28,red);
        else if (d[0] === 3) arc(c,21,-17,7,gold);
        break;
      }
      case "shot": case "arrow": case "fox": case "bolt":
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
        for (let i=3;i<d.length;i++) line(c,d[i-1][0]-x,d[i-1][1]-y,d[i][0]-x,d[i][1]-y,"#ffd79ab5",5);
        if (d[0] === 0) {
          c.save();
          c.rotate(d[1]*Math.PI/180);
          line(c,-33,0,33,0,"#c53428",2*r);
          line(c,-44,0,44,0,gold,7);
          c.restore();
        }
        arc(c,0,0,r,"#7f2026"); sigil(c,0,0,r,red,4*t);
        label(c,["剑","劫","雷","狐","刃","弦"][d[0]],0,0,31,gold);
        break;
      case "blast": case "stamp":
        glow(c,0,0,r,gold+"a0");
        sigil(c,0,0,r,k === "stamp" ? gold : "#ffe7baba",t);
        if (k === "stamp") label(c,"雷",0,0,53,"#ffe295");
        break;
      case "fan":
        for (const point of d) {
          line(c,0,0,point[0]-x,point[1]-y,"#fa656c",9);
          arc(c,point[0]-x,point[1]-y,17,gold,4);
        }
        arc(c,0,0,r,"#bc2529b3");
        for (let i=0;i<12;i++) line(c,0,0,r*Math.cos(i*TAU/12+t),r*Math.sin(i*TAU/12+t),"#ffd1808c",3);
        arc(c,0,0,r,gold,4); arc(c,0,0,9,"#f5c979"); break;
      case "sword":
        line(c,0,152,0,-39,"#53dcdc80",2*r);
        line(c,0,152,0,-39,"#e1ffed",10);
        line(c,-35,110,35,110,gold,7); break;
      case "sound":
        c.beginPath();
        c.moveTo(-r,.0011*r*r); c.quadraticCurveTo(0,-.0011*r*r,r,.0011*r*r);
        c.lineWidth=12; c.strokeStyle=ink; c.stroke(); break;
      case "wheel": sigil(c,0,0,31,ink,t*4); break;
      case "boss":
        for (const shot of d.slice(3)) line(c,shot[0]-x,shot[1]-y,shot[2]-x,shot[3]-y,"#ffab71b0",4);
        arc(c,0,0,r,"#321926e0"); sigil(c,0,0,r,red,t);
        label(c,["冢","灯","印","月","枢","钟"][d[2]],0,0,52,gold);
        line(c,-70,-r-19,70,-r-19,"#282024",10);
        line(c,-70,-r-19,-70+140*d[0]/d[1],-r-19,red,7); break;
      case "moon": case "coin":
        arc(c,0,0,r,"#644422"); sigil(c,0,0,r,gold,t);
        label(c,k === "coin" ? "符" : "月",0,0,29,gold); break;
    }
    c.restore();
  }
}
