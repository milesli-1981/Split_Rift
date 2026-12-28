extends SceneTree
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const Bot=preload("res://rift/game/opponent.gd")
func _initialize():go.call_deferred()
func launch(m,side,tier):
	var p=m.sim.pilots[side]
	p.cast_age=.18
	p.charging=false
	p.charge=0.
	m.sim.cast(p,tier)
func go():
	if not OS.get_cmdline_user_args().has("--test"):
		printerr("Run with -- --test")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.rift-work"))
	var m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	var trails=OS.get_cmdline_user_args().has("--trails")
	if trails:m.shot_trails=true
	m.action("mode3")
	m.level=2
	m.left=0
	m.right=1
	var times=[]
	var max_nodes=0
	var max_calls=0
	var max_tris=0
	var max_views=0
	for stage in [0,1,2,3]:
		m.stage=stage
		m.left=[0,2,4,1][stage]
		m.right=[1,3,5,0][stage]
		m.action("start")
		for k in 63:m._process(1./30.)
		m.action("skip")
		m.fade=0
		if trails and not m.world.shot_trails:
			push_error("Shot trails disabled in stage "+str(stage))
			quit(1)
			return
		var l=Bot.new(731,1)
		m.bot=Bot.new(15,2)
		m.sim.rng.seed=8364
		var begin=Time.get_ticks_usec()
		for i in 246:
			var t=Time.get_ticks_usec()
			if i in [37,136]:launch(m,0,3)
			if i in [74,168]:launch(m,1,2)
			for j in 2:
				m.sim.advance([l.command(m.sim,m.sim.pilots[0]),m.bot.command(m.sim,m.sim.pilots[1])])
			m.world.present(1./30)
			m.ui.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			if i>=21:times.append(float(Time.get_ticks_usec()-t)/1000.)
			if i in [68,86,128,173,224]:
				root.get_texture().get_image().save_png("res://.rift-work/stress%d_%d.png"%[stage,i])
			max_calls=maxi(max_calls,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			max_tris=maxi(max_tris,Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			max_nodes=maxi(max_nodes,Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			max_views=maxi(max_views,m.world.views.size())
		print("Stage ",stage," duration ",(Time.get_ticks_usec()-begin)*.000001,"s")
	times.sort()
	print("draws ",max_calls," tris ",max_tris," nodes ",max_nodes," visible ",max_views)
	print("Median frame ms ",times[times.size()/2]," p90 ",times[times.size()*9/10]," p99 ",times[times.size()*99/100]," worst ",times[-1])
	m.audio.silence()
	# The mixer is on a real-time clock, even under a fixed-frame capture.
	var end=Time.get_ticks_msec()+408
	while Time.get_ticks_msec()<end:await process_frame
	m.free()
	await process_frame
	quit()
