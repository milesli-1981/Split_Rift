extends MeshInstance3D
## Pooled, age-addressable hit flashes. Chain bursts are driven directly
## by Duel's live radius; short-lived accents are owned by the battle.
const F=preload("res://rift/presentation/form.gd")
const BURST=0
const CUT=1
const REBOUND=2
const PURSUIT=3
const THROW=4
const HIT=5
const SINGE=6
const FORGE=7
static var ink:ShaderMaterial
var mode:int
var seed_:float
var born:float
var length_:float
var radius:float

func _init():
	if not ink:
		ink=ShaderMaterial.new()
		ink.shader=preload("res://rift/presentation/impact.gdshader")
		ink.render_priority=4
	mesh=F.primitive("quad")
	material_override=ink
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rotation.x=-PI*.25

func pulse(at:Vector3,stamp:float,kind:int,r:float,life:float,tint:Color=Color.WHITE):
	mode=kind
	var dye=tint.srgb_to_linear()
	set_instance_shader_parameter("rebound",Vector3(dye.r,dye.g,dye.b))
	position=at
	radius=r
	seed_=at.x*13.86+at.z*6.22
	born=stamp
	length_=life
	show()

func play(clock:float,low:bool)->bool:
	var t=clampf((clock-born)/length_,0.,1.)
	if t>=1.:
		hide()
		return false
	paint(t,1.-pow(1.-t,3.),radius,mode,seed_,low)
	return true

func chain(q,blade:bool,low:bool):
	var r=maxf(1.,q.phase)
	# A whole formation can fall at once. Keep their marks small enough
	# to read the stroke, without changing the chain blast's hit radius.
	var size=.51 if q.swept else 1.
	paint(q.age/q.life,q.radius/r,r*.01*size,CUT if blade and q.chain==1 else BURST,q.uid*1.873,low)
	set_instance_shader_parameter("resonance",clampf((q.damage-3.)*.25,.0,1.))

func paint(t:float,ratio:float,r:float,style:int,w:float,low:bool):
	scale=Vector3.ONE*(2.65*r)
	set_instance_shader_parameter("beat",Vector4(t,ratio,style,w))
	set_instance_shader_parameter("restrained",float(low))
