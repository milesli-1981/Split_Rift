extends SceneTree
## Both lanes, ordinary charge controls, interrupted stops, recorded and
## live plucks, moving rests and the no-save demonstration.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Board=preload("res://rift/network/board.gd")
const Tape=preload("res://rift/game/tape.gd")
const Arts=preload("res://rift/game/arts.gd")
const WAIT={"fire":false}
var errors=0
var checks=0

func check(ok,label):
	checks+=1
	if not ok:
		errors+=1
		if errors<10:printerr("FAIL ",label)

func controls(side,lag):
	var s=D.new(R.QIN,R.QIN,1,423)
	s.waves=false
	var p=s.pilots[side]
	p.pos=Vector2(244,700)
	var notes=[]
	var touches=[]
	var tape=Tape.new(s)
	s.cue.connect(func(event,lane,_point,info):
		if event==&"shoot" and lane==side:notes.append(_point.x)
		if event==&"resonate" and lane==side:touches.append([info.note,info.stop,info.level]))
	var states={}
	for t in 368:
		var cmd={"move":Vector2.RIGHT if t>=39 and t<78 else Vector2.ZERO,"hold":t<78+lag,"fire":t in [117,154,191]}
		if not lag and t>=88 and t<108:cmd.move=Vector2.LEFT
		var inputs=[WAIT,WAIT]
		inputs[side]=cmd
		tape.record(s,inputs[0],inputs[1],0.)
		s.advance(inputs)
		if t in [38,77]:
			check(p.qin_stops.size()==(1 if t==38 else 2),"beat locks once")
			check(p.qin_stops[0]==Vector2(244,542),"first stop stays behind")
			if t==77:check(p.qin_stops[1]==Vector2(556,378),"second stop follows the hand")
		if t in [36,67,78,87,93,102,117,127,142,158]:
			states[s.tick]=JSON.stringify(Board.snapshot(s,true,side))
	check(notes==([556.,556.,556.] if lag else [396.,396.,396.]),"three explicit hand attacks")
	if lag:
		check(touches==[[0,1,1],[1,1,1],[2,1,1]],["only the far string",touches])
	else:
		check(touches==[[0,0,1],[0,1,2],[1,0,1],[1,1,2],[2,0,1],[2,1,3]],["both strings in reach",touches])
	check(p.qin_view(s.tick).is_empty(),"ring clears")
	for t in [118,79,94,68,103,128,37,143,159,88]:
		tape.seek(s,t)
		check(JSON.stringify(Board.snapshot(s,true,side))==states[t],"seek "+str(t))

func damping(side):
	var s=D.new(R.QIN,R.QIN)
	s.waves=false
	var p=s.pilots[side]
	var inputs=[WAIT,WAIT]
	inputs[side]={"hold":true,"fire":false}
	for j in 38:s.advance(inputs)
	s.advance([WAIT,WAIT])
	check(p.qin_view(s.tick).is_empty(),"cancel before first beat")
	for j in 58:s.advance(inputs)
	check(p.qin_stops.size()==1,"half charge one string")
	s.advance([WAIT,WAIT])
	check(p.qin_ringing.size()==1 and p.qin_uses==Vector2i.ZERO and p.casts==0,"one silent stop")
	for j in 85:s.advance(inputs)
	s._hurt(p,1,D.FOE)
	check(p.qin_view(s.tick).size()==1 and p.qin_stops.is_empty(),"interrupted new hold preserves planted stop")
	var pt=Vector2(187,282)
	p.qin_stops=[pt,pt]
	s.cast(p,1)
	var note=s.make(side,D.SHOT,Vector2(35,710))
	note.style=R.QIN
	note.casting_id=p.qin_at
	note.velocity=Vector2.UP*800.
	note.radius=10.
	var guard=s.make(side,D.FOE,pt)
	guard.armor=true
	var target=s.make(side,D.FOE,pt)
	target.scale_hp(5)
	var far=s.make(side,D.FOE,pt+Vector2(210,0))
	var enemy=s.make(1-side,D.FOE,pt)
	var orb=s.make(side,D.ORB,pt)
	orb.scale_hp(3)
	var moon=s.make(side,D.MOON,pt)
	var life=moon.hp
	s._collide(note)
	check(target.hp==5 and guard.armor,"no release-time pulse")
	note.pos=pt+Vector2(-152,-3)
	note.radius=10.
	s._collide(note)
	check(target.hp==4 and not guard.armor and not guard.dead,"one echo, no double strike")
	check(not enemy.dead and not far.dead and orb.hp==3 and moon.hp==life,"local foes alone")
	note.step=2
	s._collide(note)
	check(target.hp==4 and not guard.dead,"no lingering hit")
	s._collide(s.make(side,D.SOUND,Vector2(620,732)))
	check(orb.hp==3,"quiet strings never return embers")

func sky(side):
	var s=D.new(R.QIN,R.QIN,1,17)
	s.practice=true
	s.waves=false
	s.summon(s.pilots[1-side])
	var boss=s.pieces[0]
	var marked=0
	var seen={}
	var p=s.pilots[side]
	var elapsed=0
	var order=[]
	for frame in 650:
		s.advance([WAIT,WAIT])
		if boss.dead:break
		if not boss.salvo.is_empty() and not seen.has(boss.step):
			var n=boss.step
			seen[n]=true
			marked+=1
			var wire=Board.snapshot(s,true,side).pieces.filter(func(q):return q[1]==D.BOSS)[0]
			check(wire[7]==D.QIN_ORDER[n%7] and wire[6].size()==4,"one musical warning")
			var mark=wire[6][3]
			check(mark[3]==[1,-1,0][D.qin_voice(n)],"marked voice")
			check(Vector2(mark[5],mark[6]).distance_to(boss.target)<.72,"locked point")
			check((mark.size()==9)==(mark[3]==D.RIPPLE),"angular or linear warning")
			check(absf(boss.next_hit-boss.age-D.WINDUP)<=D.STEP,"windup duration")
			order.append(mark[3])
		for q in s.pieces:
			if q.kind!=D.BOLT:continue
			elapsed+=1
			var data=Board._detail(q)
			check(q.pos.distance_to(D.bolt_path(q.start,q.velocity,R.QIN,q.variant,q.age))<.01,"live path")
			check(data[3]==q.variant and data[1]==R.QIN,"live shape on LAN")
			if q.variant==D.RIPPLE:
				check(q.pos==q.start and q.pos==q.target,"anchored ripple")
				check(absf(data[2]-D.ripple_size(q.age))<=.501,"shared radius")
	check(marked==7 and elapsed>100,"complete phrase")
	check(order==[1,-1,0,1,-1,0,0],"paired phrases")
	var crest=D.Piece.new(1,side,D.BOLT,Vector2(400,300))
	crest.style=R.QIN
	crest.radius=12
	for v in [D.QIN_CUT,D.DIZI]:
		crest.variant=v
		crest.velocity=Vector2(300,500) if v==D.QIN_CUT else Vector2.LEFT*664.
		var axis=D.qin_axis(crest.velocity,v)
		p.pos=crest.start+axis+axis.normalized()*22.
		check(D.contact(p,crest),"tip is live")
		p.pos+=axis.normalized()*4.
		check(not D.contact(p,crest),"outside audible span")
		p.pos=crest.start-crest.velocity.normalized()*28.
		check(not D.contact(p,crest),"wake harmless")
	crest.variant=D.RIPPLE
	crest.velocity=Vector2.RIGHT
	crest.age=.48
	crest.radius=10.
	var radius=D.ripple_size(crest.age)
	for sign_ in [-1.,1.]:
		for distance in [0.,radius-23.,radius+23.]:
			p.pos=crest.start+Vector2.LEFT*distance
			check(not D.contact(p,crest),"safe water")
		for offset in [0.,D.RIPPLE_GAP-.17,D.RIPPLE_GAP-.03,D.RIPPLE_GAP,PI]:
			p.pos=crest.start+Vector2.from_angle(offset*sign_)*radius
			check(D.contact(p,crest)==(offset>D.RIPPLE_GAP-.1),"real opening and round caps")
	# The hole and spent centre must not waste a defensive charge.
	crest.age=.5
	var probe=D.new(R.QIN,R.QIN,1,71)
	probe.pieces.append(crest)
	var small=probe.make(side,D.BLAST,crest.start)
	small.radius=20
	small.damage=99
	probe._collide(small)
	check(not crest.dead,"empty centre is not a live projectile")
	small.pos=crest.start+Vector2.LEFT*D.ripple_size(crest.age)
	probe._collide(small)
	check(crest.dead,"destroy incoming edge")

func bearings():
	var points=[]
	for x in [46.,81.,164.,400.,582.,738.,754.]:
		for y in [143.,177.,245.,399.,710.,813.,825.]:points.append(Vector2(x,y))
	for a in points:
		for b in points:
			var q=D.Piece.new(77,0,D.BOSS,Vector2(400,180))
			D.qin_plan(q,a)
			var pick=q.salvo[0]
			q.step=1
			q.salvo.clear()
			D.qin_plan(q,b)
			var wind=q.salvo[0]
			var aim=D.bolt_path(wind[0],wind[1],R.QIN,D.DIZI,(b.x-wind[0].x)/wind[1].x)
			check(aim.distance_to(b)<.002,"wind passes second lock")
			var cross=q.target
			var at=D.bolt_path(wind[0],wind[1],R.QIN,D.DIZI,(cross.x-wind[0].x)/wind[1].x)
			check(at.distance_to(cross)<.003,"wind meets chord")
			check(absf((cross-pick[0]).cross(pick[1].normalized()))<.002,"on original bearing")
			check(cross.x>=45.99 and cross.x<=754.01 and cross.y>=142.99 and cross.y<=825.01,"reachable meeting")
			q.salvo.clear()
			q.step=2
			D.qin_plan(q,Vector2(126,735))
			check(q.salvo[0][0]==cross,"unison does not retarget")
			check(absf(q.salvo[0][1].length()-1.)<.0001,"real opening")
			q.step=6
			q.salvo.clear()
			D.qin_plan(q,a)
			check(q.salvo[0][0]==a,"fresh final warning")

func rehearsal(rank,hero):
	var s=D.new(R.QIN,hero,1,4171)
	s.waves=false
	s.practice=true
	var show=Arts.new(s,rank)
	var hits=[]
	s.cue.connect(func(event,lane,_point,info):
		if event==&"hurt":hits.append([lane,info]))
	for i in show.release+(634 if rank==3 else 304):
		var cmd={"move":Vector2.ZERO,"fire":false,"hold":false,"bomb":false}
		show.drive(s,cmd,false)
		s.advance([cmd,show.reply(s)])
		if i==show.release+22:check(s.pilots[0].kills==0,"no pre-contact kill")
		if i==show.release+122:check(s.pilots[0].kills>=2,"side targets cleared after crossing")
	check(s.pilots[0].kills==5 and s.pilots[0].casts==1,"all targets")
	check(hits.is_empty(),["dodge",rank,hero,hits])

func _initialize():run.call_deferred()
func run():
	bearings()
	for side in 2:
		for lag in [0,9]:controls(side,lag)
		damping(side)
		sky(side)
	for rank in [1,2,3]:
		for hero in 6:rehearsal(rank,hero)
	if OS.get_cmdline_user_args().has("--qin-tide"):
		var host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
		root.add_child(host)
		var app=host.game if host.get("game")!=null else host
		host.set_process(false)
		app.set_process(false)
		app.set_process_input(false)
		app.audio.mix(0.,0.,0.)
		check(app.quiet_test and app.qin_sequence and app.arts and app.left==R.QIN,"direct entry")
		var order=[]
		for i in 460:
			app._process(D.STEP*5+.000000001)
			var n=app.arts.rank if app.arts else 0
			if order.is_empty() or n!=order.back():order.append(n)
			if i%42==0:await process_frame
			if order.size()==5:break
		check(order==[1,2,3,0,1],"three chapters and ultimate")
		app.holds[66]=true
		app._step()
		check(not app.qin_sequence and not app.arts.running,"take over")
		app.holds.clear()
		app.action("menu")
		check(app.screen=="menu" and not app.qin_sequence,"back to menu")
		app.audio.silence()
		# The packed host frees active playback on the mixer's next ticks.
		var end=Time.get_ticks_msec()+300
		while Time.get_ticks_msec()<end:await process_frame
		host.queue_free()
		await process_frame
		await process_frame
	print("Qin tide ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
