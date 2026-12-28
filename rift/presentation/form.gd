extends RefCounted
## Small reusable meshes for porcelain, filigree, trails and animated scenery.
static var shapes = {}
static var inks = {}

static func paint(color:Color, glow=0.0, flat=false) -> StandardMaterial3D:
	var key = [color,glow,flat]
	if inks.has(key): return inks[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = .82
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if flat: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a<1:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if glow>0:
		m.emission_enabled = true
		m.emission = Color(color.r,color.g,color.b)
		m.emission_energy_multiplier = glow
	inks[key]=m
	return m

static func primitive(type:String) -> Mesh:
	if shapes.has(type): return shapes[type]
	var geo
	match type:
		"sphere","stone","bead":
			geo=SphereMesh.new()
			geo.radial_segments=16 if type=="sphere" else (8 if type=="stone" else 10)
			geo.rings=9 if type=="sphere" else 4
			geo.radius=.5
			geo.height=1
		"rod","cone","gem","spire","disc":
			geo=CylinderMesh.new()
			geo.radial_segments=24 if type=="disc" else (4 if type=="gem" else 8)
			geo.rings=1
			geo.height=1.0
			geo.top_radius=.5 if type in ["rod","disc"] else (.32 if type=="spire" else 0.0)
			geo.bottom_radius=.5
		"ring","wire","halo":
			geo=TorusMesh.new()
			geo.outer_radius=.50
			geo.inner_radius=.428 if type=="ring" else (.487 if type=="wire" else .466)
			geo.rings=48
			geo.ring_segments=6
		"plane":
			geo=PlaneMesh.new()
			geo.size=Vector2.ONE
		"quad":
			geo=QuadMesh.new()
			geo.size=Vector2.ONE
		_:
			geo=BoxMesh.new()
	shapes[type]=geo
	return geo

static func put(parent:Node, mesh:Mesh, mat:Material, at:Vector3, size=Vector3.ONE) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=mat
	part.position=at
	part.scale=size
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

static func piece(parent:Node,type:String,at:Vector3,size:Vector3,c:Color,glow=0.0,flat=false) -> MeshInstance3D:
	return put(parent,primitive(type),paint(c,glow,flat),at,size)

static func stick(parent:Node,start:Vector3,end:Vector3,width:float,c:Color,glow=0.0,kind="rod") -> MeshInstance3D:
	var vec=end-start
	var part=piece(parent,kind,(start+end)*.5,Vector3(width,vec.length(),width),c,glow)
	part.quaternion=Quaternion(Vector3.UP,vec.normalized())
	return part

static func anchor(parent:Node,at=Vector3.ZERO) -> Node3D:
	var n=Node3D.new()
	parent.add_child(n)
	n.position=at
	return n

static func curve(parent:Node,points:PackedVector3Array,width:float,c:Color,glow=0.0) -> MeshInstance3D:
	var path=Curve3D.new()
	for j in points.size():
		var tangent=(points[mini(points.size()-1,j+1)]-points[maxi(0,j-1)])/6
		path.add_point(points[j],-tangent,tangent)
	path.bake_interval=.06
	# Parallel transported cross-sections avoid pinching at the top of a curl.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts=path.get_baked_points()
	var side=Vector3.RIGHT
	for j in pts.size():
		var dir=pts[mini(pts.size()-1,j+1)]-pts[maxi(0,j-1)]
		dir=dir.normalized()
		if absf(dir.dot(side))>.995:side=Vector3.UP if absf(dir.y)<.9 else Vector3.BACK
		var perp=dir.cross(side).normalized()
		side=perp.cross(dir).normalized()
		var r=width*(.07+.93*pow(sin(PI*j/(pts.size()-1)),.63))
		for i in 5:
			var normal=side*cos(i*TAU/5)+perp*sin(i*TAU/5)
			st.set_normal(normal)
			st.add_vertex(pts[j]+r*normal)
			if j>0:
				var a=(j-1)*5+i
				var b=(j-1)*5+(i+1)%5
				for k in [a,b,b+5,b+5,a+5,a]:st.add_index(k)
	return put(parent,st.commit(),paint(c,glow),Vector3.ZERO)

static func cloud(parent:Node,shade:Color,light:Color) -> Node3D:
	var n=anchor(parent)
	for i in 11:
		var t=i*TAU/11
		var h=sin(5*t)*.05
		var p=Vector3(cos(t)*.38,h,sin(t)*.30)
		piece(n,"sphere",p,Vector3(.57+h,.31+2*h,.46),shade.lerp(light,.36+3*h))
	piece(n,"sphere",Vector3(0,-.05,0),Vector3(1.06,.40,.79),shade)
	for i in [-1,1]:
		var pts=PackedVector3Array()
		for j in 14:
			var a=TAU*j/10
			var r=.195-j*.013
			pts.append(Vector3(i*(.39+cos(a)*r),.04+sin(a)*r,.36+r*.18))
		curve(n,pts,.037,light,.14)
		curve(n,[Vector3(.45*i,0,.15),Vector3(.7*i,.1,-.13),Vector3(.65*i,.14,-.58),Vector3(.37*i,.21,-1.05)],.047,light,.16)
	return n

const FOX=preload("res://rift/models/spirit_fox.glb")
const FUR=preload("res://rift/presentation/spirit_fox.gdshader")

static func fox(parent:Node) -> Node3D:
	var n=FOX.instantiate()
	parent.add_child(n)
	var m=n.get_node("Linghu")
	var paint_=ShaderMaterial.new()
	paint_.shader=FUR
	m.material_override=paint_
	m.extra_cull_margin=.29
	return n

# The companion faces +Z. Combat spells use screen-local +Y as forward,
# with +Z toward the viewer. Their material and reduced mesh are shared.
const PURSUIT=Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP)
const WISP=preload("res://rift/models/fox_fire.glb")
static var fox_mesh:Mesh
static var fox_fire:ShaderMaterial

static func familiar(parent:Node)->MeshInstance3D:
	if not fox_mesh:
		var scene=WISP.instantiate()
		fox_mesh=scene.get_node("FoxFire").mesh
		scene.free()
		fox_fire=ShaderMaterial.new()
		fox_fire.shader=FUR
		fox_fire.set_shader_parameter("power",.51)
	var n=put(parent,fox_mesh,fox_fire,Vector3.ZERO)
	n.extra_cull_margin=.29
	return n
