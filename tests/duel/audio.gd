extends SceneTree
## Exercise actual scene transitions and Duel cues; no sound device required.
## godot --headless --path . --script tests/duel/audio.gd -- --test
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const S=preload("res://rift/presentation/sound.gd")
const Score=preload("res://rift/presentation/score.gd")
var m
var a
var tests=0
var errors=0

func _initialize():run.call_deferred()

func check(ok,label):
	tests+=1
	if not ok:
		errors+=1
		if errors<15:printerr("FAIL ",label)

func muted(bus):
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))

func active():
	var list=[]
	for slot in a.flights:
		if slot.piece:list.append(slot)
	return list

func step(n=1):
	for i in n:m._process(D.STEP)

func songs():
	var score=a.score
	step()
	check(score.music.selected()=="pines","menu music")
	check(score.air.selected()=="ridge","mountain wind")
	check(S.BANK.size()==80 and Score.SONGS.size()==14,"complete scene and weapon banks")
	for key in S.BANK:
		var v=S.BANK[key]
		if key=="qin_poem":
			check(v is AudioStreamWAV and v.stereo and v.get_length()>9.94 and v.get_length()<=10. and v.mix_rate==48000 and v.loop_mode==AudioStreamWAV.LOOP_DISABLED,"single stereo chamber recording")
		else:
			check(v is AudioStreamWAV and not v.stereo and v.get_length()>.05 and v.mix_rate==32000,"asset "+key)
	for key in Score.SONGS:
		var v=Score.SONGS[key]
		check(v is AudioStreamOggVorbis and v.get_length()>8.,"song "+key)
	for stage in 4:
		m.stage=stage
		m.mode=0
		m._start_match()
		step(5)
		check(score.music.selected()==Score.ARENA[stage],"battle song "+str(stage))
		check(score.air.selected()==Score.AIR[stage],"arena weather "+str(stage))
		check(Score.SONGS[Score.ARENA[stage]].loop and Score.SONGS[Score.AIR[stage]].loop,"continuous loops")
		var playing=score.music.current
		m.action("skip")
		step()
		check(score.music.current==playing,"intro to fight without restarting")
		if stage==0:
			m.action("pause")
			step()
			check(a.paused and muted("Battle") and not muted("Foley"),"menu remains audible on pause")
			m.action("resume")
			step()
			check(not a.paused and not muted("Battle"),"audio back")
			m.action("music0")
			check(muted("Music") and not muted("Foley"),"music independently muted")
			m.action("music6")
			m.action("fx0")
			var head=a.head
			a.on_bomb_accent(0,0,2)
			check(muted("Foley") and not muted("Music") and head==a.head and score.hold==0.,"FX mute includes ducking")
			m.action("fx7")
			check(not muted("Foley") and not muted("Music"),"restore")
		m.sim._finish(stage%3,&"ko")
		m._complete()
		step()
		var expected="homeward" if stage%3==0 else "dusk"
		check(score.music.selected()==expected and not Score.SONGS[expected].loop,"result "+str(stage))
		m.result_age=15.
		step()
		check(score.music.selected()=="pines","return to menu theme")
		m.menu()
		step()
	m.action("lesson")
	step()
	check(score.music.selected()=="sky","tutorial")
	m.menu()
	m.action("study")
	step()
	check(score.music.selected()=="sky","study")
	m.action("take3")
	m.world.playing=true
	m.world.rate=2
	var hit=m.world.marker+D.CONTACT[m.world.hero]*D.STEP
	m.world.seek(hit-.011)
	var clip=S.BANK["blow"+str(m.world.hero)]
	var slot=a.head
	step()
	check(a.voices[slot].stream==clip,"viewer crosses contact")
	m.world.playing=false
	slot=a.head
	m.world.seek(hit-.07)
	step()
	m.world.seek(hit+.07)
	step()
	check(a.head==slot,"scrubbing does not cast")
	m.menu()

var bridal_step=-1
var bridal_cast=-1
var bridal_sweep=-1

func bridal_cue(kind,side,_point,_info):
	if side!=0:return
	if kind==&"bomb":bridal_cast=bridal_step
	if kind==&"sweep":bridal_sweep=bridal_step

func bridal_music():
	var song=a.score.music
	var drum=a.score.bridal_beat
	var bride=preload("res://rift/game/roster.gd").BRIDE
	check(drum.bus=="Music" and drum.stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,"non-looping bridal accent")
	for name_ in ["bride_veil","bride_flow"]:
		check(Score.SONGS[name_].loop,"loop "+name_)
	m.menu()
	m._key(KEY_2)
	m._key(KEY_V)
	m.action("take0")
	step()
	check(m.world.hero==bride and song.selected()=="bride_veil","bridal study")
	m.action("take2")
	step()
	check(song.selected()=="bride_flow","parasol music")
	var which=song.current
	m.action("take3")
	step()
	check(song.current==which and song.selected()=="bride_flow","continuous action music")
	var hit=m.world.marker+D.CONTACT[bride]*D.STEP
	m.world.playing=false
	m.world.seek(hit-.012)
	step()
	m.world.seek(hit+.01)
	step()
	check(not drum.playing,"scrub skips the drum")
	m.world.seek(hit-.012)
	m.world.playing=true
	step()
	check(drum.playing,"viewer hits the drum on the bow")
	m._key(KEY_LEFT)
	check(not drum.playing,"stepping back silences the accent")
	m.action("take5")
	step()
	check(song.selected()=="bride_veil","exit cadence")
	m._key(KEY_A)
	step()
	check(song.selected()=="sky","another actor keeps original score")
	m._key(KEY_D)
	m._key(KEY_V)
	for manual in [true,false]:
		m._key(KEY_F3)
		step()
		check(m.showing_ultimate and song.selected()=="bride_flow","drill music")
		var cue=D.ACCENTS[bride].find(D.CONTACT[bride])
		a.on_bomb_accent(1,bride,cue)
		check(not drum.playing,"other lane cannot trigger the drum")
		m.sim.cue.connect(bridal_cue)
		bridal_sweep=-1
		bridal_cast=-1
		var early=false
		for t in 170:
			bridal_step=t
			if manual and t==7:m._key(KEY_X)
			step()
			if bridal_sweep>=0:break
			if drum.playing:early=true
		check(bridal_cast>=0 and bridal_sweep-bridal_cast==D.CONTACT[bride],"ritual timing")
		check(not early and drum.playing,"accent only at sweep "+str(manual))
		if manual:check(bridal_cast<12,"early X")
		m.action("pause")
		step()
		check(drum.stream_paused,"paused drum")
		m.action("resume")
		step()
		check(not drum.stream_paused,"drum resumes")
		m.menu()
		step()
		check(not drum.playing,"no stale musical accent")
	m.mode=0
	m._start_match()
	m.action("skip")
	step(2)
	a.on_bomb_accent(0,bride,D.ACCENTS[bride].find(D.CONTACT[bride]))
	check(song.selected()==Score.ARENA[m.live_stage] and not drum.playing,"regular battle keeps arena score")
	m.menu()
	m._key(KEY_1)
	step()

func paint(label:String):
	m.ui.queue_redraw()
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--audio-shots"):
		root.get_texture().get_image().save_png("res://.rift-work/score/"+label+".png")

func gallery():
	m.menu()
	m.fade=0.
	var values=[m.music,m.fx,m.stage,m.left,m.right,m.mode]
	m.action("settings")
	await paint("settings")
	check(m.ui.hit_at(Vector2(1030,729))=="listen","settings audition target")
	m.action("listen")
	step(2)
	check(m.modal=="listen" and not a.paused,"open from settings")
	for i in 6:
		if i>0:m._key(KEY_RIGHT)
		step(3)
		check(a.score.music.selected()==Score.PLAYLIST[i],"listen to "+str(i))
		m._key(KEY_1+i)
		step(D.CONTACT[i]+2)
		check(a.preview_role==i and a.voices[(a.head+a.voices.size()-1)%a.voices.size()].stream==S.BANK["blow"+str(i)],"audition accent "+str(i))
		if i==2:
			await paint("listen")
			for j in 6:
				check(m.ui.hit_at(Vector2(563,288+70*j))=="track"+str(j),"song button "+str(j))
				check(m.ui.hit_at(Vector2(1099,288+70*j))=="hear"+str(j),"accent button "+str(j))
			var bar=Vector2(530.5,778)
			check(m.ui.hit_at(bar)=="position","music position hit target")
			m._press(99,bar,true)
			m._press(99,bar,false)
			# Seek commands are consumed by the mix thread.
			var player=a.score.music.players[a.score.music.current]
			var half=player.stream.get_length()*.5
			var deadline=Time.get_ticks_msec()+550
			while player.get_playback_position()<half-.1 and Time.get_ticks_msec()<deadline:await process_frame
			check(absf(player.get_playback_position()-half)<.65,"seek into the middle of a song")
	m._key(KEY_SPACE)
	step()
	check(a.solo and a.score.music.players[a.score.music.current].volume_db<=-79.,"isolate FX")
	m._key(KEY_ESCAPE)
	step()
	check(m.modal=="settings" and not a.solo and a.preview_role<0,"return to settings")
	m._key(KEY_ESCAPE)
	m._key(KEY_M)
	step()
	check(m.modal=="listen","direct M")
	m._key(KEY_ESCAPE)
	step()
	check(m.modal=="" and a.score.music.selected()=="pines" and [m.music,m.fx,m.stage,m.left,m.right,m.mode]==values,"listening does not change profile")

func accents():
	for hero in 6:
		m._pick(hero)
		m.action("ultimate")
		a.rewind()
		var seen=[]
		var wood=[]
		var contact=[]
		for f in 110:
			var cur=a.head
			m.sim.advance([{"bomb":f==0},{}])
			while cur!=a.head:
				var key=S.BANK.find_key(a.voices[cur].stream)
				if key.begins_with("blow"):seen.append([f,key])
				if key.begins_with("casket"):wood.append([f,key])
				cur=(cur+1)%a.voices.size()
			if m.sim.pilots[0].cleared>0 and contact.is_empty():contact.append(f)
		check(wood==([[7,"casket_knock"],[21,"casket_clasp"],[88,"casket_lid"]] if hero==R.BRIDE else []),"knock, lock, return "+str(wood))
		check(seen==[[D.CONTACT[hero],"blow"+str(hero)]],"one contact "+str(hero)+" "+str(seen))
		check(contact==[D.CONTACT[hero]],"clear coincides with audio "+str(hero))
		check(a.score.reduction>=6.,"foreground impact "+str(hero))
		m.menu()

func fireball():
	m.stage=1
	m.left=0
	m.right=1
	m.mode=1
	m._start_match()
	m.action("skip")
	m.sim.waves=false
	var sim=m.sim
	var p=sim.pilots
	sim.send(p[0],D.EXTRA,Vector2(400,220))
	step()
	check(active().is_empty(),"no fire sound from pursuit portal")
	sim.pieces.clear()
	var q=sim.send(p[0],D.ORB,Vector2(400,330))
	step(2)
	check(active().size()==1,"flying ember")
	if active().is_empty():return
	var slot=active()[0]
	check(slot.pan.pan<-.4,"initial pan")
	m.action("pause")
	step(2)
	check(slot.player.stream_paused,"freeze flight")
	m.action("resume")
	step(36)
	check(slot.pan.pan>.15 and not slot.player.stream_paused,"travel into other lane")
	step(6)
	check(active().is_empty(),"land stops flight")
	sim._hit(q,100,p[1],0)
	a.present(D.STEP,m)
	check(active().size()==1 and active()[0].piece.kind==D.RETURN and active()[0].pan.pan>.05,"first return")
	if active().is_empty():return
	var back=active()[0].piece
	for i in 3:
		while back.transit>.0:sim.advance([{"hold":true},{"hold":true}])
		sim._hit(back,100,p[back.side],0)
		a.present(D.STEP,m)
		check(active().size()==1,"one flight per rebound")
		if active().is_empty():return
		back=active()[0].piece
		check(back.rally==mini(i+2,3) and back.reflected_extra==(i==2),"new flight carries rally number")
	check(active().size()==1 and active()[0].piece.reflected_extra and active()[0].pan.pan<.0,"reflected extra")
	a.rewind()
	check(active().is_empty() and a.last.is_empty() and a.score.hold==0.,"clear stale FX")
	m.menu()

func review():
	m.mode=0
	m._start_match()
	m.action("skip")
	m._key(KEY_X)
	step(82)
	m.sim._finish(0,&"ko")
	m._complete()
	m.action("review")
	step(2)
	check(a.score.music.selected()==Score.ARENA[m.live_stage],"replay stage")
	m.action("review_play")
	step()
	check(a.paused,"pause replay")
	var head=a.head
	m._seek_review(66)
	check(a.head==head and active().is_empty(),"seek never plays skipped accents")
	m.action("review_play")
	step()
	check(not a.paused,"replay resume")
	m.action("review_done")
	step()
	check(a.score.music.selected()=="homeward","replay exit")
	m.menu()

func steel():
	for layer in [S.Swords.STEEL,S.Swords.EDGE]:
		check(layer.stereo and layer.mix_rate==32000 and layer.format==AudioStreamWAV.FORMAT_16_BITS,"uncompressed spatial blades")
		# Godot wraps before loop_end. The extra frame is the first stereo
		# sample again so interpolation across the seam is continuous.
		var size=200000 if layer==S.Swords.STEEL else 153600
		check(layer.loop_mode==AudioStreamWAV.LOOP_FORWARD and layer.loop_begin==0 and layer.loop_end==size,"exact period")
		var pcm=layer.data
		check(pcm.size()==4*(size+1) and pcm.slice(-4)==pcm.slice(0,4),"interpolation guard frame")
	check(S.Swords.STEEL.get_length()!=S.Swords.EDGE.get_length(),"independent periods")
	m.menu()
	m._pick(R.SWORD)
	m.action("demo")
	step(48)
	check(a.preview.active and a.preview.players[1].bus=="Battle","menu charging")
	m._pick(R.BRIDE)
	check(not a.preview.active,"hero switch")
	m._pick(R.SWORD)
	m.action("study")
	m.action("take2")
	m.world.rate=2
	step(12)
	check(not a.preview.active,"no sound in the study lead-in")
	step(63)
	check(a.preview.active,"viewer follows hand")
	m.world.playing=false
	step()
	check(a.preview.players[1].stream_paused,"frozen viewer")
	m.world.seek(m.world.marker+.3)
	m.world.playing=true
	step(6)
	check(not a.preview.active,"no hold beyond study release")
	m.menu()
	m.mode=1
	m.left=R.SWORD
	m.right=R.SWORD
	m._start_match()
	m.action("skip")
	var sim=m.sim
	sim.waves=false
	var left=a.blades[0]
	var right=a.blades[1]
	sim.pilots[0].energy=30
	sim.pilots[1].energy=0
	var up={"fire":false}
	var hold={"fire":false,"hold":true}
	for i in 7:
		sim.advance([hold,up])
		a.present(D.STEP,m)
	check(not left.active and not right.active,"tap cannot wake the blades")
	sim.advance([up,up])
	for i in 256:
		sim.advance([hold,hold])
		a.present(D.STEP,m)
		if i==48:
			check(left.active and right.active,"before the glint")
			check(left.players[0].bus=="Lane0" and right.players[1].bus=="Lane1","independent lanes")
		if i==82:
			a.present(D.STEP,m,true)
			check(left.players[0].stream_paused and right.players[1].stream_paused,"network or orientation freeze")
			a.present(D.STEP,m)
			check(not right.players[0].stream_paused and right.active,"resume without another trigger")
	check(sim.pilots[1].tier==1 and right.active and right.level.y>.5 and left.level.y>right.level.y,"remain live at cap, brighter at higher ranks")
	for v in right.players:check(v.playing,"voices protected from attack pool")
	sim._hurt(sim.pilots[1],1,D.BOLT)
	for i in 5:
		sim.advance([hold,up])
		a.present(D.STEP,m)
	check(left.active and not right.active,"injury cancels only the affected side")
	a.mix(.6,.0)
	check(not left.active and not a.peaks[1].active and not left.players[0].playing,"effects mute")
	a.mix(.6,.7)
	a.present(D.STEP,m)
	check(left.active,"unmute during hold")
	a.rewind()
	check(not left.active and not right.active,"seek clears both beds")
	for i in 12:a.present(D.STEP,m)
	check(left.active,"rebuild held pose from current tick")
	for i in 5:
		sim.advance([up,up])
		a.present(D.STEP,m)
	check(not left.active and sim.pilots[0].cast_level==3,"quiet gap before contact")
	for i in 70:
		sim.advance([up,up])
		a.present(D.STEP,m)
	check(a.peaks[1].active and a.peaks[1].players[1].bus=="Lane1" and a.peaks[1].level.y>.2,"peak answers on receiving side")
	sim.summon(sim.pilots[1])
	a.present(D.STEP,m)
	check(a.peaks[1].active and not a.peaks[0].active,"an opposing summon never silences the draw")
	var opposite=sim.manifestation(1)
	opposite.age=.91
	for i in 2:
		sim.advance([up,up])
		a.present(D.STEP,m)
	check(a.peaks[0].active and a.peaks[1].active and a.peaks[0].players[1].bus=="Lane0","both peaks draw independently")
	m.menu()
	check(not a.preview.active and a.active_empty(),"no residual sword bed")

func peak():
	var sim=D.new()
	sim.waves=false
	sim.practice=true
	sim.passive=true
	a.mix(.6,.7)
	a.follow(sim)
	sim.summon(sim.pilots[0])
	var start=a.head
	var idle=[{"fire":false},{"fire":false}]
	for i in 54:sim.advance(idle)
	check(a.voices[start].stream==S.BANK.sheath and a.voices[start].bus=="Court1","steel rises on the receiving side")
	var mark=a.head
	for i in 26:sim.advance(idle)
	check(mark==a.head,"no early flight sound")
	sim.advance(idle)
	check(a.voices[mark].stream==S.BANK.sword_wind and a.voices[mark].bus=="Lane1","live release uses one falling wind")
	check(a.head==(mark+2)%a.voices.size(),"one wind and one cloth for all five blades")
	var broken=a.head
	sim.summon(sim.pilots[1])
	check(a.voices[broken].stream==S.BANK.veil_arrival,"opposing arrival")
	var mountain=sim.manifestation(0)
	mountain.age=mountain.life-D.STEP
	broken=a.head
	sim.advance(idle)
	check(a.voices[broken].stream==S.BANK.frost,"mist and stone at expiry")
	a.rewind()

func mourning():
	var sim=D.new(D.R.BRIDE,D.R.BEAST,1,734)
	sim.waves=false
	sim.practice=true
	sim.passive=true
	a.mix(.6,.7)
	a.follow(sim)
	var idle=[{"fire":false},{"fire":false}]
	for k in 2:
		a.rewind()
		var first=a.head
		sim.summon(sim.pilots[0])
		check(a.voices[first].stream==S.BANK.veil_arrival and a.voices[first].bus=="Court1","arrival on the defending bank")
		var hand=a.head
		for i in 54:sim.advance(idle)
		check(a.voices[hand].stream==S.BANK.veil_knock and a.voices[hand].bus=="Court1","knock on the sealed lamp")
		check(S.BANK.veil_knock.get_length()/a.voices[hand].pitch_scale<=D.WINDUP,"knock fits warning")
		var next=a.head
		if k==0:
			for i in 26:sim.advance(idle)
			check(a.head==next,"no chime before release")
			sim.advance(idle)
			check(a.voices[next].stream==S.BANK.veil_open and a.voices[next].bus=="Court1","paper opens on volley")
			check(a.head==(next+1)%a.voices.size(),"one chime for all seven petals")
		var broken=a.head
		sim.summon(sim.pilots[1])
		if k==0:check(a.voices[broken].stream==S.BANK.birth,"other bank enters independently")
		var lamp=sim.manifestation(0)
		check(lamp!=null,"opposing summon cannot put out lamp")
		lamp.age=lamp.life-D.STEP
		broken=a.head
		sim.advance(idle)
		check(a.voices[broken].stream==S.BANK.veil_snuff and a.voices[broken].bus=="Court1","lamp fades on its own bank")
		check(not a.voices[hand].playing,"no further knocks after expiry")
		var other=sim.manifestation(1)
		other.age=other.life-D.STEP
		sim.advance(idle)
	a.rewind()

func bell():
	m.menu()
	m._key(KEY_4)
	m._key(KEY_V)
	m.action("take0")
	var s=m.world
	check(s.hero==D.R.BEAST and not S.BANK.shell.stereo,"mono bell")
	check(S.BANK.shell.loop_mode==AudioStreamWAV.LOOP_DISABLED,"single strike")
	for i in 3:
		var at=s.actor.keeper.TAPS[i]
		s.playing=false
		var slot=a.head
		s.seek(at-.009)
		step()
		s.seek(at+.009)
		step()
		check(a.head==slot,"silent bell while scrubbing")
		s.seek(at-.009)
		s.playing=true
		step(5)
		check(a.voices[slot].stream==S.BANK.shell,"bronze on the turn")
		check(a.head==(slot+1)%a.voices.size(),"one strike per crossing")
	m.menu()
	m._key(KEY_4)
	m.world.rest_age=1.88
	m.world.rest_mix=1.
	var pos=a.head
	step()
	check(a.voices[pos].stream==S.BANK.shell and a.voices[pos].volume_db< -16.,"quiet lobby bell")

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	m=Game.instantiate()
	root.add_child(m)
	m.set_process_input(false)
	m.set_process(false)
	a=m.audio
	songs()
	bridal_music()
	await gallery()
	accents()
	fireball()
	review()
	peak()
	mourning()
	steel()
	bell()
	a.silence()
	var end=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end:await process_frame
	m.free()
	await process_frame
	print("Audio ",tests," checks ",errors," errors")
	quit(1 if errors else 0)
