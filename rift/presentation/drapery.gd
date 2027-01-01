extends RefCounted
## Each sleeve has its own sheet of material points. The upper edge follows
## skin space, while the rest of the grid integrates in gravity space. Keep
## both layers of the original sleeve on one grid so the lining stays sewn in.
const COLS=7
const ROWS=11
const COUNT=COLS*ROWS
const WIDTH=.065
var depth:=.091
var seated:=false
var distances:=PackedFloat32Array()
var crease:=PackedVector3Array()
const DT=1./60.
var side:float
var arm:int
var fore:int
var hips:int
var shoulder_rest:Transform3D
var elbow_rest:Transform3D
var shoulder:Vector3
var elbow:Vector3
var wrist_end:Vector3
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
const SPRING=[.98,.57,.056]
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

func _init(a,is_left:bool,at_qin:=false):
	seated=at_qin
	if seated:depth=.065
	distances=PackedFloat32Array([depth,WIDTH,sqrt(depth*depth+WIDTH*WIDTH)])
	crease.resize(COUNT)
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
			# Transfer most of the pin displacement into the facing, very
			# little into the hem. The lower cloth keeps its own momentum.
			follow.append(.018+.982*exp(-5.35*h))
			guide_strength.append(7.2+73.*exp(-5.2*h))
			projection.append((.00082+.022*exp(-5.7*h))*(1.14-.24*c/(COLS-1.)))
			if r==0:roots[c]=a.rest[k].origin

# The six fixed showcase clips can be scrubbed in either direction. Only
# material point positions are cached. Normals use the same live skinning.
func sample(a,track:PackedVector3Array,t:float,loop:=false):
	var n:=track.size()/COUNT
	var u:=fposmod(t/DT,n) if loop else clampf(t/DT,0.,n-1.)
	var first:=floori(u)
	var next:=(first+1)%n if loop else mini(first+1,n-1)
	for i:int in COUNT:p[i]=track[first*COUNT+i].lerp(track[next*COUNT+i],u-first)
	waist=a.pivot.transform*a.body.transform
	var parent:Transform3D=a.rig.get_bone_global_pose(hips)
	max_turn=PI
	_skin(a.rig,parent.affine_inverse()*waist.affine_inverse())
	clock=-100.

var landing=.0

func pose(a,t:float):
	landing=.42*smoothstep(.695,.895,a.repose.tumble) if not seated else .0
	loop_period=a.repose.loop_period
	slipstream=clampf(a.glide.z,.0,1.) if seated else ((.76+.24*a.tow.fly)*(1.-.74*a.tow.bowed) if a.tow.combat else .0)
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
	if seated:_pin_qin(upper,lower)
	else:_pin_parasol(a,pivot,upper,lower)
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

func _pin_qin(upper:Transform3D,lower:Transform3D):
	# Rest landmarks in build_qin.py. Gather the top under the crook
	# of the elbow. A straight interpolation of the two bone transforms
	# can wrap the lining back over the arm on the return stroke.
	shoulder=to_waist*(upper*Vector3(side*.148,1.565,.0))
	elbow=to_waist*(lower*Vector3(side*.420,1.562,.0))
	wrist_end=to_waist*(lower*Vector3(side*.637,1.56,.0))
	var out:=(wrist_end-elbow).normalized()
	var down:=Vector3(.26*side,-1.,-.12).slide(out).normalized()
	var inset:=to_waist*(upper*Vector3(.205*side,1.412,-.046))
	inset.x+=side*maxf(.169-side*inset.x,.0)
	inset.z=minf(inset.z,elbow.z-.051)
	for c:int in COLS:
		var x:=absf(roots[c].x)
		var u:=clampf((x-.205)/(.420-.205),.0,1.)
		var q:=elbow+out*maxf(.0,x-.420)
		q+=down*.075
		q=inset.lerp(q,u)
		q.x+=side*maxf(.182-side*q.x,.0)
		anchors[c]=waist*q

func _pin_parasol(a,pivot:Transform3D,upper:Transform3D,lower:Transform3D):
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
func _phase(rate:float,t:float)->float:
	return rate*t if loop_period<=.0 else roundf(rate*loop_period/TAU)*TAU*t/loop_period

func _step(reset:bool,t:float,portion:float,motion:Vector2):
	var pull:=Vector3(-motion.x*3.25,-9.81,-1.12+motion.y*1.64)
	if landing>0.:pull=pull.lerp(Vector3(.0,-3.6,9.1),landing)
	var damping:=exp(-DT*(5.65 if seated else 4.65))
	var alignment:=side*(anchors[COLS-1]-anchors[0])
	var normal:=alignment.cross(Vector3.UP).normalized()
	var wind:=sin(_phase(2.1,t)+side*1.53)
	var gust_phase:=_phase(2.99,t)
	var wave_phase:=_phase(2.32,t)
	for c:int in COLS:
		var u:=c/float(COLS-1)
		var root_motion:=(anchors[c]-p[c])*portion
		p[c]+=root_motion
		var top:=p[c]
		if reset:
			catch_up[c]=top
			trail[c]=top
		else:
			catch_up[c]=catch_up[c].lerp(top,.17)
			trail[c]=trail[c].lerp(catch_up[c],.133)
		# A changing direction produces a moving fold, strongest just
		# below the elbow. Do not rotate the entire sleeve with the wrist.
		var sweep:=((trail[c]-top)*Vector3(1.,.32,1.)).limit_length(.34)
		var speed:=smoothstep(.012,.26,sweep.length())
		var fold_dir:=normal*(.72+.28*speed)
		var reach:=.0
		if seated:
			var local_pin:=to_waist*top
			reach=clampf((.469-side*local_pin.x)/maxf(.05,local_pin.y-1.135),.32,2.65)
		var along:=Vector3.ZERO
		guide[c]=top
		for r:int in range(1,ROWS):
			var i:=r*COLS+c
			var h:=r/float(ROWS-1)
			var gust:=sin(gust_phase-h*3.6+u+side)
			var curl:=sin(5.7*h-.72+u*1.12+.48*wind)
			var air:=slipstream*h*(.94-.24*gust)
			var lean:Vector3
			if seated:
				# Ease out over the high point of the crossed knees, then
				# drop vertically. The outer corner is loose past the knee.
				var round_knee:=1.-smoothstep(.21,.67,h)
				lean=Vector3(side*(.098+reach*round_knee),-1.,-.12-(.88-.68*u)*round_knee-.41*air)
				lean.x+=side*(.252*curl+.12*wind+.19*air)
				lean.z+=.225*gust+.17*curl
			else:
				var crest:=sin(6.56*h-.37+.84*gust+.72*u+.55*speed)
				lean=Vector3(side*(.16+.07*(1.-u)+.10*wind),-1.,-.078+.11*u+.16*gust)
				lean+=Vector3(side*.49,.0,-.31)*crest
				lean+=Vector3(side*(.16+.56*u),.0,-.75+.23*u)*air
			lean+=sweep*(.4+1.46*h)
			lean+=fold_dir*(.26+.17*speed)*sin(7.45*h-wave_phase+u*3.8+side)
			if landing>0.:
				# After the roll the floor is in front of her chest. The hem
				# settles first, then fans back beside the wrist.
				lean=lean.lerp(Vector3(side*.21,-.74,.73*(1.-h)-.08),landing)
			along+=lean.normalized()*depth
			guide[i]=top+along
			if reset:
				p[i]=guide[i]
				v[i]=Vector3.ZERO
				old[i]=p[i]
			else:
				old[i]=p[i]+root_motion*follow[i]
				var force:=pull+Vector3(.78*wind,.0,1.76*gust)*h
				force+=(guide[i]-old[i])*guide_strength[i]
				p[i]=old[i]+v[i]*(DT*damping)+force*DT*DT
		# Relax curvature towards a soft S, not a flat strip. Adjacent
		# folds can turn at different times when the hand changes course.
		for r:int in range(1,ROWS-1):
			var k:=r*COLS+c
			crease[k]=guide[k]-.5*(guide[k-COLS]+guide[k+COLS])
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
			var length_:float=distances[edge.z]
			var spring:float=SPRING[edge.z]
			var offset:=ab*((d-length_)*spring/(d*(1.+weight[a])))
			if a>=COLS:p[a]+=offset
			p[b]-=offset
		for r:int in range(ROWS-2,0,-1):
			var i:=r*COLS
			for c:int in COLS:
				var k:=i+c
				var bend:=(p[k-COLS]+p[k+COLS])*.5-p[k]
				p[k]+=(bend+crease[k]*.98)*.098
				if c!=0 and c!=COLS-1:
					p[k]+=(.5*(p[k-1]+p[k+1])-p[k])*.057
		if seated:_lap()
		else:_collide()
	for i:int in range(COLS,COUNT):
		if reset:v[i]=Vector3.ZERO
		else:v[i]=((p[i]-old[i])/DT).limit_length(3.65)

func _arm_clearance(q:Vector3,a:Vector3,b:Vector3,radius:float)->Vector3:
	var ab:=b-a
	var d:=q-(a+ab*clampf((q-a).dot(ab)/maxf(.00001,ab.length_squared()),.0,1.))
	var length:=d.length()
	if length>=radius or length<.00001:return q
	return q+d*(radius/length-1.)

func _lap()->void:
	# Local to the instrument, even when the mount banks. The sounding
	# board is in front of the sleeve and the knee is broadest below it.
	var across:=waist.basis.z
	for i:int in range(COLS,COUNT):
		# Spread the outer panel around the elbow. Work away from the
		# cuff so the jacquard, lining and suspended ring never roll
		# through one another when both hands move towards the centre.
		if i%COLS>0:
			var room:=.030*smoothstep(.0,5.,float(i/COLS))
			var fold:=(p[i]-p[i-1]).dot(across)
			if fold<room:
				var open:=across*(.41*(room-fold))
				p[i-1]-=open
				p[i]+=open
		var q:=to_waist*p[i]
		var board:=smoothstep(1.32,1.195,q.y)
		q.z=minf(q.z,.132+.24*(1.-board))
		var front:=smoothstep(-.114,.15,q.z)
		# Keep support behind the knee until the pendant has swung clear.
		var reach:=smoothstep(-.528,-.159,q.z)
		var cx:=.19+.10*front
		# The inside of the woven fold sits up to 8 cm below its rail.
		# Let that layer meet the lap before projecting the centre sheet.
		var radius:=(.291-.032*front)*reach
		var height:=.292+.022*front-.112*(1.-reach)
		var x:=maxf(side*q.x,.184)
		if radius>.001:
			var ell:=Vector2(maxf(.0,x-cx)/radius,maxf(.0,q.y-.896)/height)
			if ell.length_squared()<1.:
				# The upper arc supports the inner folds from below. Contact
				# becomes lateral only along the outside of the bent knee.
				if ell.y<=.0:ell=Vector2.RIGHT
				else:ell=ell.normalized()
				if ell.x>.0:x=cx+radius*ell.x
				if ell.y>.0:q.y=.896+height*ell.y
		q.x=side*x
		# Keep the lining clear of both fitted surfaces while the hand
		# crosses the strings. The free hem cannot reach the elbow.
		if i<COLS*6:
			q=_arm_clearance(q,shoulder,elbow,.100)
			q=_arm_clearance(q,elbow,wrist_end,.093)
		p[i]=waist*q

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
			var radius:=.080+.043*smoothstep(.135,.237,-along)
			if gap.length_squared()<radius*radius:
				p[i]=near+gap.normalized()*radius

func _qin_folds()->PackedVector3Array:
	# The collision grid is deliberately coarse. Ease the tangents across
	# the knee only for the visible silk. The solver keeps the full swing
	# and doesn't feed the visual adjustment into its next physics step.
	var cloth:=p.duplicate()
	for r:int in range(1,ROWS):
		var ease:=smoothstep(2.,4.,float(r))
		for c:int in COLS:
			var i:=r*COLS+c
			if r<ROWS-1:cloth[i]+=(p[i-COLS]+p[i+COLS]-2.*p[i])*(.29*ease)
			if c>0 and c<COLS-1:
				var across:=lerpf(.26 if c<3 else .0,.18,ease)
				cloth[i]+=(p[i-1]+p[i+1]-2.*p[i])*across
	return cloth

func _skin(rig:Skeleton3D,local:Transform3D):
	var axis:=side*(p[COLS-1]-p[0])
	axis.y=0.
	axis=(axis+waist.basis.x*.061).normalized()
	if seated:axis=(waist.basis*Vector3(.18,.0,side)).normalized()
	var cloth:=_qin_folds() if seated else p
	for r:int in ROWS:
		for c:int in COLS:
			var i:=r*COLS+c
			var above:=i-COLS if r>0 else i
			var below:=i+COLS if r<ROWS-1 else i
			var up:=(cloth[above]-cloth[below]).normalized()
			var lo:=i-mini(2,c)
			var hi:=i+mini(2,COLS-1-c)
			var across:=(cloth[hi]-cloth[lo])*side
			across=(across+axis*((.043 if seated else .026)*(hi-lo))).slide(up)
			if across.length_squared()<.00001:across=axis.slide(up)
			across=across.normalized()
			var z:=across.cross(up).normalized()
			var m:=Basis(up.cross(z),up,z)
			rig.set_bone_pose_position(joints[i],local*cloth[i])
			var q:=(local.basis*m).orthonormalized().get_rotation_quaternion()
			if r<3 and max_turn<PI:
				# A pole change can make the normal at a pin rotate much faster
				# than the wrist. Dampen that twist, leaving the stitch pinned.
				var before:=rig.get_bone_pose_rotation(joints[i])
				var turn:=before.angle_to(q)
				if turn>max_turn and turn>.00001:q=before.slerp(q,max_turn/turn)
			rig.set_bone_pose_rotation(joints[i],q)
