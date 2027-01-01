extends SceneTree
## Isolated first volleys, damage propagation and scoring. Use the same
## collisions and wave schedule as a match, with human triggers held off.
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Tape=preload("res://rift/game/tape.gd")
const WAIT={"fire":false}
var errors=0
var checks=0

func check(value,label):
	checks+=1
	if not value:
		errors+=1
		printerr("FAIL ",label)

func plain():
	var game=D.new(0,1,1,423)
	game.waves=false
	return game

func advance(game,n):
	for i in n:game.advance([WAIT,WAIT])

func wave(hero,manual):
	var s=D.new(hero,1,1,423)
	var p=s.pilots[0]
	var levels=[]
	var shots=[]
	var sends=[]
	s.cue.connect(func(k,side,at,info):
		if side!=0:return
		if k==&"shoot":shots.append(at)
		if k==&"pop":levels.append(info.depth)
		if k==&"send" and info.kind==D.ORB:sends.append(levels.size()))
	for f in 288:
		s.advance([{"fire":not manual or f==198},WAIT])
	check(p.hp==5 and p.kills==8 and p.best==8,"real first wave "+str(hero))
	var expected=[4,6,8] if manual else []
	check(sends==expected and p.sent==expected.size() and p.energy==16,"sends follow the same explosion")
	check(p.best_cascade==(8 if manual else 2),"reaction length is independent of depth")
	print("First wave manual=",manual," sends=",sends," best cascade=",p.best_cascade)
	# Sword projectile radius makes contact earlier on the same trajectory.
	var peak=5 if hero==R.SWORD else 6
	var bonus=950 if hero==R.SWORD else 1050
	if manual:
		check(shots.size()==1,"one real regular shot")
		check(levels==([1,2,3,3,4,4,5,5] if hero==R.SWORD else [1,2,3,4,4,5,6,6]),"branching generation, not combo "+str(hero))
		check(p.score==1500+bonus and p.bonus_score==bonus and p.streak_bonus==bonus,"layered score")
		check(p.best_depth==peak and p.streak_depth==peak,"peak generation")
	else:
		check(shots.size()==20 and p.score==1600 and p.bonus_score==100 and p.best_depth==2,"default auto baseline")
	print("Wave ",hero," manual ",manual," shots ",shots.size()," generations ",levels," score ",p.score," bonus ",p.bonus_score)
	advance(s,95)
	check(p.chain==0 and p.streak_depth==0 and p.streak_bonus==0 and p.best==8,"streak expires, record survives")
	check(p.best_depth==(peak if manual else 2) and p.bonus_score==(bonus if manual else 100),"round totals survive")

func line():
	# Spacing permits only the next neighbour to pop, including at the cap.
	var s=plain()
	var p=s.pilots[0]
	for i in 8:s.make(0,D.FOE,Vector2(92+88*i,396))
	s.make(0,D.SHOT,Vector2(92,396))
	var found={}
	var damage=[]
	for frame in 90:
		advance(s,1)
		for b in s.pieces:
			if b.kind!=D.BLAST or b.uid in found:continue
			found[b.uid]=true
			damage.append(b.damage)
			check(b.chain==damage.size(),"continues past the cap")
			# Test a 17-HP enemy behind an invulnerable manifestation at the centre of this very blast.
			var probe=plain()
			probe.last_id=900
			var boss=probe.make(0,D.BOSS,b.pos)
			boss.scale_hp(17)
			var local=probe.make(0,D.FOE,b.pos)
			local.scale_hp(17)
			var other=probe.make(1,D.FOE,b.pos)
			other.scale_hp(17)
			probe._collide(b)
			probe._collide(b)
			check(boss.hp==17 and local.hp==17-b.damage and other.hp==17,"damage once on this lane")
	check(damage==[3,4,5,6,7,7,7,7],"actual damage by generation")
	check(p.best_depth==8 and p.bonus_score==1100 and p.score==2600,"deep bonus capped per foe")
	check(p.sent==3 and p.kills==8,"no extra sends from blast bonus")

func separate():
	var s=plain()
	var p=s.pilots[0]
	for i in 8:
		var at=Vector2(110+190*(i%4),245 if i<4 else 515)
		s.make(0,D.FOE,at)
		s.make(0,D.SHOT,at)
	advance(s,20)
	check(p.best==8 and p.best_depth==1 and p.kills==8 and p.sent==0 and p.best_cascade==1,"temporal streak, unrelated roots")
	check(p.score==1500 and p.bonus_score==0,"no collateral bonus without collateral kills")
	s=plain()
	p=s.pilots[0]
	for i in 8:s.make(0,D.FOE,Vector2(140+70*i,260))
	s.advance([{"bomb":true,"fire":false},WAIT])
	advance(s,D.CONTACT[p.hero]-1)
	check(p.score==0 and p.bonus_score==0,"nothing before the strike")
	advance(s,30)
	check(p.best==8 and p.best_depth==1 and p.score==1500 and p.bonus_score==0 and p.sent==0,"sweep is not a propagation")
	# One shell and one fresh target. A burst cannot hit the same shield twice.
	s=plain()
	p=s.pilots[0]
	s.make(0,D.FOE,Vector2(200,355))
	s.make(0,D.SHOT,Vector2(200,355))
	var shield=s.make(0,D.FOE,Vector2(295,355))
	shield.armor=true
	var outside=s.make(0,D.FOE,Vector2(433,355))
	advance(s,31)
	check(not shield.armor and not shield.dead and shield.hp==1 and not outside.dead,"armour stops the chain")
	check(p.kills==1 and p.bonus_score==0 and p.best_depth==1,"shield has no kill credit")

func reflection():
	var s=plain()
	var p=s.pilots[0]
	for i in 3:s.make(0,D.FOE,Vector2(128+92*i,325))
	s.make(0,D.SHOT,Vector2(128,325))
	var orb=s.make(0,D.ORB,Vector2(402,325))
	orb.scale_hp(3)
	var ex=s.make(0,D.EXTRA,Vector2(402,330))
	ex.age=.01
	ex.style=R.SWORD
	ex.scale_hp(3)
	advance(s,30)
	var returns=0
	for item in s.pieces:
		if item.kind==D.RETURN and item.side==1:returns+=1
	check(p.kills==3 and p.best_depth==3 and p.bonus_score==150,"orb has no monster bonus")
	check(p.returns==1 and orb.dead and returns==1,"powerful burst still returns a fireball")
	check(ex.hp==3,"pursuit cannot be broken")
	check(p.sent==2 and p.best_cascade==4,"three foes and a ball send a return plus one new orb")

func second_root():
	var s=plain()
	var p=s.pilots[0]
	for i in 4:s.make(0,D.FOE,Vector2(103+92*i,300))
	s.make(0,D.SHOT,Vector2(103,300))
	advance(s,35)
	var prior=p.bonus_score
	check(prior==300 and p.best_depth==4,"first burst group")
	s.make(0,D.FOE,Vector2(670,324))
	s.make(0,D.SHOT,Vector2(670,324))
	advance(s,1)
	var b=s.pieces[-1]
	check(p.chain==5 and p.bonus_score==prior and b.kind==D.BLAST and b.chain==1 and b.damage==3,"new shot does not inherit power")

func replay():
	var s=D.new(0,1,1,423)
	var tape=Tape.new(s)
	var points={}
	for i in 325:
		var a={"fire":i==198}
		var b={"fire":i<28 or i>169}
		tape.record(s,a,b,0.)
		s.advance([a,b])
		if s.tick in [4,122,199,213,223,235,238,289,325]:points[s.tick]=sample(s)
	var clone=D.new(0,1,1,423)
	for f in [238,122,213,199,289,4,325,223,235]:
		tape.seek(clone,f)
		check(sample(clone)==points[f],"manual and automatic replay seek "+str(f))

func cadence():
	var s=plain()
	var p=s.pilots[0]
	advance(s,160)
	s.advance([{"fire":true},WAIT])
	check(p.fire_timer>0 and s.pieces.size()==1,"no accumulated shots")
	s.advance([{"hold":true,"fire":true},WAIT])
	s.advance([{"fire":true},WAIT])
	check(s.pieces.size()==1 and not p.charging,"charge tap cannot bypass the cooldown")
	s=plain()
	s.waves=true
	s.next_wave=999.
	advance(s,1800)
	check(not s.death_sent,"thirty full seconds without firing")
	advance(s,1)
	check(s.death_sent,"both players chose to withhold fire")
	s=plain()
	s.waves=true
	s.next_wave=999.
	advance(s,1790)
	s.advance([{"fire":true},WAIT])
	advance(s,11)
	check(not s.death_sent,"a real shot resets the idle condition")

func sample(s):
	var a=[s.cascades.duplicate()]
	for p in s.pilots:
		a.append([p.kills,p.hp,p.score,p.best,p.chain,p.best_cascade,p.cascade,p.streak_depth,p.streak_bonus,p.best_depth,p.bonus_score,p.sent,p.fire_timer])
	for q in s.pieces:a.append([q.kind,q.pos,q.chain,q.cascade_root,q.damage,q.hp,q.hits.duplicate()])
	return a

func relay():
	var s=plain()
	var p=s.pilots[0]
	for i in 4:
		var at=Vector2(95+i*92,310)
		var o=s.make(0,D.ORB if i==1 else D.FOE,at)
		if i==1:o.scale_hp(3)
	s.make(0,D.SHOT,Vector2(95,310))
	advance(s,75)
	check(p.kills==3 and p.best_cascade==4 and p.returns==1 and p.sent==2,"orb bridges distant foes")
	check(s.cascades.is_empty(),"finished reactions released")
	s=plain()
	p=s.pilots[0]
	for x in [130,560]:
		for i in 3:s.make(0,D.FOE,Vector2(x+i*86,300))
		s.make(0,D.SHOT,Vector2(x,300))
	advance(s,55)
	check(p.kills==6 and p.best_cascade==3 and p.sent==0,"parallel three-hit chains never pool")
	for fever in [false,true]:
		s=plain()
		p=s.pilots[0]
		if fever:p.fever=10.
		for i in 16:s.make(0,D.FOE,Vector2(300,300))
		s._hit(s.pieces[0],1,p,0)
		advance(s,5)
		var hp=[]
		var radii=[]
		for q in s.pieces:
			if q.kind==D.ORB:
				hp.append(q.hp)
				radii.append(q.radius)
		check(p.best_cascade==16 and p.best_depth==2,"siblings share one root")
		if fever:check(hp.size()==15 and hp[0]==2 and hp[9]==4 and hp[-1]==5,"fever starts at second")
		else:
			check(hp==[2,3,3,3,4,4,5],"16-hit toughness tiers")
			check(radii==[27.,30.,30.,30.,33.,33.,36.],"16-hit size tiers")

func _initialize():
	relay()
	wave(R.SWORD,false)
	for hero in 6:wave(hero,true)
	line()
	separate()
	reflection()
	second_root()
	replay()
	cadence()
	print("Chain reactions ",checks," checks, ",errors," failures")
	quit(0 if errors==0 else 1)
