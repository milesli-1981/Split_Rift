extends SceneTree
## Rebuild the phone HUD from the same painted icons used on desktop.
## Run with a renderer and -- --bake-phone-art, then reimport the PNGs.
const DEST="res://rift/mobile/"
class Tiles extends "res://rift/ui/interface.gd":
	func _draw():
		_vital(Vector2(32,32),true,0.)
		_vital(Vector2(96,32),true,.32)
		_vital(Vector2(160,32),false,0.)
		_talisman(Vector2(224,32),0.,true)
		_talisman(Vector2(288,32),0.,false)
		_talisman(Vector2(352,32),0.,true,true)
		_chain_mark(Vector2(416,32),GOLD)
		_burst_mark(Vector2(480,32),TEAL)
		_burst_mark(Vector2(544,32),GOLD)
		_blade_mark(Vector2(608,32),BONE)
		for row in 3:
			for i in 6:
				round_portrait(i,Vector2(40+80*i,104+80*row),36.,[TEAL,CRIMSON,PAPER][row])
		for row in 2:
			for i in 4:key(i,Vector2(80.+160*i,384.+160*row),row==1,false)
		key(1,Vector2(80,704),false,true)
		var ring=Vector2(240,704)
		draw_circle(ring,72.,Color(INK,.54))
		draw_arc(ring,72.,-1.,TAU-1.,96,BRASS,2.3,true)
		for j in 4:diamond(ring+Vector2.from_angle(PI*.5*j)*72.,6.,GOLD)
		var thumb=Vector2(400,704)
		draw_circle(thumb,31.,Color(BONE,.34),true,-1,true)
		draw_arc(thumb,30.,-1.6,4.68,56,PAPER,2.,true)
		var pause=Vector2(560,704)
		draw_arc(pause,27.,0,TAU,64,BRASS,1.85,true)
		for d in [-1,1]:draw_line(pause+Vector2(6*d,-10),pause+Vector2(6*d,10),BONE,4.8,true)

	func key(k:int,pos:Vector2,down:bool,spent:bool):
		var r=74.
		var c=Color("8e9090") if spent else [TEAL,GOLD,BONE,BONE][k]
		draw_circle(pos,r+2.,Color(INK,.84),true,-1,true)
		draw_circle(pos,r-3.,Color(OXIDE if k==1 else SEA,.88 if down else (.41 if k==1 and not spent else .18)),true,-1,true)
		draw_arc(pos,r-3.,-.8,TAU-.8,96,Color(c,.95),3.6 if down else 2.,true)
		if k<2:draw_arc(pos,r-10.,-.88,4.52,96,Color(c,.58),1.4,true)
		txt(["蓄力","大招","停射","射击"][k],pos.x-r,pos.y-2.,r*2.,46,c,1,CALLIG,2)

class Mark extends Control:
	const TITLE=preload("res://rift/ui/MaShanZheng-Regular.ttf")
	const ICON=preload("res://rift/ui/mark.svg")
	func _draw():
		var dark=Color("0b2025")
		var gold=Color("e8c087")
		var white=Color("f5e7cc")
		draw_rect(Rect2(0,0,512,336),dark)
		draw_texture_rect(ICON,Rect2(185,25,142,142),false)
		var title="裂隙斗法"
		for i in 4:draw_string(TITLE,Vector2(58+99*i,259),title[i],HORIZONTAL_ALIGNMENT_CENTER,99,81,white)
		for d in [-1,1]:
			var a=Vector2(256,299)
			draw_line(a+Vector2(d*18,0),a+Vector2(d*135,0),Color(gold,.54),1.4,true)
			draw_line(a+Vector2(d*150,0),a+Vector2(d*143,0),gold,1.3,true)
		draw_colored_polygon(PackedVector2Array([Vector2(256,292),Vector2(262,299),Vector2(256,306),Vector2(250,299)]),gold)

func _initialize():go.call_deferred()
func go():
	if not OS.get_cmdline_user_args().has("--bake-phone-art"):
		quit(1)
		return
	var view=SubViewport.new()
	view.size=Vector2i(1280,1568)
	view.transparent_bg=true
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var group=Tiles.new({"handset":null})
	view.add_child(group)
	group.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	group.scale=Vector2(2,2)
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var img=view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	# A transparent viewport outputs premultiplied pixels. Store straight
	# alpha for CanvasItem's standard blend mode and clean mip edges.
	var rgba=img.get_data()
	for i in range(0,rgba.size(),4):
		var a=rgba[i+3]
		if a==0 or a==255:continue
		for c in 3:rgba[i+c]=clampi(roundi(rgba[i+c]*255./a),0,255)
	img.set_data(1280,1568,false,Image.FORMAT_RGBA8,rgba)
	img.fix_alpha_edges()
	if img.save_png(DEST+"emblems.png")!=OK:
		quit(4)
		return
	view.remove_child(group)
	group.free()
	view.transparent_bg=false
	view.size=Vector2i(512,336)
	view.add_child(Mark.new())
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var cover=view.get_texture().get_image()
	cover.convert(Image.FORMAT_RGB8)
	if cover.save_png(DEST+"arrival.png")!=OK:
		quit(4)
		return
	print("HUD atlas ",img.get_size()," and loading screen ",cover.get_size())
	quit()
