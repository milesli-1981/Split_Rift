extends SceneTree
## The smith uses the standard trigger and damage resolver on either side.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Tape=preload("res://rift/game/tape.gd")
const Board=preload("res://rift/network/board.gd")
const Arts=preload("res://rift/game/arts.gd")
const REST={"fire":false}
const TAP={"fire":true}
var errors=0
var checks=0

func check(ok:bool,note:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<24:printerr("FAIL ",note)

func arena():
	var s=D.new(R.FORGE,R.FORGE,1,319)
	s.waves=false
	s.practice=true
	for p in s.pilots:p.energy=30
	return s

func pieces(s,k,side):
	return s.pieces.filter(func(q):return q.side==side and q.kind==k and not q.dead)

func advance(s,side,n=1,cmd=REST):
	var pair=[REST,REST]
	pair[side]=cmd
	for j in n:s.advance(pair)

func still(s,side,where,hp=20,kind=D.FOE):
	var q=s.make(side,kind,where)
	q.scale_hp(hp)
	q.radius=18.
	q.velocity=Vector2.ZERO
	return q

func cadence(side):
	var s=arena()
	var p=s.pilots[side]
	for i in 2:
		advance(s,side,1,TAP)
		var shots=pieces(s,D.SHOT,side)
		check(shots.size()==i+1 and shots[-1].variant==i,"one tap, one chisel")
		advance(s,side,11)
		check(is_equal_approx(shots[-1].pos.x,p.pos.x),"both converge on the real column")
	check(p.forge_beat==2,"next is heavy")
	advance(s,side,3,{"hold":true})
	advance(s,side,21,{"fire":false,"move":Vector2.RIGHT})
	check(p.forge_beat==2 and p.casts==0,"cancelled hold and sidestep save the hammer")
	advance(s,side,84,{"hold":true})
	advance(s,side,19)
	check(p.casts==1 and p.forge_beat==2 and pieces(s,D.SHOT,side).is_empty(),"full cast saves hammer")
	advance(s,side,1,TAP)
	var hammer=pieces(s,D.SHOT,side)[0]
	check(hammer.variant==2 and hammer.radius>18. and p.forge_beat==0,"third tap spends hammer once")
	advance(s,side,3,TAP)
	check(p.forge_beat==0,"held trigger respects cooldown")
	var chain=[]
	s.cue.connect(func(k,l,_x,data):
		if k==&"shoot" and l==side:chain.append(data.beat))
	advance(s,side,60,TAP)
	check(chain.size()>=5,"automatic fire keeps cycling")
	for i in chain.size():check(chain[i]==i%3,"same order on automatic fire")
	var rival=D.new(R.SEAL,R.SWORD,1,122)
	rival.waves=false
	advance(rival,side,42,TAP)
	for shot in pieces(rival,D.SHOT,side):
		check(not shot.tempered and shot.variant==0,"ordinary projectiles untouched")

func splash(side):
	var s=arena()
	var p=s.pilots[side]
	var pt=Vector2(400,466)
	var primary=still(s,side,pt)
	var neighbour=still(s,side,pt+Vector2(51,0))
	var far=still(s,side,pt+Vector2(137,0))
	var bolt=still(s,side,pt,1,D.BOLT)
	var ex=still(s,side,pt,1,D.EXTRA)
	var outside=still(s,1-side,pt)
	var late=still(s,side,pt)
	late.age=-1.
	var plated=still(s,side,pt)
	plated.armor=true
	var hammer=still(s,side,pt,1,D.SHOT)
	hammer.style=R.FORGE
	hammer.variant=2
	s._collide(hammer)
	check(hammer.dead and primary.hp==18 and neighbour.hp==19,"direct 2 and splash 1 without stacking")
	check(far.hp==20 and not bolt.dead and not ex.dead and outside.hp==20 and late.hp==20,"ordinary hit exclusions")
	check(not plated.armor and plated.hp==20,"armour absorbs single hit")
	var ball=still(s,side,pt,2,D.ORB)
	var prize=still(s,side,pt+Vector2(61,0),1,D.RETURN)
	var transfer=still(s,side,pt,1,D.RETURN)
	for q in [prize,ball,transfer]:q.owner=1-side
	transfer.transit=.13
	prize.rally=3
	var heavy=still(s,side,pt,1,D.SHOT)
	heavy.style=R.FORGE
	heavy.tempered=true
	heavy.variant=2
	s._collide(heavy)
	check(p.returns==1 and p.conversions==1 and ball.dead and prize.dead,"two cores resolve independently")
	check(not transfer.dead and transfer.hp==1,"cannot steal a core during transit")
	var ring=pieces(s,D.EXTRA,1-side)
	check(ring.size()==1 and ring[0].owner==side and ring[0].style==R.FORGE and ring[0].reflected_extra,"final hitter owns ring")
	check(pieces(s,D.RETURN,1-side).size()==1,"lower rally still returns")

func recall(side):
	var s=arena()
	var p=s.pilots[side]
	var center=still(s,side,Vector2(400.,315.))
	s.cast(p,1)
	var q=pieces(s,D.RELIC,side)[0]
	var turns=0
	for i in 99:
		advance(s,side)
		if q.step==1:turns+=1
	check(center.hp==14 and q.dead and turns>0,"out and back once per body")
	var first=still(s,side,Vector2(400.,231.))
	var second=still(s,side,Vector2(529.,463.))
	s.cast(p,1)
	var returning=pieces(s,D.RELIC,side)[0]
	advance(s,side,33,{"move":Vector2.RIGHT,"fire":false})
	advance(s,side,78)
	check(first.hp<=17 and second.hp==17 and returning.pos.x>596.,"movement retargets only return")
	for at in [Vector2(46.,143.),Vector2(754.,143.),Vector2(754.,825.)]:
		p.pos=at
		s.cast(p,1)
		var edge=pieces(s,D.RELIC,side)[0]
		advance(s,side,117)
		check(edge.dead and edge.pos.is_finite() and edge.target.y>=D.SKY,"return at lane limit")

func flower(side):
	var s=arena()
	var p=s.pilots[side]
	var spot=D.forge_point(p.pos,D.ANVIL)
	var q=still(s,side,spot,45)
	var spokes=still(s,side,spot+Vector2(0.,-26.),55)
	spokes.radius=72.
	s.cast(p,2)
	var impact=ceili(D.ANVIL_TIME/D.STEP-.00001)
	advance(s,side,impact-1)
	check(q.hp==45 and pieces(s,D.CINDER,side).is_empty(),"no damage in windup")
	advance(s,side)
	var fan=pieces(s,D.CINDER,side)
	check(q.hp==41 and spokes.hp==51 and fan.size()==9,"anvil and nine petals on one tick")
	for i in fan.size():
		check(is_equal_approx(fan[i].velocity.x,-fan[fan.size()-1-i].velocity.x),"symmetric iron flower")
	advance(s,side,9)
	check(q.hp==35 and spokes.hp==45,"anvil 4 then three petals for 3, 2 and 1 per target")
	check(q.flower_hits.size()==1 and q.flower_hits.values()[0]==3,"point-blank limit, even with nine overlaps")
	s=arena()
	var center=still(s,side,spot-Vector2(0,210),50)
	var shoulder=still(s,side,spot+Vector2(16,0)+Vector2.UP.rotated(D.flower_angle(4))*220.,50)
	s.cast(s.pilots[side],2)
	advance(s,side,42)
	check(center.hp==44 and shoulder.hp==47,"three centred sparks, one on a flank")
	s.cast(s.pilots[side],2)
	advance(s,side,42)
	check(center.hp==38 and center.flower_hits.size()==2,"new anvil owns a fresh budget")

func brazier(side):
	var s=arena()
	var p=s.pilots[side]
	p.forge_beat=2
	var focus={"hold":true,"fire":false}
	var events=[]
	var listen=func(kind,lane,_pos,_info):
		if lane==side and kind==&"stoke":events.append(s.tick)
	s.cue.connect(listen)
	advance(s,side,10,focus)
	advance(s,side,1)
	check(pieces(s,D.RELIC,side).is_empty() and events.is_empty(),"short tap never lights a furnace")
	var first=s.tick
	var enemy=still(s,side,Vector2(400,355),24)
	var offered=still(s,side,Vector2(400,439),3,D.RETURN)
	offered.rally=2
	offered.owner=1-side
	var bolt=still(s,side,Vector2(400,505),3,D.BOLT)
	advance(s,side,23,focus)
	var pot=pieces(s,D.RELIC,side)[0]
	check(pot.variant==D.BRAZIER and events.is_empty(),"windup gives the fire a visible source")
	advance(s,side,1,focus)
	check(events==[first+24] and pieces(s,D.CINDER,side).size()==1,"first spark on tick 24")
	advance(s,side,58,focus)
	check(enemy.hp==22 and offered.hp==3 and bolt.hp==3 and p.returns==0,"stoking ignores returns and boss bullets")
	advance(s,side,3,{"hold":true,"move":Vector2.RIGHT})
	check(pot.pos==D.forge_point(p.pos,D.BRAZIER) and events.size()==3,"brazier follows the hand")
	advance(s,side,167,focus)
	check(events.size()==8 and p.tier==3 and p.forge_beat==2,"full charge does not spend normal hammer")
	check(p.returns==0 and not offered.dead and offered.hp==3,"automatic sparks preserve the offered return throughout the hold")
	for i in range(1,events.size()):check(events[i]-events[i-1]==D.BRAZIER_PERIOD,"fixed stoke cadence")
	advance(s,side)
	check(pot.dead and pieces(s,D.RELIC,side).is_empty(),"release stops the assist immediately")
	advance(s,side,50)
	check(events.size()==8 and p.forge_beat==2,"no delayed auto-shot or change of firing beat")
	check(p.returns==1 and offered.dead,"the player's deliberate release can still reflect the same fireball")
	s.cue.disconnect(listen)
	var hurt=arena()
	hurt.practice=false
	advance(hurt,side,20,focus)
	hurt._hurt(hurt.pilots[side],1,D.FOE)
	advance(hurt,side,12,focus)
	check(pieces(hurt,D.RELIC,side).is_empty() and pieces(hurt,D.CINDER,side).is_empty(),"interrupted charge cannot fire")

func opening(side):
	var s=arena()
	var p=s.pilots[side]
	var mouth=D.forge_point(p.pos,D.KILN)
	var hit=D.forge_point(mouth,D.SUNDER)
	var target=still(s,side,hit+Vector2(109,0),20)
	var far=still(s,side,hit+Vector2(152,0),20)
	var across=still(s,1-side,target.pos,20)
	var impacts=[]
	var listen=func(kind,lane,where,info):
		if kind==&"strike" and lane==side and info.rank==D.SUNDER:impacts.append([where,s.tick])
	s.cue.connect(listen)
	s.cast(p,3)
	advance(s,side,6)
	var mallet=pieces(s,D.RELIC,side)[1]
	check(mallet.variant==D.SUNDER and mallet.pos==mouth and mallet.target==hit,"hammer leaves on ignition")
	advance(s,side,11)
	check(impacts.is_empty() and target.hp==20 and mallet.pos!=hit,"no damage during swing")
	advance(s,side)
	check(impacts==[[hit,18]] and mallet.pos==hit and target.hp==15,"physical contact, cue and damage agree")
	advance(s,side,38)
	check(target.hp==15 and far.hp==20 and across.hp==20 and mallet.dead and impacts.size()==1,"one local pulse only")
	check(pieces(s,D.RELIC,side).size()==1 and p.forge_beat==0,"opening does not replace the kiln")
	s.cue.disconnect(listen)
	for corner in [Vector2(46,143),Vector2(754,143),Vector2(754,825)]:
		var edge=D.forge_point(D.forge_point(corner,D.KILN),D.SUNDER)
		check(edge.x==corner.x and edge.y>=D.SKY and edge.y<corner.y,"clamped hammer preview")

func kiln(side):
	var s=arena()
	var p=s.pilots[side]
	s.cast(p,3)
	var furnace=pieces(s,D.RELIC,side)[0]
	var x=furnace.pos.x
	var y=furnace.pos.y
	advance(s,side,12)
	var shots=[]
	for pt in [Vector2(x,y+5.),Vector2(x+D.KILN_MOUTH,y+5.),Vector2(x-D.KILN_MOUTH-1.,y+5.),Vector2(x,y-1.),Vector2(x,y+5.)]:
		var shot=still(s,side if shots.size()<4 else 1-side,pt,1,D.SHOT)
		shot.style=R.FORGE
		shot.velocity=Vector2.UP*800.
		shot.variant=2
		shots.append(shot)
	advance(s,side)
	for i in shots.size():check(shots[i].tempered==(i<2),"only shots crossing the mouth "+str(i))
	var radius=shots[0].radius
	advance(s,side,3)
	check(shots[0].radius==radius,"quench once")
	advance(s,side,1,TAP)
	var chisel=pieces(s,D.SHOT,side)[-1]
	advance(s,side,12)
	check(chisel.tempered and chisel.variant==0,"true live chisel is quenched")
	if side==1:
		var frame=Board.snapshot(s,true)
		var found=false
		for item in frame.pieces:
			if item[0]==chisel.uid:found=item[6].slice(1)==[4,0,1]
		check(found and frame.me.forge[0]==1,"phone shows live quench and firing beat")
	var a=still(s,side,chisel.pos,8)
	var b=still(s,side,chisel.pos,8)
	var c=still(s,side,chisel.pos,8)
	s._collide(chisel)
	check(a.hp==6 and b.hp==6 and c.hp==8 and chisel.dead,"gold chisel pierces once")
	advance(s,side,ceil(D.KILN_SPAN/D.STEP))
	check(furnace.dead and pieces(s,D.RELIC,side).is_empty(),"furnace expires")
	advance(s,side,1,TAP)
	var cold=pieces(s,D.SHOT,side)[-1]
	advance(s,side,13)
	check(not cold.tempered,"no lingering bonus")
	s.cast(p,3)
	s.cast(p,3)
	check(pieces(s,D.RELIC,side).size()==1,"recasting never stacks")

func boss(side):
	var s=arena()
	s.summon(s.pilots[side])
	var hub=pieces(s,D.BOSS,1-side)[0]
	var count=1+pieces(s,D.MIRROR,1-side).size()
	check(count>=4 and count<=6,"four to six relics including the eye")
	var first=-1
	for beat in 2:
		var deadline=s.tick+203
		while (hub.salvo.is_empty() or hub.mirror_at<hub.age) and s.tick<deadline:advance(s,side)
		var warning=hub.salvo.duplicate(true)
		check(warning.size()==count,"one locked reflection per mirror")
		if warning.is_empty():break
		check(first!=warning[0][3],"new first bounce on each passage")
		first=warning[0][3]
		for j in range(1,count):
			check(warning[j-1][1]==warning[j][0],"consecutive rays join at a real mirror")
		while hub.step==beat and s.tick<deadline:advance(s,1-side,1,{"fire":false,"move":Vector2.RIGHT})
		check(hub.step==beat+1 and hub.salvo==warning,"dodging cannot bend a locked path")
		check(pieces(s,D.BOLT,1-side).is_empty(),"volley leaves no old sparks")

func bomb(side):
	var s=arena()
	s.practice=false
	var p=s.pilots[side]
	var q=still(s,side,Vector2(309,371),7)
	var trigger=D.CONTACT[R.FORGE]
	advance(s,side,1,{"fire":false,"bomb":true})
	check(p.guarded() and p.bombs==1,"immediate guard")
	advance(s,side,trigger-1)
	check(q.hp==7 and not q.dead,"no early cleanup")
	advance(s,side)
	check(q.dead and p.cleared==1,"clear on hammer contact")
	advance(s,side,179-trigger)
	check(p.guarded(),"guard still active at 179")
	advance(s,side)
	check(not p.guarded(),"guard ends at 180")

func digest(s):
	var state=[s.tick,s.rng.state]
	for p in s.pilots:state.append([p.forge_beat,p.casts,p.returns,p.kills,p.pos,p.hp,p.energy])
	for q in s.pieces:state.append([q.uid,q.kind,q.pos,q.age,q.variant,q.step,q.hits.duplicate(),q.tempered,q.casting_id,q.hp,q.mirror_at,q.mirror_normal,q.salvo.duplicate(true),q.next_hit,q.flash,q.flower_hits.duplicate() if q.flower_hits!=null else null])
	return state

func replay():
	for lv in [1,2,3]:
		var s=arena()
		var study=Arts.new(s,lv)
		var t=Tape.new(s)
		var snapshots={}
		for j in study.release+210:
			var own={"fire":true,"move":Vector2.ZERO,"hold":false,"bomb":false}
			study.drive(s,own,true)
			var other=study.reply(s)
			t.record(s,own,other,s.time)
			s.advance([own,other])
			if s.tick in [31,93,study.release+21,study.release+28,study.release+33,study.release+62,study.release+132,study.release+193]:
				snapshots[s.tick]=digest(s)
		var result=arena()
		for at in [study.release+193,31,study.release+62,93,study.release+21,study.release+28,study.release+33,study.release+132]:
			t.seek(result,at)
			check(digest(result)==snapshots[at],"seek restores tools and hit registries "+str(lv)+" frame "+str(at))

func _initialize():
	for side in 2:
		cadence(side)
		splash(side)
		recall(side)
		brazier(side)
		flower(side)
		opening(side)
		kiln(side)
		boss(side)
		bomb(side)
	replay()
	print("Forge ",checks-errors,"/",checks)
	quit(int(errors>0))
