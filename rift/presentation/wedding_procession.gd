extends Node3D
## Both scales use the same paper masks, silk and clock. Near the body,
## each soul first rises from the open lid in chest space. A second row
## forms up behind the playfield while the first row clears the sleeve.
const F=preload("res://rift/presentation/form.gd")
const RELIC=preload("res://rift/models/wedding_party.glb")
const LITTER=preload("res://rift/models/wedding_litter.glb")
const BRUSH=preload("res://rift/presentation/wedding_silk.gdshader")
const CARVING=preload("res://rift/presentation/sedan.gdshader")
const PHOENIX=preload("res://rift/models/phoenix_silk.png")
const WAKE=preload("res://rift/presentation/wraith_trail.gdshader")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const HIT=D.CONTACT[R.BRIDE]*D.STEP
const PAIRS=9
var souls=[]
var streams=[]
var bearers=[]
var sedan
var t=.0
var low=false
var curtain=.0
var centre=Vector2.ZERO
var seats=[]
var count=0
var launch=Vector2.ZERO
var stage=false
var age=.0

static func carriage_material(priority:int)->ShaderMaterial:
	var finish=ShaderMaterial.new()
	finish.shader=CARVING
	finish.set_shader_parameter("brocade",PHOENIX)
	finish.render_priority=priority
	return finish

func _init(field=false):
	stage=field
	name="HundredSpirits" if field else "FirstGuests"
	var source=RELIC.instantiate()
	var material=ShaderMaterial.new()
	material.shader=BRUSH
	material.render_priority=-23 if field else 5
	if field:
		var carriage=LITTER.instantiate()
		sedan=shape(carriage.get_node("Sedan").mesh,carriage_material(-24))
		carriage.free()
		for j in 4:bearers.append(shape(source.get_node("Porter").mesh,material))
		for j in PAIRS:
			for s in [-1,1]:
				var what="Standard" if j in [1,6] else ("Veil" if j in [2,4,7] else "Lantern")
				souls.append(shape(source.get_node(what).mesh,material))
	else:
		for who in ["Lantern","Veil","Lantern","Veil","Lantern"]:
			souls.append(shape(source.get_node(who).mesh,material))
		var brush=ShaderMaterial.new()
		brush.shader=WAKE
		brush.render_priority=6
		var shape_=PlaneMesh.new()
		shape_.size=Vector2.ONE
		shape_.subdivide_width=35
		for i in souls.size():
			var w=F.put(self,shape_,brush,Vector3.ZERO)
			w.custom_aabb=AABB(Vector3(-4.,-4.,-3.),Vector3(8.,8.,7.))
			streams.append(w)
	source.free()
	hide()

func shape(geometry,paint):
	var n=F.put(self,geometry,paint,Vector3.ZERO)
	n.extra_cull_margin=.678
	n.hide()
	return n

func reveal(obj,origin:Vector3,spin:Basis,size:float,seed_:float,phase:float,strength:float,solid=.0):
	obj.visible=size>.007 and strength>.008
	if not obj.visible:return
	obj.transform=Transform3D(spin.scaled_local(Vector3.ONE*maxf(.001,size)),origin)
	obj.set_instance_shader_parameter("chant",Vector4(t,phase,strength,seed_))
	obj.set_instance_shader_parameter("rite",Vector4(solid,float(low),.0,.0))
	count+=1

func near_lid(a,box,pose):
	t=a.rite_age
	low=a.reduced
	count=0
	visible=t>.342 and t<1.606 and box.gate>.015
	if not visible:return
	var field=box.to_field
	var align=box.case_.basis.orthonormalized()
	var view=Basis.IDENTITY
	if field:view=a.pivot.basis.inverse()*Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-.785)
	var base:Vector3=box.exit
	var heading=view if field else Basis(Vector3.UP,-.213)
	var small=1. if not field else 1.46
	for i in souls.size():
		var who=souls[i]
		var u=(t-.344-i*.096)/(.57+i*.036)
		var path=maxf(.0,u)
		var hand=1. if i%2==0 else -1.
		var outward=hand*(1. if not field else -1.)
		var visibility=smoothstep(.0,.19,u)*(1.-smoothstep(.53,.992,u))*box.gate
		if low and i>1:visibility=.0
		if field and box.limit_at<198. and hand>.0:outward*=.71
		var drift=outward*((.248+.159*i)*path+.341*path*path)
		var upward=(1.217-.143*i)*path+.318*path*path
		var air=Vector3(drift,upward,.101*path-.57*path*path)
		var o=base+align.z*.126*smoothstep(.0,.31,u)*small
		o+=view*air*small
		var size=(.416-.023*i)*small*smoothstep(.0,.335,u)
		size*=1.-.29*smoothstep(.52,1.,u)
		var motion=Basis.from_euler(Vector3(.182*(1.-u),-.28*outward+.28*sin(3.*u+i),-outward*(.19+.47*u)))
		# Let the mask lead. Its sleeve comes out of the mouth before
		# the last part of the hem has appeared.
		var facing=heading*motion
		reveal(who,o-facing.y*size*.34,facing,size,i*3.465,path*2.1,visibility*.79)
		var cord=streams[i]
		cord.visible=visibility>.009
		if not cord.visible:continue
		cord.transform=Transform3D(view,base)
		var v3=view.inverse()*(o-base)
		cord.set_instance_shader_parameter("jet",Vector4(v3.x,v3.y,v3.z,.0))
		cord.set_instance_shader_parameter("verse",Vector4(t,i*2.814,visibility*(.29 if low else .87),.076+.051*u))

static func plane(at:Vector2,z:float):
	return Vector3((at.x-400.)*.01,(450.-at.y)*.01,z)

func flood(seconds:float,start:Vector2,hero_pos:Vector2,quiet:bool,portrait=false):
	t=seconds
	low=quiet
	count=0
	launch=start
	visible=t>.376 and t<2.53
	if not visible:return
	var crest=smoothstep(.476,.898,t)
	var rush=smoothstep(HIT,1.665,t)
	var sweep=smoothstep(.71,1.83,t)
	var hush=.69 if low else 1.
	# The sedan resolves behind the masks. Momentum turns the very front
	# row outwards exactly on the simulation's one clear frame.
	var faint=1.-smoothstep(1.62,2.249,t)
	var air=smoothstep(.494,.955,t)
	centre=start.lerp(Vector2(440.-79.*sweep,300.+147.*rush),air)
	centre.y+=8.*sin(t*8.36)+14.*sin(t*4.67)
	var spin=-.762+.951*smoothstep(.92,2.37,t)
	var frame=Basis.from_euler(Vector3(.179+.029*sin(t*6.4),spin,.035*sin(t*7.8)))
	var size=air*(.61+.827*rush+.15*smoothstep(.83,1.35,t))*(.91 if low else 1.)
	var light=faint*smoothstep(.567,.847,t)*hush
	if portrait:
		# Leave the canopy and face unobscured in the front portrait.
		centre.x+=air*(153.+131.*rush)
		centre.y+=air*(-56.+93.*rush)
		size*=.773
		light*=.81
	var point=plane(centre,-5.21)
	_carry(point,frame,size,air,light)
	for i in souls.size():
		var side=1. if i%2 else -1.
		var row=floori(i/2.)
		var soul=souls[i]
		var start_at=.39+.064*row+.033*(i%2)
		var phase=t-start_at
		if phase<.0 or (low and row not in [0,1,4]):
			soul.hide()
			continue
		var line=float(row)/(PAIRS-1)
		var part=smoothstep(.0,.373+.111*line,phase)
		var rush_at=HIT+.068*row
		var ride=smoothstep(rush_at,rush_at+.694,t)
		var tail=smoothstep(.143,.962,phase)
		var ghost=sin(.934*i+t*5.1)
		var width=129.+56.*sin(.85*row)+74.*(1.-line)+50.*ghost
		var swing=22.*sin(2.33*t+line*4.)
		var target=Vector2(398.+side*(width+74.*ride)+swing,472.-267.*line+154.*ride+32.*ghost)
		if row==1:
			target=Vector2(397.+side*(225.+72.*ride),391.+67.*ride+24.*ghost)
		elif row>1:
			target.y+=134.*ride-15.*row
			target.x+=side*(64.+22.*cos(row))
		if portrait:
			target.x+=side*(93.+32.*cos(.82*row))
			target.y+=22.+73.*sin(1.29*row+.31)
		var xtra=side*58.*sin(PI*part)
		var anchor=start.lerp(target,part)
		anchor.x+=xtra
		anchor.y-=106.*sin(PI*part)
		var amplitude=(1.-smoothstep(.657,1.291,phase))*smoothstep(.0,.19,phase)
		var length_=(.553+.157*(1.-line)+.334*ride)*part
		if row in [0,1]:length_*=1.44
		if row>=3:length_*=.72
		if portrait:
			length_*=.693
			amplitude*=.756
		var face=Basis.from_euler(Vector3(.074-.17*ride,-.314*side+ghost*.176,-.12*side*ride+.053*ghost))
		var w=length_*(.51 if row!=1 else .73)*100.
		anchor.x=clampf(anchor.x,w-101.,901.-w) if portrait else clampf(anchor.x,w+11.,789.-w)
		anchor.y=maxf(anchor.y,72.+100.*length_*(1.74 if row==1 else 1.19))
		var near=1.-smoothstep(43.,129.,hero_pos.distance_to(anchor+Vector2.UP*length_*57.))
		amplitude*=1.-near*.76
		var z=-3.96-.087*row-.231*line
		reveal(soul,plane(anchor,z),face,length_,i*1.426,part,amplitude*hush*(.90 if row<3 else .54))

func _carry(point:Vector3,frame:Basis,size:float,air:float,light:float):
	reveal(sedan,point,frame,size,1.8,air,light,1.)
	seats.clear()
	for j in 4:
		var s=1. if j%2 else -1.
		var row=1. if j<2 else -1.
		# Both bars are rigid. A short step rocks each outer shoulder about
		# the pole instead of animating four disconnected figures.
		var dock=Vector3(s*.635,.0,row*1.17)
		var angle=.057*sin(12.17*t+j*2.13)
		var lean=Basis.from_euler(Vector3(.076+.041*row,angle,-.052*s+angle))
		var shoulder=Vector3(-s*.184,.856,.003)
		var perch=point+frame*dock*size
		seats.append(perch)
		var feet=perch-frame*lean*shoulder*(size*.896)
		reveal(bearers[j],feet,frame*lean,.896*size,j*.85,air,light*.963)

func crossing(clock:float,won:bool,quiet:bool):
	# On victory the procession draws near. A defeat tips the entire
	# party over, still attached to their poles, before the impact cut.
	visible=true
	t=clock+2.71
	low=quiet
	count=0
	var march=smoothstep(.0,3.49,clock) if won else smoothstep(.46,1.16,clock)
	var ride=sin(t*5.4)
	var scale_=lerpf(.762,1.328,march) if won else lerpf(.88,.658,march)
	var at=Vector2(248.-68.*march,449.+135.*march) if won else Vector2(575.+19.*march,466.+47.*march)
	at.y+=4.*ride*scale_
	var frame=Basis.from_euler(Vector3(.121,.544-.198*march if won else -.68,.024*ride+(.0 if won else 1.48*march)))
	var ink=smoothstep(.02,.73 if won else .3,clock)*(.95 if won else .76)
	var home=plane(at,.0)
	_carry(home,frame,scale_,1.,ink)
	for i in 4:
		var side=1. if i%2 else -1.
		var shift=Vector3(side*(1.092+.29*i),-.79+.17*i+.054*sin(4.*t+i),-1.65-i*.34)
		reveal(souls[i],home+shift*scale_,frame,.733*scale_,1.7*i,1.,ink*.83)
