extends Node3D
## Three cold flames pinned to the shoulders and veil, distinct from
## the paper attendant, the returning souls and the attacking red lily.
const F=preload("res://rift/presentation/form.gd")
const D=preload("res://rift/game/duel.gd")
const FLAME=preload("res://rift/presentation/bridal_focus.gdshader")
static var pigment:ShaderMaterial
var wicks:Array[MeshInstance3D]=[]

func _init():
	if not pigment:
		pigment=ShaderMaterial.new()
		pigment.shader=FLAME
		pigment.render_priority=2
	basis=Basis(Vector3.RIGHT,-PI*.25)
	for j in 3:
		var wick=F.put(self,F.primitive("quad"),pigment,Vector3.ZERO)
		wicks.append(wick)
		wick.hide()
	hide()

func follow(p:D.Pilot,tick:int,low:bool):
	var lights=p.bridal_lights(tick)
	visible=not lights.is_empty()
	for i in 3:
		var wick=wicks[i]
		wick.visible=i<lights.size()
		if not wick.visible:continue
		var point=lights[i]
		wick.position=Vector3(point.x*.01,-point.y*.01,1.56)
		wick.scale=Vector3(.57,.731,1.)*point.z
		wick.set_instance_shader_parameter("wick",Vector4((tick-p.focus_tick)*D.STEP+i*2.31,
			point.w,float(low),float(i)))
