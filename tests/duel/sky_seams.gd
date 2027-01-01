extends SceneTree
## Cover real entry/lock/flight and the phone wire format, including upward
## shots and defenders pressed against every edge of the playfield.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Board=preload("res://rift/network/board.gd")
const STILL={"fire":false}
var checks=0
var errors=0
var cells={}
var bearings={}
var samples={}

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<=5:printerr("FAIL ",label)

func spread(seed_value:int,where:Vector2,side:int):
	var game=D.new(R.SWORD,R.SWORD,1,seed_value)
	var p=game.pilots[side]
	var receiver=game.pilots[1-side]
	receiver.pos=where
	var old=game.rng.state
	var a=game.send(p,D.EXTRA,p.pos,-1)
	var b=game.send(p,D.EXTRA,p.pos,1)
	check(old==game.rng.state,"pair does not perturb wave RNG")
	check(a.target.distance_to(b.target)>=D.RIFT_MIN_PAIR-.001,"different gates")
	check(a.rift_flank==b.rift_flank and a.rift_flank.is_normalized(),"shared flanking direction")
	check(absf(where.direction_to(a.target).dot(where.direction_to(b.target)))<=.8781,"different lines")
	var again=D.new(R.SWORD,R.SWORD,1,seed_value)
	again.pilots[1-side].pos=where
	for q in [a,b]:
		var pos=q.target
		var clone=again.send(again.pilots[side],D.EXTRA,p.pos,q.variant)
		check(pos==clone.target and q.rift_normal==clone.rift_normal,"repeatable geometry")
		check(D.RIFT_INSET.grow(.01).has_point(pos),"room for the tear around the whole centre")
		check(pos.distance_to(where)>=D.RIFT_MIN_RANGE-.001,"minimum evasive space")
		check(q.rift_normal.is_equal_approx(pos.direction_to(q.sword_aim(receiver))),"faces initial path")
		cells[Vector2i(floori((pos.x-90.)/207.),floori((pos.y-143.)/222.))]=true
	var shadow=RandomNumberGenerator.new()
	shadow.state=old
	shadow.randf_range(-170.,170.)
	shadow.randf_range(-1.,1.)
	var single=game.send(p,D.EXTRA,p.pos)
	check(shadow.state==game.rng.state,"one converted ember consumes exactly two old rolls")
	check(single.rift_flank==Vector2.ZERO and single.target.distance_to(where)>=D.RIFT_MIN_RANGE-.001,"single pursuer")
	if side==0 and where==Vector2(400.,460.):
		var bucket=posmod(roundi(single.rift_normal.angle()*4./PI),8)
		bearings[bucket]=true
		if not samples.has(bucket):samples[bucket]=seed_value

func play(seed_value:int):
	var s=D.new(R.SWORD,R.BRIDE,1,seed_value)
	s.waves=false
	var pilot=s.pilots[1]
	pilot.pos=Vector2(400.,460.)
	var p=s.pilots[0]
	var q=s.send(p,D.EXTRA,p.pos)
	var gate=q.target
	var dir=q.rift_normal
	for i in 24:
		s.advance([STILL,STILL])
		var packet=Board.snapshot(s,true).pieces[0]
		check(packet[5]>0 and Vector2(packet[2],packet[3]).distance_to(gate)<.72,"same centre while crossing")
		check(packet[6][1]==roundi(rad_to_deg(dir.angle())),"correct bearing in transit")
	pilot.pos=Vector2(325.,502.)
	for i in 48:
		if q.step>0:break
		s.advance([STILL,STILL])
	check(q.step==1 and q.start==gate and q.target==pilot.pos,"lock once after crossing")
	var locked=q.target
	var ray=q.velocity
	check(absf(ray.length()-D.PURSUIT_SPEED)<.01 and ray.normalized().is_equal_approx(gate.direction_to(locked)),"actual heading")
	pilot.pos=Vector2(671.,741.)
	for i in 20:
		s.advance([STILL,STILL])
		var path=q.sword_trace()
		check(q.velocity==ray and q.target==locked,"no tracking after lock")
		check(q.pos.is_equal_approx(gate) and path.size()==2,"stationary warning")
		if path.size()!=2:continue
		var packet=Board.snapshot(s,true).pieces[0][6]
		check(packet.size()==4 and packet[1]==roundi(rad_to_deg(ray.angle())),"phone heading")
		for j in 2:
			check(absf(ray.normalized().cross(path[j]-gate))<.001,"straight trace")
			check(Rect2(6.,85.,788.,786.).has_point(path[j]),"trace inside playfield")
			check(Vector2(packet[j+2][0],packet[j+2][1]).distance_to(path[j])<.72,"same phone path")
		if i>=6:check(absf(q.tear_normal().dot(ray.normalized()))>.9999,"blade normal to opening")
	for i in 10:s.advance([STILL,STILL])
	check(q.sword_trace().is_empty() and (q.pos-gate).dot(ray)>0.,"trace disappears at launch")

func _initialize():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	for k in range(1,129):
		for spot in [Vector2(400.,460.),Vector2(35.,112.),Vector2(765.,112.),Vector2(35.,849.),Vector2(765.,849.),Vector2(400.,770.)]:
			for side in 2:spread(k,spot,side)
	check(cells.size()==9,"all nine regions sampled")
	check(bearings.size()==8,"including upward, lateral and diagonal arrivals")
	for seed_value in samples.values():play(seed_value)
	print("Rifts ",checks," checks, ",errors," failures, ",cells.size()," regions, ",bearings.size()," directions")
	quit(int(errors!=0))
