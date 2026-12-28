extends Node3D
## Orthographic cloud sea. Heights are compensated only for objects that own
## hitboxes. The painted distance and moving near objects have independent depth.
const F=preload("res://rift/presentation/form.gd")
const Terrain=preload("res://rift/stages/terrain.gd")
const Street=preload("res://rift/stages/street.gd")
var street:Street
const Highlands=preload("res://rift/stages/highlands.gd")
var highlands:Highlands
const ROLL=preload("res://rift/stages/cloudbank.gdshader")
const HIGH_AIR=["a4c8d3","637fa5","77a092","946772"]
var clouds=[]
const MIST=preload("res://rift/stages/mist.gdshader")
const BACKS=[preload("res://rift/stages/peak.png"),preload("res://rift/stages/night.png"),preload("res://rift/stages/grove.png"),preload("res://rift/stages/scoria.png")]
const LOW=["427882","142038","1c413c","352444"]
const HIGH=["b6e3dc","425274","84bc9a","ab6d64"]
const ROCK=["466672","28304b","364f42","463545"]
const CROWN=["517e64","72384e","5e8b44","925441"]
const ROOF=["265457","253150","2a5648","413244"]
const BARK=["6d4939","493542","5c4237","402c39"]
const MOTE=["ffefad","ff9d61","d7ff85","ff9d51"]
const Passage=preload("res://rift/stages/passage.gd")
const Course=preload("res://rift/stages/course.gd")
const Airstream=preload("res://rift/stages/airstream.gd")
const Downwash=preload("res://rift/stages/downwash.gd")
var courses=[]
var wakes=[]
var streams=[]
var foreground:Passage
var camera:Camera3D
var backdrop:MeshInstance3D
var paper:ShaderMaterial
var islands=[]
var fireflies:MultiMeshInstance3D
var stage:int
var lobby:bool
var sheet=false
var rng=RandomNumberGenerator.new()
var haze:Color
var cache={}
var clock=0.0
var wind=0.0
var surface:SurfaceTool
var origin=Vector3(0,16,16)
var env:Environment

static func world(at:Vector2,h=0.0) -> Vector3:
	return Vector3((at.x-800)*.01,h,(at.y-450)*.01414213562+h)

static func lane(side:int,pt:Vector2,h=0.0) -> Vector3:
	return world(Vector2(side*800+pt.x,pt.y),h)

func _init(index=0, menu=false, folio=false):
	sheet=folio
	stage=index
	lobby=menu
	haze=Color(LOW[index]).lerp(Color(HIGH[index]),.36)
	rng.seed=738+stage*97
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=9.0
	camera.far=100
	camera.position=origin
	camera.rotation.x=-PI*.25
	add_child(camera)
	env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(LOW[index])
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d9eeff")
	env.ambient_light_energy=.49
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	env.glow_enabled=true
	env.glow_bloom=0
	env.glow_intensity=.32
	env.glow_hdr_threshold=1.55
	env.glow_hdr_scale=.69
	env.glow_hdr_luminance_cap=3.0
	for i in 7:env.set_glow_level(i,[.35,.65,.28,.12,0.,0.,0.][i])
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	camera.environment=env
	var key=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-50,-36,0)
	key.light_color=Color("ffefd4")
	key.light_energy=1.35
	key.light_cull_mask=1
	add_child(key)
	# Layer nine includes characters and their props. The floating temples
	# must not cast their entire silhouettes into the duel's foreground.
	var sun=DirectionalLight3D.new()
	sun.light_cull_mask=256
	sun.shadow_caster_mask=256
	sun.rotation_degrees=Vector3(-39,-56,0)
	sun.light_color=Color("ffe9d3" if lobby else ["ffecd4","d2eaff","fff1c7","ffd7ad"][stage])
	sun.light_energy=1.09 if lobby else (1.076 if stage==1 else 1.28)
	sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance=29.5 if lobby else 34.
	sun.shadow_bias=.028
	sun.shadow_normal_bias=.416
	sun.shadow_blur=1.36
	sun.shadow_opacity=.97
	add_child(sun)
	var fill=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-13,36,0)
	fill.light_color=Color("d7e6ff" if lobby else ["d3e9ff","e6bcff","c4ffe1","ffe1d3"][stage])
	fill.light_energy=.26 if lobby else (.213 if stage==1 else .30)
	fill.light_cull_mask=256
	add_child(fill)
	env.ssao_enabled=lobby and RenderingServer.get_current_rendering_method()=="forward_plus"
	env.ssao_radius=.58 if lobby else .18
	env.ssao_intensity=2.6
	env.ssao_power=1.68
	env.ssao_sharpness=.88
	env.ssao_detail=.62
	env.ssao_light_affect=.75
	paper=ShaderMaterial.new()
	paper.shader=MIST
	paper.set_shader_parameter("landscape",BACKS[stage])
	if stage==3:
		paper.set_shader_parameter("caldera",preload("res://rift/stages/caldera.png"))
		paper.set_shader_parameter("basalt_size",Vector2(1./Course.BASALT_HEIGHT,Course.BASALT_RUN/Course.BASALT_HEIGHT))
	paper.set_shader_parameter("scene_id",stage)
	paper.set_shader_parameter("shade",Color(LOW[index]))
	paper.set_shader_parameter("sky",Color(HIGH[index]))
	paper.set_shader_parameter("menu",float(lobby))
	if lobby:
		backdrop=F.put(self,F.primitive("plane"),paper,Vector3.ZERO,Vector3(16.15,1,12.91))
		origin=Vector3(0,6.08,21.96)
		camera.position=origin
		camera.rotation.x=-.27
		backdrop.position=Vector3(0,-3.24,-11.71)
		backdrop.rotation.x=PI/2-.27
		backdrop.scale.z=9.12
		if sheet:
			paper.shader=preload("res://rift/ui/paper.gdshader")
			paper.set_shader_parameter("paper_tex",preload("res://rift/ui/plum.png"))
			paper.set_shader_parameter("trace_tex",preload("res://rift/ui/orbit.png"))
			return
	if lobby:_islands()
	else:
		backdrop=F.put(self,Terrain.make(Terrain.SECTIONS[stage]),paper,Vector3.ZERO)
		for i in 2:
			courses.append(Course.new(stage,i))
			var wake=Downwash.new(courses[i])
			add_child(wake)
			wakes.append(wake)
			var air=Airstream.new(courses[i])
			add_child(air)
			streams.append(air)
			var layer=ShaderMaterial.new()
			layer.shader=ROLL
			layer.set_shader_parameter("haze",Color(HIGH_AIR[stage]))
			layer.set_shader_parameter("opacity",[.784,.636,.81,.868][stage])
			layer.render_priority=-5
			F.put(self,F.primitive("plane"),layer,lane(i,Vector2(400,450),-1.47),Vector3(8.,1.,12.727922))
			clouds.append(layer)
		if stage==1:
			paper.set_shader_parameter("banks",Course.banks())
			street=Street.new()
			add_child(street)
		else:
			highlands=Highlands.new(stage)
			add_child(highlands)
			if stage==3:
				paper.set_shader_parameter("radiance",Highlands.FIELD.volume())
				paper.set_shader_parameter("ridge_shapes",highlands.shapes)
		paper.set_shader_parameter("start_at",Vector2(courses[0].offset,courses[1].offset))
		foreground=Passage.new(stage)
		add_child(foreground)
	_dust()

func _islands():
	var types=[]
	for i in 4:
		types.append(_outcrop(i))
	for edge in ([-1,1] if lobby else [-1,0,1]):
		for j in 5:
			var band=j%2
			var level=-4.55 if band==0 else -2.74
			if lobby:level=1.5 if band==0 else -1.88
			var x=edge*(7.95 if not lobby else 7.85)
			if edge==0:x+=.18*(-1 if j%2==0 else 1)
			var sc=rng.randf_range(.55,.78) if edge!=0 else rng.randf_range(.37,.45)
			if lobby:sc*=1.07
			var idx=(j+abs(edge)*2+edge)%4
			var island=F.put(self,types[idx],null,Vector3(x,level,0),Vector3.ONE*sc)
			island.rotation.y=rng.randf_range(-.74,.74)
			islands.append([island,2.45*j+float(edge)*1.16,band,sc])

func _shape(geom:String,p:Vector3,size:Vector3,color:Color,rot=Basis.IDENTITY):
	if not cache.has(geom):cache[geom]=F.primitive(geom).get_mesh_arrays()
	var arr=cache[geom]
	var vs:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
	var triangles:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	var offset=_offset
	var light=Vector3(-.51,.82,.26)
	for j in vs.size():
		var n:Vector3=rot*normals[j]
		var amount=clampf(n.dot(light),-.55,1)
		var shade=color*(.81+amount*.32)
		shade.a=1.0
		surface.set_color(shade.lerp(haze,.32 if not lobby else .21))
		surface.add_vertex(p+rot*(size*vs[j]))
	for k in triangles:
		surface.add_index(offset+k)
	_offset+=vs.size()

var _offset=0

func _beam(a:Vector3,b:Vector3,diam:float,color:Color,kind="rod"):
	_shape(kind,(a+b)*.5,Vector3(diam,a.distance_to(b),diam),color,Basis(Quaternion(Vector3.UP,a.direction_to(b))))

func _outcrop(variant:int) -> Mesh:
	_offset=0
	surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rock=Color(ROCK[stage])
	var moss=Color(CROWN[stage])
	var tiles=Color(ROOF[stage])
	var wood=Color(BARK[stage])
	var gold=Color("e9b569") if stage!=1 else Color("c06243")
	var white=Color("ebdcaf") if stage in [0,2] else Color("85524a")
	for i in 10:
		var t=TAU*i/9
		var d=Vector3(cos(t),0,sin(t))
		var point=d*(.79 if i<9 else 0.0)
		var w=rng.randf_range(.55,.97) if i<9 else 1.48
		var h=rng.randf_range(1.2,2.65)
		var p=point+Vector3.DOWN*(h*.5+rng.randf_range(.01,.22))
		_shape("spire",p,Vector3(w,h,w*.85),rock.lightened(rng.randf_range(-.1,.25)),Basis(Vector3.FORWARD,.14*d.x)*Basis(Vector3.RIGHT,PI))
		_shape("stone",point+Vector3.DOWN*.11,Vector3(w,.41,w),moss.lerp(tiles,rng.randf()*.45))
		if i%2==0 and variant!=3:
			_shape("spire",point+Vector3.UP*.25,Vector3(.33,.9,.35),rock.lightened(.24))
	if variant==0 or (variant==1 and stage==2):
		for i in 4:
			var dir=Vector3(sin(i*1.57),0,cos(i*1.57))
			var h=rng.randf_range(.5,1.35)
			_tree(dir*.48,h,wood,moss)
	elif variant==3:
		for i in 6:
			var p=Vector3(rng.randf_range(-.65,.65),0,rng.randf_range(-.58,.58))
			var h=rng.randf_range(.8,2.75)
			_shape("spire",p+Vector3.UP*h*.38,Vector3(.51,h,.52),rock.lightened(.17))
			_shape("stone",p+Vector3.UP*h*.84,Vector3(.42,.32,.49),rock.lightened(.32))
			if i%2==1:_tree(p+Vector3.UP*h*.91,.48,wood,moss)
	else:
		_shape("box",Vector3.ZERO,Vector3(1.54,.19,1.49),white)
		var stories=2 if variant==1 else 1
		for story in stories:
			var base=story*.85
			var w=1.0-story*.16
			if variant==1:
				_shape("box",Vector3(0,base+.38,0),Vector3(.83*w,.72,.83*w),wood)
				for k in 4:
					var q=Basis(Vector3.UP,k*PI*.5)
					for u in range(-2,3):
						_shape("box",q*Vector3(u*.14*w,base+.44,.425*w),Vector3(.089*w,.32,.035),gold,q)
			for d in [-1,1]:
				for k in [-1,1]:
					var x=d*.54*w
					var z=k*(.51 if variant==1 else .14)*w
					_shape("rod",Vector3(x,base+.49,z),Vector3(.12,.98,.12),wood)
					_shape("box",Vector3(x,base+.21,z),Vector3(.2,.22,.2),white)
					_shape("rod",Vector3(x,base+.73,z),Vector3(.18,.09,.18),gold)
			_shape("box",Vector3(0,base+.81,0),Vector3(1.58*w,.13,1.3*w if variant==1 else .42),wood)
			_roof(base+.85,w,1.0 if variant==1 else .57,tiles,gold)
			for d in [-1,1]:
				var p=Vector3(.72*w*d,base+.64,.55*w)
				_beam(p,p+Vector3.UP*.30,.023,wood)
				_shape("sphere",p,Vector3(.167,.23,.167),Color("ff642d"))
				_shape("rod",p+Vector3.DOWN*.16,Vector3(.039,.16,.039),gold)
		_tree(Vector3(.64,0,-.67),.74,wood,moss)
		_tree(Vector3(-.84,0,.36),.58,wood,moss)
	var ink=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo=true
	ink.vertex_color_is_srgb=true
	ink.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface.set_material(ink)
	return surface.commit()

func _tree(p:Vector3,h:float,wood:Color,moss:Color):
	var bend=Vector3(.18,h*.58,.03)
	var top=Vector3(-.03,h,.03)
	_beam(p,p+bend,h*.135,wood,"spire")
	_beam(p+bend,p+top,h*.11,wood,"spire")
	for i in 5:
		var d=Vector3(cos(2.41*i),0,sin(2.41*i))
		var q=p+top.lerp(bend,i*.20)+d*(.11+.086*i)
		_beam(p+top.lerp(bend,.25+i*.17),q,.054*h,wood)
		for j in 2:
			var w=(.42+j*.23)*h
			_shape("stone",q+Vector3.UP*(.14-j*.09),Vector3(w*1.3,.28*h,w),moss.lightened(.24-j*.16+rng.randf_range(-.1,.06)))

func _roof(y:float,w:float,d:float,tiles:Color,gold:Color):
	for side in [-1,1]:
		for j in 6:
			var t=j/5.0
			var row=y+.34*(1.-t)*(1.-t)
			var half=(.54+.36*t)*w
			var z=side*t*.81*w*d
			_shape("box",Vector3(0,row,z),Vector3(2*half,.11,.22*w*d),tiles.lightened(.02*j))
			for s in [-1,1]:
				var q=Vector3(s*half,row,z)
				_beam(q,q+Vector3(s*.195,.13*t,0),.082,tiles)
				_shape("bead",q+Vector3(s*.199,.13*t+.04,0),Vector3.ONE*.062,gold)
			if j==5:
				_shape("box",Vector3(0,row-.039,z),Vector3(half*2,.043,.21*w*d),gold)
	_beam(Vector3(-.74*w,y+.42,0),Vector3(.74*w,y+.42,0),.078,gold)
	_shape("cone",Vector3(0,y+.56,0),Vector3(.13,.4,.13),gold)

func _dust():
	fireflies=MultiMeshInstance3D.new()
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=F.primitive("gem")
	mm.instance_count=85
	fireflies.multimesh=mm
	fireflies.material_override=F.paint(Color(MOTE[stage]),.6)
	fireflies.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fireflies)

func follow(p,tick:int,reduced:bool,hidden:bool,cover:float):
	var i=p.side
	var route:Course=courses[i]
	route.sample(p,tick,reduced,hidden,cover)
	paper.set_shader_parameter("view_a" if i==0 else "view_b",route.view)
	paper.set_shader_parameter("bend_a" if i==0 else "bend_b",route.bend)
	wakes[i].draw_wake()
	if street:street.flow(route)
	if highlands:highlands.flow(route)
	streams[i].flow(p)
	var pt=route.footprint
	var veil:ShaderMaterial=clouds[i]
	veil.set_shader_parameter("path",Vector4(route.view.x,route.altitude,route.clock,route.gain))
	veil.set_shader_parameter("focus",Vector4(p.pos.x,p.pos.y,pt.x,pt.y))
	veil.set_shader_parameter("strength",float(route.touring))
	veil.set_shader_parameter("soft",float(route.soft))
	paper.set_shader_parameter("foot_a" if i==0 else "foot_b",Vector4(pt.x,pt.y,route.altitude,route.gain))

func drift(t:float,shake=Vector2.ZERO):
	clock=t
	paper.set_shader_parameter("clock",t)
	camera.position=origin+Vector3(shake.x*.01,0,shake.y*.01414)
	if sheet:return
	if not lobby and stage==3:paper.set_shader_parameter("ridge_feet",highlands.footings)
	if not lobby and stage==1:
		paper.set_shader_parameter("surface_pressure",Vector2(courses[0].activity.y,courses[1].activity.y))
	for el in islands:
		var island=el[0]
		var speed=.48 if el[2]==0 else .85
		var z=fposmod(el[1]*1.9+t*speed*(.18 if lobby else 1.0),22.)-11.
		island.position.z=z+island.position.y
		island.visible=absf(z)<10
	for i in fireflies.multimesh.instance_count:
		var x=fposmod(i*63.8+sin(t*.62+i)*21,1610.)
		var y=fposmod(i*143.4+t*(14+fmod(i,7)*5),950.)-20
		var size=.024+.018*sin(i*4.1+t*2.52)
		if not lobby:
			var course:Course=courses[i%2]
			# Broadly separated depth bands. Most of the faster flecks are
			# out at the banks, beyond the central path of the bullets.
			var close=i%5==0
			var layer=3.19+.41*(i%4) if close else .72+.20*(i%7)
			var stage_y=fposmod(i*137.7+course.view.x*layer,1280.)-657.
			var ground_x=fposmod(i*133.237,987.)-493.+31.*sin(t*.88+i)
			if close:
				ground_x=(1. if (i/2)%2 else -1.)*(225.+106.*sin(i*2.77))
				size*=.77
			var dot_pos=course.project(Vector2(ground_x,stage_y-course.view.x*layer),layer)
			if not course.soft and course.count>0:
				var wind_dir=dot_pos-course.footprint
				if wind_dir.length_squared()<28224.:
					dot_pos+=wind_dir.normalized()*(1.-smoothstep(.0,168.,wind_dir.length()))*102.*course.force[0]
			x=clampf(dot_pos.x,-1.,801.)+800.*course.side
			y=dot_pos.y
			size*=course.gain*smoothstep(5.,81.,minf(dot_pos.x,800.-dot_pos.x))
		var tr=Transform3D(Basis(Vector3.BACK,t+i).scaled(Vector3(size*.76,size*1.7,size)),world(Vector2(x,y),-1.8))
		fireflies.multimesh.set_instance_transform(i,tr)
