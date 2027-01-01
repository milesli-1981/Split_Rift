extends RefCounted

static func sample(sim):
	var row = {"tick": sim.tick, "winner": sim.outcome, "pilots": [], "wave": sim.wave}
	for p in sim.pilots:
		row.pilots.append({
			"hero": p.hero, "hp": p.hp, "energy": p.energy, "score": p.score,
			"kills": p.kills, "casts": p.casts, "returns": p.returns,
			"conversions": p.conversions, "chain": p.best, "cascade": p.best_cascade, "depth": p.best_depth,
			"bonus": p.bonus_score, "bombs": p.bombs_cast, "sent": p.sent,
		})
	return row
