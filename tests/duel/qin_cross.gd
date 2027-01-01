extends SceneTree
## Crossings are geometric. Test missed strings, overlap, partial width,
## damage sharing, feedback, the actual practice scene and its recording.
const D=preload("res://rift/game/duel.gd")
const Board=preload("res://rift/network/board.gd")
const R=D.R
const Tape=preload("res://rift/game/tape.gd")
var checks=0
var failures=0
func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		if failures<14:printerr("FAIL ",label)

func fixture(lane,points,aligned=false):
	var game=D.new(R.QIN,R.QIN,1,421)
	game.waves=false
	var p=game.pilots[lane]
	p.pos=Vector2(400,700)
	p.resounding=aligned
	p.qin_stops=points.duplicate()
	game.cast(p,1)
	return game

func advance(game,n:int):
	for i in n:game.advance([{"fire":false},{"fire":false}])

func fire(game,lane):
	var controls=[{"fire":false},{"fire":false}]
	controls[lane]={"fire":true}
	game.advance(controls)
	var pitch=game.pieces.back()
	check(pitch.kind==D.SHOT and pitch.side==lane,"a normal shot at the hand")
	return pitch

func dummy(game,lane,at,hp=8):
	var target=game.make(lane,D.FOE,at)
	target.radius=14.
	target.velocity=Vector2.ZERO
	target.scale_hp(hp)
	return target

func sweep(lane):
	var game=fixture(lane,[Vector2(400,542),Vector2(500,378)])
	var p=game.pilots[lane]
	var near=dummy(game,lane,Vector2(260,552))
	var guard=dummy(game,lane,Vector2(540,552))
	guard.armor=true
	var far=dummy(game,lane,Vector2(640,388))
	var untouched=dummy(game,1-lane,Vector2(260,552))
	var outside=dummy(game,lane,Vector2(570,552))
	var upper=dummy(game,lane,Vector2(635,185))
	advance(game,25)
	check(game.pieces.size()==6 and near.hp==8 and guard.armor and far.hp==8,"release is silent")
	var note=fire(game,lane)
	var id=note.uid
	var delay=ceili(133./(absf(note.velocity.y)*D.STEP))
	advance(game,delay-1)
	check(note.kind==D.SHOT and p.qin_uses==Vector2i.ZERO and near.hp==8 and guard.armor,"do not anticipate contact")
	advance(game,1)
	check(note.kind==D.SOUND and note.uid==id and note.wave_mask==1,"first contact converts this shot")
	check(p.qin_rang.x==game.tick and p.qin_rang.y<0 and p.qin_view(game.tick)[0][3]==0,"first impact clock")
	check(near.hp==7 and guard.hp==8 and not guard.armor and far.hp==8,"only the played row hits and armour absorbs one")
	check(outside.hp==8 and untouched.hp==8,"finite, own-lane vibration")
	check(p.qin_view(game.tick)[0][7]==2 and not p.qin_view(game.tick)[0][8],"remaining knots and recovery")
	advance(game,9)
	check(note.radius==D.SOUND_WIDTH and note.wing==Vector3.ZERO and note.damage==1,"one crossing spreads one point")
	check(near.hp==7 and guard.hp==8 and far.hp==8,"no repeated damage while rope is moving")
	advance(game,6)
	check(note.wave_mask==3 and note.damage==2 and far.hp==7 and near.hp==7,"second stop vibrates alone and splits the incoming note")
	advance(game,12)
	check(note.wing.z>70. and note.wing.x>190. and note.wave_hits(Vector2(235,note.wing.y+2.),14.),"outer flank is real")
	check(not note.wave_hits(Vector2(0,note.wing.y+66),14.),"no rectangular splash")
	for kind in [D.ORB,D.FOE]:
		var target=game.make(lane,kind,note.pos+Vector2(note.wing.x,note.wing.y))
		target.radius=22.
		target.scale_hp(15)
		game._collide(note)
		check(target.hp==13,["wing damage",kind,target.hp])
		target.pos=note.pos
		game._collide(note)
		check(target.hp==13,["no duplicate damage across crests",kind])
		target.dead=true
	var snap=Board.snapshot(game,true,lane)
	var saved=snap.pieces.filter(func(o):return o[0]==note.uid)
	check(saved.size()==1 and saved[0][6][2]==3 and saved[0][6][5]==roundi(note.wing.z),"wire transmits the real fronts")
	advance(game,32)
	check(upper.hp==6 and near.hp==7 and guard.hp==8,"separate off-axis and flank damage")
	advance(game,200)
	check(p.qin_view(game.tick).is_empty() and not p.can_ring(0,game.tick),"four second lifetime plus tail")
	var late=fire(game,lane)
	advance(game,30)
	check(late.kind==D.SHOT and near.hp==7,"expired strings are inert")

	var miss=fixture(lane,[Vector2(625,542),Vector2(623,378)],true)
	miss.pilots[lane].pos.x=48.
	var victim=dummy(miss,lane,Vector2(625,542))
	var dry=fire(miss,lane)
	advance(miss,55)
	check(victim.hp==8 and dry.kind==D.SHOT and miss.pilots[lane].qin_rang==Vector2i(-1,-1),"on beat alone cannot ring a missed string")
	var behind=fixture(lane,[Vector2(400,725),Vector2(400,378)])
	var over=fire(behind,lane)
	advance(behind,44)
	check(over.wave_mask==2 and over.damage==1,"overflown string cannot ring")
	var reverse=fixture(lane,[Vector2(400,326),Vector2(400,503)])
	var back=fire(reverse,lane)
	advance(reverse,18)
	check(back.wave_mask==2,"physical order counts")
	advance(reverse,15)
	check(back.wave_mask==3,"reversed order still pairs")
	var together=fixture(lane,[Vector2(400,542),Vector2(400,542)])
	var both=dummy(together,lane,Vector2(260,553))
	var same=fire(together,lane)
	advance(together,12)
	check(same.wave_mask==3 and same.damage==2 and both.hp==7,"coincident rows, one local hit")
	var skim=D.Piece.new(111,lane,D.SOUND,Vector2(400,700))
	skim.pos=Vector2(400,530)
	skim.radius=100.
	check(D.string_contact(skim,Vector2(655,541),541.)==500.,"finite endpoint contact")
	check(D.string_contact(skim,Vector2(655.5,541),541.)==INF,"half a pixel outside the tip")
	check(D.string_contact(skim,Vector2(655,534),541.)==INF,"curved tip has not arrived")

func recovery(lane):
	var g=fixture(lane,[Vector2(400,542)])
	var p=g.pilots[lane]
	var target=dummy(g,lane,Vector2(265,550),8)
	var shot=fire(g,lane)
	advance(g,11)
	check(target.hp==7 and shot.wave_mask==1 and p.qin_uses.x==1,"first real shock -1")
	var dry=fire(g,lane)
	advance(g,17)
	check(target.hp==7 and dry.kind==D.SHOT and p.qin_uses.x==1,"rapid fire passes quietly")
	var second=fire(g,lane)
	advance(g,10)
	check(target.hp==6 and second.kind==D.SOUND and p.qin_uses.x==2,"rearmed exactly 30 steps later")
	advance(g,19)
	var third=fire(g,lane)
	advance(g,10)
	check(target.hp==5 and third.kind==D.SOUND and p.qin_uses.x==3,"last shock")
	advance(g,21)
	check(p.qin_view(g.tick).is_empty(),"spent string disappears")
	var fourth=fire(g,lane)
	advance(g,18)
	check(target.hp==5 and fourth.kind==D.SHOT,"no fourth use")
	var airborne=fixture(lane,[Vector2(400,542)])
	var old=fire(airborne,lane)
	var player=airborne.pilots[lane]
	player.qin_stops=[Vector2(400,542)]
	airborne.cast(player,1)
	advance(airborne,15)
	check(old.kind==D.SHOT and player.qin_uses==Vector2i.ZERO,"reset does not inherit old shots")
	var drill=fixture(lane,[Vector2(400,542),Vector2(400,378)])
	var enemy=dummy(drill,lane,Vector2(400,595),1)
	var blocked=fire(drill,lane)
	advance(drill,20)
	check(enemy.dead and blocked.dead and blocked.kind==D.SHOT and drill.pilots[lane].qin_uses==Vector2i.ZERO,"intercepted note never plays a string")
	var exact=fixture(lane,[Vector2(400,542)])
	var shield=dummy(exact,lane,Vector2(400,521))
	shield.armor=true
	var basic=fire(exact,lane)
	advance(exact,15)
	check(basic.kind==D.SOUND and not shield.armor and shield.hp==7,"vibration can remove armour before a separate wave hit")
	var just=fixture(lane,[Vector2(400,542)])
	var bound=dummy(just,lane,Vector2(550,584))
	var beyond=dummy(just,lane,Vector2(550,584.5))
	fire(just,lane)
	advance(just,13)
	check(bound.hp==7 and beyond.hp==8,"original ±28 plus foe radius")
	var expiry=fixture(lane,[Vector2(400,542)])
	advance(expiry,D.STRING_LIFE-11)
	var last=fire(expiry,lane)
	advance(expiry,10)
	check(last.kind==D.SHOT and expiry.pilots[lane].qin_uses.x==0,"the fade tail has no hitbox")

func press(key,down=true):
	var e=InputEventKey.new()
	e.keycode=key
	e.physical_keycode=key
	e.device=0
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func live():
	var app=load("res://rift/Rift.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.set_process_input(false)
	var sim=app.sim
	var logbook=[[],[]]
	var tape=Tape.new(sim)
	var lead_id=0
	var listener=func(kind,lane,at,info):
		if kind==&"resonate" and info.level>0:logbook[lane].append([info.level,info.note,at])
	sim.cue.connect(listener)
	check(app.arts.crossing and not app.auto_fire,"dedicated two-lane entry")
	for i in 350:
		app._process(D.STEP+.000000001)
		if sim.tick==153:
			check(sim.pilots[0].pos==sim.pilots[1].pos and logbook==[[],[]],"identical launch with silent stops")
		if sim.tick==185:
			tape._save(sim)
			lead_id=sim.pieces.filter(func(q):return q.kind==D.SHOT and q.side==0).front().uid
			check(sim.pilots[0].kills==0 and logbook==[[],[]],"no target removed before physical contact")
		if sim.tick==186:
			var trace=app.world.views[lead_id].dissolving
			check(trace and trace.visible and trace.get_instance_shader_parameter("pluck").z==.0,"glyph starts to open on contact")
			check(sim.pilots[0].kills==1 and sim.pilots[1].kills==0,"first hit is lateral")
			var arm=sim.pieces.filter(func(q):return q.kind==D.FOE and q.pos.x==540.)
			check(arm.size()==2 and not arm[0].armor and arm[1].armor,"only the played side breaks armour")
		if sim.tick==212:
			for lane in 2:
				var lead=sim.pieces.filter(func(q):return q.kind==D.SOUND and q.side==lane and q.variant==0)[0]
				var row=app.world.views[lead.uid].harmonics
				check(not app.world.views[lead.uid].dissolving.visible,"no leftover glyph on a grown wave")
				check(row.filter(func(arc):return arc.visible).size()==(3 if lane==0 else 1),"rendered branches in both lanes")
				check(lead.damage==(2 if lane==0 else 1),"paired damage")
				check(row[0].get_instance_shader_parameter("resonance").x==lead.wave_mask,"live shader mask")
			check(sim.pilots[0].kills==2 and sim.pilots[1].kills==0,"centre target survives only the weaker wave")
			tape._save(sim)
			tape._restore(sim,tape.markers[0])
			app.world.jump_to(sim.time)
			var before=app.world.views[lead_id]
			check(before.overtone and before.overtone.visible and before.harmonics.is_empty(),"seek back to a single pitch")
			tape._restore(sim,tape.markers[1])
			app.world.jump_to(sim.time)
			var after=app.world.views[lead_id]
			check(after.harmonics.size()==3 and after.harmonics[1].visible,"seek to a live split wave")
	check(sim.pilots[0].kills==5 and sim.pilots[1].kills==1,"two flank pairs only fall on the left")
	check(logbook[0].map(func(e):return e[0])==[1,2,1,2,1,3] and logbook[1].map(func(e):return e[0])==[1,1,1],"sound only on actual contact")
	sim.cue.disconnect(listener)
	for i in 5:app._process(D.STEP+.000000001)
	check(app.sim!=sim and app.arts.crossing,"loop and reset")
	app.holds[66]=true
	app._step()
	check(not app.arts.running and not app.qin_sequence,"take control")
	app.holds.clear()
	app._key(KEY_1)
	check(app.arts.running and app.arts.crossing,"one key replay")
	# Real input actions exercise takeover and release separately from
	# the Arts driver. No manual tier setting or injected projectiles.
	app.set_process_input(true)
	await process_frame
	for key in [KEY_Z,KEY_SPACE]:
		var round_=app.sim
		logbook[0].clear()
		round_.cue.connect(listener)
		press(key)
		for i in 78:app._process(D.STEP+.000000001)
		check(not app.arts.running and round_.pilots[0].tier==1,"manual full first tier")
		press(key,false)
		for i in 42:app._process(D.STEP+.000000001)
		check(round_.pilots[0].casts==1 and round_.pilots[0].kills==0 and logbook[0].is_empty(),["manual silent release",key])
		for j in 3:
			press(KEY_C)
			press(KEY_C,false)
			for i in 43:app._process(D.STEP+.000000001)
		check(round_.pilots[0].kills==5,["manual plucks",key])
		check(logbook[0].map(func(e):return e[0])==[1,2,1,2,1,3],["manual contact accents",logbook[0]])
		round_.cue.disconnect(listener)
		press(KEY_1)
		press(KEY_1,false)
		app._process(D.STEP+.000000001)
		check(app.arts.running and app.arts.crossing,"replay restores the drill")
	# One beat plants a single string and must not be mistaken for a tap.
	var solo=app.sim
	press(KEY_Z)
	for i in 39:app._process(D.STEP+.000000001)
	press(KEY_Z,false)
	for i in 19:app._process(D.STEP+.000000001)
	check(solo.pilots[0].qin_ringing.size()==1 and solo.pilots[0].qin_uses.x==0 and solo.pilots[0].kills==0,"no accidental shot after first beat")
	press(KEY_C)
	press(KEY_C,false)
	for i in 45:app._process(D.STEP+.000000001)
	check(solo.pilots[0].qin_uses==Vector2i(1,0) and solo.pilots[0].kills==1,"manual single-string shock")
	press(KEY_1)
	press(KEY_1,false)
	app._process(D.STEP+.000000001)
	var buffered=app.sim
	press(KEY_Z)
	for i in 78:app._process(D.STEP+.000000001)
	press(KEY_Z,false)
	press(KEY_C)
	press(KEY_C,false)
	for i in 41:app._process(D.STEP+.000000001)
	check(buffered.pilots[0].qin_uses==Vector2i(1,1),"C pressed on release survives the planting animation")
	app.audio.silence()
	var end=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end:await process_frame
	app.queue_free()
	await process_frame
	await process_frame

func _initialize():run.call_deferred()
func run():
	for side in 2:
		sweep(side)
		recovery(side)
	if OS.get_cmdline_user_args().has("--qin-cross"):await live()
	print("Qin crossing ",checks," checks, ",failures," failures")
	quit(int(failures>0))
