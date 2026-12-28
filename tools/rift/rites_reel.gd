extends SceneTree
## Exercise the gameplay key handler and the game's own mixer. Render at 60 fps with
## --write-movie and -- --test. --short runs just the rune master's practice.
## --live records F2. --thunder records a complete standard spectator match.
## --peak records all seven sword volleys and the peak's departure in F3.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const ARENAS=[0,1,2,2,3,0]
var m
var frame_no=0
var casts=[]

func _initialize():go.call_deferred()

func cue(kind,side,_pt,detail):
	if kind==&"cast" and side==0:casts.append([detail.hero,detail.level])
	if kind in [&"cast",&"unfurl",&"summon",&"thunder",&"volley",&"aim",&"bomb",&"sweep"]:
		print("Frame ",frame_no," ",kind," ",side," ",detail)

func go():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):
		quit(2)
		return
	m=Game.instantiate()
	root.add_child(m)
	m.set_process_input(false)
	m.set_process(false)
	m.ui.cursor=Vector2(-220,-80)
	if args.has("--silent-score"):
		m.music=0
		m._apply_options()
	await process_frame
	var heroes=[R.SEAL,R.SWORD,R.BRIDE,R.BEAST,R.FORGE,R.QIN]
	if args.has("--short"):heroes=[R.SEAL]
	if args.has("--live") or args.has("--thunder"):
		heroes=[]
		if args.has("--thunder"):
			m._key(KEY_3)
			m.right=R.BRIDE
			m.stage=1
			m.level=1
			m.replay_ticket=11
			m._key(KEY_G)
			m.sim.extra_release.connect(func(lane,hero):
				if hero==R.SEAL:print("Frame ",frame_no," falling seal ",lane))
		else:
			m._key(KEY_1)
			for f in 198:
				if f==42:m._key(KEY_SPACE)
				m._process(D.STEP)
				await process_frame
				frame_no+=1
			m._key(KEY_F2)
		m.sim.cue.connect(cue)
		print("Showcase at frame ",frame_no)
		while m.screen!="result" and frame_no<4370:
			m._process(D.STEP)
			await process_frame
			frame_no+=1
		if m.screen!="result":
			quit(1)
			return
		print("Outcome ",m.sim.outcome," at tick ",m.sim.tick," frame ",frame_no)
		# Ticket 11 shows all three tiers, both bombs and repeated parries.
		var expected=[[R.SEAL,1],[R.SEAL,1],[R.SEAL,3],[R.SEAL,2],[R.SEAL,1],[R.SEAL,3],[R.SEAL,3]]
		if args.has("--thunder") and (casts!=expected or m.sim.tick!=3320 or m.sim.outcome!=1):
			push_error("Thunder showcase has changed. Recheck all three tiers and the final tick.")
			quit(5)
			return
		for f in 150:
			m._process(D.STEP)
			await process_frame
			frame_no+=1
	if args.has("--hero"):heroes=[int(args[args.find("--hero")+1])]
	if args.has("--peak"):heroes=[R.SWORD]
	for role in heroes:
		# Exit the previous F3 preview before selecting a new roster. Returning to
		# the lobby restores the lineup and stage saved by the previous preview.
		m.menu()
		var stage=1 if args.has("--peak") else ARENAS[role]
		m.stage=stage
		m.right=R.SWORD if role==R.BRIDE else R.BRIDE
		m._key(KEY_1+role)
		m._key(KEY_F3)
		m._key(KEY_3)
		if not m.showing_ultimate or m.sim.pilots[0].hero!=role or m.live_stage!=stage:
			push_error("Unexpected F3 lineup or stage for hero %s"%role)
			quit(3)
			return
		m.sim.cue.connect(cue)
		casts.clear()
		print("Take ",role," at ",frame_no)
		for frame in 921 if args.has("--peak") else 513:
			m._process(D.STEP)
			await process_frame
			frame_no+=1
		if casts!=[[role,3]]:
			push_error("Expected one tier 3 cast for hero %s, got %s"%[role,casts])
			quit(4)
			return
	print("Complete ",frame_no)
	m.audio.silence()
	if DisplayServer.get_name()=="headless":
		# The dummy audio driver runs independently during dry runs.
		var deadline=Time.get_ticks_msec()+273
		while Time.get_ticks_msec()<deadline:await process_frame
	# Give MovieWriter two silent frames for a clean end trim.
	await process_frame
	await process_frame
	m.free()
	await process_frame
	quit()
