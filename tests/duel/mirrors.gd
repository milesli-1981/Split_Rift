extends SceneTree
## Reflection contact, interruption, player counterplay and browser parity.
const D=preload("res://rift/game/duel.gd")
const G=D.Glass
const R=D.R
const B=preload("res://rift/network/board.gd")
const REST={"fire":false}
var checked=0
var failures=0
var totals=[0,0,0]
var gap=999.

func check(ok:bool,note:String):
	checked+=1
	if not ok:
		if failures<13:printerr("FAIL ",note)
		failures+=1

func arena(side:int,ticket:int=904):
	var s=D.new(R.FORGE,R.FORGE,1,ticket)
	s.waves=false
	s.summon(s.pilots[1-side])
	return s

func live(s):
	return s.pieces.filter(func(q):return not q.dead and q.kind in [D.BOSS,D.MIRROR])

func advance(s,count:int=1):
	for i in count:s.advance([REST,REST])

func layouts():
	for seed_ in range(2,1003):
		var avoid=Vector2(50+(seed_*677)%701,144+(seed_*271)%681)
		var a=G.layout(seed_,1,avoid)
		var n=a.size()
		check(n in [4,5,6],"four to six vessels")
		if n in [4,5,6]:totals[n-4]+=1
		check(a==G.layout(seed_,1,avoid) and a!=G.layout(seed_,2,avoid),"seeded but different on resummon")
		for i in n:
			check(a[i].x>=60 and a[i].x<=740 and a[i].y>=150 and a[i].y<=800,"on the playable lane")
			for j in i:
				gap=minf(gap,a[i].distance_to(a[j]))
				check(a[i].distance_to(a[j])>95.,"no two vessels collide")
	for count in totals:check(count>245 and count<412,"all three counts occur")

func routes(side:int,ticket:int):
	var s=arena(side,ticket)
	var h=s.pieces[0]
	var p=s.pilots[side]
	p.hp=99
	var rng=s.rng.state
	var n=live(s).size()
	var first=-1
	var links={}
	var landed={}
	var table={}
	for q in live(s):
		check(q.side==side and q.owner==1-side,"only the foe's lane receives the relics")
		table[q.uid]=q
	advance(s,45)
	check(h.salvo.is_empty(),"no sight line until the mirrors are ready")
	for q in live(s):
		landed[q.uid]=q.pos
		check(q.pos.distance_to(q.target)<.01,"land before aiming")
	var hits=[]
	s.cue.connect(func(k,_lane,_at,_details):
		if k==&"hurt":hits.append(_lane))
	var exit_id=-1
	for wave in 2:
		var at=h.next_hit
		var target=Vector2(62+(ticket*57+wave*321)%665,192+(ticket*221+wave*217)%606)
		if ticket%2==0:target=Vector2(400,680)
		p.pos=target
		while h.salvo.is_empty() and s.tick<599:advance(s)
		var locked=h.salvo.duplicate(true)
		check(locked.size()==n,"every intact face emits exactly once")
		if locked.size()!=n:return
		check(absf(at-s.time-G.WARNING)<D.STEP+.0001,"normal telegraph time")
		check(locked[0][3]!=first,"never reuse the first bounce")
		first=locked[0][3]
		check(locked[-1][2]!=exit_id,"second route must also change its exit")
		exit_id=locked[-1][2]
		var ids=[]
		for i in n:
			var ray=locked[i]
			var q=table[ray[2]]
			check(not ids.has(q.uid) and ray[0]==q.pos,"visits real faces only once")
			ids.append(q.uid)
			check(landed[q.uid].distance_to(q.pos)<.001,"turn in place")
			if ray[3]:
				var link=Vector2i(mini(q.uid,ray[3]),maxi(q.uid,ray[3]))
				check(not links.has(link),"no repeated segment in either direction")
				links[link]=true
			check(absf(q.mirror_pulse-at-i*G.HOP)<.00001,"per-mirror pulse clock")
			if i:
				var earlier=locked[i-1]
				check(earlier[1]==ray[0] and earlier[3]==ray[2],"shared endpoints")
				var incoming=earlier[0].direction_to(earlier[1])
				var reflected=incoming.bounce(q.mirror_normal)
				check(reflected.distance_to(ray[0].direction_to(ray[1]))<.003,"angle of incidence equals angle of reflection")
		var last=locked[-1]
		check(last[3]==0 and Geometry2D.get_closest_point_to_segment(target,last[0],last[1]).distance_to(target)<.02,"last leg passes through locked target")
		check(minf(minf(absf(last[1].x-7),absf(last[1].x-793)),minf(absf(last[1].y-G.NORTH),absf(last[1].y-G.SOUTH)))<.01,"terminates on lane boundary")
		var previous=p.hp
		p.immune=0.
		p.stun=0.
		var midpoint=locked[0][0].lerp(locked[0][1],.64)
		p.pos=midpoint
		var prior=hits.size()
		while h.age<at+.026 and s.tick<599:advance(s)
		for node in live(s):
			check(Vector2.from_angle(G.facing(node)).dot(node.mirror_normal)>.99999,"face aligned before the first ray")
		check(h.salvo==locked,"moving across the warning cannot retarget a ray")
		check(p.hp==previous,"no body, warning or early head damage")
		while h.age<at+.118 and s.tick<599:advance(s)
		check(p.hp==previous-G.POWER,"first contact deals two damage")
		var snapshot=B.snapshot(s,true,side)
		check(snapshot.pieces.size()==n and B.snapshot(s,true,1-side).pieces.is_empty(),"web sees the correct half")
		var wire=snapshot.pieces[0][6]
		check(wire.size()==n+3 and wire[3][6]==1 and wire[4][6]==0,"only the reached segment is hot")
		for i in n:
			var leg=wire[i+3]
			check(Vector2(leg[0],leg[1]).distance_to(locked[i][0])<=.72 and Vector2(leg[2],leg[3]).distance_to(locked[i][1])<=.72,"same endpoints on the client")
			check(absf(G.age_of(h,i)-leg[4]*.001)<=.00051,"millisecond timing in snapshot")
		p.immune=0.
		p.stun=0.
		p.pos=locked[-1][0].lerp(last[1],.56)
		while not h.salvo.is_empty() and s.tick<600:advance(s)
		check(hits.size()==prior+1,"cannot double-hit on crossing legs of one pulse")
		check(h.step==wave+1,"one passage consumes one beat")
	check(h.dead and live(s).is_empty(),"all mirrors leave together after final afterglow")
	check(absf(h.age-h.mirror_at-(n-1)*G.HOP-G.HOLD-G.AFTER)<=D.STEP+.0001,"last segment completes before expiry")
	advance(s,608-s.tick)
	check(h.step==2 and live(s).is_empty() and s.pieces.is_empty(),"two volleys then no stray mirror, bolt or hit")
	check(s.rng.state==rng,"mirror layout and path leave the combat RNG alone")

func unbreakable(side):
	var s=arena(side)
	var p=s.pilots[side]
	var h=s.pieces[0]
	var n=live(s).size()
	var cues=[]
	s.cue.connect(func(k,_lane,_at,_info):cues.append(k))
	# No health, no body collision and no hit registration, even before landing.
	for q in live(s):
		check(q.is_mirror() and q.max_hp==0 and q.hp==0,"no durability")
		s._hit(q,9999,p,0)
		check(not q.dead and q.flash==0. and not s._huntable(q,side),"cannot break or hunt in flight")
	advance(s,63)
	var old=h.salvo.duplicate(true)
	for q in live(s):
		check(not s._huntable(q,side),"not a pet target, even after landing")
		for kind in [D.SHOT,D.SWORD,D.FAN,D.FOX,D.STAMP,D.SOUND,D.CINDER,D.BLAST,D.RELIC]:
			var shot=s.make(side,kind,q.pos)
			shot.radius=60.
			shot.damage=999
			shot.age=.23
			shot.variant=D.SUNDER if kind==D.RELIC else D.ANVIL
			shot.style=R.FORGE
			if kind==D.CINDER:shot.casting_id=81
			if kind==D.RELIC:shot.step=1
			s._collide(shot)
			check(not shot.dead and shot.hits.is_empty() and not q.dead and q.flower_hits==null,"intangible to "+str(kind))
			shot.dead=true
		var basic=s.make(side,D.SHOT,q.pos)
		basic.style=R.SWORD
		basic.radius=15.
		s._collide(basic)
		check(not basic.dead and basic.hits.is_empty(),"sword passes through the face")
		# A live target overlapping a mirror must still be hit by the very same shot.
		var dummy=s.make(side,D.FOE,q.pos)
		dummy.scale_hp(5)
		s._collide(basic)
		check(basic.dead and dummy.hp==3 and not q.dead,"target behind mirror still takes damage")
		dummy.dead=true
	s._sweep(p)
	check(p.cleared==0 and p.score==0 and p.energy==0 and h.salvo==old,"bomb cannot interrupt warning or farm score")
	check(not cues.has(&"glass_break") and not cues.has(&"shatter"),"no false shatter cue")
	advance(s)
	var board=B.snapshot(s,true,side)
	check(board.pieces.size()==n and board.pieces[0][6].size()==n+3,"preserve complete path on the phone")
	advance(s,142)
	check(h.step==1 and h.salvo.size()==n and live(s).size()==n,"next pulse uses every face")
	# Two arrays with different timers continue to fire on opposite lanes.
	s=arena(side)
	advance(s,93)
	h=s.pieces[0]
	p=s.pilots[side]
	p.pos=h.pos
	s.summon(p)
	advance(s,90)
	check(not h.dead and h.step==1 and p.hp==5-G.POWER and p.score==0 and s.manifestation(side)!=null,"both arrays survive and light still strikes")
	s=arena(side)
	advance(s,94)
	p=s.pilots[side]
	h=s.pieces[0]
	p.pos=h.pos
	var pair=[REST,REST]
	pair[side]={"bomb":true,"fire":false}
	s.advance(pair)
	check(p.guarded() and p.hp==5 and not h.dead,"bomb guards immediately without early sweep")
	advance(s,D.CONTACT[p.hero]-1)
	check(not h.dead and p.hp==5,"guard while the beam crosses the player")
	advance(s)
	check(live(s).size()==n and h.step==1 and p.hp==5 and p.score==0 and p.cleared==0,"on contact the sweep leaves every mirror in place")
	advance(s,608-s.tick)
	check(h.step==2 and live(s).is_empty() and p.score==0,"normal expiry after both volleys")
	s=arena(side)
	h=s.pieces[0]
	advance(s,55)
	p=s.pilots[side]
	p.pos=h.pos
	advance(s,39)
	var cut=s.make(side,D.SHOT,h.pos)
	cut.style=R.SWORD
	cut.radius=11.
	advance(s)
	check(not h.dead and not cut.dead and h.step==1 and p.hp==5-G.POWER and h.mirror_caught,"shooting the hub on the exact firing tick cannot cancel light")
	# Continuous normal fire and a full first volley, all six defending heroes.
	for hero in 6:
		s=D.new(hero if side==0 else R.FORGE,hero if side==1 else R.FORGE,1,904)
		s.waves=false
		s.summon(s.pilots[1-side])
		h=s.pieces[0]
		p=s.pilots[side]
		p.hp=99
		p.pos.x=h.target.x
		pair=[REST,REST]
		pair[side]={"fire":true}
		for i in 601:s.advance(pair)
		check(h.step==2 and p.score==0 and live(s).is_empty(),"all volleys survive sustained fire from "+str(hero))

func _initialize():
	layouts()
	for side in 2:
		for ticket in range(103,135):routes(side,ticket)
		unbreakable(side)
	print("Glass ",checked," checks, ",failures," errors. 4/5/6 ",totals," min spacing ",gap)
	quit(1 if failures else 0)
