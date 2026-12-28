extends Node3D
## One independent, camera-facing performance per lane. This is presentation
## only. The stock, invulnerability and the targets all belong to Duel.
const R=preload("res://rift/game/roster.gd")
const F=preload("res://rift/presentation/form.gd")
const O=preload("res://rift/presentation/ornament.gd")
const Jian=preload("res://rift/presentation/jian.gd")
const Props=preload("res://rift/presentation/spell_props.gd")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
const SCROLL=preload("res://rift/presentation/scroll.gdshader")
const PAST=preload("res://rift/presentation/past.gdshader")
const STROKE=preload("res://rift/presentation/stroke.gdshader")
const SPARKS=preload("res://rift/presentation/embers.gdshader")
const Master=preload("res://rift/presentation/prime_actor.gd")
const Motion=preload("res://rift/presentation/prime_motion.gd")
const PLATES=[
	preload("res://rift/visions/jian.png"),preload("res://rift/visions/bride.png"),
	preload("res://rift/visions/seal.png"),preload("res://rift/visions/beast.png"),
	preload("res://rift/visions/forge.png"),preload("res://rift/visions/qin.png")]
const INK=[Color("ffbc4a"),Color("ff4340"),Color("d3c0ff"),Color("d4ff9a"),Color("ff9037"),Color("95ecff")]

var hero:int
var side:int
var scroll:MeshInstance3D
var past:MeshInstance3D
const Party=preload("res://rift/presentation/wedding_procession.gd")
var procession
var theatre:SubViewport
var master:Master
var last_pose=Vector2(-1.,-1.)
var stroke:MeshInstance3D
var sparks:MultiMeshInstance3D
var sites=PackedVector2Array()
var props=[]
var performance:Props
var centre:Vector2
var span:float
var low:bool
var origin:Vector2
var rider:Vector2

func _ink(shader:Shader,priority:int)->ShaderMaterial:
	var m=ShaderMaterial.new()
	m.shader=shader
	m.render_priority=priority
	if shader!=PAST:m.set_shader_parameter("role",hero)
	if shader in [STROKE,SPARKS]:m.set_shader_parameter("ink",INK[hero])
	return m

func _init(lane:int,id:int):
	side=lane
	hero=id
	basis=FACE
	position=Vector3(-4.+8.*side,0.,0.)
	var paint=_ink(SCROLL,-46)
	paint.set_shader_parameter("vision",PLATES[hero])
	scroll=F.put(self,F.primitive("quad"),paint,Vector3(0,0,-6.7),Vector3(8.,9.,1.))
	if hero==R.SWORD:
		_stage()
		for i in 15:
			var blade=Jian.new(Jian.GOLD)
			add_child(blade)
			props.append(blade)
	else:
		performance=Props.new(hero)
		add_child(performance)
		if hero==R.BRIDE:
			procession=Party.new(true)
			add_child(procession)
	stroke=F.put(self,F.primitive("quad"),_ink(STROKE,-15),Vector3(0,0,-4.9),Vector3(8.,9.,1.))
	if hero==R.SWORD:
		for layer in [scroll,stroke]:
			layer.material_override.set_shader_parameter("passage_map",Motion.profile())
	sparks=MultiMeshInstance3D.new()
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=F.primitive("quad")
	mm.instance_count=586
	for i in mm.instance_count:mm.set_instance_transform(i,Transform3D.IDENTITY)
	mm.custom_aabb=AABB(Vector3(-4.1,-4.6,-1.),Vector3(8.2,9.2,2.))
	sparks.multimesh=mm
	sparks.position.z=-4.46
	sparks.material_override=_ink(SPARKS,-13)
	sparks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	hide()

# Only the vision is in perspective. The pilot, the opponent and every
# incoming projectile stay in the normal orthographic world.
func _stage():
	theatre=SubViewport.new()
	theatre.size=Vector2i(800,900)
	theatre.own_world_3d=true
	theatre.transparent_bg=true
	theatre.msaa_3d=Viewport.MSAA_4X
	theatre.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(theatre)
	master=Master.new()
	theatre.add_child(master)
	var former=_ink(PAST,-40)
	former.set_shader_parameter("incarnation",theatre.get_texture())
	past=F.put(self,F.primitive("quad"),former,Vector3(0,0,-6.2),Vector3(8.,9.,1.))

func _play_sword(t:float,verse:Vector4):
	past.visible=t>.018 and t<2.223
	if not past.visible:return
	centre=Vector2(400.,445.)
	span=706.
	var key=Vector2(t,verse.w)
	if key!=last_pose:
		master.pose(t,low)
		theatre.render_target_update_mode=SubViewport.UPDATE_ONCE
		last_pose=key
	var grip=Motion.project(master.hand*Vector3(0,62,0))
	var tip=Motion.project(master.tip)
	var fist=Motion.project(master.knuckle)
	var face=Motion.project(master.nose)
	var focus=Vector4(fist.x,fist.y,face.x,face.y)
	var cut=Vector4(grip.x,grip.y,tip.x,tip.y)
	past.set_instance_shader_parameter("verse",verse)
	past.set_instance_shader_parameter("seal_at",Vector4(rider.x,rider.y,centre.x,centre.y))
	stroke.set_instance_shader_parameter("sabre",cut)
	stroke.set_instance_shader_parameter("focus_points",focus)
	sparks.set_instance_shader_parameter("focus_points",focus)

static func point(p:Vector2,z:float)->Vector3:
	return Vector3((p.x-400.)*.01,(450.-p.y)*.01,z)

func show_at(p,quiet:bool):
	visible=p.guarded() and p.hp>0
	if not visible:return
	low=quiet
	origin=p.blast_origin
	rider=p.pos
	var t:float=p.blast_age
	var verse=Vector4(t,origin.x,origin.y,float(low))
	var reveal=smoothstep(.0,.423,t)
	var disperse=smoothstep(1.482,2.202,t)
	centre=Vector2(400.,463.)
	span=756.
	if past:_play_sword(t,verse)
	if sites!=p.purge_sites:
		_bind_hits(p.purge_sites)
	var mark=Vector4(rider.x,rider.y,centre.x,centre.y)
	scroll.visible=t<2.245
	sparks.visible=t<2.55
	sparks.multimesh.visible_instance_count=134 if low else 586
	for n in [scroll,stroke,sparks]:
		if not n.visible:continue
		n.set_instance_shader_parameter("verse",verse)
		n.set_instance_shader_parameter("seal_at",mark)
		if n!=scroll:n.set_instance_shader_parameter("span",span)
	if hero==R.SWORD:_swarm(t)
	else:performance.play(p,quiet)

func _blade(n,pt:Vector2,direction:Vector2,length_:float,roll:float,t:float):
	var edge=minf(pt.x,800.-pt.x)
	length_=minf(length_,maxf(0.,(edge-9.)*.018))
	n.visible=length_>.117 and pt.y>63. and pt.y<882.
	if not n.visible:return
	n.align_flight(direction,length_*.5,length_,length_*.087,roll)
	n.basis=FACE.inverse()*n.basis
	n.position=point(pt,-5.27)
	n.shine(t,.936,roll)

func _swarm(t:float):
	# Twelve blades draw from behind the stooped rider. As the gold edge
	# leaves the grip, they split in two streams, clear of his former face.
	for i in 12:
		var n=props[i]
		if (low and i%3!=1) or t>.831:
			n.hide()
			continue
		var d=1 if i%2==0 else -1
		var j=floori(i*.5)
		var k=j/5.
		var phase=t-.024*j
		var draw=smoothstep(.0,.402,phase)
		var fly=smoothstep(.417,.697,phase)
		var end=Vector2(centre.x+d*(244.+105.*k),612.-251.*k)
		end.x=clampf(end.x,52.,748.)
		var at=origin.lerp(end,draw)
		at.x+=d*(34.*sin(PI*draw)-78.*fly*fly)
		at.y-=fly*(619.-203.*k)
		var dir=Vector2(d*(.547-.529*k-.789*fly),-1.).normalized()
		var roll=1.002+.39*sin(t*7.+i*2.2)
		var wt=draw*(1.-smoothstep(.44,.998,fly))
		_blade(n,at,dir,(.985-.346*k)*wt,roll,t)
	# Last three return to orbit, fading with the actual immunity timer.
	for j in 3:
		var n=props[j+12]
		var u=smoothstep(1.08,1.745,t)
		var angle=TAU*j/3.+t*2.91
		var dir=Vector2.from_angle(angle)
		var at=rider+dir*Vector2(112.,84.)*(1.+.386*(1.-u))
		var length_=.609*u*(1.-smoothstep(2.68,2.999,t))
		_blade(n,at,Vector2(-dir.y,dir.x).normalized(),length_,1.03+.254*sin(t*6.+j),t)

# Reuse the last five rows of the dust pool. Nothing is spawned in combat.
# These locations are a snapshot of the already resolved clear.
func _bind_hits(points:PackedVector2Array):
	var count=maxi(sites.size(),points.size())
	sites=points.duplicate()
	for i in count:
		var info=Color(0.,0.,0.,0.)
		if i<sites.size():
			var pt=sites[i]
			var when:float=[.9,.783,.518,.734,.601,.874][hero]
			var angle=Vector2(400.,463.).direction_to(pt).angle()
			if hero==R.SWORD:
				var edge=Motion.passage(clampf(pt.x,.0,800.))
				var travel=maxf(.0,edge.y-pt.y)
				when=edge.x+.049+(sqrt(734.*734.+3588.*travel)-734.)/1794.
				angle=-1.09
			elif hero==R.BRIDE:
				when=preload("res://rift/game/duel.gd").CONTACT[R.BRIDE]/60.
			elif hero==R.QIN:
				when=.354+.936*clampf((731.-pt.y)/542.,.0,1.)
				angle=-PI*.5
			elif hero==R.BEAST:
				when=(.398 if pt.x>400. else .733)+.23*clampf((pt.y-228.)/457.,.0,1.)
			elif hero==R.SEAL:
				when=preload("res://rift/game/duel.gd").ACCENTS[R.SEAL][i%4]/60.
			else:
				when+=pt.distance_to(Vector2(400.,463.))*.00084
			info=Color(pt.x,pt.y,maxf(when,preload("res://rift/game/duel.gd").CONTACT[hero]/60.),angle)
		for j in 5:sparks.multimesh.set_instance_custom_data(426+j*32+i,info)
