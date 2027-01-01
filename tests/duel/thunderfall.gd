extends SceneTree
## Host, LAN, replay and damage must all agree on the same four points.
const D=preload("res://rift/game/duel.gd")
const Board=preload("res://rift/network/board.gd")
const AI=preload("res://rift/game/opponent.gd")
const Tape=preload("res://rift/game/tape.gd")
const STILL={"fire":false}
var checks=0
var errors=0
var spacing=INF

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<=8:printerr("FAIL ",label)

func duel(side:int=0,key:int=35):
	var s=D.new(D.R.SEAL,D.R.SEAL,1,key)
	s.waves=false
	s.summon(s.pilots[side])
	return s

func steps(s,n):
	for i in n:s.advance([STILL,STILL])

func falls(s):
	return s.pieces.filter(func(q):return q.kind==D.THUNDERFALL)

func layout():
	var zones={}
	var locations={}
	for key in 512:
		var s=duel(0,key)
		var q=s.pieces[0]
		var rng=s.rng.state
		for beat in 7:
			q.step=beat
			q.next_hit=[81,128,235,282,389,436,542][beat]*D.STEP
			s._pattern(q)
			var keep=q.salvo.duplicate(true)
			s.pilots[1].pos=Vector2(56,223)
			s._pattern(q)
			check(keep==q.salvo and s.rng.state==rng,"stable independent randomness")
			check(q.salvo.size()==4,"four targets")
			check(q.salvo[0][0].y>=600. and q.salvo[1][0].y>=600.,"two random points in lower third")
			for i in q.salvo.size():
				var pt=q.salvo[i][0]
				check(D.THUNDER_BOUNDS.grow(.1).has_point(pt),"strike inside lane")
				check(pt.x>=D.THUNDER_DANGER and pt.x<=D.WIDTH-D.THUNDER_DANGER,"ring within the divider")
				check(pt.distance_to(D._boss_at(q.next_hit))>=D.THUNDER_SPACING,"clear of thunder lord")
				locations[pt]=true
				zones[Vector2i(pt/Vector2(800.,900.)*3.)]=true
				for j in i:
					var distance=pt.distance_to(q.salvo[j][0])
					spacing=minf(spacing,distance)
					check(distance>=D.THUNDER_SPACING,"separate threats")
					check(absf(pt.x-q.salvo[j][0].x)>=67. and distance>=2.*D.THUNDER_DANGER+24.,"distinct strikes and a safe gap")
	check(zones.size()==9 and locations.size()>11000,"full playfield coverage")

func experience():
	for lane in 2:
		for kind in ["stay","exit","late","guard","grace","cancel","kill","immune","ai","edge"]:
			var s=duel(1-lane)
			var lord=s.pieces[0]
			var p=s.pilots[lane]
			steps(s,53)
			check(lord.salvo.is_empty(),"no pre-mark")
			steps(s,1)
			var points=lord.salvo.map(func(shot):return shot[0])
			check(points.size()==4,"locked 27 ticks early")
			p.pos=points[0]
			if lane==1:
				var data=Board.snapshot(s,true).pieces[0][6]
				check(data.size()==7,"phone has four warnings")
				for i in 4:
					var mark=data[i+3]
					check(Vector2(mark[0],mark[1])==points[i] and mark[2]==D.THUNDER_DANGER,"warning on exact centre")
			else:check(Board.snapshot(s,true).pieces.is_empty(),"no warnings on caster phone")
			var brain=AI.new(144,2)
			if kind=="guard":s.advance([{"bomb":true,"fire":false},{"bomb":true,"fire":false}])
			if kind=="exit":p.pos+=Vector2.UP*(D.THUNDER_DANGER+7.)
			if kind=="edge":p.pos+=Vector2.UP*D.THUNDER_DANGER
			while s.tick<80:
				var cmd=[STILL,STILL]
				if kind=="ai":
					cmd[lane]=brain.command(s,p)
					cmd[lane].fire=false
				s.advance(cmd)
			check(p.hp==5 and falls(s).is_empty(),"safe before contact")
			check(lord.salvo.map(func(x):return x[0])==points,"movement cannot relocate strikes")
			if kind=="late":p.pos=points[3]
			if kind=="cancel":s.summon(p)
			if kind=="kill":
				var blow=s.make(lane,D.BLAST,lord.pos)
				blow.damage=40
				blow.radius=105.
				blow.phase=105.
				blow.age=.1
				blow.life=.5
			if kind=="grace":p.immune=.1
			if kind=="immune":p.immune=2.
			steps(s,1)
			var hits=falls(s)
			if kind in ["cancel","kill"]:
				check(not lord.dead and hits.size()==4,"last-frame attack cannot cancel the four marks")
			check(hits.size()==4 and lord.step==1,"strike on impact tick")
			check(p.hp==(2 if kind in ["stay","late","kill","cancel"] else 5),"damage "+kind+" lane "+str(lane))
			for i in hits.size():
				var hit=hits[i]
				check(hit.side==lane and hit.owner==1-lane and hit.pos==points[i] and hit.age==.0,"flash has correct origin")
			if lane==1:
				var remote=Board.snapshot(s,true).pieces.filter(func(q):return q[1]==D.THUNDERFALL)
				check(remote.size()==4 and remote[0][6]==[0,int(D.THUNDER_DANGER)],"LAN instant contact")
			var hp=p.hp
			p.pos=points[0]
			p.immune=.0
			steps(s,1)
			check(not D.contact(p,hits[0]) and hp==p.hp,"afterglow harmless")
			steps(s,21)
			check(falls(s).is_empty() and hp==p.hp,"no lingering hit")

func rewind():
	var s=duel()
	s.practice=true
	s.passive=true
	var tape=Tape.new(s)
	var saved={}
	for i in 570:
		tape.record(s,STILL,STILL,s.time)
		s.advance([STILL,STILL])
		saved[s.tick]=Board.snapshot(s,true).pieces
	var copy=duel()
	for frame in [393,80,81,110,282,126,129,280,531,542,551,60]:
		tape.seek(copy,frame)
		check(Board.snapshot(copy,true).pieces==saved[frame],"seek "+str(frame))

func _initialize():
	layout()
	experience()
	rewind()
	print("Lightning ",checks," checks, ",errors," failures, minimum separation ",spacing)
	quit(int(errors>0))
