extends SceneTree
## Run against a local guest arena with -- --test [--port=9120].
const Online=preload("res://rift/network/online.gd")
const D=preload("res://rift/game/duel.gd")
var url="ws://127.0.0.1:9120"
var a
var b
var deadline
var app
var failed=false
var relay=false
var private_only=false

func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg=="--relay":relay=true
		if arg=="--private-config":private_only=true
		if arg.begins_with("--port="):url="ws://127.0.0.1:"+arg.trim_prefix("--port=")
	Engine.max_fps=120
	run.call_deferred()

func check(ok,why):
	if not ok and not failed:
		failed=true
		printerr("FAIL ",why," ",a.state," ",a.note," ",b.state," ",b.note)
		quit(1)
	return ok

func pair():
	a=Online.new()
	b=Online.new()
	if private_only:
		print("Configured ",a.url," relay=",a.relay)
		if not check(a.relay and b.relay and a.url.begins_with("wss://"),"WSS relay config"):return
	else:
		a.url=url
		b.url=url
		a.relay=relay
		b.relay=relay
	a.auth="guest"
	b.auth="guest"
	deadline=Time.get_ticks_msec()+30000

func wait_for(first,second):
	while a.state!=first or b.state!=second:
		a.poll()
		b.poll()
		if not check((a.state!="error" or first=="error") and (b.state!="error" or second=="error") and Time.get_ticks_msec()<deadline,"await "+first+" "+second):return
		await process_frame

func run():
	pair()
	a.enter("create",0,3)
	await wait_for("waiting","choose")
	if not check(a.code.length()==6,"code"):return
	b.code=a.code
	b.enter("join",1,0)
	await wait_for("matched","matched")
	if not check(a.seat==0 and b.seat==1 and b.match_info.stage==3,"room seats"):return
	a.close()
	await wait_for("matched","error")
	if not check(b.note in [Online.ERRORS.left,Online.ERRORS.lost],"disconnect"):return
	print("Private room, seat order, disconnect OK")
	pair()
	app=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(app)
	app.set_process(false)
	app.set_process_input(false)
	app.action("online")
	app.online=a
	var second=OS.get_cmdline_user_args().has("--second")
	if private_only:
		var host=b if second else a
		var guest=a if second else b
		host.enter("create",4 if second else app.choice(),0 if second else app.stage)
		await wait_for("choose" if second else "waiting","waiting" if second else "choose")
		guest.code=host.code
		guest.enter("join",app.choice() if second else 4,app.stage if second else 0)
	elif second:
		b.enter("quick",4,0)
		await wait_for("choose","waiting")
		app.action("quick")
	else:
		app.action("quick")
		await wait_for("waiting","choose")
		b.enter("quick",4,0)
	await wait_for("matched","matched")
	app._process(.016)
	if not check(app.screen=="intro" and app.mode==1 and app.bot==null,"native intro"):return
	if not check(app.online.seat==int(second),"local seat"):return
	app.action("skip")
	app.action("bomb"+str(app.online.seat))
	if not check(app.pending_bomb[0],"local HUD routes to own input"):return
	var info=b.match_info
	var other=D.new(int(info.heroes[0]),int(info.heroes[1]),1,int(info.seed))
	b.ready()
	deadline=Time.get_ticks_msec()+145000
	var last=0
	var tick_at=0
	while app.screen!="result" or b.state!="done" or a.state!="done":
		var now=Time.get_ticks_msec()
		if now>=tick_at:
			tick_at=now+16
			if app.screen!="result" or a.state=="confirm":app._process(.018)
			b.poll()
			if b.state=="play":
				b.input({"move":Vector2.RIGHT if other.tick<30 else Vector2.ZERO,"fire":true,"hold":other.tick>=40 and other.tick<130,"bomb":other.tick==145,"shake":false})
			while b.state=="play" and not b.pending.is_empty():b.advance(other)
			if not check(a.state!="error" and b.state!="error" and now<deadline,"lockstep"):return
			if other.tick>=last+600:
				last=other.tick
				print("tick ",last," ",Online.W.score(other))
		await process_frame
	if not check(a.state=="done" and b.state=="done" and Online.W.score(other)==Online.W.score(app.sim),"server result"):return
	if not check(app.tape.length()==app.sim.tick and (app.sim.outcome==2 or app.result_side==int(second)),"native result and replay"):return
	print("Online complete ",Online.W.score(other))
	app.action("again")
	if not check(app.screen=="menu" and app.modal=="online","back to matchmaking"):return
	app.action("back")
	app.queue_free()
	app=null
	a=null
	b=null
	for i in 4:await process_frame
	quit()
