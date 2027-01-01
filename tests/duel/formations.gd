extends SceneTree
## Normal inputs only. Each pattern starts a fresh match without an opposing
## shot so a failed relay cannot be hidden by a second source of damage.
const D=preload("res://rift/game/duel.gd")
const Board=preload("res://rift/network/board.gd")
const WAIT={"fire":false}
# Signed frames of horizontal movement, then one trigger edge at this tick.
const VOLLEYS=[
	[0,198],[0,197],[22,181],[0,124],[0,205],[0,161],[-29,173],[6,186],
	[0,183],[0,161],[0,100],[0,195],[-18,192],[0,139],[0,185],[0,141]
]
var checks=0
var errors=0

func check(ok,label):
	checks+=1
	if not ok:
		printerr("FAIL ",label)
		errors+=1

func volley(index:int,walk:int,fire:int):
	var s=D.new(0,1,1,423)
	s.formation_start=index
	var shots=[]
	s.cue.connect(func(kind,lane,pt,_info):
		if kind==&"shoot" and lane==0:shots.append(pt))
	for f in 315:
		var dir=signi(walk) if f<absi(walk) else 0
		s.advance([{"move":Vector2(dir,0),"fire":f==fire},WAIT])
	check(shots.size()==1 and s.wave==1,"one ordinary shot on wave "+str(index+1))
	return s.pilots[0]

func paths(index:int):
	var s=D.new(0,1,1,423)
	s.formation_start=index
	s.next_wave=0.
	var seed_at_start=s.rng.state
	s._schedule()
	var name_="wave "+str(index+1)
	var left=s.pieces.filter(func(q):return q.side==0)
	var right=s.pieces.filter(func(q):return q.side==1)
	check(left.size()==right.size(),name_+" paired files")
	for side in 2:
		var remote=Board.snapshot(s,true,side)
		var marks=remote.me.get("entrances",[])
		check(marks.size()==D.WAVES[index].size() and remote.pieces.is_empty(),name_+" one mark per file")
		for j in marks.size():
			var g=D.WAVES[index][j]
			var dir=int(sign(g[5])) if g[0]==D.Formation.FLANK else 0
			check(marks[j]==[g[1],180 if dir else 96,dir],name_+" entry direction")
	var visible={}
	var paired=true
	var smooth=true
	var near=999.
	var upward=false
	var completed=true
	# Follow to the bottom without pilot collisions, as in the tuning panel.
	for frame in 492:
		var active=[]
		for i in left.size():
			var a=left[i]
			var b=right[i]
			if a.pos.y>985.:continue
			a.age+=D.STEP
			b.age+=D.STEP
			if a.age<0.:continue
			var last=a.pos
			s._fly(a)
			s._fly(b)
			if not a.pos.is_equal_approx(b.pos) or not a.velocity.is_equal_approx(b.velocity):paired=false
			if not a.pos.is_finite() or (a.age>D.STEP and a.pos.distance_to(last)>13.):smooth=false
			if a.age>D.STEP and a.pos.y<last.y-1.:upward=true
			if a.pos.y<75. or a.pos.y>870. or a.pos.x<10. or a.pos.x>790.:continue
			visible[i]=true
			for other in active:near=minf(near,a.pos.distance_to(other))
			active.append(a.pos)
	for q in left:
		if q.pos.y<=985. or q.age>q.life:completed=false
	check(visible.size()==left.size() and completed,name_+" all enter and leave")
	check(smooth and paired and s.rng.state==seed_at_start,name_+" smooth deterministic paths")
	check(near>46.,name_+" distinct centres on a neutral lane ("+str(near)+")")
	if index in [1,2,8,14]:check(upward,name_+" real upward turn")
	var pair=VOLLEYS[index]
	var p=volley(index,pair[0],pair[1])
	check(p.hp==5 and p.kills==left.size() and p.best==p.kills and p.best_depth>=3,name_+" full relay")
	check(p.sent==p.kills/2-1,name_+" unchanged return rate")
	print(name_," kills ",p.kills," depth ",p.best_depth," score ",p.score," nearest ",snappedf(near,.1))

func durability():
	var counts=[0,0,0,0,0]
	var singles=0
	for i in D.WAVES.size():
		var s=D.new()
		s.formation_start=i
		s.next_wave=0.
		s._schedule()
		var n=s.pieces.size()/2
		check(D.FOE_TIERS[i].length()==n,"tier coverage "+str(i))
		for j in n:
			var q=s.pieces[j]
			var other=s.pieces[j+n]
			counts[q.hp-1]+=1
			if not q.armor and q.hp<=D.Piece.basic_power(0):singles+=1
			check(q.max_hp==other.max_hp and q.radius==other.radius and q.armor==other.armor,"same tier on both lanes")
	check(counts==[26,51,51,34,8],"tier distribution")
	print("Foe tiers ",counts," sword one-shots ",singles)
	for rank in range(1,6):
		var s=D.new()
		var q=s.make(0,D.FOE,Vector2(400,310))
		q.scale_hp(rank)
		q.hp=1
		s._hit(q,1,s.pilots[0],0)
		var b=s.pieces[1]
		check(b.kind==D.BLAST and b.phase==[80,100,125,155,190][rank-1] and b.damage==maxi(3,rank),"burst retains initial tier")

func _initialize():
	durability()
	check(D.WAVES.size()==VOLLEYS.size(),"coverage")
	for n in D.WAVES.size():paths(n)
	var early=volley(0,0,82)
	check(early.kills==3 and early.sent==0,"early shot leaves the tail alive")
	var q=D.Piece.new(1,0,D.FOE,Vector2(150.,50.))
	q.style=7
	q.phase=250.
	q.flight_speed=80.
	check(D.Formation.duration(q.style,q.flight_speed)>15.,"slow preview has room to finish")
	check(D.Formation.sample(q,D.Formation.duration(q.style,80.)).y>985.,"slow loop reaches the exit")
	print("Formations ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
