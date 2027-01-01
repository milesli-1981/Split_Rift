extends Node3D
## A stationary cut in the receiving lane. Its clock starts during transit.
## The flight mesh is hidden until the tip has reached the cut.
const F=preload("res://rift/presentation/form.gd")
const Realm=preload("res://rift/stages/realm.gd")
const RIP=preload("res://rift/presentation/fissure.gdshader")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
static var matte:ShaderMaterial
var mouth:MeshInstance3D

func _init():
	if not matte:
		matte=ShaderMaterial.new()
		matte.shader=RIP
		matte.render_priority=-7
	mouth=F.put(self,F.primitive("quad"),matte,Vector3.ZERO,Vector3(3.47,2.35,1.))
	hide()

func tear(q,base:Vector3,low:bool):
	var t=q.age if q.transit<=.0 else -q.transit
	visible=q.flight>.0 and t<.94
	if not visible:return
	var side=signf(q.variant)
	if side==.0:side=1.-2.*q.side
	var anchor:Vector2=q.gate()
	var normal:Vector2=q.tear_normal()
	# The blade pierces the seam at its actual origin. Shrink only the
	# visible cut near a bank instead of shifting the warning or aim.
	position=Realm.lane(q.side,anchor,-.52)-base
	var room=Vector2(minf(anchor.x,800.-anchor.x),minf(anchor.y-68.,865.-anchor.y))
	var reach=normal.orthogonal().abs()*153.+normal.abs()*50.
	var span=clampf(minf((room.x-5.)/reach.x,(room.y-5.)/reach.y),.34,.86)
	basis=FACE*Basis(Vector3.BACK,normal.angle_to(Vector2.DOWN)).scaled_local(Vector3(span,span,1.))
	mouth.set_instance_shader_parameter("incision",Vector4(t,fmod(q.uid*.917,73.),side,float(low)))

# Entry and exit share an incision seed. The cut is perpendicular to the
# travelling blade and stays in the caster's lane even on a hard bank.
func swallow(q,base:Vector3,t:float,low:bool):
	var path=q.entry_path
	var dir=Vector2(path.z,path.w)
	var at=Vector2(path.x,path.y)+dir
	position=Realm.lane(q.owner,at,1.38)-base
	var edge=minf(at.x,800.-at.x)
	var ceiling=(at.y-62.)/(155.*maxf(.05,absf(dir.normalized().x)))
	var span=clampf(minf(ceiling,(edge-3.)/155.),.31,.69)
	basis=FACE*Basis(Vector3.BACK,dir.angle_to(Vector2.UP)).scaled_local(Vector3(span,.53,1.))
	var phase=-.767+3.11*t
	mouth.set_instance_shader_parameter("incision",Vector4(phase,fmod(q.uid*.917,73.),float(q.variant),float(low)))
