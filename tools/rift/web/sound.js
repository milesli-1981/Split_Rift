import {clips} from "./sounds.js";

const fiveTones=[1,1.12246205,1.25992105,1.49830708,1.68179283];
const poemKeys=["qin_pick","qin_clean","qin_harmonic","qin_poem"];
const recitalFiles={qin_pick:"pick",qin_clean:"press",qin_harmonic:"harmonic",qin_poem:"SongFengRuXian"};
// Original project recordings. The AudioContext is unlocked by a gesture.
// Flight never waits for the samples to download or decode.
export class Sound {
  constructor(enabled) {
    this.enabled=enabled;
    this.last=new Map();
    this.music=new Audio();
    this.music.loop=true;
    this.music.volume=.21;
    this.music.preload="none";
    this.active=false;
    this.nodes=new Set();
    this.cache=new Map();
    this.pending=new Map();
    this.lines=[0,0];
    this.id=0;
    this.htmlOnly=!(window.AudioContext||window.webkitAudioContext);
    this.poem=null;
    this.hand=[-1000,-1000];
    this.beat=[0,0];
  }
  open() {
    if (!this.enabled) return;
    if(!this.bank) this.bank=fetch("effects.bin").then(r=>r.arrayBuffer()).catch(()=>null);
    if(this.htmlOnly)return;
    if (!this.context) {
      const Context=window.AudioContext||window.webkitAudioContext;
      this.context=new Context();
      this.mix=this.context.createGain();
      this.mix.gain.value=.68;
      this.mix.connect(this.context.destination);
    }
    if (this.context.state!=="running") this.context.resume().catch(()=>{});
  }
  set(on) {
    this.enabled=on;
    if(on) this.open();
    else{
      this.endPoem();
      for(const source of this.nodes)source.stop();
      this.nodes.clear();
    }
    if(this.mix) this.mix.gain.value=on?.68:0;
    if (on && this.active) this.music.play().catch(()=>{});
    else this.music.pause();
  }
  async sample(key) {
    if(!clips[key] || !this.bank) return;
    if(this.cache.has(key))return this.cache.get(key);
    if(!this.pending.has(key)) {
      const [offset,length]=clips[key];
      this.pending.set(key,this.bank.then(pack=>{
        if(!pack)return null;
        const buffer=pack.slice(offset,offset+length);
        if(this.htmlOnly) {
          // Windows WebKit lacks Web Audio and rejects Blob media on
          // file pages. The four published WAVs are its local takes.
          if(location.protocol==="file:" && recitalFiles[key])
            return new URL("soundtrack/"+recitalFiles[key]+".wav",location.href).href;
          const type=String.fromCharCode(...new Uint8Array(buffer,0,4))==="RIFF"?"audio/wav":"audio/mpeg";
          return URL.createObjectURL(new Blob([buffer],{type}));
        }
        return this.context.decodeAudioData(buffer);
      })
        .then(data=>{if(data)this.cache.set(key,data);return data;}).catch(()=>null));
    }
    return this.pending.get(key);
  }
  // Some WebKit ports expose HTML media only. Cache one Blob URL per
  // sample in this page and keep the same voice lifetime as a buffer node.
  element(url,level,rate,part=null) {
    const audio=new Audio();
    const done=()=>this.nodes.delete(node);
    const node={
      stop(){audio.pause();done();},
      disconnect(){done();}
    };
    this.nodes.add(node);
    audio.onended=audio.onerror=done;
    audio.volume=Math.min(1,level*.68);
    audio.preservesPitch=false;
    audio.webkitPreservesPitch=false;
    audio.defaultPlaybackRate=audio.playbackRate=rate;
    if(part)audio.onloadedmetadata=()=>{
      if(this.poem===part && part.age<audio.duration)audio.currentTime=part.age;
    };
    audio.setAttribute("src",url); // bank Blob or an offline recording URL
    audio.play().catch(done);
    return node;
  }

  async play(key,level=.4,rate=1,delay=42,pan=0) {
    if(!this.enabled || !this.bank || !this.active || !clips[key]) return;
    const now=performance.now(),tag=key+":"+pan,id=this.id;
    if (now-(this.last.get(tag)??-1000)<delay) return;
    this.last.set(tag,now);
    const buf=await this.sample(key);
    if (!buf || performance.now()-now>210 || id!==this.id || !this.enabled || !this.active) return;
    if(this.htmlOnly) {
      this.element(buf,level,rate);return;
    }
    const ctx=this.context,source=ctx.createBufferSource(),vol=ctx.createGain();
    source.buffer=buf; source.playbackRate.value=rate;
    vol.gain.value=level;
    source.connect(vol);
    if(ctx.createStereoPanner) {
      const position=ctx.createStereoPanner();
      position.pan.value=pan;
      vol.connect(position).connect(this.mix);
    } else vol.connect(this.mix);
    this.nodes.add(source);
    source.onended=()=>this.nodes.delete(source);
    source.start();
  }
  // Stop any last attack and music, keeping the unlocked bus for the coda.
  ending() {
    this.stop();
    this.active=true;
    return (name,gain,rate)=>this.play(name,gain,rate,0);
  }
  start(stage,heroes) {
    this.stop();this.open();this.active=true;this.lines=[0,0];
    this.hand.fill(-1000);this.beat.fill(0);
    this.music.src="song"+stage+".mp3";
    if(this.enabled)this.music.play().catch(()=>{});
    for(const name of ["hit","pop","return","iron","focus","tier","shell","break","boss","guard","spark","ok",
        ...heroes.flatMap(id=>["shot"+id,"cast"+id,"blow"+id])]) this.sample(name);
    if(heroes.includes(5))for(const clip of poemKeys)this.sample(clip);
    this.play("ok",.35);
  }
  stop() {
    this.endPoem();
    this.id++;this.active=false;this.music.pause();this.music.volume=.21;
    for (const source of this.nodes) source.stop();
    this.nodes.clear();this.last.clear();
  }
  resume() {
    this.active=true;this.open();
    if(this.enabled)this.music.play().catch(()=>{});
  }
  endPoem() {
    const part=this.poem;
    this.poem=null;
    if(part?.source){part.source.stop();part.source.disconnect();}
  }
  async chamber(lead) {
    if(!lead||!this.active||!this.bank||!this.enabled){
      this.endPoem();return;
    }
    const age=lead[9]/1000;
    const old=this.poem;
    if(old && old.uid===lead[0] && age>=old.age-.015 && age-old.age<.31){
      old.age=age;
      return;
    }
    this.endPoem();
    const part={age,uid:lead[0]};
    this.poem=part;
    const recording=await this.sample("qin_poem");
    if(!recording || this.poem!==part || part.age>=recording.duration)return;
    if(this.htmlOnly) {
      part.source=this.element(recording,.68,1,part);
      return;
    }
    const node=this.context.createBufferSource(),vol=this.context.createGain();
    part.source=node;node.buffer=recording;
    vol.gain.value=.68;
    node.connect(vol).connect(this.mix);
    node.start(0,part.age);
  }

  cues(lanes,events) {
    if(!this.enabled)return;
    let duet=null;
    for(const lane of lanes)for(const q of lane.pieces){
      if(q[1]==="boss" && q[6][2]===5 && (!duet||q[9]>duet[9]))duet=q;
    }
    this.chamber(duet);
    const gain=duet?.018:.21;
    this.music.volume+=Math.max(-.026,Math.min(.008,gain-this.music.volume));
    for (const [kind,i,x,,v,part,bar] of events) {
      const h=lanes[i].me.id;
      const pan=(i?.25:-.25)+(x-400)/2400;
      const fire=(name,volume=.35,pitch=1,interval=60)=>this.play(name,volume*(i?.61:1),pitch,interval,Math.round(pan*2)/2);
      switch(kind) {
        case "shoot":
          if(h===5){
            const tick=lanes[i].tick;
            if(tick-this.hand[i]>20 || tick<this.hand[i])this.beat[i]=0;
            this.hand[i]=tick;
            const beat=this.beat[i]++%4;
            const tone=fiveTones[Math.max(0,Math.min(4,Math.floor(x/160)))];
            const power=[.325,.202,.27,.182][beat]*(duet?.51:1);
            fire("qin_pick",power,tone,0);
            if(beat===2)fire("qin_harmonic",power*.316,tone,0);
          }else fire(h===4 && v===2?"strike":"shot"+h,h===4?.29:.18,1,90);
          break;
        case "focus":if(h!==5)fire("focus",.34);break;
        case "tier":if(h===5)break;fire(h===0?["","jian_hum","jian_pair","jian_crest"][v]:"tier",.52,h===0?1:.93+.095*v);break;
        case "cast":if(h!==5)fire("cast"+h,.62);break;
        case "bomb":
          if(h===0)fire(["jian_call","jian_again","jian_years"][this.lines[i]++%3],1);
          if(h===1)fire("casket_lid",.65);
          fire("guard",.48);break;
        case "sweep":fire("blow"+h,.78);break;
        case "summon":if(v===5)break;fire(v===1?"veil_arrival":v===4?"open":"boss",.67);break;
        case "prepare":if(v===5)break;fire(v===4?"spark":v===1?"veil_knock":"warn",.32,.85);break;
        case "volley":if(v===5)break;
          fire(v===1?"veil_open":v===4?"rift":v===0?"sword_wind":"thunder",.55);break;
        case "glass":fire("iron",.46,1.07+.086*v,59);break;
        case "depart":if(v===1)fire("veil_snuff",.45);break;
        case "reflect":fire("return",.55,1+v*.09);break;
        case "stoke":fire("spark",.14,1.32,180);break;
        case "strike":
          if(v===4){fire("iron",.46,.72,126);fire("strike",.40,.77,109);}
          else fire("strike",.27,v===1?.85:1.24);
          break;
        case "temper":fire("strike",.27,1.24);break;
        case "pop":fire("pop",.29,Math.min(1.57,1+v*.035),75);break;
        case "hit":fire("hit",.19,1,86);break;
        case "hurt":fire("hurt",.68);break;
        case "thunder":fire("thunder",.29);break;
        case "strum":
          fire("qin_pick",duet?.11:.34,v===1?fiveTones[3]:1,0);
          break;
        case "resonate":
          if(v===1)fire("qin_harmonic",duet?.13:.41,fiveTones[3],0);
          if(v===2)fire("qin_clean",duet?.16:.51,1,0);
          if(v===3){
            fire("qin_clean",duet?.12:.38,1,0);
            fire("qin_harmonic",duet?.11:.34,fiveTones[3],0);
          }
          break;
        case "pulse":
          fire(v>1?"qin_pick":"qin_harmonic",(v?.39:.31)*(duet?.57:1),v===1?fiveTones[3]:1,0);
          break;
        case "pickup":fire("ok",.42,1.16);break;
        case "end":fire("finish",.74);break;
      }
    }
  }
}
