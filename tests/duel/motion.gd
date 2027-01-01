extends SceneTree
## Sample authored motions and representative live-cancel cases. Compare
## bones in rig space so different camera positions never affect the result.
const Actor=preload("res://rift/presentation/fighter.gd")
const D=preload("res://rift/game/duel.gd")
const S=preload("res://rift/presentation/study.gd")
var errors=0
var frames=0
var last=[]
var peak_turn=[0.,0.]
var peak_jump=[0.,0.]
var peak_hand=0.
var peak_heel=0.

func require(value,label):
	if value:return
	errors+=1
	if errors<7:printerr("FAIL ",label)

func _initialize():go.call_deferred()

func read_frame(a:Node3D,live=false):
	frames+=1
	var hero=a.hero
	var keys=["bone_9","bone_22"] if hero==0 else ["LeftHand","RightHand"]
	var pose=[]
	for key in keys:pose.append(a.rig.get_bone_global_pose(a.index[key]))
	if hero==0:
		var l=a.place("bone_34").distance_to(Vector3(.017,.097,.158))
		var r=a.place("bone_38").distance_to(Vector3(-.023,.098,-.197))
		peak_heel=maxf(peak_heel,maxf(l,r))
	else:
		# Compare the centre of the grip, 47 mm below the prop origin,
		# with the opposing finger pads in the actual skeleton frame.
		var basis=pose[1].basis*a.rest["RightHand"].basis.inverse()
		var palm=a.place("RightHand")+basis*Vector3(-.105761,.0,.050167)
		var axis=a.prop.basis.y.normalized()
		var d=palm.distance_to(a.prop.position-axis*.047)
		if a.tow.slip>.000001 or a.tow.free>.000001:
			require(a.repose.amount>.0 and d>.0 and d<1.08,"canopy leaves only during an intentional idle release")
			if a.tow.free>.93:require(d>.437,"free handle reads in silhouette")
		else:
			peak_hand=maxf(peak_hand,d)
			require(axis.dot(basis*Vector3(.036191,.995418,-.088509))>.99998,"grip tilt")
	if last.size()>0:
		for i in 2:
			var dist=pose[i].origin.distance_to(last[i].origin)
			var theta=rad_to_deg(pose[i].basis.get_rotation_quaternion().angle_to(last[i].basis.get_rotation_quaternion()))
			peak_turn[hero]=maxf(peak_turn[hero],theta)
			peak_jump[hero]=maxf(peak_jump[hero],dist)
			require(theta<(16.1 if live else 23.),"wrist turn, frame %d"%frames)
			require(dist<(.178 if live else .11),"hand displacement, frame %d"%frames)
	last=pose

func go():
	var study=S.new(1,1)
	root.add_child(study)
	for phase in 2:
		if phase>0:study.pick(1)
		study.select(2)
		study.seek(study.marker)
		var launch=study.actor.pivot.transform*study.actor.prop.transform
		var fan=study.effect.orbits[0]
		require(fan.position.distance_to(launch.origin)<.0001,"canopy launch position")
		require(fan.basis.orthonormalized().is_equal_approx(launch.basis.orthonormalized()),"canopy launch angle")
	for id in [0,1]:
		study.pick(id)
		for act in study.ACTIONS.size():
			study.select(act)
			last=[]
			for i in ceili(study.duration*60):
				study.seek(i/60.)
				read_frame(study.actor)
	print("Viewer: ",frames," frames. Peak wrist turn (degrees) ",peak_turn,". Displacement ",peak_jump)
	study.free()
	peak_turn=[.0,.0]
	peak_jump=[.0,.0]
	frames=0
	for hero in [0,1]:
		for take in 5:
			var a=Actor.new(hero)
			root.add_child(a)
			var sim=D.new(hero,1-hero,1,456)
			sim.practice=true
			sim.waves=false
			var p=sim.pilots[0]
			last=[]
			for k in 385:
				var t=k/60.
				var goal=90 if take!=0 else 63
				var cmd={"move":Vector2.RIGHT.rotated(.047*k) if k%72<52 else Vector2(-1,0),"hold":k%141<goal,"bomb":take==3 and k%141==85}
				if k%141==[99,93,107,125,55][take] and take in [1,2,4]:sim._hurt(p,3,D.ORB)
				sim.advance([cmd,{}])
				a.duel_pose(t,p,sim.pieces,1./60.,sim.tick)
				read_frame(a,true)
			a.free()
	print("Live: ",frames," frames. Peak wrist turn (degrees) ",peak_turn,". Displacement ",peak_jump)
	print("Max grip drift ",peak_hand,". Max heel drift ",peak_heel)
	require(peak_heel<.002,"heel pin")
	require(peak_hand<.0001,"parasol pivot")
	print("Motion errors: ",errors)
	quit(2 if errors else 0)
