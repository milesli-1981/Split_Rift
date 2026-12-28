extends SceneTree
## Height is autonomous. Pilot controls must never change the camera,
## height, ground speed or collision plane, including after replay seeks.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Tape=preload("res://rift/game/tape.gd")
const Course=preload("res://rift/stages/course.gd")
const Realm=preload("res://rift/stages/realm.gd")
const Air=preload("res://rift/presentation/airflow.gd")
var tests=0
var errors=0
var m
var max_drift=.0

func _initialize():run.call_deferred()

func check(ok,label):
	tests+=1
	if not ok:
		if errors<28:printerr("FAIL ",label)
		errors+=1

func cmd(v=Vector2.ZERO)->Dictionary:
	return {"move":v,"fire":false}

func _shape():
	for level in 4:
		for lane in 2:
			var route=Course.new(level,lane)
			for i in 33:
				var d=i*211.7
				route._orient(d)
				for point in [Vector2(30,63),Vector2(753,707),Vector2(415,456),Vector2(312,221)]:
					var residual=route.project(route.ground(point)).distance_to(point)
					check(residual<.002,"invertible terrain")
					max_drift=maxf(max_drift,residual)
				var landmark=route.ground(Vector2(333.,310.))
				var zoom=route.view.z
				route._orient(d+81.)
				var moved=route.project(landmark)
				var travel=route.ground(Vector2(333.,310.))
				check(moved.x<333. and moved.y>310. and absf(travel.y-landmark.y+81.)<.002,"outward optical flow and forward travel")
				check(route.view.y==.0 and route.view.z==zoom,"constant scale at constant altitude")
	check(Course.channel(Vector2(24.,-404.))>.9,"river")
	for stone in [Vector2(-210,-611),Vector2(301.,-1000.),Vector2(-237.,-9681.)]:
		check(Course.channel(stone)==.0,"both shores stay dry")
	for crossing in Course.River.BRIDGES:
		var contour=Course.River.banks(crossing)
		var center=Vector2((contour.x+contour.y)*.5,-crossing)
		check(Course.channel(center)==.0,"stone arch is dry")
		for sign_ in [-1.,1.]:
			var point=center+Vector2(.0,sign_*42.)
			check(Course.channel(point)>.99,"water beyond the arch")
			check(Course.channel(point+Vector2.DOWN*Course.River.LENGTH)>.99,"survey seam")
	var bird=Course.new(0,0)
	var p=D.Pilot.new(0,0)
	var lowest=1.
	var highest=.0
	var left=.0
	var right=.0
	for i in 512:
		p.fly()
		if i%6:continue
		bird.sample(p,i+1,false,false,.0)
		lowest=minf(lowest,bird.altitude)
		highest=maxf(highest,bird.altitude)
		left=minf(left,bird.line(.0))
		right=maxf(right,bird.line(.0))
	check(highest-lowest>.72,"neutral flight climbs and descends")
	check(left< -16. and right>16.,"river meanders with no input")
	for sign_ in [-1.,1.]:
		var low=D.Pilot.new(0,0)
		var high=D.Pilot.new(0,0)
		for tick in 846:
			if tick<155:low.fly()
			high.fly()
			if tick>408 and high.course.z<.176 and high.course.w>.91:break
		check(low.course.z>.81 and high.course.z<.18,"low passes accelerate autonomously")
		check(low.course.w<.11 and high.course.w>.91,"neutral climb")
		var a=Course.new(1,0)
		var b=Course.new(1,0)
		a.sample(low,low.flight_ticks,false,false,.0)
		b.sample(high,high.flight_ticks,false,false,.0)
		check(b.footprint.y-a.footprint.y>85.,"rider draws away from shadow")
		var anchor=a.track[0]+Vector2(83.,-36.)
		var lo=a.gust(anchor,1.,229.,-1.)
		var hi=b.gust(b.track[0]+Vector2(83.,-36.),1.,229.,-1.)
		check(absf(lo.x)>.22 and lo.y>.51,"low push and swing")
		check(absf(hi.x)<absf(lo.x)*.22 and hi.y<.15,"mountain air is quiet")
		check(a.gust(anchor+Vector2(618,0),1.,229.,-1.)==Vector2.ZERO,"far lamps stay still")
		check(a.gust(a.track[0]-Vector2(81.,36.),1.,229.,1.).x<.0,"pressure on opposite side reverses")

func _basalt():
	for side in 2:
		var route=Course.new(3,side)
		var origin=Course.PIVOT.y+route.offset
		var roof=Vector2(.14*Course.WIDTH,.31*Course.BASALT_HEIGHT-origin)
		var gap=Vector2(.0,Course.BASALT_RUN+.53*Course.BASALT_HEIGHT-origin)
		check(route.over_crater(roof)==.0 and route.over_crater(gap)>.99,"temple and open rock shelf")
		var one=route.terrain(gap)
		check(one.distance_to(Vector2(.5,.53))<.0001,"caldera location")
		for mark in [roof,gap]:
			for lap in range(-2,6):
				var later=mark-Vector2.DOWN*(2.*Course.BASALT_RUN*lap)
				check(route.terrain(mark).distance_to(route.terrain(later))<.0001,"continuous plate coordinates")
				check(absf(route.over_crater(mark)-route.over_crater(later))<.0001,"same terrain across wrap")
		for shift in [0.,1.5,143.,920.,1743.,2764.,9000.]:
			route._orient(shift)
			for row in [-94.,114.,413.,678.]:
				var point=route.ground(Vector2(379.,row))
				var old=route.project(point)
				route._orient(shift+18.)
				var now=route.project(point)
				check(now.x<old.x and now.y>old.y and route.ground(now).distance_to(point)<.002,"basalt moves toward the viewer on a fixed bearing")
				route._orient(shift)

func _perspective():
	for solo in [true,false]:
		var route=Course.new(3,0)
		route.touring=solo
		for soft in [true,false]:
			route.soft=soft
			var width=[]
			for h in [.965,.56,.035]:
				route._orient(1793.,h)
				var fixed_point=route.ground(Course.PIVOT)
				var span=route.project(fixed_point+Vector2.RIGHT*117.).x-Course.PIVOT.x
				width.append(span)
				for z in [.0,34.,87.,124.]:
					for pt in [Vector2(6,7),Vector2(793,831),Vector2(5,892),Vector2(389,435)]:
						var dist=route.project(route.ground(pt,z),1.,z).distance_to(pt)
						check(dist<.002,"raised point roundtrip")
						max_drift=maxf(dist,max_drift)
				var near_pt=route.ground(Vector2(460.,716.))
				var far_pt=route.ground(Vector2(460.,319.))
				var height=route.project(near_pt,1.,57.)
				check(height.y<716. and height.x>460.,"raised cap reveals the shaft")
				route._orient(1811.,h)
				var a=route.project(near_pt)-Vector2(460.,716.)
				var b=route.project(far_pt)-Vector2(460.,319.)
				check(a.x>b.x and a.y>b.y*1.19 and b.y>0.,"foreground crosses the screen faster")
			check(width[2]>width[1] and width[1]>width[0],"descent enlarges ground continuously")
			var ratio=width[2]/width[0]
			if soft:check(ratio>1. and ratio<1.12,"reduced motion still has depth")
			else:check(ratio>(1.39 if solo else 1.25),"ground expands at low altitude")

func _steering():
	var a=D.Pilot.new(0,0)
	var b=D.Pilot.new(0,0)
	var rest=D.Pilot.new(0,0)
	var left=Course.new(1,0)
	var right=Course.new(1,0)
	left.touring=true
	right.touring=true
	var lowest=1.
	var highest=.0
	for n in 984:
		var change=1. if (n/31)%2==0 else -1.
		a.move=Vector2(.6*change,-.8)
		b.move=-a.move
		a.pos+=a.move
		b.pos+=b.move
		a.fly()
		b.fly()
		rest.fly()
		check(a.course.w==b.course.w and b.course.w==rest.course.w,"height ignores direction")
		check(a.course.x==b.course.x and b.course.x==rest.course.x and a.course.z==b.course.z and b.course.z==rest.course.z,"pace ignores direction")
		if n%4:continue
		left.sample(a,n+1,false,false,.0)
		right.sample(b,n+1,false,false,.0)
		lowest=minf(lowest,left.altitude)
		highest=maxf(highest,left.altitude)
		check(left.view==right.view and left.bend==right.bend,"opposite steering leaves terrain identical")
		check(left.track[0]!=right.track[0],"only wake position follows pilot")
		check(left.project(Vector2(3.,53.-left.view.x))==right.project(Vector2(3.,53.-right.view.x)),"same projected landmark")
	check(lowest<.08 and highest>.91,"both phases under held input")

func _capture(s):
	var key=[]
	for p in s.pilots:
		var r=Course.new(1,p.side)
		r.sample(p,s.tick,false,false,.0)
		key.append([r.view,r.bend,r.count,r.footprint,r.force.duplicate(),r.track.duplicate(),r.wet.duplicate(),r.gust(Vector2(17,23.-r.view.x*1.41),1.41,310.,1.)])
	return key

func _replay():
	var s=D.new(0,1,2,5167)
	s.waves=false
	var tape=Tape.new(s)
	var expected={}
	for n in 1696:
		var a=cmd(Vector2(sin(n*.067),cos(n*.107)))
		var b=cmd(Vector2(-cos(n*.052),sin(n*.085)))
		tape.record(s,a,b,.0)
		s.advance([a,b])
		if s.tick in [7,30,40,60,111,126,217,242,318,407,665,917,1313,1681]:expected[s.tick]=_capture(s)
	var fresh=D.new(0,1,2,5167)
	for frame in [318,7,60,30,242,111,126,407,1313,40,1681,665,217,917]:
		tape.seek(fresh,frame)
		check(_capture(fresh)==expected[frame],"complete track restored at "+str(frame))
	check(fresh.pilots[0].bearings.size()==D.Pilot.MEMORY,"bounded history")

func _cache():
	var s=D.new(1,0,2,1844)
	s.waves=false
	var tape=Tape.new(s)
	for n in 347:
		var a=cmd(Vector2(.76*cos(n*.051),sin(n*.056)))
		var b=cmd(Vector2.ZERO)
		tape.record(s,a,b,.0)
		s.advance([a,b])
	var r=Course.new(1,0)
	var live=D.new(1,0,2,1844)
	for time in [0,1,2,7,9,78,110,115,116,126,132,145,172,292,117,119,313,41,51,52,53,208,211,225]:
		tape.seek(live,time)
		var fresh=Course.new(1,0)
		var reduced=time in [115,116,117,211]
		r.sample(live.pilots[0],time,reduced,false,.0)
		fresh.sample(live.pilots[0],time,reduced,false,.0)
		check(r.track.slice(0,r.count)==fresh.track.slice(0,r.count),"cached ground path "+str(time))
		check(r.force.slice(0,r.count)==fresh.force.slice(0,r.count),"cached push "+str(time))
		check(r.wet.slice(0,r.count)==fresh.wet.slice(0,r.count),"cached river "+str(time))
		check(r.view==fresh.view and r.bend==fresh.bend,"cached steering "+str(time))
		var lamp=Vector2(-62.,41.-r.view.x*1.32)
		check(r.gust(lamp,1.32,239.,1.)==fresh.gust(lamp,1.32,239.,1.),"prop at "+str(time))
	# The rider leans into a reversal. The camera never rolls.
	var p=D.Pilot.new(0,0)
	var view=Course.new(1,0)
	var peak=.0
	var previous=.0
	for n in 480:
		p.move=Vector2(1.-2.*((n/75)%2),.0)
		p.fly()
		view.sample(p,n+1,false,false,.0)
		if n>0:peak=maxf(peak,absf(rad_to_deg(view.view.y-previous))*60.)
		if n%75==68:check(signf(view.turn)==p.move.x,"pilot leans into a turn")
		previous=view.view.y
	check(peak==0.,"no rotation during sudden reversals")

func _itinerary():
	# Measure actual passes, not a prescribed crest at a particular frame.
	for route_seed in [1,8732,17463,5201]:
		var sim=D.new(0,1,1,route_seed)
		var a=sim.pilots[0]
		var b=sim.pilots[1]
		var twin=D.Pilot.new(0,5,route_seed)
		var saved=sim.rng.state
		var same=true
		var left=0
		var right=0
		var previous=-1
		var rearmed=false
		var gaps=[]
		var max_rate=.0
		var least=1.
		var most=.0
		for i in 7200:
			var before=a.course.w
			a.fly()
			b.fly()
			twin.move=Vector2.LEFT if (i/35)%2 else Vector2.RIGHT
			twin.fly()
			var h=a.course.w
			same=same and a.course.x==twin.course.x and h==twin.course.w
			least=minf(least,h)
			most=maxf(most,h)
			max_rate=maxf(max_rate,60.*absf(h-before))
			if h-b.course.w>.5:left+=1
			if b.course.w-h>.5:right+=1
			if h>.717:rearmed=true
			if rearmed and h<.265:
				if previous>=0:gaps.append(i-previous)
				rearmed=false
				previous=i
		check(saved==sim.rng.state and same,"autopilot is separate from combat and input")
		check(least>=.034 and most<=.966 and max_rate<.8,"bounded climb rate")
		check(left>300 and right>300,"pilots exchange height bands")
		check(gaps.size()>=4 and gaps.max()-gaps.min()>232,"no repeating metronome")
		print("Skim intervals, frames / ",route_seed," ",gaps," peak rate ",max_rate)

func _waterfront():
	const Street=preload("res://rift/stages/street.gd")
	var broad=0.
	var narrow=1000.
	var left=0
	var paired=0
	for d in range(0,int(Course.River.LENGTH),67):
		var banks=Course.River.banks(d)
		broad=maxf(broad,banks.y-banks.x)
		narrow=minf(narrow,banks.y-banks.x)
		check(banks.x<0. and banks.y>0.,"open centre line")
	for a in Street.WEST:
		if a[1]>Street.TEA:continue
		left+=1
		for b in Street.EAST:
			if b[1]<=Street.TEA and absf(b[0]-a[0])<75.:
				paired+=1
				break
	check(narrow>190. and broad-narrow>87.,"open bays between narrow quays")
	check(paired*3<left,"houses do not march in pairs")
	var spans=[]
	for i in Course.River.BRIDGES.size():
		var span=Course.River.BRIDGES[i]-Course.River.BRIDGES[i-1]
		spans.append(fposmod(span,Course.River.LENGTH))
	check(spans.max()>2.*spans.min(),"crossings are unequally spaced")
	var a=Course.new(1,0)
	var b=Course.new(1,1)
	a._orient(1648.,.1)
	b._orient(1648.,.94)
	check(a.offset==b.offset and a.line(56.)==b.line(56.),"pilots follow one waterway")
	check(a.pitch!=b.pitch and a.view.z>b.view.z,"independent scenery lenses")
	print("River width ",narrow,"..",broad," paired houses ",paired," / ",left," bridge gaps ",spans)

func _coverage():
	const Terrain=preload("res://rift/stages/terrain.gd")
	for stage in 4:
		var view=Course.new(stage,0)
		for j in 4:
			view.touring=j>=2
			view.soft=bool(j%2)
			for k in 9:
				view._orient(1828.,.035+.93*k/8.)
				for x in [.0,400.,800.]:
					for y in ([306.,751.] if view.touring else [.0,900.]):
						var at=view.ground(Vector2(x,y))
						var row=at.y+view.view.x
						check(row>Terrain.FAR and row<Terrain.NEAR and absf(at.x+view.line(row))<Terrain.EDGE,"perspective covers all four corners")

func _dual():
	m.mode=1
	m.stage=1
	m._start_match()
	m.action("skip")
	m.sim.waves=false
	var realm=m.world.stage
	var p=m.sim.pilots[0]
	var right=m.sim.pilots[1]
	var expected=Vector2(400,710)
	var locked=realm.camera.transform
	var lens=realm.camera.size
	var width=m.world.actors[0].scale
	for n in 206:
		var a=Vector2(1. if (n/17)%2==0 else -1.,-.44).normalized()
		var b=Vector2(-a.x,.0)
		expected=(expected+R.SPEED[p.hero]*D.STEP*a).clamp(Vector2(46,143),Vector2(754,825))
		m.sim.advance([cmd(a),cmd(b)])
		check(expected.distance_to(p.pos)<.002,"movement unchanged")
		if n%5:continue
		m.world.present(D.STEP*5.)
		check(realm.camera.transform==locked and realm.camera.size==lens,"static battle camera")
		for air in realm.streams:
			check(air.drawn<=air.COUNT+air.DEPTH,"bounded combat particles")
			if n>=30:check(air.visible and air.passing>12 and air.shed>6,"both pilots trail wind")
		var actor=m.world.actors[0]
		check(actor.scale.is_equal_approx(width),"fixed fighter scale across battle")
		check(realm.street.live[0]>0 and realm.street.live[1]>0,"both views show the waterfront")
		var pos=actor.transform*(actor.pivot.transform*Vector3.UP*1.1)
		var projected=Vector2(pos.x*100.+800.,450.+70.710678*(pos.z-pos.y))
		check(projected.distance_to(p.pos)<D.HURT_RADIUS,"turned silhouette covers the core")
		var probe=D.Piece.new(300,0,D.BOLT,p.pos)
		probe.radius=9.
		check(D.contact(p,probe),"collides at centre regardless of height")
		probe.pos.x+=D.HURT_RADIUS+probe.radius+.1
		check(not D.contact(p,probe),"outside original radius")
		check(not m.sim.touring and p.course.y*right.course.y<=.0,"independent turn")
		var other=realm.courses[1].view
		p.move=Vector2.LEFT
		realm.follow(p,m.sim.tick,false,false,.0)
		check(other==realm.courses[1].view,"left cannot move the other view")
		var before=_capture(m.sim)
		m.world.present(0.)
		check(_capture(m.sim)==before,"render never advances controls")
	check(m.sim.pieces.is_empty() and p.hp==5 and p.score==0,"no combat items")
	m.menu()

func _pass(level:int):
	# The same low approach exercises all four environments through the
	# real presentation path. Let the wakes dissipate before checking altitude.
	var stage=m.world.stage
	var props=stage.foreground
	var trail=stage.wakes[0]
	var route=stage.courses[0]
	var bird=.0
	var ribbon=.0
	var gust=.0
	var light=.0
	var mist=0
	var leaves=0
	var water=0
	var ripples=0
	var wet_level=.0
	var leaf_level=.0
	var air=stage.streams[0]
	var lens=stage.camera.transform
	var width=stage.camera.size
	var peak=0
	var vents=0
	var reflected=.0
	var body_size=m.world.actors[0].scale
	for k in 858:
		var x=.0 if k<123 else (-.81 if k<174 else (.91 if k<266 else .0))
		m.sim.advance([cmd(Vector2(x,.0)),cmd()])
		if k%6!=5:continue
		m.world.present(.1)
		m.audio.present(.1,m)
		check(stage.camera.transform==lens and stage.camera.size==width,"fixed solo lens")
		check(m.world.actors[0].scale.is_equal_approx(body_size),"rider never shrinks during a dive")
		check(not stage.streams[1].visible and stage.streams[1].drawn==0,"solo particles stay local")
		check(air.visible and air.passing>12 and air.shed>0 and air.drawn<=air.COUNT+air.DEPTH,"fast and trailing particles coexist")
		peak=maxi(peak,air.drawn)
		if level==3:
			vents=maxi(vents,trail.vent_count)
			reflected=maxf(reflected,trail.firelight.w)
			check(props.links.size()==4 and props.links[0].w>0 and props.links[2].w==0,"local chain shadows")
			for link in props.props:
				if link.visible:check(link.basis.y.normalized().dot(Vector3.UP)>.999,"chain hangs with gravity")
		bird=maxf(bird,props.startled.x)
		ribbon=maxf(ribbon,props.ribbons.x)
		gust=maxf(gust,route.activity.z)
		light=maxf(light,route.reflection.w)
		wet_level=maxf(wet_level,m.audio.airflows[0].levels.y)
		leaf_level=maxf(leaf_level,m.audio.airflows[0].levels.z)
		mist=maxi(mist,trail.mist_count)
		leaves=maxi(leaves,trail.leaf_count)
		water=maxi(water,trail.water_count)
		ripples=maxi(ripples,trail.ring_count)
		if level==1:check(stage.street.live[0]>0 and stage.street.live[1]==0,"only the occupied street draws")
		if k>425 and route.altitude>.91 and trail.water_count==0 and trail.ring_count==0 and trail.leaf_count<=36:break
	check(stage.courses[1].count==0 and not stage.wakes[1].visible,"unoccupied shore")
	check(route.altitude>.91 and route.force[0]<.001,"no high altitude wake")
	check(trail.water_count==0 and trail.ring_count==0 and trail.leaf_count<=36,"lift dissipates")
	if level!=1:
		check(water==0 and ripples==0 and wet_level==.0 and light==.0,"no water or lamp in dry arena")
	match level:
		0:check(bird>.18 and mist>5 and leaves==0,"egrets scatter in the cloud wake")
		1:check(light>.05 and water>9 and ripples>1 and wet_level>.18,"lamplight, wake and river sound")
		2:check(gust>.14 and leaves>42 and leaf_level>.23,"moving boughs and falling leaves")
		3:
			check(ribbon>.16 and mist>12 and leaves>3,"silk streamers and hot cinders")
			check(vents>=2 and reflected>.014,"anchored lava pools illuminate the near pilot")
	print("Low pass ",level," bird ",bird," ribbon ",ribbon," gust ",gust," light ",light," foam ",mist," leaves ",leaves," river ",water," air ",peak," vents ",vents," reflection ",reflected," sound ",wet_level," / ",leaf_level)

func _tour():
	m.mode=1
	m.stage=1
	m.left=1
	m.right=0
	m.selecting=1
	m._key(KEY_F5)
	check(m.touring and m.sim.practice and m.sim.touring and m.left==0,"F5 honours current selection")
	var sim=m.sim
	check(not sim.waves and m.mode==3 and sim.passive and m.tape==null,"no shots, AI or replay")
	for clip in [Air.WIND,Air.WATER,Air.LEAVES]:
		check(clip.loop_mode==AudioStreamWAV.LOOP_FORWARD and clip.mix_rate==32000,"seamless motion foley")
	check(Air.CLASP.loop_mode==AudioStreamWAV.LOOP_DISABLED,"clasp is one impact")
	check(m.world.stage.camera.size<4.5,"wide solo view")
	var lamp_peak=.0
	var drops=0
	var rings=0
	var neutral=sim.pilots[0].pos
	Input.action_press("p1_shoot")
	for k in 180:
		check(sim.pilots[0].pos==neutral,"no movement required to skim")
		m.pending_bomb[0]=true
		m._step()
		if k%4:continue
		m.world.present(D.STEP*4.)
		m.audio.present(D.STEP*4.,m)
		var stage=m.world.stage
		var wake=stage.wakes[0]
		drops=maxi(drops,wake.water_count)
		rings=maxi(rings,wake.ring_count)
		for j in 4:lamp_peak=maxf(lamp_peak,absf(stage.foreground.swings[j]))
		check(not stage.wakes[1].visible and not m.world.actors[1].visible,"single lane")
		check(wake.mist_count<=wake.SPRAY and wake.leaf_count<=wake.LEAVES,"bounded batches")
	Input.action_release("p1_shoot")
	check(sim.pilots[0].course.w<.114,"level stick automatically reaches water")
	check(drops>9 and rings>1,"real spray and landing ripples")
	check(lamp_peak>.16,"actual lantern responds")
	check(sim.pieces.is_empty() and sim.pilots[0].bombs_cast==0,"cannot shoot or spend a bomb in F5")
	check(m.audio.airflows[0].active and not m.audio.airflows[1].active,"only the visible rider makes sound")
	m._key(KEY_P)
	m._process(.05)
	var tick=sim.tick
	m._process(.08)
	check(m.audio.paused and sim.tick==tick,"pause freezes flight")
	m._key(KEY_P)
	m._process(.045)
	check(not m.audio.paused and sim.tick>tick,"resume")
	m.action("fx0")
	check(m.audio.active_empty() and m.audio.airflows[0].levels==Vector3.ZERO,"mute clears wind and water")
	m.action("fx7")
	m._key(KEY_H)
	check(m.clear_sky,"hide pilot controls")
	m._key(KEY_H)
	m._key(KEY_E)
	check(m.left==1 and m.touring,"next character")
	m._key(KEY_Q)
	for j in 4:
		m._key(KEY_1+j)
		check(m.live_stage==j and m.touring,"change arena")
		_pass(j)
		var start=m.sim.pilots[0].pos
		var fixed=m.world.stage.camera.transform
		var full=m.world.stage.streams[0].drawn
		m.action("lowfx")
		m._press(14,Vector2(517,317),true)
		m._drag(14,Vector2(557,263),Vector2.ZERO)
		for f in 66:m._step()
		m.world.present(.11)
		var pilot=m.sim.pilots[0]
		check(pilot.course.y>.2 and pilot.pos.x>start.x and pilot.pos.y<start.y,"drag moves within plane")
		check(m.world.stage.courses[0].soft and m.world.stage.camera.transform==fixed,"drag cannot pan the lens")
		var thin=m.world.stage.streams[0].drawn
		check(thin>0 and thin<full,"reduced effects retain a quieter sense of speed")
		m._press(14,Vector2.ZERO,false)
		m.action("lowfx")
	var seen=[]
	for i in 6:
		m._key(KEY_E)
		seen.append(m.sim.pilots[0].hero)
		for n in 144:m.sim.advance([cmd(Vector2(-.6,-.8)),cmd()])
		m.world.present(.1)
		var actor=m.world.actors[0]
		check(actor.hero==m.left and actor.pivot.transform.is_finite(),"flight pose "+str(i))
		check(m.world.stage.streams[0].shed>6,"trailing air "+str(i))
		check(m.world.stage.courses[0].force[0]>.9 and m.world.stage.courses[1].count==0,"solo downwash "+str(i))
		check(m.sim.pilots[0].pos.x>110. and m.sim.pilots[0].pos.y>386.,"pilot remains in shot")
	check(seen==[1,2,3,4,5,0],"all six pilots")
	m._write_profile()
	check(m.saved.get_value("local","mode")==1 and m.saved.get_value("local","stage")==1 and m.saved.get_value("local","left")==1,"profile preserved")
	m._key(KEY_ESCAPE)
	check(m.screen=="menu" and not m.touring and m.left==1 and m.right==0 and m.stage==1 and m.mode==1 and m.selecting==1,"return to lineup")
	check(m.audio.active_empty(),"return silences flight")
	print("Peak live lamp ",lamp_peak," drops ",drops," rings ",rings)

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	_shape()
	_itinerary()
	_waterfront()
	_coverage()
	_perspective()
	_basalt()
	_steering()
	_replay()
	_cache()
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	_dual()
	_tour()
	m.audio.silence()
	# Let the audio thread release streams even during an uncapped run.
	var deadline=Time.get_ticks_msec()+290
	while Time.get_ticks_msec()<deadline:await process_frame
	m.free()
	await process_frame
	print("Flight checks ",tests," failures ",errors," max projection drift ",max_drift)
	quit(int(errors>0))
