extends SceneTree

const Snapshot = preload("res://snapshot.gd")
const MODES = {"duel":"对局", "challenge":"限时竞分", "survival":"生存", "practice":"演武"}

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
	if FileAccess.file_exists("res://.character_portrait.png"):
		var icon=Image.new()
		if icon.load_png_from_buffer(FileAccess.get_file_as_bytes("res://.character_portrait.png"))==OK:
			preload("res://rift/ui/ink.gd").PORTRAITS[game.left]=ImageTexture.create_from_image(icon)
	game.right = int(setup.right)
	game.level = int(setup.level)
	game.stage = int(setup.stage)
	game.mode = 3 if setup.mode == "practice" else 0
	game.passive = game.mode == 3
	game.spectator = false
	game.replay_ticket = -1
	game.auto_fire = bool(setup.auto)
	var tier = int(setup.tier)
	if game.mode == 3 and tier > 0:
		game.showing_ultimate = true
		game._start_match(tier if tier < 4 else 0, tier < 4)
		game.screen = "battle"
	else:
		game._start_match()
		game.action("skip")
	root.title = "裂隙斗法 · %s  /  %s · %s  /  普攻 %s" % [
		MODES[setup.mode], setup.title, setup.name, setup.names.normal]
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
			state.mode = setup.mode
			state.tier = tier
			state.name = setup.name
			state.skills = setup.skills
			if game.sim:
				var p = game.sim.pilots[0]
				state.bombs_left = p.bombs
				var counts=game.sim.get("mod_counts")
				if counts is Dictionary:state.triggers=counts
				state.slots = [p.mod_normal(), p.mod_charge(), p.mod_extra(), p.mod_boss(), p.mod_bomb()]
			var log_file = FileAccess.open("res://live.json", FileAccess.WRITE)
			if log_file:
				log_file.store_string(JSON.stringify(state))
				log_file.close()
		await process_frame
