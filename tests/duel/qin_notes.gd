extends SceneTree
## Exercise the real note lesson, contact position and audio clock without
## touching the profile. Run with -- --test --qin-notes.
const D=preload("res://rift/game/duel.gd")
const S=preload("res://rift/presentation/sound.gd")
const R=D.R
var checks=0
var errors=0
func _initialize():run.call_deferred()
func check(ok,msg):
	checks+=1
	if not ok:
		errors+=1
		if errors<=10:printerr("FAIL ",msg)

func run():
	if not OS.get_cmdline_user_args().has("--qin-notes"):
		printerr("Use -- --test --qin-notes")
		quit(1)
		return
	var host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(host)
	var app=host.game if host.get("game")!=null else host
	host.set_process(false)
	app.set_process(false)
	app.set_process_input(false)
	var a=app.audio
	a.mix(.35,.7,.0)
	check(app.quiet_test and app.arts.notes and not app.auto_fire,"isolated score")
	var game=app.sim
	var shots=[]
	var attacks=[]
	var strings=[]
	var plucks=[]
	var ringing=[]
	var fx=[]
	var listener=func(kind,side,point,info):
		if side!=0:return
		if kind==&"shoot":
			shots.append(R.qin_degree(point.x))
			attacks.append(game.tick)
			fx.append(a.pick_count[side])
		if kind==&"pulse":strings.append([info.stop,game.tick])
		if kind==&"resonate":plucks.append([info.note,info.stop,game.tick])
	game.cue.connect(listener)
	for i in 520:
		app._process(D.STEP+.000000001)
		var p=game.pilots[0]
		if not attacks.is_empty() and game.tick==attacks.back():
			var q=game.pieces.back()
			var degree=shots.back()
			check(q.kind==D.SHOT and q.side==0 and q.style==R.QIN,"regular shot")
			check(q.radius==10. and q.velocity.x==.0 and q.velocity.y<.0,"unchanged contact")
			var v=app.world.views[q.uid]
			check(v.overtone and v.overtone.visible and not v.dart,"dedicated vibrating silk")
			var glyphs=v.overtone.material_override.get_shader_parameter("gongche")
			check(glyphs!=null and glyphs.get_width()==5*glyphs.get_height(),"five-cell seal strip")
			var shader=v.overtone.get_instance_shader_parameter("pluck")
			check(shader.y==degree and shader.w==5. and shader.z<.0,"single pitch matches sound")
			var mark=preload("res://rift/network/board.gd")._detail(q)
			check(mark.size()==5 and mark[4]==degree,"network pitch follows the original pluck")
			check(app.world.strings[0].touch.visible,"release at the zither")
			var player=app.world.actors[0].qin_player
			check(absf(player.playing_string-(1.+degree))<.01,["finger on selected string",degree,player.playing_string])
			var extra=1 if (a.pick_count[0]-1)%4==2 else 0
			var voice=a.voices[posmod(a.head-1-extra,a.voices.size())]
			check(voice.stream==S.BANK.qin_pick and absf(voice.pitch_scale-R.QIN_TONES[degree])<.0001,["same sample and pitch",game.tick,degree,voice.pitch_scale])
		for row in p.qin_view(game.tick):
			if row[3]==0:ringing.append([row[4],row[5]])
	check(shots.slice(0,5)==[0,1,2,3,4] and shots.size()==16,["five notes and two groups",shots])
	check(attacks.slice(0,5)==[17,41,65,89,113],["single press",attacks])
	check(fx.slice(0,5)==[1,1,1,1,1] and fx.slice(5,13)==[1,2,3,4,1,2,3,4] and fx.slice(13)==[1,1,1],["articulation",fx])
	check(strings==[[0,287],[1,326]],["two beats",strings])
	check(attacks.slice(13)==[366,403,440],"separate normal attacks after planting")
	check(plucks==[[0,0,376],[0,1,391],[1,0,413],[1,1,428],[2,0,450],[2,1,465]],["contact times",plucks])
	check(ringing==[[0,false],[1,true],[0,false],[1,true],[0,false],[1,true]],["live crossings",ringing])
	check(game.pilots[0].kills==5 and game.pilots[0].casts==1,["all real targets",game.pilots[0].kills])
	game.cue.disconnect(listener)
	for j in 12:app._process(D.STEP+.000000001)
	check(app.sim!=game and app.arts.notes and app.sim.tick<10,"loop")
	app.holds[66]=true
	app._step()
	check(not app.arts.running and not app.qin_sequence,"takeover")
	app.holds.clear()
	app._key(KEY_ESCAPE)
	check(app.screen=="menu","menu")
	var duet=D.new(R.QIN,R.QIN,1,207)
	var scene={"screen":"battle","sim":duet}
	duet.summon(duet.pilots[0])
	var first=duet.pieces[0]
	first.age=2.45
	a._chamber(D.STEP,scene,false,false)
	check(a.poem_id==first.uid and a.poem.stream==S.BANK.qin_poem and a.poem.playing,"enter from the actual measure")
	check(is_equal_approx(a.poem_at,first.age) and a.duet_mix>.0,"opening offset and duck")
	var before=a.head
	for k in 7:a.cue(&"volley",1,Vector2.ZERO,{"style":R.QIN,"note":D.qin_voice(k),"beat":k})
	check(a.poem_id==first.uid and a.head==(before+1)%a.voices.size(),"no extra instruments on seven simultaneous hits")
	duet.summon(duet.pilots[1])
	var second=duet.pieces[1]
	second.age=.42
	a._chamber(D.STEP,scene,false,false)
	check(a.poem_id==first.uid and a.poem_at==first.age,"one shared recording")
	a._pause(true)
	check(a.poem.stream_paused,"pause freezes accompaniment")
	a._pause(false)
	check(not a.poem.stream_paused and a.poem.playing,"resume")
	first.dead=true
	a._chamber(D.STEP,scene,false,false)
	check(a.poem_id==second.uid and a.poem_at==second.age,"joins remaining musician")
	a.mix(.3,.0,.0)
	check(a.poem_id==-1 and not a.poem.playing and a.duet_mix==.0,"mute")
	a.mix(.3,.7,.0)
	a._chamber(D.STEP,scene,false,false)
	check(a.poem_id==second.uid and a.poem.playing,"restore to current age")
	second.age=.07
	a._chamber(D.STEP,scene,false,false)
	check(a.poem_at==.07,"rewind")
	second.dead=true
	a._chamber(D.STEP,scene,false,false)
	check(a.poem_id<0 and not a.poem.playing,"no lingering cue")
	a.silence()
	var end=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end:await process_frame
	host.queue_free()
	await process_frame
	await process_frame
	print("Qin notes ",checks," checks, ",errors," errors")
	quit(0 if not errors else 1)
