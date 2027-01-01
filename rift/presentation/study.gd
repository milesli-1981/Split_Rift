extends Node3D
## Close inspection in the same renderer. Every sample is evaluated at an
## absolute time, including the grip transform at the instant of release, so
## scrubbing backwards does not depend on which pose happened to come before.
const R=preload("res://rift/game/roster.gd")
const F=preload("res://rift/presentation/form.gd")
const Actor=preload("res://rift/presentation/fighter.gd")
const Flourish=preload("res://rift/presentation/flourish.gd")
const Realm=preload("res://rift/stages/realm.gd")
const O=preload("res://rift/presentation/ornament.gd")
const ACTIONS=["待机","飞行","绝技","大招","受击","收势"]
const ANGLES=["斜前","侧面","背面","实战俯视","指法","妆容"]
# The optional close view is a shortcut. Existing Q / E routes retain
# their six angles, so a single Q from the front still goes to the face.
const RELIC=6
var previous_lens=0
const VEIL=5
const HANDS=4
const QIN_SCALE=3.18
const SPEEDS=[.25,.50,1.0]
var stage
var actor
var hero
var effect
var take=2
var view=0
var rate=2
var playing=true
var time=0.
var duration=5.
var yaw=.0
var zoom=1.0
var orbit_offset=.0
var marker=.0
var sigil
var signal_ring
var flash
var glow=[]
var clean=false
var release_pose=Transform3D.IDENTITY

const SILK_TRACKS="res://rift/models/bride_sleeves.res"
const QIN_TRACKS="res://rift/models/qin_sleeves.res"
const Party=preload("res://rift/presentation/wedding_procession.gd")
var procession
var easy=false
var soft=true
var tracks=[]
var use_tracks=true

func _init(index:int,id:int,reduced=false,silk=true,cached=true):
	easy=reduced
	use_tracks=cached
	soft=silk
	stage=Realm.new(index,true)
	add_child(stage)
	stage.env.glow_enabled=not reduced
	stage.paper.set_shader_parameter("dim",.31)
	var floor_mark=Vector3(0,-2.9,0)
	sigil=O.rune(self,floor_mark,O.GOLD,7.4,1,.46,false)
	signal_ring=O.rune(self,floor_mark,O.WHITE,5.,3,.0,false)
	flash=O.rune(self,Vector3.ZERO,O.WHITE,6.,4,.0)
	for i in 2:
		var g=O.rune(self,Vector3.ZERO,O.GOLD,7.15+i*.62,i+1,.25)
		glow.append(g)
	pick(id)

func _ready():
	# On first construction a scene may not have entered the tree when
	# pick() runs. The skeleton can supply reliable global poses only now.
	if hero==R.BRIDE:
		_capture_release()
		apply_pose()

func _capture_release():
	actor.repose.sample(hero,0.,0.)
	actor.slide=Vector2.ZERO
	actor.carry=Vector2.ZERO
	actor.charge=0.
	actor.show_scale=1.
	var draw=1.-smoothstep(.0,.14,R.RELEASE[hero])
	actor.pose(_release()+.36,Vector2.ZERO,draw,R.RELEASE[hero],0.,0.,10.,1.)
	release_pose=actor.pivot.transform*actor.prop.transform
	release_pose.basis=release_pose.basis.orthonormalized()

func pick(id:int):
	if view==RELIC:view=0
	hero=id
	if procession:
		procession.free()
		procession=null
	if id==R.BRIDE and soft:
		procession=Party.new(true)
		add_child(procession)
	if actor:actor.free()
	actor=Actor.new(id,soft)
	actor.reduced=easy
	# Do not reuse the previous performer's cloth on a character switch.
	tracks=[]
	if use_tracks and actor.sleeves.size()==2:
		var path=QIN_TRACKS if id==R.QIN else SILK_TRACKS
		if ResourceLoader.exists(path):
			var asset=load(path)
			if asset and asset.get_meta("hero",-1)==id and asset.has_meta("sheets"):
				tracks=asset.get_meta("sheets")
	add_child(actor)
	effect=Flourish.new(actor)
	actor.add_child(effect)
	for m in [sigil,signal_ring,flash,glow[0]]:
		m.material_override.set_shader_parameter("tint",R.COLORS[id].lerp(O.WHITE,.27))
	# Evaluate and store a true wrist-space launch transform, independent of
	# later camera rotation, animation speed and the direction of scrubbing.
	if hero==R.BRIDE and is_inside_tree():_capture_release()
	point(view)
	select(take)

func _release():
	return R.CHARGE[hero]+R.RELEASE[hero]

func lens_count()->int:
	return ANGLES.size() if hero==R.BRIDE else (HANDS+1 if hero in [R.QIN,R.SEAL,R.BEAST] else HANDS)

func inspect_parasol():
	if hero!=R.BRIDE:return
	if view==RELIC:
		point(previous_lens)
	else:
		previous_lens=view
		point(RELIC)

func point(id:int):
	view=RELIC if hero==R.BRIDE and id==RELIC else posmod(id,lens_count())
	yaw=[.505,PI*.5,PI,PI,-.138,.186,PI+.025][view]
	orbit_offset=0.
	var elevation=[.179,.064,.137,PI*.25,.614,-.074,.706][view]
	if hero==R.BRIDE:
		if view==0:yaw=-.201
		if view==VEIL:yaw=-.232
	if hero==R.QIN and view==0:elevation=.235
	if view==HANDS and hero==R.SEAL:
		yaw=.858
		elevation=.165
	if view==HANDS and hero==R.BEAST:
		yaw=-.225
		elevation=.134
	if hero==R.BRIDE and view==HANDS:
		yaw=.21
		elevation=.116
	var line=Vector3(0,sin(elevation),cos(elevation))
	stage.origin=line*22.7
	stage.camera.position=stage.origin
	stage.camera.rotation.x=-elevation
	stage.backdrop.position=-line*12.4
	stage.backdrop.rotation.x=PI*.5-elevation
	for i in 2:
		glow[i].position=-line*3.9+Vector3.UP*.33
		glow[i].rotation.x=-elevation
	flash.rotation.x=-elevation
	apply_pose()

func _orient_actor():
	var casting=hero==R.BRIDE and view==HANDS and take==2
	actor.rotation.y=yaw+orbit_offset-(.43 if casting else .0)
	if hero==R.BRIDE and view==HANDS and take==3:actor.rotation.y-=.437

func orbit(rad:float):
	orbit_offset+=rad
	_orient_actor()
	if view==RELIC:_frame_parasol()
	elif view>=HANDS:_frame_hands()

func _frame_parasol():
	# Follow the paper, including the mid-air copy while the hand is empty.
	# The fixed lens never spins or changes focal length during a handoff.
	var hub:Transform3D=actor.pivot.transform*actor.prop.transform
	var folded=actor.canopy.get_blend_shape_value(0)
	if not actor.prop.visible and effect.visible and effect.orbits[0].visible:
		hub=effect.transform*effect.orbits[0].transform*effect.fan.transform
		folded=effect.guide.folded
	var centre=hub*(Vector3.UP*lerpf(.224,.159,folded))
	actor.position=-(actor.basis*centre)
	if not clean:actor.position+=stage.camera.basis.y*.24

func _frame_hands():
	if hero in [R.SEAL,R.BEAST]:
		# Widen to see the ink stroke or companion. At high zoom keep the
		# grip and the swinging bronze casting under the centre of the lens.
		var p=actor.prop.position
		var tight=smoothstep(1.,1.58,zoom)
		var focus=Vector3(-.392,1.31,.541).lerp(p,.36+.64*tight)
		if hero==R.BEAST:
			var bell=actor.prop.transform*(actor.keeper.chime.transform*actor.keeper.CENTER)
			var close=p.lerp(bell,.56)
			focus=p.lerp(actor.pet.position,.293).lerp(close,tight)
		actor.position=-(actor.basis*(actor.pivot.transform*focus))
		if not clean:actor.position+=stage.camera.basis.y*.24
		return
	if hero==R.BRIDE:
		# At 100% the composition stays still. A close zoom follows the
		# selected hand. The throw crosses the frame on a slower camera arc.
		if view==VEIL:
			var center=actor.pivot.transform*(actor.place("Head")+actor.changes["Head"]*Vector3(.0,.026+.054*smoothstep(.98,1.47,zoom),.063))
			actor.position=-(actor.basis*center)
			if not clean:actor.position+=stage.camera.basis.y*.32
			return
		var weight=smoothstep(1.,1.436,zoom)
		var focus=Vector3(.126,1.579,.227)
		if take==2:
			var up=smoothstep(.02,1.15,time)*(1.-smoothstep(1.39,1.89,time))
			var dip=smoothstep(1.43,1.98,time)*(1.-smoothstep(2.21,3.44,time))
			var close=Vector3(-.427,1.64,.37)+Vector3(-.078,.303,-.087)*up
			close+=Vector3(-.028,-.214,.05)*dip
			focus=Vector3(-.221,1.628,.314).lerp(close,weight)
		elif take==3:
			focus=Vector3(.364,1.538,.261).lerp(actor.pivot.transform*actor.chest.case_.position,weight*.76)
		else:
			var palm=actor.place("LeftHand").lerp(actor.place("LeftHandMiddle2"),.61)
			focus=focus.lerp(actor.pivot.transform*palm,weight*.84)
		actor.position=-(actor.basis*focus)
		if not clean:actor.position+=stage.camera.basis.y*.24
		return
	# Keep the observer looking at the same span of strings when orbiting
	# or scrubbing an attack. The head, elbow and sleeves can move freely.
	var center=actor.qin_player.ensemble.transform*Vector3(.126,1.239,.303)
	actor.position=-(actor.basis*center)
	if not clean:actor.position+=stage.camera.basis.y*.21

func select(i:int):
	take=i
	duration=[Actor.Repose.DURATIONS[hero],5.7,4.77+Actor.Grip.LINGER if hero==R.BRIDE else 4.77,4.02 if hero==R.BRIDE else 2.34,2.58,3.71][i]
	marker=[-1.,-1.,_release()+.36,.57,.66,-1.][i]
	playing=true
	for sleeve in actor.sleeves:sleeve.clock=-100.
	# Only a freshly simulated idle needs pre-roll. In the shipped viewer
	# the 60 Hz cache already contains a settled first frame.
	if take==0 and tracks.is_empty() and actor.sleeves.size()==2:
		for frame in range(-240,0):seek(duration+frame/60.)
		for sleeve in actor.sleeves:sleeve.clock-=duration
	seek(.0)

func seek(sec):
	time=clampf(sec,.0,duration)
	apply_pose()

func tick(dt:float):
	if not playing:return false
	var before=time
	time+=dt*SPEEDS[rate]
	if time>=duration:
		time=fposmod(time,duration)
		before=0.
	apply_pose()
	return marker>=0 and before<marker and time>=marker

func apply_pose():
	var t=time
	var a=R.CHARGE[hero]
	var demo=t-.36
	if take==2 and hero==R.BRIDE:demo=_release()+Actor.Grip.rehearsal(demo-_release())
	var cast=demo-a if take==2 and demo>=a else 10.
	var focus=smoothstep(.0,.89,demo)*(1.-smoothstep(a,a+.14,demo)) if take==2 else 0.
	var pain=.58-(t-marker) if take==4 and t>=marker and t<marker+.58 else .0
	var bomb=t-marker if take==3 and t>=marker else 10.
	var travel=Vector2.ZERO
	if take==1:
		var u=t/duration*TAU
		travel=Vector2(-sin(u),-sin(u*2)*.56)
	var s=[2.89,2.158,2.52,2.005,2.57,QIN_SCALE][hero]*zoom
	if view==HANDS:
		s=7.23*zoom
		if hero==R.SEAL:s=6.69*zoom
		if hero==R.BEAST:s=4.51*zoom
		if hero==R.BRIDE:s=(7.48 if take==2 else (5.45 if take==3 else 7.13))*zoom
	if view==VEIL:s=12.34*zoom
	if view==RELIC:s=(6.12 if clean else 5.14)*zoom
	if not clean:s*=.92 if hero!=R.SWORD else .895
	if view==3:s*=.90
	var floor_y=[-.96,-.99,-1.00,-1.193,-.95,-.995][hero]*s-.03
	var pos=Vector3(.0,floor_y,0)
	if hero==R.QIN and view<3:pos.y+=.19
	if view==3:pos.y+=.55 if hero==R.SWORD else .34
	if hero==R.BRIDE:
		# Fixed camera-space headroom for the raised rim and the
		# backhand return. Do not follow the prop or bob the camera.
		var margin:float=[.19,.217,.245,.332,.0,.0,.0][view]
		pos-=stage.camera.basis.y*s*margin*(1. if clean else .81)
	if take==1:pos.x=-travel.x*1.09
	if take==4:pos.z-=.52*sin(clampf((t-marker)*3.6,.0,PI))
	actor.position=pos
	actor.scale=Vector3.ONE*s
	_orient_actor()
	if actor.chest:actor.chest.to_field=(view==3)
	actor.show_scale=1.
	if hero==R.BRIDE:actor.prop.visible=true
	if hero in [R.BRIDE,R.SWORD,R.QIN,R.SEAL,R.BEAST]:
		# The camera may jump anywhere on this timeline. Never inherit
		# the last frame's steering or charge when sampling a fixed clip.
		actor.slide=travel
		actor.carry=travel
		actor.charge=focus
	# Only the motion viewer uses baked cloth. In a fight, both sleeves
	# always react to live input, interrupts, recoil and bank.
	var replay=not actor.defer_sleeves and tracks.size()==2*ACTIONS.size()
	actor.repose.sample(hero,t,1. if take==0 else .0,take==0)
	actor.pose(t,travel,focus,cast,pain,.0,bomb,1.,t if take==5 else -1.,not replay)
	if view in [HANDS,VEIL]:_frame_hands()
	if replay:
		for i in 2:actor.sleeves[i].sample(actor,tracks[2*take+i],t,take==0)
	if take==2 and demo>=.0:
		if hero==R.BRIDE and time>=marker:effect.takeoff=release_pose
		effect.perform(demo,a)
	else:effect.hide()
	if hero==R.SEAL:
		# Keep the wet end, fingers and grip readable in the pen lens.
		for leaf in actor.satellites:leaf.visible=view!=HANDS
		if view==HANDS:effect.hide()
	if hero==R.BRIDE:actor.prop.visible=actor.show_scale>.005
	if view==RELIC:_frame_parasol()
	sigil.position=pos-Vector3.UP*.16
	signal_ring.position=sigil.position
	stage.drift(t)
	if procession:
		procession.visible=take==3 and view<HANDS
		if procession.visible:
			procession.basis=stage.camera.basis
			var q=procession.basis.inverse()*(actor.transform*actor.pivot.transform*actor.chest.exit)
			procession.flood(bomb,Vector2(400.+q.x*100.,450.-q.y*100.),Vector2(400.,525.),easy,true)
	if hero in [R.QIN,R.BRIDE]:
		for edge in stage.islands:edge[0].visible=false
	# Overlay on the floor must never run over the eyes or the clasp.
	sigil.visible=hero!=R.BRIDE or (view<HANDS and not clean)
	signal_ring.visible=sigil.visible
	var ink=.435 if hero==R.SWORD else 1.
	for i in 2:
		# Keep the sky clear behind the forming weapon during skill study.
		glow[i].visible=take!=2
		O.bright(glow[i],.13*ink*(.24 if hero==R.BRIDE else 1.),t*(.077-.15*i))
	O.bright(sigil,(.39+.44*focus)*ink,.27*t)
	var flare=1.-smoothstep(.02,.64,bomb)
	if hero==R.BRIDE:flare=.31*smoothstep(.632,.79,bomb)*(1.-smoothstep(.81,1.25,bomb))
	var recoil=1.-smoothstep(.0,.43,t-marker) if take==4 and t>=marker else .0
	signal_ring.scale=Vector3.ONE*(1.3+8.8*(1.-flare))
	O.bright(signal_ring,flare*2.,t*6.)
	O.bright(flash,.89*flare+recoil,t*3.)
