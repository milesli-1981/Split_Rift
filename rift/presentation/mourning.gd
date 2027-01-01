extends Node3D
## 冥灯. The body travels with the hit volume. A presence on the silk and
## its shadow in the mist each remember a different point on that path.
const D=preload("res://rift/game/duel.gd")
const F=preload("res://rift/presentation/form.gd")
const CAGE=preload("res://rift/models/mourning_light.res")
const MASKS=preload("res://rift/models/veil_shadow.svg")
const PARCHMENT=preload("res://rift/presentation/mourning_paper.gdshader")
const FOG=preload("res://rift/presentation/mourning_fog.gdshader")
static var paper_ink:ShaderMaterial
static var mist_ink:ShaderMaterial
static var cold_ink:ShaderMaterial
static var ash_ink:ShaderMaterial
var ash:MultiMeshInstance3D
var flames:Array[MeshInstance3D]=[]
var layers:Array[MeshInstance3D]=[]
var seat:Node3D
var shade:MeshInstance3D
var wake:MeshInstance3D
var candle:Vector4
var guest:Vector4
var light:Vector4

static func _paint(shader:Shader,order:int)->ShaderMaterial:
	var ink=ShaderMaterial.new()
	ink.shader=shader
	ink.render_priority=order
	ink.set_shader_parameter("cutouts",MASKS)
	return ink

static func _inks():
	if not paper_ink:
		paper_ink=_paint(PARCHMENT,0)
		mist_ink=_paint(FOG,-10)
		cold_ink=_paint(preload("res://rift/presentation/mourning_fire.gdshader"),-6)
		ash_ink=ShaderMaterial.new()
		ash_ink.shader=preload("res://rift/presentation/mourning_ash.gdshader")
		ash_ink.render_priority=-4

func _init():
	_inks()
	seat=F.anchor(self)
	shade=F.put(seat,CAGE,paper_ink,Vector3.ZERO)
	wake=F.put(self,F.primitive("quad"),mist_ink,Vector3(.0,-.071,-.86),Vector3(3.58,3.07,1.))
	layers.append_array([shade,wake])
	for side in [-1.,1.]:
		var wick=F.put(seat,F.primitive("quad"),cold_ink,Vector3(side*.942,-.025,-.31),Vector3(1.04,1.586,1.))
		wick.set_instance_shader_parameter("bank",side)
		flames.append(wick)
		layers.append(wick)
	ash=MultiMeshInstance3D.new()
	ash.material_override=ash_ink
	ash.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var scraps=MultiMesh.new()
	scraps.transform_format=MultiMesh.TRANSFORM_3D
	scraps.mesh=F.primitive("quad")
	scraps.instance_count=11
	for j in scraps.instance_count:scraps.set_instance_transform(j,Transform3D.IDENTITY)
	scraps.custom_aabb=AABB(Vector3(-1.87,-1.12,-.28),Vector3(3.74,2.86,.58))
	ash.multimesh=scraps
	add_child(ash)

static func remnants(parent:Node3D)->MeshInstance3D:
	_inks()
	var silk=F.put(parent,F.primitive("quad"),mist_ink,Vector3.ZERO,Vector3(3.58,3.07,1.))
	silk.rotation.x=-PI*.25
	return silk

static func part(silk:MeshInstance3D,age:float,low:bool):
	var u=clampf(age/.59,.0,1.)
	silk.visible=u<1.
	if not silk.visible:return
	silk.set_instance_shader_parameter("departure",u)
	silk.set_instance_shader_parameter("candle",Vector4(1.64+age,1.,.0,.0))
	silk.set_instance_shader_parameter("lantern_light",Vector4(.0,(1.-smoothstep(.097,1.,u))*(.43 if low else 1.),1.,.0))

# Time, hand against the paper, snuffed wick and ignition. Use the real
# alternating interval. A pause, seek or new owner cannot inherit a flame.
static func gesture(q:D.Piece)->Vector4:
	var after:float=q.since_volley()
	var preparing=not q.salvo.is_empty()
	var elapsed=D.WINDUP-(q.next_hit-q.age) if preparing else .0
	var touch=smoothstep(.073,.301,elapsed) if preparing else 1.-smoothstep(.083,.273,after)
	var dark=smoothstep(.261,.437,elapsed) if preparing else 1.-smoothstep(.0,.071,after)
	var flame=smoothstep(.0,.063,after)*(1.-smoothstep(.09,.389,after))
	return Vector4(q.age,touch,dark,flame)

func watch(q:D.Piece,low:bool,screen:=Basis.IDENTITY):
	candle=gesture(q)
	var t=candle.x
	var still=candle.y
	var pulse=candle.w
	var strength=.42 if low else 1.
	# Follow the wake for a moment after each turn. No free-running clock.
	var trail=D._boss_at(t-.33).x-D._boss_at(t).x
	var echo=clampf(trail*.009,-1.,1.)
	var beat=q.step if not q.salvo.is_empty() else maxi(0,q.step-1)
	var fade=q.since_volley()
	var warned=D.WINDUP-(q.next_hit-t) if not q.salvo.is_empty() else .0
	var print_=1.-smoothstep(.0,.154,warned) if warned>0. else smoothstep(.227,.521,fade)
	var drift=.119*sin(t*3.34-.53)+.06*echo+.037*sin(t*5.31+.71)
	var yaw=.174*cos(t*1.67-.5)+.063*sin(t*2.61)
	var air=smoothstep(.03,.39,t)*(1.-smoothstep(D.LAST_VOLLEY+.05,D.LAST_VOLLEY+.69,t))
	guest=Vector4(echo,1.-2.*float(beat%2),drift,yaw)
	light=Vector4(clampf(q.flash*9.,.0,1.),air,strength,print_)
	seat.rotation=Vector3(-.072+.042*sin(t*2.3),yaw,drift*(1.-.79*still)+.062*guest.y*pulse)
	seat.scale=Vector3.ONE*(1.+.031*sin(3.4*t)*.35-.05*candle.z+.048*pulse*strength)
	# Perspective applies to the lacquer and paper. The smoke stays
	# in the defender's plane and within the 182-unit margin of this path.
	wake.transform=Transform3D(screen.scaled_local(Vector3(3.58,3.07,1.)),screen*Vector3(.0,-.071,-.86))
	ash.visible=not low
	if ash.visible:ash.set_instance_shader_parameter("draft",Vector4(t,echo,still,air*.927))
	for wick in flames:wick.visible=not low
	for layer in layers:
		layer.set_instance_shader_parameter("candle",candle)
		layer.set_instance_shader_parameter("guest",guest)
		layer.set_instance_shader_parameter("lantern_light",light)
