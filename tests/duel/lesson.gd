extends SceneTree
## Clear the lesson for the full roster by controlling the same pilot inputs.
## Miss a target, wait for its replacement and ensure reset is non-destructive.
const Game=preload("res://rift/Rift.tscn")
const R=preload("res://rift/game/roster.gd")
var errors=0
var m
var photo=false
func check(test,label):
	if test:return
	printerr("FAIL ",label)
	errors+=1

func _initialize():go.call_deferred()
func picture(name):
	m.ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.rift-work/"+name+".png")

func go():
	if not DisplayServer.get_name()=="headless" and not OS.get_cmdline_user_args().has("--test"):
		printerr("Use -- --test to avoid reading a real save")
		quit(2)
		return
	photo=OS.get_cmdline_user_args().has("--shots")
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.auto_fire=not OS.get_cmdline_user_args().has("--manual")
	m.mode=2
	for hero in 6:
		m.action("pick"+str(hero))
		m._key(KEY_F1)
		m.action("skip")
		m.fade=.0
		check(m.sim.practice and m.lesson and m.sim.passive,"lesson session")
		var guide=m.lesson
		m._key(KEY_R)
		m._write_profile()
		check(m.saved.get_value("local","mode")==2,"keeps previous menu")
		var seen=[]
		var shot=[]
		for tick in 2400:
			if guide.finished():break
			var p=m.sim.pilots[0]
			var idx=guide.current
			if not idx in seen:seen.append(idx)
			for key in ["p1_left","p1_right","p1_up","p1_down"]:Input.action_release(key)
			m.holds.clear()
			Input.action_release("p1_shoot")
			if guide.wait<0 and guide.elapsed>.48:
				if idx in [0,1,2]:
					var dest=guide.point if idx==0 else Vector2(guide.point.x,672)
					if idx==2 and guide.passes<=1:dest.x=400
					var v=dest-p.pos
					if absf(v.x)>9:Input.action_press("p1_right" if v.x>0 else "p1_left")
					if absf(v.y)>9:Input.action_press("p1_down" if v.y>0 else "p1_up")
					if not m.auto_fire and idx in [1,2] and absf(v.x)<14:Input.action_press("p1_shoot")
				elif idx in [3,5] and p.tier<(1 if idx==3 else 3):m.holds[0]=true
				elif idx==4 and guide.elapsed>1.35:m._key(KEY_X)
			m._process(1./60.)
			if photo and hero==0 and idx not in shot and guide.elapsed>[.26,.65,1.39,.72,1.14,3.43][idx]:
				shot.append(idx)
				await picture("lesson"+str(idx))
		for key in ["p1_left","p1_right","p1_up","p1_down"]:Input.action_release(key)
		Input.action_release("p1_shoot")
		print("Hero ",hero," steps ",seen," ticks ",m.sim.tick," pass ",guide.finished()," auto ",m.auto_fire)
		check(guide.finished() and seen.size()==6,"all lessons "+str(hero))
		if photo and hero==0:await picture("lesson6")
		check(m.sim.pilots[0].bosses==1,"summon at completion")
		if hero==5:
			m._key(KEY_ENTER)
			check(m.mode==0 and not m.sim.practice and not m.lesson,"graduate to duel")
		m.action("menu")
		check(m.mode==(0 if hero==5 else 2) and not m.lesson and m.record==0,"return without records")
		await process_frame
	m.audio.silence()
	await create_timer(.25).timeout
	m.queue_free()
	await process_frame
	print("Lesson errors ",errors)
	quit(2 if errors else 0)
