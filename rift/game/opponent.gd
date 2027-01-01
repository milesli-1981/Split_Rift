extends RefCounted
## The bot perceives current lane objects only. Its decisions use exactly the
## same movement cap, charge gate, stun and bomb inputs as a human.
const D = preload("res://rift/game/duel.gd")
const R = preload("res://rift/game/roster.gd")
var random = RandomNumberGenerator.new()
var level: int
var goal = Vector2(400,710)
var clock = 0.0
var think = 0.0
var until_cast = 0.0
var planned = 0
var holding = false
# The fixed exhibition uses rehearsed continuous fire. In live play
# a skilled opponent may release the trigger to avoid gifting a finish.
var read_returns=true
var fire=true

func _init(seed_value:int, difficulty=1):
	random.seed=seed_value
	level=clampi(difficulty,0,2)
	until_cast=random.randf_range(2.4,4.8)

# Passing a two-bead ball needs an open lane. Close to a wall or during
# a scoring streak it can be worth returning it and risking a counter.
func _can_pass(p,o)->bool:
	if not read_returns or level==0 or not o.offers_finish():return false
	if o.fall_to.y<=.0 or (o.transit<=.0 and o.pos.y>p.pos.y+o.radius):return false
	if p.fever>.0 or (p.chain>=3 and p.streak>.0):return false
	var room=minf(o.fall_to.x,D.WIDTH-o.fall_to.x)
	return room>=(197. if level==1 else 123.)

# Check the openings between visible flames, including whether this pilot
# can reach each opening in time. The same movement cap applies below.
func _opening(p,front:Array)->float:
	var speed=R.SPEED[p.hero]*[.71,.88,1.][level]
	var candidates=[goal.x,p.pos.x]
	var best=INF
	var aim=goal.x
	for line in front:
		candidates.append(line.x-line.z-17.)
		candidates.append(line.x+line.z+17.)
	for option in candidates:
		var x=clampf(option,50.,750.)
		var cost=.33*absf(p.pos.x-x)+.44*absf(goal.x-x)
		for line in front:
			var reach=speed*maxf(.0,line.y-.036)
			var err=absf(move_toward(p.pos.x,x,reach)-line.x)
			cost+=maxf(.0,line.z+13.-err)*19.*(.81-line.y)
		if cost<best:
			best=cost
			aim=x
	return aim

# Read only visible seals. Test the destination the bot can actually reach
# by contact. Sidestep away from the closest rim without spending a bomb.
func _dodge_thunder(p:D.Pilot,boss:D.Piece)->Vector2:
	var time_left=boss.next_hit-boss.age
	if time_left<=.0 or p.immune>=time_left or time_left>[.19,.31,.39][level]:return goal
	var travel=R.SPEED[p.hero]*[.71,.88,1.][level]*time_left
	return clear_seals(p,boss,goal,travel)

# The sparring partner can read these same four marks during the F7 lesson.
static func clear_seals(p:D.Pilot,boss:D.Piece,goal:Vector2,travel:float)->Vector2:
	var best=INF
	var target=goal
	var heading=p.pos.direction_to(goal)
	for n in 14:
		var pt=p.pos+heading*minf(travel,goal.distance_to(p.pos))
		if n>0:pt=p.pos+Vector2.from_angle(TAU*(n-1)/12.)*travel if n<=12 else p.pos
		pt=pt.clamp(Vector2(50.,270.),Vector2(750.,805.))
		var score=pt.distance_to(goal)
		for shot in boss.salvo:
			score+=maxf(.0,D.THUNDER_DANGER+13.-pt.distance_to(shot[0]))*12.
		if n==0 and score<=pt.distance_to(goal):return goal
		if score<best:
			best=score
			target=pt
	return target

# Visible threats sampled once per decision, then shared by every candidate.
# Do not step the world, inspect queued spawns or consume its RNG.
func _future(o:D.Piece,dt:float,at:Vector2)->Vector2:
	var t=o.age+dt
	if o.fall_to.y>0.:return o.ember_at(t)
	if o.twin_flower():return o.flower_at(t)
	if o.kind==D.FIEND:return o.pos.move_toward(at,(124.+minf(t*15.,338.))*dt)
	if o.kind==D.BOLT:return D.bolt_path(o.start+o.sword_offset,o.velocity,o.style,o.variant,t)
	if o.kind==D.EXTRA and o.step:
		if o.style==R.BEAST:return o.pos+o.velocity*1.26*maxf(0.,t-maxf(.4,o.age))
		return D.extra_path(o,t-.4)
	if o.kind==D.FOE and o.style>=D.Formation.FIRST:
		var v=D.Formation.sample(o,t)
		return Vector2(v.x,v.y)
	return o.pos+o.velocity*dt

func _navigate(p:D.Pilot,threats:Array,mirrors:D.Piece,thunder:D.Piece,song:D.Piece)->bool:
	var span=.42 if level==2 else .24
	var speed=R.SPEED[p.hero]*(1. if level==2 else .88)
	var origin=p.pos
	var samples=PackedVector4Array()
	var steps=8 if level==2 else 5
	var rays=[]
	var duet=[]
	for q in threats:
		if q.pos.distance_squared_to(origin)>640.*640.:continue
		# The middle tier uses the simpler sidestep against ordinary foes.
		if level==1 and q.kind==D.FOE:continue
		if q.twin_flower() and q.age<q.bloom_time():continue
		var r=q.radius+D.HURT_RADIUS
		if q.kind==D.EXTRA and q.style==R.SWORD:r+=20.
		var crest=q.kind==D.BOLT and q.style==R.QIN
		var grace=maxf(0.,D.BOMB_TIME-p.blast_age) if q.kind==D.FIEND else p.immune
		for i in range(1,steps+1):
			var t=span*i/steps
			if t<grace:continue
			if crest:
				if q.age+t<=q.life and D.qin_nearest(q,origin,q.age+t).distance_to(origin)<speed*t+r+40.:
					duet.append([q,t,r])
				continue
			var pt=_future(q,t,origin)
			if pt.distance_squared_to(origin)>pow(speed*t+r+50.,2):continue
			samples.append(Vector4(pt.x,pt.y,t,r))
	# The first frame of a marked ripple is already dangerous. Include
	# that frame in the same dodge decision as live threats, so avoiding a
	# crossing flute cannot steer back into the marked crest at release.
	if level==2 and song and song.kind==D.BOSS and song.salvo[0][2]==D.RIPPLE:
		var delay=song.next_hit-song.age
		if delay>=.0 and delay<=span:
			var mark=song.salvo[0]
			var echo=D.Piece.new(0,p.side,D.BOLT,mark[0])
			echo.variant=D.RIPPLE
			echo.velocity=mark[1]
			echo.age=-delay
			for k in range(steps+1):
				var t=delay+k*span/steps
				if t>span:break
				if t>=p.immune:duet.append([echo,t,D.RIPPLE_RADIUS+D.HURT_RADIUS])
	if thunder:
		var hit=thunder.next_hit-thunder.age
		if hit>p.immune and hit<=span:
			for shot in thunder.salvo:
				samples.append(Vector4(shot[0].x,shot[0].y,hit,D.THUNDER_DANGER))
	if mirrors and not mirrors.mirror_caught:
		for i in mirrors.salvo.size():
			var line=mirrors.salvo[i]
			for k in range(1,steps+1):
				var t=span*k/steps
				var age=D.Glass.age_of(mirrors,i)+t
				if t>=p.immune and D.Glass.live(age):
					rays.append([line[0],line[0].lerp(line[1],D.Glass.reach(age)),t])
	if samples.is_empty() and rays.is_empty() and duet.is_empty():return false
	var best=INF
	var safest=goal
	var safe_until=0.
	var count=16 if level==2 else 6
	var wanted=origin.move_toward(goal,speed*span)
	for j in range(-2,count):
		var dest=goal if j==-2 else origin
		if j>=0:dest=origin+Vector2.from_angle(TAU*j/count)*speed*span
		dest=dest.clamp(Vector2(50,270),Vector2(750,805))
		var cost=origin.move_toward(dest,speed*span).distance_to(wanted)
		var first=span+1.
		for s in samples:
			var pos=origin.move_toward(dest,speed*s.z)
			var gap=pos.distance_to(Vector2(s.x,s.y))-s.w
			if gap<5.:first=minf(first,s.z)
			if gap<23.:cost+=(23.-gap)*(span+.12-s.z)*12.
		for wave in duet:
			var t:float=wave[1]
			var pos=origin.move_toward(dest,speed*t)
			var gap=pos.distance_to(D.qin_nearest(wave[0],pos,wave[0].age+t))-wave[2]
			if gap<5.:first=minf(first,t)
			if gap<24.:cost+=(24.-gap)*(span+.15-t)*13.
		for ray in rays:
			var pos=origin.move_toward(dest,speed*ray[2])
			var gap=pos.distance_to(Geometry2D.get_closest_point_to_segment(pos,ray[0],ray[1]))-D.Glass.RADIUS-D.HURT_RADIUS
			if gap<4.:first=minf(first,ray[2])
			if gap<18.:cost+=(18.-gap)*(span+.12-ray[2])*14.
		if first<=span:cost+=1500.+(span-first)*5400.
		if cost<best:
			best=cost
			safest=dest
		safe_until=maxf(safe_until,first)
		if cost==0.:break
	goal=safest
	return safe_until<=think+.064 and p.immune<=.08 and p.bombs>0 and not p.guarded()

# The expanding note is a broken circle. Once its warning is visible,
# approach through the open sector. Behind the crest, do not chase its rim.
static func through_gap(origin:Vector2,wanted:Vector2,centre:Vector2,gap:Vector2,radius:float)->Vector2:
	var delta=origin-centre
	var distance=delta.length()
	if distance>radius+286. or distance+70.<radius:return wanted
	if distance+31.<radius:return centre+(wanted-centre).limit_length(radius-31.)
	var axis=gap.normalized()
	var theta=clampf(axis.angle_to(delta),-D.RIPPLE_GAP*.48,D.RIPPLE_GAP*.48)
	var span=clampf(distance,78.,198.)
	return centre+axis.rotated(theta)*span

func command(sim, p) -> Dictionary:
	clock+=D.STEP
	think-=D.STEP
	until_cast-=D.STEP
	var bomb=false
	var call=false
	if p.stun>0:
		holding=false
		planned=0
		return {}
	if think<=0:
		think=random.randf_range(0.83,1.17)*[0.28,0.17,0.092][level]
		var reward=-100000.0
		var prey=null
		var danger=0.0
		var nearest=0.0
		var risk_dir=0.0
		var evade_y=.0
		var front=[]
		var mirrors:D.Piece
		var thunder:D.Piece
		var song:D.Piece
		var ripple:D.Piece
		var furnace:D.Piece
		fire=true
		var tactical=read_returns and level>0
		var threats=[]
		var claim=false
		var pass_window=false
		var own_boss=false
		for o in sim.pieces:
			if o.kind==D.BOSS and o.side!=p.side and not o.dead:own_boss=true
			if o.side!=p.side or o.age<0 or o.dead:continue
			if tactical and p.hero==R.FORGE and o.kind==D.RELIC and o.variant==D.KILN:
				furnace=o
			if o.kind==D.BOSS and o.style==R.SEAL and not o.salvo.is_empty():thunder=o
			if tactical and o.style==R.QIN:
				if o.kind==D.BOSS and not o.salvo.is_empty():song=o
				if o.kind==D.BOLT:
					if o.variant==D.RIPPLE:ripple=o
					elif not song:song=o
			if o.is_mirror():
				# Read the rays for evasion, never aim at or dodge a mirror body.
				if o.kind==D.BOSS and not o.salvo.is_empty():mirrors=o
				continue
			if tactical and (o.transit<=0. or o.twin_flower()) and o.kind in [D.EXTRA,D.FIEND,D.BOLT,D.ORB,D.RETURN,D.FOE]:
				threats.append(o)
			if o.twin_flower():
				# Read the approaching arcs late enough for a human reaction.
				# A horizontal dodge would keep us inside their flight path.
				if not tactical or p.immune>.16 or o.age<o.bloom_time():continue
				var span=.32 if level==2 else .23
				var ahead=o.flower_at(o.age+span)
				var closest=Geometry2D.get_closest_point_to_segment(p.pos,o.pos,ahead)
				if closest.distance_to(p.pos)<o.radius+46. and evade_y==.0:
					var dy=p.pos.y-o.target.y+o.variant*22.
					var dir= -1. if dy<=.0 else 1.
					if p.pos.y<413.:dir=1.
					if p.pos.y>704.:dir= -1.
					evade_y=p.pos.y+dir*140.
					danger+=.5
				continue
			# The warning and pearls are visible during the transfer. Stop
			# early if this firing line would meet the two-bead ball, but
			# never cancel shots or skills which are already in play.
			var offer=_can_pass(p,o)
			if offer:
				var dx0=o.target.x if o.transit>0 else o.pos.x
				var dx1=o.ember_at_y(p.pos.y).x
				var pad=o.radius+19.
				if p.pos.x>=minf(dx0,dx1)-pad and p.pos.x<=maxf(dx0,dx1)+pad:pass_window=true
			if o.transit>0:continue
			if o.kind not in [D.ORB,D.RETURN,D.FOE,D.EXTRA,D.MOON,D.FIEND,D.BOSS,D.BOLT,D.COIN]:continue
			var dist:Vector2 = p.pos-o.pos
			var sx=absf(dist.x)
			var hazard:bool=o.kind in [D.EXTRA,D.BOLT,D.FIEND,D.BOSS]
			var pred:Vector2=o.pos+o.velocity*([0.08,0.135,0.18][level] as float)
			if o.kind==D.EXTRA and tactical and o.step>0 and o.style in [R.QIN,R.FORGE]:
				# Read the same short, already visible segment as the player.
				# The ring banks on the wall even though the velocity field stays fixed.
				var look=.31 if level==2 else .23
				if o.age+look<.40:continue
				pred=D.extra_path(o,o.age+look-.40)
				if o.style==R.QIN or absf(o.velocity.x)>1.25*absf(o.velocity.y):
					var near=Geometry2D.get_closest_point_to_segment(p.pos,o.pos,pred)
					if near.distance_to(p.pos)<o.radius+32. and p.immune<.16 and evade_y==.0:
						var dir=1. if p.pos.y>near.y else -1.
						if p.pos.y<391.:dir=1.
						if p.pos.y>707.:dir=-1.
						evade_y=p.pos.y+dir*128.
						danger+=.54
					continue
			if o.fall_to.y>.0:
				if dist.y < -o.radius-D.HURT_RADIUS:continue
				var eta=o.time_to_y(p.pos.y)
				pred=o.ember_at_y(p.pos.y)
				var evade_at:float=[.34,.45,.54][level]
				if tactical and o.can_convert() and not holding and p.cast_level==0 and absf(p.pos.x-pred.x)<126.:
					# A nearly sealed claim is worth another shot. Leave one
					# thinking interval and enough time to clear the hot core.
					var pace=R.SPEED[p.hero]*(.88 if level==1 else 1.)
					var escape=(o.radius+D.HURT_RADIUS+20.)/pace+think+.041
					if p.fire_timer<eta-escape:evade_at=minf(evade_at,escape)
				if offer and eta>=evade_at:
					# Move toward an opening before the fast final descent.
					# Imminent threats still take precedence below.
					front.append(Vector3(pred.x,.52,o.radius+D.HURT_RADIUS))
					continue
				if eta<evade_at and p.immune<eta+.05:
					front.append(Vector3(pred.x,eta,o.radius+D.HURT_RADIUS))
					if absf(pred.x-p.pos.x)<o.radius+56.:
						danger+=clampf(1.-eta*1.43,.1,1.)
					continue
			var dx=p.pos.x-pred.x
			if o.kind!=D.COIN and dist.y>-55 and dist.y<215 and absf(dx)<78+o.radius and p.immune<0.17:
				var weight = (1.3 if hazard else 0.65)*maxf(0,1-absf(dist.y-45)/185)
				if weight>nearest:
					nearest=weight
					risk_dir=1 if dx>0 else -1
				danger+=weight
			if hazard or dist.y<0:continue
			var score=800-dist.y-sx*0.72
			if o.kind==D.RETURN:
				score+=560
				if tactical and o.can_convert():
					score+=310
					if absf(dx)<o.radius+51.:claim=true
			if o.kind==D.ORB:score+=445
			if o.kind==D.MOON:continue # Only a nearby explosion can open it.
			if o.kind==D.COIN:
				score=0
				if tactical and p.bombs<3 and dist.y<360. and sx<dist.y*1.6+30.:score=1360.-sx
			if score>reward:
				reward=score
				prey=o
		fire=not pass_window or claim
		var drift=[39,19,8][level]
		goal=Vector2(400+sin(clock*1.68)*135,704+sin(clock*1.29)*50)
		if prey:
			goal.x=prey.pos.x+random.randf_range(-drift,drift)
			call=tactical and p.call_ready and absf(prey.pos.x-p.pos.x)<96. and prey.kind in [D.ORB,D.RETURN] and not pass_window
			if prey.fall_to.y>.0:
				# Aim where the two projectiles meet, rather than chasing
				# the high, curved part of the approaching flame.
				var shot_speed=D.base_shot_speed(p.hero)*sim.shot_rate(p.side)
				var lead=clampf((p.pos.y-prey.pos.y-25.)/(shot_speed+prey.velocity.y)+.09,.0,.52)
				goal.x+=prey.ember_at(prey.age+lead).x-prey.pos.x
			if prey.kind==D.FOE and prey.style>=D.Formation.FIRST:
				# Limit the lead to a short, visible bend. Keep aim error and
				# reaction time from the ordinary targeting pass.
				var shot_speed=D.base_shot_speed(p.hero)*sim.shot_rate(p.side)
				var horizon:float=[.14,.27,.38][level]
				var lead=clampf((p.pos.y-prey.pos.y-25.)/shot_speed,.0,horizon)
				goal.x+=D.Formation.sample(prey,prey.age+lead).x-prey.pos.x
			elif prey.kind==D.FOE and prey.style==1:
				goal.x+=prey.phase*(sin(2.06*(prey.age+0.23))-sin(2.06*prey.age))
		# Rejoin the forge lane when it is safe. Never abandon a live
		# final return or ignore an incoming volley just to get a buff.
		if furnace and not holding and not pass_window and not claim and danger<.20:
			var gap=absf(furnace.pos.x-goal.x)
			if not prey or gap<D.KILN_MOUTH+17.:
				var lip=D.KILN_MOUTH-15.
				goal.x=clampf(goal.x,furnace.pos.x-lip,furnace.pos.x+lip) if prey else furnace.pos.x
				goal.y=maxf(goal.y,furnace.pos.y+80.)
		if nearest>[0.51,0.36,0.23][level]:
			if p.pos.x<153:risk_dir=1
			if p.pos.x>647:risk_dir=-1
			goal=Vector2(p.pos.x+risk_dir*158,clampf(p.pos.y+random.randf_range(-62,55),435,814))
		if not front.is_empty():goal.x=_opening(p,front)
		if evade_y!=.0:goal.y=evade_y
		# Follow visible sustained notes even during a charge. Treating the
		# centre of the moving ring as a point hazard drives into the crest.
		var planning=tactical and (level==2 or not holding or song!=null or ripple!=null)
		if not planning and danger>0.54 and p.immune<=0.1 and p.bombs>0 and p.blast_age>3 and (p.hp<=3 or danger>1.25):
			bomb=random.randf() < [0.10,0.33,0.6][level]
		# A soul or furnace spark can fill the last mark during this hold.
		# Avoid paying for an occupied slot when a two-tier release is ready.
		if own_boss and holding and planned==3 and p.tier<3:planned=2
		if until_cast<=0 and not holding and p.cooldown<=0 and danger<0.4 and not (tactical and claim):
			planned=p.limit()
			if own_boss:planned=mini(2,planned)
			if planned==2 and p.energy>=26 and level>0 and not own_boss:
				until_cast=1.1
			else:
				holding=true
				until_cast=random.randf_range(3.5,6.0)+planned*R.CHARGE[p.hero]
		goal=goal.clamp(Vector2(50,270),Vector2(750,805))
		if thunder:goal=_dodge_thunder(p,thunder)
		if mirrors and not pass_window and danger<.52 and mirrors.mirror_at-mirrors.age<[.28,.47,.65][level]:
			goal=D.Glass.evade(mirrors,p.pos,goal,R.SPEED[p.hero]*[.71,.88,1.][level])
		if song and song.kind==D.BOSS and song.salvo[0][2]==D.RIPPLE:
			var mark=song.salvo[0]
			goal=through_gap(p.pos,goal,mark[0],mark[1],D.ripple_size(.0))
		elif ripple:
			goal=through_gap(p.pos,goal,ripple.start,ripple.velocity,D.ripple_size(ripple.age))
		if planning:
			bomb=_navigate(p,threats,mirrors,thunder,song)
			# Spend the defensive spell on a closing net. At medium
			# difficulty leave a chance to punish a late reaction.
			if level==1 and bomb and p.hp>3:bomb=random.randf()<.48
		if tactical and claim and holding and p.tier>0:holding=false
	if holding and p.tier>=planned:
		holding=false
	var move:Vector2 = (goal-p.pos).limit_length(28)/28.0
	return {"move":move*[0.71,0.88,1.0][level],"hold":holding or call,"bomb":bomb,"fire":fire}
