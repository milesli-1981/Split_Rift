extends MeshInstance3D
const F=preload("res://rift/presentation/form.gd")
const SILK=preload("res://rift/presentation/red_thread.gdshader")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
static var satin:ShaderMaterial
func _init():
	if not satin:
		satin=ShaderMaterial.new()
		satin.shader=SILK
		satin.render_priority=8
	material_override=satin
	mesh=F.primitive("quad")
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func drift(age:float,seed_:float,motion:Vector2,span:float,flower:bool,low:bool):
	var rot=FACE*Basis(Vector3.BACK,motion.angle_to(Vector2.UP))
	var size=Vector3(3.6,6.32,1.)*span
	transform=Transform3D(rot.scaled_local(size),rot.y*(-.216*size.y))
	set_instance_shader_parameter("stem",Vector4(age,seed_,float(flower),float(low)))
