extends Node3D
## A continuous waterfront assembled from true 3D buildings. Lots are
## addressed by survey station on the river. Both pilots see the same
## buildings even as they cross them from different heights.
const Markers=preload("res://rift/stages/landmarks.gd")
const Course=preload("res://rift/stages/course.gd")
const F=preload("res://rift/presentation/form.gd")
const SKY=preload("res://rift/stages/river_light.res")
const INK=preload("res://rift/stages/street.gdshader")
const CAUSTICS=preload("res://rift/stages/waterlight.gdshader")
const Quay=preload("res://rift/stages/quay.gd")
const River=preload("res://rift/stages/river.gd")
const FORMS=[
	preload("res://rift/stages/waterhall.res"),preload("res://rift/stages/bookshop.res"),
	preload("res://rift/stages/teahouse.res"),preload("res://rift/stages/jetty.res"),
	preload("res://rift/stages/moonbridge.res"),preload("res://rift/stages/sampan.res"),
	preload("res://rift/stages/willow.res"),preload("res://rift/stages/pavilion.res"),
	preload("res://rift/stages/crabapple.res"),preload("res://rift/stages/moon_gate.res"),
	preload("res://rift/stages/rock_pine.res"),preload("res://rift/stages/stone_lamp.res")]
enum { HALL, SHOP, TEA, JETTY, BRIDGE, BOAT, WILLOW, PAVILION, PLUM, GATE, PINE, LIGHT, BRIDGE_LIGHT }
# Each shore has its own rhythm. Rows are survey distance, form, setback
# from that bank (negative is out on the water), scale and yaw in degrees.
# Long open reaches alternate with shops, stairs and riverside gardens.
const WEST=[
	[76,SHOP,34,.84,3],[288,TEA,52,.97,-6],[510,HALL,35,1.06,4],
	[736,JETTY,19,1.13,-9],[955,WILLOW,44,.98,14],
	[1450,BOAT,-48,.85,-13],[1700,WILLOW,53,.89,-19],
	[2036,PAVILION,97,.974,13],[2241,JETTY,37,.823,5],
	[2518,SHOP,116,.75,-17],[2685,SHOP,87,.89,0],[2889,HALL,89,.98,-8],
	[3360,WILLOW,113,.94,14],[3691,BOAT,-43,.84,7],[3910,JETTY,14,.99,5],
	[4310,TEA,46,1.11,-8],[4556,SHOP,49,.89,6],[4762,WILLOW,53,.84,23],
	[5030,HALL,48,.99,2],[5259,TEA,65,1.03,-7],[5492,SHOP,43,.90,0],
	[5790,JETTY,14,1.04,4],[6254,PAVILION,97,.94,-17],
	[6467,WILLOW,70,.868,37],[6950,BOAT,-45,.74,8],
	[7520,TEA,26,1.04,6],[7760,HALL,52,.984,-8],[7961,JETTY,17,.96,4],
	[8370,WILLOW,19,.87,-12],[8658,BOAT,-39,.73,-7],
	[9030,SHOP,82,.85,14],[9226,HALL,102,1.07,1],[9480,TEA,99,.963,-1],
	[9719,HALL,98,1.03,-2],[10018,JETTY,45,1.2,3],
	[10783,WILLOW,54,.964,-27],[11041,WILLOW,37,.77,8],
	[11311,PAVILION,62,1.158,22],[11620,JETTY,18,.991,-4],
	[11872,BOAT,-36,.82,9]]
const EAST=[
	[183,WILLOW,39,1.03,-16],[416,BOAT,-44,.82,10],
	[800,PAVILION,63,1.09,19],[1012,JETTY,24,.84,-1],[1139,SHOP,151,.821,-13],
	[1331,SHOP,31,.961,4],[1527,HALL,43,1.003,-6],[1770,TEA,16,1.13,3],
	[1996,SHOP,17,.896,-9],[2360,WILLOW,25,1.18,-17],[2640,BOAT,-48,.74,8],
	[2994,JETTY,6,1.08,7],[3390,TEA,34,1.15,4],[3632,SHOP,47,.94,1],
	[3850,HALL,49,.974,-7],[4190,PAVILION,72,1.07,-19],
	[4574,BOAT,-38,.75,6],[4928,BOAT,-35,.798,-12],
	[5403,WILLOW,45,1.02,41],[5670,HALL,49,.89,-12],
	[6339,JETTY,21,1.07,8],[6690,HALL,10,.99,1],[6932,TEA,24,1.061,-8],
	[7140,SHOP,17,.768,5],[7460,WILLOW,58,.851,21],[7680,BOAT,-37,.78,-4],
	[8141,SHOP,58,.986,-10],[8360,HALL,32,1.05,3],[8580,SHOP,42,.93,1],
	[8760,JETTY,23,.99,15],[9154,WILLOW,15,.999,23],[9600,BOAT,-51,.86,13],
	[10174,PAVILION,23,1.16,-2],[10643,SHOP,79,.92,-6],[10865,TEA,46,1.05,5],
	[11144,WILLOW,43,.869,-20],[11430,BOAT,-43,.805,4],
	[11773,HALL,36,1.02,-10],[11989,SHOP,70,.82,5],[12137,JETTY,14,.942,-11]]
# Little gardens, moon doors and stone lamps are placed in the breaks
# between long facades. Tree roots sit on land, pads begin in the shallows.
const GARDEN_W=[
	[249,LIGHT,-7,.72,1],[618,LIGHT,-2,.73,5],[831,PINE,24,.62,12],
	[1029,PLUM,104,.92,-23],[1082,LIGHT,-6,.82,-7],[1168,GATE,65,.91,0],
	[1459,PINE,21,.84,-8],[1572,GATE,128,.95,11],[1832,LIGHT,-1,.61,-4],
	[2373,PLUM,44,.97,13],[2655,LIGHT,1,.836,-12],[2959,PINE,8,.61,12],
	[3190,GATE,77,.89,5],[3265,LIGHT,-4,.71,3],[3618,PLUM,42,1.23,20],
	[3715,GATE,117,.773,11],[3834,LIGHT,-3,.64,31],[4123,PINE,48,.83,-13],
	[4482,LIGHT,1,.79,9],[4876,PLUM,41,.86,-28],[5306,LIGHT,-5,.68,-8],
	[5619,PINE,22,.71,6],[5967,PLUM,84,.873,7],[6101,LIGHT,4,.78,5],
	[6678,GATE,73,1.12,15],[6741,LIGHT,-7,.68,10],[6904,PINE,6,.89,-21],
	[7211,PLUM,71,.94,-26],[7322,LIGHT,3,.8,4],[7624,LIGHT,-1,.68,11],
	[8147,PINE,1,1.12,15],[8263,GATE,118,.9,7],[8587,LIGHT,-9,.7,-4],
	[8794,PLUM,67,1.11,9],[9180,LIGHT,2,.7,5],[9803,PLUM,101,.79,-22],
	[10200,PINE,26,.67,-12],[10464,GATE,64,.84,0],[10552,LIGHT,-9,.92,14],
	[10908,PLUM,54,.92,-4],[11475,LIGHT,-6,.7,-12],[11819,PLUM,87,.94,3],
	[12093,PINE,22,.79,21]]
const GARDEN_E=[
	[52,LIGHT,-2,.86,-17],[418,GATE,113,.864,-2],[586,PINE,16,.83,15],
	[901,PLUM,147,.9,12],[1105,LIGHT,-8,.69,-3],[1226,PLUM,28,.86,17],
	[1634,LIGHT,-8,.61,-2],[2159,GATE,69,1.1,-12],[2207,PINE,11,.69,-6],
	[2627,PLUM,29,.88,15],[2681,LIGHT,-11,.783,2],[2820,PINE,39,1.14,12],
	[3109,PLUM,36,.96,17],[3251,LIGHT,-4,.71,14],[3572,LIGHT,-4,.68,-9],
	[4015,PINE,24,.84,18],[4384,PLUM,111,.92,14],[4584,GATE,102,.89,-4],
	[4795,LIGHT,-6,.94,7],[4931,PINE,12,.97,2],[5246,PLUM,85,.98,21],
	[5829,LIGHT,-2,.82,-26],[5987,GATE,96,.96,-7],[6112,PINE,16,.74,-15],
	[6454,LIGHT,2,.84,11],[6576,PLUM,84,.98,6],[6885,LIGHT,-8,.73,1],
	[7331,PLUM,104,.87,-13],[7719,PINE,33,.83,-11],[7975,LIGHT,-3,.76,-22],
	[8487,LIGHT,-6,.8,-7],[8964,PLUM,55,1.01,-9],[9435,GATE,67,.93,-7],
	[9594,PINE,8,1.12,21],[9919,LIGHT,-6,.88,6],[10357,PINE,27,.78,2],
	[10548,PLUM,61,1.02,14],[10782,LIGHT,1,.79,-2],[11353,PLUM,64,1.07,8],
	[11519,GATE,72,.89,-8],[11566,LIGHT,-4,.87,9],[11663,PINE,14,.69,-9]]
# Conservative vertical, longitudinal and lateral bounds for culling.
const TOP=[194.,139.,194.,102.,79.,88.,208.,222.,201.,131.,132.,79.]
const EXTENT=[120.,105.,141.,82.,42.,139.,124.,119.,114.,128.,132.,107.]
const INWARD=[77.,69.,83.,52.,187.,71.,173.,119.,136.,61.,161.,109.]
const DEEP=[193.,169.,217.,124.,0.,0.,113.,226.,126.,57.,126.,56.]
const PERIOD=River.LENGTH
var lots:Array[Vector4]=[]
var styles:Array[Vector4]=[]

func _site(d:float,kind:int,front:float,size:float,yaw:float):
	var shade=.70+.44*fposmod(d*.10218,1.)
	var lamp=.52+.73*fposmod(d*.2214,1.)
	lots.append(Vector4(kind,front,d,size))
	styles.append(Vector4(cos(yaw),sin(yaw),shade,lamp))

func _survey():
	for side in [-1.,1.]:
		for entry in (WEST+GARDEN_W if side<0. else EAST+GARDEN_E):
			var edge=River.banks(entry[0])
			var x=(edge.x if side<0. else edge.y)+side*entry[2]
			_site(entry[0],entry[1],x,entry[3],deg_to_rad(entry[4]))
	for crossing in River.BRIDGES:
		var edge=River.banks(crossing)
		_site(crossing,BRIDGE,(edge.x+edge.y)*.5,(edge.y-edge.x+58.)/300.,.0)

	_rear_lanes()

func _rear_lanes():
	# Courtyard rooms set back behind the canal. Leave roofless gardens
	# between neighbourhoods rather than projecting buildings onto a plane.
	var front_count=lots.size()
	for side in [-1.,1.]:
		var rng=RandomNumberGenerator.new()
		rng.seed=813 if side<0 else 5448
		var d=rng.randf_range(42.,134.)
		while d<PERIOD-83.:
			var k=[SHOP,HALL,TEA,SHOP,PLUM,PAVILION,HALL][rng.randi_range(0,6)]
			var size=rng.randf_range(.71,.97)
			var yaw=rng.randf_range(-.36,.315)
			var setback=absf(River.banks(d)[0 if side<0 else 1])+98.
			for i in front_count:
				var a=lots[i]
				if a.x==BRIDGE or a.x==BOAT or signf(a.y)!=side:continue
				var gap=absf(fposmod(a.z-d+.5*PERIOD,PERIOD)-.5*PERIOD)
				if gap>EXTENT[int(a.x)]*a.w*.79+EXTENT[k]*size*.81:continue
				var limit=absf(a.y)+DEEP[int(a.x)]*a.w*.823
				setback=maxf(setback,limit)
			var x=setback+INWARD[k]*size*.86+rng.randf_range(12.,39.)
			_site(d,k,side*x,size,yaw)
			d+=rng.randf_range(176.,249.)+(.0 if rng.randf()<.867 else 114.)

var sets=[]
var inks=[]
var walls=[]
var returns=[]
var live=[0,0]

func _init():
	_survey()
	for j in 2:
		var mat=ShaderMaterial.new()
		mat.shader=INK
		mat.set_shader_parameter("botany",preload("res://rift/stages/leaf.gd").tips())
		mat.set_shader_parameter("radiance",SKY.volume())
		inks.append(mat)
		var edge=ShaderMaterial.new()
		edge.shader=Quay.INK
		edge.set_shader_parameter("banks",River.texture())
		edge.set_shader_parameter("cuts",Quay.openings(WEST,EAST,JETTY,WILLOW))
		walls.append(F.put(self,Quay.make(),edge,Vector3.ZERO))
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=F.primitive("quad")
		mm.instance_count=lots.size()
		mm.visible_instance_count=0
		for j2 in lots.size():mm.set_instance_transform(j2,Transform3D.IDENTITY)
		var light=MultiMeshInstance3D.new()
		light.multimesh=mm
		light.custom_aabb=AABB(Vector3(-10.,-9.,-16.),Vector3(20.,16.,32.))
		light.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var water=ShaderMaterial.new()
		water.shader=CAUSTICS
		water.set_shader_parameter("radiance",SKY.volume())
		water.set_shader_parameter("banks",River.texture())
		water.render_priority=-11
		light.material_override=water
		add_child(light)
		returns.append(light)
		var buildings=[]
		for i in lots.size():
			var lot=lots[i]
			var n=F.put(self,FORMS[int(lot.x)],mat,Vector3.ZERO)
			n.set_instance_shader_parameter("style",styles[i])
			if lot.x==BRIDGE:
				var marker=F.put(n,Markers.make(1),mat,Vector3.ZERO)
				marker.set_instance_shader_parameter("style",Vector4(1.,.0,1.,1.))
			n.visible=false
			buildings.append(n)
		sets.append(buildings)

func _lamps(route:Course,model:int,place:Vector4,style:Vector4,wind:Vector2):
	if not route.active or route.soft or route.altitude>=.831:return
	for source in SKY.emitters[model]:
		var p=Vector3(source.x,source.y,source.z)
		if model==BOAT:
			var tilt=.034*sin(route.clock*2.72+place.x)+wind.x*.146
			p=p.rotated(Vector3.BACK,tilt)
			p.y+=.013*sin(route.clock*3.51+place.x)+wind.y*.038
		var x=place.x+place.z*100.*place.w*(p.x*style.x+p.z*style.y)
		var row=place.y+70.710678*place.w*(p.z*style.x-p.x*style.y)
		var center=route.space(x,row,p.y*70.710678*place.w)
		route.lamplight(center,minf(.83,.396*source.w))

func flow(route:Course):
	var lane=route.side
	var mat=inks[lane]
	var plot=sets[lane]
	var exposure=1. if route.touring else (.515 if route.soft else .59)
	var cover=(.9-.69*(1.-route.gain))*exposure
	if route.step==0:cover=.88*exposure
	var mm:MultiMesh=returns[lane].multimesh
	walls[lane].visible=not (route.touring and lane==1)
	for layer in [mat,returns[lane].material_override,walls[lane].material_override]:
		layer.set_shader_parameter("lens",Vector4(route.pitch.x,route.pitch.y,route.view.z,route.bend.x))
		layer.set_shader_parameter("night",Vector4(route.clock,lane,route.altitude,cover))
	var d=route.view.x
	for layer in [returns[lane].material_override,walls[lane].material_override]:
		layer.set_shader_parameter("travel",Vector4(d,route.view.w,route.bend.z,route.bend.w))
	live[lane]=0
	for i in lots.size():
		var lot:Vector4=lots[i]
		var row=fposmod(d-lot.z+.5*PERIOD,PERIOD)-.5*PERIOD
		var node:MeshInstance3D=plot[i]
		node.visible=absf(row)<921. and not (route.touring and lane==1)
		if not node.visible:continue
		var front=lot.y
		var x=front+route.line(row)
		var h=.0
		var size=lot.w*(1. if lot.x==BRIDGE else .886)
		var extent=size*(EXTENT[int(lot.x)]+32.)
		var top=size*TOP[int(lot.x)]
		var max_y=route.space(.0,row+extent,h).y
		var min_y=route.space(.0,row-extent,h+top).y
		var inside=absf(x)-INWARD[int(lot.x)]*size
		if max_y< -70. or min_y>968. or inside*route.scale_at(row-extent)>466.:
			node.visible=false
			continue
		mm.set_instance_custom_data(live[lane],Color(x,row,lot.x+.45*styles[i].y,size))
		live[lane]+=1
		var wind=route.leaf_gust(Vector2(front,row-route.view.x))
		var place=Vector4(x,row,1. if lot.x==BRIDGE else signf(lot.y),size)
		_lamps(route,int(lot.x),place,styles[i],wind)
		node.set_instance_shader_parameter("place",place)
		node.set_instance_shader_parameter("pier",Vector4(h,wind.x,wind.y,lot.x))
		if lot.x==BRIDGE:
			var lamps=node.get_child(0)
			lamps.set_instance_shader_parameter("place",Vector4(x,row,1.,size))
			lamps.set_instance_shader_parameter("pier",Vector4(h+size*8.7,.0,.0,BRIDGE_LIGHT))
	mm.visible_instance_count=live[lane]
