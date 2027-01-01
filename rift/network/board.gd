extends RefCounted
## Shared single-lane view. The LAN guest defaults to the right lane. Both
## halves of the standalone Web release read the same immutable frame.
const D = preload("res://rift/game/duel.gd")
const Guide = D.Guide
# The phone reuses sixteen transparent views of the same rig. The first
# five are headings. The rest follow the crouch, lift and recovery.
const ANGLES=[-1.47,-.73,.0,.73,1.47]
const THROW=[-15,-11,-8,-6,-4,-2,-1,0,7,10,13]

static func _guide(p,tick:int)->Array:
	var phase=p.guide_phase
	var age=Guide.toss_age(p,tick,roundi(D.R.CHARGE[D.R.BRIDE]/D.STEP))
	var action=Guide.gesture(age)
	var centre=Guide.centre(p,tick,action)
	var dir=1 if cos(phase)>=.0 else -1
	var frame=roundi(asin(clampf(sin(phase)*dir,-1.,1.))/.735)+2
	if age>=-16. and age<=14.:
		var near=100.
		for i in THROW.size():
			if absf(age-THROW[i])<near:
				near=absf(age-THROW[i])
				frame=ANGLES.size()+i
	return [roundi(100.*centre.x),roundi(-100.*centre.y),frame,dir,int(sin(phase)>.15),
		roundi(Guide.visibility(p,action)*100.),roundi(100.*Guide.SIZE)]

static func _pilot(game:D,p:D.Pilot)->Dictionary:
	var boss=game.manifestation(p.side)
	# Fixed host clocks. Do not start a fresh timer on a reconnect or seek.
	var aspect=[p.aspect_points,D.R.ASPECT_GOALS[p.aspect_role()],0,0]
	if boss:
		aspect[2]=roundi((boss.life-boss.age)*1000.)
		aspect[3]=roundi(boss.life*1000.)
	return {
		"id":p.hero, "x":roundi(p.pos.x), "y":roundi(p.pos.y), "hp":maxi(0, p.hp),
		"aspect":aspect, "score":p.score, "kills":p.kills, "chain":p.chain, "best":p.best,
		"bombs":p.bombs, "guard":roundi(1000 * maxf(0, D.BOMB_TIME - p.blast_age)),
		"energy":p.energy, "max":p.limit(), "charge":roundi(p.meter() * 100),
		"tier":p.tier, "cast":p.cast_age < .31, "cool":ceili(p.cooldown * 10),
		"stun":p.stun > 0, "immune":p.immune > 0, "hurt":p.hurt > .3,
		"sent":p.sent, "returns":p.returns, "casts":p.casts
	}

static func _detail(q: D.Piece) -> Array:
	var data := []
	if q.kind == D.FOE:
		data = [q.variant, q.armor, q.hp]
		if q.style>=D.Formation.FIRST:
			data.append(roundi(100.*D.Formation.bank(q.velocity.x)))
	elif q.kind in [D.ORB, D.RETURN]:
		var direction: Vector2 = q.heading(1.0 - q.transit / q.flight) if q.transit > 0 else q.velocity
		data = [q.rally, q.owner, roundi(rad_to_deg(direction.angle()))]
	elif q.kind in [D.BOSS,D.MIRROR]:
		data = [roundi((q.life-q.age)*1000.), roundi(q.life*1000.), q.style]
		if q.style==D.R.FORGE:
			for i in q.salvo.size():
				var shot=q.salvo[i]
				var elapsed=D.Glass.age_of(q,i)
				var bead=clampf((q.age-q.mirror_at+D.Glass.WARNING)/D.Glass.WARNING*q.salvo.size()-i,.0,1.)
				data.append([roundi(shot[0].x),roundi(shot[0].y),roundi(shot[1].x),roundi(shot[1].y),
					roundi(elapsed*1000.),roundi(D.Glass.reach(elapsed)*1000.),int(D.Glass.live(elapsed)),roundi(bead*100.)])
			return data
		for shot in q.salvo:
			if q.style==D.R.QIN:
				var ready=smoothstep(.0,D.WINDUP,D.WINDUP-(q.next_hit-q.age))
				var shape=D.RIPPLE_GAP if shot[2]==D.RIPPLE else D.qin_axis(shot[1],shot[2]).length()
				var trace=[roundi(shot[0].x),roundi(shot[0].y),roundi(1000.*shot[1].angle()),shot[2],
					roundi(ready*100.),roundi(q.target.x),roundi(q.target.y),roundi(shape*1000.),roundi(D.ripple_size(.0))]
				if shot[2]!=D.RIPPLE:
					var line=D.qin_trace(shot)
					for k in line.size():
						if k%2==0 or k==line.size()-1:trace.append_array([roundi(line[k].x),roundi(line[k].y)])
				data.append(trace)
				continue
			if q.style==D.R.SEAL:
				var lift=smoothstep(.0,D.WINDUP,D.WINDUP-(q.next_hit-q.age))
				data.append([roundi(shot[0].x),roundi(shot[0].y),int(D.THUNDER_DANGER),roundi(100.*lift)])
				continue
			var tip=D.peak_guide(shot) if q.style==D.R.SWORD else D.bolt_path(shot[0],shot[1],q.style,shot[2],.516)
			var mark=[roundi(shot[0].x), roundi(shot[0].y), roundi(tip.x), roundi(tip.y)]
			if q.style==D.R.BRIDE:
				# The vertical speed is constant. Only X needs extra samples.
				for i in range(1,4):
					mark.append(roundi(D.bolt_path(shot[0],shot[1],q.style,shot[2],.129*i).x))
			data.append(mark)
	elif q.kind==D.THUNDERFALL:
		data = [roundi(q.age*1000.),int(D.THUNDER_DANGER)]
	elif q.kind==D.SOUND:
		data=[q.variant,int(q.resonant),q.wave_mask,roundi(q.wing.x),roundi(q.wing.y),roundi(q.wing.z),
			roundi(1000.*(q.age-(q.wave_split if q.wave_mask==3 else q.wave_open))),D.R.qin_degree(q.start.x),roundi(1000.*(q.age-q.wave_open))]
	elif q.kind in [D.SWORD,D.STAMP]:
		data = [roundi(q.age*1000.)]
	elif q.kind == D.FAN:
		for tip in q.salvo:
			data.append([roundi(tip.x), roundi(tip.y)])
	elif q.kind == D.EXTRA:
		data = [q.style, roundi(rad_to_deg(q.velocity.angle()))]
		if q.style==D.R.SWORD:
			for pt in q.sword_trace():data.append([roundi(pt.x),roundi(pt.y)])
			if q.transit>0.:data[1]=roundi(rad_to_deg(q.rift_normal.angle()))
		elif q.step > 0 and q.age < .4 and q.transit <= 0:
			var samples=[6,6,20,4,19,13][q.style]
			for i in samples:
				var mark := D.extra_path(q, i * .11)
				if mark.x<0. or mark.x>800. or mark.y>900.:break
				data.append([roundi(mark.x), roundi(mark.y)])
		elif q.style==D.R.SEAL and q.transit<=0. and q.age>=1.10 and q.age<1.62:
			data.append([roundi(q.pos.x),roundi(q.pos.y)])
			data.append([roundi(q.pos.x),847])
	elif q.kind==D.RELIC:
		data=[q.variant,q.step,roundi(q.age*1000.),roundi(q.flash*1000.),roundi((q.life-q.age)*1000.)]
	elif q.kind in [D.BOLT, D.FOX, D.CINDER, D.SHOT]:
		data = [roundi(rad_to_deg(q.velocity.angle()))]
		if q.kind==D.BOLT and q.style==D.R.SWORD:
			data.append_array([q.style,q.variant,roundi(1000.*q.age)])
		elif q.style==D.R.FORGE:
			data.append_array([q.style,q.variant,int(q.tempered)])
		elif q.style==D.R.QIN and q.kind in [D.SHOT,D.BOLT]:
			if q.kind==D.SHOT:data.append_array([q.style,21,roundi(q.age*1000.),D.R.qin_degree(q.start.x)])
			else:
				var size=D.ripple_size(q.age) if q.variant==D.RIPPLE else D.qin_axis(q.velocity,q.variant).length()
				data.append_array([q.style,roundi(size),q.variant,roundi(q.age*1000.),
					roundi(D.RIPPLE_GAP*1000.),roundi(1000.*D.wind_amplitude(q.start.y))])
		elif (q.style==D.R.SEAL and q.kind in [D.SHOT,D.BOLT]) or (q.kind==D.BOLT and q.style==D.R.BEAST):
			data.append(q.style)
	return data

# A pose index instead of a second animation clock on the LAN canvas.
# The native clients always use the articulated 3D model.
const DRAW_TIMES=[.022,.071,.119,.165,.216,.272,.295,.332,.369,.406,.443]
const RECOIL_TIMES=[.016,.072,.128,.205,.281]
# Ten seconds at ten poses per second. The hand must not appear on
# the empty lamp before the matching petals actually leave the wick.
static func mourning_frame(q:D.Piece)->int:
	var frame=roundi(q.age*10.)
	if not q.salvo.is_empty():frame=mini(frame,ceili(q.next_hit*10.)-1)
	elif q.since_volley()<.1:frame=maxi(frame,ceili((q.age-q.since_volley())*10.))
	return clampi(frame,0,99)

static func volley_frame(q:D.Piece)->int:
	var first=20*q.moon_form() if q.style==D.R.BEAST else 0
	return first+_beat_frame(q)

static func _beat_frame(q:D.Piece)->int:
	var after=q.since_volley()
	if not q.salvo.is_empty():
		var elapsed=D.WINDUP-(q.next_hit-q.age)
		for i in range(1,DRAW_TIMES.size()):
			if elapsed<(DRAW_TIMES[i-1]+DRAW_TIMES[i])*.5:return i+3
		return 14
	if after<.32:
		for i in range(1,RECOIL_TIMES.size()):
			if after<(RECOIL_TIMES[i-1]+RECOIL_TIMES[i])*.5:return i+14
		return 19
	return floori(q.age*6.)%4

# Keep the landing warning and the real crossing position separate.
# A reconnect or pause can jump directly to any stage of the same bloom.
static func _item(q:D.Piece,kind:StringName,pos:Vector2,warning:int,data:Array)->Array:
	var item=[q.uid,kind,roundi(pos.x),roundi(pos.y),roundi(q.radius),warning,data]
	if q.kind in [D.BOSS,D.MIRROR] and q.style==D.R.FORGE:
		item.append_array([roundi(q.age*1000.),roundi(D.Glass.facing(q)*1000.),roundi((q.age-q.mirror_pulse)*1000.),q.variant,roundi(q.flash*1000.)])
	elif q.kind==D.BOSS and q.style==D.R.SWORD:
		item.append_array([roundi(1000.*q.age),roundi(1000.*(q.next_hit-q.age)),q.step])
	elif q.kind==D.BOSS and q.style==D.R.QIN:
		var row=q.step if not q.salvo.is_empty() else maxi(0,q.step-1)
		# As for the lantern, do not let nearest-frame rounding pick
		# a post-attack pose on the wind-up side of the contact.
		item.append_array([D.QIN_ORDER[row%7],roundi(q.since_volley()*1000.),roundi(q.age*1000.),mourning_frame(q),D.qin_voice(row)])
	elif q.kind==D.BOSS and q.style==D.R.BRIDE:
		item.append(mourning_frame(q))
	elif q.kind==D.BOSS and q.style in [D.R.SEAL,D.R.BEAST]:
		item.append(volley_frame(q))
	elif q.twin_flower():
		var tail=[]
		for j in range(1,8):
			var pt=q.flower_thread(j/7.)-q.pos
			tail.append([roundi(pt.x),roundi(pt.y)])
		var trace=[]
		if kind==D.EXTRA:
			for pt in q.flower_warning():trace.append([roundi(pt.x),roundi(pt.y)])
		var alpha=smoothstep(.13,.39,q.age)*smoothstep(.0,.37,q.transit)
		item.append([roundi(q.age*1000.),roundi(q.opening_age()*1000.),item[2],item[3],
			int(q.reflected_extra),q.variant,tail,trace,roundi(alpha*100.)])
	elif q.kind==D.EXTRA and q.style==D.R.BRIDE:
		var local= -q.transit if q.transit>.0 else q.age
		item.append([roundi((q.flight+local)*1000.),roundi(local*1000.),
			roundi(pos.x if kind==&"sent" else q.pos.x),roundi(q.pos.y),int(q.reflected_extra)])
	return item

static func snapshot(game: D, with_pieces: bool, side:int=1) -> Dictionary:
	var pieces := []
	var passages := []
	var silk := []
	var entrances := []
	if with_pieces:
		for q in game.pieces:
			if q.dead:continue
			if q.age < 0 and q.kind!=D.SWORD:
				# One warning for the file, never a marker for each follower.
				if q.kind==D.FOE and q.side==side and q.file_index==0:
					var direction=D.Formation.flank_direction(q.phase) if q.style==D.Formation.FLANK else 0
					entrances.append([roundi(q.start.x),roundi(D.Formation.FLANK_Y) if direction else 96,direction])
				continue
			if q.side==side and q.tethered():
				silk.append([roundi(q.pos.x),roundi(q.pos.y),roundi(q.thread_tip.x),roundi(q.thread_tip.y)])
			if q.side!=side and q.entry_path!=Vector4.ZERO:
				# No extra travelling orb: this is the very same pursuer.
				if q.in_gate():
					var path=q.entry_path
					var pose=q.entry_pose()
					passages.append([roundi(pose.x),roundi(pose.y),roundi(path.x+path.z),roundi(path.y+path.w),
						roundi(Vector2.UP.angle_to(Vector2(path.z,path.w))*1000.),
						roundi(pose.z*1000.),roundi(pose.w*1000.),q.variant])
				continue
			if q.twin_flower():
				var spot=q.pos+Vector2.RIGHT*D.WIDTH*(q.side-side)
				if q.side==side or (spot.x> -250. and spot.x<D.WIDTH+250.):
					pieces.append(_item(q,D.EXTRA if q.side==side else &"sent",spot,0,_detail(q) if q.side==side else []))
				continue
			var flame := q.kind in [D.ORB, D.RETURN]
			if q.side!=side:
				var local=q.pos+Vector2.RIGHT*D.WIDTH*(q.side-side)
				if q.transit>0 and local.x>=.0 and local.x<=D.WIDTH:
					pieces.append(_item(q,&"sent",local,0,_detail(q) if flame else []))
				continue
			# Show fire at its real position throughout the crossing. Other
			# threats still telegraph their landing point.
			var point: Vector2 = q.target if q.transit > 0 and not flame else q.pos
			# uid, kind, x, y, radius, remaining flight %, kind-specific detail.
			var warning := ceili(100.0 * q.transit / q.flight) if q.transit > 0 else 0
			pieces.append(_item(q,q.kind,point,warning,_detail(q)))
	var pilot = game.pilots[side]
	var me := _pilot(game,pilot)
	if pilot.rest_weight>0:
		me["idle"]=[pilot.idle_frame(),roundi(100.*pilot.idle_mix())]
	if not entrances.is_empty():me["entrances"]=entrances
	if not passages.is_empty():me["passages"]=passages
	if not silk.is_empty():me["silk"]=silk
	if with_pieces and pilot.hero==D.R.QIN:
		if not pilot.qin_stops.is_empty():me["stringSet"]=true
		var strings=[]
		for link in pilot.qin_view(game.tick):
			strings.append([roundi(link[0]),roundi(link[1]),roundi(link[2]*D.STRING_SPAN),
				link[3],link[4],int(link[5]),roundi(link[6]),link[7],int(link[8])])
		if not strings.is_empty():me["strings"]=strings
		var tide=roundi(pilot.blast_age/D.STEP)-D.CONTACT[D.R.QIN]
		if tide>=-34 and tide<38:me["tide"]=tide
	if with_pieces and pilot.hero==D.R.FORGE:
		me["forge"]=[pilot.forge_beat,D.forge_rank(pilot)]
	if with_pieces and (pilot.charge>.16 or pilot.cast_level>0):
		var points=D.cast_points(pilot)
		if not points.is_empty():
			var plan=[]
			for pt in points:plan.append([roundi(pt.x),roundi(pt.y)])
			me["plan"]=plan
		if pilot.hero==D.R.QIN:
			me["beat"]=[pilot.beat_phase(game.tick),pilot.beat_interval(),pilot.on_beat(game.tick) or (pilot.cast_level>0 and pilot.resounding)]
	if pilot.hero==D.R.BEAST and with_pieces:
		if pilot.call_ready:me["call"]=true
		if game.tick-pilot.call_at<26:me["hunt"]=[roundi(pilot.call_point.x),roundi(pilot.call_point.y)]
	if pilot.hero==D.R.SWORD and pilot.cast_level==3:
		var gates=[]
		for wing in [-1,1]:
			var path=D.sword_entry(pilot.pos,wing)
			gates.append([roundi(path.x-pilot.pos.x),roundi(path.y-pilot.pos.y),
				roundi(Vector2.UP.angle_to(Vector2(path.z,path.w))*1000.)])
		me["gates"]=gates
	if pilot.hero==D.R.BRIDE and pilot.hp>0:
		me["guide"]=_guide(pilot,game.tick)
		if pilot.charging and pilot.tier>0:
			var lights=[]
			for light in pilot.bridal_lights(game.tick):
				lights.append([roundi(light.x),roundi(light.y),roundi(light.z*100.),roundi(light.w*100.)])
			me["wicks"]=lights
	if pilot.hero==D.R.BRIDE and pilot.has_paper(game.tick):
		# A reconnect needs at most two launch points. The sheets can
		# still be descending when the player is no longer charging.
		var handfuls=[]
		for i in 2:
			var q=pilot.paper_now if i==0 else pilot.paper_then
			if q.w>.0 and game.tick-q.z<D.PAPER_LIFE:
				handfuls.append([roundi(q.x),roundi(q.y),game.tick-int(q.z),int(q.w),
					roundi(100.*pilot.paper_pins[i*2]),roundi(-100.*pilot.paper_pins[i*2+1])])
		me["paper"]=handfuls
	if pilot.hero == D.R.SWORD and (pilot.charging or pilot.cast_level > 0):
		# The bar can stay full while the blades continue to orbit. Keep
		# the phase on host time, including across a pause or reconnect.
		var held := pilot.held_time(game.tick) / float(D.R.CHARGE[D.R.SWORD])
		var align := .0 if pilot.charging else smoothstep(.0,D.R.RELEASE[D.R.SWORD],pilot.cast_age)
		me["blades"] = [roundi(held * 1000.),roundi(align * 100.)]
		var pose=pilot.sword_pose(game.tick)
		me["formation"] = [roundi(pose.x*1000.),int(pose.y),roundi(pose.z*1000.)]
	var foe=_pilot(game,game.pilots[1-side])
	if game.outcome>=0:
		for i in 2:
			var p=game.pilots[side if i==0 else 1-side]
			var report=me if i==0 else foe
			report["depth"]=p.best_depth
			report["bonus"]=p.bonus_score
			report["converted"]=p.conversions
	return {"tick":game.tick, "seconds":maxi(0, ceili(D.LIMIT - game.time)),
		"me":me, "foe":foe, "pieces":pieces,
		"winner":game.outcome, "end":game.ended_by}
