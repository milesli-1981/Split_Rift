extends SceneTree
## Run with --headless --script res://tests/duel/returning_soul.gd.
## Both masks and cloth are exercised separately by tools/rift/soul_return_reel.gd.
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Tape=preload("res://rift/game/tape.gd")
const WAIT={"fire":false}
const X={"fire":false,"bomb":true}
var checks=0
var errors=0
var knocks=[]
var pops=[]

func check(ok,what):
	checks+=1
	if not ok:
		errors+=1
		if errors<=12:printerr("FAIL ",what)

func cue(kind,lane,pos,_info):
	if kind==&"soul_home":knocks.append([lane,pos])
	if kind==&"pop":pops.append([lane,pos])

func still():
	var g=D.new(R.BRIDE,R.BRIDE,1,423)
	g.waves=false
	knocks.clear()
	pops.clear()
	g.cue.connect(cue)
	return g

func kill(g,lane,pt,variant=0):
	var foe=g.make(lane,D.FOE,pt)
	foe.variant=variant
	var dart=g.make(lane,D.SHOT,pt)
	dart.style=R.BRIDE

func advance(g,n):
	for k in n:g.advance([WAIT,WAIT])

func only_ordinary():
	var g=still()
	var p=g.pilots[0]
	var point=Vector2(400.,308.)
	var quarry=g.make(0,D.FOE,point)
	quarry.scale_hp(2)
	quarry.armor=true
	g._hit(quarry,3,p,0)
	g._hit(quarry,1,p,0)
	check(p.soul_start<0 and quarry.hp==1,"armour and ordinary hits")
	g._hit(g.make(0,D.MOON,point),5,p,0)
	g._hit(g.make(0,D.BOLT,point),5,p,0)
	g._hit(g.make(0,D.ORB,point),5,p,0)
	g._hit(g.make(0,D.FOE,point),5,p,0,true)
	g._hit(g.make(1,D.FOE,point),5,p,0)
	g._hit(g.make(0,D.FOE,Vector2(-25.,72.)),5,p,0)
	check(p.soul_start<0 and g.pilots[1].soul_start<0,"moon, bolt, orb, sweep, opposite lane and offscreen")
	for id in 6:
		if id==R.BRIDE:continue
		g=D.new(id,R.BRIDE)
		g.waves=false
		kill(g,0,point)
		advance(g,1)
		check(g.pilots[0].kills==1 and g.pilots[0].soul_start<0,"other hero "+str(id))

func chain():
	var g=still()
	var p=g.pilots[0]
	var other=g.pilots[1]
	var a=Vector2(254.,437.)
	var b=Vector2(274.,360.)
	kill(g,0,a,2)
	kill(g,1,b,1)
	g.make(0,D.FOE,a+Vector2(82.,0.))
	g.make(0,D.FOE,a+Vector2(164.,0.))
	advance(g,20)
	check(p.kills==3 and p.best_depth==3 and other.kills==1,"chain still reaches the other two monsters")
	check(p.soul_from==a and other.soul_from==b and p.soul_mask==2 and other.soul_mask==1,"one original mask in each lane")
	check(p.soul_start==1 and other.soul_start==1 and p.soul_arrival<other.soul_arrival,"independent travel times")
	check(p.soul_ready>=184 and p.soul_ready<=270,"bounded quiet interval")
	advance(g,p.soul_arrival-g.tick-1)
	check(knocks.is_empty(),"silent until contact")
	g.advance([{"move":Vector2.RIGHT,"fire":false},WAIT])
	check(knocks==[[0,p.pos]] and p.pos.x>400.,"one knock at the current hip")
	advance(g,other.soul_arrival-g.tick)
	check(knocks==[[0,p.pos],[1,other.pos]],"right lane answers separately")
	advance(g,p.soul_ready-g.tick-2)
	kill(g,0,b,1)
	advance(g,1)
	check(p.soul_start<0,"retire, leave a gap")
	kill(g,0,a,1)
	advance(g,1)
	check(p.soul_start==g.tick and p.soul_mask==1,"first ordinary kill after the gap")

func interrupt():
	for timing in [0,2,47,60]:
		var g=still()
		var p=g.pilots[0]
		if timing:
			kill(g,0,Vector2(420.,210.))
			advance(g,1)
			advance(g,p.soul_arrival-g.tick-1 if timing==60 else timing)
			check(p.soul_start==1,"soul in flight")
		var foe=g.make(0,D.FOE,Vector2(145.,358.))
		g.advance([X,WAIT])
		check(p.soul_start<0 and p.bombs==1 and p.guarded() and p.blast_age==.0,"immediate X takes priority")
		if timing==60:check(absf(p.soul_handoff)<.0001,"X at contact preserves the outgoing pose")
		if timing==0:check(p.soul_handoff==10.,"no pose carried over from an empty belt")
		advance(g,D.CONTACT[R.BRIDE]-1)
		check(not foe.dead,"wait for the procession")
		advance(g,1)
		check(foe.dead and p.cleared==1 and p.soul_start<0,"clear on the wedding beat")
		kill(g,0,Vector2(701.,209.))
		advance(g,82)
		check(knocks.is_empty() and p.soul_start<0,"no late knock or reabsorbed guests")
	var g=still()
	kill(g,0,Vector2(323.,309.))
	advance(g,3)
	g.pilots[0].hp=0
	advance(g,1)
	check(g.outcome==1 and g.pilots[0].soul_start<0 and knocks.is_empty(),"KO ends the flight")

func replay():
	var g=still()
	var tape=Tape.new(g)
	var p=g.pilots[0]
	kill(g,0,Vector2(540.,285.),3)
	for i in 125:
		var cmd={"fire":false,"move":Vector2.LEFT if i<19 else Vector2.RIGHT}
		tape.record(g,cmd,WAIT,g.time)
		g.advance([cmd,WAIT])
	var arrival=p.soul_arrival
	check(knocks.size()==1 and p.soul_start<0 and tape.events.is_empty(),"no extra replay marker")
	for point in [arrival+11,arrival-23,0,arrival+13,arrival-1]:
		tape.seek(g,point)
		check(g.tick==point and p.soul_start==(-1 if point==0 else 1),"snapshot at "+str(point))
		if point:
			check(p.soul_arrival==arrival and p.soul_from==Vector2(540.,285.) and p.soul_mask==3,"recorded mask restored")
	check(knocks.size()==1,"seeking never plays skipped knocks")
	tape.step(g)
	check(knocks.size()==2 and knocks[1]==knocks[0],"forward step sounds once at same position")

func unchanged():
	var live=D.new(R.BRIDE,R.SWORD,1,423)
	var control=D.new(R.BRIDE,R.SWORD,1,423)
	control.pilots[0].soul_ready=99999
	live.cue.connect(cue)
	knocks.clear()
	pops.clear()
	var starts=0
	for n in 1080:
		var commands=[{"fire":true,"hold":n>=290 and n<405,"bomb":n==628},{"fire":true}]
		live.advance(commands)
		control.advance(commands)
		var p=live.pilots[0]
		if p.soul_start==live.tick:starts+=1
		check(live.rng.state==control.rng.state and live.last_id==control.last_id and live.pieces.size()==control.pieces.size(),"combat randomness and object sequence")
		for i in 2:
			var a=live.pilots[i]
			var b=control.pilots[i]
			check([a.hp,a.energy,a.score,a.kills,a.sent,a.bombs,a.cleared,a.casts]==[b.hp,b.energy,b.score,b.kills,b.sent,b.bombs,b.cleared,b.casts],"resources and damage")
		if live.outcome>=0:break
	check(starts>=2 and starts<pops.size() and not knocks.is_empty(),"occasional echoes in an actual wave")
	print("live ",live.tick," ticks, ",pops.size()," pops across both lanes, ",starts," returns, ",knocks.size()," knocks")

func _initialize():
	only_ordinary()
	chain()
	interrupt()
	replay()
	unchanged()
	print("Returning soul ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
