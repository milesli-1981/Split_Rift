extends Node3D
## 吞月. Every pose follows the hostile volley timer, including on a seek.
const D=preload("res://rift/game/duel.gd")
const F=preload("res://rift/presentation/form.gd")
const MODEL=preload("res://rift/models/moon_guardian.glb")
const FUR=preload("res://rift/presentation/moon_fox.gdshader")
const PAINT=preload("res://rift/models/fox_pelt.png")
static var pigment:ShaderMaterial
static var wisp:ShaderMaterial
static var haze:ShaderMaterial
static var eclipse:ShaderMaterial
static var down:ShaderMaterial
static var plumes_ink:Array[ShaderMaterial]=[]
var plumes:Array[MeshInstance3D]=[]
var crescent:MeshInstance3D
var silver:MeshInstance3D
var layers:Array[MeshInstance3D]=[]
var seat:Node3D
var fox:MeshInstance3D
var lights:Array[MeshInstance3D]=[]

static func _ink(shader:Shader,order:int)->ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=shader
	mat.render_priority=order
	return mat

func _coat(shape:MeshInstance3D,mat:Material):
	shape.material_override=mat
	shape.extra_cull_margin=.69
	layers.append(shape)

func _init():
	if not pigment:
		pigment=_ink(FUR,0)
		wisp=_ink(preload("res://rift/presentation/dart.gdshader"),5)
		down=_ink(preload("res://rift/presentation/fox_silk.gdshader"),2)
		pigment.set_shader_parameter("pelt",PAINT)
		down.set_shader_parameter("pelt",PAINT)
		haze=_ink(preload("res://rift/presentation/fox_cloud.gdshader"),-12)
		eclipse=_ink(preload("res://rift/presentation/moon_eclipse.gdshader"),-6)
		eclipse.set_shader_parameter("pelt",PAINT)
		# Deep vapour behind the moon, six closer plumes in front. Object
		# sorting by centre alone would pop as the fox lifts its shoulders.
		for i in 9:
			plumes_ink.append(_ink(preload("res://rift/presentation/fox_vapour.gdshader"),i-9+int(i>=3)))
			plumes_ink[i].set_shader_parameter("pelt",PAINT)
	seat=MODEL.instantiate()
	add_child(seat)
	fox=seat.get_node("SwallowMoon")
	_coat(fox,pigment)
	fox.lod_bias=2.8
	silver=seat.get_node("SilverGuard")
	_coat(silver,down)
	silver.lod_bias=2.6
	crescent=seat.get_node("Crescent")
	_coat(crescent,eclipse)
	for i in 9:
		var lock:MeshInstance3D=seat.get_node("Vapour%02d"%i)
		plumes.append(lock)
		_coat(lock,plumes_ink[i])
		lock.lod_bias=3.6
	layers.append(F.put(seat,F.primitive("quad"),haze,Vector3(.0,.0,-.91),Vector3(3.58,2.84,1.)))
	for side in 2:
		var flame=F.put(self,F.primitive("quad"),wisp,Vector3.ZERO)
		flame.hide()
		lights.append(flame)

static func gesture(q:D.Piece,delay:=.0)->Vector4:
	var before=q.next_hit-q.age
	var since=q.since_volley()
	var time=(-before if not q.salvo.is_empty() else since)-delay
	var cycle=q.moon_form()
	var launch:float=[-.117,-.167,-.101][cycle]
	var crest:float=[-.17,-.203,-.122][cycle]
	var hold:float=[.047,.086,.068][cycle]
	var ease:float=[.286,.334,.38][cycle]
	var pause:float=[.443,.493,.685][cycle]
	var gather=smoothstep(-D.WINDUP,crest,time)*(1.-smoothstep(launch,.0,time))
	var spring=smoothstep(launch,.0,time)*(1.-smoothstep(hold,ease,time))
	var settle=smoothstep(hold,ease*.86,time)*(1.-smoothstep(ease*.86,pause,time))
	var blink=pow(maxf(.0,cos(q.age*2.83-.934)),72.)*(1.-maxf(gather,spring))
	if cycle==2:blink=maxf(blink,smoothstep(-.393,-.23,time)*(1.-smoothstep(-.191,-.079,time))*.78)
	return Vector4(gather,spring,settle,blink)

func watch(q:D.Piece,low:bool,screen=Basis.IDENTITY):
	var t=q.age
	var act=gesture(q)
	# Read the same pulse at an earlier time. No frame history is
	# required, so a seek or a baked phone pose has the same follow-through.
	var wake=gesture(q,.143)
	var gather=act.x
	var leap=act.y
	var rest=act.z
	var step=smoothstep(.041,.683,t)
	var flare=1.-smoothstep(.013,.229,q.since_volley())
	var facing=cos(t*1.67)
	var form_id=q.moon_form()
	var sweep=1. if form_id==1 else .0
	var dive=1. if form_id==2 else .0
	var sigh=.0
	if q.salvo.is_empty() and q.step>0 and q.step%3==0:
		var age=q.since_volley()
		sigh=smoothstep(.2,.55,age)*(1.-smoothstep(.59,1.03,age))
	var beat=Vector4(1.-sweep-dive,sweep,dive,sigh)
	seat.position=Vector3(-.09+.019*sin(t*2.4)+sweep*(.175*leap-.086*gather),
		.021*sin(3.7*t)+.035*gather-.049*leap+.024*rest+.045*sigh-.126*dive*leap,.0)
	seat.rotation=Vector3(.011+.022*sin(2.12*t)-.026*gather+.033*leap,
		.069*facing+sweep*(.104*gather-.111*leap),-.022*facing-.028*sigh)
	seat.scale=Vector3.ONE*(.895+.088*step-.015*gather+.027*leap)
	var light=Vector4(t,flare,clampf(q.flash*11.,.0,1.),.42 if low else 1.)
	for layer in layers:
		layer.set_instance_shader_parameter("pose",act)
		layer.set_instance_shader_parameter("moon",light)
		layer.set_instance_shader_parameter("beat",beat)
	for plume in plumes:
		plume.set_instance_shader_parameter("wake_pose",wake)
	# Lock the two gathering flames to the *actual* origins of the two
	# three-shot fans. Neither follows the swaying body afterwards.
	for i in lights.size():
		var fire=lights[i]
		fire.visible=q.salvo.size()==6
		if not fire.visible:continue
		var pos:Vector2=q.salvo[3*i][0]-q.pos
		var heat=smoothstep(-D.WINDUP,-.012,t-q.next_hit)
		var width=.51+.55*heat
		var facing_fire=screen*Basis(Vector3.BACK,PI)
		var stretch=Vector3(width,width*1.49,1.)
		var here=screen*Vector3(pos.x*.01,-pos.y*.01+.258*stretch.y,1.04)
		fire.transform=Transform3D(facing_fire.scaled_local(stretch),here)
		fire.set_instance_shader_parameter("dart",Vector4(t,4.91*i,D.R.BEAST,2.))
		fire.set_instance_shader_parameter("intensity",Vector2(.41+.38*heat,float(low)))
