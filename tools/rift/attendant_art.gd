extends SceneTree
## Generate the LAN canvas atlas from the actual 3D rig, using a renderer and
## -- --bake-attendant. The Android app renders the full rig in both lanes.
const D=preload("res://rift/game/duel.gd")
const Board=preload("res://rift/network/board.gd")
const Attendant=preload("res://rift/presentation/ghost_attendant.gd")
const CELL=.68
const ATLAS="res://rift/network/attendant.png"

func _initialize():bake.call_deferred()

func bake():
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--bake-attendant"):
		quit(1)
		return
	var view=SubViewport.new()
	view.size=Vector2i(1024,1024)
	view.transparent_bg=true
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z=5.
	camera.size=4.*CELL
	view.add_child(camera)
	for j in 16:
		var p=D.Pilot.new(1,D.R.BRIDE)
		var n=Attendant.new()
		view.add_child(n)
		var tick=54
		if j<Board.ANGLES.size():
			p.guide_phase=Board.ANGLES[j]
		else:
			var age=Board.THROW[j-Board.ANGLES.size()]
			tick+=age
			p.guide_phase=.0
			p.charging=true
			p.charge=tick*D.STEP
			if age>=0:p.release_bundle(54,2)
		n.follow(p,tick,false)
		n.haze.hide()
		n.basis=Basis.IDENTITY
		n.position=Vector3((j%4-1.5)*CELL,(1.5-floorf(j/4.))*CELL,.0)-n.knot
		for obj in n.root_.get_children():
			obj.set_instance_shader_parameter("flight",Vector4(tick*D.STEP+1.173,sin(p.guide_phase),1.,1.))
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	var img=view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(512,512,Image.INTERPOLATE_LANCZOS)
	var data=img.get_data()
	for j in range(0,data.size(),4):
		var a=data[j+3]
		if a==0 or a==255:continue
		for k in 3:data[j+k]=clampi(roundi(data[j+k]*255./a),0,255)
	img.set_data(512,512,false,Image.FORMAT_RGBA8,data)
	img.fix_alpha_edges()
	for j in 16:
		var bounds=img.get_region(Rect2i(128*(j%4),128*floori(j/4.),128,128)).get_used_rect()
		if bounds.size.y<58 or bounds.position.x<=0 or bounds.end.x>=128 or bounds.position.y<=0 or bounds.end.y>=128:
			print("Inspect cell ",j," ",bounds)
			quit(3)
			return
	var result=img.save_png(ATLAS)
	print("Attendant atlas ",img.get_size()," 16 poses, status ",result)
	view.free()
	await process_frame
	quit(int(result!=OK))
