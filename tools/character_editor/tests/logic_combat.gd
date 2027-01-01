extends SceneTree

const D=preload("res://rift/game/duel.gd")
const R=D.R
const REST={"fire":false}
const FIRE={"fire":true}
const IDLE=[REST,REST]

func arena():
	# Same model on both sides catches accidental hero-wide hooks.
	var s=D.new(R.BEAST,R.BEAST,1,703)
	s.waves=false
	return s

func advance(s,n):
	for i in n:s.advance(IDLE)

func shots(s,event):
	return s.pieces.filter(func(q):return not q.dead and q.kind==D.SHOT and q.mod_custom and q.mod_event==event)

func native(s,kind,side=0):
	return s.pieces.filter(func(q):return not q.dead and q.side==side and q.kind==kind and not q.mod_custom)

func target(s,at,hp=20,kind=D.FOE,side=0):
	var enemy=s.make(side,kind,at)
	enemy.radius=10
	enemy.life=10.
	enemy.scale_hp(hp)
	return enemy

func routes():
	var s=arena()
	s.advance([FIRE,FIRE])
	assert(native(s,D.SHOT).size()==1 and native(s,D.SHOT,1).size()==1)
	var fan=shots(s,"normal")
	assert(fan.size()==3)
	fan.sort_custom(func(a,b):return a.velocity.x<b.velocity.x)
	for i in 3:
		var q=fan[i]
		assert(q.side==0 and q.style==R.SEAL and q.damage==5)
		var expected=Vector2.UP.rotated((i-1)*PI/4)*600.
		assert(q.velocity.distance_to(expected)<.01)
	var origins=fan.map(func(q):return q.pos)
	advance(s,6)
	for i in 3:assert(fan[i].pos.distance_to(origins[i]+fan[i].velocity*.1)<.01)
	fan[0].pos.x=1.
	fan[2].pos.x=D.WIDTH-1.
	s.advance(IDLE)
	assert(fan[0].dead and fan[2].dead and not fan[1].dead,"End local shots at the lane edges")
	for rank in [1,2,3]:
		s=arena()
		var p=s.pilots[0]
		for i in ceili(R.CHARGE[R.BEAST]*rank/D.STEP-.0001):
			s.advance([{"fire":false,"hold":true},REST])
		assert(p.tier==rank)
		s.advance(IDLE)
		advance(s,ceili(R.RELEASE[R.BEAST]/D.STEP-.0001)-1)
		assert(s.pieces.is_empty(),"No added shots during windup")
		s.advance(IDLE)
		assert(native(s,D.FOX).size()==4,"Original skill still fires")
		assert(shots(s,"charge").size()==(3 if rank==2 else 0))
		assert(shots(s,"extra").size()==(1 if rank==2 else 0))
		assert(shots(s,"boss").size()==(5 if rank==3 else 0))
		if rank==2:
			var row=shots(s,"charge")
			for q in row:assert(q.velocity.is_equal_approx(Vector2.UP*600.))
			assert(row[0].pos.x!=row[1].pos.x and row[1].pos.x!=row[2].pos.x)
			var wave=shots(s,"extra")[0]
			var low=wave.pos.x
			var high=wave.pos.x
			var start=wave.pos
			for tick in 36:
				var before=wave.pos
				s.advance(IDLE)
				assert(wave.pos.distance_to(before+wave.velocity*D.STEP)<.01,"Face along the moving wave")
				low=minf(low,wave.pos.x)
				high=maxf(high,wave.pos.x)
			assert(high-low>10. and absf(wave.pos.x-start.x)<.1)
			assert(absf(wave.pos.y-start.y+420.*36.*D.STEP)<.1)
		if rank==3:assert(native(s,D.BOSS,1).size()==1)
	s=arena()
	s.advance([{"bomb":true,"fire":false},{"bomb":true,"fire":false}])
	advance(s,D.CONTACT[R.BEAST]-1)
	assert(shots(s,"bomb").is_empty())
	s.advance(IDLE)
	var ring=shots(s,"bomb")
	assert(ring.size()==7 and s.mod_counts["bomb"]==1)
	var sum=Vector2.ZERO
	for q in ring:
		assert(q.side==0 and q.velocity.length()>=299.)
		sum+=q.velocity
	assert(sum.length()<.01,"Full circle, no extra endpoint")

func conditions():
	var s=arena()
	var n=0
	for frame in 60:
		s.advance([FIRE,FIRE])
		var seen=s.mod_seen.get("normal",0)
		if seen==n:continue
		n+=1
		assert(seen==n,"Only the edited pilot increments the sequence")
		# The fourth volley is inside the cooldown since the second.
		assert(s.mod_counts.get("normal",0)==[0,0,1,1,1,1,2][n])
		if n==6:break
	assert(n==6)
	s.advance([{"bomb":true,"fire":false},REST])
	advance(s,D.CONTACT[R.BEAST]+1)
	assert(s.mod_counts.get("bomb",0)==0 and shots(s,"bomb").is_empty())

func contacts():
	for kind in ["hit","kill","reflect","convert"]:
		var s=arena()
		var at=s.pilots[0].pos+Vector2.UP*130
		var obj=target(s,at,8 if kind=="hit" else 1,D.RETURN if kind in ["reflect","convert"] else D.FOE)
		if kind=="convert":obj.rally=3
		var other=target(s,at,1,D.FOE,1)
		s.advance([FIRE,FIRE])
		for i in 24:
			s.advance(IDLE)
			if obj.hp<8 and other.dead:break
		var p=s.pilots[0]
		assert(other.dead and s.pilots[1].kills==1)
		for q in s.pieces:
			if q.mod_custom:assert(q.side==0)
		if kind=="hit":assert(not obj.dead and shots(s,"hit").size()==1)
		elif kind=="kill":assert(p.kills==1 and shots(s,"kill").size()==2)
		else:
			assert(shots(s,"reflect").size()==3)
			assert(p.returns==int(kind=="reflect") and p.conversions==int(kind=="convert"))
			assert(native(s,D.EXTRA if kind=="convert" else D.RETURN,1).size()==1)

func limits():
	var s=arena()
	var last=0
	# Deliberately stack ten native contacts per frame. The first limit
	# should reject a partial volley and the second protects later ticks.
	for frame in 6:
		var at=Vector2(200+frame*70,590)
		var dummy=target(s,at,1000)
		for n in 10:
			var bolt=s.make(0,D.SHOT,at)
			bolt.radius=10.
			bolt.velocity=Vector2.ZERO
		s.advance(IDLE)
		dummy.dead=true
		var total=s.pieces.filter(func(q):return q.mod_custom and q.kind in [D.SHOT,D.FOX]).size()
		assert(total-last<=32 and total<=96)
		assert(total%13==0,"No partial volley under pressure")
		last=total
	assert(last==91 and s.mod_counts["hit"]==7)

func replay():
	var s=arena()
	for x in [0,74,154,-154]:
		target(s,s.pilots[0].pos+Vector2(x,-240),500)
	for frame in 120:s.advance([FIRE,REST])
	assert(s.tick==120 and s.mod_chained>0 and s.mod_explosions>0)
	var state=[s.mod_seen,s.mod_counts,s.mod_chained,s.mod_explosions,s.mod_links]
	for q in s.pieces:
		state.append([q.uid,q.kind,q.mod_event,q.mod_split,q.pos,q.velocity,q.hp])
	return state

func effects(case):
	var s=arena()
	s.advance([FIRE,REST])
	# Isolate effects of the emitted projectile from the original attack.
	native(s,D.SHOT)[0].dead=true
	var shot=shots(s,"normal")[0]
	if case=="summon":
		var foxes=s.pieces.filter(func(q):return q.kind==D.FOX and q.side==0)
		assert(foxes.size()==2)
		var from=foxes[0].pos
		advance(s,12)
		assert(from.distance_to(foxes[0].pos)>10.)
		return
	if case=="homing":
		target(s,shot.pos+Vector2(145,-260))
		target(s,shot.pos+Vector2(-50,-50),20,D.FOE,1)
		var origin=shot.pos
		for tick in 10:
			var heading=shot.velocity
			s.advance(IDLE)
			assert(absf(heading.angle_to(shot.velocity))<=deg_to_rad(180.)*D.STEP+.001)
		assert(shot.velocity.x>0. and shot.pos.x>origin.x+10. and shot.pos.y<origin.y-70.)
		return
	var at=shot.pos+Vector2.UP*130
	var primary=target(s,at)
	var ignored=target(s,at,20,D.FOE,1)
	var near=target(s,at+Vector2(74,0))
	var next=target(s,at+Vector2(154,0))
	var far=target(s,at+Vector2(234,0))
	if case=="combined":target(s,at-Vector2(70,0),1,D.RETURN)
	for i in 25:
		s.advance(IDLE)
		if primary.hp<20:break
	assert(primary.hp==16 and ignored.hp==20)
	if case=="blast":
		assert(near.hp<20 and next.hp==20)
	elif case=="combined":
		assert(near.hp==16 and next.hp==20 and s.mod_explosions==1)
		assert(s.pilots[0].returns==1 and native(s,D.RETURN,1).size()==1)
		advance(s,4)
		assert(near.hp==16 and next.hp==16 and s.mod_chained==1,"Skip targets already hit by blast")
		advance(s,8)
		assert(far.hp==20 and primary.hp==16)
		assert(replay()==replay(),"Repeat the same inputs with the same seed")
	elif case=="chain":
		assert(near.hp==20)
		advance(s,3)
		assert(near.hp==20)
		s.advance(IDLE)
		assert(near.hp<20 and next.hp==20)
		advance(s,4)
		assert(next.hp<20)
		advance(s,8)
		assert(far.hp==20 and primary.hp==16)
	elif case=="split":
		var children=s.pieces.filter(func(q):return q.mod_split)
		assert(children.size()==3)
		# A child can score a kill but cannot spawn grandchildren.
		var child=children[0]
		var victim=target(s,child.pos+child.velocity*D.STEP,1)
		s.advance(IDLE)
		assert(victim.dead and s.pilots[0].kills==1)
		assert(s.pieces.filter(func(q):return q.mod_split).size()<3)
		advance(s,14)
	assert(ignored.hp==20)
	for event in ["hit","kill","reflect"]:
		assert(s.mod_counts.get(event,0)==0,"No recursive emission from secondary damage")

func _initialize():
	var case=OS.get_cmdline_user_args()[0]
	match case:
		"routes":routes()
		"conditions":conditions()
		"contacts":contacts()
		"limits":limits()
		_:effects(case)
	print("SKILL_OK ",case)
	quit()
