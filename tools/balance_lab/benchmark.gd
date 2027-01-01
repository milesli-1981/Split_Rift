extends SceneTree

const Duel = preload("res://rift/game/duel.gd")
const Bot = preload("res://rift/game/opponent.gd")
const Snapshot = preload("res://snapshot.gd")

func _initialize():
	var setup = JSON.parse_string(FileAccess.get_file_as_string("res://setup.json"))
	var key = int(setup.seed)
	var level = int(setup.level)
	var sim = Duel.new(int(setup.left), int(setup.right), level, key)
	var left = Bot.new(key + 114, level)
	var right = Bot.new(key + 115, level)
	var samples = [[0, 0, 0]]
	for tick in int(setup.seconds) * 60:
		sim.advance([left.command(sim, sim.pilots[0]), right.command(sim, sim.pilots[1])])
		if sim.tick % 60 == 0 or sim.outcome >= 0:
			samples.append([sim.tick, sim.pilots[0].score, sim.pilots[1].score])
		if sim.outcome >= 0:
			break
	var result = Snapshot.sample(sim)
	result.samples = samples
	print("RIFT_BENCH " + JSON.stringify(result))
	quit()
