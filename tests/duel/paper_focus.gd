extends SceneTree
## Charge on opposite banks. Verify the actual visual rig and lane voices.
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Battle=preload("res://rift/presentation/battle.gd")
const Sound=preload("res://rift/presentation/sound.gd")
const Tape=preload("res://rift/game/tape.gd")
const Board=preload("res://rift/network/board.gd")
const G=D.Guide
const HOLD={"hold":true,"fire":false}
const STILL={"fire":false}
var checks=0
var faults=0

func check(ok,label):
	checks+=1
	if ok:return
	faults+=1
	if faults<8:printerr("FAIL ",label)

func _initialize():go.call_deferred()

func _bank_test():
	# Visit both corners and the narrow strip between them. Include a
	# full-speed dash starting just after the final opportunity to bank.
	for x in [46.,754.,212.,588.]:
		for y in [143.,180.,240.,420.,710.,825.]:
			var pilot=D.Pilot.new(0,R.BRIDE)
			pilot.pos=Vector2(x,y)
			pilot.guide_phase=.18 if x<400. else PI+.18
			pilot.charging=true
			pilot.energy=30
			for step in range(1,202):
				if step>40 and step<=54 and x in [212.,588.]:
					pilot.pos.x+=signf(x-400.)*R.SPEED[R.BRIDE]*D.STEP
				G.advance(pilot,step,72)
				if step in [19,54,126,198]:
					var pin=G.release_pin(pilot,step)
					var place=pilot.pos+Vector2(pin.x,-pin.y)*100.
					check(absf(pin.x)>.59,"leave the centre free during a dash")
					check(place.x>=12. and place.x<=788. and place.y>=98. and place.y<=856.,"bounded release")
					if x in [46.,754.]:check(pin.x*(400.-x)>0.,"take open flank at a wall")

func go():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	_bank_test()
	var s=D.new(R.BRIDE,R.BRIDE,1,94)
	s.waves=false
	s.pilots[0].energy=30
	s.pilots[1].energy=0
	var scene=Battle.new(s,1)
	var a=Sound.new()
	root.add_child(scene)
	root.add_child(a)
	a.ids=[R.BRIDE,R.BRIDE]
	a.follow(s)
	var bell=Sound.BANK.soul_bell
	check(bell.loop_mode==AudioStreamWAV.LOOP_DISABLED and not bell.stereo and bell.mix_rate==32000,"native one-shot")
	for i in 2:
		check(scene.paper_wind[i].multimesh.instance_count==44,"bounded pair of handfuls")
		check(scene.waters[i].get_child_count()==1,"no second emitter under the robe")
		check(scene.guides[i].root_.scale.is_equal_approx(Vector3.ONE*.63),"small attendant scale")
		check(scene.paper_wind[i].multimesh.mesh.subdivide_width>=1,"bendable paper")
	check(scene.guides[0]!=scene.guides[1] and scene.guides[0].head.mesh==scene.guides[1].head.mesh,"separate poses, shared mask")
	var heard=[]
	var tape=Tape.new(s)
	var poses={}
	var gpu=DisplayServer.get_name()!="headless"
	for t in range(1,249):
		var left=HOLD if t<=226 else STILL
		var right=HOLD if t>7 and t<=211 else STILL
		tape.record(s,left,right,scene.local_clock)
		var k=a.head
		s.advance([left,right])
		while k!=a.head:
			var v=a.voices[k]
			if v.stream==bell:
				heard.append([t,v.bus])
				check(v.volume_db> -11. and v.volume_db< -5.,"dedicated chime level")
			k=(k+1)%a.voices.size()
		scene.present(D.STEP)
		if gpu and t%18==0:await process_frame
		for i in 2:
			var p=s.pilots[i]
			var flock=scene.paper_wind[i]
			var guide=scene.guides[i]
			check(guide.visible and guide.pose==G.action(p,t,72),"guide runs on the same clock")
			check(guide.knot.is_equal_approx(p.guide_wake[-1]),"trailing silk starts at the body")
			check(p.guide_wake.size()<=19,"short wake")
			if i==0 and t<G.PICKUP:check(not flock.visible,"no loose paper before the hands open")
			if i==0 and t in [12,49,121,193]:
				check(guide.stack.visible and guide.stack.position.distance_to(guide.wrist_centre)<.035,"two palms carry the bundle")
			if i==0 and t in [19,54,126,198]:
				check(guide.pose.y>.999 and not guide.stack.visible,"actual toss")
				check(guide.pin.is_equal_approx(guide.knot+guide.wrist_centre*G.SIZE+Vector3.UP*.024*G.SIZE),"release at the average of both hands")
				check(absf(guide.pin.x)>.64 and signf(guide.pin.x)==(1. if t==126 else -1.),"distinct flanks outside the bride's sleeves")
				check(Vector2(flock.pins.x,flock.pins.y).distance_to(Vector2(guide.pin.x,guide.pin.y))<.0001,"charge originates on the ghost")
				check(p.paper_now.z==t and flock.state.z==0.,"no delay after release")
			check(flock.visible==p.has_paper(s.tick),"fall is independent of the cast")
			if p.has_paper(s.tick):
				check(flock.is_visible_in_tree() and flock.multimesh.visible_instance_count==44,"two staggered handfuls")
				check(not p.charging or not scene.waters[i].pond.visible,"no stacked particle systems")
				check(is_equal_approx(flock.state.z,(t-p.paper_now.z)*D.STEP),"on the simulation clock")
				if gpu:
					var gust=flock.get_instance_shader_parameter("gust")
					check(gust.is_equal_approx(flock.state),"particle clock reaches the GPU")
					check(flock.get_instance_shader_parameter("pins")==p.paper_pins,"both wrist offsets reach the GPU")
			if t in [72,144,216] and i==0:
				check(is_equal_approx(flock.state.z,D.PAPER_LEAD*D.STEP) and flock.state.w==1+p.tier,"open at the bell")
		if t in [66,79,93,145,190,213,229]:
			poses[t]=[scene.paper_wind[0].global_transform,scene.paper_wind[0].state,scene.paper_wind[0].falling,scene.guides[0].pin,scene.paper_wind[0].pins,s.pilots[0].guide_wake.duplicate()]
		if t==79:
			var mobile=Board.snapshot(s,true).me
			check(mobile.paper[0].slice(0,4)==[400,710,18,2] and mobile.paper[1].slice(0,4)==[400,710,53,1],"phone sees both original points")
			check(mobile.guide[6]==63 and mobile.paper[0][4]< -65 and mobile.paper[1][4]< -65,"phone keeps guide scale and source")
		if t==198:check(not Board.snapshot(s,true).me.has("paper"),"no repeated impulse at cap")
		if t<=211:check(s.pieces.is_empty(),"ornamental only")
		if t==246:check(scene.paper_wind[0].visible and s.pilots[0].cast_level==0,"sheets outlive the umbrella release")
	check(not Board.snapshot(s,true).me.has("paper"),"phone clears the paper after casting")
	check(heard==[[72,&"Lane0"],[79,&"Lane1"],[144,&"Lane0"],[216,&"Lane0"]],"no cross-lane dropouts or repeated bells")
	var saved=a.head
	for t in [213,79,145,66,190,93,229]:
		tape.seek(s,t)
		scene.jump_to(s.time)
		var flock=scene.paper_wind[0]
		check(flock.state==poses[t][1] and flock.falling==poses[t][2],"both handfuls restored on seek")
		check(scene.guides[0].pin.is_equal_approx(poses[t][3]) and flock.pins==poses[t][4] and s.pilots[0].guide_wake==poses[t][5],"seek restores orbit, handoff and wake")
		if t<226:check(poses[t][0].is_equal_approx(flock.global_transform),"same position on seek")
	check(saved==a.head,"silent seeks")
	tape.seek(s,92)
	scene.reduced=true
	for i in 2:s.pilots[i].pos=Vector2(46. if i==0 else 754.,143. if i==0 else 825.)
	scene.present(D.STEP)
	for i in 2:
		var drift=scene.paper_wind[i]
		check(drift.is_visible_in_tree() and drift.multimesh.visible_instance_count==20,"reduced count at the banks")
		var body=s.pilots[i].pos
		var impact=body+Vector2(drift.state.x,-drift.state.y)*100.
		check(impact.distance_to(Vector2(400.,710.))<.001,"paper left behind on a dodge")
		if gpu:
			var bounds=drift.get_instance_shader_parameter("limits")
			check(is_equal_approx(bounds.x,.12-s.pilots[i].pos.x*.01) and is_equal_approx(bounds.y,7.88-s.pilots[i].pos.x*.01),"respect the divider")
			check(drift.get_instance_shader_parameter("previous")==drift.falling,"previous anchor reaches the GPU")
	check(Board.snapshot(s,true).me.paper[0].slice(0,4)==[400,710,31,2],"original anchor after phone movement")
	s._hurt(s.pilots[0],1,D.BOLT)
	scene.present(.0)
	check(not scene.paper_wind[0].visible and scene.paper_wind[1].visible,"injury cancels only this channel")
	check(not scene.guides[0].visible and scene.guides[1].visible,"only the hurt attendant hides")
	s.advance([STILL,{"bomb":true,"hold":true,"fire":false}])
	scene.present(D.STEP)
	check(s.pilots[1].bombs_cast==1 and scene.paper_wind[1].visible,"bomb and charge are independent")
	for j in 13:
		s.advance([STILL,STILL])
		scene.present(D.STEP)
	check(scene.paper_wind[1].visible and s.pilots[1].cast_level==0,"last sheets settle while the parasol flies")
	for j in 70:s.advance([STILL,STILL])
	scene.present(D.STEP)
	check(not scene.paper_wind[1].visible and not Board.snapshot(s,true).me.has("paper"),"the last sheets expire without new input")
	a.mix(.6,.0)
	saved=a.head
	a.cue(&"tier",1,Vector2.ZERO,{"level":1})
	check(saved==a.head,"effects mute")
	print("Paper focus ",checks," checks GPU ",gpu," bells ",heard," errors ",faults)
	a.silence()
	var deadline=Time.get_ticks_msec()+275
	while Time.get_ticks_msec()<deadline:await process_frame
	scene.free()
	a.free()
	await process_frame
	quit(int(faults>0))
