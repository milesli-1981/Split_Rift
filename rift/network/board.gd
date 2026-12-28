extends RefCounted
## Read-only view of lane two. All coordinates and hazard paths come from Duel.
const D = preload("res://rift/game/duel.gd")

static func _pilot(p: D.Pilot) -> Dictionary:
	return {
		"id":p.hero, "x":roundi(p.pos.x), "y":roundi(p.pos.y), "hp":maxi(0, p.hp),
		"score":p.score, "kills":p.kills, "chain":p.chain, "best":p.best,
		"bombs":p.bombs, "guard":roundi(1000 * maxf(0, D.BOMB_TIME - p.blast_age)),
		"energy":p.energy, "max":p.limit(), "charge":roundi(p.meter() * 100),
		"tier":p.tier, "cast":p.cast_age < .31, "cool":ceili(p.cooldown * 10),
		"stun":p.stun > 0, "immune":p.immune > 0, "hurt":p.hurt > .3,
		"sent":p.sent, "returns":p.returns, "casts":p.casts
	}

static func _detail(q: D.Piece) -> Array:
	var data := []
	if q.kind == D.FOE:
		data = [q.variant, q.armor, q.hp]
	elif q.kind in [D.ORB, D.RETURN]:
		var direction: Vector2 = q.heading(1.0 - q.transit / q.flight) if q.transit > 0 else q.velocity
		data = [q.rally, q.owner, roundi(rad_to_deg(direction.angle()))]
	elif q.kind == D.BOSS:
		data = [q.hp, q.max_hp, q.style]
		for shot in q.salvo:
			var tip: Vector2 = shot[0] + shot[1] * .48
			data.append([roundi(shot[0].x), roundi(shot[0].y), roundi(tip.x), roundi(tip.y)])
	elif q.kind == D.FAN:
		for tip in q.salvo:
			data.append([roundi(tip.x), roundi(tip.y)])
	elif q.kind == D.EXTRA:
		data = [q.style, roundi(rad_to_deg(q.velocity.angle()))]
		if q.step > 0 and q.age < .4 and q.transit <= 0:
			for i in 6:
				var mark := D.extra_path(q, i * .11)
				data.append([roundi(mark.x), roundi(mark.y)])
	elif q.kind in [D.BOLT, D.FOX, D.ARROW, D.SHOT]:
		data = [roundi(rad_to_deg(q.velocity.angle()))]
	return data

static func snapshot(game: D, with_pieces: bool) -> Dictionary:
	var pieces := []
	if with_pieces:
		for q in game.pieces:
			if q.dead or q.age < 0:
				continue
			var flame := q.kind in [D.ORB, D.RETURN]
			if q.side == 0:
				# A departing projectile remains in the phone lane during the crossing.
				if q.transit > 0 and q.pos.x >= D.WIDTH:
					pieces.append([q.uid, "sent", roundi(q.pos.x - D.WIDTH), roundi(q.pos.y), roundi(q.radius), 0, _detail(q) if flame else []])
				continue
			# Show fire at its real position throughout the crossing. Other
			# threats still telegraph their landing point.
			var point: Vector2 = q.target if q.transit > 0 and not flame else q.pos
			# uid, kind, x, y, radius, remaining flight %, kind-specific detail.
			var warning := ceili(100.0 * q.transit / q.flight) if q.transit > 0 else 0
			pieces.append([q.uid, q.kind, roundi(point.x), roundi(point.y), roundi(q.radius), warning, _detail(q)])
	var pilot = game.pilots[1]
	var me := _pilot(pilot)
	if pilot.hero == D.R.SWORD and (pilot.charging or pilot.cast_level > 0):
		# The bar can stay full while the blades continue to orbit. Keep
		# the phase on host time, including across a pause or reconnect.
		var held := pilot.held_time(game.tick) / float(D.R.CHARGE[D.R.SWORD])
		var align := .0 if pilot.charging else smoothstep(.0,D.R.RELEASE[D.R.SWORD],pilot.cast_age)
		me["blades"] = [roundi(held * 1000.),roundi(align * 100.)]
	return {"tick":game.tick, "seconds":maxi(0, ceili(D.LIMIT - game.time)),
		"me":me, "foe":_pilot(game.pilots[0]), "pieces":pieces,
		"winner":game.outcome, "end":game.ended_by}
