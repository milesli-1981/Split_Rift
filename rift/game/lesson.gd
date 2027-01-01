extends RefCounted
## An optional, isolated training match. Completion is driven by the live
## duel's events, never by a key press or a canned animation.
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const TITLES=["御风取符","四连送火","借火反击","释放绝技","大招解围","召来法相"]
const ACCENTS=["取到破阵符","火球已送往对面","火球已反击","绝技已出手","大招已出手","法相已现身"]
var prior=0
var current=0
var elapsed=0.
var wait=-1.
var next_wave=.0
var point=Vector2.ZERO
var target=null
var passes=0

func _init(from:int=0):
	prior=from

func finished():return current>=TITLES.size()

func begin(game):
	game.practice=true
	game.passive=true
	game.waves=false
	game.cue.connect(_cue)
	current=0
	reset(game)

func reset(game):
	elapsed=0.
	wait=-1.
	next_wave=.0
	target=null
	passes=0
	# Only reset at a tick boundary. Keep positions and scores across
	# exercises. Each attack must be performed during the relevant step.
	game.pieces.clear()
	game.cascades.clear()
	for p in game.pilots:
		p.charge=0.
		p.tier=0
		p.charging=false
		p.cast_level=0
		p.cast_age=10.
		p.cooldown=0.
		p.fever=0.
		p.reset_streak()
		p.reset_cascade_display()
		p.immune=0.
		p.blast_age=10.
		p.purge_sites.clear()
		p.cleared=0
		p.fire_timer=0.
		p.energy=30
	var here=game.pilots[0].pos
	point=Vector2(215 if here.x>=400 else 585,514)
	if current in [1,2]:point.y=234.
	if current==0:
		target=game.make(0,D.COIN,point)
		target.radius=34
		target.life=10000000.
	if current in [1,2,4]:_spawn(game)

func _spawn(game):
	var p=game.pilots[0]
	passes+=1
	var right=game.pilots[1]
	if current==1:
		point.y=234.
		for j in 4:
			var at=point+Vector2((j-1.5)*62,17*(j%2))
			var foe=game.make(0,D.FOE,at)
			foe.radius=23
			foe.variant=1 if j==2 else 0
			foe.velocity.y=22.
			foe.life=6.
		next_wave=elapsed+6.45
	elif current==2:
		target=game.send(right,D.ORB,right.pos)
		# The tutorial uses a straight, slow line over the marked target.
		target.fall_to=Vector2.ZERO
		target.target=Vector2(point.x,147)
		target.radius=35
		target.velocity=Vector2.DOWN*232.
		next_wave=elapsed+4.85
	elif current==4:
		for j in [-1,1]:
			var pursuer=game.send(right,D.EXTRA,right.pos,j)
			pursuer.target=Vector2(clampf(p.pos.x+j*83,72.,728.),146)
		next_wave=elapsed+3.13

func _cue(kind,side,at,info):
	if finished() or wait>=0:return
	var passed=false
	if side==0:
		match current:
			0:passed=kind==&"pickup"
			1:passed=kind==&"pop" and info.cascade>=D.CASCADE_START
			2:passed=kind==&"reflect"
			3:passed=kind==&"cast"
			4:passed=kind==&"bomb"
	if current==5:passed=kind==&"summon" and side==1
	if passed:wait=[1.05,1.42,1.34,1.64,3.10,2.66][current]

func tick(game):
	if finished():return
	elapsed+=D.STEP
	if wait>=0.:
		wait-=D.STEP
		if wait<=0.:
			current+=1
			if not finished():reset(game)
		return
	if current in [1,2,4] and elapsed>=next_wave:_spawn(game)
	if current==1:point.y=234.+22.*(elapsed-next_wave+6.45)

func hint(game,touch:bool,automatic:=true):
	var p=game.pilots[0]
	var move="拖动左半屏" if touch else "用 WASD 或方向键"
	var boost="蓄力键" if touch else "空格"
	var burst="大招键" if touch else "X"
	var trigger="射击键" if touch else "C"
	if finished():return ["六式都已掌握。","进入对决，试试用连击和反击压制对手。"]
	if wait>=0:
		return [ACCENTS[current]+"。",["实战拾符可以补充一次大招。","同一串炸到第 4、6、8 个目标时各送一颗火球。","火球反弹三次后，谁再击破它，就化为谁的专属招式。",R.TIPS[p.hero],"无敌三秒，可以穿过敌弹。大招与蓄力分开使用。","双方各有一尊，互不抵消。头像外圈走完，法相退场。"][current]]
	match current:
		0:return [move+"移动到金色符印上。","让角色中心碰到符印即可。"]
		1:return ["移到小怪正下方，"+("松开"+boost if automatic else "点按"+trigger)+"。","一击引爆整队。连爆传得越深，伤害和加分越高。"]
		2:
			if p.pos.y<380:return ["先退到屏幕下半部，再对准落点。","别蓄力，连续射中同一枚火球就能送回去。"]
			return ["对准落点下方，"+("松开"+boost if automatic else "按住"+trigger)+"连续射击。","提前侧移让过金火。击破青白火就能追击。"]
		3:
			if p.tier>=1:return ["现在松开"+boost+"。","即将施展「"+R.SKILLS[p.hero]+"」。"]
			return ["按住"+boost+"，等顶部灵气条第一段亮满后松开。","蓄力会暂停普攻，第一档绝技不消耗灵气。"]
		4:return ["按 "+burst+" 施放「"+R.BOMBS[p.hero]+"」。","按下无敌三秒，出招命中时清场。不用蓄力，命中后也能解围。"]
		5:
			if p.tier==3:return ["现在松开"+boost+"。","即将召来「"+R.BOSSES[p.hero]+"」。"]
			return ["按住"+boost+"，三段全亮再松开。","实战要先攒满三十点灵气。这里已经备好。"]
	return []
