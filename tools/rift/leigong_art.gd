extends SceneTree
## LAN phone atlases. Render the same pose times used by Board.volley_frame.
## GPU --script res://tools/rift/leigong_art.gd -- --bake-leigong or --bake-moon
const D=preload("res://rift/game/duel.gd")
const Board=preload("res://rift/network/board.gd")
const Lord=preload("res://rift/presentation/leigong.gd")
const Fox=preload("res://rift/presentation/moon_fox.gd")
const SIZE=224
const CELL=3.66
const FOX_CELL=4.16
var moon=false

func _initialize():bake.call_deferred()

func sample(index:int)->D.Piece:
	var mode=floori(index/20.)
	var i=index%20
	var q=D.Piece.new(1,1,D.BOSS,Vector2.ZERO)
	q.style=D.R.BEAST if moon else D.R.SEAL
	q.next_hit=1.35
	q.step=mode
	var span:float=D.PERIOD*D.R.BOSS_RHYTHM[q.style][mode]
	if i<4:
		q.age=(4.15+i)/6.
		if moon and mode>0:
			q.step+=1
			q.next_hit=q.age+span-.387-.102*i
	elif i<15:
		q.age=q.next_hit-D.WINDUP+Board.DRAW_TIMES[i-4]
		q.salvo.append([])
	else:
		q.age=q.next_hit+Board.RECOIL_TIMES[i-15]
		q.step+=1
		q.next_hit+=span
	return q

func bake():
	moon=OS.get_cmdline_user_args().has("--bake-moon")
	if DisplayServer.get_name()=="headless" or not (moon or OS.get_cmdline_user_args().has("--bake-leigong")):
		quit(1)
		return
	var view=SubViewport.new()
	view.size=Vector2i(10*SIZE,8*SIZE)
	view.transparent_bg=true
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z=5.
	var cell=FOX_CELL if moon else CELL
	camera.size=4.*cell
	view.add_child(camera)
	# Reuse one 20-pose viewport for each beat. A square sheet keeps
	# all 60 cells below the 2048-pixel texture limit on older phones.
	var cols=8 if moon else 5
	var rows=8 if moon else 4
	var beats=3 if moon else 1
	var img=Image.create(cols*SIZE,rows*SIZE,false,Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var actors=[]
	for i in 20:
		var lord=Fox.new() if moon else Lord.new()
		view.add_child(lord)
		lord.position=Vector3((i%5-2)*cell,(1.5-floorf(i/5.))*cell,.0)
		actors.append(lord)
	for beat in beats:
		for i in 20:
			var index=beat*20+i
			var q=sample(index)
			if Board.volley_frame(q)!=index:
				push_error("Mismatched pose %d" % index)
				quit(2)
				return
			actors[i].watch(q,false)
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		var batch=view.get_texture().get_image()
		batch.convert(Image.FORMAT_RGBA8)
		batch.resize(5*SIZE,4*SIZE,Image.INTERPOLATE_LANCZOS)
		for i in 20:
			var index=beat*20+i
			var area=Rect2i((i%5)*SIZE,floori(i/5.)*SIZE,SIZE,SIZE)
			var at=Vector2i(index%cols,floori(float(index)/cols))*SIZE
			img.blit_rect(batch,area,at)
	var data=img.get_data()
	for j in range(0,data.size(),4):
		var a=data[j+3]
		if a==0 or a==255:continue
		if moon:
			# The 3D viewport blends in linear space. Dividing its sRGB
			# bytes by alpha directly bleaches the nearly invisible mist.
			var ink=Color8(data[j],data[j+1],data[j+2],a)
			var clean=(ink.srgb_to_linear()*(255./a)).linear_to_srgb().clamp()
			data[j]=clean.r8
			data[j+1]=clean.g8
			data[j+2]=clean.b8
		else:
			for k in 3:data[j+k]=clampi(roundi(data[j+k]*255./a),0,255)
	img.set_data(cols*SIZE,rows*SIZE,false,Image.FORMAT_RGBA8,data)
	img.fix_alpha_edges()
	for i in beats*20:
		var bounds=img.get_region(Rect2i(SIZE*(i%cols),SIZE*floori(float(i)/cols),SIZE,SIZE)).get_used_rect()
		if bounds.size.y<SIZE*.36 or not Rect2i(2,2,SIZE-4,SIZE-4).encloses(bounds):
			print("Inspect cell ",i," ",bounds)
			quit(3)
			return
	var dest="res://rift/network/moon_fox.png" if moon else "res://rift/network/leigong.png"
	var result=img.save_png(dest)
	print(dest," ",img.get_size()," ",beats*20," poses, status ",result)
	view.free()
	await process_frame
	quit(int(result!=OK))
