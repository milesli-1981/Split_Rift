extends Node3D
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const F=preload("res://rift/presentation/form.gd")
const O=preload("res://rift/presentation/ornament.gd")
const Fighter=preload("res://rift/presentation/fighter.gd")
const ReturningSoul=preload("res://rift/presentation/returning_soul.gd")
const Realm=preload("res://rift/stages/realm.gd")
const Item=preload("res://rift/presentation/piece.gd")
const Impact=preload("res://rift/presentation/impact.gd")
const SwordFormation=preload("res://rift/presentation/sword_formation.gd")
const Drift=preload("res://rift/presentation/paper_drift.gd")
const Attendant=preload("res://rift/presentation/ghost_attendant.gd")
const BridalFocus=preload("res://rift/presentation/bridal_focus.gd")
const Bomb=preload("res://rift/presentation/bomb.gd")
const Peak=preload("res://rift/presentation/sword_peak.gd")
var parting_mist=[null,null]
var parting_at=Vector2.ZERO
const Lantern=preload("res://rift/presentation/mourning.gd")
var last_guest=[null,null]
var snuffed_at=Vector2.ZERO
var arts=[]
var closeup:Fighter
var close_paper:Drift
var close_guide:Attendant
var sign_lights=[]
var hand_glint:MeshInstance3D
const POOL_LIMIT=28
const SIZE=[.835,.68,.62,.52,.625,.776]

const Thunder=preload("res://rift/presentation/thunder.gd")
const Undertow=preload("res://rift/presentation/undertow.gd")
var waters=[]
const WRITTEN=preload("res://rift/presentation/written_charm.gdshader")
var charmed=[]
var discharges=[]
var flashes=[]
var sim
var stage
const QinStrings=preload("res://rift/presentation/qin_strings.gd")
var strings=[]
var actors=[]
var souls=[]
var focus=[]
var aura=[]
var defenses=[]
var streamers=[]
var gathered=[]
var sword_forms=[]
var paper_wind=[]
var guides=[]
var bridal_lights=[]
var views={}
var pool={}
var afterburn=[]
const AFTERBURN_TIME=.212
const RIVER_FLAMES=6
var river_glints=PackedVector4Array()
var river_used=Vector2i.ZERO
var trails=[]
var accents=[]
var spare=[]
var reduced=false
var portrait_flight=false
var shot_trails=false
var tick=0
var sparks:MultiMeshInstance3D
var dust=[]
var random=RandomNumberGenerator.new()
var local_clock=0.0
var ui_events=[]
var tick_seen=-1
var last_reduced=false
var last_trails=false
var reflected=[true,true]
var finish_time=0.
var vanished=[false,false]
var preload_list=[]
var preload_at=0

func _init(game,level:int,low_fx=false):
	sim=game
	reduced=low_fx
	random.seed=game.sim_seed
	stage=Realm.new(level)
	if level==1:river_glints.resize(RIVER_FLAMES*2)
	for route in stage.courses:route.touring=sim.touring
	add_child(stage)
	stage.env.glow_enabled=not reduced
	for p in sim.pilots:
		var hero=Fighter.new(p.hero)
		if hero.chest:hero.chest.to_field=true
		if level==1:
			for mat in hero.cells:mat.set_shader_parameter("lightness",.841 if p.hero in [R.SWORD,R.BRIDE] else .899)
		add_child(hero)
		actors.append(hero)
		var score=QinStrings.new() if p.hero==R.QIN else null
		strings.append(score)
		if score:add_child(score)
		var soul=ReturningSoul.new(p.side,level) if hero.chest else null
		souls.append(soul)
		if soul:add_child(soul)
		sign_lights.append(_fingertip() if p.hero==R.SWORD else null)
		var vision=Bomb.new(p.side,p.hero)
		arts.append(vision)
		add_child(vision)
		var size=SIZE[p.hero]
		hero.scale=Vector3.ONE*size
		hero.rotation.y=PI
		var holder=F.anchor(self)
		focus.append(holder)
		var wake_water
		var flock
		var page
		var lights
		if p.hero==R.BRIDE:
			lights=BridalFocus.new()
			holder.add_child(lights)
			page=Attendant.new()
			holder.add_child(page)
			flock=Drift.new()
			holder.add_child(flock)
			wake_water=Undertow.new()
			holder.add_child(wake_water)
			wake_water.position=Vector3(0,-.132,.438)
		waters.append(wake_water)
		paper_wind.append(flock)
		guides.append(page)
		bridal_lights.append(lights)
		var dye=R.COLORS[p.hero]
		aura.append(O.rune(holder,Vector3(0,.21,.21),dye,1.74,4))
		defenses.append(O.rune(holder,Vector3(0,.24,.24),Color("fff3bf"),1.37,3))
		var wake=[]
		var form:SwordFormation
		var mark:MeshInstance3D
		if p.hero==R.SEAL:
			var letter=ShaderMaterial.new()
			letter.shader=WRITTEN
			letter.set_shader_parameter("paper",O.WRITING)
			mark=F.put(holder,F.primitive("quad"),letter,Vector3.ZERO)
			mark.hide()
		charmed.append(mark)
		if p.hero==R.SWORD:
			form=SwordFormation.new()
			holder.add_child(form)
		elif p.hero not in [R.BRIDE,R.QIN,R.SEAL]:
			for d in [-1,1]:
				var trail=O.rune(holder,Vector3(d*.144,-.08,1.13),dye,1.25,5,.67)
				trail.scale=Vector3(.42,1.53,1)
				wake.append(trail)
		streamers.append(wake)
		sword_forms.append(form)
		gathered.append(form.blades if form else [])
	if sim.touring:
		actors[1].hide()
		focus[1].hide()
	sparks=MultiMeshInstance3D.new()
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=F.primitive("gem")
	mm.instance_count=430
	mm.visible_instance_count=0
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.albedo_color=Color(1.85,1.85,1.85)
	sparks.multimesh=mm
	sparks.material_override=mat
	sparks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	sim.cue.connect(_cue)
	sim.paper_struck.connect(_on_seal_hit)
	_prepare()
	present(0.0)

func _fingertip():
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://rift/presentation/sword_tip.gdshader")
	mat.render_priority=11
	var n=F.put(self,F.primitive("quad"),mat,Vector3.ZERO)
	n.hide()
	return n

func _light_fingers(n,actor,age:float,large:bool):
	if not n:return
	n.visible=age>.324 and age<1.096
	if not n.visible:return
	var lead=actor.sign_hand.tip(actor,1)
	var middle=actor.sign_hand.tip(actor,2)
	var tip=lead.lerp(middle,.54)
	var ray=(tip-actor.place("bone_22")).normalized()
	n.position=actor.transform*actor.pivot.transform*(tip+.019*ray)+Bomb.FACE.z*.041
	n.basis=Bomb.FACE.scaled_local(Vector3.ONE*(1.33 if large else .526))
	n.set_instance_shader_parameter("light_age",Vector2(age,float(reduced)))

# Only F3 has a close-up. This copy uses the same pose, age and cloth
# solver as the pilot. It has no input, collision or sound of its own.
func study_bomb():
	var role=sim.pilots[0].hero
	closeup=Fighter.new(role)
	if role==R.BRIDE:
		close_paper=Drift.new()
		add_child(close_paper)
		close_paper.scale=Vector3.ONE*2.54
		close_paper.position=Vector3(4.,0.,0.)+Bomb.FACE*Vector3(0.,-.31,3.3)
		close_guide=Attendant.new()
		add_child(close_guide)
		close_guide.transform=close_paper.transform
	if role==R.SWORD:hand_glint=_fingertip()
	add_child(closeup)
	actors[1].hide()
	focus[1].hide()
	_portrait_pose(1.)

func _portrait_pose(delta:float):
	var p=sim.pilots[0]
	var role=p.hero
	var age=p.blast_age
	var lift=smoothstep(.016,.613,age)*(1.-smoothstep(1.155,2.813,age))
	var zoom=[2.486,2.119,2.372,1.889,2.146,2.53][role]
	var offset=[.0,.18,.0,.15,.27,.0][role]
	if reduced:lift=.0
	var detail=.0
	if role==R.SWORD and not reduced:
		detail=smoothstep(.0,.424,age)*(1.-smoothstep(.956,1.801,age))
	var pitch=.197-.133*detail if role==R.SWORD else .136
	var spin=[-1.142,.219,.343,.248,.302,.354][role]-.183*lift
	if role==R.BRIDE:
		zoom=1.993
		offset=-.29
		spin=.271-.197*lift
	if role==R.QIN:
		# Raise the eye line enough to keep the plucking fingertips visible.
		pitch=.336+.087*lift
		spin=.473+.136*lift
		zoom=2.737+.147*lift
		offset=-.162-.103*lift
	var view=Bomb.FACE*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.UP,spin+.246*detail)
	zoom+=3.05*detail
	closeup.basis=view.scaled_local(Vector3.ONE*zoom*(1.+.041*lift))
	var x=.451+.697*detail if role==R.SWORD else -.13-.25*offset
	# The three plumes fan out on the right during the first bell stroke.
	if role==R.BEAST:x=-.728-.284*lift
	closeup.position=Vector3(4.,0.,0.)+Bomb.FACE*Vector3(x,-2.407+offset-5.805*detail,4.)
	closeup.reduced=reduced
	if closeup.chest:
		closeup.chest.home_age=actors[0].chest.home_age
		closeup.chest.handoff_age=p.soul_handoff
	closeup.duel_pose(local_clock,p,sim.pieces,delta,sim.tick)
	if close_paper:
		close_guide.follow(p,sim.tick,reduced,true)
		close_paper.follow(p,sim.tick,reduced,true)
	_light_fingers(hand_glint,closeup,age,true)
	for mat in closeup.cells:
		var lamp=Vector4(4.85,.37,[0,3,5,2,0,4][role],lift*1.35)
		mat.set_shader_parameter("lamp_a",lamp)

# Allocate repeating effects over the opening presentation. They share the
# same pool as live objects and can grow on demand if the intro is skipped.
func _prepare():
	for k in 12:preload_list.append([D.FOE,0,1 if k%4==2 else 0,0])
	for index_ in [2,3]:preload_list.append([D.FOE,0,index_,0])
	var attacks=[D.SWORD,D.FAN,D.STAMP,D.FOX,D.RELIC,D.SOUND]
	for p in sim.pilots:
		for k in 4:preload_list.append([D.SHOT,p.hero,0,p.side])
		for k in 2:preload_list.append([D.ORB,0,0,p.side])
		for key in [attacks[p.hero],D.EXTRA,D.BOSS,D.RETURN,D.BOLT]:
			preload_list.append([key,p.hero,D.HAMMER if key==D.RELIC else 0,p.side])
		if p.hero==R.FORGE:
			preload_list.append([D.SHOT,p.hero,2,p.side])
			for rank in [D.BRAZIER,D.ANVIL,D.KILN,D.SUNDER]:preload_list.append([D.RELIC,p.hero,rank,p.side])
			for j in 9:preload_list.append([D.CINDER,p.hero,0,p.side])

func prime(limit=2):
	for index_ in limit:
		if preload_at>=preload_list.size():return
		var spec=preload_list[preload_at]
		preload_at+=1
		var stub=D.Piece.new(-preload_at,spec[3],spec[0],Vector2.ZERO)
		stub.style=spec[1]
		stub.variant=spec[2]
		var n=Item.new(stub)
		n.hide()
		add_child(n)
		if not pool.has(n.type_key):pool[n.type_key]=[]
		pool[n.type_key].append(n)

func _flash(side:int,pt:Vector2,mode:int,radius:float,life:float,tint:Color=Color.WHITE):
	var n:Impact
	if spare.is_empty():
		n=Impact.new()
		add_child(n)
	else:n=spare.pop_back()
	n.pulse(Realm.lane(side,pt,.47),local_clock,mode,radius,life,tint)
	accents.append(n)

func _ink_drops(side:int,point:Vector2):
	# Cosmetic ink flecks, without consuming combat or particle RNG.
	var where=Realm.lane(side,point,.45)
	for j in (3 if reduced else 8):
		var angle=j*2.4+local_clock
		var v=Vector3(cos(angle),.37,sin(angle))*(1.58+.57*(j%4))
		var dye=Color("88f9ec") if j%3==0 else Color("0a3644")
		dust.append([local_clock,where,v,.19+.039*(j%4),dye,.065+.019*(j%3),1])

func _burst(side:int,pt:Vector2,c:Color,count:int,strength:float,kind:int,mark=true):
	if reduced:count=ceili(count*.42)
	var hit=Realm.lane(side,pt,.47)
	for i in count:
		var a=random.randf()*TAU
		var speed=random.randf_range(1.6,4.8)*strength
		var velocity=Vector3(cos(a),random.randf_range(.35,2.51),sin(a))*speed
		if kind==2:velocity.y*=.17
		var tint=c.lerp(O.WHITE,random.randf_range(0.0,.76))
		dust.append([local_clock,hit,velocity,random.randf_range(.27,.61),tint,random.randf_range(.029,.065),kind])
	if mark and count>=6:
		var n=O.rune(self,hit,c,.02,kind,1.74)
		trails.append([n,local_clock,.4+strength*.09,1.43*strength,kind])

func _on_seal_hit(side:int,pt:Vector2):
	var n:Thunder
	for slot in discharges:
		if not slot.visible:
			n=slot
			break
	if not n:
		n=Thunder.new(true,false)
		add_child(n)
		discharges.append(n)
	n.entered=local_clock
	n.side=side
	n.hit=pt
	n.salt=fmod(.145*pt.x+sim.tick*.37,93.)
	n.position=Realm.lane(side,pt,.34)
	n.discharge(.0,n.salt,reduced)

func _atmosphere():
	flashes.clear()
	var veil=Vector2.ZERO
	var anvil=Vector2.ZERO
	var chill=Vector2.ZERO
	var best=[Vector3.ZERO,Vector3.ZERO]
	for n in discharges:
		if not n.visible:continue
		var age=local_clock-n.entered
		n.discharge(age,n.salt,reduced)
		if age<.196:flashes.append([n.side,n.hit,.53*Thunder.light(age)])
	for q in sim.pieces:
		if q.kind==D.STAMP:
			var age=q.age-.22
			if age>=.0 and age<.20:flashes.append([q.side,q.pos,Thunder.light(age)])
		elif q.kind==D.THUNDERFALL and q.age<.20:
			flashes.append([q.side,q.pos,.86*Thunder.light(q.age)])
		elif q.kind==D.EXTRA and q.style==R.SEAL and q.transit<=.0:
			var age=q.age-1.62
			if age>=.0 and age<.20:flashes.append([q.side,q.start+q.velocity*.88,Thunder.light(age)])
	for light in flashes:
		if light[2]>best[light[0]].z:
			best[light[0]]=Vector3(light[1].x/800.,light[1].y/900.,light[2])
	for i in 2:
		var p=sim.pilots[i]
		var build=smoothstep(.0,.94,p.meter())
		var left=1.-smoothstep(.55,1.34,p.cast_age)
		veil[i]=maxf(build,left)*(.61 if p.hero==R.SEAL else .21)
		if p.hero==R.SEAL:anvil[i]=maxf(build,left)
		if p.hero==R.BRIDE:
			var linger=1.-smoothstep(2.64,3.39,p.cast_age)
			var frost=maxf(build,linger)
			veil[i]=.081+.41*frost
			chill[i]=.17+.83*frost
			# Reserve the broad ripples for the actual opening.
			waters[i].ebb(local_clock,.217+.75*frost,reduced)
			waters[i].pond.visible=not p.charging
		if reduced:
			chill[i]*=.67
			anvil[i]*=.67
			best[i].z*=.18
			veil[i]*=.61
	stage.paper.set_shader_parameter("pulse",veil)
	stage.paper.set_shader_parameter("chill",chill)
	stage.paper.set_shader_parameter("anvil",anvil)
	stage.foreground.depth=veil
	stage.foreground.flow(local_clock,stage.courses)
	if stage.stage==3:stage.paper.set_shader_parameter("links",stage.foreground.links)
	stage.paper.set_shader_parameter("storm_a",best[0])
	stage.paper.set_shader_parameter("storm_b",best[1])

func _margin(lane:int,pos:Vector2)->Vector2:
	# Choose a bank once, considering the incoming paths.
	var best=-INF
	var chosen=Vector2.ZERO
	var sign_=1. if pos.x>=400. else -1.
	for d in [sign_,-sign_]:
		for y in [327.,635.,475.]:
			var candidate=Vector2(400.-286.*d,y)
			var score=clampf(candidate.distance_to(pos)*.29,.0,160.)
			if d==sign_:score+=15.
			for q in sim.pieces:
				if q.side!=lane or q.kind not in [D.FOE,D.BOSS,D.EXTRA,D.RETURN,D.ORB,D.BOLT,D.FIEND]:continue
				var start=q.target if q.transit>.0 and not q.twin_flower() else q.pos
				var close=Geometry2D.get_closest_point_to_segment(candidate,start,start+q.velocity*.64)
				score-=144.*(1.-smoothstep(106.,232.,candidate.distance_to(close)))
			if score>best:
				best=score
				chosen=candidate
	return chosen

func _cue(kind:StringName,lane:int,point:Vector2,info:Dictionary):
	if closeup and lane==1:return
	var p=sim.pilots[lane]
	var c=R.COLORS[p.hero]
	match kind:
		&"strike":
			var hot=info.rank!=0 or info.get("hot",false)
			var dye=Color("ffa32d") if hot else Color("96dffa")
			_flash(lane,point,Impact.FORGE,.01*info.radius,.29,dye)
			_burst(lane,point,dye,11 if info.rank==0 else 22,1.12,2,false)
		&"stoke":
			if not reduced:_burst(lane,point,Color("ffbd6e"),4,.52,2,false)
		&"recall":
			_burst(lane,point,Color("ffb544"),9,.87,2,false)
		&"temper":
			_burst(lane,point,Color("ffb540"),8 if info.heavy else 5,.72,2,false)
		&"shoot":
			if not reduced and p.hero not in [R.BRIDE,R.QIN]:_burst(lane,point,c,3,.53,2)
		&"pop":
			if p.hero==R.QIN:_ink_drops(lane,point)
			_burst(lane,point,O.GOLD,11,.76,2,false)
		&"break",&"hit":
			if info.get("target") in [D.ORB,D.RETURN]:
				# A grazing hit sheds a few chips in the current fire colour.
				# It must not play the broad return flash or change allegiance.
				var rank:int=info.rally
				var dye=R.BEADS[rank-1] if rank>0 else (Color("ce69ff") if lane==0 else Color("ff9222"))
				if not reduced:_flash(lane,point,Impact.SINGE,.85+.124*rank,.158,dye)
				_burst(lane,point,dye,5,.48,2)
			elif p.hero==R.QIN:_ink_drops(lane,point)
			else:_burst(lane,point,c,5,.42,2)
		&"end":
			if info.result!=2:
				var champion=sim.pilots[info.result]
				_burst(champion.side,champion.pos,R.COLORS[champion.hero],32,1.48,1)
		&"cast":
			if p.hero==R.SWORD:
				_flash(lane,point,Impact.THROW,1.29,.31)
				_burst(lane,point,c,16,1.04,2,false)
			elif p.hero!=R.BRIDE:_burst(lane,point,c,24,1.64,4,false)
		&"unfurl":
			_burst(lane,point,Color("ae182a"),16+4*info.level,.94+.16*info.level,2,false)
		&"thunder":
			_burst(lane,point,Color("bdaaff"),15,1.19,2,false)
		&"tier":
			if p.hero!=R.BRIDE:_burst(lane,point,c,9,1,1,false)
		&"hurt":
			var flame=p.ko_by in [D.ORB,D.RETURN,D.BOLT]
			if flame:_flash(lane,point,Impact.HIT,1.27,.36)
			_burst(lane,point,Color("ff5431"),33,1.84,2,not flame)
		&"bomb":
			_burst(lane,point,Bomb.INK[p.hero],22,2.6,1,false)
		&"reflect":
			var id=info.get("ember_id",-1)
			var retiring=views.get(id)
			if not reduced and retiring and retiring.fire and afterburn.size()<POOL_LIMIT:
				# Let the incoming tail dissipate where it was struck. The
				# outgoing weapon has its own ID, path and hit volume.
				views.erase(id)
				retiring.position=Realm.lane(lane,point,.22)
				afterburn.append([retiring,local_clock])
			var last=info.pursuit
			if last and info.get("hero",p.hero)==R.BRIDE:
				_burst(lane,point,Color("ff3942"),13,1.03,2,false)
				if not reduced:_burst(lane,point,Color("ffbc65"),7,.76,2,false)
				return
			var n:int=D.LAST_RETURN+1 if last else info.rally
			var hue:Color=c if last else R.BEADS[info.rally-1]
			_flash(lane,point,Impact.PURSUIT if last else Impact.REBOUND,.79+.18*n,.26+.022*n,hue)
			_burst(lane,point,hue,11+3*n,.84+.17*n,2,false)
			if not last:return
		&"banish":
			_burst(lane,point,O.MINT,17,1.12,4)
		&"fever",&"depart",&"summon":
			if kind==&"summon" and info.hero in [R.SWORD,R.BRIDE]:
				# The peak and the lantern each have their own entrance.
				pass
			elif kind==&"depart" and info.get("style",-1)==R.BRIDE:
				if not last_guest[lane]:last_guest[lane]=Lantern.remnants(self)
				last_guest[lane].position=Realm.lane(lane,point,.22)
				snuffed_at[lane]=local_clock
				Lantern.part(last_guest[lane],.0,reduced)
			elif kind==&"depart" and info.get("style",-1)==R.SWORD:
				if not parting_mist[lane]:parting_mist[lane]=Peak.remnants(self)
				parting_mist[lane].position=Realm.lane(lane,point,.22)
				parting_at[lane]=local_clock
				Peak.part(parting_mist[lane],.0,reduced)
				_burst(lane,point,Color("9ccdb1"),22,1.49,1,false)
				_burst(lane,point,O.GOLD,11,1.91,2,false)
			elif kind==&"depart":
				_burst(lane,point,R.COLORS[info.style],12,.83,1,false)
			else:
				_burst(lane,point,R.COLORS[info.hero] if kind==&"summon" else c,32,1.87,1,kind!=&"summon")
		&"glass":
			_burst(lane,point,Color("ffd383"),8,.72,2,false)
		&"volley":
			# Keep the generic red ring off the bespoke release animations.
			if info.get("style",-1)==R.QIN:
				if not reduced:_burst(lane,point,O.GOLD,8,.65,2,false)
			elif info.get("style",-1) not in [R.SWORD,R.BRIDE,R.SEAL,R.BEAST,R.FORGE]:
				_burst(lane,point,O.RED,23,1.4,4)
		&"pickup":
			_burst(lane,point,O.GOLD,19,1,2)
	if kind in [&"cast",&"hurt",&"reflect",&"bomb",&"summon",&"fever",&"warning",&"aim",&"death",&"moon",&"tier",&"pickup",&"banish"]:
		var life=.78
		if kind==&"aim":life=.4
		if kind==&"summon":life=1.33
		if kind in [&"death",&"fever"]:life=1.45
		var event={"kind":kind,"lane":lane,"pos":point,"info":info,"at":local_clock,"life":life}
		if kind==&"summon":
			# The enemy field receives the entity. The owner's field carries
			# its calligraphy, once, only for an actual new manifestation.
			event.lane=1-lane
			event.pos=sim.pilots[event.lane].pos
			event.bank=_margin(event.lane,event.pos)
		# Several simultaneous conversions share one technique name.
		if kind==&"reflect":
			for prev in ui_events:
				if prev.kind!=kind or prev.lane!=lane:continue
				var gap=local_clock-prev.at
				if gap>.52 or absf(prev.pos.x-point.x)>134.:continue
				var y=maxf(121.,prev.pos.y-46.-53.*gap/prev.life)
				if absf(y-maxf(121.,point.y-46.))<=36.:return
		ui_events.append(event)

func jump_to(clock:float):
	local_clock=clock
	for entry in afterburn:_recycle(entry[0])
	afterburn.clear()
	for lane in 2:
		if parting_mist[lane]:parting_mist[lane].hide()
		if last_guest[lane]:last_guest[lane].hide()
	finish_time=0.
	dust.clear()
	for n in discharges:n.hide()
	ui_events.clear()
	for pair in trails:pair[0].queue_free()
	trails.clear()
	for n in accents:
		n.hide()
		spare.append(n)
	accents.clear()
	tick_seen=-1
	for i in 2:
		focus[i].show()
		actors[i].show()
		actors[i].pivot.scale=Vector3.ONE
		if actors[i].guide:actors[i].guide.show()
		for mat in actors[i].cells:mat.set_shader_parameter("vanish",.0)
	present(.0,true)

func present(delta:float,absolute=false):
	local_clock+=delta
	# Impacts are local to each fighter. Both players need a stable frame
	# for reading a projectile on the opposite side of the divider.
	for i in 2:
		var p=sim.pilots[i]
		var t=p.blast_age
		var fade=smoothstep(.03,.318,t)*(1.-smoothstep(1.586,2.23,t))
		stage.foreground.curtain[i]=fade
		if p.hero==R.BRIDE:fade=maxf(fade,smoothstep(.12,.23,p.cast_age)*(1.-smoothstep(1.97,2.30,p.cast_age)))
		stage.follow(p,sim.tick,reduced,(closeup!=null or sim.touring) and i==1,fade)
	if sim.touring:
		# The phone samples the left lane directly in portrait. The wide
		# tour instead enlarges that same lane across both halves.
		stage.camera.size=9. if portrait_flight else 4.34
		stage.origin=Vector3(0.,16.,16.) if portrait_flight else Vector3(-4.,16.,16.+78.*.01414213562)
	stage.drift(local_clock)
	var lo=sim.pilots[0].pos
	var hi=sim.pilots[1].pos
	stage.paper.set_shader_parameter("pilots",Vector4(lo.x/800.,lo.y/900.,hi.x/800.,hi.y/900.))
	for i in 2:
		var p=sim.pilots[i]
		if (closeup or sim.touring) and i==1:continue
		var a=actors[i]
		a.reduced=reduced
		if p.hero!=R.BRIDE:arts[i].show_at(p,reduced)
		elif p.hp<=0:arts[i].hide()
		var course=stage.courses[i]
		var lift=(course.altitude-.48)*course.gain*(.39 if reduced else 1.)
		# Match the local viewing angle of the landscape. The hit plane is
		# orthographic: rotate about the body centre, with no scale change
		# or steering term. The mount and all costume attachments follow.
		var sight=course.attitude(p.pos)
		# A shallow three-quarter view separates blade tip and topknot
		# when looking down the full length of the sword from above.
		var yaw=PI
		if p.hero==R.QIN:yaw-=.276
		if p.hero==R.SWORD:yaw+=(.079+.129*smoothstep(.174,.76,course.altitude))*course.gain
		a.basis=(sight*Basis(Vector3.UP,yaw)).scaled(Vector3.ONE*SIZE[p.hero])
		# Give the rider genuine vertical travel. In combat most of the lift
		# is along the viewing ray, leaving the core under the robe.
		var rise=lift*(.48 if sim.touring else .085)
		a.position=Realm.lane(i,p.pos,.37+1.34*lift)-a.basis.y*1.10
		a.position.z-=rise
		a.glide=Vector3(course.lean,course.climb,course.wind*course.gain)
		if a.chest:
			a.chest.follow_course(a.basis)
			a.chest.home_age=(sim.tick-p.soul_arrival)*D.STEP if p.soul_start>=0 else 10.
			a.chest.handoff_age=p.soul_handoff
			souls[i].hide()
		if strings[i]:
			strings[i].visible=p.hp>0 or sim.practice
			strings[i].play(p,sim.tick,reduced)
		if p.hp<=0 and not sim.practice:
			if sign_lights[i]:sign_lights[i].hide()
			_depart(p,a,delta)
			continue
		a.duel_pose(local_clock+i*1.53,p,sim.pieces,1. if absolute else delta,sim.tick)
		# Bank about the rider's centre of mass, rather than around the tip of
		# the mount. Keep the marked core inside the turned silhouette.
		var tilt=a.pivot.basis*Vector3.UP-Vector3.UP
		a.position-=a.basis*tilt*(.95*course.gain)
		if p.hero==R.BRIDE:
			var vision=arts[i]
			vision.show_at(p,reduced)
			if vision.visible and a.chest:
				var gate=vision.transform.affine_inverse()*a.transform*a.pivot.transform*a.chest.exit
				var through=Vector2(400.+gate.x*100.,450.-gate.y*100.)
				vision.procession.flood(p.blast_age,through,p.pos,reduced)
			a.chest.show()
			if p.soul_start>=0:souls[i].follow(p,sim.tick,a,reduced)
			a.jewels.show()
		_light_fingers(sign_lights[i],a,p.blast_age,false)
		var spin=local_clock*2
		focus[i].position=Realm.lane(i,p.pos,-.28+.98*lift)
		if p.hero==R.SWORD:_gather(i,p,lift)
		if p.hero==R.SEAL:_seal_script(i,p)
		if p.hero==R.BRIDE:
			guides[i].follow(p,sim.tick,reduced)
			paper_wind[i].follow(p,sim.tick,reduced)
			bridal_lights[i].follow(p,sim.tick,reduced)
		# Fever and damage protection remain independent status effects.
		aura[i].visible=p.fever>0
		if aura[i].visible:O.bright(aura[i],1.6,-spin*1.48)
		defenses[i].visible=p.immune>0 and not p.guarded()
		if defenses[i].visible:O.bright(defenses[i],.85+.57*sin(local_clock*14),spin*4.)
		for n in streamers[i]:
			n.rotation.z=p.move.x*.34
			O.bright(n,.36+.33*p.move.length(),spin*3.9)
	if closeup:_portrait_pose(1. if absolute else delta)
	_atmosphere()
	_sync_items()
	_update_sparks()
	for i in range(ui_events.size()-1,-1,-1):
		if local_clock-ui_events[i].at>ui_events[i].life:ui_events.remove_at(i)

# A larger imprint rises out of the nib. The physical mark stays at the
# hand, while the duplicate stays legible when seen from above.
func _seal_script(i:int,p):
	var mark=charmed[i]
	mark.visible=p.charging or p.cast_age<.29
	if not mark.visible:return
	var held=p.meter() if p.charging else p.release_meter
	var age=.0 if p.charging else p.cast_age
	var room=smoothstep(143.,263.,p.pos.y)
	var flight=smoothstep(.0,.29,age)
	var drift=sin((sim.tick-p.focus_tick)*D.STEP*2.82)
	var rise=lerpf(40.,103.,room)+flight*room*76.
	var offset=(1.-room)*62.+26.
	var target=Vector2(clampf(p.pos.x+offset,54.,740.),p.pos.y-rise)
	var size=lerpf(.7,1.,room)*(1.+.16*flight+.025*drift)
	mark.position=Realm.lane(i,target,.14)-focus[i].position
	mark.basis=Thunder.FACE*Basis(Vector3.BACK,-.069+.03*drift)
	mark.scale=Vector3(.558*size,1.24*size,1.)
	mark.set_instance_shader_parameter("script",Vector4(held,age,float(p.tier),float(reduced)))

func _gather(side:int,p,lift:float):
	var depth=.37+1.34*lift
	var group=sword_forms[side]
	group.position=Vector3(0,1,1)*(depth-focus[side].position.y)
	group.follow(p,sim.tick,depth,reduced)

# The pilots fly in low from opposite banks. Offset the rendered
# transforms only, so skipping cannot affect the first live input.
func arrive(t:float):
	if reduced:return
	for i in 2:
		var actor=actors[i]
		var d=1.-2.*i
		var progress=smoothstep(.14+.09*i,1.29+.09*i,t)
		var wind=sin(progress*PI)
		var left=1.-progress
		var settle=sin(PI*smoothstep(1.06,1.81,t))
		var path=Vector3(-d*(1.94*left-.36*wind),.20*wind-.095*settle,4.73*left-.43*wind)
		actor.position+=path
		focus[i].position+=path
		actor.pivot.rotation+=Vector3(.24*wind-.112*settle,-d*(.52*left-.27*wind),d*(.416*wind-.146*settle))
		if sim.pilots[i].hero==R.BRIDE:
			actor.canopy.set_blend_shape_value(0,.04+.80*(1.-smoothstep(.53,1.34,t)))
			actor.guide.carried(actor,local_clock)

func _depart(p,a,delta):
	var t=finish_time
	var side=p.side
	focus[side].visible=false
	if t>=.84:
		a.hide()
		return
	a.pose(local_clock,Vector2.ZERO,0.,10.,maxf(.0,.58-t*.70),0.,10.,delta)
	a.pivot.rotation+=Vector3(-.39,.18*p.last_dir,-.23*p.last_dir)*smoothstep(.04,.82,t)
	a.position.y-=.54*smoothstep(.15,.82,t)
	var erase=smoothstep(.119,.78,t)
	if a.slipstream:a.slipstream.visible=erase<.04
	if a.chest:
		a.chest.visible=erase<.31
		a.jewels.visible=erase<.29
	if a.guide:a.guide.visible=erase<.26
	if erase>.28 and not vanished[side]:
		vanished[side]=true
		_burst(side,p.pos,R.COLORS[p.hero],62,2.93,3)
		_burst(side,p.pos,O.GOLD,55,1.51,2)
	for mat in a.cells:mat.set_shader_parameter("vanish",erase)
	if erase>.04:
		var k=1.-erase
		a.pivot.scale=Vector3.ONE*(.67+.33*k)
		if a.mount and p.hero in [R.SEAL,R.BRIDE,R.QIN]:a.mount.scale=Vector3.ONE*maxf(.005,k)
		for node in a.satellites:node.visible=k>.45
		if a.pet:a.pet.visible=k>.45
		if a.prop and p.hero==R.BEAST:a.prop.visible=k>.51

func _sync_items():
	if tick_seen==sim.tick and reduced==last_reduced and shot_trails==last_trails:return
	tick_seen=sim.tick
	last_reduced=reduced
	last_trails=shot_trails
	var prev_count=river_used
	river_used=Vector2i.ZERO
	for q in sim.pieces:
		# A return belongs to lane two as soon as it is struck. Keep
		# drawing its departure over lane one until it crosses the seam.
		var departing=closeup!=null and q.side==1
		if departing and (q.transit<=.0 or q.pos.x>=.0):continue
		if q.age<0 and q.kind!=D.SWORD: continue
		var view=views.get(q.uid)
		# The same ID can change between pitch and wave in either
		# direction when scrubbing through a replay.
		if view and q.style==R.QIN and q.kind in [D.SHOT,D.SOUND] and view.type_key!=Item.slot(q):
			_recycle(view)
			view=null
		if not view:
			var key=Item.slot(q)
			if pool.has(key) and not pool[key].is_empty():
				view=pool[key].pop_back()
			else:
				view=Item.new(q)
				add_child(view)
			views[q.uid]=view
		view.arena=stage.stage
		if view.icon and not view.icon.mountain and not view.icon.reflector and not view.icon.zither:
			view.icon.basis=stage.courses[q.side].attitude(q.pos)*Item.Avatar.FACE
		if view.soul:
			view.soul.in_pass(stage.courses[q.side],q.pos)
			var flash=.0
			for light in flashes:
				if light[0]==q.side:flash+=light[2]*(1.-smoothstep(44.,326.,q.pos.distance_to(light[1])))
			view.soul.thunder=flash
		view.count=sim.tick
		if view.icon and view.icon.zither:view.icon.zither.yield_lane(sim.pilots[q.side].pos)
		if q.kind==D.SHOT:view.paint_trail(q,shot_trails,reduced)
		view.sync(q,local_clock,reduced,q.kind==D.BLAST and sim.pilots[q.side].hero==R.SWORD,actors[q.side] if q.kind==D.FAN else null)
		if departing and view.rift:view.rift.hide()
		if view.fire and stage.stage==1 and not reduced and q.transit<=.0 and not q.dead:
			_river_glint(q)
	for id in views.keys():
		var view=views[id]
		if view.count!=sim.tick:
			_recycle(view)
			views.erase(id)

	if prev_count!=river_used:stage.paper.set_shader_parameter("river_count",river_used)
	if river_used!=Vector2i.ZERO:stage.paper.set_shader_parameter("river_flames",river_glints)
	for side in 2:_reflections(side)

# Reflect the moving source through the canal's own perspective transform.
# A reflection has neither a gameplay object nor a track across the divider.
func _river_glint(q):
	var lane:int=q.side
	if river_used[lane]>=RIVER_FLAMES:return
	var route=stage.courses[lane]
	var strength=route.gain*(1.-smoothstep(.13,.795,route.altitude))*smoothstep(.0,.173,q.age)
	if strength<.012:return
	var height=16.+63.*route.altitude
	var bed=route.ground(q.pos,height)
	var mirror=route.project(bed,1.,-height)
	if mirror.y>1010. or mirror.x< -90. or mirror.x>890.:return
	var family=q.rally+1 if q.rally>0 else q.owner
	var light=(.74+.121*q.rally+.24*q.flash/.095)*(.926+.074*sin(q.age*14.+q.uid))
	river_glints[lane*RIVER_FLAMES+river_used[lane]]=Vector4(mirror.x,mirror.y,family,light*strength)
	river_used[lane]+=1

func _recycle(view):
	var key=view.type_key
	view.hide()
	if view.fire:view.fire.cool(.0)
	if not pool.has(key):pool[key]=[]
	if pool[key].size()<POOL_LIMIT:pool[key].append(view)
	else:view.queue_free()

# Only the two strongest lights near each pilot can reach the costume.
# A projectile's centre is in a compensated 45 degree plane. Keep this
# lighting in the same plane as the effect.
func _reflections(side:int):
	var at:Vector2=sim.pilots[side].pos
	var first:=Vector4.ZERO
	var second:=Vector4.ZERO
	if not reduced:
		first=stage.courses[side].reflection
		if stage.stage==3:first=stage.wakes[side].firelight
		for q in sim.pieces:
			if q.dead or q.age<.0:continue
			var spot:Vector2=q.pos
			if q.twin_flower():
				spot.x+=(q.side-side)*D.WIDTH
				if spot.x<0. or spot.x>D.WIDTH:continue
			elif q.side!=side or q.transit>0.:continue
			var hue:int
			var gain=1.
			match q.kind:
				D.ORB,D.RETURN:
					hue=[2,6,7][q.rally-1] if q.kind==D.RETURN else q.owner
					gain=clampf(q.radius/21.,1.,2.3)*(.96+.41*smoothstep(245.,813.,q.velocity.y))
				D.BOLT:
					hue=4 if q.style==R.SWORD else 3
					gain=.44
				D.EXTRA:
					hue=[4,3,6,2,5,1][q.style]
					gain=.74
				D.SWORD:
					hue=4
					spot.y-=42.-minf(180.,q.age*630.)*.53
					gain=.61
				_:continue
			var dist:=at.distance_squared_to(spot)
			if dist>=44100.:continue
			gain*=1.-smoothstep(4900.,44100.,dist)
			gain*=.94+.06*sin(q.age*11.+q.uid)
			if gain<=second.w:continue
			var lamp:=Vector4((spot.x+800.*side-800.)*.01,(450.-spot.y)*.01,hue,gain)
			if gain>first.w:
				second=first
				first=lamp
			else:second=lamp
		for light in flashes:
			if light[0]!=side:continue
			var gain=3.31*light[2]*(1.-smoothstep(96.,288.,light[1].distance_to(at)))
			if gain<second.w:continue
			var lamp=Vector4((light[1].x+800.*side-800.)*.01,(450.-light[1].y)*.01,5,gain)
			if gain>first.w:
				second=first
				first=lamp
			else:second=lamp
		var player=sim.pilots[side]
		if player.guarded():
			var age=player.blast_age
			var hue=[0,3,5,2,0,4][player.hero]
			var gain=(1.-smoothstep(1.10,2.3,age))*(.94+.31*sin(12.*age))
			if player.hero==R.SWORD:
				gain+=1.63*exp(-pow((age-.9)/.075,2.))
			var glow=Vector4((at.x+800.*side-765.)*.01,(530.-at.y)*.01,hue,gain)
			if gain>first.w:
				second=first
				first=glow
			elif gain>second.w:second=glow
	if first.w==.0 and not reflected[side]:return
	reflected[side]=first.w>.0
	for mat in actors[side].cells:
		mat.set_shader_parameter("lamp_a",first)
		mat.set_shader_parameter("lamp_b",second)

func _update_sparks():
	for i in range(afterburn.size()-1,-1,-1):
		var piece=afterburn[i][0]
		var progress=(local_clock-afterburn[i][1])/AFTERBURN_TIME
		if reduced or progress>=1.:
			_recycle(piece)
			afterburn.remove_at(i)
		else:
			piece.fire.cool(maxf(.001,progress))
	for lane in 2:
		if last_guest[lane] and last_guest[lane].visible:
			Lantern.part(last_guest[lane],local_clock-snuffed_at[lane],reduced)
		if parting_mist[lane] and parting_mist[lane].visible:
			Peak.part(parting_mist[lane],local_clock-parting_at[lane],reduced)
	for i in range(accents.size()-1,-1,-1):
		var n=accents[i]
		if not n.play(local_clock,reduced):
			accents.remove_at(i)
			if spare.size()<POOL_LIMIT:spare.append(n)
			else:n.queue_free()
	var idx=0
	var mm=sparks.multimesh
	for i in range(dust.size()-1,-1,-1):
		var part=dust[i]
		var age=local_clock-part[0]
		if age>=part[3] or idx>=mm.instance_count:
			dust.remove_at(i)
			continue
		var f=age/part[3]
		var pos=part[1]+part[2]*age*(1.-f*.56)-Vector3.UP*age*age*3.0
		var rot=Basis(Quaternion(Vector3.UP,part[2].normalized()))
		var size=part[5]*(1.-f)
		var b=rot.scaled_local(Vector3(size,size*(5 if part[6]==2 else 2.1),size))
		mm.set_instance_transform(idx,Transform3D(b,pos))
		mm.set_instance_color(idx,part[4])
		idx+=1
	mm.visible_instance_count=idx
	for i in range(trails.size()-1,-1,-1):
		var a=trails[i]
		var u=(local_clock-a[1])/a[2]
		if u>=1:
			a[0].queue_free()
			trails.remove_at(i)
			continue
		a[0].scale=Vector3.ONE*a[3]*(.21+.79*(1.-pow(1.-u,3.)))
		O.bright(a[0],(1-u)**2*1.9,u*2.25)
