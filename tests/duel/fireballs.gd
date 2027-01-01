extends SceneTree
## Real collisions, steering, speed tiers and deterministic replay.
const D=preload("res://rift/game/duel.gd")
const Tape=preload("res://rift/game/tape.gd")
const REST={"fire":false}
const Bot=preload("res://rift/game/opponent.gd")
var checks=0
var errors=0
var observed=[]
var hurt=[]
var peak=0

func _initialize():
	for side in 2:
		for hero in 6:
			rally(hero,side)
		for x in [46.,112.,244.,400.,687.,754.]:
			formation(side,x)
		commitment(side)
		blast(side)
		last_hit(side)
		choices(side)
		dodge(side)
	replay()
	print("Fireballs ",checks," checks, ",errors," failures")
	quit(0 if errors==0 else 1)

func check(ok,label):
	checks+=1
	if not ok:
		if errors<12:printerr("FAIL ",label)
		errors+=1

func clean(side=0):
	var s=D.new(side,1-side,1,423)
	s.waves=false
	return s

func note(k,side,_at,info):
	if k==&"reflect":observed.append([side,info.rally,info.pursuit])
	if k==&"hurt":hurt.append([side,info.amount])

func rally(hero,side):
	var s=clean(side)
	s.pilots[side].hero=hero
	s.pilots[1-side].hero=(hero+1)%6
	s.cue.connect(note)
	observed.clear()
	hurt.clear()
	var q=s.send(s.pilots[side],D.ORB,Vector2(384,364))
	var other=1-side
	var prior_time=INF
	var prior_flight=INF
	var prior_speed=.0
	var prior_radius=.0
	for level in 4:
		check(q.side==other and q.owner==1-other and q.rally==level,"rally owner and rank")
		check(q.kind==(D.ORB if level==0 else D.RETURN),"return kind")
		check(q.offers_finish()==(level==2) and q.can_convert()==(level==3),"gold offers and jade claims")
		check(q.radius>prior_radius and q.flight<prior_flight,"growing radius, shorter transfer")
		check(q.hp==3 and q.max_hp==3,"preserve interception cost")
		var fly=ceili(q.flight/D.STEP)
		for i in fly:
			if i>0:check(q.transit>0. and q.pos.y>=D.ENTRY_Y-.001,"stay below header in transit")
			s.advance([REST,REST])
		check(q.transit<=.0 and q.pos.is_equal_approx(q.target),"locked entry")
		var first=q.velocity.y
		var eta=q.time_to_y(590.)
		check(eta<prior_time,"faster to same plane")
		var times=0
		while q.pos.y<590. and times<99:
			var previous=q.velocity.y
			s.advance([REST,REST])
			times+=1
			check(q.velocity.y>previous and q.ember_at(q.age).is_equal_approx(q.pos),"analytic descent")
			check(q.ember_at_y(q.pos.y).is_equal_approx(q.pos),"warning matches live path")
		check(absf(eta-q.age)<=D.STEP+.0001 and q.velocity.y>first and q.velocity.y>prior_speed,"speed at intercept")
		prior_time=eta
		prior_flight=q.flight
		prior_speed=q.velocity.y
		prior_radius=q.radius
		var p=s.pilots[other]
		var pt=p.pos
		p.pos=q.pos+Vector2.RIGHT*(q.radius+D.HURT_RADIUS+.01)
		check(not D.contact(p,q),"outside hot front")
		p.pos.x-=.02
		check(D.contact(p,q),"inside hot front")
		p.pos=q.pos-Vector2.DOWN*(q.radius*3.)
		check(not D.contact(p,q),"flame trail is safe")
		p.pos=pt
		# Three ordinary hits. Only the finishing hit may send anything.
		var where=q.pos
		for j in 3:
			check(q.shots_left(0)==[2,1,1][j],"sword rim matches damage")
			for style in range(1,6):
				check(q.shots_left(style)==3-j,"single damage rim")
			var shot=s.make(other,D.SHOT,where)
			shot.style=1
			s._collide(shot)
			check(shot.dead and q.hp==2-j and q.dead==(j==2),"ordinary hit "+str(j))
			check(observed.size()==level+int(j==2),"one rally event per return")
		check(observed.back()==[other,mini(level+1,3),level==3],"rally event and final pursuit")
		var next=s.pieces[-1]
		check(next.side==1-other and next.owner==other and next.rally==mini(level+1,3),"same volley advanced once")
		check((next.pos+Vector2(next.side*800.,0.)).is_equal_approx(where+Vector2(other*800.,0.)),"no jump on deflection")
		q=next
		other=1-other
	check(q.kind==D.EXTRA and q.reflected_extra and q.style==hero and q.owner==side and q.side==1-side,"final defender signature")
	check(s.pilots[side].ex_count==1 and s.pilots[1-side].ex_count==0,"one pursuit only")
	check(s.pilots[side].returns==1 and s.pilots[1-side].returns==2 and hurt.is_empty(),"exactly three bounces")
	check(s.pilots[side].conversions==1 and s.pilots[1-side].conversions==0,"final break distinct from return")

func last_hit(side):
	var s=clean()
	var p=s.pilots[side]
	var rival=s.pilots[1-side]
	var incoming=s.make(side,D.RETURN,Vector2(390,485))
	incoming.owner=rival.side
	incoming.style=rival.hero
	incoming.rally=3
	incoming.scale_hp(3)
	incoming.transit=.09
	s._hit(incoming,9,p,0)
	incoming.transit=.0
	s._hit(incoming,9,rival,0)
	check(incoming.hp==3 and s.pieces.size()==1,"cannot claim in transit or from opposite lane")
	s._hit(incoming,2,p,0)
	check(incoming.hp==1 and not incoming.dead and p.conversions==0 and p.ex_count==0,"a partial hit never converts")
	var burst=s.make(side,D.BLAST,incoming.pos)
	burst.damage=1
	burst.radius=45.
	s._collide(burst)
	var out=s.pieces[-1]
	s._hit(incoming,3,p,0)
	s._collide(burst)
	check(out.kind==D.EXTRA and out.owner==side and out.style==p.hero and out.side==rival.side,"finishing blast inherits breaker, not incoming owner")
	check(p.score==250 and p.conversions==1 and p.returns==0 and p.ex_count==1 and rival.score==0 and rival.ex_count==0,"pay once for a simultaneous finish")
	check(s.pieces.size()==(4 if p.hero==D.R.BRIDE else 3) and not out.can_convert(),"no fourth return or recursive conversion")

func choices(side):
	# Use the normal attack input. No forced collision at the decision point.
	for level in [0,1,2]:
		for rank in [2,3]:
			var game=clean()
			var bot=Bot.new(158,level)
			var p=game.pilots[side]
			p.hero=0
			var prior=D.Piece.new(-1,1-side,D.RETURN,Vector2(400.,476.))
			prior.rally=rank-1
			var ball=game.send(game.pilots[1-side],D.RETURN,prior.pos,0,prior)
			var withheld=false
			for i in 132:
				var orders=[REST,REST]
				var c=bot.command(game,p)
				if not c.get("fire",true):withheld=true
				orders[side]=c
				game.advance(orders)
			check(ball.dead and p.hp==5,"training encounter resolves")
			if rank==2 and level>0:
				check(withheld and p.returns==0 and p.conversions==0,"recognize opportunity to step aside")
				check(bot.fire,"resume after the lane clears")
			else:check(not withheld,"no unwarranted ceasefire")
			if rank==3 and level>0:check(p.conversions==1 and p.returns==0,"claim instead of feeding")
			ball.rally=2
			ball.transit=1.
			p.chain=3
			p.streak=.4
			check(not bot._can_pass(p,ball),"keep a live combo going")
			p.chain=0
			ball.fall_to.x=48.
			check(not bot._can_pass(p,ball),"avoid passing into a corner")

func formation(side,where):
	var s=clean()
	s.pilots[1-side].pos.x=where
	var points=[]
	var entries=[]
	var prior=.0
	for i in 3:
		var q=s.send(s.pilots[side],D.ORB,Vector2(400+19*i,290))
		points.append(q.fall_to.x)
		entries.append(q.target.x)
		check(q.flight>prior,"simultaneous launches stagger")
		prior=q.flight
		check(absf(q.target.x-q.fall_to.x)>56.,"lateral approach")
		for y in range(115,840,29):
			var at=q.ember_at_y(y)
			check(at.x>=q.radius and at.x<=D.WIDTH-q.radius,"playable route")
	check(absf(points[0]-where)<=17.,"first shot reaches stationary pilot even at wall")
	points.sort()
	check(points[1]-points[0]>=95. and points[2]-points[1]>=95.,"three distributed lanes with gaps")
	for rank in [1,2,3]:
		var block=clean()
		block.pilots[1-side].pos.x=where
		var pack=[]
		for j in 3:
			var o=block.make(1-side,D.ORB,Vector2(180,300))
			o.rally=rank-1
			o.radius=37.+5.*(rank-1)
			var q=block.send(block.pilots[side],D.RETURN,Vector2(310.,200),0,o)
			pack.append(q.fall_to.x)
		pack.sort()
		check(pack[1]-pack[0]>=116. and pack[2]-pack[1]>=116.,"separate simultaneous returns")

func commitment(side):
	var a=clean()
	var b=clean()
	var q=a.send(a.pilots[side],D.ORB,Vector2(180,233))
	var r=b.send(b.pilots[side],D.ORB,Vector2(180,233))
	var moving=[REST,REST]
	moving[1-side]={"move":Vector2.RIGHT,"fire":false}
	for i in 110:
		a.advance([REST,REST])
		b.advance(moving)
		check(q.pos.is_equal_approx(r.pos) and q.fall_to==r.fall_to,"no late homing")
	check(r.velocity.x==0. and r.pos.x==r.fall_to.x,"straight final approach")

func blast(side):
	var s=clean()
	var p=s.pilots[side]
	for rank in 4:
		var pt=Vector2(364,295)
		var incoming=s.make(side,D.ORB if rank==0 else D.RETURN,pt)
		incoming.rally=rank
		incoming.owner=1-side
		incoming.scale_hp(3)
		var pop=s.make(side,D.BLAST,pt)
		pop.damage=7
		pop.radius=54.
		s._collide(pop)
		s._collide(pop)
		var out=s.pieces[-1]
		check(incoming.dead and out.rally==mini(rank+1,3) and out.owner==side and out.style==p.hero and out.transit>0 and out.side==1-side,"blast keeps return identity")
		check(out.kind==(D.EXTRA if rank==3 else D.RETURN),"only last blast releases pursuit")
		check(p.returns==mini(rank+1,3) and p.conversions==int(rank==3),"no duplicate hits")
		s.pieces.clear()

func dodge(side):
	for rank in 4:
		for move in [false,true]:
			var s=clean()
			var p=s.pilots[side]
			var q=s.send(s.pilots[1-side],D.ORB if rank==0 else D.RETURN,Vector2(401,324))
			q.rally=rank
			q.radius=D.BASE_RADIUS+rank*D.RADIUS_GAIN
			q.flight=D.FLIGHT_TIME[rank]
			q.transit=q.flight
			for i in 160:
				var orders=[REST,REST]
				if move and q.transit<=0. and q.pos.y>275. and p.pos.x<498.:
					orders[side]={"fire":false,"move":Vector2.RIGHT}
				s.advance(orders)
			check(p.hp==(5 if move else 2) and p.returns==0 and p.conversions==0 and p.ex_count==0,"3 damage, deliberate sidestep "+str(rank))

func sample(s):
	var all=[]
	for p in s.pilots:all.append([p.pos,p.score,p.hp,p.returns,p.conversions,p.ex_count,p.reply_slot,p.volley_tick,p.next_ember])
	for q in s.pieces:
		all.append([q.uid,q.kind,q.side,q.owner,q.style,q.reflected_extra,q.pos,q.velocity,q.rally,q.fall_to,q.radius,q.transit,q.hp])
	return all

func replay():
	var s=clean()
	var tape=Tape.new(s)
	var checkpoints={}
	s.send(s.pilots[0],D.ORB,Vector2(392,304))
	for i in 460:
		tape.record(s,{},{},s.time)
		s.advance([{},{}])
		peak=maxi(peak,s.pilots[0].ex_count)
		if i in [4,55,122,188,275,312,377,403,450]:checkpoints[s.tick]=sample(s)
	var mirror=clean()
	for frame in [313,189,451,56,276,123,378,5,404]:
		tape.seek(mirror,frame)
		check(sample(mirror)==checkpoints[frame],"seek through entire rally "+str(frame))
	check(peak==1,"auto shooting can return all four stages without intervention")
