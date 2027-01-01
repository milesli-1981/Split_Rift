const el=id=>document.getElementById(id), back=el("night"), actor=el("sprites"), sheet=el("fox");
const PI=Math.PI, sin=Math.sin, cos=Math.cos;
const shapes=new Map();
function draw(c,d,fill,stroke="",w=1){
  let p=shapes.get(d);
  if(!p){p=new Path2D(d);shapes.set(d,p)}
  if(fill){c.fillStyle=fill;c.fill(p)}
  if(stroke){c.strokeStyle=stroke;c.lineWidth=w;c.stroke(p)}
}
function ray(c,pts,ink,width=1){
  c.beginPath();
  pts.forEach(({x,y},i)=>i?c.lineTo(x,y):c.moveTo(x,y));
  c.strokeStyle=ink;c.lineWidth=width;c.stroke();
}
function disc(c,x,y,r,fill,stroke="",w=1,yScale=1,start=0,end=TAU){
  if(!r)return;
  c.beginPath();c.ellipse(x,y,Math.abs(r),Math.abs(r*yScale),0,start,end);
  if(fill){c.fillStyle=fill;c.fill()}
  if(stroke){c.strokeStyle=stroke;c.lineWidth=w;c.stroke()}
}
function lamp(c,x,y,r,ink,power=1){
  const m=c.createRadialGradient(x,y,0,x,y,r);
  m.addColorStop(0,ink);m.addColorStop(.4,ink+"66");m.addColorStop(1,ink+"00");
  c.save();c.globalAlpha*=power;disc(c,x,y,r,m);c.restore();
}
function grad(c,x,y,u,v,...colors){
  const g=c.createLinearGradient(x,y,u,v);
  colors.forEach((col,i)=>g.addColorStop(i/(colors.length-1),col));
  return g;
}
function both(c,fun){
  c.save();fun(1);c.scale(-1,1);fun(-1);c.restore();
}
function seekFox(c,index,x,y,s){
  c.drawImage(sheet,(index%8)*224,Math.floor(index/8)*224,224,224,x-s*.5,y-s*.5,s,s);
}
// Small painted silhouettes face up the lane. Joints, claws, wing coverts
// and tail streamers are drawn separately so direction survives a small crop.
function winged(c,name,t){
  const red=name==="bird", long=name==="crane";
  const base=red?"#f04f26":long?"#e3ecf4":"#8cb7b5";
  const light=red?"#ffd797":"#fff8dc",dark=red?"#8b2125":"#21374f";
  if(red){
    for(let i=-2;i<=2;i++){
      c.save();c.rotate(i*.267+.16*sin(5*t+i));c.scale(1,1-Math.abs(i)*.134);
      draw(c,"M0 -2 Q16 24 3 42 Q-11 49 -2 66 Q-5 54 8 44 Q19 28 1 3Z",grad(c,0,1,4,69,"#ffe8a1","#eb3216","#fc872600"));
      draw(c,"M1 4 C16 40 -12 40 -3 61",null,"#ffc259",1.1);c.restore();
    }
  }else{
    both(c,()=>{
      draw(c,long?"M1 2L4 38L3 49L2 39L-1 10Z":"M1 -5Q7 15 20 29L7 31L0 37L-2 5Z",dark,light,.72);
      if(!long)draw(c,"M2 19L14 27L9 29Z",base);
    });
  }
  both(c,s=>{
    c.save();
    c.translate(3,-6);c.rotate(.252*sin(t*(long?6.3:10.6)+.19*s)+(long?-.27:-.042));
    const sh=grad(c,1,-13,46,21,light,base,dark);
    draw(c,"M-4 0 Q18 -22 38 -15 Q53 -13 65 -37 Q58 -6 40 5 L25 9 L0 15Z",sh,light,.84);
    for(let i=0;i<7;i++){
      c.save();
      c.translate(37-i*4.7,-10+i*.78);
      c.rotate(i*.213-.16);
      c.scale(1.07-i*.024,1.02);
      draw(c,"M-3 0 Q10 3 34 -17 C28 -2 20 8 -1 8Z",
        grad(c,1,-1,31,-12,base,red?"#ffb72f":dark,red?"#e43a1a":"#1b3647"),red?"#ffd272":"#d4dccf",.58);
      draw(c,"M1 4Q15 3 29 -10",null,red?"#ffe58c":"#87a4a5",.6);
      c.restore();
    }
    draw(c,"M-2 6Q11 -16 36 -13Q25 -7 26 0L17 -2L14 4L8 2L4 8Z",grad(c,0,-14,6,6,light,base),light,.66);
    draw(c,"M4 -2 Q12 -13 30 -12 M8 1 L17 -4",null,long?"#a4b8c7":light,.85);
    c.restore();
  });
  draw(c,"M0 -21C-6 -16 -13 -2 0 25C13 -2 6 -16 0 -21Z",grad(c,-6,-5,8,0,base,light,base),dark,1);
  if(long)draw(c,"M-4 -4Q-1 -29 -6 -38L1 -38Q4 -20 5 -6Z",dark,light,1.45);
  c.save();c.translate(long?-3:0,long?-39:-18);
  draw(c,"M-1 -15L5 1L0 5L-3 -1Z","#d79a42",light,.7);
  disc(c,0,2,long?4.4:6.6,long?"#c82d22":base,light,.96,1.32);
  both(c,()=>{
    draw(c,"M1 1L8 -1L4 3L2 3Z",dark);
    disc(c,3.6,2.1,1,"#fff1a2");
  });
  c.restore();
}
function runningFox(c,t,cold){
  const coat=cold?"#c9e4f6":"#ed8646", edge=cold?"#92d5f7":"#f7b15d", pale="#f9edd0";
  for(let i=-1;i<=1;i++){
    c.save();c.rotate(.45*i+.17*sin(t*7-.72*i));c.scale(.82,1-.12*Math.abs(i));
    draw(c,"M0 3 C-19 18 21 46 -10 57 Q-24 59 -19 46 Q-21 50 -13 48 C1 36 -28 8 0 3Z",grad(c,0,13,0,48,coat,edge,pale),edge,.91);
    draw(c,"M-3 10 Q6 31 -3 46",null,pale,.9);c.restore();
  }
  draw(c,"M0 -12Q22 -2 6 19L-3 23Q-18 0 0 -12Z",grad(c,-8,1,7,2,edge,coat,pale),pale,.69);
  both(c,()=>{
    draw(c,"M3 -17L19 -26L14 -9L25 -3L12 3L14 8L-1 2L-2 -15Z",coat,pale,.94);
    draw(c,"M9 -15L16 -21L12 -12Z","#3e2432");
    draw(c,"M0 -30 Q7 -16 18 -8 L11 -8L10 0L0 -11Z",pale);
    draw(c,"M2 -17L12 -14L7 -17Z","#132234");
  });
  disc(c,0,-29,2.37,"#1a2733");
}
function striped(c,t){
  const black="#253247",ivory="#eee4ce",warm="#f6c674";
  c.save();c.rotate(.13*sin(4.6*t));
  draw(c,"M4 -2 C-12 55 51 23 34 52 C61 33 17 14 17 31 Q11 21 14 4Z",ivory,black,1.6);
  draw(c,"M18 22L21 32M29 25L27 32M40 32L33 36M42 42L35 42",null,black,3);c.restore();
  draw(c,"M0 -19C26 -18 23 5 18 15Q19 37 4 31Q-21 34 -17 18C-20 5 -29 -16 0 -19Z",
    grad(c,-23,0,21,0,"#849399","#f9eed8","#c8b896","#f9edd7","#a2a7a3"),black,1.3);
  both(c,()=>{
    draw(c,"M18 5 Q9 4 2 13 Q18 6 19 11 L17 15 Q10 13 6 20 Q13 16 18 21 L17 24 Q11 20 2 27 Q7 20 15 19 L13 17 Q8 20 2 20L10 13 L4 16 L1 11 Q7 6 18 5Z",black);
    draw(c,"M5 28Q7 22 15 24M1 11L0 25",null,"#3b4650",1.1);
  });
  both(c,s=>{
    c.save();c.translate(15,3+5*sin(7*t+1.55*s));
    draw(c,"M0 10Q21 9 19 -22Q20 -35 10 -34Q2 -34 4 -27L-3 0Z",grad(c,1,-22,16,5,"#fffbe5","#e1d4b9","#ac906f"),ivory,1.2);
    draw(c,"M17 -19L9 -14L18 -15 M15 -12L6 -6L17 -8 M7 -27L13 -23L6 -23",black);
    for(let i=0;i<3;i++)draw(c,["M6 -29L6 -38L10 -32","M10 -32L12 -42L14 -31","M15 -30L19 -38L19 -27"][i],warm);
    c.restore();
    disc(c,15,1,7,black,ivory,1.5);disc(c,15,1,3.3,"#b67553");
    draw(c,"M-1 -30Q13 -32 20 -16L24 -9L18 -10L20 -4L14 5L6 10L-1 9",ivory,black,.88);
    draw(c,"M0 -2L16 -7L11 -2L0 1M1 3L10 5L0 6M16 -25L8 -17L19 -19L13 -16L21 -14M15 -9L8 -13L20 -13",black);
    draw(c,"M4 -18L16 -18L10 -14Z",black);disc(c,9,-16.2,2.14,"#dfa33f");disc(c,8.6,-16.7,.8,black);
    draw(c,"M0 -9L3 -27L7 -24L4 -14Z",grad(c,0,-27,1,-8,"#f4bf62","#ffffff"));
    draw(c,"M6 -25Q16 -31 24 -26M5 -24Q18 -22 25 -17",null,ivory,.83);
  });
  draw(c,"M-7 -27L0 -32L7 -27L0 -24Z",black);
  draw(c,"M0 -10L1 4L-1 4Z",black);
  draw(c,"M-6 -27Q0 -22 6 -27Q4 -18 0 -20Q-5 -18 -6 -27Z",ivory);
}
function tortoise(c,t){
  const gold="#f3d18f",jade="#397568",dark="#0c313c";
  both(c,s=>{
    for(const side of [-1,1]){
      c.save();c.translate(17,12*side);c.rotate(.22*sin(3*t+s+side)+side*.21);
      draw(c,"M0 1 Q23 -20 32 1 Q21 -1 11 9 L2 13Z",grad(c,0,0,28,2,jade,"#8cbea1"),gold,1);
      draw(c,"M3 3 L20 -3 M8 6L20 0",null,dark,1);c.restore();
    }
  });
  draw(c,"M-10 -26Q-10 -43 0 -44Q10 -43 10 -26L6 -16L-6 -16Z",jade,gold,1.35);
  both(c,()=>disc(c,5,-36,1.8,gold));
  disc(c,0,4,30,dark,gold,1.46,1.15);
  disc(c,0,4,27,grad(c,0,-19,0,41,jade,dark),gold,1,1.12);
  c.save();c.translate(0,4);
  for(let i=0;i<6;i++){c.rotate(TAU/6);draw(c,"M0 -16L0 -27 M0 -16L13.856 -8",null,gold,1.5)}
  draw(c,"M0 -11L9 -5L9 5L0 11L-9 5L-9 -5Z","#89d1a7",gold,1);
  disc(c,0,0,5.5,dark);disc(c,-1,-2,2,gold);c.restore();
}
function serpent(c,t){
  const jade="#7de0ce",deep="#225667",pale="#ffe8b0";
  for(let i=15;i>=0;i--){
    const v=i/15,x=15*sin(v*5.5-t*5.2)*v,y=6+v*48;
    const r=12-10.8*v;
    disc(c,x,y,r,deep,jade,.75,.83);
    disc(c,x-2,y,r*.63,jade,"",0,.44);
    if(i%2===0){
      ray(c,[pt(x+2,y),pt(x+14*(1-v),y+10*(1-v))],pale,1.49);
    }
  }
  both(c,()=>{
    draw(c,"M8 -7Q24 -5 27 15L17 10L23 24L7 14Z",deep,jade,1.2);
    draw(c,"M4 -5Q26 4 34 -11 M12 -1Q27 3 36 15",null,jade,1.5);
    draw(c,"M10 -7L22 -19L27 -38 M21 -18L36 -25L42 -35 M24 -25L17 -33",null,pale,2.2);
    draw(c,"M-1 -33L6 -33L9 -22L18 -14L17 -7L8 5L-1 10Z",jade,deep,1);
    draw(c,"M3 -17L15 -20L8 -12L5 -13Z",deep);
    disc(c,7,-16,1.6,"#fff7af");
    draw(c,"M4 -29 C42 -50 29 8 51 -20",null,pale,1.34);
    draw(c,"M1 -11L7 3L12 9L0 4Z",pale);
  });
  disc(c,0,-33,7,deep,jade,1,.64);
  disc(c,0,-33,2.5,pale);
}
function beast(c,name,x,y,size,t,r=0,index=0,alpha=1){
  c.save();c.translate(x,y);c.rotate(r);c.scale(size,size);
  c.globalAlpha*=clamp(alpha);c.lineJoin="round";c.lineCap="round";
  if(name==="moon")seekFox(c,index,-12,4,165);
  else if(name==="fox"||name==="spirit")runningFox(c,t,name==="spirit");
  else if(name==="tiger")striped(c,t);
  else if(name==="dragon")serpent(c,t);
  else if(name==="turtle")tortoise(c,t);
  else winged(c,name,t);
  c.restore();
}
function sigil(c,x,y,r,ink,t){
  c.save();c.translate(x,y);c.rotate(t);
  disc(c,0,0,r,"",ink+"8f",1,1,.29,PI-.15);
  disc(c,0,0,r,"",ink+"8f",1,1,PI+.29,TAU-.15);
  disc(c,0,0,r*.89,"",ink+"55",.63);
  for(const s of [-1,1]){
    c.save();c.translate(s*r,0);c.rotate(PI/4);c.fillStyle=ink;c.fillRect(-2,-2,4,4);c.restore();
  }
  c.restore();
}
function icon(node,name){
  const g=node.getContext("2d"),ink=colors[name];
  node.width=node.height=216;
  g.scale(2,2);g.translate(54,54);
  lamp(g,0,0,52,ink,.31);
  disc(g,0,0,40,"#112b32bb");sigil(g,0,0,43,ink,.72);
  for(let i=0;i<9;i++)disc(g,sin(i*2.8)*(34+10*cos(i)),cos(i*2.8)*(34+10*sin(i)),.45+(i%3)*.38,ink);
  g.save();g.shadowBlur=6;g.shadowColor="#07141c";
  const kind=name==="hawk"||name==="bird"||name==="crane";
  const scale=name==="moon"?.97:kind?.69:.91;
  beast(g,name,0,0,scale,1.2,name==="moon"?-.12:name==="turtle"?.23:-.48,1);
  g.restore();
}
