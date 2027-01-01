extends RefCounted
## Small, interruptible performances for the portrait and the motion viewer.
## No gameplay clock, RNG or attack frames depend on any of these curves.
const R=preload("res://rift/game/roster.gd")
const Duel=preload("res://rift/game/duel.gd")
const DURATIONS=[16.,8.,10.,10.,10.,10.]
var t:=.0
var loop_period:=.0
var amount:=.0
var trunk:=Vector3.ZERO
var gaze:=Vector3.ZERO
var hip:=Vector3.ZERO
var ride:=Vector3.ZERO
var accent:=.0
var echo:=.0
var open:=.0
var lift:=.0
var comb:=.0
var brush:=.0
var tuck:=.0
var hush:=.0
var reveal:=.0
var drift:=.0
var listen:=.0
var turn:=.0
var plume:MeshInstance3D
# Only the post-duel portrait sets these. Zero preserves all combat poses.
var coda:=.0
var final_time:=.0
var tumble:=.0
var balance_sway:=.0

# The trailing side of the costume draws a second, slower arc as she
# turns. Every term vanishes exactly at the instant the parasol detaches.
var follow:=.0
var invite:=.0
var search:=.0
var travel:=.0
var floating:=.0
# The unseen escort is always on the bride's left. Keep the elbow outside
# her veil, so both the profile and the rear camera read the same phrase.
var spread:=.0
var trail:=.0
var offer:=.0
var absence:=.0
var fold_back:=.0
var courtesy:=.0
var passage:=.0
var sweep:=.0
var stillness:=.0
var tilt:=Vector3.ZERO
var counter:=Vector3.ZERO

func follow_parasol(flight:float,coil:float,arc:float,recover:float,hurt:float,blast:float,salute:float,slide:Vector2,carry:Vector2,rite:float):
	# Reach into the empty space before the sedan passes. The nod and
	# shallow bow settle on the existing sweep (47 ticks after input).
	var contact=Duel.CONTACT[R.BRIDE]*Duel.STEP
	courtesy=smoothstep(.39,contact,rite)*(1.-smoothstep(.92,1.51,rite))
	passage=smoothstep(.0,.456,rite)*(1.-smoothstep(.715,1.277,rite))

	var free=(1.-amount)*(1.-salute)*(1.-hurt)*(1.-blast)
	var moving=free*(1.-arc)*(1.-coil)
	follow=smoothstep(.17,.81,flight)*(1.-smoothstep(1.03,1.94,flight))*moving
	invite=smoothstep(.93,1.81,flight)*(1.-smoothstep(1.96,2.66,flight))*moving
	search=smoothstep(.087,.55,flight)*(1.-smoothstep(1.57,2.36,flight))*moving
	travel=(slide.x+.31*(slide.x-carry.x))*moving
	sweep=clampf(absf(slide.x)*.81+absf(slide.x-carry.x)*.76+.39*absf(slide.y),.0,1.)*moving

	floating=(1.-recover)*(1.-arc)*free
	var draw=free*coil*(1.-arc)
	var swoop=follow-.72*invite
	tilt=Vector3(.098*draw+.136*search-.163*invite,-.195*draw-.447*search+.143*invite+.29*travel,.128*draw-.116*swoop-.086*travel)
	counter=Vector3(.055*follow-.047*invite-.025*draw,.162*draw-.244*follow+.141*invite+.127*travel,-.071*draw-.103*swoop-.073*travel)
	counter+=Vector3(.224*courtesy-.073*passage,.32*passage-.18*courtesy,-.079*passage)
	tilt+=Vector3(.315*courtesy,.44*passage-.27*courtesy,-.105*passage)
	counter+=Vector3(.012*sweep,-.154*travel-.25*search,.067*travel)
	tilt+=Vector3(-.06*search,-.308*search+.183*travel,.084*search)

func beat(a:float,b:float,c:float,d:float,delay:=.0)->float:
	return amount*smoothstep(a,b,t-delay)*(1.-smoothstep(c,d,t-delay))

func rate(rad:float)->float:
	if loop_period<=0.:return rad
	return maxf(1.,roundf(rad*loop_period/TAU))*TAU/loop_period

func lower_lids(clock:float,coil:float,arc:float,hurt:float)->float:
	var wait=fposmod(clock,7.87)
	var flick=smoothstep(.0,.084,wait)*(1.-smoothstep(.122,.237,wait))
	var answer=smoothstep(4.43,4.51,wait)*(1.-smoothstep(4.55,4.71,wait))
	var live=maxf(maxf(flick,answer)*(1.-coil)*(1.-arc),maxf(.34*coil,.81*hurt))
	# She lets her eyes fall as the cuff rises, opening them before
	# the turn. A slower lowering after the offering interrupts the stare.
	var idle=beat(.52,.609,.643,.793)+.32*beat(1.47,1.94,2.31,2.66)
	idle+=beat(2.67,3.08,3.29,3.65)+beat(5.85,5.932,5.966,6.18)
	idle+=beat(8.32,8.407,8.448,8.62)+beat(11.67,12.05,12.27,12.96)
	idle+=.47*beat(13.36,13.72,13.92,14.59)
	return clampf(idle+live*(1.-amount),.0,1.)

func sample(id:int,age:float,strength:float,loop=false):
	loop_period=DURATIONS[id] if loop else .0
	t=age if coda<.0 and id==R.BRIDE else fposmod(age,DURATIONS[id])
	amount=clampf(strength,.0,1.)
	if plume:plume.visible=false
	match id:
		R.SWORD:_wanderer()
		R.BRIDE:_bride()
		R.SEAL:
			accent=beat(.64,1.73,2.09,3.28)+beat(5.58,6.83,7.28,8.4)
			echo=beat(1.76,1.96,2.04,2.48)+beat(6.96,7.15,7.25,7.86)
			trunk=Vector3(-.074,-.23,.055)*accent+Vector3(.096,.19,-.074)*echo
			gaze=Vector3(.26,-.38,.13)*beat(.3,1.17,2.26,3.49)+Vector3(.14,.47,-.1)*beat(5.16,6.,7.62,8.45)
		R.BEAST:
			accent=beat(.55,1.63,3.26,4.48)+beat(6.97,7.92,8.19,9.22)
			echo=beat(1.58,1.93,2.03,2.42)+.76*beat(2.42,2.7,2.81,3.26)+beat(7.73,7.99,8.08,8.51)
			trunk=Vector3(-.05,.25,-.11)*accent+Vector3(.066,.02,.04)*echo
			gaze=Vector3(-.11,.72,-.125)*accent+Vector3(.21,.12,.17)*echo
		R.FORGE:
			accent=beat(.93,1.94,2.8,3.72)
			echo=beat(4.83,5.78,6.88,7.92)
			trunk=Vector3(-.083,.26,-.063)*accent+Vector3(-.052,-.23,.099)*echo
			gaze=Vector3(.11,.63,-.12)*beat(.36,1.27,2.48,3.12)+Vector3(.09,-.58,.12)*beat(4.39,5.19,7.01,8.49)
		R.QIN:
			accent=beat(.73,1.72,2.02,3.96)+beat(5.29,6.36,6.6,8.14)
			echo=beat(1.7,1.96,2.08,2.7)+beat(6.23,6.59,6.76,7.5)
			trunk=Vector3(.048,-.23,-.077)*accent+Vector3(-.107,.12,.072)*echo
			gaze=Vector3(.24,-.28,.08)*beat(.43,1.47,2.03,2.87)+Vector3(-.22,.39,-.19)*beat(5.7,6.97,7.9,9.61)

# Let the wrist turn partly with a descending forearm. Preserve the
# independently authored roll of the wrist and distribute a soft limit
# over the whole path, so a lowered hand cannot fold towards the elbow.
func flex(frame:Basis,axis:Vector3,forearm:Vector3,continuous=false,loaded=false)->Basis:
	# The bride also needs the limit outside the portrait. Give the
	# loaded hand room to steer the shaft until a deep wind-up.
	var angle:=axis.angle_to(forearm)
	var threshold=.70 if continuous and loaded else .55
	var arc=.265 if continuous and loaded else .32
	if angle<threshold:return frame
	var bound=threshold+arc*(1.-exp(-(angle-threshold)/arc))
	var q:=Quaternion.IDENTITY.slerp(Quaternion(axis,forearm),(1.-bound/angle)*(1. if continuous else amount))
	return Basis(q)*frame

func _wanderer():
	# His weight rocks onto the rear heel. His face can turn towards the
	# audience without straightening his neck or undoing the hunch.
	var ease=beat(.18,1.53,3.18,5.17)
	open=beat(.69,1.48,4.32,5.26)
	lift=beat(1.18,2.17,3.65,4.67)
	comb=beat(2.16,3.47,4.04,4.73)
	brush=beat(3.42,3.98,4.13,4.59)
	accent=beat(1.96,2.39,3.35,3.81)
	echo=beat(3.67,4.04,4.13,4.49)
	var weight=beat(5.25,6.55,7.2,8.68)
	var see=beat(7.43,8.58,9.01,9.8)
	var land=beat(8.47,9.78,10.33,11.12)
	var tip=beat(10.04,10.55,10.73,11.11)
	var puff=beat(10.72,10.97,11.17,12.09)
	var after=beat(10.94,11.86,12.32,13.72)
	var chuckle=beat(12.39,12.67,12.81,13.19)+.58*beat(13.09,13.28,13.37,13.78)
	hip=Vector3(-.017,-.006,-.012)*ease+Vector3(.027,-.034,.059)*weight
	hip+=Vector3(-.018,-.019,.016)*tip+Vector3(.012,-.007,-.022)*puff
	hip.y-=.012*chuckle
	ride=Vector3(.035,0.,-.044)*ease+Vector3(.067,.086,.043)*weight
	ride+=Vector3(-.058,.0,-.043)*beat(10.85,11.35,11.62,12.91)
	trunk=Vector3(-.103,-.27,.138)*ease+Vector3(.069,.17,-.069)*comb
	trunk+=Vector3(-.052,-.22,.04)*brush+Vector3(.132,.19,-.125)*weight
	trunk+=Vector3(-.10,-.096,.083)*see+Vector3(.079,-.12,.04)*tip
	trunk+=Vector3(-.16,-.27,.082)*puff+Vector3(-.052,-.08,.1)*after+Vector3(.056,0.,-.019)*chuckle
	gaze=Vector3(-.17,-.39,.18)*beat(.08,1.13,2.52,4.03)
	gaze+=Vector3(.105,.22,-.15)*beat(2.59,3.45,3.67,4.68)
	gaze+=Vector3(-.094,-.38,-.15)*beat(3.61,4.08,4.51,5.52)
	gaze+=Vector3(.16,.29,-.2)*beat(5.36,6.28,6.91,7.93)
	gaze+=Vector3(-.39,-.64,.21)*see+Vector3(.19,-.26,.14)*land
	gaze+=Vector3(.13,.11,-.31)*tip+Vector3(-.5,-.1,.1)*puff
	gaze+=Vector3(-.21,.49,-.22)*after+Vector3(.076,-.12,.03)*chuckle

# Mesh-space landmarks advected by the same weights as the painted beard.
# This keeps the fingers in contact through the head turn.
func landmark(a,pt:Vector3,mix_:Vector3)->Vector3:
	var result:=Vector3.ZERO
	for i in 3:
		var key:String=["bone_3","bone_4","bone_5"][i]
		result+=(a.place(key)+a.changes[key]*(pt-a.rest[key].origin))*mix_[i]
	return result

func beard(a)->Vector3:
	var chin=landmark(a,Vector3(.00755,1.59055,.13682),Vector3(.291,.271,.438))
	var end=landmark(a,Vector3(.00636,1.4992,.13776),Vector3(.726,.212,.062))
	return chin.lerp(end,comb)

func stroke(a,base:Vector3,target:Vector3,frame:Basis,low:Basis):
	var side=base+Vector3(-.482,-.058,.025)
	var rising=base+Vector3(-.352,.143,.31)
	var hook=beat(1.,1.71,4.12,4.97)
	var point=beard(a)+Vector3(-.109,-.066,.048)
	var wrist=a._wrist(false,Vector3(.98,.202-.28*comb,-.08),Vector3(-.08,.12-.21*comb,.94))
	var sweep=a._wrist(false,Vector3(.24,.51,.74),Vector3(-.55,.59,.21))
	var flick=a._wrist(false,Vector3(-.58,.16,.67),Vector3(-.37,.87,.08))
	var u=beat(1.51,2.16,4.,4.46)
	target=target.lerp(side,open).lerp(rising,hook).lerp(point,lift)
	target=target.lerp(base+Vector3(-.266,.236,.409),brush)
	# Settle on each turn before changing the plane of rotation. Avoid
	# a change of hemisphere when the hand sweeps past a half-turn.
	var down=beat(.73,1.21,4.84,5.24)
	var outward=beat(1.20,1.6,4.49,4.84)
	var intermediate=sweep.slerp(wrist,u).slerp(flick,brush)
	frame=frame.slerp(low,down).slerp(intermediate,outward)
	return [target,frame]

func _bride():
	# Open the sleeve like a curtain, fold it under the veil, then turn
	# the vacant side towards the audience. Only the last gesture lingers.
	spread=beat(.08,.97,1.16,1.98)
	listen=beat(.21,1.08,2.44,4.21)
	tuck=beat(1.06,2.04,4.78,6.12)
	hush=beat(2.08,3.18,4.28,5.65)
	reveal=beat(3.42,4.34,5.04,6.43)
	turn=beat(3.75,5.39,5.85,7.72)
	trail=beat(4.62,5.94,6.31,7.98)
	# The parasol moves first. A hand reaches to be steadied, waits
	# without an answer, and draws itself back to the embroidered lapel.
	absence=beat(7.62,8.68,11.80,13.48)
	drift=beat(8.51,9.97,11.94,13.57)
	offer=beat(8.82,10.16,11.83,13.31)
	stillness=beat(9.87,10.32,11.69,12.42)
	fold_back=beat(11.94,12.93,13.49,15.28)
	accent=beat(1.62,2.04,2.23,2.79)
	echo=beat(10.11,10.53,11.09,11.75)
	var release=beat(5.14,5.93,6.27,7.63)
	trunk=Vector3(-.045,.252,-.103)*spread+Vector3(.03,-.315,.091)*tuck
	trunk+=Vector3(-.09,.27,-.155)*hush+Vector3(.088,.46,.125)*turn
	trunk+=Vector3(-.049,.17,-.125)*drift+Vector3(.18,-.36,.101)*fold_back
	gaze=Vector3(.077,-.52,.14)*listen+Vector3(.167,-.26,-.094)*hush
	gaze+=Vector3(-.22,.67,-.17)*reveal+Vector3(.13,.15,.11)*release
	gaze+=Vector3(.079,.596,-.155)*beat(8.42,9.36,11.21,12.16)
	gaze+=Vector3(-.136,.055,.079)*echo+Vector3(.214,-.475,.145)*fold_back
	hip=Vector3(-.045,.012,.016)*spread+Vector3(.034,.029,.019)*tuck
	hip+=Vector3(-.058,.021,.012)*turn+Vector3(-.042,-.021,-.029)*drift
	ride=Vector3(-.04,-.19,.065)*listen+Vector3(.067,.23,-.087)*turn+Vector3(-.052,.084,.065)*drift

func hand(a,tip:Vector3,wrist:Basis):
	var gather=Vector3(.141,1.355,.238)
	var pose=a._wrist(true,Vector3(-.94,-.16,-.009),Vector3(.05,.96,.32))
	var fold=beat(1.23,2.03,4.79,5.93)
	var veil=beat(2.26,3.35,4.28,5.42)
	var lower=beat(6.03,6.92,7.21,8.34)
	var droop=beat(11.56,12.19,12.43,13.34)
	var phase=t*TAU/DURATIONS[R.BRIDE]
	gather+=Vector3(.021*sin(3.*phase),.019*cos(5.*phase),.009*cos(6.*phase))
	var path=tip.lerp(gather,amount)
	# Stay short of full extension so the elbow can lead the turn back.
	path=path.lerp(Vector3(.496,1.386,.217),spread)
	path=path.lerp(Vector3(.133,1.533,.252),fold).lerp(Vector3(.076,1.734,.241),veil)
	# Lift the fingertips off the embroidered edge before the elbow rises.
	path.z+=.0035*beat(2.09,2.28,2.39,2.55)
	path+=Vector3(.045,-.027,.017)*reveal
	path=path.lerp(Vector3(.50,1.746,.234),trail).lerp(Vector3(.462,1.176,.252),lower)
	# Lead with the heel of the palm. Directly interpolating from the
	# collar to the offered hand sends her fingertips through the lining.
	var guide=beat(8.43,9.34,9.55,10.24)
	path=path.lerp(Vector3(.557,1.535,.379),offer)
	path+=Vector3(-.012,.074,.099)*guide
	path+=Vector3(.008,.018,.016)*echo+Vector3(.034,-.156,.038)*droop
	path=path.lerp(Vector3(.172,1.488,.215),fold_back*(1.-.5*droop))
	var collar=a._wrist(true,Vector3(-.84,.29,-.51),Vector3(.21,.63,-.47))
	var conceal=a._wrist(true,Vector3(-.905,.288,-.289),Vector3(.34,.828,-.238))
	var release=a._wrist(true,Vector3(-.83,-.22,.277),Vector3(.16,.90,-.24))
	var palm=a._wrist(true,Vector3(.87,-.366,.28),Vector3(.23,.55,-.804))
	var fall=a._wrist(true,Vector3(.34,-.5,.63),Vector3(.61,.54,-.18))
	var lifted=a._wrist(true,Vector3(.81,.51,.29),Vector3(.46,-.44,-.75))
	var arc=beat(.08,.94,1.01,1.97)
	var across=beat(1.37,2.07,4.78,6.12)
	wrist=wrist.slerp(pose,amount).slerp(fall,arc).slerp(collar,across).slerp(conceal,hush)
	var away=a._wrist(true,Vector3(-.764,.066,-.34),Vector3(.13,.696,-.635))
	wrist=wrist.slerp(away,.62*reveal)
	wrist=wrist.slerp(lifted,trail).slerp(fall,lower)
	var through=a._wrist(true,Vector3(.12,.13,.95),Vector3(.04,.99,-.15))
	# The returning hand also passes through the forward plane.
	# Otherwise the shortest arc to the drooping wrist changes sides.
	var withdraw=beat(11.76,12.30,12.64,13.24)
	wrist=wrist.slerp(palm,offer).slerp(through,guide+withdraw)
	wrist=wrist.slerp(fall,droop).slerp(release,.78*fold_back)
	# The pull arrives through the thread, at the ring finger, before
	# the wrist yields. Keep the palm supported while the hand waits.
	var pull=beat(10.57,10.97,11.14,11.81)
	var yield_pose=a._wrist(true,Vector3(.87,-.54,.148),Vector3(.24,.28,-.85))
	wrist=wrist.slerp(yield_pose,.63*pull)
	path+=Vector3(.013,-.014,.009)*pull
	# The sleeve stops first. Continue a little past its line, then ease
	# the wrist back as the weight comes off the fingers.
	var settle=beat(5.61,6.05,6.16,6.72)-.39*beat(6.57,6.96,7.05,7.62)
	wrist*=Basis(Vector3.UP,-.117*settle)
	wrist*=Basis(Vector3.RIGHT,.106*beat(11.74,12.36,12.52,13.11))
	return [path,wrist]

func petal(a):
	if t<7.01 or t>13.41 or amount<=.001 or a.reduced:return
	if not plume:
		plume=MeshInstance3D.new()
		plume.mesh=_flower()
		plume.layers=256
		plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		a.pivot.add_child(plume)
	plume.visible=true
	var nose=landmark(a,Vector3(.00947,1.73668,.15087),Vector3(.001,.012,.987))
	var u=smoothstep(7.01,9.31,t)
	var v=clampf((t-10.86)/2.55,0.,1.)
	var lift_off=1.-pow(1.-v,3.25)
	var at=nose+Vector3(.0,.01,.009)
	at+=Vector3(-.691+.24*sin(8.7*u),.924+.08*sin(5.12*u),.198-.177*u)*(1.-u)
	at+=Vector3(.463+v*.581,.631-.392*v+.112*sin(v*10.),.497+.39*v)*lift_off
	plume.position=at
	plume.rotation=Vector3(-.74+3.68*(1.-u)+14.2*v,.28+4.33*(1.-u)-6.*v,.35+sin(t*7.6)*.32+10.6*v)
	plume.scale=Vector3.ONE*amount*beat(7.01,7.25,12.81,13.4)

func _flower()->ArrayMesh:
	# A concave, two-lobed plum petal, small enough to sit on his nose.
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center:=Vector3(0.,-.003,-.007)
	for i in 28:
		for j in [i,i+1,-1]:
			var u=TAU*j/28.
			var size=.024*(1.-.23*pow(maxf(.0,cos(u)),42.))
			var point:=Vector3(sin(u)*size*(.68+.21*cos(u)),cos(u)*size,.003*sin(u))
			s.set_color(Color("991126") if j<0 else Color("f85148").lerp(Color("ffb39d"),.52*maxf(.0,cos(u))))
			s.add_vertex(center if j<0 else point)
	s.generate_normals()
	s.index()
	var mat:=StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.67
	s.set_material(mat)
	return s.commit()
