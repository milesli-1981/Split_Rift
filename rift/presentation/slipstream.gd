extends MeshInstance3D
## Local trails for the moving mount and the blades shown in the skill
## viewer. One shared strip mesh. Each vertex carries distance along the
## ribbon, edge sign and strand index. Camera-facing widths are solved on GPU.
const WIND=preload("res://rift/presentation/slipstream.gdshader")
const COUNT=6
const STEPS=38
static var strips:ArrayMesh
static var ink:ShaderMaterial
var loose:bool

func _init(spirit=false):
	loose=spirit
	if not strips:
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in COUNT:
			for i in STEPS+1:
				for edge in [-1.,1.]:
					st.add_vertex(Vector3(i/float(STEPS),edge,j))
				if i==0:continue
				var a=(j*(STEPS+1)+i-1)*2
				for idx in [a,a+1,a+3,a,a+3,a+2]:st.add_index(idx)
		strips=st.commit()
		ink=ShaderMaterial.new()
		ink.shader=WIND
		ink.render_priority=1
	mesh=strips
	material_override=ink
	custom_aabb=AABB(Vector3(-3,-2,-8),Vector3(6,4,10))
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

func flow(t:float,speed:float,drift:float,turn:float,energy:float,low:bool):
	visible=energy>.003
	if not visible:return
	set_instance_shader_parameter("draft",Vector4(t,speed,drift,turn))
	set_instance_shader_parameter("level",Vector3(energy,float(loose),float(low)))
