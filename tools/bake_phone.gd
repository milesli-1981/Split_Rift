extends SceneTree
## Bake the in-game models into a small alpha atlas for the browser renderer.
## Run in a graphical Godot session, then reimport rift/network/actors.png.
## Use -- --clouds-only to update the three cloud riders and preserve all other cells.
const Fighter = preload("res://rift/presentation/fighter.gd")
const Spirit = preload("res://rift/presentation/spirit.gd")
const Battle = preload("res://rift/presentation/battle.gd")
const Duel = preload("res://rift/game/duel.gd")
const R = preload("res://rift/game/roster.gd")
const CELL := 240
const ROWS := 5

func _initialize():
	bake.call_deferred()

func bake():
	var viewport := SubViewport.new()
	viewport.size = Vector2i(CELL * 6, CELL)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.20
	camera.position = Vector3(0, 16, 16)
	camera.rotation.x = -PI / 4
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("edf8ff")
	camera.environment.ambient_light_energy = 0.68
	camera.environment.background_mode = Environment.BG_CLEAR_COLOR
	viewport.add_child(camera)
	for a in [-36, 150]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-50, a, 0)
		light.light_color = Color("ffefd4")
		light.light_energy = 1.34 if a < 0 else 0.65
		viewport.add_child(light)
	var heroes := []
	for i in 6:
		var actor := Fighter.new(i)
		viewport.add_child(actor)
		actor.rotation.y = PI + [0.18, 0, 0, 0, 0, -0.276][i]
		actor.scale = Vector3.ONE * Battle.SIZE[i]
		actor.position = Vector3((i - 2.5) * camera.size, 0, 0) - actor.basis.y * 1.10
		if i == R.SWORD:
			actor.position.z -= 0.42
		heroes.append(actor)
	var atlas := Image.create(CELL * 6, CELL * ROWS, false, Image.FORMAT_RGBA8)
	var args := OS.get_cmdline_user_args()
	var columns := []
	var groups := {
		"--tamer-only": [R.BEAST], "--forge-only": [R.FORGE], "--qin-only": [R.QIN],
		"--clouds-only": Fighter.Wind.BANKS.keys(),
	}
	for flag in groups:
		if not args.has(flag):continue
		if not columns.is_empty():
			push_error("Choose one group per partial bake")
			quit(2)
			return
		columns = groups[flag]
	if not columns.is_empty():
		# This editor tool must preserve the source PNG's other cells byte
		# for byte. Reading the imported texture would apply compression.
		if atlas.load_png_from_buffer(FileAccess.get_file_as_bytes("res://rift/network/actors.png"))!=OK:
			quit(2)
			return
		if atlas==null or atlas.get_size()!=Vector2i(CELL*6,CELL*ROWS):
			quit(2)
			return
		atlas.convert(Image.FORMAT_RGBA8)
	for row in ROWS:
		if not columns.is_empty() and row == 4:break
		for i in 6:
			var p := Duel.Pilot.new(1, i)
			match row:
				0: p.recoil = .07
				1: p.charge = R.CHARGE[i] * 2
				2: p.cast_age = R.RELEASE[i]
				3: p.blast_age = .34
				4:
					heroes[i].hide()
					if i < 5:
						var spirit := Spirit.new(i == 4)
						viewport.add_child(spirit)
						var item := Duel.Piece.new(i, 1, Duel.FOE, Vector2.ZERO)
						spirit.follow(item, 0.73, false, i)
						spirit.scale = Vector3.ONE * (1.22 if i == 4 else 2.15)
						spirit.position.x = (i - 2.5) * camera.size
					continue
			if i==R.FORGE and row==1:
				p.charging=true
				p.tier=2
			heroes[i].duel_pose(1.48 + row * .17, p, [], 1.)
		await process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var frame := viewport.get_texture().get_image()
		frame.convert(Image.FORMAT_RGBA8)
		if columns.is_empty():
			atlas.blit_rect(frame, Rect2i(Vector2i.ZERO,viewport.size),Vector2i(0,row*CELL))
		else:
			for id in columns:
				atlas.blit_rect(frame,Rect2i(id*CELL,0,CELL,CELL),Vector2i(id*CELL,row*CELL))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://rift/network"))
	var error := atlas.save_png("res://rift/network/actors.png")
	print("Phone atlas ", error_string(error), " ", atlas.get_used_rect())
	quit(error)
