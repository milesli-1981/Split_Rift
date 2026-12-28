extends Node3D
## A short lived wake in the terrain's coordinate system. Airborne droplets
## have a vertical parabola over a fixed landing spot. A seek can reconstruct
## the same crest, impacts and loose leaves without resimulating the scene.
const F=preload("res://rift/presentation/form.gd")
const Course=preload("res://rift/stages/course.gd")
const Leaf=preload("res://rift/stages/leaf.gd")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
const WATER=Color(.46,.823,1.)
const PEARL=Color(.77,.95,1.07)
const SKY=Color(.749,.902,.99)
const GOLD=Color(1.,.774,.35)
const EMBER=Color(1.13,.26,.056)
const WIDE=68
const LEAVES=90
const SPRAY=256
var c:Course
var strip:MeshInstance3D
static var rails:ArrayMesh
var path=PackedVector4Array()
var film:ShaderMaterial
var foam:MultiMesh
var flecks:MultiMesh
var mist_count=0
var leaf_count=0
var water_count=0
var ring_count=0
var firelight=Vector4.ZERO
var vent_count=0
var start_x=.0
var cloud=false
var rendered_tick=-1
var rendered_gain=-1.
var rendered_soft=false

func _init(route:Course):
	c=route
	start_x=c.side*800.-800.
	cloud=c.level==0
	foam=_batch(F.primitive("quad"),SPRAY,preload("res://rift/stages/spray.gdshader"),-12)
	if not cloud:
		flecks=_batch(Leaf.make(c.level==1),LEAVES,preload("res://rift/stages/leaves.gdshader"),-11)
	if c.level<=1:
		if not rails:rails=_rails()
		path.resize(WIDE+4)
		film=ShaderMaterial.new()
		film.shader=preload("res://rift/stages/ripples.gdshader")
		film.render_priority=-14
		film.set_shader_parameter("lane",float(c.side))
		film.set_shader_parameter("cloud",cloud)
		if not cloud:film.set_shader_parameter("banks",Course.banks())
		strip=F.put(self,rails,film,Vector3.ZERO)
		strip.hide()

func _batch(shape:Mesh,limit:int,ink:Shader,priority:int)->MultiMesh:
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.use_colors=true
	mm.mesh=shape
	mm.instance_count=limit
	mm.visible_instance_count=0
	mm.custom_aabb=AABB(Vector3(-9.,-5.,-14.),Vector3(18.,10.,27.))
	var mat=ShaderMaterial.new()
	mat.shader=ink
	mat.render_priority=priority
	mat.set_shader_parameter("lane",float(c.side))
	var node=MultiMeshInstance3D.new()
	node.multimesh=mm
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return mm

func _point(p:Vector2,h:float)->Vector3:
	return Vector3((start_x+p.x)*.01,h,(p.y-450.)*.01414213562+h)

func _billboard(pt:Vector2,height:float,size:Vector2,angle:float,tint:Color,k:float,u:float,seed:float,strength:float):
	if strength<.009 or mist_count>=SPRAY:return
	var mid=_point(pt,-1.61)+Vector3.UP*height
	if pt.x< -91. or pt.x>891. or pt.y-height*70.71>1020. or pt.y< -129.:return
	var cosine=cos(angle)
	var sine=sin(angle)
	var rot=Basis((FACE.x*cosine+FACE.y*sine)*(.01*size.x),(FACE.y*cosine-FACE.x*sine)*(.01*size.y),FACE.z)
	var frame=Transform3D(rot,mid)
	foam.set_instance_transform(mist_count,frame)
	foam.set_instance_color(mist_count,tint)
	foam.set_instance_custom_data(mist_count,Color(k,u,seed,strength*c.gain))
	mist_count+=1
	if k==.0:ring_count+=1
	if k==1. and c.level==1:water_count+=1

func _leaf(p:Vector2,rise:float,angle:float,flip:float,size:float,tint:Color,alpha:float):
	if leaf_count>=LEAVES or p.x< -42. or p.x>842. or p.y-70.71*rise>942. or alpha<.014:return
	var rot=FACE*Basis(Vector3.BACK,angle)*Basis(Vector3.UP,flip)*Basis(Vector3.RIGHT,.49*sin(flip*1.42))
	var at=_point(p,-1.69)+Vector3.UP*rise
	flecks.set_instance_transform(leaf_count,Transform3D(rot.scaled_local(Vector3.ONE*size*.01),at))
	flecks.set_instance_color(leaf_count,tint)
	flecks.set_instance_custom_data(leaf_count,Color(.0,.0,.0,alpha*c.gain))
	leaf_count+=1

func _wing(n:int)->Vector2:
	var path=c.track[n]-c.track[mini(c.count-1,n+4)]
	return Vector2(1.,clampf(path.x*.032,-.93,.93)).normalized()

# The topology never changes. A vertex stores its edge, age in ticks and
# wing. The two crests share one draw and one bounded flight history.
static func _rails()->ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at=0
	for d in [-1.,1.]:
		for i in range(0,WIDE,2):
			st.add_vertex(Vector3(.0,i,d))
			st.add_vertex(Vector3(1.,i,d))
			if i>0:
				for index in [-2,-1,0,0,-1,1]:st.add_index(at+index)
			at+=2
	var result=st.commit()
	result.custom_aabb=AABB(Vector3(-9.,-4.,-16.),Vector3(18.,8.,32.))
	return result

func _crests():
	strip.visible=c.count>=4
	if not strip.visible:return
	var any=cloud
	for i in range(0,mini(c.count,WIDE+4),2):
		path[i]=Vector4(c.track[i].x,c.track[i].y,c.force[i],c.wet[i])
		if c.force[i]*c.wet[i]>.01:any=true
	strip.visible=any
	if not any:return
	film.set_shader_parameter("flight",path)
	film.set_shader_parameter("view_state",c.view)
	film.set_shader_parameter("section",c.section)
	film.set_shader_parameter("bend",c.bend)
	film.set_shader_parameter("level",Vector4(c.step,c.count,c.gain,.52 if c.soft else .94))

static func _unit(n:int)->float:
	return float(((n*1664525+1013904223)^(n*1249))%65521)/65521.

func _water(i:int,n:int,force:float):
	var age=i/60.
	var root=c.track[i]
	var a=_unit(n*351+89)
	var b=_unit(n*183+11)
	var e=_unit(n*99+71)
	var d=1. if n%2 else -1.
	var normal=_wing(i)*d
	if n%17==2:
		var ring=(27.+age*(88.+31.*a))*c.zoom
		var gain=.38*force*(1.-smoothstep(.085,.93,age))
		_billboard(c.project(root),.0,Vector2(ring,ring*.34),.0,WATER,.0,age,a*13.,gain)
	if n%4==1 and age<.312:
		for k in 3:
			var rnd=_unit(n*313+k*5172+133)
			var pos=root+normal*(8.+17.*rnd+(56.+83.*b)*age)+Vector2((a-.5)*15.,19.*rnd)
			var rise=sin(age*10.)*(.11+.26*rnd)
			var size=(6.+7.*age+8.*rnd)*c.zoom
			_billboard(c.project(pos),rise,Vector2(size,size*.81),d,PEARL,2.,age,rnd*6.,force*(1.-age*2.7))
	if n%3==0 and age<.52:
		var pt=root+normal*(12.+89.*age)+Vector2(4.*b,12.*e)
		var u=age/.52
		_billboard(c.project(pt),.15+.24*sin(u*PI),Vector2(53.+u*44.,28.+u*37.),.14*d,SKY,2.,u,a*11.,force*.56*(1.-u))
	# The wide stream is accompanied by smaller drops at different speeds.
	for j in (1 if c.soft else 2):
		var far=1. if j==0 else .58
		var duration=(.245+a*.371)*(.54+.46*force)*far
		var u=age/duration
		var speed=48.+67.*b
		var end=root+normal*(9.+speed*force*far)+Vector2(.0,far*(e*69.-19.))
		if u>=1.:
			var splash=(age-duration)/.421
			if splash<1. and j==0 and n%3==1:
				var water=Course.channel(end)
				var w=(12.+splash*64.)*c.scale_at(end.y+c.view.x)
				_billboard(c.project(end),.0,Vector2(w,w*.33),.0,PEARL,.0,splash,b*7.,water*force*.75*(1.-splash))
			continue
		var h=duration*duration*12.94*u*(1.-u)
		var v=Vector2(d*speed*far,25.+(2.*u-1.)*duration*duration*841.)
		var pt=root.lerp(end,u)+normal*6.3
		var diameter=(1.35+2.82*e)*far*c.scale_at(pt.y+c.view.x)
		var angle=atan2(v.x,v.y)
		var energy=force*smoothstep(.0,.078,u)*(.55+.45*b)
		_billboard(c.project(pt),h,Vector2(diameter,diameter*(1.34+1.91*absf(u-.5))),angle,PEARL,1.,u,b,energy)

func _billows(i:int,n:int,force:float):
	var t=i/60.
	var a=_unit(n*729+3)
	var b=_unit(n*237+11)
	var d=1. if n%2==0 else -1.
	var p=c.track[i]+_wing(i)*d*(18.+t*(68.+a*87.)+22.*sin(t*6.4))
	var size=68.+66.*a+93.*t
	var u=t/1.31
	var density=(.26+.62*force)*sin(PI*clampf(u,.0,1.))*(.61+.3*b)
	var h=.58+.38*sin(u*5.5+b)
	_billboard(c.project(p),h,Vector2(size,size*(.51+b*.36)),d*(.12+u),SKY,2.,u,b*9.,density)
	if force>.091 and n%5==0:
		_billboard(c.project(p),h+.08,Vector2(16.,2.52),-.36*d-u,PEARL,1.,u,.0,.87*density)

func _ground_litter():
	# A sparse carpet of leaves, already present before a low pass. The
	# gust deforms this field locally in addition to lifting individual leaves.
	for j in range(0,36,2 if c.soft else 1):
		var row=fposmod(j*92.43+c.view.x,1186.)-648.
		var x=369.*sin(5.09*j+c.side)+cos(c.clock*1.61+j)*12.
		var pos=Vector2(x,row-c.view.x)
		if c.level==1 and Course.channel(pos)>.06:continue
		var point=c.project(pos)
		if point.x< -61. or point.x>861.:continue
		var gust=c.leaf_gust(pos)
		var angle=j*4.728+.61*c.clock+gust.x*3.94
		var tint=Color(.423,.613,.155) if c.level==2 else Color(.91,.253,.047)
		var rise=.24+.11*sin(c.clock*1.72+j)+gust.y*1.16
		var w=point+Vector2(83.*gust.x,39.*gust.y)
		_leaf(w,rise,angle,.54*c.clock+j+gust.y*4.,7.2+2.8*sin(j)+gust.y*5.,tint,.44+gust.y*.43)

func _lift(i:int,n:int,force:float):
	var t=i/60.
	var a=_unit(n*157+3)
	var b=_unit(n*733+11)
	var e=_unit(n*191+13)
	var u=t/(.87+.71*b)
	if u>=1.:return
	var d=1. if _unit(n*919+38)>.5 else -1.
	var yaw=6.28*b+d*u*6.61
	var radius=24.+(114.+a*83.)*(1.-exp(-u*3.58))*force
	var lift=sin(PI*u)
	var p=c.track[i]+_wing(i)*d*(radius+sin(yaw)*41.*lift)
	p.y+=(e-.43)*126.+54.*lift*cos(yaw)
	var energy=force*smoothstep(.0,.123,u)*(1.-smoothstep(.48,1.,u))
	var h=(.53+1.81*e)*lift*force
	if c.level==3:
		p.y-=72.*t
		var tint=EMBER.lerp(GOLD,e*.66)
		var sz=3.38+3.57*b
		_billboard(c.project(p),h,Vector2(sz,sz*(1.53+1.34*a)),yaw,tint,3.,u,.0,energy)
		if n%3==0:
			_billboard(c.project(p),h,Vector2(82.,57.),yaw,Color(.458,.222,.183),2.,u,a*13.,energy*.49)
			_leaf(c.project(p),h,yaw,yaw-b*1.8,5.+3.*e,Color(.205,.103,.067),energy*.93)
	else:
		var hue=Color(.91,.077,.019).lerp(Color(.987,.457,.073),b)
		if c.level==2:
			hue=Color(.217,.49,.093).lerp(Color(1.,.871,.152),b)
			if a>.81:hue=Color(.99,.723,.714)
		var size=(9.1+9.8*a)*(.7+.53*lift)
		if c.level==2 and a>.81:size*=.62
		_leaf(c.project(p),h,yaw+2.8*e,11.1*u+2.82*a,size,hue,energy)
		if c.level==2 and n%3==1:
			_billboard(c.project(p+Vector2(18.,22.)),h,Vector2(3.,6.),yaw,GOLD,1.,u,e,energy*.73)

# Fast, narrow ribbons of mist and glints near the lens. Their scroll is
# independent of the stick and never crosses the centre of the field.
const AIR=[Color(.52,.72,.85),Color(.264,.464,.666),Color(.55,.731,.624),Color(.646,.309,.175)]
func _edges():
	if c.soft:return
	for j in 16:
		var d=1. if j%2==0 else -1.
		var n=j+29*c.side
		var a=sin(17.31*n)*.5+.5
		var b=cos(8.31*n)*.5+.5
		var layer=2.94+1.55*a
		var y=fposmod(n*377.74+c.view.x*layer,1430.)-242.
		if y< -128. or y>1134.:continue
		var x=400.+d*(204.+166.*b+19.*sin(n+y*.0031))
		var pt=Vector2(x,y)
		var age=(y+242.)/1430.
		var length_=(134.+164.*a)*(.84+.26*c.wind)
		var veil=j%4<2
		var w=67.+78.*b if veil else 7.+8.*b
		var gain=(.079+.158*c.wind)*(.64+.36*b)
		var color=AIR[c.level] if veil else AIR[c.level].lightened(.51)
		_billboard(pt,.0,Vector2(w,length_),d*(.026+.073*b),color,4. if veil else 5.,age,n,gain)

# Small vents belong to particular painted pools, not to screen edges.
# XY is the UV of a lava pool. Z identifies the temple or the broken road.
const VENTS=[
	Vector3(.884,.202,.0),Vector3(.745,.336,.0),Vector3(.137,.554,.0),
	Vector3(.778,.788,.0),Vector3(.242,.738,.0),
	Vector3(.83,.211,1.),Vector3(.132,.558,1.),Vector3(.274,.409,1.),
	Vector3(.746,.624,1.),Vector3(.916,.785,1.)]

func _fumaroles():
	var run=Course.BASALT_RUN
	var zero=Course.PIVOT.y+c.offset
	for j in VENTS.size():
		var uv=VENTS[j]
		var y=uv.y*Course.BASALT_HEIGHT+uv.z*run-zero
		var row=fposmod(y+c.view.x+run,2.*run)-run
		if row< -556. or row>645.:continue
		var ground=Vector2((uv.x-.5)*Course.WIDTH,row-c.view.x)
		var pt=c.project(ground)
		vent_count+=1
		var air=c.gust(ground,1.,213.,signf(ground.x))
		var strength=.52+.33*air.y+.113*sin(c.clock*4.7+j*2.13)
		var dist=pt.distance_to(c.previous_point)
		var gain=strength*(1.-smoothstep(52.,202.,dist))*(1.29-.49*c.altitude)*c.gain
		if gain>firelight.w:
			firelight=Vector4(start_x+pt.x*.01,(450.-pt.y)*.01,.0,gain)
		_billboard(pt,.0,Vector2(97.,45.),.0,EMBER,3.,.5,j,.26*strength)
		for m in (3 if c.soft else 10):
			var k=91*j+m+47
			var a=_unit(k*172)
			var b=_unit(k*743)
			var u=fposmod(c.clock*(.57+.41*a)+b,1.)
			var h=u*(.68+1.16*b+.81*air.y)
			var x=(a-.5)*(31.+29.*u)+sin(7.*u+13.*b)*4.+air.x*43.*u
			var pos=pt+Vector2(x,12.*cos(2.4*u+k))
			var fade=smoothstep(.0,.119,u)*(1.-smoothstep(.36,1.,u))
			if m%5==0:
				_billboard(pos,h,Vector2(57.,67.+56.*u),x*.014,Color(.38,.158,.103),2.,u,b*20.,.58*strength*fade)
			else:
				var w=1.07+1.92*a
				_billboard(pos,h,Vector2(w,w*1.87),.25*sin(k+6.*u),GOLD.lerp(EMBER,u),3.,u,b,fade*strength)

func draw_wake():
	# On a fast screen several renders can share the same fixed step.
	# Keep the uploaded batches until the next step or quality change.
	if c.step==rendered_tick and c.gain==rendered_gain and c.soft==rendered_soft:return
	rendered_tick=c.step
	rendered_gain=c.gain
	rendered_soft=c.soft
	visible=c.count>1 and c.gain>.014
	mist_count=0
	leaf_count=0
	ring_count=0
	water_count=0
	firelight=Vector4.ZERO
	vent_count=0
	if not visible:return
	if strip:_crests()
	_edges()
	if c.level==3:_fumaroles()
	if c.level in [1,2]:_ground_litter()
	for i in mini(c.count,96):
		var n=c.step-i
		var pressure=c.force[i]
		if c.level==3:pressure*=1.-.86*c.over_crater(c.track[i])
		if cloud:
			if n%(5 if c.soft else 3)==0:_billows(i,n,pressure)
			continue
		if pressure<.023:continue
		if c.level==1:
			if c.wet[i]>.027 and i<64 and (not c.soft or n%3==1):_water(i,n,pressure*c.wet[i])
			pressure*=1.-c.wet[i]
		var gap=5 if c.soft else (1 if c.level in [2,3] else 2)
		if pressure>.04 and n%gap==0 and (c.level!=2 or n%3!=0):_lift(i,n,pressure)
	foam.visible_instance_count=mist_count
	if flecks:flecks.visible_instance_count=leaf_count
