extends SceneTree
## Verify the real X, O, F3, study and library paths. Pass -- --test.
const Game=preload("res://rift/Rift.tscn")
const Sound=preload("res://rift/presentation/sound.gd")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
var m
var a
var count=0
var errors=0
func check(ok,label):
	count+=1
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func _initialize():go.call_deferred()

func voice(player:int,take:int):
	check(a.heard==take,"selected take "+str(take))
	check(a.lines[player].stream==Sound.CALLS[take] and a.lines[player].playing,"audible "+str(player))
	for i in 3:
		if i!=player:check(not a.lines[i].playing,"one speaker")

func quiet():
	for line in a.lines:check(not line.playing and not line.stream_paused,"no leftover calls")

func check_mix(lane:int,talking:bool):
	a.last.clear()
	a.cue(&"hit",lane,Vector2(50,50),{})
	var hit=a.voices[posmod(a.head-1,a.voices.size())]
	check(hit.stream==Sound.BANK.strike and is_equal_approx(hit.volume_db,-26.8 if talking else -22.),"hit follows speech")
	a.cue(&"prepare",lane,Vector2.ZERO,{})
	var alert=a.voices[posmod(a.head-1,a.voices.size())]
	check(alert.stream==Sound.BANK.alarm and is_equal_approx(alert.volume_db,-15.),"danger always audible")

func check_cut(lane:int,db:float):
	a.on_bomb_accent(lane,R.SWORD,D.ACCENTS[R.SWORD].find(D.CONTACT[R.SWORD]))
	var cut=a.voices[posmod(a.head-1,a.voices.size())]
	check(cut.stream==Sound.BANK.blow0 and is_equal_approx(cut.volume_db,db),"sword impact level "+str(lane))

func advance(n:int):
	for i in n:m._process(D.STEP)

func go():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	m.fade=0.
	a=m.audio
	check(m.get_window().title.ends_with("elevenlabs.io"),"noncommercial voice credit")
	for stream in Sound.CALLS:
		check(stream is AudioStreamWAV and stream.mix_rate==32000 and not stream.stereo and stream.get_length()>1. and stream.get_length()<2.2,"line file")
		check(stream.format==AudioStreamWAV.FORMAT_16_BITS and stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,"lossless one-shot voice")
	check(m.speech==6,"default dialogue")
	m.action("settings")
	advance(30)
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		check(m.ui.hit_at(Vector2(621,400))=="speech-","speech row")
		check(m.ui.hit_at(Vector2(1021,335))=="fx+","effects row")
		if OS.get_cmdline_user_args().has("--audio-shots"):
			root.get_texture().get_image().save_png("res://.rift-work/voices/mix.png")
	m.action("speech-")
	m._write_profile()
	m.action("speech10")
	check(m.speech==10 and m.fx==7,"speech controls")
	m._read_profile()
	m._apply_options()
	check(m.speech==5 and is_equal_approx(a.speech_level,.5),"recall speech")
	m.saved.erase_section_key("local","speech")
	m.saved.set_value("local","fx",0)
	m._read_profile()
	check(m.speech==0,"legacy mute")
	m.action("fx7")
	m.action("speech6")
	m.action("back")
	m._key(KEY_M)
	advance(30)
	for i in 4:
		m._key(KEY_1)
		advance(2)
		voice(0,i%3)
		if i==1:
			await process_frame
			await process_frame
			if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--audio-shots"):
				root.get_texture().get_image().save_png("res://.rift-work/voices/words.png")
	m._key(KEY_2)
	advance(1)
	quiet()
	m._key(KEY_ESCAPE)
	m._key(KEY_1)
	for i in 3:
		m._key(KEY_F3)
		m._key(KEY_X)
		advance(2)
		voice(1,i)
	m._key(KEY_ESCAPE)
	quiet()
	m._key(KEY_V)
	m.action("take3")
	m.world.rate=2
	m.world.seek(m.world.marker-.01)
	advance(1)
	voice(0,0)
	m._key(KEY_LEFT)
	quiet()
	m._key(KEY_ESCAPE)
	for lane in 2:
		m.menu()
		m.left=R.SWORD if lane==0 else R.BRIDE
		m.right=R.SWORD if lane==1 else R.BRIDE
		m.mode=1
		m._start_match()
		m.action("skip")
		m.sim.waves=false
		check_mix(lane,false)
		var key=KEY_X if lane==0 else KEY_O
		m._key(key)
		advance(2)
		voice(1+lane,0)
		check(a.lines[1+lane].bus=="Call"+str(lane),"lane routing")
		check_mix(1-lane,true)
		m.action("pause")
		advance(1)
		check(a.lines[1+lane].stream_paused,"speech pause")
		m.action("resume")
		advance(1)
		check(not a.lines[1+lane].stream_paused,"speech resume")
		advance(57)
		m._key(key)
		advance(2)
		voice(1+lane,1)
		advance(8)
		m._key(key)
		advance(2)
		check(m.sim.pilots[lane].bombs_cast==2 and a.heard==1,"rejected key cannot trigger speech")
		m.sim._finish(0,&"ko")
		m._complete()
		m.action("review")
		m._seek_review(58)
		quiet()
		advance(4)
		voice(1+lane,1)
		m._seek_review(64)
		quiet()
		check_mix(lane,false)
		m._seek_review(0)
		advance(2)
		voice(1+lane,0)
		m.action("review_done")
		quiet()
	m.menu()
	m.action("fx0")
	m._key(KEY_M)
	m._key(KEY_1)
	advance(3)
	voice(0,0)
	var db=AudioServer.get_bus_index("Dialogue")
	var fb=AudioServer.get_bus_index("Foley")
	check(not AudioServer.is_bus_mute(db) and AudioServer.is_bus_mute(fb),"speech independent of effects")
	m._key(KEY_ESCAPE)
	m.action("settings")
	m.action("speech0")
	quiet()
	m.action("fx7")
	m._key(KEY_M)
	m._key(KEY_1)
	advance(3)
	check(a.preview_role==R.SWORD and AudioServer.is_bus_mute(db) and not AudioServer.is_bus_mute(fb),"effects with speech muted")
	quiet()
	check_cut(-1,-1.)
	m._key(KEY_ESCAPE)
	m.action("speech6")
	m.action("music0")
	m._key(KEY_M)
	m._key(KEY_1)
	advance(3)
	voice(0,0)
	check(not AudioServer.is_bus_mute(db) and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")),"speech independent of music")
	check_cut(-1,-4.9)
	a.rewind()
	a._guard(0,R.SWORD,1)
	a._guard(1,R.SWORD,2)
	check_cut(0,-7.)
	check_cut(1,-6.4)
	a.rewind()
	check_cut(1,-1.)
	a.silence()
	var deadline=Time.get_ticks_msec()+270
	while Time.get_ticks_msec()<deadline:await process_frame
	m.free()
	await process_frame
	print("Speech ",count," checks ",errors," errors")
	quit(1 if errors else 0)
