extends SceneTree
## Sample the actual hand and forearm poses, including fingers under prop load.
## godot --headless --path . --script tests/duel/bridal_hands.gd -- --test
const Studio=preload("res://rift/presentation/study.gd")
const R=preload("res://rift/game/roster.gd")
const DIGITS=["Thumb","Index","Middle","Ring","Pinky"]
var failed=0

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
	if ok:return
	printerr("FAIL ",label)
	failed+=1

# Measurements in the wrist frame exclude the dance and the camera.
func tips(a,hand:String)->PackedVector3Array:
	var local:Basis=a.changes[hand].transposed()
	var root_pos=a.place(hand)
	var result=PackedVector3Array()
	for digit in DIGITS:
		result.append(local*(a.place(hand+digit+"4")-root_pos))
	return result

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	var scene=Studio.new(1,R.BRIDE)
	root.add_child(scene)
	scene.point(-1)
	check(scene.view==scene.VEIL and scene.lens_count()==6,"makeup and veil lens via Q")
	scene.point(scene.HANDS)
	var camera=scene.stage.camera
	var framed=true
	var a=scene.actor
	var frames=0
	var bend=[.0,.0]
	var speed=[.0,.0]
	var tip_step=[.0,.0]
	var grip_motion=[.0,.0,.0,.0,.0]
	var hold:PackedVector3Array
	var gap=.0
	var opening=.0
	var turn_back=.0
	for take in 6:
		scene.select(take)
		var last=[{},{}]
		for k in roundi(scene.duration*60.):
			scene.seek(k/60.)
			frames+=1
			for side in 2:
				var name_="Left" if side==0 else "Right"
				var hand=name_+"Hand"
				var palm:Basis=a.changes[hand]
				var ray=a.place(hand)-a.place(name_+"ForeArm")
				var angle=rad_to_deg(ray.angle_to(palm.x if side==0 else -palm.x))
				bend[side]=maxf(angle,bend[side])
				var points=tips(a,hand)
				# In the 16:9 interface, keep fingertips off the timeline and
				# side controls. The throw is framed on the gripping hand.
				if side==(1 if take==2 else 0):
					var wrist=a.place(hand)
					for p in points:
						var delta=camera.basis.transposed()*(a.pivot.to_global(wrist+palm*p)-camera.position)
						var uv=Vector2(.5+delta.x*.5625/camera.size,.5-delta.y/camera.size)
						if uv.x<.13 or uv.x>.84 or uv.y<.115 or uv.y>.81:framed=false
				var turn=palm.get_rotation_quaternion()
				if k>0:
					speed[side]=maxf(speed[side],rad_to_deg(turn.angle_to(last[side].turn)))
					for f in 5:
						tip_step[side]=maxf(tip_step[side],points[f].distance_to(last[side].tips[f]))
				last[side]={"turn":turn,"tips":points}
				if take==0:
					if side==1:
						if k==0:hold=points
						if a.tow.loose<.00001:
							for f in 5:
								grip_motion[f]=maxf(grip_motion[f],hold[f].distance_to(points[f]))
						if k==110:gap=points[0].distance_to(points[2])
						if k==182:check(a.prop.position.distance_to(a.tow.grip_center)<.0001 and points[0].distance_to(points[2])>.1,"catch lands in an open palm")
						if k==198:turn_back=points[2].distance_to(hold[2])
				if take==2 and side==1:opening=maxf(opening,points[0].distance_to(points[2]))
	check(gap>.068 and turn_back<.003,"palm opens for the wandering handle and closes on its return")
	check(grip_motion[1]>.004 and grip_motion[4]>.003,"outside fingers regrip")
	check(grip_motion[2]<.003 and grip_motion[3]<.003,"handle stays seated")
	check(opening>.083 and opening<.12,"space for returning shaft without splaying")
	check(bend[0]<51. and bend[1]<56.,"wrist flexion across all six takes")
	check(maxf(speed[0],speed[1])<11.5,"continuous rotation")
	check(maxf(tip_step[0],tip_step[1])<.009,"no jump at release and catch")
	check(framed,"selected hand stays within the unobstructed frame")
	scene.zoom=1.85
	scene.select(2)
	scene.seek(1.743)
	var focus=a.position
	scene.seek(4.035)
	scene.seek(1.743)
	check(a.position.is_equal_approx(focus),"zoomed composition after backwards scrub")
	scene.pick(R.SWORD)
	check(scene.view==0 and scene.lens_count()==4,"leave hand lens on character switch")
	print("Bridal hands ",frames," poses. Flexion ",bend," deg, rotation ",speed," deg/frame, tip travel ",tip_step," m/frame, aperture ",opening," m. Errors ",failed)
	scene.free()
	quit(1 if failed else 0)
