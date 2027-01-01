extends SceneTree
## Exercise the visible boat, the attack clock, LAN exposures, input
## and replay. Retain the independent geometry study as a regression.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Stage=preload("res://rift/presentation/sky_qin.gd")
const Study=preload("res://rift/presentation/duet_player.gd")
const Q=preload("res://rift/presentation/qin_player.gd")
const Board=preload("res://rift/network/board.gd")
const S=preload("res://rift/presentation/sound.gd")
var checks=0
var errors=0
var tip_error=.0
var wrist=.0
func check(test,info):
	checks+=1
	if not test:
		if errors<8:print("FAIL ",info)
		errors+=1

func _initialize():run.call_deferred()

func hand(a,side:int):
	var chain=Q.SIDES[side]
	var index=Q.PRESS if side else Q.PLUCK
	var distal=chain+"F"+str(index)+"_2"
	var fore=chain+"F"+str(index)+"_1"
	var forward=a.rest[fore].origin.direction_to(a.rest[distal].origin)
	var bone=a.rig.get_bone_global_pose(a.index[distal])
	var p=bone.origin+bone.basis*a.rest[distal].basis.inverse()*forward*Q.TIP_LENGTH[index]-Vector3.UP*.002
	var target=a.qin_player.targets[side]
	var w=a.place(chain+"Hand")
	var palm=(a.place(chain+"F2_0")-w).normalized()
	var lower=a.place(chain+"ForeArm").direction_to(w)
	wrist=maxf(wrist,rad_to_deg(palm.angle_to(lower)))
	tip_error=maxf(tip_error,p.distance_to(target))
	check(p.is_finite() and p.distance_to(target)<.00012,[chain,"contact",p,target])

func grip(m,side:int):
	var a=m.actor
	var chain=Q.SIDES[side]
	var w=a.place(chain+"Hand")
	var palm=(a.place(chain+"F2_0")-w).normalized()
	var lower=a.place(chain+"ForeArm").direction_to(w)
	var turn=rad_to_deg(palm.angle_to(lower))
	wrist=maxf(wrist,turn)
	check(turn<40.,[chain,"flute wrist",turn])
	for k in range(1,4):
		var base=chain+"F"+str(k)
		var bone=a.rig.get_bone_global_pose(a.index[base+"_2"])
		var forward=a.rest[base+"_1"].origin.direction_to(a.rest[base+"_2"].origin)
		var p=bone.origin+bone.basis*a.rest[base+"_2"].basis.inverse()*forward*Q.TIP_LENGTH[k]
		var local=a.prop.transform.affine_inverse()*p
		check(absf(local.x-m.HOLES[side][k-1])<.00012 and absf(local.z)<.00012,[base,"misaligned hole",local])
		check(local.y>.0208 and local.y<.046,[base,"penetrates bore",local])
		tip_error=maxf(tip_error,p.distance_to(m.holes[side][k-1]))
		if m.accent>.87:check(local.y<.0235,[base,"seat on accent",local])

func pose(art):
	return [art.hand.transform,art.left.transform,art.fingering.transform,art.pivot.transform,art.gaze.global_transform,art.bamboo,art.spark]


func concert():
	var game=D.new(R.QIN,R.BRIDE,1,912)
	var art=Stage.new()
	root.add_child(art)
	var rigs=[Study.new(false),Study.new(true)]
	for rig in rigs:root.add_child(rig)
	check(art.heel.get_parent()==art.ferry and art.qin.get_parent()==art.ferry,"on a single deck")
	check(art.dizi.get_parent()==art.waist and art.waist.get_parent()==art.heel and art.hull.get_parent()==art.ferry,"standing on the deck")
	check(art.hull.position.z<art.dizi.position.z and art.dizi.position.z<art.qin.position.z,"standing behind sitting")
	check(art.fringe.get_parent()==art.pivot and art.gaze.get_parent()==art.throat,"free joints")
	check(rigs[1].head!=null and rigs[0].head==null,"flautist has her own silhouette")
	check(rigs[1].soundboard.mesh!=rigs[0].soundboard.mesh,"two instruments")
	var audio=[]
	game.cue.connect(func(event,lane,_p,data):
		if event==&"volley" and lane==1:audio.append(data.note))
	game.summon(game.pilots[0])
	var boss=game.pieces[0]
	var played=0
	var seen=[{},{},{},{}]
	var marks={}
	var before=[]
	var stroke_count=0
	var strikes=0
	var last_pluck=0.
	var lip_frame=art.dizi.transform
	check(art.layers.size()==8 and art.layers[0].get_parent()==art.heel,"separate skirt, waist and hand planes")
	check(art.SIZE<.62 and art.SIZE>.56,"ensemble covers less than a tenth of one lane")
	check(art.gaze.material_override.get_shader_parameter("drawing")==Stage.SEATED and art.dizi.material_override.get_shader_parameter("drawing")==Stage.STANDING,"one portrait per performer")
	art.yield_lane(Vector2(158.,139.))
	check(art.proximity<.24,"characters yield to the defender")
	art.yield_lane(Vector2(653.,640.))
	check(art.proximity==1.,"visible outside the flight path")
	var defender=game.pilots[boss.side]
	var original=defender.pos
	for j in 597:
		boss.age=j*D.STEP
		game._boss(boss)
		check(boss.pos==D.QIN_MOON,"moon remains above the prow")
		defender.pos=boss.pos
		check(D.contact(defender,boss)==(boss.age>=.52 and boss.age<=9.33),"moon contact only at full opacity")
		defender.pos=Vector2(400.,180.)
		check(not D.contact(defender,boss),"old moon lane is clear")
		defender.pos=original
		art.watch(boss,j>=303)
		var voice=audio.back() if not audio.is_empty() else -1
		var row=boss.step if not boss.salvo.is_empty() else maxi(boss.step-1,0)
		var phase=boss.age-boss.next_hit if not boss.salvo.is_empty() else boss.since_volley()
		for rig in rigs:rig.perform(boss.age,row,phase,art.appear,j>=303)
		var wire=Board._item(boss,D.BOSS,boss.pos,0,[])
		check(wire[11]==D.qin_voice(row) and wire[10]>=0 and wire[10]<100,"paired pose on wire")
		if not boss.salvo.is_empty():
			check(wire[10]*.1<boss.next_hit,"mobile musician anticipates")
			check(rigs[0].accent==0. and rigs[1].accent==0.,"no early attack")
			check(art.playing==Vector2.ZERO,[j,"no early strike",art.playing])
		check(art.moon.position.x==0. and art.moon.position.y==0. and boss.radius==53. and boss.hp==0,"moon stays on invulnerable body")
		var lane=art.seat.transform*art.ferry.transform.origin
		var at=boss.pos+Vector2(lane.x,-lane.y)*100.
		check(at.distance_to(art.deck)<.001,[j,"lane transform"])
		check(art.heel.position==art.pos(art.STAND) and art.heel.position.y<0.,"heels on deck")
		check(at.x>=140. and at.x<171. and at.y>160. and at.y<173.,"one corner")
		check(art.bamboo.x>45. and art.bamboo.x<120. and art.bamboo.y>30. and art.bamboo.y<130.,[j,"flute on the same boat",art.bamboo])
		check(art.spark.x>120. and art.spark.x<205. and art.spark.y>120. and art.spark.y<200.,[j,"bridge",art.spark])
		var loom=art.ferry.transform*art.heel.transform*art.waist.transform*art.pivot.position
		check((art.lift(loom)-art.blow(art.HINGE)).length()<.001,"hinge at knot")
		check(art.dizi.transform==lip_frame,"lips and flute never detach")
		seen[0][roundi(art.plucking*16.)]=1
		seen[1][roundi(art.focus*16.)]=1
		seen[2][roundi(art.breathing*16.)]=1
		seen[3][roundi(art.inflection*16.)]=1
		if art.plucking>.91 and last_pluck<=.91:stroke_count+=1
		last_pluck=art.plucking
		if before.size() and j!=303:
			check(before[0].distance_to(art.spark)<1.44 and before[1].distance_to(art.bamboo)<.65,[j,"smooth pluck and breath",before[0].distance_to(art.spark),before[1].distance_to(art.bamboo)])
			check(absf(before[2]-art.throat.rotation.z)<.006 and absf(before[3]-art.waist.rotation.z)<.004,[j,"no head cut"])
		before=[art.spark,art.bamboo,art.throat.rotation.z,art.waist.rotation.z]
		if boss.step>played:
			check((art.playing.x>.87)==(voice!=1) and (art.playing.y>.87)==(voice!=0),[j,"envelope",art.playing,voice])
			var frame=pose(art)
			art.perform(boss.age,j>=303)
			check(pose(art)==frame,"combat cue never imposes a pose")
			strikes+=1
		if j in [65,81,102,131,179,180,297,315,386,446,555]:
			marks[j]=pose(art)
		for k in 2:
			var performer=rigs[k]
			for side in 2:
				if k==0:hand(performer.actor,side)
				else:grip(performer,side)
			if k and ((boss.age>=2.17 and boss.age<=4.72) or (boss.age>=6.01 and boss.age<=8.74)):
				check(performer.breath_in>.999,"flute held for entire voiced note")
			if boss.step>played:
				check((performer.accent>.87)==(k==voice or voice==2),[j,k,voice,performer.accent])
				if performer.accent>.87:
					if k==0:check(absf(performer.finger.y)<.016,"touches string when sounded")
					else:
						var mouth=performer.head.transform*performer.LIP
						var bore=performer.actor.prop.position-performer.head.basis.z*.016
						check(mouth.distance_to(bore)<.00012,"embouchure contact")
		if boss.step>played:
			check(wire[10]*.1>=boss.age-boss.since_volley()-.000001,"LAN release in time")
			played=boss.step
			var i=0
			for piece in game.pieces:
				if piece.kind==D.BOLT and piece.age<=.0:
					i+=1
					check(piece.variant==[1,-1,0][voice],"tone matches gesture")
					check(piece.target==boss.target,"lock matches warning")
					piece.age=1.
			check(i==1,"one gesture per attack")
	check(audio==[0,1,2,0,1,2,2],"call, reply, unison, repeated and resolved")
	check(wrist<54.,["wrist angle",wrist])
	check(S.BANK.qin_poem.stereo and absf(S.BANK.qin_poem.get_length()-9.985)<.01,"single recording in the full crossing")
	check(S.BANK.qin_pick.get_length()<.47 and S.BANK.qin_clean.get_length()>1.5,"detached and sustained strings")
	check(stroke_count==Stage.ATTACKS.size() and strikes==7,["music leads independently",stroke_count,strikes])
	for n in 4:check(seen[n].size()>10,["continuous gestures",n,seen[n].size()])
	for rig in rigs:rig.free()
	var other=Stage.new()
	root.add_child(other)
	var again=D.new(R.QIN,R.QIN,1,99)
	again.summon(again.pilots[0])
	again.summon(again.pilots[1])
	check(again.pieces.size()==2,"two projections can coexist")
	for j in 567:
		var lead=again.pieces[0]
		lead.age=D.STEP*j
		again._boss(lead)
		if marks.has(j):
			art.watch(lead,j>=303)
			var s=again.pieces[1]
			s.age=D.STEP*(j-51)
			again._boss(s)
			other.watch(s,false)
			check(pose(art)==marks[j],[j,"reproducible pose on seek"])
			check(other.ferry!=art.ferry and other.deck!=art.deck,"one clock per lane")
	other.free()
	art.free()

func entry():
	var host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(host)
	var app=host.game if host.get("game")!=null else host
	host.set_process(false)
	app.set_process(false)
	app.set_process_input(false)
	app.audio.mix(0.,.0,.0)
	check(app.quiet_test and app.qin_sequence and app.duet_only and app.left==R.QIN,"isolated practice")
	check(app.arts and app.arts.rank==3,"direct rank 3")
	check(app.sim.pieces.all(func(p):return p.kind!=D.FOE),"unobstructed entrance")
	var open_close=OS.get_cmdline_user_args().has("--qin-close")
	check(app.duet_close==open_close and not app.duet_framed,"launcher picks the rehearsal lens")
	if not open_close:app._key(KEY_V)
	check(app.duet_close and not app.duet_framed,"lens waits for the crossing")
	var framed=false
	var highest=0
	var start=app.sim
	for i in 192:
		app._process(D.STEP*5+.000000001)
		for p in app.sim.pieces:
			if p.kind==D.BOSS:highest=maxi(highest,p.step)
		if app.duet_framed and not framed:
			check(absf(app.world.stage.camera.size-2.88)<.001,"show full right stage")
			app._key(KEY_V)
			check(not app.duet_close and not app.duet_framed and app.world.stage.camera.size==9.,"unframe")
			app._key(KEY_V)
			check(app.duet_close and app.duet_framed,"resume close up")
			var fixed=app.sim.tick
			app._key(KEY_P)
			app._process(D.STEP*3.)
			check(app.sim.tick==fixed and app.duet_framed,"pause holds the exposure")
			app.action("resume")
			framed=true
		if i%42==0:await process_frame
		if app.sim!=start:break
	check(highest==7 and app.sim!=start and app.arts and app.arts.rank==3,"play cadence before looping")
	check(framed and app.duet_close and not app.duet_framed,"rehearsal lens re-arms")
	app._key(KEY_3)
	check(app.duet_only and app.arts and app.arts.rank==3 and app.duet_close,"3 restarts dedicated loop")
	for i in 62:
		app._process(D.STEP*5+.000000001)
		if app.duet_framed:break
	check(app.duet_framed,"second entrance")
	var defender=app.sim.pilots[1]
	var px=defender.pos.x
	Input.action_press("p2_left")
	app._step()
	Input.action_release("p2_left")
	app._process(D.STEP+.000000001)
	check(not app.duet_close and not app.duet_framed and app.world.stage.camera.size==9.,"restore view to take control")
	check(app.duet_only and app.arts.defending and defender.pos.x<px,"direct dodge without cancelling")
	app._key(KEY_K)
	check(not app.pending_bomb[0],"move downward without bombing")
	Input.action_press("p2_shoot")
	app._step()
	Input.action_release("p2_shoot")
	check(app.sim.pieces.any(func(x):return x.side==1 and x.kind==D.SHOT),"return fire")
	check(app.arts.running and not app.sim.passive,"real contact during takeover")
	app.holds[66]=true
	app._step()
	check(not app.duet_only and not app.arts.running,"take over")
	app.holds.clear()
	app._key(KEY_ESCAPE)
	check(not app.duet_only and not app.qin_sequence and app.screen=="menu","Esc returns to character select")
	app.audio.silence()
	# A packed mobile host queues audio release on the mixer thread.
	# Allow the same drain interval as the full audio integration test.
	var end=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end:await process_frame
	host.queue_free()
	await process_frame
	await process_frame

func run():
	concert()
	if OS.get_cmdline_user_args().has("--qin-duet"):await entry()
	print("Duet ",checks," checks, ",errors," failures. Max wrist ",wrist," tip error ",tip_error)
	quit(1 if errors else 0)
