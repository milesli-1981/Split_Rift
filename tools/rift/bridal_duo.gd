extends SceneTree
## Frame-accurate 60 fps study of the six takes from a single skeleton.
## -- --test --check measures framing headlessly. --proof renders a contact
## sheet for the two views. Full output goes to build/bridal_duo or --out.
const Study=preload("res://rift/presentation/study.gd")
const R=preload("res://rift/game/roster.gd")
const W=1080
const TOP=1012
const BOT=904
const RATE=60.
const KEYS=["","Thumb4","Index4","Middle4","Ring4","Pinky4","Middle1"]
const PROOF_KEYS=[
	[0,123,202,285,358,412,474,535,622,654,708,746,811,959],
	[0,87,121,189,302],
	[10,55,85,93,104,108,127,164,210,226,238,245,272,284],
	[1,39,51,82,127],
	[3,42,68,132],
	[0,23,63,77,125,175]]

func _initialize():go.call_deferred()

func stage_window(height,space=null):
	var vp=SubViewport.new()
	vp.size=Vector2i(W,height)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.msaa_3d=Viewport.MSAA_4X
	if space:vp.world_3d=space
	else:vp.own_world_3d=true
	root.add_child(vp)
	return vp

func blur(track,i,spread):
	var out=Vector3.ZERO
	var den=0.
	var bound=ceili(2.8*spread)
	for j in range(-bound,bound+1):
		var w=exp(-.5*j*j/(spread*spread))
		out+=w*track[clampi(i+j,0,track.size()-1)]
		den+=w
	return out/den

func room(cam,target,tip,height):
	var diff=cam.basis.transposed()*(tip-target)
	return .5-maxf(absf(diff.x)*height/W,absf(diff.y))/cam.size

func go():
	var args=OS.get_cmdline_user_args()
	var check=args.has("--check")
	var proof=args.has("--proof")
	if not args.has("--test") or (not check and DisplayServer.get_name()=="headless"):
		printerr("Supply -- --test and a renderer, or -- --test --check for headless.")
		quit(2)
		return
	var folder="res://build/bridal_duo"
	if args.has("--out"):
		var slot=args.find("--out")+1
		if slot>=args.size() or args[slot].begins_with("--"):
			quit(2)
			return
		folder=args[slot]
	folder=ProjectSettings.globalize_path(folder)
	if not check and DirAccess.make_dir_recursive_absolute(folder)!=OK:
		printerr("Cannot create ",folder)
		quit(3)
		return
	var vp=stage_window(TOP)
	var s=Study.new(1,R.BRIDE)
	vp.add_child(s)
	s.clean=true
	if s.tracks.size()!=12:
		printerr("Rebuild the sleeve cache before shooting.")
		vp.free()
		quit(3)
		return
	var a=s.actor
	var c=s.stage.camera
	s.point(0)
	s.stage.backdrop.scale*=1.25
	for land in s.stage.islands:land[0].visible=false
	var vp2=stage_window(BOT,vp.find_world_3d())
	var d=Camera3D.new()
	d.environment=c.environment
	d.projection=Camera3D.PROJECTION_ORTHOGONAL
	d.far=100.
	vp2.add_child(d)
	c.make_current()
	d.make_current()
	var lo=0
	var issue=0
	var pretty=Image.create(W,TOP+BOT+4,false,Image.FORMAT_RGB8)
	pretty.fill(Color("#7d5133"))
	pretty.fill_rect(Rect2i(0,TOP+1,W,1),Color("#f5cb83"))
	var photos=Image.create(6*225,8*400,false,Image.FORMAT_RGB8)
	var tile=0
	for take in 6:
		s.orbit_offset=[.34,.3,.28,.28,.34,.36][take]-s.yaw
		s.select(take)
		if take==5:s.stage.backdrop.position+=c.basis.y*2.13
		# Retain the exact same chapter boundaries as the finished soundtrack.
		var count=roundi(30.*s.duration)*2
		var joint="RightHand" if take in [2,5] else "LeftHand"
		var both=["LeftHand","RightHand"]
		d.rotation=Vector3(-[.255,.197,.165,.173,.11,-.085][take],[.446,.394,.436,.21,.28,.397][take],.0)
		var top=Vector3(.20,[1.03,.89,1.25,1.04,.79,1.0][take],.0)
		c.size=[4.57,4.79,4.96,4.46,4.14,4.29][take]
		var centers=[]
		var detail=[]
		var big=[]
		var actor_positions=[]
		for k in count:
			s.seek(k/RATE)
			var important=[]
			var whole=[]
			for h in both:
				for tag in KEYS:
					var p=a.pivot.to_global(a.place(h+tag))
					whole.append(p)
					if h==joint:important.append(p)
			# Aim around the middle knuckle. Leave screen space in front of the fingers.
			centers.append(important[0]*.22+important[6]*.38+important[3]*.34+important[1]*.06)
			detail.append(important)
			big.append(whole)
			actor_positions.append(a.position)
		var closest=1.
		var outer=1.
		var out_k=0
		var in_k=0
		var max_step=.0
		var last=Vector3.ZERO
		var headroom=Vector2.ONE
		var limits=Vector2.ZERO
		var targets=[]
		var sizes=[]
		var min_size=[1.10,1.01,.995,1.032,1.185,.897][take]
		for k in count:
			var focus=blur(centers,k,21. if take!=2 else 15.)
			var span=1.
			for tip in detail[k]:
				var v=d.basis.transposed()*(tip-focus)
				span=maxf(span,maxf(absf(v.x)*BOT/W,absf(v.y))/.352)
			targets.append(focus)
			sizes.append(maxf(min_size,span))
		# Use an envelope around the entire rush, not a bump at each fast finger.
		for k in count:
			var scale=min_size
			for j in range(maxi(0,k-51),mini(k+52,count)):
				scale=maxf(scale,min_size+(sizes[j]-min_size)*(1.-smoothstep(.0,50.,absf(j-k)*1.)))
			d.size=scale
			var center=targets[k]
			var mark=top
			if take==1:mark+=Vector3.RIGHT*actor_positions[k].x*.56
			for p in detail[k]:
				var r=room(d,center,p,BOT)
				if r<closest:
					closest=r
					in_k=k
			for p in big[k]:
				var r=room(c,mark,p,TOP)
				if r<outer:
					outer=r
					out_k=k
				var v=c.basis.transposed()*(p-mark)
				var uv=Vector2(.5+v.x*TOP/float(W)/c.size,.5-v.y/c.size)
				headroom=headroom.min(uv)
				limits=limits.max(uv)
			if k>0:max_step=maxf(max_step,(center-last).slide(d.basis.z).length()/d.size*BOT)
			last=center
			if check or (proof and k not in PROOF_KEYS[take]):continue
			s.seek(k/RATE)
			if take==4:
				# Attenuate the hit flash just for this comparative recording.
				for mat in a.cells:mat.set_shader_parameter("impact",.147*mat.get_shader_parameter("impact"))
			c.position=mark+c.basis.z*22.7
			d.position=center+d.basis.z*22.7
			await process_frame
			await RenderingServer.frame_post_draw
			var upper=vp.get_texture().get_image()
			var lower=vp2.get_texture().get_image()
			if upper.get_width()!=W or lower.get_width()!=W:quit(3);return
			upper.convert(Image.FORMAT_RGB8)
			lower.convert(Image.FORMAT_RGB8)
			pretty.blit_rect(upper,Rect2i(0,0,W,TOP),Vector2i.ZERO)
			pretty.blit_rect(lower,Rect2i(0,0,W,BOT),Vector2i(0,TOP+4))
			if proof:
				var sample=pretty.duplicate()
				sample.resize(225,400,Image.INTERPOLATE_LANCZOS)
				photos.blit_rect(sample,Rect2i(0,0,225,400),Vector2i(tile%6*225,tile/6*400))
				tile+=1
			if pretty.save_jpg(folder+("/preview" if proof else "/cut")+"%04d.jpg"%(lo+k),.986)!=OK:quit(4);return
		print("Take ",take," n ",count," minimum top ",snappedf(outer,.001),"@",out_k," bounds ", headroom.snapped(Vector2.ONE*.001)," ",limits.snapped(Vector2.ONE*.001)," detail ",snappedf(closest,.001),"@",in_k," step ",snappedf(max_step,.1)," px")
		if minf(closest,outer)<.043:issue+=1
		lo+=count
	if proof and not check:
		photos.get_region(Rect2i(0,0,1350,1600)).save_jpg(folder+"/proof.jpg",.96)
		photos.get_region(Rect2i(0,1600,1350,1600)).save_jpg(folder+"/second.jpg",.96)
	print("Total ",lo," frames. Framing issues ",issue)
	vp2.free()
	vp.free()
	quit(0 if issue==0 and lo==2104 else 1)
