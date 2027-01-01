extends Node3D
## 沧浪引. The fixed moon remains the sole contact hazard. The crossing,
## its two players and every reflection are projected in lane space.
const D=preload("res://rift/game/duel.gd")
const F=preload("res://rift/presentation/form.gd")
const SKY=preload("res://rift/presentation/sky_qin.gdshader")
const CEL=preload("res://rift/presentation/song_cel.gdshader")
const ART=preload("res://rift/models/qin_scroll/crossing.png")
const WAVE=preload("res://rift/visions/qin.png")
const SEATED=preload("res://rift/models/qin_scroll/pluck.png")
const STANDING=preload("res://rift/models/qin_scroll/reed.png")
# World units use the same 800 x 900 coordinate system as the collision code.
const SIZE=.595
const WRIST=Vector2(457.,632.)
const PRESS=Vector2(952.,678.)
const TIP=Vector2(611.,705.)
const HIP=Vector2(511.,581.)
const FINGER=Vector2(296.,257.)
const HINGE=Vector2(156.,312.)
const BORE=Vector2(124.,301.)
const PLAYHEAD=Vector2(751.,359.)
const MID=Vector2(400.,175.)
const LANE=Vector2(800.,350.)
# Artist registration marks, all in original (pre-import) cel pixels.
const PICK=Vector2(611.,705.)
const ANKLE=Vector2(491.,1510.)
const SCALE_Q=.177
const SCALE_F=.149
const STAND=Vector2(-80.,41.)
var waist:Node3D
var hand:Node3D
var left:Node3D
var fingering:Node3D
var layers:Array[MeshInstance3D]=[]
var proximity=1.
var breathing=.0
var inflection=.0
var plucking=.0
var focus=.0
var seat:Node3D
var ferry:Node3D
var heel:Node3D
var pivot:Node3D
var throat:Node3D
var moon:MeshInstance3D
var landscape:MeshInstance3D
var current:MeshInstance3D
var hull:MeshInstance3D
var qin:MeshInstance3D
var gaze:MeshInstance3D
var dizi:MeshInstance3D
var fringe:MeshInstance3D
var deck=Vector2.ZERO
var bamboo=Vector2.ZERO
var spark=Vector2.ZERO
var playing=Vector2.ZERO
var appear=.0
static var water_layers:Array[ShaderMaterial]=[]
static var actor_layers:Array[ShaderMaterial]=[]

static func _water(kind:int,priority:int)->ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=SKY
	mat.render_priority=priority
	mat.set_shader_parameter("page",ART)
	mat.set_shader_parameter("sea",WAVE)
	mat.set_shader_parameter("kind",kind)
	return mat

static func _ink(id:int,priority:int)->ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=CEL
	mat.render_priority=priority
	mat.set_shader_parameter("kind",id)
	mat.set_shader_parameter("drawing",SEATED if id in [2,3,4,5] else STANDING)
	return mat

static func pos(p:Vector2,z=.0)->Vector3:
	return Vector3(.01*p.x,-.01*p.y,z)

static func lift(p:Vector3)->Vector2:
	return MID+100.*Vector2(p.x,-p.y)

static func rect(parent:Node3D,material:Material,corner:Vector2,size:Vector2,z:float):
	return F.put(parent,F.primitive("quad"),material,pos(corner+size*.5,z),Vector3(.01*size.x,.01*size.y,1.))

# Each part is a rigid plane with a real hinge. The flute, lips and
# supporting fingers stay on the same level throughout the performance.
func ink_piece(parent:Node3D,id:int,origin:Vector2,scale_:float,z:float,corner=Vector2.ZERO,size=Vector2.ZERO):
	var sheet=Vector2(1536.,1024.) if id in [2,3,4,5] else Vector2(1024.,1536.)
	var extent=sheet if size==Vector2.ZERO else size
	var part=rect(parent,actor_layers[id],(corner-origin)*scale_,extent*scale_,z)
	part.set_instance_shader_parameter("region",Vector4(corner.x,corner.y,extent.x,extent.y))
	layers.append(part)
	return part

func _init():
	if water_layers.is_empty():
		for i in 4:water_layers.append(_water(i,[-5,-4,1,2][i]))
		for i in 8:actor_layers.append(_ink(i,[-2,-1,-1,0,1,1,-3,0][i]))
	seat=F.anchor(self)
	landscape=rect(seat,water_layers[0],-MID,Vector2(336.,262.),-2.55)
	ferry=F.anchor(seat)
	ferry.scale=Vector3(SIZE,SIZE,1.)
	hull=rect(ferry,water_layers[1],Vector2(-215.,-74.),Vector2(468.,181.),.0)
	heel=F.anchor(ferry,pos(STAND))
	ink_piece(heel,6,ANKLE,SCALE_F,.04,Vector2(0.,532.),Vector2(1024.,1004.))
	waist=F.anchor(heel,pos((HIP-ANKLE)*SCALE_F))
	dizi=ink_piece(waist,0,HIP,SCALE_F,.08,Vector2.ZERO,Vector2(1024.,961.))
	pivot=F.anchor(waist,pos((HINGE-HIP)*SCALE_F))
	fringe=ink_piece(pivot,1,HINGE,SCALE_F,.10,Vector2(125.,310.),Vector2(63.,162.))
	fingering=F.anchor(waist,pos((FINGER-HIP)*SCALE_F))
	ink_piece(fingering,7,FINGER,SCALE_F,.11,Vector2(247.,205.),Vector2(115.,74.))
	qin=ink_piece(ferry,2,PICK,SCALE_Q,.18)
	throat=F.anchor(ferry,pos((PLAYHEAD-PICK)*SCALE_Q))
	gaze=ink_piece(throat,3,PLAYHEAD,SCALE_Q,.19,Vector2(474.,.0),Vector2(512.,549.))
	hand=F.anchor(ferry,pos((WRIST-PICK)*SCALE_Q))
	ink_piece(hand,4,WRIST,SCALE_Q,.22,Vector2(434.,592.),Vector2(194.,132.))
	left=F.anchor(ferry,pos((PRESS-PICK)*SCALE_Q))
	ink_piece(left,5,PRESS,SCALE_Q,.21,Vector2(808.,635.),Vector2(204.,100.))
	current=rect(seat,water_layers[2],-MID,Vector2(336.,262.),.25)
	moon=rect(self,water_layers[3],Vector2(-87.,-87.),Vector2(174.,174.),.58)

static func span(t:float,a:float,b:float,c:float,d:float)->float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

# One slow passage downstream. The scale stays fixed and the prow never
# turns around to answer an attack. The moon stays above the prow.
static func drift(t:float)->Vector2:
	return Vector2(141.+29.*smoothstep(-1.,11.,t),
		165.+1.09*sin(1.93*t+.12)+.58*sin(t*3.36+.48)+4.3*(1.-smoothstep(.0,1.2,t)))

func observe(p:Vector2)->Vector2:
	return lift(ferry.transform*pos(p))

func blow(p:Vector2)->Vector2:
	return lift(ferry.transform*heel.transform*waist.transform*pos((p-HIP)*SCALE_F))

# An approaching pilot passes in front. Never dim the live moon or a warning.
func yield_lane(p:Vector2):
	var delta=(p-Vector2(153.,145.))/Vector2(199.,140.)
	proximity=lerpf(.23,1.,smoothstep(.74,1.34,delta.length()))

func perform(t:float,low:bool):
	var strength=.57 if low else 1.
	var swell=.66*span(t,-.45,1.74,1.85,2.88)+span(t,2.52,4.37,4.73,6.32)+.54*span(t,5.89,7.23,7.63,9.85)
	breathing=swell
	# A long inhalation leads the two phrases. The shoulder settles before
	# the end of the note. Smaller, delayed movements follow the instrument.
	waist.rotation.z=strength*(.035-.075*swell+.009*sin(2.48*t))
	heel.rotation.z=strength*(.006*cos(t*1.66)-.004*swell)
	pivot.rotation.z=-waist.rotation.z-heel.rotation.z-ferry.rotation.z+strength*(.047*sin(3.31*t)+.019*cos(t*5.2))
	inflection=span(t,2.71,2.91,3.07,3.26)+span(t,3.29,3.51,3.86,4.14)
	inflection+=span(t,4.19,4.37,4.46,4.67)+span(t,5.64,5.93,6.42,6.69)+span(t,6.81,7.15,7.37,7.68)
	fingering.rotation.z=strength*.154*inflection
	# Keep the eyes closed. One weight change per line, independent of
	# the seven weapon events, with the head following the shoulder.
	focus=.93*span(t,-.28,1.52,2.01,4.32)+.79*span(t,4.48,5.92,6.19,7.44)+.98*span(t,7.01,9.11,9.27,10.78)
	throat.rotation.z=strength*(.073*focus-.034*swell+.009*sin(t*2.133+.82))
	throat.position=pos((PLAYHEAD-PICK)*SCALE_Q+strength*Vector2(-1.86*focus,2.46*focus-.84*swell))
	# A rolling arpeggio continues under the flute. The wrist returns to the
	# board before each release and the left hand glides along the string.
	var lift_=.0
	var attack=.0
	for beat in ATTACKS:
		var a=t-beat
		lift_+=span(a,-.196,-.093,-.076,.007)+.34*span(a,.007,.094,.129,.292)
		attack=maxf(attack,smoothstep(-.047,.003,a)*(1.-smoothstep(.014,.183,a)))
	plucking=attack
	hand.rotation.z=strength*(.153*minf(1.,lift_)+.012-.019*attack)
	var slide=(sin(t*2.32-.31)+.42*sin(t*3.51)+.64*span(t,4.46,5.65,5.91,6.68))*strength
	left.position=pos((PRESS-PICK)*SCALE_Q+Vector2(2.16,.096)*slide)
	left.rotation.z=strength*(.014+.028*sin(t*2.32+.51)+.018*attack)
	spark=lift(ferry.transform*hand.transform*pos((TIP-WRIST)*SCALE_Q))
	bamboo=blow(BORE)
	var light=Vector4(t,appear,attack*strength,swell)
	for layer in layers:
		layer.set_instance_shader_parameter("light",light)
		layer.set_instance_shader_parameter("visibility_gain",proximity)

# Accented finger contacts in qin_poem.wav. Fast ornaments share one
# sweep of the wrist. The held flute line leaves the hands at rest.
const ATTACKS=[.418,.892,1.348,1.799,2.223,2.658,3.103,3.688,4.018,4.494,5.352,7.462,7.868,8.177,8.58,9.102]

func watch(q,low:bool):
	var t=q.age
	var after=q.since_volley()
	var active=not q.salvo.is_empty()
	var index=q.step if active else maxi(0,q.step-1)
	var phase=t-q.next_hit if active else after
	var ready=smoothstep(-D.WINDUP,.0,phase) if active else .0
	appear=smoothstep(.0,.69,t)*(1.-smoothstep(9.04,9.96,t))
	seat.position=pos(MID-q.pos)
	deck=drift(t)
	ferry.position=pos(deck-MID,-1.18)
	ferry.rotation.z=(.0046*sin(t*1.83)+.0031*sin(t*2.86+.53))*(.4 if low else 1.)
	perform(t,low)
	var voice=D.qin_voice(index)
	var contact=1.-smoothstep(.02,.35,after) if not active and q.step>0 else .0
	playing=Vector2(contact if voice!=1 else .0,contact if voice!=0 else .0)
	var stroke=Vector4(t,voice,ready,after)
	var timber=Vector4(deck.x,deck.y,ferry.rotation.z,SIZE)
	landscape.set_instance_shader_parameter("moon_at",D.QIN_MOON)
	for layer in [landscape,current,hull,moon]:
		var opacity=appear*proximity
		if layer==moon:opacity=smoothstep(.0,.52,t)*(1.-smoothstep(9.33,9.93,t))
		layer.set_instance_shader_parameter("hand",stroke)
		layer.set_instance_shader_parameter("tint",Vector4(opacity,plucking,breathing,float(low)))
		layer.set_instance_shader_parameter("ferry",timber)
		layer.set_instance_shader_parameter("source",Vector4(spark.x,spark.y,bamboo.x,bamboo.y))
