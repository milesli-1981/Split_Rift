extends SceneTree
## Keyboard routes, physical lamp attachments, the studio's air-to-hand
## exchange and the live overlapping defenses. Requires -- --test.
const Scene=preload("res://rift/Rift.tscn")
const R=preload("res://rift/game/roster.gd")
const D=preload("res://rift/game/duel.gd")
const Guide=preload("res://rift/presentation/soul_parasol.gd")
const Shots=[0,42,78,101,112,137,169,208,267,291,306,331]
var app
var faults=0
var count=0
var folder=""
var page
var patch=0

func verify(ok,what):
	count+=1
	if not ok:
		if faults<8:printerr("FAIL ",what)
		faults+=1

func _initialize():go.call_deferred()

func save_frame(tag,make_sheet=false):
	if folder=="":return
	app.ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	frame.convert(Image.FORMAT_RGB8)
	frame.save_jpg(folder+"/"+tag+".jpg",.984)
	if make_sheet:
		frame.resize(416,234,Image.INTERPOLATE_LANCZOS)
		page.blit_rect(frame,Rect2i(0,0,416,234),Vector2i((patch%3)*416,(patch/3)*234))
		patch+=1

func fittings(guide):
	var folded=guide.paper.get_blend_shape_value(0)
	var play=guide.play
	verify(play.is_finite() and play.x>=.0 and play.x<=3. and play.y>=.0 and play.y<=12.,"valid paper phase")
	verify(absf(play.z-(1.-smoothstep(.14,.57,folded)))<.0001,"lamp follows the actual fold")
	if DisplayServer.get_name()!="headless":
		verify(guide.paper.get_instance_shader_parameter("play")==play,"per-paper animation bound")
	verify(guide.lamps.size()==4 and guide.lights.instance_count==5,"lamp count")
	for lamp in guide.lamps:
		var p=lamp.position
		verify(absf(Vector2(p.x,p.z).length()-lerpf(.259,.0294,folded))<.0001 and absf(p.y-lerpf(.212,-.013,folded))<.0001,"attachment follows folding rib")
		verify(lamp.transform.is_finite() and (folded<.72 or not lamp.visible),"lamp folds into tip")

func check_theatre():
	var art=Guide.CAST.get_image()
	verify(art.get_size()==Vector2i(2112,3072) and art.has_mipmaps(),"twelve full circuits with distance filtering")
	# get_region keeps a mip chain. Count only the original device pixels.
	art.clear_mipmaps()
	var poses={}
	for i in 12:
		var pose=art.get_region(Rect2i(0,256*i,2112,256))
		poses[hash(pose.get_data())]=true
		for rect in [Rect2i(0,0,2112,7),Rect2i(0,249,2112,7),Rect2i(0,0,7,256),Rect2i(2105,0,7,256)]:
			var border=pose.get_region(rect)
			border.convert(Image.FORMAT_RGB8)
			verify(border.get_data().count(0)==rect.get_area()*3,"empty atlas gutter "+str(i))
	verify(poses.size()==12,"distinct stride samples")
	# A folded canopy, the mid-air prop and its shade must agree even at
	# loop boundaries. Test both the figures and the slower rim light.
	for low in [false,true]:
		var period=2. if low else 3.
		for k in range(961):
			var t=k*D.STEP
			var play=Guide.theatre(t,.0,low)
			var target=t*(.25 if low else .375)
			verify(absf(wrapf(play.x-target,-period*.5,period*.5))<.00001,"independent projection "+str(k))
			var lead=play.x*(.5 if low else 2./3.)
			verify(absf(wrapf(lead-t/(8. if low else 4.),-.5,.5))<.00001,"rim light "+str(k))
			verify(absf(wrapf(play.y-48.*target,-6.,6.))<.00001,"feet in phase "+str(k))
			verify(play.z==1. and play.w==float(low),"open gate")
		var loop=Guide.theatre(8.,.0,low)
		verify(absf(fmod(loop.x,period))<.00001 and loop.y==.0,"seamless idle")
	verify(Guide.theatre(1.,.62,false).z==.0,"no shadows on closed silk")

func check_export():
	# Desktop uses an explicit include list. A missing shader still works
	# in the editor and only fails after export. Test the manifest as well
	# as the live resource loads below. No preset file is shipped in a PCK.
	if not FileAccess.file_exists("res://export_presets.cfg"):return
	var preset=ConfigFile.new()
	var err=preset.load("res://export_presets.cfg")
	verify(err==OK,"read export preset")
	if err!=OK or preset.get_value("preset.0","export_filter","")!="resources":return
	var listed=preset.get_value("preset.0","export_files",PackedStringArray())
	for path in ["models/parasol.glb","models/parasol_rites.glb","models/soul_frieze.svg",
		"models/lantern_play.svg","presentation/lantern_play.gdshaderinc",
		"presentation/soul_parasol.gd","presentation/soul_fire.gdshader","presentation/soul_lamp.gdshader",
		"presentation/soul_paper.gdshader","presentation/soul_shade.gdshader"]:
		verify(listed.has("res://rift/"+path),"missing Windows resource "+path)

func go():
	check_export()
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):quit(2);return
	check_theatre()
	if args.has("--out") and args.has("--snaps"):
		folder=args[args.find("--out")+1]
		DirAccess.make_dir_recursive_absolute(folder)
		page=Image.create(1248,936,false,Image.FORMAT_RGB8)
	app=Scene.instantiate()
	root.add_child(app)
	app.set_process(false)
	app.set_process_input(false)
	app.ui.cursor=Vector2(-110.,-230.)
	if app.screen=="menu":
		app.left=R.BRIDE
		app.action("study")
		app.world.select(0)
	app.fade=0.
	app.stage=1
	app.auto_fire=false
	var s=app.world
	var a=s.actor
	var paper=a.canopy.material_override
	verify(paper.get_shader_parameter("puppets")==Guide.CAST,"theatre bound to the carried canopy")
	verify(paper.shader==a.GuideLights.PAPER and paper.get_shader_parameter("cutting").get_width()==1024,"canopy stamp")
	app._key(KEY_P)
	verify(s.view==s.RELIC and s.take==0,"open parasol detail with P")
	s.seek(.25)
	await save_frame("detail")
	s.seek(1.595)
	var first=a.guide.lamps[0].global_transform
	var before=a.guide.play
	s.playing=false
	s.tick(.317)
	verify(a.guide.play==before,"pause stops walking")
	s.playing=true
	s.seek(5.33)
	s.seek(1.595)
	verify(a.guide.lamps[0].global_transform.is_equal_approx(first),"absolute ornament clock")
	verify(a.guide.play==before,"seek restores the same step and light")
	app._key(KEY_P)
	verify(s.view==0,"P returns to the previous angle")
	app._key(KEY_Q)
	app._key(KEY_P)
	app._key(KEY_P)
	verify(s.view==s.VEIL,"P respects original face shortcut")
	app._key(KEY_P)
	app._key(KEY_S)
	app._key(KEY_S)
	verify(s.take==2 and is_equal_approx(s.duration,6.) and s.view==s.RELIC,"extended motion at close range")
	var away=0
	for k in 360:
		s.seek(k*D.STEP)
		var flying=s.effect.visible and s.effect.orbits[0].visible
		verify(a.prop.visible!=flying,"one solid canopy in rehearsal "+str(k))
		var lamp=s.effect.guide if flying else a.guide
		fittings(lamp)
		verify(lamp.play.is_equal_approx(Guide.theatre(k*D.STEP,lamp.folded,false)),"takeoff and catch keep the picture clock")
		var focus=lamp.paper.global_transform*(Vector3.UP*lerpf(.224,.159,lamp.folded))
		verify(focus.distance_to(s.stage.camera.basis.y*.24)<.001,"lens actually centred on the paper "+str(k))
		if flying:away+=1
		if k in Shots:await save_frame("cast%03d"%k,true)
	verify(away in [209,210,211],"3.5 second flight in rehearsal")
	if page:page.save_jpg(folder+"/proof.jpg",.973)
	app._key(KEY_F3)
	app._key(KEY_3)
	verify(app.screen=="battle" and app.showing_ultimate and app.auto_tier==3,"F3 then 3")
	var overlap=0
	var kept=0
	var stamp=-1.
	var caught=0
	app.stick=99
	for k in 598:
		if k==312:app.holds[-1]=true
		elif k==396:app.holds.clear()
		app.stick_vec=Vector2.RIGHT if k>=276 and k<306 else Vector2.ZERO
		app._process(D.STEP)
		var solid=int(app.world.actors[0].prop.visible)
		var fields=0
		for q in app.sim.pieces:
			if q.kind!=D.FAN or q.side!=0:continue
			var v=app.world.views[q.uid]
			solid+=int(v.shell.visible)
			if v.shell.visible:
				fittings(v.guide)
				verify(is_equal_approx(v.guide.clock,app.world.actors[q.side].guide.clock),"shared clock across handoff")
			if q.step!=1:continue
			if DisplayServer.get_name()!="headless":
				var want=Guide.theatre(app.world.actors[q.side].guide.clock,.0,false)
				verify(v.shade.get_instance_shader_parameter("play")==want,"projected guard keeps walking")
			fields+=1
			if q.variant==3:
				kept+=1
				if stamp<.0:stamp=q.pos.x
				verify(q.pos.x==stamp,"guard stays at cast point")
				if q.fan_back():
					caught+=1
					verify(not v.shell.visible and v.shade.is_visible_in_tree(),"body passed back, imprint remains")
			verify(v.shade.mesh==v.canopy.mesh and v.shade.get_blend_shape_value(0)==.0,"open paper remains after recall")
			verify(absf(v.pond.scale.x*v.shade.scale.x*.255-q.radius*.01)<.0002,"imprint brim tracks gameplay")
			var facing=(v.pond.basis*v.shade.basis.y).normalized().dot(v.Undertow.FACE.z)
			verify(facing>.47 and facing<.77,"canopy stays oblique in play")
			if v.shell.visible and q.parasol_time()>.25 and q.parasol_time()<.94:
				verify(v.shell.basis.y.normalized().is_equal_approx((v.pond.basis*v.shade.basis.y).normalized()),"cast and imprint share their hanging angle")
		if fields==2:overlap+=1
		verify(solid==1,"one physical umbrella in live combat "+str(k))
		if k in [290,363,472,566]:await save_frame("fight%03d"%k)
	verify(kept==300 and overlap==120 and caught>120,"tier three plus first-tier recast")
	print("Soul parasol ",count," checks, ",faults," errors. Flight ",away,", guard ",kept,", shared ",overlap,", imprint ",caught)
	if faults:
		app.audio.silence()
		quit(1)
		return
	# Use the shipped close path. Its final audio callback runs in wall
	# time, even on a test that has just simulated several hundred ticks.
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	if not app.quitting:quit(5)
