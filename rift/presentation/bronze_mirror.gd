extends Node3D
## A cast-bronze sun mirror, with a real rolled rim, jade bosses and knotted
## red cord. Only the hub draws the locked path. Coordinates are camera-local.
const D=preload("res://rift/game/duel.gd")
const G=D.Glass
const F=preload("res://rift/presentation/form.gd")
const Forge=preload("res://rift/presentation/forge.gd")
const BRONZE=Color("a75722")
const GOLD=Color("efb357")
const JADE=Color("72ebda")
const CORD=Color("a2251c")
static var silver:ShaderMaterial
static var light:ShaderMaterial
var seat:Node3D
var shell:Node3D
var knot:Node3D
var disc:MeshInstance3D
var shine:MeshInstance3D
var lines:Array[MeshInstance3D]=[]

func _init():
	if not silver:
		silver=ShaderMaterial.new()
		silver.shader=preload("res://rift/presentation/mirror_glass.gdshader")
		light=ShaderMaterial.new()
		light.shader=preload("res://rift/presentation/refraction.gdshader")
		light.render_priority=5
	seat=F.anchor(self)
	shell=F.anchor(seat)
	var back=F.piece(shell,"disc",Vector3(.0,.0,-.075),Vector3(1.91,.17,1.91),BRONZE)
	back.rotation.x=PI*.5
	for ring in [[2.06,"ring",BRONZE,.02],[1.954,"halo",GOLD,.11],[1.46,"wire",GOLD,.13]]:
		var rim=F.piece(shell,ring[1],Vector3(.0,.0,ring[3]),Vector3(ring[0],ring[0],ring[0]),ring[2],.24)
		rim.rotation.x=PI*.5
	disc=F.put(shell,F.primitive("quad"),silver,Vector3(.0,.0,.129),Vector3(1.901,1.901,1.))
	for i in 8:
		var axis=F.anchor(shell)
		axis.rotation.z=TAU*i/8.
		var size=1. if i%2==0 else .64
		F.piece(axis,"gem",Vector3(.0,1.,.04),Vector3(.34,.392,.211)*size,GOLD,.18)
		F.piece(axis,"bead",Vector3(.0,.971,.153),Vector3(.164,.193,.118)*size,JADE if i%2==0 else CORD,.38)
	knot=F.anchor(seat,Vector3(.0,-1.,.0))
	F.piece(knot,"bead",Vector3(.0,-.151,.0),Vector3(.205,.28,.18),CORD,.19)
	F.piece(knot,"bead",Vector3(.0,-.301,.0),Vector3(.141,.131,.131),GOLD,.3)
	for i in [-1,1]:
		F.stick(knot,Vector3(.0,-.35,.0),Vector3(.09*i,-.72+.099*i,.0),.081,CORD,.09,"spire")
	shine=Forge.jet(self,.35)

func watch(q,low:bool):
	var master=q.kind==D.BOSS
	var t:float=q.age
	var arriving=G.OPEN if not master else .50
	var open=smoothstep(arriving-.19,arriving+.097,t)
	var a:float=t-q.mirror_pulse
	var ready=smoothstep(-.76,.0,a)*(1.-smoothstep(.0,.203,a))
	var glow=smoothstep(-.051,.0,a)*(1.-smoothstep(.03,.197,a))
	var bearing=G.facing(q)
	var n=Vector2.from_angle(bearing)
	var beat=.091*sin(t*2.71+q.uid)
	var turn=PI*1.99*(1.-open)
	var side=1.
	var appear=smoothstep(.0,.146,t-q.variant*.047)
	var size=(.555 if master else .366)*(.96+beat*.19+.071*ready+.07*glow)*side
	seat.scale=Vector3.ONE*maxf(.001,size*appear)
	# The projected face normal bisects the two rays. Keep some foreshortening
	# so the polished face and rolled edge are both visible from the camera.
	var tilt=turn+open*(1.13 if master else 1.22)
	shell.basis=Basis(Vector3.BACK,-bearing)*Basis(Vector3.UP,tilt)
	shell.position=-shell.basis.z*.129
	# Hang the tassel from the lowest projected point of the rim.
	var low_edge=Vector2(-shell.basis.x.y,-shell.basis.y.y).normalized()
	knot.position=shell.transform*Vector3(low_edge.x,low_edge.y,.04)
	knot.rotation.z=.14*sin(4.45*t+q.uid)+.145*(1.-ready)*n.x
	disc.set_instance_shader_parameter("polish",Vector4(t,ready,glow,open-.53))
	disc.set_instance_shader_parameter("compass",Vector4(n.x,n.y,.0,float(master)))
	shine.scale=Vector3.ONE*maxf(.01,size*(4.24+1.43*glow))
	Forge.flow(shine,t,2.,(.26*glow+.049*ready)*(.48 if low else 1.),1.,q.uid)
	if master:
		for line in lines:line.hide()
		for i in q.salvo.size():
			var shot=q.salvo[i]
			var local=G.age_of(q,i)
			while lines.size()<=i:
				var strip=F.put(self,F.primitive("quad"),light,Vector3.ZERO)
				lines.append(strip)
			var ray=lines[i]
			var dir:Vector2=shot[1]-shot[0]
			var mid:Vector2=(shot[1]+shot[0])*.5-q.pos
			var length_=maxf(.001,dir.length()*.01)
			var fade=1.-smoothstep(G.HOLD-.025,G.HOLD+.035,local)
			var echo=1.-smoothstep(G.HOLD,G.HOLD+G.AFTER,G.age_of(q,q.salvo.size()-1))
			var advance=clampf((a+G.WARNING)/G.WARNING*q.salvo.size()-i,.0,1.)
			ray.show()
			ray.position=Vector3(mid.x*.01,-mid.y*.01,.246)
			ray.rotation.z=-dir.angle()
			ray.scale=Vector3(length_,1.21,1.)
			ray.set_instance_shader_parameter("ray",Vector4(local,G.reach(local),fade,length_))
			ray.set_instance_shader_parameter("silk",Vector4(advance,echo,float(i),float(low)))
