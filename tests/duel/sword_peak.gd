extends SceneTree
## Exercise both lanes through every live release, including object reuse.
## No manual spawning of projectiles, time warps or approximate aim in this test.
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Item=preload("res://rift/presentation/piece.gd")
const Relic=preload("res://rift/presentation/relic.gd")
const Battle=preload("res://rift/presentation/battle.gd")
const IDLE=[{"fire":false},{"fire":false}]
const FIRE_AT=[81,158,235,312,389,466,542]
var checks=0
var errors=0
var paired=0
var max_jump=.0
var min_gap=INF
var events=[]

func _initialize():run.call_deferred()

func check(ok,label:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<=16:printerr("FAIL ",label)

func record(kind,side,_pos,info):
	if kind in [&"prepare",&"volley"]:
		events.append([kind,side,info.get("style",-1)])

func duel(side:int)->D:
	var sim=D.new(R.SWORD if side==0 else R.BRIDE,R.SWORD if side==1 else R.BRIDE)
	sim.practice=true
	sim.passive=true
	sim.waves=false
	sim.cue.connect(record)
	sim.summon(sim.pilots[side])
	return sim

func separation(swords:Array):
	var prev=[]
	for s in swords:
		var a=s.transform*Vector3(0,-Relic.TIP,0)
		var b=s.transform*Vector3(0,.393,0)
		var line=[Vector2(a.x,a.y),Vector2(b.x,b.y)]
		if prev:
			var near=Geometry2D.get_closest_points_between_segments(prev[0],prev[1],line[0],line[1])
			min_gap=minf(min_gap,near[0].distance_to(near[1])*100.)
		prev=line

func volleys(side:int,defender:Vector2,low:bool):
	events.clear()
	var sim=duel(side)
	var p=sim.pilots[1-side]
	p.pos=defender
	var q=sim.pieces[0]
	check(q.side==1-side and q.radius==53 and q.hp==0 and q.life==10.,"boss stats")
	var view=Item.new(q)
	root.add_child(view)
	var swords=view.icon.mountain.swords
	var bolts=[]
	var locked=[]
	var previous=[]
	var fired=[]
	var marks=[]
	for n in 604:
		sim.advance(IDLE)
		view.sync(q,sim.time,low)
		if q.dead:break
		if q.salvo.size()==5:
			if locked.is_empty():
				locked=q.salvo.duplicate(true)
				marks.append(sim.tick)
				# Deliberately cross to the other flank after the warning.
				p.pos.x=800.-p.pos.x
			check(q.salvo==locked,"aim stays fixed through a sidestep")
			previous.clear()
			separation(swords)
			for i in 5:
				var blade=swords[i]
				check(blade.visible and blade.steel.mesh==Relic.MODELS[i],"all five relics drawn")
				previous.append(blade.steel.global_transform)
			view.sync(q,sim.time+5.,not low)
			for i in 5:
				check(previous[i].is_equal_approx(swords[i].steel.global_transform),"absolute pose independent of FX setting or clock")
		elif not locked.is_empty():
			fired.append(sim.tick)
			var born=[]
			for o in sim.pieces:
				if o.kind==D.BOLT and o.age==.0:born.append(o)
			check(born.size()==5,"five live blades on release")
			for i in born.size():
				var o=born[i]
				check(o.style==R.SWORD and o.side==q.side and o.variant==i and o.radius==12,"owner, slot and hit disc")
				check(o.pos.is_equal_approx(locked[i][0]) and o.velocity.is_equal_approx(locked[i][1]),"matches locked path")
				check(is_equal_approx(o.velocity.length(),624.) and o.life==3.7,"30 percent faster while the peak is present")
				if bolts.size()<=i:
					var piece=Item.new(o)
					bolts.append(piece)
					root.add_child(piece)
				# Cycle instances to make stale mesh bindings fail deterministically.
				var bolt=bolts[(i+q.step)%bolts.size()]
				bolt.sync(o,sim.time,low)
				var relic=bolt.relic
				check(not swords[i].visible and relic.visible and relic.wake.visible,"one active copy")
				check(relic.steel.mesh==Relic.MODELS[i],"same steel through pooling")
				var actual=relic.steel.global_transform
				var gap=actual.origin.distance_to(previous[i].origin)*100.
				max_jump=maxf(max_jump,gap)
				check(gap<.002 and actual.basis.is_equal_approx(previous[i].basis),"no pop across launch")
				var axis=-relic.basis.y
				check(Vector2(axis.x,-axis.y).dot(o.velocity.normalized())>.99999,"tip points down marked lane")
				paired+=1
			locked.clear()
		elif q.step>0:
			var after=q.age-q.next_hit+D.PERIOD
			if after<.22 or q.step==7:
				for blade in swords:check(not blade.visible,"empty sockets after launch")
			elif after>.65:
				for blade in swords:check(blade.visible and not blade.wake.visible,"quiet blades reform")
	check(q.dead and not view.visible,"peak leaves the sky")
	check(fired==FIRE_AT and marks.size()==7,"original seven volleys")
	check(events.size()==14,"one cue per draw and release")
	for i in mini(fired.size(),marks.size()):
		check(fired[i]-marks[i] in [27,28],"original windup")
		check(events[2*i]==[&"prepare",q.side,R.SWORD] and events[2*i+1]==[&"volley",q.side,R.SWORD],"sound routing")
	for b in bolts:b.free()
	view.free()

func uninterrupted(paired:bool):
	events.clear()
	var sim=duel(0)
	var q=sim.pieces[0]
	var world=Battle.new(sim,0,paired)
	root.add_child(world)
	for i in 64:sim.advance(IDLE)
	world.present(sim.time)
	check(world.views.has(q.uid),"live summit before contact")
	if paired:sim.summon(sim.pilots[1])
	sim._hit(q,1700,sim.pilots[1],0)
	check(not q.dead and q.hp==0 and q.flash==.0 and sim.pilots[1].score==0,"no damage or reward")
	for i in 17:sim.advance(IDLE)
	world.present(.28)
	check(world.views.has(q.uid) and q.step==1,"mountain completes its draw")
	check(events[-1]==[&"volley",1,R.SWORD],"no missing volley")
	check(not world.parting_mist[1],"no mist during attack")
	for i in range(sim.tick,600):sim.advance(IDLE)
	world.present(D.STEP)
	check(q.dead and not world.views.has(q.uid),"summit leaves at ten seconds")
	check(world.parting_mist[1] and world.parting_mist[1].visible,"mist at departure")
	if paired:
		check(sim.manifestation(1)!=null,"other bank remains")
		world.jump_to(.0)
	else:world.present(.8)
	check(not world.parting_mist[1].visible,"no ghost after fade or seek")
	world.free()

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	for side in 2:
		for pt in [Vector2(54,630),Vector2(400,630),Vector2(746,630),Vector2(46,245),Vector2(754,820),Vector2(48,143)]:
			volleys(side,pt,side==1)
		await process_frame
	check(min_gap>6.,"projected centre lines remain separate")
	check(paired==420,"covered both lanes and all slots")
	uninterrupted(false)
	uninterrupted(true)
	await process_frame
	print("Sword peak ",checks," checks, ",errors," errors, ",paired," handoffs. Max jump px ",max_jump,"; min gap px ",min_gap)
	quit(1 if errors else 0)
