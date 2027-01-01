extends Node3D
## Installed only in the private playtest. The real actor still computes every
## hand, weapon and spell socket; the replacement is presentation-only.
const SETTINGS="res://.character_visual.json"
const MODEL="res://.character_visual.bin"
static var options:Dictionary={}
var alternative
var player:AnimationPlayer
var base:Node3D
var state=""
var started=.0
var last_shot=.0
var last_cast=10.
var strike=-100.
var last_volley=-100.

static func selected()->int:
	if options.is_empty():
		options=JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
	return int(options.hero)

func bind_actor(actor,soft:bool):
	var axis=options.offset
	base=Node3D.new()
	add_child(base)
	base.rotation.y=deg_to_rad(float(options.yaw))
	base.scale=Vector3.ONE*float(options.scale)
	base.position=Vector3(axis[0],axis[1],axis[2])+Vector3.UP*1.1
	if options.source=="builtin":
		if int(options.model)==actor.hero:
			# Keep the original pivot in actor space so hand sockets and
			# the scripted movement are still updated by the native rig.
			base.position.y-=1.1*base.scale.y
			actor.pivot.reparent(base,false)
			return
		alternative=actor.get_script().new(int(options.model),soft)
		base.add_child(alternative)
		alternative.position.y=-1.1
	else:
		if not load_character():
			push_error("GLB 模型加载失败，保留原造型")
			return
	actor.pivot.hide()

func load_character()->bool:
	var document=GLTFDocument.new()
	var gltf=GLTFState.new()
	gltf.handle_binary_image=GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	if document.append_from_buffer(FileAccess.get_file_as_bytes(MODEL),"",gltf)!=OK:return false
	var scene=document.generate_scene(gltf)
	if not scene:return false
	var meshes=scene.find_children("*","MeshInstance3D",true,false)
	if scene is MeshInstance3D:meshes.append(scene)
	var box=AABB()
	var found=false
	for mesh in meshes:
		if not mesh.mesh:continue
		var world=Transform3D.IDENTITY
		var node=mesh
		while node:
			if node is Node3D:world=node.transform*world
			node=node.get_parent()
		var bounds:AABB=world*mesh.get_aabb()
		box=box.merge(bounds) if found else bounds
		found=true
		mesh.layers=256
		mesh.extra_cull_margin=2.5
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	if not found or not box.is_finite() or box.size.y<.000001:
		scene.free()
		return false
	var fit=Node3D.new()
	base.add_child(fit)
	fit.scale=Vector3.ONE*(2.2/box.size.y)
	fit.position=-box.get_center()*fit.scale
	fit.add_child(scene)
	for candidate in scene.find_children("*","AnimationPlayer",true,false):
		player=candidate
		player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		break
	return true

func sample(actor,t,travel,focus,age,pain,shot,bomb_age,delta,victory):
	if alternative:
		alternative.reduced=actor.reduced
		alternative.glide=actor.glide
		alternative.repose.sample(alternative.hero,t,actor.repose.amount)
		alternative.pose(t,travel,focus,age,pain,shot,bomb_age,delta,victory)
		scale=actor.pivot.scale
		return
	if options.source!="glb":return
	transform=actor.pivot.transform
	if not player:return
	# Attack clips span several rounds on a fast automatic weapon.
	# Preserve locomotion during strafing and let the charge release win.
	if t<started or t<last_volley:
		strike=-100.
		last_volley=-100.
	if age<last_cast-.01 or (shot>last_shot+.001 and t-last_volley>.42):
		strike=t
	if shot>last_shot+.001:last_volley=t
	last_shot=shot
	last_cast=age
	var mode="idle"
	if bomb_age<1.55:mode="bomb"
	elif focus>.025:mode="charge"
	elif t>=strike and t-strike<.42:mode="attack"
	elif travel.length_squared()>.015:mode="move"
	elif t-last_volley<.2:mode="attack"
	var clip:String=options.animations[mode]
	if clip.is_empty():
		mode="idle"
		clip=options.animations.idle
	if clip.is_empty() or not player.has_animation(clip):
		if not state.is_empty():player.stop()
		state=""
		return
	if state!=mode or t<started:
		player.play(clip)
		started=t
		state=mode
	var length=maxf(.001,player.current_animation_length)
	var at=fposmod(t-started,length)
	if mode=="attack":at=length*fposmod(maxf(.0,t-strike),.42)/.42
	if mode=="bomb":at=length*clampf(bomb_age/1.55,0.,1.)
	player.seek(at,true)
