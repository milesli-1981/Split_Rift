extends SceneTree
## Exercise every hero's volleys, warnings and charge on both sides without
## touching any rendering nodes. Assert that publishing is read-only.
const D = preload("res://rift/game/duel.gd")
const R = preload("res://rift/game/roster.gd")
const Board = preload("res://rift/network/board.gd")
var count := 0
var errors := 0
var peak_bytes := 0
var all := {}

func check(ok: bool, msg: String):
	count += 1
	if not ok:
		errors += 1
		if errors <= 8:printerr("FAIL ", msg)

func _initialize():
	var weapons := [D.SWORD, D.FAN, D.STAMP, D.FOX, D.WHEEL, D.SOUND]
	for hero in R.NAMES.size():
		var sim := D.new(hero,hero,1,771 + hero)
		sim.practice = true
		sim.waves = false
		var p = sim.pilots[1]
		var enemy = sim.pilots[0]
		sim.cast(p, 2)
		sim.cast(enemy, 3)
		sim.send(enemy, D.ORB, enemy.pos)
		var fire = D.Piece.new(0,0,D.RETURN,enemy.pos)
		fire.rally = 2
		sim.send(enemy, D.RETURN, enemy.pos, 0, fire)
		sim.make(1,D.COIN,Vector2(252,225))
		sim.make(1,D.MOON,Vector2(214,120))
		sim.make(1,D.FIEND,Vector2(704,28))
		sim.make(1,D.FOE,Vector2(400,360))
		var weapon_seen := false
		var crossing := false
		var aimed := false
		var boss_seen := false
		var tips := false
		for n in 183:
			var before: int = sim.rng.state
			var raw := Board.snapshot(sim,true)
			check(before == sim.rng.state and raw.tick == sim.tick and raw.me.id == hero and raw.me.hp == p.hp, "pilot and RNG")
			var wire := JSON.stringify(raw, "", false)
			peak_bytes = maxi(peak_bytes, wire.to_utf8_buffer().size())
			var msg = JSON.parse_string(wire)
			check(msg is Dictionary and msg.me.x == roundi(p.pos.x) and msg.me.y == roundi(p.pos.y), "position")
			for item in msg.pieces:
				var k = item[1]
				all[k] = true
				if k == weapons[hero]:weapon_seen=true
				if k == "fan" and not item[6].is_empty():tips=true
				if k in ["orb","return","sent"] and not item[6].is_empty():
					var q=sim.pieces.filter(func(piece):return piece.uid==item[0]).front()
					var offset=D.WIDTH if k=="sent" else 0
					var tangent=q.heading(1.-q.transit/q.flight) if q.transit>0 else q.velocity
					check(item[2]==roundi(q.pos.x-offset) and item[3]==roundi(q.pos.y),"flames follow the actual crossing")
					var flame=item[6]
					check(flame.size()==3 and flame[0]==q.rally and flame[1]==q.owner and flame[2]==roundi(rad_to_deg(tangent.angle())),"flame colour and heading")
					if k=="return" and item[5]>0 and q.rally==3:crossing=true
				if k == "ex" and item[6].size()>2:aimed=true
				if k == "boss" and item[6].size()>3:boss_seen=true
			sim.advance([{"fire":false},{"fire":true}])
		check(weapon_seen, "charge attack " + str(hero))
		check(crossing and aimed, "incoming rally and guided extra " + str(hero))
		check(boss_seen, "volley warning " + str(hero))
		if hero == R.BRIDE:check(tips, "parasol ribbon tips")
		check(Board.snapshot(sim,false).pieces.is_empty(), "verdict hides objects")
	for k in ["shot","sword","fan","stamp","fox","wheel","arrow","sound","orb","return","ex","boss","bolt","fiend","foe","moon","coin","blast","sent"]:
		check(all.has(k),k)
	print("Mobile board ",count-errors,"/",count," · ",all.size()," kinds · peak sample ",peak_bytes," B")
	quit(int(errors>0))
