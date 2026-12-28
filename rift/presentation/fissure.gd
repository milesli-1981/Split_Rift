extends Node3D
## A stationary cut in the receiving lane. Its clock starts during transit.
## The flight mesh is hidden until the tip has reached the cut.
const F=preload("res://rift/presentation/form.gd")
const Realm=preload("res://rift/stages/realm.gd")
const RIP=preload("res://rift/presentation/fissure.gdshader")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
static var matte:ShaderMaterial
var mouth:MeshInstance3D

func _init():
	if not matte:
		matte=ShaderMaterial.new()
		matte.shader=RIP
		matte.render_priority=-7
	mouth=F.put(self,F.primitive("quad"),matte,Vector3.ZERO,Vector3(3.47,2.35,1.))
	hide()

func tear(q,base:Vector3,low:bool):
	var t=q.age if q.transit<=.0 else -q.transit
	visible=q.flight>.0 and t<.94
	if not visible:return
	var side=signf(q.variant)
	if side==.0:side=1.-2.*q.side
	var anchor:Vector2=q.target if q.transit>.0 else q.start
	var tip=Vector2.DOWN.lerp(q.velocity.normalized(),smoothstep(.0,.147,t))
	position=Realm.lane(q.side,anchor+tip*32.,-.52)-base
	basis=FACE*Basis(Vector3.BACK,-.28*side-.109*sin(q.uid*2.13))
	mouth.set_instance_shader_parameter("incision",Vector4(t,fmod(q.uid*.917,73.),side,float(low)))
