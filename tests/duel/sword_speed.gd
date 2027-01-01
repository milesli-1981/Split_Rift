extends SceneTree
## Compare fixed steps, not wall time or particle length. No input from a save.
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Tape=preload("res://rift/game/tape.gd")
const QUIET=[{"fire":false},{"fire":false}]
var checked=0
var failed=0

func check(ok,label:String):
	checked+=1
	if not ok:
		failed+=1
		if failed<=12:printerr("FAIL ",label)

func close(a:float,b:float,label:String):
	check(absf(a-b)<.002,"%s, got %.6f expected %.6f"%[label,a,b])

func duel(other=R.SWORD)->D:
	var game=D.new(R.SWORD,other,1,7331)
	game.waves=false
	game.practice=true
	game.pilots[0].pos=Vector2(74.,786.)
	game.pilots[1].pos=Vector2(734.,786.)
	return game

func find_one(game:D,kind:StringName,owner:int,which=0)->D.Piece:
	for obj in game.pieces:
		if obj.kind==kind and obj.owner==owner and not obj.dead:
			if which==0:return obj
			which-=1
	return null

func displacement(game:D,blade:D.Piece,speed:float,label:String,scale=1.):
	var before=blade.pos
	game.advance(QUIET)
	close(blade.pos.distance_to(before),speed*D.STEP*scale,label)

func shots(side:int):
	var sim=duel()
	var caster=sim.pilots[side]
	sim.advance([{"fire":true},{"fire":true}])
	var mine=find_one(sim,D.SHOT,side)
	var theirs=find_one(sim,D.SHOT,1-side)
	displacement(sim,mine,1000.,"ordinary shot")
	# The cast creates a pending boss after both normal shots are in flight.
	caster.cast_age=R.RELEASE[R.SWORD]
	caster.cast_level=3
	var opposite=theirs.pos
	displacement(sim,mine,1300.,"existing shot on cast tick")
	close(theirs.pos.distance_to(opposite),1000.*D.STEP,"opposing sword unchanged")
	check(sim.peak_mask()==1<<side and sim.shot_rate(side)==1.3,"only the summoner")
	check(sim.shot_rate(1-side)==1.,"mirror unaffected")
	var peak=find_one(sim,D.BOSS,side)
	check(not sim.summon(caster) and caster.bosses==1,"no stacking or replacement")
	displacement(sim,mine,1300.,"unchanged peak")
	sim.summon(sim.pilots[1-side])
	opposite=theirs.pos
	displacement(sim,mine,1300.,"own speed with both peaks")
	close(theirs.pos.distance_to(opposite),1300.*D.STEP,"opponent also accelerated")
	check(sim.peak_mask()==3,"two simultaneous peaks")
	sim._hit(peak,17,sim.pilots[1-side],0)
	displacement(sim,mine,1300.,"attack cannot cancel the effect")
	peak.age=peak.life-1.5*D.STEP
	displacement(sim,mine,1300.,"last live step")
	displacement(sim,mine,1000.,"first expired step")
	check(peak.dead and sim.peak_mask()==1<<(1-side) and sim.shot_rate(1-side)==1.3,"independent expiry")

func charge(side:int):
	var sim=duel()
	var ref=duel()
	sim.cast(sim.pilots[side],3)
	ref.cast(ref.pilots[side],1)
	var fire=[{"fire":false},{"fire":false}]
	fire[side].fire=true
	for frame in 31:
		sim.advance(fire)
		ref.advance(fire)
		check(sim.pilots[side].fire_timer==ref.pilots[side].fire_timer,"same fire cadence")
		for slot in 3:
			var a=find_one(sim,D.SWORD,side,slot)
			var b=find_one(ref,D.SWORD,side,slot)
			check(a and b and a.age==b.age and a.variant==b.variant,"same stagger and age")
			if not a or not b:continue
			check(a.radius==b.radius and a.damage==b.damage and a.life==b.life,"same reach and damage")
			var expected=.0 if b.age<0. else minf(600.+3600.*b.age,1500.)
			close(b.velocity.length(),expected,"charged base and ramp")
			close(a.velocity.length(),b.velocity.length()*1.3,"charged acceleration curve")
			close(a.pos.distance_to(a.start),b.pos.distance_to(b.start)*1.3,"charged distance")
		for q in sim.pieces:
			if q.kind==D.SHOT:
				close(q.velocity.length(),1300.,"new normal shot")
				close(q.start.distance_to(q.pos),q.age*1300.,"normal flight")
	var main=find_one(sim,D.SWORD,side)
	close(main.velocity.length(),1950.,"charged cap")
	find_one(sim,D.BOSS,side).age=10.-D.STEP
	displacement(sim,main,1500.,"charged blade after expiry")

func pursuit(side:int,returned:bool):
	var sim=duel()
	var ref=duel()
	var old=D.Piece.new(88,side,D.RETURN,Vector2.ZERO)
	old.rally=3
	var left=sim.send(sim.pilots[side],D.EXTRA,Vector2(363,341),-1,old if returned else null)
	var base=ref.send(ref.pilots[side],D.EXTRA,Vector2(363,341),-1,old if returned else null)
	sim.summon(sim.pilots[side])
	var ticks=0
	while (left.transit>0. or left.age<.51) and ticks<105:
		sim.advance(QUIET)
		ref.advance(QUIET)
		ticks+=1
		check(left.transit==base.transit and left.age==base.age,"same transfer and warning clocks")
		if left.transit>0. or left.age<.4:
			check(left.pos==base.pos and left.target==base.target,"rift and lock remain fixed")
		else:
			close(left.pos.distance_to(left.start),base.pos.distance_to(base.start)*1.3,"piercing flight")
	check(left.age>.5 and left.owner==side and left.side==1-side,"cross-field owner")
	close(left.velocity.length(),1170.,"incoming velocity matches displacement")
	close(base.velocity.length(),900.,"unbuffed pursuit")
	var anchor=left.start
	var aim=left.target
	displacement(sim,left,1170.,"pursuit in flight")
	find_one(sim,D.BOSS,side).age=10.-D.STEP
	displacement(sim,left,900.,"no backward jump at expiry")
	sim.summon(sim.pilots[side])
	displacement(sim,left,1170.,"no jump at new summon")
	check(left.start==anchor and left.target==aim,"rift anchor unchanged")
	check(left.pos.is_equal_approx(D.extra_path(left,left.age-.40)),"matched path")

func volley(side:int):
	var sim=duel()
	sim.summon(sim.pilots[side])
	for i in 87:sim.advance(QUIET)
	var bolt=find_one(sim,D.BOLT,side,2)
	var origin=bolt.start
	displacement(sim,bolt,624.,"summoned volley at 130%")
	find_one(sim,D.BOSS,side).age=10.-D.STEP
	displacement(sim,bolt,480.,"released bolt slows continuously")
	sim.summon(sim.pilots[side])
	displacement(sim,bolt,624.,"released bolt responds to new summon")
	sim._bomb(sim.pilots[1-side])
	displacement(sim,bolt,624.,"speed combines with defensive slow motion",.22)
	check(bolt.start==origin and bolt.radius==12.,"unchanged projectile anchor and reach")

func exclusions():
	var sim=duel(R.BRIDE)
	var ref=duel(R.BRIDE)
	var orb=sim.send(sim.pilots[0],D.ORB,Vector2(331.,614.))
	var plain=ref.send(ref.pilots[0],D.ORB,Vector2(331.,614.))
	sim.summon(sim.pilots[0])
	for i in 91:
		sim.advance(QUIET)
		ref.advance(QUIET)
		check(orb.pos==plain.pos and orb.velocity==plain.velocity and orb.transit==plain.transit,"fireball untouched")
	sim=duel(R.BRIDE)
	sim.summon(sim.pilots[1])
	sim.advance([{"fire":true},{"fire":true}])
	for lane in 2:close(find_one(sim,D.SHOT,lane).velocity.length(),1000. if lane==0 else 800.,"no buff from another spirit")
	for hero in range(1,6):
		sim=duel(hero)
		sim.summon(sim.pilots[0])
		sim.advance([{"fire":true},{"fire":true}])
		close(find_one(sim,D.SHOT,1).velocity.length(),800.,"other hero keeps original speed")
		close(find_one(sim,D.SHOT,0).velocity.length(),1300.,"sword speed independent of rival")

# Count fixed simulation steps after a real release. The stationary target is
# 500 px from the normal muzzle and 513 px from the middle charged blade.
func impact_times(side:int):
	for boost in [false,true]:
		for charged in [false,true]:
			var sim=D.new(R.SWORD,R.SWORD,1,423)
			sim.waves=false
			var p=sim.pilots[side]
			p.pos=Vector2(400.,730.)
			if boost:sim.summon(p)
			var target=sim.make(side,D.FOE,Vector2(400.,205.))
			target.scale_hp(14)
			if charged:sim.cast(p,1)
			else:
				var fire=[{"fire":false},{"fire":false}]
				fire[side].fire=true
				sim.advance(fire)
			var release=sim.tick
			var frames=(19 if boost else 23) if charged else (22 if boost else 28)
			for i in frames-1:sim.advance(QUIET)
			check(target.hp==14,"no contact before arrival")
			sim.advance(QUIET)
			check(sim.tick-release==frames and target.hp==(8 if charged else 12),"actual impact and damage")
			for i in 6:sim.advance(QUIET)
			check(target.hp==(8 if charged else 12),"one hit per blade")

func replay():
	var sim=duel()
	sim.summon(sim.pilots[0])
	var peak=find_one(sim,D.BOSS,0)
	peak.age=9.7
	var ex=sim.send(sim.pilots[0],D.EXTRA,Vector2(400.,680.),1)
	ex.transit=.0
	ex.pos=Vector2(390.,115.)
	ex.start=ex.pos
	ex.age=.4
	var tape=Tape.new(sim)
	var results=[]
	for i in 44:
		tape.record(sim,QUIET[0],QUIET[1],sim.time)
		sim.advance(QUIET)
		results.append([ex.pos,ex.velocity,ex.sword_rate,ex.sword_offset])
	var restored=duel()
	for tick in [35,3,21,19,43,15,31]:
		tape.seek(restored,tick)
		var blade=find_one(restored,D.EXTRA,0)
		check([blade.pos,blade.velocity,blade.sword_rate,blade.sword_offset]==results[tick-1],"seek across expiration")

func _initialize():
	for side in 2:
		shots(side)
		charge(side)
		pursuit(side,false)
		pursuit(side,true)
		volley(side)
		impact_times(side)
	exclusions()
	replay()
	print("Sword speed ",checked," checks, ",failed," failures")
	quit(1 if failed else 0)
