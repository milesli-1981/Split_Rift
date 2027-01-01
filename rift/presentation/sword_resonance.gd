extends RefCounted
## The sound of suspended blades belongs to the pose, not to the tier cue.
## Two free-running stereo loops contain the flex of three blades and the
## brighter chatter of their edges. They never borrow an attack voice.
const STEEL=preload("res://rift/music/foley/jian_steel.wav")
const EDGE=preload("res://rift/music/foley/jian_quiver.wav")
const D=preload("res://rift/game/duel.gd")
const FIRST=D.R.CHARGE[D.R.SWORD]
var players:Array[AudioStreamPlayer]=[]
var level=Vector2.ZERO
var offset=.0
var active=false

func _init(host:Node,lane:int):
	offset=1.713 if lane==1 else .0
	for stream in [STEEL,EDGE]:
		var player=AudioStreamPlayer.new()
		player.stream=stream
		player.bus="Battle" if lane<0 else "Lane"+str(lane)
		player.volume_db=-80.
		host.add_child(player)
		players.append(player)

func pause(value:bool):
	if active:
		for player in players:player.stream_paused=value

func stop():
	if not active:return
	for player in players:
		player.stop()
		player.stream_paused=false
	active=false
	level=Vector2.ZERO

func _play(age:float,pitch:float):
	for i in 2:
		var player=players[i]
		player.pitch_scale=pitch*(1.003 if i==1 else 1.)
		player.volume_db=(-5.3 if i==0 else -6.95)+linear_to_db(maxf(.0001,level[i]))
		if not active:player.play(fposmod(age+offset,float(player.stream.loop_end)/player.stream.mix_rate))
	active=true

func hold(dt:float,age:float,meter:float,rate:float,room:float):
	# A tap is silent. On key-up leave a small gap before the 135 ms cast.
	if age<=.145:
		if not active:return
		level=level.move_toward(Vector2.ZERO,dt*25.*maxf(1.,rate))
		if level.is_zero_approx():stop()
		else:_play(age,players[0].pitch_scale)
		return
	# Meter can stop at one while the orbit keeps going. Back off a little
	# after each flare and let the brighter partials build towards the next.
	var rank=clampf((meter-1.)*.5,.0,1.)
	var rise=smoothstep(.145,FIRST-.40,age)
	var edge=smoothstep(.245,FIRST-.24,age)
	var bloom=1.-smoothstep(FIRST-.04,FIRST+.28,age)
	var rest=1.-.27*smoothstep(4.35,6.85,age)
	var target=Vector2(rise*(.79+.21*bloom+.27*rank),edge*(.64+.35*bloom+.55*rank))
	level=level.lerp(target*room*rest,1.-exp(-dt*31.))
	var pitch=(.984+.016*rise+.028*rank)*pow(rate,.18)
	_play(age,pitch)

func draw(q:D.Piece,rate:float,room:float):
	# Only this lane's five locked trajectories sustain its shorter shiver.
	if not q:
		stop()
		return
	var age=D.WINDUP-(q.next_hit-q.age)
	var lift=smoothstep(.0,.17,age)*(.62+.38*smoothstep(.06,D.WINDUP,age))
	if not active:
		for player in players:player.bus="Lane"+str(q.side)
	level=Vector2(.96,1.19)*lift*room
	_play(2.16+age+q.step*.613,(1.086+.036*lift)*pow(rate,.18))
