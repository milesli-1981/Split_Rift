// Standalone guqin rehearsal. The normal practice hotkeys fill a
// meter instantly, bypassing the two real contacts. Feed movement and
// hold through the same physics inputs as a player for this hero only.
let rehearsal=null;
function rehearseQin(one,shortcut){
  const p=current?.[0]?.me;
  if(mode!=="practice"||p?.id!==5)return shortcut;
  if(shortcut){
    const limit=Math.round(roster.charge[5]*60);
    rehearsal={age:0,steps:limit*shortcut,gap:limit/2,x:p.x,rank:shortcut};
  }
  if(!rehearsal)return 0;
  const follow=rehearsal;
  const active=Math.abs(one[0])+Math.abs(one[1])>.01 || (one[2]&6)!==0 ||
    (!automatic && (one[2]&1)!==0) || p.stun>0;
  if(active||follow.age>follow.steps+113){
    rehearsal=null;
    if(!active)one[2]=0;
    return 0;
  }
  if(follow.age>=follow.steps){
    // Leave a quiet rest after setting the strings. Only actual C inputs
    // can ring them, including in the one-button rehearsal.
    one[0]=one[1]=0;
    one[2]=[39,76,113].includes(follow.age-follow.steps)?1:0;
    follow.age++;
    return 0;
  }
  // 244 + 155 = 399. The central x=400 misses both finite tips.
  // Start the wave just inside gold. Its arc catches the far blue tip.
  const goal=follow.rank===1?400:follow.age<follow.gap?244:follow.age<2*follow.gap?556:396;
  // The pilot moves eight field units per physics step. The two stops
  // are recorded by Duel, even if several steps precede a rendered frame.
  const dx=Math.min(8,Math.max(-8,goal-follow.x));
  follow.x+=dx;
  follow.age++;
  one[0]=dx/8;
  one[1]=0;
  one[2]=2;
  return 0;
}
