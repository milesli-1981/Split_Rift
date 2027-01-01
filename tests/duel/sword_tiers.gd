extends SceneTree
## Sword charge cues from live simulation, replay and the phone client.
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Board=preload("res://rift/network/board.gd")
const Tape=preload("res://rift/game/tape.gd")
const Form=preload("res://rift/presentation/sword_formation.gd")
const Item=preload("res://rift/presentation/piece.gd")
const Realm=preload("res://rift/stages/realm.gd")
const S=preload("res://rift/presentation/sound.gd")
const DOWN={"hold":true,"fire":false}
const UP={"hold":false,"fire":false}
var checks=0
var errors=0
var form
var sound
var gap=roundi(R.CHARGE[R.SWORD]/D.STEP)

func _initialize():run.call_deferred()
func expect(ok,tag):
	checks+=1
	if ok:return
	errors+=1
	if errors<16:printerr("FAIL ",tag)

func visible(nodes)->int:
	return nodes.filter(func(v):return v.visible).size()

func count(game,key):
	return game.pieces.filter(func(q):return q.kind==key and not q.dead).size()

func active(game):
	var p=game.pilots[1]
	form.follow(p,game.tick,.52,false)
	return [visible(form.blades),visible(form.rifts),visible(form.echoes)]

func trial(rank:int,counter=false):
	var game=D.new(R.BRIDE,R.SWORD,1,1927)
	game.waves=false
	var p=game.pilots[1]
	p.energy=[0,0,20,30][rank]
	var tape=Tape.new(game)
	var after=gap*3+21
	var frames={}
	var log_=[]
	sound.rewind()
	sound.follow(game)
	for i in range(1,after+1):
		tape.record(game,UP,DOWN,game.time)
		var head=sound.head
		game.advance([UP,DOWN])
		var level=mini(i/gap,rank)
		while head!=sound.head:
			var name=S.BANK.find_key(sound.voices[head].stream)
			if name in ["jian_hum","jian_pair","jian_crest","rank"]:
				log_.append([i,name,sound.voices[head].bus])
			head=(head+1)%sound.voices.size()
		if i in [gap-1,gap,gap+23,2*gap-1,2*gap,2*gap+3,3*gap-1,3*gap,after]:
			expect(active(game)==[3,2 if level==2 else 0,2 if level==3 else 0],"real tier %d at %d"%[level,i])
			var snapshot=Board.snapshot(game,true).me
			expect(p.tier==level and snapshot.formation[1]==level,"phone rank")
			expect(snapshot.formation[0]<=1000*rank and snapshot.blades[0]==roundi(1000.*i/gap),"orbit and capped fill")
			if i==level*gap:expect(snapshot.formation[2]==0,"start on promotion")
			expect(game.pieces.is_empty() and not p.casts,"no projectile before release")
			frames[i]=[snapshot.formation,form.blades[0].transform]
	var wanted=[[gap,"jian_hum",&"Lane1"],[2*gap,"jian_pair",&"Lane1"],[3*gap,"jian_crest",&"Lane1"]]
	expect(log_==wanted.slice(0,rank),"tier cues once per rank "+str(log_))
	if counter:
		game.summon(game.pilots[0])
		game.make(1,D.BOLT,Vector2(66,120))
	var old=p.meter()
	for i in range(0,ceil(R.RELEASE[R.SWORD]/D.STEP)+1):
		tape.record(game,UP,UP,game.time)
		game.advance([UP,UP])
		var nodes=active(game)
		if i==0:
			var mark=Board.snapshot(game,true).me
			expect(mark.formation[1]==rank and mark.formation[0]==roundi(old*1000.) and p.meter()==.0,"release snapshot")
			expect(p.energy==0 and p.casts==1,"cost")
			expect(nodes==[3,2 if rank==2 else 0,2 if rank==3 else 0],"no pop")
		if p.cast_level:
			expect(nodes[2]==(2 if rank==3 else 0),"no early fold of the two outriders")
			expect(Board.snapshot(game,true).me.has("gates")== (rank==3),"host handoff geometry")
			expect(count(game,D.SWORD)==0 and nodes[0]==3,"wind up")
			if i==4:frames[game.tick]=[Board.snapshot(game,true).me.formation,form.blades[0].transform]
	expect(active(game)==[0,0,0] and not Board.snapshot(game,true).me.has("formation"),"no orphan prop")
	expect(count(game,D.SWORD)==3 and count(game,D.EXTRA)==(2 if rank>1 else 0),"exactly three plus twin cuts")
	expect(count(game,D.ORB)==(2 if rank==2 else 0),"fireballs at rank two")
	expect(count(game,D.BOSS)==int(rank==3)+int(counter),"independent summons")
	expect(Board.snapshot(game,true).me.has("passages")== (rank==3),"entry survives other summon")
	if counter:
		expect(count(game,D.BOLT)==1,"other summon preserves bolts")
		return
	var slot=sound.head
	for f in [after+5,3*gap-1,2*gap,gap,3*gap,after]:
		tape.seek(game,f)
		active(game)
		expect(frames[f][0]==Board.snapshot(game,true).me.formation,"restore rank at %d"%f)
		expect(form.blades[0].transform.is_equal_approx(frames[f][1]),"restore pose at %d"%f)
	expect(sound.head==slot,"scrub is silent")

func project(side:int,world:Vector3)->Vector2:
	return Vector2(800.*(1-side)+world.x*100.,450.+(world.z-world.y)*70.710678)

func portals(lane:int,at:Vector2,low:bool):
	var game=D.new(R.SWORD,R.SWORD,1,2381)
	game.waves=false
	var p=game.pilots[lane]
	p.pos=at
	p.energy=30
	var held=[UP,UP]
	held[lane]=DOWN
	for n in 3*gap:game.advance(held)
	var last=[]
	form.position=Realm.lane(lane,p.pos,.28)
	for i in 10:
		game.advance([UP,UP])
		form.follow(p,game.tick,.28,low)
		if i==8:
			for blade in form.echoes:
				expect(blade.visible,"both visible at the end of the release")
				last.append(project(lane,blade.global_position))
	var shots=game.pieces.filter(func(o):return o.kind==D.EXTRA)
	expect(shots.size()==2 and count(game,D.SWORD)==3,"3+2 only")
	var views=[]
	var ids=[]
	for j in shots.size():
		var q=shots[j]
		var v=Item.new(q)
		root.add_child(v)
		views.append(v)
		ids.append(q.uid)
		expect(q.in_gate() and q.variant==2*j-1 and q.owner==lane and q.side==1-lane,"direction and destination")
		var path=q.entry_path
		expect(last[j].distance_to(Vector2(path.x,path.y))<1.2,"no jump between charge and entry")
		var slot=Vector2(path.x+path.z,path.y+path.w)
		expect(slot.x>=68. and slot.x<=732. and slot.y>=106.,"tear clear of corners")
	var signs=[0,0]
	var prior=[.0,.0]
	for frame in 82:
		var state=Board.snapshot(game,true)
		if lane==1:
			expect(state.me.get("passages",[]).size()==(2 if shots[0].in_gate() else 0),"phone view matches entry")
			for body in state.pieces:expect(body[0] not in ids,"no extra moving dot on phone")
		for j in shots.size():
			var q=shots[j]
			var node=views[j]
			node.sync(q,game.time,low)
			expect(q.uid==ids[j] and not q.dead,"the same pursuit blade arrives")
			if q.in_gate():
				var pose=q.entry_pose()
				expect(node.entrance.visible and node.rift.visible,"both mouths exist")
				expect(pose.z>=prior[j],"tip first")
				prior[j]=pose.z
				if pose.z>.005 and pose.z<.99:signs[j]+=1
				var d=Vector2(q.entry_path.z,q.entry_path.w)
				var gate=project(lane,node.entrance.global_position)
				expect(gate.distance_to(Vector2(q.entry_path.x,q.entry_path.y)+d)<.02,"stationary tear")
				if node.blade.visible:
					var tip=project(lane,node.blade.steel.global_transform*node.blade.TIP)
					expect(tip.distance_to(Vector2(pose.x,pose.y)+d.normalized()*49.)<.02,"flight follows steel tip")
					if pose.z>0.:expect(gate.distance_to(tip-d.normalized()*D.ENTRY_LEN*pose.z)<.02,"lip clips the steel exactly")
			elif q.transit>.0:
				expect(not node.entrance.visible and not node.blade.visible,"hidden only inside passage")
			elif q.age>.08:
				expect(node.blade.visible and not node.entrance.visible,"same blade emerges on opponent side")
				if q.age>.40:
					expect(is_equal_approx(q.velocity.length(),D.PURSUIT_SPEED*D.PEAK_SPEED),"boost on exit")
		if frame==33:
			expect(count(game,D.EXTRA)==2,"nothing crossed twice")
		game.advance([{"move":Vector2.LEFT,"fire":false},{"move":Vector2.RIGHT,"fire":false}])
	expect(signs.min()>=5,"readable partial crossing")
	for j in views.size():
		var ordinary=game.send(p,D.EXTRA,at,j*2-1)
		views[j].sync(ordinary,game.time,low)
		expect(not views[j].entrance.visible and not views[j].blade.visible,"second rank cleanly reuses pool")
		views[j].free()
	form.position=Vector3.ZERO

func passage_replay():
	var game=D.new(R.SEAL,R.SWORD,1,7613)
	game.waves=false
	game.pilots[1].energy=30
	var tape=Tape.new(game)
	var states={}
	for k in 330:
		var b=DOWN if k<3*gap else UP
		tape.record(game,UP,b,game.time)
		game.advance([UP,b])
		if game.tick in [239,244,253,262,269,284,307,329]:
			states[game.tick]=Board.snapshot(game,true)
	for tick in [329,253,307,262,244,269,239,284]:
		tape.seek(game,tick)
		expect(Board.snapshot(game,true)==states[tick],"reconstruct the exact passage at tick %d"%tick)

func interruptions():
	# Last displayed blade poses must meet the actual shots, including
	# a directional release close to either boundary of the phone lane.
	for x in [46.,400.,754.]:
		for spacing in [D.SWORD_TIGHT,D.SWORD_NORMAL,D.SWORD_WIDE]:
			var duel=D.new(R.BRIDE,R.SWORD,1,36)
			duel.waves=false
			var pilot=duel.pilots[1]
			pilot.pos=Vector2(x,689.)
			pilot.cast_level=1
			pilot.cast_age=R.RELEASE[R.SWORD]
			pilot.sword_gap=spacing
			pilot.release_meter=1.
			form.follow(pilot,gap+9,.28,false)
			var expected=D.cast_points(pilot)
			var shown=[]
			for b in form.blades:shown.append(b.position.x*100.+x)
			shown.sort()
			var plan=Board.snapshot(duel,true).me.plan
			for j in 3:
				var index=[1,0,2][j]
				expect(absf(shown[j]-expected[index].x)<.1 and plan[index][0]==roundi(shown[j]),"stance handoff")
	var game=D.new(R.SEAL,R.SWORD,1,123)
	game.waves=false
	var p=game.pilots[1]
	p.energy=9
	for i in 3*gap:game.advance([UP,DOWN])
	expect(active(game)==[3,0,0],"first-tier cap")
	p.energy=30
	for i in gap-1:game.advance([UP,DOWN])
	expect(active(game)==[3,0,0],"late pickup still needs one full interval")
	game.advance([UP,DOWN])
	expect(active(game)==[3,2,0] and p.tier_tick==game.tick,"two rifts after late pickup")
	for i in gap:game.advance([UP,DOWN])
	expect(active(game)==[3,0,2] and p.tier_tick==game.tick,"five blades after pickup")
	for low in [false,true]:
		for x in [46.,754.]:
			p.pos=Vector2(x,143)
			form.follow(p,game.tick,.14,low)
			for b in form.blades+form.echoes:
				var tip=Form.FACE.inverse()*(b.transform*b.steel.transform*b.TIP)
				expect(b.visible and x+tip.x*100.>0 and x+tip.x*100.<800.,"tip inside court")
				expect(p.pos.y-100.*tip.y>54.,"tip below life bar")
	game._hurt(p,1,D.BOLT)
	expect(active(game)==[0,0,0] and not Board.snapshot(game,true).me.has("formation"),"hit interrupts ghost swords")
	var next=D.new(R.SEAL,R.SWORD,1,185)
	next.waves=false
	for i in gap-1:next.advance([UP,DOWN])
	next.advance([UP,UP])
	expect(active(next)==[0,0,0] and next.pieces.is_empty(),"cancel at 77 ticks")

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	form=Form.new()
	root.add_child(form)
	sound=S.new()
	root.add_child(sound)
	for rank in [1,2,3]:trial(rank)
	trial(3,true)
	for lane in 2:
		for at in [Vector2(46,143),Vector2(400,702),Vector2(754,143),Vector2(754,825)]:
			portals(lane,at,at.y<200.)
	passage_replay()
	interruptions()
	sound.silence()
	var until=Time.get_ticks_msec()+280
	while Time.get_ticks_msec()<until:await process_frame
	sound.free()
	form.free()
	await process_frame
	print("Sword tiers ",checks," checks, ",errors," errors")
	quit(int(errors>0))
