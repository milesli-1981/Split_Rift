extends SceneTree
## Dedicated bomb input, life-saving frame, resources, two-player isolation,
## replay checkpoints, and the six real F3 routines. Run with -- --test.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const Tape=preload("res://rift/game/tape.gd")
const R=preload("res://rift/game/roster.gd")
const Pattern=preload("res://rift/game/bomb_practice.gd")
var m
var tests=0
var failures=0
var cues=[]
var accents=[]

func check(ok,label):
	tests+=1
	if not ok:
		failures+=1
		if failures<=16:printerr("FAIL ",label)

func _initialize():run.call_deferred()

func fire(k,repeat_=false):
	var event=InputEventKey.new()
	event.pressed=true
	event.echo=repeat_
	event.keycode=k
	m._input(event)

func cue(kind,lane,pos,info):
	if kind==&"bomb":cues.append([lane,info.hero,info.cleared,pos])

func listen(sim):
	cues.clear()
	accents.clear()
	sim.cue.connect(cue)
	sim.bomb_accent.connect(func(lane,role,k):accents.append([lane,role,k]))

func bout(id=0):
	var sim=D.new(id,(id+1)%6,1,1129)
	listen(sim)
	sim.waves=false
	for p in sim.pilots:p.fire_timer=12.
	return sim

func threats():
	var sim=bout()
	var p=sim.pilots[0]
	p.stun=.69
	p.hurt=.43
	var here=p.pos
	var enemy=sim.make(0,D.FOE,here)
	enemy.armor=true
	enemy.scale_hp(4)
	var moon=sim.make(0,D.MOON,Vector2(193.,178.))
	var attack=[]
	for k in [D.ORB,D.RETURN,D.EXTRA,D.BOLT]:
		var shot=sim.make(0,k,here)
		shot.owner=1
		attack.append(shot)
	var inbound=sim.send(sim.pilots[1],D.RETURN,Vector2(250.,226.))
	var own=sim.make(0,D.SHOT,Vector2(75.,552.))
	var coin=sim.make(0,D.COIN,Vector2(680.,540.))
	var later=sim.make(0,D.FOE,Vector2(390.,114.))
	later.age=-2.
	var other=sim.make(1,D.FOE,Vector2(400.,223.))
	var boss=sim.make(0,D.BOSS,Vector2(374.,210.))
	boss.next_hit=2.
	boss.scale_hp(17)
	sim.advance([{"bomb":true,"move":Vector2.LEFT},{}])
	check(p.hp==5 and p.stun==0. and p.hurt==0. and p.pos.x<here.x,"break hit stun, no movement lock")
	check(p.bombs==1 and p.blast_age==.0 and p.guarded() and p.immune==3.,"live immediately")
	for k in D.CONTACT[0]:
		check(not enemy.dead and not moon.dead and not inbound.dead and not attack[0].dead and boss.hp==17 and p.cleared==0 and p.kills==0,"no early damage %d"%k)
		sim.advance([{"bomb":k==34},{}])
	check(p.bombs==1 and cues.size()==1,"cannot spend another stock before contact")
	check(not enemy.armor and enemy.hp==4 and not enemy.dead and not moon.dead and p.chain==0 and p.kills==0 and p.fever==0,"bomb breaks armour but cannot directly ignite moon")
	for q in attack:check(q.dead,"projectile "+str(q.kind))
	check(not inbound.dead and inbound.transit>0. and not p.purge_sites.has(inbound.target),"no early last hit on an incoming arc")
	check(not own.dead and not later.dead and not other.dead and not coin.dead,"friends, pickups, future wave, opponent")
	check(p.cleared==4 and p.purge_sites.size()==4 and cues==[[0,0,0,p.pos]],"only defeated targets leave marks")
	check(boss.hp==17 and not boss.dead and not p.casts,"bomb passes through the manifestation")
	check(p.returns==2 and p.conversions==0,"both local cores credited")
	coin.pos=p.pos
	sim.advance([{},{}])
	check(p.bombs==2 and cues.size()==1 and coin.dead,"one stock pickup after contact")
	for n in 2:sim.make(0,D.COIN,p.pos)
	sim.advance([{},{}])
	check(p.bombs==3,"three-stock cap")
	sim=bout()
	p=sim.pilots[0]
	p.bombs=0
	sim.advance([{"bomb":true},{}])
	check(cues.is_empty() and not p.guarded() and p.immune==.0,"empty stock")
	p.bombs=2
	for k in 86:sim.advance([{"hold":true,"bomb":k in [18,25,75]},{}])
	check(p.charging and p.tier==1 and p.bombs==0 and p.energy==0 and cues.size()==2,"charge and bomb are independent")
	sim.advance([{},{}])
	check(p.casts==1 and p.cast_level==1,"release after bomb")

func rallies():
	for hero in 6:
		for side in 2:
			var sim=D.new(hero,hero,1,117+hero)
			sim.waves=false
			var p=sim.pilots[side]
			var commands=[{"fire":false},{"fire":false}]
			commands[side].bomb=true
			var cores=[]
			for rank in 4:
				var q=sim.make(side,D.ORB if rank==0 else D.RETURN,Vector2(100.+192.*rank,390.))
				q.rally=rank
				q.owner=1-side
				q.radius=D.BASE_RADIUS+rank*D.RADIUS_GAIN
				q.scale_hp(3-rank%3)
				cores.append(q)
			sim.advance(commands)
			commands[side].bomb=false
			for j in D.CONTACT[hero]:
				check(p.returns==0 and p.conversions==0 and p.score==0,"no hit before contact")
				sim.advance(commands)
			check(p.cleared==4 and p.returns==3 and p.conversions==1 and p.score==1000,"four credited hits")
			check(p.bosses==0 and p.aspect_points==0,"a volley of returns does not bypass a personal rite")
			var levels=[]
			var specials=0
			for q in sim.pieces:
				if q.kind not in [D.RETURN,D.EXTRA]:continue
				check(q.side==1-side and q.owner==side and q.style==hero,"all outgoing attacks belong to the bomber")
				if q.kind==D.RETURN:
					levels.append(q.rally)
					check(q.radius==D.BASE_RADIUS+q.rally*D.RADIUS_GAIN and q.flight==D.FLIGHT_TIME[q.rally],"stronger return")
				else:
					specials+=1
					check(q.reflected_extra and q.rally==3,"conversion uses hero attack")
			check(levels==[1,2,3] and specials==(2 if hero==R.BRIDE else 1),"no duplication or skipped rank")
			for q in cores:check(q.dead and q not in sim.pieces,"original core retired")
			var late=sim.make(side,D.ORB,p.pos)
			late.scale_hp(3)
			sim.advance(commands)
			check(not late.dead and p.hp==5 and p.score==1000,"guard alone neither eats nor reflects")
			sim.make(side,D.SWORD,p.pos).damage=6
			sim.advance(commands)
			check(late.dead and p.returns==4 and p.score==1250,"later hit still earns its own return")

func duration():
	var sim=bout()
	var p=sim.pilots[0]
	var fiend=sim.make(0,D.FIEND,p.pos)
	for tick in 180:
		sim.make(0,D.BOLT,p.pos)
		sim.advance([{"bomb":tick==0},{}])
		check(p.guarded() and p.hp==5 and sim.outcome<0,"frame %d is safe"%tick)
		check(not fiend.dead and fiend.side==0,"fiend stays until banished")
	sim.advance([{},{}])
	check(not p.guarded() and p.hp==0 and sim.outcome==1,"lethal contact when protection expires")
	sim=bout()
	p=sim.pilots[0]
	for tick in 181:
		if tick==180:sim.make(0,D.FOE,p.pos)
		sim.advance([{"bomb":tick==0},{}])
	check(p.hp==4 and p.stun>0,"ordinary vulnerability resumes too")

func replay():
	var sim=bout(2)
	var tape=Tape.new(sim)
	var frames=[]
	for tick in 303:
		if tick==0:Pattern.new(sim)
		var a={"bomb":tick in [0,95],"move":Vector2.RIGHT if tick<40 else Vector2.LEFT}
		var b={"bomb":tick in [0,231]}
		tape.record(sim,a,b,0.)
		sim.advance([a,b])
		var p=sim.pilots[0]
		frames.append([p.blast_age,p.bombs,p.pos,p.cleared,p.purge_sites,sim.pilots[1].bombs,sim.pilots[1].blast_age,sim.pieces.size()])
	check(cues.size()==4 and tape.events.filter(func(item):return item[1]==&"bomb").size()==4,"replay marks both players")
	var copy=D.new(2,3,1,sim.sim_seed)
	listen(copy)
	for tick in [1,2,15,30,31,32,33,30,94,95,96,121,70,250,303,35,101,231,232,300,97,1]:
		tape.seek(copy,tick)
		var p=copy.pilots[0]
		check(frames[tick-1]==[p.blast_age,p.bombs,p.pos,p.cleared,p.purge_sites,copy.pilots[1].bombs,copy.pilots[1].blast_age,copy.pieces.size()],"rewind %d"%tick)
	check(cues.is_empty() and accents.is_empty(),"silent seeking")

func rehearsal():
	m.action("mode1")
	m.action("pick5")
	m.action("start")
	m.action("pick0")
	m.stage=3
	var before=[m.mode,m.left,m.right,m.stage,m.level,m.selecting,m.passive]
	m.action("bomb_card")
	for i in 6:
		if i>0:fire(KEY_E)
		listen(m.sim)
		var p=m.sim.pilots[0]
		var scene=m.world
		var art=scene.arts[0]
		check(m.bomb_pattern and not m.tape and m.sim.practice and m.sim.passive,"bomb practice")
		check(p.hero==i and scene.closeup and scene.closeup.hero==i,"own closeup")
		var start=10 if i==0 else Pattern.FIRE_AT
		var active=false
		var art_seen=false
		var visible_props=false
		for k in start+182:
			if i==0 and k==10:fire(KEY_X)
			m._process(D.STEP)
			if k%80==0:await process_frame
			if k<start:
				check(cues.is_empty() and not p.guarded(),"before prompt")
				continue
			var age=k-start
			check(p.guarded()==(age<180),"same protection in practice")
			check(art.visible==p.guarded(),"art ends with guard")
			if age<D.CONTACT[i]:
				check(p.cleared==0 and p.kills==0 and p.purge_sites.is_empty() and m.sim.pieces.size()>=27,"targets remain during windup %d"%i)
			if age==D.CONTACT[i]:
				check(cues==[[0,i,0,p.pos]] and p.cleared==27 and p.kills==12 and p.casts==0,"clear at contact, role %d"%i)
				check(p.purge_sites.size()==27 and p.energy==30 and p.bombs==2,"refilled practice")
				var flames=0
				var converted=0
				for q in m.sim.pieces:
					check(q.side!=0 or q.kind not in [D.FOE,D.ORB,D.BOLT,D.RETURN],"no practice threat")
					if q.side!=1 or q.transit<=.0 or q.pos.x>=.0:continue
					if q.kind==D.RETURN:flames+=1
					if q.kind==D.EXTRA and q.reflected_extra:converted+=1
					check(scene.views.has(q.uid) and scene.views[q.uid].visible,"visible departure in F3")
					if scene.views.has(q.uid) and scene.views[q.uid].rift:
						check(not scene.views[q.uid].rift.visible,"no rift over the portrait")
				check(flames==6 and converted==(2 if i==D.R.BRIDE else 1),"six returns plus the final-hit signature")
			if age==D.CONTACT[i]+42:
				for q in m.sim.pieces:
					if q.side==1 and q.pos.x>=.0:check(not scene.views.has(q.uid),"no weapon on the portrait")
			if age==54:
				check(art.sites==p.purge_sites,"impact locations match clear")
				if i==0:
					var actor=art.master
					check(actor.wake.mesh.visible and actor.pieces.Longsword.transform==actor.hand,"swept steel attached")
					var tip=actor.Motion.project(actor.tip)
					var sample=actor.Motion.passage(tip.x)
					check(abs(sample.x-p.blast_age)<.001 and abs(sample.y-tip.y)<.1,"wave begins at actual tip")
				else:
					check(art.performance.blows.size()==[0,1,1,6,23,3][i] and art.performance.blows[0].visible,"role impact layer")
			if age in [18,50,114]:
				var f=p.blast_age
				var transform_=scene.closeup.pivot.transform
				m.action("pause")
				fire(KEY_X)
				m._process(.095)
				check(f==p.blast_age and transform_==scene.closeup.pivot.transform and not m.pending_bomb[0],"freeze input and visuals")
				m.action("resume")
			if age==66:fire(KEY_X,true)
			if age==88:
				m.reduced=true
				m._apply_options()
			if age==135:
				m.reduced=false
				m._apply_options()
			if age>=180:continue
			if art.past:art_seen=art_seen or (art.past.visible and art.span>600.)
			else:art_seen=art_seen or (art.scroll.visible and art.performance.hero==i)
			var props=art.props if i==0 else art.performance.objects
			for part in props:
				if not part.visible:continue
				visible_props=true
				check(part.transform.is_finite() and abs(part.position.x)<4.,"local prop, role %d"%i)
			if i==R.SEAL:
				for arc in art.performance.lights:active=active or (arc.visible and arc.bolt.visible)
		check(art_seen and visible_props and (i!=R.SEAL or active),"specific moving elements")
		check(cues.size()==1 and not m.bomb_pattern.pending and p.casts==0,"one stock on manual press or automatic cue")
		check(accents==[[0,i,0],[0,i,1],[0,i,2],[0,i,3]],"role-specific audio cues")
	fire(KEY_Q)
	check(m.left==4,"previous")
	fire(KEY_2)
	check(m.auto_tier==2 and not m.bomb_pattern and not m.world.closeup,"tier practice isolated")
	fire(KEY_F3)
	check(m.auto_tier==0 and m.bomb_pattern and m.sim.tick==0,"restart")
	fire(KEY_ESCAPE)
	check(m.screen=="menu" and before==[m.mode,m.left,m.right,m.stage,m.level,m.selecting,m.passive],"restore selection")

func keys():
	m.action("start")
	check(m.mode==1 and m.screen=="intro","dual intro")
	listen(m.sim)
	fire(KEY_O)
	fire(KEY_X)
	m._process(D.STEP)
	var p=m.sim.pilots[0]
	var q=m.sim.pilots[1]
	check(p.bombs==1 and q.bombs==1 and cues.size()==2,"both keys, including title skip")
	check(p.guarded() and q.guarded() and m.world.arts[0].visible and m.world.arts[1].visible,"simultaneous")
	check(not m.world.closeup and m.world.actors[1].visible,"opponent always visible")
	for i in 56:
		fire(KEY_X,true)
		m._process(D.STEP)
	check(p.bombs==1 and cues.size()==2,"OS key repeat ignored")
	m.action("bomb1")
	m._process(D.STEP)
	check(p.bombs==1 and q.bombs==0 and cues.size()==3,"P2 click")
	m.action("bomb0")
	m._process(D.STEP)
	check(p.bombs==0 and q.bombs==0 and cues.size()==4,"P1 click")
	m.menu()
	m.action("mode0")
	m.action("start")
	fire(KEY_X)
	m._process(D.STEP)
	check(m.sim.pilots[0].guarded() and m.sim.pilots[0].bombs==1,"single player X")
	check(not m.sim.practice and m.tape and not m.sim.pilots[1].guarded(),"normal opponent")

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	threats()
	rallies()
	duration()
	replay()
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	await process_frame
	await rehearsal()
	keys()
	m.audio.silence()
	var deadline=Time.get_ticks_msec()+273
	while Time.get_ticks_msec()<deadline:await process_frame
	m.free()
	await process_frame
	print("Bombs ",tests," checks, ",failures," failures on ",DisplayServer.get_name())
	quit(1 if failures else 0)
