extends SceneTree
## Local-only browser test partner. Simulates actions on the PC, never sends
## mobile input. The browser drives P2 through the production HTTP + WS paths.
const Main = preload("res://rift/Rift.tscn")
var m
var age := 0.
var seen := false
var pause_time := 0.
var ready_time := 0.
var capture := false
var stopping := false
var took := {}
var first_aspect := -1
var second_aspect := false

func _initialize():
	start.call_deferred()

func snap(label):
	if not capture or took.has(label):return
	took[label] = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.rift-work/lan-pc-" + label + ".png")

func start():
	var args := OS.get_cmdline_user_args()
	if not args.has("--lan-local") or not args.has("--test"):
		quit(2)
		return
	capture = args.has("--capture") and DisplayServer.get_name() != "headless"
	Engine.max_fps = 80
	m = Main.instantiate()
	root.add_child(m)
	m.fade = 0
	m.action("mode0")
	if capture:
		await process_frame
		await snap("menu")
	m._key(KEY_F6)
	if not m.direct or not m.direct.url:
		printerr("Could not start loopback")
		quit(2)
		return
	await process_frame
	await snap("room")
	print("LOCAL_TEST ", m.direct.url, "#", m.direct.room.pin)
	# A Windows release build buffers its log until exit. Only this local
	# test script can write an ephemeral invitation for its browser driver.
	for arg in args:
		if arg.begins_with("--ticket="):
			var ticket := FileAccess.open(arg.trim_prefix("--ticket="), FileAccess.WRITE)
			ticket.store_line("LOCAL_TEST " + m.direct.url + "#" + m.direct.room.pin)
			ticket.close()
	process_frame.connect(run)

func run():
	if stopping: return
	var dt: float = m.get_process_delta_time()
	age += dt
	if age > 170. or (seen and not m.direct):
		shutdown()
		return
	if m.direct.available():
		seen = true
	if m.screen == "menu" and m.direct.ready and m.direct.available():
		snap("ready")
		ready_time += dt
		if ready_time > .65:
			m._key(KEY_ENTER)
	elif m.modal == "pause" and m.direct.available():
		pause_time += dt
		if pause_time > 1.3:
			m._key(KEY_ENTER)
			pause_time = 0.
	elif m.screen == "battle" and m.sim.tick > 132:
		snap("play")
		# Exercise two host clocks across a pause and a real socket rejoin.
		if m.sim.pilots[1].bombs_cast>0:
			if first_aspect<0:
				m.sim.summon(m.sim.pilots[0])
				first_aspect=m.sim.tick
			elif not second_aspect and m.sim.tick>=first_aspect+36:
				m.sim.summon(m.sim.pilots[1])
				second_aspect=true
	elif m.screen == "result" and not m.direct.room.online:
		shutdown()

func shutdown():
	stopping = true
	if m.tape:
		print("Browser duel ticks ", m.tape.length(), " / casts ", m.sim.pilots[1].casts,
			" / bombs ", m.sim.pilots[1].bombs_cast, " / winner ", m.sim.outcome)
	m._close_game()
