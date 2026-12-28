extends RefCounted
## Each sleeve has its own sheet of material points. The upper edge follows
## skin space, while the rest of the grid integrates in gravity space. Keep
## both layers of the original sleeve on one grid so the lining stays sewn in.
const COLS=7
const ROWS=11
const COUNT=COLS*ROWS
const DEPTH=.091
const WIDTH=.065
const DIAGONAL=.11183
const DT=1./60.
var side:float
var arm:int
var fore:int
var hips:int
var shoulder_rest:Transform3D
var elbow_rest:Transform3D
var joints:=PackedInt32Array()
var p:=PackedVector3Array()
var v:=PackedVector3Array()
var old:=PackedVector3Array()
var guide:=PackedVector3Array()
var projection:=PackedFloat32Array()
var trail:=PackedVector3Array()
var catch_up:=PackedVector3Array()
var anchors:=PackedVector3Array()
var clock:=-100.
var weight:=PackedFloat32Array()
var follow:=PackedFloat32Array()
var guide_strength:=PackedFloat32Array()
var roots:=PackedVector3Array()
var waist:Transform3D
var to_waist:Transform3D
var loop_period:=.0
var left:bool
var slipstream:=.0
var shaft:Vector3
var shaft_axis:Vector3
var shaft_extent:float
var max_turn:float=PI

# Both sleeves have the same topology. Keep the exact warp, weft and
# bias order when flattening the constraints for the inner solver loop.
const DISTANCE=[DEPTH,WIDTH,DIAGONAL]
const SPRING=[.98,.55,.081]
static var weave:Array[Vector3i]=[]

static func _build_weave():
	for r:int in range(1,ROWS):
		for c:int in COLS:
			var i:=r*COLS+c
			weave.append(Vector3i(i-COLS,i,0))
			if c>0:
				weave.append(Vector3i(i-1,i,1))
				weave.append(Vector3i(i-COLS-1,i,2))
				weave.append(Vector3i(i-COLS,i-1,2))

func _init(a,is_left:bool):
	if weave.is_empty():_build_weave()
	left=is_left
	side=1. if left else -1.
	var prefix:="Left" if left else "Right"
	arm=a.index[prefix+"Arm"]
	fore=a.index[prefix+"ForeArm"]
	hips=a.index["Hips"]
	shoulder_rest=a.rest[prefix+"Arm"].affine_inverse()
	elbow_rest=a.rest[prefix+"ForeArm"].affine_inverse()
	p.resize(COUNT)
	v.resize(COUNT)
	old.resize(COUNT)
	guide.resize(COUNT)
	anchors.resize(COLS)
	catch_up.resize(COLS)
	trail.resize(COLS)
	roots.resize(COLS)
	for r:int in ROWS:
		var h:=r/float(ROWS-1)
		for c:int in COLS:
			var k:="SleeveSilk%s_%d_%d"%[prefix[0],r,c]
			joints.append(a.index[k])
			weight.append(0. if r==0 else 1.)
			follow.append(.156+.734*exp(-6.8*h))
			guide_strength.append(27.+59.*exp(-5.4*h))
			projection.append((.008+.007*h)*(.72+.28*c/(COLS-1.)))
			if r==0:roots[c]=a.rest[k].origin

# The six fixed showcase clips can be scrubbed in either direction. Only
# material point positions are cached. Normals use the same live skinning.
func sample(a,track:PackedVector3Array,t:float):
	var n:=track.size()/COUNT
	var u:=clampf(t/DT,0.,n-1.)
	var first:=floori(u)
	var next:=mini(first+1,n-1)
	for i:int in COUNT:p[i]=track[first*COUNT+i].lerp(track[next*COUNT+i],u-first)
	waist=a.pivot.transform*a.body.transform
	var parent:Transform3D=a.rig.get_bone_global_pose(hips)
	max_turn=PI
	_skin(a.rig,parent.affine_inverse()*waist.affine_inverse())
	clock=-100.

func pose(a,t:float):
	loop_period=a.repose.loop_period
	slipstream=(.76+.24*a.tow.fly)*(1.-.74*a.tow.bowed) if a.tow.combat else .0
	var rig:Skeleton3D=a.rig
	# A defeat fade scales the entire character. Do not stretch the cloth
	# back to its full size while the actor itself is shrinking.
	var pivot:Transform3D=a.pivot.transform
	if not is_equal_approx(pivot.basis.x.length_squared(),1.):
		pivot=pivot.orthonormalized()
	var frame:Transform3D=pivot*a.body.transform
	var upper:Transform3D=frame*rig.get_bone_global_pose(arm)*shoulder_rest
	var lower:Transform3D=frame*rig.get_bone_global_pose(fore)*elbow_rest
	var parent:Transform3D=rig.get_bone_global_pose(hips)
	waist=frame
	to_waist=frame.affine_inverse()
	var stick:Transform3D=pivot*a.prop.transform
	shaft=stick.origin
	shaft_axis=stick.basis.y.normalized()
	shaft_extent=minf(1.,stick.basis.y.length()/2.39) if a.prop.visible else .0
	var hand:="LeftHand" if left else "RightHand"
	var wrist:Vector3=pivot*a.place(hand)
	var palm:Vector3=pivot.basis*a.changes[hand]*Vector3(.102*side,.003,.018)
	var clearance:=.083 if left else .079
	for c:int in COLS:
		var x:Vector3=roots[c]
		var k:=smoothstep(.315,.477,absf(x.x))
		anchors[c]=(upper*x).lerp(lower*x,k)
		# Allow room inside the cuff for the heel of the open hand,
		# including the lining between the wrist and the stitched rail.
		if c>=4:
			var s=clampf((anchors[c]-wrist).dot(palm)/maxf(.00001,palm.length_squared()),.0,1.)
			var nearest=wrist+palm*s
			var radial=anchors[c]-nearest
			var gap=radial.length()
			if gap<clearance and gap>.001:anchors[c]+=radial*(clearance/gap-1.)
		# Open a narrow channel under the turning shoulder. The cuff and
		# wrist still follow the exact forearm frame.
		if c<3:
			var q:=to_waist*anchors[c]
			var opening:=1.-smoothstep(.066,.236,q.z)
			var space:=(.223+.015*c)*opening
			q.x+=side*maxf(0.,space-side*q.x)*[1.,.82,.46][c]
			anchors[c]=waist*q
	var delta:=t-clock
	var jump:bool=delta<-.00001 or delta>.101 or p[COLS-1].distance_squared_to(anchors[COLS-1])>.16
	if delta<.00001 and not jump:
		jump=p[COLS-1].distance_squared_to(anchors[COLS-1])>.000001
	max_turn=PI if jump or a.sample_step>=.19 else minf(PI,22.*maxf(0.,a.sample_step))
	var local:=parent.affine_inverse()*to_waist
	# Integrate on a fixed clock. A partial frame samples the same solution
	# without feeding its corrections back into the next full step.
	if jump:
		clock=t
		_step(true,t,1.,a.slide)
	else:
		while t-clock>=DT-.00001:
			_step(false,clock+DT,minf(1.,DT/(t-clock)),a.slide)
			clock+=DT
	var frac:=(t-clock)/DT
	if frac>.0006:
		var saved_p:=p.duplicate()
		var saved_v:=v.duplicate()
		var saved_catch:=catch_up.duplicate()
		var saved_trail:=trail.duplicate()
		_step(false,clock+DT,1.,a.slide)
		for i:int in range(COLS,COUNT):
			var c:=i%COLS
			var carried:=(p[c]-saved_p[c])*follow[i]
			p[i]=(saved_p[i]+carried).lerp(p[i],frac)
		_skin(rig,local)
		p=saved_p
		v=saved_v
		catch_up=saved_catch
		trail=saved_trail
	else:
		_skin(rig,local)

func _phase(rate:float,t:float)->float:
	return rate*t if loop_period<=.0 else roundf(rate*loop_period/TAU)*TAU*t/loop_period

func _step(reset:bool,t:float,portion:float,motion:Vector2):
	const dt=DT
	var pull:=Vector3(-motion.x*3.4,-9.81,-.84+motion.y*1.72)
	var wind:=sin(_phase(2.51,t)+side*1.53)
	var damping:=exp(-5.7*dt)
	var root_motion:Vector3
	var target:Vector3
	var w:Vector3
	var alignment:=side*(anchors[COLS-1]-anchors[0])
	var normal:=alignment.cross(Vector3.UP).normalized()
	var air:=Vector3(side*.78,.0,-.61).lerp(normal,.29).normalized()
	var gust_phase:=_phase(2.99,t)
	var fold_phase:=_phase(2.46,t)
	var wave_phase:=_phase(2.32,t)
	var ripple:=.53*sin(_phase(2.28,t)+side*1.5)
	for c:int in COLS:
		var u:=c/float(COLS-1)
		root_motion=(anchors[c]-p[c])*portion
		p[c]+=root_motion
		var top:=p[c]
		if reset:
			catch_up[c]=top
			trail[c]=top
		else:
			catch_up[c]=catch_up[c].lerp(top,.145)
			trail[c]=trail[c].lerp(catch_up[c],.119)
		var sweep:=(trail[c]-top)*Vector3(1.,.34,1.)
		sweep=sweep.limit_length(.36)
		var vent:=.144+.088*(1.-u)+.079*wind
		var hem_speed:=smoothstep(.03,.31,sweep.length())
		var flounce:=.248+.225*hem_speed+(.00 if left else .062)
		var along:=Vector3.ZERO
		for r:int in range(1,ROWS):
			var i:=r*COLS+c
			var h:=r/float(ROWS-1)
			var gust:=sin(gust_phase-h*4.45+u*1.17+side)
			var fold:=sin(5.14*h-fold_phase+1.14*u+1.68*side)
			var lean:=Vector3(side*(vent+.082*fold),-1.,-.19+.195*u+.162*gust)
			# The pilot is always moving into the air. The hem opens later
			# and further than the elbow, with its weight still below the cuff.
			var pressure:=slipstream*h*(1.-.24*fold)
			lean.x+=side*pressure*(.04+.449*u)
			lean.z-=pressure*(.51-.217*u)
			var curl:=sin(4.68*h-.37+ripple+u*.45)
			lean+=normal*(.096+.068*hem_speed)*sin(7.9*h-wave_phase+u*4.7+side)
			lean+=air*flounce*(.64*curl+.44*fold)
			lean+=sweep*(-.37+3.58*h)
			along+=lean.normalized()*DEPTH
			target=top+along
			guide[i]=target
			if reset:
				p[i]=target
				v[i]=Vector3.ZERO
				old[i]=target
			else:
				old[i]=p[i]+root_motion*follow[i]
				w=pull+Vector3(.85*wind,.0,2.01*gust)*h
				w+=(target-old[i])*guide_strength[i]
				p[i]=old[i]+v[i]*(dt*damping)+w*dt*dt
	var n:=9 if reset else 4
	for j:int in n:
		# Air pressure opens the folds on the moving outside edge. Project
		# before length constraints so the hem can roll without stretching.
		for i:int in range(COLS,COUNT):
			p[i]+=(guide[i]-p[i])*projection[i]
		for edge:Vector3i in weave:
			var a:=edge.x
			var b:=edge.y
			var ab:=p[b]-p[a]
			var d:=ab.length()
			if d<.000001:continue
			var length_:float=DISTANCE[edge.z]
			var spring:float=SPRING[edge.z]
			var offset:=ab*((d-length_)*spring/(d*(1.+weight[a])))
			if a>=COLS:p[a]+=offset
			p[b]-=offset
		for r:int in range(ROWS-2,0,-1):
			var i:=r*COLS
			for c:int in COLS:
				var k:=i+c
				var bend:=(p[k-COLS]+p[k+COLS])*.5-p[k]
				p[k]+=bend*.063
				if c!=0 and c!=COLS-1:
					p[k]+=(.5*(p[k-1]+p[k+1])-p[k])*.085
		_collide()
	for i:int in range(COLS,COUNT):
		if reset:v[i]=Vector3.ZERO
		else:v[i]=((p[i]-old[i])/dt).limit_length(3.65)

func _collide()->void:
	for i:int in range(COLS,COUNT):
		var q:=to_waist*p[i]
		# Elliptical shell around the bodice, opening out around the skirt.
		# Allow for the thickness of the folded layers on either side.
		var skirt:=smoothstep(1.25,.42,q.y)
		var chest:=smoothstep(1.29,1.52,q.y)
		var facing:=smoothstep(.015,-.126,q.z)*smoothstep(.84,1.14,q.y)
		var rx:=.267+.133*skirt-.023*chest+.091*facing
		var rz:=.239+.123*skirt+.017*chest+.134*facing
		var ell:=Vector2(q.x/rx,(q.z+.005)/rz)
		var ds:=ell.length_squared()
		if ds<1.:
			ell=(ell+Vector2(side*.006,.0)).normalized()
			q.x=ell.x*rx
			q.z=ell.y*rz-.005
			p[i]=waist*q
		if not left and shaft_extent>.005 and i<COLS*6:
			var along:=clampf((p[i]-shaft).dot(shaft_axis),-.36*shaft_extent,.42*shaft_extent)
			var near:=shaft+shaft_axis*along
			var gap:=p[i]-near
			# The knob below the grip is wider than the shaft. Give the
			# folded cuff room to clear it when the wrist turns inward.
			var radius:=.080+.014*smoothstep(.163,.248,-along)
			if gap.length_squared()<radius*radius:
				p[i]=near+gap.normalized()*radius

func _skin(rig:Skeleton3D,local:Transform3D):
	var axis:=side*(p[COLS-1]-p[0])
	axis.y=0.
	axis=(axis+waist.basis.x*.061).normalized()
	for r:int in ROWS:
		for c:int in COLS:
			var i:=r*COLS+c
			var above:=i-COLS if r>0 else i
			var below:=i+COLS if r<ROWS-1 else i
			var up:=(p[above]-p[below]).normalized()
			var lo:=i-mini(2,c)
			var hi:=i+mini(2,COLS-1-c)
			var across:=(p[hi]-p[lo])*side
			across=(across+axis*(.026*(hi-lo))).slide(up)
			if across.length_squared()<.00001:across=axis.slide(up)
			across=across.normalized()
			var z:=across.cross(up).normalized()
			var m:=Basis(up.cross(z),up,z)
			rig.set_bone_pose_position(joints[i],local*p[i])
			var q:=(local.basis*m).orthonormalized().get_rotation_quaternion()
			if r<3 and max_turn<PI:
				# A pole change can make the normal at a pin rotate much faster
				# than the wrist. Dampen that twist, leaving the stitch pinned.
				var before:=rig.get_bone_pose_rotation(joints[i])
				var turn:=before.angle_to(q)
				if turn>max_turn and turn>.00001:q=before.slerp(q,max_turn/turn)
			rig.set_bone_pose_rotation(joints[i],q)
