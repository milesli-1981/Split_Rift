extends Node3D
const F=preload("res://rift/presentation/form.gd")
const TIDE=preload("res://rift/presentation/undertow.gdshader")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
static var ink:ShaderMaterial
var pond:MeshInstance3D
var opened=false

func _init(parasol=false):
	opened=parasol
	if not ink:
		ink=ShaderMaterial.new()
		ink.shader=TIDE
		ink.render_priority=-8
	basis=FACE
	var size=Vector3(4.89,3.98,1.) if opened else Vector3(4.159,2.15,1.)
	pond=F.put(self,F.primitive("quad"),ink,Vector3(.0,.0,-.48),size)

func ebb(t:float,level:float,restrained:bool):
	var power=clampf(level,.0,1.)
	visible=power>.005
	if not visible:return
	var gain=Vector4(t,power,float(opened),float(restrained))
	pond.set_instance_shader_parameter("hour",gain)
