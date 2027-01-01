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

func smith_packets():
	var sim=D.new(R.FORGE,R.FORGE,1,771)
	sim.waves=false
	var p=sim.pilots[1]
	p.pos=Vector2(400.,702.)
	p.forge_beat=2
	p.charging=true
	for tier in [D.HAMMER,D.ANVIL,D.KILN]:
		p.tier=tier
		p.charge=R.CHARGE[R.FORGE]*tier
		var frame=Board.snapshot(sim,true).me
		check(frame.forge==[2,tier],"ready hammer and active forge tier")
		var target=D.forge_point(p.pos,tier)
		var expected=[[roundi(target.x),roundi(target.y)]]
		if tier==D.KILN:
			var landing=D.forge_point(target,D.SUNDER)
			expected.append([roundi(landing.x),roundi(landing.y)])
		check(frame.plan==expected,"phone targets match the host placement and hammer contact")
	p.charging=false
	p.charge=.0
	p.tier=0
	sim.summon(sim.pilots[0])
	var boss=sim.pieces[0]
	for i in 120:
		sim.advance([{"fire":false},{"fire":false}])
		var scene=Board.snapshot(sim,true)
		var wire=scene.pieces[0]
		check(wire[6].size()==3+boss.salvo.size() and wire[7]==roundi(boss.age*1000.),"host routes and open clock")
		for j in boss.salvo.size():
			var ray=wire[6][3+j]
			var s=boss.salvo[j]
			check(ray.slice(0,4)==[roundi(s[0].x),roundi(s[0].y),roundi(s[1].x),roundi(s[1].y)],"actual specular endpoints")
			check(ray[6]==int(D.Glass.live(D.Glass.age_of(boss,j))),"no client damage timer")
		check(Board.snapshot(sim,true,0).pieces.is_empty(),"formation stays on opponent side")

func _initialize():
	smith_packets()
	for side in 2:
		var match_=D.new(R.BRIDE,R.BRIDE,1,12)
		match_.waves=false
		var source=D.Piece.new(-1,side,D.RETURN,Vector2(400,515))
		source.rally=3
		match_.send(match_.pilots[side],D.EXTRA,source.pos,0,source)
		var warned=false
		for f in 92:
			var state=Board.snapshot(match_,true)
			if f<=45:check(state.pieces.size()==2,"two flowers even before crossing")
			for q in state.pieces:
				var flower=match_.pieces.filter(func(v):return v.uid==q[0])[0]
				check(q[1]==(&"sent" if side else D.EXTRA) and q.size()==8,"own and incoming flowers")
				check(q[5]==0 and q[2]==roundi(flower.pos.x-side*800.) and q[3]==roundi(flower.pos.y),"no fictitious top gate")
				check(q[7][2]==q[2] and q[7][3]==q[3] and q[7][5]==flower.variant,"actual two heads")
				check(q[7][4]==1 and q[7][0]==roundi(flower.age*1000.) and q[7][1]==roundi(flower.opening_age()*1000.),"shared opening clock")
				check(q[7][6].size()==7,"actual silk history")
				if q[7][7].size()>1:warned=true
				if f==30:check(q[7][1]>350 and flower.pos==flower.start,"flower open before leaving")
			match_.advance([{"fire":false},{"fire":false}])
		check(warned==(side==0),"only the targeted player sees the arc")
	var weapons := [D.SWORD, D.FAN, D.STAMP, D.FOX, D.RELIC, D.SOUND]
	for hero in R.NAMES.size():
		var sim := D.new(hero,hero,1,771 + hero)
		sim.practice = true
		sim.waves = false
		var p = sim.pilots[1]
		var enemy = sim.pilots[0]
		if hero==R.QIN:
			p.qin_stops=[p.stop_at(0),p.stop_at(1)]
			enemy.qin_stops=[enemy.stop_at(0),enemy.stop_at(1)]
		sim.cast(p, 2)
		sim.cast(enemy, 3)
		# The mirror array has no escorts since 1.4.23. Use a real
		# separate return to exercise its guided ring on this board.
		if hero==R.FORGE:sim.send(enemy,D.EXTRA,enemy.pos)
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
			if hero==R.QIN:
				for link in raw.me.get("strings",[]):
					check(link[7]==D.STRING_TAKES-p.qin_uses[link[4]] and link[8]==int(p.can_ring(link[4],sim.tick)),"remaining plucks and recovery")
				if n==0:check(p.qin_uses==Vector2i.ZERO and raw.me.strings.size()==2,"no free vibration on cast")
			var wire := JSON.stringify(raw, "", false)
			peak_bytes = maxi(peak_bytes, wire.to_utf8_buffer().size())
			var msg = JSON.parse_string(wire)
			check(msg is Dictionary and msg.me.x == roundi(p.pos.x) and msg.me.y == roundi(p.pos.y), "position")
			for item in msg.pieces:
				var k = item[1]
				all[k] = true
				if k == weapons[hero]:
					weapon_seen=true
					if k=="sound":
						var live=sim.pieces.filter(func(piece):return piece.uid==item[0]).front()
						check(item[6][2]!=0 and item[6][2]==live.wave_mask and item[6][5]==roundi(live.wing.z),"live plucked wave")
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
	for k in ["shot","sword","fan","stamp","fox","relic","cinder","sound","orb","return","ex","boss","mirror","bolt","fiend","foe","moon","coin","blast","sent"]:
		check(all.has(k),k)
	print("Mobile board ",count-errors,"/",count," · ",all.size()," kinds · peak sample ",peak_bytes," B")
	quit(int(errors>0))
