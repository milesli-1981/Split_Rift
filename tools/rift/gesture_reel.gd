extends SceneTree
## Motion inspection. Time is in game seconds. Each lens renders the same
## animated Skeleton3D, with local cameras to show contact at the back.
const F=preload("res://rift/presentation/fighter.gd")
const Lettering=preload("res://rift/ui/MaShanZheng-Regular.ttf")
var cams=[]
var actor
var view3d
var frames=336
var stamp
var dial

func _initialize():run.call_deferred()

func line(at:Vector2,area:Vector2,c:Color):
	var n=ColorRect.new()
	n.size=area
	n.position=at
	n.color=c
	root.add_child(n)
	return n

func caption(s:String,x,y,sz,color=Color("efd9ae")):
	var tx=Label.new()
	tx.add_theme_font_override("font",Lettering)
	tx.add_theme_font_size_override("font_size",sz)
	tx.add_theme_color_override("font_color",color)
	tx.add_theme_color_override("font_shadow_color",Color(.021,.024,.031,.79))
	tx.add_theme_constant_override("shadow_offset_x",1)
	tx.add_theme_constant_override("shadow_offset_y",2)
	tx.text=s
	tx.position=Vector2(x,y)
	root.add_child(tx)
	return tx

func lens(pos:Vector2,dim:Vector2,sz:float):
	var vp=SubViewport.new()
	vp.size=Vector2i(dim)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.msaa_3d=Viewport.MSAA_4X
	root.add_child(vp)
	var cam=Camera3D.new()
	vp.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=sz
	cam.far=40.
	cam.current=true
	cams.append(cam)
	var tex=TextureRect.new()
	tex.texture=vp.get_texture()
	tex.position=pos
	tex.size=dim
	root.add_child(tex)

func light(at:Vector3,col:Color,power:float,shadow=false):
	var src=DirectionalLight3D.new()
	src.light_cull_mask=256
	src.light_color=col
	src.light_energy=power
	src.shadow_enabled=shadow
	src.shadow_caster_mask=256
	src.shadow_bias=.015
	src.shadow_normal_bias=.167
	src.directional_shadow_max_distance=8.
	view3d.add_child(src)
	src.look_at_from_position(at,Vector3.ZERO)

func run():
	if OS.get_cmdline_user_args().has("--stills"):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/gesture"))
	view3d=Node3D.new()
	root.add_child(view3d)
	actor=F.new(0)
	view3d.add_child(actor)
	var bg=WorldEnvironment.new()
	var sky=Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color("11242e")
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_energy=.461
	sky.ambient_light_color=Color("d5eeff")
	bg.environment=sky
	view3d.add_child(bg)
	light(Vector3(2.44,3.4,2.55),Color("ffedd8"),.928,true)
	light(Vector3(-2.74,2.8,-3.78),Color("f1f4ff"),.794,true)
	lens(Vector2.ZERO,Vector2(804,900),1.417)
	lens(Vector2(804,0),Vector2(796,450),.535)
	lens(Vector2(804,450),Vector2(796,450),.375)
	var gold=Color("a99163")
	line(Vector2(802,0),Vector2(2,900),gold)
	line(Vector2(804,449),Vector2(796,2),gold)
	caption("一剑当年",43,32,46)
	caption("老剑修   /   半速",46,93,23,Color("8ebabd"))
	caption("背面",841,26,27)
	caption("侧后",841,482,27)
	caption("右手",43,795,23,Color("8ebabd"))
	stamp=caption("负手",43,824,32)
	line(Vector2(202,844),Vector2(538,2),Color("325059"))
	dial=line(Vector2(202,844),Vector2(1,2),Color("e6b55b"))
	var still=OS.get_cmdline_user_args().has("--stills")
	for k in frames:
		var t=k/120.-.45
		var age=t if t>=.0 else 10.
		actor.pose(t+.689,Vector2.ZERO,.0,10.,.0,.0,age,1./120.)
		var base=actor.place("bone_0")
		var body=actor.pivot.global_transform
		for i in 3:
			var q=Basis(Vector3.UP,[1.09,PI,2.042][i])*Basis(Vector3.RIGHT,[-.069,-.038,-.061][i])
			var at=base+[Vector3(.0,.307,.283),Vector3(.0,.064,-.10),Vector3(.0,.023,-.072)][i]
			cams[i].transform=body*Transform3D(q,at+q.z*3.27)
		dial.size.x=(k+1.)/frames*538.
		stamp.text="负手" if t<0 else ("起势" if t<.322 else ("立诀" if t<.673 else ("出指" if t<1.058 else ("收势" if t<1.616 else "负手"))))
		if still and not k in [1,56,66,76,94,116,158,179,201,228,253]:continue
		await process_frame
		if still:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://build/gesture/%d.png"%k)
	print("End motion ",frames)
	quit()
