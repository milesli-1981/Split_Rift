extends Node
## Surface for the native phone game. One fixed-ratio viewport contains both
## pilots, the scenery and every world-space marker. Rotation changes only
## the regions sampled from that texture and the screen-to-touch mapping.
const GAME=preload("res://rift/Rift.tscn")
const Sheet=preload("res://rift/mobile/sheet.gd")
const EMBLEMS=preload("res://rift/mobile/emblems.png")
const SOURCE=Vector2(1600,900)
const PAPER=Vector2(800,1432)
const ORIENTATIONS=[DisplayServer.SCREEN_SENSOR,DisplayServer.SCREEN_SENSOR_PORTRAIT,DisplayServer.SCREEN_SENSOR_LANDSCAPE]
const PREF="user://handset.cfg"
var game
var field:SubViewport
var sheet
var upright=false
var direction=0
var usable=Rect2()
var zoom=1.
var last_window=Vector2i.ZERO
var live_inputs={}
var blocked={}
var r_stick=-1
var r_base=Vector2.ZERO
var r_direction=Vector2.ZERO
var r_charge={}
var r_shoot={}
var safe_check=.0
var last_state=""
var first=true
var still=false

# Source cells are in design units. The atlas is painted at 2x with the
# same brushes as the desktop HUD by tools/rift/phone_art.gd.
func _tile(canvas:Control,pos:Vector2,source:Rect2,factor:float,fade:float=1.):
	var extent=source.size*factor
	var uv=Rect2(source.position*2.+Vector2.ONE,source.size*2.-Vector2(2,2))
	canvas.draw_texture_rect_region(EMBLEMS,Rect2(pos-extent*.5,extent),uv,Color(1,1,1,fade),false,true)

func icon(canvas:Control,index:int,pos:Vector2,fade:float=1.):
	_tile(canvas,pos,Rect2(64.*index,0,64,64),1.,fade)

func portrait(canvas:Control,role:int,pos:Vector2,radius:float,row:int):
	_tile(canvas,pos,Rect2(80.*role,64.+row*80.,80,80),radius/36.)

func key_art(canvas:Control,index:int,pos:Vector2,factor:float,fade:float=1.):
	_tile(canvas,pos,Rect2(160.*(index%4),304.+160.*floorf(index/4.),160,160),factor,fade)

func _ready():
	var window=get_window()
	window.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	window.content_scale_size=Vector2i.ZERO
	get_tree().quit_on_go_back=false
	var config=ConfigFile.new()
	if not OS.get_cmdline_user_args().has("--test") and config.load(PREF)==OK:
		direction=clampi(int(config.get_value("screen","orientation",0)),0,2)
	_orientation()
	field=SubViewport.new()
	field.name="DuelSurface"
	field.own_world_3d=true
	field.size_2d_override=Vector2i(SOURCE)
	field.size_2d_override_stretch=true
	field.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	field.handle_input_locally=true
	field.gui_disable_input=true
	add_child(field)
	game=GAME.instantiate()
	game.handset=self
	field.add_child(game)
	game.set_process_input(false)
	sheet=Sheet.new(game)
	add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	window.size_changed.connect(_resize)
	_resize()

func _orientation():
	if DisplayServer.has_feature(DisplayServer.FEATURE_ORIENTATION):
		DisplayServer.screen_set_orientation(ORIENTATIONS[direction])

func set_direction(choice:int):
	direction=clampi(choice,0,2)
	_orientation()
	if not game.quiet_test:
		var config=ConfigFile.new()
		config.set_value("screen","orientation",direction)
		config.save(PREF)
	_resize()

func quality(low:bool):
	# Both views share the same render budget, including during a bomb.
	var target=Vector2i(1280,720) if low else Vector2i(1600,900)
	if field.size!=target:field.size=target
	field.msaa_3d=Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	if still:field.render_target_update_mode=SubViewport.UPDATE_ONCE

func _resize():
	if not is_instance_valid(sheet):return
	var size=get_window().size
	if size.x<1 or size.y<1:return
	var safe=Rect2(Vector2.ZERO,Vector2(size))
	if OS.has_feature("android") or OS.has_feature("ios"):
		var area=DisplayServer.get_display_safe_area()
		var clipped=safe.intersection(Rect2(area))
		if clipped.size.x>safe.size.x*.66 and clipped.size.y>safe.size.y*.66:
			safe=clipped
	layout(size,safe)

func layout(pixels:Vector2i,safe:Rect2):
	if not first and last_window==pixels and usable==safe:return
	first=false
	last_window=pixels
	usable=safe
	upright=pixels.y>pixels.x
	if game.touring:game.world.portrait_flight=upright
	var design=Vector2(PAPER.x,clampf(PAPER.x*safe.size.y/safe.size.x,PAPER.y,1910.)) if upright else SOURCE
	zoom=minf(safe.size.x/design.x,safe.size.y/design.y)
	sheet.size=design
	sheet.scale=Vector2.ONE*zoom
	sheet.position=safe.get_center()-design*.5*zoom
	sheet.arrange()
	# Never interpret a finger on the old joystick as a spell on the
	# new one. A genuine charge can finish on the same finger's release.
	game.stick=-1
	game.stick_vec=Vector2.ZERO
	game.turn_pointer=-1
	game.scrubber=-1
	game.drag_tick=-1
	r_stick=-1
	r_direction=Vector2.ZERO
	for id in live_inputs.keys():
		if not (game.holds.has(id) or game.triggers.has(id) or r_charge.has(id) or r_shoot.has(id)):
			blocked[id]=true
	live_inputs.clear()
	game.ui.hits.clear()
	sheet.hits.clear()
	if still:field.render_target_update_mode=SubViewport.UPDATE_ONCE
	game.ui.queue_redraw()
	sheet.queue_redraw()

func reset_fingers():
	r_stick=-1
	r_direction=Vector2.ZERO
	r_charge.clear()
	r_shoot.clear()
	for id in live_inputs.keys():blocked[id]=true
	live_inputs.clear()

func _notification(what):
	if not is_instance_valid(game):return
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		game._back()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		game._clear_inputs()
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
		_resize()

func owns_modal():
	if game.modal=="pause" and game.direct and not game.direct.available():return false
	return game.modal in ["settings","pause","help","quit"]

func two_local()->bool:
	return game.mode==1 and not game.direct and not game.spectator

func needs_landscape()->bool:
	return upright and two_local() and game.screen in ["intro","battle"] and game.modal=="" and game.sim.outcome<0

func overlay_only()->bool:
	return game.modal!="" and not owns_modal()

func _process(delta):
	safe_check-=delta
	if safe_check<=0.:
		safe_check=.4
		_resize()
	var id=game.screen+"|"+game.modal
	# A paused match holds its last 3D image. The outer sheet still
	# responds to touch, orientation changes and quality adjustments.
	var freeze=owns_modal() or needs_landscape()
	if freeze!=still or first or last_state.is_empty():
		still=freeze
		field.render_target_update_mode=SubViewport.UPDATE_ONCE if still else SubViewport.UPDATE_ALWAYS
		if OS.has_feature("android"):Engine.max_fps=30 if still else 60
	if id!=last_state:
		sheet.hits.clear()
		last_state=id
	sheet.queue_redraw()

func map_input(raw:Vector2)->Vector2:
	return (raw-sheet.position)/zoom

func _input(event):
	if not game or game.quitting:return
	if event is InputEventScreenTouch and event.device!=-1:
		pressed(event.index,event.position,event.pressed and not event.canceled)
	elif event is InputEventScreenDrag and event.device!=-1:
		dragged(event.index,event.position,event.relative)
	elif event is InputEventMouseButton and event.device!=-1 and event.button_index==MOUSE_BUTTON_LEFT:
		pressed(99,event.position,event.pressed)
	elif event is InputEventMouseMotion and event.device!=-1:
		dragged(99,event.position,event.relative)
	elif event is InputEventKey or event is InputEventJoypadButton:
		if event is InputEventKey and event.keycode==KEY_BACK:return
		game._input(event)

func _lift(id):
	live_inputs.erase(id)
	blocked.erase(id)
	r_charge.erase(id)
	r_shoot.erase(id)
	if id==r_stick:
		r_stick=-1
		r_direction=Vector2.ZERO
	game._press(id,Vector2.ZERO,false)

func _skill(id,item):
	if item=="right_cast":
		r_charge[id]=true
		if not game.auto_fire:game.charge_pressed[1]=true
	elif item=="right_shot":
		r_shoot[id]=true
		if not game.auto_fire:game.pending_shot[1]=true
	elif item=="right_blast":game.pending_bomb[1]=true
	else:game._press(id,Vector2(1200,680),true,item)

func pressed(id:int,where:Vector2,down:bool):
	if not down:
		_lift(id)
		return
	if live_inputs.has(id):_lift(id)
	blocked.erase(id)
	if not usable.has_point(where):return
	var pos=map_input(where)
	if not Rect2(Vector2.ZERO,sheet.size).has_point(pos):return
	if upright and overlay_only():
		var frame=sheet.external_box()
		if frame.has_point(pos):game._press(id,(pos-frame.position)*SOURCE/frame.size,true)
		return
	var hit=sheet.hit_at(pos)
	if game.modal!="" and owns_modal() and hit.is_empty():return
	if needs_landscape() and hit not in ["orient2","menu"]:return
	if hit.is_empty() and not upright:hit=game.ui.hit_at(pos)
	live_inputs[id]=hit
	if hit.begins_with("orient"):
		set_direction(int(hit.right(1)))
		return
	if hit in ["cast","blast","shoot","hold_fire","right_cast","right_shot","right_blast"]:
		if game.screen=="battle" and game.modal=="" and game.sim.outcome<0 and not game.spectator:
			_skill(id,hit)
		return
	if hit=="turn" or hit=="timeline" or hit=="scrub":
		game._press(id,sheet.track_position(hit,pos) if upright else pos,true,hit)
		return
	if hit=="advance":
		game.action("skip")
		return
	if hit=="switch_lens":
		game.world.point(game.world.view+1)
		return
	if hit=="switch_rate":
		game.world.rate=(game.world.rate+1)%game.world.SPEEDS.size()
		return
	if hit=="route_step":
		game.action("route"+str((game.stage+1)%4))
		return
	if hit!="":
		game._press(id,pos,true,hit)
		return
	if game.modal!="" or game.screen!="battle" or game.spectator or game.sim.outcome>=0:return
	if upright and pos.y<sheet.lane.position.y:return
	if not upright and two_local() and pos.x>=800.:
		if r_stick<0:
			r_stick=id
			r_base=pos
			game.tap[1]=true
		return
	# Any free point on the main lane can be the joystick origin. Include
	# the thumb rest beneath it but leave the opponent inset read-only.
	if (upright or pos.x<800. or game.touring) and game.stick<0:
		game._press(id,pos,true,"")

func dragged(id:int,where:Vector2,relative:Vector2):
	if not live_inputs.has(id) or blocked.has(id):return
	var pos=map_input(where)
	if id==r_stick:
		r_direction=((pos-r_base)/64.).limit_length()
		return
	var item=live_inputs[id]
	var source=sheet.track_position(item,pos) if upright else pos
	game._drag(id,source,relative/zoom)
