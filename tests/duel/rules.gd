extends SceneTree
## Deterministic combat rules, no graphics or physical input required.
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Bot=preload("res://rift/game/opponent.gd")
var count=0
var failures=[]
var cues=[]

func check(condition,where):
	count+=1
	if not condition:
		failures.append(where)
		printerr("FAILED ",where)

func blank(a=0,b=1):
	var s=D.new(a,b,1,148)
	s.waves=false
	s.cue.connect(heard)
	return s

func heard(name_,side,at,info):
	if name_ in [&"cast",&"release",&"tier",&"unfurl",&"strum",&"thunder",&"prepare",&"volley",&"counter",&"summon"]:
		cues.append([name_,side,at,info])

func many(sim,n,one={},two={}):
	for k in n:sim.advance([one,two])

func amount(s,kind,side=-1):
	var n=0
	for q in s.pieces:
		if q.kind==kind and not q.dead and (side==-1 or q.side==side):n+=1
	return n

func _initialize():
	controls()
	skills()
	reflect()
	waves()
	bosses()
	fiends()
	pursuit()
	drill()
	bot_routes()
	repeat()
	print("Checks: ",count,"  failures: ",failures.size())
	quit(0 if failures.is_empty() else 2)

func controls():
	var s=blank()
	var p=s.pilots[0]
	var t=p.pos
	many(s,5,{"move":Vector2.ONE})
	check(absf(t.distance_to(p.pos)-5.*R.SPEED[p.hero]/60.)<.001,"diagonal speed")
	check(amount(s,D.SHOT,0)>0,"automatic fire")
	many(s,155,{"move":Vector2(3,-1)})
	check(p.pos.x<=754 and p.pos.y>=143,"arena clamp")
	s=blank()
	p=s.pilots[0]
	many(s,32,{"hold":true})
	check(p.tier==0 and amount(s,D.SHOT,0)==0,"charge stops regular fire")
	many(s,1)
	check(p.casts==0 and amount(s,D.SHOT,0)>0,"interrupted charge resumes fire")
	many(s,540,{"hold":true})
	check(p.tier==1 and p.energy==0,"free first tier cap")
	s._hurt(p,1,D.FOE)
	check(p.hp==4 and p.stun>0.9 and not p.charging,"collision interrupts charge")
	many(s,10,{"shake":true})
	check(p.stun<.001,"shake to recover")
	s._hurt(p,3,D.ORB)
	check(p.hp==4,"post-hit invulnerability")
	many(s,152)
	s._hurt(p,3,D.ORB)
	check(p.hp==1,"orb deals 3 after immunity")
	s=blank()
	p=s.pilots[0]
	var threat=s.make(0,D.EXTRA,p.pos)
	threat.age=.45
	s.make(1,D.FOE,Vector2(95,250))
	many(s,1,{"bomb":true})
	check(p.bombs==1 and p.hp==5 and p.immune>2.9 and amount(s,D.EXTRA)==1,"invulnerable at input, live extra still present")
	many(s,D.CONTACT[p.hero]-1)
	check(not threat.dead and p.hp==5,"live extra held through windup")
	many(s,1)
	check(threat.dead and amount(s,D.EXTRA)==0,"bomb clears a live extra on contact")
	check(amount(s,D.FOE,1)==1,"bomb never clears the other lane")
	many(s,180-D.CONTACT[p.hero])
	check(p.immune<.021,"bomb expires")
	var coin=s.make(0,D.COIN,p.pos)
	coin.velocity=Vector2.ZERO
	many(s,1)
	check(p.bombs==2,"coin restores a bomb")
	s=blank()
	var guards=s.make(0,D.FOE,Vector2(150,360))
	guards.armor=true
	s._hit(guards,5,s.pilots[0],0)
	check(not guards.armor and not guards.dead,"armored first hit")
	s._hit(guards,1,s.pilots[0],0)
	check(guards.dead,"armor broken")

func skills():
	var kind=[D.SWORD,D.FAN,D.STAMP,D.FOX,D.RELIC,D.SOUND]
	var amounts=[3,1,5,4,1,0]
	for id in 6:
		for tier in range(1,4):
			cues.clear()
			var s=blank(id)
			var p=s.pilots[0]
			p.energy=30
			var need=ceili(R.CHARGE[id]*tier*60.-.00001)
			many(s,need,{"hold":true})
			check(p.tier==tier and p.casts==0,"tier %d hero %d"%[tier,id])
			many(s,1)
			check(p.casts==1 and amount(s,kind[id])==0,"windup %d/%d"%[id,tier])
			var fire_tick=ceili(R.RELEASE[id]*60.-.00001)
			many(s,fire_tick-1)
			check(amount(s,kind[id])==0,"no premature contact")
			many(s,1,{"fire":false})
			check(amount(s,kind[id])==amounts[id],"release quantities %d/%d"%[id,tier])
			check(p.energy==([30,10,0][tier-1]),"tier cost")
			var extra:int=[2,2,2,3,1,3][id]
			check(amount(s,D.ORB,1)==(4-extra if tier==2 else 0),"tier two fireballs")
			check(amount(s,D.EXTRA,1)==[0,extra,0 if id==R.FORGE else 2][tier-1],"hero pursuit count")
			check(amount(s,D.BOSS,1)==(1 if tier==3 else 0),"max tier summon")
			if tier!=1:continue
			many(s,50,{"fire":false})
			var pulses=0
			for cue in cues:
				if cue[0] in [&"thunder",&"unfurl",&"strum"]:pulses+=1
			if id==R.SEAL:check(pulses==5,"all five seals strike")
			if id==R.QIN:
				check(pulses==0 and p.qin_ringing.size()==2,"no automatic strum when planting")
				check(p.qin_uses==Vector2i.ZERO and amount(s,D.SOUND)==0,"silent without fire")
			if id==R.BRIDE:
				check(pulses==1,"one unfurl")
				for q in s.pieces:
					if q.kind==D.FAN:check(q.velocity==Vector2.ZERO and q.radius>111 and is_equal_approx(q.life-q.phase,R.PARASOL_SECONDS[q.variant]),"hold after full rise")
			if id==R.FORGE:
				var recall=false
				for q in s.pieces:
					if q.kind==D.RELIC:recall=q.variant==D.HAMMER and q.step==1 and q.velocity.y>0.
				check(recall,"hammer turns back towards the pilot")

func reflect():
	var s=blank()
	var p=s.pilots[0]
	for i in range(8):
		var foe=s.make(0,D.FOE,Vector2(95,125+60*i))
		foe.radius=20
	s._hit(s.pieces[0],1,p,0)
	many(s,60)
	check(p.chain==8 and p.best==8 and p.kills==8 and p.energy==16,"eight chained kills")
	check(p.sent==3 and amount(s,D.ORB,1)==3,"send at 4, 6, 8")
	many(s,96)
	check(p.chain==0,"streak expires")
	s=blank()
	p=s.pilots[0]
	var o=s.send(p,D.ORB,Vector2(95,370))
	check(o.side==1 and o.pos.x==-705 and o.owner==0 and o.transit>0,"across split continuity")
	many(s,ceili(D.FLIGHT_TIME[0]/D.STEP)-1)
	check(o.transit>0,"cannot hit fireball in transit")
	many(s,1)
	check(o.transit==0 and o.pos.is_equal_approx(o.target),"fireball lands")
	s._hit(o,3,s.pilots[1],0)
	check(o.dead and amount(s,D.RETURN,0)==1 and s.pilots[1].returns==1,"ordinary to return")
	var back=s.pieces[-1]
	var previous=o
	for n in range(1,4):
		check(back.kind==D.RETURN and back.rally==n and back.side==(n+1)%2,"green volley "+str(n))
		check(back.velocity.length()>previous.velocity.length() and back.flight<previous.flight and back.radius>previous.radius,"return accelerates and grows")
		many(s,ceili(back.flight/D.STEP))
		check(back.transit==0 and not back.dead,"intercept at the receiving edge")
		s._hit(back,3,s.pilots[back.side],0)
		previous=back
		back=s.pieces[-1]
	check(amount(s,D.EXTRA,1)==1 and p.ex_count==1,"return to extra")
	var ex=s.pieces[-1]
	var blast=s.make(1,D.BLAST,ex.target)
	blast.radius=500
	blast.damage=75
	ex.transit=0
	ex.pos=ex.target
	s._collide(blast)
	check(not ex.dead and ex.hp==3,"extra cannot be shot down")
	s=blank()
	for i in 3:
		s._hit(s.make(0,D.RETURN,Vector2(220,350)),3,s.pilots[0],0)
	check(amount(s,D.BOSS,1)==0 and s.pilots[0].returns==3,"three returns stay independent of summoning")

func waves():
	var s=blank()
	s.waves=true
	many(s,22)
	check(amount(s,D.FOE,0)==amount(s,D.FOE,1) and amount(s,D.FOE,0)>1,"paired first wave")
	s=blank()
	s.waves=true
	s.tick=2099
	s.next_wave=999
	many(s,1)
	check(amount(s,D.MOON)==2,"moon arrives at 35 s")
	s._hit(s.pieces[0],10,s.pilots[0],0)
	check(s.pilots[0].fever==0 and not s.pieces[0].dead,"moon ignores direct hits")
	s._hit(s.make(0,D.FOE,s.pieces[0].pos),1,s.pilots[0],0)
	many(s,2)
	check(s.pilots[0].fever>9.95 and s.pilots[0].energy==6,"blast ignites moon")
	for i in 3:s._hit(s.make(0,D.FOE,Vector2(320,307)),3,s.pilots[0],0)
	check(s.pilots[0].sent==1,"fever ignores separate direct kills")
	s=blank()
	s.tick=7199
	s.pilots[0].score=900
	s.pilots[0].hp=3
	many(s,1)
	check(s.outcome==1 and s.ended_by==&"time","overtime hp leads score")
	s=blank()
	s.tick=7199
	s.pilots[0].score=750
	many(s,1)
	check(s.outcome==0,"overtime score breaks tie")
	s=blank()
	s.tick=7199
	many(s,2)
	check(s.outcome==2 and s.tick==7200,"draw final and immutable")
	s=blank()
	s.practice=true
	s.tick=7199
	s.pilots[0].hp=1
	s.pilots[0].bombs=0
	s._hurt(s.pilots[0],99,D.FIEND)
	many(s,3)
	check(s.outcome==-1 and s.pilots[0].hp==5 and s.pilots[0].energy==30 and s.pilots[0].bombs==2,"practice resources and clock")

func bosses():
	for id in 6:
		var s=blank(id)
		var p=s.pilots[0]
		s.summon(p)
		var q=s.pieces[0]
		check(q.style==id and q.owner==0 and q.hp==0 and q.side==1,"summon owner and no durability")
		many(s,58,{"hold":true},{"hold":true})
		var copies=q.salvo.duplicate()
		var attack=D.THUNDERFALL if id==D.R.SEAL else D.BOLT
		if id==D.R.FORGE:
			check(copies.size()==1+amount(s,D.MIRROR) and q.step==0,"one route per array")
			many(s,38,{"hold":true},{"hold":true})
			check(q.step==1 and amount(s,D.BOLT)==0 and q.salvo==copies,"glass releases a continuous pulse")
		else:
			check(copies.size()==[5,7,4,6,0,1][id] and amount(s,attack)==0,"boss windup")
			many(s,24,{"hold":true},{"hold":true})
			check(amount(s,attack)==copies.size(),"one marker per boss shot")
		many(s,9,{"hold":true},{"hold":true})
		var i=0
		for shot in s.pieces:
			if shot.kind==attack:
				var v=copies[i]
				var actual=D.bolt_path(v[0],v[1],id,v[2],shot.age)
				check(shot.pos.distance_to(actual)<.1,"marker follows bolt")
				i+=1
		var previous=amount(s,attack)
		var age=q.age
		s.summon(s.pilots[1])
		check(amount(s,D.BOSS)==2 and amount(s,attack)==previous and q.age==age,"second summon preserves attack and timer")
		s=blank(id)
		s.summon(s.pilots[0])
		q=s.pieces[0]
		s._hit(q,maxi(1,q.max_hp),s.pilots[1],0)
		if id==D.R.FORGE:
			check(not q.dead and s.pilots[1].score==0 and amount(s,D.MIRROR)>=3,"no damage reward from a mirror")
		else:
			check(not q.dead and s.pilots[1].score==0 and s.pilots[1].energy==0,"no reward for hitting a manifestation")

func fiends():
	var s=blank()
	s.waves=true
	s.tick=5999
	s.next_wave=999.
	many(s,1)
	check(amount(s,D.FIEND)==2,"sudden death")
	s=blank()
	var shadow=s.make(0,D.FIEND,Vector2(300,495))
	var shot=s.make(0,D.SWORD,shadow.pos)
	shot.damage=10
	s._collide(shot)
	check(shadow.side==0,"no direct shot vs fiend")
	var blast=s.make(0,D.BLAST,shadow.pos)
	s._collide(blast)
	check(shadow.side==1 and shadow.transit>0,"explosion repels fiend")
	s=blank()
	var p=s.pilots[0]
	p.immune=2.
	s.make(0,D.FIEND,p.pos)
	many(s,1)
	check(s.outcome==1 and p.hp==0,"fiend ignores invulnerability")

func pursuit():
	var s=blank(R.SWORD,R.BRIDE)
	var p=s.pilots[0]
	var a=s.send(p,D.EXTRA,p.pos,-1)
	var b=s.send(p,D.EXTRA,p.pos,1)
	many(s,52,{"hold":true},{"hold":true})
	check(a.step==1 and b.step==1 and a.pos.x<b.pos.x,"crossing telegraph")
	check(a.target.x>b.target.x and a.velocity.x>0 and b.velocity.x<0,"crossing bearings")
	var first=a.pos
	many(s,18,{"hold":true},{"hold":true,"move":Vector2.RIGHT})
	check(a.pos.is_equal_approx(first),"hold through the warning")
	var target=a.target
	many(s,35,{"hold":true},{"hold":true,"move":Vector2.RIGHT})
	check(a.target==target and a.pos.is_equal_approx(D.extra_path(a,a.age-.40)),"sword sticks to marker")
	var challenger=s.pilots[1]
	challenger.pos=a.pos+a.velocity.normalized()*(a.radius+D.HURT_RADIUS+28.)
	check(D.contact(challenger,a),"edge of pursuer can hit")
	challenger.pos+=a.velocity.normalized()*12.
	check(not D.contact(challenger,a),"wake is safe")

func bot_routes():
	for side in 2:
		var s=blank()
		var p=s.pilots[side]
		p.pos=Vector2(400,680)
		var bot=Bot.new(37,2)
		var orb=s.make(side,D.BOLT,p.pos-Vector2(0,140))
		orb.velocity=Vector2(0,465)
		orb.radius=14
		var state=s.rng.state
		var cmd=bot.command(s,p)
		check(not cmd.bomb and cmd.move.length()<=1.0001,"use a legal dodge before bombing")
		check(s.rng.state==state,"planning does not consume match randomness")
		for frame in 35:
			var pair=[{"fire":false},{"fire":false}]
			pair[side]=cmd
			s.advance(pair)
			cmd=bot.command(s,p)
		check(p.hp==5 and p.bombs_cast==0,"sidestep a lone bolt without spending a bomb")
		s=blank()
		p=s.pilots[side]
		bot=Bot.new(37,2)
		for i in 12:
			var dir=Vector2.from_angle(i*TAU/12.)
			var q=s.make(side,D.BOLT,p.pos+dir*58.)
			q.velocity=-dir*560.
			q.radius=15
		cmd=bot.command(s,p)
		check(cmd.bomb,"spend the bomb when every escape is blocked")
		var pair=[{"fire":false},{"fire":false}]
		pair[side]=cmd
		s.advance(pair)
		check(p.guarded() and p.bombs_cast==1,"real bomb input grants protection")
		s=blank()
		p=s.pilots[side]
		p.energy=30
		s.summon(s.pilots[1-side])
		bot=Bot.new(37,2)
		var boss=s.pieces[0]
		boss.pos=Vector2(400,210)
		boss.age=1.
		check(not bot.command(s,p).hold,"do not waste a third tier on a nonexistent counter")

func drill():
	var s=blank()
	s.practice=true
	s.passive=true
	var p=s.pilots[0]
	var q=s.pilots[1]
	s._hurt(p,99,D.FIEND)
	s._hurt(q,3,D.ORB)
	check(p.stun==0 and q.hurt==0 and p.hp==5,"pause drill avoids interruptions")
	many(s,285,{"hold":true},{"hold":true})
	check(p.tier==3 and q.tier==0 and q.charge==0. and q.casts==0,"dummy ignores input")
	many(s,12)
	check(p.bosses==1 and p.energy==30 and p.bombs==2,"drill recharges")
	s.passive=false
	s._hurt(p,3,D.ORB)
	check(p.stun>0 and p.hurt>0,"training bot restores reactions")
	many(s,1)
	check(p.hp==5 and s.outcome<0,"drill does not end in defeat")

func repeat():
	var results=[]
	for round_id in 2:
		var s=D.new(2,5,1,7301)
		var a=Bot.new(3621)
		var b=Bot.new(7502)
		while s.outcome<0 and s.tick<7202:
			s.advance([a.command(s,s.pilots[0]),b.command(s,s.pilots[1])])
		var data=[s.outcome,s.tick,s.wave]
		for p in s.pilots:data.append_array([p.hp,p.kills,p.sent,p.returns,p.casts,p.score])
		results.append(data)
	check(results[0]==results[1] and results[0][0]>=0,"deterministic replay")
