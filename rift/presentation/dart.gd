extends Node3D
const D=preload("res://rift/game/duel.gd")
const F=preload("res://rift/presentation/form.gd")
const R=preload("res://rift/game/roster.gd")
const Jian=preload("res://rift/presentation/jian.gd")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
const AURA=preload("res://rift/presentation/dart.gdshader")
static var mat:ShaderMaterial
var style:int
var steel:Jian
var arc:MeshInstance3D

func _init(q):
	if not mat:
		mat=ShaderMaterial.new()
		mat.shader=AURA
		mat.render_priority=5
	arc=F.put(self,F.primitive("quad"),mat,Vector3.ZERO)
	style=R.BEAST if q.kind==D.FOX else q.style
	if style==R.SWORD:
		steel=Jian.new(Jian.VERMILION if q.kind==D.BOLT else Jian.AZURE)
		add_child(steel)

func flick(q,clock:float,low:bool):
	var age=q.age
	var hostile=q.kind in [D.BOLT,D.EXTRA]
	var full=q.kind in [D.EXTRA,D.FOX]
	var moving:Vector2=q.velocity
	if q.kind==D.BOLT:
		var before=D.bolt_path(q.start,moving,q.style,q.variant,maxf(.0,age-.021))
		var after=D.bolt_path(q.start,moving,q.style,q.variant,age+.023)
		moving=before.direction_to(after)
	elif q.kind==D.EXTRA and q.transit>.0:
		var f=1.-q.transit/q.flight
		moving=q.cross(f+.01)-q.cross(f)
	elif q.kind==D.EXTRA and q.age>=.4:
		moving=D.extra_path(q,age-.391)-D.extra_path(q,age-.408)
	var dir=moving.normalized()
	if dir==Vector2.ZERO:dir=Vector2.DOWN if hostile else Vector2.UP
	var size=.168 if hostile else .143
	if full:size=.231 if q.kind==D.EXTRA else .19
	var rot=FACE*Basis(Vector3.BACK,dir.angle_to(Vector2.UP))
	var extent=Vector3(6.,9.,1.)*size
	# Start on the camera side of the nine plumes, at the same depth as
	# their two gathering flames. A shift along the view ray keeps aim true.
	var burning=style==R.BEAST and q.kind==D.BOLT
	var depth=1.04 if burning else -.114
	arc.transform=Transform3D(rot.scaled_local(extent),rot.y*(-.258*extent.y)+rot.z*depth)
	arc.set_instance_shader_parameter("dart",Vector4(clock,fmod(.41*q.uid,27.),style,2. if burning else float(hostile)))
	var energy=.53 if style==R.BEAST else (.69 if not full else .89)
	if burning:energy=.81
	arc.set_instance_shader_parameter("intensity",Vector2(energy,float(low)))
	if steel:
		var roll=.67*sin(13.*age+q.uid)
		var span=.749 if full else (.53 if hostile else .387)
		steel.align_flight(dir,.202 if hostile else .187,span,.11 if full else .082,roll)
		steel.shine(age,.76,roll)
