extends Node
## Controller for the split arena. Main drives this once per presented frame,
## including in the fixed-step recorder. No audio callback advances Duel.
const R=preload("res://rift/game/roster.gd")
const D=preload("res://rift/game/duel.gd")
const Score=preload("res://rift/presentation/score.gd")
const CALLS=[
	preload("res://rift/music/lines/jian_call.wav"),
	preload("res://rift/music/lines/jian_again.wav"),
	preload("res://rift/music/lines/jian_years.wav"),
]
const WORDS=["剑来。","又得我来喽。","还不算老。"]
const CALL_DB=[.6,.65,.9]
# Per-line attenuation in dB at the sword's four accents (D.ACCENTS).
# Keep the cut forward after 剑来. Make room for 我来 and the chuckle.
const CALL_TRIM=[
	[3.9,3.9,3.9,0.],
	[7.2,5.2,6.0,0.],
	[4.5,3.9,5.4,0.]
]
const BANK={
	"casket_knock":preload("res://rift/music/foley/casket_knock.wav"),
	"casket_clasp":preload("res://rift/music/foley/casket_clasp.wav"),
	"casket_lid":preload("res://rift/music/foley/casket_lid.wav"),
	"alarm":preload("res://rift/music/foley/alarm.wav"),
	"art0":preload("res://rift/music/foley/art0.wav"),
	"art1":preload("res://rift/music/foley/art1.wav"),
	"art2":preload("res://rift/music/foley/art2.wav"),
	"art3":preload("res://rift/music/foley/art3.wav"),
	"art4":preload("res://rift/music/foley/art4.wav"),
	"art5":preload("res://rift/music/foley/art5.wav"),
	"birth":preload("res://rift/music/foley/birth.wav"),
	"blow0":preload("res://rift/music/foley/blow0.wav"),
	"blow1":preload("res://rift/music/foley/blow1.wav"),
	"blow2":preload("res://rift/music/foley/blow2.wav"),
	"blow3":preload("res://rift/music/foley/blow3.wav"),
	"blow4":preload("res://rift/music/foley/blow4.wav"),
	"blow5":preload("res://rift/music/foley/blow5.wav"),
	"break":preload("res://rift/music/foley/break.wav"),
	"choose":preload("res://rift/music/foley/choose.wav"),
	"cloth":preload("res://rift/music/foley/cloth.wav"),
	"collar":preload("res://rift/music/foley/collar.wav"),
	"shell":preload("res://rift/music/foley/shell.wav"),
	"crackle":preload("res://rift/music/foley/crackle.wav"),
	"embers":preload("res://rift/music/foley/embers.wav"),
	"fall":preload("res://rift/music/foley/fall.wav"),
	"flame":preload("res://rift/music/foley/flame.wav"),
	"frost":preload("res://rift/music/foley/frost.wav"),
	"gong":preload("res://rift/music/foley/gong.wav"),
	"guard":preload("res://rift/music/foley/guard.wav"),
	"iron":preload("res://rift/music/foley/iron.wav"),
	"jian_hum":preload("res://rift/music/foley/jian_hum.wav"),
	"leaf":preload("res://rift/music/foley/leaf.wav"),
	"moon":preload("res://rift/music/foley/moon.wav"),
	"open":preload("res://rift/music/foley/open.wav"),
	"pickup":preload("res://rift/music/foley/pickup.wav"),
	"pluck":preload("res://rift/music/foley/pluck.wav"),
	"rank":preload("res://rift/music/foley/rank.wav"),
	"ratchet":preload("res://rift/music/foley/ratchet.wav"),
	"ready":preload("res://rift/music/foley/ready.wav"),
	"repel":preload("res://rift/music/foley/repel.wav"),
	"reverse":preload("res://rift/music/foley/reverse.wav"),
	"rift":preload("res://rift/music/foley/rift.wav"),
	"send0":preload("res://rift/music/foley/send0.wav"),
	"send1":preload("res://rift/music/foley/send1.wav"),
	"send2":preload("res://rift/music/foley/send2.wav"),
	"send3":preload("res://rift/music/foley/send3.wav"),
	"send4":preload("res://rift/music/foley/send4.wav"),
	"send5":preload("res://rift/music/foley/send5.wav"),
	"shade":preload("res://rift/music/foley/shade.wav"),
	"sheath":preload("res://rift/music/foley/sheath.wav"),
	"sword_wind":preload("res://rift/music/foley/sword_wind.wav"),
	"spark":preload("res://rift/music/foley/spark.wav"),
	"start":preload("res://rift/music/foley/start.wav"),
	"strike":preload("res://rift/music/foley/strike.wav"),
	"surge":preload("res://rift/music/foley/surge.wav"),
	"thunderclap":preload("res://rift/music/foley/thunderclap.wav"),
	"token":preload("res://rift/music/foley/token.wav"),
	"vanish":preload("res://rift/music/foley/vanish.wav"),
	"wave":preload("res://rift/music/foley/wave.wav"),
	"wound":preload("res://rift/music/foley/wound.wav"),
}
const UI=["leaf","token","choose","start"]
const VALLEY=["thunderclap","crackle","birth","gong","blow2","iron"]
const COURT=["shade","art1","art5","wave","sheath","open","frost","pluck","blow1","blow5"]
const SHOT_DB=[-21.,-22.,-19.,-23.,-21.,-19.]
const CONTACT_DB=[-1.,.3,-2.,-1.5,-1.,.7]
# Each row follows Duel.ACCENTS. The empty slot is the real CONTACT tick,
# not a timer started by the player's key press.
const RESONANCE=[
	[["sheath",-6.,.91],["cloth",-8.,1.5],[],["frost",-11.,.83]],
	[["shade",-10.,1.],["cloth",-9.,.78],[],["casket_lid",-5.,.84]],
	[["art2",-6.,1.18],[],["crackle",-8.,.89],["thunderclap",-14.,.75]],
	[["collar",-10.,.97],["art3",-13.,1.2],[],["embers",-10.,1.38]],
	[["ratchet",-5.,.81],[],["iron",-9.,1.23],["embers",-9.,.86]],
	[["pluck",-4.,1.05],["surge",-11.,1.12],[],["wave",-11.,.81]]
]
var last={}
var voices=[]
var head=0
var score:Score
var sfx_level=.7
var speech_level=.6
var ids=[0,1]
var timeline:WeakRef
var test_tones=[]
var demo_hero=-1
var demo_stamp=.0
var flights=[]
const Airflow=preload("res://rift/presentation/airflow.gd")
var airflows=[]
var approaches=[]
var dispatched=false
var paused=false
var silent=false
var selection=0
var solo=false
var preview_role=-1
var preview_age=.0
var lines=[]
var next_line=0
var heard=-1

func _bus(label:String,send:String)->int:
	var idx=AudioServer.get_bus_index(label)
	if idx>=0:return idx
	AudioServer.add_bus()
	idx=AudioServer.bus_count-1
	AudioServer.set_bus_name(idx,label)
	AudioServer.set_bus_send(idx,send)
	return idx

func _pan(bus:int,pos:float)->AudioEffectPanner:
	if AudioServer.get_bus_effect_count(bus)>0:
		return AudioServer.get_bus_effect(bus,0)
	var pan=AudioEffectPanner.new()
	pan.pan=pos
	AudioServer.add_bus_effect(bus,pan)
	return pan

func _room(label:String,lane:int,valley:bool):
	var idx=_bus(label,"Battle" if lane<0 else "Lane"+str(lane))
	if AudioServer.get_bus_effect_count(idx)>0:return
	if valley:
		var eq=AudioEffectEQ6.new()
		eq.set_band_gain_db(0,-1.6)
		eq.set_band_gain_db(1,.9)
		eq.set_band_gain_db(4,-1.7)
		AudioServer.add_bus_effect(idx,eq)
	var room=AudioEffectReverb.new()
	room.room_size=.81 if valley else .87
	room.predelay_msec=69. if valley else 38.
	room.damping=.54 if valley else .4
	room.hipass=.12 if valley else .33
	room.wet=.17 if valley else .23
	room.dry=.95
	AudioServer.add_bus_effect(idx,room)

func _ready():
	_bus("Music","Master")
	_bus("Foley","Master")
	_bus("Battle","Foley")
	_bus("Dialogue","Master")
	for lane in 2:
		_pan(_bus("Lane"+str(lane),"Battle"),-.43 if lane==0 else .43)
	for lane in [-1,0,1]:
		_room("Valley"+str(lane),lane,true)
		_room("Court"+str(lane),lane,false)
		# A separate slot per listener position keeps a busy effects pool
		# from stealing speech. Lines are less widely panned than weapons.
		var speech=AudioStreamPlayer.new()
		speech.bus="Dialogue"
		if lane>=0:
			_pan(_bus("Call"+str(lane),"Dialogue"),-.24 if lane==0 else .24)
			speech.bus="Call"+str(lane)
		add_child(speech)
		lines.append(speech)
	if not AudioServer.get_bus_effect_count(0):
		var limiter=AudioEffectLimiter.new()
		limiter.ceiling_db=-1.8
		AudioServer.add_bus_effect(0,limiter)
	for i in 36:
		var v=AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	for i in 4:
		var label="Ember"+str(i)
		var pan=_pan(_bus(label,"Battle"),.0)
		var v=AudioStreamPlayer.new()
		v.stream=BANK.flame
		v.bus=label
		add_child(v)
		flights.append({"player":v,"pan":pan,"piece":null})
	# One continuous wind bed per receiving lane. Twenty overlapping
	# embers must never turn into twenty copies of the same approaching roar.
	for lane in 2:
		var label="Passing"+str(lane)
		airflows.append(Airflow.new(self,lane,label,_pan(_bus(label,"Battle"),.0)))
		var wind=AudioStreamPlayer.new()
		wind.bus="Lane"+str(lane)
		wind.stream=BANK.surge
		add_child(wind)
		approaches.append({"player":wind,"gain":.0,"pitch":.8})
	score=Score.new(self)
	mix(.6,.7,.6)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Battle"),false)

func _level(bus:String,x:float):
	var idx=AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(idx,x<=.001)
	AudioServer.set_bus_volume_db(idx,linear_to_db(maxf(.0001,x)))

func mix(song,fx,speech:float=-1.):
	_level("Music",song)
	_level("Foley",fx)
	sfx_level=fx
	speech_level=fx if speech<0.0 else speech
	_level("Dialogue",speech_level)
	if speech_level<=.001:_stop_lines()
	if fx<=.001:
		last.clear()
		score.reset()
		stop_preview()
		_clear_flights()
		for v in voices:v.stop()

func follow(sim):
	timeline=weakref(sim)
	ids=[sim.pilots[0].hero,sim.pilots[1].hero]
	sim.cue.connect(cue)
	sim.paper_struck.connect(on_seal)
	sim.extra_release.connect(on_release)
	sim.bomb_accent.connect(on_bomb_accent)
	rewind()

func _clear_flights():
	dispatched=false
	for air in airflows:air.stop()
	for slot in flights:
		slot.player.stop()
		slot.piece=null
	for slot in approaches:
		slot.player.stop()
		slot.player.stream_paused=false
		slot.gain=.0
		slot.pitch=.8

func rewind():
	score.bridal_beat.stop()
	last.clear()
	score.reset()
	stop_preview()
	_clear_flights()
	for v in voices:v.stop()
	_stop_lines()

func _stop_lines():
	heard=-1
	for player in lines:
		player.stop()
		player.stream_paused=false

func _pause(value:bool):
	if value==paused:return
	paused=value
	for air in airflows:air.pause(value)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Battle"),paused)
	for player in lines:
		if player.playing or player.stream_paused:player.stream_paused=paused
	for v in voices:
		if v.bus!=&"Foley" and (v.playing or v.stream_paused):v.stream_paused=paused
	for slot in flights:
		if slot.piece:slot.player.stream_paused=paused
	for slot in approaches:
		if slot.player.playing or slot.player.stream_paused:slot.player.stream_paused=paused

func present(dt:float,game):
	if silent:return
	if game.modal=="listen":
		_pause(false)
		_listen(dt)
		return
	var review=game.screen=="review"
	var waiting=game.modal!="" or (review and not game.tape.playing) or (game.screen=="study" and not game.world.playing)
	_pause(waiting)
	score.step(dt,game,waiting)
	if not waiting and game.screen=="menu" and game.world.rest_mix>=.999:
		var actor=game.world.actor
		var t=actor.repose.t
		if actor.hero==R.QIN and actor.qin_player.idle_struck(t-dt,t):sound("pluck",-1,-18.,.92)
		elif actor.hero==R.BEAST:_bell_at(actor,t-dt,t,-6.)
	if game.screen in ["battle","review"] and game.sim.outcome<0:
		if not waiting and sfx_level>.001:
			var rate=game.tape.SPEEDS[game.tape.speed] if review else 1.
			_flying(game.sim,rate)
			_approach(game.sim,rate,dt)
			for i in 2:
				airflows[i].flow(dt,game.world.stage.courses[i],game.sim.pilots[i],game.touring,rate,approaches[i].gain)
	elif dispatched or not active_empty():
		_clear_flights()
	if game.screen in ["menu","study"]:timeline=null

func active_empty()->bool:
	for air in airflows:
		if air.active:return false
	for slot in flights:
		if slot.piece:return false
	for slot in approaches:
		if slot.gain>.0:return false
	return true

func library(on:bool):
	rewind()
	next_line=0
	selection=0
	solo=false
	preview_role=-1
	if on:_pause(false)

func sample(hero:int):
	rewind()
	if sfx_level<=.001 and (hero!=R.SWORD or speech_level<=.001):return
	preview_role=hero
	preview_age=.0
	_guard(-1,hero)

func _listen(dt:float):
	if preview_role>=0:
		_cross_beats(preview_role,preview_age,preview_age+dt)
		preview_age+=dt
		if preview_age>=3.45:preview_role=-1
	score.listen(dt,selection,solo)

func _clock(lane:int):
	if lane>=0 and timeline:
		var sim=timeline.get_ref()
		if sim:return roundi(sim.time*1000.)
	return Time.get_ticks_msec()

func _due(key:String,lane:int,interval:int):
	var at=_clock(lane)
	var tag=key+str(lane)
	if last.has(tag) and at-last[tag]<interval:return false
	last[tag]=at
	return true

# Read committed objects for their actual owner, flight path and conversion
# flag. Charge attacks without a travelling ember use their own cues.
func _track(q):
	var free=null
	for slot in flights:
		if slot.piece==q:return
		if slot.piece==null:free=slot
		elif free==null and q.kind!=D.ORB and slot.piece.kind==D.ORB:free=slot
	if free==null or not _due("travel"+str(q.kind),q.owner,121):return
	free.piece=q
	free.player.stop()
	free.player.stream_paused=false
	free.player.volume_db=-70.
	free.player.play()

func _flying(sim,speed:float):
	if dispatched:
		dispatched=false
		for q in sim.pieces:
			if q.transit>0. and q.age<=.13 and (q.kind in [D.ORB,D.RETURN] or q.reflected_extra):
				_track(q)
	for slot in flights:
		var q=slot.piece
		if not q:continue
		if q.dead or q.transit<=.0 or not sim.pieces.has(q):
			slot.player.stop()
			slot.piece=null
			continue
		var u=1.-q.transit/q.flight
		var x=q.pos.x/D.WIDTH+q.side-1.
		slot.pan.pan=clampf(x*1.36,-.86,.86)
		var speed_scale=.66 if sim.pilots[q.side].winding() else 1.
		slot.player.pitch_scale=(.90+.074*q.rally+.33*u)*speed_scale*sqrt(speed)
		slot.player.volume_db=(-17. if q.kind==D.ORB else -14.+.7*q.rally)+linear_to_db(maxf(.001,sin(PI*u)))

func _approach(sim,speed:float,dt:float):
	var rush=Vector2.ZERO
	var pitch=Vector2(.82,.82)
	for q in sim.pieces:
		if q.kind not in [D.ORB,D.RETURN] or q.age<.0 or q.transit>0. or q.dead:continue
		var i=q.side
		var p=sim.pilots[i]
		var gap=p.pos.y-q.pos.y
		if gap< -101. or gap>443. or p.guarded():continue
		var x=q.ember_at_y(p.pos.y).x if q.fall_to.y>.0 else q.pos.x
		var side=1.-smoothstep(q.radius+12.,229.,absf(x-p.pos.x))
		var until=q.time_to_y(p.pos.y)
		var close=1.-smoothstep(.0,.64,until)
		var volume=side*close*smoothstep(-101.,.0,gap)*(.66+.12*q.rally)
		if volume>rush[i]:
			rush[i]=volume
			pitch[i]=(.68+.43*close+.081*q.rally)*sqrt(speed)
	for i in 2:
		var slot=approaches[i]
		var v=slot.player
		slot.gain=move_toward(slot.gain,rush[i],dt*9.0)
		if slot.gain<.002:
			slot.gain=.0
			if v.playing:v.stop()
			continue
		slot.pitch=move_toward(slot.pitch,pitch[i],dt*3.1)
		v.pitch_scale=slot.pitch
		v.volume_db=-9.+linear_to_db(slot.gain)
		if not v.playing:v.play(.13)

func stop_preview():
	demo_hero=-1
	test_tones.clear()

func audition(hero:int,elapsed=.0):
	stop_preview()
	demo_hero=hero
	demo_stamp=.0
	sound("art"+str(hero),-1,-5.)
	if hero==R.SEAL:
		for i in 5:test_tones.append(.22+.107*i)
	elif hero==R.BRIDE:test_tones.append(.44)
	elif hero==R.QIN:
		demo_stamp=elapsed
		test_tones=[D.QIN_INTERVAL,2.*D.QIN_INTERVAL]

func _qin_echo(last:bool):
	sound("pluck",-1,-7.,1.5 if last else 1.125)

func preview_step(dt:float):
	if test_tones.is_empty():return
	demo_stamp+=dt
	while not test_tones.is_empty() and demo_stamp>=test_tones[0]:
		test_tones.pop_front()
		match demo_hero:
			R.BRIDE:sound("open",-1,-6.)
			R.QIN:_qin_echo(test_tones.is_empty())
			R.SEAL:sound("crackle",-1,-12.,.84+.08*test_tones.size())

func _bell_at(actor,before:float,now:float,level=.0):
	var tap=actor.keeper.idle_tap(before,now)
	if tap>=0:sound("shell",-1,[-13.,-21.,-14.][tap]+level,[.94,1.02,.908][tap])

# The object knocks from inside, without consuming a bomb. Only call
# on continuous forward playback, never on a seek or a loop reset.
func casket_idle(before:float,after:float):
	if before>=after:return
	var elapsed=fposmod(before,8.)
	var end=elapsed+(after-before)
	for cue in [[.74,"cloth",-17.,1.23],[1.56,"casket_knock",-7.,.83],[1.87,"casket_knock",-9.5,1.12],[2.94,"cloth",-15.,1.38]]:
		if elapsed<cue[0] and end>=cue[0]:sound(cue[1],-1,cue[2],cue[3])

func study_frame(view,before:float):
	# Only a forward step through the marker can emit a cue. Dragging the
	# playhead, changing a take or pausing at the exact frame is silent.
	if not view.playing:return
	if view.take==0 and view.hero==R.BEAST:
		_bell_at(view.actor,before,view.time)
		return
	if view.take==0 and view.hero==R.BRIDE:
		casket_idle(before,view.time)
		return
	if view.take==0 and view.hero==R.QIN:
		if view.actor.qin_player.idle_struck(before,view.time):sound("pluck",-1,-12.,.92)
		return
	if view.marker<.0:return
	if view.time<before:before=.0
	if view.take==2 and view.hero==R.SWORD:
		var full=view.marker-R.RELEASE[R.SWORD]
		if before<full and view.time>=full:sound("jian_hum",-1,-8.5)
	# The playhead can resume between strokes. Read each cue directly
	# from the same time as the hand and the three wavefronts.
	if view.take==2 and view.hero==R.QIN:
		for i in 3:
			var at=view.marker+i*D.QIN_INTERVAL
			if before<at and view.time>=at:
				if i==0:sound("art"+str(R.QIN),-1,-5.)
				else:_qin_echo(i==2)
		return
	if view.take==2 and view.hero==R.BRIDE:
		var retreat=view.marker+.5+R.PARASOL_SECONDS[1]-.45
		if before<retreat and view.time>=retreat:sound("cloth",-1,-12.7,1.32)
	if before<view.marker and view.time>=view.marker:
		match view.take:
			2:audition(view.hero)
			3:_guard(-1,view.hero)
			4:sound("wound",-1,-5.)
	if view.take==3:_cross_beats(view.hero,before-view.marker,view.time-view.marker)

func _cross_beats(hero:int,before:float,after:float):
	for i in D.ACCENTS[hero].size():
		var at=D.ACCENTS[hero][i]*D.STEP
		if before<at and after>=at:on_bomb_accent(-1,hero,i)

func _guard(lane:int,hero:int,ordinal:int=-1):
	var spoken=hero==R.SWORD and not silent and speech_level>.001
	if spoken:
		heard=posmod(ordinal if ordinal>=0 else next_line,CALLS.size())
		if ordinal<0:next_line=(heard+1)%CALLS.size()
		var player=lines[lane+1]
		player.stop()
		player.stream_paused=false
		player.stream=CALLS[heard]
		player.volume_db=CALL_DB[heard]
		player.play()
		score.duck(5.3*minf(1.,speech_level/.55),minf(1.55,player.stream.get_length()-.18))
	_duck(3.4,D.CONTACT[hero]*D.STEP)
	sound("guard",lane,-12.-(5.*minf(1.,speech_level/.55) if spoken else 0.),[.97,.76,1.28,1.16,.84,1.04][hero])

func on_seal(lane:int,pt:Vector2):
	sound("crackle",lane,-11.,.86+pt.y*.00037,127)
	sound("strike",lane,-15.,1.48,91)

func on_release(lane:int,hero:int):
	match hero:
		R.SWORD:sound("sheath",lane,-9.,1.24,175)
		R.SEAL:sound("thunderclap",lane,-6.,1.04,210)
		R.BRIDE:sound("cloth",lane,-10.,.7,260)
		R.BEAST:sound("embers",lane,-8.,1.21,166)
		R.FORGE:sound("iron",lane,-8.,1.18,166)
		R.QIN:sound("pluck",lane,-6.,.75,166)

func _duck(depth:float,length:float):
	if sfx_level>.001:score.duck(depth*minf(1.,sfx_level/.55),length)

func on_bomb_accent(lane:int,hero:int,beat:int):
	var trim=.0
	if hero==R.SWORD and lines[lane+1].playing:
		# Two swordsmen can be speaking different lines at the same time.
		var take=CALLS.find(lines[lane+1].stream)
		if take>=0:trim=CALL_TRIM[take][beat]*minf(1.,speech_level/.55)
	if D.ACCENTS[hero][beat]==D.CONTACT[hero]:
		if not silent and hero==R.BRIDE and lane<=0:score.bow()
		_duck(6.,.48)
		sound("blow"+str(hero),lane,CONTACT_DB[hero]-trim)
		return
	if hero==R.BRIDE:
		if beat==0:sound("casket_knock",lane,-6.,.78)
		elif beat==1:sound("casket_clasp",lane,-5.,1.12)
	var clip=RESONANCE[hero][beat]
	sound(clip[0],lane,clip[1]-trim,clip[2])

func sound(id:String,lane=-1,gain=-9.0,pitch=1.0,interval=0):
	if silent or sfx_level<=.001 or voices.is_empty():return
	if interval>0 and not _due(id,lane,interval):return
	# Keep the main impacts if many enemies dissolve on the same tick.
	var slot=head
	for i in voices.size():
		var pick=(head+i)%voices.size()
		if not voices[pick].playing and not voices[pick].stream_paused:
			slot=pick
			break
		if voices[pick].volume_db<voices[slot].volume_db:slot=pick
	var v=voices[slot]
	if v.playing and v.volume_db>gain:return
	head=(slot+1)%voices.size()
	v.stop()
	v.stream_paused=false
	v.bus="Battle" if lane<0 else "Lane"+str(lane)
	if id in UI:v.bus="Foley"
	elif id in VALLEY:v.bus="Valley"+str(lane)
	elif id in COURT:v.bus="Court"+str(lane)
	v.stream=BANK[id]
	v.volume_db=gain
	v.pitch_scale=pitch
	v.play()

func cue(kind:StringName,lane:int,where:Vector2,info:Dictionary):
	var hero=ids[lane]
	# Repeated weapon and debris sounds can coincide with a line, especially
	# when charge release and an ultimate land together. Keep warning, wound,
	# reflect, and accent levels intact. No change at zero dialogue volume.
	var soft=4.8*minf(1.,speech_level/.55) if lines[1].playing or lines[2].playing else .0
	match kind:
		&"focus":sound("ready",lane,-19.,.84 if hero==R.BRIDE else .98+.04*hero,230)
		&"tier":
			if hero==R.SWORD and info.level==1:
				# One unlooped steel resonance on the actual threshold tick.
				# The other two tiers retain their own distinct cues.
				sound("jian_hum",lane,-8.5-.52*soft)
			else:sound("rank",lane,-14.,[1.,.83,1.,1.25][info.level])
		&"release":
			if info.level==3:sound("guard",lane,-11.,.85)
		&"cast":
			_duck(2.4,.37)
			sound("art"+str(hero),lane,[-8.,-9.,-6.,-10.,-8.,-5.][hero]-.72*soft)
		&"shoot":
			# Vary the attack without consuming a random number from Duel.
			var step=(_clock(lane)/43+int(where.x))%7
			sound("send"+str(hero),lane,SHOT_DB[hero]+.85*(step%3-1)-soft,.9+.039*step,111)
		&"thunder":sound("crackle",lane,-12.,.71+.29*where.x/800.+.28*where.y/800.,76)
		&"strum":sound("pluck",lane,-8.,[1.,1.125,1.5][posmod(info.note,3)])
		&"launch":sound("ratchet",lane,-21.,1.32,148)
		&"soul_latch":sound("casket_clasp",lane,-13.5-soft,1.18)
		&"soul_home":sound("casket_knock",lane,-9.8-soft,.93)
		&"soul_shut":sound("casket_lid",lane,-10.5-soft,1.16)
		&"soul_fade":
			sound("cloth",lane,-14.6-.53*soft,1.42-.052*info.level)
			sound("shade",lane,-22.5-.63*soft,1.17)
		&"unfurl":
			sound("open",lane,-4.-.68*soft,1.11-.06*info.level)
			sound("cloth",lane,-10.-.68*soft,.85+.13*info.level)
			_duck(3.2,.39)
		&"pop":
			var layer=info.get("depth",1)
			sound("vanish",lane,(-18. if info.chain<4 else -21.)-soft,.86+.048*mini(10,info.chain),103)
			if layer==D.BLAST_CAP and _due("deep_blast",lane,670):
				sound("frost",lane,-18.5-soft,1.41)
		&"hit":
			if info.has("remaining"):
				var ready=info.remaining==1
				sound("strike",lane,-14.-soft,1.23 if ready else .95,68)
				if ready and info.rally>=2:
					sound("spark",lane,-15.-soft,1.51 if info.rally==D.LAST_RETURN else .74,125)
			else:sound("strike",lane,-22.-soft,.85+where.y/1700.,98)
		&"break":sound("break",lane,-14.-soft,.92+where.y/2500.,122)
		&"reflect":
			var first=_due("salute",lane,590)
			var rank=D.LAST_RETURN+1 if info.pursuit else info.rally
			sound("reverse" if info.pursuit else "repel",lane,-6. if first else -11.,[.90,1.06,1.23,.88][rank-1],119)
			if rank>=2:sound("embers",lane,-18.+1.46*rank,.78+.17*rank,184)
			if first:_duck(2.5,.2)
		&"banish":sound("break",lane,-14.,.72,163)
		&"hurt":
			sound("wound",lane,-5.,.86 if info.fatal else 1.)
			_duck(3.6,.37)
		&"bomb":
			var sim=timeline.get_ref() if timeline else null
			_guard(lane,hero,-1 if sim and sim.practice else info.get("ordinal",0))
		&"shatter":
			if info.get("style",-1)==R.SWORD:
				sound("frost",lane,-11.-.51*soft,.79,249)
			else:sound("iron",lane,-10.,.82,249)
		&"counter":sound("iron",lane,-10.,.82,249)
		&"fever",&"pickup":sound("pickup",lane,-8.,1. if kind==&"pickup" else .8,122)
		&"moon":sound("moon",lane,-14.,.94,260)
		&"send":
			dispatched=true
			if info.kind==D.ORB:sound("spark",lane,-20.-soft,1.,174)
		&"land":
			if info.kind!=D.EXTRA:sound("fall",lane,-20. if info.kind==D.ORB else -15.,1.,162)
		&"summon":
			sound("birth",lane,-10.,[.84,.73,1.03,1.13,.97,.76][info.hero])
			_duck(4.,.7)
		&"death":sound("birth",lane,-7.,.72)
		&"volley":
			if info.get("style",-1)==R.SWORD:
				# One wind stroke for all five blades. No timer or lingering
				# launch sound if a counter broke the peak during its draw.
				sound("sword_wind",lane,-7.9-.56*soft,.878+where.x*.00022)
				sound("cloth",lane,-15.3-.68*soft,1.54,220)
			else:sound("embers",lane,-19.,1.29)
		&"aim":
			if info.hero==R.SWORD:sound("rift",lane,-9.,.86,158)
			elif info.hero==R.SEAL:sound("art2",lane,-10.,.75,162)
			else:sound("alarm",lane,-13.,.81,242)
		&"prepare":
			if info.get("style",-1)==R.SWORD:
				sound("sheath",lane,-12.3-.32*soft,.94+where.x*.00021)
				sound("alarm",lane,-21.,.94,240)
			else:sound("alarm",lane,-15.,.94,240)
		&"end":
			_duck(6.,.58)
			sound("gong",-1,-6.,.91 if info.result!=2 else .73)

func silence():
	silent=true
	if score:
		rewind()
		score.stop()

func _exit_tree():
	silence()
