extends SceneTree
## Render the parasol in the real study, then show two F3 tier-3 drills.
## The second uses a charge held at the new position to leave a shade.
## Run with --fixed-fps 60 --write-movie <path.avi> and -- --test.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
var m
var n=0
var tick=0
var snaps=false
var dir=""
var failures=0
func _initialize():go.call_deferred()
func capture(tag,frames):
	if not snaps or tick in frames:
		await process_frame
		if snaps:
			await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.save_jpg(dir+"/"+tag+("%03d"%tick)+".jpg",.985)
	n+=1

func cue(kind,lane,_point,_info):
	if lane==0 and kind in [&"unfurl",&"cast",&"soul_fade"]:print(n," [",tick,"] ",kind)

func go():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):quit(2);return
	snaps=args.has("--snaps")
	if snaps:
		dir=args[args.find("--out")+1]
		DirAccess.make_dir_recursive_absolute(dir)
	seed(83029)
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	m.ui.cursor=Vector2(-900,-900)
	m.auto_fire=false
	m.touch_ui=false
	m.left=R.BRIDE
	m.right=R.QIN
	m.stage=1
	m.mode=0
	m.menu()
	m.action("study")
	m.fade=.0
	m.ui.visible=false
	var s=m.world
	s.clean=true
	s.zoom=.915
	s.select(0)
	s.point(s.RELIC)
	for i in 270:
		tick=i
		if i==123:
			s.zoom=1.019
			s.point(0)
		if i<123:s.orbit_offset=-.373+.451*smoothstep(.0,132.,i)
		m._process(D.STEP)
		await capture("awake",[6,58,108,125,148,190,251])
	s.zoom=.87
	s.point(s.RELIC)
	m.action("take2")
	for i in 360:
		tick=i
		s.orbit_offset=-.53+.997*smoothstep(.0,350.,i)
		m._process(D.STEP)
		await capture("lantern",[16,71,96,103,130,156,197,257,288,307,343])
	print("Duels begin at ",n)
	m.ui.visible=true
	m._key(KEY_F3)
	for rehearsal in 2:
		seed(201881)
		m._key(KEY_3)
		m.fade=.0
		m.world.local_clock=0.
		m.sim.cue.connect(cue)
		m.stick=99
		var kept=0
		var overlap=0
		for i in 600:
			tick=i
			if rehearsal and i==312:m.holds[-1]=true
			elif rehearsal and i==396:m.holds.clear()
			m.stick_vec=Vector2.ZERO
			if i>=276 and i<306:m.stick_vec=Vector2.RIGHT
			if i>=434 and i<448:m.stick_vec=Vector2.UP
			if i>=481 and i<506:m.stick_vec=Vector2.LEFT
			m._process(D.STEP)
			var guards=0
			for q in m.sim.pieces:
				if q.kind==D.FAN and q.side==0 and q.step==1:
					guards+=1
					if q.variant==3:kept+=1
			if guards>1:overlap+=1
			await capture("double" if rehearsal else "single",[152,221,259,275,314,368,417,468,516,548,580])
		print("Trial ",rehearsal," kept ",kept," shared ",overlap," casts ",m.sim.pilots[0].casts)
		if kept!=300 or overlap!=120*rehearsal or m.sim.pilots[0].casts!=1+rehearsal:failures+=1
	m.audio.silence()
	for k in (21 if snaps else 6):await process_frame
	m.free()
	for k in 3:await process_frame
	print("Rites ",n," frames. Errors ",failures)
	quit(0 if n==1830 and failures==0 else 1)
