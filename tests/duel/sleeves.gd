extends SceneTree
## Visual regression coverage for a cloth-specific failure mode. Check the
## same 154 points in normal playback, reverse scrubbing and half speed.
const Studio=preload("res://rift/presentation/study.gd")
var failures=0
var peak_position=.0
var peak_turn=.0
var sampled=0

func _initialize():run.call_deferred()

func check(view,source):
	for side in 2:
		var sleeve=view.actor.sleeves[side]
		for i in sleeve.joints:
			var a:Transform3D=view.actor.rig.get_bone_global_pose(i)
			var b:Transform3D=source.actor.rig.get_bone_global_pose(i)
			peak_position=maxf(peak_position,a.origin.distance_to(b.origin))
			peak_turn=maxf(peak_turn,a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()))
			if not a.is_finite() or not b.is_finite():failures+=1
			sampled+=1

func compare_tracks(hero):
	var view=Studio.new(1,hero)
	var source=Studio.new(1,hero,false,true,false)
	root.add_child(view)
	root.add_child(source)
	# Check that switching between the two equally sized lattices does
	# not leave the other character's cached material points attached.
	view.pick(Studio.R.QIN if hero==Studio.R.BRIDE else Studio.R.BRIDE)
	view.pick(hero)
	if view.tracks.size()!=12 or view.actor.sleeves.size()!=2 or not source.tracks.is_empty():
		printerr("Missing showcase sleeve tracks or live solver for ",hero)
		failures+=1
		source.free()
		view.free()
		return
	for mode in 6:
		source.select(mode)
		view.select(mode)
		var count=ceili(view.duration*60.)
		for i in count:
			var t=i/60.
			source.seek(t)
			view.seek(t)
			check(view,source)
			if i%19==3:
				view.seek(fposmod(t+1.317,view.duration))
				view.seek(t)
				check(view,source)
				view.point((i/19)%4)
				check(view,source)
		if mode==0:
			view.seek(view.duration)
			source.select(0)
			check(view,source)
	var drift=.0
	# Half-speed interpolation must not advance the state of either sheet.
	source.select(2)
	view.select(2)
	for i in 560:
		source.seek(i/120.)
		if i%2==0:
			view.seek(i/120.)
			for j in 2:
				for k in view.actor.sleeves[j].joints:
					var d=view.actor.rig.get_bone_global_pose(k).origin.distance_to(source.actor.rig.get_bone_global_pose(k).origin)
					drift=maxf(drift,d)
	print("Sleeve pose checks for ",hero," cumulative ",sampled," peak position (m) ",peak_position," angular error ",peak_turn," substep drift ",drift)
	if peak_position>.0006 or peak_turn>.008 or drift>.0006:failures+=1
	for s in [source,view]:s.free()

func stop_response(hero):
	# Two identical poses in identical wind. Move one forward by 15 cm
	# over ten frames, then stop. Measure the skin bones in figure space
	# so a rigid strip would yield zero separation along the whole edge.
	var view=Studio.new(1,hero)
	root.add_child(view)
	view.select(0)
	view.seek(.42)
	var a=view.actor
	var start=a.pivot.position
	var reference=PackedFloat32Array()
	var hem_lag=[]
	var decay=[]
	for take in 2:
		for panel in a.sleeves:panel.clock=-100.
		for frame in range(-120,91):
			a.pivot.position=start+Vector3.FORWARD*(.15*take*smoothstep(0.,10.,float(frame)))
			a.relax_sleeves(frame/60.+10.)
			if frame<0:continue
			for side in 2:
				var panel=a.sleeves[side]
				var offset=PackedFloat32Array()
				for row in [0,2,9]:
					var joint=panel.joints[row*panel.COLS+4]
					var pos=a.rig.get_bone_global_pose(joint).origin
					if not pos.is_finite():failures+=1
					if take==0:reference.append(pos.z)
					else:offset.append(pos.z-reference[6*frame+3*side+offset.size()])
				if take==0:continue
				if absf(offset[0])>.0002:failures+=1
				if frame==10:
					hem_lag.append(offset[2])
					if offset[2]<.055 or offset[2]>.19 or offset[2]-offset[1]<.035:failures+=1
				if frame==90:
					decay.append(offset[2])
					if absf(offset[2])>.018:failures+=1
	print("Stop response ",hero," hem lag (m) ",hem_lag," residual after 80 frames ",decay)
	view.free()

func run():
	for hero in [Studio.R.BRIDE,Studio.R.QIN]:
		compare_tracks(hero)
		stop_response(hero)
	quit(1 if failures else 0)
