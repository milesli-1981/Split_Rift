extends Node3D
## Runtime choreography. All motions are solved in the model's rest frame (+Z
## is forward), and sampled on the same clock as the gameplay contact markers.
const R = preload("res://rift/game/roster.gd")
const Duel=preload("res://rift/game/duel.gd")
const Ornaments=preload("res://rift/presentation/ornament.gd")
const F = preload("res://rift/presentation/form.gd")
const Wind=preload("res://rift/presentation/wind.gd")
const PIGMENT=preload("res://rift/presentation/pigment.gdshader")
const SKIN = preload("res://rift/presentation/porcelain.gdshader")
const DRAPE = preload("res://rift/presentation/drapery.gd")
const SILK = preload("res://rift/presentation/gown.gdshader")
const SILK_IMAGE=preload("res://rift/models/bridal_silk.jpg")
const LOOM_IMAGE=preload("res://rift/models/bridal_stitch.png")
const GuideLights=preload("res://rift/presentation/soul_parasol.gd")
const PAPER_IMAGE=preload("res://rift/models/bridal_paper.jpg")
const GOWN = preload("res://rift/models/bride_drape.glb")
const Grip=preload("res://rift/presentation/parasol_grip.gd")
const ThreadShader=preload("res://rift/presentation/bridal_thread.gdshader")
var red_thread:MeshInstance3D
const Repose=preload("res://rift/presentation/repose.gd")
var repose=Repose.new()
const LivingParasol=preload("res://rift/presentation/living_parasol.gd")
var tow
var chest
var jewels
const Jewels=preload("res://rift/presentation/bridal_jewels.gd")
const SoulChest=preload("res://rift/presentation/soul_chest.gd")
var face:MeshInstance3D
var blink=.0
var grasp
var sleeves=[]
var defer_sleeves=false
var sleeve_arc=.0
var sleeve_recovery=.0
const MODELS = [
	preload("res://rift/models/jian_jue.glb"),preload("res://rift/models/bride.glb"),
	preload("res://rift/models/scribe.glb"),preload("res://rift/models/tamer.glb"),
	preload("res://rift/models/forge.glb"),preload("res://rift/models/qin_seated.glb")
]
const SwordSeal=preload("res://rift/presentation/sword_seal.gd")
var sign_hand:SwordSeal
const Jian=preload("res://rift/presentation/jian.gd")
const BLADE=Jian.MODEL
var deck:MeshInstance3D
const Slipstream=preload("res://rift/presentation/slipstream.gd")
var slipstream
var reduced=false
const PARASOL = preload("res://rift/models/parasol.glb")
const BRUSH = preload("res://rift/models/ink_brush.glb")
const Keeper=preload("res://rift/presentation/bell_keeper.gd")
var keeper:Keeper
const GOURD = preload("res://rift/models/gourd.glb")
const DIAL = preload("res://rift/models/dial.glb")
const QinPlayer=preload("res://rift/presentation/qin_player.gd")
var qin_player:QinPlayer
var hero:int
var rig:Skeleton3D
var pivot:Node3D
var body:Node3D
var prop:Node3D
var mount:Node3D
var pet:Node3D
var guide:GuideLights
var canopy:MeshInstance3D
const Forge=preload("res://rift/presentation/forge.gd")
var forge_next=0
var forge_rank=0
var satellites=[]
var cells=[]
var rest={}
var changes={}
var index={}
var slide=Vector2.ZERO
var carry=Vector2.ZERO
var charge=0.0
var release_load=.98
var show_scale=1.0
const ScriptInk=preload("res://rift/presentation/thunder_script.gd")
var inscription:ScriptInk
var brush_tip
var action_age=10.
var rite_age=10.
var sample_step=1.
var previous_reach={}
var canopy_spin=.0
# A single, measured cadence for closing a bout. The head leads the arm,
# then settles a few frames after it, independent of the breathing cycle.
var salute=0.
var salute_head=0.
var salute_wrist=0.
var cuff_turn=0.


func _init(id:int=0,soft:bool=true):
	hero=id
	pivot=F.anchor(self)
	body=gear(GOWN if id==R.BRIDE and soft else MODELS[id],Vector3.ZERO,1.0)
	rig=body.find_children("*","Skeleton3D",true,false)[0]
	for i in rig.get_bone_count():
		var key=rig.get_bone_name(i)
		index[key]=i
		rest[key]=rig.get_bone_global_rest(i)

	match hero:
		R.SWORD:
			sign_hand=SwordSeal.new(self)
			mount=gear(BLADE,Vector3(0,-0.036,.085),1.06)
			mount.scale.x*=1.44
			deck=mount.get_child(0)
			Jian.dress(deck)
			slipstream=Slipstream.new()
			mount.add_child(slipstream)
		R.BRIDE:
			grasp=Grip.new(rest)
			tow=LivingParasol.new()
			if soft:
				var line=PlaneMesh.new()
				line.size=Vector2.ONE
				line.subdivide_width=48
				var silk=ShaderMaterial.new()
				silk.shader=ThreadShader
				silk.render_priority=3
				red_thread=F.put(pivot,line,silk,Vector3.ZERO)
				red_thread.custom_aabb=AABB(Vector3(-2,-3,-2),Vector3(5,5,5))
				red_thread.hide()
			if soft:
				face=body.find_child("Costume0",true,false)
				var flat=body.find_child("Costume1",true,false)
				if flat:flat.hide()
				chest=SoulChest.new()
				pivot.add_child(chest)
				jewels=Jewels.new()
				pivot.add_child(jewels)
			if soft:sleeves=[DRAPE.new(self,true),DRAPE.new(self,false)]
			prop=gear(PARASOL,Vector3.ZERO,2.48)
			canopy=prop.find_children("*","MeshInstance3D",true,false)[0]
			guide=GuideLights.new(canopy)
			mount=Wind.new(id)
			pivot.add_child(mount)
		R.SEAL:
			prop=gear(BRUSH,Vector3.ZERO,1.)
			inscription=ScriptInk.new()
			pivot.add_child(inscription)
			brush_tip=F.piece(pivot,"bead",Vector3.ZERO,Vector3.ONE*.063,Color("ffe592"),1.38)
			mount=Wind.new(id)
			pivot.add_child(mount)
			for i in 3:
				var paper=F.anchor(pivot)
				Ornaments.paper(paper,Color("ffd15c"),true)
				satellites.append(paper)
		R.BEAST:
			mount=gear(GOURD,Vector3(0,.016,0),2.08)
			mount.rotation.y=PI*.5
			pet=F.fox(pivot)
			keeper=Keeper.new(self)
		R.FORGE:
			mount=gear(DIAL,Vector3(0,-.135,0),1.74)
			for shape in [Forge.CHISEL,Forge.CHISEL,Forge.HAMMER]:
				var bearer=F.anchor(pivot)
				Forge.bronze(bearer,shape)
				satellites.append(bearer)
		R.QIN:
			mount=Wind.new(id)
			pivot.add_child(mount)
			qin_player=QinPlayer.new(self)
			sleeves=[DRAPE.new(self,true,true),DRAPE.new(self,false,true)]
	# Accessory meshes must share the same shadows as the actor.
	for extra in ([prop,pet] if hero==R.BEAST else (satellites if hero==R.FORGE else [])):
		for obj in extra.find_children("*","MeshInstance3D",true,false):
			obj.layers=256
			obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	if hero in [R.SEAL,R.BRIDE]:
		mount.position.y=-.045
		mount.scale=Vector3.ONE*(1.14 if hero==R.SEAL else .95)
	pose(0)

func gear(scene:PackedScene,at:Vector3,s:float) -> Node3D:
	var n=scene.instantiate()
	pivot.add_child(n)
	n.position=at
	n.scale=Vector3.ONE*s
	for m in n.find_children("*","MeshInstance3D",true,false):
		var old=m.get_active_material(0)
		if hero==R.BEAST and m.name=="BeltBell":
			var mat=ShaderMaterial.new()
			mat.shader=Keeper.BRONZE
			mat.set_shader_parameter("accent",R.COLORS[hero])
			mat.set_shader_parameter("belt",true)
			mat.set_shader_parameter("charm",old.albedo_texture)
			m.material_override=mat
			cells.append(mat)
		elif m.name in ["Grip","GuideHand"]:
			var mat=ShaderMaterial.new()
			mat.shader=PIGMENT
			mat.set_shader_parameter("accent",R.COLORS[hero])
			m.material_override=mat
			cells.append(mat)
		elif old is StandardMaterial3D and old.albedo_texture:
			var mat=ShaderMaterial.new()
			mat.shader=SILK if scene==GOWN and m.name=="Costume0" else (GuideLights.PAPER if scene==PARASOL else SKIN)
			var dye=SILK_IMAGE if scene==GOWN else (PAPER_IMAGE if scene==PARASOL else old.albedo_texture)
			mat.set_shader_parameter("cloth",dye)
			if mat.shader==SILK:mat.set_shader_parameter("stitchwork",LOOM_IMAGE)
			mat.set_shader_parameter("accent",R.COLORS[hero])
			mat.set_shader_parameter("lightness",.94 if hero in [0,1] else .99)
			if scene==GOWN or scene==MODELS[hero]:
				var foot_light=[Vector3(.008,.163,.162),Vector3(.55,.031,.017),Vector3(.28,.132,.033),Vector3(.19,.079,.024),Vector3(.021,.131,.241),Vector3(.021,.192,.162)]
				mat.set_shader_parameter("uplight",foot_light[hero])
			m.material_override=mat
			cells.append(mat)
		m.layers=256
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		m.extra_cull_margin=2.5
	return n

func rotate_bone(b:String, q:Basis,follow_parent=false):
	if not index.has(b):
		assert(b=="Spine1" and hero==R.QIN,"Missing bone "+b)
		return
	# Combat can cancel a pose on any physics tick. Limit only the angular
	# displacement of the interrupted upper body. Legs are always solved
	# directly against the sword deck. The motion viewer samples absolutely.
	if not follow_parent and sample_step<.19 and changes.has(b):
		var keep_feet=hero==R.SWORD and b.begins_with("bone_") and int(b.substr(5))>=32
		if not keep_feet:
			var before:Basis=changes[b]
			var speed=16.4 if (b in ["bone_9","bone_22","LeftHand","RightHand"] or b.contains("Hand")) else 18.85
			var turn=before.get_rotation_quaternion().angle_to(q.get_rotation_quaternion())
			if sample_step<=.0:q=before
			elif turn>speed*sample_step and turn>.0001:
				# Interpolate unit rotations. Tiny accumulated scale errors can
				# otherwise invalidate the basis when a frozen pose is redrawn.
				q=Basis(before.get_rotation_quaternion().slerp(q.get_rotation_quaternion(),speed*sample_step/turn))
	var i:int=index[b]
	var pi_=rig.get_bone_parent(i)
	var parent_q=Basis.IDENTITY
	if pi_>=0:
		var k=rig.get_bone_name(pi_)
		parent_q=rest[k].basis
		while pi_>=0:
			k=rig.get_bone_name(pi_)
			if changes.has(k):
				parent_q=changes[k]*parent_q
				break
			pi_=rig.get_bone_parent(pi_)
	var local:Basis=parent_q.inverse()*q*rest[b].basis
	rig.set_bone_pose_rotation(i,local.orthonormalized().get_rotation_quaternion())
	changes[b]=q

func aim(b:String, end:String, direction:Vector3, twist=0.0):
	var from:Vector3=rest[end].origin-rest[b].origin
	var to=direction.normalized()
	var rot=Basis(Quaternion(from.normalized(),to))
	if absf(twist)>.001:rot=Basis(to,twist)*rot
	rotate_bone(b,rot)

func shift(b:String,offset:Vector3):
	var goal:Vector3=rest[b].origin+offset
	if sample_step<.19:goal=rig.get_bone_pose_position(index[b]).move_toward(goal,2.21*sample_step)
	rig.set_bone_pose_position(index[b],goal)

func place(b:String) -> Vector3:
	return rig.get_bone_global_pose(index[b]).origin+body.position

func arm(left:bool,upper:Vector3,lower:Vector3,wrist:Vector3,twist=0.0):
	var side="Left" if left else "Right"
	var base=7 if left else 20
	var a=side+"Arm"
	var f=side+"ForeArm"
	var hand=side+"Hand"
	if hero==R.SWORD:
		a="bone_"+str(base)
		f="bone_"+str(base+1)
		hand="bone_"+str(base+2)
	aim(a,f,upper,twist*.46)
	aim(f,hand,lower,twist)
	var normal=Vector3.RIGHT if left else Vector3.LEFT
	var w=wrist.normalized()
	rotate_bone(hand,Basis(w,twist)*Basis(Quaternion(normal,w)))

# World-space wrist constraint with a separate elbow pole. Keeping the pole
# on the outside prevents an elbow from flipping when a palm crosses the body.
func reach(left:bool,target:Vector3,pole:Vector3,palm:Vector3,back:Vector3,twist=.0,orientation=null):
	var side="Left" if left else "Right"
	var upper=side+"Arm"
	var fore=side+"ForeArm"
	var hand=side+"Hand"
	if hero==R.SWORD:
		upper="bone_7" if left else "bone_20"
		fore="bone_8" if left else "bone_21"
		hand="bone_9" if left else "bone_22"
	if sample_step<.19 and previous_reach.has(left):
		target=previous_reach[left].move_toward(target,(4.63 if hero==R.BRIDE else 6.16)*sample_step)
	previous_reach[left]=target
	var origin=place(upper)
	var u=rest[upper].origin.distance_to(rest[fore].origin)
	var v=rest[fore].origin.distance_to(rest[hand].origin)
	var ray=origin.direction_to(target)
	var d=clampf(origin.distance_to(target),absf(u-v)+.0001,u+v-.0001)
	if hero==R.BRIDE or hero==R.SEAL:
		# Ease into the end of the reach. A hard clamp locks the elbow
		# straight, then snaps the wrist round as the sleeve comes back.
		var span=(u+v)*(.10 if left else .058)
		var soft=u+v-.001-span
		if d>soft:d=soft+span*(1.-exp(-(origin.distance_to(target)-soft)/span))
	var along=(u*u-v*v+d*d)/(2.*d)
	var ortho=pole.slide(ray).normalized()
	var elbow=origin+ray*along+ortho*sqrt(maxf(0,u*u-along*along))
	aim(upper,fore,elbow-origin,twist*.46)
	var frame:Basis=_wrist(left,palm,back) if orientation==null else orientation
	if hero==R.BRIDE or (hero==R.SWORD and not left and repose.amount>.0 and repose.open>.0):
		var axis=frame*(Vector3.RIGHT if left else Vector3.LEFT)
		var forward=elbow.direction_to(origin+ray*d)
		var flexed=repose.flex(frame,axis,forward,hero==R.BRIDE,not left)
		# Fade out the bend before the sword hand touches the other palm.
		# Otherwise the last fractional sample of the idle snaps to rest.
		frame=frame.slerp(flexed,smoothstep(.0,.13,repose.open)) if hero==R.SWORD else flexed
	# Transport the wrist's roll down the forearm. Taking the shortest
	# swing from the T pose independently can collapse the inside of a
	# turning cuff, especially as a hand crosses the centre of the chest.
	var dir=origin+ray*d-elbow
	if hero in [R.SWORD,R.SEAL] or (hero==R.BRIDE and left):
		var offset:Vector3=rest[hand].origin-rest[fore].origin
		var aligned=Basis(Quaternion((frame*offset).normalized(),dir.normalized()))*frame
		if hero==R.SWORD and left:
			# Share the twist between cuff and wrist, leaving the elbow bent
			# in a single plane. The position of the resting fist is fixed.
			var hinge=Basis(Quaternion((changes[upper]*offset).normalized(),dir.normalized()))*changes[upper]
			aligned=hinge.slerp(aligned,.443)
		rotate_bone(fore,aligned)
	else:aim(fore,hand,dir,twist)
	rotate_bone(hand,frame)

# Build frames at the key poses, then slerp the whole frame. Interpolating
# palm and back directions separately can make the two vectors collinear.
func _wrist(left:bool,palm:Vector3,back:Vector3)->Basis:
	var axis=palm.normalized()*(1.0 if left else -1.0)
	var z_axis=axis.cross(back)
	if z_axis.length_squared()<.0001:z_axis=axis.cross(Vector3.UP)
	z_axis=z_axis.normalized()
	return Basis(axis,z_axis.cross(axis),z_axis)

func fingers(id:int,last:int,curl:float):
	for i in range(id,last+1):
		var key="bone_"+str(i)
		var parent=rig.get_bone_name(rig.get_bone_parent(index[key]))
		var angle=curl*(.52 if i==id else 1.)
		rotate_bone(key,changes[parent]*Basis(Vector3.BACK,angle))

func step_leg(id:int,ankle:Vector3,offset:Vector3):
	var u="bone_"+str(id)
	var m="bone_"+str(id+1)
	var f="bone_"+str(id+2)
	var h:Vector3=rest[u].origin+offset
	var length1:float=h.distance_to(rest[m].origin+offset)
	var length2:float=rest[m].origin.distance_to(rest[f].origin)
	var dist=minf(length1+length2-.00001,h.distance_to(ankle))
	var along=(length1**2-length2**2+dist**2)/(2*dist)
	var perp=sqrt(maxf(.0,length1**2-along**2))
	var ray=h.direction_to(ankle)
	var bow=Vector3(.18 if id==32 else -.19,0,1).slide(ray).normalized()
	var knee=h+ray*along+bow*perp
	aim(u,m,knee-h)
	aim(m,f,ankle-knee)
	rotate_bone(f,Basis(Vector3.UP,-.19 if id==32 else .13))

# Shared by all six riders. Lobby, pose inspector and close-up keep zero.
var glide=Vector3.ZERO

# Keep gathering through the second and third beats instead of reaching
# the closed pose before the first tier. Cast still owns release timing.
static func focus_for(p)->float:
	# The last brush hook settles on the first chime.
	if p.hero==R.SEAL:return minf(1.,p.meter()*1.086)
	if p.hero!=R.BRIDE:return minf(1.,p.meter()*1.35)
	return _draw(p.meter())

static func _draw(m:float)->float:
	return .53*smoothstep(.0,1.,m)+.27*smoothstep(1.,2.,m)+.20*smoothstep(2.,3.,m)

# Match the palm to the live projectile, even when a hit reset cast_age.
# Rehearsal holds the beat longer. In play the hand must be free before
# the next legal first-tier cast. The stationary ward keeps its own clock.
func duel_pose(t:float,p,pieces:Array,delta:float,tick:int=-1,loop_idle=false):
	var age=p.cast_age
	if hero==R.QIN:
		# The studio's three-stroke exercise is separate from combat.
		# Rest on the strings until a real ordinary attack moves the hand.
		qin_player.accompany(p,pieces,tick)
		age=10.
	if hero==R.FORGE:
		forge_next=p.forge_beat
		forge_rank=p.tier if p.charging else p.cast_level
	if hero==R.BRIDE:
		show_scale=1.
		var ready=p.tier if p.charging else 0
		var flash=1.-smoothstep(.0,.34,(tick-p.tier_tick)*Duel.STEP) if ready else .0
		var glow=Vector3(ready/3.,float(ready>0 and ready==p.limit()),flash*(.4 if reduced else 1.))
		if face:face.material_override.set_shader_parameter("held_souls",glow)
		canopy.material_override.set_shader_parameter("held_souls",glow)
		# Continue from the tier actually held instead of briefly snapping
		# a first-tier throw to the fully closed third-tier pose.
		release_load=_draw(p.cast_level) if p.cast_level>0 else .98
		var delay:float=R.RELEASE[hero]
		if age>=delay:
			if p.parasol_pose<3.74:age=delay+p.parasol_pose
			for q in pieces:
				if q.kind!=Duel.FAN or q.side!=p.side or q.dead or q.age<.0 or q.fan_back():continue
				age=delay+q.parasol_time()
				show_scale=.0
				break
			var flight=age-delay
			age+=(Grip.STUDIO_CATCH-Grip.CATCH)*smoothstep(.52,Grip.CATCH,flight)
		tow.combat=true
		if chest:
			chest.limit_at=p.pos.x
			chest.rail_y=p.pos.y
			chest.rite_start=p.blast_origin
	# Keep the canopy inside its lane. The other gestures use the full rig,
	# including fingertip contact with the beard, brush and bell.
	repose.sample(hero,p.idle_frame()*Duel.STEP,p.idle_mix()*(.74 if hero==R.BRIDE else 1.),loop_idle)
	pose(t,Vector2(-p.move.x,p.move.y),focus_for(p),age,p.hurt,p.recoil,p.blast_age,delta)

func pose(t:float, travel=Vector2.ZERO, focus=0.0, age=10.0, pain=0.0, shot=0.0, bomb_age=10.0, delta=1.0, victory=-1., simulate_cloth=true):
	sample_step=delta
	salute=smoothstep(.18,.88,victory)*(1.-smoothstep(1.48,2.58,victory))
	salute_head=smoothstep(.05,.69,victory)*(1.-smoothstep(1.37,2.73,victory))
	salute_wrist=smoothstep(.54,1.19,victory)*(1.-smoothstep(1.74,2.23,victory))
	cuff_turn=smoothstep(.18,.54,victory)*(1.-smoothstep(2.23,2.58,victory))
	slide=slide.lerp(travel,1.0-exp(-delta*11.0))
	carry=carry.lerp(slide,1.0-exp(-delta*5.3))
	charge=lerpf(charge,clampf(focus,0,1),1.0-exp(-delta*12))
	action_age=age
	var breathe=sin(t*repose.rate(2.45))
	var wind=sin(t*repose.rate(3.3)+.5)
	var delay:float=R.RELEASE[hero]
	# The lifted umbrella moves first. The long sleeve follows over eight
	# ticks, including when the motion viewer seeks to a single frame.
	var extension=.135 if hero==R.BRIDE else delay
	var arc=smoothstep(.0,extension,age)*(1.-smoothstep(extension+.04,extension+.46,age))
	var coil=maxf(charge,(1.0-smoothstep(.0,delay,age))*release_load)
	var recover=sin(clampf((age-delay)/.55,0,1)*PI)
	if hero==R.BRIDE:
		# A cancelled throw stops dealing damage immediately. Let the hands
		# and shoulders lose the remaining momentum over several ticks.
		if delta<.19:
			arc=move_toward(sleeve_arc,arc,delta*9.3)
			recover=move_toward(sleeve_recovery,recover,delta*7.4)
		sleeve_arc=arc
		sleeve_recovery=recover
	rite_age=bomb_age
	var bomb=smoothstep(.0,.318,bomb_age)*(1.-smoothstep(.854,1.49,bomb_age))
	if hero==R.SWORD:bomb=smoothstep(.0,.229,bomb_age)*(1.-smoothstep(1.255,1.618,bomb_age))
	if hero==R.BRIDE:
		bomb=smoothstep(.0,.371,bomb_age)*(1.-smoothstep(.88,1.53,bomb_age))
	var recoil=sin(PI*clampf(shot/.13,0,1))
	var hurt=sin(PI*clampf(pain/.58,0,1))
	var lean=[.225,.116,.155,.164,.164,.147][hero]
	var bank=(slide.x+.67*(slide.x-carry.x))*lean+wind*.012
	pivot.position.y=.037*breathe+.065*coil+[.056,.14,.092,.122,.064,.051][hero]*bomb-.067*hurt-.032*absf(slide.x-carry.x)
	var pitch=arc*.071+hurt*.135
	if glide.z<.001:pitch-=slide.y*.105+.097*(slide.y-carry.y)
	var heading=slide.x*(.41 if hero==R.SWORD else .276)+.06*sin(t*repose.rate(1.13))
	if hero==R.BRIDE:
		heading+=.15*(carry.x-slide.x)+.12*coil-.13*arc
		# Let the dress coast without adding a second tilt to the camera.
		pivot.position.y-=.037*breathe*repose.stillness+.09*bomb
		bank*=.68
		heading-=.06*sin(t*repose.rate(1.13))*repose.stillness
	if bomb>.0:
		match hero:
			R.SWORD:heading+=.105*bomb
			R.SEAL:heading+=.172*bomb
			R.BEAST:bank+=.14*bomb
			R.FORGE:pitch-=.112*bomb
			R.QIN:heading-=.21*bomb
	var air=(1.-bomb)*(.45 if reduced else 1.)
	bank-=glide.x*.75*air
	heading-=glide.x*.81*air
	pitch-=(glide.y*.186+.035*glide.z)*air
	pivot.rotation=Vector3(pitch,heading,-bank)+repose.ride
	if hero==R.SWORD:
		_sword(t,coil,arc,recover,hurt,recoil,bomb)
		var wind_speed=clampf(.16+.69*slide.length()+.35*arc+.21*coil+.34*glide.z,.0,1.)
		deck.set_instance_shader_parameter("polish",Vector4(t,wind_speed,carry.x,.0))
		slipstream.flow(t,wind_speed,carry.x,slide.x-carry.x,.86+.14*coil,reduced)
	elif hero==R.BRIDE and not defer_sleeves and not sleeves.is_empty():
		tow.perform(self,t,arc,coil,recover,recoil,hurt,victory)
	elif hero==R.QIN:
		qin_player.play(self,t,coil,arc,hurt,shot,bomb)
	else:
		_other(t,coil,arc,recover,hurt,recoil,bomb)
	# Both the full parasol performance and the simplified pose ride the same
	# moving bank. Keep its clock outside _other so cloth never freezes it.
	if hero in [R.SEAL,R.BRIDE]:
		var stream=Vector2(-.62*glide.x,-.31*glide.z+.14*glide.y)
		mount.flow(t,coil,arc,(slide+stream).limit_length(),(carry+stream*.79).limit_length(),reduced)
		mount.rotation.y=.16*sin(t*repose.rate(3.1))
		mount.position.y=-.049+.025*sin(repose.rate(2.45)*t-.62)
	if guide:guide.carried(self,t)
	if simulate_cloth and not defer_sleeves and not sleeves.is_empty():relax_sleeves(t)
	for mat in cells:
		mat.set_shader_parameter("power",.016+coil*.37+arc*.64+bomb*.6)
		mat.set_shader_parameter("impact",clampf((pain-.39)*6,0,1))

func relax_sleeves(t:float):
	for sleeve in sleeves:sleeve.pose(self,t)

# The seam below the belt is weighted almost entirely to the pelvis.
# Track the next row's 11% spine influence as he leans or turns. Preserve
# the cut of the robe by anchoring to the skinned surface in rig space.
func _belt_frame(base:Vector3)->Transform3D:
	var lo=Vector3(-.0004,1.2003,-.1044)
	var hi=Vector3(.0021,1.2388,-.0869)
	var key="bone_1"
	var seam=base+lo-rest["bone_0"].origin
	var shift=place(key)+changes[key]*(hi-rest[key].origin)-(base+hi-rest["bone_0"].origin)
	var tilt=Basis(Quaternion((hi-lo).normalized(),(hi-lo+shift*.11).normalized()))
	return Transform3D(tilt,seam)

func _sword(t:float,c:float,a:float,r:float,h:float,s:float,b:float):
	var breath=sin(t*repose.rate(2.21))
	var drift=cos(repose.rate(1.41)*t)
	# Hold the heels fixed. Shift the pelvis towards the trailing foot, letting
	# the knees absorb a change of course before the long upper body settles.
	var dip=.053+.008*breath+.084*c+.035*r+.060*h+.032*absf(slide.x)
	# On the recovery the knees take the load while the sword itself
	# keeps its line. Both hands continue to use the moving belt frame.
	var riding=(1.-maxf(c,maxf(a,b)))*(.54 if reduced else 1.)
	var settle=smoothstep(.52,1.,glide.z)*riding
	var climb=glide.y*riding
	dip+=.041*settle+.023*maxf(climb,.0)
	var hip=Vector3(-.009+slide.x*.022-.047*glide.x*riding,-dip,-.092-.058*c+.117*a+.021*drift-.018*settle)
	shift("bone_0",hip+repose.hip)
	hip=rig.get_bone_pose_position(index["bone_0"])-rest["bone_0"].origin
	var stumble=repose.tumble
	var kick=smoothstep(.613,.767,stumble)
	var rock=repose.balance_sway
	var front=maxf(.0,rock)
	var rear=maxf(.0,-rock)
	step_leg(32,Vector3(.017,.097+.325*front+.212*kick,.158+.11*front+.16*kick),hip)
	step_leg(36,Vector3(-.023,.098+.297*rear+.074*kick,-.197-.095*rear-.17*kick),hip)
	var turn=.32+.55*c-.72*a+.10*slide.x+.047*drift-.27*salute+.042*s
	var flick=smoothstep(.65,.852,rite_age)
	var windup=smoothstep(.121,.365,rite_age)
	turn+=b*(.042*windup-.507*flick)
	# The old man's knees stay bent, only his chin lifts. His younger
	# shadow straightens behind him and finishes the stroke he suggests.
	var bend=.375+.029*breath+.23*c-.15*a+.12*r-.30*h+.017*b+.112*salute-.029*s
	turn+=repose.trunk.y-.29*glide.x*riding
	bend+=repose.trunk.x+.043*settle+.07*climb
	for i in 3:
		var f=(i+1)/3.0
		rotate_bone("bone_"+str(i+1),Basis.from_euler(Vector3(bend*f,turn*f,(-.064-.13*slide.x+.087*c-.11*a+repose.trunk.z)*f)))
	rotate_bone("bone_4",Basis.from_euler(Vector3(.57+.033*breath+.10*c-.30*a-.31*h-.137*b,turn*.46-.112*b,.098)+repose.gaze*.43+repose.trunk*.28))
	rotate_bone("bone_5",Basis.from_euler(Vector3(.019+.047*sin(t*repose.rate(1.18))+.18*c-.16*a+.078*r-.012*s+.105*salute_head,-turn*.34-.17*slide.x-.067*drift-.41*salute_head,.05+.04*sin(t*repose.rate(1.62))-.128*salute_head)+repose.gaze))
	# Catch the opposite wrist low behind the belt. Only the casting arm comes
	# free, making a long low sweep to the side before lifting into the attack.
	var base=place("bone_0")
	var belt=_belt_frame(base)
	var open=clampf(c+a+r*.56+b+h*.47+salute,0,1)
	open=maxf(open,repose.open)
	# The back of the resting fist touches the seam below the sash.
	# Place the wrist from that palm, not from the turning shoulder.
	var palm=belt.basis*_wrist(true,Vector3(-.91,-.362,-.196),Vector3(-.148,-.389,.921))
	var l=belt*Vector3(.083,.043,.01827)
	var balance=smoothstep(.0,.138,stumble)
	l=l.lerp(base+Vector3(.54,.32+.44*rock+.72*kick,-.53+.12*kick),balance)
	palm=palm.slerp(_wrist(true,Vector3(.53,-.35,-.73),Vector3.UP),balance)
	reach(true,l,Vector3(.63,-.724,-.579),Vector3.ZERO,Vector3.ZERO,.25,palm)
	var behind=belt*Vector3(-.093,.022,-.0912)
	var swing=base+Vector3(-.53,-.047,-.056)
	var gathered=base+Vector3(-.339,.23,.404)
	var high=base+Vector3(-.29,.44,.647)
	var home=belt.basis*_wrist(false,Vector3(1.,-.205,-.229),Vector3(-.11,.409,-.902))
	var low=_wrist(false,Vector3(-.25,-.91,.35),Vector3(-.58,.85,.11))
	var raised=_wrist(false,Vector3(.43,.31,.85),Vector3(-.58,.85,.11))
	var send=_wrist(false,Vector3(.115,.08,1.),Vector3(-.58,.85,.11))
	var poised=_wrist(false,Vector3(.016,1.,.102),Vector3(-.93,.0,-.379))
	var sweep=smoothstep(.0,.62,c)
	var gather=smoothstep(.465,1.,c)
	var arm_target=behind.lerp(swing,sweep).lerp(gathered,gather)
	var orientation=home.slerp(low,sweep).slerp(raised,gather)
	if action_age<R.RELEASE[R.SWORD]+.636:
		# The wrist holds its prepared pose through the trigger. Follow
		# through outside the waist as the aim relaxes, never through it.
		var after=action_age-R.RELEASE[R.SWORD]
		var strike=smoothstep(.0,R.RELEASE[R.SWORD],action_age)
		var arc=smoothstep(.038,.359,after)
		var back=smoothstep(.30,.636,after)
		var release=gathered.lerp(high,strike).lerp(swing,arc)
		release.x-=.185*sin(PI*arc)
		arm_target=release.lerp(arm_target,back)
		orientation=raised.slerp(send,strike).slerp(low,arc).slerp(orientation,back)
	if b>.0:
		# Draw the hand up past the belt, hold two fingers upright at the
		# chest, then send the sword straight forward with the fingertips.
		var drop=smoothstep(.975,1.368,rite_age)
		var ready=base+Vector3(-.127,.26,.431)
		var point=base+Vector3(-.226,.278,.691)
		var path=swing.lerp(ready,windup).lerp(point,flick)
		path.x-=.164*sin(windup*PI)
		path.y+=.059*sin(flick*PI)
		var leave=path.lerp(swing,drop)
		leave.x-=.164*sin(drop*PI)
		arm_target=arm_target.lerp(leave,b)
		var straight=_wrist(false,Vector3(-.067,.122,1.),Vector3(-.852,.471,.0))
		var roll=low.slerp(poised,windup).slerp(straight,smoothstep(.664,.859,rite_age))
		# Enter the low pose first. Composing its local roll avoids
		# choosing opposite quaternion arcs when crossing 180 degrees.
		var rolled=low.inverse()*roll.slerp(low,drop)
		orientation=orientation.slerp(low,b)*Basis.IDENTITY.slerp(rolled,b)
	# Dust off his cuff with one wrist, the other one still behind his belt.
	if salute>0. or salute_wrist>0.:
		arm_target=arm_target.lerp(base+Vector3(-.516,.026,-.14),salute)
		arm_target=arm_target.lerp(base+Vector3(-.421,.258,.355),salute_wrist)
		var salute_pose=_wrist(false,Vector3(-.64,.17,.68),Vector3(-.23,.90,-.14))
		orientation=low.slerp(salute_pose,salute_wrist) if salute_wrist>.0 else home.slerp(low,cuff_turn)
	if repose.amount>0.:
		if repose.open>0.:
			var hand=repose.stroke(self,base,arm_target,orientation,low)
			arm_target=hand[0]
			orientation=hand[1]
		repose.petal(self)
	if repose.coda<.0:
		var tired=-repose.coda
		var knee=place("bone_37")
		var reach_out=base+Vector3(-.48,-.083,.083)
		var rest_hand=knee+Vector3(-.062,.118,.071)
		arm_target=arm_target.lerp(reach_out,tired).lerp(rest_hand,smoothstep(.62,1.64,repose.final_time))
		orientation=orientation.slerp(low,tired)
		# Arms windmill in opposition as his weight changes feet.
		arm_target=arm_target.lerp(base+Vector3(-.5,.32-.48*rock-.41*kick,.57+.09*kick),balance)
		orientation=orientation.slerp(_wrist(false,Vector3(-.47,.37-rock,.78),Vector3.UP),balance)
		open=maxf(open,tired)
	# Unhook before swinging round the belt. Ordinary automatic shots
	# do not loosen the resting hands.
	arm_target+=Vector3(-.195,-.048,-.054)*h
	var gap=arm_target.distance_to(behind)
	var uncover=smoothstep(.0,.248,gap)
	arm_target.z-=.083*sin(PI*pow(clampf(gap/.433,.0,1.),.712))
	orientation=home.slerp(orientation,smoothstep(.004,.090,gap))
	var arm_pole=Vector3(-.68,-.52,-.82).lerp(Vector3(-.84,-.88,.02),open)
	arm_pole=arm_pole.lerp(Vector3(-.21,-1.,-.214),b*windup*(1.-flick))
	reach(false,arm_target,arm_pole,Vector3.ZERO,Vector3.ZERO,-.21-.14*a,orientation)
	# Close the left hand as soon as the right hand leaves the sash.
	sign_hand.fist(self,uncover*(1.-balance))
	var thumb=lerpf(.042,.21,uncover)+.114*repose.accent-.18*repose.echo
	var pair=lerpf(.184,.33-.20*open,uncover)+.273*repose.accent-.146*repose.echo
	var closed=lerpf(.273,.42-.21*open,uncover)+.326*repose.lift-.225*repose.echo
	# Preserve the original grip markers for the beard and plum idle.
	fingers(23,25,thumb)
	fingers(26,28,pair)
	fingers(29,31,closed)
	var sign_time=.58*repose.accent if repose.coda<.0 else rite_age
	sign_hand.pose(self,sign_time,thumb,pair,closed,uncover)

func _other(t:float,c:float,a:float,r:float,h:float,s:float,b:float):
	var breath=sin(t*repose.rate(2.45))
	var wind=sin(t*repose.rate(3.1))
	var sway=cos(t*repose.rate(1.32))
	var bend=.045+.022*breath+.10*c-.15*h+.06*a
	var turn=.10*sway+.2*c-.25*a
	var open_seal=smoothstep(.522,.742,rite_age)
	var ringing=sin(rite_age*17.3-.26)*b
	var hammer=smoothstep(.366,.61,rite_age)
	if b>.0:
		match hero:
			R.SEAL:
				turn+=b*(.312-.66*open_seal)
				bend+=b*(.135-.274*open_seal)
			R.BEAST:turn-=b*.328+.08*ringing
			R.FORGE:bend+=b*(.18-.323*hammer)
	if hero==R.FORGE:
		# Counter-rotate the trunk against each reaching hand. The right
		# shoulder loads once, then falls forward on the heavy stroke.
		var heavy=s if forge_next==0 else .0
		turn+=.21*s*(1. if forge_next==1 else -1.)+.32*b*(hammer-.5)
		bend+=.17*heavy+.061*s-.079*float(forge_next==2)
	var look=pow(maxf(.0,sin(t*.56-.83)),6.)*(1.-c)*(1.-a)*(1.-slide.length())
	look*=1.-repose.amount
	var lean=-slide.x*.09
	if hero==R.FORGE:lean+=.068*(s-.73*c)
	if hero==R.BRIDE:
		repose.follow_parasol(action_age-R.RELEASE[R.BRIDE],c,a,r,h,b,salute,slide,carry,rite_age)
		var quiet=1.-repose.stillness
		wind*=quiet
		sway*=quiet
		var lift_hem=sin(t*repose.rate(2.45)-.7)*quiet
		turn=-.18-.67*c+.71*a+.096*sway+.22*look+.46*salute-.014*s
		bend=-.04+.038*wind+.19*a-.21*h+.12*salute
		lean+=.05*sway+.146*c-.152*a+repose.counter.z
		turn+=repose.counter.y
		bend+=repose.counter.x
		body.position=Vector3(0.,.045+.055*lift_hem+.09*c-.092*repose.courtesy,0.)+repose.hip
		rotate_bone("Coffin_Pivot",Basis.from_euler(Vector3(.18+.11*wind+.2*a,0,.13*sway+.12*slide.x)))
	elif hero==R.BEAST:
		body.position.y=.34
		turn+=.18
	bend+=repose.trunk.x
	turn+=repose.trunk.y
	lean+=repose.trunk.z
	for k in ["Spine","Spine1","Spine2"]:
		var part:float={"Spine":.36,"Spine1":.7,"Spine2":1.0}[k]
		rotate_bone(k,Basis.from_euler(Vector3(bend,turn,lean)*part))
	var head_tilt = .084+.078*look if hero==R.BRIDE else .0
	var glance=.376*look-.52*salute_head if hero==R.BRIDE else .0
	head_tilt+=.191*salute_head
	var look_at=(Vector3(head_tilt+.057*wind+.12*c-.16*a-.25*h,+.16*slide.x+.11*sway-.18*c+glance,.064*sway)+repose.gaze)
	if hero==R.BRIDE:
		look_at+=repose.tilt
		# Counter-rotate the neck, so the eyes can lead and the veil
		# catches up after the torso. Keep the launch frame unchanged.
		var trace=maxf(repose.amount,minf(1.,repose.tilt.length()*2.))
		var neck=Vector3(bend,turn,lean).lerp(look_at,.43*trace)
		rotate_bone("Neck",Basis.from_euler(neck))
	rotate_bone("Head",Basis.from_euler(look_at))
	match hero:
		R.BRIDE:
			_bride(t,c,a,r,h,s,b)
		R.SEAL:
			var script_=smoothstep(.01,.554,rite_age)*(1.-smoothstep(.992,1.264,rite_age))
			_inscribe(t,maxf(c,script_),maxf(a,open_seal*b),s)
			for i in 3:
				var theta=t*(repose.rate(1.64)+c)+i*TAU/3+.33*repose.echo+TAU*smoothstep(.02,1.41,rite_age)
				var paper=satellites[i]
				paper.position=Vector3(cos(theta)*1.0,1.2+sin(theta*2)*.19+c*.30,sin(theta)*.86)
				paper.rotation=Vector3(.19*sin(theta),-theta+.6,.16*wind)
				if repose.coda<.0:
					var age=repose.final_time
					var falling=smoothstep(.18+.23*i,1.46+.28*i,age)
					var rest_at=Vector3((i-1)*.83,.14+.064*i,.66-.12*i)
					rest_at.y+=.052*sin(1.42*t+2*i)
					paper.position=paper.position.lerp(rest_at,falling)
					paper.rotation=paper.rotation.lerp(Vector3(1.286+.26*wind,-.61+.407*i,.136),falling)
				elif repose.coda>.0:
					paper.position.y+=repose.coda*(.34+.137*cos(theta))
					paper.rotation.z+=.23*repose.coda
				paper.get_child(0).set_instance_shader_parameter("breeze",Vector3(t,i*2.163,c))
		R.BEAST:
			keeper.play(self,t,c,a,b,ringing,wind,sway,breath)
			arm(false,Vector3(-.67,-.83,-.22),Vector3(-.13,-.1,.96),Vector3(0,.01,1),-.28)
			for side in ["Left","Right"]:
				var sign_=1 if side=="Left" else -1
				aim(side+"UpLeg",side+"Leg",Vector3(sign_*.5,-.35,.90))
				aim(side+"Leg",side+"Foot",Vector3(sign_*.21,-.95,.12+.16*wind))
				rotate_bone(side+"Foot",Basis(Vector3.RIGHT,-.12))
		R.FORGE:_smith(t,c,a,s,b,hammer,sway)

func _smith(t:float,c:float,a:float,s:float,b:float,down:float,sway:float):
	mount.basis=Basis(Vector3.UP,t*repose.rate(.39))*Basis(Vector3.RIGHT,-.53)
	mount.scale=Vector3.ONE*1.74
	var primed=forge_next==2
	var heavy=s if forge_next==0 else .0
	var load=maxf(float(primed)*(1.-s),c)
	var finish=absf(repose.coda)
	var spent=maxf(.0,-repose.coda)
	load=maxf(load,finish)
	var drive=maxf(a,maxf(heavy,b*down))
	var lift=maxf(b*(1.-down),load*(1.-b))*(1.-drive)*(1.-spent)
	for i in 2:
		var d=i*2-1
		var last=forge_next==(i+1)
		var jab=(s if last else .0)*(1.-b)
		var push=maxf(jab,drive*(1. if i==0 else .48))
		var reach_up=lift*(1. if i==0 else .41)
		var quiet=repose.accent if i==1 else repose.echo
		var wind=.065*sin(t*repose.rate(3.7)+i*PI)
		var upper=Vector3(d*(.79+.14*quiet),-.52+.98*reach_up+wind,.18+.14*c)
		var lower=Vector3(d*(.09-.29*lift),.17+.97*reach_up+.82*quiet,.92-.72*reach_up)
		upper=upper.lerp(Vector3(d*.39,-.071,.94),push)
		lower=lower.lerp(Vector3(-d*.18,-.46*drive,1.),push)
		if spent>.0:
			upper=upper.lerp(Vector3(.51*d,-.978,.09),spent)
			lower=lower.lerp(Vector3(d*.156,-.642,.861),spent)
			if i==0:
				upper=upper.lerp(Vector3(-.791,.368,.37),repose.echo)
				lower=lower.lerp(Vector3(-.065,.917,.44),repose.echo)
		arm(i==1,upper,lower,Vector3(d*.08,.37*reach_up-.46*drive,1.),d*(.24+.39*reach_up-.53*push))
		# The chisels ride just outside the palms. They dip on their own
		# release, then stay lit until the pair has loaded the hammer.
		var chisel=satellites[i]
		var lit=float(forge_next>i)
		var wrist=place("LeftHand" if i==1 else "RightHand")
		chisel.position=wrist+Vector3(d*(.291-.14*jab),.127+wind+.21*quiet,.22+.181*jab)
		chisel.rotation=Vector3(.85+.58*jab+.27*a-.41*reach_up,.21*d+sway*.16,-.31*d-.23*quiet)
		# The hammer replaces the glowing chisel over the right hand.
		var replace=load if i==0 else .0
		chisel.scale=Vector3.ONE*(.69+.14*lit+.16*c)*(1.-.82*jab)*(1.-.92*b)*(1.-.99*replace)
		chisel.visible=replace<.86
		Forge.heat(chisel.get_child(0),t,.048+.56*lit+.22*c)
	var mallet=satellites[2]
	var size=maxf(smoothstep(.03,.76,load),b)*(1.-drive*.86)
	mallet.visible=size>.059
	if mallet.visible:
		var wrist=place("RightHand")
		mallet.rotation=Vector3(.29+drive,.27-.51*lift,.53-.88*drive)
		mallet.rotation.z+=1.873*spent+.071*sin(t*2.1)*finish
		mallet.scale=Vector3.ONE*(.67+.063*forge_rank+.2*b)*size
		mallet.position=wrist+mallet.basis*Vector3.UP*.773+Vector3(-.099,.066,.11)
		Forge.heat(mallet.get_child(0),t,(.44+.12*forge_rank+.23*b+.19*finish)*(1.-.95*spent))

func _bride(t:float,c:float,a:float,r:float,h:float,s:float,b:float):
	var quiet=1.-repose.stillness
	var flutter=sin(t*repose.rate(2.67))*quiet
	var drift=cos(t*repose.rate(1.44))*quiet
	# Let the umbrella sit on the outside of her right shoulder. Draw it up
	# while turning away, then send the shaft forward before the long sleeve.
	var lift=body.position
	var grip=Vector3(-.402+.029*drift,1.586+.037*flutter,.303)
	grip=grip.lerp(Vector3(-.554,1.74,.054),c)
	grip=grip.lerp(Vector3(-.519,1.558,.449),a)+Vector3(-.09,-.17,.085)*r
	grip+=Vector3(-.076,.112,.083)*b+Vector3(-.047,.051,.036)*repose.passage
	grip+=Vector3(.096,-.097,.164)*salute+Vector3(-.006,.01,.006)*s+Vector3(-.056,.076,.038)*h
	grip+=Vector3(-.1,.089,-.087)*repose.absence+Vector3(-.055,.076,.079)*repose.spread
	grip+=Vector3(-.072,.074,.019)*repose.sweep+Vector3(-.04,-.033,.016)*repose.travel
	# Keep the handle outside her face. The parasol follows one beat
	# behind the turn, with a small roll as the free sleeve descends.
	grip+=Vector3(-.037,.03,.015)*repose.tuck+Vector3(.044,.06,.071)*repose.hush
	grip+=Vector3(-.021,-.053,-.011)*repose.turn+Vector3(-.033,-.024,.025)*repose.drift
	var axis=Vector3(-.21+.051*flutter,1,-.31+.061*drift)
	axis+=Vector3(.14,-.026,.304)*repose.tuck+Vector3(.066,-.012,.136)*repose.hush
	axis+=Vector3(-.213,.041,-.193)*repose.turn+Vector3(-.164,-.016,.298)*repose.drift
	axis+=Vector3(-.25,-.02,-.197)*repose.absence+Vector3(.079,.0,.382)*repose.spread
	axis+=Vector3(-.17,-.064,.27)*repose.passage+Vector3(.063,.0,.237)*repose.courtesy
	axis+=Vector3(-.15,0.,.28)*repose.sweep+Vector3(-.12,.0,.11)*repose.travel
	# Lead the throw with the heel of the palm on the outside of the sleeve.
	# Keeping the lower end of the stick forward also clears its return arc.
	var clearance=not defer_sleeves
	var toss_axis=Vector3(-.051,.956,.075) if clearance else Vector3(-.38,.31,1)
	var offer=Vector3(-.647,-.064,.786) if clearance else Vector3(.05,-.8,.49)
	axis=axis.lerp(Vector3(-.45,.86,-.065),c).lerp(toss_axis,a).normalized()
	# Lower the rim to meet the free sleeve and conceal the face for
	# a beat. The shaft stays outside the jaw during the entire turn.
	axis=axis.lerp(Vector3(-.07,.87,.48),salute).normalized()
	var hand_vec=Vector3(.19,.04,.96).lerp(Vector3(.15,.37,.79),c).lerp(offer,a)
	hand_vec=hand_vec.slide(axis).normalized()
	grip+=Vector3(-.067,-.195,.035)*repose.search+Vector3(-.049,.129,.05)*repose.invite
	var bearing=_wrist(false,hand_vec,axis)
	var flight=action_age-R.RELEASE[R.BRIDE]
	if clearance and flight>.194 and flight<2.05:
		# The empty palm sinks beneath the floating parasol, then lifts
		# towards its return. Keep the arm and its sleeve pins in place.
		var dip=smoothstep(.194,.721,flight)*(1.-smoothstep(1.294,1.901,flight))
		var invite=smoothstep(1.062,1.524,flight)*(1.-smoothstep(1.534,2.05,flight))
		var down=_wrist(false,Vector3(-.807,-.322,.595),Vector3(.19,.83,.27))
		var up=_wrist(false,Vector3(-.644,.3,.574),Vector3(.21,.893,-.26))
		bearing=bearing.slerp(down,dip).slerp(up,.66*invite)
	reach(false,grip+lift,Vector3(-.77,-1,-.58),hand_vec,axis,-.14,bearing)
	# Turn the free palm inwards near her waist. An offset beat turns the
	# gesture into an unfurling fan on the opposite side of the silhouette.
	var hand=Vector3(.258+.037*drift,1.276+.033*flutter,.322)
	var veil=pow(maxf(0.,sin(t*.56-.94)),6.)*(1.-c)*(1.-a)*(1.-slide.length())
	veil*=1.-repose.amount
	hand=hand.lerp(Vector3(.213,1.539,.282),veil)
	hand=hand.lerp(Vector3(.28,1.515,.352),c)
	# The free arm follows the throw. Let the elbow lead, then
	# continue turning the palm after the sleeve starts to settle.
	var send=a
	var spread=clampf(a+r*.58,.0,1.)
	var delay:float=R.RELEASE[R.BRIDE]
	var finish=delay+(.184 if clearance else .03)
	if clearance and action_age<finish:
		send=minf(a,smoothstep(.0,delay+.078,action_age))
		spread=smoothstep(.0,finish,action_age)
	hand=hand.lerp(Vector3(.543,1.575,.292),send)
	var falling=Vector3(.535,1.322,.109) if clearance else Vector3(.575,1.385,-.18)
	hand=hand.lerp(falling,clampf(r*.89,0,1))
	hand=hand.lerp(Vector3(.165,1.654,.361),salute_wrist)
	var gather=repose.floating*(1.-.27*c)*(1.-veil*.86)
	if clearance:
		hand+=Vector3(-.069,.065,-.004)*gather
		hand+=Vector3(.303,.045,.033)*repose.follow+Vector3(.003,.226,.038)*repose.invite
		hand+=Vector3(.205,.045,.013)*repose.sweep+Vector3(.028,-.096,.014)*repose.travel
	hand+=Vector3(.023,.028,.018)*s*(1.-a)+Vector3(.092,-.085,.04)*h
	var rite_weight=1.-a
	hand=hand.lerp(Vector3(.57,1.498,.304),repose.passage*rite_weight)
	hand=hand.lerp(Vector3(.186,1.487,.312),repose.courtesy*rite_weight)
	var back=Vector3(.22,.88,.27)
	var relax=Vector3(-.697,.113,.521) if clearance else Vector3(-.84,-.125,.34)
	var wrist=_wrist(true,relax,back)
	var inwards=_wrist(true,Vector3(-.6,.46,.39),back)
	var lifted=_wrist(true,Vector3(-.45,.68,.47),back)
	var fan_out=_wrist(true,Vector3(.82,.13,.32),Vector3(-.19,.83,.46))
	wrist=wrist.slerp(inwards,c).slerp(lifted,maxf(veil,salute_wrist))
	if clearance:
		var folded=_wrist(true,Vector3(-.93,.13,-.18),Vector3(.22,.921,.072))
		wrist=wrist.slerp(folded,.89*gather*(1.-smoothstep(.0,.74,c)))
	if action_age<=finish:wrist=inwards
	wrist=wrist.slerp(fan_out,spread)
	if clearance:
		var yielding=_wrist(true,Vector3(.676,.206,.845),Vector3(-.67,.58,.46))
		var flower=_wrist(true,Vector3(-.79,.44,.13),Vector3(.27,.88,.33))
		wrist=wrist.slerp(yielding,repose.follow).slerp(flower,repose.invite)
		var draped=_wrist(true,Vector3(.84,-.398,.34),Vector3(.18,.44,-.77))
		wrist=wrist.slerp(draped,maxf(repose.sweep,repose.passage*rite_weight))
		wrist=wrist.slerp(flower,repose.courtesy*rite_weight)
	var pole=Vector3(1.,-.42,-.42)
	if repose.amount>0.:
		var gesture=repose.hand(self,hand,wrist)
		hand=gesture[0]
		wrist=gesture[1]
		pole+=Vector3(.32,.355,-.628)*repose.hush+Vector3(-.19,-.16,.23)*repose.tuck
	reach(true,hand+lift,pole,Vector3.ZERO,Vector3.ZERO,.11-.32*repose.hush+.21*repose.drift,wrist)
	# Use the solved frame even if an impact interrupted a throw on the previous tick.
	var hand_frame:Basis=changes["RightHand"]
	if clearance:
		axis=(hand_frame*Grip.SHAFT).normalized()
		prop.position=place("RightHand")+hand_frame*Grip.GRIP+axis*Grip.HUB
	else:
		axis=hand_frame.y
		prop.position=place("RightHand")-hand_frame.x*.107+hand_frame.z*.033
	# Spin intrinsically about the shaft, never orbit the handle round a
	# world axis. A closing canopy has space to pass the outside of her face.
	var spin=repose.rate(.31)*t+1.12*c+2.1*a+1.35*salute+.054*s-.48*repose.tuck+.68*repose.turn-.31*repose.drift
	# A full, quiet turn about the shaft. No motion is applied to the face
	# or to the measured sleeve trajectory.
	var veil_turn=TAU*smoothstep(.064,1.351,rite_age)
	spin+=.85*repose.absence-.68*repose.fold_back+.47*repose.trail
	canopy_spin=move_toward(canopy_spin,spin,12.9*sample_step) if sample_step<.19 else spin
	prop.basis=Basis(Quaternion(Vector3.UP,axis.normalized()))*Basis(Vector3.UP,canopy_spin+veil_turn)
	var settle=.04*smoothstep(Grip.STUDIO_CATCH,2.52,flight) if clearance and flight>1. else .04
	canopy.set_blend_shape_value(0,clampf(settle+.78*c-.34*a,0,1))
	prop.visible=show_scale>.005
	# Handoff uses this exact transform at full size. The roaming copy
	# only changes size after the handle clears the fingers.
	prop.scale=Vector3.ONE*2.39
	for side in ["L","R"]:
		var d=1 if side=="L" else -1
		for j in 6:
			var name_ = ("SleevePanel"+str(j) if j<4 else "SleeveWiggle"+str(j-4))+"."+side
			var n=(j if j<4 else (1 if j==4 else 3))*.333
			var lag=sin(t*repose.rate(2.71)-1.02*n+d*.84)
			var trail=.21+.054*lag+.39*r+.18*b+.12*slide.y+.083*glide.z+.065*s*(1.-n)+.12*salute
			var fan=.209+.032*drift+.16*h+.115*a+.173*(1.-n)+.092*salute
			# Base panel hangs away from the body, cuff curves towards camera.
			var fall=trail-(.495+.14*drift)*n
			var q=Basis.from_euler(Vector3(fall,-.13*d*lag,fan*d+.069*slide.x-.11*glide.x))
			rotate_bone(name_,q)
	if face and face.get_blend_shape_count()>0:
		blink=maxf(repose.lower_lids(t,c,a,h),smoothstep(.51,.72,rite_age)*(1.-smoothstep(.862,1.26,rite_age)))
		face.set_blend_shape_value(0,blink)
		face.material_override.set_shader_parameter("lids",blink)
	if clearance:
		grasp.pose(self,flight,c,a,r,b,h,s)
		_escort(t,c,a,b)
		return
	for side in ["Right","Left"]:
		for j in ["Thumb","Index","Middle","Ring","Pinky"]:
			for k in range(1,4):
				var knuckle=side+"Hand"+j+str(k)
				if not index.has(knuckle):continue
				var parent=rig.get_bone_name(rig.get_bone_parent(index[knuckle]))
				var flex=.97 if side=="Right" else -.24-.06*flutter+.11*a
				var finger=Basis(Vector3.UP,flex*(.38 if j=="Thumb" else 1.0))
				if side=="Left" and k==1:
					finger=Basis(Vector3.BACK,{"Thumb":-.22,"Pinky":.24,"Ring":.11,"Middle":.0,"Index":-.11}[j])*finger
				rotate_bone(knuckle,changes[parent]*finger)

# The shadow moves first, the bride listens, then the silk draws taut.
# Everything is sampled from the pose clock, including a backwards seek.
func _escort(t:float,c:float,a:float,b:float):
	var omen=repose.beat(7.22,8.53,10.62,12.89)
	var tension=maxf(repose.stillness,repose.passage)
	var shade=maxf(omen,maxf(repose.passage,.62*repose.search))
	var center=prop.position+prop.basis.y.normalized()*.58
	var bias=Vector2(center.x,center.z)*.66
	bias=bias.lerp(Vector2(.63,.19),shade)
	var flight=action_age-R.RELEASE[R.BRIDE]
	var in_hand=1.-smoothstep(.0,.20,flight)+smoothstep(2.03,Grip.STUDIO_CATCH,flight)
	var presence=clampf(maxf(shade,in_hand*(1.-c)),.0,1.)
	mount.cloud.set_instance_shader_parameter("escort",Vector4(bias.x,bias.y,shade,presence))
	if not red_thread:return
	var shown=maxf(maxf(repose.offer,repose.trail*.69),maxf(b,.78*repose.follow))
	shown=maxf(shown,.76*smoothstep(.2,1.,c)*(1.-a))
	red_thread.visible=shown>.01 and not reduced
	if not red_thread.visible:return
	var start=place("LeftHandRing2")
	red_thread.position=start
	var knot=Vector3(1.09,1.43,.13)+Vector3(.033*sin(1.75*t),.058*cos(2.34*t),.02)
	var loose=Vector3(.274+.137*sin(t*3.11),-1.13,.076+.134*sin(t*1.92))
	var tip=loose.lerp(knot-start,tension)
	red_thread.set_instance_shader_parameter("destination",tip)
	red_thread.set_instance_shader_parameter("tether",Vector4(t,shown,tension,.013 if scale.x>1. else .024))

# The handle sits across the four pads, with the thumb opposing them. The
# brush mesh's +Z runs from this socket to the ink, opposite wrist-local +Z.
const PEN_GRIP=Vector3(-.118,-.042,.008)
const NIB=.665

func _pen_frame(nib:Vector3,knuckles:Vector3)->Basis:
	var z=-nib.normalized()
	var x=-knuckles.slide(z).normalized()
	return Basis(x,z.cross(x),z)

# Hold the two guiding fingers clear of the brush. The ring and little
# fingers curl into the palm, then the thumb settles across them.
func _guide_seal(t:float,writing:float,send:float,recoil:float):
	var lift=smoothstep(.02,.79,writing)
	var settle=smoothstep(.08,.98,send)
	var breathe=sin(t*2.34)
	var idle=Vector3(.513,1.156+.019*breathe,.365)
	var wrist=idle.lerp(Vector3(.37,1.434,.402),lift)
	wrist=wrist.lerp(Vector3(.458,1.335,.512),settle)
	wrist.y+=.045*recoil
	var low=_wrist(true,Vector3(-.08,-.24,.94),Vector3(.63,.85,.04))
	var high=_wrist(true,Vector3(-.265,.89,.53),Vector3(.92,.05,-.44))
	var push=_wrist(true,Vector3(-.28,.24,.91),Vector3(.81,.52,.12))
	var orient=low.slerp(high,lift).slerp(push,settle)
	reach(true,wrist,Vector3(.81,-.92,-.21),Vector3.ZERO,Vector3.ZERO,-.11,orient)
	var palm:Basis=changes["LeftHand"]
	var fold=smoothstep(.0,.63,writing)
	for j in 4:
		var digit="LeftHand"+["Index","Middle","Ring","Pinky"][j]
		var joints:Vector3=[Vector3(-.042,-.025,.018),Vector3(-.061,-.029,-.036),
			Vector3(.42,.625,.325),Vector3(.469,.648,.347)][j]
		var soft=Vector3(.2,.24,.112) if j<2 else Vector3(-.133,-.24,-.13)
		joints=soft.lerp(joints,fold)
		var base=palm*Basis(Vector3.UP,[.069,-.02,.005,-.024][j]*fold)
		for i in 3:
			base=base*Basis(Vector3.BACK,-joints[i])
			rotate_bone(digit+str(i+1),base,true)
	for i in 3:
		var angle=Vector2(.08,.04).lerp(
			[Vector2(.285,.39),Vector2(.35,.982),Vector2(.34,1.325)][i],fold)
		var thumb=palm*Basis(Vector3.BACK,-angle.x)*Basis(Vector3.UP,angle.y)
		rotate_bone("LeftHandThumb"+str(i+1),thumb,true)

func _inscribe(t,c,a,recoil):
	var after=1.-smoothstep(.10,.5,action_age)
	var writing=clampf(maxf(c,after),0,1)
	var phase=clampf((c-.18)/.80,.0,1.) if after<.005 else 1.
	var dismissal=rite_age>.54 and rite_age<1.49
	if dismissal:phase=1.
	var speed=ScriptInk.progress(phase)
	var tip=ScriptInk.at(speed)
	var lift=repose.accent
	var drop=repose.echo
	var start=Vector3(-.435,1.237+.026*sin(t*repose.rate(2.1)),.323)
	var ready=_pen_frame(Vector3(-.28+.19*lift,-.93+.29*lift,.37+.54*lift-.36*drop),Vector3(.11,.31,1.))
	ready=Basis(Vector3.BACK,.55*salute_wrist)*ready
	# Fan each stroke about the forearm instead of moving the whole arm
	# through the length of the glyph. The nib stays on the writing plane.
	var direction=Vector3((tip.x+.45)*1.14,-.38+(tip.y-1.27)*.67,.88).normalized()
	var trace=_pen_frame(direction,Vector3(.21,.87,.96))
	var point=tip-direction*NIB-trace*PEN_GRIP
	var press=smoothstep(.0,.18,writing)
	if dismissal:press=1.-smoothstep(.826,1.46,rite_age)
	var hand=start.lerp(point,press)
	hand=hand.lerp(Vector3(-.354,1.486,.356),a)+Vector3(-.153,.265,.045)*salute
	hand+=Vector3(.089,.194,.043)*lift+Vector3(-.086,-.085,.097)*drop
	var finish=_pen_frame(Vector3(.025,-.57,.85),Vector3(.23,.66,.96))
	var frame=ready.slerp(trace,press).slerp(finish,a)
	if repose.coda<.0:
		hand=hand.lerp(Vector3(-.49,.748,.321),-repose.coda)
		frame=frame.slerp(_pen_frame(Vector3(-.64,-.82,.12),Vector3(.36,-.24,.75)),-repose.coda)
	elif repose.coda>.0:
		var flick=smoothstep(.74,1.21,repose.final_time)
		hand+=repose.coda*Vector3(-.129,.14+.082*flick,.034)
		frame=Basis(Vector3.BACK,.81*repose.coda*flick)*frame
	reach(false,hand,Vector3(-.65,-.88,-.12),Vector3.ZERO,Vector3.ZERO,-.12,frame)
	# Use the actual post-IK wrist. Even an interrupt that limits bone speed
	# must not let the fingers slide off the pen.
	var palm:Basis=changes["RightHand"]
	prop.position=place("RightHand")+palm*PEN_GRIP
	prop.basis=Basis(-palm.x,palm.y,-palm.z)
	var nib=prop.position+prop.basis.z*NIB
	_guide_seal(t,writing,a,recoil)
	var burst=smoothstep(.0,.45,action_age) if action_age<.68 else 0.
	if action_age>=.52 and action_age<.68:burst=1.
	var ink_out=smoothstep(.30,.51,action_age) if action_age<.68 else 0.
	if dismissal:ink_out=maxf(ink_out,smoothstep(.55,.76,rite_age))
	var offset=Vector3(.22,.24,1.6)*burst
	brush_tip.visible=press>.98 and action_age>.51 and c<.98 and a<.01 and not dismissal
	inscription.write(speed,nib,brush_tip.visible,offset,ink_out if writing>.001 else 1.)
	brush_tip.position=nib
