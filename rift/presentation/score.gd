extends RefCounted
## Music and weather have independent, equal-power transitions.
## Only music makes room for dialogue and combat. Weather is FX.
const R=preload("res://rift/game/roster.gd")
const SONGS={
	"bride_veil":preload("res://rift/music/score/bride_veil.ogg"),
	"bride_flow":preload("res://rift/music/score/bride_flow.ogg"),
	"pines":preload("res://rift/music/score/pines.ogg"),
	"river":preload("res://rift/music/score/river.ogg"),
	"nuptial":preload("res://rift/music/score/nuptial.ogg"),
	"grove":preload("res://rift/music/score/grove.ogg"),
	"basalt":preload("res://rift/music/score/basalt.ogg"),
	"sky":preload("res://rift/music/sky.ogg"),
	"homeward":preload("res://rift/music/score/homeward.ogg"),
	"dusk":preload("res://rift/music/score/dusk.ogg"),
	"ridge":preload("res://rift/music/score/ridge.ogg"),
	"courtyard":preload("res://rift/music/score/courtyard.ogg"),
	"bamboo":preload("res://rift/music/score/bamboo.ogg"),
	"cavern":preload("res://rift/music/score/cavern.ogg"),
}
const ARENA=["river","nuptial","grove","basalt"]
const AIR=["ridge","courtyard","bamboo","cavern"]
const CODAS=["homeward","dusk"]
const PLAYLIST=["pines","river","nuptial","grove","basalt","sky"]
const TITLES=["松风入局","剑渡云海","月下红轿","林间逐影","玄岩战鼓","弦上行舟"]

class Pair:
	var players=[]
	var keys=["",""]
	var weights=[0.,0.]
	var current=0
	var level=-2.

	func _init(host:Node,bus:String,initial:float):
		level=initial
		for i in 2:
			var v=AudioStreamPlayer.new()
			v.bus=bus
			v.volume_db=-80.
			host.add_child(v)
			players.append(v)

	func selected()->String:
		return keys[current]

	func change(key:String,song:AudioStream,loop:bool):
		if key==selected():return
		if key==keys[1-current]:
			current=1-current
			return
		# If the user turns the page mid-transition, steal the quieter side.
		current=0 if weights[0]<=weights[1] else 1
		var v=players[current]
		v.stop()
		v.stream=song
		v.stream.loop=loop
		v.volume_db=-80.
		weights[current]=0.
		keys[current]=key
		v.play()

	func step(dt:float,db:float,seconds:float,muted=false):
		level=move_toward(level,db,dt*(66. if db<level else 13.))
		for i in 2:
			if keys[i].is_empty():continue
			weights[i]=move_toward(weights[i],1. if i==current else .0,dt/seconds)
			var v=players[i]
			v.volume_db=-80. if muted else level+linear_to_db(maxf(.0001,sqrt(weights[i])))
			if weights[i]<=.0 and i!=current:
				v.stop()
				keys[i]=""

	func stop():
		for i in 2:
			players[i].stop()
			keys[i]=""
			weights[i]=.0

# The drum is out of both loops. Trigger it on the existing contact event
# so an early X and a delayed manual cast move the accent with the bow.
var bridal_beat:AudioStreamPlayer
var music:Pair
var air:Pair
var hold=.0
var reduction=.0

func _init(host):
	bridal_beat=AudioStreamPlayer.new()
	bridal_beat.bus="Music"
	bridal_beat.stream=preload("res://rift/music/score/bride_beat.wav")
	bridal_beat.volume_db=-3.5
	host.add_child(bridal_beat)
	music=Pair.new(host,"Music",-1.)
	air=Pair.new(host,"Foley",-12.)

func bow():
	if music.selected()=="bride_flow":
		bridal_beat.stream_paused=false
		bridal_beat.play()

func duck(depth:float,length:float):
	if depth<reduction:return
	reduction=depth
	hold=length

func reset():
	hold=.0
	reduction=.0

func stop():
	bridal_beat.stop()
	music.stop()
	air.stop()
	reset()

func _tick(dt:float):
	hold=maxf(.0,hold-dt)
	if hold<=.0:reduction=.0

func listen(dt:float,selection:int,solo:bool):
	var key=PLAYLIST[selection]
	music.change(key,SONGS[key],true)
	_tick(dt)
	music.step(dt,-2.-reduction,.55,solo)
	# The audition page isolates the actual game assets without changing
	# the user's saved sliders or resetting the playhead when toggled.
	air.step(dt,-13.,.42,true)

func step(dt:float,game,paused:bool,duet=.0,strings=.0):
	var stage=game.stage if game.screen in ["menu","study"] else game.live_stage
	var key="pines"
	var db=-1.
	var bed=-12.5
	var fade=1.15
	match game.screen:
		"study":
			key="sky"
			db=-5.
			var view=game.world
			if view.hero==R.BRIDE:
				key="bride_flow" if view.take in [1,2,3] else "bride_veil"
				db=-2.4
				fade=.54
				# Follow the empty palm also after a seek or at quarter speed.
				if view.take==0:
					db-=4.*smoothstep(10.18,10.83,view.time)*(1.-smoothstep(11.64,12.12,view.time))
		"intro","battle","review":
			key=ARENA[stage]
			if game.showing_ultimate:
				key="bride_flow" if game.sim.pilots[0].hero==R.BRIDE else "river"
			elif game.lesson or (game.sim.practice and not game.sim.touring):key="sky"
			db=-2.4 if game.showing_ultimate else -.9
			bed=-17.
			fade=.85
		"result":
			var winner=game.sim.outcome
			var won=winner==0 or (winner==1 and (game.mode==1 or game.spectator))
			var outro="homeward" if won else "dusk"
			if game.result_age<SONGS[outro].get_length()-.76:key=outro
			fade=.72 if key==outro else 1.1
	if paused:
		db-=8.
		bed-=4.
	else:_tick(dt)
	if bridal_beat.playing or bridal_beat.stream_paused:
		if key!="bride_flow":bridal_beat.stop()
		else:bridal_beat.stream_paused=paused
	music.change(key,SONGS[key],key not in CODAS)
	var backing=12. if game.screen in ["battle","review"] and game.showing_ultimate else 4.6
	music.step(dt,db-maxf(reduction,maxf(22.*duet,backing*strings)),fade)
	air.change(AIR[stage],SONGS[AIR[stage]],true)
	air.step(dt,bed-maxf(19.*duet,10.*strings),.83)
