extends SceneTree
## Bake the exact transforms sent to the GPU. Run in a graphical session,
## followed by Blender in background with tests/duel/cloth_intersections.py.
const Portrait=preload("res://rift/presentation/lobby.gd")
const Studio=preload("res://rift/presentation/study.gd")
const Actor=preload("res://rift/presentation/fighter.gd")
const Duel=preload("res://rift/game/duel.gd")
const Course=preload("res://rift/stages/course.gd")
var file:FileAccess
var names=[]
var rate=60
var total=0

func _initialize():go.call_deferred()

func emit(x):
	file.store_32(x.size())
	file.store_buffer(x.to_byte_array())

func matrix(t):
	var f=PackedVector3Array([t.basis.x,t.basis.y,t.basis.z,t.origin])
	file.store_buffer(f.to_byte_array())

func sample(mode,time,a,skin,canopy,weight,shown):
	a.rig.force_update_all_bone_transforms()
	file.store_32(mode)
	file.store_float(time)
	for i in skin.get_bind_count():
		matrix(a.rig.get_bone_global_pose(a.index[names[i]])*skin.get_bind_pose(i))
	matrix(a.body.global_transform.affine_inverse()*canopy.global_transform)
	file.store_float(weight)
	file.store_float(a.blink)
	file.store_32(1 if shown else 0)
	var local=a.body.global_transform.affine_inverse()
	for node in [a.chest.case_,a.chest.cover,a.chest.lock]:
		matrix(local*node.global_transform)
	# Lamps are independent pendulums. Include the entire cage and silk tassel
	# even when the camera shortens the cords for a close portrait.
	var guide=canopy.get_node("GuideLights")
	for bell in guide.lamps:
		matrix(local*bell.global_transform if shown and bell.visible else Transform3D(Basis.IDENTITY,Vector3.UP*20.))
	total+=1

func go():
	var cache="res://.rift-work/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(cache))
	var s=Studio.new(0,1,false,true,not OS.get_cmdline_user_args().has("--live"))
	root.add_child(s)
	var a=s.actor
	var mesh=a.body.find_child("Costume0",true,false)
	var parts=mesh.mesh.surface_get_arrays(0)
	var skin=mesh.skin
	var canopy=a.canopy
	var p=canopy.mesh.surface_get_arrays(0)
	# Headless servers do not implement readback of shape keys. Cache a copy
	# for reruns and key it to the imported source model.
	var key=cache+FileAccess.get_md5("res://rift/models/parasol.glb")+"-closed.f32"
	var v
	var closed
	var lid_key=cache+FileAccess.get_md5("res://rift/models/bride_drape.glb")+"-lids.f32"
	if DisplayServer.get_name()!="headless":
		v=canopy.mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
		var store=FileAccess.open(key,FileAccess.WRITE)
		store.store_buffer(v.to_byte_array())
		store.close()
		closed=mesh.mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
		if mesh.mesh.get_blend_shape_mode()==Mesh.BLEND_SHAPE_MODE_RELATIVE:
			for i in closed.size():closed[i]+=parts[0][i]
		store=FileAccess.open(lid_key,FileAccess.WRITE)
		store.store_buffer(closed.to_byte_array())
		store.close()
	elif FileAccess.file_exists(key) and FileAccess.file_exists(lid_key):
		v=FileAccess.get_file_as_bytes(key).to_vector3_array()
		closed=FileAccess.get_file_as_bytes(lid_key).to_vector3_array()
	if v==null or v.size()!=p[0].size() or closed==null or closed.size()!=parts[0].size():
		printerr("Run once with a graphics renderer to cache the parasol and eyelid shapes.")
		quit(2)
		return
	var portrait=OS.get_cmdline_user_args().has("--portrait")
	var handoff=OS.get_cmdline_user_args().has("--handoff")
	if handoff:rate=120
	elif OS.get_cmdline_user_args().has("--quick"):rate=12
	var crossing=OS.get_cmdline_user_args().has("--crossing")
	var fname="portrait.bin" if portrait else ("handoff.bin" if handoff else "drape.bin")
	if crossing:fname="crossing.bin"
	var boundary=OS.get_cmdline_user_args().has("--boundary")
	if boundary:fname="boundary.bin"
	var pendant=OS.get_cmdline_user_args().has("--pendant")
	if pendant:fname="pendant.bin"
	file=FileAccess.open(cache+fname,FileAccess.WRITE)
	emit(parts[0])
	emit(parts[Mesh.ARRAY_BONES])
	emit(parts[Mesh.ARRAY_WEIGHTS])
	emit(parts[Mesh.ARRAY_INDEX])
	for i in skin.get_bind_count():names.append(skin.get_bind_name(i))
	file.store_pascal_string(JSON.stringify(names))
	emit(p[0])
	emit(p[Mesh.ARRAY_INDEX])
	emit(v)
	emit(closed)
	for node in [a.chest.case_,a.chest.cover,a.chest.lock]:
		var part=node.mesh.surface_get_arrays(0)
		emit(part[0])
		emit(part[Mesh.ARRAY_INDEX])
	var lamp=a.guide.lamps[0].mesh.surface_get_arrays(0)
	emit(lamp[0])
	emit(lamp[Mesh.ARRAY_INDEX])
	if pendant:
		s.free()
		sample_pendant()
		file.close()
		print(total," waist, intake and interrupted intake poses")
		quit()
		return
	if boundary:
		s.free()
		sample_boundary()
		file.close()
		print(total," poses at the two sides of the field")
		quit()
		return
	if crossing:
		s.free()
		var faults=preload("res://tests/duel/bridal_dance.gd").exercise(root,sample)
		file.close()
		quit(1 if faults else 0)
		return
	if portrait:
		s.free()
		sample_portrait()
		file.close()
		print(total," portrait frames sampled at ",rate," fps")
		quit()
		return
	for mode in s.ACTIONS.size():
		if handoff and mode!=2:continue
		s.select(mode)
		for k in ceili(s.duration*rate):
			s.seek(float(k)/rate)
			if a.prop.visible:
				sample(mode,s.time,a,skin,canopy,canopy.get_blend_shape_value(0),true)
			else:
				var moving=s.effect.fan.find_children("*","MeshInstance3D",true,false)[0]
				sample(mode,s.time,a,skin,moving,moving.get_blend_shape_value(0),moving.is_visible_in_tree())
	s.free()
	for take in 5:
		if handoff:break
		a=Actor.new(1)
		root.add_child(a)
		skin=a.body.find_child("Costume0",true,false).skin
		var sim=Duel.new(1,0,1,456)
		sim.practice=true
		sim.waves=false
		var player=sim.pilots[0]
		for k in 385:
			var goal=90 if take!=0 else 63
			var motion=Vector2.RIGHT.rotated(.047*k) if k%72<52 else Vector2(-1,0)
			var cmd={"move":motion,"hold":k%141<goal,"bomb":take==3 and k%141==85}
			if k%141==[99,93,107,125,55][take] and take in [1,2,4]:sim._hurt(player,3,Duel.ORB)
			sim.advance([cmd,{}])
			sample_battle(6+take,k,a,skin,sim,0.)
		a.free()
	if not handoff:sample_turns()
	file.close()
	print(total," bride pose samples at ",rate," fps")
	quit()

# These combinations cover cornering while the previous parasol is still
# returning. In particular the grip may already be preparing another cast.
func flight_angle(a,course,p,k,phase):
	# Test extreme slopes and off-axis banking using the actual stage projection.
	course._orient(0.,.5+.48*cos(.028*k+phase))
	a.basis=course.attitude(p.pos)*Basis(Vector3.UP,PI)
	a.chest.follow_course(a.basis)

func sample_pendant():
	# Sweep the sash and the left cuff, including entering the rite while
	# the hinge is moving, while the soul lands and as the cord retracts.
	for take in 12:
		var a=Actor.new(1)
		root.add_child(a)
		a.rotation.y=PI
		a.reduced=take%4==3
		var skin=a.body.find_child("Costume0",true,false).skin
		var sim=Duel.new(1,0,1,2057+take)
		sim.practice=true
		sim.waves=false
		var p=sim.pilots[0]
		p.pos=Vector2([400.,46.,754.,113.,130.,624.,54.,338.,120.,80.,475.,100.][take],819. if take in [1,3,8] else 656.)
		p.soul_start=0
		p.soul_arrival=53
		var course=Course.new(take%4,0)
		for k in 156:
			var steer=Vector2.ZERO
			if take in [4,5,9,10]:
				steer=Vector2.RIGHT.rotated(.034*k)*(1. if take in [4,9] else -1.)
				if k>=22 and k<70:steer=-steer
			var interrupt=[-1,-1,-1,-1,-1,-1,27,39,48,52,59,69][take]
			sim.advance([{"move":steer,"fire":false,"bomb":k==interrupt},{}])
			a.chest.home_age=(sim.tick-p.soul_arrival)*Duel.STEP if p.soul_start>=0 else 10.
			a.chest.handoff_age=p.soul_handoff
			flight_angle(a,course,p,k,take*1.26)
			sample_battle(60+take,k,a,skin,sim,.523+take*.446)
		a.free()

func sample_boundary():
	# The live charm takes a different arc if the outer lane is occupied
	# by a wall. Exercise intermediate paths, including both steering signs.
	# Keep the original front-facing samples for the freely rotated viewer
	# and repeat the same paths with the actual rear combat orientation.
	for pass_id in 24:
		var take=pass_id%12
		var a=Actor.new(1)
		root.add_child(a)
		if pass_id>=12:a.rotation.y=PI
		var skin=a.body.find_child("Costume0",true,false).skin
		var sim=Duel.new(1,0,1,1209+take)
		var course=Course.new(take%4,0)
		sim.practice=true
		sim.waves=false
		var player=sim.pilots[0]
		player.pos.x=[46.,68.,92.,108.,124.,142.,159.,217.,219.,754.,382.,172.][take]
		if take==11:player.pos.y=227.
		for k in 120:
			var steering=Vector2.ZERO
			if take==10:
				steering=Vector2.LEFT.rotated(.27*sin(.07*k))
				if k>=49 and k<93:steering=-steering
			if take==11:
				steering=Vector2.RIGHT if k<69 else Vector2.LEFT
			sim.advance([{"move":steering,"bomb":k==3},{}])
			if pass_id>=12:flight_angle(a,course,player,k,.76*take)
			sample_battle(30+pass_id,k,a,skin,sim,.16+take*.78)
		a.free()

func sample_turns():
	for take in 4:
		var a=Actor.new(1)
		root.add_child(a)
		var skin=a.body.find_child("Costume0",true,false).skin
		var sim=Duel.new(1,0,1,8028+19*take)
		sim.practice=true
		sim.waves=false
		var player=sim.pilots[0]
		var direction=Vector2.RIGHT
		var rng=RandomNumberGenerator.new()
		rng.seed=6712+317*take
		for k in 600:
			if k%(11+take*3)==0:direction=Vector2.RIGHT.rotated(rng.randf_range(.0,TAU))
			if k%53==3:direction=-direction
			if take==1:direction=Vector2(-1. if k%49<24 else 1.,.55*cos(k*.19)).normalized()
			if take==2:direction=Vector2.UP.rotated(.077*k)
			var goal=[95,128,234,79][take]
			var hold=k%(goal+32)<goal
			var blast=(take==0 and k%131==89) or (take==2 and k%230==12) or (take==3 and k%205==87)
			if k in [136+take,354+take,512+take]:sim._hurt(player,1,Duel.ORB)
			sim.advance([{"move":direction,"hold":hold,"bomb":blast},{}])
			sample_battle(11+take,k,a,skin,sim,2.17*take+.703)
		a.free()

func sample_battle(mode,k,a,skin,sim,offset):
	a.chest.to_field=true
	a.duel_pose(k/60.+offset,sim.pilots[0],sim.pieces,1./60.,sim.tick)
	if k%(60/rate)==0:sample(mode,k/60.,a,skin,a.canopy,a.canopy.get_blend_shape_value(0),a.prop.visible)


func sample_portrait():
	# Selection can happen at any phase of the lobby wind. Interrupt
	# the sleeve when it is at its highest and again on the way down.
	for take in 5:
		var l=Portrait.new(0,1)
		root.add_child(l)
		l.clock=[.0,4.18,2.37,6.1,13.9][take]
		var a=l.actor
		var skin=a.body.find_child("Costume0",true,false).skin
		var cancel=[-1,-1,202,338,665][take]
		for k in (960 if cancel==-1 else cancel+276):
			if cancel==k:l.demo_age=.0
			l.update_pose(1./60.)
			if k%(60/rate)!=0 or (cancel>0 and k<cancel-32):continue
			if a.prop.visible:
				sample(15+take,k/60.,a,skin,a.canopy,a.canopy.get_blend_shape_value(0),true)
			else:
				var fan=l.demo_effect.fan.find_children("*","MeshInstance3D",true,false)[0]
				sample(15+take,k/60.,a,skin,fan,fan.get_blend_shape_value(0),fan.is_visible_in_tree())
		l.free()
