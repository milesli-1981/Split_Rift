extends SceneTree
## Test distinct silhouettes, the two contacts and interruption of the long
## portraits. The selected hero and gameplay clock are intentionally absent.
const Lobby=preload("res://rift/presentation/lobby.gd")
const Viewer=preload("res://rift/presentation/study.gd")
const R=preload("res://rift/game/roster.gd")
var checks=0
var failures=0
var palm_error=.0
var heel_error=.0
var peak_angle=.0
var peak_jump=.0
var last={}
var total=0
func _initialize():run.call_deferred()
func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		if failures<7:printerr("FAIL ",msg)
func verify(a,t):
	total+=1
	var id=a.hero
	if id==0:
		var left=a.place("bone_34").distance_to(Vector3(.017,.097,.158))
		var right=a.place("bone_38").distance_to(Vector3(-.023,.098,-.197))
		heel_error=maxf(heel_error,maxf(left,right))
	if id==1:
		var hand=a.rig.get_bone_global_pose(a.index["RightHand"])
		var q=hand.basis*a.rest["RightHand"].basis.inverse()
		var center=a.place("RightHand")+q*a.Grip.GRIP
		var axis=a.prop.basis.y.normalized()
		var gap=center.distance_to(a.prop.position-axis*a.Grip.HUB)
		if a.tow.slip<.000001 and a.tow.free<.000001:
			check(axis.dot(q*a.Grip.SHAFT)>.99995,"handle direction in the hand")
			palm_error=maxf(palm_error,gap)
		else:
			check(gap<1.38 and gap>.0,"free canopy remains within recall")
		check(a.face.get_blend_shape_count()==1 and abs(a.blink-a.face.get_blend_shape_value(0))<.0001,"eyelids")
	for key in (["bone_9","bone_22"] if id==0 else ["LeftHand","RightHand"]):
		var current=a.rig.get_bone_global_pose(a.index[key])
		check(current.is_finite(),"finite")
		if last.has(key):
			var theta=rad_to_deg(last[key].basis.get_rotation_quaternion().angle_to(current.basis.get_rotation_quaternion()))
			var travel=last[key].origin.distance_to(current.origin)
			peak_jump=maxf(peak_jump,travel)
			peak_angle=maxf(peak_angle,theta)
			check(theta<16.2 and travel<.178,"wrist %s, frame %s, angle %s, step %s"%[key,t,theta,travel])
		last[key]=current

func run():
	var lobby=Lobby.new(0,0)
	root.add_child(lobby)
	for id in 6:
		lobby.pick(id)
		var actor=lobby.actor
		var frames=roundi(actor.Repose.DURATIONS[id]*60)
		var seen=[false,false,false,false,false]
		var peak=.0
		last.clear()
		for k in frames+3:
			lobby.update_pose(1./60.)
			peak=maxf(peak,actor.tow.gaze if id==1 else actor.repose.gaze.length())
			if id>1:continue
			verify(actor,k)
			if id==0:
				if k==157:seen[0]=actor.place("bone_25").distance_to(actor.repose.beard(actor))<.085
				if k==596:seen[1]=actor.repose.plume and actor.repose.plume.visible
				if k==683:seen[2]=actor.repose.plume.position.y>actor.place("bone_5").y+.24
				if k==855:seen[3]=not actor.repose.plume.visible
				if k==931:seen[4]=actor.place("bone_22").z<-.164
			else:
				var gap=actor.prop.position.distance_to(actor.tow.grip_center)
				if k==60:seen[0]=actor.blink>.94 and actor.tow.slip>.99 and gap>.1
				if k==110:seen[1]=gap>.47 and actor.tow.free>.98
				if k==183:seen[2]=gap<.0001 and actor.tow.reel>.94
				if k==231:seen[3]=actor.tow.shoulder>.93 and actor.tow.chase<.54
				if k==366:seen[4]=actor.tow.drop>.92 and actor.tow.settle>.95
		if id<2:check(not seen.has(false),str(id," beats ",seen))
		check(peak>.263,str("secondary performance ",id))
	var viewer=Viewer.new(0,1)
	root.add_child(viewer)
	for id in [0,1]:
		viewer.pick(id)
		viewer.select(0)
		var a=viewer.actor
		var pos=[]
		for i in a.rig.get_bone_count():pos.append(a.rig.get_bone_global_pose(i))
		viewer.seek(viewer.duration-1./60.)
		var worst=.0
		for i in pos.size():
			worst=maxf(worst,pos[i].origin.distance_to(a.rig.get_bone_global_pose(i).origin))
		print("Loop displacement ",id,": ",worst)
		check(worst<.025,"loop")
		for k in ([61,122,171,208,352] if id==1 else [121,208,352,581,673]):
			lobby.pick(id)
			last.clear()
			# Keep the recovery budget after the longer one-tier guard.
			# Also check the airborne interval and that the solid umbrella
			# is already back in her hand before idle motion resumes.
			var length=280+(ceili(a.Grip.LINGER*60.) if id==R.BRIDE else 0)
			var airborne=0
			for n in k+length:
				if n==k:lobby.demo_age=.0
				lobby.update_pose(1./60.)
				if n>=k-5:verify(lobby.actor,n)
				if id==R.BRIDE and n>=k:
					var flying=lobby.demo_effect.orbits[0].is_visible_in_tree()
					check(lobby.actor.prop.visible!=flying,"one solid paper canopy")
					if flying:
						airborne+=1
						check(lobby.rest_mix<.001,"no idle motion before the catch")
			if id==R.BRIDE:
				check(absf(airborne-60.*(.5+R.PARASOL_SECONDS[1]))<=1.,"complete airborne interval")
				check(lobby.actor.prop.visible,"umbrella returned")
			check(lobby.rest_mix>.64,"resume hero %s after interruption at %s"%[id,k])
	viewer.free()
	lobby.free()
	check(heel_error<.001,"feet")
	check(palm_error<.0001,"grip")
	print("Portrait frames ",total," peak wrist deg ",peak_angle,", max step ",peak_jump," m, heels ",heel_error," m, grip ",palm_error," m")
	print("Portrait: ",checks," checks; ",failures," failed")
	quit(2 if failures>0 else 0)
