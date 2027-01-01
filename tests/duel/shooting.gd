extends SceneTree
## Exercise real input events, options, pauses and both halves. With a GPU
## use -- --test --shots to save the marked views in the scratch directory.
const Main=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
var m
var shots=[0,0]
var errors=0
var checks=0

func _initialize():go.call_deferred()

func check(v,note):
	checks+=1
	if not v:
		printerr("FAIL ",note)
		errors+=1

func draw_wait(pic:=""):
	m.ui.queue_redraw()
	await process_frame
	await process_frame
	if not pic.is_empty() and DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--shots"):
		await RenderingServer.frame_post_draw
		var folder=ProjectSettings.globalize_path("res://.rift-work/chain")
		if DirAccess.make_dir_recursive_absolute(folder)!=OK or root.get_texture().get_image().save_png(folder.path_join(pic+".png"))!=OK:
			printerr("FAIL saving screenshot ",pic)
			errors+=1

func hits(id):
	for pair in m.ui.hits:
		if pair[0]==id:return pair[1].get_center()
	return Vector2(-1,-1)

func click(id):
	var at=hits(id)
	check(at.x>0 and m.ui.hit_at(at)==id,"reachable "+id)
	m._press(99,at,true)
	m._press(99,at,false)
	await draw_wait()

func key(code,down=true):
	var e=InputEventKey.new()
	e.device=0
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(code):
	key(code)
	key(code,false)

func track(k,lane,_pos,_info):
	if k==&"shoot":shots[lane]+=1

func advance(n):
	for i in n:m._process(D.STEP)

func begin(mode):
	m.mode=mode
	m._start_match()
	m.action("skip")
	m.sim.cue.connect(track)
	m.fade=.0
	shots=[0,0]

func settings():
	check(m.auto_fire and not m.shot_trails,"default appearance and trigger")
	m.saved.set_value("local","record",1234)
	m._read_profile()
	check(m.auto_fire and not m.shot_trails and m.record==1234,"old profile")
	await click("settings")
	await draw_wait("settings-default")
	await click("auto_fire")
	await click("shot_trails")
	await draw_wait("settings-manual")
	check(not m.auto_fire and m.shot_trails,"independent choices")
	m._write_profile()
	m.auto_fire=true
	m.shot_trails=false
	m._read_profile()
	check(not m.auto_fire and m.shot_trails and m.record==1234,"profile round trip")
	m.ui.keyboard="auto_fire"
	tap(KEY_ENTER)
	check(m.auto_fire and m.shot_trails,"keyboard settings")
	await click("auto_fire")
	await click("back")
	check(m.modal=="" and not m.auto_fire,"menu returns")

func manual_taps():
	begin(1)
	m.sim.waves=false
	tap(KEY_SPACE)
	advance(1)
	check(shots==[1,0],"subframe Space fires once")
	tap(KEY_C)
	advance(40)
	check(shots==[2,0],"retain one tap through shot cooldown")
	key(KEY_Z)
	key(KEY_U)
	advance(9)
	check(shots==[2,0],"wait for release before firing")
	key(KEY_Z,false)
	key(KEY_U,false)
	advance(40)
	check(shots==[3,1],"both players fire on early release")
	key(KEY_SPACE)
	advance(84)
	key(KEY_SPACE,false)
	advance(70)
	check(shots==[3,1] and m.sim.pilots[0].casts==1,"charged release only casts")
	m.action("menu")

func separate():
	begin(1)
	m.sim.waves=false
	advance(31)
	check(shots==[0,0],"manual idle")
	tap(KEY_C)
	advance(1)
	check(shots==[1,0],"tap shorter than a frame")
	tap(KEY_Y)
	advance(1)
	check(shots==[1,1],"2P tap only")
	advance(48)
	check(shots==[1,1],"does not repeat after release")
	key(KEY_C)
	advance(60)
	key(KEY_C,false)
	check(shots==[5,1],"1P hold cadence")
	key(KEY_Y)
	advance(60)
	key(KEY_Y,false)
	check(shots==[5,6],"2P hold cadence")
	await draw_wait("trails-duo")
	key(KEY_C)
	key(KEY_SPACE)
	key(KEY_U)
	key(KEY_Y)
	advance(84)
	check(shots==[5,6] and m.sim.pilots[0].tier==1 and m.sim.pilots[1].tier==1,"charge priority")
	for code in [KEY_C,KEY_SPACE,KEY_U,KEY_Y]:key(code,false)
	advance(34)
	check(shots==[5,6] and m.sim.pilots[0].casts==1 and m.sim.pilots[1].casts==1,"release with no free shot")
	tap(KEY_X)
	tap(KEY_O)
	advance(61)
	check(m.sim.pilots[0].bombs==1 and m.sim.pilots[1].bombs==1 and shots==[5,6],"bomb keys independent")
	tap(KEY_C)
	tap(KEY_ESCAPE)
	var paused=m.sim.tick
	advance(30)
	check(m.sim.tick==paused and not m.pending_shot[0],"paused tap cleared")
	await draw_wait()
	await click("settings")
	await click("auto_fire")
	await click("shot_trails")
	await click("back")
	await click("resume")
	advance(30)
	check(shots[0]>5 and shots[1]>6 and not m.world.shot_trails,"toggled during match")
	var before=shots.duplicate()
	key(KEY_C)
	advance(36)
	check(shots[0]>before[0] and shots[1]>before[1],"C cannot interrupt automatic shots")
	key(KEY_C,false)
	key(KEY_Y)
	before=shots.duplicate()
	advance(36)
	check(shots[1]>before[1] and shots[0]>before[0],"Y cannot interrupt automatic shots")
	key(KEY_Y,false)
	var clone=D.new(0,1,1,m.sim.sim_seed)
	m.tape.seek(clone,32)
	check(clone.pilots[0].fire_timer>0 and clone.pilots[1].fire_timer==0,"replay before setting change")
	m.tape.seek(clone,m.sim.tick)
	for i in 2:
		check(clone.pilots[i].fire_timer==m.sim.pilots[i].fire_timer and clone.pilots[i].casts==1,"replay including changed trigger "+str(i))
	m.action("menu")

func touch_play():
	m.action("auto_fire")
	m.action("touch")
	begin(0)
	m.sim.waves=false
	advance(35)
	check(shots[0]==0 and shots[1]>0,"computer immune to preferences")
	await draw_wait("touch-manual")
	var shoot=hits("shoot")
	var charge=hits("cast")
	check(shoot.x>0 and m.ui.hit_at(shoot)=="shoot" and m.ui.hit_at(charge)=="cast","separate touch targets")
	m._press(0,Vector2(290,640),true)
	m._drag(0,Vector2(332,640),Vector2(42,0))
	m._press(1,shoot,true)
	advance(7)
	check(m.sim.pilots[0].pos.x>400. and shots[0]==1 and not m.sim.pilots[0].charging,"steer and shoot")
	m._press(2,charge,true)
	advance(24)
	check(m.sim.pilots[0].charging and shots[0]==1,"third finger charges")
	m._press(2,charge,false)
	advance(3)
	check(not m.sim.pilots[0].charging and shots[0]==2,"release resumes a held shot")
	m._press(1,Vector2(1500,286),false)
	advance(42)
	check(shots[0]==2 and m.triggers.is_empty() and m.stick==0,"finger up outside target")
	m._press(1,shoot,true)
	m._press(1,shoot,false)
	advance(3)
	check(shots[0]==3,"brief touch")
	m._press(3,charge,true)
	m._press(3,charge,false)
	advance(35)
	check(shots[0]==4,"brief touch on charge fires once")
	m._press(3,shoot,true)
	m.action("pause")
	m.action("resume")
	advance(33)
	check(shots[0]==4 and m.stick<0 and m.triggers.is_empty(),"pause discards held touches")
	m.action("pause")
	m.action("settings")
	m.action("auto_fire")
	m.action("back")
	m.action("resume")
	advance(2)
	await draw_wait()
	check(hits("shoot").x<0 and m.ui.hit_at(shoot)=="" and shots[0]==5,"auto mode removes the third touch target")
	check(hits("cast").x>0 and hits("blast").x>0,"charge and bomb remain available")
	m._press(4,shoot,true)
	advance(55)
	check(shots[0]>5 and not m.sim.pilots[0].charging and m.triggers.is_empty(),"former trigger area leaves autofire alone")
	m._press(4,Vector2.ZERO,false)
	check(m._player(0).fire and m.triggers.is_empty(),"finger lift does not toggle fire")
	m.action("menu")
	m.action("auto_fire")
	m.action("touch")

func display():
	m.action("shot_trails")
	for id in 6:
		m.left=id
		m.right=posmod(id+1,6)
		begin(1)
		m.sim.waves=false
		Input.action_press("p1_shoot")
		Input.action_press("p2_shoot")
		advance(41)
		Input.action_release("p1_shoot")
		Input.action_release("p2_shoot")
		await draw_wait("shot-"+str(id))
		check(m.world.shot_trails and shots[0]>1,"trail mode "+str(id))
		var active=0
		for q in m.sim.pieces:
			if q.kind!=D.SHOT or q.age<=0:continue
			var v=m.world.views.get(q.uid)
			if q.style==R.QIN:
				# The dedicated silk note includes its own wake. Check both
				# the pitch-specific mesh and absence of a generic second tail.
				check(v and v.overtone and v.overtone.visible and not v.trail,"single silk note on live shot")
				check(v.overtone.get_instance_shader_parameter("pluck").y==R.qin_degree(q.start.x),"correct string on live shot")
			else:
				check(v!=null and v.trail!=null and v.trail.visible,"trail on live shot")
			if v and v.tool:check(not v.tool.wake.visible,"one trail for each forge shot")
			active+=1
		check(active>0,"rendered current volley")
		m.action("shot_trails")
		m.world.present(0.)
		for v in m.world.views.values():
			if v.overtone:check(v.overtone.visible and not v.trail,"plain mode preserves silk note")
			if v.trail:
				check(not v.trail.visible,"trail cleared in place")
				if v.tool:check(v.tool.wake.visible,"short glint returns when trails are off")
		if id==0:await draw_wait("shot-plain")
		m.action("shot_trails")
		m.action("menu")
		await process_frame

func served():
	m.left=0
	m.right=1
	begin(1)
	advance(198)
	tap(KEY_C)
	advance(42)
	var p=m.sim.pilots[0]
	check(shots==[1,0] and p.kills==8 and p.score==2300,"one input, entire wave")
	await draw_wait("single-chain")
	m.sim._finish(0,&"time")
	m._complete()
	advance(65)
	await draw_wait("reports")
	m.action("review")
	m._seek_review(240)
	check(m.sim.pilots[0].streak_bonus==800 and m.sim.pilots[0].score==2300,"match review bonus")
	m._seek_review(197)
	check(m.sim.pilots[0].bonus_score==0 and m.sim.pilots[0].streak_depth==0,"seek before shot")
	m._review_done()
	m.action("menu")
	tap(KEY_F2)
	m.action("skip")
	shots=[0,0]
	m.sim.cue.connect(track)
	advance(52)
	check(shots[0]>0 and shots[1]>0 and not m.auto_fire,"spectators unaffected")

func go():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	m=Main.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.fade=0.
	await draw_wait()
	await settings()
	manual_taps()
	await separate()
	await touch_play()
	await display()
	await served()
	m.audio.silence()
	var deadline=Time.get_ticks_msec()+275
	while Time.get_ticks_msec()<deadline:await process_frame
	m.free()
	await process_frame
	print("Shooting ",checks," checks, ",errors," failures")
	quit(0 if errors==0 else 1)
