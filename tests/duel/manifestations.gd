extends SceneTree
## Real combat contacts, two simultaneous fields and deterministic playback.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Board=preload("res://rift/network/board.gd")
const Tape=preload("res://rift/game/tape.gd")
const Bot=preload("res://rift/game/opponent.gd")
const IDLE={"fire":false}
const QUIET=[IDLE,IDLE]
var checked=0
var failed=0

func check(ok:bool,label:String):
	checked+=1
	if not ok:
		if failed<16:printerr("FAIL ",label)
		failed+=1

func arena(hero:int,other:int=-1):
	var sim=D.new(hero,hero if other<0 else other,1,78123)
	sim.waves=false
	for p in sim.pilots:
		p.hp=999
		p.pos=Vector2(414,742)
	return sim

func step(sim,n:int):
	for i in n:sim.advance(QUIET)

func actor(sim,side:int,cmd:Dictionary):
	sim.advance([cmd,IDLE] if side==0 else [IDLE,cmd])

func piece(sim,side:int,kind:StringName,index=0):
	for q in sim.pieces:
		if not q.dead and q.kind==kind and q.side==side:
			if index==0:return q
			index-=1
	return null

func place(sim,side:int,pos:Vector2,hp=1):
	var enemy=sim.make(side,D.FOE,pos)
	enemy.scale_hp(hp)
	return enemy

func summoned(sim,p):
	var boss=sim.manifestation(p.side)
	var who=R.KEYS[p.hero]+" "+str(p.side)
	check(boss!=null and boss.side==1-p.side and boss.style==p.hero,"personal summon "+who)
	check(p.bosses==1 and p.passive_summons==1 and p.aspect_points==0,"single completed rite "+who)
	check(p.ex_count==0 and p.bombs==2,"no free escorts or stock spent "+who)

func sword(side):
	var sim=arena(R.SWORD)
	var p=sim.pilots[side]
	for i in R.ASPECT_GOALS[p.hero]:
		sim.cast(p,1)
		var blade=piece(sim,side,D.SWORD)
		blade.pos=Vector2(400,430)
		blade.age=.13
		var guard=place(sim,side,blade.pos,16)
		sim._collide(blade)
		sim._collide(blade)
		check(p.aspect_points==i and guard.hp==10,"one target never counts twice")
		place(sim,side,blade.pos+Vector2(0,-37))
		place(sim,side,blade.pos+Vector2(0,47))
		sim._collide(blade)
		check(blade.hits.size()==3 and p.aspect_points==(i+1)%R.ASPECT_GOALS[p.hero],"one mark per piercing blade")
		for o in sim.pieces:
			if o.side==side:o.dead=true
	summoned(sim,p)

func bride(side):
	var sim=arena(R.BRIDE)
	var p=sim.pilots[side]
	sim._hit(place(sim,side,Vector2(310,400)),7,p,0,true)
	check(p.soul_start==-1 and p.aspect_points==0,"sweep itself does not steal a soul")
	for i in R.ASPECT_GOALS[p.hero]:
		step(sim,maxi(p.soul_ready-sim.tick,0))
		sim._hit(place(sim,side,Vector2(433,344)),4,p,0)
		sim._hit(place(sim,side,Vector2(115,395)),4,p,0)
		step(sim,p.soul_arrival-sim.tick-1)
		check(p.aspect_points==i and p.bosses==0,"only one soul in flight, no early credit")
		step(sim,1)
	summoned(sim,p)

func seal(side):
	var sim=arena(R.SEAL)
	var p=sim.pilots[side]
	sim.cast(p,1)
	var stamp=piece(sim,side,D.STAMP)
	stamp.age=.28
	place(sim,side,stamp.pos)
	sim._collide(stamp)
	sim._collide(stamp)
	check(p.aspect_points==1,"a lingering thunder contact is a single mark")
	step(sim,96)
	sim.cast(p,1)
	step(sim,88)
	check(p.aspect_points==0,"missing an entire seal breaks the sequence")
	sim.cast(p,1)
	for i in 5:
		stamp=piece(sim,side,D.STAMP,i)
		stamp.age=.27
		if i==3:
			var orb=sim.make(side,D.ORB,stamp.pos)
			orb.scale_hp(8)
		else:place(sim,side,stamp.pos)
		sim._collide(stamp)
	check(p.returns==0,"partial damage still leaves the ball in play")
	summoned(sim,p)

func hunt(side):
	var sim=arena(R.BEAST)
	var p=sim.pilots[side]
	for i in R.ASPECT_GOALS[p.hero]:
		sim.cast(p,1)
		var pack=sim.pieces.filter(func(q):return not q.dead and q.kind==D.FOX and q.side==side)
		for j in 4:
			var fox=pack[j]
			fox.pos=Vector2(110.+j*160,326)
			fox.age=.16
			place(sim,side,fox.pos)
			if j==0:place(sim,side,fox.pos+Vector2(3.,1.))
			sim._collide(fox)
			if j==0:check(p.aspect_points==i,"solo double kill is not cooperation")
		for q in sim.pieces:
			if q.side==side:q.dead=true
	summoned(sim,p)

func smith(side):
	var sim=arena(R.FORGE)
	var p=sim.pilots[side]
	var goal=R.ASPECT_GOALS[p.hero]
	var enemy=place(sim,side,Vector2(414,180),300)
	for k in 160:actor(sim,side,{"hold":true,"fire":false})
	check(enemy.hp<300 and p.aspect_points>0 and p.aspect_points<goal,"small furnace contributes only real hits")
	enemy.dead=true
	p.charging=false
	var kiln=sim.make(side,D.RELIC,Vector2(400,370))
	kiln.variant=D.KILN
	var left=goal-p.aspect_points
	for i in left:
		var shot=sim.make(side,D.SHOT,Vector2(400,375))
		shot.style=R.FORGE
		shot.variant=2
		shot.velocity=Vector2.UP*800
		sim._temper(shot)
		sim._temper(shot)
		check(shot.tempered and p.aspect_points==(goal-left+i+1)%goal,"credit once per crossing")
	summoned(sim,p)

func song(side):
	var sim=arena(R.QIN)
	var p=sim.pilots[side]
	for k in [0,12,0,0,0]:
		for j in 2*p.beat_interval()+k:actor(sim,side,{"hold":true,"fire":false})
		step(sim,48)
		if k>0:check(p.aspect_points==0 and p.bosses==0,"off-beat release restarts phrase")
	check(p.casts==5 and p.energy==0,"five legal free one-tier releases")
	summoned(sim,p)

func coexist(left,right):
	var sim=arena(left,right)
	var a=sim.pilots[0]
	var b=sim.pilots[1]
	var events=[]
	var host=weakref(sim)
	sim.cue.connect(func(kind,side,where,info):
		if kind in [&"summon",&"depart",&"shatter",&"counter"]:events.append([kind,side,host.get_ref().tick]))
	for p in sim.pilots:
		p.cast_age=R.RELEASE[p.hero]
		p.cast_level=3
	step(sim,1)
	var l=sim.manifestation(0)
	var r=sim.manifestation(1)
	check(l!=null and r!=null and l.age==.0 and r.age==.0,"two pending casts survive on same tick")
	check(l.owner==0 and r.owner==1 and l.style==left and r.style==right,"independent owners")
	check(l.life==10. if left!=R.FORGE else l.life<5.3,"ten seconds or exactly two reflected pulses")
	check(not sim.summon(a) and not sim.summon(b) and a.bosses==1 and b.bosses==1,"no replacement")
	var tick_l=roundi(l.life/D.STEP)
	var tick_r=roundi(r.life/D.STEP)
	step(sim,55)
	for p in sim.pilots:
		var snapshot=Board.snapshot(sim,true,p.side)
		var self_ward=sim.manifestation(p.side)
		var hostile=sim.manifestation(1-p.side)
		check(snapshot.me.aspect[2]==roundi(1000.*(self_ward.life-self_ward.age)),"own clock sent to LAN")
		check(snapshot.foe.aspect[2]==roundi(1000.*(hostile.life-hostile.age)),"foe clock sent to LAN")
		var shown=snapshot.pieces.filter(func(q):return q[1]==D.BOSS)
		check(shown.size()==1 and shown[0][6][0]==snapshot.foe.aspect[2],"one visible guardian per field")
		var marks=hostile.salvo.duplicate(true)
		sim._hit(hostile,999999,p,0)
		sim._sweep(p)
		check(hostile.salvo==marks and not hostile.dead and hostile.flash==0. and hostile.hp==0,"sweep preserves locked attacks")
		check(p.score==0 and p.energy==0 and p.kills==0,"no repeated rewards")
		check(not sim.summon(p) and self_ward.age>.89,"same owner cannot restart timer")
	# The two caster clocks and the distinct local fields must remain valid
	# for every fixed step, even in a mirror match.
	for age in range(56,maxi(tick_l,tick_r)+1):
		step(sim,1)
		check(l.dead==(age>=tick_l) and r.dead==(age>=tick_r),"exact departure %d / %d at %d"%[left,right,age])
	check(sim.manifestation(0)==null and sim.manifestation(1)==null,"expired independently")
	check(not sim.pieces.any(func(q):return q.kind==D.MIRROR),"no stranded mirrors")
	check(events.size()==4 and events.has([&"depart",1,tick_l+1]) and events.has([&"depart",0,tick_r+1]),"two entrances and two departures")
	if left==R.FORGE:check(l.step==2 and l.salvo.is_empty(),"two pulses only")
	if right==R.FORGE:check(r.step==2 and r.salvo.is_empty(),"opposing pulses complete")
	check(a.bosses==1 and b.bosses==1,"no queued replacement")

func pass_through(side,hero):
	var sim=arena(hero)
	var p=sim.pilots[side]
	var caster=sim.pilots[1-side]
	sim.summon(caster)
	var idol=sim.manifestation(caster.side)
	idol.pos=Vector2(411,305)
	for kind in [D.SHOT,D.SWORD,D.FAN,D.STAMP,D.FOX,D.RELIC,D.CINDER,D.SOUND,D.BLAST]:
		var weapon=sim.make(side,kind,idol.pos)
		weapon.age=.23
		weapon.step=1
		weapon.radius=60
		weapon.damage=12
		sim._collide(weapon)
		check(not weapon.dead and weapon.hits.is_empty() and not idol.dead,"no weapon consumed on "+str(kind))
		weapon.dead=true
	var ball=sim.make(side,D.RETURN,idol.pos)
	ball.rally=D.LAST_RETURN
	var blade=sim.make(side,D.SHOT,idol.pos)
	blade.style=hero
	blade.damage=24
	sim._collide(blade)
	check(ball.dead and blade.dead and p.conversions==1 and p.ex_count==1,"conversion through manifestation")
	check(not idol.dead and not sim._huntable(idol,side) and caster.bosses==1,"no auto-target")
	p.aspect_points=R.ASPECT_GOALS[hero]-1
	sim._earn_mark(p)
	var own=sim.manifestation(side)
	step(sim,45)
	for k in 2*R.ASPECT_GOALS[hero]:sim._earn_mark(p)
	check(sim.manifestation(side)==own and own.age>.74 and p.aspect_points==R.ASPECT_GOALS[hero]-1,"no refresh from passive")
	own.age=own.life-D.STEP
	step(sim,2)
	check(own.dead and sim.manifestation(side)==null and not idol.dead,"no automatic handoff")
	sim._earn_mark(p)
	check(p.passive_summons==2 and sim.manifestation(side)!=null,"next action can summon again")

func repeat_charge(side:int,hero:int):
	var sim=arena(hero)
	var p=sim.pilots[side]
	var rival=sim.pilots[1-side]
	rival.immune=6.
	p.energy=30
	sim.summon(p)
	var first=sim.manifestation(side)
	var expiry=first.life
	for i in ceili(3.*R.CHARGE[hero]/D.STEP-.00001):
		actor(sim,side,{"hold":true,"fire":false})
	check(p.tier==3 and first.age>3.,"a live aspect does not cap the charge")
	step(sim,1+ceili(R.RELEASE[hero]/D.STEP))
	check(p.energy==0 and p.casts==1 and p.cast_level==0,"one paid release")
	check(p.ex_count==(0 if hero==R.FORGE else 2),"paid escorts still cross the field")
	check(sim.manifestation(side)==first and p.bosses==1 and first.life==expiry,"the same body retains its lifetime")
	check(absf(first.age-sim.tick*D.STEP)<.00001,"charging and release never reset the clock")
	var body=[D.SWORD,D.FAN,D.STAMP,D.FOX,D.RELIC,D.SOUND][hero]
	if hero==R.QIN:
		check(p.qin_ringing.size()==2 and piece(sim,side,body)==null,"third charge plants silent strings")
		actor(sim,side,{"fire":true})
		step(sim,29)
		var pitch=piece(sim,side,D.SOUND)
		check(pitch!=null and pitch.wave_mask==3 and sim.manifestation(side)==first,"normal shot still splits with a living aspect")
	else:
		check(piece(sim,side,body)!=null,"normal third-tier attack still appears")

func rapid_returns(side:int,hero:int):
	var sim=arena(hero)
	var p=sim.pilots[side]
	for i in 3:
		var ball=sim.make(side,D.RETURN,Vector2(300.+i*40.,372))
		ball.rally=1
		ball.scale_hp(1)
		sim._hit(ball,1,p,0)
	check(p.returns==3 and p.score==750,"rapid returns still score")
	check(p.bosses==0 and p.aspect_points==0,"no generic rapid-return summon")

func replay():
	var sim=arena(R.QIN,R.SWORD)
	var tape=Tape.new(sim)
	for p in sim.pilots:p.energy=30
	var frames={}
	for k in 1000:
		var pos=k%138
		var a={"fire":false,"hold":k<414 and pos<78}
		var b={"fire":false,"hold":k>=175 and k<409}
		tape.record(sim,a,b,sim.time)
		sim.advance([a,b])
		if sim.tick in [10,81,113,231,346,361,414,438,777,986]:
			frames[sim.tick]=[Board.snapshot(sim,true,0),Board.snapshot(sim,true,1)]
	check(sim.pilots[0].passive_summons==1 and sim.pilots[1].bosses==1,"manual and passive coexist")
	var copy=arena(R.QIN,R.SWORD)
	for k in [777,361,231,10,346,81,414,438,986,113]:
		tape.seek(copy,k)
		check(frames[k]==[Board.snapshot(copy,true,0),Board.snapshot(copy,true,1)],"snapshot after backward seek "+str(k))

func _initialize():
	for side in 2:
		sword(side)
		bride(side)
		seal(side)
		hunt(side)
		smith(side)
		song(side)
		for hero in 6:
			pass_through(side,hero)
			repeat_charge(side,hero)
			rapid_returns(side,hero)
	for left in 6:
		for right in 6:coexist(left,right)
	replay()
	print("Manifestations ",checked," checks, ",failed," failures")
	quit(int(failed>0))
