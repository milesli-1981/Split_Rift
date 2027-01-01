extends Node3D
## Animated porcelain masks. A single mesh per coat, skin and headdress.
const Formation=preload("res://rift/game/formation.gd")
const MAT=preload("res://rift/presentation/spirit.gdshader")
const MODELS=[preload("res://rift/models/pilgrim.res"),preload("res://rift/models/mourner.res"),preload("res://rift/models/vixen.res"),preload("res://rift/models/hound.res"),preload("res://rift/models/warden.res")]
const F=preload("res://rift/presentation/form.gd")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
static var shared:ShaderMaterial
var body:MeshInstance3D
var design=-1
var lock=false
var stage=0
var thunder=.0

func _init(death=false):
	if not shared:
		shared=ShaderMaterial.new()
		shared.shader=MAT
		shared.set_shader_parameter("charm",preload("res://rift/ui/talisman.png"))
	lock=death
	body=F.put(self,MODELS[4 if lock else 0],shared,Vector3.ZERO)
	basis=FACE

# The masks look slightly up toward the rider. Body, sleeves and
# headdress turn as a unit, independently of the projected hit marker.
const LOOK_UP=Basis(Vector3.RIGHT,-.384)
func in_pass(course,at:Vector2):
	basis=course.attitude(at)*LOOK_UP
	var glow=course.light_at(at)
	body.set_instance_shader_parameter("weather",Vector4(glow.x,glow.y,glow.z,course.level))

static func costume(arena:int,variant:int)->int:
	return (arena+[0,2,3,1][variant])%4

func follow(q,clock:float,low:bool,arena:int):
	var look=4 if lock else costume(arena,q.variant)
	if look!=design:
		design=look
		body.mesh=MODELS[design]
	var t=clock+1.573*q.uid+q.age*.12
	var lean=.0
	if q.style==1 or q.style==3:lean=.22*cos(q.age*(2.06 if q.style==1 else 2.15))
	elif q.style==2:lean=.18*tanh(6.*cos(q.age*2.52))
	elif q.style==4:lean=.25*sign(q.target.x-q.start.x)*(1.-smoothstep(1.14,1.35,q.age))
	elif q.style>=Formation.FIRST:lean=Formation.bank(q.velocity.x)
	var rhythm=sin(t*[3.29,2.37,6.38,3.1,1.9][design])
	var size=1.89
	if not lock:
		size=.83+.105*clampi(q.max_hp-1,0,4)
		body.set_instance_shader_parameter("essence",float(clampi(q.hp,1,5)))
	var sway=sin(t*1.78)*.14+lean
	body.transform=Transform3D(
		Basis.from_euler(Vector3(-.123+.098*rhythm,.087*sin(3.*t)+.85*lean,.1*sin(t*2.31)+lean*.68)).scaled(Vector3.ONE*size),
		Vector3(.028*sway,.011+.032*rhythm,.0))
	body.set_instance_shader_parameter("apparition",Vector4(t,design,q.flash*(5.5 if low else 10.),.0 if low else thunder))
