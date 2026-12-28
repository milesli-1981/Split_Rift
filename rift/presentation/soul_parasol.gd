extends Node3D
## A single attachment frame follows the paper through the fold morph, the
## grip, both sides of a handoff and the stationary guard. World down is
## resolved in the frame of the pole, not in the frame of the tilted rim.
const PAPER=preload("res://rift/presentation/soul_paper.gdshader")
const PRINT=preload("res://rift/models/soul_frieze.svg")
const CAST=preload("res://rift/models/lantern_play.svg")
const LAMPS=preload("res://rift/models/parasol_rites.glb")
const BRASS=preload("res://rift/presentation/soul_lamp.gdshader")
const FIRE=preload("res://rift/presentation/soul_fire.gdshader")
const F=preload("res://rift/presentation/form.gd")
const HOOKS=[3,12,21,30]
static var lantern_mesh:Mesh
static var lamp_ink:ShaderMaterial
static var fire_ink:ShaderMaterial
var paper:MeshInstance3D
var lamps:Array[MeshInstance3D]=[]
var fire:MultiMeshInstance3D
var avoid=Vector3.ZERO
var lights:MultiMesh
var clock=.0
var folded=.0
var play=Vector4.ZERO

static func theatre(t:float,fold:float,low:bool)->Vector4:
	# The vertex shader cancels spin in the current camera's frame.
	# Both the silk and its lingering shade use the same eight-second
	# clock. The lead light makes two circuits, or one in reduced mode.
	var beat=t*(.25 if low else .375)
	return Vector4(fposmod(beat,2. if low else 3.),fposmod(beat*4.,1.)*12.,
		1.-smoothstep(.14,.57,fold),float(low))

func _init(target:MeshInstance3D):
	name="GuideLights"
	paper=target
	paper.material_override.set_shader_parameter("cutting",PRINT)
	paper.material_override.set_shader_parameter("puppets",CAST)
	paper.add_child(self)
	if not lantern_mesh:
		var set_=LAMPS.instantiate()
		lantern_mesh=set_.find_children("*","MeshInstance3D",true,false)[0].mesh
		set_.free()
		lamp_ink=ShaderMaterial.new()
		lamp_ink.shader=BRASS
		fire_ink=ShaderMaterial.new()
		fire_ink.shader=FIRE
		fire_ink.render_priority=3
	for i in HOOKS.size():
		var bell=MeshInstance3D.new()
		bell.name="SoulLamp"+str(i+1)
		bell.mesh=lantern_mesh
		bell.layers=paper.layers
		bell.material_override=lamp_ink
		bell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bell)
		lamps.append(bell)
	fire=MultiMeshInstance3D.new()
	fire.material_override=fire_ink
	fire.layers=paper.layers
	fire.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lights=MultiMesh.new()
	lights.transform_format=MultiMesh.TRANSFORM_3D
	lights.use_custom_data=true
	lights.mesh=F.primitive("quad")
	lights.instance_count=5
	lights.custom_aabb=AABB(Vector3(-.59,-.22,-.59),Vector3(1.18,.84,1.18))
	fire.multimesh=lights
	add_child(fire)

func _aura(i:int,location:Vector3,size:float,gain:float):
	lights.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*maxf(size,.0001)),location))
	var delta=avoid-location
	lights.set_instance_custom_data(i,Color(delta.x,delta.y,delta.z,gain))

func carried(a,t:float):
	var knock=.0
	if a.chest:knock=maxf(maxf(.93*a.chest.prod,a.chest.shine),a.chest.answer)
	var cast=maxf(a.tow.free*.47,maxf(a.tow.strike,a.tow.storm))
	var focus=clampf(maxf(a.charge,cast),.0,1.)
	var frame:Transform3D=a.pivot.transform*a.prop.transform
	var head=a.prop.transform.affine_inverse()*(a.place("Head")+Vector3(.0,.082,.016))
	var hand=a.prop.transform.affine_inverse()*a.place("RightHandMiddle1")
	light(frame.basis,t,focus,knock,1.,a.reduced,head,hand)

func light(frame:Basis,t:float,load_:float,knock:float,ember:float,low:bool,head:Vector3,hand:Vector3):
	clock=t
	folded=paper.get_blend_shape_value(0)
	var mute=float(low)
	avoid=head
	fire.set_instance_shader_parameter("pace",Vector2(t,mute))
	var bright=.388*ember*(.58+load_*.45+knock*.41)
	paper.set_instance_shader_parameter("ritual",Vector4(t,load_,knock,ember))
	play=theatre(t,folded,low)
	paper.set_instance_shader_parameter("play",play)
	var falling=frame.orthonormalized().transposed()*Vector3.DOWN
	var lower=1.-smoothstep(.31,.72,folded)
	var flicker=sin(t*3.27)+.49*cos(5.12*t)
	_aura(0,Vector3.UP*.351,.148+.047*load_+.035*knock+.005*flicker,bright*.86)
	for i in lamps.size():
		var phi=TAU*HOOKS[i]/36.
		var ray=Vector3(cos(phi),.0,sin(phi))
		var across=Vector3(-ray.z,.0,ray.x)
		# Hooks sit on the cap of their actual bamboo rib, even half-folded.
		var anchor=ray*lerpf(.259,.0294,folded)+Vector3.UP*lerpf(.212,-.013,folded)
		var k=t+.393*i
		var wind=(.152*sin(2.47*k+.49*i)+.094*cos(5.08*k))*(1.-.62*mute)
		var down=(falling+ray*(.135+.34*load_+.093*sin(2.65*k))+across*(wind-.219*load_)).normalized()
		var room=minf(anchor.distance_to(head),(anchor+down*.078).distance_to(head))
		# The hand rises into the path of one swinging lamp on a late
		# interruption. Retract that cord from the knuckles before contact.
		var nearest=anchor+down*clampf((hand-anchor).dot(down),.0,.119)
		var clearance=smoothstep(.064,.116,hand.distance_to(nearest))
		var size=lower*smoothstep(.066,.127,room)*clearance*(.958+.17*load_)
		var bell=lamps[i]
		bell.visible=size>.02
		var tilt=Basis(Quaternion(Vector3.DOWN,down))*Basis(Vector3.UP,.46*sin(k*2.14)+phi)
		bell.transform=Transform3D(tilt.scaled(Vector3.ONE*maxf(.001,size)),anchor)
		var breath=.927+.087*sin(3.67*k+.63*cos(k*.93))
		var gain=bright*breath*(1.-.62*smoothstep(.18,.45,folded))
		bell.set_instance_shader_parameter("lamp",Vector4(k,gain,load_,mute))
		var space=tilt.transposed()*(head-anchor)
		bell.set_instance_shader_parameter("face_guard",Vector4(space.x,space.y,space.z,size))
		var core=anchor+down*(.054*size)
		_aura(1+i,core,(.148+.043*load_+.008*sin(k*4.18))*size,gain*size)
