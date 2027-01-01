# Appended to the trial Duel only. All state below participates in Tape
# checkpoints. No wall-clock timers, object references or random draws.
const MOD_MAX_ACTIVE = 96
const MOD_MAX_NEW = 32
const MOD_MAX_LINKS = 16
const MOD_JUMP_TICKS = 4
const MOD_WAVE = TAU / (36. * STEP)
var _mod_rules:Dictionary = JSON.parse_string(MOD_JSON)
var mod_seen = {}
var mod_counts = {}
var mod_links = []
var mod_chained = 0
var mod_explosions = 0
var _mod_next = {}
var _mod_frame = -1
var _mod_free = 0

func _mod_capacity()->int:
	if _mod_frame!=tick:
		_mod_frame=tick
		var free=MOD_MAX_ACTIVE
		for group in [pieces,_pending]:
			for q in group:
				if q.mod_custom and not q.dead and q.kind in [SHOT,FOX]:free-=1
		_mod_free=clampi(free,0,MOD_MAX_NEW)
	return _mod_free

func _mod_fire(event:String,p:Pilot,at:Vector2,level:int=0):
	if p.side!=0 or (MOD_ACTOR>=0 and p.hero!=MOD_ACTOR) or not _mod_rules.has(event):return
	var rule:Dictionary=_mod_rules[event]
	if event=="charge" and rule.tier>0 and level!=int(rule.tier):return
	mod_seen[event]=mod_seen.get(event,0)+1
	if mod_seen[event]%int(rule.every)!=0 or tick<_mod_next.get(event,0):return
	var count=int(rule.count)
	var pack=int(rule.summon)
	if _mod_capacity()<count+pack:return
	mod_counts[event]=mod_counts.get(event,0)+1
	_mod_next[event]=tick+ceili(float(rule.cooldown)/STEP-.000001)
	_mod_free-=count+pack
	for i in count:
		var wing=i-(count-1)*.5
		var bearing=.0
		var start=at
		match rule.path:
			"ring":bearing=TAU*i/count
			"fan":bearing=deg_to_rad(float(rule.spread))*wing/maxi(1,count-1)
			_:
				start.x+=wing*24.
				# Keep the parallel formation intact even at a side wall.
				var inset=12.+(count-1)*12.+(39. if rule.path=="wave" else .0)
				start.x+=clampf(at.x,inset,WIDTH-inset)-at.x
		_mod_bolt(rule,event,start,Vector2.UP.rotated(bearing))
	for i in pack:
		var fox=make(0,FOX,at)
		fox.mod_custom=true
		fox.mod_event=event
		fox.style=R.BEAST
		fox.variant=i
		fox.damage=int(rule.damage)
		fox.radius=28.
		fox.velocity=Vector2.UP.rotated((i-(pack-1)*.5)*.46)*640.
		fox.age=-i*.07
		fox.life=1.12

func _mod_bolt(rule:Dictionary,event:String,at:Vector2,direction:Vector2)->Piece:
	var q=make(0,SHOT,at)
	q.mod_custom=true
	q.mod_event=event
	q.style=int(rule.style)
	q.damage=int(rule.damage)
	q.radius=12.
	q.velocity=direction*float(rule.speed)
	q.life=minf(3.9,1100./float(rule.speed)+.25)
	return q

func _mod_target(o:Piece)->bool:
	return o.side==0 and not o.dead and o.age>=.0 and o.transit<=.0 and o.pos.y>=SKY-15. \
			and o.kind in [FOE,MOON,ORB,RETURN]

func _mod_nearest(at:Vector2,reach:float,ignore:Dictionary)->Piece:
	var result:Piece
	var best=reach*reach
	for o in pieces:
		if not _mod_target(o) or ignore.has(o.uid):continue
		var dist=at.distance_squared_to(o.pos)
		if dist<best or (not result and dist==best):
			best=dist
			result=o
	return result

func _mod_fly(q:Piece):
	var rule:Dictionary=_mod_rules[q.mod_event]
	var waving=rule.path=="wave" and not q.mod_split
	var axis=Vector2.UP.rotated(q.phase) if waving else q.velocity.normalized()
	if rule.homing>0:
		var closest=_mod_nearest(q.pos,1250.,q.hits)
		if closest and closest.pos!=q.pos:
			var turn=deg_to_rad(float(rule.homing))*STEP
			var angle=axis.angle_to(closest.pos-q.pos)
			axis=axis.rotated(clampf(angle,-turn,turn))
	q.velocity=axis*float(rule.speed)*q.sword_rate
	if waving:
		# Keep steering separate from the actual tangent used by the mesh.
		q.phase=Vector2.UP.angle_to(axis)
		var wave=sin(q.age*MOD_WAVE)-sin((q.age-STEP)*MOD_WAVE)
		q.velocity+=axis.rotated(PI*.5)*wave*(39./STEP)
	q.pos+=q.velocity*STEP
	# Local ring and fan volleys must not drift into the opponent's screen.
	if q.pos.x<0. or q.pos.x>WIDTH or q.pos.y< -55. or q.pos.y>960.:q.dead=true

func _mod_weapon_hit(q:Piece,o:Piece,amount:int):
	# Preserve the native resolver for armour, rallies, score, drops, deaths
	# and explosion depth. A custom kill also tags the entire blast lineage.
	var p=pilots[q.side]
	_hit(o,amount,p,q.chain,false,q.mod_custom)
	if not q.mod_custom:
		if q.kind!=BLAST:_mod_fire("hit",p,o.pos)
	elif q.kind==SHOT and not q.mod_split:
		_mod_impact(q,o)

func _mod_impact(q:Piece,direct:Piece):
	var rule:Dictionary=_mod_rules[q.mod_event]
	var at=direct.pos
	var skip={direct.uid:true}
	var radius=float(rule.blast)
	if radius>0.:
		mod_explosions+=1
		tell(&"strike",0,at,{"rank":0,"radius":radius})
		for o in pieces:
			if o==direct or not _mod_target(o):continue
			if at.distance_squared_to(o.pos)>(radius+o.radius)**2:continue
			skip[o.uid]=true
			_hit(o,q.damage,pilots[0],0,false,true)
	if rule.chain>0 and mod_links.size()<MOD_MAX_LINKS:
		mod_links.append({"at":at,"skip":skip,"remaining":int(rule.chain),
				"event":q.mod_event,"due":tick+MOD_JUMP_TICKS})
	var count=mini(int(rule.split),_mod_capacity())
	_mod_free-=count
	for i in count:
		var angle=(i-(count-1)*.5)*deg_to_rad(90.)/maxi(1,count-1)
		var child=_mod_bolt(rule,q.mod_event,at,q.velocity.normalized().rotated(angle))
		child.mod_split=true
		child.hits[direct.uid]=INF

func _mod_jump():
	if mod_links.is_empty():return
	var keep=[]
	for link in mod_links:
		if tick<link.due:
			keep.append(link)
			continue
		var rule:Dictionary=_mod_rules[link.event]
		var origin:Vector2=link.at
		var o=_mod_nearest(origin,float(rule.reach),link.skip)
		if not o:continue
		# The intermediate sparks and impact ring are presentation cues.
		# Only the selected endpoint receives a hit.
		for part in range(1,4):
			tell(&"stoke",0,origin.lerp(o.pos,part*.25))
		tell(&"strike",0,o.pos,{"rank":0,"radius":44.})
		_hit(o,int(rule.damage),pilots[0],0,false,true)
		mod_chained+=1
		link.remaining-=1
		if link.remaining>0:
			link.at=o.pos
			link.skip[o.uid]=true
			link.due=tick+MOD_JUMP_TICKS
			keep.append(link)
	mod_links=keep
