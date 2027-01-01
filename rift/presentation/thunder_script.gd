extends MeshInstance3D
## One hand-drawn path for the actual nib, suspended ink and paper print.
## Coordinates are in the paper maker's 160 x 384 grid; z is brush pressure.
const INK=preload("res://rift/presentation/cinnabar.gdshader")
const PRINT=preload("res://rift/ui/talisman.png")
const PIXEL=Vector2(.00313,.00154)
const SLOPE=.000317/.00154
const PLANE=Vector3(.0,-SLOPE,1.)
const ORIGIN=Vector3(-.431,1.258,.997)
const PAPER_CENTER=Vector2(80.,182.)
static var paper=PackedVector3Array()
static var trace=PackedVector3Array()
static var distance=PackedFloat32Array()
static var material:ShaderMaterial
var last_phase=-1.
var wet:ImmediateMesh
var seal:MeshInstance3D
static var stamp:ShaderMaterial

static func on_sheet(p:Vector2)->Vector3:
	var v=(p-PAPER_CENTER)*PIXEL
	return ORIGIN+Vector3(v.x,-v.y,-v.y*SLOPE)

static func _curl(b:Vector3,c:Vector3,d:Vector3,steps=8):
	var a=paper[-1]
	for i in range(1,steps+1):
		paper.append(a.bezier_interpolate(b,c,d,float(i)/steps))

static func prepare():
	if not paper.is_empty():return
	# Rain radical: press, turn, hook and thread back under the roof.
	paper.append(Vector3(41,32,.16))
	_curl(Vector3(65,32,1.5),Vector3(102,14,1.35),Vector3(114,23,.51))
	_curl(Vector3(101,28,.21),Vector3(82,21,.24),Vector3(81,34,.66))
	_curl(Vector3(77,46,.87),Vector3(80,69,1.4),Vector3(75,73,.32))
	_curl(Vector3(80,50,.15),Vector3(37,42,.21),Vector3(25,67,1.01))
	_curl(Vector3(25,32,1.23),Vector3(95,50,.8),Vector3(131,39,1.16))
	_curl(Vector3(147,37,.85),Vector3(123,64,1.2),Vector3(117,68,.06))
	# Fold the square of the thunder character into the central stem.
	_curl(Vector3(108,75,.14),Vector3(70,84,.12),Vector3(51,83,.6))
	_curl(Vector3(59,90,1.18),Vector3(56,116,.91),Vector3(62,119,.55))
	_curl(Vector3(67,100,.23),Vector3(103,117,.37),Vector3(108,103,1.11))
	_curl(Vector3(111,94,1.12),Vector3(121,77,.85),Vector3(101,80,.75))
	_curl(Vector3(82,86,.49),Vector3(47,88,.54),Vector3(49,92,.23))
	_curl(Vector3(52,98,.23),Vector3(89,93,.86),Vector3(99,94,.52))
	_curl(Vector3(83,98,.2),Vector3(83,92,.22),Vector3(82,86,.22))
	_curl(Vector3(90,95,1.74),Vector3(76,131,1.17),Vector3(84,158,.53))
	# Open the two arms of the command. Coil in three descending turns.
	_curl(Vector3(90,166,1.15),Vector3(54,192,1.32),Vector3(20,196,.03))
	_curl(Vector3(38,197,.12),Vector3(75,167,.37),Vector3(80,159,.42))
	_curl(Vector3(93,156,1.05),Vector3(106,190,1.63),Vector3(143,178,.06))
	_curl(Vector3(111,187,.15),Vector3(49,185,.32),Vector3(38,209,.74))
	_curl(Vector3(33,216,1.38),Vector3(113,188,.67),Vector3(117,205,1.03))
	_curl(Vector3(118,216,1.27),Vector3(38,224,.97),Vector3(36,245,.68))
	_curl(Vector3(35,269,.34),Vector3(115,239,.89),Vector3(111,226,.54))
	_curl(Vector3(105,211,.64),Vector3(36,257,1.47),Vector3(44,271,.92))
	_curl(Vector3(54,289,.53),Vector3(122,264,.73),Vector3(105,253,.42))
	_curl(Vector3(91,243,.44),Vector3(41,283,1.65),Vector3(57,296,.61))
	_curl(Vector3(78,308,.34),Vector3(115,282,.87),Vector3(100,277,.5))
	# Collect the line, pull a single long foot and lift on the return hook.
	_curl(Vector3(62,265,.36),Vector3(99,201,.23),Vector3(75,192,.83))
	_curl(Vector3(82,216,1.33),Vector3(69,306,1.45),Vector3(81,343,1.28),14)
	_curl(Vector3(91,380,.84),Vector3(47,340,.49),Vector3(44,324,.035))
	for pt in paper:
		var point=on_sheet(Vector2(pt.x,pt.y))
		if trace.is_empty():distance.append(0.)
		else:distance.append(distance[-1]+point.distance_to(trace[-1]))
		trace.append(point)

static func progress(phase:float)->float:
	var length_=clampf(phase,.0,1.)*distance[-1]
	var i=clampi(distance.bsearch(length_)-1,0,distance.size()-2)
	return float(i)+inverse_lerp(distance[i],distance[i+1],length_)

static func at(u:float)->Vector3:
	var i=clampi(floori(u),0,trace.size()-2)
	return trace[i].lerp(trace[i+1],u-i)

func _init():
	prepare()
	if not material:
		material=ShaderMaterial.new()
		material.shader=INK
		stamp=ShaderMaterial.new()
		stamp.shader=INK
		stamp.set_shader_parameter("finishing",true)
		stamp.set_shader_parameter("print_mask",PRINT)
		stamp.render_priority=-1
	# The dots, sun, moon and trigrams close around the live stroke only
	# as the brush lifts. The print and the nib use the same tilted sheet.
	seal=MeshInstance3D.new()
	var sheet=QuadMesh.new()
	sheet.size=Vector2(160.,384.)*PIXEL*Vector2(1.,PLANE.length())
	seal.mesh=sheet
	seal.material_override=stamp
	seal.position=on_sheet(Vector2(80.,192.))
	seal.rotation.x=atan(SLOPE)
	seal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seal)
	wet=ImmediateMesh.new()
	mesh=wet
	material_override=material
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

# One continuous, variable-width stroke. Only its wet end follows the IK
# solution. Once a mark has dried a wrist correction cannot move it.
func write(u:float,nib:Vector3,contact:bool,offset:Vector3,fade:float):
	visible=u>.001 and fade<.99
	if not visible:
		last_phase=-1.
		return
	position=offset
	set_instance_shader_parameter("fade",fade)
	seal.visible=u>.823*(trace.size()-1)
	if seal.visible:
		seal.set_instance_shader_parameter("finish",smoothstep(.823,1.,u/(trace.size()-1)))
		seal.set_instance_shader_parameter("fade",fade)
	if u==last_phase and not contact:return
	last_phase=-1. if contact else u
	var last=mini(ceili(u),trace.size()-1)
	wet.clear_surfaces()
	wet.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in last+1:
		var center=trace[i] if i<last else (nib if contact else at(u))
		var tangent=trace[mini(i+1,trace.size()-1)]-trace[maxi(0,i-1)]
		var side=tangent.cross(PLANE).normalized()*(.002+.0121*paper[i].z)
		var length_=distance[i]/distance[-1]
		wet.surface_set_uv(Vector2(.0,length_))
		wet.surface_add_vertex(center-side)
		wet.surface_set_uv(Vector2(1.,length_))
		wet.surface_add_vertex(center+side)
	wet.surface_end()
