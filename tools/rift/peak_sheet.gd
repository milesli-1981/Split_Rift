extends SceneTree
## Render the mountain separately from the five relics. Their screen positions
## follow the actual lock and flight, even on a phone with a slow connection.
const D=preload("res://rift/game/duel.gd")
const Peak=preload("res://rift/presentation/sword_peak.gd")
const TILE=Vector2i(240,192)
const BLADE=Vector2i(80,144)
const FILE="res://rift/network/web/sword_peak.webp"

func _initialize():bake.call_deferred()

func capture(view:SubViewport,size:Vector2i)->Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var img=view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
	return img

func bake():
	var view=SubViewport.new()
	view.transparent_bg=true
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_4X
	view.size=TILE*2
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=3.2
	camera.position=Vector3(.0,.0,8.)
	view.add_child(camera)
	var peak=Peak.new()
	view.add_child(peak)
	var sim=D.new(D.R.SWORD,D.R.BRIDE,1,704)
	sim.summon(sim.pilots[0])
	var q=sim.manifestation(0)
	assert(q.kind==D.BOSS and q.style==D.R.SWORD)
	var out=Image.create(TILE.x*10,TILE.y*8+BLADE.y,false,Image.FORMAT_RGBA8)
	var tick=0
	for frame in 80:
		while tick<=roundi(frame*7.5):
			q.age=tick*D.STEP
			sim._boss(q)
			peak.watch(q,false)
			tick+=1
		for sword in peak.swords:sword.hide()
		var img=await capture(view,TILE)
		if frame in [10,30,60]:assert(img.get_used_rect().has_area())
		@warning_ignore("integer_division")
		out.blit_rect(img,Rect2i(Vector2i.ZERO,TILE),Vector2i(frame%10,frame/10)*TILE)
	peak.hide()
	view.size=BLADE*3
	camera.size=1.2
	camera.position.y=.2
	var relic=Peak.Relic.new()
	view.add_child(relic)
	for i in 5:
		for bank in 6:
			var roll=.133*cos(i*4.6) if bank==0 else (bank-3)*.28
			relic.pose(i,Vector3.ZERO,Basis.IDENTITY,roll,1.,.3+.28*i,.0 if bank==0 else 1.,.0,false)
			relic.wake.hide()
			var img=await capture(view,BLADE)
			assert(img.get_used_rect().has_area())
			out.blit_rect(img,Rect2i(Vector2i.ZERO,BLADE),Vector2i((i*6+bank)*BLADE.x,TILE.y*8))
	out.fix_alpha_edges()
	if out.save_webp(ProjectSettings.globalize_path(FILE),true,.91)!=OK:
		push_error("Could not write sword peak atlas")
		quit(1)
		return
	print("Sword Peak, 80 mountain frames, 30 blade poses, releases ",q.step)
	quit(0 if q.step==7 else 1)
