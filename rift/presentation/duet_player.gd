extends Node3D
## A shared seated rig with two separate playing techniques. Keep all
## contact locations in the player's rest space until the final stage turn.
const D=preload("res://rift/game/duel.gd")
const A=preload("res://rift/presentation/fighter.gd")
const Q=preload("res://rift/presentation/qin_player.gd")
const DUO=preload("res://rift/models/qin_duet.glb")
const JADE=preload("res://rift/presentation/sky_lacquer.gdshader")
static var robes:ArrayMesh
static var portrait:Mesh
static var bamboo:Mesh
var actor:A
var head:MeshInstance3D
var soundboard:MeshInstance3D
var answering:bool
var shapes=[]
var accent=.0
var time_to_touch=10.
var finger=Vector3.ZERO

# Remove the original head, beard and hairpin once. Costume and the
# simulated sleeve skin keep the seated rig's original bind transform.
static func _robe(m:MeshInstance3D)->ArrayMesh:
	if robes:return robes
	var a=m.mesh.surface_get_arrays(0)
	var tri:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var body=PackedInt32Array()
	var keep=PackedByteArray()
	keep.resize(a[0].size())
	var id=[]
	for i in m.skin.get_bind_count():
		if m.skin.get_bind_name(i) in [&"Pin",&"Head",&"Beard"]:id.append(i)
	for i in keep.size():
		var v=a[0][i]
		var hair=a[Mesh.ARRAY_BONES][4*i] in id
		keep[i]=int(v.y<1.645 and not hair)
	for i in range(0,tri.size(),3):
		if keep[tri[i]]+keep[tri[i+1]]+keep[tri[i+2]]<2:continue
		body.push_back(tri[i])
		body.push_back(tri[i+1])
		body.push_back(tri[i+2])
	a[Mesh.ARRAY_INDEX]=body
	robes=ArrayMesh.new()
	robes.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return robes

func _dress(m:MeshInstance3D,kind:int):
	var mat=ShaderMaterial.new()
	mat.shader=JADE
	mat.set_shader_parameter("kind",kind)
	mat.set_shader_parameter("reply",answering)
	if kind==0:
		mat.set_shader_parameter("cloth",m.material_override.get_shader_parameter("cloth"))
		if answering:m.mesh=_robe(m)
	m.material_override=mat
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers=1
	m.extra_cull_margin=1.
	shapes.append(m)

func _init(wind:bool):
	answering=wind
	actor=A.new(D.R.QIN)
	add_child(actor)
	actor.mount.hide()
	actor.pivot.transform=Transform3D.IDENTITY
	var group=actor.qin_player.ensemble
	group.transform=Transform3D(Basis.IDENTITY,-Q.TABLE)
	for m in actor.body.find_children("*","MeshInstance3D",true,false):
		_dress(m,0 if m.name=="Costume0" else 1)
	soundboard=actor.prop.find_children("*","MeshInstance3D",true,false)[0]
	if wind:
		if not portrait:
			var scene=DUO.instantiate()
			portrait=scene.find_child("ZhiYin",true,false).mesh
			bamboo=scene.find_child("QuDi",true,false).mesh
			scene.free()
		soundboard.mesh=bamboo
		head=MeshInstance3D.new()
		group.add_child(head)
		head.mesh=portrait
		_dress(head,2)
	_dress(soundboard,3)

# Lip, bore and finger pads share a local frame. The instrument pivots
# around the mouth as it is raised. Do not rotate it around its midpoint.
const LIP=Vector3(0.,.101,.118)
const HOLES=[[-.268,-.295,-.322],[-.145,-.172,-.199]]
var breath_in=.0
var holes=[[],[]]

func _flute(t:float,beat:int,h:float,breath:float,exchange:float):
	# Stay on the lip for the sustained phrase. The first long rest
	# admits a full arm drop. Only the chin moves before the cadence.
	breath_in=Q.phrase(t,1.27,2.063,4.726,5.243)+Q.phrase(t,5.363,5.927,9.66,10.21)
	breath_in-=.141*Q.phrase(t,8.755,8.875,8.895,9.009)
	var off=1.-breath_in
	var lip=head.transform*LIP
	var nod=Q.phrase(h,-.23,-.015,.018,.36)
	var frame=Basis.from_euler(Vector3(.06,.44+.087*breath-.093*exchange,.101+.072*off+.063*nod-.057*breath))
	var mouth=lip+head.basis.z*.016+Vector3(.052,-.15,.11)*off
	actor.prop.transform=Transform3D(frame,mouth)
	for id in 2:_grasp(id,t,h,beat)

# Lay the three active fingers over the six holes. The thumb sits under
# the bore. Each arched finger is solved from fixed phalanx lengths.
func _grasp(id:int,t:float,h:float,beat:int):
	var left=id==1
	var side=Q.SIDES[id]
	var pipe=actor.prop.transform
	var fingers=actor.qin_player.digits[id]
	var along=pipe.basis.x
	var low=1.-breath_in
	var grip=Vector3(-.64,.73,-.23) if left else Vector3(.28,.89,.36)
	var rest=Vector3(-.75,.53,.055) if left else Vector3(.17,.48,.78)
	var palm=pipe.basis*grip.lerp(rest,low).normalized()
	var back=along.cross(palm).normalized()*(1. if left else -1.)
	var frame=actor._wrist(left,palm,back)
	var middle=pipe*Vector3(HOLES[id][1],.021,.0)
	var wrist=middle-.037*palm+.051*back-frame*fingers[2][0]
	var pole=Vector3(.78 if left else -.91,-1.,-.34)
	actor.reach(left,wrist,pole,palm,back,.0,frame)
	holes[id].clear()
	for k in 5:
		var hole:float=HOLES[id][clampi(k-1,0,2)]
		var lift=.0
		if k>=1 and k<=3:
			var phase=sin(2.7*t+.87*k+1.9*id)
			var turn=Q.phrase(h,.033,.084,.105,.199) if k==1+(beat+id)%3 else .0
			lift=.009*maxf(.0,phase)*minf(1.,absf(h)*7.)+.013*turn
		elif k==4:
			hole-=.019
			lift=.009
		else:
			hole=HOLES[id][1]+.012
		var at=pipe*Vector3(hole,.021+lift,.0) if k else pipe*Vector3(hole,-.023,.0)
		if k>=1 and k<=3:holes[id].append(at)
		var from=actor.place(side+"F"+str(k)+"_0")
		var chain=fingers[k][1]
		var axis=from.direction_to(at)
		var bend=back.slide(axis).normalized()
		if not k:bend=(-pipe.basis.y).slide(axis).normalized()
		var u=chain[0][1].length()
		var v=chain[1][1].length()+chain[2][1].length()
		var length=clampf(from.distance_to(at),absf(u-v)+.00001,u+v-.00001)
		var forward=(u*u-v*v+length*length)/(2.*length)
		var joint=from+forward*axis+sqrt(maxf(.0,u*u-forward*forward))*bend
		for j in 3:
			var direction=from.direction_to(joint) if j==0 else joint.direction_to(at)
			var rotation=Basis(Quaternion((frame*chain[j][1]).normalized(),direction))*frame
			actor.rotate_bone(chain[j][0],rotation,true)
	actor.qin_player.targets[id]=holes[id][1]

func perform(t:float,beat:int,phase:float,opacity:float,low:bool):
	var voice=D.qin_voice(beat)
	var both=voice==2
	var play=both or voice==int(answering)
	time_to_touch=phase if play else 10.
	var side=-1. if answering else 1.
	var h=time_to_touch
	var gather=Q.phrase(h,-.46,-.17,-.125,.0)
	var strike=Q.phrase(h,-.117,-.005,.03,.143)
	var follow=Q.phrase(h,.01,.116,.162,.41)
	var listen=Q.phrase(phase,-.29,-.03,.14,.46) if not play else .0
	# A glance across the water at entry and during the two long rests.
	var exchange=Q.phrase(t,.34,.66,.79,1.23)+Q.phrase(t,3.18,3.88,4.21,4.83)+Q.phrase(t,7.04,7.65,8.09,8.66)
	var breath=sin(2.46*t+side)
	var drift=sin(1.74*t+.7*side)
	var strength=1.24 if both else 1.
	var trunk=Vector3(.103-.057*exchange+.026*breath+.097*strike-.116*follow-.078*gather,
		(.066*drift+.086*listen+.157*gather-.139*strike)*side,.027*breath+.076*side*(gather-follow))
	if answering:
		trunk=Vector3(.034+.031*breath+.052*strike-.076*follow,.088+.049*drift-.085*exchange,.054*breath-.057*gather)
	actor.rotate_bone("Spine",Basis.from_euler(.38*trunk))
	actor.rotate_bone("Spine2",Basis.from_euler(trunk))
	var look=Vector3(.083+.171*strike-.092*listen-.08*follow+.045*drift-.138*exchange,
		side*(.129+.19*listen+.399*exchange-.217*strike+.05*breath),-.038*drift-.067*side*follow)
	if answering:
		look=Vector3(.04+.055*drift+.026*strike-.087*follow,.194+.075*breath-.29*exchange,.038*drift+.055*follow)
	actor.rotate_bone("Head",Basis.from_euler(look))
	actor.rotate_bone("Pin",Basis.from_euler(Vector3(.12*breath,0.,.09*drift)))
	actor.rotate_bone("Beard",Basis.from_euler(Vector3(-.095-.077*gather,.62*look.y,.07*breath)))
	if head:
		head.position=actor.place("Head")
		head.basis=actor.changes.Head
	var k=float(D.QIN_ORDER[beat%7])
	var x=-.268+.021*breath-.036*gather+.066*follow
	var sx=.162+.067*drift+.069*strike-.084*follow
	var sweep=smoothstep(-.086,.075,h) if both and play else .0
	# The stopped hand travels with the two different bends, staying
	# on its string for the first portion of the answering breath.
	var slide=Q.phrase(t,1.43,1.56,1.62,1.81)
	var press=Q.phrase(t,5.286,5.44,5.452,5.747)
	sx+=.094*slide-.078*press
	if answering:
		_flute(t,beat,h,breath,exchange)
		finger=actor.prop.position-Q.TABLE
	else:
		if both:k=6.*(1.-sweep)
		var right=Q.string_at(x,k)
		var left=Q.string_at(sx,k)
		right.y+=(.016+.018*listen+.133*gather+.15*follow+.043*exchange)*strength*(1.-strike)
		left.y+=(.048*gather+.091*follow+.012*listen)*strength*(1.-strike)*(1.-maxf(slide,press))
		var a=actor.qin_player
		a._hand(actor,0,right,Vector3(.18-.21*gather-.16*follow,-.204+.09*follow,.96),-.106+.171*follow,1.,.13+.5*follow)
		a._hand(actor,1,left,Vector3(-.46+.134*drift,-.224,.89),.18-.09*strike,1.,.2+.36*gather)
		finger=right-Q.TABLE
	actor.relax_sleeves(t)
	accent=0. if not play or phase<.0 else exp(-phase*6.)
	for m in shapes:
		m.set_instance_shader_parameter("hand",Vector4(t,k,accent,gather))
		m.set_instance_shader_parameter("tint",Vector4(opacity,float(low),listen,float(both)))
