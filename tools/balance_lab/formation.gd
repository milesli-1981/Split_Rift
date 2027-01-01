extends SceneTree

# One isolated lane. Use the game's own scheduling and flight rather than
# approximating movement functions separately in JavaScript.
const Duel = preload("res://rift/game/duel.gd")
const STRIDE = 3

func _initialize():
	var opts = JSON.parse_string(FileAccess.get_file_as_string("res://setup.json"))
	var sim = Duel.new(int(opts.left), int(opts.right), int(opts.level), int(opts.seed))
	sim.next_wave = 0
	sim._schedule()
	var formation = Duel.WAVES[sim.formation_start]
	var foes = sim.pieces.filter(func(q): return q.kind == Duel.FOE and q.side == 0)
	var result = {"tracks": [], "duration": 1, "stride": STRIDE}
	var n = 0
	for group in formation.size():
		for i in formation[group][2]:
			var q = foes[n]
			n += 1
			var tick = 0
			var track = {"points": [], "group": group, "hp": q.hp, "armor": q.armor, "radius": q.radius}
			while q.age < q.life:
				q.age += Duel.STEP
				tick += 1
				if q.age < 0.0:
					continue
				if q.age > q.life:
					break
				sim._fly(q)
				if q.pos.y > 985 or q.pos.y < -365 or q.pos.x < -145 or q.pos.x > 945:
					break
				if not track.has("start"):
					track.start = tick
				if (tick-track.start) % STRIDE == 0:
					track.points.append([roundi(q.pos.x), roundi(q.pos.y)])
			track.end = tick
			result.duration = maxi(result.duration, tick)
			result.tracks.append(track)
	print("RIFT_PATHS " + JSON.stringify(result))
	quit()
