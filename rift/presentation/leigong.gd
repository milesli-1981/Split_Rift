extends Node3D
## Articulated thunder deity. Per-frame poses use the authoritative volley
## clock. The drums, waist ribbons and feather tips add no collision shapes.
const D=preload("res://rift/game/duel.gd")
const F=preload("res://rift/presentation/form.gd")
const MODEL=preload("res://rift/models/leigong.scn")
const LACQUER=preload("res://rift/presentation/leigong.gdshader")
const ARC=preload("res://rift/presentation/thunder.gdshader")
const ANVIL=Vector3(.259,-.229,.426)
const FACE=Vector3(.132,.43,.0)
const SHOULDER=Vector3(-.256,.046,.025)
static var ink:ShaderMaterial
static var spark:ShaderMaterial
var seat:Node3D
var head:MeshInstance3D
var hammer:MeshInstance3D
var upper:MeshInstance3D
var forearm:MeshInstance3D
var wings:Array[MeshInstance3D]=[]
var forks:Array[MeshInstance3D]=[]
var links:Array[MeshInstance3D]=[]

func _init():
	if not ink:
		ink=ShaderMaterial.new()
		ink.shader=LACQUER
		spark=ShaderMaterial.new()
		spark.shader=ARC
		spark.render_priority=4
	seat=MODEL.instantiate()
	add_child(seat)
	for group in seat.get_children():
		group.material_override=ink
		links.append(group)
	head=seat.get_node("Head")
	hammer=seat.get_node("Hammer")
	upper=seat.get_node("UpperArm")
	forearm=seat.get_node("Forearm")
	for id in ["PinionL","PinionR"]:
		wings.append(seat.get_node(id))
		var fork=F.put(seat,F.primitive("quad"),spark,Vector3.ZERO)
		fork.hide()
		forks.append(fork)

# The meshes run from 0 to 1 along +Y. The elbow is solved in a plane
# outside the chest so that the shaft stays inside the closed hand.
static func _bone(a:Vector3,b:Vector3)->Transform3D:
	var y=b-a
	var x=y.cross(Vector3.BACK).normalized()
	if x.is_zero_approx():x=Vector3.RIGHT
	return Transform3D(Basis(x,y,x.cross(y).normalized()),a)

func watch(q:D.Piece,low:bool):
	var t=q.age
	var beat=q.thunder_beat()
	var lift=beat.x
	var strike=beat.y
	var impulse=beat.z
	var fade=.49 if low else 1.
	var drawn=lift*(1.-strike)
	var landed=smoothstep(.02,.78,t)
	var sway=.038*sin(t*3.17)
	var shine=Vector4(t,maxf(lift,strike),impulse*fade,clampf(q.flash*12.,.0,1.)*fade)
	for link in links:link.set_instance_shader_parameter("storm",shine)
	seat.rotation=Vector3(-.064+.054*drawn+.083*impulse,sway+.088*drawn,-.022+.027*sin(t*2.2)-.036*strike)
	seat.position=Vector3(0.,.012+.033*sin(t*3.1)+.045*drawn-.038*strike,.0)
	seat.scale=Vector3.ONE*(.917+.073*landed)
	head.position=Vector3(.0,.246+.026*drawn-.017*strike,.135)
	head.rotation=Vector3(.06+.116*strike-.076*drawn,-.36*sin(t*1.67)*.49-.22*drawn,.036*sin(t*3.1))
	for j in 2:
		var wing=wings[j]
		var side=2.*j-1.
		wing.position=Vector3(.189*side,.035,-.229)
		var open=sin(4.16*t+j*.261)*.077+drawn*.157-strike*.139
		wing.rotation=Vector3(.02,-side*(.113-.213*open),side*(open-.54*(1.-landed)))

	var idle=Vector3(-.549,.012+.038*sin(3.6*t),.33)
	var raised=Vector3(-.734,.301,.269)
	var down=Basis(Vector3.BACK,-.98)
	var hit=ANVIL-down*FACE
	var palm=idle.lerp(raised,lift).lerp(hit,strike)
	# Follow the low arc under the beak on recovery. Do not rewind the
	# attack through the face on the way back to the idle grip.
	var arc=Vector3(-.149,-.279,-.04) if beat.w<.331 else Vector3(-.049,-.015,.106)
	palm+=arc*sin(PI*strike)
	hammer.position=palm
	hammer.rotation=Vector3(.0,.0,lerpf(lerpf(-.26,.841,lift),-.98,strike))
	var axis=palm-SHOULDER
	var out=axis.cross(Vector3.UP).normalized()
	var reach=sqrt(maxf(.0,.323*.323-axis.length_squared()*.25))
	var elbow=SHOULDER.lerp(palm,.5)+out*reach
	upper.transform=_bone(SHOULDER,elbow)
	forearm.transform=_bone(elbow,palm)

	# On contact two short forks discharge into the drums. Their lower
	# endpoints stay at the tool contact, even when the body recoils.
	for j in 2:
		var bolt=forks[j]
		bolt.visible=beat.w<(.079 if low else .172)
		if not bolt.visible:continue
		var edge=Vector3(.79*(j*2.-1.),.562,.121)
		var delta=edge-ANVIL
		var span=delta.length()
		var frame=_bone(ANVIL,edge)
		frame.basis.x*=.78
		frame.origin+=delta*.4766
		bolt.transform=frame
		bolt.set_instance_shader_parameter("strike",Vector4(beat.w,.137*q.uid+q.step*1.7+j*.761,.58,float(low)))
		bolt.set_instance_shader_parameter("reach",Vector2(span,1.))
