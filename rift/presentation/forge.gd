extends Node3D
## Animated bronze props. All beats come from the simulation, including
## the contact of the mallet, the furnace dying down and a reflected ring.
const D=preload("res://rift/game/duel.gd")
const F=preload("res://rift/presentation/form.gd")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
const HAMMER=preload("res://rift/models/forge_hammer.res")
const CHISEL=preload("res://rift/models/forge_chisel.res")
const ANVIL=preload("res://rift/models/forge_anvil.res")
const RING=preload("res://rift/models/forge_ring.res")
const DING=preload("res://rift/models/forge_ding.res")
const LID=preload("res://rift/models/forge_lid.res")
static var metal:ShaderMaterial
static var burning:ShaderMaterial

static func bronze(host:Node,shape:Mesh)->MeshInstance3D:
	if not metal:
		metal=ShaderMaterial.new()
		metal.shader=preload("res://rift/presentation/forge_metal.gdshader")
		metal.set_shader_parameter("relief",preload("res://rift/visions/forge.png"))
	return F.put(host,shape,metal,Vector3.ZERO)

static func heat(part:MeshInstance3D,t:float,strength:float,enemy=.0,hit=.0):
	part.set_instance_shader_parameter("forging",Vector4(t,strength,enemy,hit))

static func jet(host:Node,z=.0)->MeshInstance3D:
	if not burning:
		burning=ShaderMaterial.new()
		burning.shader=preload("res://rift/presentation/forge_fire.gdshader")
		burning.render_priority=3
	return F.put(host,F.primitive("quad"),burning,Vector3(0,0,z))

static func flow(part:MeshInstance3D,t:float,shape:float,power:float,warm:float,seed_=.0):
	part.visible=power>.001
	if part.visible:
		part.set_instance_shader_parameter("flow",Vector4(t,shape,power,warm))
		part.set_instance_shader_parameter("salt",seed_)

var body:MeshInstance3D
var lid:MeshInstance3D
var wake:MeshInstance3D
var core:MeshInstance3D
var flare:MeshInstance3D
var crown:Node3D
var hand:MeshInstance3D

func _init(kind:StringName,rank=0):
	crown=F.anchor(self)
	wake=jet(self,-.33)
	if kind==D.BOSS or (kind==D.RELIC and rank in [D.BRAZIER,D.KILN]):
		body=bronze(crown,DING)
		lid=bronze(crown,LID)
		core=jet(self,.55)
		flare=jet(self,.36)
	elif kind==D.RELIC and rank==D.ANVIL:
		body=bronze(crown,ANVIL)
		hand=bronze(self,HAMMER)
		flare=jet(self,.61)
	elif kind==D.RELIC or (kind==D.SHOT and rank==2):
		body=bronze(crown,HAMMER)
		core=jet(self,-.22)
	elif kind==D.CINDER or kind==D.BOLT:
		core=jet(self,.03)
	elif kind==D.EXTRA:
		body=bronze(crown,RING)
		core=jet(self,.01)
	else:
		body=bronze(crown,CHISEL)

func fly(q:D.Piece,motion:Vector2,low:bool):
	basis=FACE
	var t=q.age
	var seed_=fmod(q.uid*.713,19.)
	var lite=.46 if low else 1.
	var hot=float(q.tempered)
	var spin=motion.angle_to(Vector2.UP) if motion.length_squared()>.001 else .0
	if q.kind==D.RELIC:
		match q.variant:
			D.BRAZIER:
				var pulse=clampf(q.flash/.14,.0,1.)
				var rise=smoothstep(.0,.14,t)
				scale=Vector3.ONE*maxf(.001,(.49+.045*pulse)*rise)
				furnace(t,rise,pulse,.0,lite)
				flare.visible=false
			D.SUNDER:
				_sunder(t,lite,seed_)
			D.HAMMER:
				var back=smoothstep(q.flight,q.flight+.17,t)
				var swing=TAU*(.74*minf(1.,t/q.flight)+t*1.10)
				crown.rotation=Vector3(.14*sin(6.*t),.28*cos(10.*t),swing)
				crown.scale=Vector3.ONE*.884
				heat(body,t,.21+.44*back)
				_trail(t,spin,1.13,lite*.59,back,seed_)
				core.scale=Vector3(1.78,1.78,1.)
				flow(core,t,2.,lite*.93,back)
			D.ANVIL:_strike(t,lite)
			D.KILN:
				var life=q.life-q.age
				var opening=smoothstep(.0,.19,t)*smoothstep(.0,.78,life)
				var last=q.flash/.132
				var size=(.89+.06*last)*(.52+.48*smoothstep(.0,.103,t))*smoothstep(-.013,.19,life)
				scale=Vector3.ONE*maxf(size,.001)
				furnace(t,opening,last,.0,lite)
				flare.scale=Vector3(2.8,2.8,1.)
				flow(flare,t-q.next_hit,3.,lite*float(t>=q.next_hit and t<q.next_hit+.63),.88)
		return
	if q.kind==D.EXTRA:
		var age=t if q.transit<=0. else q.flight-q.transit
		var tilt=sin(age*8.)*.53
		crown.rotation=Vector3(tilt,.19*cos(t*6.),-age*6.)
		crown.scale=Vector3.ONE*.82
		heat(body,age,.51,1.)
		core.scale=Vector3(1.28,1.28,1.)
		flow(core,age,2.,.97,.92)
		if q.transit<=0. and t>.40:
			var dir=q.pos-D.extra_path(q,maxf(.0,t-.40-D.STEP))
			if dir.length_squared()>.001:spin=dir.angle_to(Vector2.UP)
		_trail(age,spin,1.04,lite*.73*float(t>.40 or q.transit>.0),1.,seed_)
		return
	if q.kind==D.SHOT and q.variant==2:
		crown.rotation=Vector3(.17,.34*sin(t*11.),-.36+.61*sin(t*11.))
		crown.scale=Vector3.ONE*(.475+.135*hot)
		core.scale=Vector3(.97,1.02,1.)
		flow(core,t,2.,lite*(.39+.49*hot),hot,seed_)
		heat(body,t,.05+.92*hot)
		_trail(t,spin,.739,lite*(.61+.32*hot),hot,seed_)
		return
	if q.kind==D.CINDER or q.kind==D.BOLT:
		var foe=q.kind==D.BOLT
		var size=1.18 if q.variant==D.KILN and not foe else .91
		if not foe and q.variant==D.BRAZIER:size=.68
		var stride=.58 if foe else 1.
		var span=clampf(q.age*5.1,.28,1.)*stride
		core.rotation.z=spin
		core.scale=Vector3(1.12*size,2.41*size*span,1.)
		core.position=Vector3(.0,-.554*size*span,.03).rotated(Vector3.BACK,spin)
		# Let the silhouette of the falling hammer read through the opening
		# sparks. The narrow centre of the flower also overlaps at launch.
		var energy=1.22 if foe else .79
		if not foe and q.variant==D.KILN:energy=.36+.38*smoothstep(.225,.38,t)
		if not foe and q.variant==D.ANVIL:energy=.43+.32*smoothstep(.07,.25,t)
		flow(core,t,4.,energy*(.75+.25*lite),1.,seed_)
		wake.scale=Vector3(.644,.644,1.)
		flow(wake,t,2.,1.41 if foe else .0,1.,seed_)
		return
	var length_=.61+.131*hot
	crown.basis=Basis(Vector3.BACK,spin)*Basis(Vector3.UP,t*11.+seed_)
	crown.scale=Vector3(length_*1.41,length_,length_*1.41)
	heat(body,t,hot*.78)
	_trail(t,spin,length_*.948,lite*(.96 if hot else .63),hot,seed_)

func _trail(t:float,spin:float,length_:float,power:float,gold:float,seed_:float):
	wake.rotation.z=spin
	wake.position=Vector3(0.,-.63*length_,-.26).rotated(Vector3.BACK,spin)
	wake.scale=Vector3(length_*.95,length_*2.13,1.)
	flow(wake,t,1.,power,gold,seed_)

func _sunder(t:float,lite:float,seed_:float):
	# The root is the simulated impact point. Seat the striking face there
	# on the hit frame, then let the head kick up and the handle follow.
	var after=t-D.SUNDER_TIME
	var flight=clampf(t/D.SUNDER_TIME,.0,1.)
	var swing=smoothstep(.08,1.,flight)
	var recoil=sin(PI*clampf(after/.26,.0,1.))
	var size=(.44+.93*smoothstep(.0,.60,flight))*(1.-smoothstep(.105,.309,after))
	var angle=lerpf(3.48,PI*.5,swing)+.56*recoil
	crown.basis=Basis(Vector3.BACK,angle)*Basis(Vector3.UP,.61*(1.-swing))
	crown.scale=Vector3.ONE*maxf(.001,size)
	var arc=4.*flight*(1.-flight)
	crown.position=crown.basis.x*.493+Vector3(-.68*arc,.57*arc+.34*recoil,.52*arc)
	heat(body,t,.67+.33*swing,.0,.57*(1.-smoothstep(.0,.085,after))*float(after>=.0))
	core.scale=Vector3.ONE*(1.97+.55*arc)
	core.position=Vector3(-.68*arc,.57*arc+.34*recoil,-.22)
	flow(core,t,2.,lite*.47*(1.-smoothstep(.0,.27,after)),1.,seed_)
	wake.scale=Vector3(4.82,4.82,1.)
	flow(wake,after,3.,lite*.53*float(after>=.0)*(1.-smoothstep(.18,.33,after)),1.,seed_)

func _strike(t:float,lite:float):
	var moment=t-D.ANVIL_TIME
	var swing=smoothstep(.013,D.ANVIL_TIME,t)
	var thump=smoothstep(.0,.06,moment)*(1.-smoothstep(.06,.15,moment))
	var hop=sin(PI*clampf(moment/.29,.0,1.))
	crown.rotation.x=.22
	crown.position.y=-.091-.085*thump
	crown.scale=Vector3.ONE*maxf(.001,(.7+.57*smoothstep(.0,.108,t))*(1.-smoothstep(.21,.41,moment)))
	hand.rotation=Vector3(-.12,.0,lerpf(2.93,PI*.5,swing)+.695*hop)
	# The left striking face, half a head from the pivot, lands on the slab.
	hand.scale=Vector3.ONE*(1.-smoothstep(.211,.377,moment)+.001)
	hand.position=Vector3(.51*(1.-swing),.53+1.13*(1.-swing)+.362*hop-.085*thump,.0)
	heat(body,t,thump)
	heat(hand,t,.39*thump)
	wake.scale=Vector3(2.12,2.12,1.)
	flow(wake,t,2.,lite*(1.-smoothstep(.0,.211,moment)),swing)
	flare.scale=Vector3(4.13,4.13,1.)
	flow(flare,moment,3.,lite*float(moment>=.0),.94)

# Also used in the stock spell, with a different scale and contact clock.
func furnace(t:float,open:float,impulse:float,enemy:float,lite:float,side=.0,flash=.0):
	crown.rotation=Vector3(.16+.04*cos(t*2.15),.119*sin(t*3.),-.113*side*open)
	crown.position.y=.029*sin(t*3.3)-.062*impulse
	lid.position.y=open*(.188+.031*sin(t*6.))+.125*impulse
	lid.rotation=Vector3(.038*open*sin(t*3.),t*.18,.046*open*cos(t*3.))
	heat(body,t,.046+.22*open+.53*impulse,enemy,flash)
	heat(lid,t,.12+.31*impulse,enemy,flash)
	core.position.y=.7+.17*open
	core.scale=Vector3(1.16+.42*impulse,1.37+.56*open,1.)
	flow(core,t,0.,lite*(.47*open+.58*impulse),.06+.84*enemy)
	wake.scale=Vector3(2.32,1.39,1.)
	flow(wake,t,2.,lite*(.26*open+.49*impulse),enemy)

func watch(q:D.Piece,low:bool):
	var open=smoothstep(.0,D.WINDUP,D.WINDUP+q.age-q.next_hit) if not q.salvo.is_empty() else .0
	var pulse=1.-smoothstep(.0,.32,q.since_volley())
	var side=1.-2.*(q.step%2) if open>0. else 1.-2.*(maxi(0,q.step-1)%2)
	var lite=.58 if low else 1.
	scale=Vector3.ONE*(1.19+.064*open-.043*pulse)
	furnace(q.age,open,pulse,1.,lite,side,q.flash*9.)
	flare.position=Vector3(side*.704,-.024,.501)
	flare.scale=Vector3(.77+.36*pulse,.77+.36*pulse,1.)
	flow(flare,q.age,2.,lite*(open+1.48*pulse),1.)
