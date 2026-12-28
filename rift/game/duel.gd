extends RefCounted
## Fixed 60 Hz duel. Both lanes use local 800 x 900 screen units. Presentation
## consumes snapshots and cues only. Never advance damage from a render callback.
const R = preload("res://rift/game/roster.gd")
const STEP = 1.0 / 60.0
const WIDTH = 800.0
const LIMIT = 120.0
const BOMB_TIME = 3.0
const QIN_INTERVAL = .165
const STREAK_TIME = 1.5
# A blast inherits its parent's generation, never the owner's timed combo.
# Siblings share a damage tier. The count can continue past the power cap.
const BLAST_CAP = 5
const FIRST_BLAST = 3
const BLAST_BONUS_STEP = 50

static func blast_damage(layer:int)->int:
	return FIRST_BLAST+clampi(layer-1,0,BLAST_CAP-1)

static func blast_bonus(layer:int)->int:
	return BLAST_BONUS_STEP*clampi(layer-1,0,BLAST_CAP-1)

const HURT_RADIUS = 12.0
const SKY = 86.0
const BOTTOM = 825.0
const FOE = &"foe"
const SHOT = &"shot"
const ORB = &"orb"
const RETURN = &"return"
# A fireball can bounce three times. Breaking that third return ends
# the volley at the point of contact and creates the hitter's signature.
const LAST_RETURN = 3
const ENTRY_Y = 115.
const FLIGHT_TIME = [.73,.64,.56,.48]
const FALL_SPEED = [292.,345.,400.,465.]
const FALL_ACCEL = [360.,437.,530.,620.]
const BASE_RADIUS = 27.
const RADIUS_GAIN = 5.
const EXTRA = &"ex"
const FIEND = &"fiend"
const MOON = &"moon"
const BOSS = &"boss"
const BOLT = &"bolt"
const WINDUP = .46
const PERIOD = 1.28
const LAST_VOLLEY = 9.1
# Lane pixels per second before the sword peak's temporary multiplier.
const SHOT_SPEED = 800.
const SWORD_SHOT_SPEED = 1000.
const SWORD_INITIAL = 600.
const SWORD_ACCELERATION = 3600.
const SWORD_LIMIT = 1500.
const PURSUIT_SPEED = 900.
const VOLLEY_SPEED = 480.
const PEAK_SPEED = 1.30
const BLAST = &"blast"
const SWORD = &"sword"
const FLYING_SWORDS = [SHOT, SWORD, EXTRA, BOLT]
const FAN = &"fan"
# The parasol travels with its silk already loosening. When the canopy
# unfurls, two, three or five ribbons cut above the stationary barrier.
const SILK_SPREAD=[[],[-1.,1.],[-1.,1.,0.],[-1.,1.,-.5,.5,0.]]
const SILK_TIME=.48
const SILK_RADIUS=29.
const CANOPY=[0.,125.,142.,157.]
const FLYING=[0.,71.,85.,96.]
const STAMP = &"stamp"
const FOX = &"fox"
const WHEEL = &"wheel"
const ARROW = &"arrow"
const SOUND = &"sound"
const COIN = &"coin"

# Cosmetic only. No extra area hit or damage, and no random draw.
signal extra_release(lane:int,hero:int)
signal bomb_accent(lane:int,hero:int,beat:int)
# Frames of the draw, contact, follow-through and return of the spirit.
const ACCENTS=[[23,47,54,105],[7,21,47,88],[21,31,45,62],[12,23,34,76],[14,36,47,72],[18,27,40,62]]
# The guard starts immediately. Resolve the sweep on the authored contact
# beat, once, in simulation time. Keep the cue for the input separate.
const CONTACT=[54,47,31,34,36,40]
const SWEEPABLE=[FOE,MOON,ORB,RETURN,EXTRA,BOLT]
signal paper_struck(lane:int, point:Vector2)
signal cue(kind: StringName, lane: int, pos: Vector2, info: Dictionary)

class Pilot:
	var side: int
	var hero: int
	var pos = Vector2(400,710)
	var move = Vector2.ZERO
	# One short ring of fixed-step samples per pilot. The view reads these
	# to reconstruct a curved wake, even after a seek or skipped render.
	# The course never participates in aiming, damage or wave scheduling.
	const MEMORY=112
	# Distance, lateral lean, air speed, altitude. Only lean responds to
	# input. The ground and the flight rhythm are independent of the stick.
	var course=Vector4(.0,.0,.0,.96)
	var flight_ticks=0
	var bearings:Array[Vector4]=[]
	var track:Array[Vector2]=[]
	var cursor=-1
	var cruise=Vector2.ZERO

	# A leg has its own arrival, target and point of maximum speed. Waypoints
	# are part of the replay snapshot, never part of the combat RNG stream.
	var flight_key:int
	var leg=Vector4.ZERO # start tick, end tick, departure, arrival
	var leg_number=0
	var shelf=0
	var bias=.0
	var head_up=false

	# Per waypoint: minimum and maximum duration, then altitude band.
	const DEPARTURE=[
		[
			Vector4(.37,.64,.889,.927),Vector4(1.77,2.03,.038,.062),
			Vector4(1.59,2.27,.072,.123),Vector4(1.24,1.75,.41,.60),
			Vector4(1.17,1.74,.195,.323),Vector4(2.01,2.83,.915,.964),
			Vector4(2.91,5.19,.754,.894)],
		[
			Vector4(.78,1.11,.067,.133),Vector4(1.68,2.24,.792,.937),
			Vector4(2.04,3.73,.66,.767),Vector4(1.58,2.17,.261,.374),
			Vector4(1.22,1.99,.39,.581),Vector4(1.26,1.71,.042,.104),
			Vector4(1.42,2.99,.127,.236)]]

	func _next_leg():
		var dice=RandomNumberGenerator.new()
		dice.seed=flight_key^(leg_number*104729+side*786433)
		var target:float
		var span:float
		bias=dice.randf_range(-.38,.38)
		var from=leg.w
		# The opening takes one pilot down the quay and the other above it.
		# A shallow lift over the first crossing leads back into the channel.
		if leg_number<DEPARTURE[side].size():
			var waypoint:Vector4=DEPARTURE[side][leg_number]
			span=dice.randf_range(waypoint.x,waypoint.y)
			target=dice.randf_range(waypoint.z,waypoint.w)
			head_up=side==1
		elif shelf>0:
			# Stay in this band, sometimes skimming a second stretch of
			# water before climbing, sometimes spending longer above the roofs.
			shelf-=1
			target=clampf(from+dice.randf_range(-.119,.119),.035,.965)
			span=dice.randf_range(1.24,4.39)
		elif dice.randf()<.37 and (from>.71 or from<.29):
			# Break up long climbs with a shoulder of intermediate height.
			target=dice.randf_range(.362,.653)
			span=dice.randf_range(1.33,2.57)
			shelf=dice.randi_range(0,1)
		else:
			target=dice.randf_range(.766,.965) if head_up else dice.randf_range(.035,.233)
			head_up=not head_up
			span=dice.randf_range(1.42,3.48)
			shelf=dice.randi_range(0,2)
		span=maxf(span,absf(target-from)*2.13)
		leg=Vector4(leg.y,leg.y+roundi(span*60.),from,target)
		leg_number+=1

	func _height()->float:
		if flight_ticks>leg.y:_next_leg()
		var u=(flight_ticks-leg.x)/(leg.y-leg.x)
		u+=bias*u*(1.-u)
		return lerpf(leg.z,leg.w,smoothstep(.0,1.,u))

	func fly():
		flight_ticks+=1
		var h=_height()
		var sink=(course.w-h)*60.
		course.w=h
		course.y=lerpf(course.y,move.x,.142)
		var rush=clampf(.115+.811*(1.-h)+.247*sink,.09,1.)
		course.z=lerpf(course.z,rush,.091)
		course.x+=(171.+61.*course.z)*STEP
		cursor=(cursor+1)%MEMORY
		if bearings.size()<MEMORY:
			bearings.append(course)
			track.append(pos)
		else:
			bearings[cursor]=course
			track[cursor]=pos

	func at_age(frames:int)->int:
		return posmod(cursor-frames,MEMORY)

	var hp = 5
	var energy = 0
	var bombs = 2
	var bombs_cast = 0
	var fever = 0.0
	var immune = 0.0
	var stun = 0.0
	var hurt = 0.0
	var chain = 0
	var streak = 0.0
	var best = 0
	var streak_depth = 0
	var streak_bonus = 0
	var best_depth = 0
	var bonus_score = 0
	var kills = 0
	var returns = 0
	var conversions = 0
	var sent = 0
	var casts = 0
	var bosses = 0
	var ex_count = 0
	var rapid_returns = 0
	var return_timer = 0.0
	# Group nearby launches into alternating centre and flank attacks.
	var volley_tick = -1000
	var next_ember = 0
	var volley_slot = 0
	var volley_hand = 1
	var volley_x = 400.
	var reply_tick = -1000
	var reply_slot = 0
	var reply_x = 400.
	var idle_fire = 0.0
	var charging = false
	# The meter stops at the available tier. The three blades keep circling
	# on simulation time, including across a replay seek and the release pose.
	var focus_tick = 0
	var charge = 0.0
	var tier = 0
	var cooldown = 0.0
	var cast_age = 10.0
	# Physical prop clock, independent of the most recent attack button.
	var parasol_pose = 10.0
	var cast_level = 0
	var fire_timer = 0.0
	var recoil = 0.0
	var blast_age = 10.0
	var blast_origin=Vector2.ZERO
	# A single visual echo, saved with the pilot so a seek can reconstruct
	# the flight. It is neither a collectible nor a requirement for X.
	var soul_start=-1
	var soul_arrival=-1
	var soul_ready=0
	var soul_from=Vector2.ZERO
	var soul_mask=0
	var soul_umbrella=false
	var soul_handoff=10.
	var cleared=0
	var purge_sites=PackedVector2Array()
	func winding()->bool:
		return blast_age < CONTACT[hero]*STEP-.000001

	func guarded()->bool:
		# 180 frames including the press. Avoid a 181st frame from float drift.
		return blast_age<BOMB_TIME-0.000001

	var last_dir = 1
	var think = 0.0
	var intent = Vector2.ZERO
	var hold_ai = 0.0
	var next_ai = 2.6
	var score = 0
	var ko_by = &""
	func _init(id:int, character:int,route_key:=1):
		side = id
		hero = character
		flight_key=route_key
		course.w=.103 if side else .956
		leg.w=course.w
		_next_leg()
	func limit() -> int:
		return maxi(1, energy / 10)
	func meter() -> float:
		return charge / R.CHARGE[hero]
	func held_time(now:int) -> float:
		var elapsed=(now-focus_tick)*STEP
		return elapsed if charging else maxf(.0,elapsed-STEP-cast_age)

class Piece:
	var uid: int
	var side: int
	var kind: StringName
	var pos: Vector2
	var start: Vector2
	var target = Vector2.ZERO
	var velocity = Vector2.ZERO
	# Keep a blade's launch point fixed when the peak appears or breaks.
	# The accumulated offset preserves distance already covered at earlier rates.
	var sword_rate = 1.
	var sword_offset = Vector2.ZERO
	var age = 0.0
	var life = 15.0
	var radius = 20.0
	var hp = 1
	var max_hp = 1
	var style = 0
	var variant = 0
	var owner = 0
	var damage = 1
	var armor = false
	var flash = 0.0
	var dead = false
	var step = 0
	var chain = 0
	var swept = false
	var reflected_extra = false
	var rally = 0
	# A nonzero ordinate marks a committed descending arc. Unscripted
	# fixtures, the slow lesson and hand-placed practice shots can fly straight.
	var fall_to = Vector2.ZERO
	var next_hit = 0.0
	var phase = 0.0
	var hits = {}
	var salvo = []
	# The return can be brought forward. The silk shade has its own
	# expiry and remains attached to this one damage registry.
	var fan_home = 0.
	func parasol_time()->float:
		var wait=maxf(.0,fan_home-R.FIRST_RECALL-R.RECALL_SPAN)
		return minf(age,.962)+maxf(.0,age-.962-wait)
	func fan_back()->bool:
		return age+.000001>=fan_home
	var transit = 0.0
	var flight = 0.0
	var home = Vector2.ZERO
	func _init(id:int, lane:int, k:StringName, point:Vector2):
		uid = id
		kind = k
		if k==RETURN:rally=1
		side = lane
		owner = lane
		pos = point
		start = point
	# Count bounces, not individual hits on the core. A two-bead ball
	# gives the opponent the final shot if sent back. Three is ours.
	func shots_left(hero:int)->int:
		return ceili(float(hp)/basic_power(hero))

	static func basic_power(hero:int)->int:
		return 2 if hero==R.SWORD else 1

	func offers_finish()->bool:
		return kind==RETURN and rally==LAST_RETURN-1

	func can_convert()->bool:
		return kind==RETURN and rally==LAST_RETURN

	func scale_hp(amount:int):
		hp = amount
		max_hp = amount
	func set_sword_rate(rate:float):
		if rate==sword_rate:return
		var previous=velocity
		velocity*=rate/sword_rate
		if kind==BOLT:
			sword_offset+=(previous-velocity)*age
		elif kind==EXTRA and transit<=0. and age>.40:
			sword_offset+=(previous-velocity)*(age-.40)
		sword_rate=rate
	# An EX locks onto the receiver after it arrives. That must not change
	# the endpoint used for the final tangent of the cross-field flight.
	func gate()->Vector2:
		return start if kind==EXTRA and step>0 and transit<=.0 else target

	func flight_curve()->Vector2:
		var dest=gate()
		var a=(2.*home.y+dest.y-660.)/3.
		var b=(home.y+2.*dest.y-660.)/3.
		if kind in [ORB,RETURN] or reflected_extra:
			a=maxf(233.,a)
			b=maxf(dest.y,b)
		return Vector2(a,b)

	func cross(t:float) -> Vector2:
		var curve=flight_curve()
		var dest=gate()
		return Vector2(lerpf(home.x,dest.x,t),bezier_interpolate(home.y,curve.x,curve.y,dest.y,t))

	func heading(t:float)->Vector2:
		var curve=flight_curve()
		var dest=gate()
		return Vector2(dest.x-home.x,bezier_derivative(home.y,curve.x,curve.y,dest.y,t)).normalized()

	# Both the entry brush and the descending fire use this exact curve.
	# End the turn above the receiver. The last stretch cannot follow a dodge.
	func ember_at_y(y:float)->Vector2:
		if fall_to.y<=.0:return Vector2(target.x,y)
		var u=smoothstep(target.y,fall_to.y,y)
		return Vector2(lerpf(target.x,fall_to.x,u),y)

	func ember_at(t:float)->Vector2:
		return ember_at_y(target.y+t*(FALL_SPEED[rally]+.5*FALL_ACCEL[rally]*t))

	func time_to_y(y:float)->float:
		# Positive root of the same constant-acceleration descent. A straight
		# practice shot has zero acceleration. Never forecast beyond a hit.
		var d=maxf(.0,y-pos.y)
		var v=maxf(1.,velocity.y)
		if fall_to.y<=.0:return d/v
		return 2.*d/(v+sqrt(v*v+2.*FALL_ACCEL[rally]*d))

	func fall(t:float):
		pos=ember_at(t)
		var u=clampf((pos.y-target.y)/(fall_to.y-target.y),.0,1.)
		var dy=FALL_SPEED[rally]+FALL_ACCEL[rally]*t
		var dx=6.*u*(1.-u)*(fall_to.x-target.x)/(fall_to.y-target.y)
		velocity=Vector2(dx*dy,dy)

var pilots: Array[Pilot] = []
var pieces: Array[Piece] = []
var tick = 0
var time = 0.0
var outcome = -1 # 0/1 winner, 2 draw
var difficulty = 1
var practice = false
var touring = false
var passive = false
var waves = true
var next_wave = 0.35
var wave = 0
var formation_start = 0
var last_id = 0
var moon_sent = false
var death_sent = false
var rng = RandomNumberGenerator.new()
var sim_seed: int
var ended_by = &""
var _pending: Array[Piece] = []
var _stepping = false

func _init(left=0, right=1, level=1, match_seed=1):
	sim_seed = match_seed
	rng.seed = match_seed
	pilots = [Pilot.new(0,left,match_seed),Pilot.new(1,right,match_seed)]
	difficulty = clampi(level,0,2)

func make(lane:int, kind:StringName, point:Vector2) -> Piece:
	last_id += 1
	var item = Piece.new(last_id, lane, kind, point)
	if _stepping:
		_pending.append(item)
	else:
		pieces.append(item)
	return item

func tell(kind:StringName, side:int, where:Vector2, info:Dictionary = {}):
	cue.emit(kind, side, where, info)

# A summon can be pending on the cast tick. Resolve the owner once before
# movement so a retiring peak affects every blade on the same fixed step.
func peak_owner(next_step:bool=false)->int:
	var dt=STEP if next_step else .0
	for q in pieces:
		if q.kind==BOSS and q.style==R.SWORD and not q.dead and q.age+dt<=q.life:
			return q.owner
	for q in _pending:
		if q.kind==BOSS and q.style==R.SWORD and not q.dead:return q.owner
	return -1

static func base_shot_speed(hero:int)->float:
	return SWORD_SHOT_SPEED if hero==R.SWORD else SHOT_SPEED

static func charge_speed(age:float)->float:
	return minf(SWORD_LIMIT,SWORD_INITIAL+maxf(.0,age)*SWORD_ACCELERATION)

func shot_rate(side:int)->float:
	return PEAK_SPEED if pilots[side].hero==R.SWORD and peak_owner()==side else 1.

func advance(inputs:Array):
	if outcome >= 0:
		return
	tick += 1
	time = tick * STEP
	_stepping = true
	if waves:
		_schedule()
	for i in 2:
		_pilot(pilots[i], inputs[i])
		pilots[i].fly()
	var boosted=peak_owner(true)
	for item in pieces:
		if item.dead: continue
		if item.style==R.SWORD and item.kind in FLYING_SWORDS:
			item.set_sword_rate(PEAK_SPEED if item.owner==boosted else 1.)
		var dt=STEP
		if item.age>=0. and item.kind in SWEEPABLE and pilots[item.side].winding():
			dt*=.22
		item.age += dt
		item.flash = maxf(0,item.flash - STEP)
		if item.age < 0.0: continue
		if item.transit > 0:
			item.transit = maxf(0,item.transit - dt)
			item.pos = item.cross(1.0 - item.transit/item.flight)
			if item.transit <= 0:
				item.age = 0
				item.start = item.target
				tell(&"land",item.side,item.pos,{"kind":item.kind})
			continue
		if item.age > item.life or (item.kind==FAN and item.step==1 and item.age+.000001>=item.life):
			item.dead = true
			continue
		match item.kind:
			FOE, MOON, FIEND, COIN: _fly(item)
			ORB, RETURN, EXTRA, BOLT: _hazard(item,dt)
			BOSS: _boss(item)
			_: _weapon(item)
		if item.pos.y > 985 or item.pos.y < -365 or item.pos.x < -145 or item.pos.x > 945:
			item.dead = true
	# Resolve hits after all movement, friendly hits first. A last-frame
	# reflection takes precedence over taking damage from the same orb.
	for item in pieces:
		if item.dead or item.age < 0 or item.transit>0: continue
		if item.kind in [SHOT,SWORD,FAN,FOX,ARROW,SOUND,STAMP,BLAST]:
			_collide(item)
	for item in pieces:
		if item.dead or item.age < 0 or item.transit>0: continue
		if item.kind==EXTRA and item.age<.40:continue
		if item.kind in [FOE, ORB, RETURN, EXTRA, FIEND, BOLT, BOSS, COIN]:
			var p = pilots[item.side]
			if p.winding() and item.kind in SWEEPABLE:continue
			if contact(p,item):
				if item.kind == COIN:
					p.bombs = mini(3, p.bombs+1)
					tell(&"pickup",p.side,p.pos)
				elif item.kind == FIEND:
					# It still pierces ordinary post-hit grace. During a bomb it
					# stays alive, vulnerable only to a chain explosion.
					if p.guarded():continue
					_hurt(p, 99, item.kind)
				else:
					_hurt(p, 1 if item.kind == FOE else 3, item.kind)
				if item.kind != BOSS:
					item.dead = true
	_stepping = false
	var keep = 0
	for item in pieces:
		if not item.dead:
			pieces[keep] = item
			keep += 1
	pieces.resize(keep)
	pieces.append_array(_pending)
	_pending.clear()
	if practice:
		for p in pilots:
			p.hp = 5
			p.bombs = 2
			p.energy = 30
	elif pilots[0].hp <= 0 or pilots[1].hp <= 0:
		_finish(0 if pilots[0].hp>0 else (1 if pilots[1].hp>0 else 2), &"ko")
	elif time >= LIMIT:
		var a = pilots[0]
		var b = pilots[1]
		var diff = a.hp - b.hp
		if diff == 0: diff = a.score - b.score
		_finish(0 if diff>0 else (1 if diff<0 else 2), &"time")
	for p in pilots:
		if p.soul_start<0:continue
		if outcome>=0 or tick>p.soul_arrival+36:
			p.soul_start=-1
		elif tick==p.soul_arrival-25:
			tell(&"soul_latch",p.side,p.pos)
		elif tick==p.soul_arrival:
			tell(&"soul_home",p.side,p.pos)
		elif tick==p.soul_arrival+9:
			tell(&"soul_shut",p.side,p.pos)

static func contact(p:Pilot,o:Piece) -> bool:
	# The forward point and pommel of the pursuer are live, not its light.
	var at=o.pos
	if o.kind==EXTRA and o.style==R.SWORD:
		var axis=o.velocity.normalized()
		at=Geometry2D.get_closest_point_to_segment(p.pos,o.pos-33.*axis,o.pos+33.*axis)
	return p.pos.distance_squared_to(at)<(o.radius+HURT_RADIUS)**2

func _finish(who:int, why:StringName):
	outcome = who
	ended_by = why
	tell(&"end",0,Vector2.ZERO,{"result":who})

func _pilot(p:Pilot, cmd:Dictionary):
	p.fever = maxf(0,p.fever-STEP)
	p.immune = maxf(0,p.immune-STEP)
	if p.immune<0.000001:p.immune=.0
	p.hurt = maxf(0,p.hurt-STEP)
	p.cooldown = maxf(0,p.cooldown-STEP)
	p.return_timer = maxf(0,p.return_timer-STEP)
	p.streak = maxf(0,p.streak-STEP)
	p.recoil = maxf(0,p.recoil-STEP)
	p.blast_age += STEP
	p.cast_age += STEP
	if p.hero==R.BRIDE:p.parasol_pose+=STEP
	p.idle_fire += STEP
	if p.streak<=0:
		p.chain=0
		p.streak_depth=0
		p.streak_bonus=0
	if p.return_timer<=0: p.rapid_returns = 0
	# The panic input has priority over hit stun, normal fire and charging.
	var burst:bool=cmd.get("bomb",false) and p.bombs>0 and p.blast_age>CONTACT[p.hero]*STEP+.000001 and p.hp>0
	if p.stun>0 and not burst:
		p.stun = maxf(0, p.stun - STEP - (0.09 if cmd.get("shake",false) else 0.0))
		p.move = Vector2.ZERO
		p.pos.y = minf(BOTTOM,p.pos.y+STEP*maxf(0,p.hurt-0.24)*470)
		return
	if practice and passive and p.side==1:
		p.move=Vector2.ZERO
		p.charging=false
		p.tier=0
		p.charge=0.
		p.cast_level=0
		return
	var move:Vector2 = cmd.get("move",Vector2.ZERO)
	p.move = move.limit_length()
	if touring:
		# A close view of the same plane. Coast a few pixels when changing
		# direction, without moving the camera or changing altitude.
		p.cruise=p.cruise.lerp(p.move,.144)
		p.pos+=p.cruise*Vector2(267.,156.)*STEP
		p.pos=p.pos.clamp(Vector2(122.,424.),Vector2(678.,605.))
	else:
		p.pos += p.move * R.SPEED[p.hero] * STEP
	p.pos = p.pos.clamp(Vector2(46,143),Vector2(WIDTH-46,BOTTOM))
	if abs(p.move.x)>0.03: p.last_dir = int(sign(p.move.x))
	if burst:
		_bomb(p)
	elif p.blast_age<1.81:
		var frame=roundi(p.blast_age/STEP)
		if frame==CONTACT[p.hero]:_sweep(p)
		var beat=ACCENTS[p.hero].find(frame)
		if beat>=0:bomb_accent.emit(p.side,p.hero,beat)
	var held:bool = cmd.get("hold",false)
	if held and p.cooldown<=0:
		if not p.charging:
			p.charging = true
			p.focus_tick = tick - 1
			tell(&"focus",p.side,p.pos)
		var interval:float = R.CHARGE[p.hero]
		p.charge = minf(interval*p.limit(),p.charge+STEP)
		var n = mini(p.limit(),floori(p.meter()+0.0001))
		if n>p.tier:
			p.tier = n
			tell(&"tier",p.side,p.pos,{"level":n})
	elif p.charging:
		p.charging = false
		if p.tier>0:
			p.cast_level = p.tier
			p.cast_age = 0
			p.cooldown = R.RECOVERY[p.hero]
			p.fire_timer = 0.18
			p.idle_fire = 0
			p.casts += 1
			if p.tier>=2: p.energy = maxi(0,p.energy-10*p.tier)
			tell(&"release",p.side,p.pos,{"level":p.tier})
		p.tier = 0
		p.charge = 0
	if p.cast_level>0 and p.cast_age+0.00001>=R.RELEASE[p.hero]:
		cast(p, p.cast_level)
		p.cast_level = 0
	if not p.charging and p.cast_level==0:
		p.fire_timer -= STEP
		# The controller decides whether to request a shot. Bots and older
		# scripted commands default to continuous fire. Silence accrues no shots.
		if not cmd.get("fire",true):
			p.fire_timer=maxf(.0,p.fire_timer)
		elif p.fire_timer<=0:
			p.fire_timer += R.FIRE[p.hero]
			var shot = make(p.side,SHOT,p.pos+Vector2.UP*25)
			shot.style = p.hero
			shot.sword_rate=shot_rate(p.side)
			shot.velocity = Vector2.UP*(base_shot_speed(p.hero)*shot.sword_rate)
			shot.radius = 15 if p.hero == R.SWORD else 10
			shot.life = 1.2
			p.recoil = 0.13
			p.idle_fire = 0
			tell(&"shoot",p.side,shot.pos)
	elif p.charging:
		# A brief cancelled charge must not skip the weapon's fire interval.
		p.fire_timer=maxf(.0,p.fire_timer-STEP)
	else:
		p.fire_timer = 0

func _bomb(p:Pilot):
	# The departing procession owns the prop from the very first frame.
	p.soul_handoff=(tick-p.soul_arrival)*STEP if p.soul_start>=0 else 10.
	p.soul_start=-1
	p.bombs-=1
	p.idle_fire=.0
	p.stun=.0
	p.hurt=.0
	p.blast_age=.0
	p.blast_origin=p.pos
	p.immune=BOMB_TIME
	p.cleared=0
	p.purge_sites=PackedVector2Array()
	# The ordinal is part of each checkpoint. Voice selection must not
	# consume combat randomness or change after a spectator seeks.
	p.bombs_cast+=1
	tell(&"bomb",p.side,p.pos,{"hero":p.hero,"cleared":0,"ordinal":p.bombs_cast-1})

func _sweep(p:Pilot):
	# Publish a new array. Replay checkpoints may still reference the empty one.
	var sites=PackedVector2Array()
	# Resolve the threats already committed to this lane, including inbound
	# warnings. Hidden future waves, friendly shots and pickups survive.
	for obj in pieces:
		if obj.side!=p.side or obj.dead or obj.age<.0:continue
		match obj.kind:
			FOE,MOON:
				obj.armor=false
				_hit(obj,100,p,0,true)
			ORB,RETURN,EXTRA,BOLT:
				obj.dead=true
			BOSS:
				_hit(obj,8,p,0)
				if not obj.dead:continue
			_:continue
		p.cleared+=1
		if sites.size()<32:
			sites.append(obj.target if obj.transit>.0 else obj.pos)
	p.purge_sites=sites
	tell(&"sweep",p.side,p.pos,{"hero":p.hero,"cleared":p.cleared})

func _hurt(p:Pilot, damage:int, source:StringName):
	if practice and passive:return
	if p.guarded() or (p.immune>0 and source!=FIEND):return
	p.hp = maxi(0,p.hp-damage)
	p.ko_by = source
	p.stun = 1.0
	p.hurt = 0.58
	p.immune = 2.5
	p.charging = false
	p.charge = 0
	p.tier = 0
	p.cast_age = 10
	p.cast_level = 0
	p.hold_ai = 0
	tell(&"hurt",p.side,p.pos,{"amount":damage,"fatal":p.hp<=0})

func cast(p:Pilot, lv:int):
	var lane = p.side
	tell(&"cast",lane,p.pos,{"level":lv,"hero":p.hero})
	match p.hero:
		R.SWORD:
			for j in [0,-1,1]:
				var x = clampf(p.pos.x+95*j,30,770)
				var sword = make(lane,SWORD,Vector2(x,p.pos.y-12))
				sword.variant = j
				sword.radius = 48
				sword.age = -absf(j)*0.08
				sword.damage = 6
				sword.life = 1.15
		R.BRIDE:
			var fan = make(lane,FAN,p.pos)
			fan.style=R.BRIDE
			fan.variant=lv
			fan.velocity = Vector2.UP*600
			fan.radius = 30
			fan.damage = 4
			fan.life=.5+R.PARASOL_SECONDS[lv]
			fan.fan_home=fan.life
			p.parasol_pose=.0
		R.SEAL:
			for j in 5:
				var pt = p.pos + Vector2([0,-110,110,-57,57][j], -110-j*95)
				var stamp = make(lane,STAMP,pt.clamp(Vector2(70,112),Vector2(730,800)))
				stamp.variant = j
				stamp.age = -j*0.107
				stamp.radius = 117
				stamp.damage = 5
				stamp.life = 0.60
		R.BEAST:
			for j in 4:
				var fox = make(lane,FOX,p.pos)
				fox.velocity = Vector2.UP.rotated((j-1.5)*0.46)*640
				fox.radius = 28
				fox.damage = 4
				fox.age = -j*0.07
				fox.variant = j
				fox.life = 1.12
		R.FORGE:
			for d in [-1,1]:
				var wheel = make(lane,WHEEL,p.pos + Vector2(d*74,-26))
				wheel.pos.x = clampf(wheel.pos.x,36,764)
				wheel.variant = d
				wheel.life = 1.25
				wheel.next_hit = 0.06 if d==1 else 0.13
		R.QIN:
			for j in 3:
				var note = make(lane,SOUND,p.pos)
				note.velocity = Vector2.UP*680
				note.variant = j
				note.age = -QIN_INTERVAL*j
				note.life = 1.32
				note.damage = 3
	if lv>=2:
		for j in range(2):
			send(p,EXTRA,p.pos,j*2-1)
		if lv==2:
			for j in [-1,1]: send(p,ORB,p.pos,j)
		else:
			summon(p)

static func silk_launch(i:int)->float:
	return .116+(i/2)*.085

# Both the collision tips and the trailing fabric sample this curve.
# Pilot position after release has no influence on the path.
static func silk_point(origin:Vector2,level:int,i:int,u:float)->Vector2:
	var k:float=SILK_SPREAD[level][i]
	var reach:float=[0.,10.,98.,173.][level]
	var rise=clampf(origin.y-104.,16.,342.)
	var near_top=1.-smoothstep(30.,170.,rise)
	var bow=sin(PI*u)
	var dx=k*(lerpf(51.,reach+near_top*134.,u)+38.*bow)
	dx+=13.*sin(TAU*u)*bow*(1.-.74*absf(k))
	var dy=-lerpf(minf(34.,rise*.38),rise,u)
	return Vector2(clampf(origin.x+dx,14.,WIDTH-14.),maxf(SKY+4.,origin.y+dy))

func _canopy(q:Piece):
	var level=clampi(q.variant,1,3)
	if q.step==0:
		q.radius=lerpf(30.,FLYING[level],smoothstep(.0,.115,q.age))
		if q.age<.5 and q.pos.y>145.:return
		q.velocity=Vector2.ZERO
		q.pos.y=maxf(120,q.pos.y)
		q.step=1
		q.phase=q.age
		q.life=q.age+R.PARASOL_SECONDS[level]
		q.fan_home=q.life
		tell(&"unfurl",q.side,q.pos,{"level":level})
	var p:Pilot=pilots[q.side]
	# Do not unlock a second pole. A deliberate new charge or the bomb
	# recalls the solid umbrella, leaving a soul imprint in place. Tap
	# fire never shortens a hold. Replays store this exact recall tick.
	if not q.fan_back():
		if p.charge>=.21 or p.blast_age<.556:
			q.fan_home=minf(q.fan_home,maxf(R.FIRST_RECALL,q.age)+R.RECALL_SPAN)
		p.parasol_pose=q.parasol_time()
	# One short warning, on the field clock. An early recall leaves the
	# ward active, and therefore must not play the expiry sound.
	if roundi((q.life-q.age)/STEP)==27:
		tell(&"soul_fade",q.side,q.pos,{"level":level})
	var age=q.age-q.phase
	q.radius=lerpf(FLYING[level],CANOPY[level],smoothstep(.0,.16,age))
	q.salvo.clear()
	if age>.8:return
	for i in SILK_SPREAD[level].size():
		var t=(age-silk_launch(i))/SILK_TIME
		if t>=.0 and t<=1.:q.salvo.append(silk_point(q.pos,level,i,t))

func _weapon(q:Piece):
	match q.kind:
		SWORD:
			q.velocity.y = -charge_speed(q.age)*q.sword_rate
		FAN:
			_canopy(q)
		STAMP:
			if q.step==0 and q.age>=0.22:
				q.step = 1
				tell(&"thunder",q.side,q.pos)
		FOX:
			var target = _prey(q)
			if target:
				var desired = q.pos.direction_to(target.pos)
				q.velocity = q.velocity.rotated(clampf(q.velocity.angle_to(desired),-0.12,0.12))
		WHEEL:
			if q.step<6 and q.age>=q.next_hit:
				var arrow = make(q.side,ARROW,q.pos)
				arrow.velocity = Vector2.UP.rotated(q.variant*(0.22-0.108*q.step))*950
				arrow.style = R.FORGE
				arrow.damage = 3
				arrow.radius = 20
				arrow.life = 1
				q.next_hit += 0.16
				q.step += 1
				tell(&"launch",q.side,q.pos)
		SOUND:
			q.radius = minf(290,70+q.age*210)
			if q.step==0:
				q.step = 1
				tell(&"strum",q.side,q.pos,{"note":q.variant})
		BLAST:
			q.radius = q.phase*smoothstep(0,0.17,q.age)
	q.pos += q.velocity*STEP

func _prey(q:Piece):
	var best = null
	var dist = 1200.0
	for obj in pieces:
		if obj.side!=q.side or obj.dead or obj.age<0 or obj.transit>0 or obj.pos.y<SKY: continue
		if obj.kind not in [FOE,ORB,RETURN,BOSS] or q.hits.has(obj.uid): continue
		var d = q.pos.distance_to(obj.pos)
		if d<dist:
			dist = d
			best = obj
	return best

func _collide(q:Piece):
	if q.kind == STAMP and (q.age<0.22 or q.age>0.37): return
	if q.kind == BLAST and q.age>0.24: return
	for obj in pieces:
		if q.dead: return
		if obj.dead or obj.side!=q.side or obj.age<0 or obj.transit>0: continue
		if obj.kind not in [FOE,MOON,FIEND,ORB,RETURN,BOSS,BOLT] or obj.pos.y < SKY-15: continue
		if obj.kind==FIEND and q.kind!=BLAST: continue
		if obj.kind==BOLT and q.kind==SHOT: continue
		if q.hits.get(obj.uid,-1.0)>q.age: continue
		var v:Vector2 = obj.pos-q.pos
		var hit = v.length_squared() < (obj.radius+q.radius)**2
		if q.kind==SWORD:
			hit = absf(v.x)<obj.radius+q.radius and v.y>=-obj.radius-42 and v.y<obj.radius+minf(180,q.age*630)
		elif q.kind==SOUND:
			hit = absf(v.x)<q.radius+obj.radius and absf(v.y-0.0011*v.x*v.x)<obj.radius+14
		elif q.kind==FAN and not hit:
			# The tips share the umbrella's hit registry. Crossing five
			# strands on the same tick must never deal five hits.
			for tip in q.salvo:
				if obj.pos.distance_squared_to(tip)<(obj.radius+SILK_RADIUS)**2:
					hit=true
					break
		if not hit: continue
		q.hits[obj.uid] = q.age + (0.30 if q.kind==FAN else 5.0)
		var power:int = q.damage
		# The sword fires less frequently but can split two-hit enemies in one stroke.
		if q.kind == SHOT and obj.kind in [FOE,ORB,RETURN,BOSS]:
			power = maxi(power,Piece.basic_power(q.style))
		if q.kind==SHOT and q.style==R.SEAL:
			paper_struck.emit(q.side,obj.pos)
		_hit(obj,power,pilots[q.side],q.chain)
		if q.kind in [SHOT,ARROW]: q.dead = true
		if q.kind==FOX:
			q.step += 1
			if q.step>=2: q.dead = true

func _break_ember(o:Piece,hitter:Pilot):
	# o.owner is the previous striker. Only the attack that removes the
	# remaining HP pays out. The owner, weapon, score and direction all
	# come from the same pilot, including when a blast breaks several.
	var finish=o.can_convert()
	hitter.score+=250
	if finish:hitter.conversions+=1
	else:hitter.returns+=1
	var count=LAST_RETURN if finish else o.rally+1
	# The renderer can retire this exact plume even if a blast breaks
	# several overlapping fireballs on the same tick.
	tell(&"reflect",hitter.side,o.pos,{"pursuit":finish,"rally":count,"hero":hitter.hero,"target":1-hitter.side,"ember_id":o.uid})
	send(hitter,EXTRA if finish else RETURN,o.pos,0,o)
	if o.kind==RETURN:
		hitter.rapid_returns+=1
		hitter.return_timer=.8
		if hitter.rapid_returns>=3:
			hitter.rapid_returns=0
			summon(hitter)

func _beckon(p:Pilot,o:Piece):
	if p.hero!=R.BRIDE or p.side!=o.side or p.guarded() or p.hp<=0:return
	if tick<p.soul_ready or o.age<0. or not Rect2(8.,68.,784.,821.).has_point(o.pos):return
	# Admit the first visible death in a group. Vary the breathing space
	# between processions without consuming combat RNG or spawning a Piece.
	p.soul_start=tick
	p.soul_from=o.pos
	p.soul_mask=o.variant
	# Record this once. Turning or recalling a parasol during the flight
	# must not suddenly change which path the departed mask took.
	p.soul_umbrella=false
	for q in pieces:
		if q.kind==FAN and q.side==p.side and not q.dead and q.age>=.0 and q.pos.distance_squared_to(o.pos)<186.*186.:
			p.soul_umbrella=true
			break
	p.soul_arrival=tick+clampi(36+roundi(.048*o.pos.distance_to(p.pos)),42,74)
	p.soul_ready=tick+183+posmod(o.uid*37+o.variant*23,87)

func _hit(o:Piece, amount:int, p:Pilot, depth:int, swept=false):
	if o.dead:return
	if o.kind in [ORB,RETURN] and (o.side!=p.side or o.transit>.0):return
	if o.armor:
		o.armor = false
		tell(&"break",p.side,o.pos)
		return
	if o.kind==FIEND:
		if o.phase>0: return
		o.phase = 0.9
		_transfer(o,1-p.side,Vector2(pilots[1-p.side].pos.x,155))
		tell(&"banish",p.side,o.home)
		return
	o.hp -= amount
	o.flash = 0.095
	if o.hp>0:
		if o.kind in [ORB,RETURN]:
			tell(&"hit",p.side,o.pos,{"target":o.kind,"remaining":o.shots_left(p.hero),"rally":o.rally})
		else:
			tell(&"hit",p.side,o.pos,{"target":o.kind})
		return
	o.dead = true
	match o.kind:
		ORB, RETURN:
			_break_ember(o,p)
		BOSS:
			p.score += 1500
			p.energy = mini(30,p.energy+6)
			tell(&"shatter",p.side,o.pos,{"style":o.style})
		BOLT:
			tell(&"hit",p.side,o.pos,{"target":BOLT})
		FOE, MOON:
			if o.kind==MOON:
				p.fever = 10
				tell(&"fever",p.side,o.pos)
			elif not swept:
				_beckon(p,o)
			p.kills += 1
			p.energy = mini(30,p.energy+(4 if p.fever>0 else 2))
			p.chain += 1
			p.best = maxi(p.best,p.chain)
			p.streak = STREAK_TIME
			var b = make(p.side,BLAST,o.pos)
			b.swept = swept
			b.life = 0.39
			b.chain = depth+1
			b.phase = 103+mini(6,b.chain)*6
			b.damage = blast_damage(b.chain)
			var bonus=blast_bonus(b.chain)
			p.streak_depth=maxi(p.streak_depth,b.chain)
			p.streak_bonus+=bonus
			p.best_depth=maxi(p.best_depth,b.chain)
			p.bonus_score+=bonus
			p.score += 100+mini(15,p.chain-1)*25+bonus
			tell(&"pop",p.side,o.pos,{"chain":p.chain,"power":b.phase,"depth":b.chain,"damage":b.damage,"bonus":bonus})
			if p.fever>0 or (p.chain>=4 and p.chain%2==0):
				var orb=send(p,ORB,o.pos)
				# Preserve the size of the source, with a little more weight
				# for a deeper blast. The hot core is the real hit radius.
				orb.radius=BASE_RADIUS+clampf(o.radius-20.,.0,6.)+mini(4,b.chain-1)
			if o.variant==3:
				var coin = make(p.side,COIN,o.pos)
				coin.radius = 26
				coin.velocity = Vector2.DOWN*190

func _transfer(o:Piece, target_side:int, dest:Vector2):
	o.side = target_side
	o.flight = 0.83
	if o.kind in [ORB,RETURN] or o.reflected_extra:
		o.flight=FLIGHT_TIME[mini(LAST_RETURN,o.rally)]
	o.transit = o.flight
	o.home = o.pos + Vector2(WIDTH*(1-2*target_side),0)
	o.pos = o.home
	o.target = dest

func _flank(x:float,slot:int,hand:int,gap:float)->float:
	# Move the outside wing in by one place when fighting near either wall.
	if slot==0:return .0
	if x<48.+gap:return slot*gap
	if x>752.-gap:return -slot*gap
	return gap*(hand if slot==1 else -hand)

func _aim_ember(p:Pilot, receiver:Pilot, o:Piece, scatter:float)->float:
	# Snapshot once, including at most a small lead. No queries of the
	# defender's position once the telegraph is on screen.
	var aim=clampf(receiver.pos.x+receiver.move.x*42.,46.,754.)
	var bias=scatter/170.
	var hand=1 if bias>=.0 else -1
	var offset=0.
	var curve=hand*(96.+29.*absf(bias))
	if o.kind==ORB and o.variant==0:
		p.volley_slot=0 if tick-p.volley_tick>61 else (p.volley_slot+1)%3
		p.volley_tick=tick
		if p.volley_slot==0:
			p.volley_x=aim
			p.volley_hand=hand
		else:
			aim=p.volley_x
			offset=_flank(aim,p.volley_slot,p.volley_hand,128.)
			curve=signf(offset)*minf(132.,.42*absf(offset)+44.)
	elif o.variant!=0:
		# Two charge projectiles close from opposite sides of the rupture.
		aim=clampf(aim,150.,650.)
		offset=87.*o.variant
		curve=103.*o.variant
		bias=.0
	elif o.kind==RETURN:
		# A single burst can turn several embers around on the same tick.
		# Keep each one legible and leave a gap between the hot cores.
		p.reply_slot=0 if tick-p.reply_tick>20 else (p.reply_slot+1)%3
		p.reply_tick=tick
		if p.reply_slot==0:p.reply_x=aim
		aim=p.reply_x
		offset=_flank(aim,p.reply_slot,1,148.)
		curve=(hand if p.reply_slot==0 else signf(offset))*(86.+12.*o.rally)
	var x=clampf(aim+offset+bias*15.,48.,752.)
	if x+curve<58. or x+curve>742.:curve=-curve
	o.fall_to=Vector2(x,clampf(receiver.pos.y-160.,363.,573.))
	o.velocity=Vector2.DOWN*FALL_SPEED[o.rally]
	return clampf(x+curve,58.,742.)

func send(p:Pilot, kind:StringName, where:Vector2, variant=0, bounced:Piece=null):
	var other = pilots[1-p.side]
	var obj = make(p.side,kind,where)
	obj.style = p.hero
	obj.variant = variant
	var spread= rng.randf_range(-170,170) if variant==0 else 122.0*variant
	var x=clampf(other.pos.x*0.60 + 160 + spread, 72,728)
	obj.radius = 21
	obj.scale_hp(3)
	if bounced:
		obj.reflected_extra=kind==EXTRA
		obj.rally=bounced.rally if obj.reflected_extra else bounced.rally+1
	if kind in [ORB,RETURN]:
		obj.radius=BASE_RADIUS+obj.rally*RADIUS_GAIN
		if bounced:obj.radius=clampf(bounced.radius+RADIUS_GAIN,obj.radius,obj.radius+10.)
		x=_aim_ember(p,other,obj,spread)
	if kind==EXTRA:
		p.ex_count += 1
		obj.radius = [30,34,33,25,31,28][p.hero]
		obj.life = 4
		x = clampf(other.pos.x + (variant if variant!=0 else rng.randf_range(-1,1))*160,70,730)
		obj.velocity = Vector2.DOWN*320
	p.sent += 1
	_transfer(obj,other.side,Vector2(x,ENTRY_Y))
	if kind==ORB and variant==0:
		# Spread a fever burst over a short interval without holding back
		# normal sends, the paired charge, or a live return.
		var stagger=clampi(p.next_ember-tick,0,22)
		p.next_ember=tick+stagger+5
		obj.flight+=stagger*STEP
		obj.transit=obj.flight
	tell(&"send",p.side,where,{"kind":kind,"at":obj.target})
	return obj

## A path sampled by both the moving threat and its warning. All positions are
## absolute in a lane. A seeking fox can only signal its initial bearing.
static func extra_path(o:Piece,t:float) -> Vector2:
	t=maxf(.0,t)
	match o.style:
		R.SWORD:return o.start+o.sword_offset+o.velocity*t
		R.BRIDE:return o.start+Vector2(76*sin(t*5),318*t)
		R.SEAL:return o.start+o.velocity*minf(t,.88)+Vector2.DOWN*maxf(.0,t-1.22)*547
		R.BEAST:return o.start+o.velocity*1.26*t
		R.FORGE:
			var v=o.start+o.velocity*t*1.20
			v.x=764.-absf(fposmod(v.x-36.,1456.)-728.)
			return v
		R.QIN:return o.start+Vector2(115*sin(4.5*t)*sin(2.0*t),398*t)
	return o.start

static func bolt_path(origin:Vector2,velocity:Vector2,style:int,variant:int,t:float)->Vector2:
	var pt=origin+velocity*t
	if style==R.QIN:pt.x+=sin(5.*t)*42.*variant
	elif style==R.BRIDE:pt.x+=sin(3.87*t)*27.*variant
	elif style==R.SEAL:pt.y+=104.*t*t
	return pt

func _hazard(o:Piece,dt:float=STEP):
	var p=pilots[o.side]
	if o.kind==EXTRA:
		if o.step==0:
			o.step=1
			o.target=p.pos
			if o.style==R.SWORD:
				# Forecast a small lead once, then keep the bearing fixed.
				# Paired blades cross high and land on opposite flanks.
				o.target.x=clampf(p.pos.x+68.*p.move.x-108.*o.variant,31.,769.)
				o.target.y=maxf(o.target.y,245.)
			var speed=PURSUIT_SPEED*o.sword_rate if o.style==R.SWORD else 370.
			o.velocity=o.pos.direction_to(o.target)*speed
			if o.velocity.length_squared()<.001:o.velocity=Vector2.DOWN*speed
			tell(&"aim",o.side,o.pos,{"to":o.target,"hero":o.style})
		var moment=1.62 if o.style==R.SEAL else .40
		if o.age>=moment and o.age-dt<moment:
			extra_release.emit(o.side,o.style)
		if o.age<.40:return
		var t=o.age-.40
		if o.style==R.BEAST:
			if t<.62:
				var dir=o.pos.direction_to(p.pos)
				o.velocity=o.velocity.rotated(clampf(o.velocity.angle_to(dir),-.022*dt/STEP,.022*dt/STEP))
			o.pos+=o.velocity*dt*1.26
		else:o.pos=extra_path(o,t)
		return
	if o.kind==BOLT:
		o.pos=bolt_path(o.start+o.sword_offset,o.velocity,o.style,o.variant,o.age)
		return
	if o.fall_to.y>.0:
		o.fall(o.age)
		return
	o.pos+=o.velocity*dt

func summon(p:Pilot):
	p.bosses += 1
	var counter = false
	for q in pieces + _pending:
		if q.kind==BOSS and not q.dead:
			q.dead = true
			counter = counter or q.side==p.side
			tell(&"shatter",q.side,q.pos,{"style":q.style})
	if counter:
		for q in pieces + _pending:
			if q.kind==BOLT: q.dead = true
		tell(&"counter",p.side,p.pos)
		return
	var boss = make(1-p.side,BOSS,Vector2(400,-30))
	boss.owner = p.side
	boss.style = p.hero
	boss.radius = 53
	boss.scale_hp(17)
	boss.life = 10
	boss.next_hit = 1.35
	tell(&"summon",boss.side,Vector2(400,180),{"hero":p.hero})

static func _boss_at(t:float)->Vector2:
	return Vector2(400.+sin(t*1.67)*218.,lerpf(-30,181,smoothstep(.0,.74,t))+sin(t*3.)*12.-maxf(.0,t-LAST_VOLLEY)*340.)

## Lock each volley before release so its marks match even if the player
## sidesteps. The tuple layout is [origin, velocity, variant]. On straight
## sword paths variant selects the blade, on curves it encodes polarity.
func _pattern(q:Piece):
	q.salvo.clear()
	var src=_boss_at(q.next_hit)
	var odd=q.step%2
	var target=pilots[q.side].pos
	var aim=src.direction_to(target)
	if aim.y<.38:aim=Vector2.DOWN
	var sign_=1-2*odd
	match q.style:
		R.SWORD:
			# Each of the five swords has a fixed slot, left to right.
			for j in range(-2,3):
				var pt=src+Vector2(63*j,-abs(j)*17)
				q.salvo.append([pt,aim.rotated(.096*j+sign_*.04)*(VOLLEY_SPEED*PEAK_SPEED),j+2])
		R.BRIDE:
			# A blossom opens on alternating sides.
			for j in range(-3,4):
				q.salvo.append([src,Vector2.DOWN.rotated(.328*j+.118*sign_)*300.,sign_])
		R.SEAL:
			# Lightning marks accelerate vertically from a comb of seals.
			var gap=clampi(roundi((target.x-400.)/96.)+sign_,-3,3)
			for j in range(-3,4):
				if j==gap:continue
				var pt=Vector2(400+96*j+sign_*24,111+25*(abs(j)%2))
				q.salvo.append([pt,Vector2.DOWN*161.,1])
		R.BEAST:
			# Crossing pairs, aimed once. The EX fox is the only seeking unit.
			for d in [-1,1]:
				var origin=src+Vector2(124*d,0)
				var dir=origin.direction_to(Vector2(target.x,maxf(430.,target.y-116.)))
				for j in [-1,0,1]:
					q.salvo.append([origin,dir.rotated(j*.219)*337.,d])
		R.FORGE:
			# The gear reverses its rake on the next crank.
			for j in range(-3,4):
				if j==sign_:continue
				q.salvo.append([src,aim.rotated(.218*j+.09*sign_)*(334.+29.*sign_*j),1])
		R.QIN:
			# Two waves cross on the beat.
			for j in range(-2,3):
				q.salvo.append([src+Vector2(83*j,0),Vector2(j*26,314),sign_*(1-2*(abs(j)%2))])
	tell(&"prepare",q.side,src,{"style":q.style})

func _boss(q:Piece):
	q.pos=_boss_at(q.age)
	if q.age>LAST_VOLLEY:return
	if q.salvo.is_empty() and q.next_hit<=LAST_VOLLEY and q.age>=q.next_hit-WINDUP:
		_pattern(q)
	if q.age>=q.next_hit and not q.salvo.is_empty():
		q.step+=1
		q.next_hit+=PERIOD
		for shot in q.salvo:
			var bolt=make(q.side,BOLT,shot[0])
			bolt.owner=q.owner
			bolt.style=q.style
			bolt.radius=12
			bolt.life=3.7
			bolt.velocity=shot[1]
			if q.style==R.SWORD:bolt.sword_rate=PEAK_SPEED
			bolt.variant=shot[2]
		q.salvo.clear()
		tell(&"volley",q.side,q.pos,{"style":q.style})

# [flight, spawn X, count, vertical speed, spacing, swing, elite index]
# Deterministic paired spawns give both players the same chain opportunities.
const WAVES = [
	[[0,400,8,214,76,0,-1]],
	[[1,296,7,178,74,104,-1]],
	[[2,575,6,195,78,94,3]],
	[[4,95,1,195,0,0,-1],[4,705,1,195,0,0,-1],[0,400,5,206,75,0,-1]],
	[[3,390,9,166,64,124,6]],
	[[0,210,6,252,72,0,-1],[0,590,6,252,72,0,3]],
	[[1,562,8,214,76,157,4]],
	[[2,285,6,185,66,130,-1],[2,544,6,185,66,-130,-1]],
	[[0,395,12,315,69,0,6]],
	[[3,235,7,171,71,108,4],[1,585,6,190,85,-100,-1]],
	[[4,180,2,200,147,0,-1],[4,620,2,200,147,0,-1],[1,400,7,232,68,144,-1]],
	[[1,360,10,232,76,238,5]],
	[[0,130,5,263,70,0,-1],[0,405,6,254,70,0,3],[0,670,5,263,70,0,-1]],
	[[2,254,9,236,77,204,5],[4,705,2,171,186,0,-1]],
	[[3,400,12,195,63,172,5]],
	[[1,243,8,277,67,142,-1],[1,557,8,277,67,-142,4]]
]
func _schedule():
	if time>=next_wave:
		var wave_id=(formation_start+wave)%WAVES.size()
		var groups=WAVES[wave_id]
		for lane in 2:
			for g in groups:
				for j in g[2]:
					var foe = make(lane,FOE,Vector2(g[1],50))
					foe.age = -0.77-j*float(g[4])/g[3]
					foe.style = g[0]
					foe.velocity.y = g[3]
					foe.phase = g[5]
					foe.variant = 2 if g[0]==4 else (1 if j%4==2 else 0)
					foe.armor = g[6]==j
					if j==g[6] and wave_id in [5,12]:foe.variant=3
					foe.radius = 24 if foe.variant==1 else 20
					foe.scale_hp(3 if g[0]==4 else (1 if j==0 else 2))
				tell(&"warning",lane,Vector2(g[1],115),{"type":g[0]})
		wave+=1
		next_wave += maxf(3.65,5.4-wave*0.087)
	if not moon_sent and time>=35:
		moon_sent=true
		for lane in 2:
			var moon = make(lane,MOON,Vector2(400,70))
			moon.scale_hp(3)
			moon.radius=30
			moon.velocity.y=136
			tell(&"moon",lane,Vector2(400,125))
	if not death_sent and (time>=100 or (pilots[0].idle_fire>=30.-.000001 and pilots[1].idle_fire>=30.-.000001)):
		death_sent=true
		for lane in 2:
			var fiend = make(lane,FIEND,Vector2(400,65))
			fiend.life=40
			fiend.radius=46
			tell(&"death",lane,Vector2(400,145))

func _fly(o:Piece):
	var t=o.age
	if o.kind==FIEND:
		o.phase = maxf(0,o.phase-STEP)
		o.pos = o.pos.move_toward(pilots[o.side].pos,(124+minf(t*15,338))*STEP)
		return
	if o.kind==COIN:
		o.pos+=o.velocity*STEP
		return
	o.pos.y=o.start.y+o.velocity.y*t
	match o.style:
		1: o.pos.x=o.start.x+o.phase*sin(2.06*t)
		2: o.pos.x=o.start.x+o.phase*asin(sin(2.52*t))*2/PI
		3:
			o.pos.x=o.start.x+o.phase*sin(2.15*t)
			o.pos.y+=cos(2.15*t)*48-48
		4:
			if o.step==0:
				o.step = 1
				o.target=Vector2(clampf(pilots[o.side].pos.x,155,645),470)
			if t<1.18:
				o.pos=o.start.lerp(o.target,t/1.18)
			else:
				var d = 1 if o.start.x>400 else -1
				o.pos=o.target+Vector2(d*150*minf(1,(t-1.18)/0.44),maxf(0,t-1.62)*456)
