extends SceneTree
## Check the imported finger surfaces, grip frames, nib, split shell and the
## actual skinned lower sleeve. No rendering, audio or saved profile needed.
const Actor=preload("res://rift/presentation/fighter.gd")
const R=preload("res://rift/game/roster.gd")
var failures=0
var nearest=INF
var worst=.0
var ink=0
var stamps=0
var frames=0
var trim=[]
var watched={}

func _initialize():run.call_deferred()

func check(ok:bool,message:String):
	if not ok:
		failures+=1
		if failures<8:printerr("FAIL ",message)

func socket(a,bell:bool):
	var hand=a.body.find_child("Grip",true,false)
	var origin=a.rest["LeftHand" if bell else "RightHand"].origin
	origin+=a.Keeper.GRIP if bell else a.PEN_GRIP
	var data=hand.mesh.surface_get_arrays(0)
	var flat=PackedVector2Array()
	for p in data[Mesh.ARRAY_VERTEX]:
		flat.append(Vector2(p.x-origin.x,p.y-origin.y))
	var indices=data[Mesh.ARRAY_INDEX]
	var hole=INF
	# Project every edge down the shaft. Testing the vertices alone misses
	# triangles that bridge the webbing on the old fused-finger hand.
	for j in range(0,indices.size(),3):
		var left=true
		var right=true
		for k in 3:
			var u=flat[indices[j+k]]
			var v=flat[indices[j+(k+1)%3]]
			var side=u.cross(v)
			left=left and side>.0000000001
			right=right and side<-.0000000001
			var close=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,u,v)
			hole=minf(hole,close.length())
		if left or right:hole=.0
	var barrel=.0
	var mesh=a.prop.find_child("GripRod" if bell else "InkBrush",true,false).mesh
	for p in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if bell and p.y>=-.081 and p.y<=.095:
			barrel=maxf(barrel,Vector2(p.x,p.z).length())
		if not bell and absf(p.z)<.083:
			barrel=maxf(barrel,Vector2(p.x,p.y).length())
	var gap=hole-barrel
	print(R.NAMES[a.hero]," radial clearance ",gap*1000.," mm")
	check(barrel>.019 and gap>.0001 and gap<.003,"handle fit")
	if not bell:
		check(absf(mesh.get_aabb().end.z-Actor.NIB)<.0001,"physical brush tip")

func sleeve(a):
	var coat=a.body.find_child("Costume0",true,false)
	var data=coat.mesh.surface_get_arrays(0)
	var seen={}
	for i in data[Mesh.ARRAY_VERTEX].size():
		var p=data[Mesh.ARRAY_VERTEX][i]
		if p.x<.84 or p.y>1.42 or seen.has(p):continue
		seen[p]=true
		var row=[]
		for j in 4:
			var w=data[Mesh.ARRAY_WEIGHTS][i*4+j]
			if w<.000001:continue
			var k=data[Mesh.ARRAY_BONES][i*4+j]
			var id=a.index[coat.skin.get_bind_name(k)]
			watched[id]=Transform3D.IDENTITY
			row.append([id,coat.skin.get_bind_pose(k)*p,w])
		trim.append(row)
	check(trim.size()>90 and watched.has(a.index["BellHem"]),"skinned cuff")
	var casting=a.keeper.chime
	check(casting.material_override.shader==a.Keeper.BRONZE,"reflective shell")
	check(a.body.find_child("BeltBell",true,false).material_override.shader==a.Keeper.BRONZE,"belt charm")

func guiding_hand(a):
	var hand=a.body.find_child("GuideHand",true,false)
	check(hand!=null,"individually bound guiding hand")
	if not hand:return
	var data=hand.mesh.surface_get_arrays(0)
	var groups=data[Mesh.ARRAY_BONES]
	var weights=data[Mesh.ARRAY_WEIGHTS]
	var digits={}
	var ok=true
	for v in data[Mesh.ARRAY_VERTEX].size():
		var total=.0
		for j in 4:
			var k=4*v+j
			var w=weights[k]
			total+=w
			if w>.001:
				var bone=String(hand.skin.get_bind_name(groups[k]))
				ok=ok and bone.begins_with("LeftHand")
				digits[bone]=true
		ok=ok and absf(total-1.)<.001
	check(ok,"all guide vertices bound to left hand")
	for digit in ["Thumb","Index","Middle","Ring","Pinky"]:
		for i in range(1,4):
			check(digits.has("LeftHand"+digit+str(i)),"independent "+digit+str(i))
	var sheet=a.inscription.seal
	for point in Actor.ScriptInk.paper:
		var mark=Vector2(point.x,point.y)
		var edge=(mark/Vector2(160.,384.)-Vector2(.5,.5))*sheet.mesh.size
		var projected=sheet.transform*Vector3(edge.x,-edge.y,.0)
		check(projected.distance_to(Actor.ScriptInk.on_sheet(mark))<.00001,"seal/ink registration")

	a.pose(1.25,Vector2.ZERO,1.,10.,.0,.0,10.,1.)
	check(a.inscription.visible and a.inscription.seal.visible,"finishing mark visible at full charge")
	var palm=a.place("LeftHand")
	var pointing=a.place("LeftHandIndex4")
	var center=a.place("LeftHandMiddle4")
	check(pointing.distance_to(center)<.058,"two fingers together")
	check(palm.distance_to(center)>.19 and palm.distance_to(pointing)>.18,"extended sign")
	for d in ["Ring","Pinky"]:
		check(palm.distance_to(a.place("LeftHand"+d+"4"))<.14,"folded "+d)
	check(a.place("LeftHandThumb4").distance_to(a.place("LeftHandRing4"))<.059,"thumb opposed")

func sample(a,bell:bool):
	frames+=1
	var name_="LeftHand" if bell else "RightHand"
	var wrist=a.rig.get_bone_global_pose(a.index[name_])*a.rest[name_].affine_inverse()
	var offset=a.Keeper.GRIP if bell else a.PEN_GRIP
	var grip=wrist*(a.rest[name_].origin+offset)+a.body.position
	var barrel=a.prop.basis.y if bell else -a.prop.basis.z
	worst=maxf(worst,maxf(grip.distance_to(a.prop.position),barrel.distance_to(wrist.basis.z)))
	if bell:
		var center=a.prop.transform*(a.keeper.chime.transform*a.Keeper.CENTER)-a.body.position
		for id in watched:watched[id]=a.rig.get_bone_global_pose(id)
		for row in trim:
			var v=Vector3.ZERO
			for part in row:v+=(watched[part[0]]*part[1])*part[2]
			nearest=minf(nearest,v.distance_to(center))
		var flight=a.keeper.fox.get_instance_shader_parameter("flight")
		check(a.pet.transform.is_finite() and flight.is_finite(),"companion")
	elif a.inscription.visible and a.inscription.seal.visible:
		stamps+=1
	if not bell and a.brush_tip.visible:
		var tip=a.prop.transform*Vector3(0,0,Actor.NIB)
		check(tip.distance_to(a.brush_tip.position)<.0001,"tip spark")
		if a.inscription.visible:
			ink+=1
			var points=a.inscription.wet.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var end=a.inscription.position+(points[-1]+points[-2])*.5
			check(end.distance_to(tip)<.002,"wet stroke at the brush tip")

func run():
	for role in [R.SEAL,R.BEAST]:
		var a=Actor.new(role)
		root.add_child(a)
		var bell=role==R.BEAST
		socket(a,bell)
		if bell:sleeve(a)
		else:guiding_hand(a)
		for action in 6:
			for i in [300,120,200,146,183,200][action]:
				var t=i/(30. if action==0 else 60.)
				a.repose.sample(role,t,1. if action==0 else .0,action==0)
				var age=t-.36-R.CHARGE[role]
				var hold=smoothstep(.36,1.25,t)*(1.-smoothstep(.0,.14,age)) if action==2 else .0
				var cast=age if action==2 and age>=.0 else 10.
				var bomb=t-.35 if action==3 and t>=.35 else 10.
				var travel=Vector2(sin(3.1*t),cos(4.3*t)) if action==1 else Vector2.ZERO
				var pain=.0
				if action==5:
					hold=float((i/18)%3==1)
					if i%54>=36:cast=(i%54-36)/60.
					if i>=59:bomb=(i-59)/60.
					pain=maxf(.0,.58-absf(t-.95)*1.5)
				var dt=1. if i==0 or action==0 else 1./60.
				a.pose(t,travel,hold,cast,pain,.0,bomb,dt,t if action==4 else -1.)
				sample(a,bell)
		a.free()
	check(worst<.0001,"rig/handle drift")
	check(nearest>.168,"sleeve intersects bronze shell")
	check(stamps>28,"missing finishing mark")
	check(ink>28,"no active stroke")
	print(frames," poses, ",ink," ink contacts, ",stamps," seal frames. Worst socket error ",worst,", closest sleeve to centre ",nearest)
	print("Prop contact errors: ",failures)
	quit(1 if failures else 0)
