extends SceneTree

const Snapshot = preload("res://snapshot.gd")

func _initialize():
	begin.call_deferred()

func begin():
	var setup = JSON.parse_string(FileAccess.get_file_as_string("res://setup.json"))
	var game = load("res://rift/Rift.tscn").instantiate()
	root.add_child(game)
	if not game.quiet_test:
		push_error("试玩存档未隔离")
		quit(1)
		return
	game.left = int(setup.left)
	game.right = int(setup.right)
	game.level = int(setup.level)
	game.stage = int(setup.stage)
	game.mode = 1 if int(setup.mode) == 2 else 0
	game.spectator = int(setup.mode) == 1
	game.replay_ticket = -1
	game.auto_fire = bool(setup.auto)
	game._start_match()
	game.action("skip")
	root.title = "裂隙斗法 · 数值试玩  /  随机种子 %d" % int(setup.seed)
	var due = 0
	while is_instance_valid(game) and not game.quitting:
		var now = Time.get_ticks_msec()
		if now >= due:
			due = now + 250
			if FileAccess.file_exists("res://stop.flag"):
				game._close_game()
				break
			var state = Snapshot.sample(game.sim) if game.sim else {}
			state.screen = game.screen
			state.paused = not game.modal.is_empty()
			state.seed = int(setup.seed)
			state.stage = game.live_stage
			var log_file = FileAccess.open("res://live.json", FileAccess.WRITE)
			if log_file:
				log_file.store_string(JSON.stringify(state))
				log_file.close()
		await process_frame
