extends SceneTree
## Exercise real menu actions, repeated serves and the lane wind players.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
var errors=0
var tests=0
var m
var ranks=[]
var normals=[]
var hurt=[]
var camera=false

func _initialize():go.call_deferred()
func check(ok,label):
	tests+=1
	if not ok:
		if errors<14:printerr("FAIL ",label)
		errors+=1

func draw(name=""):
	m.ui.queue_redraw()
	await process_frame
	await process_frame
	if camera and not name.is_empty():
		await RenderingServer.frame_post_draw
		var args=OS.get_cmdline_user_args()
		var folder=ProjectSettings.globalize_path(args[args.find("--out")+1] if args.has("--out") else "res://.rift-work/pressure")
		if DirAccess.make_dir_recursive_absolute(folder)!=OK or root.get_texture().get_image().save_png(folder.path_join(name+".png"))!=OK:
			printerr("FAIL camera ",name)
			errors+=1

func hit(id):
	for h in m.ui.hits:
		if h[0]==id:return h[1].get_center()
	return Vector2(-100.,-100.)

func click(id):
	var pt=hit(id)
	check(pt.x>0. and m.ui.hit_at(pt)==id,"can click "+id)
	m._press(98,pt,true)
	m._press(98,pt,false)
	await draw()

func record(k,lane,point,info):
	if k==&"reflect":
		check(info.hero==m.sim.pilots[lane].hero and info.target==1-lane,"event names the actual striker and receiving lane")
		ranks.append([lane,info.rally,info.pursuit])
	if k==&"send" and info.kind==D.ORB:normals.append([lane,m.sim.tick])
	if k==&"hurt":hurt.append(lane)

func log_events():
	ranks.clear()
	normals.clear()
	hurt.clear()
	m.sim.cue.connect(record)

func advance(n):
	for i in n:m._process(D.STEP)

func check_header():
	for i in 2:
		var rect=m.ui._bomb_bounds(i)
		check(rect.end.y<=m.ui.HUD_FOOT and rect.size.y>=48 and rect.size.x>=90,"compact talismans, large input target")
		check(m.ui.hit_at(rect.get_center())==("bomb0" if i==0 else ""),"single-player input ownership")
		check(m.ui.hit_at(Vector2(rect.get_center().x,D.SKY))=="","first playable row clear")

func pass_game():
	m.action("pick0")
	m.right=1
	m.mode=2
	m.stage=1
	m.level=2
	m.action("help")
	await draw("guide")
	await click("fire_drill")
	m.fade=.0
	log_events()
	check(m.fire_drill==1 and m.mode==3 and m.sim.practice and not m.sim.waves and not m.sim.passive,"fire-only practice")
	check_header()
	check(m.screen=="battle" and m.tape==null,"no records")
	check(m.audio.approaches.size()==2,"pooled lanes")
	var max_gains=Vector2.ZERO
	var paused=false
	for tick in 957:
		advance(1)
		for i in 2:
			var slot=m.audio.approaches[i]
			max_gains[i]=maxf(max_gains[i],slot.gain)
			if slot.gain>.048 and not paused:
				check(slot.player.playing and m.sim.pilots[i].hp==5,"rising wind")
				m.action("pause")
				var at=m.sim.tick
				var val=slot.gain
				advance(9)
				check(at==m.sim.tick and slot.player.stream_paused and slot.gain==val,"pause freezes wind")
				m.action("resume")
				advance(1)
				check(not slot.player.stream_paused,"resume wind")
				paused=true
		if camera and tick<470:
			for ball in m.sim.pieces:
				if ball.kind==D.RETURN and ball.transit<=0 and ball.rally>=2 and ball.flash>.09 and ball.shots_left(m.sim.pilots[ball.side].hero)==1:
					await draw("ready-"+str(ball.rally))
		if camera and tick in [25,80,131,188,244,321,375,416]:await draw("drill-"+str(tick))
	check(paused and max_gains.x>.09 and max_gains.y>.09,"both lanes audible")
	check(ranks.slice(0,4)==[[1,1,false],[0,2,false],[1,3,false],[0,3,true]],"first exchange completes in actual drill")
	check(normals.size()>=2 and normals[0][0]==0 and normals[1][0]==1,"alternate server after resolution")
	check(ranks.slice(4,8)==[[0,1,false],[1,2,false],[0,3,false],[1,3,true]],"reverse exchange finishes as the rival's weapon")
	print("Exchange ",ranks," normal ",normals," impacts ",hurt," peak ",max_gains)
	m._key(KEY_F4)
	check(m.sim.tick==0 and m.fire_drill==1,"restart")
	m._key(KEY_Q)
	check(m.left==5 and m.fire_drill==1,"change pilot")
	m._key(KEY_E)
	m._key(KEY_T)
	check(not m.sim.passive and m.left==0,"no inactive dummy")
	m._write_profile()
	check(m.saved.get_value("local","mode")==2 and m.saved.get_value("local","right")==1,"preserve setup")
	m._key(KEY_2)
	log_events()
	advance(109)
	await draw("flanks")
	check(m.fire_drill==2 and normals==[[1,30],[1,39],[1,48]],"three serves in formation")
	check(hit("auto1").x>0 and hit("menu").x>0,"drill controls")
	await click("auto3")
	log_events()
	advance(168)
	await draw("crowd")
	check(m.fire_drill==3 and normals.size()==9,"three groups of three")
	check(m.sim.pilots[0].hp==5 and m.sim.pilots[1].hp==5,"practice stays alive")
	await click("auto4")
	check(m.fire_drill==4 and m.choice_rank==2,"two-bead decision first")
	log_events()
	Input.action_press("p1_shoot")
	advance(97)
	await draw("hold")
	Input.action_press("p1_left")
	advance(16)
	Input.action_release("p1_left")
	advance(86)
	check(hurt.is_empty() and ranks.is_empty() and m.choice_rank==3,"let two beads pass without offering the rival a finish")
	Input.action_press("p1_right")
	advance(16)
	Input.action_release("p1_right")
	Input.action_release("p1_shoot")
	advance(101)
	await draw("claim")
	advance(56)
	check(ranks==[[0,3,true]] and m.sim.pilots[0].conversions==1 and m.sim.pilots[0].returns==0,"convert three beads after a deliberate skip")
	print("Choice ",ranks," damage ",hurt)
	m._key(KEY_4)
	log_events()
	advance(285)
	check(ranks==[[0,3,false],[1,3,true]] and m.sim.pilots[1].conversions==1,"firing at the gold return gives the rival the last hit")
	m.audio.mix(.6,0.,.5)
	check(m.audio.active_empty(),"mute clears flights and wind")
	for slot in m.audio.approaches:check(not slot.player.playing,"wind muted")
	m.audio.mix(.6,.7,.6)
	m._key(KEY_ESCAPE)
	check(m.mode==2 and m.stage==1 and m.level==2 and m.fire_drill==0 and m.screen=="menu" and m.preview_choices.is_empty(),"restore menu")
	check(m.audio.active_empty(),"leave drill")
	m.touch_ui=true
	m.auto_fire=false
	m._key(KEY_F4)
	log_events()
	advance(45)
	await draw("touch")
	check(m.fire_drill==1 and hit("auto1").x>0 and hit("shoot").x>0 and hit("menu").x>0,"touch modes")
	var shot=hit("shoot")
	m._press(0,shot,true)
	advance(381)
	m._press(0,shot,false)
	check(ranks.slice(0,4)==[[1,1,false],[0,2,false],[1,3,false],[0,3,true]],"hold touch to parry")
	await draw()
	await click("menu")
	check(m.mode==2 and m.fire_drill==0 and not m.auto_fire,"manual remains manual")
	m.auto_fire=true
	m._key(KEY_F4)
	await draw()
	await click("auto4")
	m._press(34,hit("hold_fire"),true)
	advance(99)
	check(hit("hold_fire").x>0 and not m.triggers.is_empty(),"hold fire on touch in the decision exercise")
	m._press(34,Vector2.ZERO,false)
	m._key(KEY_ESCAPE)
	m.touch_ui=false
	m.auto_fire=false
	m._key(KEY_F3)
	check(m.showing_ultimate and m.fire_drill==0 and m.sim.passive,"F3 independent")
	m._key(KEY_ESCAPE)
	m._key(KEY_F2)
	check(m.spectator and m.fire_drill==0 and m.sim.waves and not m.guest.read_returns and not m.bot.read_returns,"fixed demonstration keeps rehearsed input")
	m.action("menu")

func go():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	camera=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--shots")
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.fade=.0
	await draw()
	await pass_game()
	m.audio.silence()
	await create_timer(.28).timeout
	m.free()
	await process_frame
	print("Fire drill ",tests," checks, ",errors," errors")
	quit(1 if errors else 0)
