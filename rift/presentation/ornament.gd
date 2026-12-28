extends RefCounted
const F=preload("res://rift/presentation/form.gd")
const Jian=preload("res://rift/presentation/jian.gd")
const R=preload("res://rift/game/roster.gd")
const S=preload("res://rift/presentation/sigil.gdshader")
const GOLD=Color("ffc35b")
const WHITE=Color("fff3d2")
const DARK=Color("21162c")
const RED=Color("fd313d")
const MINT=Color("49fdd2")

static func rune(parent:Node,at:Vector3,c:Color,size:float,style=0,energy=1.0,face=true) -> MeshInstance3D:
	var mat=ShaderMaterial.new()
	mat.shader=S
	mat.set_shader_parameter("tint",c)
	mat.set_shader_parameter("intensity",energy)
	mat.set_shader_parameter("style",style)
	var node=F.put(parent,F.primitive("quad"),mat,at,Vector3.ONE*size)
	node.rotation.x=-PI*.25 if face else -PI*.5
	return node

static func bright(n:MeshInstance3D,v:float,phase=0.0):
	n.material_override.set_shader_parameter("intensity",maxf(0,v))
	n.material_override.set_shader_parameter("phase",phase)

static func shade(n:Node,diam=1.0):
	F.piece(n,"sphere",Vector3(0,-.28,0),Vector3(diam,.028,diam*.76),Color(.01,.046,.06,.21),0,true)

static func sword(n:Node,c:Color):
	var blade=Jian.new(Jian.VERMILION if c==RED else (Jian.AZURE if c==R.COLORS[R.FORGE] else Jian.GLINT))
	n.add_child(blade)
	return blade

const PAPER=preload("res://rift/presentation/talisman.gdshader")
const WRITING=preload("res://rift/ui/talisman.png")
static var sheet:PlaneMesh
static func paper(n:Node,c:Color,carried=false) -> MeshInstance3D:
	if not sheet:
		sheet=PlaneMesh.new()
		sheet.size=Vector2(1.,1.)
		sheet.subdivide_depth=14
		sheet.subdivide_width=3
	var mat=ShaderMaterial.new()
	mat.shader=PAPER
	mat.set_shader_parameter("strokes",WRITING)
	mat.set_shader_parameter("pigment",c.lerp(Color("ffcb64"),.84))
	var page=F.put(n,sheet,mat,Vector3.ZERO,Vector3(.232,.41,.496))
	if carried:
		page.scale=Vector3(.154,.337,.363)
		page.rotation.x=PI*.5
		page.layers=256
		page.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return page
