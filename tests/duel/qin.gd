extends SceneTree
## Godot --headless --script tests/duel/qin.gd -- --test
## Check the deformed distal bones independently of the requested IK targets.
const Actor=preload("res://rift/presentation/fighter.gd")
const Game=preload("res://rift/Rift.tscn")
const Study=preload("res://rift/presentation/study.gd")
const Musician=Actor.QinPlayer
const D=Musician.D
const R=Musician.R
var checks=0
var failed=0
var bend=.0
var drift=.0
var frames=0
var strums=[]
var solved=0
var peak=.0
var hem_probes=[]

func check(ok,label):
	checks+=1
	if not ok:
		failed+=1
		if failed<12:printerr("FAIL ",label)

func _initialize():run.call_deferred()

func tip(a,side:String,k:int):
	var end=side+"F"+str(k)+"_2"
	var prev=side+"F"+str(k)+"_1"
	var forward=a.rest[prev].origin.direction_to(a.rest[end].origin)
	var bone=a.rig.get_bone_global_pose(a.index[end])
	var dir=bone.basis*a.rest[end].basis.inverse()*forward
	return bone.origin+dir*Musician.TIP_LENGTH[k]-Vector3.UP*.002

# Sample the actual lowest embroidered point and binding cord of each
# free panel. Transform the imported skin weights just as the renderer does.
func find_hem(a):
	for label in ["Costume0","Seated"]:
		var part=a.body.find_child(label,true,false)
		var skin:Skin=part.skin
		var data=part.mesh.surface_get_arrays(0)
		var pts:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var ids:PackedInt32Array=data[Mesh.ARRAY_BONES]
		var w:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
		var tips={}
		for i in pts.size():
			var name=skin.get_bind_name(ids[4*i])
			if name not in [&"KneeHem",&"Train",&"LeftHem",&"RightHem"]:continue
			if not tips.has(name) or pts[i].y<pts[tips[name]].y:tips[name]=i
		check(tips.size()==4,[label,"unbound hem",tips.keys()])
		for key in tips:
			var vertex=tips[key]
			var bindings=[]
			for j in range(4*vertex,4*vertex+4):
				if w[j]<.00001:continue
				var bone=a.index[skin.get_bind_name(ids[j])]
				bindings.append([bone,skin.get_bind_pose(ids[j])*pts[vertex],w[j]])
			hem_probes.append({"key":key,"bindings":bindings,"rest":pts[vertex],"motion":.0})

func constraints(a,where,absolute=true):
	var m=a.qin_player
	frames+=1
	for probe in hem_probes:
		var q=Vector3.ZERO
		for bind in probe.bindings:
			q+=(a.rig.get_bone_global_pose(bind[0])*bind[1])*bind[2]
		var reach=Vector2(q.x/.429,(q.z-.125)/.333)
		check(q.is_finite() and (q.y>.774 or reach.length()>1.),[where,probe.key,"inside seat",q])
		probe.motion=maxf(probe.motion,q.distance_to(probe.rest))
	check(a.prop.get_parent()==a.body.get_parent() and a.prop.position==Musician.TABLE,"qin moved off pads")
	check(a.prop.basis.is_equal_approx(Basis.IDENTITY),"qin rocked relative to knees")
	for i in 2:
		var side=Musician.SIDES[i]
		var d=1. if i else -1.
		check(d*a.place(side+"Foot").x<-.08 and d*a.place(side+"Shin").x>.31,"legs uncrossed")
		var w=a.place(side+"Hand")
		var palm=(a.place(side+"F2_0")-w).normalized()
		var arm=a.place(side+"ForeArm").direction_to(w)
		var degrees=rad_to_deg(palm.angle_to(arm))
		bend=maxf(bend,degrees)
		check(degrees<54.,[where,side,"wrist",degrees])
		var point=tip(a,side,Musician.PRESS if i else Musician.PLUCK)
		var error=m.targets[i].distance_to(point)
		check(point.is_finite(),[where,side])
		peak=maxf(peak,error)
		if absolute:
			drift=maxf(drift,error)
			check(error<.00011,[where,side,"tip error",error])
		for k in 5:
			var end=tip(a,side,k)
			var dz=end.z-Musician.TABLE.z
			var top=Musician.TABLE.y-.0116-.016*(dz/.111)*(dz/.111)
			if absf(dz)<.107:check(end.y>top-.00075,[where,side,k,"below lacquer",end.y-top])

func take_tests():
	var s=Study.new(1,R.QIN)
	root.add_child(s)
	var a=s.actor
	find_hem(a)
	check(a.rig.get_bone_count()>=64,"missing finger, knee or cloth bones")
	check(a.qin_player.lacquer!=null,"string material")
	for clip in 6:
		s.select(clip)
		var low=10.
		var high=-10.
		var start_pose=[]
		for i in a.rig.get_bone_count():start_pose.append(a.rig.get_bone_global_pose(i))
		for f in ceili(s.duration/D.STEP):
			s.seek(f*D.STEP)
			constraints(a,[clip,f])
			var x=tip(a,"Left",3).x
			low=minf(low,x)
			high=maxf(high,x)
		if clip==0:
			for tip_ in hem_probes:
				var limit=.015 if tip_.key==&"KneeHem" else .06
				check(tip_.motion>.001 and tip_.motion<limit,[tip_.key,"idle motion",tip_.motion])
			check(high-low>.121,"left hand never slides")
			for t in Musician.IDLE_NOTES:
				s.seek(t)
				var tip_on_beat=tip(a,"Right",Musician.PLUCK)
				check(tip_on_beat.distance_to(Musician.string_at(tip_on_beat.x,3.))<.0002,[t,"idle finger off string",tip_on_beat])
				check(a.qin_player.note>.99,[t,"missing vibration"])
				s.seek(t+.268)
				check(tip(a,"Right",Musician.PLUCK).y>Musician.TABLE.y+.039,[t,"no follow-through"])
			s.seek(s.duration)
			for k in start_pose.size():
				var r=a.rig.get_bone_global_pose(k)
				check(r.origin.distance_to(start_pose[k].origin)<.0002,[k,"idle seam"])
		if clip==2:
			for i in 3:
				var at=s.marker+D.QIN_INTERVAL*i
				s.seek(at-.005)
				check(not s.effect.orbits[i].visible,"early wave")
				s.seek(at+.00001)
				check(s.effect.orbits[i].visible,"late wave")
				var pt=tip(a,"Right",1)
				var string=Musician.string_at(pt.x,3.-i)
				check(pt.distance_to(string)<.001,[i,"missed string",pt,string])
				check(a.qin_player.note>.9,"no vibration")
		if clip==3:
			var hit=s.marker+D.CONTACT[R.QIN]*D.STEP
			for k in 8:
				s.seek(hit-(7-k)/60.)
				var z=tip(a,"Right",1).z
				if k==0:check(z<.254,"rake starts off the inner string")
				if k==7:check(absf(z-.367)<.00015,"rake ends off the outer string")
	s.free()

func play_tests():
	var a=Actor.new(R.QIN)
	root.add_child(a)
	for trial in 4:
		var game=D.new(R.QIN,R.SWORD,1,1138)
		game.waves=false
		var p=game.pilots[0]
		p.energy=30
		strums.clear()
		game.cue.connect(func(kind,side,_at,info):
			if kind==&"strum" and side==0:strums.append(info.note))
		var let_go=8+78*(trial+1)
		var guard=let_go+51 if trial<3 else 122
		var notes=0
		var foe
		a.reduced=trial%2==1
		for i in guard+144:
			var hold=i>=7 and i<let_go
			var travel=Vector2(cos(i*.065),.54*sin(i*.117)).limit_length()
			if i==guard:
				foe=game.make(0,D.FOE,Vector2(88,346))
				foe.scale_hp(80)
			game.advance([{"hold":hold,"fire":trial%2==0,"bomb":i==guard,"move":travel},{"fire":false}])
			a.glide=Vector3(.13*sin(2.*i*D.STEP),.22,.96)
			a.pose(i*D.STEP,Vector2(-travel.x,travel.y),Actor.focus_for(p),p.cast_age,p.hurt,p.recoil,p.blast_age,D.STEP)
			constraints(a,[trial,i],false)
			if strums.size()>notes:
				var pt=tip(a,"Right",1)
				var string=Musician.string_at(pt.x,3.-strums[notes])
				check(pt.distance_to(string)<.001, [trial,notes,p.cast_age,"strum",pt,string])
				notes+=1
				solved+=1
			if i==guard+D.CONTACT[R.QIN]-1:check(not foe.dead,"premature clear")
			if i==guard+D.CONTACT[R.QIN]:
				check(foe.dead and p.guarded(),"clear or protection missing")
				var hand=tip(a,"Right",1)
				check(hand.distance_to(Musician.string_at(hand.x,.0))<.001,"missed sweep")
		if trial<3:check(notes==3,[trial,notes,"pulses"])
	a.free()

func viewer_tests():
	var m=Game.instantiate()
	root.add_child(m)
	m.set_process_input(false)
	m.set_process(false)
	var a=m.audio
	var args=OS.get_cmdline_user_args()
	if args.has("--qin") and args.has("--study"):
		check(m.quiet_test and m.screen=="study" and m.world.hero==R.QIN and m.world.take==0,"no-save startup")
	m.menu()
	m._pick(R.QIN)
	m.world.demo_age=10.
	m.world.rest_mix=1.
	for at in Musician.IDLE_NOTES:
		m.world.rest_age=at-.01
		var n=a.head
		m._process(D.STEP)
		check(a.head==(n+1)%a.voices.size() and a.voices[n].stream==a.BANK.pluck,[at,"menu note"])
		m._process(D.STEP)
		check(a.head==(n+1)%a.voices.size(),[at,"duplicate menu note"])
	m._key(KEY_V)
	var s=m.world
	m._key(KEY_Q)
	check(s.view==s.HANDS and s.lens_count()==5,"qin detail lens")
	m._key(KEY_D)
	check(s.hero!=R.QIN and s.view==0 and s.lens_count()==4,"invalid lens after switching")
	m._key(KEY_A)
	m._key(KEY_Q)
	m.action("take0")
	for r in s.SPEEDS.size():
		s.rate=r
		for at in Musician.IDLE_NOTES:
			s.playing=false
			s.seek(at)
			var n=a.head
			for i in 4:m._process(D.STEP)
			m._key(KEY_LEFT)
			m._key(KEY_RIGHT)
			m._process(D.STEP)
			check(a.head==n,"silent scrubbing")
			s.seek(at-D.STEP*.5*s.SPEEDS[r])
			s.playing=true
			m._process(D.STEP)
			check(a.head==(n+1)%a.voices.size() and a.voices[n].stream==a.BANK.pluck,[r,at,"study note"])
			m._process(D.STEP)
			check(a.head==(n+1)%a.voices.size(),[r,at,"duplicate study note"])
		m.action("take2")
		s.seek(s.marker-D.STEP*.5*s.SPEEDS[r])
		var n=a.head
		var count=0
		while s.time<s.marker+.44:
			m._process(D.STEP)
			if a.head==n:continue
			var when=s.marker+count*D.QIN_INTERVAL
			check(absf(s.time-when)<D.STEP*s.SPEEDS[r]+.0001,[r,count,s.time,when,"audition audio drift"])
			check(a.voices[n].stream==a.BANK["art5" if count==0 else "pluck"],[count,"wrong note"])
			count+=1
			n=a.head
		check(count==3,[r,"missing preview pluck"])
		a.rewind()
		s.seek(s.marker+2.*D.QIN_INTERVAL-D.STEP*.5*s.SPEEDS[r])
		n=a.head
		m._process(D.STEP)
		check(a.head!=n and a.voices[n].stream==a.BANK.pluck and is_equal_approx(a.voices[n].pitch_scale,1.5),"resume before last pluck")
		m.action("take0")
	m.action("fx0")
	var muted=a.head
	s.seek(Musician.IDLE_NOTES[0]-.002)
	m._process(D.STEP)
	check(a.head==muted,"muted pluck")
	a.silence()
	# Allow the mixer to release its sample references before shutdown.
	var until=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<until:await process_frame
	m.free()
	await process_frame

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	take_tests()
	play_tests()
	await viewer_tests()
	print("Qin ",checks," checks, ",frames," poses. Max wrist angle ",bend," deg, contact solver error ",drift," m, live tracking ",peak," m. Pulses ",solved,". Failures ",failed)
	quit(1 if failed else 0)
