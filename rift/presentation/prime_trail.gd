extends RefCounted
## Model-space ribbon of the sword's swept area. Each cross section is
## from an exact grip sample. A shader reveals the history, so even
## backward scrubbing, dropped frames and an immediate second cast work.
const M=preload("res://rift/presentation/prime_motion.gd")
const SHADER=preload("res://rift/presentation/prime_trail.gdshader")
const F=preload("res://rift/presentation/form.gd")
const FIRST=.632
const LAST=1.17
const DIVS=199
const ROWS=11
static var history:ArrayMesh
var mesh:MeshInstance3D
var paint:ShaderMaterial

static func source(u:float,v:float)->Vector3:
	return M.grip(u)*(Vector3.UP*(v*M.LENGTH))

static func build()->ArrayMesh:
	var vs=PackedVector3Array()
	var uv=PackedVector2Array()
	var tri=PackedInt32Array()
	for x in DIVS+1:
		var at=lerpf(FIRST,LAST,float(x)/DIVS)
		var hand=M.grip(at)
		for y in ROWS+1:
			var length_=lerpf(.149,1.16,float(y)/ROWS)
			vs.append(hand*(Vector3.UP*(length_*M.LENGTH)))
			uv.append(Vector2(at,length_))
			if x==0 or y==0:continue
			var n=vs.size()-1
			var base=n-ROWS-1
			tri.append_array(PackedInt32Array([base-1,n-1,base,base,n-1,n]))
	var array=[]
	array.resize(Mesh.ARRAY_MAX)
	array[Mesh.ARRAY_VERTEX]=vs
	array[Mesh.ARRAY_TEX_UV]=uv
	array[Mesh.ARRAY_INDEX]=tri
	var model=ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,array)
	return model

func _init(parent:Node):
	if not history:history=build()
	paint=ShaderMaterial.new()
	paint.shader=SHADER
	mesh=F.put(parent,history,paint,Vector3.ZERO)
	mesh.extra_cull_margin=500.
	mesh.name="剑锋过处"

func show_at(t:float,low:bool,fist:Vector2):
	mesh.visible=t>=FIRST and t<1.6
	if mesh.visible:paint.set_shader_parameter("flight",Vector4(t,float(low),fist.x,fist.y))
