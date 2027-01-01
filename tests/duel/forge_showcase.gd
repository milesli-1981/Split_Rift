extends SceneTree
## Use -- --test --forge for a full input, pose and audio pass.
## Add --fixed-fps 60 --write-movie build/forge.avi before --script and
## --record after --forge to capture the real Windows shortcut in motion.
var game
var host
var capture=false
var folder=""
var prefix=""
var mobile=false
var checks=0
var errors=0
var seen={}
var frame=0

func check(ok,note):
	checks+=1
	if not ok:
		if errors<10:printerr("FAIL ",note)
		errors+=1

func _initialize():run.call_deferred()

func draw(label=""):
	if mobile:
		host._process(.0)
		host.sheet.queue_redraw()
	game.ui.queue_redraw()
	await process_frame
	if not label.is_empty() and not folder.is_empty():
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		check(img.save_png(folder.path_join(prefix+label+".png"))==OK,label)

func samples(rank:int):
	match rank:
		1:return [14,22,34,46,87,93,122,144,166,194,211]
		2:return [229,246,250,251,263,268,298]
		3:return [315,331,335,339,342,343,347,354,392,404,415,421,427,431,438,444,451,482,553,597,605,611,613]
		_:return [63,76,77,78,79,92,112,149]

func observe(rank:int):
	var s=game.sim
	var p=s.pilots[0]
	var actor=game.world.actors[0]
	if p.forge_beat==2 and actor.satellites[2].visible:seen.loaded=true
	for q in s.pieces:
		if q.kind==&"shot":
			seen[q.variant]=true
			if q.tempered:seen.hot=true
			if rank==3 and s.tick>423 and not q.tempered and q.pos.y<494.:seen.outside=true
		if q.kind==&"relic" and q.variant==1 and q.step==1 and q.pos.x>470:seen.returning=true
		if q.kind==&"relic" and q.variant==0 and q.flash>0.:seen.brazier=true
		if q.kind==&"relic" and q.variant==4 and q.step==1:
			check(q.pos.is_equal_approx(q.target),"sunder lands before dealing damage")
			seen.sunder=true
		if q.kind==&"cinder" and q.variant==0:seen.embers=true
		if q.kind==&"cinder" and q.variant==2:seen.fan=true
		if q.kind==&"boss" and q.style==4 and not q.salvo.is_empty():seen.volley=true
		if q.kind==&"ex" and q.style==4 and not q.reflected_extra:
			check(rank!=3,"no escort rings during the mirror array")
			if rank==2:seen.bank=true
	if rank!=0:return
	var impact=roundi(p.blast_age*60.)
	if impact in [35,36]:
		var rig=game.world.arts[0].performance
		var pot=rig.objects[0]
		var hammer=rig.objects[1]
		var top=pot.transform*pot.crown.transform*pot.lid.transform*Vector3(0.,.737,.0)
		var face=hammer.transform*Vector3(-.493,.0,.0)
		if impact==35:check(p.cleared==0 and face.distance_to(top)>.0001,"windup keeps the formation")
		else:
			check(hammer.visible and pot.visible and face.distance_to(top)<.0002,"face reaches the lid")
			check(p.cleared>0 and p.returns>0 and p.conversions>0,"sweep and both rally outcomes")
			seen.contact=true

func run():
	var args=OS.get_cmdline_user_args()
	capture=args.has("--record")
	for arg in args:
		if arg.begins_with("--shots="):folder=arg.trim_prefix("--shots=")
		if arg.begins_with("--tag="):prefix=arg.trim_prefix("--tag=")
	if not args.has("--test") or not args.has("--forge"):
		quit(2)
		return
	host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(host)
	mobile=host.get("game")!=null
	game=host.game if mobile else host
	host.set_process(false)
	game.set_process(false)
	game.set_process_input(false)
	game.audio.mix(.0,.84,.0)
	if mobile:
		host.layout(root.size,Rect2(0,0,root.size.x,root.size.y))
		host.safe_check=999.
	check(game.forge_sequence and game.left==4 and game.arts and game.arts.rank==1,"dedicated entry")
	if errors:quit(1);return
	var order=[]
	var previous=-3
	while frame<2020:
		game._process(1./60.)
		frame+=1
		var rank=game.arts.rank if game.arts else 0
		if rank!=previous:
			previous=rank
			print("Stage ",rank," frame ",frame)
			order.append(rank)
			if order.size()==5:break
		check(game.forge_sequence and game.left==4 and game.screen=="battle","live rehearsal")
		observe(rank)
		var tag=""
		if not folder.is_empty() and game.sim.tick in samples(rank):
			tag="forge"+str(rank)+"_"+str(game.sim.tick)
		if capture or not tag.is_empty() or (not capture and frame%135==0):await draw(tag)
	check(order==[1,2,3,0,1],"four parts repeat")
	for key in [0,1,2,"brazier","embers","sunder","loaded","hot","outside","returning","fan","volley","bank","contact"]:
		check(seen.has(key),"seen "+str(key))
	game.holds[66]=true
	game._step()
	check(not game.forge_sequence and not game.arts.running,"manual control stops the loop")
	game.holds.clear()
	game.action("menu")
	check(game.screen=="menu" and not game.forge_sequence,"normal menu")
	print("Forge flight ",checks," checks, ",errors," failures. ",frame," frames ",seen)
	game.audio.silence()
	# The audio server releases its last samples on a separate mixer tick.
	var drain=Time.get_ticks_msec()+380
	while Time.get_ticks_msec()<drain:await process_frame
	host.queue_free()
	await process_frame
	await process_frame
	quit(int(errors>0))
