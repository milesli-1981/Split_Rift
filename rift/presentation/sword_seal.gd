extends RefCounted
## Right-hand controls for 一剑当年. New joints share the wrist's bind frame.
## Solve each phalanx in model space, interpolate in its parent's frame and
## keep the entire curl attached to the wrist (including interrupted casts).
const DIGIT=["Thumb","Index","Middle","Ring","Little"]
const TIPS=[Vector3(-.752,1.487,.101),Vector3(-.841,1.514,.058),
	Vector3(-.852,1.514,.017),Vector3(-.839,1.512,-.020),Vector3(-.812,1.507,-.051)]
const GRIP=[
	[Vector3(-.53,-.846,.066),Vector3(-.784,-.26,-.563),Vector3(-.326,.102,-.939)],
	[Vector3(-1.,.012,-.122),Vector3(-1.,.004,.01),Vector3(-1.,-.025,-.026)],
	[Vector3(-1.,.004,.06),Vector3(-1.,.012,-.014),Vector3(-1.,-.033,.006)],
	[Vector3(-.168,-.985,-.01),Vector3(.999,.042,.026),Vector3(.484,.875,.021)],
	[Vector3(-.089,-.996,.043),Vector3(.993,.105,.047),Vector3(.45,.89,.05)]
]
var offsets=[]
var goals=[]
var curled=[]
var names=[]

func _init(actor):
	_left(actor)
	for k in DIGIT.size():
		var parent=Basis.IDENTITY
		var cupped=Basis.IDENTITY
		for j in 3:
			var key="Jue"+DIGIT[k]+str(j)
			var p:Vector3=actor.rest[key].origin
			var q:Vector3=actor.rest["Jue"+DIGIT[k]+str(j+1)].origin if j<2 else TIPS[k]
			var aim:Vector3=GRIP[k][j].normalized()
			# Transport the back of the knuckle round the fold. The distal
			# segments of the two curled fingers turn past 180 degrees.
			var target=Basis(Quaternion(Vector3.LEFT,aim))*Basis(Quaternion(p.direction_to(q),Vector3.LEFT))
			names.append(key)
			offsets.append(q-p)
			goals.append(parent.inverse()*target)
			parent=target
			var grip:Basis
			var align=Basis(Quaternion(p.direction_to(q),Vector3.LEFT))
			if k==0:
				grip=Basis(Quaternion(Vector3.LEFT,[Vector3(-.628,-.388,.688),Vector3(-.775,-.551,.232),Vector3(-.624,-.71,-.407)][j].normalized()))*align
			else:
				var fan=[.161,.039,-.043,-.128][k-1]
				grip=Basis(Vector3.RIGHT,fan)*Basis(Vector3.BACK,[.347,.899,1.533][j]+.029*k)*align
			curled.append(cupped.inverse()*grip)
			cupped=grip

func pose(actor,t:float,thumb:float,pair:float,closed:float,uncover:float):
	var curls=[thumb,pair,pair,closed,closed]
	for k in DIGIT.size():
		var q:Basis=actor.changes["bone_22"]
		# Little and ring fold first, then the thumb crosses the ring.
		var lag=[.123,.034,.056,.022,.0][k]
		var release=[.0,.102,.109,.125,.145][k]
		for j in 3:
			var i=k*3+j
			var press=smoothstep(.079+lag+j*.017,.301+lag+j*.016,t)
			var free=smoothstep(.993+release,1.332+release,t)
			var neutral=Basis(Vector3.BACK,curls[k]*(.52 if j==0 else 1.))
			q=q*curled[i].slerp(neutral,uncover).slerp(goals[i],press*(1.-free))
			actor.rotate_bone(names[i],q,true)

func tip(actor,k:int)->Vector3:
	var key=names[3*k+2]
	return actor.place(key)+actor.changes[key]*offsets[3*k+2]

# Dorsum on the robe, thumb up. The wide, flat back of the fist stays
# against the cloth while the four fingers close outwards into the palm.
const CMC=[Vector3(.79,-.537,.294),Vector3(.728,-.62,-.253),Vector3(.246,-.022,-.969)]
const FOLD=[[1.362,3.129,4.09],[1.492,3.368,4.42],[1.467,3.299,4.34],[1.52,3.355,4.47]]
var left_names=[]
var left_rest=[]
var knuckles=[]
var left_closed=[]

func _left(actor):
	for k in DIGIT.size():
		var last=Basis.IDENTITY
		var last_rest=Basis.IDENTITY
		var knuckle=actor.index["Rest"+DIGIT[k]+"0"]
		knuckles.append(actor.rig.get_bone_rest(knuckle).origin)
		for j in 3:
			var key="Rest"+DIGIT[k]+str(j)
			var p:Vector3=actor.rest[key].origin
			var q:Vector3=TIPS[k]*Vector3(-1.,1.,1.)+Vector3(.0121,-.02,.0)
			if j<2:q=actor.rest["Rest"+DIGIT[k]+str(j+1)].origin
			var align=Basis(Quaternion(p.direction_to(q),Vector3.RIGHT))
			var tight:Basis
			var loose:Basis
			if k==0:
				tight=Basis(Quaternion(Vector3.RIGHT,CMC[j].normalized()))*align
				loose=Basis(Quaternion(Vector3.RIGHT,[Vector3(.801,-.399,.446),Vector3(.887,-.471,-.084),Vector3(.754,-.478,-.438)][j].normalized()))*align
			else:
				var fan=[.179,.054,-.102,-.248][k-1]
				tight=Basis(Vector3.RIGHT,fan)*Basis(Vector3.BACK,-FOLD[k-1][j])*align
				loose=Basis(Vector3.RIGHT,[.15,.046,-.044,-.109][k-1])*Basis(Vector3.BACK,-[.681,1.633,2.554][j]-.044*k)*align
			left_names.append(key)
			left_closed.append(last.inverse()*tight)
			left_rest.append(last_rest.inverse()*loose)
			last=tight
			last_rest=loose

func fist(actor,close:float):
	for k in 5:
		var basis:Basis=actor.changes["bone_9"]
		var amount=smoothstep(.24,1.,close) if k==0 else smoothstep(.0,.864+.022*(4-k),close)
		# A cupped palm narrows across the bases of the fingers, including
		# the mobile outer metacarpals. Close the fan before locking the thumb.
		var fold=Vector3.BACK*[.0,-.0038,-.00085,.00248,.0061][k]*amount
		var root=actor.index[left_names[3*k]]
		actor.rig.set_bone_pose_position(root,knuckles[k]+actor.rest["bone_9"].basis.inverse()*fold)
		for j in 3:
			var i=k*3+j
			basis=basis*left_rest[i].slerp(left_closed[i],amount)
			actor.rotate_bone(left_names[i],basis,true)
