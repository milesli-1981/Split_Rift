extends Node3D
## A masked paper attendant. All brides share one set of meshes. Only the
## wrist targets, head, body and stack need transforms per visible instance.
const D=preload("res://rift/game/duel.gd")
const Guide=D.Guide
const F=preload("res://rift/presentation/form.gd")
const PAINT=preload("res://rift/presentation/attendant.gdshader")
const MIST=preload("res://rift/presentation/ghost_mist.gdshader")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
const INTERVAL=roundi(D.R.CHARGE[D.R.BRIDE]/D.STEP)
const REACH=.245
static var models={}
static var ink:ShaderMaterial
var root_:Node3D
var head:MeshInstance3D
var body:MeshInstance3D
var sleeves=[]
var stack:MeshInstance3D
var haze:MeshInstance3D
var pin=Vector3.ZERO
var pose=Vector4.ZERO
var knot=Vector3.ZERO
var wrist_centre=Vector3.ZERO

# Horizontal sections described by height, radii and optional displaced centre.
# Pigment is constant per patch. UV.y carries a free-end weight for hanging silk.
class Loom:
	var surface=SurfaceTool.new()
	var cursor=0
	func _init():
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	func loft(rows:Array,dye:float,n=20,loose=false):
		var vs=PackedVector3Array()
		var base=cursor
		for row in rows:
			var dx=row[3] if row.size()>3 else .0
			var dz=row[4] if row.size()>4 else .0
			for j in n:
				var a=TAU*j/n
				var r=1.+(.055*cos(7.*a+.37) if dye in [0.,6.,7.] else .0)
				vs.append(Vector3(dx+sin(a)*row[1]*r,row[0],dz+cos(a)*row[2]*r))
		for k in rows.size():
			for j in n:
				var h=k*n+j
				var along=vs[mini(k+1,rows.size()-1)*n+j]-vs[maxi(0,k-1)*n+j]
				var tangent=vs[k*n+(j+1)%n]-vs[k*n+(j+n-1)%n]
				var normal=tangent.cross(along).normalized()
				if normal.length_squared()<.2:normal=Vector3.UP
				surface.set_normal(normal)
				surface.set_uv(Vector2(dye,1.-k/float(rows.size()-1) if loose else .0))
				surface.add_vertex(vs[h])
				cursor+=1
				if k==0:continue
				var a=base+h-n
				var b=base+(k-1)*n+(j+1)%n
				for ix in [a,a+n,b,b,a+n,b+n]:surface.add_index(ix)
	func bead(x:float,y:float,z:float,rx:float,ry:float,rz:float,dye:float,n=14):
		var rows=[]
		for k in 9:
			var a=lerpf(-1.565,1.565,k/8.)
			rows.append([y+ry*sin(a),rx*cos(a),rz*cos(a),x,z])
		loft(rows,dye,n)
	func finish()->ArrayMesh:
		return surface.commit()

# Domed chignon, parting, twin silk ties, pale painted face and brass studs.
static func _mask()->ArrayMesh:
	var m=Loom.new()
	m.bead(.0,.013,-.022,.123,.133,.109,1.,24)
	m.loft([[-.106,.012,.012,.0,.048],[-.097,.051,.041,.0,.044],
		[-.076,.081,.064,.0,.042],[-.044,.103,.079,.0,.037],
		[-.006,.113,.083,.0,.035],[.033,.111,.075,.0,.035],
		[.068,.094,.055,.0,.038],[.083,.067,.032,.0,.043],[.091,.005,.004,.0,.04]],4.,32)
	for d in [-1.,1.]:
		m.bead(.066*d,.074,.052,.063,.046,.05,1.)
		m.bead(.106*d,.009,.027,.023,.075,.037,1.)
		m.bead(.111*d,.098,-.012,.04,.035,.048,2.)
		m.bead(.118*d,.124,-.021,.049,.050,.052,1.)
		m.bead(.119*d,.101,.03,.027,.018,.024,2.)
		m.bead(.135*d,.099,.05,.012,.012,.012,5.,8)
		m.bead(.107*d,-.05,.043,.013,.017,.012,5.,8)
		m.loft([[-.117,.002,.002,.154*d,.012],[-.089,.012,.007,.14*d,.016],
			[-.024,.008,.009,.139*d,.005],[.051,.012,.008,.13*d,.011],[.109,.019,.014,.118*d,.018]],2.,8,true)
	return m.finish()

static func _coat()->ArrayMesh:
	var m=Loom.new()
	# The belt holds the pleats. Three uneven points dissolve into the wake.
	m.loft([[-.43,.003,.003,.081,-.073],[-.364,.036,.028,.056,-.04],
		[-.29,.082,.065,.014,-.027],[-.232,.097,.08],[-.171,.099,.082],
		[-.112,.077,.064],[-.068,.061,.056],[-.046,.062,.058]],6.,22,true)
	for d in [-1.,1.]:
		m.loft([[-.424+.049*d,.002,.002,.103*d,.025],[-.31,.023,.018,.101*d,.035],
			[-.25,.042,.028,.086*d,.038],[-.17,.036,.027,.072*d,.038],
			[-.102,.013,.015,.055*d,.028]],6.,10,true)
	m.loft([[-.109,.081,.075],[-.081,.067,.057],[-.052,.066,.059],
		[.012,.089,.082],[.057,.088,.069],[.084,.052,.046],[.09,.021,.027]],0.,24)
	m.loft([[-.079,.069,.068],[-.058,.071,.067],[-.045,.074,.068]],2.)
	m.loft([[-.052,.075,.069],[-.046,.075,.069]],5.)
	m.loft([[-.017,.009,.006,-.028,.068],[.013,.015,.009,.003,.083],
		[.062,.019,.012,.049,.052],[.08,.009,.008,.036,.046]],3.,8)
	m.loft([[.012,.012,.008,.003,.083],[.061,.018,.012,-.054,.056],[.078,.008,.009,-.036,.045]],3.,8)
	m.bead(.0,-.039,.079,.021,.024,.012,5.,10)
	for d in [-1.,1.]:
		m.loft([[-.256+.049*d,.002,.002,d*.071,.083],[-.178,.017,.005,d*.034,.108],
			[-.118,.013,.006,d*.028,.095],[-.049,.009,.006,.0,.072]],2.,8,true)
	return m.finish()

# Local +Y runs down the arm. The sleeve flares and rolls over a red lining.
static func _sleeve()->ArrayMesh:
	var m=Loom.new()
	m.loft([[-.019,.014,.014],[.012,.045,.046],[.063,.044,.059,.0,-.016],
		[.122,.053,.086,.0,-.041],[.167,.058,.097,.0,-.051],[.185,.055,.086,.0,-.044]],7.,18)
	m.loft([[.157,.059,.096,.0,-.05],[.17,.059,.099,.0,-.052]],3.,18)
	m.loft([[.17,.06,.098,.0,-.051],[.186,.056,.09,.0,-.045],
		[.19,.044,.076,.0,-.038],[.164,.032,.036,.0,-.017]],2.,18)
	m.loft([[.177,.036,.033],[.204,.031,.027],[.216,.025,.022]],0.,12)
	m.bead(.0,.221,.0,.025,.037,.025,3.,12)
	m.bead(.018,.219,.012,.014,.02,.011,3.,8)
	return m.finish()

static func _bundle()->ArrayMesh:
	var m=Loom.new()
	for j in 5:
		var a=.011*j
		var dx=.008*sin(3.7*j)
		m.loft([[a-.023,.002,.002,dx],[a-.022,.067,.068,dx],
			[a-.016,.069,.068,dx],[a-.015,.002,.002,dx]],8.,16)
	return m.finish()

func _init():
	name="PaperAttendant"
	basis=FACE
	if not ink:
		ink=ShaderMaterial.new()
		ink.shader=PAINT
		ink.render_priority=2
		models={"head":_mask(),"robe":_coat(),"arm":_sleeve(),"cash":_bundle()}
	root_=F.anchor(self)
	root_.scale=Vector3.ONE*Guide.SIZE
	body=F.put(root_,models.robe,ink,Vector3.ZERO)
	head=F.put(root_,models.head,ink,Vector3.ZERO)
	for j in 2:sleeves.append(F.put(root_,models.arm,ink,Vector3.ZERO))
	stack=F.put(root_,models.cash,ink,Vector3.ZERO)
	var veil=ShaderMaterial.new()
	veil.shader=MIST
	veil.render_priority=-3
	var plume=QuadMesh.new()
	plume.subdivide_width=21
	haze=F.put(root_,plume,veil,Vector3(.0,.0,-.065))
	for part in root_.get_children():part.extra_cull_margin=.43
	haze.extra_cull_margin=2.
	hide()

func follow(p:D.Pilot,tick:int,low:bool,portrait=false):
	visible=p.hp>0 and p.stun<.62
	if not visible:return
	pose=Guide.action(p,tick,INTERVAL)
	var t=tick*D.STEP+p.side*1.173
	var phase=p.guide_phase
	var side=-1. if portrait else 1.
	var c=side*cos(phase)
	var back=sin(phase)
	var pass_by=side*back
	var reach=Guide.palms(phase,pose)
	reach.x*=side
	knot=Guide.centre(p,tick,pose)
	knot.x*=side
	if portrait:
		knot.z=.38-1.31*back
	root_.position=knot
	pin=knot+reach*Guide.SIZE
	var active=maxf(pose.w,smoothstep(.0,.16,p.charge))
	var veil=Guide.visibility(p,pose)
	var wave=Vector4(t,pass_by,veil,active)
	var cloth=Vector4(pose.x,pose.y,pose.z,float(low))
	for part in root_.get_children():
		part.set_instance_shader_parameter("flight",wave)
		if part!=haze:part.set_instance_shader_parameter("ritual",cloth)
	haze.visible=not low
	if haze.visible:
		var curve=Vector4.ZERO
		var n=p.guide_wake.size()
		for k in 2:
			if n<2:break
			var age=mini(n-1,6+12*k)
			var past=p.guide_wake[n-1-age]
			if portrait:past.x*=-1.
			var q=Vector2(past.x-knot.x,past.y-knot.y)
			if not portrait and p.track.size()>age:
				q+=(p.track[p.at_age(age)]-p.pos)*Vector2(.008,-.008)
			q=q.limit_length(.34+.46*k)/Guide.SIZE
			curve[k*2]=q.x
			curve[k*2+1]=q.y
		haze.set_instance_shader_parameter("curve",curve)
		haze.set_instance_shader_parameter("banks",Vector2(.12-p.pos.x*.01,7.88-p.pos.x*.01)-Vector2.ONE*knot.x if not portrait else Vector2(-1.48,1.48)-Vector2.ONE*knot.x)
		haze.set_instance_shader_parameter("unit",Guide.SIZE)
	var lean=.236*pass_by+.091*sin(3.1*t)+.20*c*pose.x-.165*c*pose.y
	var turn=.62*c+.48*pass_by*(1.-pose.w)
	body.rotation=Vector3(.042+.225*pose.x-.21*pose.y,turn,-lean)
	head.position=body.basis*Vector3(.0,.156-.019*pose.x,.016)
	head.rotation=Vector3(.025+.34*pose.x-.445*pose.y+.073*sin(3.34*t),.84*turn+.143*sin(2.91*t),-.68*lean+.115*c)
	wrist_centre=Vector3.ZERO
	for i in 2:
		var d=-1. if i==0 else 1.
		var shoulder=body.basis*Vector3(d*.069,.041,.0)
		var open=(1.-maxf(pose.z,pose.y))*.01
		var target=reach+Vector3(d*(.042+open+.026*pose.y),-.024-.009*d*(1.-pose.z),-.039*d*c)
		var axis=target-shoulder
		var up=axis.normalized()
		var right=up.cross(Vector3.UP).normalized()
		var frame=Basis(right,up,right.cross(up)).scaled_local(Vector3(1.,axis.length()/REACH,1.))
		sleeves[i].transform=Transform3D(frame,shoulder)
		wrist_centre+=sleeves[i].transform*Vector3(.0,REACH,.0)*.5
	stack.visible=pose.z>.002
	if stack.visible:
		stack.position=reach
		stack.rotation=Vector3(.184-.103*pose.y,.3*t,-.079*c)
		stack.scale=Vector3(1.,maxf(.05,pose.z),1.)
