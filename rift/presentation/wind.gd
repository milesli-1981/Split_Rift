extends Node3D
## Keep the scrolls distinct where they support the rider, then break their
## silhouette into thin veils. One tile and one fringe mesh serve all riders.
## The meshes and baked creases come from tools/rift/build_clouds.py.
const F=preload("res://rift/presentation/form.gd")
const CLOUD=preload("res://rift/presentation/cloud.gdshader")
const R=preload("res://rift/game/roster.gd")
const Repose=preload("res://rift/presentation/repose.gd")
const BANKS={
	R.BRIDE:preload("res://rift/models/ruyi_bride.res"),
	R.SEAL:preload("res://rift/models/ruyi_seal.res"),
	R.QIN:preload("res://rift/models/ruyi_qin.res")
}
const FILAMENT=preload("res://rift/presentation/filament.gdshader")
# Both surfaces use the same density control. 0 is the carved study, 1 the
# lightest veil. The contact patch and central scrolls stay legible at 1.
const HAZE=.78
const VEILS=14
static var billow:Texture2D
static var filigree:Mesh
var fringe:MeshInstance3D
var style:int
var cloud:MeshInstance3D

func _init(id:int):
	style=id
	var mat=ShaderMaterial.new()
	mat.shader=CLOUD
	if not billow:billow=_billow_tile()
	mat.set_shader_parameter("billow",billow)
	mat.set_shader_parameter("haze",HAZE)
	var palette={
		R.BRIDE:["360e21","861d30","d64639","ffad76"],
		R.SEAL:["a36133","e6ae69","ffe8bc","fff3c9"],
		R.QIN:["4c737e","a7c5bf","f9edd9","fff5da"]
	}[id]
	for i in 4:mat.set_shader_parameter(["soot","dye","silk","thread"][i],Color(palette[i]))
	mat.set_shader_parameter("style",float(id))
	cloud=F.put(self,BANKS[id],mat,Vector3.ZERO)
	cloud.extra_cull_margin=.8
	if not filigree:filigree=_sketch()
	var ink=ShaderMaterial.new()
	ink.shader=FILAMENT
	ink.set_shader_parameter("billow",billow)
	ink.set_shader_parameter("haze",HAZE)
	ink.set_shader_parameter("style",float(id))
	ink.set_shader_parameter("dye",Color(palette[1]))
	ink.set_shader_parameter("light",Color(palette[2]))
	ink.set_shader_parameter("highlight",Color(palette[3]))
	ink.render_priority=1
	fringe=F.put(self,filigree,ink,Vector3.ZERO)
	fringe.custom_aabb=AABB(Vector3(-2,-1,-2.7),Vector3(4,2.4,4.3))
	flow(.0,.0,.0,Vector2.ZERO,Vector2.ZERO,false)

func flow(t:float,charge:float,release:float,motion:Vector2,carry:Vector2,reduced:bool):
	var wind=carry.lerp(motion,.22)
	var wake=Vector4(.49*wind.x,-.39*wind.y,wind.length(),carry.x-motion.x)
	# Integer harmonics also close the 8 s / 10 s web idle loops without a pop.
	var stage=Vector4(TAU*t/Repose.DURATIONS[style],charge,release,1. if reduced else .0)
	cloud.set_instance_shader_parameter("phase",stage)
	cloud.set_instance_shader_parameter("flow",wake)
	fringe.set_instance_shader_parameter("phase",stage)
	fringe.set_instance_shader_parameter("flow",wake)

static func _billow_tile()->Texture2D:
	# Synchronous so the first photo and a seek to the same frame agree.
	var noise=FastNoiseLite.new()
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type=FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves=4
	noise.fractal_gain=.5
	noise.seed=51491
	noise.frequency=.031
	var tile=noise.get_seamless_image(192,192,false,false,.22,true)
	tile.generate_mipmaps()
	return ImageTexture.create_from_image(tile)

static func _sketch()->ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n=0
	# Negative indices lay down soft vapour before the six strokes and sparks.
	for k in range(-VEILS,6+23):
		var length=44 if k>=0 and k<6 else 1
		for j in length+1:
			var u=j/float(length)
			for i in 2:
				st.set_uv(Vector2(u,i))
				st.add_vertex(Vector3(k,u,i))
			if j>0:
				for index in [n-2,n-1,n,n-1,n+1,n]:st.add_index(index)
			n+=2
	return st.commit()
