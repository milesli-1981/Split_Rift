extends SceneTree
## Rehearse at 10 fps on the LAN, 20 fps on the portable player.
## The photographed corner of the lane fits on a 4032 x 4080 sheet.
## The entrance frame is blank, so its cell stores the moon at full size.
## Only the moon can touch a pilot. Draw it at the continuous simulation
## position rather than rounding that position to an animation frame.
const D=preload("res://rift/game/duel.gd")
const Pair=preload("res://rift/presentation/sky_qin.gd")
const TILE=Vector2i(336,240)
const DETAIL="res://build/qin_detail.webp"
const FILE="res://rift/network/web/qin_duet.webp"
func _initialize():bake.call_deferred()
func bake():
	var dense=OS.get_cmdline_user_args().has("--duet-hd")
	var tile=TILE
	var cols=12 if dense else 10
	var row_count=17 if dense else 10
	var step=3 if dense else 6
	var view=SubViewport.new()
	view.transparent_bg=true
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_4X
	view.size=tile*2
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=3.5
	camera.position=Vector3(.0,.0,8.)
	view.add_child(camera)
	var duet=Pair.new()
	view.add_child(duet)
	var sim=D.new(D.R.QIN,D.R.BRIDE,1,704)
	sim.summon(sim.pilots[0])
	var q=sim.pieces.back()
	assert(q.kind==D.BOSS and q.style==D.R.QIN)
	var out=Image.create(tile.x*cols,tile.y*row_count,false,Image.FORMAT_RGBA8)
	for j in (200 if dense else 100):
		for tick in range(maxi(0,j*step-step+1),j*step+1):
			q.age=tick*D.STEP
			sim._boss(q)
			duet.watch(q,false)
		duet.seat.position=Vector3.ZERO
		duet.seat.visible=j!=0
		duet.moon.visible=j==0
		camera.size=1.74 if j==0 else 2.4
		camera.position=Vector3(.0,.0,8.) if j==0 else Vector3(-2.32,.55,8.)
		if j==0:duet.moon.set_instance_shader_parameter("tint",Vector4(1.,0.,0.,0.))
		await process_frame
		await RenderingServer.frame_post_draw
		var img=view.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(tile.x,tile.y,Image.INTERPOLATE_LANCZOS)
		if j in [0,14,22,30,68,90]:
			assert(img.get_used_rect().has_area())
			if j==0:assert(img.get_pixelv(tile/2).a>.9 and img.get_pixelv(Vector2i(tile.x*.15,tile.y*.46)).a<.01)
			else:assert(duet.qin.get_parent()==duet.ferry and duet.heel.get_parent()==duet.ferry)
		@warning_ignore("integer_division")
		var p=Vector2i(j%cols,j/cols)*tile
		out.blit_rect(img,Rect2i(Vector2i.ZERO,tile),p)
	out.fix_alpha_edges()
	if out.save_webp(ProjectSettings.globalize_path(DETAIL if dense else FILE),true,.94 if dense else .904)!=OK:
		push_error("Could not write duet atlas")
		quit(1)
		return
	print("Duet sheet ",out.get_size()," frames ",200 if dense else 100," last release ",q.step)
	quit(0 if q.step==7 else 1)
