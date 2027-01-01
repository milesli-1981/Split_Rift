extends RefCounted
## A full-width end paper in the existing lobby camera. Lazy loading means
## the phone only needs the one painting it is currently displaying.
const R=preload("res://rift/game/roster.gd")
const Party=preload("res://rift/presentation/wedding_procession.gd")
const WEATHER=preload("res://rift/presentation/falling.gdshader")
const PAGE=preload("res://rift/presentation/epilogue.gdshader")
const Reversal=preload("res://rift/presentation/reversal.gd")
const PLUM=preload("res://rift/ui/plum.png")
const SCALE=[2.79,2.31,2.71,2.095,2.26,2.96]
const YAW=[.44,.27,.371,-.082,.376,.56]
const ANGLE=[1.04,.217,-.44,-.18,-.148,-.37]
const REST=[-2.77,-2.97,-2.82,-2.6,-2.4,-3.45]
const CENTER=[4.03,4.86,4.04,3.84,4.12,4.02]
const AWAY=[4.42,3.51,4.11,4.19,4.36,3.9]
# On impact only the loose parasol and weather need to keep ticking.
var impact:float
const HIT=.50
const LOOSE=.55
var knockout:bool
var beats:Reversal
const COLOUR=["76ebd7","ea4943","ffbc55","fff2bf","ff8a33","b6caff"]
var hero:int
var won:bool
var party:Party
var center:float
var weather:ShaderMaterial
var landed=false
var released={}
var calves:Array[MeshInstance3D]=[]
var feet:Array[MeshInstance3D]=[]
var mount_home:Transform3D
var hammer_release:Transform3D

func _init(lobby,victory:bool,why:StringName):
	hero=lobby.hero
	impact=[3.12,2.48,1.84,1.84,1.84,1.84][hero]
	won=victory
	knockout=not won and why!=&"time"
	var stage=lobby.stage
	center=CENTER[hero] if won else AWAY[hero]
	lobby.actor.scale=Vector3.ONE*SCALE[hero]
	mount_home=lobby.actor.mount.transform
	lobby.target_yaw=YAW[hero] if won else ANGLE[hero]
	lobby.spin=lobby.target_yaw+(-.47 if won else .39)
	stage.paper.shader=PAGE
	stage.paper.set_shader_parameter("plain",knockout)
	if not knockout:stage.paper.set_shader_parameter("painting",load("res://rift/visions/fate_"+R.KEYS[hero]+".png"))
	stage.paper.set_shader_parameter("paper_tex",PLUM)
	stage.paper.set_shader_parameter("tincture",Color(COLOUR[hero]) if won else Color("759ebe"))
	stage.paper.set_shader_parameter("panel",.0 if won else 1.)
	stage.paper.set_shader_parameter("quiet",float(lobby.easy))
	if knockout:
		if hero==R.BRIDE:
			# Match the barefoot landing painting. Leave the combat mesh intact.
			var calf=_calf()
			lobby.actor.face.material_override.set_shader_parameter("barefoot",true)
			for i in 2:
				for mesh in [calf,_foot(i*2-1,calf.surface_get_material(0))]:
					var piece=MeshInstance3D.new()
					piece.mesh=mesh
					piece.layers=256
					lobby.actor.body.add_child(piece)
					if mesh==calf:calves.append(piece)
					else:feet.append(piece)
			_bride_step(.0)
		beats=Reversal.new(hero,why)
		stage.camera.add_child(beats)
		stage.paper.set_shader_parameter("defeat",load("res://rift/visions/tumble_"+R.KEYS[hero]+".png"))
		stage.paper.set_shader_parameter("card_scale",.92 if hero in [R.SEAL,R.FORGE,R.QIN] else 1.)
		stage.paper.set_shader_parameter("misfire",hero==R.SEAL)
	stage.paper.set_shader_parameter("inset",.225 if not won and hero in [R.SWORD,R.BEAST] else .0)
	stage.paper.set_shader_parameter("foot",Vector2(center,[7.41,7.44,7.32,7.34,7.57,7.46][hero]))
	stage.paper.set_shader_parameter("span",1.38 if hero in [R.FORGE,R.QIN] else 1.)
	for child in stage.get_children():
		if child is DirectionalLight3D:
			if child.shadow_enabled:
				child.light_color=Color("ffe8cf" if won else "b2c8ef")
				child.light_energy=1.17 if won else .81
			else:
				child.light_color=Color(COLOUR[hero]) if won else Color("c1d3ff")
				child.light_energy=.332 if won else .236
	var rim=DirectionalLight3D.new()
	rim.light_cull_mask=256
	rim.rotation_degrees=Vector3(-24,144,0)
	rim.light_color=Color(COLOUR[hero] if won else "bccffe")
	rim.light_energy=.69 if won else .42
	stage.add_child(rim)
	if not lobby.easy and not knockout:_air(stage.camera)
	if hero==R.BRIDE and won:
		party=Party.new(true)
		lobby.add_child(party)
		party.transform=Transform3D(stage.camera.basis,stage.origin+stage.camera.basis*Vector3(-4.,.0,-26.5))

# One instanced veil. Keep the paper clear of the stats and the face.
func _air(camera:Camera3D):
	var breeze=MultiMeshInstance3D.new()
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=QuadMesh.new()
	batch.instance_count=[38,28,17,24,54,20][hero]
	for j in batch.instance_count:batch.set_instance_transform(j,Transform3D.IDENTITY)
	batch.custom_aabb=AABB(Vector3(-10.,-7.,-27.),Vector3(11.,14.,13.))
	breeze.multimesh=batch
	breeze.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weather=ShaderMaterial.new()
	weather.shader=WEATHER
	weather.render_priority=16
	weather.set_shader_parameter("role",hero)
	weather.set_shader_parameter("won",won)
	breeze.material_override=weather
	camera.add_child(breeze)

func present(lobby,dt:float):
	var clock:float=lobby.clock
	if weather:weather.set_shader_parameter("clock",clock)
	var a=lobby.actor
	if knockout:
		if landed:
			if hero==R.BRIDE:_light_parasol(a,clock)
			return
		if clock>=impact:
			if hero==R.BRIDE:
				# Keep the live prop in the camera after the rider leaves.
				a.prop.reparent(lobby.stage.camera,false)
				a.prop.transform=_parasol_frame(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*2.48*SCALE[hero]),Vector3.ZERO),1.)
				a.canopy.set_blend_shape_value(0,.101)
				a.prop.show()
				_light_parasol(a,clock)
			landed=true
			# Finish the landing on paper. Stop IK and drapery work once covered.
			a.hide()
			beats.hide()
			if party:party.hide()
			lobby.stage.paper.set_shader_parameter("landed",true)
			return
		_tumble(lobby,dt)
		return
	if not won:
		_time_up(lobby,dt)
		return
	var entrance=1.-smoothstep(.0,1.07,clock)
	if lobby.spin_time<=0:
		var direction=lobby.target_yaw+.081*sin(clock*.843)
		lobby.spin=lerp_angle(lobby.spin,direction,1.-exp(-dt*3.9))
	a.rotation.y=lobby.spin
	a.position=Vector3(center-8.-.416*entrance,REST[hero]+sin(clock*1.41)*.034-.22*entrance,.0)
	_gesture(a.repose,clock)
	a.pose(clock,Vector2.ZERO,.0,10.,.0,.0,10.,dt)
	if hero==R.SWORD:
		lobby._keep_blade_in_view()
	elif hero==R.BRIDE:
		a.prop.visible=a.show_scale>.005
		party.crossing(clock,true,lobby.easy)

# A decision on points or remaining vitality cannot justify a knockout.
# Lower each weapon on the existing IK rig and leave the mount underfoot.
func _time_up(lobby,dt:float):
	var t:float=lobby.clock
	var breathe=sin(t*1.613)
	var drop=smoothstep(.15,1.32,t)
	var a=lobby.actor
	var r=a.repose
	if lobby.spin_time<=0:lobby.spin=lerp_angle(lobby.spin,lobby.target_yaw+.036*breathe,1.-exp(-dt*3.92))
	a.rotation.y=lobby.spin
	a.position=Vector3(center-8.,REST[hero]+.036*breathe,.0)
	r.coda=-drop
	r.final_time=t
	r.sample(hero,7.7+5.413*drop if hero==R.BRIDE else .0,drop)
	r.trunk=Vector3(.13+.024*breathe,-.08,.032)*drop
	r.gaze=Vector3(.32,-.23,.067)*drop
	a.pose(t,Vector2.ZERO,.0,10.,.0,.0,10.,dt)
	if hero==R.SWORD:lobby._keep_blade_in_view()
	elif hero==R.BRIDE:a.prop.visible=a.show_scale>.005

# Once knocked loose a prop continues in the original frame, independent
# of the tumbling torso. Restore the last solved local pose before the next
# IK pass, never accumulating an extra transform on a piece of equipment.
func _release(obj,base:Transform3D,axis:Vector3,angle:float,offset:Vector3):
	released[obj]=obj.transform
	obj.global_transform=Transform3D(Basis(axis.normalized(),angle)*base.basis,base.origin+offset)

# Screen space is used only for composing the shot. All the props are
# detached in world space, and share their point of contact with the ink.
func _hold(obj,view:Transform3D,local:Transform3D):
	released[obj]=obj.transform
	obj.global_transform=view*local

func _tumble(lobby,dt:float):
	var t:float=lobby.clock
	var a=lobby.actor
	var r=a.repose
	for obj in released:obj.transform=released[obj]
	released.clear()
	a.mount.transform=mount_home
	var strike=smoothstep(HIT-.018,HIT+.076,t)
	var recoil=strike*(1.-smoothstep(HIT+.107,.932,t))
	var miss=smoothstep(HIT-.026,HIT+.144,t)
	var u=clampf((t-LOOSE)/(impact-LOOSE),.0,1.)
	r.tumble=u
	var turn=smoothstep(.0,1.,u)
	var rise=4.*u*(1.-u)
	var fall=u*u
	var dazed=sin(44.*t)*recoil
	var yaw=ANGLE[hero]
	var direction:float=[1.,-1.,1.,-1.,-1.,1.][hero]
	var jolt=direction*(.091*recoil+.04*dazed)
	r.final_time=t
	r.coda=-1. if hero==R.FORGE else -miss
	r.sample(hero,.0,.0)
	r.amount=miss
	r.trunk=Vector3(-.28*recoil+.224*turn,.093*dazed,-jolt)
	r.gaze=Vector3(-.23*recoil+.29*turn,-.13*recoil,2.*jolt)
	r.ride=Vector3.ZERO
	var spin=Vector3(.0,yaw,.0)
	var thrust=Vector3.ZERO
	match hero:
		R.SWORD:
			# His shoulders answer the blade a fraction of a beat late.
			var sway=_pitch(u-.046)
			var slip=smoothstep(.595,.754,u)
			r.balance_sway=_pitch(u)
			r.echo=miss
			r.hip=Vector3(.0,-.135*absf(sway)*(1.-slip),.048*sway)
			r.trunk=Vector3(-.38*sway-.19*slip,.26*sway,-.14*sway)
			r.gaze=Vector3(.35*miss-.39*slip,-.21*sway,.11*sway)
		R.BRIDE:
			var stretch=smoothstep(.363,.811,t)
			var crouch=_brace(u)
			var reach=sin(PI*smoothstep(.255,.497,u))
			var tug=smoothstep(.54,.71,u)
			var trip=smoothstep(.556,.993,u)
			r.sample(hero,7.68+2.799*stretch+2.727*smoothstep(.86,1.8,t),1.)
			r.trunk+=Vector3(.19*tug-.17*recoil+.31*crouch,.19*turn,.111*rise-.23*sin(trip*PI)+.217*trip-.16*crouch+.14*reach)
			var rescue=smoothstep(.035,.146,u)*(1.-smoothstep(.229,.35,u))
			r.trunk.z+=.143*rescue
			r.gaze+=Vector3(-.13,-.34,.08)*rescue
			r.gaze+=Vector3(.23*tug-.22*recoil,-.31*turn,.113*turn)
			spin+=Vector3(.13*trip,-.26*rise+.22*trip+.37*crouch,-2.18*trip+.097*rise-.153*recoil-.29*tug*(1.-trip)+.11*reach)
			thrust=Vector3(.62*rise+.14*turn+.26*reach-.33*crouch,.43*rise-.32*rescue-.61*crouch+.23*tug-2.48*trip*trip,.21*rise-.31*crouch)
		R.SEAL:
			r.echo=rise
			r.trunk+=Vector3(-.19*rise,.243*turn,.126*dazed)
			r.gaze+=Vector3(-.48*rise,.21*dazed,.265*turn)
			spin+=Vector3(-.205*rise,.43*turn,.156*dazed+.296*turn)
			thrust=Vector3(-.17*rise,.763*rise-1.68*fall,.0)
		R.BEAST:
			var ding=smoothstep(.436,.513,u)
			r.gaze+=Vector3(-.397*rise+.36*ding,.26*strike,.16*turn)
			r.echo=rise
			r.accent=.28*miss
			spin+=Vector3(-.13*turn,-.24*rise,-.137*turn)
			thrust=Vector3(-.18*rise,.34*rise-.455*ding-.774*fall,.48*rise)
		R.FORGE:
			r.trunk+=Vector3(.19*fall,.17*strike,.18*recoil)
			r.gaze+=Vector3(-.536*rise,-.428*strike,-.176*turn)
			r.echo=smoothstep(.163,.571,u)
			spin+=Vector3(.093*turn,.18*rise,.169*recoil-.126*turn)
			thrust=Vector3(.03*rise,.193*rise-1.365*fall,.23*turn)
		R.QIN:
			var snap=smoothstep(.58,.86,u)
			r.trunk+=Vector3(.32*rise-.58*snap,.31*snap,-.08*turn)
			r.gaze+=Vector3(.26*rise-.56*snap,.867*snap,-.158*rise)
			spin+=Vector3(-.148*snap,.29*snap,-.287*snap)
			thrust=Vector3(.36*snap,.21*rise-.97*fall,.258*rise)
	if hero==R.BRIDE:a.scale=Vector3.ONE*SCALE[hero]
	var ground=Vector3(center-8.,REST[hero],.0)
	a.position=ground
	a.rotation=Vector3(.0,yaw,.0)
	a.pose(t,Vector2.ZERO,.0,10.,.29*recoil,.0,10.,dt)
	if not a.is_inside_tree():return
	var view=lobby.stage.camera.global_transform
	var eye:Transform3D=view.affine_inverse()
	var gear:Transform3D=a.mount.global_transform
	var item:Transform3D=a.prop.global_transform if a.prop else Transform3D.IDENTITY
	var rider:Transform3D=a.pet.global_transform if a.pet else Transform3D.IDENTITY
	var hammer:Transform3D=a.satellites[2].global_transform if hero==R.FORGE else Transform3D.IDENTITY
	var contact:Vector3
	match hero:
		R.SWORD:contact=eye*gear*Vector3(.0,.0214,.43)
		R.BRIDE:contact=eye*item.origin+Vector3(-.09,.56,.0)
		R.SEAL:contact=eye*a.pivot.to_global(a.place("Head"))+Vector3.UP*.6
		R.BEAST:contact=eye*item.origin+Vector3.DOWN*.22
		R.FORGE:contact=eye*a.pivot.to_global(a.place("RightHand"))
		R.QIN:contact=eye*item*Vector3(.142,-.081,.0)
	beats.begin(contact,t,HIT)
	if hero==R.SEAL and t<=HIT+dt:
		# Target the animated hairpin in the orthographic camera at the beat.
		lobby.stage.paper.set_shader_parameter("strike_at",Vector2(8.+beats.contact.x,4.5-beats.contact.y))
	if u<=.0:
		if hero==R.FORGE:hammer_release=eye*hammer
		beats.end()
		return
	# Rotate the rider about their centre of mass, not about their toes.
	var around=Vector3.UP*[3.18,2.99,2.51,2.46,2.33,2.12][hero]
	a.rotation=spin
	a.position=ground+thrust+around-a.basis.orthonormalized()*around

	if hero==R.BRIDE:
		# Roll about the hips after the stumble, then drop onto the forearms.
		var roll=smoothstep(.715,.998,u)
		var frame:Transform3D=eye*a.body.global_transform
		var hip=Vector3(0.,.93,0.)
		var along=Vector3(1.,-.095,.05).normalized()
		var down=Vector3(.0,-1.,.14).slide(along).normalized()
		var prone=Basis(along.cross(down),along,down)
		var delta=prone*frame.basis.orthonormalized().inverse()
		var turn_in_view=Basis.IDENTITY.slerp(delta,roll)
		a.global_transform.basis=view.basis*turn_in_view*eye.basis*a.global_transform.basis
		var approach=smoothstep(.79,1.,u)
		a.scale*=1.+.39*approach
		var target=(frame*hip).lerp(Vector3(-4.85,-1.24-.47*approach,frame.origin.z),roll)
		a.global_position+=view*target-a.body.to_global(hip)
	var face=eye*a.pivot.to_global(a.place("bone_5" if hero==R.SWORD else "Head"))
	var normal=view.basis.z
	match hero:
		R.SWORD:
			_lose_footing(a,view,eye*gear,u)
		R.BRIDE:
			_spin_parasol(a,view,eye*item,u)
			# The parasol tugs her right. The cloud slips out to the left,
			# under its own momentum, until it is completely out of shot.
			var slip=clampf((u+.045)/.604,.0,1.)
			_release(a.mount,gear,normal,.47*slip,view.basis*Vector3(-6.35,-3.14,-.56)*slip*slip)
		R.SEAL:
			_release(a.prop,item,normal,1.218*turn,Vector3(-1.27*turn,2.17*rise+.28*turn,-.31*turn))
			# The lightning kicks the cloud down while the rider flies up.
			var dive=clampf((u-.051)/.739,.0,1.)
			_release(a.mount,gear,normal,-.62*dive,view.basis*Vector3(.36,-4.65,-.33)*dive*dive)
		R.BEAST:
			_release(a.mount,gear,normal,1.814*turn,Vector3(-1.74*turn,.611*rise-1.892*fall,.0))
			_chime(a,view,eye*item,eye*rider,face,u)
		R.FORGE:
			_miss_catch(a,view,hammer_release if hammer_release!=Transform3D.IDENTITY else eye*hammer,face,u)
			_release(a.mount,gear,normal,-.483*turn,Vector3(1.85*turn,-.988*turn,-1.792*turn))
		R.QIN:
			_release(a.prop,item,normal,.136*turn,Vector3(-.311*turn,.368*rise-.964*fall,.414*turn))
			beats.lash(eye*a.prop.global_transform*Vector3(.142,-.061,.0),face,u)
	beats.end()

# An impact, two increasingly hurried corrections, then the nose dives.
func _pitch(u:float)->float:
	var pitch=-.76*smoothstep(.0,.089,u)+1.46*smoothstep(.089,.241,u)
	pitch-=1.22*smoothstep(.241,.37,u)
	pitch+=.91*smoothstep(.37,.477,u)
	return pitch-.43*smoothstep(.477,.56,u)-.99*smoothstep(.598,.701,u)

func _lose_footing(a,view:Transform3D,deck:Transform3D,u:float):
	var pitch=_pitch(u)
	var slip=smoothstep(.606,.746,u)
	var fall=clampf((u-.676)/.324,.0,1.)
	var support=Vector3(.0,.0214,-.085-.165*clampf(pitch*3.,-1.,1.))
	var pivot=deck*support
	var shift=Vector3(.49*pitch-.28*smoothstep(.0,.16,u),-.31*absf(pitch),.0)
	# Keep one foot planted. Once it slips, the rider falls under gravity
	# while the unloaded sword springs back up behind him.
	var rider=view.affine_inverse()*a.global_transform
	var lean=Basis(Vector3.BACK,.39*pitch-.21*_pitch(u-.056)-.36*slip)
	rider.origin=pivot+shift+lean*(rider.origin-pivot)
	rider.basis=lean*rider.basis
	var waist=rider.origin+Vector3.UP*2.72
	var roll=Basis(Vector3.BACK,-1.18*fall)
	rider.origin=waist+roll*(rider.origin-waist)+Vector3(.87*slip+.54*fall,-.49*slip-10.*fall*fall,1.2*slip)
	rider.basis=roll*rider.basis
	a.global_transform=view*rider
	var rebound=smoothstep(.701,.96,u)
	deck.basis=Basis(Vector3.BACK,pitch+1.73*rebound)*deck.basis
	deck.origin=pivot+shift+Vector3(-3.6*smoothstep(.672,.848,u),5.*rebound,-.5*rebound)-deck.basis*support
	_hold(a.mount,view,deck)

# Bare ankle, heel and arch. The top ring nests inside the calf.
static func _foot(side:int,skin:Material)->ArrayMesh:
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# height, centre along instep, half-width, half-depth
	var rings=[Vector4(.035,0,.033,.034),Vector4(-.006,0,.037,.039),
		Vector4(-.042,.005,.038,.052),Vector4(-.068,.027,.039,.08),
		Vector4(-.084,.047,.044,.094),Vector4(-.102,.046,.046,.097),
		Vector4(-.111,.043,.037,.086),Vector4(-.112,.045,.001,.003)]
	for j in rings.size():
		var p=rings[j]
		for i in 20:
			var a=i*TAU/20.
			var z=p.y+sin(a)*p.w
			var arch=.012*exp(-pow((z-.035)/.045,2.))*(1.-cos(a)*side)
			var y=p.x+arch*smoothstep(.068,.11,-p.x)
			mesh.set_color(Color("ffddd5").lerp(Color("efaaa4"),smoothstep(.067,.115,-y)*.56))
			mesh.add_vertex(Vector3(p.z*cos(a),y,z))
			if j==0:continue
			var b=(j-1)*20+i
			var c=(j-1)*20+(i+1)%20
			for idx in [b,b+20,c,c,b+20,c+20]:mesh.add_index(idx)
	for toe in 5:
		var rad=[.014,.011,.0095,.0085,.0075][toe]
		var x=side*[-.033,-.011,.007,.023,.037][toe]
		var base=rings.size()*20+toe*70
		for j in 7:
			var phi=PI*(j+.01)/6.02
			for i in 10:
				var a=i*TAU/10.
				mesh.set_color(Color("ffcbc3"))
				mesh.add_vertex(Vector3(x+rad*cos(a)*sin(phi),-.096+rad*sin(a)*sin(phi),.134-.004*toe+cos(phi)*(.032-.002*toe)))
				if j==0:continue
				var b=base+(j-1)*10+i
				var c=base+(j-1)*10+(i+1)%10
				for idx in [b,c,b+10,c,c+10,b+10]:mesh.add_index(idx)
	mesh.generate_normals()
	mesh.set_material(skin)
	return mesh.commit()

static func _calf()->ArrayMesh:
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile=[Vector2(0.,.034),Vector2(.13,.035),Vector2(.28,.042),Vector2(.58,.062),Vector2(.74,.063),Vector2(1.,.053)]
	for j in profile.size():
		var point=profile[j]
		for i in 20:
			var normal=Vector3(cos(i*TAU/20.),0.,sin(i*TAU/20.))
			mesh.set_normal(normal)
			mesh.set_color(Color("ffddd5").lerp(Color("bd898c"),smoothstep(.45,1.,point.x)*.76))
			mesh.add_vertex(normal*point.y+Vector3.UP*(point.x-.5))
			if j==0:continue
			var a=(j-1)*20+i
			var b=(j-1)*20+(i+1)%20
			for idx in [a,b,a+20,b,b+20,a+20]:mesh.add_index(idx)
	var skin=StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo=true
	skin.vertex_color_is_srgb=true
	skin.roughness=.72
	skin.emission_enabled=true
	skin.emission=Color("ac6656")
	skin.emission_energy_multiplier=.52
	mesh.set_material(skin)
	return mesh.commit()

# A brief compression between the second catch and the upward pull.
func _brace(u:float)->float:
	return smoothstep(.437,.538,u)*(1.-smoothstep(.55,.681,u))

func _light_parasol(a,clock:float):
	var clear=Vector3(10.,10.,10.)
	a.guide.light(a.prop.global_basis,impact if a.reduced else clock,.0,.0,1.,a.reduced,clear,clear)

func _parasol_frame(grip:Transform3D,u:float)->Transform3D:
	# First blown away, then the canopy banks back to catch her.
	var lifted=smoothstep(.0,.156,u)
	var bank=smoothstep(.091,.206,u)*(1.-smoothstep(.216,.365,u))
	var axis=Vector3(-.31,.63,-.714).normalized()
	var right=axis.cross(Vector3.BACK).normalized()
	var handle=Basis(right,axis,right.cross(axis)).scaled_local(grip.basis.get_scale())
	var high=grip.interpolate_with(Transform3D(handle,Vector3(-5.53,1.37,-21.36)),lifted)
	high.basis=Basis(high.basis.y.normalized(),1.28*smoothstep(.0,.385,u)-.24*smoothstep(.38,.74,u))*high.basis
	high.origin+=Vector3(-.94,.96,0.)*sin(PI*smoothstep(.0,.232,u))
	high.origin+=Vector3(-.26,1.21,0.)*bank
	high.basis=Basis(Vector3.BACK,.49*bank)*high.basis
	high.origin+=Vector3(-.61,.39,.0)*smoothstep(.34,.79,u)
	high.basis=Basis(Vector3.BACK,.32*sin(10.*u)*lifted*(1.-u))*high.basis
	var bank_back=smoothstep(.71,.993,u)
	high.origin+=Vector3(-.28,-.16,.0)*bank_back
	var canopy_axis=Vector3(.35,.9,-.36).normalized()
	var bank_turn=Quaternion(high.basis.y.normalized(),canopy_axis)
	high.basis=Basis(Quaternion.IDENTITY.slerp(bank_turn,bank_back))*high.basis.scaled_local(Vector3.ONE*(1.+.26*bank_back))
	return high

func _spin_parasol(a,view:Transform3D,grip:Transform3D,u:float):
	var high=_parasol_frame(grip,u)
	_hold(a.prop,view,high)
	a.prop.show()
	a.canopy.set_blend_shape_value(0,.101*smoothstep(.0,.156,u))
	var legs=_bride_step(u,(view.affine_inverse()*a.body.global_transform).basis.orthonormalized())
	a.face.material_override.set_shader_parameter("stumble",u)
	a.face.material_override.set_shader_parameter("crouch",_brace(u))
	var palm=view.affine_inverse()*a.pivot.to_global(a.place("RightHand"))
	beats.spool(high*Vector3(0.,-.125,0.),view.affine_inverse()*a.body.global_transform,legs[0],legs[1],u,palm)

func _bride_step(u:float,body_frame:Basis=Basis.IDENTITY)->Array:
	# A recovery step through the slack bight catches the second heel.
	var open=smoothstep(.085,.265,u)
	var pull=smoothstep(.427,.532,u)
	var hitch=sin(PI*smoothstep(.255,.497,u))
	var crossed=open-pull
	var crouch=_brace(u)
	var brace=Vector3(.065,.226,.084)*crouch
	# As the line takes her weight both heels kick back towards the parasol.
	brace+=Vector3(-.154,.064,-.071)*smoothstep(.682,.904,u)
	var l=brace+Vector3(-.028*crossed+.063*pull,.119*hitch+.024*pull,.054*open)
	var r=brace+Vector3(.028*crossed+.111*hitch-.063*pull,-.057*hitch,-.065*open)
	var ankles:Array[Vector3]=[Vector3(-.132,.117,-.009)+l,Vector3(.132,.117,-.009)+r]
	var axes:Array[Vector3]=[]
	for i in 2:
		# Keep the upper ends inside the pleats, including on the forward roll.
		var knee=Vector3((i*2-1)*.071,.58,-.035)+Vector3(.123,.208,.246)*crouch
		knee+=Vector3(.052,.0,-.058)*smoothstep(.63,.87,u)
		if i==0:knee+=Vector3(-.012,.057,.026)*hitch
		# The cord arrests the ankles while the knees keep travelling.
		var fold=smoothstep(.709,.953,u)
		var lag=sin(PI*smoothstep(.793,.998,u))
		var bend=fold*(1.13+.12*lag)
		var offset=Vector3(.0,-cos(bend),-sin(bend))*.47
		offset.x=(.012 if i==0 else -.012)*fold
		offset.z+=i*(.044+.054*lag)*fold
		ankles[i]=ankles[i].lerp(knee+offset,smoothstep(.68,.842,u))
		var shin=ankles[i].direction_to(knee)
		axes.append(shin)
		var calf=calves[i]
		var start=ankles[i]-shin*.018
		calf.position=(knee+start)*.5
		calf.quaternion=Quaternion(Vector3.UP,shin)
		calf.scale=Vector3(1.,start.distance_to(knee),1.)
		feet[i].position=ankles[i]
		# Keep ankle flexion relative to the shin throughout the roll.
		var relax=smoothstep(.58,.82,u)
		var pitch=.16+.38*hitch*(1-i)+(.32+.12*i)*relax
		var yaw=(2*i-1)*(.15+.19*hitch)*(1.-.68*relax)
		feet[i].quaternion=calf.quaternion*Quaternion.from_euler(Vector3(pitch,yaw,.055*(2*i-1)))
		# Toe direction is local +Z and the sole normal is -Y.
		var toe=Vector3(-.17,1.,.27) if i==0 else Vector3(-.86,.48,-.08)
		toe.x-=.15*lag
		toe=toe.normalized()
		var sole=Vector3(.09,.64,1.).slide(toe).normalized()
		var pose=Basis((-sole).cross(toe),-sole,toe)
		var settle=smoothstep(.755+.032*i,.964+.025*i,u)
		feet[i].quaternion=feet[i].quaternion.slerp((body_frame.inverse()*pose).get_rotation_quaternion(),settle)
	return [ankles,axes]

func _chime(a,view:Transform3D,grip:Transform3D,rider:Transform3D,face:Vector3,u:float):
	var fly=clampf(u/.475,.0,1.)
	var shell=a.keeper.chime
	var base:Transform3D=grip*shell.transform
	var seat=face+Vector3(.074,1.278,.138)
	var arrival=Transform3D(Basis(Vector3.BACK,.19).scaled_local(base.basis.get_scale()*1.48),seat)
	var whole=base.interpolate_with(arrival,fly)
	whole.basis=Basis(Vector3.BACK,TAU*smoothstep(.04,.955,fly))*whole.basis
	whole.origin+=Vector3(-.051,1.477,.126)*4.*fly*(1.-fly)
	# The shell and the handle must stay attached while the bell spins.
	_hold(a.prop,view,whole*shell.transform.affine_inverse())
	var jump=smoothstep(.387,.863,u)
	_hold(a.pet,view,rider.interpolate_with(Transform3D(rider.basis,face+Vector3(.42,.93,.764)),jump).translated(Vector3(.28,.937,.0)*sin(PI*jump)))
	beats.ring(whole.origin-Vector3.UP*.431,u)

func _flight(start:Vector3,finish:Vector3,u:float)->Vector3:
	var elbow=Vector3(-6.19,2.36,-21.)
	if u<.49:
		return start.bezier_interpolate(Vector3(-6.53,-.16,-22.),Vector3(-6.61,1.74,-22.),elbow,u/.49)
	return elbow.bezier_interpolate(Vector3(-5.47,3.91,-21.4),Vector3(-3.49,3.81,-21.),finish,(u-.49)/.51)

func _miss_catch(a,view:Transform3D,hammer:Transform3D,face:Vector3,u:float):
	var mallet=a.satellites[2]
	var tilt=Basis(Vector3.BACK,-1.73).scaled_local(hammer.basis.get_scale())
	var to=face+Vector3(.09,1.13,.302)
	var current=hammer.interpolate_with(Transform3D(tilt,to),smoothstep(.51,.94,u))
	current.origin=_flight(hammer.origin,to,u)
	current.basis=Basis(Vector3.BACK,TAU*smoothstep(.0,.82,u))*current.basis
	_hold(mallet,view,current)
	var streak=PackedVector3Array()
	for i in 18:streak.append(_flight(hammer.origin,to,maxf(.0,u-.026*(17-i))))
	beats.arc(streak)

## The gestures only sample the result clock. Keep IK inside Fighter so silk,
## grips, planted heels and the instrument follow the same constraints as play.
func _gesture(r,age:float):
	var breathe=sin(age*1.42)
	var notice=smoothstep(.04,.82,age)
	var settle=smoothstep(.49,1.73,age)
	var lift=smoothstep(.12,.76,age)*(1.-smoothstep(1.08,1.91,age))
	var drop=smoothstep(.62,1.11,age)*(1.-smoothstep(1.28,2.04,age))
	var wait=smoothstep(1.71,3.02,age)
	var follow=.5+.5*sin(1.39*age+.3)
	r.coda=notice
	r.final_time=age
	match hero:
		R.SWORD:
			# His right hand comes out of the sash and runs through the beard.
			r.sample(hero,.32+2.41*smoothstep(.0,1.34,age)+1.16*smoothstep(1.28,2.42,age)+1.54*smoothstep(3.31,4.76,age),1.)
			r.trunk+=Vector3(-.096,.22,-.061)*settle
			r.gaze+=Vector3(-.087,-.11,.112)*notice+Vector3(-.073,.19,-.097)*wait
			r.ride+=Vector3(-.034,.0,.058)*lift
		R.BRIDE:
			# Lead the sedan with the parasol, then look back over one cuff.
			r.sample(hero,.17+1.86*smoothstep(.0,.92,age)+2.35*smoothstep(.9,2.31,age)+.36*wait+.14*breathe,1.)
			r.trunk+=Vector3(-.036,.193,-.044)*settle
			r.gaze+=Vector3(-.076,-.15,.091)*notice
			r.hip.x+=.033*lift
		R.SEAL:
			r.sample(hero,.0,.0)
			r.accent=lift+.41*settle+.076*follow*wait
			r.echo=.96*drop
			r.trunk=Vector3(-.17,-.353,.08)*lift+Vector3(.13,.437,-.134)*drop+Vector3(-.074,.244,-.062)*settle
			r.gaze=Vector3(-.23,-.28,.047)*lift+Vector3(.12,.11,-.03)*drop+Vector3(-.134,-.39,.054)*settle
		R.BEAST:
			r.sample(hero,.0,.0)
			r.accent=notice*(.89+.104*breathe)
			r.echo=.65*drop+.41*wait*pow(follow,6.)
			r.trunk=Vector3(-.128,.309,-.157)*notice+Vector3(.097,-.071,.087)*drop
			r.gaze=Vector3(-.227,.518,-.12)*notice+Vector3(.18,-.094,.094)*r.echo
		R.FORGE:
			r.sample(hero,.0,.0)
			r.accent=.4*notice+.26*lift
			r.trunk=Vector3(.17,.298,-.13)*lift+Vector3(-.071,-.234,.112)*settle
			r.gaze=Vector3(.233,-.21,.06)*lift+Vector3(.018,-.228,.074)*settle
		R.QIN:
			r.sample(hero,.34+1.37*smoothstep(.0,.84,age)+1.74*smoothstep(.88,1.94,age),1.)
			r.trunk+=Vector3(-.162,.218,-.036)*settle
			r.gaze+=Vector3(-.424,.435,-.145)*settle+Vector3(.074,-.196,.066)*wait
