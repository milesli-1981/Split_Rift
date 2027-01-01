// Exercise the actual Canvas painter with the same compact packets that
// board.gd emits. This is a math test and requires no browser or network.
const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict");
const file=fs.readFileSync("rift/network/web/board.js","utf8");
// The paint helpers now also export the two ending sheets. Strip only
// the named function export marker when evaluating as a classic VM script.
const source=file.slice(0,file.indexOf("export class Lane")).replace(/^export (?=function )/gm,"");
const mod={Image: class {},URL,assetBase:require("node:url").pathToFileURL("rift/network/web/board.js").href};
vm.runInNewContext(source.replaceAll("import.meta.url","assetBase"),mod);
let checks=0;
const test=(ok,msg)=>{checks++;assert.ok(ok,msg);};
for(let id=0;id<6;id++)for(const roll of [false,true]){
  const name=(roll?"tumble":"verdict")+id+".webp";
  test(mod.closingImage(id,roll).src.endsWith("/"+name),"ending sheet URL");
  test(fs.existsSync("rift/network/web/"+name),"missing "+name);
}
const context=()=>{
  const seen=[],rot=[],ink=[],stack=[];
  const finite=(...values)=>{test(values.every(Number.isFinite),"finite canvas coordinates");};
  const c={seen,rot,ink,globalAlpha:1,save(){stack.push(this.globalAlpha);},
    restore(){this.globalAlpha=stack.pop();},translate(x,y){finite(x,y);seen.push([x,y]);},
    scale:finite,rect:finite,clip(){},rotate(x){finite(x);rot.push(x);},beginPath(){},closePath(){},stroke(){},
    fill(){ink.push(this.fillStyle);},moveTo:finite,lineTo:finite,quadraticCurveTo:finite,
    arc:finite,createRadialGradient(...args){finite(...args);return {addColorStop(){}};}
  };
  return c;
};
for (const x of [46,400,754]) for(const y of [143,548,730]) {
  for (const rank of [1,2,3]) for(const ms of [0,33,205,1600]) {
    for(const release of [0,53,100]) {
      const c=context();
      const packet={x,y,blades:[Math.round(rank*1000+ms/1.3),release],
                    formation:[rank*1000,rank,ms],charge:0,tier:0};
      const cx=Math.max(169,Math.min(631,x));
      if(rank===3 && release) packet.gates=[-1,1].map(s=>[cx+s*109-x,y===143?47:-31,s*500]);
      mod.swords(c,packet,false); mod.swords(c,packet,true);
      const folding=rank===2 && release<100;
      test(c.seen.length===(folding||rank===3?5:3),"both outriders remain through key-up");
      test(c.ink.filter(k=>k==="#021325e6").length===(folding?2:0),"only tier two opens ink");
      test(c.globalAlpha===1,"restore alpha");
      for(const [px,py] of c.seen) {
        test(px+x>=0 && px+x<=800,"lateral containment");
        test(py+y>=35 && py+y<900,"vertical containment");
      }
      if (release===100) {
        if (rank===3) assert.deepEqual(c.seen.slice(0,2),packet.gates.map(v=>v.slice(0,2)));
        const lanes=c.seen.slice(-3).map(([px])=>Math.round(px+x)).sort((a,b)=>a-b);
        const wanted=[-95,0,95].map(dx=>Math.max(30,Math.min(770,x+dx)));
        assert.deepEqual(lanes,wanted);
        test(c.seen.slice(-3).every(([,py])=>Math.abs(py+33)<1e-5),"exit height");
      }
    }
  }
}
for(const s of [-1,1]) for(const ms of [0,60,246,285,354,400,516]) {
  const c=context();
  const clip=ms<220?0:Math.min(1000,(ms-220)*8);
  mod.swordPassage(c,[400+s*109,480,400+s*207,365,s*500,clip,ms,s]);
  test(c.seen.length===(clip<1000?2:1),"the blade enters tip first and only its cut remains");
  test(c.globalAlpha===1,"ink does not tint the next frame");
}
const old=context(), legacy={x:400,y:546,tier:1,charge:100,blades:[3000,0]};
mod.swords(old,legacy,false);mod.swords(old,legacy,true);
test(old.seen.length===3,"capped legacy packet");
console.log("Canvas formation protocol", checks,"checks");
