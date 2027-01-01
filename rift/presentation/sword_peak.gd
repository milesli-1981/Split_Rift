extends Node3D
## A windswept mountain in the boss's own camera plane. Nothing here advances
## the duel. A paused frame, a live frame and a seek share one absolute pose.
const F=preload("res://rift/presentation/form.gd")
const D=preload("res://rift/game/duel.gd")
const Relic=preload("res://rift/presentation/relic.gd")
const ROOTS=[Vector3(-.467,-.042,.226),Vector3(-.243,-.074,.368),Vector3(.051,-.012,.376),
	Vector3(.31,-.038,.335),Vector3(.541,-.052,.146)]
const ANGLES=[.765,.276,-.076,-.353,-.717]
const SIZE=[1.19,1.351,1.425,1.13,1.14]
const STAGGER=[.053,.022,.0,.036,.069]
static var stone:ShaderMaterial
static var cloud:ShaderMaterial
var seat:Node3D
var peak:MeshInstance3D
var banks=[]
var swords:Array[Relic]=[]

func _init():
	_inks()
	seat=F.anchor(self)
	peak=F.put(seat,preload("res://rift/models/cairn.res"),stone,Vector3.ZERO)
	for z in [-.97,.42]:
		banks.append(_cloud(self,Vector3(0.,.0,z)))
	for i in 5:
		var sword=Relic.new()
		add_child(sword)
		swords.append(sword)

static func _inks():
	if not stone:
		stone=ShaderMaterial.new()
		stone.shader=preload("res://rift/presentation/sword_peak.gdshader")
		cloud=ShaderMaterial.new()
		cloud.shader=preload("res://rift/presentation/peak_mist.gdshader")
		cloud.render_priority=-5

static func _cloud(parent:Node3D,at:Vector3)->MeshInstance3D:
	return F.put(parent,F.primitive("quad"),cloud,at,Vector3(3.56,2.67,1.))

static func remnants(parent:Node3D)->MeshInstance3D:
	_inks()
	var mist=_cloud(parent,Vector3.ZERO)
	mist.rotation.x=-PI*.25
	return mist

static func part(mist:MeshInstance3D,age:float,low:bool):
	var u=clampf(age/.57,.0,1.)
	mist.visible=u<1.
	if not mist.visible:return
	mist.set_instance_shader_parameter("air",Vector4(1.81*age,0.,1.-(1.-u)**2,2.))
	mist.set_instance_shader_parameter("tide",Vector4(.46 if low else 1.,1.,0.,(1.-smoothstep(.067,1.,u))*(.57 if low else .96)))

func watch(q:D.Piece,low:bool):
	var t=q.age
	var left=q.next_hit-t
	var drawing=q.salvo.size()==5
	var ready=smoothstep(.0,.399,D.WINDUP-left) if drawing else .0
	var after=t-q.next_hit+D.PERIOD if q.step else 2.
	var hit=smoothstep(.0,.095,q.flash)
	var echo=1.-smoothstep(.0,.418,after)
	var jump=sin(TAU*clampf(after/.373,.0,1.))*echo
	var f=.44 if low else 1.
	var enter=smoothstep(.044,.654,t)
	var veil=1.-smoothstep(.0,.321,t)+smoothstep(9.59,9.94,t)
	var leave=smoothstep(D.LAST_VOLLEY+.02,D.LAST_VOLLEY+.74,t)
	seat.rotation=Vector3(.095+.044*sin(2.6*t),-.189*sin(1.67*t-.061),.025*sin(3.144*t)-.026*jump*f)
	seat.position=Vector3(.0,.017*sin(4.146*t)+.05*jump*f,-.304)
	seat.scale=Vector3.ONE*(.83+.17*enter-.12*leave)
	peak.set_instance_shader_parameter("mountain",Vector4(t,hit*f,ready*f,echo*f))
	peak.set_instance_shader_parameter("veil",veil)
	for k in 2:
		banks[k].set_instance_shader_parameter("air",Vector4(t,ready*f,echo*f,k))
		banks[k].set_instance_shader_parameter("tide",Vector4(f,enter,leave,smoothstep(.0,.128,t)*(1.-smoothstep(9.64,9.984,t))))
	for i in 5:_draw_sword(i,q,after,drawing,hit,low)

func _draw_sword(i:int,q:D.Piece,after:float,drawing:bool,hit:float,low:bool):
	var blade=swords[i]
	var t=q.age-q.next_hit
	var wait:float=STAGGER[i]
	var arrival=smoothstep(.238+wait,.553+wait,after)
	if q.next_hit>D.LAST_VOLLEY:arrival=.0
	if arrival<=.0:
		blade.hide()
		return
	var joint=seat.transform
	var root=joint*ROOTS[i]
	var tilt=Basis(Vector3.BACK,ANGLES[i])*Basis(Vector3.RIGHT,.192)
	var axis=joint.basis.orthonormalized()*tilt
	var length_:float=SIZE[i]*seat.scale.x
	var roll=.133*cos(i*4.6)
	var size=length_*(.39+.61*arrival)
	var at=root+axis.y*lerpf(-.136,.043,arrival)
	var lit=.0
	if drawing:
		# Draw along the socket first. Rise clear of the crest, then turn
		# over the locked lane. Hold the final line for the last few frames.
		var s=D.WINDUP+t-wait
		var lift=smoothstep(.0,.16,s)
		var spread=smoothstep(.058,.309+(.069-wait)*.56,s)
		var turn=smoothstep(.151,.365+(.069-wait)*.5,s)
		var shot=q.salvo[i]
		# Rebase the whole group together. Individual lift delays must not
		# turn the peak's lateral velocity into overlapping adjacent swords.
		var mid:Vector2=q.salvo[2][0]
		var delta:Vector2=(shot[0]-mid)*.01
		var slide:Vector2=(mid-q.pos)*.01*smoothstep(.094,.38,D.WINDUP+t)
		var end=Vector3(delta.x,-delta.y,Relic.FRONT+delta.y)
		at+=axis.y*(.249*lift)
		at=at.lerp(end,spread)+Vector3(.172*(i-2),.174,.328)*sin(PI*spread)
		at+=Vector3(slide.x,-slide.y,slide.y)
		axis=axis.slerp(Relic.point(shot[1]),turn)
		roll=lerpf(roll,.0,turn)+.64*sin(PI*turn)*cos(i*3.)
		size=lerpf(length_,1.,turn)
		lit=smoothstep(.034,.299,s)
		# The sockets shiver at slightly different rates. Straighten before
		# handoff so the locked trajectory and the projectile still coincide.
		roll+=.074*lit*(1.-smoothstep(-.11,-.033,t))*sin((64.+i*1.41)*t+.5*i)
	blade.pose(i,at,axis,roll,size,t,lit,hit*(1.-lit),low)
