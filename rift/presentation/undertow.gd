extends Node3D
const F=preload("res://rift/presentation/form.gd")
const TIDE=preload("res://rift/presentation/undertow.gdshader")
const ASH=preload("res://rift/presentation/ash.gdshader")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
static var ink:ShaderMaterial
static var dust:ShaderMaterial
var pond:MeshInstance3D
var ash:MultiMeshInstance3D
var opened=false

func _init(parasol=false):
	opened=parasol
	if not ink:
		ink=ShaderMaterial.new()
		ink.shader=TIDE
		ink.render_priority=-8
		dust=ShaderMaterial.new()
		dust.shader=ASH
		dust.render_priority=4
	basis=FACE
	var size=Vector3(4.89,3.98,1.) if opened else Vector3(4.159,2.15,1.)
	pond=F.put(self,F.primitive("quad"),ink,Vector3(.0,.0,-.48),size)
	ash=MultiMeshInstance3D.new()
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=F.primitive("quad")
	mm.instance_count=34 if opened else 57
	for j in mm.instance_count:mm.set_instance_transform(j,Transform3D.IDENTITY)
	mm.custom_aabb=AABB(Vector3(-2.8,-2.8,-1.),Vector3(5.6,7.7,2.))
	ash.multimesh=mm
	ash.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ash.material_override=dust
	add_child(ash)

func ebb(t:float,level:float,restrained:bool):
	var power=clampf(level,.0,1.)
	visible=power>.005
	if not visible:return
	var gain=Vector4(t,power,float(opened),float(restrained))
	pond.set_instance_shader_parameter("hour",gain)
	ash.set_instance_shader_parameter("wind",gain)
	ash.multimesh.visible_instance_count=roundi(ash.multimesh.instance_count*(.48 if restrained else 1.))
