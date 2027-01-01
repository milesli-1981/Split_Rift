extends Node3D
## The same plane serves as a free string, a snapped end on the other
## bank and a travelling crest. Screen units are hundredths of a world unit.
const D=preload("res://rift/game/duel.gd")
const F=preload("res://rift/presentation/form.gd")
const Realm=preload("res://rift/stages/realm.gd")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
static var ink:ShaderMaterial
var rows=[]
var touch:MeshInstance3D
var sea:MeshInstance3D

static func ribbon(parent:Node3D)->MeshInstance3D:
	if not ink:
		ink=ShaderMaterial.new()
		ink.shader=preload("res://rift/presentation/qin_strings.gdshader")
		ink.render_priority=3
		ink.set_shader_parameter("gongche",preload("res://rift/presentation/qin_gongche.svg"))
	var obj=F.put(parent,F.primitive("quad"),ink,Vector3.ZERO)
	obj.basis=FACE
	obj.hide()
	return obj

func _init():
	# At most two strings plus the previous phrase's dying vibration.
	for i in 4:rows.append(ribbon(self))
	sea=ribbon(self)
	touch=ribbon(self)

# Stylized seals 宮 商 角 徵 羽. Use the launch position even if
# the hand has already moved. The glyph shares the projectile clock.
static func basic(obj:MeshInstance3D,q,low:bool):
	var tone=D.R.qin_degree(q.start.x)
	var spread=q.age-q.wave_open if q.kind==D.SOUND else -1.
	obj.visible=spread<.158
	if not obj.visible:return
	obj.scale=Vector3(1.16 if spread<.0 else 3.28,1.16,1.)
	obj.set_instance_shader_parameter("pluck",Vector4(q.age,tone,spread,5.))
	obj.set_instance_shader_parameter("state",Vector4(float(low),.0,.0,.0))

func play(p,now:int,low:bool,has_tide=true):
	touch.visible=p.recoil>.0
	if touch.visible:
		touch.position=Realm.lane(p.side,p.pos+Vector2.UP*24.,.32)
		touch.scale=Vector3(1.07,.59,1.)
		touch.set_instance_shader_parameter("pluck",Vector4(.13-p.recoil,D.R.qin_degree(p.pos.x),.0,6.))
		touch.set_instance_shader_parameter("state",Vector4(float(low),.0,.0,.0))
	var count=0
	for chord in p.qin_view(now):
		var obj=rows[count]
		count+=1
		obj.show()
		obj.position=Realm.lane(p.side,Vector2(chord[0],chord[1]),.07)
		obj.scale=Vector3(D.STRING_SPAN*.021,1.25,1.)
		obj.set_instance_shader_parameter("shape",Vector4(D.STRING_BAND/62.5,chord[6]/D.STRING_SPAN,chord[7],float(chord[8])))
		var light=(p.charging and p.on_beat(now)) or (p.cast_level>0 and p.resounding)
		var lit=1. if light else .0
		obj.set_instance_shader_parameter("pluck",Vector4(now*D.STEP,chord[2],chord[3]*D.STEP,float(chord[4])))
		obj.set_instance_shader_parameter("state",Vector4(float(low),float(chord[5]),lit,float(chord[3]==-2)))
	for i in range(count,rows.size()):rows[i].hide()
	var t=p.blast_age-D.CONTACT[D.R.QIN]*D.STEP
	sea.visible=has_tide and t>-.58 and t<.63
	if sea.visible:
		sea.position=Realm.lane(p.side,Vector2(400.,461.),-.42)
		sea.scale=Vector3(7.96,7.43,1.)
		sea.set_instance_shader_parameter("pluck",Vector4(t,1.,t,4.))
		sea.set_instance_shader_parameter("state",Vector4(float(low),.0,.0,.0))

static func passage(n:MeshInstance3D,q,low:bool):
	# A fixed warning through the true locked row. After .40 the loose
	# string recoils behind the moving head. It never points at a new aim.
	n.visible=q.transit<=.0 and q.age<.73
	if not n.visible:return
	var d=1. if q.start.x<400. else -1.
	var centre=Vector2(400.,q.start.y)
	var offset=centre-q.pos
	n.position=FACE*Vector3(.01*offset.x,-.01*offset.y,-.17)
	n.scale=Vector3(7.96,1.36,1.)
	n.set_instance_shader_parameter("pluck",Vector4(q.age,d,q.age-.40,2.))
	n.set_instance_shader_parameter("state",Vector4(float(low),.0,.0,.0))
