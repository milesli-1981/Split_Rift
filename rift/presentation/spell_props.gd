extends Node3D
## Close-up props keep one fixed pool per role. They respond only to the
## pilot's clock, including during pause, rollback and an early second bomb.
const R=preload("res://rift/game/roster.gd")
const F=preload("res://rift/presentation/form.gd")
const O=preload("res://rift/presentation/ornament.gd")
const D=preload("res://rift/game/duel.gd")
const Thunder=preload("res://rift/presentation/thunder.gd")
const ATM=preload("res://rift/stages/passage.gdshader")
const FLIGHT=preload("res://rift/presentation/sashes.gdshader")
const BIRDS=preload("res://rift/stages/egret.res")
const LAMPS=preload("res://rift/stages/lantern.res")
const Forge=preload("res://rift/presentation/forge.gd")
const GROUND=[Vector2(196.,638.),Vector2(633.,618.),Vector2(288.,566.),Vector2(511.,716.)]
var hero:int
var objects=[]
var blows=[]
var streamers=[]
var lights=[]
var low:bool
var t:float
var home:Vector2
var rider:Vector2

func _init(id:int):
	hero=id
	var mat=ShaderMaterial.new()
	mat.shader=FLIGHT
	mat.set_shader_parameter("role",hero)
	mat.render_priority=-29
	var thread=PlaneMesh.new()
	thread.size=Vector2.ONE
	thread.subdivide_width=82
	thread.subdivide_depth=4
	for i in [0,2,0,9,6,7][hero]:
		var n=F.put(self,thread,mat,Vector3(0.,0.,-5.85))
		n.custom_aabb=AABB(Vector3(-4.1,-4.55,-.11),Vector3(8.2,9.1,.22))
		n.set_instance_shader_parameter("strand",float(i))
		streamers.append(n)
	var paint=ShaderMaterial.new()
	paint.shader=preload("res://rift/presentation/manifest.gdshader")
	paint.set_shader_parameter("role",hero)
	paint.render_priority=-25
	var surface=PlaneMesh.new()
	surface.size=Vector2.ONE
	surface.subdivide_width=[0,199,3,51,33,117][hero]
	surface.subdivide_depth=[0,17,5,2,2,15][hero]
	for i in [0,1,1,6,23,3][hero]:
		var mesh=F.put(self,surface,paint,Vector3(0.,0.,-5.49))
		mesh.custom_aabb=AABB(Vector3(-4.1,-4.6,-2.),Vector3(8.2,9.2,4.))
		mesh.set_instance_shader_parameter("part",float(i))
		blows.append(mesh)
	var coat=ShaderMaterial.new()
	match hero:
		R.BRIDE,R.QIN:
			coat.shader=ATM
			for i in 6:
				var n=F.put(self,LAMPS if hero==R.BRIDE else BIRDS,coat,Vector3.ZERO)
				n.set_instance_shader_parameter("air",Color("365173"))
				objects.append(n)
				if hero==R.BRIDE:
					var lamp=O.rune(self,Vector3.ZERO,Color("ff661f"),1.,0,1.)
					lamp.basis=Basis.IDENTITY
					lights.append(lamp)
		R.SEAL:
			for i in 9:objects.append(O.paper(self,O.GOLD))
			for i in GROUND.size():
				var bolt=Thunder.new(false,false)
				add_child(bolt)
				lights.append(bolt)
		R.BEAST:
			for i in 3:objects.append(F.familiar(self))
		R.FORGE:
			var ding=Forge.new(D.RELIC,D.KILN)
			add_child(ding)
			objects=[ding,Forge.bronze(self,Forge.HAMMER),Forge.jet(self,-3.9)]

# Keep the complete silhouette inside the owner's half. A player can
# activate the spell while already travelling along the centre divider.
func _place(n:Node3D,where:Vector2,rot:Basis,size:float,radius:float,z:float=-5.18)->bool:
	var scale_=minf(size,maxf(.0,minf(where.x-9.,791.-where.x))/radius)
	if low:scale_*=.74
	n.visible=scale_>.025 and where.y>66. and where.y<884.
	if not n.visible:return false
	n.position=Vector3((where.x-400.)*.01,(450.-where.y)*.01,z)
	n.basis=rot.scaled_local(Vector3.ONE*scale_)
	return true

func play(p,quiet:bool):
	low=quiet
	t=p.blast_age
	home=p.blast_origin
	rider=p.pos
	for i in blows.size():
		var blow=blows[i]
		blow.visible=t<1.81 and (not low or i%3==0)
		if not blow.visible:continue
		blow.set_instance_shader_parameter("verse",Vector4(t,home.x,home.y,float(low)))
		blow.set_instance_shader_parameter("seal_at",Vector4(rider.x,rider.y,0.,0.))
	for i in streamers.size():
		var part=streamers[i]
		part.visible=t<2.2 and (not low or i%3==0)
		if not part.visible:continue
		part.set_instance_shader_parameter("verse",Vector4(t,home.x,home.y,float(low)))
		part.set_instance_shader_parameter("seal_at",Vector4(rider.x,rider.y,0.,0.))
	match hero:
		R.BRIDE:_lanterns()
		R.SEAL:_heavens(p.purge_sites)
		R.BEAST:_foxes()
		R.FORGE:_kiln()
		R.QIN:_river()

func _lanterns():
	for i in 6:
		var n=objects[i]
		var lamp=lights[i]
		var j=floori(i*.5)
		var d=1.-2.*(i%2)
		var u=t-.563-.208*j-.074*(i%2)
		var enter=smoothstep(.0,.538,u)
		var rise=smoothstep(.11,1.86,u)
		var leave=smoothstep(1.303,1.978,u)
		var a=u*3.1+1.74*i
		var at=home.lerp(Vector2(400.+d*(221.+43.*j),496.+j*53.),enter)
		at.x+=d*(26.*sin(a)-42.*rise*rise)
		at.y+=11.*sin(a*.86)-322.*rise
		var wt=.0
		if j==2:
			var join=smoothstep(1.603,2.143,t)
			at=at.lerp(rider+Vector2(d*(99.+16.*sin(a)),-22.+31.*sin(a)),join)
			wt=lerpf(wt,.351,join)*(1.-smoothstep(2.62,2.99,t))
		if low and j==1:wt=.0
		var rot=Basis(Vector3.BACK,.186*sin(a+.346))*Basis(Vector3.UP,.35*cos(a))
		lamp.visible=_place(n,at,rot,wt,96.)
		if not lamp.visible:continue
		n.set_instance_shader_parameter("current",Vector4(u*1.31+i,1.,.014,1.57))
		lamp.position=n.position+Vector3(0.,.058,.13)
		lamp.scale=Vector3.ONE*2.68*n.scale.x
		O.bright(lamp,.81+.14*cos(a*2.81),a)

func _heavens(sites:PackedVector2Array):
	for i in 9:
		var n=objects[i]
		var u=t-.026*i
		var rise=smoothstep(.0,.515,u)
		var a=TAU*(float(i)/9.-.175)+.491*u+.069*sin(i+u*6.)
		var rim=Vector2.from_angle(a)
		var at=home.lerp(Vector2(429.,412.)+rim*Vector2(303.,246.),rise)
		var fall=smoothstep(.52,1.461,u)
		at.y+=264.*fall
		at.x+=23.*sin(i+u*3.)
		var wt=rise*(1.-smoothstep(.81,1.456,u))
		var lean=.43*rim.x+.178*cos(a*3.)
		if i in [0,4]:
			var join=smoothstep(.76,1.49,t)
			at=at.lerp(rider+Vector2.from_angle(i*PI*.25+t*2.94)*Vector2(108.,74.),join)
			wt=lerpf(wt,.655,join)*(1.-smoothstep(2.62,2.99,t))
		elif low and i%2!=0:wt=.0
		var pose=Basis(Vector3.BACK,-lean)*Basis(Vector3.RIGHT,PI*.5-.264*fall)
		if not _place(n,at,pose,wt,51.):continue
		n.scale*=Vector3(.34,.56,.836)
		n.set_instance_shader_parameter("breeze",Vector3(t*1.392,i*.77,fall))
	# Aim at actual swept threats, with four anchors when the lane is empty.
	for i in lights.size():
		var bolt=lights[i]
		var dt=t-D.ACCENTS[R.SEAL][i]*D.STEP
		var target=GROUND[i]
		var best=149.*149.
		for site in sites:
			var error=site.distance_squared_to(GROUND[i])
			if error<best:
				best=error
				target=site
		target=target.clamp(Vector2(161.,475.),Vector2(639.,746.))
		bolt.position=Vector3((target.x-400.)*.01,(450.-target.y)*.01,-5.15)
		bolt.basis=Basis.IDENTITY.scaled(Vector3(.808,.89,.808))
		bolt.discharge(dt,i*3.134+1.2,low,1.04 if not low else .493)

func _hunt(i:int,u:float,sign_:float)->Vector2:
	var bend=Vector2(400.+sign_*(278.-23.*i),544.+29.*i)
	var top=Vector2(402.+sign_*186.,195.+79.*i)
	var at=home.lerp(bend,smoothstep(.0,.464,u)).lerp(top,smoothstep(.405,1.336,u))
	at.y-=65.*sin(u*5.28)
	at.x+=sign_*43.*sin(u*4.67)
	if i==2:
		var watch=rider+Vector2.from_angle(1.71+u*3.36)*Vector2(101.,83.)
		at=at.lerp(watch,smoothstep(.648,1.564,u))
	return at

func _foxes():
	for i in 3:
		var u=t-.103-.198*i
		var d=-1.+2.*(i%2)
		var at=_hunt(i,u,d)
		var step=at.direction_to(_hunt(i,u+.022,d))
		var turn=step.angle_to(Vector2.UP) if step.length()>.01 else .0
		var orient=Basis(Vector3.BACK,turn)*Basis(Vector3.RIGHT,-.29)*F.PURSUIT
		var wt=smoothstep(.0,.294,u)*(.892-.041*i)
		if i==2:wt*=(1.-.31*smoothstep(1.,1.67,u))*(1.-smoothstep(2.639,2.991,t))
		else:wt*=1.-smoothstep(.755,1.268,u)
		if low and i==1:wt=.0
		var n=objects[i]
		if not _place(n,at,orient,wt*.83,102.):continue
		n.set_instance_shader_parameter("flight",Vector4(t*1.69+i,.0,.0,.93))

func _kiln():
	var ding:Forge=objects[0]
	var mallet:MeshInstance3D=objects[1]
	var fan:MeshInstance3D=objects[2]
	var contact=D.CONTACT[R.FORGE]*D.STEP
	var after=t-contact
	var up=smoothstep(.0,.363,t)
	var drop=smoothstep(.381,contact,t)
	var open=smoothstep(.041,.223,after)*(1.-smoothstep(.62,1.313,after))
	var hit=(1.-smoothstep(.0,.242,absf(after)))*smoothstep(-.035,.012,after)
	var lift=sin(PI*clampf(after/.276,.0,1.))
	var away=smoothstep(.85,1.54,after)
	var pos=Vector2(400.,515.+113.*(1.-up)+19.*lift+39.*away)
	var size=2.66*up*(1.-away)
	var lite=.55 if low else 1.
	if _place(ding,pos,Basis.IDENTITY,size,106.,-5.42):
		ding.furnace(t,open,hit*.36,.0,lite)
		ding.crown.rotation.y=.37*sin(t*3.6-.75)
		# Wait for contact before lifting the lid.
		ding.lid.position.y=maxf(.0,open*(.256+.048*sin(13.*t)))
		ding.flare.hide()
	# The transformed finial and the actual striking face meet on frame
	# CONTACT in either effects setting. No renderer timer drives the sweep.
	var finial=ding.transform*ding.crown.transform*ding.lid.transform*Vector3(0.,.737,.0)
	var scale_=1.93*up*(1.-smoothstep(.16,.603,after))*(.74 if low else 1.)
	var angle=PI*.5+.697*(1.-drop)+.944*smoothstep(.0,.45,after)
	mallet.visible=scale_>.012
	if mallet.visible:
		mallet.basis=Basis(Vector3.BACK,angle)*Basis(Vector3.UP,.41*(1.-drop))
		mallet.scale=Vector3.ONE*scale_
		var swing=Vector3(-1.4,.413,.0)*(1.-drop)+Vector3(.45,.92,.0)*smoothstep(.0,.28,after)
		mallet.position=finial+mallet.basis.x*.493+swing
		Forge.heat(mallet,t,.28+.38*drop,.0,.31*hit)
	fan.position=Vector3(.0,.972,-3.24)
	fan.scale=Vector3(6.9,5.92,1.)
	Forge.flow(fan,after,3.,lite*float(after>=.0 and after<=.641),1.)

func _river():
	for i in 6:
		var u=t-.205-.116*i
		var rise=smoothstep(.0,1.646,u)
		var glide=sin(PI*rise)
		var at=home.lerp(Vector2(118.+86.*i,166.+59.*i),rise)
		var angle=.12+.638*rise+.076*sin(float(i)*2.74)
		at.x+=glide*(58.-6.*i+33.*sin(i*2.13))
		at.y-=glide*(193.-33.*i)
		var wt=(.579-.041*(i%3))*smoothstep(.0,.369,u)*(1.-smoothstep(1.211,1.643,u))
		if low and i%3!=0:wt=.0
		var bird=objects[i]
		var rot=Basis(Vector3.BACK,angle)*Basis(Vector3.RIGHT,-.602-.19*sin(u*3.3+i))
		if not _place(bird,at,rot,wt,126.):continue
		bird.set_instance_shader_parameter("current",Vector4(u*1.62+.477*i,.0,.036,1.556))
