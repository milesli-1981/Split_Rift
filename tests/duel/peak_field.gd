extends SceneTree
## Paired sample. Run the same file on two builds. A hit means a real loss
## of HP to a peak sword during the opening summon, at most once per duel.
const D=preload("res://rift/game/duel.gd")
const AI=preload("res://rift/game/opponent.gd")
var hit=false

func on_cue(kind,side,_where,_info,defender):
	if kind==&"hurt" and side==defender.side and defender.ko_by==D.BOLT:hit=true

func sample(level:int,n:int,second:bool)->int:
	@warning_ignore("integer_division")
	var side=(n/6)%2
	var hero=n%6
	var sim=D.new(0 if side else hero,hero if side else 0,level,370463+37*n if second else 80471+17*n)
	var defender=sim.pilots[side]
	var caster=sim.pilots[1-side]
	var bot=AI.new(5760+n*53 if second else 717+n*123,level)
	var rival=AI.new(3413+n*1987 if second else 301+n*917,level)
	@warning_ignore("integer_division")
	defender.pos.x=[400.,200.,600.,400.][(n/12)%4]
	hit=false
	var report=on_cue.bind(defender)
	sim.cue.connect(report)
	sim.summon(caster)
	for step in 699:
		if sim.outcome>=0 or hit:break
		var input=[{},{}]
		input[side]=bot.command(sim,defender)
		input[1-side]=rival.command(sim,caster)
		sim.advance(input)
	sim.cue.disconnect(report)
	return int(hit)

func _initialize():
	for level in [1,2,0]:
		var affected=0
		for n in 48:affected+=sample(level,n,false)
		for n in 96:affected+=sample(level,n,true)
		print("Peak field level ",level,", hits in ",affected,"/144 openers")
	quit()
