extends SceneTree
## Navigation, input delivery, saving and rendering state. No real save is read
## or written; run with --headless or pass -- --test for a windowed check.
const Main=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
var m
var count=0
var errors=0
func ok(test,label):
	count+=1
	if not test:
		errors+=1
		printerr("FAIL ",label)

func _initialize():test.call_deferred()

func paint():
	m.ui.queue_redraw()
	await process_frame
	await process_frame

func press(id):
	await paint()
	var center=Vector2(-100,-100)
	for pair in m.ui.hits:
		if id==pair[0]:center=pair[1].get_center()
	if center.x<0:
		ok(false,"missing region "+str(id)+" on "+m.screen+" "+m.modal)
		return
	ok(m.ui.hit_at(center)==id,"occlusion "+str(id))
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.pressed=down
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=center
		m._input(e)

func key(k):
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=k
	m._input(e)

func test():
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--test"):
		printerr("use -- --test to isolate saved data")
		quit(1)
		return
	m=Main.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.fade=0
	await paint()
	ok(m.screen=="menu" and not m.sim,"menu")
	for i in 6:
		await press("pick"+str(i))
		await press("demo")
		for k in 75:m._process(1./24.)
		ok(m.world.actor.hero==i and m.world.hero==i and m.left==i,"preview "+str(i))
		if i==1:
			var model=m.world.actor
			ok(model.sleeves.size()==2,"pair of independent fabrics")
			for sleeve in model.sleeves:
				ok(sleeve.joints.size()==77 and sleeve.clock>.0,"active cloth solver")
				for j in [0,15,40,72]:
					var id=sleeve.joints[j]
					var pt=model.rig.get_bone_global_pose(id).origin
					ok(pt.is_finite() and pt.distance_to(model.rig.get_bone_global_rest(id).origin)>.001,"active sleeve")
		if i==0:
			var actor=m.world.actor
			for charge in [0.,.7,1.0]:
				actor.pose(1.2,Vector2(1,0),charge)
				ok(actor.place("bone_34").distance_to(Vector3(.017,.097,.158))<.002,"left heel")
				ok(actor.place("bone_38").distance_to(Vector3(-.023,.098,-.197))<.002,"right heel")
		if i<4:await press("stage+")
	await press("pick0")
	key(KEY_V)
	ok(m.screen=="study" and m.world.hero==0,"motion viewer")
	for i in 6:
		await press("show"+str(i))
		await press("lens"+str(i%4))
		for k in 6:
			m.action("take"+str(k))
			m.world.seek(.761)
			ok(m.world.take==k and m.world.actor.hero==i,"study action")
		await press("take2")
		m.world.seek(m.world.marker+.19)
		var test=m.world.actor.rig.get_bone_global_pose(4)
		var handoff=m.world.effect.orbits[0].transform
		m.world.seek(.409)
		m.world.seek(m.world.marker+.19)
		ok(m.world.actor.rig.get_bone_global_pose(4).is_equal_approx(test),"reversible pose")
		ok(m.world.effect.orbits[0].transform.is_equal_approx(handoff),"reversible prop "+str(i))
	await press("speed0")
	await press("timeline")
	ok(not m.world.playing and is_equal_approx(m.world.time,m.world.duration*.5),"seek")
	var age=m.world.time
	key(KEY_LEFT)
	ok(is_equal_approx(m.world.time,age-D.STEP),"back one frame")
	key(KEY_H)
	ok(m.world.clean,"no timeline")
	key(KEY_H)
	key(KEY_ESCAPE)
	ok(m.screen=="menu" and m.left==5,"viewer chooses fighter")
	await press("pick0")
	key(KEY_H)
	await press("page2")
	ok(m.modal=="help" and m.page==2,"help")
	await press("practice")
	ok(m.mode==3 and m.sim.practice and m.screen=="intro","practice")
	key(KEY_ENTER)
	m._process(1./30.)
	ok(m.sim.tick==2,"fixed clock")
	key(KEY_ESCAPE)
	await press("settings")
	await press("lowfx")
	await press("touch")
	await press("music-")
	await press("fx-")
	ok(m.reduced and not m.world.stage.env.glow_enabled and m.fx==6 and m.music==5,"settings")
	key(KEY_ESCAPE)
	ok(m.modal=="pause","back to pause")
	for i in 35:m._process(.1)
	ok(m.sim.tick==2,"pause freezes simulation")
	await press("resume")
	await paint()
	m._press(1,Vector2(403,640),true)
	m._drag(1,Vector2(508,640),Vector2(105,0))
	m._press(2,Vector2(1456,748),true)
	var x=m.sim.pilots[0].pos.x
	m._process(.083)
	ok(m.sim.pilots[0].pos.x>x and m.sim.pilots[0].charging,"two touches")
	m._press(1,Vector2(405,640),false)
	m._press(2,Vector2(1456,748),false)
	await press("pause")
	await press("settings")
	await press("touch")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	await press("next")
	ok(m.sim.pilots[0].hero==1 and m.screen=="battle","rotate practice fighter")
	await press("prev")
	key(KEY_T)
	ok(m.passive and m.sim.passive,"stationary target")
	m.sim.waves=false
	for i in 3:
		await press("auto"+str(i+1))
		for j in 105:
			if m.sim.pilots[0].casts>i:break
			m._process(.05)
		var me=m.sim.pilots[0]
		ok(me.casts==i+1 and m.auto_tier==0,"automatic tier reached "+str(i))
		for j in 7:m._process(.05)
		ok(me.bosses==(1 if i==2 else 0),"actual tier effects "+str(i))
	ok(m.sim.pilots[1].casts==0 and m.sim.pilots[1].sent==0,"target stays idle")
	await press("pause")
	await press("retry")
	ok(m.screen=="intro" and m.sim.tick==0 and m.holds.is_empty(),"restart clears input")
	key(KEY_ESCAPE)
	await press("menu")
	await press("mode1")
	await press("pick3")
	await press("start")
	ok(m.selecting==1 and not m.sim,"second select")
	await press("pick0")
	await press("start")
	await press("skip")
	ok(not m.bot and m.sim.pilots[0].hero==3 and m.sim.pilots[1].hero==0,"local players")
	Input.action_press("p1_left")
	Input.action_press("p2_down")
	key(KEY_K)
	key(KEY_O)
	m._process(1./30.)
	Input.action_release("p1_left")
	Input.action_release("p2_down")
	var a=m.sim.pilots[0]
	var b=m.sim.pilots[1]
	ok(a.pos.x<400 and b.pos.y>710,"independent movement")
	ok(a.bombs==2 and b.bombs==1,"no K conflict")
	a.hp=1
	m.sim._hurt(a,1,D.FOE)
	for j in 12:m._process(.1)
	ok(m.screen=="result" and m.sim.outcome==1,"local result")
	await press("again")
	ok(m.sim.pilots[0].hp==5 and m.sim.pilots[1].bombs==2,"rematch")
	key(KEY_ESCAPE)
	await press("menu")
	await press("mode2")
	await press("pick1")
	await press("stage+")
	await press("level0")
	await press("start")
	var seen=[]
	for i in 5:
		var current=m.sim.pilots[1].hero
		ok(current!=m.left and current not in seen and m.round_no==i,"unique campaign foe")
		seen.append(current)
		ok(m.live_stage==(m.stage+i)%4,"stage rotation")
		ok(m.sim.formation_start==[0,1,3,5,9][i],"trial formation rotation")
		key(KEY_ENTER)
		m.sim.pilots[0].score=350
		m.sim._hurt(m.sim.pilots[1],99,D.FIEND)
		for j in 10:m._process(.1)
		ok(m.sim.outcome==0 and m.screen=="result" and m.checkpoint==(i+1)%5,"campaign verdict "+str(i))
		ok(m.world.celebration and m.world.actor.hero==m.left,"winner on stage")
		if i==1:
			m._write_profile()
			var text=m.saved.encode_to_text()
			m.progress=[]
			m.checkpoint=0
			m.saved.clear()
			ok(m.saved.parse(text)==OK,"checkpoint roundtrip")
			m._read_profile()
			ok(m.checkpoint==2 and m.progress[5]==700,"trial data reloaded")
			await press("menu")
			await press("pick5")
			await press("load")
			ok(m.left==1 and m.round_no==2 and m.run_score==700,"resume checkpoint")
		elif i<4:await press("again")
	await press("menu")
	ok(m.checkpoint==0 and m.progress.is_empty(),"completed trial resets progress")
	ok(m.clears[1]==0 and m.trial_record==1750,"seal and high score")
	m._write_profile()
	var text=m.saved.encode_to_text()
	m.clears=[-1,-1,-1,-1,-1,-1]
	m.trial_record=0
	m.level=2
	m.saved.clear()
	ok(m.saved.parse(text)==OK,"rank roundtrip")
	m._read_profile()
	ok(m.trial_record==1750 and m.clears[1]==0 and m.level==0,"ranks restored")
	m.saved.set_value("local","progress",[4,99,0,0,1,70])
	m.saved.set_value("local","right",-50)
	m.saved.set_value("local","level",9)
	m._read_profile()
	ok(m.checkpoint==0 and m.right==0 and m.level==2,"reject corrupt campaign, clamp options")
	await press("mode0")
	await press("start")
	for i in 25:m._process(.1)
	ok(m.screen=="battle" and m.bot and m.sim.tick>0,"single player")
	m.sim._finish(2,&"time")
	for i in 13:m._process(.1)
	ok(m.screen=="result" and m.sim.outcome==2,"time tie")
	await press("again")
	key(KEY_ESCAPE)
	await press("menu")
	var old_record=m.record
	await press("watch")
	key(KEY_ENTER)
	for i in 1500:
		if m.screen=="result":break
		m._process(.1)
		if i%37==0:await process_frame
	ok(m.spectator and m.screen=="result" and m.record==old_record,"watch mode does not touch record")
	var outcome=m.sim
	var saved_before=m.saved.encode_to_text()
	var length=outcome.tick
	ok(m.tape.length()==length and m.tape.events.size()>0,"complete recording")
	await press("review")
	ok(m.screen=="review" and m.sim.tick==0,"open replay")
	for i in 5:m._process(.1)
	ok(m.sim.tick>=29 and m.sim.tick<=30,"live replay")
	await press("scrub")
	ok(not m.tape.playing and absi(m.sim.tick-length/2)<2,"scrub to middle")
	var mid=m.sim.tick
	await press("review_prev")
	ok(m.sim.tick==mid-1 and not m.tape.playing,"step back")
	await press("review_next")
	ok(m.sim.tick==mid,"step forward")
	await press("review_rate")
	ok(m.tape.speed==0,"quarter speed")
	await press("review_play")
	m._process(.1)
	ok(m.sim.tick==mid+1,"slow motion")
	m._seek_review(length-1)
	for i in 8:m._process(.1)
	ok(m.sim.tick==length and not m.tape.playing and m.sim.outcome==outcome.outcome,"replay ends")
	key(KEY_R)
	ok(m.sim.tick==0 and m.tape.playing,"replay from beginning")
	await press("review_done")
	ok(m.sim==outcome and m.screen=="result" and m.saved.encode_to_text()==saved_before,"return to verdict")
	key(KEY_R)
	key(KEY_ESCAPE)
	ok(m.sim==outcome and m.screen=="result" and m.record==old_record,"keyboard replay")
	await press("menu")
	ok(not m.spectator and m.guest==null,"end spectator mode")
	m.audio.silence()
	await create_timer(.25).timeout
	m.queue_free()
	await process_frame
	print("Flow: ",count," checks; ",errors," failed")
	quit(2 if errors else 0)
