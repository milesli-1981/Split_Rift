extends MultiMeshInstance3D
## Two overlapping handfuls of paper. No physics bodies, gameplay RNG or wall
## clock. Both the front view and a replay reconstruct them from the same tosses.
const D=preload("res://rift/game/duel.gd")
const PRINT=preload("res://rift/models/paper_cut.svg")
const PAPER=preload("res://rift/presentation/ash.gdshader")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
const COUNT=44
const QUIET=20
static var ink:ShaderMaterial
static var sheet:QuadMesh
var state=Vector4.ZERO
var falling=Vector4.ZERO
var pins=Vector4.ZERO

func _init():
	if not ink:
		ink=ShaderMaterial.new()
		ink.shader=PAPER
		ink.set_shader_parameter("cutout",PRINT)
		ink.set_shader_parameter("bundle_scale",D.Guide.SIZE)
		ink.render_priority=4
		sheet=QuadMesh.new()
		sheet.size=Vector2.ONE
		# A spine and two wings. The silhouette can bend even edge-on.
		sheet.subdivide_width=3
		sheet.subdivide_depth=1
	material_override=ink
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=sheet
	mm.instance_count=COUNT
	for j in mm.instance_count:mm.set_instance_transform(j,Transform3D.IDENTITY)
	mm.custom_aabb=AABB(Vector3(-8.1,-8.2,-1.),Vector3(16.2,16.4,4.2))
	multimesh=mm
	basis=FACE
	hide()

# The preview camera follows the bride. In a real lane the sheets stay where
# she let go, including after a dodge, a release or a change in altitude.
static func relative_to_pilot(bundle:Vector4,p:D.Pilot,tick:int,portrait:bool)->Vector4:
	if bundle.w==.0 or tick-bundle.z>=D.PAPER_LIFE:return Vector4.ZERO
	var origin=Vector2.ZERO if portrait else Vector2(bundle.x-p.pos.x,p.pos.y-bundle.y)*.01
	return Vector4(origin.x,origin.y,(tick-bundle.z)*D.STEP,bundle.w)

func follow(p:D.Pilot,tick:int,low:bool,portrait=false):
	visible=p.has_paper(tick)
	if not visible:return
	state=relative_to_pilot(p.paper_now,p,tick,portrait)
	falling=relative_to_pilot(p.paper_then,p,tick,portrait)
	multimesh.visible_instance_count=QUIET if low else COUNT
	pins=p.paper_pins*Vector4(-1.,1.,-1.,1.) if portrait else p.paper_pins
	var limits=Vector2(-1.48,1.48) if portrait else Vector2(.12-p.pos.x*.01,7.88-p.pos.x*.01)
	var room=Vector2(1.77,-1.4) if portrait else Vector2(p.pos.y-80.,p.pos.y-857.)*.01
	set_instance_shader_parameter("pins",pins)
	set_instance_shader_parameter("limits",limits)
	set_instance_shader_parameter("restrained",float(low))
	set_instance_shader_parameter("room",room)
	# Wind changes between casts without consuming combat randomness.
	var phase=Vector2(p.paper_now.z,p.paper_then.z)*.013+Vector2.ONE*(p.side*1.67)
	set_instance_shader_parameter("breeze",phase)
	set_instance_shader_parameter("gust",state)
	set_instance_shader_parameter("previous",falling)
