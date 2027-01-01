// A compact illustration of one cast. Recompute paths only on edits or resize.
(() => {
  "use strict";
  const TAU=Math.PI*2, GOLD="#f2d197", JADE="#8ee7d7", RED="#ff8468";
  const colors=[JADE,"#ff95ae","#ffdc82","#bbed95","#8bcaff","#e0baff"];
  const clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x));
  const dist=(a,b)=>Math.hypot(a.x-b.x,a.y-b.y);
  const advance=(p,d,a)=>({x:p.x+d*Math.cos(a),y:p.y+d*Math.sin(a),a});
  const angle=(p,q)=>Math.atan2(q.y-p.y,q.x-p.x);
  const mix=(a,b,f)=>({x:a.x+(b.x-a.x)*f,y:a.y+(b.y-a.y)*f,a:b.a});
  let active;

  function compose(r,w,h) {
    const circular=r.path==="ring";
    const start={x:circular?w*.36:Math.min(47,w*.14),y:h*.50};
    const range=w*.62-start.x;
    const unit=Math.min(w/850,h/380);
    const travel=clamp(2.24*range/(unit*r.speed),.42,3.3);
    const targets=[[.62,.50],[.72,.26],[.86,.36],[.9,.68],[.75,.77],[.49,.72]].map(
      ([x,y])=>({x:x*w,y:y*h}));
    // One target on the main line. Leave room to show the curvature of a seeker.
    if(r.homing)targets[0].y-=h*.13;
    if(!r.homing&&r.path==="straight"&&r.count%2===0)targets[0].y+=6;
    if(!r.homing&&r.path==="wave")targets[0].y+=10;
    const paths=[];
    for(let i=0;i<r.count;i++) {
      const n=i-(r.count-1)/2;
      let a=circular?TAU*i/r.count:r.path==="fan"?n*r.spread*TAU/360/Math.max(1,r.count-1):0;
      if(r.path==="wave")a=.59;
      const path=[{x:start.x,y:start.y+n*(r.path==="wave"?9:r.path==="straight"?12:0),a}];
      const dt=travel/range*2;
      let lock=null,impact=null;
      for(let j=1;j<=w;j++) {
        const prev=path[path.length-1];
        if(r.path==="wave")a+=.59*(Math.cos(j*2*TAU/range*1.4)-Math.cos((j-1)*2*TAU/range*1.4));
        if(r.homing) {
          if(!lock) {
            let score=Infinity;
            for(const t of targets) {
              const weight=dist(prev,t)-Math.cos(angle(prev,t)-a)*range*.42;
              if(weight<score){lock=t;score=weight;}
            }
          }
          const delta=angle(prev,lock)-a;
          const max=dt*r.homing*TAU/360/2.24;
          a+=clamp(Math.atan2(Math.sin(delta),Math.cos(delta)),-max,max);
        }
        const p=advance(prev,2,a);
        path.push(p);
        if(p.x<4||p.x>w-4||p.y<4||p.y>h-4)break;
        const hit=targets.find(t=>dist(p,t)<10);
        if(hit){impact={point:hit,at:j*dt,a};break;}
      }
      paths.push({path,dt,impact});
    }
    const hits=paths.map(p=>p.impact).filter(Boolean).sort((a,b)=>a.at-b.at);
    // Illustrate secondary effects from the first impact only so overlapping
    // volleys do not obscure the original geometry.
    const first=hits[0],links=[];
    if(first&&r.chain) {
      const unused=targets.filter(t=>t!==first.point);
      let from=first.point;
      for(let i=0;i<r.chain&&unused.length;i++) {
        unused.sort((a,b)=>dist(a,from)-dist(b,from));
        if(dist(from,unused[0])>r.reach*unit)break;
        const to=unused.shift(),at=first.at+i*.11;
        links.push({from,to,at});
        hits.push({point:to,at:at+.11});
        from=to;
      }
    }
    const end=Math.max(...paths.map(p=>p.dt*(p.path.length-1)),travel*.41);
    return {start,targets,unit,travel,paths,first,hits,links,end,duration:Math.max(end+.3,(first?.at||0)+.97)};
  }

  function paint(c,w,h,r,plan,t) {
    const {start,targets,paths,hits,first,links,unit,travel}=plan;
    const color=colors[r.style]||JADE;
    const arc=(p,radius,tint,width=1,a=0,b=TAU)=>{
      c.beginPath();c.arc(p.x,p.y,radius,a,b);
      if(width){c.strokeStyle=tint;c.lineWidth=width;c.stroke();}
      else{c.fillStyle=tint;c.fill();}
    };
    const line=(coords,tint,width=1)=>{
      c.beginPath();c.moveTo(coords[0],coords[1]);
      for(let i=2;i<coords.length;i+=2)c.lineTo(coords[i],coords[i+1]);
      if(width){c.strokeStyle=tint;c.lineWidth=width;c.stroke();}
      else{c.fillStyle=tint;c.fill();}
    };
    const glow=(p,size,tint)=>{
      const g=c.createRadialGradient(p.x,p.y,0,p.x,p.y,size);
      g.addColorStop(0,tint+"66");g.addColorStop(1,tint+"00");
      arc(p,size,g,0);
    };
    const glyph=(p,scale=1)=>{
      c.save();c.translate(p.x,p.y);c.rotate(p.a);c.scale(scale,scale);
      glow({x:0,y:0},14,color);
      switch(r.style) {
        case 1:
          line([-11,-5,-3,-2,1,-4,6,0,2,4,-6,3,-3,0],color,0);
          line([-5,0,1,-2,4,0,1,2],"#fff5f1",0);break;
        case 2:
          c.fillStyle=color;c.fillRect(-7,-4,13,8);
          line([-4,-2,-4,2,-1,2,0,-2,2,2,4,-1],"#a03c2c",1.15);
          line([-2,-2,-2,2],"#a03c2c",1);break;
        case 3:
          line([-10,0,0,-5,6,0,0,5],color,0);
          arc({x:1,y:0},2.5,"#fffbe2",0);break;
        case 4:
          line([-8,-2,3,-3,8,0,3,3,-8,2],color,0);
          line([-5,-3,-5,3],GOLD,2);line([0,0,6,0],"#fffbe2",1.4);break;
        case 5:
          for(let i=0;i<3;i++)arc({x:-7-i*3,y:0},10,i?color:"#fff5fc",1.5,-1,1);
          break;
        default:
          line([-6,-2,6,-1.5,11,0,6,1.5,-6,2],color,0);
          line([-11,0,8,0],"#fff7d3",1.2);line([-6,-4,-6,4],GOLD,1.7);
      }
      c.restore();
    };
    c.save();
    c.lineJoin="round";c.lineCap="round";
    const bg=c.createLinearGradient(0,0,w,h);
    bg.addColorStop(0,"#12373b");bg.addColorStop(.6,"#183d40");bg.addColorStop(1,"#102d31");
    c.fillStyle=bg;c.fillRect(0,0,w,h);
    for(let x=w*.5%24;x<w;x+=24)line([x,0,x,h],"#b6eada0c");
    for(let y=h*.5%24;y<h;y+=24)line([0,y,w,y],"#b6eada0c");
    for(let k=0;k<3;k++){
      const ridge=[0,h];
      for(let x=0;x<w+4;x+=4){
        const y=.86+.056*k-.055*Math.cos(.064*x-k)-.029*Math.sin(.123*x+k)-.02*Math.sin(.39*x+k);
        ridge.push(x,y*h);
      }
      ridge.push(w,h);
      line(ridge,["#568a8135","#174144a6","#0a292ebd"][k],0);
    }
    if(r.enabled===false)c.globalAlpha=.54;
    for(const p of targets) {
      const flash=Math.max(0,...hits.filter(e=>e.point===p&&e.at<=t).map(e=>1-(t-e.at)/.32));
      c.save();c.translate(p.x,p.y);
      glow({x:0,y:0},14+flash*18,RED);
      c.rotate(Math.PI/4);
      c.fillStyle=flash>.57?"#ffedb4":"#783d35";c.fillRect(-6,-6,12,12);
      c.lineWidth=1;c.strokeStyle=RED;c.strokeRect(-6,-6,12,12);
      c.strokeStyle="#ffd2a5";c.strokeRect(-2,-2,4,4);
      c.restore();
      for(let i=0;i<4;i++)arc(p,11,RED+"85",1,i*TAU/4-.32,i*TAU/4+.32);
      if(flash)arc(p,11+(1-flash)*13,RED,flash*2);
    }
    for(const {path,dt} of paths) {
      c.setLineDash([3,5]);c.beginPath();c.moveTo(path[0].x,path[0].y);
      for(const q of path)c.lineTo(q.x,q.y);
      c.strokeStyle=color+"58";c.lineWidth=1;c.stroke();c.setLineDash([]);
      const n=t/dt,at=Math.floor(n);
      const span=clamp(13+r.speed/70,15,34);
      for(let j=Math.max(1,Math.floor(at-span));j<=Math.min(at,path.length-1);j++) {
        const p=path[j],q=path[j-1],v=clamp(1-(at-j)/span);
        line([q.x,q.y,p.x,p.y],color+"b0",.15+v*2.1);
      }
      if(at>=0&&at<path.length-1)glyph(mix(path[at],path[at+1],n-at),.85+.02*r.damage);
    }
    for(const {from,to,at} of links) {
      const u=(t-at)/.11;
      if(u<0||u>4.5)continue;
      const p=mix(from,to,clamp(u)),q=advance(mix(from,p,.5),5,angle(from,p)+Math.PI/2);
      line([from.x,from.y,q.x,q.y,p.x,p.y],GOLD+"55",5);
      line([from.x,from.y,q.x,q.y,p.x,p.y],"#fff1bb",1.5);
      glow(p,13,GOLD);
    }
    if(first) {
      const since=t-first.at,p=first.point;
      if(since>=0&&since<.65) {
        const u=since/.65;
        if(r.blast) {
          const radius=r.blast*unit*(1-Math.pow(1-u,4));
          c.save();c.globalAlpha*=1-u;
          glow(p,radius+1,GOLD);
          arc(p,radius,GOLD,2);arc(p,radius*.82,RED+"ac");c.restore();
        }
        for(let i=0;i<6+r.damage;i++) {
          const a=i*2.4,d=8+(i%5+2)*6*u;
          const x=advance(p,d,a),y=advance(p,d+7*(1-u),a);
          line([x.x,x.y,y.x,y.y],GOLD,1.65*(1-u));
        }
        for(let i=0;i<r.split;i++) {
          const a=first.a+1.9*((i+.5)/r.split-.5);
          const x=advance(p,Math.min(w*.3,110)*u,a);
          line([p.x,p.y,x.x,x.y],color+"70",1.3);glyph(x,.72);
        }
      }
    }
    // A small fox mask, ears and trailing tails travel separately from the shots.
    for(let i=0;i<r.summon;i++) {
      const u=(t-.058*i)/(travel*1.12);
      if(u<0||u>1)continue;
      const side=i%2?1:-1;
      const dest=targets[i%2?4:1];
      const p=mix(start,dest,u);
      p.y+=side*(23+Math.floor(i/2)*15)*Math.sin(u*Math.PI);
      c.save();c.translate(p.x,p.y);c.scale(.87,.87);
      glow({x:0,y:0},16,JADE);
      for(let k=-1;k<=1;k++)line([-2,-1,-16,k*8,-23,k*9,-11,k*3,-2,3],JADE+"ae",0);
      line([-8,-9,-1,-5,1,-5,8,-9,6,0,0,7,-6,0],"#fff1ce",0);
      line([-5,-2,-2,0],"#934537",1.6);line([2,0,5,-2],"#934537",1.6);
      c.restore();
    }
    glow(start,36,JADE);
    for(let i=0;i<8;i++)arc(start,21,JADE+"9b",1.2,i*TAU/8+.1,i*TAU/8+.62);
    arc(start,25,GOLD+"59");
    c.translate(start.x,start.y);
    line([-19,15,11,13,24,11,14,15,-14,17],GOLD,0);
    line([-12,14,-4,0,-6,-4,1,-9,6,-4,2,2,9,13,0,10,-4,14],JADE,0);
    line([-1,-6,8,-3,16,-5,10,1,1,0],"#efe9c8",0);
    line([-17,-9,-6,-8,0,-15,5,-10,12,-9,0,-8],GOLD,0);
    line([-9,11,-2,-1,0,7,5,11],"#2f736c",0);
    arc({x:1,y:-7},2.7,"#fff0c8",0);
    c.restore();
  }

  function dispose() {
    if(!active)return;
    active.observer.disconnect();
    cancelAnimationFrame(active.frame);
    active=null;
  }
  function update(rule) {
    if(!active)return;
    active.rule={enabled:true,path:"straight",count:1,spread:45,speed:750,damage:1,style:0,
      homing:0,split:0,blast:0,chain:0,reach:150,summon:0,...rule};
    active.resize();
  }
  function mount(canvas,rule) {
    dispose();
    const c=canvas.getContext("2d");
    if(!c)return;
    const state=active={frame:0,observer:new ResizeObserver(()=>{if(active===state)state.resize();})};
    state.resize=()=>{
      cancelAnimationFrame(state.frame);
      if(!canvas.isConnected){dispose();return;}
      const w=canvas.clientWidth,h=canvas.clientHeight,r=state.rule;
      if(!w||!h)return;
      const pixel=clamp(window.devicePixelRatio||1,1,2);
      canvas.width=Math.round(w*pixel);canvas.height=Math.round(h*pixel);
      c.setTransform(pixel,0,0,pixel,0,0);
      const plan=compose(r,w,h);
      const still=r.enabled===false||matchMedia("(prefers-reduced-motion:reduce)").matches;
      const offset=still&&plan.first?plan.first.at+.23:(plan.first?.at||plan.end)*.51;
      const start=performance.now();
      function draw(now) {
        if(active!==state)return;
        if(!canvas.isConnected){dispose();return;}
        const t=(offset+(now-start)*.001)%plan.duration;
        paint(c,w,h,r,plan,t);
        if(!still)state.frame=requestAnimationFrame(draw);
      }
      draw(start);
    };
    state.observer.observe(canvas);
    update(rule);
  }
  window.skillDiagram={mount,update,dispose};
})();
