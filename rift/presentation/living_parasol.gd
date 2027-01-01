extends RefCounted
## 朱伞引路. The canopy takes the initiative. The pole loads the wrist,
## the shoulder follows and the unweighted sleeve is the last to settle.
## The actor stays centred on the simulation core throughout.
const Grip=preload("res://rift/presentation/parasol_grip.gd")
const R=preload("res://rift/game/roster.gd")
const D=preload("res://rift/game/duel.gd")
var combat=false
var slip=.0
var free=.0
var grip_center=Vector3.ZERO
var aim=Vector3.UP
var weightless=.0
var chase=.0
var drawn=.0
var strike=.0
var shock=.0
var turn=.0
var settle=.0
var tension=.0
var casting=.0
var bowed=.0
var loose=.0
var drift=.0
var stretch=.0
var lift=.0
var twirl=.0
var sidestep=.0
var rescue=.0
var storm=.0
var brace=.0
var fly=.0
var steering=.0
var strain=.0
var spin=.0
var drop=.0
var throw_clock=10.0
var away=.0
var gaze=.0
var watching=.0
var heart=.0
var flight=.0
var wind=.0
var breath=.0
var old=.0
var reel=.0
var catch_up=.0
var wake=.0
var lead=.0
var roll=.0
var shoulder=.0

func arc(t,a,b,c,d):
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func evaluate(a,t,opening,coil,recover,hurt,win):
	var r=a.repose
	var id=r.amount
	var s=r.t
	var mute=1.-.72*float(a.reduced)
	var q=a.rite_age
	var contact=D.CONTACT[R.BRIDE]*D.STEP
	flight=a.action_age-R.RELEASE[R.BRIDE]
	# Nothing is launched by this bit of idle. A quick change of heading
	# closes the distance before the last finger closes on the handle.
	throw_clock=s-.74
	wake=id*(arc(s,.05,.35,.4,.65)-.59*arc(s,.33,.63,.72,1.03))
	loose=arc(throw_clock,-.23,.03,2.28,2.65)*smoothstep(.0,.047,id)
	slip=arc(throw_clock,.018,.119,2.18,2.284)*smoothstep(.06,.39,id)
	free=arc(throw_clock,.13,.79,1.41,2.126)*smoothstep(.31,1.,id)
	gaze=id*arc(s,1.08,1.77,2.44,3.37)
	watching=id*arc(s,1.46,2.22,2.63,3.11)
	# The offered handle touches down. Then it tugs, checks once and lifts.
	reel=id*arc(s,2.39,2.92,3.06,3.55)
	lift=id*arc(s,3.07,3.57,4.32,5.67)
	shoulder=id*arc(s,3.18,3.79,4.52,5.95)
	weightless=id*arc(s,3.31,4.008,4.59,6.07)
	chase=id*arc(s,3.49,4.23,4.91,6.54)
	turn=id*arc(s,4.02,5.19,5.39,6.804)
	drop=id*arc(s,5.19,5.94,6.054,7.14)
	settle=id*arc(s,5.6,6.14,6.39,7.42)
	twirl=id*arc(s,3.64,4.96,5.16,6.34)
	# The same rhythm is compressed into the release and the rite.
	strike=opening
	casting=arc(flight,-.04,.217,.257,.721)
	away=arc(flight,.16,.68,1.04,1.79)
	catch_up=arc(flight,1.18,1.97,2.27,2.86)
	rescue=arc(flight,2.079,2.39,2.44,2.95)
	shock=hurt
	brace=smoothstep(.0,.52,coil)*(1.-opening)
	drawn=coil*(1.-opening)
	storm=arc(q,.0,.297,.399,contact)
	bowed=arc(q,.325,contact,.873,1.58)
	heart=arc(q,.09,.506,.572,.99)
	roll=arc(q,.78,.975,1.,1.49)
	reel+=.28*recover
	tension=arc(win,.04,.463,.78,1.23)
	lead=arc(win,.39,.903,1.1,1.86)
	stretch=arc(win,.721,1.53,1.72,2.78)
	soft_wind(t,a,r,mute)

func soft_wind(t,a,r,mute):
	var allowed=(1.-maxf(storm,bowed))*(1.-.9*arc(flight,-.19,.014,1.54,2.26))*(1.-.91*shock)*(1.-strike)*(1.-.8*drawn)
	wind=sin(t*r.rate(2.26))
	breath=cos(t*r.rate(1.61))
	var snap=a.slide+(a.slide-a.carry)*.87
	steering=clampf(snap.x,-1.,1.)*allowed
	fly=clampf(snap.length(),.0,1.)*allowed
	sidestep=clampf(a.carry.x,-1.,1.)*allowed
	drift=a.carry.length()*allowed
	strain=(1.-r.amount)*.52+.48*fly
	old=arc(r.t,1.04,1.74,1.97,2.91)*r.amount
	spin=1.+.46*fly+.68*storm
	# The air layer only moves the body and never the camera or the hitbox.
	air=mute*((.032*wind+.023*breath)*(1.-maxf(old,lift))+.217*weightless-.088*settle+.044*fly+.095*storm-.106*bowed-.061*shock+.05*rescue+.048*lead)

var air=.0

func perform(a,t,opening,coil,recover,recoil,hurt,win):
	evaluate(a,t,opening,coil,recover,hurt,win)
	var glide=a.glide
	var yaw=.037*wind+.52*sidestep-.61*shoulder+1.42*turn-.4*stretch
	yaw+=.29*brace-.48*casting-.264*storm+.119*bowed+.13*catch_up-.26*shock-.51*glide.x
	var bank=.063*chase-.126*weightless-.103*drift*sidestep+.09*storm-.077*roll+.19*shock+.54*glide.x
	var pitch=.004+.046*breath+.144*drift+.059*chase+.154*casting-.148*drawn+.097*rescue+.115*bowed-.126*shock
	pitch-=.128*a.slide.y+.157*glide.y
	a.pivot.rotation=Vector3(pitch,yaw,bank)
	a.pivot.position=Vector3(.125*chase-.198*turn,air,.0)
	if not combat:
		a.pivot.position+=Vector3.UP-a.pivot.basis.y
	else:
		a.pivot.position.x*=.22
		a.pivot.position.y*=.52
	var lean=-.015+.026*wind+.12*gaze+.161*shoulder-.067*settle+.055*fly-.127*brace+.163*casting-.114*storm+.303*bowed+.2*shock+.14*stretch
	var twist=-.144+.059*breath-.375*watching+.101*reel-.38*shoulder+.47*twirl-.229*sidestep
	twist+=-.512*brace+.532*strike-.241*away+.185*catch_up+.34*heart-.224*roll+.38*shock-.323*lead
	var slant=.032*breath+.123*gaze-.142*lift+.177*turn+.062*sidestep-.163*brace+.143*casting+.062*bowed-.197*shock+.127*lead
	var torso=Vector3(lean,twist,slant)
	if a.repose.coda<.0:
		torso+=a.repose.trunk
		a.pivot.position+=a.repose.hip
	a.body.position=Vector3(.072*chase-.065*settle-.043*sidestep,.043+.027*wind-.061*shock-.048*bowed,.0)
	a.rotate_bone("Coffin_Pivot",Basis.from_euler(Vector3(.18+.09*wind+.148*strike+.14*drift,.0,.13*breath+.12*a.slide.x)))
	for k in ["Spine","Spine1","Spine2"]:
		var fraction:float={"Spine":.33,"Spine1":.66,"Spine2":1.}[k]
		a.rotate_bone(k,Basis.from_euler(torso*fraction))
	# The eyes find the escape after the canopy has already moved.
	var head=Vector3(.194+.042*wind-.29*gaze-.31*lift+.165*drop-.159*fly-.126*brace-.18*strike+.126*away-.23*catch_up+.384*bowed-.251*storm+.26*arc(a.rite_age,.0,.127,.171,.299)-.156*shock+.165*stretch,
		-.101+.061*breath-.62*gaze+.44*watching+.035*reel-.27*lift-.435*turn-.23*steering-.275*brace+.089*strike-.29*catch_up+.328*shock-.3*lead+.67*heart+.29*arc(a.rite_age,.0,.16,.21,.452),
		.03*wind+.18*gaze-.149*shoulder+.146*settle-.112*brace-.149*shock)
	if a.repose.coda<.0:
		head+=a.repose.gaze
	a.rotate_bone("Neck",Basis.from_euler(torso.lerp(head,.49)))
	a.rotate_bone("Head",Basis.from_euler(head))
	_pole(a,t,recoil)
	_sleeve(a,t)
	_veil(a,t)
	if a.chest:
		a.chest.pose(a,self,t)
		a.jewels.pose(a,self)
		a.face.material_override.set_shader_parameter("eye_target",Vector2(-1.34*gaze-.66*lift+.72*heart-.838*steering+1.83*watching,.61*lift-.83*watching-.52*heart-.219*shock))
	a.blink=clampf(maxf(maxf(bowed,shock),a.repose.beat(.85,1.,1.05,1.21)+a.repose.beat(5.786,5.98,6.08,6.338))+.13*strain,.0,1.)
	if a.face:
		a.face.set_blend_shape_value(0,a.blink)
		a.face.material_override.set_shader_parameter("lids",a.blink)
	if a.red_thread:a.red_thread.hide()
	a.mount.cloud.set_instance_shader_parameter("escort",Vector4(a.prop.position.x*.66,a.prop.position.z*.66,.0,float(a.show_scale>.005)))

# The comb pins the crown to the head. The shoulder supports the
# next fold. The outer corners and tips catch the slipstream later.
# Sample the waves in rest space so pause, reverse and slow playback agree.
func _veil(a,t):
	if not a.index.has("VeilRow0_0"):return
	var hips=a.rig.get_bone_global_pose(a.index["Hips"]).affine_inverse()
	var anchors=[]
	for name_ in ["Head","Spine2","Spine1","Spine"]:
		var turn_:Basis=a.changes[name_]
		var delta:Vector3=a.place(name_)-a.body.position-turn_*a.rest[name_].origin
		anchors.append(Transform3D(turn_,delta))
	anchors.append(Transform3D.IDENTITY)
	var soft=(.38 if a.reduced else 1.)
	var slipwind=(.45 if combat else .073)+.27*fly+.29*casting+.24*lift+.14*weightless
	var bank=clampf(a.carry.x-.58*a.slide.x,-1.,1.)
	var beat=t*a.repose.rate(3.67)
	var roll_=t*a.repose.rate(2.37)
	for row in 4:
		var h:float=[.0,.337,.688,1.][row]
		var frame:Transform3D=anchors[row].interpolate_with(anchors[row+1],[.68,.74,.823,.93][row])
		var shift=soft*(.018*sin(roll_-1.5*h)+.092*bank+.068*turn-.044*chase+.03*casting)
		for slot in 5:
			var u=(slot-2.)*.5
			var key="VeilRow%d_%d"%[row,slot]
			var idx:int=a.index[key]
			var rest_pt:Vector3=a.rest[key].origin
			var wave=sin(beat-3.46*h+1.82*u)+.59*sin(t*a.repose.rate(4.84)-4.2*h+3.72*u)
			var flare=soft*(.022+.17*slipwind+.015*wave-.0068*abs(u))*h
			var rotate=Basis.from_euler(Vector3(.045*h+.142*slipwind*h+.028*wave*h,.11*shift-.053*h*wave,.21*h*shift))
			var at:Vector3=frame*rest_pt
			at.x+=shift*h+.028*flare*u
			at.y+=.94*flare*flare+.007*wave*h
			at.z-=.012+.037*sin(h*PI)+flare
			var goal:Transform3D=hips*Transform3D((frame.basis*rotate).orthonormalized(),at)
			a.rig.set_bone_pose_position(idx,goal.origin)
			a.rig.set_bone_pose_rotation(idx,goal.basis.orthonormalized().get_rotation_quaternion())

func _pole(a,t,recoil):
	# Pull the hand with the shaft. This is not a world-space prop transform
	# except during the brief independent flight and the existing real cast.
	var hand=Vector3(-.382+.017*breath,1.56+.019*wind,.317)
	hand+=Vector3(-.041,-.084,.036)*wake+Vector3(.015,-.164,.009)*old+Vector3(-.165,.131,.061)*reel
	hand=hand.lerp(Vector3(-.452,2.02,.251),lift)
	hand=hand.lerp(Vector3(-.62,1.794,.05),twirl)
	hand+=Vector3(-.043,-.15,.061)*drop+Vector3(-.075,.122,.047)*settle
	hand+=Vector3(.135*steering-.048*fly,.224*fly+.074*steering,.073*fly+.12*steering)
	hand=hand.lerp(Vector3(-.424,1.865,.384)+Vector3(-.095,.065,-.078)*drawn,brace)
	hand=hand.lerp(Vector3(-.47,1.745,.567),strike)
	hand=hand.lerp(Vector3(-.601,1.224,.118),.91*away)
	hand=hand.lerp(Vector3(-.505,1.704,.418),catch_up)
	hand+=Vector3(.014,.144,-.042)*rescue
	hand=hand.lerp(Vector3(-.281,2.11,.301),storm)
	hand=hand.lerp(Vector3(-.514,1.421,.442),bowed)
	hand=hand.lerp(Vector3(-.548,1.405,.133),shock)
	hand=hand.lerp(Vector3(-.608,1.645,.19),tension)
	hand=hand.lerp(Vector3(-.358,1.961,.293),lead)
	hand=hand.lerp(Vector3(-.383,1.435,.407),stretch)
	hand.z+=.021*recoil*(1.-strike)
	var axis=Vector3(-.267+.046*wind,1.,-.223+.061*breath)
	# On the steep battle camera her resting wrist used to point the
	# socket straight into the lens. Carry it a little further forward.
	# Apply this before the grip solve so the palm and shaft stay together.
	if combat:axis.z+=.295
	axis+=Vector3(-.28,.0,.262)*wake+Vector3(-.174,.0,.11)*reel
	axis+=Vector3(-.185,.0,.392)*lift+Vector3(-.53,.0,.196)*twirl+Vector3(-.134,.0,-.25)*drop
	axis+=Vector3(.62*steering,.0,.17*fly-.4*a.slide.y)
	axis=axis.lerp(Vector3(-.11,.923,.561),brace).lerp(Vector3(-.049,.993,.114),strike)
	axis=axis.lerp(Vector3(-.284,1.,.125),catch_up)
	axis=axis.lerp(Vector3(.047,1.,.075),storm).lerp(Vector3(-.295,1.,.398),bowed)
	axis=axis.lerp(Vector3(-.757,.91,-.09),shock)
	axis=axis.lerp(Vector3(-.73,1.,.21),tension).lerp(Vector3(-.13,1.,-.213),lead).lerp(Vector3(-.217,.83,.615),stretch)
	if a.repose.coda<.0:
		# Her other hand reaches out for the bridal chair. Only once it
		# is gone does the canopy come down to shelter her again.
		var farewell=a.repose.fold_back
		hand+=Vector3(-.089,.149,-.062)*a.repose.offer
		hand=hand.lerp(Vector3(-.452,1.536+.023*wind,.416),farewell)
		axis=axis.lerp(Vector3(-.51,.96,.138),a.repose.offer).lerp(Vector3(-.352,1.,.074),farewell)
	axis=axis.normalized()
	var reach_line=smoothstep(.045,.165,a.repose.tumble)*(1.-smoothstep(.215,.355,a.repose.tumble))
	hand=hand.lerp(Vector3(-.655,1.825,.32),reach_line)
	var brace_floor=smoothstep(.555,.846,a.repose.tumble)
	hand=hand.lerp(Vector3(-.514,1.566,.69),brace_floor)
	var forward=Vector3(.04,.041,1.).lerp(Vector3(-.51,.02,.839),loose)
	forward=forward.lerp(Vector3(-.522,-.043,.796),strike).slide(axis).normalized()
	var hold=a._wrist(false,forward,axis)
	var sinking=a._wrist(false,Vector3(-.657,-.45,.632),Vector3(.19,.83,.27))
	var open=a._wrist(false,Vector3(-.793,.236,.608),Vector3(.245,.813,-.18))
	hold=hold.slerp(sinking,.92*away).slerp(open,.61*catch_up)
	hold=hold.slerp(open,maxf(reach_line,brace_floor))
	a.reach(false,hand+a.body.position,Vector3(-.781,-.862,-.556).lerp(Vector3(-.88,-.61,.28),brace_floor),forward,axis,-.14,hold)
	var hand_frame:Basis=a.changes["RightHand"]
	aim=(hand_frame*Grip.SHAFT).normalized()
	grip_center=a.place("RightHand")+hand_frame*Grip.GRIP+aim*Grip.HUB
	var gap=hand_frame.z*(.149*slip)
	var outside=arc(throw_clock,.151,.622,1.614,2.094)*smoothstep(.3,1.,a.repose.amount)
	var high=arc(throw_clock,.23,.507,1.09,1.52)
	# A separate flight only after the brass ferrule is clear of the fingers.
	var tip=grip_center+gap+Vector3(.0,.015,.331)*outside
	tip=tip.lerp(a.body.position+Vector3(-1.036-.067*high,1.483+.269*high,.382+.042*wind),free)
	# Once the handle is clear, the parasol tips the lantern play towards
	# the viewer. Settle back onto the original shaft before the catch.
	var show=.47*arc(throw_clock,.338,.821,1.28,1.87) if not combat else .0
	var facing=aim.slerp(Vector3(.344-.384*high,.94,.172+.053*wind+show).normalized(),free)
	# At a hard reversal, yaw is taken up first by the pole, then the hip.
	a.prop.position=tip
	var spin_angle=t*a.repose.rate(.78)+.69*wake+TAU*(free*.35+twirl*.33)+.77*lift-.53*drop
	spin_angle+= .61*steering+1.22*brace+1.758*drawn+2.06*strike+.61*rescue+1.4*storm+.73*stretch
	a.canopy_spin=move_toward(a.canopy_spin,spin_angle,a.sample_step*14.) if a.sample_step<.19 else spin_angle
	a.prop.basis=Basis(Quaternion(Vector3.UP,facing))*Basis(Vector3.UP,a.canopy_spin+TAU*smoothstep(.02,1.16,a.rite_age))
	var folds=.045+.28*maxf(wake,.0)+.104*free*(1.-high)+.223*drop+.132*drift+.22*brace+.507*drawn
	folds+=.081*shock+.21*tension+.29*roll
	a.canopy.set_blend_shape_value(0,clampf(folds*(1.-strike),.0,.86))
	a.prop.visible=a.show_scale>.005
	a.prop.scale=Vector3.ONE*2.39
	a.grasp._held(a,flight,drawn,loose,free,throw_clock)

func _sleeve(a,t):
	var trail=clampf(.845*chase+.8*drift+.63*casting+.62*shoulder,.0,1.)
	var extend=clampf(.65*turn+.69*brace+heart+.7*away,.0,1.)
	# Counterbalance the throw with the free arm. Carry the last part
	# of the draw across release instead of retracting it for six frames.
	extend=maxf(extend,.687*arc(flight,-.197,-.128,.038,.41))
	var fold=clampf(.84*settle+.35*watching+.89*shock+bowed+.84*stretch,.0,1.)
	var l=Vector3(.289+.043*wind,1.253+.044*breath,.307)
	if combat:
		var flying=(1.-maxf(storm,bowed))*(1.-shock)*(1.-.87*strike)
		l+=Vector3(.129+.018*wind,.075,-.092)*flying
	l=l.lerp(Vector3(.55,1.28,.133),trail)
	l=l.lerp(Vector3(.622,1.472,.213),extend)
	var summon=arc(a.rite_age,.017,.119,.152,.347)
	l=l.lerp(Vector3(.168,1.278,.356),summon)
	l=l.lerp(Vector3(.628,1.685,.353),heart)
	l+=Vector3(.055,-.118,.055)*reel+Vector3(-.043,.175,.077)*rescue
	l=l.lerp(Vector3(.594,1.362,.147),tension)
	l=l.lerp(Vector3(.18,1.483,.309),fold)
	var rest=a._wrist(true,Vector3(-.558,-.187,.751),Vector3(.22,.88,.27))
	var pulled=a._wrist(true,Vector3(.829,-.223,.444),Vector3(.18,.59,-.63))
	var held=a._wrist(true,Vector3(.82,.13,.32),Vector3(-.19,.83,.46))
	var inwards=a._wrist(true,Vector3(-.796,.323,.348),Vector3(.17,.894,.24))
	var frame=rest.slerp(pulled,trail).slerp(held,extend).slerp(inwards,fold)
	if a.repose.coda<.0:
		var open_hand=a.repose.hand(a,l,frame)
		l=open_hand[0]+Vector3(.012,.0,.076)*a.repose.fold_back
		frame=open_hand[1]
		extend=a.repose.offer
		fold=a.repose.fold_back
	elif a.repose.coda>.0:
		# Curl the beckoning hand back toward the procession.
		var invite=smoothstep(1.418,2.05,t)*(1.-smoothstep(2.55,3.45,t))
		l=l.lerp(Vector3(.306,1.516,.412),invite)
		frame=frame.slerp(inwards,invite)
		fold=invite
	var brace_floor=smoothstep(.56,.816,a.repose.tumble)
	l=l.lerp(Vector3(.274,1.932,.215),brace_floor)
	frame=frame.slerp(pulled,brace_floor)
	a.reach(true,l+a.body.position,Vector3(1.,-.414,-.468),Vector3.ZERO,Vector3.ZERO,.118,frame)
	var g=a.grasp
	for f in 5:
		var lag:float=[.024,.0,.028,.061,.087][f]
		var echo=a.repose.beat(3.24,3.9,4.27,4.98,lag)+a.repose.beat(5.0,5.29,5.66,6.19,lag)
		var palm=maxf(.67*echo,maxf(.61*extend,arc(flight,-.15+lag,.18+lag,.38+lag,.89+lag)))
		var grip=maxf(.29*drawn,.76*maxf(shock,.9*bowed))
		grip=maxf(grip,a.repose.beat(1.69,2.11,2.59,3.21,lag)*.369)
		for k in 3:
			var i=f*3+k
			var curve=g.soft[i].slerp(g.offered[i],palm).slerp(g.drawn[i],grip).slerp(g.shade[i],.31*fold)
			a.rotate_bone(g.free_names[i],a.changes["LeftHand"]*curve,true)
