extends Node
## Scene owner. The only authoritative clock in an active match is Duel.STEP.
const Tape=preload("res://rift/game/tape.gd")
const Direct=preload("res://rift/network/direct.gd")
const BombPractice=preload("res://rift/game/bomb_practice.gd")
const ArtStudy=preload("res://rift/game/arts.gd")
const Lesson=preload("res://rift/game/lesson.gd")
const Study=preload("res://rift/presentation/study.gd")
const UI=preload("res://rift/ui/interface.gd")
const R=preload("res://rift/game/roster.gd")
const D=preload("res://rift/game/duel.gd")
const Bot=preload("res://rift/game/opponent.gd")
const Lobby=preload("res://rift/presentation/lobby.gd")
const Battle=preload("res://rift/presentation/battle.gd")
const Sound=preload("res://rift/presentation/sound.gd")
const SAVE_PATH="user://duel.cfg"
var world
var sim
const Online=preload("res://rift/network/online.gd")
var online:Online
var direct:Direct
var bot
var spectator=false
var lesson=null
var tape
var judged=null
var guest
var auto_tier=0
var showing_ultimate=false
var moon_preview=false
var moon_close=false
var moon_framed=false
var arts:ArtStudy
# Only the sword showcase schedules extra time at each rank.
# Ordinary F3, manual holds, replays and combat have no timing overrides.
const SWORD_LEAD=21
const SWORD_STAY=39
const SWORD_WATCH=111
var sword_preview=false
var sword_sequence=false
var forge_sequence=false
var qin_sequence=false
var duet_only=false
var duet_close=false
var duet_framed=false
var sword_release=0
var lantern_preview=false
var paper_preview=false
var formation_preview=-1
var fire_drill=0
var touring=false
var clear_sky=false
var serve_at=0
var serve_count=0
var server_side=0
var choice_rank=2
var bomb_pattern:BombPractice
var passive=false
# F2 keeps the original battlefield seed. These two opponent seeds play
# through all three sword ranks with the new waves using normal controls.
# The fixed F2 exhibition needs an unboosted rift *before* the shrine.
# Opponent intelligence and seeds for every normal match are untouched.
const SHOWCASE_BOT_SEED=7953
var replay_ticket=-1
var preview_choices={}
var ui
var audio
var screen="menu"
var modal=""
var back_target=""
var clock=0.
var intro=0.
var finish_age=0.
var bank=0.
var fade=1.
var message_time=.0
var message=""
var left=0
var right=1
var mode=0
var level=1
var stage=0
var live_stage=0
var selecting=0
var page=0
var record=0
var new_record=false
var round_no=0
var run_score=0
var checkpoint=0
var progress=[]
var clears=[-1,-1,-1,-1,-1,-1]
var trial_record=0
var earned=false
var music=6
var fx=7
var speech=6
var full=false
var reduced=false
var touch_ui=false
# Provided only by the phone scene. Desktop and the browser client keep
# their own input and rendering paths.
var handset
var auto_fire=true
var shot_trails=false
var quiet_test=false
var hitboxes=false
var inspect_hold=false
var inspect_next=false
var demo_cued=false
var quitting=false
var stick=-1
var stick_vec=Vector2.ZERO
var stick_base=Vector2.ZERO
var holds={}
var triggers={}
var turn_pointer=-1
var scrubber=-1
var drag_tick=-1
var pending_bomb=[false,false]
var pending_shot=[false,false]
var charge_pressed=[false,false]
var tap=[false,false]
var saved=ConfigFile.new()
var pad_axis=[false,false]
var result_age=.0
var result_side=0
var album_auto=false
const ALBUM_HOLD=4.8

func _ready():
	get_tree().auto_accept_quit=false
	var title="引魂伞" if ProjectSettings.get_setting("application/config/bride_edition",false) else "Split Rift"
	get_window().title="裂隙斗法 · %s %s | elevenlabs.io"%[title,ProjectSettings.get_setting("application/config/version","")]
	quiet_test=OS.get_cmdline_user_args().has("--test") or OS.get_cmdline_user_args().has("--lanterns") or DisplayServer.get_name()=="headless"
	touch_ui=handset!=null or (DisplayServer.is_touchscreen_available() and OS.has_feature("mobile"))
	if handset:reduced=true
	if not quiet_test:_load_data()
	if handset:
		touch_ui=true
		full=false
	if full:_fullscreen(true)
	audio=Sound.new()
	add_child(audio)
	var layer=CanvasLayer.new()
	add_child(layer)
	ui=UI.new(self)
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu()
	_apply_options()
	_launch_options()

func _launch_options():
	var args=OS.get_cmdline_user_args()
	if quiet_test and args.has("--hitboxes"):
		hitboxes=true
		mode=3
		passive=false
		auto_fire=true
		_start_match()
		screen="battle"
		return
	# Optional actor shortcuts use the existing no-save study profile.
	var paper=quiet_test and args.has("--paper-bride")
	var preview=args.has("--lanterns") or paper
	var bride_demo=preview or args.has("--tug") or (args.is_empty() and ProjectSettings.get_setting("application/config/bride_edition",false))
	if bride_demo:
		left=R.BRIDE
		right=R.QIN
		stage=1
		menu()
	if preview:
		paper_preview=paper
		action("lanterns")
		if paper_preview:auto_tier=2
		lantern_preview=true
		return
	var qin_demo=quiet_test and args.has("--qin")
	var hand_demo=quiet_test and args.has("--study") and (args.has("--beast") or args.has("--seal"))
	if qin_demo:_pick(R.QIN)
	elif hand_demo:_pick(R.BEAST if args.has("--beast") else R.SEAL)
	if quiet_test and args.has("--endings"):
		_album(R.BRIDE,false,true)
		return
	if quiet_test and args.has("--formations"):
		for key in ["left","right","mode","stage","passive","auto_fire"]:
			preview_choices[key]=get(key)
		left=R.SWORD
		right=R.BRIDE
		mode=3
		stage=1
		passive=true
		auto_fire=false
		formation_preview=0
		_start_match()
	elif quiet_test and args.has("--moon-fox"):
		# Show the ordinary third charge on the opposite field, leaving
		# the target free of auto-fire so all three gestures can play.
		left=R.BEAST
		right=R.SEAL
		stage=1
		auto_fire=false
		action("ultimate")
		action("auto3")
	elif quiet_test and args.has("--mourning"):
		left=R.BRIDE
		right=R.BEAST
		stage=1
		auto_fire=false
		action("ultimate")
		action("auto3")
	elif quiet_test and (args.has("--qin-tide") or args.has("--qin-duet") or args.has("--qin-notes") or args.has("--qin-cross")):
		duet_only=args.has("--qin-duet")
		duet_close=duet_only and args.has("--qin-close")
		left=R.QIN
		right=R.BRIDE
		stage=1
		qin_sequence=true
		if args.has("--qin-notes") or args.has("--qin-cross"):auto_fire=false
		action("arts")
	elif quiet_test and args.has("--forge"):
		left=R.FORGE
		right=R.BRIDE
		stage=1
		forge_sequence=true
		action("arts")
	elif quiet_test and args.has("--six-arts"):
		left=R.SWORD
		right=R.BRIDE
		action("arts")
	elif quiet_test and args.has("--sword-focus"):
		left=R.SWORD
		right=R.BRIDE
		stage=1
		auto_fire=false
		action("sword_focus")
	elif quiet_test and args.has("--red-thread"):
		# A normal F4 exchange. Neither the finishing hit nor the flower
		# is scripted. Moving out of the path can still change the rally.
		left=R.BRIDE
		right=R.SWORD
		stage=1
		auto_fire=true
		action("fire_drill")
	elif args.has("--lan"):
		action("lan")
	elif args.has("--flight"):
		action("flight")
	elif args.has("--ultimate"):
		action("ultimate")
	elif args.has("--lesson"):
		action("lesson")
	elif args.has("--fire-drill"):
		if quiet_test and args.has("--river"):stage=1
		action("fire_drill")
	elif args.has("--study") or bride_demo:
		action("study")
		if qin_demo or bride_demo:world.select(0)
		elif hand_demo:
			world.select(0)
			world.point(Study.HANDS)
	elif args.has("--watch"):
		mode=0
		action("watch")
	elif args.has("--practice"):
		action("practice")

func _load_data():
	if saved.load(SAVE_PATH)==OK:_read_profile()

func _read_profile():
	var options=["left","right","stage","level","mode","music","fx","record","speech"]
	var hi=[5,5,3,2,3,10,10,999999999,10]
	for i in options.size():
		var key=options[i]
		var val=saved.get_value("local",key,get(key))
		if typeof(val)==TYPE_INT:set(key,clampi(val,0,hi[i]))
	# Respect an existing muted profile on its first run with dialogue.
	if fx==0 and not saved.has_section_key("local","speech"):speech=0
	var ranks=saved.get_value("local","clears",[])
	if typeof(ranks)==TYPE_ARRAY and ranks.size()==6:
		for i in 6:
			if typeof(ranks[i])==TYPE_INT:clears[i]=clampi(ranks[i],-1,2)
	var best=saved.get_value("local","trial_record",0)
	if typeof(best)==TYPE_INT:trial_record=clampi(best,0,999999999)
	for key in ["full","reduced","touch_ui","auto_fire","shot_trails"]:
		var val=saved.get_value("local",key,get(key))
		if typeof(val)==TYPE_BOOL:set(key,val)
	var data=saved.get_value("local","progress",[])
	var high=[4,5,5,3,2,999999999]
	if typeof(data)!=TYPE_ARRAY or data.size()!=6:return
	for i in data.size():
		if typeof(data[i])!=TYPE_INT or data[i]<0 or data[i]>high[i]:return
	progress=data
	checkpoint=progress[0]

func _write_profile():
	for key in ["left","right","stage","level","mode","music","fx","speech","record","full","reduced","touch_ui","auto_fire","shot_trails","progress","clears","trial_record"]:
		var value=lesson.prior if key=="mode" and lesson else get(key)
		saved.set_value("local",key,preview_choices.get(key,value))

func _save_data():
	if quiet_test:return
	_write_profile()
	if saved.save(SAVE_PATH)!=OK:
		message="无法写入本地记录，请检查磁盘空间或目录权限。"
		message_time=4.

func _notification(what):
	if what in [NOTIFICATION_WM_MOUSE_EXIT,NOTIFICATION_APPLICATION_FOCUS_OUT] and ui!=null:
		ui.cursor=Vector2(-10,-10)
		ui.menu_tips.clear()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and ui!=null and not quiet_test:
		if not online and modal=="" and screen in ["battle","intro"]:_open("pause")
		if screen=="review":tape.playing=false
		_clear_inputs()
	elif what==NOTIFICATION_WM_CLOSE_REQUEST and ui!=null:
		_close_game()

func _close_game():
	if quitting:return
	quitting=true
	_close_room()
	_save_data()
	set_process_input(false)
	set_process(false)
	audio.silence()
	# The mixer runs on wall time. A long frame or a fixed-step recording
	# can consume a scene timer before the audio thread has seen the stop.
	var deadline=Time.get_ticks_msec()+240
	while Time.get_ticks_msec()<deadline:await get_tree().process_frame
	get_tree().quit()

func _clear_inputs():
	if handset:handset.reset_fingers()
	pending_bomb=[false,false]
	pending_shot=[false,false]
	charge_pressed=[false,false]
	tap=[false,false]
	stick=-1
	turn_pointer=-1
	scrubber=-1
	drag_tick=-1
	stick_vec=Vector2.ZERO
	holds.clear()
	triggers.clear()

func _apply_options():
	audio.mix(music*.1,fx*.1,speech*.1)
	if world:
		world.stage.env.glow_enabled=not reduced
		if world is Battle:
			world.reduced=reduced
			world.shot_trails=shot_trails
		elif world is Lobby or world is Study:
			world.easy=reduced
			world.actor.reduced=reduced
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED if reduced else Viewport.MSAA_2X
	if handset:handset.quality(reduced)

func _fullscreen(new_value):
	full=new_value
	if not quiet_test:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)

func _replace(node):
	audio.stop_preview()
	if world:
		remove_child(world)
		world.queue_free()
	world=node
	if handset and touring and world is Battle:world.portrait_flight=handset.upright
	add_child(world)
	_clear_inputs()
	ui.hits.clear()
	ui.keyboard=""
	fade=.85
	_apply_options()

func choice():
	return right if mode==1 and selecting==1 else left

func enemy():
	return _opponents()[0] if mode==2 else right

func _opponents():
	var order=[]
	for n in 6:
		var id=(right+n)%6
		if id!=left:order.append(id)
	return order

func _close_online():
	if online:online.close()
	online=null

func _online_poll():
	online.poll()
	if online.state=="error":
		var error=online.note
		if screen!="menu":menu()
		else:
			_close_online()
			_open("")
		message=error
		message_time=5.
		return
	if online.state!="matched" or modal!="online":return
	var info=online.match_info
	preview_choices={"mode":mode,"left":left,"right":right,"stage":stage,"level":level}
	left=int(info.heroes[0])
	right=int(info.heroes[1])
	stage=int(info.stage)
	level=1
	mode=1
	selecting=0
	spectator=false
	_clear_inputs()
	ui.hits.clear()
	_start_match()

func _online_frames(dt):
	if online.state=="matched":online.ready()
	bank+=dt
	if bank>=D.STEP:
		bank=fmod(bank,D.STEP)
		if modal=="":online.input(_player(0))
		else:online.input({"move":Vector2.ZERO,"hold":false,"fire":false,"shake":false,"bomb":false})
	# Consume already confirmed ticks independently of display refresh.
	for i in mini(12,online.pending.size()):
		online.advance(sim,tape,world.local_clock)
		if online.state!="play":break

func _close_room():
	_close_online()
	if direct:
		direct.close()
		direct=null

func _exit_tree():
	_close_room()

func _phone_match():
	if modal!="lan" or not direct or not direct.available() or not direct.ready:return
	preview_choices={"mode":mode,"right":right}
	mode=1
	selecting=0
	right=direct.hero
	round_no=0
	run_score=0
	passive=false
	spectator=false
	guest=null
	_start_match()

func menu():
	_close_room()
	audio.rewind()
	audio.next_line=0
	if lesson:
		mode=lesson.prior
		lesson=null
	screen="menu"
	spectator=false
	guest=null
	sim=null
	tape=null
	judged=null
	bot=null
	modal=""
	back_target=""
	selecting=0
	round_no=0
	run_score=0
	for key in preview_choices:set(key,preview_choices[key])
	preview_choices.clear()
	formation_preview=-1
	showing_ultimate=false
	moon_preview=false
	moon_close=false
	moon_framed=false
	arts=null
	auto_tier=0
	sword_preview=false
	sword_sequence=false
	forge_sequence=false
	qin_sequence=false
	duet_only=false
	duet_close=false
	duet_framed=false
	lantern_preview=false
	paper_preview=false
	touring=false
	clear_sky=false
	fire_drill=0
	bomb_pattern=null
	_replace(Lobby.new(stage,choice(),reduced))
	_save_data()

func _pick(id:int):
	audio.stop_preview()
	if selecting==1 and mode==1:right=posmod(id,6)
	else:
		left=posmod(id,6)
		if mode!=1 and right==left:right=(left+1)%6
	world.pick(choice())
	demo_cued=false

func _change_mode(id:int):
	mode=posmod(id,4)
	selecting=0
	if left==right and mode!=1:right=(left+1)%6
	if world.hero!=left:world.pick(left)

func _begin(resume=false):
	passive=false
	spectator=false
	guest=null
	if mode==1 and selecting==0:
		selecting=1
		world.pick(right)
		return
	round_no=0
	run_score=0
	if resume and checkpoint>0 and progress.size()==6:
		mode=2
		round_no=progress[0]
		left=progress[1]
		right=progress[2]
		stage=progress[3]
		level=progress[4]
		run_score=progress[5]
	_start_match()

func _start_match(demo_tier:=0,show_arts:=false):
	inspect_hold=false
	inspect_next=false
	if online or direct:hitboxes=false
	if direct:
		if not direct.available():return
		_clear_inputs()
		ui.hits.clear()
	modal=""
	back_target=""
	screen="intro"
	result_age=0.
	intro=0.
	finish_age=0.
	bank=0.
	new_record=false
	var compare=quiet_test and show_arts and left==R.QIN and demo_tier==1 and OS.get_cmdline_user_args().has("--qin-cross")
	var foe=R.QIN if compare else right
	live_stage=stage
	var difficulty=level
	if mode==2:
		foe=_opponents()[round_no]
		live_stage=(stage+round_no)%4
		difficulty=clampi(level+[-1,0,0,0,1][round_no],0,2)
	earned=false
	var sim_key=randi() if not spectator or replay_ticket<0 else 402+replay_ticket
	if online:sim_key=int(online.match_info.seed)
	sim=D.new(left,foe,difficulty,sim_key)
	if mode==2:sim.formation_start=[0,1,3,5,9][round_no]
	sim.practice=mode==3
	if formation_preview>=0:
		sim.formation_start=formation_preview
		# Keep watching files without a timeout or an idle enforcer.
		sim.death_sent=true
		sim.moon_sent=true
		screen="battle"
	if not (showing_ultimate and left==R.SWORD and demo_tier>0):
		sword_preview=false
		sword_sequence=false
	auto_tier=0
	sim.passive=passive and sim.practice
	sim.touring=touring
	if touring:
		sim.waves=false
		sim.pilots[0].pos=Vector2(400.,524.)
		screen="battle"
	if sim.practice:
		for p in sim.pilots:p.energy=30
	bot=Bot.new(sim.sim_seed+113,difficulty) if mode!=1 else null
	if spectator:
		var first_key=sim.sim_seed+114 if replay_ticket<0 else SHOWCASE_BOT_SEED
		guest=Bot.new(first_key,difficulty)
		bot=Bot.new(first_key+1,difficulty)
		if replay_ticket>=0:
			# F2 demonstrates both conversions and level-two rift swords.
			# Preserve its rehearsal; G and all live opponents play to win.
			guest.read_returns=false
			bot.read_returns=false
	audio.ids=[left,foe]
	if lesson:lesson.begin(sim)
	if fire_drill:
		sim.waves=false
		sim.rng.seed=423
		serve_at=30
		serve_count=0
		server_side=0 if fire_drill==1 else 1
		choice_rank=D.LAST_RETURN-1
		if fire_drill==4:serve_at=87
		_clear_inputs()
	bomb_pattern=null
	arts=null
	moon_preview=showing_ultimate and quiet_test and not show_arts and demo_tier==3 and left==R.BEAST and OS.get_cmdline_user_args().has("--moon-fox")
	duet_close=duet_only and duet_close
	duet_framed=false
	moon_close=moon_preview and moon_close
	moon_framed=false
	if showing_ultimate:
		sim.waves=false
		auto_tier=demo_tier
		if show_arts:
			var options=OS.get_cmdline_user_args()
			arts=ArtStudy.new(sim,demo_tier,duet_only,qin_sequence and quiet_test and options.has("--qin-notes"),compare)
		elif demo_tier==0:
			bomb_pattern=BombPractice.new(sim)
		elif sword_preview:
			# No target wave here: embers from kills would hide the two orbs
			# unique to the second cast. All spells are still created by Duel.
			sword_release=SWORD_LEAD+roundi(demo_tier*R.CHARGE[R.SWORD]/D.STEP)+SWORD_STAY
		elif moon_preview:
			# Keep the real seeking pair, but leave the nine dummy targets
			# out of this take so their embers never cross the fox's face.
			sim.pilots[1].pos.x=259.
		elif demo_tier==3 and left==R.BRIDE and quiet_test and OS.get_cmdline_user_args().has("--mourning"):
			# Direct both real blossoms away from the first reveal.
			sim.pilots[1].pos.x=212.
		else:
			# Keys 1/2/3 still demonstrate the three charge levels.
			for j in 3:
				for k in 3:
					var q=sim.make(0,D.FOE,Vector2(400+142*(j-1),144+118*k+26*abs(j-1)))
					q.variant=(k+2*j)%4
					q.velocity.y=22.
					q.scale_hp(2)
	tape=null if sim.practice else Tape.new(sim)
	audio.follow(sim)
	_replace(Battle.new(sim,live_stage,reduced))
	if not showing_ultimate and not touring:audio.sound("start",-1,-10.)
	if bomb_pattern or (paper_preview and showing_ultimate):world.study_bomb()
	_save_data()

func _review():
	if not tape or tape.length()==0 or screen!="result":return
	judged=sim
	sim=D.new(left,judged.pilots[1].hero,judged.difficulty,judged.sim_seed)
	screen="review"
	modal=""
	tape.cursor=-1
	tape.speed=2
	tape.playing=true
	audio.follow(sim)
	_replace(Battle.new(sim,live_stage,reduced))
	world.prime(64)
	_seek_review(0)

func _seek_review(tick):
	audio.rewind()
	tape.seek(sim,tick)
	bank=0.
	world.jump_to(tape.origin+sim.time)

func _review_done():
	audio.rewind()
	sim=judged
	judged=null
	screen="result"
	result_age=0.
	if sim.outcome<2:_result_pose(result_side)
	else:
		_replace(Battle.new(sim,live_stage,reduced))

func _play_review(dt):
	if drag_tick>=0:
		if sim.tick!=drag_tick:_seek_review(drag_tick)
		drag_tick=-1
	if not tape.playing:return
	var elapsed=dt*Tape.SPEEDS[tape.speed]
	bank+=elapsed
	while bank>=D.STEP and tape.playing:
		bank-=D.STEP
		tape.step(sim)
	world.present(elapsed)

func _review_toggle():
	if sim.tick>=tape.length():
		_seek_review(0)
		tape.playing=true
	else:tape.playing=not tape.playing

func _frame_step(count):
	tape.playing=false
	_seek_review(sim.tick+count)

# F8 uses the real lobby and camera. No fake match, opponent inputs, score,
# checkpoint, victory flag or recording are created for the album.
func _album(id:int,won:bool,autoplay=false):
	if direct or modal!="" or screen not in ["menu","album"]:return
	screen="album"
	album_auto=autoplay
	_replace(Lobby.new(stage,posmod(id,R.NAMES.size()),reduced,true,won))
	fade=.36

func _album_action(id:String):
	var who=world.hero
	var victory=world.victorious
	if id=="back" or id=="menu":
		screen="menu"
		album_auto=false
		_replace(Lobby.new(stage,choice(),reduced))
	elif id.begins_with("portrait"):
		_album(int(id.right(1)),victory)
	elif id=="roll":
		album_auto=not album_auto
		if album_auto and world.clock>=ALBUM_HOLD:_album(who+int(not victory),not victory,true)
	elif id in ["wins","loses","repeat_pose"]:
		_album(who,victory if id=="repeat_pose" else id=="wins")

func _ending_play(dt):
	var before=world.clock
	world.update_pose(dt)
	var ending=world.ending
	if ending and ending.knockout:
		audio.fumble(world.hero,before,world.clock,ending.HIT,ending.impact)

# Each seated player sees their own ending. Shared-screen duels and
# spectators open on the winner. The portraits can show either performance.
func _enter_ending(side:int):
	var pilot=sim.pilots[side]
	var cause:StringName=pilot.ko_by if sim.ended_by==&"ko" and pilot.ko_by!=&"" else sim.ended_by
	_replace(Lobby.new(live_stage,pilot.hero,reduced,true,side==sim.outcome,cause))

func _result_pose(side:=-1):
	if screen!="result" or not sim or sim.outcome not in [0,1]:return
	if side<0 and online:side=online.seat
	if side<0:side=sim.outcome if spectator or (mode==1 and not direct) else 0
	if side not in [0,1]:return
	if world is Lobby and world.ending and result_side==side:return
	result_side=side
	_enter_ending(side)
	if result_age>.0:fade=.29

func _complete():
	if online:modal=""
	screen="result"
	result_age=0.
	ui.hits.clear()
	ui.keyboard=""
	_clear_inputs()
	if sim.outcome<2:_result_pose()
	var value=sim.pilots[0].score
	if mode in [0,2] and value>record and not spectator:
		record=value
		new_record=true
	if mode==2 and sim.outcome==0:
		checkpoint=(round_no+1)%5
		progress=[checkpoint,left,right,stage,level,run_score+value] if checkpoint>0 else []
		if checkpoint==0:
			earned=clears[left]<level
			clears[left]=maxi(level,clears[left])
			trial_record=maxi(trial_record,run_score+value)
	_save_data()

func _again():
	if online:
		menu()
		action("online")
		return
	if mode==2 and sim.outcome==0:
		run_score+=sim.pilots[0].score
		round_no+=1
		if round_no>=5:
			round_no=0
			run_score=0
	_start_match()

func _open(id):
	if id in ["settings","help"]:back_target=modal
	else:back_target=""
	modal=id
	ui.hits.clear()
	page=0
	ui.keyboard=""
	_clear_inputs()
	_apply_options()

func _back():
	if modal!="":
		if modal in ["lan","online"]:_close_room()
		if modal=="pause" and direct and not direct.available():return
		var target=back_target
		if modal=="listen":
			audio.library(false)
			modal=""
		back_target=""
		_open(target)
		_save_data()
	elif screen=="result":menu()
	elif screen=="review":_review_done()
	elif screen=="study":action("close_study")
	elif screen=="menu":
		if mode==1 and selecting==1:
			selecting=0
			world.pick(left)
		else:_open("quit")
	elif showing_ultimate or fire_drill or touring:menu()
	elif screen=="intro" or screen=="battle":_open("pause")

func action(id:String):
	if id.is_empty() or id in ["cast","shoot","blast","turn"]:return
	if screen=="album" and modal=="" and id!="fullscreen":
		_album_action(id)
		return
	if id=="repeat_pose" and screen=="result" and modal=="" and world is Lobby and world.ending and not world.victorious:
		_enter_ending(result_side)
		fade=.23
		return
	if id in ["result0","result1"] and screen=="result" and modal=="":
		_result_pose(int(id.right(1)))
		return
	if screen=="menu":
		if id=="moves" and modal=="":
			ui.keyboard=""
			ui.menu_tips.toggle_notes(clock)
			ui.queue_redraw()
			return
		ui.menu_tips.clear()
	if (forge_sequence or qin_sequence) and not (duet_only and id=="auto3") and id in ["ultimate","bomb_card","prev","next","auto1","auto2","auto3","bomb0"]:
		forge_sequence=false
		qin_sequence=false
		duet_only=false
	if lantern_preview and id in ["ultimate","bomb_card","prev","next","auto1","auto2","auto3","bomb0"]:
		lantern_preview=false
	if modal=="listen":
		if id.begins_with("track"):
			audio.selection=int(id.right(1))
			audio.solo=false
		elif id.begins_with("hear"):audio.sample(int(id.right(1)))
		elif id=="solo":audio.solo=not audio.solo
		elif id=="back":_back()
		elif id=="fullscreen":
			_fullscreen(not full)
			_save_data()
		ui.queue_redraw()
		return
	if id=="listen" and screen=="menu" and modal in ["","settings"]:
		var previous=modal
		_open("listen")
		back_target=previous
		audio.library(true)
		return
	if id in ["bomb0","bomb1"]:pass
	elif id.begins_with("pick") or id.begins_with("show") or id in ["stage-","stage+"]:audio.sound("choose",-1,-11.)
	elif id in ["start","again","load","retry","practice"]:audio.sound("token")
	else:audio.sound("leaf",-1,-13.)
	ui.keyboard=""
	match id:
		"online":
			if screen!="menu" or modal!="" or direct or online:return
			online=Online.new()
			_open("online")
		"quick","create","join":
			if modal=="online":online.enter(id,choice(),stage)
		"paste_code":
			if modal=="online" and online.state=="choose":
				var pasted=DisplayServer.clipboard_get().strip_edges()
				if pasted.length()==6 and pasted.is_valid_int():online.code=pasted
		"copy_code":
			if modal=="online":DisplayServer.clipboard_set(online.code)
		"lan":
			if screen!="menu" or modal!="" or direct:return
			direct=Direct.new(left,right,stage)
			direct.open(OS.get_cmdline_user_args().has("--lan-local"))
			_open("lan")
		"lan_ip":
			if direct and modal=="lan":direct.next_address()
		"lan_start":_phone_match()
		"study":
			screen="study"
			_replace(Study.new(stage,choice(),reduced))
		"parasol_lens":
			if screen=="study" and modal=="":world.inspect_parasol()
		"study_bomb":
			if screen=="study" and modal=="":
				action("close_study")
				action("ultimate")
		"close_study":
			audio.rewind()
			screen="menu"
			_pick_in_study(world.hero)
			_replace(Lobby.new(stage,choice(),reduced))
		"rewind":
			audio.rewind()
			world.select(world.take)
		"play":world.playing=not world.playing
		"clean":
			world.clean=not world.clean
			world.apply_pose()
		"smaller","larger":
			world.zoom=clampf(world.zoom+(.1 if id=="larger" else -.1),.60,1.85)
			world.apply_pose()
		"review":_review()
		"review_play":_review_toggle()
		"review_done":_review_done()
		"review_rate":tape.speed=(tape.speed+1)%3
		"review_prev":_frame_step(-1)
		"review_next":_frame_step(1)
		"flight":
			if screen!="menu" or modal not in ["","help"]:return
			for key in ["left","right","mode","level","stage","selecting","replay_ticket","passive"]:
				preview_choices[key]=get(key)
			left=choice()
			if left==right:right=(left+1)%6
			mode=3
			passive=true
			spectator=false
			touring=true
			_start_match()
		"route0","route1","route2","route3":
			if touring and modal=="":
				stage=int(id.right(1))
				_start_match()
		"flight_hud":
			if touring:clear_sky=not clear_sky
		"ultimate","bomb_card","fire_drill","lanterns","sword_focus","arts":
			var drill=id=="fire_drill"
			if (fire_drill and not drill) or (showing_ultimate and drill):return
			if not showing_ultimate and not fire_drill:
				if screen!="menu" or modal not in ["","help"]:return
				for key in ["left","right","mode","level","stage","selecting","replay_ticket","passive"]:
					preview_choices[key]=get(key)
				var id_=choice()
				right=left if mode==1 and selecting==1 else enemy()
				left=id_
				if left==right:right=(left+1)%6
				mode=3
				showing_ultimate=not drill
				if drill:fire_drill=1
			passive=not drill
			spectator=false
			if id=="arts":
				lantern_preview=false
				paper_preview=false
			if id=="lanterns" and handset:lantern_preview=true
			sword_preview=id=="sword_focus" and left==R.SWORD
			sword_sequence=sword_preview
			if id=="arts":_start_match(3 if duet_only else (1 if forge_sequence or qin_sequence else 2),true)
			else:_start_match(1 if id=="lanterns" or sword_preview else 0)
			screen="battle"
		"watch","showcase":
			# F2 features three bounces, a finish, paired swords and both bombs.
			# Preserve the user's lineup and the regular random G spectator.
			if id=="showcase":
				if screen!="menu" or modal not in ["","help"]:return
				for key in ["left","right","mode","level","stage","selecting","replay_ticket"]:
					preview_choices[key]=get(key)
				mode=0
				left=R.SWORD
				right=R.BRIDE
				stage=1
				level=2
				replay_ticket=221
			spectator=true
			_start_match()
		"start":_begin()
		"again":_again()
		"wave_prev","wave_next","wave_retry":
			if formation_preview<0 or screen!="battle" or modal!="":return
			var shift_wave=1 if id=="wave_next" else (-1 if id=="wave_prev" else 0)
			formation_preview=posmod(preview_wave()+shift_wave,D.WAVES.size())
			_start_match()
		"retry":_start_match()
		"skip":
			screen="battle"
			ui.hits.clear()
			intro=2.1
			world.present(0.)
		"dummy":
			if fire_drill:return
			passive=not passive
			sim.passive=passive
			if passive:
				for p in sim.pilots:
					p.stun=0.
					p.hurt=0.
			bot=Bot.new(sim.sim_seed+113,level)
		"prev","next":
			if formation_preview>=0:formation_preview=preview_wave()
			var last=left
			left=posmod(left+(1 if id=="next" else -1),6)
			if left==right:right=last
			if showing_ultimate:passive=true
			if arts:_start_match(arts.rank,true)
			else:_start_match()
			screen="battle"
		"duet_lens":
			if duet_only and arts and arts.running and not arts.defending and screen=="battle" and modal=="":
				duet_close=not duet_close
				_frame_duet()
		"moon_lens":
			if moon_preview and screen=="battle" and modal=="":
				moon_close=not moon_close
				_frame_moon()
		"auto1","auto2","auto3","auto4":
			if id=="auto4" and not fire_drill:return
			if fire_drill:
				fire_drill=int(id.right(1))
				_start_match()
				screen="battle"
			elif showing_ultimate:
				sword_sequence=false
				_start_match(int(id.right(1)),arts!=null)
				screen="battle"
			else:auto_tier=int(id.right(1))
		"bomb0","bomb1":
			var side=int(id.right(1))
			if online:
				if side!=online.seat:return
				side=0
			if direct and side==1:return
			if screen=="battle" and modal=="" and not spectator and (side==0 or mode==1):
				pending_bomb[side]=true
		"menu":menu()
		"load":_begin(true)
		"lesson":
			lesson=Lesson.new(mode)
			mode=3
			_begin()
		"school_reset":
			if lesson:
				if lesson.finished():lesson.current=0
				lesson.reset(sim)
				_clear_inputs()
		"school_duel":
			lesson=null
			mode=0
			if right==left:right=(left+1)%6
			_begin()
		"practice":
			mode=3
			_begin()
		"demo":
			audio.stop_preview()
			world.demo_age=.0
			demo_cued=false
			audio.sound("ready",-1,-21. if world.hero==R.SWORD else -12.)
		"settings","help","pause","quit":_open(id)
		"back","resume":_back()
		"confirm":_close_game()
		"fullscreen","touch","lowfx","auto_fire","shot_trails":
			if id=="fullscreen":_fullscreen(not full)
			elif id=="touch":touch_ui=not touch_ui
			elif id=="shot_trails":shot_trails=not shot_trails
			elif id=="auto_fire":
				auto_fire=not auto_fire
				_clear_inputs()
			else:reduced=not reduced
			_apply_options()
			_save_data()
		"enemy-","enemy+":
			var d=-1 if id.ends_with("-") else 1
			right=posmod(right+d,6)
			if right==left:right=posmod(right+d,6)
		"stage-","stage+":
			stage=posmod(stage+(-1 if id.ends_with("-") else 1),4)
			# The folio keeps the pose and the preview clock when the arena changes.
			world.stage.stage=stage
		_:
			if id.begins_with("take") or id.begins_with("show"):audio.rewind()
			if id.begins_with("pick"):_pick(int(id.right(1)))
			elif id.begins_with("show"):world.pick(int(id.right(1)))
			elif id.begins_with("lens"):world.point(int(id.right(1)))
			elif id.begins_with("speed"):world.rate=int(id.right(1))
			elif id.begins_with("take"):world.select(int(id.right(1)))
			elif id.begins_with("mode"):_change_mode(int(id.right(1)))
			elif id.begins_with("level"):level=int(id.right(1))
			elif id.begins_with("page"):page=int(id.right(1))
			elif id.begins_with("music") or id.begins_with("fx") or id.begins_with("speech"):
				var key="music" if id.begins_with("music") else ("speech" if id.begins_with("speech") else "fx")
				var tail=id.substr(key.length())
				var v=int(tail) if tail not in ["+","-"] else get(key)+(1 if tail=="+" else -1)
				set(key,clampi(v,0,10))
				_apply_options()
				if key=="fx":audio.sound("token")
				_save_data()
	ui.queue_redraw()

func _pick_in_study(hero):
	if mode==1 and selecting==1:right=hero
	else:
		left=hero
		if mode!=1 and right==hero:right=(hero+1)%6

func _cycle(d=1):
	var ids=[]
	for h in ui.hits:
		if h[0] not in ["turn","cast","shoot","blast","position"] and not ids.has(h[0]):ids.append(h[0])
	if ids.is_empty():return
	var n=ids.find(ui.keyboard)
	if n<0:n=0 if d==1 else ids.size()-1
	else:n=posmod(n+d,ids.size())
	ui.keyboard=ids[n]
	ui.cursor=Vector2(-10,-10)
	audio.sound("leaf",-1,-14)

func preview_wave()->int:
	return (formation_preview+maxi(0,sim.wave-1))%D.WAVES.size()

func _key(k,shift=false):
	if modal=="" and screen=="battle" and not online and not direct and not touring and not duet_framed and not duet_only and not moon_framed:
		if k==KEY_F10:
			hitboxes=not hitboxes
			inspect_hold=false
			inspect_next=false
			return
		if hitboxes and k==KEY_F6:
			inspect_hold=not inspect_hold
			inspect_next=false
			return
		if hitboxes and inspect_hold and k==KEY_PERIOD:
			inspect_next=true
			return
	if k==KEY_F9 and screen=="menu" and modal=="":
		action("online")
		return
	if modal=="online" and online.state=="choose":
		if k>=KEY_KP_0 and k<=KEY_KP_9:k=k-KEY_KP_0+KEY_0
		if k>=KEY_0 and k<=KEY_9:
			if online.code.length()<6:online.code+=str(k-KEY_0)
			return
		if k==KEY_BACKSPACE:
			online.code=online.code.left(maxi(0,online.code.length()-1))
			return
		if k==KEY_V and Input.is_key_pressed(KEY_CTRL):
			action("paste_code")
			return
		if k in [KEY_ENTER,KEY_KP_ENTER] and ui.keyboard=="":
			action("join" if online.code!="" else "quick")
			return
	if k==KEY_F8 and screen=="menu" and modal=="":
		_album(choice(),false)
		return
	if screen=="album" and modal=="" and k not in [KEY_TAB,KEY_F11]:
		if k in [KEY_ESCAPE,KEY_F8]:action("back")
		elif k>=KEY_1 and k<=KEY_6:action("portrait"+str(k-KEY_1))
		elif k in [KEY_LEFT,KEY_RIGHT]:action("wins" if k==KEY_LEFT else "loses")
		elif k in [KEY_UP,KEY_DOWN]:_album(world.hero+(1 if k==KEY_DOWN else -1),world.victorious)
		elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_R]:action(ui.keyboard if ui.keyboard!="" and k!=KEY_SPACE else "repeat_pose")
		elif k==KEY_A:action("roll")
		return
	if k==KEY_F7 and ((screen=="menu" and modal in ["","help"]) or (showing_ultimate and modal=="")):
		action("arts")
		return
	if k==KEY_F6 and screen=="menu" and modal=="":
		action("lan")
		return
	if k==KEY_F5 and screen=="menu" and modal in ["","help"]:
		action("flight")
		return
	if k==KEY_F4 and ((screen=="menu" and modal in ["","help"]) or (fire_drill and modal=="")):
		action("fire_drill")
		return
	if k==KEY_F3 and screen=="study" and modal=="":
		action("study_bomb")
		return
	if k==KEY_F3 and ((screen=="menu" and modal in ["","help"]) or (showing_ultimate and modal=="")):
		action("ultimate")
		return
	if k in [KEY_F1,KEY_F2] and screen=="menu" and modal in ["","help"]:
		action("lesson" if k==KEY_F1 else "showcase")
		return
	if k==KEY_F11:
		action("fullscreen")
		return
	if k==KEY_ESCAPE:
		action("back")
		return
	var confirm=k in [KEY_ENTER,KEY_KP_ENTER]
	if k==KEY_TAB:
		if not sim or modal!="" or screen=="result":_cycle(-1 if shift else 1)
		return
	if confirm and ui.keyboard!="":
		action(ui.keyboard)
		return
	if screen=="menu" and modal in ["","settings"] and k==KEY_M:
		action("listen")
		return
	if modal=="listen":
		if k>=KEY_1 and k<=KEY_6:action("hear"+str(k-KEY_1))
		elif k in [KEY_LEFT,KEY_RIGHT]:action("track"+str(posmod(audio.selection+(1 if k==KEY_RIGHT else -1),6)))
		elif k==KEY_SPACE:action("solo")
		elif k in [KEY_UP,KEY_DOWN]:_cycle(-1 if k==KEY_UP else 1)
		elif confirm:action("hear"+str(choice()))
		return
	if modal=="pause" and k in [KEY_P,KEY_PAUSE]:
		action("resume")
		return
	if modal=="lan":
		if confirm:action("lan_start")
		elif k in [KEY_LEFT,KEY_RIGHT]:action("lan_ip")
		elif k in [KEY_UP,KEY_DOWN]:_cycle(-1 if k==KEY_UP else 1)
		return
	if modal!="":
		if k in [KEY_UP,KEY_DOWN]:_cycle(-1 if k==KEY_UP else 1)
		elif k in [KEY_LEFT,KEY_RIGHT]:
			if modal=="help":page=posmod(page+(-1 if k==KEY_LEFT else 1),3)
			else:_cycle(-1 if k==KEY_LEFT else 1)
		elif confirm:action("resume" if modal=="pause" else "back")
		return
	if screen=="study":
		match k:
			KEY_V,KEY_BACKSPACE:action("close_study")
			KEY_A,KEY_D:action("show"+str(posmod(world.hero+(1 if k==KEY_D else -1),6)))
			KEY_W,KEY_S:action("take"+str(posmod(world.take+(1 if k==KEY_S else -1),Study.ACTIONS.size())))
			KEY_LEFT,KEY_RIGHT:
				world.playing=false
				audio.rewind()
				world.seek(world.time+(1 if k==KEY_RIGHT else -1)*D.STEP)
			KEY_P:action("parasol_lens")
			KEY_Q,KEY_E:action("lens"+str(posmod(world.view+(1 if k==KEY_E else -1),world.lens_count())))
			KEY_SPACE:action("play")
			KEY_ENTER,KEY_R:action("rewind")
			KEY_H:action("clean")
	elif screen=="menu":
		if confirm:action("start")
		elif k==KEY_V:action("study")
		elif k==KEY_G and mode==0:action("watch")
		elif k in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
			var shift_by=1 if k in [KEY_D,KEY_RIGHT] else -1
			action("pick"+str(posmod(choice()+shift_by,6)))
		elif k in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
			var shift_by=1 if k in [KEY_S,KEY_DOWN] else -1
			action("mode"+str(posmod(mode+shift_by,4)))
		elif k==KEY_Q:action("stage-")
		elif k==KEY_E:action("stage+")
		elif k==KEY_H:action("help")
		elif k==KEY_SPACE:action("demo")
		elif k==KEY_C and mode==2 and checkpoint>0:action("load")
		elif k>=KEY_1 and k<=KEY_6:action("pick"+str(k-KEY_1))
	elif screen=="intro":
		if confirm or k==KEY_SPACE:action("skip")
		elif not spectator and (k==KEY_X or (mode==1 and k==KEY_O)):
			action("skip")
			pending_bomb[1 if k==KEY_O else 0]=true
	elif screen=="result":
		if confirm and result_age>.12:action("again")
		elif k==KEY_R:action("review")
		elif k in [KEY_LEFT,KEY_RIGHT]:action("result0" if k==KEY_LEFT else "result1")
	elif screen=="review":
		match k:
			KEY_R:
				_seek_review(0)
				tape.playing=true
			KEY_SPACE,KEY_ENTER:_review_toggle()
			KEY_LEFT,KEY_RIGHT:_frame_step((120 if shift else 1)*(1 if k==KEY_RIGHT else -1))
			KEY_UP,KEY_DOWN:tape.speed=posmod(tape.speed+(1 if k==KEY_UP else -1),3)
	elif screen=="battle":
		if k in [KEY_P,KEY_PAUSE]:
			action("pause")
			return
		if duet_only and k==KEY_V:
			action("duet_lens")
			return
		if moon_preview and k==KEY_V:
			inspect_hold=false
			inspect_next=false
			action("moon_lens")
			return
		if formation_preview>=0 and k in [KEY_PAGEUP,KEY_PAGEDOWN,KEY_R]:
			action("wave_prev" if k==KEY_PAGEUP else ("wave_next" if k==KEY_PAGEDOWN else "wave_retry"))
			return
		if touring:
			if k>=KEY_1 and k<=KEY_4:action("route"+str(k-KEY_1))
			elif k==KEY_Q:action("prev")
			elif k==KEY_E:action("next")
			elif k==KEY_H:action("flight_hud")
			elif k in [KEY_F5,KEY_R]:action("retry")
			return
		if lesson:
			if k==KEY_R:action("school_reset")
			elif confirm and lesson.finished():action("school_duel")
		elif sim.practice:
			if k in [KEY_1,KEY_2,KEY_3] or (fire_drill and k==KEY_4):action("auto"+str(k-KEY_0))
			elif k==KEY_Q:action("prev")
			elif k==KEY_E:action("next")
			elif k==KEY_T and not fire_drill:action("dummy")
			elif k in [KEY_SPACE,KEY_Z]:auto_tier=0
		if k==KEY_X or (k==KEY_K and mode!=1 and not duet_only):pending_bomb[0]=true # edge, no repeat
		if k==KEY_O and mode==1:pending_bomb[1]=true
		if k in [KEY_LEFT,KEY_UP,KEY_DOWN,KEY_RIGHT,KEY_W,KEY_A,KEY_S,KEY_D]:tap[0]=true
		if k in [KEY_I,KEY_J,KEY_K,KEY_L]:tap[1]=true

func _press(pointer,pos,down,element_override=null):
	if not down:
		if turn_pointer==pointer:turn_pointer=-1
		if scrubber==pointer:
			if screen=="review" and drag_tick>=0:_seek_review(drag_tick)
			drag_tick=-1
			scrubber=-1
		if stick==pointer:
			stick=-1
			stick_vec=Vector2.ZERO
		holds.erase(pointer)
		triggers.erase(pointer)
		return
	var element=ui.hit_at(pos) if element_override==null else element_override
	if screen=="menu" and element!="moves":ui.menu_tips.clear()
	if element=="position" and modal=="listen":
		var pair=audio.score.music
		var player=pair.players[pair.current]
		if player.stream:player.seek(clampf((pos.x-319.)/423.,0.,.999)*player.stream.get_length())
		return
	if touring and modal=="" and element=="" and stick<0:
		stick=pointer
		stick_base=pos
		return
	if screen=="battle" and modal=="" and touch_ui and (mode!=1 or handset!=null) and not spectator:
		if element=="cast":
			holds[pointer]=true
			charge_pressed[0]=true
			return
		if element=="shoot" and not auto_fire:
			triggers[pointer]=true
			pending_shot[0]=true
			return
		if element=="blast":
			pending_bomb[0]=true
			return
		if pos.x<800 and element=="" and stick<0:
			stick=pointer
			stick_base=pos
			tap[0]=true
			return
	if element=="scrub" and screen=="review":
		scrubber=pointer
		tape.playing=false
		_seek_review(roundi((pos.x-330.)/745.*tape.length()))
		return
	if element=="timeline" and screen=="study":
		scrubber=pointer
		world.playing=false
		audio.rewind()
		world.seek((pos.x-343.)/632.*world.duration)
		return
	if element=="turn":
		turn_pointer=pointer
		return
	action(element)

func _drag(pointer,pos,relative):
	if turn_pointer==pointer and (not sim or screen=="result"):
		if screen=="menu" and absf(relative.x)>.0:ui.menu_tips.turned=true
		world.orbit(relative.x*.012)
	if pointer==scrubber and screen=="study":world.seek((pos.x-343.)/632.*world.duration)
	if pointer==scrubber and screen=="review":
		# Coalesce high-polling mice. Simulate at most one seek per draw.
		drag_tick=clampi(roundi((pos.x-330.)/745.*tape.length()),0,tape.length())
	if pointer==stick:
		stick_vec=((pos-stick_base)/64.).limit_length()

func _input(ev):
	if ui==null:return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		ui.menu_tips.pad=false
		ui.cursor=Vector2(-10,-10)
		# Preserve a tap shorter than one simulation step.
		if screen=="battle" and modal=="" and not spectator:
			var code=ev.physical_keycode if ev.physical_keycode!=0 else ev.keycode
			if code in [KEY_SPACE,KEY_Z,KEY_ENTER]:charge_pressed[0]=true
			if mode==1 and (code==KEY_U or ev.is_action_pressed("p2_fire")):charge_pressed[1]=true
			if not auto_fire and ev.is_action_pressed("p1_shoot"):pending_shot[0]=true
			if (duet_only or (not auto_fire and mode==1)) and ev.is_action_pressed("p2_shoot"):pending_shot[1]=true
		_key(ev.keycode if ev.keycode!=0 else ev.physical_keycode,ev.shift_pressed)
	elif ev is InputEventMouseMotion and ev.device!=-1:
		ui.menu_tips.pad=false
		ui.cursor=ev.position
		ui.keyboard=""
		_drag(99,ev.position,ev.relative)
	elif ev is InputEventMouseButton and ev.pressed and screen=="study" and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		action("larger" if ev.button_index==MOUSE_BUTTON_WHEEL_UP else "smaller")
	elif ev is InputEventMouseButton and ev.device!=-1 and ev.button_index==MOUSE_BUTTON_LEFT:
		ui.menu_tips.pad=false
		ui.keyboard=""
		ui.cursor=ev.position
		_press(99,ev.position,ev.pressed)
	elif ev is InputEventScreenTouch and ev.device!=-1:
		_press(ev.index,ev.position,ev.pressed)
	elif ev is InputEventScreenDrag and ev.device!=-1:
		_drag(ev.index,ev.position,ev.relative)
	elif ev is InputEventJoypadButton and ev.pressed:
		var who=mini(1,Input.get_connected_joypads().find(ev.device))
		if who<0:return
		ui.menu_tips.pad=true
		ui.cursor=Vector2(-10,-10)
		if screen=="review":
			var review_keys={JOY_BUTTON_A:KEY_SPACE,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_R,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}
			if review_keys.has(ev.button_index):_key(review_keys[ev.button_index])
		elif screen=="result" and ev.button_index==JOY_BUTTON_X:action("review")
		elif screen=="study" and modal=="":
			var viewer={JOY_BUTTON_A:KEY_SPACE,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_R,JOY_BUTTON_Y:KEY_H,JOY_BUTTON_DPAD_DOWN:KEY_S,JOY_BUTTON_DPAD_UP:KEY_W,JOY_BUTTON_DPAD_LEFT:KEY_A,JOY_BUTTON_DPAD_RIGHT:KEY_D,JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_RIGHT_SHOULDER:KEY_E}
			if viewer.has(ev.button_index):_key(viewer[ev.button_index])
		elif screen=="battle" and modal=="":
			if touring:
				match ev.button_index:
					JOY_BUTTON_B:action("menu")
					JOY_BUTTON_A:action("route"+str((stage+1)%4))
					JOY_BUTTON_X:action("flight_hud")
					JOY_BUTTON_LEFT_SHOULDER:action("prev")
					JOY_BUTTON_RIGHT_SHOULDER:action("next")
					JOY_BUTTON_START:action("pause")
				return
			if lesson and lesson.finished():
				if ev.button_index==JOY_BUTTON_A:action("school_duel")
				elif ev.button_index==JOY_BUTTON_B:action("menu")
				elif ev.button_index==JOY_BUTTON_Y:action("school_reset")
				return
			if ev.button_index==JOY_BUTTON_A:charge_pressed[who]=true
			if sim.practice and not lesson:
				if ev.button_index==JOY_BUTTON_Y:action("dummy")
				if ev.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
					action("prev" if ev.button_index==JOY_BUTTON_LEFT_SHOULDER else "next")
					return
			if ev.button_index in [JOY_BUTTON_B,JOY_BUTTON_X]:pending_bomb[who]=true
			if ev.button_index==JOY_BUTTON_START:action("pause")
			tap[who]=true
		else:
			var keys={JOY_BUTTON_LEFT_SHOULDER:KEY_V,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_START:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_SPACE,JOY_BUTTON_Y:KEY_H,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_RIGHT_SHOULDER:KEY_TAB}
			if keys.has(ev.button_index):_key(keys[ev.button_index])

func _held(k):
	return Input.is_physical_key_pressed(k)

func _player(side):
	var v=Vector2.ZERO
	var charging=false
	var shooting=auto_fire or pending_shot[side] or Input.is_action_pressed("p1_shoot" if side==0 else "p2_shoot")
	if side==0:
		v=Input.get_vector("p1_left","p1_right","p1_up","p1_down")
		charging=_held(KEY_SPACE) or _held(KEY_Z) or _held(KEY_ENTER) or not holds.is_empty()
		shooting=shooting or not triggers.is_empty()
		if stick>=0:v=stick_vec
	else:
		v=Input.get_vector("p2_left","p2_right","p2_up","p2_down")
		charging=_held(KEY_U) or Input.is_action_pressed("p2_fire")
		if handset and mode==1 and not direct:
			if handset.r_stick>=0:v=handset.r_direction
			charging=charging or not handset.r_charge.is_empty()
			shooting=shooting or not handset.r_shoot.is_empty()
	var ids=Input.get_connected_joypads()
	if side<ids.size():
		var id=ids[side]
		var jv=Vector2(Input.get_joy_axis(id,JOY_AXIS_LEFT_X),Input.get_joy_axis(id,JOY_AXIS_LEFT_Y))
		jv+=Vector2(int(Input.is_joy_button_pressed(id,JOY_BUTTON_DPAD_RIGHT))-int(Input.is_joy_button_pressed(id,JOY_BUTTON_DPAD_LEFT)),int(Input.is_joy_button_pressed(id,JOY_BUTTON_DPAD_DOWN))-int(Input.is_joy_button_pressed(id,JOY_BUTTON_DPAD_UP)))
		if jv.length()>.18:v=jv.normalized()*minf(1,(jv.length()-.18)/.82)
		charging=charging or Input.is_joy_button_pressed(id,JOY_BUTTON_A)
		shooting=shooting or Input.get_joy_axis(id,JOY_AXIS_TRIGGER_RIGHT)>.35
		if not pad_axis[side] and jv.length()>.6:tap[side]=true
		pad_axis[side]=jv.length()>.6
	var pilot=sim.pilots[online.seat if online else side]
	var order=charge_pressed[side] and pilot.hero==R.BEAST and (pilot.call_ready or pilot.cast_level>0) and not pilot.charging
	if auto_fire:charge_pressed[side]=false
	else:
		# A press can begin and end between two simulation steps. Resolve it
		# here so the replay records the same fire command as a regular shot.
		if not charging and charge_pressed[side]:
			charge_pressed[side]=false
			if pilot.tier==0 and pilot.qin_stops.is_empty() and pilot.cast_level==0 and pilot.stun<=0:
				pending_shot[side]=true
				shooting=true
		# Buffer at most one tap during the normal weapon interval.
		if charging or pilot.tier>0 or pilot.cast_level>0 or pilot.stun>0 or pilot.fire_timer<=D.STEP:
			pending_shot[side]=false
	var cmd={"move":v,"hold":charging or order,"fire":shooting,"bomb":pending_bomb[side],"shake":tap[side]}
	pending_bomb[side]=false
	tap[side]=false
	return cmd

# Only the serves are scripted. Movement, normal shots, the AI partner's
# weapon cadence, hits and every stage of a rally use the real duel.
func _serve():
	if sim.tick<serve_at:return
	var count=[1,3,9,1][fire_drill-1]
	if serve_count==count:
		for q in sim.pieces:
			if q.kind in [D.ORB,D.RETURN,D.EXTRA]:return
		if fire_drill==1:server_side=1-server_side
		serve_count=0
		if fire_drill==4:
			choice_rank=D.LAST_RETURN-1 if choice_rank==D.LAST_RETURN else D.LAST_RETURN
		serve_at=sim.tick+(89 if fire_drill==4 else 68)
		return
	var p=sim.pilots[server_side]
	if p.stun>0:return
	var origin=p.pos+Vector2.UP*28.
	if fire_drill==4:
		# Start the exercise mid-rally. Only the previous return is staged.
		# Aim, HP, flight, further hits and conversion all use the live rules.
		var previous=D.Piece.new(-1,server_side,D.RETURN,origin)
		previous.rally=choice_rank-1
		previous.owner=1-server_side
		previous.radius=D.BASE_RADIUS+D.RADIUS_GAIN*previous.rally
		sim.send(p,D.RETURN,origin,0,previous)
	else:sim.send(p,D.ORB,origin)
	serve_count+=1
	serve_at=sim.tick+(28 if serve_count%3==0 else 9)

func _step():
	var one=guest.command(sim,sim.pilots[0]) if spectator else _player(0)
	if lantern_preview:
		# The shortcut only stages the normal practice inputs. Let the
		# player take over immediately without restarting their duel.
		if one.move.length_squared()>.0 or one.hold or one.bomb or (not auto_fire and one.fire):
			lantern_preview=false
		else:
			one.fire=false
	if touring:
		sim.advance([{"move":one.move,"fire":false},{"fire":false}])
		return
	if (forge_sequence or qin_sequence) and (one.move.length_squared()>.0 or one.hold or one.bomb or (not auto_fire and one.fire)):
		forge_sequence=false
		qin_sequence=false
		duet_only=false
	if bomb_pattern:bomb_pattern.input(sim,one)
	if arts:
		arts.drive(sim,one,auto_fire)
		if not arts.running:auto_tier=0
	elif sword_preview and auto_tier>0:
		if one.move.length_squared()>.0 or one.hold or one.bomb or (not auto_fire and one.fire):
			auto_tier=0
			sword_sequence=false
		else:
			one.fire=false
			one.hold=sim.tick>=SWORD_LEAD and sim.tick<sword_release
	elif sim.practice and auto_tier>0:
		one.hold=sim.pilots[0].tier<auto_tier
		if not one.hold:auto_tier=0
	var two={}
	if arts:
		sim.passive=not arts.running
		if duet_only:
			# The left hand can continue the rehearsed input while a human
			# tries the right-hand opening. No invulnerability or auto aim.
			var walk=Input.get_vector("p2_left","p2_right","p2_up","p2_down")
			var fire=pending_shot[1] or Input.is_action_pressed("p2_shoot")
			if walk.length_squared()>.0 or fire:
				arts.defending=true
				duet_close=false
			two={"move":walk,"fire":fire,"shake":tap[1]} if arts.defending else arts.reply(sim)
			tap[1]=false
			pending_shot[1]=false
		else:two=arts.reply(sim)
	elif fire_drill:
		_serve()
		two={"fire":true}
	elif direct:two=direct.command()
	elif not bot:two=_player(1)
	elif not sim.passive:two=bot.command(sim,sim.pilots[1])
	if tape:tape.record(sim,one,two,world.local_clock)
	sim.advance([one,two])
	if lesson:lesson.tick(sim)

# Optional inspection lens for the dedicated preview. Follow the rendered
# guardian after its entrance, leaving every simulation coordinate intact.
func _frame_moon():
	var camera=world.stage.camera
	if moon_close:
		for q in sim.pieces:
			if q.kind!=D.BOSS or q.dead or q.side!=1 or q.style!=R.BEAST or q.age<.48:continue
			if not world.views.has(q.uid):continue
			camera.position=world.views[q.uid].position+camera.basis.z*23.-camera.basis.y*.054
			camera.size=2.91
			moon_framed=true
			return
	if moon_framed:
		camera.position=world.stage.origin
		camera.size=9.
		moon_framed=false

# Optional rehearsal lens. Stay on the lane, never follow a projectile or
# the human player's stick. Restore both lanes before returning control.
func _frame_duet():
	var camera=world.stage.camera
	if duet_only and duet_close and arts and arts.running and not arts.defending:
		for q in sim.pieces:
			if q.kind!=D.BOSS or q.dead or q.side!=1 or q.style!=R.QIN or q.age<.08 or q.age>9.78:continue
			camera.position=world.stage.origin+camera.basis.x*2.59+camera.basis.y*2.97
			camera.size=2.88
			duet_framed=true
			return
	if duet_framed:
		camera.position=world.stage.origin
		camera.size=9.
		duet_framed=false
	if not duet_only:duet_close=false

func _process(delta):
	var dt=minf(.12,delta)
	clock+=dt
	fade=maxf(.0,fade-3.6*dt)
	message_time-=dt
	if online:_online_poll()
	if direct and direct.poll() and modal=="" and screen in ["intro","battle"] and sim.outcome<0:
		_open("pause")
	var waiting=direct and screen=="battle" and sim.outcome<0 and not direct.can_advance()
	var frozen=bool(waiting or (handset and handset.needs_landscape()))
	if inspect_hold and hitboxes and screen=="battle" and not online and not direct and sim.outcome<0:
		if inspect_next and not frozen and modal=="":
			inspect_next=false
			_step()
			world.present(D.STEP)
		frozen=true
	if (modal=="" or (online and modal=="pause")) and not frozen:
		match screen:
			"study":
				var before=world.time
				if world.playing:audio.preview_step(dt*world.SPEEDS[world.rate])
				world.tick(dt)
				audio.study_frame(world,before)
			"menu":
				audio.preview_step(dt)
				var previous=world.rest_age
				var preview_age=world.demo_age
				world.update_pose(dt)
				if world.hero==R.SWORD and preview_age<R.CHARGE[R.SWORD] and world.demo_age>=R.CHARGE[R.SWORD]:
					audio.glint()
				if world.hero==R.BRIDE and world.rest_mix>.93:audio.casket_idle(previous,world.rest_age)
				var audible=R.CHARGE[choice()]+R.RELEASE[choice()]
				if not demo_cued and world.demo_age>=audible and world.demo_age<2.0:
					demo_cued=true
					audio.audition(choice(),world.demo_age-audible)
			"intro":
				intro+=dt
				world.prime()
				world.present(dt)
				world.arrive(intro)
				if intro>=2.1:
					screen="battle"
					ui.hits.clear()
			"battle":
				if sim.outcome<0:
					if arts and arts.finished(sim.tick):
						if forge_sequence or qin_sequence:
							if duet_only:_start_match(3,true)
							elif arts.notes or arts.crossing:_start_match(1,true)
							elif arts.rank<3:_start_match(arts.rank+1,true)
							else:_start_match()
							screen="battle"
						else:action("next")
					elif (forge_sequence or qin_sequence) and bomb_pattern and sim.tick>=BombPractice.FIRE_AT+184:
						_start_match(1,true)
						screen="battle"
					# Switch between F3+1 and F3 outside the fixed-step loop.
					# Ordinary matches and manually selected rehearsals never cycle.
					if sword_preview and auto_tier>0 and sim.tick>=sword_release+SWORD_WATCH:
						if sword_sequence and auto_tier<3:
							_start_match(auto_tier+1)
							screen="battle"
						else:
							auto_tier=0
							sword_sequence=false
					if lantern_preview and sim.tick>=(258 if bomb_pattern else 334):
						if paper_preview:_start_match(2)
						else:_start_match(1 if bomb_pattern else 0)
						screen="battle"
					if online:_online_frames(dt)
					else:
						bank+=dt
						while bank>=D.STEP and sim.outcome<0:
							bank-=D.STEP
							_step()
					world.present(dt)
					if moon_preview:_frame_moon()
					if duet_only or duet_framed:_frame_duet()
				else:
					finish_age+=dt
					world.finish_time=finish_age
					world.present(dt*(.71 if finish_age>.19 else .17))
					if finish_age>=.87:_complete()
			"review":_play_review(dt)
			"album":
				_ending_play(dt)
				if album_auto and world.clock>=ALBUM_HOLD:
					_album(world.hero+int(not world.victorious),not world.victorious,true)
			"result":
				result_age+=dt
				if world is Lobby:_ending_play(dt)
	if direct:
		var phase="lobby" if screen=="menu" else screen
		if screen in ["battle","intro"] and modal!="":phase="pause"
		direct.publish(phase,judged if screen=="review" else sim,intro,dt)
	audio.present(dt,self,frozen)
	ui.queue_redraw()
