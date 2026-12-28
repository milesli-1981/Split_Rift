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

func run():
	var view=Studio.new(1,1)
	var source=Studio.new(1,1,false,true,false)
	root.add_child(view)
	root.add_child(source)
	if view.tracks.size()!=12 or view.actor.sleeves.size()!=2 or not source.tracks.is_empty():
		printerr("Missing showcase sleeve tracks or live solver")
		quit(2)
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
	print("Sleeve pose checks ",sampled," peak position (m) ",peak_position," angular error ",peak_turn," substep drift ",drift)
	if peak_position>.0006 or peak_turn>.008 or drift>.0006:failures+=1
	for s in [source,view]:s.free()
	quit(1 if failures else 0)
