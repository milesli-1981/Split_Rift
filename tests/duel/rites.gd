extends SceneTree
## Live-input integration checks for the six manifestations and the visual
## boundary between a warning and an actual hit. Requires -- --test.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Realm=preload("res://rift/stages/realm.gd")
const Battle=preload("res://rift/presentation/battle.gd")
var m
var errors=0
var tests=0
var calls=[]
var contact=[]
var releases=[]
var rain=[]
var gpu=false

func check(truth,label):
	tests+=1
	if not truth:
		errors+=1
		if errors<=14:printerr("FAIL ",label)

func _initialize():go.call_deferred()
func press(key):
	var event=InputEventKey.new()
	event.pressed=true
	event.keycode=key
	m._input(event)

func record(kind,side,pos,info):
	if kind==&"cast":calls.append([side,m.sim.tick,info.level,info.hero])
	if kind==&"thunder":rain.append([side,m.sim.tick,pos])

func start_tracking():
	calls.clear()
	contact.clear()
	releases.clear()
	rain.clear()
	m.sim.cue.connect(record)
	m.sim.extra_release.connect(func(side,hero):releases.append([side,hero,m.sim.tick]))

func sampling(who):
	start_tracking()
	var sim=m.sim
	var p=sim.pilots[0]
	check(p.hero==who and sim.passive and sim.practice and m.auto_tier==3,"selected role")
	check(sim.pilots[0].energy==30 and not sim.waves and not m.tape,"isolated practice")
	var has_avatar=false
	var has_aim=false
	var sky_open=false
	var warning=false
	var firing=false
	var lit=false
	var cloud=false
	var storm=false
	var paused=false
	var stamped={}
	for step in 464:
		m._process(D.STEP)
		if step==47:
			check(p.charging and m.auto_tier==3,"charging")
			if who==R.BRIDE:
				check(m.world.waters[0].visible and m.world.stage.paper.get_shader_parameter("chill").x>.03,"cold at caster")
				check(m.world.stage.paper.get_shader_parameter("chill").y==.0,"opposite field warm")
			if who==R.SEAL:check(m.world.stage.paper.get_shader_parameter("anvil").x>.3,"gather clouds")
		if step%80==0:await process_frame
		if calls.is_empty():continue
		for q in sim.pieces:
			if q.style==who and q.kind==D.BOSS:
				seen(q)
				var icon=m.world.views[q.uid].icon
				has_avatar=icon and icon.style==who and q.side==1
				if who==R.FORGE and q.salvo.size()>=4:has_aim=true
				if not paused and q.age>.66:
					var t=m.world.local_clock
					var transform=icon.seat.transform
					m.action("pause")
					m._process(.11)
					check(t==m.world.local_clock and transform==icon.seat.transform,"pause freezes guardian")
					m.action("resume")
					paused=true
			if q.kind==D.FAN and who==R.BRIDE and q.step==1:
				cloud=m.world.views[q.uid].pond.visible
			if q.kind==D.STAMP and q.age>=.0:
				seen(q)
				var token=m.world.views[q.uid].strike
				if q.step>0 and not stamped.has(q.uid):
					check(token.visible and token.bolt.visible and q.age>=.22,"timed stroke")
					var point=token.bolt.global_transform*Vector3(0.,-.4766,.0)
					var expected=Realm.lane(0,q.pos)
					check(abs(point.x-expected.x)<.001 and abs(point.z-point.y-expected.z+expected.y)<.001,"ray anchored")
					stamped[q.uid]=1
					var key=m.world.actors[0].cells[0].get_shader_parameter("lamp_a")
					if key and key.z==5. and key.w>.3:lit=true
			if q.kind!=D.EXTRA or q.style!=who:continue
			seen(q)
			var view=m.world.views[q.uid]
			if q.transit>.0:
				if who==R.SWORD and q.transit<.45:
					check(view.rift.visible and not view.blade.visible,"portal before steel")
					var target=Realm.lane(1,q.target,-.52)
					check(view.rift.global_position.distance_to(target)<.002,"fixed rift in receiving lane")
					var edge=view.rift.basis.x
					var across=Vector2(edge.x,(edge.z-edge.y)*.70710678).normalized()
					check(absf(across.dot(q.tear_normal()))<.001,"edge across approach")
					sky_open=true
				continue
			if q.step:has_aim=true
			if who==R.SWORD and q.age>.103 and q.age<.398:
				check(view.blade.visible and view.rift.visible,"tip during telegraph")
				warning=true
			if who==R.SWORD and q.age>=.4 and q.age<.53:
				check(view.blade.visible and view.blade.wake.visible,"live blade")
				if gpu:check(view.blade.steel.get_instance_shader_parameter("buried")==.0,"whole steel visible")
				firing=true
			if who==R.SEAL and q.age>=1.62 and q.age<1.72:
				check(view.flutter.visible and view.strike.bolt.visible,"second-side thunder")
				storm=true
	check(calls.size()==1 and calls[0][2]==3 and calls[0][3]==who,"single level three")
	check(p.casts==1 and p.bosses==1 and p.ex_count==(0 if who==R.FORGE else 2),"same cast, boss and EX rules")
	check(has_avatar and has_aim and paused,"manifestation and targeting")
	if who==R.FORGE:check(releases.is_empty(),"mirror array has no orbiting escorts")
	else:check(releases.size()==2 and releases[0][0]==1 and releases[0][1]==who,"release cue on receiving side")
	if who==R.SWORD:check(sky_open and warning and firing,"three sword phases")
	if who==R.BRIDE:check(cloud,"umbrella wake")
	if who==R.SEAL:
		check(stamped.size()==5 and rain.size()==5 and lit and storm,"five local strikes, light and transfers")
		for j in rain.size():
			var impact=rain[j]
			var expected=ceili((.22+j*.107)*60.)
			check(impact[1]-calls[0][1]==expected,"timing "+str(j))
			check(impact[2]==p.pos+Vector2([0,-110,110,-57,57][j],-110-j*95),"location "+str(j))
	print("Verified ",R.NAMES[who]," ",calls," thunder ",rain.size())

func seen(q):
	check(m.world.views.has(q.uid) and m.world.views[q.uid].visible,"active view "+str(q.kind))

func ordinary():
	var game=D.new(2,0,1,96)
	game.waves=false
	game.paper_struck.connect(func(i,pt):contact.append([i,pt]))
	var scene=Battle.new(game,3)
	root.add_child(scene)
	var near=game.make(0,D.FOE,Vector2(400.,530.))
	near.scale_hp(4)
	var far=game.make(0,D.FOE,Vector2(461.,530.))
	far.scale_hp(4)
	game.pilots[1].fire_timer=20.
	for i in 15:
		game.advance([{},{}])
		scene.present(D.STEP)
	check(near.hp==3 and far.hp==4,"no extra splash on ordinary shot")
	check(contact.size()==1 and contact[0]==[0,near.pos],"one real impact")
	check(scene.discharges.size()==1 and scene.discharges[0].visible,"short bolt")
	scene.jump_to(.0)
	check(not scene.discharges[0].visible,"seek clears accents")
	scene.free()

func second_tier(lane):
	var s=D.new(0,0,1,420)
	s.waves=false
	var p=s.pilots[lane]
	p.energy=20
	s.pilots[1-lane].fire_timer=30.
	var slots=[{},{}]
	slots[lane]={"hold":true}
	for i in 162:s.advance(slots)
	check(p.tier==2,"second level charged")
	for i in 16:s.advance([{},{}])
	var count=0
	for q in s.pieces:
		if q.kind in [D.EXTRA,D.ORB]:
			count+=1
			check(q.side==1-lane and q.transit>.0,"incoming warning")
	check(count==4 and p.casts==1 and p.ex_count==2 and p.bosses==0 and p.energy==.0,"unchanged lv2")

func go():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	gpu=DisplayServer.get_name()!="headless"
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	await process_frame
	m.action("mode1")
	m.action("pick5")
	m.action("start")
	m.action("pick0")
	m.stage=3
	var choices=[m.mode,m.left,m.right,m.stage,m.level,m.selecting,m.passive]
	press(KEY_F3)
	for hero in 6:
		if hero>0:press(KEY_E)
		press(KEY_3)
		await sampling(hero)
	press(KEY_Q)
	check(m.left==4 and m.auto_tier==0 and m.bomb_pattern.pending,"back one role to bomb demo")
	press(KEY_F3)
	check(m.left==4 and m.sim.tick==0,"restart preview")
	press(KEY_ESCAPE)
	check(m.screen=="menu" and choices==[m.mode,m.left,m.right,m.stage,m.level,m.selecting,m.passive],"restore two-player menu")
	check(not m.showing_ultimate and m.preview_choices.is_empty(),"leave preview")
	m.action("mode0")
	m.action("start")
	check(not m.sim.practice and m.sim.waves and m.auto_tier==0 and m.tape!=null,"normal battle restored")
	second_tier(0)
	second_tier(1)
	ordinary()
	m.audio.mix(.0,.0)
	var prev=m.audio.head
	m.audio.on_seal(0,Vector2.ZERO)
	check(prev==m.audio.head,"sound effects muted")
	m.audio.mix(.7,.7)
	m.audio.rewind()
	m.audio.on_seal(1,Vector2.ZERO)
	check(prev!=m.audio.head and m.audio.voices[prev].bus=="Valley1","lane routing")
	m.audio.silence()
	# This harness frees Main directly. As in Main._close_game, allow the
	# independent mixer thread to observe its stop command first.
	var deadline=Time.get_ticks_msec()+273
	while Time.get_ticks_msec()<deadline:await process_frame
	m.free()
	await process_frame
	print("Rites ",tests," checks ",errors," errors GPU ",gpu)
	quit(1 if errors else 0)
