extends Node3D
const Impact=preload("res://rift/presentation/impact.gd")
const Fire=preload("res://rift/presentation/fire.gd")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const F=preload("res://rift/presentation/form.gd")
const O=preload("res://rift/presentation/ornament.gd")
const Fighter=preload("res://rift/presentation/fighter.gd")
const Realm=preload("res://rift/stages/realm.gd")
const Jian=preload("res://rift/presentation/jian.gd")
const Relic=preload("res://rift/presentation/relic.gd")
const Thunder=preload("res://rift/presentation/thunder.gd")
const Avatar=preload("res://rift/presentation/effigy.gd")
var icon:Avatar
const Undertow=preload("res://rift/presentation/undertow.gd")
const Silk=preload("res://rift/presentation/wedding_silk.gd")
var silk:Silk
const ThreadFlower=preload("res://rift/presentation/red_thread.gd")
const Lily=preload("res://rift/presentation/spider_lily.gd")
var lily:Lily
const SHADE=preload("res://rift/presentation/soul_shade.gdshader")
const OPEN_SIZE=1.13/.255 # 113 playfield units to the outer bamboo tips
const RELEASE_END=.155
static var shade_ink:ShaderMaterial
var shade:MeshInstance3D
var guide
var pond:Undertow
var canopy:MeshInstance3D
var thread:ThreadFlower
var strike:Thunder
var flutter:MeshInstance3D
static var token:ShaderMaterial
const Dart=preload("res://rift/presentation/dart.gd")
static var song:ShaderMaterial
var harmonics:Array[MeshInstance3D]=[]
static var trail_ink:ShaderMaterial
var trail:MeshInstance3D
var cub:MeshInstance3D
const QinStrings=preload("res://rift/presentation/qin_strings.gd")
var snapped:MeshInstance3D
var overtone:MeshInstance3D
var dissolving:MeshInstance3D
var crest:MeshInstance3D
var dart:Dart
var fire:Fire
var relay:Fire
var burst:Impact
const Fissure=preload("res://rift/presentation/fissure.gd")
var rift:Fissure
var entrance:Fissure
var blade:Jian
var relic:Relic
const Forge=preload("res://rift/presentation/forge.gd")
var tool:Forge
var shell:Node3D
var part:Node3D
var mask:Node3D
var glow:MeshInstance3D
var flash:MeshInstance3D
const Spirit=preload("res://rift/presentation/spirit.gd")
var soul:Spirit
var arena=0
var tint:Color
var type_key:String
var count=0

static func slot(q) -> String:
	if q.kind==D.RELIC:return "forge_tool"+str(q.variant)
	if q.kind==D.SHOT and q.style==R.FORGE:return "forge_hammer" if q.variant==2 else "forge_chisel"
	if q.kind==D.FOE:return "spirit"+str(q.variant)
	if q.kind in [D.ORB,D.RETURN]:return "fire"
	return str(q.kind)+str(q.style)

func _init(q):
	type_key=slot(q)
	shell=F.anchor(self)
	# A foe uses style for its movement path, independent of the hero palette.
	if q.kind!=D.FOE:tint=R.COLORS[q.style]
	if q.style==R.FORGE and q.kind in [D.RELIC,D.SHOT,D.BOLT,D.CINDER,D.EXTRA]:
		if q.kind==D.EXTRA:
			relay=Fire.new(true)
			relay.hide()
			add_child(relay)
		tool=Forge.new(q.kind,q.variant)
		shell.add_child(tool)
		return
	match q.kind:
		D.FOE:
			soul=Spirit.new()
			shell.add_child(soul)
			mask=F.anchor(shell)
			F.piece(mask,"sphere",Vector3.ZERO,Vector3.ONE*.82,Color(.33,.74,1,.19),.18)
			O.rune(mask,Vector3.ZERO,Color("9aefff"),1.04,3,.72)
			O.shade(self,.49)
			flash=O.rune(self,Vector3(0,.21,.21),O.WHITE,1.0,2)
		D.MOON,D.COIN:
			if not token:
				token=ShaderMaterial.new()
				token.shader=preload("res://rift/presentation/treasure.gdshader")
			var size=1.07 if q.kind==D.MOON else .929
			glow=F.put(shell,F.primitive("quad"),token,Vector3.ZERO,Vector3.ONE*size)
			glow.rotation.x=-PI*.25
		D.FIEND:
			soul=Spirit.new(true)
			shell.add_child(soul)
		D.ORB,D.RETURN:
			fire=Fire.new()
			add_child(fire)
		D.SHOT,D.BOLT:
			if q.style==R.SWORD and q.kind==D.BOLT:
				relic=Relic.new()
				shell.basis=Thunder.FACE
				shell.add_child(relic)
			elif q.style==R.SWORD and q.kind==D.SHOT:
				blade=O.sword(shell,tint)
			elif q.style==R.QIN and q.kind==D.SHOT:
				overtone=QinStrings.ribbon(self)
			elif q.style==R.QIN and q.kind==D.BOLT:
				crest=QinStrings.ribbon(self)
			elif q.style==R.BRIDE:_flowers()
			elif q.style==R.SEAL:_make_seal(q.kind==D.SHOT)
			else:_dart(q)
		D.SWORD:
			blade=O.sword(shell,O.MINT)
		D.FAN:
			part=Fighter.PARASOL.instantiate()
			shell.add_child(part)
			canopy=part.find_children("*","MeshInstance3D",true,false)[0]
			var fabric=ShaderMaterial.new()
			fabric.shader=Fighter.GuideLights.PAPER
			fabric.set_shader_parameter("cloth",Fighter.PAPER_IMAGE)
			fabric.set_shader_parameter("accent",O.RED)
			fabric.set_shader_parameter("lightness",.84)
			canopy.material_override=fabric
			guide=Fighter.GuideLights.new(canopy)
			pond=Undertow.new(true)
			add_child(pond)
			# Pull the whole pool behind the deepest tilted edge. Moving on
			# the orthographic view ray never displaces its interception centre.
			pond.pond.position.z=-2.43
			if not shade_ink:
				shade_ink=ShaderMaterial.new()
				shade_ink.shader=SHADE
				shade_ink.set_shader_parameter("cutting",Fighter.GuideLights.PRINT)
				shade_ink.set_shader_parameter("puppets",Fighter.GuideLights.CAST)
				shade_ink.render_priority=-6
			# Leave the curved, open paper on the water after the grip returns.
			# Share the mesh, but never the physical umbrella's fold or lamps.
			shade=F.put(pond,canopy.mesh,shade_ink,Vector3.ZERO)
			silk=Silk.new()
			add_child(silk)
		D.STAMP:
			strike=Thunder.new()
			add_child(strike)
		D.THUNDERFALL:
			strike=Thunder.new(false,false)
			add_child(strike)
		D.FOX:
			_spirit_fox(q)
		D.SOUND:
			dissolving=QinStrings.ribbon(self)
			if not song:
				song=ShaderMaterial.new()
				song.shader=preload("res://rift/presentation/strings.gdshader")
				song.render_priority=4
			# Pooled with the travelling note, even across a replay seek.
			for i in 3:
				var arc=F.put(self,F.primitive("quad"),song,Vector3.ZERO)
				arc.basis=Thunder.FACE
				arc.hide()
				harmonics.append(arc)
			glow=harmonics[0]
		D.BLAST:
			burst=Impact.new()
			add_child(burst)
		D.EXTRA:
			if q.style==R.QIN:snapped=QinStrings.ribbon(self)
			relay=Fire.new(true)
			relay.hide()
			add_child(relay)
			if q.style==R.SWORD:
				rift=Fissure.new()
				add_child(rift)
				entrance=Fissure.new()
				add_child(entrance)
				blade=O.sword(shell,tint)
				return
			if q.style==R.BRIDE:
				lily=Lily.new()
				add_child(lily)
				return
			if q.style==R.SEAL:
				_make_seal(false)
				strike=Thunder.new(false,false)
				add_child(strike)
				return
			if q.style==R.BEAST:
				_spirit_fox(q)
			else:_dart(q)
		D.BOSS,D.MIRROR:
			icon=Avatar.new(q.style)
			shell.add_child(icon)

# A cosmetic wake on the existing ordinary projectile. Clip the length to
# distance flown so a fresh shot never leaves a stroke behind its owner.
func paint_trail(q:D.Piece,enabled:bool,low:bool):
	if overtone or not enabled or q.age<=0.0:
		if trail:trail.hide()
		return
	if not trail:
		if not trail_ink:
			trail_ink=ShaderMaterial.new()
			trail_ink.shader=preload("res://rift/presentation/shot_trail.gdshader")
			trail_ink.render_priority=2
		trail=F.put(self,F.primitive("quad"),trail_ink,Vector3.ZERO)
	trail.show()
	var dir=Thunder.FACE*Basis(Vector3.BACK,q.velocity.angle_to(Vector2.UP))
	# Leave a gap between consecutive rounds even for the fastest pilot.
	var spacing=R.FIRE[q.style]*q.velocity.length()*.01
	# A mid-flight speed change must not extend a fresh trail behind the muzzle.
	var span=clampf(q.start.distance_to(q.pos)*.01,.01,spacing*(.49 if low else .80))
	trail.transform=Transform3D(dir.scaled_local(Vector3(.62,span,1.)),dir.y*(-.5*span)-dir.z*.12)
	var hue=(Color("ffb64c") if tool and q.tempered else tint).srgb_to_linear()
	trail.set_instance_shader_parameter("pigment",Vector4(hue.r,hue.g,hue.b,.45 if low else 1.))
	trail.set_instance_shader_parameter("flow",fmod(q.uid*2.143,TAU)+q.age*6.5)

func sync(q:D.Piece,clock:float,low=false,cut=false,bearer=null):
	var t:float=q.age
	visible=not q.dead and (t>=0 or q.kind==D.SWORD)
	if not visible:return
	var pt:Vector2=q.pos
	var moving:Vector2=q.velocity
	var height=.22
	if q.twin_flower():
		height=1.35
	elif q.transit>0:
		height=1.35
		var u:float=1.0-q.transit/q.flight
		moving=q.cross(u+.016)-q.cross(u)
	if q.kind in [D.BLAST,D.STAMP,D.FAN]:height=-.29
	if q.kind==D.RELIC and q.variant in [D.ANVIL,D.KILN]:height=-.49
	position=Realm.lane(q.side,pt,height)
	if relic:
		relic.fly(q,low)
		return
	if relay:
		# A converted weapon already exists on the breaker's side. Ordinary
		# level-two swords still emerge from the rift in the receiver's lane.
		relay.visible=q.reflected_extra and (q.transit>0. or t<.155)
		if relay.visible:
			relay.carry(q,low)
			var arrive=q.heading(1.-q.transit/q.flight)
			moving=arrive.rotated(arrive.angle_to(moving)*smoothstep(.0,.155,t)) if q.transit<=.0 else arrive
	if tool:
		tool.fly(q,moving,low)
		# The optional long trail replaces the short glint on the tool.
		if trail and trail.visible:tool.wake.hide()
		return
	if lily:
		lily.bloom(q,low)
		return
	if overtone:
		QinStrings.basic(overtone,q,low)
		return
	if crest:
		crest.show()
		var span=(D.ripple_size(t)+42.) if q.variant==D.RIPPLE else (131. if q.variant==D.QIN_CUT else 185.)
		var heading=q.velocity.angle()
		crest.scale=Vector3(span*.02,span*.02,1.)
		crest.set_instance_shader_parameter("pluck",Vector4(t,q.variant,heading,3.))
		crest.set_instance_shader_parameter("state",Vector4(float(low),q.pos.x,q.pos.y,span))
		var size=D.RIPPLE_GAP if q.variant==D.RIPPLE else D.qin_axis(q.velocity,q.variant).length()
		crest.set_instance_shader_parameter("shape",Vector4(size,q.life,D.wind_amplitude(q.start.y),.0))
		return
	if snapped:QinStrings.passage(snapped,q,low)
	if dart:dart.flick(q,clock,low)
	if cub:
		var dir=moving.normalized()
		var bound=Vector3(-.169+.166*cos(12.*clock),.0,dir.angle_to(Vector2.UP))
		var size=.801 if q.kind==D.FOX else .875
		cub.basis=Thunder.FACE*Basis(Vector3.BACK,bound.z)*Basis(Vector3.RIGHT,bound.x)*F.PURSUIT
		cub.scale=Vector3.ONE*size
		cub.set_instance_shader_parameter("flight",Vector4(clock+q.uid*.619,.0,.0,.69))
		return
	if dart:return
	if thread:
		var size=.206 if q.kind==D.BOLT else .191
		if q.kind==D.BOLT:moving.x+=104.49*q.variant*cos(3.87*t)
		thread.drift(clock,fmod(q.uid*1.734,36.),moving,size,low)
		return
	if flutter:
		_seal(q,clock,low,moving)
		return
	if fire:
		fire.fly(q,low)
		return
	if blade:
		_sword(q,moving,low)
		return

	match q.kind:
		D.FOE,D.FIEND:
			soul.follow(q,clock,low,arena)
			if mask:mask.visible=q.armor
			if flash:flash.hide()
		D.MOON,D.COIN:
			glow.set_instance_shader_parameter("stamp",Vector2(t,float(q.kind==D.MOON)))
		D.FAN:
			var opening=maxf(.39,q.radius/113.)
			var air=1.-smoothstep(.0,.33,t-q.phase)*q.step
			var fade=1.-.58*smoothstep(q.life-.157,q.life,t)
			_parasol(q,bearer,opening,air)
			pond.scale=Vector3.ONE*opening
			var lift=smoothstep(q.fan_home-R.RECALL_SPAN,q.fan_home-.146,t)
			var remaining=q.life-t
			shade.visible=q.step==1 and lift>.001
			# The right lane has its own pose offset. Keep it through both
			# handoffs. A recalled ward still plays on the same clock.
			var play_clock=clock
			if bearer and bearer.hero==R.BRIDE:play_clock=bearer.guide.clock
			if q.step==1:
				shade.set_instance_shader_parameter("station",Vector4(t-q.phase,lift,remaining,float(low)))
				shade.set_instance_shader_parameter("play",Fighter.GuideLights.theatre(play_clock,.0,low))
			if shell.visible:
				var flare=1.-smoothstep(.0,.41,absf(t-q.phase)) if q.step==1 else .0
				var awake=(.68+.09*q.variant)*(1.-.63*lift)
				var fuel=.58+.42*smoothstep(.03,.62,remaining)
				var head=Vector3(5.,5.,5.)
				var hand=head
				if bearer and bearer.hero==R.BRIDE:
					var local=(transform*shell.transform).affine_inverse()*bearer.transform*bearer.pivot.transform
					head=local*(bearer.place("Head")+Vector3.UP*.082)
					hand=local*bearer.place("RightHandMiddle1")
				var echo=bearer.chest.answer if bearer and bearer.chest else .0
				guide.light(shell.basis,play_clock,awake,maxf(flare*.71,echo),fuel,low,head,hand)
			pond.ebb(t,(.27+.73*(1.-air))*fade*(.72-.32*lift),low)
			silk.unfurl(q,low)
		D.STAMP:
			strike.discharge(t-.22,1.47*q.variant+fmod(q.uid*.419,63.),low)
		D.THUNDERFALL:
			strike.fall(q.pos,t,1.47*q.variant+fmod(q.uid*.419,63.),low,D.THUNDER_DANGER)

		D.SOUND:
			QinStrings.basic(dissolving,q,low)
			var elapsed=t-(q.wave_split if q.wave_mask==3 else q.wave_open)
			for i in 3:
				var arc=harmonics[i]
				var side=[0.,-1.,1.][i]
				var offset=side*q.wing.x
				var span=q.radius if i==0 else q.wing.z
				arc.visible=span>=1. and q.pos.x+offset+span>0. and q.pos.x+offset-span<D.WIDTH
				if not arc.visible:continue
				var drop=q.wing.y if i else .0
				arc.position=Thunder.FACE*Vector3(offset*.01,-.59-drop*.01,.0)
				arc.scale=Vector3(span*.0225,1.98,1.)
				arc.set_instance_shader_parameter("song",Vector4(t,q.variant,span*.01,float(low)))
				arc.set_instance_shader_parameter("resonance",Vector4(q.wave_mask,side,elapsed,(q.pos.x+offset)*.01))
		D.BLAST:
			burst.chain(q,cut,low)
		D.EXTRA:
			shell.basis=Thunder.FACE*Basis(Vector3.BACK,t*7.06)
			O.bright(glow,1.07,t*2.1)
		D.BOSS,D.MIRROR:icon.watch(q,low)

# The mesh borrows the solved wrist frame at each end of the flight.
# The circular ward and its ribbons never leave the simulation position.
func _parasol(q,bearer,opening:float,air:float):
	var t:float=q.age
	var guided=bearer!=null and bearer.hero==R.BRIDE
	# Lean away from the viewing ray. Keep the crown above the near rim
	# and let the lacquered handle drop below it, even at the top of a cast.
	var tilt=-.094+.046*sin(t*2.3)-.066*air
	var cant=.224+.079*sin(1.8*t+.26)
	var hang=Basis(Undertow.FACE.z,cant)*Basis(Vector3.RIGHT,tilt)
	var normal=hang.y
	var center=normal*(-.79)
	if q.step==1:
		var print_frame=Undertow.FACE.transposed()*hang*Basis(Vector3.UP,1.39*t)
		shade.transform=Transform3D(print_frame.scaled(Vector3.ONE*OPEN_SIZE),
			Undertow.FACE.transposed()*center+Vector3.FORWARD*1.92)
	shell.visible=q.fan_home<=.0 or not q.fan_back()
	if not shell.visible:return
	var field=center*opening
	canopy.set_blend_shape_value(0,.0)
	if not guided:
		var spin=t*3.61+1.23*smoothstep(.0,.28,t-q.phase)*q.step
		shell.transform=Transform3D((hang*Basis(Vector3.UP,spin)).scaled(Vector3.ONE*OPEN_SIZE*opening),field)
		return
	var home=Fighter.Grip.CATCH
	# The paper rotates while the grip animation waits for the recall.
	var hover=t-q.parasol_time()
	t=q.parasol_time()
	var depart=smoothstep(.0,RELEASE_END,t)
	var catch=smoothstep(Fighter.Grip.RETURN,home-.075,t)
	var far=depart*(1.-catch)
	var gap=smoothstep(.0,.064,t)*(1.-smoothstep(home-.119,home-.012,t))
	var palm:Transform3D=transform.affine_inverse()*bearer.transform*bearer.pivot.transform*bearer.prop.transform
	var dress:Basis=bearer.basis*bearer.pivot.basis
	palm.origin+=dress*bearer.changes["RightHand"].z*(.174*gap)
	# The tilted rim passes the hair on a hard turn out of the rite.
	# Let the hanging lamps pass outside the wrist, then seat the shaft
	# at the exact grip. The ward and its hit area never move.
	palm.origin+=dress*Vector3(-.036,.044,.063)*(catch*gap)
	# Move along the 45 degree viewing ray so the field stays registered,
	# even if the wearer is flying directly over the active guard.
	field-=Vector3(.0,.54,.54)
	var bow=4.*far*(1.-far)
	var bank=1.-1.57*smoothstep(596.,751.,q.pos.x+100.*palm.origin.x*catch)
	# Route close casts around the dress. When there is already
	# daylight between the two, use a shallower arc over the ward.
	var short=1.-smoothstep(1.73,4.27,(palm.origin-field).length())
	var bend=Vector3(-.471-.74*bank*catch,.54+.13*short,1.14+.79*short)
	shell.position=palm.origin.lerp(field,far)+dress*bend*bow
	# The near lip of an inclined canopy projects farther towards the
	# camera than the socket. As the rider crosses her own ward, tuck
	# that lip behind the feet and the low swinging case. This changes
	# depth alone. Release the correction before meeting the fingertips.
	var ray=Undertow.FACE.z
	var facing=normal.dot(ray)
	var lip=OPEN_SIZE*opening*(.22*facing+.27*sqrt(maxf(.0,1.-facing*facing)))
	var foot=bearer.transform*bearer.pivot.transform*bearer.body.position
	var offset=position+field-foot
	var near=1.-smoothstep(3.1,4.3,offset.slide(ray).length())
	var depth=maxf(.0,offset.dot(ray)+lip+.51)
	shell.position-=ray*depth*near*smoothstep(.58,1.,far)
	# Parallel transport the palm, then make one unwrapped turn. Choosing
	# a new shortest arc every frame can invert the canopy during a recast.
	var face=palm.basis.orthonormalized()
	var axis=face.y.slerp(normal,far).normalized()
	var turn=.65*smoothstep(.044,.81,t)+.35*smoothstep(1.10,home-.09,t)
	var orbit=hover*1.39
	# Return to the nearest full turn, never unwind the entire wait.
	orbit=lerpf(orbit,TAU*roundf(orbit/TAU),catch)
	var frame=Basis(Quaternion(face.y,axis))*face*Basis(Vector3.UP,TAU*turn+orbit)
	var size=lerpf(palm.basis.get_scale().x,OPEN_SIZE*opening,smoothstep(.39,1.,far))
	shell.basis=frame.scaled(Vector3.ONE*size)
	canopy.set_blend_shape_value(0,.33*bow*catch+bearer.canopy.get_blend_shape_value(0)*(1.-far))

func _dart(q):
	dart=Dart.new(q)
	add_child(dart)

func _spirit_fox(q):
	cub=F.familiar(shell)
	_dart(q)
	dart.scale=Vector3.ONE*1.31

func _flowers():
	thread=ThreadFlower.new()
	add_child(thread)

func _make_seal(friendly:bool):
	flutter=O.paper(shell,O.GOLD)
	flutter.rotation.x=PI*.5
	glow=O.rune(self,Vector3.ZERO,Color("ffb729") if friendly else O.RED,.97,0)

func _seal(q,clock,low,moving):
	var t=clock+q.uid*2.17
	var player=q.kind==D.SHOT
	var big=q.kind==D.EXTRA
	var dropping=big and q.transit<=.0 and q.age>1.62
	var dims=Vector3(.173,.362,.414) if player else (Vector3(.373,.49,.819) if big else Vector3(.192,.38,.428))
	var axis=moving.normalized()
	if dropping or not big:axis=Vector2.UP if player else Vector2.DOWN
	var turn=axis.angle_to(Vector2.UP)
	if big:
		strike.hide()
		if q.transit<=.0:
			var halt=q.start+q.velocity*.88
			var age=q.age-1.62
			if age>-.32:turn=lerp_angle(q.velocity.angle_to(Vector2.UP),PI,smoothstep(-.32,-.084,age))
			strike.position=Realm.lane(q.side,halt,-.26)-position
			strike.discharge(age,fmod(q.uid*1.42,42.),low,.94)
	var fold=.266*sin(t*17.)+.164*cos(t*8.)
	shell.basis=Thunder.FACE*Basis(Vector3.BACK,turn+.175*sin(t*14.))*Basis(Vector3.UP,fold)
	flutter.scale=dims
	flutter.set_instance_shader_parameter("breeze",Vector3(t*1.69,fmod(float(q.uid),7.),.43+.397*sin(21.*t)))
	glow.scale=Vector3(.67,1.,1.)*(1.56 if big else .81)
	O.bright(glow,(.68 if player else 1.02)+.17*cos(t*17.4),t)

func _sword(q:D.Piece,moving:Vector2,low:bool):
	var dir:=moving.normalized()
	if dir==Vector2.ZERO:dir=Vector2.UP
	var age:float=q.age
	var emerging=rift!=null and q.flight>.0 and not q.reflected_extra
	if rift:
		entrance.visible=q.in_gate()
		if entrance.visible:
			var pose=q.entry_pose()
			position=Realm.lane(q.owner,Vector2(pose.x,pose.y),1.69)
			rift.tear(q,position,low)
			entrance.swallow(q,position,pose.w,low)
			blade.visible=pose.w<D.ENTRY_TIME and pose.z<.999
			if blade.visible:
				var path=q.entry_path
				var way=Vector2(path.z,path.w).normalized()
				var length_=D.ENTRY_LEN*.01
				var bank=.29*sin(PI*pose.w/D.ENTRY_TIME)*q.variant
				blade.align_flight(way,.5*length_,length_,.144,bank)
				blade.steel.set_instance_shader_parameter("buried",-pose.z)
				blade.shine(pose.w+q.uid*.371,.96,bank)
				blade.stream(0,pose.w,q.uid*.371,(.5-pose.z)*length_,length_*(1.-pose.z),.119,bank,.9*(1.-pose.z),low)
				blade.wake.visible=pose.z<.91
			return
		rift.tear(q,position,low)
		blade.visible=not emerging or (q.transit<=.0 and age>=.073)
		if not blade.visible:return
	var front=.17
	var span=.576
	var width=.091
	var roll=sin(12.*age+q.uid*1.67)*.37
	var energy=.67
	if q.kind==D.SWORD:
		# Match Duel._collide's asymmetric reach, including the lateral
		# swords' delayed opening. The contact front is fixed during growth.
		front=.42
		span=front+clampf(age*6.30,.0,1.8)
		width=.073+.151*smoothstep(.0,.206,age)
		roll=.57*sin(8.61*age+q.variant*2.112)*smoothstep(.015,.233,age)
		energy=.44+.56*smoothstep(.0,.108,age)
	elif q.kind==D.EXTRA:
		front=.592
		span=1.152
		width=.171
		roll=.41*sin(10.13*age+q.uid)
		if q.transit<=.0 and age<.4:
			# It has .40 s to turn and aim. At the first dangerous tick
			# the long axis is exactly the one used by Duel.contact.
			if emerging:
				front=lerpf(.0,.592,smoothstep(.073,.398,age))
			var release=smoothstep(.31,.4,age)
			energy=.36+.64*release
			roll+=.63*sin(PI*age/.4)
	blade.align_flight(dir,front,span,width,roll)
	var phase=q.uid*.371
	var mode=2 if q.kind==D.EXTRA else (1 if q.kind==D.SWORD and age>=.0 else 0)
	var time=age+(q.flight if q.transit<=.0 else q.flight-q.transit)
	blade.shine(time+phase,energy,roll)
	var r=.155 if age<.0 else q.radius*.01
	blade.stream(mode,time,phase,front,span,r,roll,energy,low)
	if rift:
		# The blade is fully present on the first dangerous tick.
		var bury=(1.-smoothstep(.074,.398,age)) if emerging else .0
		blade.steel.set_instance_shader_parameter("buried",bury)
		blade.wake.visible=bury<.028
