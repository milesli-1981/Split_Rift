extends RefCounted
## 鉴光阵. World-space geometry and the damage clock are identical in live
## games, replays, the preview and browser snapshots. No rendering nodes here.
const PASSES=2
const FIRST=1.57
const WARNING=.81
const HOP=.146
const GROW=.103
const HOLD=.211
const AFTER=.123
const RADIUS=9.
const POWER=2
const OPEN=.61
const NORTH=108.
const SOUTH=873.

# Derive a private stream. Neither debris nor a spectator seek changes spawns.
static func stream(seed_:int,cast:int,beat:int)->RandomNumberGenerator:
	var r=RandomNumberGenerator.new()
	r.seed=(seed_ & 0x7fffffff)*1289+cast*3371+(beat+3)*881
	return r

static func layout(seed_:int,cast:int,avoid:Vector2)->PackedVector2Array:
	var r=stream(seed_,cast,-1)
	var total=r.randi_range(4,6)
	var points=PackedVector2Array([Vector2(r.randf_range(186.,614.),r.randf_range(153.,204.))])
	var flank=1 if r.randf()>.5 else -1
	# Stagger opposite banks, with one optional inner relic. Pick the best
	# of several legal positions to keep the lower half and centre playable.
	for i in range(1,total):
		var best=-INF
		var chosen=Vector2.ZERO
		for attempt in 22:
			var x=400.+flank*r.randf_range(117.,317.)
			var y=r.randf_range(275.,512.) if i<=2 else r.randf_range(531.,794.)
			if i==5:
				x=r.randf_range(246.,554.)
				y=r.randf_range(318.,731.)
			var pt=Vector2(x,y)
			var distance=pt.distance_to(avoid)+38.
			for other in points:distance=minf(distance,other.distance_to(pt))
			var merit=minf(distance,224.)+r.randf_range(.0,27.)
			if merit>best:
				best=merit
				chosen=pt
		points.append(chosen.round())
		flank=-flank
	return points

static func location(start:Vector2,target:Vector2,age:float,slot:int)->Vector2:
	var u=clampf((age-slot*.049)/(.34 if slot==0 else .361),.0,1.)
	var arc=sin(PI*u)*(57. if slot%2 else -57.)
	return start.lerp(target,1.-pow(1.-u,2.2))+Vector2(arc,-absf(arc)*.48)

static func exit_point(start:Vector2,aim:Vector2)->Vector2:
	var v=start.direction_to(aim)
	if v==Vector2.ZERO:v=Vector2.DOWN
	var s=2000.
	for i in 2:
		if absf(v[i])<.00001:continue
		var lo=7. if i==0 else NORTH
		var hi=793. if i==0 else SOUTH
		s=minf(s,((hi if v[i]>.0 else lo)-start[i])/v[i])
	return start+v*s

# After A-B-C-D the only unused links form C-A-D-B. Hand off the
# source pulse to another stationary mirror so even four faces can do it.
static func _routes(nodes:Array,old:Array,path:Array,out:Array):
	var i=path.size()
	if i==nodes.size():
		out.append(path)
		return
	for q in nodes:
		if path.has(q):continue
		if not old.is_empty():
			if (i<2 or i==nodes.size()-1) and old[i]==q.uid:continue
			# The same link traversed backwards draws the same line.
			if i and absi(old.find(path[-1].uid)-old.find(q.uid))==1:continue
		_routes(nodes,old,path+[q],out)

static func plan(hub,shards:Array,aim:Vector2,seed_:int):
	var r=stream(seed_,hub.uid,hub.step)
	var chosen=[]
	var score=-INF
	var nodes=[hub]+shards
	var routes=[]
	_routes(nodes,hub.mirror_route,[hub] if hub.mirror_route.is_empty() else [],routes)
	var old_exit_pos=Vector2.ZERO
	for node in nodes:
		if not hub.mirror_route.is_empty() and node.uid==hub.mirror_route[-1]:old_exit_pos=node.pos
	for path in routes:
		var value=r.randf_range(.0,140.)
		var a:Vector2=path[0].pos
		var previous=Vector2.ZERO
		for i in path.size():
			var b:Vector2=path[i+1].pos if i+1<path.size() else exit_point(a,aim)
			var axis=a.direction_to(b)
			if not hub.mirror_route.is_empty():
				var normal=(axis-previous).normalized()
				value+=165.*(1.-absf(normal.dot(path[i].mirror_normal)))
				if i==path.size()-1:
					value+=520.*absf(axis.cross(old_exit_pos.direction_to(aim)))
			if i>0:
				var dot=previous.dot(axis)
				if dot>.72 or dot<-.966:value-=430.
				value+=95.*(1.-absf(dot+.36))
			value+=.24*minf(577.,a.distance_to(b))
			if i==path.size()-1:value+=minf(282.,a.distance_to(aim))
			for other in nodes:
				if other.pos==a or other.pos==b:continue
				if Geometry2D.get_closest_point_to_segment(other.pos,a,b).distance_squared_to(other.pos)<67.*67.:value-=710.
			previous=axis
			a=b
		if value>score:
			score=value
			chosen=path
	hub.mirror_route=chosen.map(func(face):return face.uid)
	hub.salvo=[]
	hub.mirror_at=hub.next_hit
	hub.mirror_caught=false
	for i in chosen.size():
		var node=chosen[i]
		var a:Vector2=node.pos
		var b:Vector2=chosen[i+1].pos if i+1<chosen.size() else exit_point(a,aim)
		var dir=a.direction_to(b)
		var incoming:Vector2=chosen[i-1].pos.direction_to(a) if i else -dir
		# The mirror's normal bisects the incoming and reflected directions.
		var normal=(dir-incoming).normalized()
		if normal==Vector2.ZERO:normal=dir.orthogonal()
		node.mirror_from=node.mirror_normal.angle()
		node.mirror_turn=node.age
		node.mirror_normal=normal
		node.mirror_pulse=hub.mirror_at+i*HOP
		hub.salvo.append([a,b,node.uid,chosen[i+1].uid if i+1<chosen.size() else 0])

# Rotate during the warning only. Screen Y points down, local Y points up.
static func facing(q)->float:
	return lerp_angle(q.mirror_from,q.mirror_normal.angle(),smoothstep(.0,minf(.35,WARNING*.85),q.age-q.mirror_turn))

static func age_of(hub,i:int)->float:
	return hub.age-hub.mirror_at-i*HOP

static func reach(t:float)->float:
	return clampf(t/GROW,.0,1.)

static func live(t:float)->bool:
	return t>=.0 and t<=HOLD

static func danger(hub,pos:Vector2,hurt:float)->bool:
	for i in hub.salvo.size():
		var t=age_of(hub,i)
		if not live(t):continue
		var line=hub.salvo[i]
		var end:Vector2=line[0].lerp(line[1],reach(t))
		var pt=Geometry2D.get_closest_point_to_segment(pos,line[0],end)
		if pt.distance_squared_to(pos)<(RADIUS+hurt)*(RADIUS+hurt):return true
	return false

# Choose an escape using only already visible tell segments.
static func evade(hub,at:Vector2,preferred:Vector2,speed:float)->Vector2:
	var goal=preferred
	var best=-INF
	for j in range(-1,18):
		var dir=at.direction_to(preferred) if j<0 else Vector2.RIGHT.rotated(j*TAU/18.)
		var option=preferred if j<0 else at+dir*154.
		option=option.clamp(Vector2(52.,191.),Vector2(748.,814.))
		var safe=150.
		for i in hub.salvo.size():
			var delay=-age_of(hub,i)
			if delay< -HOLD:continue
			var ray=hub.salvo[i]
			var sample=at.move_toward(option,speed*maxf(.0,delay+.052))
			var near=Geometry2D.get_closest_point_to_segment(sample,ray[0],ray[1])
			safe=minf(safe,sample.distance_to(near))
		var value=minf(87.,safe)-option.distance_to(preferred)*.043-at.distance_to(option)*.024
		if value>best:
			best=value
			goal=option
	return goal
