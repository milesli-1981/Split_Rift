extends SceneTree
## Repeatable tests for a single cast with no allied shots and no waves.
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Tape=preload("res://rift/game/tape.gd")
var checks=0
var errors=0

func verify(ok,what):
	checks+=1
	if not ok:
		errors+=1
		if errors<=10:printerr("FAIL ",what)

func empty(lane:int):
	var s=D.new(R.BRIDE if lane==0 else R.SWORD,R.BRIDE if lane==1 else R.SWORD,1,141)
	s.waves=false
	for p in s.pilots:p.fire_timer=30.
	return s

func advancing(s,n:int):
	for k in n:s.advance([{},{}])

func check_cast(lane:int,tier:int):
	var s=empty(lane)
	var caster=s.pilots[lane]
	s.cast(caster,tier)
	var q=s.pieces[0]
	var warnings=[]
	s.cue.connect(func(kind,side,where,info):
		if kind==&"soul_fade":warnings.append([side,where,info.level,roundi((q.life-q.age)/D.STEP)]))
	verify(q.kind==D.FAN and q.variant==tier,"single fan")
	verify(caster.ex_count==(2 if tier>=2 else 0) and caster.bosses==int(tier==3),"opposing field rules")
	advancing(s,11)
	verify(q.step==0 and q.radius==D.FLYING[tier],"early intercept")
	while q.step==0 and s.tick<50:advancing(s,1)
	var span=[0,180,240,300][tier]
	verify(q.step==1 and is_equal_approx(q.life-q.phase,span*D.STEP),"tiered hold after opening")
	verify(is_equal_approx(q.fan_home,q.life),"uninterrupted canopy stays out")
	var origin=q.pos
	var max_count=0
	var traced=false
	for k in 72:
		advancing(s,1)
		max_count=maxi(max_count,q.salvo.size())
		if q.age-q.phase>=.18:verify(is_equal_approx(q.radius,D.CANOPY[tier]),"full radius")
		verify(q.pos==origin,"field stays where the umbrella opened")
		if q.salvo.size()>0:
			traced=true
			for pt in q.salvo:
				verify(pt.x>=14 and pt.x<=786 and pt.y>=D.SKY and pt.y<origin.y,"silk in lane")
	verify(traced and max_count==[0,2,3,5][tier],"distinct tiers")
	verify(q.salvo.is_empty(),"no hits on lingering fabric")
	advancing(s,span-74)
	verify(not q.dead and q.pos==origin and q.step==1,"ward still active in final two ticks")
	var late=s.make(lane,D.ORB,origin)
	late.velocity=Vector2.ZERO
	late.scale_hp(3)
	advancing(s,1)
	verify(late.dead and not q.dead and caster.returns==1,"last tick still intercepts")
	var next=s.make(lane,D.ORB,origin)
	next.velocity=Vector2.ZERO
	next.scale_hp(3)
	advancing(s,1)
	verify(q.dead and not next.dead,"expires on exact advertised tick")
	verify(warnings==[[lane,origin,tier,27]],"single expiry sound at 0.45 seconds")

func isolation():
	var s=empty(0)
	s.cast(s.pilots[0],3)
	var q=s.pieces[0]
	advancing(s,54)
	var pt=q.salvo[0]
	var other=s.make(1,D.FOE,pt)
	var delayed=s.make(0,D.FOE,pt)
	delayed.age=-3.
	var protected_=s.make(0,D.EXTRA,pt)
	var future=s.make(0,D.ORB,pt)
	future.flight=.83
	future.transit=.81
	future.home=pt
	future.target=pt
	var target=s.make(0,D.FOE,pt)
	target.scale_hp(32)
	target.radius=185.
	var p=s.pilots[0]
	advancing(s,1)
	verify(target.hp==28,"overlapping tips and canopy only damage once")
	verify(not other.dead and not delayed.dead and not protected_.dead and not future.dead,"ignore other side, future or untargetable pieces")
	advancing(s,12)
	verify(target.hp==28,"shared damage cooldown")
	advancing(s,8)
	verify(target.hp==24,"second pulse")
	verify(p.returns==0,"no early return")

func returns():
	for lane in 2:
		for kind in [D.ORB,D.RETURN]:
			var s=empty(lane)
			var p=s.pilots[lane]
			var q=s.make(lane,kind,p.pos+Vector2(75,-170))
			q.velocity=Vector2.DOWN*390.
			q.radius=21.
			q.scale_hp(3)
			s.cast(p,1)
			advancing(s,22)
			var count=0
			for obj in s.pieces:
				if obj.side==1-lane and obj.transit>0. and (obj.kind==D.RETURN or obj.reflected_extra):count+=1
			verify(q.dead and p.returns==1 and count==1,"return to other lane")
			verify(p.hp==5 and not p.guarded(),"no free guard")

func replay():
	var s=empty(0)
	var tape=Tape.new(s)
	s.pilots[0].energy=30
	var marks={}
	for frame in 328:
		var cmd={"hold":frame<216}
		tape.record(s,cmd,{},.0)
		s.advance([cmd,{}])
		for q in s.pieces:
			if q.kind==D.FAN and not q.salvo.is_empty():
				marks[s.tick]=[q.pos,q.radius,q.salvo.duplicate(),q.hits.duplicate()]
	verify(marks.size()>30,"recorded active interval")
	var back=empty(0)
	var ids=marks.keys()
	ids.reverse()
	for tick in ids:
		tape.seek(back,tick)
		var match_=false
		for q in back.pieces:
			if q.kind==D.FAN:
				match_=[q.pos,q.radius,q.salvo,q.hits]==marks[tick]
		verify(match_,"seek ribbon positions "+str(tick))



# Each trial is a fresh map with one target. Neighbours cannot start a
# chain or let automatic fire change which spell wins an interception.
func row(hero,level,kind,y,speed):
	var result=0
	for ix in range(-25,26):
		var s=D.new(hero,0,1,42)
		s.waves=false
		for p in s.pilots:p.fire_timer=20.
		var target=s.make(0,kind,Vector2(400+10*ix,y))
		target.velocity=Vector2(0,speed)
		target.radius=21
		target.scale_hp(3)
		var caster=s.pilots[0]
		s.cast(caster,level)
		for frame in 105:
			s.advance([{},{}])
			if target.dead:break
		if caster.returns+caster.kills>0:result+=1
	return result


func ward_state(s):
	var w=[s.pilots[0].parasol_pose]
	for q in s.pieces:
		if q.kind==D.FAN:w.append([q.uid,q.age,q.phase,q.fan_home,q.fan_back(),q.parasol_time(),q.pos,q.radius,q.hits.duplicate()])
	return w

func recall_and_replay():
	# Tier 3 -> normal tap -> lateral flight -> tier 1 on the opposite
	# edge. Both stationary guards must survive the same seek.
	var game=empty(0)
	game.pilots[0].energy=30
	var tape=Tape.new(game)
	var views={}
	var birth=-1
	var overlap=0
	var reset=0
	for k in 648:
		var cmd={"hold":k<216 or (k>=267 and k<270) or (k>=312 and k<396),"fire":k in [271,272],
			"move":Vector2.RIGHT if k>=276 and k<306 else Vector2.ZERO}
		tape.record(game,cmd,{},.0)
		game.advance([cmd,{}])
		var n=0
		var solid=0
		var points=[]
		for q in game.pieces:
			if q.kind!=D.FAN:continue
			if not q.fan_back():solid+=1
			if q.step==1:
				n+=1
				points.append(q.pos)
			if q.variant==3:
				if birth<0 and q.step==1:birth=k
				if k in [274,291,311]:
					verify(q.fan_home==q.life and not q.fan_back(),"normal fire leaves the prop up")
				if q.fan_back():reset+=1
		verify(solid<=1,"only one physical parasol at "+str(k))
		if n==2:
			overlap+=1
			verify(points[0].distance_to(points[1])>200.,"independent fields after lateral movement")
		if k%13==0 or k in [257,258,311,325,351,354,395,408,438,556,557,558,559]:views[game.tick]=ward_state(game)
	verify(birth==248 and reset>120 and overlap==120,"early catch leaves full defense, birth %d, overlap %d"%[birth,overlap])
	var restored=empty(0)
	var ticks=views.keys()
	ticks.reverse()
	for tick in ticks:
		tape.seek(restored,tick)
		verify(ward_state(restored)==views[tick],"defense replay at tick "+str(tick))

func high_cast():
	var s=empty(0)
	var p=s.pilots[0]
	p.pos=Vector2(540,151)
	s.cast(p,3)
	var q=s.pieces[0]
	advancing(s,3)
	verify(q.step==1 and q.phase<.075 and is_equal_approx(q.life-q.phase,5.),"near ceiling opens early and still guards 5 seconds")
	advancing(s,288)
	verify(not q.dead and not q.fan_back(),"guard remains near ceiling")
	advancing(s,14)
	verify(q.dead,"near ceiling expires on its own clock")

func first_frame():
	for rank in [1,2,3]:
		var s=empty(0)
		var p=s.pilots[0]
		p.energy=30
		var held={"hold":true,"fire":false}
		var off={"fire":false}
		for i in 72*rank:s.advance([held,off])
		s.advance([off,off])
		verify(p.casts==1 and p.cast_level==rank,"release consumes one charged cast")
		s.advance([off,off])
		var fans=s.pieces.filter(func(v):return v.kind==D.FAN)
		verify(fans.size()==1 and p.cast_level==0,"umbrella launches one tick after key-up")
		if fans.size()!=1:continue
		var fan=fans[0]
		var flame=s.make(0,D.ORB,p.pos+Vector2.UP*57.)
		flame.scale_hp(3)
		flame.radius=27.
		s.advance([off,off])
		verify(fan.pos.y<p.pos.y and flame.dead and p.returns==1 and p.hp==5,"first moving frame can catch a close fireball")
		verify(fan.variant==rank and p.energy==[30,10,0][rank-1],"tier and original cost")

func _initialize():
	first_frame()
	recall_and_replay()
	high_cast()
	for lane in 2:
		for tier in range(1,4):check_cast(lane,tier)
	isolation()
	returns()
	replay()
	var last=[0,0]
	for tier in range(1,4):
		var near=row(R.BRIDE,tier,D.ORB,540,390)
		var far=row(R.BRIDE,tier,D.FOE,185,0)
		print("Tier ",tier,": close ",near,"/51, high ",far,"/51")
		verify(near>last[0] and far>last[1] and near>=18 and far>=20,"incremental reach")
		last=[near,far]
	print("Parasol ",checks," checks, ",errors," errors")
	quit(1 if errors else 0)
