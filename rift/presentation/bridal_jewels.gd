extends Node3D
## The pins follow the dressed head. The weight of each chain turns its
## last links towards gravity. The earrings and the comb swing out of phase.
const SCENE=preload("res://rift/models/wedding_pearls.glb")
const SHADE=preload("res://rift/presentation/cedar.gdshader")
var pins=[]
var ears=[]
var comb
var strands
var jewel
var braid
var wisps
var source=Vector3(-.1032,1.923,.1153)

func _init():
	name="Jewellery"
	var src=SCENE.instantiate()
	var satin=ShaderMaterial.new()
	satin.shader=SHADE
	for label in ["Peony","Fringe","Buckle","Wisps","Drop","Drop"]:
		var n=MeshInstance3D.new()
		n.mesh=src.get_node(label).mesh
		n.material_override=satin
		n.layers=256
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.extra_cull_margin=1.06
		n.name=label+str(pins.size())
		add_child(n)
		pins.append(n)
	comb=pins[0]
	strands=pins[1]
	jewel=pins[2]
	wisps=pins[3]
	ears=[pins[4],pins[5]]
	src.free()

func pose(a,b):
	var head:Basis=a.changes["Head"]
	var point=a.place("Head")-head*a.rest["Head"].origin
	var face=Transform3D(head,point)
	var pin=face*source
	wisps.transform=face
	comb.transform=Transform3D(head*Basis.from_euler(Vector3(.029,-.219,-.146)),pin)
	var angle=.131*b.wind+.248*(a.slide.x-a.carry.x)+.245*b.shoulder-.26*b.twirl+.21*b.shock
	var swing=.073*b.breath+.107*b.chase+.386*b.bowed-.15*b.storm-.107*b.reel+.13*b.strike
	var strength=1.-.74*float(a.reduced)
	var local=a.pivot.basis.orthonormalized().inverse()
	for i in 3:
		var s=1. if i==1 else -1.
		var x=clampf(.091+swing+(.161 if i==2 else .0),-.075,.506)
		var down=Basis.from_euler(Vector3(-x*strength,.15*angle,-s*.11+(angle+.083*s*b.wind)*strength))
		var rot=head.slerp(local*down,.8 if i==2 else .62)
		if i==2:
			strands.transform=Transform3D(rot,pin+head*Vector3(-.011,.0,.003))
		else:
			ears[i].transform=Transform3D(rot,face*Vector3(.074*s,1.789,.034))
	var spot:Vector3=a.place("Coffin_Pivot")
	spot+=a.changes["Spine"]*Vector3(-.003,.073,.018)
	jewel.transform=Transform3D(a.changes["Spine1"]*Basis(Vector3.UP,.303),spot)
	var state=Vector4(a.chest.shine*.21,.0,2.,.0)
	for mesh in pins:mesh.set_instance_shader_parameter("burial",state)
