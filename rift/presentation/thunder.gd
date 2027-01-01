extends Node3D
## Screen-aligned at the impact point, independent of camera shake. This node
## only draws. The simulation owns both the five seals and the four strikes.
const F=preload("res://rift/presentation/form.gd")
const O=preload("res://rift/presentation/ornament.gd")
const ARC=preload("res://rift/presentation/thunder.gdshader")
const SEAL=preload("res://rift/presentation/thunder_seal.gdshader")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
static var cloud:ShaderMaterial
static var ink:ShaderMaterial
var bolt:MeshInstance3D
var field:MeshInstance3D
var talisman:MeshInstance3D
var minor=false
var entered=.0
var salt=.0
var side=0
var hit=Vector2.ZERO

func _init(small=false,paper=true):
	if not cloud:
		cloud=ShaderMaterial.new()
		cloud.shader=ARC
		cloud.render_priority=4
		ink=ShaderMaterial.new()
		ink.shader=SEAL
		ink.render_priority=-4
		ink.set_shader_parameter("paper",O.WRITING)
	minor=small
	basis=FACE
	var height=1.87 if minor else 5.92
	var span=1.04 if minor else 3.87
	bolt=F.put(self,F.primitive("quad"),cloud,Vector3(.0,.4766*height,.19),Vector3(1.32 if minor else 3.13,height,1.))
	field=F.put(self,F.primitive("quad"),ink,Vector3(0,0,-.1),Vector3(span,span*.89,1.))
	if paper:
		talisman=O.paper(self,O.GOLD)
	hide()

static func light(age:float)->float:
	if age<.0 or age>.199:return .0
	return (1.-smoothstep(.0,.087,age))+.54*smoothstep(.061,.086,age)*(1.-smoothstep(.088,.195,age))

# The leader comes from just beyond the upper edge. Narrow the arc near
# the divider so lightning on one side cannot spill into the other lane.
func fall(point:Vector2,age:float,seed_:float,low:bool,radius:float):
	var height=maxf(2.88,point.y*.0127+.62)
	var width=minf(3.55,.021*minf(point.x,800.-point.x))
	bolt.position=Vector3(.0,.4766*height,.26)
	bolt.scale=Vector3(width,height,1.)
	var span=radius*.0328
	field.scale=Vector3(span,span,1.)
	discharge(age,seed_,low,1.25)

func discharge(age:float,seed_:float,low:bool,strength=1.):
	visible=age>=-.231 and age<=.365
	if not visible:return
	var energy=strength*(.68 if minor else 1.)
	var flash=Vector4(age,seed_,energy,float(low))
	field.set_instance_shader_parameter("stroke",flash)
	bolt.visible=age>-.061 and age<(.109 if minor else .208)
	if bolt.visible:
		bolt.set_instance_shader_parameter("strike",flash)
		bolt.set_instance_shader_parameter("reach",Vector2(1.,float(minor)))
	if talisman:
		talisman.visible=age<.158
		if not talisman.visible:return
		var drop=1.-smoothstep(-.22,-.031,age)
		var rise=smoothstep(.0,.158,age)
		var w=maxf(.001,(1.-rise)*(.61+.39*smoothstep(-.225,-.15,age)))
		talisman.position=Vector3(sin(seed_)*.37*drop,.896*drop+.03+.15*rise,.067)
		talisman.basis=Basis(Vector3.BACK,drop*(.44+seed_*.19)+.093*sin(seed_))*Basis(Vector3.RIGHT,PI*.5-.364*drop)
		talisman.scale=Vector3(.308,.52,.759)*w
		talisman.set_instance_shader_parameter("breeze",Vector3(age*1.51,seed_,smoothstep(-.172,.0,age)))
