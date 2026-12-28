extends SceneTree
## Regression test for the actual skinned hand and robe, in metres. Use
## rest-space landmarks instead of exported indices (mesh import can reorder).
const Actor=preload("res://rift/presentation/fighter.gd")
const D=preload("res://rift/game/duel.gd")
const LANDMARKS=[
	# Left fist and the triangle on the back of the tunic at belt height.
	Vector3(731.565,1517.802,15.968),Vector3(45.148,1200.612,-94.677),
	Vector3(7.351,1199.312,-103.460),Vector3(2.052,1238.799,-86.870),
	# Contact as the right palm cradles the relaxed left hand.
	Vector3(-731.637,1514.739,-32.748),Vector3(845.330,1494.237,-22.443),
	# Opposing surfaces of the left middle finger and thumb.
	Vector3(824.575,1506.399,12.221),Vector3(764.234,1471.507,91.853),
	# Opposing surfaces of the right ring finger and thumb.
	Vector3(-800.974,1519.039,-9.326),Vector3(-749.010,1494.578,99.348)]
var actor
var marks=[]
var tests=0
var errors=0
var minimum=INF
var maximum=-INF

func _initialize():run.call_deferred()

func check(ok,label):
	tests+=1
	if not ok:
		errors+=1
		if errors<=8:printerr("FAIL ",label)

func landmarks():
	var costume=actor.body.find_child("Costume0",true,false)
	var arrays=costume.mesh.surface_get_arrays(0)
	var positions=arrays[Mesh.ARRAY_VERTEX]
	var skin=costume.skin
	check(skin.get_bind_count()==70,"two articulated hands")
	for mm in LANDMARKS:
		var id=-1
		var nearest=INF
		for i in positions.size():
			var distance=positions[i].distance_squared_to(mm*.001)
			if distance>=nearest:continue
			id=i
			nearest=distance
		check(nearest<.0003**2,"landmark "+str(mm))
		var bones=[]
		for j in 4:
			var weight=arrays[Mesh.ARRAY_WEIGHTS][4*id+j]
			if weight<.000001:continue
			var bind=arrays[Mesh.ARRAY_BONES][4*id+j]
			var name_=skin.get_bind_name(bind)
			bones.append([actor.index[name_],skin.get_bind_pose(bind)*positions[id],weight])
		marks.append(bones)

func point(i)->Vector3:
	var q=Vector3.ZERO
	for bind in marks[i]:
		q+=(actor.rig.get_bone_global_pose(bind[0])*bind[1])*bind[2]
	return q

func measure(k,joined,closed,casting):
	actor.rig.force_update_all_bone_transforms()
	var n=Plane(point(1),point(2),point(3))
	var gap=-n.distance_to(point(0))/n.normal.z
	minimum=minf(minimum,gap)
	maximum=maxf(maximum,gap)
	check(gap>-.0005 and gap<.004,"cloth at %d, %.3f mm"%[k,gap*1000.])
	if joined:
		check(point(4).distance_to(point(5))<.006,"two hands at rest")
	if closed:
		check(point(6).distance_to(point(7))<.006,"thumb closes the left fist")
	if casting:
		check(point(8).distance_to(point(9))<.006,"thumb on right ring finger")
		var x=actor.sign_hand.tip(actor,1)
		var y=actor.sign_hand.tip(actor,2)
		var reach=actor.place("JueMiddle0").direction_to(y)
		var out=(x-y).slide(reach).length()
		check(out>.009 and out<.024,"paired sword fingers")
		check(actor.place("JueIndex0").distance_to(x)>.098,"straight index")
		check(actor.place("JueMiddle0").distance_to(y)>.108,"straight middle")
		var axis=Vector3.UP if k<40 else Vector3.BACK
		check(reach.dot(axis)>.96,"lift then point")

func run():
	actor=Actor.new(0)
	root.add_child(actor)
	landmarks()
	for take in 4:
		for k in 185:
			var t=k*D.STEP
			var drive=Vector2.from_angle(t*3.72) if take>0 else Vector2.ZERO
			var charge=1. if take==2 and t<1. else .0
			var release=t-1. if take==2 and t>=1. else 10.
			var blast=t if take<2 else 10.
			actor.pose(t+.69,drive,charge,release,.0,.0,blast,D.STEP)
			var resting=(take==3 or (take<2 and k>=108))
			var seal=take<2 and ((k>=28 and k<=38) or (k>=54 and k<=59))
			measure(k,resting,seal or (take==2 and k>=29 and k<68),seal)
	actor.free()
	# Include the fractional samples where the idle wrist stops bending
	# as the hand settles behind the belt. Also cover the movement viewer
	# which can scrub through a gesture in either direction.
	var watch=preload("res://rift/presentation/study.gd").new(0,0,false,true,false)
	root.add_child(watch)
	actor=watch.actor
	marks.clear()
	landmarks()
	var samples=0
	for take in watch.ACTIONS.size():
		watch.select(take)
		for k in ceili(watch.duration*120.):
			watch.seek(k/120.)
			var belt=actor._belt_frame(actor.place("bone_0"))
			var wrist_gap=actor.place("bone_22").distance_to(belt*Vector3(-.093,.022,-.0912))
			measure(k,wrist_gap<.0001,wrist_gap>.325,false)
			samples+=1
	watch.free()
	print("Movement viewer ",samples," samples at 120 Hz")
	print("Sword hands ",tests," checks, ",errors," failures. Knuckle to robe (mm) ",minimum*1000.," to ",maximum*1000.)
	quit(2 if errors else 0)
