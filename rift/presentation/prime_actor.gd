extends Node3D
## A perspective stage for the swordsman's younger self. The camera has its
## own depth buffer, so the sword always occludes the correct shoulder.
const Trail=preload("res://rift/presentation/prime_trail.gd")
const Model=preload("res://rift/models/prime.glb")
const Motion=preload("res://rift/presentation/prime_motion.gd")
const Paint=preload("res://rift/presentation/prime.gdshader")
const Silk=preload("res://rift/presentation/prime_silk.gdshader")
const Hair=preload("res://rift/presentation/prime_hair.gdshader")
const Source=preload("res://rift/visions/prime.png")
const F=preload("res://rift/presentation/form.gd")

var wake:Trail
var camera:Camera3D
var pieces={}
var wardrobe=[]
var right:ShaderMaterial
var left:ShaderMaterial
var locks:ShaderMaterial
var tassel:ShaderMaterial
var hand:Transform3D
var nose:Vector3
var tip:Vector3
var knuckle:Vector3

func pigment(shader:Shader)->ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=shader
	wardrobe.append(mat)
	return mat

func _init():
	var costume=pigment(Paint)
	costume.set_shader_parameter("pigment",Source)
	right=pigment(Silk)
	left=pigment(Silk)
	left.set_shader_parameter("hand",-1.)
	locks=pigment(Hair)
	tassel=pigment(Hair)
	tassel.set_shader_parameter("mode",2.)
	var proto=Model.instantiate()
	for piece in proto.find_children("*","MeshInstance3D",true,false):
		match str(piece.name):
			"Locks":
				_part(piece.mesh,"Locks",locks)
				_part(piece.mesh,"Knot",tassel)
			"Sleeve":
				_part(piece.mesh,"Wave",right)
				_part(piece.mesh,"Fold",left)
			_:
				_part(piece.mesh,str(piece.name),costume)
	proto.free()
	wake=Trail.new(self)
	camera=Camera3D.new()
	camera.near=64.
	camera.far=3800.
	camera.position=Vector3.BACK*(Motion.EYE/Motion.SCALE)
	camera.fov=rad_to_deg(2.*atan(450./Motion.EYE))
	add_child(camera)
	camera.current=true

func _part(mesh:Mesh,label:String,m:Material):
	var n=F.put(self,mesh,m,Vector3.ZERO)
	n.name=label
	n.extra_cull_margin=750.
	pieces[label]=n

func sleeve(mat:ShaderMaterial,a:Vector3,elbow:Vector3,b:Vector3,drag:Vector3):
	mat.set_shader_parameter("shoulder",a)
	mat.set_shader_parameter("elbow",elbow)
	mat.set_shader_parameter("wrist",b)
	mat.set_shader_parameter("drag",drag)

func pose(t:float,quiet:bool):
	var j=Motion.phase(Motion.TURN,t)
	var c=Motion.chest(t)
	var glance=Motion.pose(Motion.bezier(Motion.LOOK,Motion.phase(Motion.LOOK,t),t,1))
	var head=Transform3D(glance,c*Vector3(.0,92.,8.))
	var off=Motion.bezier(Motion.TURN,j,t,3)
	var arm=Motion.sword_arm(t,c)
	hand=arm.hand
	tip=hand*(Vector3.UP*Motion.LENGTH)
	knuckle=hand.origin
	nose=head*Vector3(26,38,76)
	var follow=smoothstep(.668,1.02,t)-.62*smoothstep(1.04,1.61,t)
	var sweep=smoothstep(.744,.969,t)*(1.-smoothstep(.987,1.365,t))
	var lag=smoothstep(.685,.906,t)*(1.-smoothstep(.973,1.26,t))
	var bearing=Basis(Vector3.BACK,-.18-1.562*follow)*Basis(Vector3.RIGHT,.12+.13*follow)*Basis(Vector3.UP,-.36+.22*follow)
	pieces.Visage.transform=head
	pieces.Mantle.transform=c
	pieces.Liner.transform=arm.forearm
	pieces.Grip.transform=hand
	pieces.Longsword.transform=hand
	pieces.Mudra.transform=Transform3D(bearing,off)
	sleeve(right,arm.shoulder,arm.elbow,arm.wrist,Vector3(-71.*lag,24.*sweep,-21.*lag))
	# The loose cuff rides back over the fitted liner before the pommel
	# crosses the forearm. Let it settle after the hand has stopped.
	var gather=smoothstep(.55,.82,t)*(1.-smoothstep(.946,1.474,t))
	right.set_shader_parameter("take_up",26.+60.*gather)
	var shoulder=c*Vector3(115,22,0)
	var elbow=Motion.elbow(shoulder,off,Vector3(.57,-.969,-.374))
	sleeve(left,shoulder,elbow,off,Vector3(28.*sweep,4.,22.*lag))
	locks.set_shader_parameter("tail",head*Vector3(4.,77.,-29.))
	locks.set_shader_parameter("temple",head*Vector3(-3.,62.,.0))
	locks.set_shader_parameter("knot",head*Vector3(15.,151.,-7.))
	locks.set_shader_parameter("gale",Vector3(-133.*sweep,89.*sweep,-17.*lag))
	tassel.set_shader_parameter("tail",hand*Vector3(0.,-93.,0.))
	var before=Motion.grip(t-.079)*Vector3(0.,-93.,0.)
	var after=hand*Vector3(0.,-93.,0.)
	var drift=(before-after).limit_length(144.)+Vector3(44.,6.,-28.)
	tassel.set_shader_parameter("gale",drift)
	wake.show_at(t,quiet,Motion.project(knuckle))
	for m in wardrobe:
		m.set_shader_parameter("grip",Vector4(knuckle.x,knuckle.y,knuckle.z,t))
		m.set_shader_parameter("point",Vector4(tip.x,tip.y,tip.z,float(quiet)))
