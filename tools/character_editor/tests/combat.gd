extends SceneTree

const D = preload("res://rift/game/duel.gd")
const R = D.R
const IDLE = [{"fire":false}, {"fire":false}]

func _initialize():
	# A sword character with a bride charge and a forge manifestation.
	# Two real arrivals should call mirrors, with the host's energy intact.
	var rite = D.new(R.SWORD, R.SEAL)
	rite.waves = false
	var mod = rite.pilots[0]
	assert(mod.aspect_role() == R.BRIDE and R.ASPECT_GOALS[mod.aspect_role()] == 2)
	for i in 2:
		var target = rite.make(0, D.FOE, Vector2(400, 330))
		target.scale_hp(1)
		mod.soul_ready = 0
		rite._hit(target, 5, mod, 0)
		assert(mod.soul_arrival > rite.tick)
		var spirit = mod.energy
		for step in range(mod.soul_arrival - rite.tick): rite.advance(IDLE)
		assert(mod.energy == spirit and mod.aspect_points == 1-i)
	assert(mod.passive_summons == 1 and rite.manifestation(0).style == R.FORGE)
	assert(rite.summon(rite.pilots[1]) and rite.manifestation(1).style == R.SEAL)
	var mode = OS.get_cmdline_user_args()[0]
	var sim = D.new(R.SWORD, R.SEAL)
	sim.waves = false
	var p = sim.pilots[0]
	var foe = sim.pilots[1]
	assert(R.NAMES[p.hero] == "风\"无\\痕" and R.COLORS[p.hero] == Color("aabbcc"))
	assert(R.SKILLS[p.hero] == "千灯" and R.BOMBS[p.hero] == "雪")
	assert(p.hp == 9 and p.energy == 27 and p.bombs == 3)
	assert(foe.hp == 5 and foe.mod_charge() == R.SEAL and foe.mod_bomb() == R.SEAL)
	assert(foe.mod_guard() == D.BOMB_TIME and foe.mod_power() == D.BOMB_POWER)
	p.fire_timer = 0.
	sim.advance([{"fire":true}, {"fire":false}])
	var shot = sim.pieces[0]
	assert(shot.kind == D.SHOT and shot.style == R.FORGE and D.Piece.basic_power(shot.style) == 5)
	sim.pieces.clear()
	sim.cast(p, 2)
	assert(sim.pieces[0].kind == D.FAN and sim.pieces[0].damage == 7)
	assert(sim.pieces[1].kind == D.EXTRA and sim.pieces[1].style == R.QIN)
	assert(sim.pieces[2].kind == D.ORB and sim.pieces.size() == 5)
	sim.pieces.clear()
	sim.cast(p, 3)
	assert(sim.pieces[1].kind == D.BOSS and sim.pieces[1].style == R.FORGE)
	assert(sim.pieces[2].kind == D.MIRROR)
	sim.pieces.clear()
	var enemy = sim.make(0, D.FOE, Vector2(320, 200))
	enemy.scale_hp(20)
	sim.advance([{"bomb":true}, {"fire":false}])
	assert(p.mod_bomb() == R.BEAST and is_equal_approx(p.immune, 2.5))
	for frame in D.CONTACT[R.BEAST]-1:
		sim.advance(IDLE)
	assert(enemy.hp == 20)
	sim.advance(IDLE)
	assert(enemy.hp == 10)
	sim.pieces.clear()
	sim.practice = mode == "practice"
	sim._hurt(foe, 1, D.FOE)
	assert(foe.hp == (5 if mode == "survival" else 4))
	p.score = 0
	foe.score = 1000
	sim.tick = 599
	sim.advance(IDLE)
	if sim.practice:
		assert(sim.outcome == -1 and p.hp == 9 and p.energy == 30 and p.bombs == 2)
	else:
		assert(sim.outcome == (1 if mode == "challenge" else 0))
	print("CHARACTER_OK ", mode)
	quit()
