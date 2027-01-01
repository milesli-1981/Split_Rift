extends SceneTree
## Gameplay regressions. Both lanes go through advance and the normal costs.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Tape=preload("res://rift/game/tape.gd")
const Arts=preload("res://rift/game/arts.gd")
const Board=preload("res://rift/network/board.gd")
const REST={"fire":false}
var errors=0
var checks=0

func check(ok,tag):
	checks+=1
	if not ok:
		errors+=1
		if errors<=16:printerr("FAIL ",tag)

func arena(hero):
	var s=D.new(hero,hero,1,6628)
	s.waves=false
	for p in s.pilots:
		p.energy=30
		p.pos=Vector2(400.,640.)
	return s

func drive(s,side,hold=false,dir=Vector2.ZERO):
	var cmd=[REST,REST]
	cmd[side]={"fire":false,"hold":hold,"move":dir}
	s.advance(cmd)

func pieces(s,kind,lane=-1):
	var result=[]
	for q in s.pieces:
		if not q.dead and q.kind==kind and (lane<0 or q.side==lane):result.append(q)
	return result

func placed(side):
	for gap in [32.,95.,154.]:
		var s=arena(R.SWORD)
		for j in 79:drive(s,side,true)
		drive(s,side,false,Vector2.UP if gap==32. else (Vector2.DOWN if gap==154. else Vector2.ZERO))
		for j in 9:drive(s,side)
		var swords=pieces(s,D.SWORD)
		check(swords.size()==3 and swords[1].pos.x==400.-gap and swords[2].pos.x==400.+gap,"release stance "+str(gap))
	for hero in [R.SEAL,R.FORGE]:
		for dir in [-1.,0.,1.]:
			var s=arena(hero)
			var p=s.pilots[side]
			for j in 91:drive(s,side,true,Vector2(dir,-.16) if j>=51 else Vector2.ZERO)
			var pts=D.cast_points(p)
			if side:
				var view=Board.snapshot(s,true).me
				check(view.has("plan") and view.plan.size()==pts.size(),"LAN placed points")
			drive(s,side,false,Vector2.LEFT)
			for j in 11:drive(s,side,false,Vector2.LEFT)
			var shots=pieces(s,D.STAMP if hero==R.SEAL else D.RELIC)
			check(shots.size()==pts.size(),"anchor count")
			for j in shots.size():
				check((shots[j].target if hero==R.FORGE else shots[j].pos)==pts[j],"gesture survives release animation")
			if hero==R.SEAL:
				check((pts[4].x-pts[0].x)*dir>234. if dir else pts[4].y-pts[0].y< -320.,"ink direction")
			else:
				check(shots[0].variant==D.HAMMER and shots[0].pos.x==pts[0].x,"holds release column")
				for j in 40:drive(s,side,false,Vector2.RIGHT)
				check(shots[0].step==1 and shots[0].velocity.y>0.,"returns toward moving hand")

func silk(side):
	for rally in [0,3]:
		var s=arena(R.BRIDE)
		var p=s.pilots[side]
		for i in 73:drive(s,side,true)
		drive(s,side)
		drive(s,side)
		var fan=pieces(s,D.FAN)[0]
		for i in 35:drive(s,side)
		check(not fan.tethered(),"line needs lateral reach")
		for i in 24:drive(s,side,false,Vector2.RIGHT)
		check(not fan.tethered(),"short sidestep does not claim the return")
		for i in 15:drive(s,side,false,Vector2.RIGHT)
		check(fan.tethered(),"line live")
		if side:check(Board.snapshot(s,true).me.has("silk"),"LAN line")
		var point=fan.pos.lerp(fan.thread_tip,.7)
		for j in 2:
			var q=s.make(side,D.RETURN if rally else D.ORB,point)
			q.rally=rally
			q.scale_hp(7)
			q.owner=1-side
		drive(s,side)
		check(not fan.tethered() and not fan.dead and fan.thread_spent,"line expended independently of umbrella")
		check(p.returns+p.conversions==1 and p.conversions==int(rally==3),"exactly one parry at rally "+str(rally))
		var sent=pieces(s,D.EXTRA if rally else D.RETURN,1-side)
		check(sent.size()==(2 if rally else 1),"parry direction")
		for out in sent:check(out.style==R.BRIDE and out.owner==side and (not rally or out.twin_flower()),"last hit belongs to bride")
		drive(s,side)
		check(p.returns+p.conversions==1,"second overlapping ball untouched")

func pack(side):
	for early in [false,true]:
		var s=arena(R.BEAST)
		var p=s.pilots[side]
		for x in [118.,297.,400.,682.]:
			var prey=s.make(side,D.FOE,Vector2(x,188.))
			prey.scale_hp(12)
		for i in 70:drive(s,side,true)
		drive(s,side)
		for i in 25:drive(s,side,early and i==2)
		var foxes=pieces(s,D.FOX)
		var seen={}
		for fox in foxes:seen[fox.quarry]=true
		check(foxes.size()==4 and seen.size()==(1 if early else 4),"pack assignment")
		if not early:drive(s,side,true)
		for fox in foxes:check(fox.commanded and fox.quarry==3,"all four share marked prey")
		check(not p.call_ready and p.call_at>0 and p.casts==1,"one order, one cast")
		if side:check(Board.snapshot(s,true).me.has("hunt"),"LAN order")
		var at=p.call_at
		drive(s,side)
		drive(s,side,true)
		check(at==p.call_at,"no second order")
	var idle=arena(R.BEAST)
	var rider=idle.pilots[side]
	idle.cast(rider,1)
	for q in pieces(idle,D.FOX):q.dead=true
	drive(idle,side)
	check(not rider.call_ready,"no call marker once the pack leaves")

func strings(side):
	for lag in [0,6,7,24,39]:
		var s=arena(R.QIN)
		for j in 78+lag:drive(s,side,true)
		var lit=lag in [0,6,39]
		if side:check(Board.snapshot(s,true).me.beat[2]==lit,"LAN beat")
		drive(s,side)
		for j in 8:drive(s,side,false,Vector2.RIGHT)
		var p=s.pilots[side]
		check(p.resounding==lit and pieces(s,D.SOUND).is_empty(),"beat is silent "+str(lag))
		check(p.qin_ringing==[Vector2(400,482),Vector2(400,318)] and p.qin_uses==Vector2i.ZERO,"two fixed stops")
		var cmd=[REST,REST]
		cmd[side]={"fire":true}
		s.advance(cmd)
		var pitch=pieces(s,D.SHOT)[0]
		for j in 41:drive(s,side,false,Vector2.RIGHT)
		check(pitch.kind==D.SOUND and pitch.wave_mask==3 and pitch.wing.z>0.,"a real attack crosses both strings")
		check(pitch.pos.x==pitch.start.x and p.pos.x>pitch.start.x,"moving the player cannot steer a played note")

func tracks(side):
	for hero in 6:
		for tier in [2,3]:
			var s=arena(hero)
			var p=s.pilots[side]
			for i in ceili(R.CHARGE[hero]*tier/D.STEP-.0001):drive(s,side,true)
			drive(s,side)
			for i in 12:drive(s,side)
			var count=[2,2,2,3,1,3][hero] if tier==2 else (0 if hero==R.FORGE else 2)
			var ex=pieces(s,D.EXTRA,1-side)
			check(p.energy==30-10*tier and p.casts==1,"real spirit cost")
			check(ex.size()==count and pieces(s,D.ORB,1-side).size()==(4-count if tier==2 else 0),"send economy")
			check(pieces(s,D.BOSS,1-side).size()==tier-2,"third tier")
			if tier==3:
				var boss=pieces(s,D.BOSS,1-side)[0]
				check(boss.hp==0 and boss.life>0,"timed invulnerability")
				s.summon(s.pilots[1-side])
				check(pieces(s,D.BOSS).size()==2 and pieces(s,D.EXTRA).size()==count,"both manifestations and the intended escorts")
			s.pilots[1-side].pos=Vector2(401.,732.)
			var bank=false
			var aimed=[]
			for j in 170:
				s.advance([REST,REST])
				for q in ex:
					if q.dead or q.transit>.0 or not q.step:continue
					if q.age<=D.STEP+.00001:
						aimed.append(s.tick)
						if hero==R.SEAL:
							check(is_equal_approx(q.target.x,401.+(96. if q.variant>0 else .0)),"second scroll reserves the escape side")
					if q.age>=.4 and hero!=R.BEAST:
						check(q.pos.distance_to(D.extra_path(q,q.age-.4))<.001,"motion follows warning")
					if hero==R.FORGE and q.age>=.4:
						if q.start.x<400. and q.pos.x>q.start.x+16.:bank=true
						if q.start.x>400. and q.pos.x<q.start.x-16.:bank=true
					if hero==R.QIN:check(absf(q.pos.y-q.start.y)<=22.01,"strings cannot chase vertical movement")
			if hero==R.BRIDE and tier==2:
				check(aimed.is_empty(),"direct flowers do not lock again at a gate")
				for q in ex:check(q.twin_flower() and q.target==Vector2(400.,640.),"both locked before the defender moved")
			else:check(aimed.size()==count,"each gate pursuit locks once")
			if hero in [R.BEAST,R.SEAL,R.QIN] and aimed.size()>1:check(aimed[1]-aimed[0]>=12,"spaced entries")
			if hero==R.FORGE and tier==2:check(bank,"blade returns from wall")

func lessons():
	for hero in 6:
		for tier in [1,2,3]:
			var s=arena(hero)
			s.practice=true
			s.passive=false
			var demo=Arts.new(s,tier)
			var farthest=.0
			var p=s.pilots[0]
			var skill=false
			var seen=false
			var tape=Tape.new(s)
			var marker=[]
			var points=[]
			for j in demo.release+161:
				var cmd={"hold":false,"move":Vector2.ZERO,"fire":true,"bomb":false}
				demo.drive(s,cmd,true)
				var partner=demo.reply(s)
				tape.record(s,cmd,partner,s.time)
				s.advance([cmd,partner])
				# A passive thunder lord may send the partner back to the centre
				# before the last sample. Check the excursion and every impact.
				if j>=demo.release:farthest=maxf(farthest,s.pilots[1].pos.distance_to(Vector2(400.,710.)))
				if hero==R.SEAL:
					for hit in pieces(s,D.THUNDERFALL,1):
						if hit.age==0.:check(not D.contact(s.pilots[1],hit),"partner clears the visible seal")
				if j==demo.release-1:points=D.cast_points(p)
				if j==demo.release+13 or j==demo.release-9:
					marker.append([s.tick,p.pos,p.brush_path.duplicate(),p.charge,p.cast_level,p.call_ready,p.resounding])
				match hero:
					R.SWORD:skill=skill or (p.sword_gap==32. and not pieces(s,D.SWORD).is_empty())
					R.BRIDE:
						for fan in pieces(s,D.FAN):seen=seen or fan.tethered()
						skill=seen and p.returns==1
					R.SEAL:skill=points.size()==5 and points[4].x-points[0].x>300.
					R.BEAST:skill=skill or p.call_at>0
					R.FORGE:
						if tier==1:
							for q in pieces(s,D.RELIC):skill=skill or (q.step==1 and q.pos.x>444.)
						elif tier==2:skill=skill or pieces(s,D.CINDER).size()==9
						else:
							for q in pieces(s,D.SHOT):skill=skill or q.tempered
					R.QIN:skill=skill or p.resounding
			var label=R.KEYS[hero]+" rank "+str(tier)
			if tier>1:check(farthest>140.,"partner move "+label)
			check(skill and p.casts==1 and p.kills>0,"demo works "+label+" kills "+str(p.kills)+" returns "+str(p.returns))
			var replay=arena(hero)
			for sample in marker:
				tape.seek(replay,sample[0])
				var r=replay.pilots[0]
				check(sample==[replay.tick,r.pos,r.brush_path,r.charge,r.cast_level,r.call_ready,r.resounding],"checkpoint "+label)
			check(not demo.finished(0) and demo.finished(900),"cycle")
			demo.drive(s,{"move":Vector2.RIGHT},true)
			check(not demo.running and not demo.finished(900),"manual takeover")

func answers_and_bosses():
	var unique={}
	for hero in 6:
		for rival in 6:
			var spar=D.new(hero,rival,1,81)
			spar.waves=false
			spar.practice=true
			var demo=Arts.new(spar,2)
			for j in demo.release+304:
				var cmd={"move":Vector2.ZERO,"hold":false,"fire":true,"bomb":false}
				demo.drive(spar,cmd,true)
				spar.advance([cmd,demo.reply(spar)])
			check(spar.pilots[1].ko_by==&"","escape without guard "+R.KEYS[hero]+" vs "+R.KEYS[rival])
		var s=arena(hero)
		s.practice=true
		s.summon(s.pilots[0])
		var boss=pieces(s,D.BOSS)[0]
		var salvos=[]
		var last=0
		for j in 610:
			s.advance([REST,REST])
			if boss.step>last:
				check(salvos.is_empty() or s.tick-salvos[-1]>=29,"windup still fits")
				salvos.append(s.tick)
				last=boss.step
		if hero==R.FORGE:
			check(boss.dead and salvos.size()==2 and salvos[0]==ceili(D.Glass.FIRST/D.STEP),"two spaced mirror sweeps")
			check(pieces(s,D.MIRROR).is_empty(),"no orphan mirrors")
		else:
			check(boss.dead and salvos.size()>=6 and salvos[0] in [81,82],"boss lifespan")
		unique[str(salvos)]=true
	check(unique.size()==6,"six actual firing rhythms")

func _initialize():
	for side in 2:
		placed(side)
		silk(side)
		pack(side)
		strings(side)
		tracks(side)
	lessons()
	answers_and_bosses()
	print("Six arts ",checks," checks, ",errors," failures")
	quit(int(errors>0))
