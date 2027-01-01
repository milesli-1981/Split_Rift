extends SceneTree

const D = preload("res://rift/game/duel.gd")
const R = preload("res://rift/game/roster.gd")

func expect(condition, message):
	if not condition:
		push_error(message)

func _initialize():
	var sim = D.new(R.SWORD, R.BRIDE, 1, 402)
	var a = sim.pilots[0]
	var b = sim.pilots[1]
	expect(a.hp == 12 and b.hp == 4, "separate starting HP")
	expect(a.bombs == 1 and a.energy == 17, "shared starting stocks")
	expect(R.SPEED[0] == 700 and is_equal_approx(R.FIRE[1], 0.17), "roster")
	expect(D.Piece.basic_power(0) == 7 and D.Piece.basic_power(1) == 1, "basic power")
	expect(D.base_shot_speed(1) == 930 and D.base_shot_speed(4) == 800, "independent shots")
	expect(D.blast_damage(3) == 7 and D.blast_bonus(3) == 150, "blast formula")
	sim.advance([{}, {}])
	var foes = sim.pieces.filter(func(q): return q.kind == D.FOE and q.side == 0)
	expect(foes.size() == 6, "wave count")
	expect(foes[0].hp == 9 and foes[1].hp == 7, "enemy stats")
	expect(foes[2].armor and not foes[1].armor, "one-based armor slot")
	expect(foes[0].start.x == 444 and foes[1].velocity.y == 278, "wave flight")
	var shots = sim.pieces.filter(func(q): return q.kind == D.SHOT)
	expect(shots[0].radius == 19 and shots[1].velocity.y == -930, "real projectiles")
	sim.cast(a, 1)
	expect(sim.pieces.back().damage == 11, "cast damage")
	sim.summon(b)
	expect(sim.pieces.back().hp == 0 and D.R.ASPECT_GOALS[b.hero] == 8, "timed boss and passive goal")
	var ball = sim.send(a, D.ORB, a.pos)
	expect(ball.hp == 8 and is_equal_approx(ball.flight, 0.9), "ember stats")
	var hitter = b
	for i in 3:
		ball.transit = 0
		sim._hit(ball, 8, hitter, 0)
		ball = sim.pieces.back()
		expect(ball.kind == D.RETURN and ball.rally == i+1, "return count")
		hitter = a if hitter == b else b
	ball.transit = 0
	sim._hit(ball, 8, hitter, 0)
	expect(hitter.conversions == 1 and hitter.hero == R.SWORD, "third-return break belongs to last hitter")
	expect(sim.pieces.back().kind == D.EXTRA and sim.pieces.back().style == R.SWORD, "signature")
	print("LAB_PROBE_COMPLETE")
	quit()
