extends Node3D
## A relic is modelled pointing down. The exact same mesh, material, bank
## and pose pass from a decorative warning to the shootable projectile.
const F=preload("res://rift/presentation/form.gd")
const MODELS=[preload("res://rift/models/relic_0.res"),preload("res://rift/models/relic_1.res"),
	preload("res://rift/models/relic_2.res"),preload("res://rift/models/relic_3.res"),preload("res://rift/models/relic_4.res")]
const FRONT=.61
const TIP=.164
static var blade_mat:ShaderMaterial
static var wake_mat:ShaderMaterial
var steel:MeshInstance3D
var wake:MeshInstance3D
var number=-1

func _init():
	if not blade_mat:
		blade_mat=ShaderMaterial.new()
		blade_mat.shader=preload("res://rift/presentation/relic.gdshader")
		wake_mat=ShaderMaterial.new()
		wake_mat.shader=preload("res://rift/presentation/relic_wake.gdshader")
		wake_mat.render_priority=3
	steel=F.put(self,MODELS[0],blade_mat,Vector3.ZERO)
	wake=F.put(self,F.primitive("quad"),wake_mat,Vector3(0,.564,-.132),Vector3(1.03,1.79,1.))

static func point(dir:Vector2)->Basis:
	return Basis(Vector3.BACK,dir.angle_to(Vector2.DOWN))

func pose(index:int,at:Vector3,axis:Basis,roll:float,size:float,t:float,lit:float,hit:float,low:bool):
	visible=size>.001
	if not visible:return
	if number!=index:
		number=index
		steel.mesh=MODELS[number]
	transform=Transform3D(axis.scaled_local(Vector3.ONE*size),at)
	steel.basis=Basis(Vector3.UP,roll)
	var intensity=.46 if low else 1.
	steel.set_instance_shader_parameter("temper",Vector4(t,intensity,lit,number))
	steel.set_instance_shader_parameter("accent",Vector2(hit*intensity,axis.get_euler().z))
	wake.visible=lit>.001
	if wake.visible:wake.set_instance_shader_parameter("flight",Vector4(t,lit,intensity,1.37*number))

func fly(q,low:bool):
	var age:float=q.age
	var bank=.56*sin(age*12.13+q.variant)*smoothstep(.0,.15,age)
	pose(q.variant,Vector3.BACK*FRONT,point(q.velocity),bank,1.,age,1.,.0,low)
