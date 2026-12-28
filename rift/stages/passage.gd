extends Node3D
## Each half has independent near-field travel. A separate, quieter layer
## keeps the props behind the pilots and the incoming fire.
const F=preload("res://rift/presentation/form.gd")
const ATM=preload("res://rift/stages/passage.gdshader")
const MODEL=[preload("res://rift/stages/egret.res"),preload("res://rift/stages/lantern.res"),preload("res://rift/stages/blossom.res"),preload("res://rift/stages/shackles.res"),preload("res://rift/stages/maple.res")]
const FACE=Basis(Vector3.RIGHT,-PI*.25)
# Local space pins in the maple and the lantern, respectively.
const KNOT=Vector3(1.61,.125,-.105)
const ROOT=Vector3(.129,-1.736,.06)
const CORD=Vector3(0.,1.71,0.)
const TINT=["79a4a8","303c57","316154","422c38"]
const O=preload("res://rift/presentation/ornament.gd")
const Markers=preload("res://rift/stages/landmarks.gd")
const Course=preload("res://rift/stages/course.gd")
const Hills=preload("res://rift/stages/highlands.gd")
static var common:ShaderMaterial
var stage:int
var props=[]
var light_rings={}
var depth=Vector2.ZERO
var curtain=Vector2.ZERO
var swings=PackedFloat32Array()
var lamps=PackedVector2Array()
var startled=Vector2.ZERO
var ribbons=Vector2.ZERO
var links=PackedVector4Array() # physical centre, yaw, height

func _init(index:int):
	stage=index
	if index==3:links.resize(4)
	if not common:
		common=ShaderMaterial.new()
		common.shader=ATM
	for j in [10,16,12,8][stage]:
		var kind=4 if stage==1 and j>=8 else stage
		var mesh=Markers.make(3) if index==3 and j>=4 else MODEL[kind]
		var node=F.put(self,mesh,common,Vector3.ZERO)
		node.set_instance_shader_parameter("air",Color(TINT[stage]))
		node.custom_aabb=AABB(Vector3(-13,-9,-12),Vector3(26,18,24))
		props.append(node)
		if kind==1:
			light_rings[j]=O.rune(self,Vector3.ZERO,Color("ff8535"),1.,0,.62)
			swings.append(.0)
			lamps.append(Vector2.ZERO)

# Treat every wing, branch and chain as a physical object. The socket
# fixes a single point in the model to the route's metre grid. Only the
# lens determines foreshortening. The ritual veil changes light, not size.
func _near(c:Course,j:int,base:Vector3,rot:Basis,size:float,pin:Vector3,kind:int,t:float,wind:Vector2):
	var n=props[j]
	var chain=kind==3 or kind==5
	var s=size
	var pt=c.space(base.x,base.y,base.z)
	n.visible=pt.y> -544. and pt.y<1460. and not (c.side==1 and c.touring)
	if chain:n.visible=n.visible and curtain[c.side]<.55
	if kind==1:light_rings[j].visible=n.visible
	if not n.visible:return
	var axes=rot.scaled(Vector3.ONE*s)
	n.transform=Transform3D(axes,-(axes*pin))
	var light=(.96 if kind==2 else .91)*(1.-.81*depth[c.side])*(1.-.65*curtain[c.side])
	var air=.116+.137*smoothstep(51.,537.,-base.y)+.075*c.altitude
	if kind==0:air+=.054-.118*wind.y
	n.set_instance_shader_parameter("current",Vector4(t,kind,air+.14*float(c.soft),light))
	n.set_instance_shader_parameter("weather",Vector3(wind.x,wind.y,c.side))
	n.set_instance_shader_parameter("lens",Vector4(c.pitch.x,c.pitch.y,c.view.z,c.bend.x))
	n.set_instance_shader_parameter("socket",base)
	if kind==1:
		var center=lamps[j]
		var h=base.z+n.position.y*70.710678
		var layer=-6.94+h*.0176
		var halo=light_rings[j]
		halo.position=Vector3((center.x+800.*c.side-800.)*.01,layer,(center.y-450.)*.01414213562+layer)+FACE.z*.348
		halo.scale=Vector3.ONE*s*3.035*c.scale_at(base.y,h)
		O.bright(halo,light*(.342+.048*sin(4.*t+j)+.14*wind.y)*smoothstep(.0,111.,minf(center.x,800.-center.x)))

func _flight(c:Course,t:float):
	var dir=1.-2.*c.side
	var u=fposmod(.09+.437*c.side+.108*t,1.)
	for i in 5:
		var rank=[0,1,-1,2,-2][i]
		var a=t+.387*i+c.side
		var s=.52+.08*cos(i*2.446)
		var x=dir*(1480.*(u-.5)-absf(rank)*73.)
		var y=-98.+(u-.31)*430.+rank*49.+65.*sin(.817*t+c.side)
		# The flock glides across the pass, banking and gaining height
		# under pressure. Its wings no longer turn to face the screen.
		var velocity=Vector2(dir*1480.*.108,.108*430.+65.*.817*cos(.817*t+c.side))
		var wind=c.gust(Vector2(x,y),.0,237.,signf(rank),velocity)
		startled[c.side]=maxf(startled[c.side],wind.y)
		var climb=.071+.033*cos(a*2.46)+.386*wind.y
		var bank=-.108-.162*sin(a*.76)+.383*wind.x
		var yaw=-.141+.107*sin(.817*t+c.side)-.38*dir*wind.x
		var rot=Basis(Vector3.UP,yaw+PI*c.side)*Basis(Vector3.BACK,climb)*Basis(Vector3.RIGHT,bank)
		var across=x+c.line(y)+wind.x*91.+dir*wind.y*29.
		var up=43.+9.6*sin(a*1.666)+75.*wind.y
		var base=Vector3(across,y+22.-39.*wind.y,up)
		_near(c,i+5*c.side,base,rot,s*.813,Vector3.ZERO,0,a,wind)

const BOUGHS=Course.River.BOUGHS

func _lamp(c:Course,j:int,t:float):
	# The curved maple bough carries a real suspension point. Thread, ribs,
	# paper shade and reflected light all pivot around that same point.
	var lane=c.side
	var row=Course.River.LENGTH
	var branch:Vector4
	for bough in BOUGHS[j%4]:
		var y=fposmod(c.view.x-bough.x+.5*Course.River.LENGTH,Course.River.LENGTH)-.5*Course.River.LENGTH
		if absf(y)<absf(row):
			row=y
			branch=bough
	if row< -938. or row>894. or (c.touring and lane==1):
		props[j].visible=false
		props[j+8].visible=false
		light_rings[j].visible=false
		swings[j]=.0
		lamps[j]=Vector2(-800.,-900.)
		return
	var dir=-signf(branch.y)
	var edge=Course.River.banks(branch.x)
	var root_x=(edge.x if dir>0 else edge.y)+branch.y
	var size=branch.z*.914
	var limb=Basis(Vector3.UP,.17*sin(branch.x))*Basis(Vector3.BACK,dir*branch.w)
	if dir<0:limb=limb*Basis(Vector3.UP,PI)
	var arm=limb*(KNOT-ROOT)
	var reach=(.759+CORD.y*size)/arm.y
	var pivot=Vector3(root_x+c.line(row),row,-1.)+Vector3(arm.x*100.,arm.z*70.710678,arm.y*70.710678)*reach
	var at=Vector2(pivot.x-c.line(pivot.y),pivot.y-c.view.x)
	var wind=c.gust(at,1.,258.,dir)
	var natural=.069*sin(t*2.44+branch.x)-.032*sin(t*4.58+branch.y)
	var angle=natural+wind.x*.996
	# The branch is supported by its trunk on the bank. The pendulum
	# cannot alter any component of the trunk or the position of the hook.
	var swing=Basis(Vector3.BACK,angle)*Basis(Vector3.RIGHT,-.13*wind.y)
	var offset=-(swing*CORD)*size
	var center=c.space(pivot.x+offset.x*100.,pivot.y+offset.z*70.710678,pivot.z+offset.y*70.710678)
	swings[j]=angle
	lamps[j]=center
	_near(c,j+8,pivot,limb,reach,KNOT,4,t+2.79*j,wind)
	_near(c,j,pivot,swing,size,CORD,1,t+2.79*j,wind)
	# The closest lamp can briefly throw a warm edge across the robe.
	if c.count>0:
		c.lamplight(center,.88)
		c.activity.z=maxf(c.activity.z,wind.y)

func _bank(c:Course,j:int,t:float):
	var entry=Hills.TREES[j%6]
	var site=Hills.station(c,entry)
	if absf(site.y)>990. or (c.touring and c.side==1):
		props[j].visible=false
		return
	var dir=-signf(entry[1])
	var joint=Hills.graft(site,entry)
	var s=entry[3]*.746
	var anchor=Vector2(joint.x-c.line(joint.y)+dir*119.*s,joint.y-c.view.x)
	var wind=c.gust(anchor,1.,271.,dir)
	var angle=dir*(.196*cos(entry[0]*.087)+.092)
	var rot=Basis(Vector3.UP,deg_to_rad(entry[4]))*Basis(Vector3.BACK,angle)
	if dir<0.:rot=rot*Basis(Vector3.UP,PI)
	_near(c,j,joint,rot,s,Vector3(-.082,.018,.008),stage,t+2.816*j,wind)
	c.activity.z=maxf(c.activity.z,wind.y)

func _chain(c:Course,j:int,t:float):
	# The centre of each span and both stone bases live at a fixed station.
	# The wind can deflect the fabric, never the ground or the metal.
	var run=Course.BASALT_RUN
	var mark=456. if j%2==0 else run+672.
	var row=fposmod(mark-c.offset-Course.PIVOT.y+c.view.x+run,2.*run)-run
	var angle=.279 if j%2 else -.254
	var yaw=Basis(Vector3.UP,angle)
	var outside=maxf(.0,Markers.POST_SPAN*100.*cos(angle)-c.section.x)
	var base=c.section.y-sqrt(c.section.y*c.section.y-outside*outside)
	var height=(Markers.RING_HEIGHT*100.+base)*.70710678
	var center=Vector3(.0,row,height)
	links[j]=Vector4(.0,row,angle,height if curtain[c.side]<.55 and c.active else .0)
	var wind=Vector2.ZERO
	var knots=Vector3.ZERO
	for k in 3:
		var x=[-2.34,-.36,2.16][k]
		var tie=yaw*Vector3(x,.031*x*x,.03*sin(x*1.4))
		var knot_row=row+70.710678*tie.z
		var anchor=Vector2(tie.x*100.-c.line(knot_row),knot_row-c.view.x)
		var gust=c.gust(anchor,1.,193.,signf(x))
		knots[k]=gust.x
		if gust.y>wind.y:wind=gust
	ribbons[c.side]=maxf(ribbons[c.side],wind.y)
	for n in [j,j+4]:
		var kind=3 if n==j else 5
		_near(c,n,center,yaw,1.,Vector3.ZERO,kind,t+1.49*j,wind)
	props[j].set_instance_shader_parameter("knots",knots)
	c.activity.z=maxf(c.activity.z,wind.y)

func flow(t:float,courses:Array):
	startled=Vector2.ZERO
	ribbons=Vector2.ZERO
	for c in courses:
		var time_=c.clock if c.step>0 else t
		if stage==0:_flight(c,time_)
		elif stage==1:
			for j in range(c.side*4,c.side*4+4):_lamp(c,j,time_)
		elif stage==2:
			for j in range(c.side*6,c.side*6+6):_bank(c,j,time_)
		else:
			for j in range(c.side*2,c.side*2+2):_chain(c,j,time_)
