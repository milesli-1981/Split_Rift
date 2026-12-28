extends SceneTree
## The real camera, rig and simulated ward share the same timeline here.
## Supply a capture callable from cloth_samples to check the skinned meshes.
const Arena=preload("res://rift/presentation/battle.gd")
const Duel=preload("res://rift/game/duel.gd")
const Artist=preload("res://rift/presentation/fighter.gd")
const R=preload("res://rift/game/roster.gd")

func _initialize():go.call_deferred()

func go():
	var faults=viewer()+exercise(root)
	quit(1 if faults else 0)

# Recheck the rim at the high points of the open parasol, in each
# fixed camera. The actual return mesh and its parent both move.
func viewer()->int:
	var faults=0
	var s=preload("res://rift/presentation/study.gd").new(1,R.BRIDE)
	root.add_child(s)
	s.clean=true
	var a=s.actor
	var flying=s.effect.fan.find_children("*","MeshInstance3D",true,false)[0]
	var paper:PackedVector3Array=a.canopy.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var margin=1.
	for angle in 4:
		s.point(angle)
		for beat in [[0,3.35],[0,1.89],[0,4.3],[0,5.02],[0,6.2],[2,3.63],[3,.9],[4,1.0]]:
			s.select(beat[0])
			s.seek(beat[1])
			var cloth=a.canopy if a.prop.visible else flying
			if not cloth.is_visible_in_tree():faults+=1
			var up=s.stage.camera.basis.y
			var axis=cloth.global_basis.transposed()*up
			var high=-INF
			for v in paper:high=maxf(high,axis.dot(v))
			var offset=up.dot(cloth.global_position-s.stage.origin)
			margin=minf(margin,.5-(offset+high)/s.stage.camera.size)
	s.select(0)
	# The grip detaches once, the two knocks leave the hinges shut,
	# then the rod lifts first. Scrubbing must reproduce the same pose.
	s.seek(.0)
	if a.prop.position.distance_to(a.tow.grip_center)>.0001:faults+=1
	s.seek(1.59)
	var hand=a.place("LeftHand")
	var charm=a.chest.case_.transform
	if a.tow.free<.99 or a.chest.prod<.92 or a.chest.gate>.0:faults+=1
	if a.prop.position.distance_to(a.tow.grip_center)<.47:faults+=1
	s.seek(3.04)
	if a.tow.slip>.01 or a.prop.position.distance_to(a.tow.grip_center)>.0001:faults+=1
	s.seek(3.55)
	if a.tow.lift<.98 or a.tow.chase>.13:faults+=1
	s.seek(1.59)
	if hand.distance_to(a.place("LeftHand"))>.0001 or not charm.is_equal_approx(a.chest.case_.transform):faults+=1
	if a.red_thread.visible:faults+=1
	for reduced in [false,true]:
		a.reduced=reduced
		s.select(3)
		s.seek(s.marker+.214)
		if a.chest.gate!=.0 or a.chest.untie<.3:faults+=1
		s.seek(s.marker+Duel.CONTACT[R.BRIDE]*Duel.STEP)
		var opened=a.chest.cover.transform
		if a.tow.bowed<.999 or a.chest.gate<.999 or a.chest.release<.999:faults+=1
		if not s.procession.visible or s.procession.count<1:faults+=1
		s.seek(s.marker+1.47)
		if a.chest.gate>.001 or a.chest.untie>.001:faults+=1
		s.seek(s.marker+Duel.CONTACT[R.BRIDE]*Duel.STEP)
		if not opened.is_equal_approx(a.chest.cover.transform):faults+=1
		s.seek(s.marker+1.9)
		if a.chest.float_out>.0 or a.chest.return_cord.visible:faults+=1
	if margin<.03:faults+=1
	print("Viewer rim margin ",snapped(margin*100.,.1),"%  gesture errors ",faults)
	s.free()
	return faults

static func exercise(tree:Node,capture:=Callable())->int:
	var faults=0
	var steps=0
	var throws=0
	var guards=0
	var turn=.0
	var peak=.0
	var where=""
	for take in 6:
		var lane=take%2
		var sim=Duel.new(1-lane,lane,1,913+take)
		sim.practice=true
		sim.waves=false
		var p=sim.pilots[lane]
		p.hp=20
		p.energy=30
		if take==2:p.pos=Vector2(465.,149.)
		var world=Arena.new(sim,1,take==3)
		tree.add_child(world)
		var a=world.actors[lane]
		var skin=a.body.find_child("Costume0",true,false).skin
		var last:Basis
		var last_id=-1
		var prior:Basis
		var count=0
		var n=[300,300,300,300,360,600][take]
		for k in n:
			var prep=[72,144,72,95,72,0][take]
			var hold=k<prep or (take==4 and k>=73 and k<197)
			var move=Vector2.ZERO
			match take:
				1:move=Vector2(-.82,-.41) if k>157 and k<210 else Vector2.RIGHT if k>=210 else Vector2.ZERO
				2:move=Vector2.RIGHT if k>=114 and k<143 else Vector2.LEFT if k>=143 and k<201 else Vector2.ZERO
				3:move=Vector2.UP.rotated(.058*k)
				4:move=Vector2.RIGHT if k%74<37 else Vector2.LEFT
			if take==3 and k==131:sim._hurt(p,1,Duel.ORB)
			var input=[{"fire":false},{"fire":false}]
			input[lane]={"hold":hold,"move":move,"bomb":(take==1 and k==181) or (take==4 and k==109),"fire":take==5 and k>256 and k<384}
			sim.advance(input)
			world.present(Duel.STEP)
			var meshes=int(a.prop.visible)
			var mesh=a.canopy
			var wrist=a.changes["LeftHand"]
			if k>0:turn=maxf(turn,rad_to_deg(wrist.get_rotation_quaternion().angle_to(prior.get_rotation_quaternion())))
			prior=wrist
			for q in sim.pieces:
				if q.side!=lane or q.kind!=Duel.FAN:continue
				var item=world.views[q.uid]
				var point=Arena.Realm.lane(lane,q.pos,-.29)
				if item.position.distance_to(point)>.0001 or item.pond.position.length()>.0001:
					print("FAIL ward left the intercept position ",take,"/",k)
					faults+=1
				if q.step==1 and q.fan_back():
					guards+=1
					if not item.pond.visible:faults+=1
				if not item.shell.visible:continue
				meshes+=1
				mesh=item.canopy
				var prop=item.part.global_transform
				var frame=prop.basis.orthonormalized()
				# On a point-blank cast the area can activate while the handle
				# is still clearing the fingers. Check only the hanging pose here.
				if q.step==1 and q.parasol_time()>=item.RELEASE_END and q.parasol_time()<.97:
					var ray=item.Undertow.FACE.z
					var offset=prop.origin-a.body.global_position
					var cos_view=frame.y.dot(ray)
					var lip=prop.basis.get_scale().y*(.216*cos_view+.264*sqrt(maxf(.0,1.-cos_view*cos_view)))
					if offset.slide(ray).length()<=3.1 and offset.dot(ray)+lip>-.49:
						print("FAIL low hem crossing ",take,"/",k)
						faults+=1
				if last_id!=q.uid:
					count+=1
					throws+=1
					if not prop.is_equal_approx(a.prop.global_transform):
						print("FAIL parasol launch ",take,"/",k," offset ",prop.origin.distance_to(a.prop.global_position))
						faults+=1
				else:
					var angle=rad_to_deg(frame.get_rotation_quaternion().angle_to(last.get_rotation_quaternion()))
					if angle>peak:
						peak=angle
						where=str([take,k,q.age])
				last_id=q.uid
				last=frame
			if meshes!=1:
				print("FAIL physical parasols ",meshes," ",take,"/",k)
				faults+=1
			if capture.is_valid():capture.call(20+take,k/60.,a,skin,mesh,mesh.get_blend_shape_value(0),true)
			steps+=1
		if count!=[1,1,1,1,2,0][take]:
			print("FAIL throw count ",take,"/",count)
			faults+=1
		world.free()
	if turn>16.1 or peak>20. or guards<60:faults+=1
	print("Live bride ",steps," frames, ",throws," throws, ",guards," post-return ward frames. Max turns ",turn," wrist, ",peak," canopy at ",where,". Errors ",faults)
	return faults
