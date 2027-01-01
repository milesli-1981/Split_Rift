extends RefCounted
## A seated performer. Measurements are in the unscaled rest space of
## qin_seated.glb, with the audience on +Z and the player's right on -X.
const R=preload("res://rift/game/roster.gd")
const D=preload("res://rift/game/duel.gd")
const QIN=preload("res://rift/models/qin_seven.glb")
const LACQUER=preload("res://rift/presentation/qin_lacquer.gdshader")
const TABLE=Vector3(0,1.19,.31)
const STRIDE=.019
const FLURRY=D.QIN_INTERVAL
const PRESS=3
const PLUCK=1
const IDLE_NOTES=[1.65,6.36]
const SIDES=["Right","Left"]
const TIP_LENGTH=[.023,.020,.022,.020,.018]
var ensemble:Node3D
var lacquer:ShaderMaterial
var digits=[]
var targets=[Vector3.ZERO,Vector3.ZERO]
var joints=[]
const SPREAD=[.056,.065,.006,-.061,-.155]
const THUMB=[.37,.63,.84]
const CURL=[.23,.91,1.34]
var playing_string=3.
var stopping_string=3.
var note=.0
var sweep=.0
var pressure=.0

func _init(actor):
	# Keep the hero's pivot at unit scale. It also controls flight banking
	# and compensation around the gameplay hit point.
	joints.resize(15)
	ensemble=Node3D.new()
	actor.pivot.add_child(ensemble)
	actor.body.reparent(ensemble,false)
	actor.prop=actor.gear(QIN,TABLE,1.)
	actor.prop.reparent(ensemble,false)
	ensemble.scale=Vector3.ONE*1.18
	ensemble.position=Vector3(.0,-.461,-.112)
	actor.mount.scale=Vector3(.99,.97,.96)
	for n in [actor.body,actor.prop]:
		for m in n.find_children("*","MeshInstance3D",true,false):
			if m.name!="Seated" and m.name!="Guqin":continue
			var mat=ShaderMaterial.new()
			mat.shader=LACQUER
			mat.set_shader_parameter("accent",R.COLORS[R.QIN])
			if m.name=="Guqin":lacquer=mat
			else:mat.set_shader_parameter("uplight",Vector3(.14,.42,.32))
			m.material_override=mat
			actor.cells.append(mat)
	for side in SIDES:
		var hand=[]
		for k in 5:
			var chain=[]
			var base=side+"F"+str(k)+"_"
			for j in 3:
				var key=base+str(j)
				var from=actor.rest[key].origin
				var to=actor.rest[base+str(j+1)].origin if j<2 else from+(from-actor.rest[base+"1"].origin).normalized()*TIP_LENGTH[k]
				chain.append([key,to-from])
			hand.append([actor.rest[base+"0"].origin-actor.rest[side+"Hand"].origin,chain])
		digits.append(hand)

static func string_at(x:float,k:float)->Vector3:
	var z=STRIDE*(3.-k)
	return TABLE+Vector3(x,-.001-.013*(z/.088)*(z/.088),z)

func contact_position(a)->Vector3:
	return a.pivot.transform*ensemble.transform*string_at(-.273,3.)

func idle_struck(before:float,after:float)->bool:
	for beat in IDLE_NOTES:
		if before<beat and after>=beat:return true
	return false

static func phrase(t:float,p:float,q:float,r:float,end:float)->float:
	return smoothstep(p,q,t)*(1.-smoothstep(r,end,t))

# Charge stops and the sounding image share contact times. Earlier
# gestures give way to a real release, injury, or emergency sweep.
var answer_at=10.
var answer_string=3.
var picked_string=3.

func accompany(p,pieces:Array,tick:int):
	answer_at=10.
	if p.recoil>=.12 or p.recoil<=.0:picked_string=1.+R.qin_degree(p.pos.x)
	if p.recoil>.0:
		# The latest release keeps its pitch if the hand moves into
		# the next band. Also reconstruct the exact contact on seek.
		for q in pieces:
			if q.kind in [D.SHOT,D.SOUND] and q.side==p.side and q.style==R.QIN and q.age<.135:
				picked_string=1.+R.qin_degree(q.start.x)
				break
		return
	if tick<0 or p.cast_level>0 or p.cast_age<.20 or p.blast_age<1.7 or p.hurt>.0:return
	if p.charging:
		var gap=p.beat_interval()
		var beat=maxi(1,roundi(float(tick-p.focus_tick)/gap))
		answer_at=(tick-p.focus_tick-beat*gap)*D.STEP
		answer_string=2. if beat%2 else 4.
		return
	for q in pieces:
		if q.kind!=D.BOSS or q.style!=R.QIN or q.owner!=p.side or q.dead:continue
		var coming=not q.salvo.is_empty() and q.next_hit-q.age<.18
		var beat=q.step if coming else maxi(0,q.step-1)
		if D.qin_voice(beat)==1:return
		answer_at=q.age-q.next_hit if coming else q.since_volley()
		answer_string=D.QIN_ORDER[beat%7]
		return

func play(a,t:float,c:float,arc:float,hurt:float,shot:float,bomb:float):
	var age:float=a.action_age-R.RELEASE[R.QIN]
	var contact:float=a.rite_age-D.CONTACT[R.QIN]*D.STEP
	var idle=a.repose
	var breath=sin(t*idle.rate(2.45))
	var drift=sin(t*idle.rate(1.41)-.46)
	var sway=sin(t*idle.rate(3.12)+.43)
	var accent:float=idle.accent
	var answer:float=idle.echo
	# Two unhurried phrases. Hold the press after the other hand releases.
	var pick=idle.beat(IDLE_NOTES[0],1.752,1.825,2.17)+idle.beat(IDLE_NOTES[1],6.478,6.59,6.97)
	var prepare=idle.beat(.75,1.33,1.41,IDLE_NOTES[0])+idle.beat(5.40,6.01,6.09,IDLE_NOTES[1])
	# The second phrase anticipates with the shoulder. Leave the fingertip
	# planted for the attack, then let the wrist follow the elbow upwards.
	var float_off=idle.beat(1.70,1.96,2.08,2.70)+idle.beat(6.41,6.681,6.76,7.50)
	var listen=idle.beat(6.63,7.33,7.85,9.67)
	var downstroke=smoothstep(-.118,.0,contact)
	var ring=phrase(contact,.0,.19,.38,.952)
	var draw=phrase(contact,-.66,-.243,-.15,.022)
	var ripples=sin(maxf(.0,contact)*18.)*ring
	# Studio timing only. Combat uses the ordinary shot and beat cues.
	var strike=.0
	var rebound=.0
	var after=.0
	var wave=.0
	for k in 3:
		var u=age-k*FLURRY
		strike+=phrase(u,-.076,.0,.007,.075)
		rebound+=phrase(u,.032,.097,.113,FLURRY-.052)
		after+=phrase(u,-.006,.0,.035,FLURRY)
		wave+=smoothstep(-.06,.0,u)
	var tail=2.*FLURRY
	var cue=phrase(answer_at,-.172,-.052,.056,.205)*(1.-bomb)
	var finger=phrase(answer_at,-.097,-.008,.019,.089)*cue
	strike+=finger*.61
	rebound+=phrase(answer_at,.016,.084,.103,.201)*cue
	var trail=phrase(age,tail+.032,tail+.153,tail+.212,tail+.48)
	var single=1.-clampf(shot/.13,.0,1.)
	var pluck=sin(PI*single)*(1.-phrase(age,-.12,.0,tail+.08,tail+.33))*(1.-bomb)
	var release=phrase(age,-R.RELEASE[R.QIN],.0,tail+.032,tail+.173)
	var lift=c*(1.-release)
	var bright=1.-float(a.reduced)*.65
	# Balance the moving hem against a planted pelvis. Only the spine,
	# shoulder line and neck lead the hand, never the instrument itself.
	var turn=.063*drift+.74*idle.trunk.y-.13*c+.21*arc-.057*pluck
	turn+=.194*draw-.224*ring+.023*ripples-.053*a.slide.x
	var bend=.146+.023*breath+.84*idle.trunk.x+.044*lift+.055*strike-.061*trail
	bend+=.132*draw-.142*ring-.16*hurt+.102*a.salute_head-.058*listen
	var lean=.012*sway+.48*idle.trunk.z+.048*lift-.033*strike+.054*draw-.084*ring+.046*a.slide.x
	var trunk=Vector3(bend,turn,lean)
	a.rotate_bone("Spine",Basis.from_euler(.35*trunk))
	a.rotate_bone("Spine2",Basis.from_euler(trunk))
	var look=Vector3(.17+.035*breath+.133*c-.12*trail-.163*hurt+.205*a.salute_head,
		.067+.103*drift-.144*lift+.077*arc+.21*a.slide.x,-.036-.043*sway)
	look+=idle.gaze+Vector3(.15,-.31,.097)*draw+Vector3(-.195,.25,-.114)*ring
	a.rotate_bone("Head",Basis.from_euler(look))
	a.rotate_bone("Beard",Basis.from_euler(Vector3(-.07+.034*sway-.078*draw,.57*look.y,.055*drift+.13*a.carry.x+.122*ring)))
	a.rotate_bone("Pin",Basis.from_euler(Vector3(.082*sway+.17*a.carry.y,0.,-.08*drift-.165*a.carry.x+.18*ring)))
	# The lap stays pressed against the crossed knees. The two side panels
	# catch the wind a little later than the main train, in opposite phases.
	var gust=sin(t*idle.rate(4.06)-.37)
	var train=Basis.from_euler(Vector3(.048*breath+.132*a.glide.z+.108*arc+.06*ring,-.192*a.carry.x,.035*sway))
	a.rotate_bone("Train",train)
	for i in 2:
		var d=1. if i else -1.
		var lag=.04*drift+.027*d*gust+.058*(a.slide.y-a.carry.y)+.041*draw
		var fan=.033*sway-.05*a.carry.x+.043*d*ring
		a.rotate_bone(SIDES[i]+"Hem",train*Basis.from_euler(Vector3(lag,fan,.025*d*breath)))
	a.rotate_bone("KneeHem",Basis.from_euler(Vector3(.018*drift-.035*arc,.0,.024*sway-.065*a.carry.x)))
	# Stop with the ring finger. Use an audible-looking press and slide,
	# followed by a narrowing vibrato, while the picking hand answers.
	var stroke=sin(t*idle.rate(18.85))*(.3+.7*maxf(answer,release))
	var sx=.168+.048*drift+.009*stroke+.075*accent-.15*answer-.107*lift
	sx+=release*(-.106+.066*wave+.028*sin(PI*wave))+.11*trail-.028*pluck+.011*ripples
	sx=lerpf(sx,.096+.155*smoothstep(-.266,.088,contact)+.037*ring,bomb)
	var gather=draw*(1.-smoothstep(-.327,-.118,contact))
	var px=-.273+.008*breath+.016*pick-.017*answer-.012*pluck+.019*c+.036*rebound
	px=lerpf(px,-.267-.017*downstroke+.064*ring-.062*gather,bomb)
	var quiet=1.-maxf(hurt,a.salute_wrist)
	var l_up=.041*listen+.041*trail+.117*hurt+.046*a.salute_wrist+.077*ring+.014*rebound
	var r_up=.079*float_off+.046*prepare+.054*listen+.034*pluck
	r_up+=.079*lift+.039*rebound+.116*trail+.096*hurt+.094*a.salute_wrist
	r_up=lerpf(r_up,.176*gather+.204*ring,bomb)
	var fired=(1.-smoothstep(.0,.115,single*.13))*(1.-release)*(1.-bomb) if shot>0. else .0
	var touch=idle.beat(1.643,IDLE_NOTES[0],1.68,1.95)+idle.beat(6.353,IDLE_NOTES[1],6.41,6.83)
	playing_string=lerpf(lerpf(3.,picked_string,fired),answer_string,cue)
	r_up*=(1.-finger)*(1.-fired)
	playing_string=lerpf(playing_string,4.-wave,release)
	playing_string=lerpf(playing_string,6.*(1.-downstroke),bomb)
	stopping_string=lerpf(3.,playing_string,maxf(fired,maxf(release,cue)))
	if idle.coda>.0:
		var sweep=smoothstep(.63,1.22,idle.final_time)
		playing_string=lerpf(5.93,.16,sweep)
		r_up+=.139*smoothstep(1.12,1.69,idle.final_time)
		l_up+=.05*smoothstep(1.31,2.17,idle.final_time)
	elif idle.coda<.0:
		var mute=smoothstep(.37,1.25,idle.final_time)
		sx=lerpf(sx,.097,mute)
		px=lerpf(px,-.176,mute)
		l_up*=1.-mute
		r_up*=1.-mute
	pressure=(1.-smoothstep(.0,.015,l_up))*(1.-bomb)
	var focus=clampf(1.-maxf(pick,pluck)-.16*rebound+.14*strike,.0,1.)
	var left=string_at(sx,stopping_string)+Vector3(0.,l_up-.007*pressure,.038*ring)
	var right=string_at(px,playing_string)+Vector3((.026*answer+.083*trail)*(1.-bomb),r_up,lerpf((.009*lift*(1.-fired)-.019*pluck-.028*pick+.021*prepare)*(1.-finger),.035*gather+.112*ring,bomb))
	_hand(a,0,right,Vector3(.123+.081*lift+.08*trail-.176*gather-.194*ring-.109*draw,-.237-.06*draw+.155*ring,.969),
		-.092-.13*answer+.207*ring,focus,.1+.51*answer+.64*ring+.31*trail)
	_hand(a,1,left,Vector3(clampf(-.49+1.42*(sx-.145),-.67,-.18)+.06*ring,-.207-.042*c,.88),
		.134+.186*lift+.18*ring,1.,.22*trail+.45*ring+.26*listen)
	sweep=phrase(contact,-.125,-.003,.075,.44)*quiet
	note=clampf(maxf(finger,maxf(maxf(touch,fired),maxf(after,sweep))),.0,1.)*quiet
	lacquer.set_shader_parameter("silk",Vector2(.052*drift-.088*a.carry.x+.061*ring,-.038-.062*a.glide.z+.035*sway-.074*arc))
	lacquer.set_shader_parameter("note",Vector4(t,playing_string,note*bright,sweep*bright))
	lacquer.set_shader_parameter("stop_at",Vector3(sx,stopping_string,pressure))
	lacquer.set_shader_parameter("pluck_at",px)
	var stream=Vector2(-.62*a.glide.x,-.31*a.glide.z+.14*a.glide.y)
	a.mount.flow(t,c,arc,(a.slide+stream).limit_length(),(a.carry+stream*.79).limit_length(),a.reduced)
	a.mount.rotation.y=.088*sway
	a.mount.position=Vector3(0.,.372+.010*breath,.027)

func _hand(a,id:int,contact:Vector3,palm:Vector3,roll:float,engage:float,open:float):
	var d=1. if id==1 else -1.
	var left=id==1
	var sounding=PRESS if left else PLUCK
	var frame=Basis(palm.normalized(),roll)*a._wrist(left,palm,Vector3.UP)
	var offset=Vector3.ZERO
	for k in 5:
		var finger=digits[id][k]
		var tip:Vector3=frame*finger[0]
		var curl=.5 if k==0 else .41+.088*k
		if k==sounding:curl=.78+.29*engage
		elif k==4:curl=.31 if left else .38
		elif k==3 and not left:curl=.42
		elif k==2 and left:curl=.39
		curl*=1.-open*.67
		for j in 3:
			var joint=finger[1][j]
			var bend=(THUMB if k==0 else CURL)[j]*curl
			var fan=SPREAD[k]*(1.-.71*open)
			var rot=frame*Basis(Vector3.UP,d*fan)*Basis(Vector3.BACK,-d*bend)
			tip+=rot*joint[1]
			joints[3*k+j]=rot
		if k==sounding:offset=tip
	# Compose each phalanx in actor space, then solve backwards from the
	# pad of the active finger. The arm places the wrist, not the fingertip.
	var target=contact+Vector3.UP*.002-offset
	var pole=Vector3(.66*d,-.86,-.48)-palm*1.83
	a.reach(left,target,pole,palm,Vector3.UP,.0,frame)
	for k in 5:
		for j in 3:
			a.rotate_bone(digits[id][k][1][j][0],joints[3*k+j],true)
	targets[id]=contact
