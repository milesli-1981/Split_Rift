extends Node3D
## One echo per lane. Rebuild the brush stroke from the recorded kill and
## the current lock transform, including when jumping into a replay.
const D=preload("res://rift/game/duel.gd")
const Spirit=preload("res://rift/presentation/spirit.gd")
const Realm=preload("res://rift/stages/realm.gd")
const F=preload("res://rift/presentation/form.gd")
const INK=preload("res://rift/presentation/soul_wake.gdshader")
const SHADE=preload("res://rift/presentation/soul_mask.gdshader")
const FACE=Spirit.FACE
var arena:int
var mask:MeshInstance3D
var silk:MeshInstance3D
var spark:MeshInstance3D
var breathing:MeshInstance3D
var path=ShaderMaterial.new()
var destination=Vector3.ZERO
var tip=Vector3.ZERO

func _init(side:int,level:int):
	name="ReturningSoul"+str(side)
	arena=level
	transform=Transform3D(FACE,Realm.lane(side,Vector2(400.,450.)))
	var paint=ShaderMaterial.new()
	paint.shader=SHADE
	mask=F.put(self,Spirit.MODELS[0],paint,Vector3.ZERO)
	mask.extra_cull_margin=.43
	var sheet=QuadMesh.new()
	sheet.subdivide_width=42
	path.shader=INK
	path.render_priority=-1
	silk=F.put(self,sheet,path,Vector3.ZERO)
	silk.custom_aabb=AABB(Vector3(-4.5,-5.,-7.),Vector3(9.,10.,16.))
	spark=F.put(self,F.primitive("quad"),path,Vector3.ZERO)
	spark.set_instance_shader_parameter("accent",true)
	breathing=F.put(self,F.primitive("quad"),path,Vector3.ZERO)
	breathing.set_instance_shader_parameter("accent",true)
	breathing.set_instance_shader_parameter("at_chest",true)
	hide()

func follow(p,frame:int,a,low:bool):
	var age:float=a.chest.home_age
	visible=age<.38 and frame>=p.soul_start
	if not visible:return
	var total:float=p.soul_arrival-p.soul_start
	var q=clampf((frame-p.soul_start)/total,.0,1.)
	var elapsed=(frame-p.soul_start)*D.STEP
	var dim=.67 if low else 1.
	var face=Spirit.costume(arena,p.soul_mask)
	if mask.mesh!=Spirit.MODELS[face]:mask.mesh=Spirit.MODELS[face]
	# The seal swings aside. Aim down into the actual opening, so the last
	# wisp is swallowed by the wood as the heavy lid settles back on it.
	var opening:Vector3=a.transform*a.pivot.transform*a.chest.transform*a.chest.mouth
	destination=transform.affine_inverse()*opening
	var start=transform.affine_inverse()*Realm.lane(p.side,p.soul_from,.76)
	var way=1. if start.x<-.42 or (start.x<.42 and p.soul_mask%2==1) else -1.
	var arc=1.25+.44*smoothstep(1.,5.,start.distance_to(destination))
	if p.soul_umbrella:arc=2.54
	var lift=start+Vector3(way*arc,minf(.94,3.94-start.y),.71)
	if p.soul_umbrella:
		# Slip down the paper rim to emerge below a wide, glowing canopy.
		lift.y=start.y-.42
		lift.z+=1.44
	lift.x=clampf(lift.x,-3.74,3.74)
	# A little drag in the last bend keeps the thread behind a moving hip.
	var drag=Vector2.ZERO
	if p.track.size()>12:drag=(p.track[p.at_age(12)]-p.pos)*Vector2(.006,-.006)
	var curve=destination+Vector3(-.76+drag.x,1.03+drag.y,1.18)
	curve.x=clampf(curve.x,-3.79,3.79)
	curve.y=minf(curve.y,3.83)
	var u=q*(.51+.49*q)
	tip=start.bezier_interpolate(lift,curve,destination,u)
	var retreat=smoothstep(.41,.87,q)
	var scale_=(.95-.66*retreat)*(1.-.74*smoothstep(.79,.99,q))
	var spin=Basis.from_euler(Vector3(-.15-.35*retreat,.42*way*sin(PI*q),-.31*way*sin(PI*q*1.47)))
	mask.transform=Transform3D(spin.scaled(Vector3.ONE*scale_),tip+Vector3.BACK*.012)
	mask.visible=q<.91
	mask.set_instance_shader_parameter("wake",Vector4(elapsed,q,dim,face))
	var alpha=dim*smoothstep(.015,.11,elapsed)*(1.-smoothstep(.0,.18,age))
	var head=smoothstep(.33,.64,q)*(1.-smoothstep(-.082,.044,age))
	var tail=minf(u,(.32-.13*float(low))*(1.-smoothstep(-.04,.16,age)))
	silk.visible=alpha>.002 and tail>.001
	path.set_shader_parameter("begin",start)
	path.set_shader_parameter("rise",lift)
	path.set_shader_parameter("bend",curve)
	path.set_shader_parameter("finish",destination)
	path.set_shader_parameter("brush",Vector4(elapsed,u,tail,alpha))
	path.set_shader_parameter("phase",Vector4(head,a.chest.answer,age,float(low)))
	var radius=.72*head+.61*a.chest.answer
	spark.visible=radius>.006
	spark.position=tip+Vector3.BACK*.064
	spark.scale=Vector3.ONE*maxf(.01,radius)
	# The afterglow stays on the mouth as the lid closes, independently
	# of the following thread. Align its soft edge with the moving wood.
	var glow:float=a.chest.soul_light
	breathing.visible=glow>.002
	if breathing.visible:
		var box=transform.affine_inverse()*a.transform*a.pivot.transform*a.chest.case_.transform
		var long_axis=Vector2(box.basis.y.x,box.basis.y.y)
		var angle=atan2(-long_axis.x,long_axis.y)
		var size=box.basis.y.length()
		breathing.position=destination+Vector3.BACK*(.324*size)
		breathing.basis=Basis(Vector3.BACK,angle).scaled_local(Vector3(1.96,2.25,1.)*size)
		breathing.set_instance_shader_parameter("brightness",glow)
