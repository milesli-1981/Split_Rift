extends RefCounted
## Grip fitted to the red handle of this model in the right wrist frame.
## All lengths below are in metres. Store the solved directions once per rig.
const SHAFT=Vector3(.036191,.995418,-.088509)
const GRIP=Vector3(-.105761,0.,.050167)
const HUB=.047
const R=preload("res://rift/game/roster.gd")
const STUDIO_CATCH=2.27
const RETURN=R.FIRST_RECALL
const CATCH=R.FIRST_RECALL+R.RECALL_SPAN
const LINGER=.5+R.PARASOL_SECONDS[1]-STUDIO_CATCH

# Stretch only the hovering interval. The handoff and the actual finger
# closure are played at the authored speed, even when scrubbing backwards.
static func rehearsal(t:float)->float:
	const ENTER=.941
	const EXIT=1.263
	if t<=ENTER:return t
	if t>=EXIT+LINGER:return t-LINGER
	var u=(t-ENTER)/(EXIT-ENTER+LINGER)
	return ENTER+(EXIT-ENTER)*(.436*(1.-pow(1.-u,10.))+.128*u+.436*pow(u,10.))
const NAMES=["Thumb","Index","Middle","Ring","Pinky"]
const CONTACTS=[
	[Vector3(-0.056004,0.039973,0.050394),Vector3(-0.074836,0.039122,0.070098),Vector3(-0.093326,0.032932,0.076601)],
	[Vector3(-0.130991,0.032997,0.017484),Vector3(-0.140065,0.028063,0.043173),Vector3(-0.127038,0.022366,0.066045)],
	[Vector3(-0.136424,0.010007,0.021298),Vector3(-0.140229,0.007956,0.049992),Vector3(-0.122264,0.004188,0.072424)],
	[Vector3(-0.133802,-0.010999,0.027382),Vector3(-0.137738,-0.011,0.053896),Vector3(-0.12518,-0.012928,0.074818)],
	[Vector3(-0.123908,-0.032177,0.023534),Vector3(-0.137923,-0.027544,0.043257),Vector3(-0.130133,-0.026186,0.066785)]
]

# Only open as far as needed for the brass rims to pass. The thumb faces
# the pads even at the widest point. Spread here is measured off the XZ
# plane, so it stays well-defined when the distal bone is near vertical.
const PASS=[
	[75,68,47,44,35,18],
	[10,46,75,-3,-3,-3],
	[14,60,84,0,-1,-1],
	[19,64,88,1,1,1],
	[9,51,81,1,4,4]]
# Absolute flexion of the three phalanges in the palm plane, followed by
# sideways spread. X follows the hand, Y the thumb, Z the palm surface.
# Keeping the distal angles local prevents a second bend when the wrist turns.
const EASE=[
	[32,41,33,26,2,-12],
	[8,25,39,-7,-7,-6],
	[14,37,50,-2,-2,-3],
	[19,45,62,3,4,4],
	[20,48,68,8,9,10]]
const LACE=[
	[39,46,30,18,-1,-13],
	[27,81,123,5,2,-1],
	[17,49,70,-3,-2,-2],
	[22,57,79,2,3,3],
	[23,57,76,7,8,10]]
const SHADE=[
	[30,40,37,22,3,-11],
	[1,9,18,-9,-9,-8],
	[4,15,26,-3,-4,-4],
	[8,22,33,2,2,3],
	[11,29,41,7,8,9]]
const PALM=[
	[27,39,32,27,12,-6],
	[4,13,22,-5,-6,-6],
	[8,24,32,-1,-2,-2],
	[14,30,44,3,4,4],
	[16,34,51,7,8,8]]
const GATHER=[
	[44,58,46,22,-7,-23],
	[19,49,69,-6,-6,-5],
	[24,63,88,-2,-2,-2],
	[33,79,108,3,4,4],
	[36,83,113,8,9,8]]
# Her thumb is opposed, ready to receive a cylindrical handle. Keep the
# other fingertips in an arc rather than fanning them apart between throws.
const RECEIVE=[
	[39,48,34,34,26,13],
	[13,43,60,-6,-5,-4],
	[18,50,67,-2,-2,-1],
	[21,57,76,3,4,3],
	[22,61,81,8,9,9]]
var closed:Array[Basis]=[]
var part:Array[Basis]=[]
var soft:Array[Basis]=[]
var pluck:Array[Basis]=[]
var shade:Array[Basis]=[]
var offered:Array[Basis]=[]
var drawn:Array[Basis]=[]
var receive:Array[Basis]=[]
var empty:Array[Basis]=[]
var names:Array[String]=[]
var free_names:Array[String]=[]

func _fit(bone:Vector3,angles:Array,k:int,sign_x:float=1.)->Basis:
	var flex=deg_to_rad(angles[k])
	var spread=deg_to_rad(angles[k+3])
	var dst=Vector3(sign_x*cos(flex)*cos(spread),cos(flex)*sin(spread),sin(flex))
	return Basis(Quaternion(bone.normalized(),dst))

func _init(rest):
	for f in NAMES.size():
		var chain="RightHand"+NAMES[f]
		var at:Vector3=rest[chain+"1"].origin-rest["RightHand"].origin
		for k in 3:
			var key=chain+str(k+1)
			var bone:Vector3=rest[chain+str(k+2)].origin-rest[key].origin
			var aim:Vector3=at.direction_to(CONTACTS[f][k])
			# Clearance at the pads of the new curved skin, in radians.
			var pad=Basis(Vector3.UP,[.016,.009,0.,-.020,-.021][f])
			closed.append(pad*Basis(Quaternion(bone.normalized(),aim)))
			var bend=deg_to_rad(PASS[f][k])
			var side=deg_to_rad(PASS[f][k+3])
			var tangent=Vector3(-cos(bend)*cos(side),sin(side),sin(bend)*cos(side))
			part.append(Basis(Quaternion(bone.normalized(),tangent)))
			receive.append(_fit(bone,RECEIVE[f],k,-1.))
			empty.append(_fit(bone,EASE[f],k,-1.))
			names.append(key)
			var left="LeftHand"+NAMES[f]
			var first=left+str(k+1)
			var x:Vector3=rest[left+str(k+2)].origin-rest[first].origin
			for pair in [[EASE,soft],[LACE,pluck],[SHADE,shade],[PALM,offered],[GATHER,drawn]]:
				pair[1].append(_fit(x,pair[0][f],k))
			free_names.append(first)
			at+=aim*bone.length()

func _held(a,h:float,coil:float,loose=.0,drift=.0,phase=.0):
	var frame:Basis=a.changes["RightHand"]
	var idle=a.repose
	# The middle and ring fingers bear the weight. Ease the index, then
	# settle it before adjusting the little finger on the next weight shift.
	var lift=idle.beat(.15,.76,.93,1.58)+idle.beat(3.66,4.33,4.61,5.47)
	var ease=idle.beat(1.66,2.30,2.65,3.49)+idle.beat(5.33,6.15,6.45,7.18)
	var travel=.41*a.tow.shoulder+.22*a.tow.turn
	lift=maxf(lift,travel+.45*coil*(1.-smoothstep(.33,.87,coil)))
	ease=maxf(ease,.43*a.tow.settle)
	var cup=smoothstep(.61,1.46,h)
	var door=1.-smoothstep(-.31,-.18,h)+smoothstep(2.53,2.93,h)
	for f in 5:
		var lag:float=[-.022,.0,.022,.036,.048][f]
		var u=h-lag
		var free=smoothstep(.126,.49,u)*(1.-smoothstep(1.76,2.119,u))
		# With no extra wind-up the opening belongs to the departure.
		# The thumb starts on key-up. Each finger uncurls as the shaft leaves.
		var spread=smoothstep(.022-R.RELEASE[R.BRIDE],.171,u)*(1.-smoothstep(2.311-.02*f,2.517-.027*f,u))
		if loose>.0:
			# A live interruption recalls the canopy before the fingers close.
			var window=smoothstep(-.226+lag,.011,phase)*(1.-smoothstep(2.315,2.604+lag,phase))
			spread=maxf(spread,window*loose)
			free=maxf(free,drift)
			cup=smoothstep(.62,1.5,phase)
		var tension=door*([.42,1.,.13,.0,.0][f]*lift+[.0,.0,.0,.24,1.][f]*ease)
		if spread<=.00001:
			for k in 3:
				var i=f*3+k
				# Allow very small changes at the finger pads; don't move the handle.
				var q=closed[i]
				if tension>.00001:
					var give:float=[.052,.106,.14][k]*tension
					if f==0:give=-[.022,.05,.085][k]*tension
					var shift:float=[.05,.06,.03,-.022,-.039][f]*tension
					q=Basis(Vector3.BACK,-shift)*Basis(Vector3.UP,-give)*q
				a.rotate_bone(names[i],frame*q,true)
			continue
		for k in 3:
			var i=f*3+k
			var q=closed[i].slerp(part[i],spread)
			if free>0.:q=q.slerp(empty[i].slerp(receive[i],cup),free)
			a.rotate_bone(names[i],frame*q,true)

func pose(a,hit:float,coil:float,arc:float,recover:float,blast:float,hurt:float,shot:float):
	_held(a,hit,coil)
	var idle=a.repose
	var frame:Basis=a.changes["LeftHand"]
	for f in 5:
		var lag:float=[.018,.0,.026,.052,.079][f]
		var u=hit-lag
		var unfold=smoothstep(-.06,.202,u)*(1.-smoothstep(.32,.88,u))
		var fan=maxf(unfold,maxf(idle.follow,idle.passage))
		fan=maxf(fan,.58*blast*(1.-idle.courtesy))
		# A charged cast releases a loose pinch. Save the full pinch
		# for the lapel and the bow; the index must not whip straight.
		var close=maxf(.81*idle.courtesy,maxf(.71*a.salute_wrist,.51*coil*(1.-unfold)))
		var draw=smoothstep(1.25,1.92,u)*(1.-smoothstep(2.08,2.64,u))
		var recoil:float=[.36,.24,.48,.62,.55][f]*hurt
		var curl=clampf(.37*idle.sweep+.41*draw+.22*recover+recoil,.0,.79)
		fan=maxf(fan,[.08,.31,.23,.09,.02][f]*shot*(1.-close))
		var mask=idle.beat(2.24,3.16,4.05,5.32,lag)
		var turn=idle.beat(4.75,5.96,6.39,7.67,lag*1.5)
		var rise=idle.beat(.15,.96,1.12,1.97,lag)
		var open=idle.beat(9.12,10.17,11.59,12.56,lag*1.68)
		# A tug on the ring finger. Its neighbours respond more weakly and
		# later. The index leaves the invitation hanging for a moment.
		var tug=idle.beat(10.39,10.82,10.97,11.61,[.08,.16,.061,.0,.047][f])
		tug*=[.12,.095,.23,.376,.30][f]
		var fold=idle.beat(11.66,12.27,12.52,13.48,[.04,.19,.108,.036,.0][f])
		var sweep=idle.beat(6.42,6.97,7.5,8.29,-lag)
		var pinch=idle.beat(1.57,2.06,2.24,2.95,lag)+.42*idle.beat(12.63,13.18,13.78,14.86,lag)
		var float_down=idle.beat(5.87,6.47,6.60,7.13,lag*1.6)
		var let_go=idle.beat(13.45,14.03,14.24,15.83,lag)
		for k in 3:
			var i=f*3+k
			var q=soft[i].slerp(drawn[i],curl)
			q=q.slerp(offered[i],maxf(fan,.66*arc))
			q=q.slerp(pluck[i],clampf(close+.28*idle.invite,.0,.96))
			if idle.amount>0.:
				var rest=soft[i].slerp(shade[i],maxf(mask,.73*turn))
				rest=rest.slerp(offered[i],maxf(.68*rise,open))
				rest=rest.slerp(drawn[i],maxf(tug,.35*sweep+.76*fold))
				rest=rest.slerp(pluck[i],pinch)
				# Fingertips trail the leading knuckles. The outer pair carry
				# the small rebound below the silk when her wrist falls.
				var release=idle.beat(11.57,12.32,12.54,13.40,lag+k*.042)
				var arc_back:float=[-.18,.52,.80,1.,.76][f]*(float_down+.6*let_go)
				var follow:float=[.0,.046,.119][k]*(arc_back-.49*release)
				rest=Basis(Vector3.UP,follow)*rest
				q=q.slerp(rest,idle.amount)
			a.rotate_bone(free_names[i],frame*q,true)
