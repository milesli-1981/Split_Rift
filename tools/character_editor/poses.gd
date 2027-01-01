extends "res://tools/rift/web_media.gd"
## In-editor motion studies from actual gameplay pose functions.
func bake():
	folder=OS.get_cmdline_user_args()[0]
	stage()
	const SIDE=448
	view.size=Vector2i(SIDE,SIDE)
	camera.position=Vector3(0,2.7,16)
	camera.rotation.x=-.165
	camera.size=3.11
	for i in 6:
		var args=OS.get_cmdline_user_args()
		if args.size()>1 and int(args[1])!=i:continue
		var hero=Fighter.new(i)
		# The additive glow only composites correctly over the live stage.
		if hero.guide:hero.guide.fire.layers=0
		view.add_child(hero)
		hero.scale=Vector3.ONE*Battle.SIZE[i]
		hero.position=-hero.basis.y*1.10
		hero.rotation.y=[-.39,-.34,-.34,-.31,-.47,-.22][i]
		var sheet=Image.create(SIDE*8,SIDE*8,false,Image.FORMAT_RGBA8)
		for j in 60:
			var slot=j/12
			var p=D.Pilot.new(0,i)
			var u=(j%12)/12.
			var t=1.05+u*2.
			p.energy=30
			match slot:
				1:p.move=Vector2(sin(TAU*u),-.4)
				2:
					p.charging=true
					p.charge=R.CHARGE[i]*3.*(j%12)/11.
					p.tier=floori(p.meter()+.001)
					t=p.charge
				3:
					p.cast_age=u*.85
					p.cast_level=3 if p.cast_age<R.RELEASE[i] else 0
					p.release_meter=3.
					t=3.*R.CHARGE[i]+p.cast_age
				4:
					p.blast_age=u*1.32
					t=p.blast_age+4.
			hero.duel_pose(t,p,[],.1,roundi(t*60.))
			var frame=await photo()
			sheet.blit_rect(frame,Rect2i(0,0,SIDE,SIDE),Vector2i(j%8,j/8)*SIDE)
		save(sheet,"pose"+str(i),.88)
		hero.free()
		print("Saved poses ",i)
	quit(int(failed))
