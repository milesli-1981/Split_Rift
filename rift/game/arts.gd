extends RefCounted
## F7 uses regular inputs against a small, repeatable formation. The demo
## never calls cast, awards hits, moves a projectile or changes a cooldown.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Bot=preload("res://rift/game/opponent.gd")
const LEAD=26
# The same three short normal-fire presses are used on both halves.
const PICKS=[39,76,113]
var lead=LEAD
var rank:int
var release:int
var running=true
var hero:int
var sidestep=Vector2.ZERO
var defending=false
var notes=false
var crossing=false

func _init(sim:D,tier:int,solo_duet:=false,teach_notes:=false,compare_strings:=false):
	rank=tier
	hero=sim.pilots[0].hero
	if hero==R.FORGE:lead=63
	notes=teach_notes and hero==R.QIN and tier==1
	crossing=compare_strings and tier==1 and hero==R.QIN and sim.pilots[1].hero==R.QIN
	if notes:lead=248
	release=lead+ceili(R.CHARGE[hero]*tier/D.STEP-.0001)
	sim.rng.seed=4171+hero*107+rank
	var x=[400.,241.,220.,400.,227.,251.][hero]
	sim.pilots[0].pos=Vector2(x,696.)
	# Arrange the targets at their expected height at the end of the hold.
	match hero:
		R.SWORD:
			# One blade breaks the armour, the other two must both connect.
			_enemy(sim,400,333,12)
			_enemy(sim,285,172,3)
			_enemy(sim,515,172,3)
		R.BRIDE:
			_enemy(sim,248,351,6)
			_enemy(sim,400,260,2)
		R.SEAL:
			for j in 5:_enemy(sim,220+j*93,488-88.*sin(PI*j/4.),3)
		R.BEAST:
			_enemy(sim,132,254,3)
			_enemy(sim,317,320,3)
			_enemy(sim,505,302,10)
			_enemy(sim,710,230,3)
		R.FORGE:
			# Finish the plated target, move over and hold the next hammer, then
			# fire it through the newly opened furnace at rank three.
			_enemy(sim,227,471,4)
			match rank:
				1:
					_enemy(sim,400,309,5)
					_enemy(sim,526,401,3)
				2:
					# Leave one armoured target in the central overlap and
					# separate targets for the anvil and the outer sparks.
					_enemy(sim,322,480,3)
					_enemy(sim,400,334,10)
					for i in [-4,-2,2,4]:
						_enemy(sim,400+sin(D.flower_angle(i))*318,477-cos(D.flower_angle(i))*318,3)
				3:
					for x0 in [292.,508.]:_enemy(sim,x0,375.,5)
					_enemy(sim,400,228,12)
					_enemy(sim,310,153,3)
					_enemy(sim,490,153,3)
		R.QIN:
			if crossing:
				# Identical targets, release position, timing and second stop.
				# Only the initial height differs. On the right the pilot
				# flies past the gold string before casting.
				release=lead+3*sim.pilots[0].beat_interval()
				for side in 2:
					sim.pilots[side].pos=Vector2(400.,825. if side else 680.)
					# The lower two are behind the widening wave. Only a
					# vibration can hurt them. The right one has armour.
					for point in [Vector2(165,179),Vector2(400,215),Vector2(635,179),Vector2(260,532),Vector2(540,532)]:
						var target=sim.make(side,D.FOE,point)
						target.variant=2 if point.x==400. else int(point.y<300.)
						target.radius=20.
						target.velocity=Vector2.ZERO
						target.armor=point.x==540.
						target.scale_hp(2 if point.y<300. else 1)
				return
			# This launcher studies the seven attacks themselves. The
			# normal F7 rehearsal still has its targets and counter-orbs.
			if solo_duet and rank==3:return
			if notes:
				sim.pilots[0].pos.x=80.
				return
			_strings(sim)

func _strings(sim:D):
	# Two targets at the strings and three beyond the second crossing.
	_enemy(sim,148,533,1)
	sim.pieces.back().armor=true
	_enemy(sim,681,350,2)
	_enemy(sim,402,245,4)
	_enemy(sim,168,171,2)
	_enemy(sim,632,171,2)

func _enemy(sim:D,x:float,y:float,hp:int):
	var q=sim.make(0,D.FOE,Vector2(x,y-12.*(release-sim.tick)*D.STEP))
	q.variant=(q.uid+hero)%4
	q.velocity.y=12.
	q.armor=hp>3
	q.scale_hp(hp)

func drive(sim:D,cmd:Dictionary,auto_fire:bool):
	if not running:return
	if cmd.move.length_squared()>.0 or cmd.hold or cmd.bomb or (not auto_fire and cmd.fire):
		running=false
		return
	var dt=sim.tick-release
	cmd.fire=false
	cmd.hold=sim.tick>=lead and dt<0
	match hero:
		R.SWORD:
			if dt>=-13 and dt<=0:cmd.move=Vector2.UP
		R.BRIDE:
			if dt>=34 and dt<84:cmd.move=Vector2.RIGHT
			if dt==46:
				# A real, returnable ember crosses the silk outside the canopy.
				var orb=sim.make(0,D.ORB,Vector2(523.,124.))
				orb.owner=1
				orb.style=sim.pilots[1].hero
				orb.velocity=Vector2.DOWN*380.
				orb.radius=D.BASE_RADIUS
				orb.scale_hp(3)
		R.SEAL:
			if dt>=-62 and dt<0:
				cmd.move=Vector2(1.,-.47 if dt< -31 else .47).normalized()
		R.BEAST:
			if dt>=10 and dt<24:cmd.move=Vector2.RIGHT
			if dt>=26 and dt<30:cmd.hold=true
		R.FORGE:
			cmd.fire=(sim.tick>=4 and sim.tick<49) or (rank==3 and dt>=0 and dt<249)
			if sim.tick>=lead and sim.tick<lead+26:cmd.move=Vector2.RIGHT
			if rank==1 and dt>=20 and dt<50:cmd.move=Vector2.RIGHT
			if rank==3:
				if dt>=82 and dt<100:cmd.move=Vector2.RIGHT
				if dt>=127 and dt<145:cmd.move=Vector2.LEFT
		R.QIN:
			if crossing:
				_cross_input(sim,cmd,0)
				return
			if notes:
				var j=sim.tick
				if j<lead:
					# Five articulated strokes, then two groups of four
					# using the standard fire and movement controls.
					cmd.fire=j in [16,40,64,88,112] or (j>=135 and j<177) or (j>=192 and j<234)
					if j>16 and j<112 and posmod(j-17,24)<20:cmd.move=Vector2.RIGHT
					if j>=122 and j<181:cmd.move=Vector2.LEFT
					return
				if j==lead:_strings(sim)
			var elapsed=sim.tick-lead
			var gap=sim.pilots[0].beat_interval()
			if elapsed>=gap and elapsed<2*gap:cmd.move=Vector2.RIGHT
			if dt>=0 and dt<20:cmd.move=Vector2.LEFT
			cmd.fire=dt in PICKS

func _cross_input(sim:D,cmd:Dictionary,side:int):
	var beat=sim.pilots[side].beat_interval()
	var elapsed=sim.tick-lead
	cmd.hold=elapsed>=0 and sim.tick<release
	cmd.fire=sim.tick-release in PICKS
	if elapsed<beat:return
	var height=680. if elapsed<2*beat else 576.
	var speed=R.SPEED[R.QIN]*D.STEP
	cmd.move=Vector2(0.,clampf((height-sim.pilots[side].pos.y)/speed,-1.,1.))

# Read the two real, locked bearings once. The demonstration partner can
# bank up or down as well as sideways, with the same speed as in a match.
func _dodge(sim:D,p)->Vector2:
	var best=-INF
	var goal=Vector2(664.,710.)
	for x in [109.,691.,195.,605.]:
		for y in [710.,463.,804.,305.]:
			var dest=Vector2(x,y)
			var clearance=185.
			for q in sim.pieces:
				if q.side!=p.side or q.kind!=D.EXTRA or q.style!=R.SWORD or not q.step:continue
				for f in range(0,66,2):
					var dt=f*D.STEP
					if q.age+dt<.4:continue
					var at=p.pos.move_toward(dest,R.SPEED[p.hero]*dt)
					var blade=D.extra_path(q,q.age+dt-.4)
					var edge=q.velocity.normalized()*33.
					clearance=minf(clearance,at.distance_to(Geometry2D.get_closest_point_to_segment(at,blade-edge,blade+edge)))
			# Leave the middle lanes clear for the two ordinary embers.
			var score=clearance-.04*absf(dest.y-710.)-.04*minf(x,800.-x)
			if score>best:
				best=score
				goal=dest
	return goal

func reply(sim:D)->Dictionary:
	var cmd={"fire":false,"move":Vector2.ZERO}
	if crossing and running:
		_cross_input(sim,cmd,1)
		return cmd
	var dt=sim.tick-release
	if not running or dt<34:return cmd
	# Only the direct pair reaches the partner before the usual gate cue.
	if dt<65 and (rank!=2 or hero!=R.BRIDE):return cmd
	if rank==1 and hero!=R.QIN and not sim.manifestation(0):return cmd
	# After the first visible telegraph the sparring partner demonstrates a
	# possible escape, with normal speed, collision and vulnerability.
	var p=sim.pilots[1]
	var to=Vector2(400.,710.)
	match hero:
		R.SWORD:
			if dt>=68:
				if sidestep==Vector2.ZERO:sidestep=_dodge(sim,p)
				to=sidestep
		R.BRIDE:
			if rank==2 and dt<73:to.y=526.
			if dt>=84:to.x=77.
			# The ember returned by the thread also samples the partner's motion.
			if rank==2 and dt>=178:to.x=279.
			elif dt>=192:to.x=202.
		R.SEAL:
			if dt>=(91 if rank==2 else 104):to.x=663.
			if sim.manifestation(0):
				for q in sim.pieces:
					if q.kind!=D.BOSS or q.side!=p.side or q.style!=R.SEAL or q.salvo.is_empty():continue
					var left=q.next_hit-q.age
					if left>0. and left<=.36:to=Bot.clear_seals(p,q,to,R.SPEED[p.hero]*left)
					break
		R.BEAST:
			to.x=278. if dt<121 else 722.
			if dt>=177:to.x=190.
		R.FORGE:
			if dt>=85:to.x=112.
			if sim.manifestation(0):
				for q in sim.pieces:
					if q.kind==D.BOSS and q.style==R.FORGE and q.side==p.side and not q.salvo.is_empty():
						to=D.Glass.evade(q,p.pos,to,R.SPEED[p.hero])
		R.QIN:
			to.y=475.
			if dt>=88:to.x=304. if rank==3 else 624.
			# Each motion begins after a visible lock. The second breath
			# comes from the other bank. Cut back into the last open sector.
			if rank==3:
				if dt>=79:to=Vector2(163.,526.)
				if dt>=126:to=Vector2(163.,710.)
				if dt>=156:to=Vector2(545.,692.)
				if dt>=221:to=Vector2(565.,599.)
				if dt>=301:to=Vector2(345.,599.)
				if dt>=353:to=Vector2(345.,437.)
				if dt>=446:to=Vector2(360.,544.)
				if dt>=531:to=Vector2(243.,442.)
	cmd.move=(to-p.pos).limit_length(R.SPEED[p.hero]*D.STEP)/(R.SPEED[p.hero]*D.STEP)
	return cmd

func tip(tick:int)->String:
	var dt=tick-release
	if hero==R.BRIDE and rank==2 and running and dt>=0 and dt<86:
		return "双花循弧飞出" if dt<29 else "右侧　上下移开，避过花心"
	if hero==R.QIN and running:
		var gap=roundi(R.CHARGE[hero]*.5/D.STEP)
		if crossing:
			if dt<0:return "左穿两弦　右越过金弦"
			if dt<40:return "松手留弦　等待普攻"
			if dt<57:return "普攻触弦　震伤弦边小兵"
			if dt<76:return "左分三路　右只加宽"
			if dt<124:return "弦光回亮　再拨两次"
			return "按住 Z 接手　按 1 重看"
		if notes:
			if tick<13:return "横移换音　轻点拨弦"
			if tick<124:return ["宫","商","角","徵","羽"][clampi(floori((tick-17)/24.),0,4)]+"　·　轻拨一弦"
			if tick<lead:return "连奏　四拨一组"
			if tick<lead+gap:return "第一拍　金弦定在左侧"
			if tick<lead+2*gap:return "横移　青弦定在右侧"
			if dt<40:return "松手留弦　回到中间"
			if dt<51:return "普攻迎向金弦"
			if dt<66:return "金弦震敌　单音化波"
			if dt<105:return "穿过青弦　分向三路"
			return "C 拨弦　按 1 重看"
		if tick<lead+gap:return "按住蓄力　听第一声留弦"
		if tick<lead+2*gap:return "横移　把第二弦留在另一侧"
		if dt<0:return "等弦光再亮　合拍松手"
		if dt<40:return "松手留弦　再按普攻"
		if dt<65:return "普攻触弦　震敌化波"
		if dt<(79 if rank==3 else 88) or rank==1:return "穿过两弦　分向三路"
		if rank==3:
			if dt<111 or (dt>=292 and dt<341):return "琴起　横移避锋"
			if dt<160 or (dt>=341 and dt<391):return "笛答　上下错开"
			if dt<245 or (dt>=391 and dt<469):return "合奏　穿过波纹缺口"
			if dt>=523:return "尾声　留在圆心或穿过缺口"
			return "趁换气　找水纹缺口"
	if hero==R.FORGE and running:
		if tick<lead:return "两錾一锤　第三击震开周围"
		if dt<0 and tick<lead+75:return "小炉随行　蓄力时自动吐火"
		if rank==1:return "回山锤　出手后横移，牵锤扫回"
		if rank==3 and dt>=66:return "右侧　铜镜不破，金线锁定后移开"
		if dt<66:
			return "打铁花　正中可连中三束" if rank==2 else "三昧炉　开炉飞锤，炉后淬兵"
	if not running or rank==1 or dt<66:return R.ART_HINT[hero]
	if hero==R.SEAL and rank==3 and dt<219:return "右侧　避开朱印，再让开大符"
	if dt<219:return "右侧　"+R.DODGE_HINT[hero]
	if rank==3:return "法相　"+R.BOSSES[hero]+("　·　两轮折光" if hero==R.FORGE else "　·　两道追击")
	return "%s × %d　火球 × %d"%[R.EX[hero],R.SECOND_EX[hero],4-R.SECOND_EX[hero]]

func finished(tick:int)->bool:
	if crossing:return running and tick>=release+208
	if notes:return running and tick>=release+200
	if hero==R.QIN and rank==3:return running and tick>=release+634
	return running and tick>=release+(440 if rank==3 else 304)
