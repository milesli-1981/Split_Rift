extends Node3D
## A single source for the rider's sword, its reflections and the three
## summoned blades. The imported model points along +Z. Instances face -Z,
## with the axis centred on the actual steel instead of the mesh bounds
## (which also contain the tassel).
const F=preload("res://rift/presentation/form.gd")
const MODEL=preload("res://rift/models/blade.glb")
const CUT=preload("res://rift/presentation/cut.gdshader")
const STEEL=preload("res://rift/presentation/steel.gdshader")
const TIP=Vector3(-.0018,.0214,1.55414)
const END=Vector3(-.0018,.0214,-1.14284)
const MID=(TIP+END)*.5
const SPAN=TIP.z-END.z
const GLINT=0
const VERMILION=1
const AZURE=2
const GOLD=3
const TAIL=[.751,1.69,1.14]
const RAKE=.24
const TILT=Basis(Vector3.RIGHT,RAKE)
const FACE=Basis(Vector3.RIGHT,-PI*.25)
static var current:ShaderMaterial
static var metal:Mesh
var wake:MeshInstance3D
static var finish:ShaderMaterial
var steel:MeshInstance3D
var tint:int
var flight:=FACE
var length_last:float
var width_last:float
var wake_quality:=-1

static func dress(m:MeshInstance3D):
	# Keep the actor's own material for dissolve and impact on defeat.
	var mat=m.material_override
	var tex=mat.get_shader_parameter("cloth")
	mat.shader=STEEL
	mat.set_shader_parameter("cloth",tex)

func _init(accent=GLINT):
	tint=accent
	if not metal:
		var scene=MODEL.instantiate()
		var ref=scene.get_child(0)
		metal=ref.mesh
		finish=ShaderMaterial.new()
		finish.shader=STEEL
		finish.set_shader_parameter("cloth",ref.get_active_material(0).albedo_texture)
		scene.free()
	steel=F.put(self,metal,finish,Vector3.ZERO)
	steel.extra_cull_margin=.36
	measure(1.27,.132)
	shine(.0,.49)

func measure(length_:float,width:float):
	if length_last==length_ and width_last==width:return
	length_last=length_
	width_last=width
	var axes:=Vector3(width/.143,width/.119,length_/SPAN)
	var rot:=Basis(Vector3.UP,PI).scaled_local(axes)
	steel.transform=Transform3D(rot,-(rot*MID))

func shine(t:float,strength:float,turn=.0):
	steel.set_instance_shader_parameter("polish",Vector4(t,strength,turn,tint+1))

# Angle in the lane, then roll about the long axis. Rolling never displaces
# the cutting point or pommel. The same pose works in both lanes.
func align_flight(dir:Vector2,front:float,length_:float,width:float,roll:float):
	flight=FACE*Basis(Vector3.BACK,dir.angle_to(Vector2.UP))
	# Project local -Z onto the direction of travel. A small out-of-plane
	# tilt exposes the guard and hilt even in an orthographic view.
	var turn:=Basis(flight.x,flight.z,-flight.y)*TILT*Basis(Vector3.BACK,roll)
	transform=Transform3D(turn,flight.y*(front-length_*.5))
	measure(length_/cos(RAKE),width)

func stream(mode:int,age:float,phase:float,front:float,span:float,radius:float,roll:float,force_:float,low:bool):
	if not wake:
		if not current:
			current=ShaderMaterial.new()
			current.shader=CUT
			current.render_priority=2
		wake=F.put(self,F.primitive("quad"),current,Vector3.ZERO)
	var rush=smoothstep(.0,.177,age)
	var tail:float=TAIL[mode]*force_*(.32+.68*rush)*(.63 if low else 1.)
	var frame:=flight.scaled_local(Vector3(radius*3.32,span+tail+radius,1.))
	var center:=flight.y*(front+.5*(radius-span-tail))
	wake.transform=transform.affine_inverse()*Transform3D(frame,center-flight.z*.283)
	wake.set_instance_shader_parameter("current",Vector4(age,phase,force_,roll))
	wake.set_instance_shader_parameter("range_",Vector4(span,radius,tail,mode))
	if wake_quality!=int(low):
		wake.set_instance_shader_parameter("quiet",float(low))
		wake_quality=int(low)
