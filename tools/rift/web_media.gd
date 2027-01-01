extends SceneTree
## Capture web portraits and animated poses from the in-game skeletons.
## Only this offline build step needs a graphics device.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Fighter=preload("res://rift/presentation/fighter.gd")
const Battle=preload("res://rift/presentation/battle.gd")
const Mirror=preload("res://rift/presentation/bronze_mirror.gd")
const Paper=preload("res://rift/models/paper_cut.svg")
const CELL=224
const FRAMES=10
# One second per row. The board samples from the host's 60 Hz clock.
const IDLE_FPS=12
const IDLE_CELL=160
var folder:String
var view:SubViewport
var camera:Camera3D
var failed=false

func _initialize():bake.call_deferred()

func save(img:Image,file:String,quality=.86):
	if img==null or img.is_empty():
		push_error(file)
		failed=true
		return
	if img.is_compressed():img.decompress()
	if img.get_format()!=Image.FORMAT_RGBA8:img.convert(Image.FORMAT_RGBA8)
	img.fix_alpha_edges()
	var err=img.save_webp(folder.path_join(file+".webp"),true,quality)
	if err:
		failed=true
		push_error(file+" "+error_string(err))

func texture(path:String,file:String,width:int=0,quality=.86):
	var img=Image.load_from_file(ProjectSettings.globalize_path("res://rift/"+path+".png"))
	if width>0 and width<img.get_width():img.resize(width,roundi(float(img.get_height())*width/img.get_width()),Image.INTERPOLATE_LANCZOS)
	save(img,file,quality)

func stage():
	view=SubViewport.new()
	view.transparent_bg=true
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.environment=Environment.new()
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("edf8ff")
	camera.environment.ambient_light_energy=.69
	camera.environment.background_mode=Environment.BG_CLEAR_COLOR
	view.add_child(camera)
	for a in [-36,150]:
		var light=DirectionalLight3D.new()
		light.rotation_degrees=Vector3(-50,a,0)
		light.light_color=Color("ffefd4")
		light.light_energy=1.34 if a<0 else .65
		view.add_child(light)

func photo()->Image:
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img=view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img

func cover():
	view.size=Vector2i(1920,1920)
	camera.position=Vector3(0,2.7,16)
	camera.rotation.x=-.165
	for i in 6:
		var hero=Fighter.new(i)
		view.add_child(hero)
		hero.rotation.y=[-.39,-.34,-.34,-.31,-.47,-.22][i]
		hero.scale=Vector3.ONE*Battle.SIZE[i]
		hero.position=-hero.basis.y*1.10
		hero.pose([1.32,.83,.72,1.25,1.52,.94][i])
		camera.size=3.11
		var raw=await photo()
		var area=raw.get_used_rect()
		print("Cover ",i," ",area)
		# Trim transparent overscan, leaving the full sword and umbrella.
		if area.has_area():
			var img=raw.get_region(area)
			var k=minf(1.,797./maxi(area.size.x,area.size.y))
			if k<1.:img.resize(roundi(img.get_width()*k),roundi(img.get_height()*k),Image.INTERPOLATE_LANCZOS)
			save(img,"hero"+str(i),.94)
		else:failed=true
		hero.free()
	view.size=Vector2i(416,416)
	camera.position=Vector3(0,0,5)
	camera.rotation.x=0
	camera.size=2.19
	var mirror=Mirror.new()
	view.add_child(mirror)
	var piece=D.Piece.new(2,1,D.BOSS,Vector2.ZERO)
	piece.style=R.FORGE
	piece.age=1.32
	piece.mirror_normal=Vector2(.2,-.9)
	piece.mirror_pulse=1.77
	mirror.watch(piece,false)
	mirror.shine.hide() # The additive halo would bake black into a UI cutout.
	save(await photo(),"mirror",.96)
	mirror.free()

func flight_actors(cell:int)->Array:
	view.size=Vector2i(cell*6,cell)
	camera.size=3.20
	camera.position=Vector3(0,16,16)
	camera.rotation.x=-PI/4
	var actors=[]
	for i in 6:
		var hero=Fighter.new(i)
		view.add_child(hero)
		hero.rotation.y=PI+[.18,0,0,0,0,-.276][i]
		hero.scale=Vector3.ONE*Battle.SIZE[i]
		hero.position=Vector3((i-2.5)*camera.size,0,0)-hero.basis.y*1.10
		if i==R.SWORD:hero.position.z-=.42
		actors.append(hero)
	return actors

# Bake directly into the shared LAN/web asset directory with --idle-only.
# A short run-in lets sleeves settle before the first frame of the loop.
func idle_sheets():
	var actors=flight_actors(IDLE_CELL)
	var sheets=[]
	var pilots=[]
	var longest=0
	for i in 6:
		var seconds=int(Fighter.Repose.DURATIONS[i])
		longest=maxi(longest,seconds)
		sheets.append(Image.create(IDLE_FPS*IDLE_CELL,seconds*IDLE_CELL,false,Image.FORMAT_RGBA8))
		var p=D.Pilot.new(0,i)
		p.rest_weight=D.IDLE_BLEND
		pilots.append(p)
	for frame in range(-IDLE_FPS,longest*IDLE_FPS):
		for i in 6:
			if not actors[i].visible:continue
			var n=posmod(frame,int(Fighter.Repose.DURATIONS[i])*IDLE_FPS)
			var tick=roundi(n*60./IDLE_FPS)
			var p=pilots[i]
			p.rest_ticks=D.IDLE_LEAD+tick
			# The pose wraps, but keep the solver clock continuous through
			# frame zero. A jump back to zero resets the settled sleeves.
			var t=frame/float(IDLE_FPS)
			actors[i].duel_pose(t,p,[],1./IDLE_FPS,tick,true)
		if frame<0:continue
		var img=await photo()
		var dst=Vector2i(frame%IDLE_FPS,frame/IDLE_FPS)*IDLE_CELL
		for i in 6:
			if not actors[i].visible:continue
			sheets[i].blit_rect(img,Rect2i(i*IDLE_CELL,0,IDLE_CELL,IDLE_CELL),dst)
			if frame+1==int(Fighter.Repose.DURATIONS[i])*IDLE_FPS:
				save(sheets[i],"idle"+str(i),.89)
				actors[i].hide()
				print("Idle ",i," ",frame+1," frames")
	for a in actors:a.free()

func animations():
	var actors=flight_actors(CELL)
	var sheets=[]
	for i in 6:
		sheets.append(Image.create(5*CELL,FRAMES*CELL,false,Image.FORMAT_RGBA8))
	for row in 5:
		for index in FRAMES:
			for i in 6:
				var p=D.Pilot.new(0,i)
				var u=index/float(FRAMES)
				var t=1.05+u*1.9
				match row:
					0:pass
					1:
						p.charging=true
						p.charge=R.CHARGE[i]*(.34+2.66*index/(FRAMES-1.))
						p.tier=floori(p.meter())
						t=p.charge
					2:
						p.cast_age=u*.63
						p.cast_level=3 if p.cast_age<R.RELEASE[i] else 0
						p.release_meter=3.
						t=3.*R.CHARGE[i]+p.cast_age
					3:
						p.blast_age=u*1.28
						t=p.blast_age+4.
					4:
						p.recoil=.13-.125*u
						p.forge_beat=0
						t=u*.14+1.2
				actors[i].duel_pose(t,p,[],1.,roundi(t*60.))
			var frame=await photo()
			for i in 6:sheets[i].blit_rect(frame,Rect2i(i*CELL,0,CELL,CELL),Vector2i(row*CELL,index*CELL))
	for i in 6:
		save(sheets[i],"flight"+str(i),.9)
		actors[i].free()

func bake():
	var args=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--web-media="):folder=arg.trim_prefix("--web-media=")
	if folder.is_empty() or not folder.is_absolute_path():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	stage()
	if args.has("--idle-only"):
		await idle_sheets()
		quit(1 if failed else 0)
		return
	await cover()
	if not args.has("--cover-only"):
		await animations()
		for key in ["actors","attendant","forge","leigong","moon_fox","mourning"]:texture("network/"+key,key,0,.9)
		for i in 6:
			texture("ui/"+R.KEYS[i],"face"+str(i),184)
			texture("visions/"+R.KEYS[i],"art"+str(i),700,.82)
		for scene in ["peak","night","grove","chasm"]:texture("stages/"+scene,scene,1000,.88)
		texture("ui/plum","plum",0,.91)
		texture("ui/talisman","charm")
		texture("ui/brush","brush")
		texture("mobile/emblems","emblems",0,.94)
		save(Paper.get_image(),"paper")
	print("Web graphics written ",folder)
	quit(1 if failed else 0)
