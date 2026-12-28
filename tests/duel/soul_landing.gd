extends SceneTree
## Test the actual moving props in both lanes, including a bomb that
## starts exactly on the scheduled impact and silent replay jumps.
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Battle=preload("res://rift/presentation/battle.gd")
const Tape=preload("res://rift/game/tape.gd")
const WAIT={"fire":false}
const X={"fire":false,"bomb":true}
var faults=0
var checks=0
var sounds=[]

func _initialize():run.call_deferred()

func check(ok,label):
	checks+=1
	if ok:return
	faults+=1
	if faults<10:printerr("FAIL ",label)

func hearing(kind,side,_pos,_info):
	if kind==&"soul_home":sounds.append(side)

func check_pendant(a):
	var box=a.chest
	var relative=box.FIELD.transposed()*a.basis.orthonormalized()*(a.pivot.transform*box.case_.position-Vector3.UP*1.10)
	check(absf(box.height-box.LOCKED)<.001 and box.height<.25,"sealed charm stays small")
	check(relative.x>-.48 and relative.x<-.19 and absf(relative.y)<.37,"charm follows the sash outside the core")
	check(box.hook.distance_to(box.knee)<.21,"short cord at the hip")
	check(box.intake==.0 and box.soul_light==.0,"no light or open seam at rest")

func check_glow(a,reduced):
	var box=a.chest
	check(box.height>2.*box.LOCKED and box.height<.62,"intake enlarges only to pendant scale")
	check(box.soul_light>(.50 if reduced else .88) and box.soul_light<=(.59 if reduced else 1.),"cool flash peaks at contact")
	check(box.case_.get_instance_shader_parameter("catch_fire")==box.soul_light,"wood receives the flash")
	check(is_equal_approx(a.face.material_override.get_shader_parameter("soul_light"),box.soul_light),"light reaches the sleeve")

func add_pair(g):
	for side in 2:
		var pt=Vector2(326.+side*28.,323.-side*20.)
		var spirit=g.make(side,D.FOE,pt)
		spirit.variant=2+side
		var shot=g.make(side,D.SHOT,pt)
		shot.style=R.BRIDE

func run():
	var g=D.new(R.BRIDE,R.BRIDE,1,3409)
	g.waves=false
	g.cue.connect(hearing)
	var tape=Tape.new(g)
	var battle=Battle.new(g,1)
	root.add_child(battle)
	add_pair(g)
	var arrival=0
	var second=0
	var before=Vector3.ZERO
	var last_size=.0
	var locks=[]
	for i in 135:
		var left={"move":Vector2.LEFT,"fire":false} if i<43 else WAIT
		var right={"move":Vector2.RIGHT,"fire":false} if i<43 else WAIT
		if arrival and g.tick+1==arrival:left=X
		tape.record(g,left,right,g.time)
		g.advance([left,right])
		battle.present(D.STEP)
		arrival=g.pilots[0].soul_arrival
		second=g.pilots[1].soul_arrival
		for side in 2:
			var s=battle.souls[side]
			var a=battle.actors[side]
			var box=a.chest
			if i==0:check_pendant(a)
			if s.visible:
				check(s.tip.x>=-4. and s.tip.x<=4. and s.tip.is_finite(),"lane bounds")
				check(box.untie==.0 and box.gate==.0 and not box.guests.visible,"admit one soul without releasing the wedding")
			if side==0 and g.tick==arrival-1:
				before=box.case_.position
				last_size=box.height
			if side==0 and g.tick==arrival:
				check(not s.visible and box.answer==.0 and box.rattle==.0,"X pre-empts the knock")
				check(box.case_.position.distance_to(before)<.17 and box.height>.35,"no teleport into dress")
			if side==0 and g.tick>=arrival and g.tick<arrival+23:
				check(box.height+.001>=last_size,"no second wind-up on an interrupted catch")
				last_size=box.height
			if side==0 and g.tick==arrival+33:
				check(box.height>1.8 and box.gate>.99 and box.soul_light==.0,"the procession takes over at full size")
			if side==1 and g.tick==second:
				check_glow(a,false)
				var opening=a.transform*a.pivot.transform*box.mouth
				check((s.transform*s.tip).distance_to(opening)<.0001 and box.intake>.99,"wisp goes through the open lid")
				check(s.destination.x<3.88,"divider safe")
				locks.append(s.destination)
			if side==1 and g.tick==second+3:
				check(box.answer>.98 and box.rattle>.98 and not box.guests.visible,"reply on right lane only")
			if side==1 and g.tick==second+21:
				check(box.soul_light==.0 and box.LOCKED<box.height and box.height<box.RECEIVE,"glow fades before it settles")
			if side==1 and g.tick==second+36:check_pendant(a)
		if i%19==0:await process_frame
	check(g.pilots[0].bombs_cast==1 and sounds==[1],"no left knock while opening")
	check(not battle.souls[1].visible and not battle.souls[0].visible,"all effects released")
	for reduced in [false,true]:
		battle.reduced=reduced
		for step in [0,arrival-1,arrival,second,second+3,second+37,second,0]:
			tape.seek(g,step)
			battle.jump_to(g.time)
			var right=battle.souls[1]
			var box=battle.actors[1].chest
			if step==0 or step==second+37:
				check(not right.visible and box.answer==.0,"no stale echo on seek")
				check_pendant(battle.actors[1])
			if step==arrival-1:
				check(battle.souls[0].visible and battle.souls[0].destination.x> -3.97,"left cuff clears the wall")
			if step==second:
				check_glow(battle.actors[1],reduced)
				check(right.visible and right.destination.distance_to(right.tip)<.0001,"restored contact")
				var actor=battle.actors[1]
				var target=actor.transform*actor.pivot.transform*box.mouth
				check((right.transform*right.tip).distance_to(target)<.0001 and box.intake>.99,"restored opening in 3D")
				# Reduced flight has intentionally less travel along the view ray.
				var delta=right.destination-locks[0]
				check(Vector2(delta.x,delta.y).length()<.05,"under five screen pixels of pose variation")
			if step==second+3:
				check(absf(box.answer-(.58 if reduced else 1.))<.01,"reduced glint")
			check(sounds==[1],"seek is silent")
			await process_frame
	battle.free()
	await process_frame
	print("Soul landing ",checks," checks, ",faults," failures")
	quit(1 if faults else 0)
