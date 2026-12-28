extends SceneTree
## Run from the exported binary too, with --script <absolute path> -- --test.
## Verify the two normal exit paths. An engine-imposed --quit-after terminates
## the game without giving pending audio buffers their usual drain time.
const Main=preload("res://rift/Rift.tscn")
const R=preload("res://rift/game/roster.gd")
func _initialize():go.call_deferred()
func go():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):
		printerr("Use -- --test")
		quit(2)
		return
	if args.has("--ultimate"):
		await exit_ultimate(args)
		return
	if args.has("--lan") and args.has("--lan-local"):
		var err=change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		if err!=OK:
			quit(2)
			return
		await scene_changed
		await create_timer(.55).timeout
		var game=current_scene
		if game.modal!="lan" or not game.direct or not game.direct.url.begins_with("http://127.0.0.1:"):
			printerr("Missing room on launch")
			quit(2)
			return
		game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		if game.direct!=null or not game.quitting:
			quit(3)
		else:print("Room closed on window exit")
		return
	var m=Main.instantiate()
	root.add_child(m)
	m.set_process(false)
	if args.has("--wm"):
		m.action("mode0")
		m.replay_ticket=3
		m.action("watch")
		for i in 2050:
			m._process(1./30.)
			if m.screen=="result":break
			if i%40==0:await process_frame
		# Ticket 3, standard difficulty. The first peak speeds up swords on tick 847.
		if not (m.screen=="result" and m.sim.outcome==1 and m.sim.tick==3789 and m.sim.pilots[1].hp==1):
			printerr("Unexpected watch result ",m.screen," ",m.sim.tick," ",m.sim.outcome," right hp ",m.sim.pilots[1].hp)
			quit(1)
			return
		print("Complete spectator match, winner ",m.sim.outcome,", ticks ",m.sim.tick)
		m.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	else:
		m._key(KEY_V)
		for i in 6:
			m.action("show"+str(i))
			m.world.seek(m.world.marker+.03)
			await process_frame
		m._key(KEY_ESCAPE)
		m._key(KEY_ESCAPE)
		if m.modal!="quit":
			printerr("Missing exit prompt")
			quit(2)
			return
		print("Full roster loaded. Exiting via confirmation.")
		m.action("confirm")
	if not m.quitting:quit(3)

# Test with a rendered window and --max-fps 60. The actual main scene runs
# while the audio thread advances in real time. No custom playback calls.
func exit_ultimate(args:PackedStringArray):
	var scene=ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(scene)!=OK:
		quit(1)
		return
	await scene_changed
	var m=current_scene
	if not m.showing_ultimate or m.sim==null:
		quit(2)
		return
	var after=args.has("--after")
	var target=2.6 if after else .62
	for frame in 680:
		if m.sim.pilots[0].bombs_cast==1 and m.sim.pilots[0].blast_age>=target:break
		await process_frame
	var p=m.sim.pilots[0]
	var playing=m.audio.lines[1].playing
	print("Ultimate age ",p.blast_age," cleared ",p.cleared," speaking ",playing)
	# The sword's spoken line is routed separately from the bride's
	# knocks, clasp and musical accent. Exercise both normal shutdowns.
	var expect_line=m.left==R.SWORD and not after
	if p.bombs_cast!=1 or p.blast_age<target or after!=(p.cleared>0) or playing!=expect_line:
		quit(4)
		return
	if args.has("--menu"):
		m._key(KEY_ESCAPE)
		await process_frame
		m._key(KEY_ESCAPE)
		if m.modal!="quit":
			quit(5)
			return
		m.action("confirm")
	else:
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	if not m.quitting or not m.audio.silent:
		quit(6)
		return
	print("Normal shutdown accepted")
