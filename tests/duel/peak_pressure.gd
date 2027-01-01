extends SceneTree
## Protect both sides of the pattern change. At the marked depth every sword
## has a lane, and a player who reads the cue can still walk into a gap.
const D=preload("res://rift/game/duel.gd")
const Board=preload("res://rift/network/board.gd")
const R=D.R
var checks=0
var failures=0

func check(ok:bool,what:String):
	checks+=1
	if ok:return
	failures+=1
	if failures<12:printerr("FAIL ",what)

func opening(shots:Array,at:Vector2)->bool:
	# From this part of the field, the slowest hero has time to traverse
	# 240 px before even the nearest sword reaches that row.
	for offset in range(0,241,5):
		for side in [-1,1]:
			var pt=at+Vector2.RIGHT*offset*side
			if pt.x<46. or pt.x>754.:continue
			var clear=true
			for shot in shots:
				var near=Geometry2D.get_closest_point_to_segment(pt,shot[0],D.peak_guide(shot))
				if pt.distance_to(near)<D.HURT_RADIUS+14.:
					clear=false
					break
			if clear:return true
	return false

func lanes():
	var sim=D.new(R.SWORD,R.FORGE,1,851)
	sim.summon(sim.pilots[0])
	var p=sim.pilots[1]
	var q=sim.manifestation(0)
	for x in [46.,126.,245.,400.,551.,683.,754.]:
		for y in [390.,535.,626.,710.,825.]:
			p.pos=Vector2(x,y)
			for motion in [-1.,.0,1.]:
				p.move=Vector2.RIGHT*motion
				for beat in 7:
					q.step=beat
					q.next_hit=1.35+D.PERIOD*beat
					q.age=q.next_hit-D.WINDUP
					sim._pattern(q)
					var tag=str(p.pos," ",motion," wave ",beat+1)
					check(q.salvo.size()==5,tag+" count")
					var goals=[]
					for shot in q.salvo:
						var origin:Vector2=shot[0]
						var v:Vector2=shot[1]
						var goal=origin.x+(y-origin.y)*v.x/v.y
						goals.append(goal)
						check(goal>=45.99 and goal<=754.01,tag+" held inside lane")
						check(is_equal_approx(v.length(),624.),tag+" speed")
						var tip=D.peak_guide(shot)
						check(tip.y>=y-.01 and tip.y<=886.01 and tip.x>=.99 and tip.x<=799.01,tag+" guide reaches target row")
						check(absf((tip-origin).normalized().cross(v.normalized()))<.0001,tag+" warning collinear")
					check(absf(goals[2]-x)<.01,tag+" centre pinned")
					if x==400. and motion==0. and beat in [2,5]:
						check(goals[0]>goals[1] and goals[3]>goals[4],tag+" crossing wings")
					if x==400. and motion!=0. and beat in [1,4]:
						var lead=goals[4] if motion>0. else goals[0]
						check(absf(lead-x)>300.,tag+" moving flank")
					goals.sort()
					for i in 4:check(goals[i+1]-goals[i]>=43.99,tag+" five distinct lanes")
					check(opening(q.salvo,p.pos),tag+" sidestep available")

func live(side:int,frames:int):
	var sim=D.new(R.SWORD if side else R.BRIDE,R.BRIDE if side else R.SWORD,1,872)
	sim.waves=false
	var defender=sim.pilots[side]
	defender.pos=Vector2(400,710)
	sim.summon(sim.pilots[1-side])
	var locked=[]
	for k in 152:
		var cmd=[{"fire":false},{"fire":false}]
		if k>=66 and k<66+frames:cmd[side].move=Vector2.RIGHT
		sim.advance(cmd)
		if k==60 or k==77:
			var boss=Board.snapshot(sim,true,side).pieces[0]
			check(boss[1]==D.BOSS and boss[6].size()==8 and boss[8]>0 and boss[9]==0,"peak clock and marks")
			if k==60:locked=boss[6].slice(3)
			check(boss[6].slice(3)==locked,"wire stays fixed during sidestep")
			check(locked[2][3]==886,"centre warning reaches the back of the field")
		if k==94:
			var found=0
			for item in Board.snapshot(sim,true,side).pieces:
				if item[1]!=D.BOLT:continue
				var data=item[6]
				check(data.size()==4 and data[1]==R.SWORD and data[2]==found and data[3]>0,"live sword and bank on mobile")
				found+=1
			check(found==5,"five live swords")
	if frames==7:check(defender.hp==5,"stop in the gap")
	else:check(defender.hp==2 and defender.ko_by==D.BOLT,"centre or adjacent lane deals one hit")

func _initialize():
	lanes()
	for side in 2:
		for frames in [0,7,14]:live(side,frames)
	print("Peak pressure ",checks," checks, ",failures," failed")
	quit(int(failures>0))
