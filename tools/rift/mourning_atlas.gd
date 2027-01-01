extends SceneTree
## Bake a transparent LAN atlas from one complete, real ten-second flight.
## --script res://tools/rift/mourning_atlas.gd -- --bake-mourning
const D=preload("res://rift/game/duel.gd")
const Board=preload("res://rift/network/board.gd")
const Lamp=preload("res://rift/presentation/mourning.gd")
const SIZE=192
const SPAN=3.84

func _initialize():bake.call_deferred()

func bake():
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--bake-mourning"):
		quit(1)
		return
	var view=SubViewport.new()
	view.size=Vector2i(10*SIZE,10*SIZE)
	view.transparent_bg=true
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z=5.
	camera.size=5.*SPAN
	view.add_child(camera)
	var lamps=[]
	for i in 25:
		var lamp=Lamp.new()
		view.add_child(lamp)
		lamp.position=Vector3((i%5-2)*SPAN,(2-floori(i/5.))*SPAN,.0)
		lamps.append(lamp)
	var duel=D.new(D.R.BRIDE,D.R.BEAST,1,850)
	duel.waves=false
	duel.practice=true
	duel.passive=true
	duel.summon(duel.pilots[0])
	var q=duel.pieces[0]
	var atlas=Image.create(SIZE*10,SIZE*10,false,Image.FORMAT_RGBA8)
	var idle=[{"fire":false},{"fire":false}]
	for block in 4:
		for i in 25:
			var index=block*25+i
			if q.dead or Board.mourning_frame(q)!=index:
				push_error("LAN pose mismatch at frame %d"%index)
				quit(2)
				return
			lamps[i].watch(q,false)
			for step in 6:duel.advance(idle)
		for wait in 3:await process_frame
		await RenderingServer.frame_post_draw
		var page=view.get_texture().get_image()
		page.convert(Image.FORMAT_RGBA8)
		page.resize(SIZE*5,SIZE*5,Image.INTERPOLATE_LANCZOS)
		for i in 25:
			var index=block*25+i
			var cell=Rect2i(i%5*SIZE,floori(i/5.)*SIZE,SIZE,SIZE)
			var to=Vector2i(index%10,floori(index/10.))*SIZE
			var bounds=page.get_region(cell).get_used_rect()
			if bounds.size.y<SIZE*.32 or not Rect2i(2,2,SIZE-4,SIZE-4).encloses(bounds):
				push_error("Check pose %d, bounds %s"%[index,bounds])
				quit(3)
				return
			atlas.blit_rect(page,cell,to)
	# Unpremultiply in linear space to keep the backlit haze translucent.
	var data=atlas.get_data()
	for j in range(0,data.size(),4):
		var a=data[j+3]
		if a==0 or a==255:continue
		var ink=Color8(data[j],data[j+1],data[j+2],a)
		var clean=(ink.srgb_to_linear()*(255./a)).linear_to_srgb().clamp()
		data[j]=clean.r8
		data[j+1]=clean.g8
		data[j+2]=clean.b8
	atlas.set_data(SIZE*10,SIZE*10,false,Image.FORMAT_RGBA8,data)
	atlas.fix_alpha_edges()
	var result=atlas.save_png("res://rift/network/mourning.png")
	print("LAN 100 lantern poses ",atlas.get_size()," status ",result)
	view.free()
	await process_frame
	quit(int(result!=OK))
