extends SceneTree
## Check real stationary combat poses separately from the portrait loop.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Fighter=preload("res://rift/presentation/fighter.gd")
const Board=preload("res://rift/network/board.gd")
const Tape=preload("res://rift/game/tape.gd")
const STILL={"fire":false}
var checks=0
var errors=0

func check(ok,label):
	checks+=1
	if ok:return
	errors+=1
	if errors<14:printerr("FAIL ",label)

func _initialize():run.call_deferred()

func run():
	for hero in 6:
		var a=Fighter.new(hero)
		root.add_child(a)
		for side in 2:exercise(a,hero,side)
		a.free()
	playback()
	print("Combat idle ",checks," checks, ",errors," errors")
	quit(int(errors>0))

func exercise(a,hero,side):
	var sim=D.new(hero,hero,1,907)
	sim.waves=false
	var p=sim.pilots[side]
	var cmds=[STILL,STILL]
	var fire=side==1
	cmds[side]={"move":Vector2.LEFT,"fire":fire}
	for k in 25:sim.advance(cmds)
	check(p.rest_ticks==0 and not Board.snapshot(sim,true,side).me.has("idle"),"flight")
	var anchor=p.pos
	var head="bone_5" if hero==R.SWORD else "Head"
	var clock=92.731
	cmds[side]={"fire":fire}
	for k in D.IDLE_LEAD:sim.advance(cmds)
	check(p.idle_mix()==0. and p.idle_frame()==0,"coast before gesture")
	for k in 108:sim.advance(cmds)
	check(p.idle_mix()==1. and p.pos==anchor,"steady body core")
	check(p.idle_fire<.30 if fire else p.idle_fire>2.,"inactivity clock independent of animation")
	var me=Board.snapshot(sim,true,side).me
	check(me.get("idle",[])==[108,100],"both lanes see the same gesture phase")
	# Compare two actual poses with the same breathing, shot, and flight phase.
	var flying=D.Pilot.new(side,hero)
	flying.recoil=p.recoil
	a.duel_pose(clock,flying,[],1.,sim.tick)
	var before=a.rig.get_bone_global_pose(a.index[head]).basis
	a.duel_pose(clock,p,sim.pieces,1.,sim.tick)
	var now=a.rig.get_bone_global_pose(a.index[head]).basis
	var angle=before.get_rotation_quaternion().angle_to(now.get_rotation_quaternion())
	check(angle>.085,"head gesture %s, auto %s, angle %s"%[hero,fire,angle])
	check(is_equal_approx(a.repose.t,1.8),"timed from stop")
	if hero==R.SWORD:check(a.repose.open>.9 and a.repose.lift>.55,"hand to beard")
	if hero==R.BRIDE:check(a.tow.free>.4 and a.tow.gaze>.5,"parasol leads her gaze")
	cmds[side]={"move":Vector2.RIGHT,"fire":fire}
	sim.advance(cmds)
	check(p.idle_mix()>0. and p.idle_mix()<1.,"blend on first input")
	for k in 11:sim.advance(cmds)
	check(p.idle_mix()==0. and p.rest_ticks==0,"moving suppresses idle")
	cmds[side]=STILL
	for k in D.IDLE_LEAD+44:sim.advance(cmds)
	check(p.idle_frame()==44,"starts from first beat again")
	cmds[side]={"hold":true,"fire":false}
	for k in roundi(R.CHARGE[hero]/D.STEP)+3:sim.advance(cmds)
	check(p.charging and p.tier==1 and p.rest_ticks==0,"charge overrides idle")
	cmds[side]=STILL
	# Include the complete three-second ward, catch and blend for the bride.
	var wait=roundi((.5+R.PARASOL_SECONDS[1]+R.RELEASE[hero]+1.5)/D.STEP) if hero==R.BRIDE else 100
	for k in wait:
		sim.advance(cmds)
		if k<40 or p.parasol_pose<2.4:check(p.rest_ticks==0,"finish cast and catch before idle")
	check(p.idle_mix()==1.,"resume after release %s, age %.2f"%[hero,p.parasol_pose])
	p.hurt=.46
	p.stun=.55
	for k in 24:sim.advance(cmds)
	check(p.rest_ticks==0,"no idle under attack")
	for k in 76:sim.advance(cmds)
	check(p.idle_mix()==1.,"settle after hit")
	cmds[side]={"bomb":true,"fire":false}
	sim.advance(cmds)
	cmds[side]=STILL
	for k in 72:sim.advance(cmds)
	check(p.blast_age<1.3 and p.rest_ticks==0,"ultimate has priority")
	for k in 90:sim.advance(cmds)
	check(p.idle_mix()==1.,"recover after ultimate")

func playback():
	var s=D.new(R.SWORD,R.BRIDE,1,716)
	s.waves=false
	var tape=Tape.new(s)
	var rows=[]
	for k in 870:
		var a={"fire":true}
		var b={"fire":false}
		if k in range(441,470):a.move=Vector2.RIGHT
		if k in range(308,350):b.hold=true
		tape.record(s,a,b,s.time)
		s.advance([a,b])
		rows.append([s.pilots[0].rest_ticks,s.pilots[1].rest_ticks,s.pilots[0].rest_weight,s.pilots[1].rest_weight])
	for k in [40,341,8,37,865,439,446,491,826,269,654]:
		tape.seek(s,k)
		var a=s.pilots[0]
		var b=s.pilots[1]
		check(rows[k-1]==[a.rest_ticks,b.rest_ticks,a.rest_weight,b.rest_weight],"seek %d"%k)
