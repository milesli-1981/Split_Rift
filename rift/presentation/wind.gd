extends Node3D
## Orthographic volume, sampled on the actor's animation clock. The noise
## belongs to the project and can be rebaked with tools/rift/cloud_field.gd.
const F=preload("res://rift/presentation/form.gd")
const CLOUD=preload("res://rift/presentation/cloud.gdshader")
const FIELD=preload("res://rift/models/vapour.res")
const R=preload("res://rift/game/roster.gd")
static var volume:ImageTexture3D
const FILAMENT=preload("res://rift/presentation/filament.gdshader")
static var filigree:Mesh
var fringe:MeshInstance3D
var style:int
var cloud:MeshInstance3D

func _init(id:int):
	style=id
	if volume==null:
		var images:Array[Image]=[]
		images.assign(FIELD.get_meta("slices"))
		volume=ImageTexture3D.new()
		var size=images[0].get_width()
		var err=volume.create(Image.FORMAT_RGBA8,size,size,images.size(),false,images)
		if err!=OK:push_error("3D cloud field "+str(err))
	var mat=ShaderMaterial.new()
	mat.shader=CLOUD
	mat.set_shader_parameter("field",volume)
	var palette={
		R.BRIDE:["210714","7e0d2c","e94942","ffa357"],
		R.SEAL:["81412d","db944a","ffedb8","ffce63"],
		R.QIN:["1e4148","488986","d4f0dc","ceffe3"]
	}[id]
	for i in 4:mat.set_shader_parameter(["soot","dye","silk","thread"][i],Color(palette[i]))
	mat.set_shader_parameter("spirit",1. if id==R.BRIDE else .0)
	mat.set_shader_parameter("spread",1. if id==R.BRIDE else (.79 if id==R.SEAL else .84))
	cloud=F.put(self,F.primitive("box"),mat,Vector3.ZERO)
	cloud.extra_cull_margin=2.7
	if not filigree:filigree=_sketch()
	var ink=ShaderMaterial.new()
	ink.shader=FILAMENT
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
	var stage=Vector4(t,charge,release,1. if reduced else .0)
	cloud.set_instance_shader_parameter("phase",stage)
	cloud.set_instance_shader_parameter("flow",wake)
	fringe.set_instance_shader_parameter("phase",stage)
	fringe.set_instance_shader_parameter("flow",wake)

static func _sketch()->ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n=0
	for k in 25:
		var length=68 if k<2 else 1
		for j in length+1:
			var u=j/float(length)
			for i in 2:
				st.set_uv(Vector2(u,i))
				st.add_vertex(Vector3(k,u,i))
			if j>0:
				for index in [n-2,n-1,n,n-1,n+1,n]:st.add_index(index)
			n+=2
	return st.commit()
