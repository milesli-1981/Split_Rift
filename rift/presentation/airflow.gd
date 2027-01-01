extends RefCounted
## Continuous foley, outside the attack pool. One near-field mix per lane.
## No timers or delayed calls survive a pause, rewind or change of arena.
const WIND=preload("res://rift/music/foley/pass_wind.wav")
const WATER=preload("res://rift/music/foley/pass_water.wav")
const LEAVES=preload("res://rift/music/foley/pass_leaves.wav")
const CLASP=preload("res://rift/music/foley/pass_lamp.wav")
var streams=[]
var pan:AudioEffectPanner
var levels=Vector3.ZERO
var side:int
var swing=.0
var chime_tick=-600
var active=false

func _init(host:Node,lane:int,bus:String,stereo:AudioEffectPanner):
	side=lane
	pan=stereo
	for source in [WIND,WATER,LEAVES,CLASP]:
		var player=AudioStreamPlayer.new()
		player.stream=source
		player.bus=bus
		player.volume_db=-80.
		host.add_child(player)
		streams.append(player)

func pause(hold:bool):
	for v in streams:
		if v.playing or v.stream_paused:v.stream_paused=hold

func stop():
	for v in streams:
		v.stop()
		v.stream_paused=false
	levels=Vector3.ZERO
	active=false
	swing=.0
	chime_tick=-600

func _mix(idx:int,target:float,volume:float,pitch:float,dt:float,time:float):
	var v=streams[idx]
	var alpha=1.-exp(-dt*(14. if target>levels[idx] else 5.6))
	levels[idx]=lerpf(levels[idx],target,alpha)
	if levels[idx]<.006:
		if v.playing:v.stop()
		return
	v.pitch_scale=lerpf(v.pitch_scale,pitch,1.-exp(-dt*9.4))
	v.volume_db=volume+linear_to_db(levels[idx])
	if not v.playing:
		v.pitch_scale=pitch
		v.play(fposmod(time+side*1.713,v.stream.get_length()))

func flow(dt:float,route,p,solo:bool,rate:float,warning:float,duet=.0):
	if not route.active:
		if active:stop()
		return
	active=true
	var cue=route.activity
	var speed=cue.x
	var loud=clampf(cue.z,.0,1.)
	var cross=(p.pos.x-400.)/400.
	var pitch=sqrt(rate)
	var gain=1. if solo else .58-.29*clampf(warning,.0,1.)
	gain*=1.-duet*.87
	if p.guarded():gain*=.23
	pan.pan=clampf(cross*.48 if solo else (side-.5)*.81+cross*.183,-.8,.8)
	var breeze=clampf(.045*route.gain+.78*speed*speed+.064*absf(route.turn)*route.gain,.0,1.)
	var mist=clampf(cue.y,.0,1.)
	var rustle=.0
	if route.level in [1,2]:
		rustle=maxf(.94*loud,cue.w*(.63 if route.level==2 else .35))
	if route.level==3:breeze+=cue.w*.19
	_mix(0,breeze*gain,-11.9,(.72+.53*speed+.029*side)*pitch,dt,route.clock)
	_mix(1,mist*gain,-10.8,(.88+.24*speed-.023*side)*pitch,dt,route.clock)
	_mix(2,rustle*gain,-12.9,(.83+.34*speed+.021*side)*pitch,dt,route.clock)
	if duet<.15 and route.level==1 and loud>.39 and swing<=.39 and route.step-chime_tick>51:
		var bell=streams[3]
		bell.volume_db=-14.+linear_to_db(maxf(.012,gain))
		bell.pitch_scale=(.86+.07*side+.11*loud)*pitch
		bell.play()
		chime_tick=route.step
	swing=loud
