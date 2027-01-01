extends SceneTree
const Duel=preload("res://rift/game/duel.gd")
const Scene=preload("res://rift/Rift.tscn")
var failed=0
var checks=0
var m
func _initialize():play.call_deferred()
func require(test,what):
	checks+=1
	if not test:
		failed+=1
		printerr("FAIL: ",what)
func push(key,on=true):
	var event=InputEventKey.new()
	event.device=0
	event.keycode=key
	event.physical_keycode=key
	event.pressed=on
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func tap(key):
	push(key)
	push(key,false)
func advance(t):
	for i in t:m._process(1./60.)
func fly():
	tap(KEY_1)
	tap(KEY_F5)
	tap(KEY_2)
	advance(12)
	require(m.touring and m.live_stage==1,"F5 then 2")
	var p=m.sim.pilots[0]
	var camera=m.world.stage.camera
	var fixed=camera.transform
	var lens=camera.size
	var start=p.pos
	advance(132)
	require(p.pos==start and p.course.w<.12 and m.world.stage.wakes[0].water_count>3,"hands off skim over the river")
	push(KEY_W)
	push(KEY_A)
	advance(82)
	require(p.pos.x<200. and p.pos.y<450. and p.course.y<-.6,"diagonal travel")
	push(KEY_A,false)
	push(KEY_W,false)
	advance(96)
	require(p.pos.x<200. and absf(p.course.y)<.01 and p.cruise.length()<.01,"stay on chosen side after coasting")
	for i in 525:
		if p.course.w>.91 and m.world.stage.wakes[0].water_count==0:break
		advance(1)
	require(p.course.w>.91 and m.world.stage.wakes[0].water_count==0,"hands off climb")
	push(KEY_RIGHT)
	advance(139)
	require(p.pos.x>575. and p.course.y>.95,"turn with arrows")
	push(KEY_RIGHT,false)
	push(KEY_S)
	advance(98)
	var untouched=Duel.Pilot.new(0,p.hero,m.sim.sim_seed)
	for j in p.flight_ticks:untouched.fly()
	require(p.pos.y>590. and p.course.w==untouched.course.w,"down arrow does not change altitude")
	push(KEY_S,false)
	require(camera.transform==fixed and camera.size==lens,"fixed camera across reversals")
	tap(KEY_H)
	require(m.clear_sky,"hide flight controls")
	tap(KEY_P)
	var paused_at=m.sim.tick
	advance(10)
	require(m.modal=="pause" and m.sim.tick==paused_at,"pause with P")
	tap(KEY_P)
	advance(10)
	require(m.modal=="" and m.sim.tick>paused_at,"resume with P")
	tap(KEY_E)
	require(m.sim.pilots[0].hero==1,"cycle pilot")
	tap(KEY_Q)
	require(m.sim.pilots[0].hero==0,"cycle back")
	advance(18)
	tap(KEY_R)
	require(m.touring and m.sim.tick<2,"retry flight")
	tap(KEY_ESCAPE)
	require(not m.touring and m.screen=="menu" and m.left==0,"flight restores the menu")

func play():
	if not OS.get_cmdline_user_args().has("--test"):
		printerr("Use -- --test")
		quit(1)
		return
	m=Scene.instantiate()
	root.add_child(m)
	m.set_process(false)
	await process_frame
	fly()
	tap(KEY_S)
	tap(KEY_1)
	tap(KEY_ENTER)
	tap(KEY_4)
	tap(KEY_F2)
	require(m.screen=="intro" and m.spectator and m.sim.sim_seed==623,"showcase starts from menu")
	require(m.left==0 and m.right==1 and m.stage==1 and m.level==2,"showcase match")
	m._write_profile()
	require(m.saved.get_value("local","mode")==1 and m.saved.get_value("local","right")==3,"showcase preserves profile")
	tap(KEY_ENTER)
	advance(258)
	require(m.sim.pilots[0].casts>0 and m.sim.tick==258,"opening sword volley")
	# Run real exhibition commands through both sword speeds. Changing
	# bomb resolution can end the fight before the promised comparison.
	var speeds={}
	var swept=[]
	var heat=[]
	var rain=[]
	var listen=func(kind,side,_where,data):
		if kind==&"reflect":heat.append([side,m.sim.tick])
		if kind==&"sweep" and [side,m.sim.tick] in heat:swept.append(m.sim.tick)
		if kind==&"volley" and data.style==Duel.R.SWORD:rain.append(m.sim.tick)
	m.sim.cue.connect(listen)
	while m.sim.tick<1650 and m.sim.outcome<0:
		m._step()
		for q in m.sim.pieces:
			if q.kind==Duel.EXTRA and q.style==Duel.R.SWORD and q.variant!=0 and q.age>=.4 and q.transit<=0.:
				speeds[roundi(q.sword_rate*10.)]=true
	m.sim.cue.disconnect(listen)
	require(speeds.has(10) and speeds.has(13) and not rain.is_empty(),"normal and boosted swords, peak volley")
	require(not swept.is_empty() and m.sim.pilots[0].conversions>0 and m.sim.pilots[1].conversions>0,"sweep reflects, both convert")
	require(m.sim.pilots[0].bombs_cast>0 and m.sim.pilots[1].bombs_cast>0,"both panic keys")
	tap(KEY_ESCAPE)
	m.action("menu")
	require(m.screen=="menu" and m.mode==1 and m.selecting==1 and m.world.hero==3,"return to second player")
	require(m.replay_ticket==-1 and not m.spectator and m.preview_choices.is_empty(),"normal games independent of showcase")
	tap(KEY_2)
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	await process_frame
	require(m.mode==1 and m.screen=="battle","local from menu")
	if m.sim==null:
		quit(2)
		return
	m.sim.waves=false
	var a=m.sim.pilots[0]
	var b=m.sim.pilots[1]
	require(a.hero==0 and b.hero==1,"players selected")
	for k in [KEY_D,KEY_K,KEY_SPACE,KEY_U]:push(k)
	advance(12)
	require(a.pos.x>400 and a.pos.y==710 and b.pos.y>710 and b.pos.x==400,"separate axes")
	require(a.bombs==2 and b.bombs==2,"no K bomb")
	require(a.charging and b.charging,"simultaneous charge")
	for k in [KEY_D,KEY_K]:push(k,false)
	advance(71)
	require(a.tier==1 and b.tier==1,"both tiers")
	push(KEY_SPACE,false)
	advance(2)
	require(a.casts==1 and b.casts==0 and b.charging,"first release only")
	push(KEY_U,false)
	advance(21)
	require(a.casts==1 and b.casts==1,"both casts")
	tap(KEY_O)
	advance(2)
	require(a.bombs==2 and b.bombs==1 and b.immune>0,"second blast only")
	tap(KEY_X)
	advance(2)
	require(a.bombs==1 and a.immune>0 and b.bombs==1,"first blast only")
	var pos=a.pos
	push(KEY_LEFT)
	push(KEY_I)
	advance(8)
	push(KEY_LEFT,false)
	push(KEY_I,false)
	require(a.pos.x<pos.x and b.pos.y<799,"alternative arrows")
	tap(KEY_ESCAPE)
	var now=m.sim.tick
	advance(16)
	require(m.modal=="pause" and m.sim.tick==now,"pause freezes time")
	tap(KEY_ESCAPE)
	push(KEY_Z)
	advance(40)
	require(a.charging and not b.charging,"alternate charge")
	push(KEY_Z,false)
	advance(6)
	require(a.casts==1,"cancel partial charge")
	print("Keyboard checks ",checks," failures ",failed," final pilot positions ",a.pos," / ",b.pos)
	m.audio.silence()
	var deadline=Time.get_ticks_msec()+320
	while Time.get_ticks_msec()<deadline:await process_frame
	m.queue_free()
	await process_frame
	quit(1 if failed else 0)
