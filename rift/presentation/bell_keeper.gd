extends RefCounted
## Both pieces of the bell share a real ring joint. The hand carries the
## red handle, while the bell's eye turns in the lower link.
const BELL=preload("res://rift/models/temple_bell.glb")
const BRONZE=preload("res://rift/presentation/temple_bell.gdshader")
const GRIP=Vector3(.118,-.042,.008)*1.17
const CENTER=Vector3(0.,-.217,0.)
# The pellet meets the shell about 33 ms after the start of the sample.
# Two unequal swings, then the single return near the end of the idle.
const TAPS=[1.888,2.647,7.951]
var chime:MeshInstance3D
var fox:MeshInstance3D

func _init(a):
	fox=a.pet.get_node("Linghu")
	a.cells.append(fox.material_override)
	a.prop=BELL.instantiate()
	a.pivot.add_child(a.prop)
	chime=a.prop.find_child("Chime",true,false)
	var bronze=ShaderMaterial.new()
	bronze.shader=BRONZE
	bronze.set_shader_parameter("accent",a.R.COLORS[a.hero])
	for m in a.prop.find_children("*","MeshInstance3D",true,false):
		m.material_override=bronze
	a.cells.append(bronze)

func play(a,t:float,c:float,release:float,rite:float,ring:float,wind:float,sway:float,breath:float):
	var echo:float=a.repose.echo
	var call:float=a.repose.accent
	var salute:float=a.salute
	var flick=sin(t*11.)*salute
	var lift=.45+c*.56+.32*release+.32*call-.26*echo+.81*rite+.42*ring
	var joy=maxf(.0,a.repose.coda)
	var comfort=maxf(.0,-a.repose.coda)
	lift+=.324*joy-.356*comfort
	var reach=Vector3(.4,lift,.72)
	var wrist=Vector3(.61,.21+.26*echo+.29*ring+.18*c,.81)
	a.aim("LeftArm","LeftForeArm",Vector3(.8,-.29,.32))
	var x=wrist.normalized()
	var z=Vector3.UP.slide(x).normalized()
	var rock=.11*wind+.26*c-.34*release+.24*flick+.36*echo-.12*call+.34*ring
	var frame=Basis(x,rock)*Basis(x,z.cross(x),z)
	# Keep the broad sleeve draped below the elbow, not rolled up with
	# the thumb. The wrist carries the remaining turn.
	a.aim("LeftForeArm","LeftHand",reach,.021+.09*ring)
	a.rotate_bone("LeftHand",frame)
	# Only the cuff follows the arm. Let the free cloth hang behind the
	# link, with a small delay on the upstroke and the return.
	var fore:Vector3=a.place("LeftHand")-a.place("LeftForeArm")
	var fall=.214+.045*sin(t*2.51327-.84)+.067*c+.058*sin(a.rite_age*17.3-1.36)*rite
	var drape=Basis(Vector3.UP,-atan2(fore.z,fore.x)*.90)*Basis(Vector3.BACK,-fall)
	a.rotate_bone("BellHem",drape)
	var hand:Basis=a.changes["LeftHand"]
	a.prop.position=a.place("LeftHand")+hand*GRIP
	a.prop.basis=Basis(hand.x,hand.z,-hand.y)
	# Solve in actor space first so the bell hangs down rather than
	# copying the wrist roll. A small lag lets the split shell catch up.
	var follow=.12*wind+.32*c-.38*release+.33*flick+.42*echo-.08*call
	follow+=.42*sin(a.rite_age*17.3-1.18)*rite
	var hanging=Basis.from_euler(Vector3(-.21-.14*rite-.041*wind,.25+.27*sway,follow))
	chime.basis=a.prop.basis.inverse()*hanging
	a.pet.position=a.prop.position+Vector3(.183,.405+.039*wind+.056*c,.102+.63*release)
	a.pet.position+=Vector3(-.164,.126,.18)*a.salute_wrist+Vector3(.156,.055,-.048)*rite
	a.pet.position+=Vector3(-.094,.005,.121)*call+Vector3(.055,-.012,.059)*echo
	a.pet.rotation=Vector3(-.12*breath-.25*release,-.998+.118*sway,.12*wind)
	a.pet.rotation+=Vector3(.28,-.16,-.21)*call+Vector3(-.26,.14,.27)*echo
	if joy>.0:
		var bound=sin(PI*smoothstep(.38,1.94,a.repose.final_time))
		a.pet.position+=Vector3(-.173,.116+.174*bound,.118)*joy
		a.pet.rotation+=Vector3(-.42*bound,.18,.273*bound)*joy
	if comfort>.0:
		var cheek=a.place("Head")+Vector3(.346,-.174+.031*breath,.259)
		a.pet.position=a.pet.position.lerp(cheek,comfort)
		a.pet.rotation=a.pet.rotation.lerp(Vector3(.053,-1.54,-.118-.046*breath),comfort)
	a.pet.scale=Vector3.ONE*(.75+.072*c)
	var blink=1.-smoothstep(.015,.087,absf(fposmod(t+.48,3.33)-1.67))
	fox.set_instance_shader_parameter("flight",Vector4(t,call,blink,release+rite*.35))

func idle_tap(before:float,now:float)->int:
	for k in TAPS.size():
		if before<TAPS[k] and now>=TAPS[k]:return k
	return -1
