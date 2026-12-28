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

func command(sim, p) -> Dictionary:
	clock+=D.STEP
	think-=D.STEP
	until_cast-=D.STEP
	var bomb=false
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
		var front=[]
		fire=true
		var tactical=read_returns and level>0
		var claim=false
		var pass_window=false
		for o in sim.pieces:
			if o.side!=p.side or o.age<0 or o.dead:continue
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
			var hazard:bool=o.kind in [D.EXTRA,D.BOLT,D.FIEND]
			var pred:Vector2=o.pos+o.velocity*([0.08,0.135,0.18][level] as float)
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
			if o.kind==D.MOON:score+=470
			if o.kind==D.BOSS:score+=230
			if o.kind==D.COIN:score=0
			if score>reward:
				reward=score
				prey=o
		fire=not pass_window or claim
		var drift=[39,19,8][level]
		goal=Vector2(400+sin(clock*1.68)*135,704+sin(clock*1.29)*50)
		if prey:
			goal.x=prey.pos.x+random.randf_range(-drift,drift)
			if prey.fall_to.y>.0:
				# Aim where the two projectiles meet, rather than chasing
				# the high, curved part of the approaching flame.
				var shot_speed=D.base_shot_speed(p.hero)*sim.shot_rate(p.side)
				var lead=clampf((p.pos.y-prey.pos.y-25.)/(shot_speed+prey.velocity.y)+.09,.0,.52)
				goal.x+=prey.ember_at(prey.age+lead).x-prey.pos.x
			if prey.kind==D.FOE and prey.style==1:
				goal.x+=prey.phase*(sin(2.06*(prey.age+0.23))-sin(2.06*prey.age))
		if nearest>[0.51,0.36,0.23][level]:
			if p.pos.x<153:risk_dir=1
			if p.pos.x>647:risk_dir=-1
			goal=Vector2(p.pos.x+risk_dir*158,clampf(p.pos.y+random.randf_range(-62,55),435,814))
		if not front.is_empty():goal.x=_opening(p,front)
		if danger>0.54 and p.immune<=0.1 and p.bombs>0 and p.blast_age>3 and (p.hp<=3 or danger>1.25):
			bomb=random.randf() < [0.10,0.33,0.6][level]
		if until_cast<=0 and not holding and p.cooldown<=0 and danger<0.4:
			planned=p.limit()
			if planned==2 and p.energy>=26 and level>0:
				until_cast=1.1
			else:
				holding=true
				until_cast=random.randf_range(3.5,6.0)+planned*R.CHARGE[p.hero]
		goal=goal.clamp(Vector2(50,270),Vector2(750,805))
	if holding and p.tier>=planned:
		holding=false
	var move:Vector2 = (goal-p.pos).limit_length(28)/28.0
	return {"move":move*[0.71,0.88,1.0][level],"hold":holding,"bomb":bomb,"fire":fire}
