extends SceneTree
## Exercise real last hits, both lane transforms, grazing contacts,
## cancellation, dodges, ordinary charge attacks and mid-flight seeks.
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Tape=preload("res://rift/game/tape.gd")
const Board=preload("res://rift/network/board.gd")
const STILL={"fire":false}
var checks=0
var errors=0
var duration=0
var seed_=716

func check(ok,label):
	checks+=1
	if ok:return
	errors+=1
	if errors<=12:printerr("FAIL ",label," seed ",seed_)

func _initialize():
	for side in 2:
		for x in [48.,405.,752.]:
			for y in [115.,453.,814.]:
				for tx in [46.,427.,754.]:
					for ty in [143.,688.,825.]:
						stationary(side,Vector2(x,y),Vector2(tx,ty))
						direct(side,Vector2(x,maxf(y,143.)),Vector2(tx,ty))
		# Real spawn height, both lower corners, and asymmetric near-wall shots.
		for y in [143.,710.,D.BOTTOM]:
			direct(side,Vector2(400.,y),Vector2(400.,y))
			direct(side,Vector2(754.,y),Vector2(46.,y))
		charged(side)
		direct_defense(side)
		avoid(side)
		cleanse(side)
		playback(side)
		intercept(side)
		ordinary(side)
	print("Twin flowers ",checks," checks, longest contact ",duration," ticks, errors ",errors)
	quit(int(errors>0))

func make_pair(side,origin,aim,before=false):
	seed_+=1
	var s=D.new(R.BRIDE,R.BRIDE,1,seed_)
	s.waves=false
	var p=s.pilots[side]
	s.pilots[1-side].pos=aim
	var ember=s.make(side,D.RETURN,origin)
	ember.scale_hp(3)
	ember.rally=3
	ember.owner=1-side
	ember.style=R.SWORD
	s._hit(ember,2,p,0)
	check(ember.hp==1 and s.pieces.size()==1,"no partial conversion")
	var shot=s.make(side,D.SHOT,origin)
	shot.style=R.BRIDE
	if before:return s
	s.advance([STILL,STILL])
	check(s.pieces.size()==2 and ember.dead and shot.dead,"one exploded fireball, two pieces")
	check(p.score==250 and p.sent==1 and p.conversions==1 and p.ex_count==1 and p.returns==0,"one purchase and one score")
	return s

func stationary(side,origin,aim):
	var s=make_pair(side,origin,aim)
	var pair=s.pieces.duplicate()
	var victim=s.pilots[1-side]
	var normal=1. if side==0 else -1.
	var released=[]
	s.extra_release.connect(func(lane,hero):released.append([lane,hero]))
	var hits=[]
	s.cue.connect(func(k,lane,_at,info):
		if k==&"hurt":hits.append([lane,info.amount])
		if k in [&"aim",&"land"]:check(false,"no second aim or overhead gate"))
	for j in 2:
		var q=pair[j]
		check(q.twin_flower() and q.side==victim.side and q.owner==side and q.variant==2*j-1,"actual owned wings")
		check(q.pos==q.home and q.home+Vector2(normal*D.WIDTH,0.)==origin,"both birth centres are the exact impact")
		check(q.target.distance_to(aim)<34. and q.target!=aim,"small miss radius")
		check(not D.contact(victim,q) and not q.flower_live(),"safe before departure")
		check(q.flower_at(q.bloom_time()).is_equal_approx(q.start),"opened in place")
		check(q.cross(1.).is_equal_approx(q.target),"pass through the snapshot")
		var m=q.flower_at(lerpf(q.bloom_time(),q.flight,.58))
		var edge=q.start.lerp(q.target,(m.x-q.start.x)/(q.target.x-q.start.x))
		check((m.y-edge.y)*q.variant>=-.01,"upper and lower curves stay on their own sides")
		var prev=q.start
		for i in range(1,31):
			var x=q.flower_at(lerpf(q.bloom_time(),q.flight,i/30.))
			check((x.x-prev.x)*normal>0 and x.y>=104. and x.y<=847.,"monotone cross-screen arc within the playfield")
			prev=x
	for k in range(1,172):
		s.advance([STILL,STILL])
		if k==30:
			check(pair[0].pos.distance_to(pair[1].pos)>115.,"readable spacing before launch")
			check(pair[0].opening_age()>.34 and pair[1].opening_age()>.34,"both corollas opened here")
		if not pair[0].flower_live() and not pair[1].flower_live():
			check(victim.hp==5,"no premature damage")
		if s.pieces.is_empty():
			duration=maxi(duration,k)
			break
	check(released==[[side,R.BRIDE]],"single launch accent from the sender")
	check(hits==[[1-side,3]] and victim.hp==2 and s.pilots[side].hp==5,"both may touch, only one actual damage event")
	check(s.pieces.is_empty(),"no remnants after a stationary hit")

func avoid(side):
	var s=make_pair(side,Vector2(401,513),Vector2(407,722))
	var paths=[]
	for q in s.pieces:paths.append([q.uid,q.target,q.phase,q.flight])
	var cmd=[STILL,STILL]
	cmd[1-side]={"move":Vector2.UP,"fire":false}
	var passed=0
	for k in 325:
		s.advance(cmd if k<49 else [STILL,STILL])
		for q in s.pieces:
			check(paths.has([q.uid,q.target,q.phase,q.flight]),"no tracking")
			if q.age>q.flight:passed+=1
	check(passed>3 and s.pieces.is_empty() and s.pilots[1-side].hp==5,"moving away dodges both, misses exit")

func cleanse(side):
	var s=make_pair(side,Vector2(401,513),Vector2(407,722))
	var cmd=[STILL,STILL]
	cmd[1-side]={"bomb":true,"fire":false}
	s.advance(cmd)
	for k in 104:s.advance([STILL,STILL])
	check(s.pilots[1-side].hp==5 and s.pilots[1-side].cleared==2 and s.pieces.is_empty(),"bomb clears both in-flight objects")

func intercept(side):
	var s=make_pair(side,Vector2(400,560),Vector2(651 if side==0 else 149,553))
	var q=s.pieces[0]
	for k in 112:
		if q.flower_live() and q.pos.distance_to(q.target)>176.:
			s.pilots[1-side].pos=q.pos
			s.advance([STILL,STILL])
			check(q.dead and s.pilots[1-side].hp==2 and q.transit>0.,"collision along the curve before the locked point")
			return
		s.advance([STILL,STILL])
	check(false,"no intercept sample")

func playback(side):
	var s=make_pair(side,Vector2(366,591),Vector2(389,707),true)
	var tape=Tape.new(s)
	var want={}
	for k in 95:
		tape.record(s,STILL,STILL,s.time)
		s.advance([STILL,STILL])
		want[k+1]=snapshot(s)
	for k in [17,46,59,80,5,69,93,77,53]:
		tape.seek(s,k)
		check(snapshot(s)==want[k],"seeking reproduces the pair, wake and timing")

func snapshot(s):
	var rows=[s.pilots[0].hp,s.pilots[1].hp,s.rng.state,Board.snapshot(s,true)]
	for q in s.pieces:rows.append([q.uid,q.pos,q.target,q.home,q.age,q.flower_thread(.43)])
	return rows

func ordinary(side):
	var s=D.new(R.BRIDE,R.BRIDE,1,seed_)
	s.waves=false
	s.cast(s.pilots[side],3)
	var extras=s.pieces.filter(func(q):return q.kind==D.EXTRA)
	check(extras.size()==2,"rank three still sends two gate escorts")
	for q in extras:
		check(not q.twin_flower() and not q.reflected_extra and q.target.y==D.ENTRY_Y,"ordinary gate independent of final return")
		check(D.extra_path(q,.5).y>q.start.y,"normal charge retains the downward trajectory")

# Tier two uses the same clock for the flower centre, the red cord, contact
# and the LAN warning. It is a pair of sends, never a converted fireball.
func direct(side,origin,aim):
	var s=D.new(R.BRIDE,R.BRIDE,1,seed_)
	s.waves=false
	var p=s.pilots[side]
	var rival=s.pilots[1-side]
	p.pos=origin
	rival.pos=aim
	var releases=[]
	s.extra_release.connect(func(lane,hero):releases.append([lane,hero]))
	var events=[]
	s.cue.connect(func(kind,lane,_at,info):
		if kind==&"hurt":events.append([lane,info.amount])
		if kind==&"aim" or (kind==&"land" and info.kind==D.EXTRA):check(false,"no gate for the direct pair"))
	s.cast(p,2)
	var pair=s.pieces.filter(func(q):return q.kind==D.EXTRA)
	check(pair.size()==2 and p.sent==4 and p.ex_count==2 and p.conversions==0,"two direct plus two fireballs")
	check(releases==[[side,R.BRIDE]],"one silk accent on departure")
	if pair.size()!=2:return
	check(pair[0].bloom_time()==.0 and is_equal_approx(pair[1].flight-pair[0].flight,6.*D.STEP),"leader on release, follower six frames later")
	check(pair[0].cast_bow.length()>pair[1].cast_bow.length() and pair[0].cast_bow.dot(pair[1].cast_bow)>.0,"one sweep, two arcs")
	var sign_x=1. if side==0 else -1.
	for q in pair:
		check(q.twin_flower() and not q.reflected_extra and q.owner==side and q.side==1-side,"normal charge ownership")
		check(q.pos==q.home and q.start==q.home and q.home+Vector2(sign_x*D.WIDTH,0.)==origin,"starts on the character")
		check(q.target==aim and q.cross(1.).is_equal_approx(aim),"both through the exact snapshot")
		check(q.opening_age()>.0 and not q.flower_live() and q.radius==34.,"visible at the throw, no hit on the sender")
		var prev=q.pos
		var distance=.0
		for k in range(1,49):
			var pt=q.flower_at(lerpf(q.bloom_time(),q.flight,k/48.))
			check((pt.x-prev.x)*sign_x>.0 and pt.y>=143.-.01 and pt.y<=840.,"bounded charge arc in either lane")
			var xfrac=(pt.x-q.home.x)/(q.target.x-q.home.x)
			var chord_y=lerpf(q.home.y,q.target.y,xfrac)
			if k<48:check(pt.y>chord_y,"drifting bloom always hangs below the chord, even at the foot of the screen")
			distance=maxf(distance,pt.distance_to(Geometry2D.get_closest_point_to_segment(pt,q.home,aim)))
			prev=pt
		check(distance>8.,"visibly off the chord")
		if origin.y==aim.y:
			var mid=(q.flight+q.bloom_time())*.5
			var low=q.flower_at(mid)
			check(low.y>aim.y+8. and low.y>q.flower_at(mid-.09).y and low.y>q.flower_at(mid+.09).y,"dip once and float back up")
			check(q.heading(.3).y>.0 and q.heading(.85).y<.0,"depart downwards and reach the target on the rise")
			if origin==Vector2(400.,710.):
				var sag=low.y-origin.y
				check((sag>88. and sag<114.) if q.variant<0 else (sag>44. and sag<68.),"two distinct shallow sweeps at default altitude")
				var dx0=absf(q.flower_at(mid+.035).x-low.x)
				var dx1=absf(q.flower_at(q.flight-.035).x-q.target.x)
				check(dx0<dx1 and dx0>.7*dx1,"ease gently through the low point without stopping")
		check(q.heading(.999).dot(q.heading(1.001))>.99,"continuous tangent through the locked point")
	# Isolate the two flower contacts from later, ordinary ember hits.
	s.pieces=pair.duplicate()
	for k in 120:
		s.advance([STILL,STILL])
		for q in s.pieces:check(q.pos.is_equal_approx(q.flower_at(q.age)),"actual motion matches the sampled curve")
		if s.pieces.is_empty():break
	check(s.pieces.is_empty() and p.hp==5 and rival.hp==2 and events==[[1-side,3]],"a stationary target takes one damage event")
	check(releases.size()==1,"no borrowed break sound mid-arc")

func charged(side):
	var s=D.new(R.BRIDE,R.BRIDE,1,seed_)
	s.waves=false
	var p=s.pilots[side]
	p.energy=30
	var tape=Tape.new(s)
	var frames={}
	var origin=Vector2.ZERO
	var aim=Vector2.ZERO
	for k in 228:
		var cmd=[STILL,STILL]
		if k<144:cmd[side]={"fire":false,"hold":true}
		if k==145:cmd[side]={"fire":false,"move":Vector2.LEFT}
		if k>145 and k<184:
			cmd[side]={"fire":false,"move":Vector2.RIGHT}
			cmd[1-side]={"fire":false,"move":Vector2.UP}
		tape.record(s,cmd[0],cmd[1],s.time)
		s.advance(cmd)
		if k==143:check(p.tier==2,"actual second chime")
		if k==145:
			origin=p.pos
			aim=s.pilots[1-side].pos
			check(p.energy==10 and p.casts==1 and p.sent==4,"ordinary charge cost and release")
			var sender=Board.snapshot(s,true,side).pieces
			var buds=sender.filter(func(row):return row[1]==&"sent" and row.size()>7 and row[7] is Array and row[7].size()==9)
			check(buds.size()==2,"LAN shows the pair at the source")
			for row in buds:check(Vector2(row[2],row[3]).distance_to(origin)<1. and row[7][4]==0,"no converted cyan flame")
		if k>=145 and k<201:
			for q in s.pieces:
				if q.kind!=D.EXTRA:continue
				check(q.target==aim and (q.home+Vector2(D.WIDTH*(1-2*side),0.)).is_equal_approx(origin),"locked after both pilots move")
		if k==165:
			var receiver=Board.snapshot(s,true,1-side).pieces
			var traces=receiver.filter(func(row):return row[1]==D.EXTRA)
			check(traces.size()==2,"LAN incoming flowers")
			for row in traces:
				check(row[5]==0 and row[7][4]==0 and row[7][6].size()==7 and row[7][7].size()>1,"curved warning and silk without a gate")
		if k in [143,145,149,163,176,197,217]:frames[s.tick]=snapshot(s)
	check(s.pilots[1-side].hp==5,"moving out of the fixed path dodges the charge")
	for k in [198,150,218,146,164,144,177]:
		tape.seek(s,k)
		check(snapshot(s)==frames[k],"real charge seek through both arcs")

func direct_defense(side):
	for bomb in [false,true]:
		var s=D.new(R.BRIDE,R.BRIDE,1,seed_)
		s.waves=false
		var rival=s.pilots[1-side]
		s.cast(s.pilots[side],2)
		s.pieces=s.pieces.filter(func(q):return q.kind==D.EXTRA)
		if bomb:
			var cmd=[STILL,STILL]
			cmd[1-side]={"bomb":true,"fire":false}
			s.advance(cmd)
			for k in 86:s.advance([STILL,STILL])
			check(rival.hp==5 and rival.cleared==2 and s.pieces.is_empty(),"bomb clears both charge flowers")
		else:
			var leader=s.pieces[0]
			for k in 75:
				if leader.flower_live() and leader.pos.x>50. and leader.pos.x<D.WIDTH-50.:
					rival.pos=leader.pos
					break
				s.advance([STILL,STILL])
			s.advance([STILL,STILL])
			check(leader.dead and leader.transit>.0 and rival.hp==2,"interception on arc before the destination")
