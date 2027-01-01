extends RefCounted
## Fixed 60 Hz duel. Both lanes use local 800 x 900 screen units. Presentation
## consumes snapshots and cues only. Never advance damage from a render callback.
const R = preload("res://rift/game/roster.gd")
const Formation=preload("res://rift/game/formation.gd")
const STEP = 1.0 / 60.0
const IDLE_LEAD = 18   # Let the flight lean settle for 0.30 s.
const IDLE_BLEND = 24
const Guide=preload("res://rift/game/paper_guide.gd")
const PAPER_LEAD = Guide.LEAD # The stack reaches its apex on the chime.
const PAPER_LIFE = 111 # Includes the last few falling sheets after release.
const WIDTH = 800.0
const LIMIT = 120.0
const BOMB_TIME = 3.0
const BOMB_POWER = 8
# Only a normal shot that actually intersects a planted string can start a wave.
const QIN_INTERVAL = .25
const WAVE_BEND = .0011
const WAVE_SPEED = 680.
const WAVE_DAMAGE = 1
const WAVE_LIFE = 1.32
const STRING_LIFE = 240 # fixed 60 Hz combat steps
const STRING_TAKES = 3
const STRING_RECOVERY = 30
const STRING_SPLIT = .20 # time for both outer crests to open
const STRING_POWER = 1 # extra damage on a double crossing
# One picked stroke, one sideways breath, then the two meet.
const QIN_CUT = 1
const DIZI = -1
const RIPPLE = 0
const QIN_WING = 73.
const WIND_WING = 41.
const RIPPLE_GAP = .87 # half angle of the missing sector, radians
const RIPPLE_LIFE = 1.18
const RIPPLE_RADIUS = 10.
const QIN_MOON = Vector2(264.,88.)
const QIN_ORDER = [0,2,4,6,5,3,1]
const STRING_SPAN = 155.
const STRING_BAND = 28.
const STRING_TAIL = 21
const RESONANCE_WINDOW = 7 # steps after the string lights up
const SOUND_WIDTH = 164.
const THREAD_REACH = 212.
const THREAD_RADIUS = 7.
const INK_SPAN = 146.
const INK_LENGTH = 500.
# The forge has no second gauge. Two real shots prime the heavy third.
const BRAZIER = 0
const HAMMER = 1
const ANVIL = 2
const KILN = 3
const SUNDER = 4
const BRAZIER_RISE = 12 # fixed ticks, never on a tap
const BRAZIER_PERIOD = 30
const BRAZIER_DAMAGE = 1
const FLOWER_LIMIT = 3
const SUNDER_TIME = .20
const SUNDER_DAMAGE = 5
const SUNDER_RADIUS = 116.
const SUNDER_REACH = 164.
const HAMMER_BONUS = 1
const HAMMER_SPLASH = 68.
const HAMMER_REACH = 47.
const HAMMER_DAMAGE = 3
const HAMMER_SPEED = 1110.
const ANVIL_TIME = .183333333333
const ANVIL_RADIUS = 102.
const CINDER_SPEED = 875.
const CINDER_STEP = .217
const KILN_MOUTH = 73.
const KILN_SPAN = 5.
const TEMPER_BONUS = 1
const HUNT_REACH = 145.
const SWORD_TIGHT = 32.
const SWORD_NORMAL = 95.
const SWORD_WIDE = 154.
const STREAK_TIME = 1.5
const CASCADE_START = 4
const CASCADE_INTERVAL = 2
const CASCADE_FEVER_START = 2
const CASCADE_ORB_GROWTH = 3.
const RELAY_RADIUS = 103.
const RELAY_GROWTH = 6.
const BLAST_LIFE = .39
const BLAST_ACTIVE = .24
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
const MOVE_MIN = Vector2(46,143)
const MOVE_MAX = Vector2(WIDTH-46,BOTTOM)
const MOVE_RECT = Rect2(MOVE_MIN,MOVE_MAX-MOVE_MIN)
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
# A converted 赤线劫 opens at the break. The lower bloom trails by four ticks.
const BLOOM_TIME = 32. * STEP
const BLOOM_GAP = 4. * STEP
const BLOOM_SPEED = 1070.
const FIEND = &"fiend"
const MOON = &"moon"
const BOSS = &"boss"
const MIRROR = &"mirror"
const Glass = preload("res://rift/game/mirror_array.gd")
const BOLT = &"bolt"
# The ring measures a pilot's centre. Only the instant of contact deals
# damage. THUNDERFALL holds the visible return stroke for replays and LAN.
const THUNDERFALL = &"thunderfall"
const THUNDER_COUNT = 4
const THUNDER_DANGER = 92.
const THUNDER_SPACING = 208.
const THUNDER_BOUNDS = Rect2(94.,169.,612.,629.)
const THUNDER_FADE = .34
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
const RIFT_MIN_RANGE = 265.
const RIFT_MIN_PAIR = 285.
const RIFT_INSET = Rect2(91.,144.,618.,664.)
const VOLLEY_SPEED = 480.
const PEAK_SPEED = 1.30
const BLAST = &"blast"
const SWORD = &"sword"
const FLYING_SWORDS = [SHOT, SWORD, EXTRA, BOLT]
# The two upper-tier pursuers enter at the flanks. The origin is fixed
# on the release tick, just like the target in the opposing lane. No extra
# contact objects are created during their crossing.
const ENTRY_LEN = 98.
const ENTRY_TIME = .36
const ENTRY_FADE = .55

static func sword_entry(at:Vector2,wing:int)->Vector4:
	var room=smoothstep(143.,320.,at.y)
	var axis=clampf(at.x,169.,631.)
	# At the ceiling, move the near opening clear of both the HUD and
	# the caster's head. Asymmetric positions avoid stacking on a hard bank.
	var bank=1.-smoothstep(46.,137.,minf(at.x,WIDTH-at.x))
	var push=signf(400.-at.x)*72.*bank*(1.-room)
	var from=Vector2(axis+wing*109.+push*.85,at.y+lerpf(47.,-31.,room))
	var to=Vector2(clampf(axis+wing*207.,68.,732.)+push,at.y-lerpf(36.,167.,room))
	return Vector4(from.x,from.y,to.x-from.x,to.y-from.y)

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
const RELIC = &"relic"
const CINDER = &"cinder"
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
const ATTACK_KINDS=[SHOT,SWORD,FAN,FOX,RELIC,CINDER,SOUND,STAMP,BLAST]
const CONTACT_KINDS=[FOE,ORB,RETURN,EXTRA,FIEND,BOLT,BOSS,COIN]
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
	# Last visible reaction and high score. The timed kill streak is separate.
	var cascade = 0
	var cascade_tick = -1000
	var best_cascade = 0
	var cascade_fire_tick = -1000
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
	var aspect_points = 0
	var passive_summons = 0
	var pack_id = 0
	var first_hunter = -1
	var stroke_id = 0
	var stroke_hit = false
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
	# Presentation only. The inactivity rule above tracks time without firing,
	# while a stationary pilot can still breathe and gesture during auto fire.
	var rest_ticks = 0
	var rest_weight = 0
	var charging = false
	# The meter stops at the available tier. The three blades keep circling
	# on simulation time, including across a replay seek and the release pose.
	var focus_tick = 0
	# Inputs captured at release survive the animation's follow-through.
	# A replay stores the gesture with the pilot, including a partial stroke.
	var focus_origin = Vector2(-1,-1)
	var focus_end = Vector2(-1,-1)
	var brush_path: Array[Vector2] = []
	var sword_gap = SWORD_NORMAL
	var resounding = false
	# Uncommitted stops are lost on interruption. Released stops are
	# carried by the notes, so a later stun cannot move their hitboxes.
	var qin_stops=[]
	var queued_pick=false
	var qin_ringing=[]
	var qin_at=-1000
	var qin_fade=-1000
	var qin_rang=Vector2i(-1,-1)
	var qin_touch=Vector2.ZERO
	var qin_chord=-1
	var qin_uses=Vector2i.ZERO
	var call_ready = false
	var call_queued = false
	var call_at = -1000
	var call_point = Vector2.ZERO
	var order_down = false
	# Presentation clocks only. The meter may stall until a later pickup;
	# a paid release clears both the meter and the tier on the same tick.
	var tier_tick = 0
	var release_meter = .0
	# Visual events only. Remember the point of departure even if the bride
	# changes direction or the replay seeks into the middle of the fall.
	# xy = pilot position, z = launch tick, w = 1 for pickup, 2..4 for tiers.
	var paper_now = Vector4.ZERO
	var paper_then = Vector4.ZERO
	# xy / zw are the attendant's palms relative to the two departure points.
	var paper_pins = Vector4.ZERO
	var guide_phase = -.57
	var guide_start = .0
	var guide_goal = .0
	var guide_turn = 0
	var guide_wake:Array[Vector3]=[]
	var charge = 0.0
	var tier = 0
	var cooldown = 0.0
	var cast_age = 10.0
	# Physical prop clock, independent of the most recent attack button.
	var parasol_pose = 10.0
	var cast_level = 0
	var fire_timer = 0.0
	var recoil = 0.0
	# Next shot in the two-chisel / hammer sequence. Holding a charge,
	# moving or taking a hit never silently spends the loaded hammer.
	var forge_beat = 0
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
	func reset_streak():
		streak=0.
		chain=0
		streak_depth=0
		streak_bonus=0

	func reset_cascade_display():
		cascade=0
		cascade_tick=-1000
		cascade_fire_tick=-1000

	func settle():
		var moving = move.length_squared() > .0004
		var busy = charging or cast_level > 0 or cast_age < .75 or blast_age < 1.65 \
			or parasol_pose < 2.4 or hurt > 0. or stun > 0. or hp <= 0
		if moving or busy:
			# Hold the gesture briefly while returning to the flight/action rig.
			rest_weight = maxi(0, rest_weight - (4 if busy else 2))
			if rest_weight == 0: rest_ticks = 0
			return
		rest_ticks += 1
		if rest_ticks > IDLE_LEAD: rest_weight = mini(IDLE_BLEND, rest_weight + 1)

	func idle_frame()->int:
		return maxi(0, rest_ticks - IDLE_LEAD)

	func idle_mix()->float:
		return smoothstep(.0, float(IDLE_BLEND), float(rest_weight))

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
	# The character editor can equip a different charge skill. Its personal
	# rite follows that skill, while the summoned form has a separate slot.
	func aspect_role()->int:
		return hero

	func limit() -> int:
		return maxi(1, energy / 10)
	func meter() -> float:
		return charge / R.CHARGE[hero]
	func beat_interval()->int:
		return maxi(1,roundi(R.CHARGE[R.QIN]*.5/STEP))
	func beat_phase(now:int)->int:
		return posmod(now-focus_tick,beat_interval())
	func on_beat(now:int)->bool:
		return hero==R.QIN and tier>0 and beat_phase(now)<RESONANCE_WINDOW
	func stop_at(index:int)->Vector2:
		var height=maxf(SKY+(39. if index else 121.),pos.y-[158.,322.][index])
		return Vector2(clampf(pos.x,STRING_SPAN+9.,WIDTH-STRING_SPAN-9.),height)

	func can_ring(i:int,now:int)->bool:
		return now>=qin_at and now<qin_fade and qin_uses[i]<STRING_TAKES and (qin_rang[i]<0 or now-qin_rang[i]>=STRING_RECOVERY)

	# x, y, length, ticks since a real crossing (-1 quiet, -2 forming),
	# index, split, contact offset, remaining plucks, ready. No visual timers.
	func qin_view(now:int)->Array:
		var result=[]
		if now>=qin_at and now<qin_fade+STRING_TAIL:
			for i in qin_ringing.size():
				var since=now-qin_rang[i] if qin_rang[i]>=0 else -1
				var left=STRING_TAKES-qin_uses[i] if now<qin_fade else 0
				var until=qin_fade if qin_uses[i]<STRING_TAKES else qin_rang[i]
				var size=1.-smoothstep(3.,float(STRING_TAIL),float(now-until))
				if size<=.0:continue
				var split=since>=0 and since<14 and qin_rang[i]==qin_chord
				var at:Vector2=qin_ringing[i]
				result.append([at.x,at.y,size,since,i,split,qin_touch[i],left,can_ring(i,now)])
		if charging or cast_level>0:
			for i in qin_stops.size():
				var at:Vector2=qin_stops[i]
				result.append([at.x,at.y,1.,-1,i,false,.0,0,false])
			var i=qin_stops.size()
			if charging and i<2:
				var u=float(now-focus_tick)/beat_interval()-i
				var at=stop_at(i)
				if u>.04:result.append([at.x,at.y,smoothstep(.04,1.,u),-2,i,false,.0,0,false])
		return result
	func has_paper(now:int)->bool:
		return paper_now.w>.0 and now>=paper_now.z and now-paper_now.z<PAPER_LIFE

	# Lit wicks remain coupled to the robe long after the tossed paper falls.
	# xy is relative to the core in lane pixels, z is size, w the chime pulse.
	func bridal_lights(now:int)->Array[Vector4]:
		var lights:Array[Vector4]=[]
		if hero!=R.BRIDE or not charging or hp<=0:return lights
		for i in tier:
			var t=(now-focus_tick)*STEP
			var age=maxf(.0,(now-tier_tick)*STEP)
			var flash=(1.-smoothstep(.0,.32,age)) if i==tier-1 else .0
			var side=[-1.,1.,.0][i]
			var x=side*(57.+2.1*sin(3.7*t+i)) if i<2 else -6.
			if i==2 and pos.y<174.:
				# At either top corner the sleeve flame folds inwards.
				# Keep the veil flame on the free side of the forehead.
				x+=16.*(1.-smoothstep(46.,84.,pos.x))-7.*(1.-smoothstep(46.,84.,WIDTH-pos.x))
			var y=(-23. if i<2 else -63.)+2.8*cos(3.1*t+2.*i)-5.*flash
			var scale=(1. if i<2 else 1.23)+.21*flash
			# Keep the core clear and bring the outer wick in at either wall.
			x=clampf(x,16.-pos.x,WIDTH-16.-pos.x)
			y=maxf(102.-pos.y,y)
			lights.append(Vector4(x,y,scale,flash))
		return lights

	func release_bundle(now:int,beat:int):
		paper_then=paper_now if has_paper(now) else Vector4.ZERO
		var pin=Guide.release_pin(self,now)
		paper_pins=Vector4(pin.x,pin.y,paper_pins.x,paper_pins.y)
		paper_now=Vector4(pos.x,pos.y,now,beat)

	func sword_pose(now:int)->Vector3:
		var level=tier if charging else cast_level
		var fill=meter() if charging else release_meter
		return Vector3(fill,level,(now-tier_tick)*STEP if level>0 else -1.)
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
	var flight_speed = 260.
	var file_index = 0
	# Keep a blade's launch point fixed when the peak appears or departs.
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
	var cascade_root = 0
	var chain = 0
	var swept = false
	var reflected_extra = false
	# The second charge bends both flowers off the same release-to-aim chord.
	# Conversions use the separate split (phase) and keep their return credit.
	var cast_bow = Vector2.ZERO
	var entry_path=Vector4.ZERO
	# Initial normal of the tear, and the direction across the pair.
	# Neither changes when the receiver moves during transit.
	var rift_normal=Vector2.DOWN
	var rift_flank=Vector2.ZERO

	func tear_normal()->Vector2:
		if transit>.0 or step==0 or velocity.is_zero_approx():return rift_normal
		var turn=rift_normal.angle_to(velocity)
		# A slit has the same tangent in either direction. Take the short
		# rotation even if a defender flew behind it during the warning.
		return rift_normal.rotated(wrapf(turn,-PI*.5,PI*.5)*smoothstep(.0,.095,age))

	func sword_aim(receiver:Pilot)->Vector2:
		# A paired cast covers the opposite flanks across its own axis.
		# A single converted ember instead leads the receiver directly.
		return (receiver.pos+receiver.move*68.-rift_flank*variant*103.).clamp(Vector2(31.,112.),Vector2(769.,849.))

	func sword_trace()->PackedVector2Array:
		if step==0 or transit>0. or age>=.40:return PackedVector2Array()
		var dir=velocity.normalized()
		var span=maxf(185.,start.distance_to(target)+39.)
		for i in 2:
			if absf(dir[i])<.00001:continue
			var edge=Vector2(793.,870.)[i] if dir[i]>.0 else Vector2(7.,86.)[i]
			span=minf(span,(edge-start[i])/dir[i])
		if span<78.:return PackedVector2Array()
		return PackedVector2Array([start+dir*65.,start+dir*span])

	# Wind-up and follow-through belong to the same beat. Both renderers
	# can seek directly to it without maintaining a second counter.
	func moon_form()->int:
		return (step if not salvo.is_empty() else maxi(0,step-1))%3

	func since_volley()->float:
		if step==0:return 5.
		var rhythm=R.BOSS_RHYTHM[style]
		var span=maxf(WINDUP+STEP,PERIOD*rhythm[(step-1)%rhythm.size()])
		return maxf(.0,age-next_hit+span)

	# Lift, strike, impact and time since contact. The two short beats
	# and long rest share the actual salvo clock, including after a seek.
	func thunder_beat()->Vector4:
		var after=since_volley()
		var elapsed=WINDUP-(next_hit-age) if not salvo.is_empty() else .0
		var lift=smoothstep(.0,.208,elapsed)
		var strike=smoothstep(.277,WINDUP,elapsed) if elapsed>0. else 1.-smoothstep(.045,.331,after)
		var pulse=1.-smoothstep(.022,.221,after)
		return Vector4(lift,strike,pulse,after)

	func in_gate()->bool:
		return entry_path!=Vector4.ZERO and transit>.0 and flight-transit<ENTRY_FADE

	# The last component is the shared clock for the tear and its blade.
	func entry_pose()->Vector4:
		var t=flight-transit
		var u=clampf(t/ENTRY_TIME,.0,1.)
		var delta=Vector2(entry_path.z,entry_path.w)
		var span=delta.length()
		var travel=(span+.5*ENTRY_LEN)*u*(.55+.45*u)
		var location=Vector2(entry_path.x,entry_path.y)+delta.normalized()*travel
		var hidden=clampf(.5+(travel-span)/ENTRY_LEN,.0,1.)
		return Vector4(location.x,location.y,hidden,t)

	var rally = 0
	# A nonzero ordinate marks a committed descending arc. Unscripted
	# fixtures, the slow lesson and hand-placed practice shots can fly straight.
	var fall_to = Vector2.ZERO
	var next_hit = 0.0
	var phase = 0.0
	var hits = {}
	var tempered = false
	# One emitter ID per fan. The target keeps independent counts for every
	# cast so adjacent fans and replay checkpoints never share a hit budget.
	var casting_id = 0
	var aspect_hits = 0
	var flower_hits = null
	var salvo = []
	# Only IDs cross checkpoints. A route is an ordered set of locked
	# [start, end, source UID, destination UID] rays (zero ends on the edge).
	var mirror_parent=0
	var mirror_at=-12.
	var mirror_pulse=-12.
	var mirror_route:Array=[]
	var mirror_normal=Vector2.UP
	var mirror_from=0.
	var mirror_turn=-12.
	var mirror_caught=false
	# The return can be brought forward. The silk shade has its own
	# expiry and remains attached to this one damage registry.
	var fan_home = 0.
	var thread_spent = false
	var thread_tip = Vector2.ZERO
	var quarry = 0
	var commanded = false
	var resonant = false
	# Split crests are three real hit surfaces on one note. The shared hit
	# registry also prevents a fireball from counting as three reflections.
	var wave_mask=0
	var strings_passed=0 # a muted contact must not trigger later in the same sweep
	var wave_open=-1.
	var wave_split=-1.
	var wing=Vector3.ZERO # lateral offset, trailing distance, half-width
	func wave_shape():
		var span=lerpf(10.,SOUND_WIDTH,smoothstep(.0,.14,age-wave_open+STEP))
		radius=span
		if wave_mask!=3:return
		var u=smoothstep(.0,STRING_SPLIT,age-wave_split+STEP)
		radius=span*(1.-.40*u)
		wing=Vector3(span*(.66+.53*u),span*(.08+.13*u),span*.45*u)
	func wave_hits(v:Vector2,r:float)->bool:
		var dx=absf(v.x)
		if dx<radius+r and absf(v.y-WAVE_BEND*dx*dx)<r+14.:return true
		if wing.z<1.:return false
		dx-=wing.x
		return absf(dx)<wing.z+r and absf(v.y-wing.y-WAVE_BEND*dx*dx)<r+14.
	func tethered()->bool:
		return kind==FAN and not thread_spent and thread_tip!=Vector2.ZERO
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

	func is_aspect()->bool:
		return kind==BOSS or kind==MIRROR

	func is_mirror()->bool:
		# Both the hub and its facets are optical anchors, never damage targets.
		return kind==MIRROR or (kind==BOSS and style==R.FORGE)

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

	func twin_flower()->bool:
		return kind==EXTRA and style==R.BRIDE and (reflected_extra or cast_bow!=Vector2.ZERO)

	func bloom_time()->float:
		if not reflected_extra:return (variant+1)*3.*STEP
		return BLOOM_TIME+(BLOOM_GAP if variant>0 else .0)

	func opening_age()->float:
		if not reflected_extra:return age+.16-bloom_time()
		return age-(.102 if variant<0 else .139)

	# Reconstruct the cord from the same instant, including a tape seek.
	# Initially both ends are tied to the origin. They pull free in flight.
	func flower_thread(s:float)->Vector2:
		if not reflected_extra:
			# Keep the low sweep visible as the flower rises. On a short
			# cast the silk never leads the heart or stretches past the bride.
			var trail=minf(.56,.58*(flight-bloom_time()))
			return flower_at(age-clampf(age-bloom_time(),.0,trail)*s)
		var pull=smoothstep(bloom_time(),bloom_time()+.27,age)
		return pos.lerp(home,s).lerp(flower_at(age-.275*s),pull)

	# One clock from the cast or the impact through the fixed aim point.
	# Coordinates stay in the receiver's lane even before the seam.
	func flower_at(seconds:float)->Vector2:
		var wait=bloom_time()
		if seconds<wait:
			if not reflected_extra:return home
			var split=clampf((seconds-.018)/.354,.0,1.)
			var offset=start-home
			var twist=sin(PI*split)*(.36 if side==1 else -.36)
			return home+offset.rotated(twist)*(1.-(1.-split)**3)
		var bow=Vector2(0.,phase) if reflected_extra else cast_bow
		var u=(seconds-wait)/(flight-wait)
		# Misses continue along the final tangent, with no second lock.
		if u>=1.:
			var tangent=(target-start-4.*bow)/(flight-wait)
			var past=seconds-flight
			# Point-blank returns still leave the field instead of hanging
			# near the wall. Preserve the exact tangent at the locked point.
			var extra=maxf(.0,740.-tangent.length())*past*past/(past+.12)
			return target+tangent*past+tangent.normalized()*extra
		# Drift through the low point. Both ends keep unit slope so the
		# outgoing tangent stays continuous when the target dodges.
		var t=lerpf(u,u*u*(2.-u),.66) if reflected_extra else u+.085*u*(1.-u)*sin(TAU*u)
		return start.lerp(target,t)+bow*(4.*t*(1.-t))

	func flower_live()->bool:
		return age>=bloom_time() and (pos.x>=0. if side==1 else pos.x<=WIDTH)

	# Trace only the incoming part of the two arcs. No gate over the pilot.
	func flower_warning()->PackedVector2Array:
		var points=PackedVector2Array()
		if age<.13 or age>=flight:return points
		var first=maxf(bloom_time(),age)
		for j in 18:
			var at=flower_at(lerpf(first,flight,j/17.))
			if at.distance_squared_to(target)<60.*60.:break
			if at.x<.0 or at.x>WIDTH or at.distance_squared_to(pos)<70.*70.:continue
			points.append(at)
		return points

	func cross(t:float) -> Vector2:
		if twin_flower():return flower_at(t*flight)
		var curve=flight_curve()
		var dest=gate()
		return Vector2(lerpf(home.x,dest.x,t),bezier_interpolate(home.y,curve.x,curve.y,dest.y,t))

	func heading(t:float)->Vector2:
		if twin_flower():
			var at=t*flight
			var dir=flower_at(at-.004).direction_to(flower_at(at+.004))
			return dir if dir!=Vector2.ZERO else start.direction_to(target)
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
# Root UID -> (detonations, live blasts including pending children).
# The tape snapshots this table once, so sibling branches stay linked after seek.
var cascades:Dictionary = {}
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

# A pending summon already occupies its owner's slot. Its opposing lane
# can hold a second, independent manifestation, including another peak.
func manifestation(side:int)->Piece:
	for group in [pieces,_pending]:
		for q in group:
			if q.kind==BOSS and q.owner==side and not q.dead:return q
	return null

func peak_mask(next_step:bool=false)->int:
	var mask=0
	for q in pieces:
		if q.kind==BOSS and q.style==R.SWORD and not q.dead and (not next_step or q.age+STEP+.000001<q.life):
			mask|=1<<q.owner
	for q in _pending:
		if q.kind==BOSS and q.style==R.SWORD and not q.dead:mask|=1<<q.owner
	return mask

static func base_shot_speed(hero:int)->float:
	return SWORD_SHOT_SPEED if hero==R.SWORD else SHOT_SPEED

static func charge_speed(age:float)->float:
	return minf(SWORD_LIMIT,SWORD_INITIAL+maxf(.0,age)*SWORD_ACCELERATION)

func shot_rate(side:int)->float:
	return PEAK_SPEED if pilots[side].hero==R.SWORD and (peak_mask() & (1<<side))!=0 else 1.

# Keep the last half-field of ink by arc length. Stationary time never adds
# dots at the end of a stroke. The last point is the current brush tip.
static func _ink(p:Pilot):
	var trail=p.brush_path
	if trail.is_empty():trail.append(p.focus_origin)
	var point=p.pos
	if point.distance_squared_to(trail[-1])<.01:return
	if trail.size()>1 and trail[-1].distance_squared_to(trail[-2])<14.*14.:
		trail[-1]=point
	else:trail.append(point)
	var left=INK_LENGTH
	for i in range(trail.size()-1,0,-1):
		var d=trail[i].distance_to(trail[i-1])
		if d>=left:
			trail[i-1]=trail[i].move_toward(trail[i-1],left)
			for _old in i-1:trail.pop_front()
			break
		left-=d

static func drawn_seals(p:Pilot)->PackedVector2Array:
	var path=p.brush_path
	var points=PackedVector2Array()
	if path.size()<2:return points
	var lo=path[0].x
	var hi=lo
	var length=.0
	for j in range(1,path.size()):
		lo=minf(lo,path[j].x)
		hi=maxf(hi,path[j].x)
		length+=path[j].distance_to(path[j-1])
	if hi-lo<INK_SPAN:return points
	var segment=1
	var passed=.0
	for j in 5:
		var wanted=j*length/4.
		while segment<path.size()-1:
			var span=path[segment-1].distance_to(path[segment])
			if passed+span>=wanted:break
			passed+=span
			segment+=1
		var ink=path[segment-1].move_toward(path[segment],maxf(.0,wanted-passed))
		points.append((ink+Vector2.UP*182.).clamp(Vector2(70,112),Vector2(730,800)))
	return points

static func forge_point(end:Vector2,rank:int)->Vector2:
	var y=SKY+5.
	if rank==ANVIL:y=maxf(y,end.y-219.)
	if rank==KILN:y=maxf(y,end.y-157.)
	if rank==BRAZIER:y=maxf(y,end.y-101.)
	if rank==SUNDER:y=maxf(y,end.y-SUNDER_REACH)
	return Vector2(end.x,y)

static func flower_angle(i:int)->float:
	# Keep the outer fan wide. The inner two sparks can meet the middle
	# spark on an ordinary target when the player lines up the anvil.
	return i*(.092 if absi(i)==1 else CINDER_STEP)

static func forge_rank(p:Pilot)->int:
	return p.cast_level if p.cast_level>0 else maxi(1,p.tier)

static func sword_x(p:Pilot,lane:int)->float:
	return clampf(p.pos.x+p.sword_gap*lane,30.,770.)

# True cast geometry shared by the simulation, native overlay and LAN board.
static func cast_points(p:Pilot)->PackedVector2Array:
	var pts=PackedVector2Array()
	# Placed spells stay on the last preview through the release animation.
	var end=p.focus_end if p.cast_level>0 and p.focus_end.x>=.0 else p.pos
	match p.hero:
		R.SWORD:
			for j in [0,-1,1]:
				pts.append(Vector2(sword_x(p,j),p.pos.y-12))
		R.SEAL:
			pts=drawn_seals(p)
			if pts.is_empty():
				for j in 5:
					var pt=end+Vector2([0,-110,110,-57,57][j],-110-j*95)
					pts.append(pt.clamp(Vector2(70,112),Vector2(730,800)))
		R.FORGE:
			pts.append(forge_point(end,forge_rank(p)))
			if forge_rank(p)==KILN:pts.append(forge_point(pts[0],SUNDER))
	return pts

static func _spacing(y:float)->float:
	return SWORD_TIGHT if y<-.46 else (SWORD_WIDE if y>.46 else SWORD_NORMAL)

func _focus(p:Pilot):
	p.focus_end=p.pos
	match p.hero:
		R.SWORD:
			p.sword_gap=_spacing(p.move.y)
		R.SEAL:_ink(p)
		R.FORGE:
			if tick-p.focus_tick==BRAZIER_RISE:
				var pot=make(p.side,RELIC,forge_point(p.pos,BRAZIER))
				pot.style=R.FORGE
				pot.variant=BRAZIER
				pot.radius=0.
				pot.life=LIMIT
				pot.next_hit=BRAZIER_RISE*STEP
		R.QIN:
			if p.beat_phase(tick)==0:
				var index=p.qin_stops.size()
				if index<2:
					p.qin_stops.append(p.stop_at(index))
				tell(&"pulse",p.side,p.pos,{"stop":index,"level":p.tier})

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
		if pilots[i].hero==R.BRIDE:
			Guide.remember(pilots[i],tick,roundi(R.CHARGE[R.BRIDE]/STEP))
	var boosted=peak_mask(true)
	for item in pieces:
		if item.dead: continue
		if item.style==R.SWORD and item.kind in FLYING_SWORDS:
			item.set_sword_rate(PEAK_SPEED if (boosted & (1<<item.owner))!=0 else 1.)
		var dt=STEP
		if item.age>=0. and item.kind in SWEEPABLE and pilots[item.side].winding():
			dt*=.22
		item.age += dt
		item.flash = maxf(0,item.flash - STEP)
		if item.age < 0.0: continue
		if item.twin_flower():
			_fly_flower(item,dt)
			continue
		if item.transit > 0:
			item.transit = maxf(0,item.transit - dt)
			item.pos = item.cross(1.0 - item.transit/item.flight)
			if item.transit <= 0:
				item.age = 0
				item.start = item.target
				tell(&"land",item.side,item.pos,{"kind":item.kind})
			continue
		if item.is_aspect() and item.age+.000001>=item.life:
			item.dead=true
			if item.kind==BOSS:
				item.salvo.clear()
				if item.style==R.FORGE:_dismiss_mirrors(item)
				tell(&"depart",item.side,item.pos,{"style":item.style})
			continue
		if item.age > item.life or (item.kind==FAN and item.step==1 and item.age+.000001>=item.life):
			if item.kind==STAMP and item.variant==4:
				var painter=pilots[item.side]
				if painter.stroke_id==item.casting_id and not painter.stroke_hit:painter.aspect_points=0
			item.dead = true
			continue
		match item.kind:
			FOE, MOON, FIEND, COIN: _fly(item)
			ORB, RETURN, EXTRA, BOLT: _hazard(item,dt)
			BOSS: _boss(item)
			MIRROR:
				item.pos=Glass.location(item.start,item.target,item.age,item.variant)
			THUNDERFALL: continue
			_: _weapon(item)
		if not item.is_aspect() and (item.pos.y > 985 or item.pos.y < -365 or item.pos.x < -145 or item.pos.x > 945):
			item.dead = true
	# Resolve hits after all movement, friendly hits first. A last-frame
	# reflection takes precedence over taking damage from the same orb.
	for item in pieces:
		if item.dead or item.age < 0 or item.transit>0: continue
		if item.kind in ATTACK_KINDS:
			_collide(item)
			if item.kind==RELIC and item.variant==HAMMER and item.step==2:item.dead=true
	for item in pieces:
		if item.dead or item.age < 0:continue
		if item.kind==BOSS and item.style==R.FORGE:
			_resolve_light(item)
			continue
		# Resolve the marked impact after all weapon contacts on this beat.
		if item.kind==BOSS and item.style==R.SEAL and item.age>=item.next_hit and not item.salvo.is_empty():
			_volley(item)
		if contact_ready(item):
			var p = pilots[item.side]
			if p.winding() and item.kind in SWEEPABLE:continue
			# The three-second guard is not another impact. A later arrival
			# passes through the pilot and is still available to be struck.
			if p.guarded() and item.kind in [FOE,MOON,ORB,RETURN]:continue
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
		elif item.kind==BLAST:
			_retire_blast(item.cascade_root)
	pieces.resize(keep)
	pieces.append_array(_pending)
	_pending.clear()
	# Include hits and the returning parasol on this tick, independent of FPS.
	for p in pilots: p.settle()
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
			if p.aspect_role()==R.BRIDE:_earn_mark(p)
		elif tick==p.soul_arrival+9:
			tell(&"soul_shut",p.side,p.pos)

static func contact_ready(o:Piece)->bool:
	if o.kind not in CONTACT_KINDS:return false
	if o.twin_flower():return o.flower_live()
	return o.transit<=0 and (o.kind!=EXTRA or o.age>=.40)

static func contact_shape_live(o:Piece)->bool:
	if o.is_mirror():return false
	# The moon is harmless while the ink is fading in or out.
	if o.kind==BOSS and o.style==R.QIN and (o.age<.52 or o.age>9.33):return false
	if o.kind==THUNDERFALL and o.age>0.:return false
	return true

static func contact(p:Pilot,o:Piece) -> bool:
	if not contact_shape_live(o):return false
	# The forward point and pommel of the pursuer are live, not its light.
	var at=o.pos
	if o.kind==BOLT and o.style==R.QIN:
		at=qin_nearest(o,p.pos,o.age)
	elif o.kind==EXTRA and o.style==R.SWORD:
		var axis=o.velocity.normalized()
		at=Geometry2D.get_closest_point_to_segment(p.pos,o.pos-33.*axis,o.pos+33.*axis)
	elif o.twin_flower():
		if not o.flower_live():return false
		# The moving throat is live, never the visible trail.
		at=Geometry2D.get_closest_point_to_segment(p.pos,o.flower_at(o.age-STEP),o.pos)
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
	p.streak = maxf(0,p.streak-STEP)
	p.recoil = maxf(0,p.recoil-STEP)
	p.blast_age += STEP
	p.cast_age += STEP
	if p.hero==R.BRIDE:p.parasol_pose+=STEP
	p.idle_fire += STEP
	if p.streak<=0 and p.chain>0:
		p.reset_streak()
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
		p.qin_stops.clear()
		p.queued_pick=false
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
	p.pos = p.pos.clamp(MOVE_MIN,MOVE_MAX)
	if abs(p.move.x)>0.03: p.last_dir = int(sign(p.move.x))
	if burst:
		_bomb(p)
	elif p.blast_age<1.81:
		var frame=roundi(p.blast_age/STEP)
		if frame==CONTACT[p.hero]:_sweep(p)
		var beat=ACCENTS[p.hero].find(frame)
		if beat>=0:bomb_accent.emit(p.side,p.hero,beat)
	var held:bool = cmd.get("hold",false)
	if p.hero==R.BEAST:
		if p.call_ready and not _active_pack(p.side):p.call_ready=false
		# A short second press during the throwing gesture orders the pack
		# on its first live step. No extra input channel is needed for replays.
		if held and not p.order_down:
			if p.cast_level>0:p.call_queued=true
			elif p.call_ready:_rally_pack(p)
		if p.call_ready and p.call_queued:
			p.call_queued=false
			_rally_pack(p)
		p.order_down=held
	if p.hero==R.BRIDE and not (held and p.cooldown<=0):
		Guide.advance(p,0,0)
	if held and p.cooldown<=0:
		if not p.charging:
			p.charging = true
			p.focus_tick = tick - 1
			p.qin_stops.clear()
			p.focus_origin=p.pos
			p.brush_path.clear()
			p.resounding=false
			tell(&"focus",p.side,p.pos)
		var interval:float = R.CHARGE[p.hero]
		if p.hero==R.BRIDE:
			var steps=tick-p.focus_tick
			var beat=roundi(interval/STEP)
			var ahead=steps+PAPER_LEAD
			Guide.advance(p,steps,beat)
			if steps==Guide.PICKUP:
				p.release_bundle(tick,1)
			elif ahead%beat==0 and ahead<=p.limit()*beat:
				p.release_bundle(tick,1+floori(float(ahead)/beat))
		p.charge = minf(interval*p.limit(),p.charge+STEP)
		var n = mini(p.limit(),floori(p.meter()+0.0001))
		if n>p.tier:
			p.tier = n
			p.tier_tick = tick
			tell(&"tier",p.side,p.pos,{"level":n})
		_focus(p)
	elif p.charging:
		p.charging = false
		# Releasing after just the first beat plants one string. It is
		# neither a tap nor a full cast and earns no aspect point.
		if p.tier==0 and p.hero==R.QIN and not p.qin_stops.is_empty():
			_lay_strings(p)
			p.cooldown=R.RECOVERY[R.QIN]
		if p.tier>0:
			# A release at the chime samples the last audible held frame.
			p.resounding=p.on_beat(tick-1)
			if p.hero==R.SWORD and absf(p.move.y)>.46:
				p.sword_gap=_spacing(p.move.y)
			p.cast_level = p.tier
			p.release_meter = p.meter()
			p.cast_age = 0
			p.cooldown = R.RECOVERY[p.hero]
			p.fire_timer = 0.18
			p.idle_fire = 0
			p.casts += 1
			if p.tier>=2: p.energy = maxi(0,p.energy-10*p.tier)
			tell(&"release",p.side,p.pos,{"level":p.tier})
		p.tier = 0
		p.charge = 0
	# A distinct normal-fire press during the 0.12 s planting motion
	# must survive on touch, keyboard, network play and recorded inputs.
	if p.hero==R.QIN and p.cast_level>0 and cmd.get("fire",false):p.queued_pick=true
	if p.cast_level>0 and p.cast_age+0.00001>=R.RELEASE[p.hero]:
		cast(p, p.cast_level)
		p.cast_level = 0
	if not p.charging and p.cast_level==0:
		p.fire_timer -= STEP
		# The controller decides whether to request a shot. Bots and older
		# scripted commands default to continuous fire. Silence accrues no shots.
		if not cmd.get("fire",true) and not p.queued_pick:
			p.fire_timer=maxf(.0,p.fire_timer)
		elif p.fire_timer<=0:
			p.queued_pick=false
			p.fire_timer += R.FIRE[p.hero]
			var shot = make(p.side,SHOT,p.pos+Vector2.UP*25)
			shot.style = p.hero
			# An earlier shot cannot play strings set down behind it.
			if p.hero==R.QIN:shot.casting_id=p.qin_at
			shot.sword_rate=shot_rate(p.side)
			shot.velocity = Vector2.UP*(base_shot_speed(p.hero)*shot.sword_rate)
			shot.radius = 15 if p.hero == R.SWORD else 10
			shot.life = 1.2
			p.recoil = 0.13
			p.idle_fire = 0
			if p.hero==R.FORGE:
				shot.variant=p.forge_beat
				p.forge_beat=(p.forge_beat+1)%3
				if shot.variant==2:
					shot.radius+=11.
				else:
					# Converge immediately onto the firing column.
					shot.pos.x+=13.*(shot.variant*2-1)
					shot.start=shot.pos
			tell(&"shoot",p.side,shot.pos,{"beat":shot.variant} if p.hero==R.FORGE else {})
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
	# One contact in the caster's lane. Damageable objects use the weapon
	# resolver, including armour, chain blasts, last-hit credit and rallies.
	# The one special privilege of a bomb is clearing unblockable EX attacks.
	for obj in pieces:
		if obj.side!=p.side or obj.dead or obj.age<.0:continue
		match obj.kind:
			FOE,MOON,ORB,RETURN,BOLT:
				_hit(obj,BOMB_POWER,p,0,true)
				if not obj.dead:continue
			EXTRA:obj.dead=true
			_:continue
		p.cleared+=1
		if sites.size()<32:
			if obj.twin_flower():
				if obj.flower_live():sites.append(obj.pos)
			else:sites.append(obj.target if obj.transit>.0 else obj.pos)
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
	p.paper_now=Vector4.ZERO
	p.paper_then=Vector4.ZERO
	p.paper_pins=Vector4.ZERO
	p.guide_wake.clear()
	p.charging = false
	p.charge = 0
	p.tier = 0
	p.call_ready=false
	p.call_queued=false
	p.resounding=false
	p.qin_stops.clear()
	p.queued_pick=false
	p.brush_path.clear()
	p.focus_origin=Vector2(-1,-1)
	p.cast_age = 10
	p.cast_level = 0
	p.hold_ai = 0
	tell(&"hurt",p.side,p.pos,{"amount":damage,"fatal":p.hp<=0})

func _lay_strings(p:Pilot):
	p.qin_at=tick
	p.qin_fade=tick+STRING_LIFE
	p.qin_rang=Vector2i(-1,-1)
	p.qin_chord=-1
	p.qin_touch=Vector2.ZERO
	p.qin_uses=Vector2i.ZERO
	p.qin_ringing=p.qin_stops.duplicate()
	p.qin_stops.clear()

func cast(p:Pilot, lv:int):
	var lane = p.side
	var anchors=cast_points(p)
	tell(&"cast",lane,p.pos,{"level":lv,"hero":p.hero})
	match p.hero:
		R.SWORD:
			for i in 3:
				var j:int=[0,-1,1][i]
				var sword = make(lane,SWORD,anchors[i])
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
				var stamp = make(lane,STAMP,anchors[j])
				if j==0:
					p.stroke_id=stamp.uid
					p.stroke_hit=false
				stamp.casting_id=p.stroke_id
				stamp.variant = j
				stamp.age = -j*0.107
				stamp.radius = 117
				stamp.damage = 5
				stamp.life = 0.60
		R.BEAST:
			p.call_ready=true
			for j in 4:
				var fox = make(lane,FOX,p.pos)
				fox.velocity = Vector2.UP.rotated((j-1.5)*0.46)*640
				fox.radius = 28
				fox.damage = 4
				fox.age = -j*0.07
				if j==0:
					p.pack_id=fox.uid
					p.first_hunter=-1
				fox.casting_id=p.pack_id
				fox.variant = j
				fox.life = 1.12
		R.FORGE:
			var end=p.focus_end if p.cast_level>0 and p.focus_end.x>=.0 else p.pos
			_forge(p,end,lv)
		R.QIN:
			_lay_strings(p)
	if lv>=2:
		var count:int=R.SECOND_EX[p.hero] if lv==2 else (0 if p.hero==R.FORGE else 2)
		for j in count:
			var wing:int=0 if count==1 else [-1,1,0][j]
			var pursuit=send(p,EXTRA,p.pos,wing,null,lv)
			if j==0 and pursuit.twin_flower():extra_release.emit(lane,R.BRIDE)
			# The later arrivals aim only after their own gate opens.
			if p.hero in [R.SEAL,R.QIN,R.BEAST] and j>0:
				pursuit.flight+=j*(.46 if p.hero==R.SEAL else (.37 if p.hero==R.QIN else .22))
				pursuit.transit=pursuit.flight
			if lv==3 and p.hero==R.SWORD:
				pursuit.entry_path=sword_entry(p.pos,wing)
		if lv==2:
			for j in 4-count:
				var slot:int=0 if count==3 else [-1,1,0][j]
				send(p,ORB,p.pos,slot)
		else:
			summon(p)
	if p.aspect_role()==R.QIN:
		if p.resounding:_earn_mark(p)
		else:p.aspect_points=0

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
	# Pull the live silk taut by moving sideways. A deliberate recall seals
	# this endpoint; the existing shadow keeps its usual area and lifetime.
	if q.fan_back() or p.charge>=.21 or p.blast_age<.556:q.thread_spent=true
	q.thread_tip=Vector2.ZERO
	if not q.thread_spent and absf(p.pos.x-q.pos.x)>=THREAD_REACH:
		q.thread_tip=p.pos+Vector2.UP*12.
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

func _forge(p:Pilot,end:Vector2,rank:int):
	var point=forge_point(end,rank)
	var tool=make(p.side,RELIC,end+Vector2.UP*23. if rank==HAMMER else point)
	tool.style=R.FORGE
	tool.variant=rank
	tool.target=point
	match rank:
		HAMMER:
			tool.radius=HAMMER_REACH
			tool.damage=HAMMER_DAMAGE
			tool.flight=maxf(.18,tool.start.distance_to(point)/HAMMER_SPEED)
			tool.life=tool.flight+2.1
		ANVIL:
			tool.life=.63
			tool.radius=ANVIL_RADIUS
			tool.damage=4
			tool.next_hit=ANVIL_TIME
		KILN:
			# Replacing a furnace never stacks two buffs on one projectile.
			for old in pieces+_pending:
				if old!=tool and old.kind==RELIC and old.variant==KILN and old.side==p.side:old.dead=true
			tool.life=KILN_SPAN
			tool.radius=KILN_MOUTH
			tool.damage=3
			tool.next_hit=.10

func _stoke(q:Piece):
	var p=pilots[q.side]
	if not p.charging or p.hero!=R.FORGE:
		q.dead=true
		return
	q.pos=forge_point(p.pos,BRAZIER)
	# This isn't a pilot shot. No recoil or consumption of a primed third hit.
	if q.age+.000001<q.next_hit:return
	q.next_hit+=BRAZIER_PERIOD*STEP
	q.flash=.14
	var spark=make(q.side,CINDER,q.pos+Vector2.UP*9.)
	spark.style=R.FORGE
	spark.variant=BRAZIER
	spark.damage=BRAZIER_DAMAGE
	spark.radius=15.
	spark.velocity=Vector2.UP*CINDER_SPEED
	spark.life=1.05
	tell(&"stoke",q.side,spark.pos)

func _open_kiln(tool:Piece):
	# A separate hammer leaves the mouth on ignition. It cannot hit anything
	# while airborne and cannot spend the smith's next normal attack.
	var heavy=make(tool.side,RELIC,tool.pos)
	heavy.style=R.FORGE
	heavy.variant=SUNDER
	heavy.target=forge_point(tool.pos,SUNDER)
	heavy.damage=SUNDER_DAMAGE
	heavy.radius=SUNDER_RADIUS
	heavy.next_hit=SUNDER_TIME
	heavy.life=SUNDER_TIME+.34

func _relic(q:Piece):
	if q.variant==BRAZIER:
		_stoke(q)
		return
	if q.variant==HAMMER:
		var last=q.pos
		if q.age<q.flight+.083:
			var u=minf(1.,q.age/q.flight)
			q.pos=q.start.lerp(q.target,u*(1.34-.34*u))
		else:
			if q.step==0:
				q.step=1
				q.hits.clear()
				tell(&"recall",q.side,q.pos)
			var hand=pilots[q.side].pos+Vector2.UP*23.
			q.pos=q.pos.move_toward(hand,HAMMER_SPEED*STEP)
			if q.pos.distance_squared_to(hand)<1.:q.step=2
		q.velocity=(q.pos-last)/STEP
		return
	if q.variant==SUNDER:
		q.pos=q.start.lerp(q.target,smoothstep(.0,SUNDER_TIME,q.age))
	if q.step==1:q.step=2
	if q.step>0 or q.age+.000001<q.next_hit:return
	# Step 1 is the only damaging frame. Feedback and collision share it.
	q.step=1
	tell(&"strike",q.side,q.pos,{"rank":q.variant,"radius":q.radius})
	if q.variant==SUNDER:
		q.pos=q.target
		return
	if q.variant==KILN:_open_kiln(q)
	var span=4 if q.variant==ANVIL else 1
	for i in range(-span,span+1):
		var petal=q.variant==ANVIL
		var start=q.pos+Vector2(i*(4. if petal else 48.),-7.)
		var cinder=make(q.side,CINDER,start)
		cinder.style=R.FORGE
		cinder.variant=q.variant
		cinder.casting_id=q.uid
		cinder.damage = 3
		cinder.radius = 18
		cinder.velocity=Vector2.UP.rotated(flower_angle(i) if petal else i*.103)*CINDER_SPEED
		cinder.life=1.7

func _temper(q:Piece):
	if q.variant<2:q.pos.x=q.start.x-13.*(q.variant*2-1)*smoothstep(.0,.104,q.age)
	if q.tempered:return
	# Test the swept segment, not the owner's current position or a timer.
	# Crossing from the front or being in the other lane never counts.
	for tool in pieces:
		if tool.kind!=RELIC or tool.variant!=KILN or tool.dead or tool.side!=q.side:continue
		if absf(q.pos.x-tool.pos.x)>KILN_MOUTH:continue
		if q.pos.y>=tool.pos.y and q.pos.y+q.velocity.y*STEP<tool.pos.y:
			q.tempered=true
			q.radius+=6.
			tool.flash=.132
			tell(&"temper",q.side,Vector2(q.pos.x,tool.pos.y),{"heavy":q.variant==2})
			if pilots[q.side].aspect_role()==R.FORGE:_earn_mark(pilots[q.side])
			return

func _hammer_splash(q:Piece,direct:Piece):
	var reach=HAMMER_SPLASH+(24. if q.tempered else .0)
	tell(&"strike",q.side,q.pos,{"rank":0,"radius":reach,"hot":q.tempered})
	for o in pieces:
		if o==direct or o.dead or o.side!=q.side or o.age<.0 or o.transit>.0:continue
		if o.kind not in [FOE,MOON,ORB,RETURN] or o.pos.y<SKY-15:continue
		if q.pos.distance_squared_to(o.pos)<(reach+o.radius)**2:
			_hit(o,2 if q.tempered else 1,pilots[q.side],0)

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
				var turn=.27 if q.commanded else .12
				q.velocity = q.velocity.rotated(clampf(q.velocity.angle_to(desired),-turn,turn))
		RELIC:
			_relic(q)
			return
		SHOT:
			if q.style==R.FORGE:_temper(q)
		SOUND:
			q.wave_shape()
		BLAST:
			q.radius = q.phase*smoothstep(0,0.17,q.age)
	q.pos += q.velocity*STEP

func _huntable(obj:Piece,lane:int)->bool:
	return obj.side==lane and not obj.dead and obj.age>=.0 and obj.transit<=.0 and obj.pos.y>=SKY and obj.kind in [FOE,ORB,RETURN]

func _active_pack(lane:int)->bool:
	for q in pieces:
		if q.kind==FOX and q.side==lane and not q.dead:return true
	return false

func _rally_pack(p:Pilot):
	var picked:Piece
	var best=INF
	for obj in pieces:
		if not _huntable(obj,p.side) or obj.pos.y>p.pos.y+obj.radius:continue
		var dx=absf(obj.pos.x-p.pos.x)
		if dx>HUNT_REACH+obj.radius:continue
		var score=dx*3.+absf(p.pos.y-obj.pos.y)
		if obj.kind in [ORB,RETURN]:score-=120.
		if score<best:
			best=score
			picked=obj
	if not picked:return
	var called=false
	for fox in pieces:
		if fox.kind!=FOX or fox.side!=p.side or fox.dead or fox.hits.has(picked.uid):continue
		fox.commanded=true
		fox.quarry=picked.uid
		called=true
	if called:
		p.call_at=tick
		p.call_point=picked.pos
		p.call_ready=false
		tell(&"rally",p.side,picked.pos)

func _prey(q:Piece):
	var best = null
	var dist = INF
	var reserved=[]
	for other in pieces:
		if other.uid==q.quarry and _huntable(other,q.side) and not q.hits.has(other.uid):return other
		if other.kind==FOX and other.side==q.side and not other.dead and other!=q and other.quarry:
			reserved.append(other.quarry)
	for obj in pieces:
		if not _huntable(obj,q.side) or q.hits.has(obj.uid):continue
		var d = q.pos.distance_to(obj.pos)
		if obj.uid in reserved:d+=1200.
		if d<dist:
			dist = d
			best = obj
	q.commanded=false
	q.quarry=best.uid if best else 0
	return best

# The unexpanded pitch is a point. The expanded note has a real swept,
# curved front: its trailing tips may arrive later than its midpoint.
static func string_contact(q:Piece,stop:Vector2,previous_y:float)->float:
	if stop.y>q.start.y:return INF
	var dx=stop.x-q.pos.x
	if q.kind==SHOT:
		if absf(dx)>STRING_SPAN or q.pos.y>stop.y or previous_y<stop.y:return INF
		return q.pos.x
	var near=maxf(.0,absf(dx)-STRING_SPAN)
	var far=minf(q.radius,absf(dx)+STRING_SPAN)
	if near>far or q.pos.y+WAVE_BEND*near*near>stop.y:return INF
	var behind=stop.y-previous_y
	if behind>WAVE_BEND*far*far:return INF
	return q.pos.x+signf(dx)*maxf(near,sqrt(maxf(.0,behind)/WAVE_BEND))

func _cross_strings(q:Piece):
	var p:Pilot=pilots[q.side]
	if q.casting_id!=p.qin_at or tick>=p.qin_fade:return
	var pulse=0
	var previous_y=q.pos.y-q.velocity.y*STEP
	# The player can fly down between beats. Process the nearer row first.
	var stops=p.qin_ringing
	var reversed=stops.size()==2 and stops[1].y>stops[0].y
	for j in stops.size():
		var i=1-j if reversed else j
		var bit=1<<i
		if q.strings_passed&bit:continue
		var stop:Vector2=stops[i]
		var x=string_contact(q,stop,previous_y)
		if x==INF:continue
		q.strings_passed|=bit
		if not p.can_ring(i,tick):continue
		pulse|=bit
		q.wave_mask|=bit
		p.qin_rang[i]=tick
		p.qin_touch[i]=x-stop.x
		p.qin_uses[i]+=1
		var accent=1
		if q.wave_mask==3:
			q.wave_split=q.age
			q.damage+=STRING_POWER
			p.qin_chord=tick
			accent=3 if p.qin_uses[i]==STRING_TAKES else 2
		else:
			# Keep identity, origin and the existing hits of this shot.
			q.kind=SOUND
			q.wave_open=q.age
			q.velocity=Vector2.UP*WAVE_SPEED
			q.life=q.age+WAVE_LIFE
			q.variant=p.qin_uses[i]-1
			q.damage=WAVE_DAMAGE
		q.wave_shape()
		tell(&"resonate",q.side,Vector2(x,stop.y),{"level":accent,"note":q.variant,"stop":i,"mask":q.wave_mask})
	if pulse!=0:_pluck(p,pulse)

# Local shock and the travelling wave are distinct. Armour absorbs one
# shock. Two coincident strings on a single crossing strike each foe once.
func _pluck(p:Pilot,pulse:int):
	for obj in pieces:
		if obj.dead or obj.side!=p.side or obj.kind!=FOE or obj.age<0. or obj.transit>0. or obj.pos.y<SKY-15.:continue
		for i in p.qin_ringing.size():
			if not (pulse&(1<<i)):continue
			var v:Vector2=obj.pos-p.qin_ringing[i]
			if absf(v.x)>STRING_SPAN+obj.radius or absf(v.y)>STRING_BAND+obj.radius:continue
			_hit(obj,1,p,0)
			break

static func attack_live(q:Piece)->bool:
	if q.kind==STAMP:return q.age>=.22 and q.age<=.37
	if q.kind==BLAST:return q.age<=BLAST_ACTIVE
	if q.kind==RELIC and q.variant!=HAMMER:return q.step==1
	return true

static func sword_tail(q:Piece)->float:
	return minf(180.,q.age*630.)

func _collide(q:Piece):
	if q.style==R.QIN and q.kind in [SHOT,SOUND] and q.strings_passed!=3:_cross_strings(q)
	if not attack_live(q):return
	for obj in pieces:
		if q.dead: return
		if obj.dead or obj.side!=q.side or obj.age<0 or obj.transit>0: continue
		if obj.kind not in [FOE,MOON,FIEND,ORB,RETURN,BOLT] or obj.pos.y < SKY-15: continue
		if obj.kind in [FIEND,MOON] and q.kind!=BLAST:continue
		if obj.kind==BOLT and q.kind==SHOT: continue
		# The automatic brazier never chooses a fireball for the player.
		if q.kind==CINDER and q.variant==BRAZIER and obj.kind not in [FOE,MOON]:continue
		if q.hits.get(obj.uid,-1.0)>q.age: continue
		var v:Vector2 = obj.pos-q.pos
		if obj.kind==BOLT and obj.style==R.QIN:
			v=qin_nearest(obj,q.pos,obj.age)-q.pos
		var hit = v.length_squared() < (obj.radius+q.radius)**2
		if q.kind==SWORD:
			hit = absf(v.x)<obj.radius+q.radius and v.y>=-obj.radius-42 and v.y<obj.radius+sword_tail(q)
		elif q.kind==SOUND:
			hit = q.wave_hits(v,obj.radius)
		elif q.kind==FAN and not hit:
			# The tips share the umbrella's hit registry. Crossing five
			# strands on the same tick must never deal five hits.
			for tip in q.salvo:
				var edge=qin_nearest(obj,tip,obj.age) if obj.kind==BOLT and obj.style==R.QIN else obj.pos
				if edge.distance_squared_to(tip)<(obj.radius+SILK_RADIUS)**2:
					hit=true
					break
			if not hit and q.tethered() and obj.kind in [ORB,RETURN]:
				var nearest=Geometry2D.get_closest_point_to_segment(obj.pos,q.pos,q.thread_tip)
				if nearest.distance_squared_to(obj.pos)<(obj.radius+THREAD_RADIUS)**2:
					q.thread_spent=true
					tell(&"snare",q.side,nearest)
					_hit(obj,obj.hp,pilots[q.side],0)
					continue
		if not hit: continue
		var power:int = q.damage
		if q.kind==CINDER and q.casting_id>0:
			if obj.flower_hits==null:obj.flower_hits={}
			var used:int=obj.flower_hits.get(q.casting_id,0)
			if used>=(FLOWER_LIMIT if q.variant==ANVIL else 1):continue
			obj.flower_hits[q.casting_id]=used+1
			power=maxi(1,power-used)
		q.hits[obj.uid] = q.age + (0.30 if q.kind==FAN else 5.0)
		# The sword fires less frequently but can split two-hit enemies in one stroke.
		if q.kind == SHOT and obj.kind in [FOE,ORB,RETURN]:
			power = maxi(power,Piece.basic_power(q.style))
		if q.kind==SHOT and q.style==R.FORGE:
			if q.variant==2:power+=HAMMER_BONUS
			if q.tempered:power+=TEMPER_BONUS
		if q.kind==SHOT and q.style==R.SEAL:
			paper_struck.emit(q.side,obj.pos)
		_hit(obj,power,pilots[q.side],q.chain,false,q.cascade_root)
		if q.kind in [SWORD,STAMP,FOX,CINDER]:_mark_contact(q,obj)
		if q.kind==SHOT and q.style==R.FORGE and q.variant==2:
			_hammer_splash(q,obj)
		if q.kind in [SHOT,CINDER]:
			# A quenched chisel pierces once. A hammer always bursts on contact.
			q.dead=not (q.tempered and q.variant!=2 and q.hits.size()<2)
		if q.kind==FOX:
			q.step += 1
			if q.step>=2: q.dead = true

# Only real contacts earn marks. Each blade, thunder contact and pack has
# its own hit identity. Hits on a bolt or a chain explosion never count.
func _mark_contact(q:Piece,obj:Piece):
	var p=pilots[q.side]
	var enemy=obj.kind in [FOE,MOON]
	match q.kind:
		SWORD:
			if p.aspect_role()!=R.SWORD or not enemy:return
			q.aspect_hits+=1
			if q.aspect_hits==2:_earn_mark(p)
		STAMP:
			if p.aspect_role()!=R.SEAL or q.casting_id!=p.stroke_id:return
			if not enemy and obj.kind not in [ORB,RETURN]:return
			p.stroke_hit=true
			_earn_mark(p)
		FOX:
			if p.aspect_role()!=R.BEAST or not enemy or not obj.dead or p.pack_id!=q.casting_id:return
			if p.first_hunter==-1:p.first_hunter=q.variant
			elif p.first_hunter>=0 and q.variant!=p.first_hunter:
				p.first_hunter=-2
				_earn_mark(p)
		CINDER:
			if p.aspect_role()==R.FORGE and q.variant==BRAZIER and enemy:_earn_mark(p)

func _earn_mark(p:Pilot):
	if p.hp<=0:return
	var goal:int=R.ASPECT_GOALS[p.aspect_role()]
	# The kiln opens alongside its array. Keep earned progress, but never
	# bank or queue a replacement: the last action must follow departure.
	if p.aspect_points+1>=goal:
		summon(p,true)
		return
	p.aspect_points+=1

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

func _beckon(p:Pilot,o:Piece):
	if p.aspect_role()!=R.BRIDE or p.side!=o.side or p.guarded() or p.hp<=0:return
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

static func cascade_hp(count:int)->int:
	if count>=16:return 5
	if count>=11:return 4
	return 3 if count>=6 else 2

static func cascade_sends(count:int,fever:bool)->bool:
	if fever:return count>=CASCADE_FEVER_START
	return count>=CASCADE_START and count%CASCADE_INTERVAL==0

func _retire_blast(root:int):
	if not cascades.has(root):return
	var state:Vector2i=cascades[root]
	state.y-=1
	if state.y==0:cascades.erase(root)
	else:cascades[root]=state

func _join_cascade(p:Pilot,root:int)->int:
	var state:Vector2i=cascades.get(root,Vector2i.ZERO)
	state.x+=1 # total hits across all sibling branches
	state.y+=1 # live blasts, including newly queued children
	cascades[root]=state
	p.best_cascade=maxi(p.best_cascade,state.x)
	if state.x>=2:
		p.cascade=state.x
		p.cascade_tick=tick
	return state.x

func _score_blast(p:Pilot,b:Piece,count:int):
	var bonus=blast_bonus(b.chain)
	p.kills+=1
	p.energy = mini(30,p.energy+(4 if p.fever>0 else 2))
	p.chain+=1
	p.best=maxi(p.best,p.chain)
	p.streak=STREAK_TIME
	p.streak_depth=maxi(p.streak_depth,b.chain)
	p.streak_bonus+=bonus
	p.best_depth=maxi(p.best_depth,b.chain)
	p.bonus_score+=bonus
	p.score += 100+mini(15,p.chain-1)*25+bonus
	tell(&"pop",p.side,b.pos,{
		"chain":p.chain,"cascade":count,"power":b.phase,
		"depth":b.chain,"damage":b.damage,"bonus":bonus,
	})

func _detonate(o:Piece,p:Pilot,depth:int,root:int,swept:bool):
	var b=make(p.side,BLAST,o.pos)
	b.swept=swept
	b.life=BLAST_LIFE
	b.chain=depth+1
	b.damage=blast_damage(b.chain)
	if o.kind==FOE:
		var rank=clampi(o.max_hp,1,FOE_BLAST.size())
		b.phase=FOE_BLAST[rank-1]
		b.damage=mini(blast_damage(BLAST_CAP),b.damage+maxi(0,rank-3))
	else:
		b.phase=RELAY_RADIUS+mini(6,b.chain)*RELAY_GROWTH
	b.cascade_root=root if root!=0 else b.uid
	var count=_join_cascade(p,b.cascade_root)
	# Reflected fireballs already paid their own score. They still relay the blast.
	if o.kind in [FOE,MOON]:_score_blast(p,b,count)
	if not cascade_sends(count,p.fever>0):return
	p.cascade_fire_tick=tick
	var orb=send(p,ORB,b.pos)
	var strength=cascade_hp(count)
	orb.scale_hp(strength)
	orb.radius=BASE_RADIUS+CASCADE_ORB_GROWTH*(strength-2)

func _hit(o:Piece, amount:int, p:Pilot, depth:int, swept=false,root:int=0):
	if o.dead or o.is_aspect():return
	if o.kind==MOON and root==0:return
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
			if root!=0:_detonate(o,p,depth,root,false)
		BOLT:
			tell(&"hit",p.side,o.pos,{"target":BOLT})
		FOE, MOON:
			if o.kind==MOON:
				p.fever = 10
				tell(&"fever",p.side,o.pos)
			elif not swept:
				# The procession already owns the coffin during this beat.
				# Suppress only its pickup animation, never score or blasts.
				_beckon(p,o)
			_detonate(o,p,depth,root,swept)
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

# Both hearts start on the bride and pass through the same fixed position.
# The first bloom dips under the second one, then floats up. Bend sideways
# on steep shots, keeping x monotonic so neither heart crosses back.
func _cast_flower(q:Piece):
	q.start=q.home
	var chord=q.target-q.home
	var span=chord.length()
	var height=clampf(29.+.235*span,78.,244.)
	var bow=Vector2(-chord.y*signf(chord.x),absf(chord.x)).normalized()*height
	var limit=.22*absf(chord.x)
	bow.x=clampf(bow.x,-limit,limit)
	# For a quadratic, the largest safe drop is (sqrt(a)+sqrt(b))²/4,
	# with a and b the two clearances. Use three quarters of that curve
	# for a soft dip. At the bottom it flattens without flipping upwards.
	var room=sqrt(maxf(.0,844.-q.home.y))+sqrt(maxf(.0,844.-q.target.y))
	bow.y=minf(bow.y,.25*room*room)
	q.cast_bow=bow*.75*(.79-.21*q.variant)
	q.flight=q.bloom_time()+clampf((span+.56*height)/1000.,.64,1.60)
	q.transit=q.flight
	q.life=q.flight+3.
	q.velocity=Vector2.ZERO

# Use the two scatter draws of a single conversion. Both blossoms remember
# the same snapshot, so moving the defender cannot steer either of them.
func _twin_flowers(p:Pilot,where:Vector2,rally:int)->Piece:
	var lane=1-p.side
	var aim=pilots[lane].pos
	var direction=1. if lane==1 else -1.
	var scatter=Vector2(rng.randf_range(-9.,9.)*direction,rng.randf_range(-6.,6.))
	var centre=where.clamp(Vector2(70.,166.),Vector2(WIDTH-70.,782.))
	var shift=Vector2(-direction*WIDTH,0.)
	var travel=clampf(where.distance_to(aim-shift)/BLOOM_SPEED,.42,1.55)
	var first:Piece
	for wing in [-1,1]:
		var q=make(p.side,EXTRA,where)
		q.style=R.BRIDE
		q.reflected_extra=true
		q.variant=wing
		q.rally=rally
		q.radius=31.
		q.scale_hp(3)
		var mark=aim+scatter+Vector2(-8.*direction,22.)*wing
		_transfer(q,lane,mark.clamp(Vector2(36.,126.),Vector2(WIDTH-36.,835.)))
		q.start=centre+shift+Vector2(-31.*direction,54.)*wing
		var mid_y=(q.start.y+q.target.y)*.5
		var room=(mid_y-109.) if wing<0 else (844.-mid_y)
		q.phase=wing*minf(clampf(absf(q.target.x-q.start.x)*.119,18.,108.),maxf(.0,room*.5))
		q.flight=q.bloom_time()+travel
		q.transit=q.flight
		q.life=q.flight+3.
		if wing<0:first=q
	p.ex_count+=1
	p.sent+=1
	tell(&"send",p.side,where,{"kind":EXTRA,"at":aim})
	return first

func _fly_flower(q:Piece,dt:float):
	if q.reflected_extra and q.variant<0 and q.age+.000001>=BLOOM_TIME and q.age-dt+.000001<BLOOM_TIME:
		extra_release.emit(q.owner,R.BRIDE)
	var previous=q.pos
	q.pos=q.flower_at(q.age)
	q.velocity=(q.pos-previous)/dt
	q.transit=maxf(.0,q.flight-q.age)
	if q.transit<=.0 and (q.age>q.life or q.pos.y< -90. or q.pos.y>990.
			or (q.side==1 and q.pos.x>WIDTH+90.) or (q.side==0 and q.pos.x< -90.)):
		q.dead=true

# Select both exits from one local sequence. The second wing gets the
# same pair without advancing wave, loot or counterattack randomness.
# Nothing is shifted after the first visible frame of the fissure.
func _rift_exit(p:Pilot,receiver:Pilot,o:Piece)->Vector2:
	var index=p.ex_count-int(o.variant>0)
	var draw=RandomNumberGenerator.new()
	draw.seed=(sim_seed & 0x7fffffff)*991+index*1013+p.side*7919
	var a=Vector2.ZERO
	var b=Vector2.ZERO
	# Test all four edges and both diagonals if random draws cluster
	# around the defender. A rare seed must not shorten the dodge window.
	for j in 46:
		if j<40:
			a=RIFT_INSET.position+Vector2(draw.randf(),draw.randf())*RIFT_INSET.size
			b=RIFT_INSET.position+Vector2(draw.randf(),draw.randf())*RIFT_INSET.size
		else:
			var corners=[RIFT_INSET.position,Vector2(RIFT_INSET.end.x,RIFT_INSET.position.y),
				RIFT_INSET.end,Vector2(RIFT_INSET.position.x,RIFT_INSET.end.y)]
			a=corners[(j-40)%4]
			b=corners[(j-40+(1 if j<44 else 2))%4]
		if receiver.pos.distance_to(a)<RIFT_MIN_RANGE:continue
		if o.variant!=0:
			# Two distinct lines of approach. Parallel and head-on pairs
			# would look like one blade when viewed down their common axis.
			if receiver.pos.distance_to(b)<RIFT_MIN_RANGE:continue
			if a.distance_to(b)<RIFT_MIN_PAIR:continue
			var cosine=absf(receiver.pos.direction_to(a).dot(receiver.pos.direction_to(b)))
			if cosine>.878:continue
		break
	var at=a
	if o.variant!=0:
		var left=a if a.x<b.x else b
		var right=b if a.x<b.x else a
		o.rift_flank=left.direction_to(right)
		at=left if o.variant<0 else right
	o.rift_normal=at.direction_to(o.sword_aim(receiver))
	if o.rift_normal.is_zero_approx():o.rift_normal=at.direction_to(receiver.pos)
	return at

func send(p:Pilot, kind:StringName, where:Vector2, variant=0, bounced:Piece=null, tier:int=0):
	if kind==EXTRA and bounced and p.hero==R.BRIDE:
		return _twin_flowers(p,where,bounced.rally)
	var other = pilots[1-p.side]
	var obj = make(p.side,kind,where)
	obj.style = p.hero
	obj.variant = variant
	var spread= rng.randf_range(-170,170) if variant==0 else 122.0*variant
	var x=clampf(other.pos.x*0.60 + 160 + spread, 72,728)
	var gate_y=ENTRY_Y
	obj.radius = 21
	obj.scale_hp(3)
	if bounced:
		obj.reflected_extra=kind==EXTRA
		obj.rally=bounced.rally if obj.reflected_extra else bounced.rally+1
	if kind in [ORB,RETURN]:
		obj.radius=BASE_RADIUS+obj.rally*RADIUS_GAIN
		if bounced:
			obj.radius=clampf(bounced.radius+RADIUS_GAIN,obj.radius,obj.radius+10.)
			obj.scale_hp(maxi(3,bounced.max_hp))
		x=_aim_ember(p,other,obj,spread)
	if kind==EXTRA:
		p.ex_count += 1
		obj.radius = [30,34,33,25,31,28][p.hero]
		obj.life = 4
		x = clampf(other.pos.x + (variant if variant!=0 else rng.randf_range(-1,1))*160,70,730)
		if p.hero==R.SWORD:
			var exit_point=_rift_exit(p,other,obj)
			x=exit_point.x
			gate_y=exit_point.y
		elif p.hero==R.QIN:
			# Opposite banks answer one another. The third beat and the
			# converted fireball enter by the bank closest to the defender.
			var left=variant<0 or (variant==0 and other.pos.x<WIDTH*.5)
			x=40. if left else WIDTH-40.
			# Reserve three separate heights at the start of the phrase.
			# Moving vertically before a later entry really leaves that note.
			gate_y=clampf(other.pos.y+variant*88.,144.,826.)
		elif p.hero==R.FORGE:
			x=205. if (variant<0 or (variant==0 and other.pos.x<WIDTH*.5)) else WIDTH-205.
			gate_y=180.
		obj.velocity = Vector2.DOWN*320
	p.sent += 1
	if kind==EXTRA and obj.style==R.BRIDE and tier==2:
		_transfer(obj,other.side,other.pos)
		_cast_flower(obj)
	else:
		_transfer(obj,other.side,Vector2(x,gate_y))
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
		R.SEAL:return o.start+o.velocity*minf(t,.88)+Vector2.DOWN*maxf(.0,t-1.22)*830.
		R.BEAST:return o.start+o.velocity*1.26*t
		R.FORGE:
			var v=o.start+o.velocity*t*1.20
			v.x=764.-absf(fposmod(v.x-36.,1456.)-728.)
			return v
		R.QIN:return o.start+o.velocity*t+Vector2(0.,22.*sin(7.*t))
	return o.start

static func bolt_path(origin:Vector2,velocity:Vector2,style:int,variant:int,t:float)->Vector2:
	var pt=origin+velocity*t
	if style==R.QIN:
		if variant==RIPPLE:return origin
		if variant==DIZI:pt.y+=wind_curve(pt.x)*wind_amplitude(origin.y)
	elif style==R.BRIDE:pt.x+=sin(3.87*t)*27.*variant
	return pt

func _hazard(o:Piece,dt:float=STEP):
	var p=pilots[o.side]
	if o.kind==EXTRA:
		if o.step==0:
			o.step=1
			o.target=p.pos
			if o.style==R.SWORD:
				o.target=o.sword_aim(p)
			var speed=PURSUIT_SPEED*o.sword_rate if o.style==R.SWORD else 370.
			o.velocity=o.pos.direction_to(o.target)*speed
			if o.style==R.SEAL:
				# The first scroll and a converted ember mark the current
				# column. The second reserves space on the escape side once.
				if o.variant>0:
					var lead=90.*p.move.x if absf(p.move.x)>.3 else 96.*p.last_dir
					o.target.x=clampf(o.target.x+lead,42.,758.)
				o.velocity=Vector2((o.target.x-o.start.x)/.88,303.)
			elif o.style==R.FORGE:
				# Aim at the reflected point, guaranteeing one real bank on
				# the near wall before the blade sweeps across the old position.
				var wall=36. if o.start.x<WIDTH*.5 else WIDTH-36.
				var mirror=Vector2(2.*wall-o.target.x,maxf(372.,o.target.y))
				o.velocity=o.start.direction_to(mirror)*542.
			elif o.style==R.QIN:
				o.target.y=o.start.y
				o.velocity=Vector2(513.*signf(WIDTH*.5-o.start.x),.0)
			if o.velocity.length_squared()<.001:o.velocity=o.rift_normal*speed
			tell(&"aim",o.side,o.pos,{"to":o.target,"hero":o.style})
		var moment=1.62 if o.style==R.SEAL else .40
		if o.age>=moment and o.age-dt<moment:
			extra_release.emit(o.side,o.style)
		if o.age<.40:return
		var t=o.age-.40
		if o.style==R.BEAST:
			if t<(.97 if o.variant!=0 else 1.09):
				var dir=o.pos.direction_to(p.pos)
				o.velocity=o.velocity.rotated(clampf(o.velocity.angle_to(dir),-.022*dt/STEP,.022*dt/STEP))
			o.pos+=o.velocity*dt*1.26
		else:o.pos=extra_path(o,t)
		return
	if o.kind==BOLT:
		o.pos=bolt_path(o.start+o.sword_offset,o.velocity,o.style,o.variant,o.age)
		if o.style==R.QIN and absf(o.pos.x-400.)>490.:o.dead=true
		return
	if o.fall_to.y>.0:
		o.fall(o.age)
		return
	o.pos+=o.velocity*dt

# A paid cast and a completed personal rite share this single entry point.
# Repeated calls cannot replace an active cast, reset its clock or consume
# an opposing salvo. Spending a mark never spends spirit or sends escorts.
func summon(p:Pilot,earned:=false)->bool:
	if manifestation(p.side)!=null:return false
	p.bosses+=1
	if earned:
		p.passive_summons+=1
		p.aspect_points=0
	var boss = make(1-p.side,BOSS,Vector2(400,-30))
	boss.owner = p.side
	boss.style = p.hero
	if boss.style==R.QIN:boss.pos=QIN_MOON
	boss.radius = 53
	boss.scale_hp(0)
	boss.life = 10
	boss.next_hit = 1.35
	if boss.style==R.FORGE:_unfold_mirrors(boss,p.bosses)
	tell(&"summon",boss.side,boss.target if p.hero==R.FORGE else Vector2(400,180),{"hero":p.hero,"passive":earned})
	return true

static func mirror_interval()->float:
	return maxf(PERIOD*R.BOSS_RHYTHM[R.FORGE][0],Glass.WARNING+Glass.HOP*5.+Glass.HOLD+Glass.AFTER+STEP)

func _unfold_mirrors(hub:Piece,cast:int):
	var positions=Glass.layout(sim_seed,cast,pilots[hub.side].pos)
	hub.next_hit=Glass.FIRST
	# The last hop, hold and afterglow of pass two set the actual timer.
	var finish=Glass.FIRST+mirror_interval()+(positions.size()-1)*Glass.HOP+Glass.HOLD+Glass.AFTER
	hub.life=(floori(finish/STEP)+1)*STEP
	hub.radius=46.
	hub.target=positions[0]
	for i in range(1,positions.size()):
		var facet=make(hub.side,MIRROR,positions[0])
		facet.style=R.FORGE
		facet.owner=hub.owner
		facet.mirror_parent=hub.uid
		facet.variant=i
		facet.life=hub.life
		facet.radius=31.
		facet.scale_hp(0)
		facet.target=positions[i]
		facet.mirror_normal=facet.target.direction_to(hub.target)

func _dismiss_mirrors(hub:Piece):
	hub.salvo=[]
	for o in pieces+_pending:
		if o.kind==MIRROR and o.mirror_parent==hub.uid:o.dead=true

func _resolve_light(hub:Piece):
	if hub.salvo.is_empty() or hub.age<hub.mirror_at:return
	var elapsed=hub.age-hub.mirror_at
	if hub.next_hit==hub.mirror_at:
		hub.next_hit+=mirror_interval()
		hub.step+=1
		tell(&"volley",hub.side,hub.pos,{"style":R.FORGE})
	var idx=floori(elapsed/Glass.HOP)
	if idx>0 and idx<hub.salvo.size() and elapsed-idx*Glass.HOP<STEP:
		tell(&"glass",hub.side,hub.salvo[idx][0],{"hop":idx})
	if elapsed>(hub.salvo.size()-1)*Glass.HOP+Glass.HOLD+Glass.AFTER:
		hub.salvo.clear()
		return
	var defender=pilots[hub.side]
	if not hub.mirror_caught and not defender.guarded() and Glass.danger(hub,defender.pos,HURT_RADIUS):
		_hurt(defender,Glass.POWER,BOLT)
		hub.mirror_caught=true

# All three heads share their geometry with telegraphs, bot and collision.
# The axis of a wind blade remains vertical as its centre describes an S.
static func wind_curve(x:float)->float:
	return 39.*sin((x-17.)*TAU/766.)

# Both banks have zero displacement. Reduce the bend near the top and
# bottom so the entire warning stays visible, even on a corner lock.
static func wind_amplitude(y:float)->float:
	return clampf(minf(y-143.,BOTTOM-y)/116.,.0,1.)

static func wind_level(aim:Vector2)->float:
	var shift=wind_curve(aim.x)
	if aim.y-shift<259.:return 143.+(aim.y-143.)/(1.+shift/116.)
	if aim.y-shift>BOTTOM-116.:return BOTTOM-(BOTTOM-aim.y)/(1.-shift/116.)
	return aim.y-shift

static func qin_axis(velocity:Vector2,variant:int)->Vector2:
	return Vector2.DOWN*WIND_WING if variant==DIZI else velocity.normalized().orthogonal()*QIN_WING

static func ripple_size(age:float)->float:
	return 48.+300.*maxf(.0,age)

static func qin_nearest(q:Piece,point:Vector2,age:float)->Vector2:
	if q.variant==RIPPLE:
		var gap=q.velocity.normalized()
		var offset=point-q.start
		var angle=gap.angle_to(offset)
		# Test the circular end caps too. No invisible wall across the hole.
		var u=gap.rotated(clampf(absf(angle),RIPPLE_GAP,PI)*(-1. if angle<.0 else 1.))
		return q.start+u*ripple_size(age)
	var centre=bolt_path(q.start,q.velocity,R.QIN,q.variant,age)
	var axis=qin_axis(q.velocity,q.variant)
	return Geometry2D.get_closest_point_to_segment(point,centre-axis,centre+axis)

static func qin_pick(at:Vector2)->Vector2:
	# At the top of the arena a short thread can run along the instrument
	# before it is picked. Keep even a corner shot mostly longitudinal.
	var rise=maxf(42.,at.y-203.)
	var top=maxf(1.,at.y-143.)
	var bottom=maxf(1.,BOTTOM-at.y)
	var lo=maxf(-.76,maxf((at.x-754.)/top,(46.-at.x)/bottom))
	var hi=minf(.76,minf((at.x-46.)/top,(754.-at.x)/bottom))
	return at-Vector2(clampf((at.x-156.)/rise,lo,hi),1.)*rise

static func qin_plan(q:Piece,target:Vector2):
	var voice=qin_voice(q.step)
	if voice==0:
		q.target=target
		var src=qin_pick(target)
		q.salvo.append([src,src.direction_to(target)*628.,QIN_CUT])
	elif voice==1:
		# Aim the S at the new position and solve the actual crossing with
		# the first cut. The maximum slope product is below .25, so eight
		# deterministic iterations are enough even at opposite corners.
		var old=q.target
		var slope=(old.x-qin_pick(old).x)/maxf(42.,old.y-203.)
		var level=wind_level(target)
		var y=level
		for j in 8:y=level+wind_curve(old.x+slope*(y-old.y))*wind_amplitude(level)
		q.target=Vector2(old.x+slope*(y-old.y),y)
		var bank=783. if q.step==1 else 17.
		var src=Vector2(bank,level)
		q.salvo.append([src,Vector2(-664. if bank>400. else 664.,0.),DIZI])
	else:
		# The final sustained note is a fresh, visibly marked lock.
		if q.step>=6:q.target=target
		var gap=Vector2(400.,518.)-q.target
		if gap.length_squared()<6400.:gap=Vector2(1. if q.step==2 else -1.,-.56)
		q.salvo.append([q.target,gap.normalized(),RIPPLE])

static func qin_trace(shot:Array)->PackedVector2Array:
	var path=PackedVector2Array()
	for j in 47:
		var at=bolt_path(shot[0],shot[1],R.QIN,shot[2],j*.034)
		if at.x<4. or at.x>796. or at.y>893. or at.y<91.:break
		path.append(at)
	return path

# Two three-beat phrases and a cadential unison. Both performers,
# motion warnings and audio use this function, including replay seeks.
static func qin_voice(beat:int)->int:
	return 2 if beat>=6 else beat%3

static func _boss_at(t:float)->Vector2:
	return Vector2(400.+sin(t*1.67)*218.,lerpf(-30,181,smoothstep(.0,.74,t))+sin(t*3.)*12.-maxf(.0,t-LAST_VOLLEY)*340.)

func _scatter_thunder(q:Piece,src:Vector2):
	# Draw once on lift. The match seed, summon and beat also reconstruct a
	# paused replay without disturbing waves, drops or either pilot's RNG.
	var draw=RandomNumberGenerator.new()
	draw.seed=(sim_seed & 0x7fffffff)*1009+pilots[q.owner].bosses*7919+q.step*6151
	for i in THUNDER_COUNT:
		var point=Vector2.ZERO
		var best=-1.
		# Keep two random strikes in the lower third. Sample the other two
		# across the lane. Never sample or follow the defender's position.
		for attempt in 72:
			var candidate=THUNDER_BOUNDS.position+Vector2(draw.randf(),draw.randf())*THUNDER_BOUNDS.size
			if i<2:candidate.y=lerpf(600.,THUNDER_BOUNDS.end.y,draw.randf())
			candidate=candidate.round()
			var room=candidate.distance_to(src)
			for prior in q.salvo:
				room=minf(room,candidate.distance_to(prior[0]))
				# Two vertical discharges must not read as a single flash.
				room=minf(room,absf(candidate.x-prior[0].x)*3.1)
			if room>best:
				best=room
				point=candidate
			if best>=THUNDER_SPACING:break
		if best<THUNDER_SPACING:
			# If the last point cannot fit, stagger two pairs. Even the
			# closest diagonal is longer than the minimum separation.
			q.salvo.clear()
			var mirror=draw.randf()<.5
			for j in THUNDER_COUNT:
				var x=draw.randi_range(96,165)+[0,2,1,3][j]*178
				if mirror:x=WIDTH-x
				var y=draw.randi_range(667,798) if j<2 else draw.randi_range(414,476)
				q.salvo.append([Vector2(x,y),Vector2.ZERO,j])
			return
		q.salvo.append([point,Vector2.ZERO,i])

func _thunderfall(q:Piece):
	var p=pilots[q.side]
	for shot in q.salvo:
		var mark=make(q.side,THUNDERFALL,shot[0])
		mark.owner=q.owner
		mark.style=R.SEAL
		mark.variant=shot[2]
		mark.radius=THUNDER_DANGER-HURT_RADIUS
		mark.life=THUNDER_FADE
		if contact(p,mark):_hurt(p,3,BOLT)

# Clip a locked ray to its own playfield. Both renderers use this endpoint.
static func peak_guide(shot:Array)->Vector2:
	var src:Vector2=shot[0]
	var dir:Vector2=shot[1].normalized()
	var reach=1250.
	if absf(dir.x)>.00001:
		reach=minf(reach,((799. if dir.x>0. else 1.)-src.x)/dir.x)
	if absf(dir.y)>.00001:
		reach=minf(reach,((886. if dir.y>0. else 94.)-src.y)/dir.y)
	return src+dir*maxf(.0,reach)

# The centre blade pins the marked position. The other four hold lanes,
# cut off a stride, or cross over above the target. Nothing homes after lock.
static func peak_plan(q:Piece,p:Pilot,src:Vector2):
	var target=p.pos
	var beat=q.step%7
	# Fan, intercept, cross. Repeat, then close the two outer blades
	# across a tighter central fan. Distances are at the marked depth.
	var cross_cut=beat in [2,5,6]
	var pursuit=beat in [1,4]
	var inner=142. if pursuit else 117.
	var gap=inner
	if cross_cut:
		inner=44. if beat==6 else 46.
		gap=48. if beat==6 else 61.
	var forward=signf(p.move.x) if pursuit and absf(p.move.x)>.18 else .0
	var slots=2-int(forward)
	while slots>0 and target.x-inner-(slots-1)*gap<46.:slots-=1
	while slots<4 and target.x+inner+(3-slots)*gap>WIDTH-46.:slots+=1
	# Keep an escape on the inside if the whole cross must fit on one flank.
	if cross_cut and slots in [0,4]:gap=minf(gap,50.)
	var speed=VOLLEY_SPEED*PEAK_SPEED
	var lead=p.move.x*R.SPEED[p.hero]*(WINDUP+src.distance_to(target)/speed)
	for i in 5:
		var j=i-2
		var pt=src+Vector2(88*j,-abs(j)*17)
		# Near a wall, shift the blocked slots inwards instead of piling up
		# several blades on the same edge. The middle sword still aims true.
		var slot=4-i if cross_cut and (beat!=6 or absi(j)==2) else i
		var rank=slot-slots
		if i==2:rank=0
		elif slot==slots:rank=2-slots
		var x=target.x+signi(rank)*(inner+gap*(absi(rank)-1))
		# Only the foremost flank leads. A reversal after the cue beats it.
		if forward>0. and rank==4-slots and rank>0:x=maxf(x,minf(WIDTH-46.,target.x+lead))
		if forward<0. and rank==-slots and rank<0:x=minf(x,maxf(46.,target.x+lead))
		var dir=pt.direction_to(Vector2(x,target.y))
		if dir.is_zero_approx():dir=Vector2.DOWN
		q.salvo.append([pt,dir*speed,i])

## Lock each volley before release so its marks match even if the player
## sidesteps. The tuple layout is [origin, velocity, variant]. On straight
## sword paths variant selects the blade, on curves it encodes polarity.
func _pattern(q:Piece):
	q.salvo.clear()
	var src=_boss_at(q.next_hit)
	var odd=q.step%2
	var target=pilots[q.side].pos
	var sign_=1-2*odd
	match q.style:
		R.SWORD:
			peak_plan(q,pilots[q.side],src)
		R.BRIDE:
			# A blossom opens on alternating sides.
			for j in range(-3,4):
				q.salvo.append([src,Vector2.DOWN.rotated(.328*j+.118*sign_)*300.,sign_])
		R.SEAL:
			_scatter_thunder(q,src)
		R.BEAST:
			# Crossing pairs, aimed once. The EX fox is the only seeking unit.
			for d in [-1,1]:
				var origin=src+Vector2(124*d,0)
				var dir=origin.direction_to(Vector2(target.x,maxf(430.,target.y-116.)))
				for j in [-1,0,1]:
					q.salvo.append([origin,dir.rotated(j*.219)*337.,d])
		R.FORGE:
			var others=[]
			for o in pieces:
				if o.kind==MIRROR and not o.dead and o.mirror_parent==q.uid:others.append(o)
			Glass.plan(q,others,target,sim_seed)
			src=q.pos
		R.QIN:
			qin_plan(q,target)
			src=q.salvo[0][0]
	tell(&"prepare",q.side,src,{"style":q.style,"note":qin_voice(q.step) if q.style==R.QIN else q.step%3})

func _boss(q:Piece):
	if q.style==R.FORGE:
		q.pos=Glass.location(q.start,q.target,q.age,0)
		if q.step<Glass.PASSES and q.age>=q.next_hit-Glass.WARNING and q.salvo.is_empty():_pattern(q)
		return
	q.pos=QIN_MOON if q.style==R.QIN else _boss_at(q.age)
	if q.age>LAST_VOLLEY:return
	if q.salvo.is_empty() and q.next_hit<=LAST_VOLLEY and q.age>=q.next_hit-WINDUP:
		_pattern(q)
	if q.style!=R.SEAL and q.age>=q.next_hit and not q.salvo.is_empty():
		_volley(q)

func _volley(q:Piece):
	var rhythm:Array=R.BOSS_RHYTHM[q.style]
	var pulse:float=rhythm[q.step%rhythm.size()]
	q.step+=1
	q.next_hit+=maxf(WINDUP+STEP,PERIOD*pulse)
	if q.style==R.SEAL:
		_thunderfall(q)
	else:
		for shot in q.salvo:
			var bolt=make(q.side,BOLT,shot[0])
			bolt.owner=q.owner
			bolt.style=q.style
			bolt.radius=12
			bolt.life=3.7
			bolt.velocity=shot[1]
			if q.style==R.SWORD:bolt.sword_rate=PEAK_SPEED
			bolt.variant=shot[2]
			if q.style==R.QIN:
				bolt.target=q.target
				bolt.radius=RIPPLE_RADIUS if bolt.variant==RIPPLE else 12.
				bolt.life=RIPPLE_LIFE if bolt.variant==RIPPLE else (1.42 if bolt.variant==DIZI else 1.82)
	q.salvo.clear()
	tell(&"volley",q.side,q.pos,{"style":q.style,"note":qin_voice(q.step-1) if q.style==R.QIN else (q.step-1)%3,"beat":q.step-1})

# [flight, entrance X, count, speed, time gap in speed units, swing, elite index]
# Both players get the same trails. Intersections are timed by individual
# speeds and spacing so a well placed blast can jump from one file to another.
const WAVES = [
	[[5,400,8,260,92,134,-1]],
	[[6,703,7,265,70,-290,-1]],
	[[7,157,6,292,95,278,3]],
	[[4,95,1,195,0,0,-1],[4,705,1,195,0,0,-1],[12,359,5,234,76,207,-1]],
	[[9,104,9,282,86,295,6]],
	[[8,118,6,271,81,223,-1],[8,722,6,256,78,-252,3]],
	[[11,770,8,260,82,-305,4]],
	[[12,122,6,254,95,252,-1],[8,744,6,283,71,-246,-1]],
	[[10,398,12,285,55,250,6]],
	[[7,742,7,298,98,-164,4],[11,30,6,258,89,171,-1]],
	[[4,254,2,200,73,0,-1],[4,593,2,200,91,0,-1],[10,308,7,311,54,161,-1]],
	[[6,89,10,306,87,317,5]],
	[[8,60,5,249,85,162,-1],[5,386,6,277,84,119,3],[8,744,5,234,76,-192,-1]],
	[[12,243,9,320,75,208,5],[4,656,2,200,57,0,-1]],
	[[7,664,12,337,66,-292,5]],
	[[9,56,8,288,77,251,-1],[12,624,8,320,89,-299,4]]
]
# One digit per spawn, in file order. A longer custom wave repeats its recipe.
# Separate from costume, armour and flight so both lanes consume no extra RNG.
const FOE_TIERS=[
	"12332442", "3321542", "232314", "3321442",
	"233243115", "224423334231", "21335412", "244333234122",
	"232223431145", "3432131212344", "32124425332", "3113442223",
	"1225323443213243", "22143413523", "133234223144", "4121433432233225",
]
const FOE_HP=[1,2,3,4,5]
const FOE_RADIUS=[17.,20.,22.,25.,28.]
const FOE_BLAST=[80.,100.,125.,155.,190.]

func _schedule():
	if time>=next_wave:
		var wave_id=(formation_start+wave)%WAVES.size()
		var groups=WAVES[wave_id]
		var tiers=FOE_TIERS[wave_id]
		for lane in 2:
			var slot=0
			for g in groups:
				for j in g[2]:
					var foe = make(lane,FOE,Vector2(g[1],50))
					foe.age = -0.77-j*float(g[4])/g[3]
					foe.style = g[0]
					foe.velocity.y = g[3]
					foe.phase = g[5]
					foe.file_index = j
					if foe.style>=Formation.FIRST:
						foe.flight_speed = g[3]
						foe.life=maxf(foe.life,Formation.duration(foe.style,foe.flight_speed))
					foe.variant = 2 if g[0]==4 else (1 if j%4==2 else 0)
					foe.armor = g[6]==j
					if j==g[6] and wave_id in [5,12]:foe.variant=3
					var rank=int(tiers[slot%tiers.length()])
					slot+=1
					foe.radius=FOE_RADIUS[rank-1]
					foe.scale_hp(FOE_HP[rank-1])
				if g[0]==Formation.FLANK:
					tell(&"warning",lane,Vector2(g[1],Formation.FLANK_Y),{"type":g[0],"dir":Formation.flank_direction(g[5])})
				else:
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
	if o.kind==FOE and o.style>=Formation.FIRST:
		var path=Formation.sample(o,t)
		o.pos=Vector2(path.x,path.y)
		o.velocity=Vector2(path.z,path.w)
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
				# Dive at the two shoulders of the same target. Leave a
				# window for one blast to catch both without stacking them.
				var flank=45. if o.start.x>400. else -45.
				o.target=Vector2(clampf(pilots[o.side].pos.x,200.,600.)+flank,470)
			if t<1.18:
				o.pos=o.start.lerp(o.target,t/1.18)
			else:
				var d = 1 if o.start.x>400 else -1
				o.pos=o.target+Vector2(d*150*minf(1,(t-1.18)/0.44),maxf(0,t-1.62)*456)
