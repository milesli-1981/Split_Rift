extends SceneTree
## The golden figure in 一剑当年 has its own perspective rig. Test the
## meshes and the uniforms actually posed by the game, including seeks.
const Actor=preload("res://rift/presentation/prime_actor.gd")
const M=preload("res://rift/presentation/prime_motion.gd")
const Duel=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const RATE=1000.
var actor:Actor
var errors=0
var checks=0
var max_bend=0.
var roll_low=INF
var roll_high=-INF
var last_fist:Basis
var last_palm:Vector3
var last_x=-INF

func check(ok:bool,what:String,t:float):
	checks+=1
	if ok:return
	errors+=1
	if errors<9:printerr("FAIL ",what," at ",t)

func _initialize():run.call_deferred()

func check_fist():
	# The thumbnail is on the inside of the right fist and the heel of
	# the hand must still cover the liner joint after a model rebuild.
	var mesh:Mesh=actor.pieces.Grip.mesh
	var nail=INF
	var mirrored=INF
	var heel=INF
	for p in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		nail=minf(nail,p.distance_to(Vector3(10,8,31.7)))
		mirrored=minf(mirrored,p.distance_to(Vector3(-10,8,31.7)))
		heel=minf(heel,p.distance_to(M.WRIST+Vector3.FORWARD*16.4))
	check(nail<1. and mirrored>4.,"thumb on inside of right fist",0.)
	check(heel<1.,"wrist geometry aligned with pivot",0.)

func sample(k:int):
	var t=k/RATE
	actor.pose(t,false)
	var hand=actor.hand
	var s:Vector3=actor.right.get_shader_parameter("shoulder")
	var e:Vector3=actor.right.get_shader_parameter("elbow")
	var w:Vector3=actor.right.get_shader_parameter("wrist")
	var cuff:Transform3D=actor.pieces.Liner.transform
	var fore=e.direction_to(w)
	var upper=s.direction_to(e)
	var bend=rad_to_deg(fore.angle_to(w.direction_to(hand.origin)))
	var elbow=rad_to_deg(upper.angle_to(fore))
	var thumb=hand.basis.y.slide(fore).normalized()
	var neutral=(s-e).slide(fore).normalized()
	var roll=rad_to_deg(thumb.signed_angle_to(neutral,fore))
	max_bend=maxf(max_bend,bend)
	roll_low=minf(roll_low,roll)
	roll_high=maxf(roll_high,roll)
	check(hand.is_finite() and absf(hand.basis.determinant()-1.)<.001,"right-handed grip",t)
	check(actor.pieces.Grip.transform==hand and actor.pieces.Longsword.transform==hand,"handle locked to fist",t)
	check(absf(s.distance_to(e)-M.UPPER)<.01 and absf(e.distance_to(w)-M.FORE)<.01,"arm lengths",t)
	check(w.distance_to(hand*M.WRIST)<.01 and cuff.origin.distance_to(w)<.01,"joint seated",t)
	check(fore.dot(cuff.basis.z)>.9999 and cuff.basis.x.dot(hand.basis.x)>.9999,"no twist at cuff",t)
	check(elbow>9. and elbow<115. and roll>-55. and roll<72.,"elbow and thumb limits",t)
	check(bend<28. and (t<1.03 or bend<16.),"wrist follows cut",t)
	if k>0:
		check(last_palm.angle_to(hand.basis.x)<.024,"palm continuity",t)
		check(last_fist.get_rotation_quaternion().angle_to(hand.basis.get_rotation_quaternion())<.025,"grip continuity",t)
	last_fist=hand.basis
	last_palm=hand.basis.x
	if k>=810 and k<=942:
		var tip=M.project(actor.tip)
		check(tip.x>last_x and (k!=810 or tip.x<0.) and (k!=942 or tip.x>800.),"single full-width pass",t)
		check(tip.distance_to(M.project(hand.origin))>100.,"blade readable from play camera",t)
		check(actor.right.get_shader_parameter("take_up")>80.,"cuff clears pommel",t)
		last_x=tip.x
		if tip.x>=0. and tip.x<=800.:
			var hit=M.passage(tip.x)
			check(absf(hit.x-t)<.00001 and absf(hit.y-tip.y)<.04,"wave attached to point",t)

func contact():
	var t=Duel.CONTACT[R.SWORD]*Duel.STEP
	check(is_equal_approx(t,M.HIT),"gameplay contact",t)
	actor.pose(t,false)
	var original=actor.hand
	# Find a real cutting edge on the imported blade. Never assume vertex
	# order, and reject a blade striking flat even if the hilt is attached.
	var edge=Vector3.ZERO
	var mesh:Mesh=actor.pieces.Longsword.mesh
	for p in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(p.y-124.)>.2:continue
		var radial=Vector3(p.x,0,p.z)
		if radial.length_squared()>edge.length_squared():edge=radial
	var point=Vector3.UP*M.LENGTH
	var travel=M.grip(t+.002)*point-M.grip(t-.002)*point
	var sweep=travel.slide(original.basis.y).normalized()
	check(edge.length()>13. and absf(sweep.dot(original.basis*edge.normalized()))>.975,"cut with the edge",t)
	# Integer columns almost always fall between cached time samples.
	for x in 801:
		var hit=M.passage(x)
		var projected=M.project(M.grip(hit.x)*point)
		check(projected.distance_to(Vector2(x,hit.y))<.04,"interpolated tip",hit.x)
	for position in [1.69,.68,2.18,.816,.0,1.05]:
		actor.pose(position,false)
		actor.pose(t,true)
		check(actor.hand==original and actor.tip==original*point,"same stroke after rewind or reduced effects",t)
		var flight:Vector4=actor.wake.paint.get_shader_parameter("flight")
		check(Vector2(flight.z,flight.w).distance_to(M.project(original.origin))<.01,"trail leaves fist clear",t)

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	actor=Actor.new()
	root.add_child(actor)
	check_fist()
	for k in 2241:sample(k)
	contact()
	actor.free()
	print("Prime ",checks," checks, ",errors," failures. Wrist %.2f deg max, forearm roll [%.2f, %.2f]"%[max_bend,roll_low,roll_high])
	quit(1 if errors else 0)
