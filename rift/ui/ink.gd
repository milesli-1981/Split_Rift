extends Control
## All rectangles use 1600x900 design units; Godot converts mouse and touch
## positions through the same canvas transform as the painted controls.
const R=preload("res://rift/game/roster.gd")
const PORTRAITS=[preload("res://rift/ui/jian.png"),preload("res://rift/ui/bride.png"),preload("res://rift/ui/seal.png"),preload("res://rift/ui/beast.png"),preload("res://rift/ui/forge.png"),preload("res://rift/ui/qin.png")]
const PAPER=Color("fff2d6")
const BRASS=Color("eac480")
const TEAL=Color("86edd6")
const SEA=Color("153238")
const INK=Color("081c21")
const DIM=Color("b6cbc3")
const CRIMSON=Color("e86649")
const SHADOW=Color(.018,.048,.062,.72)
const FAINT=Color(.92,.76,.5,.25)
const P=Color("fffaf1")
const CALLIG=preload("res://rift/ui/MaShanZheng-Regular.ttf")
const BRUSH=preload("res://rift/ui/brush.png")
const WASH=preload("res://rift/ui/wash.png")
const SEAL=preload("res://rift/ui/chop.png")
const ORBIT=preload("res://rift/ui/orbit.png")
const PLUM=preload("res://rift/ui/plum.png")
const SOOT=Color("242727")
const DEEP=Color("19272b")
const STONE=Color("555048")
const OXIDE=Color("a22e22")
const CINNABAR=Color("b83a2a")
const GOLD=Color("f8d398")
const COPPER=Color("906338")
const BONE=Color("fff2d9")
const HAIRLINE=Color(.29,.22,.14,.38)
var typeface=SystemFont.new()
var brush_font=SystemFont.new()
var latin=SystemFont.new()
var hits=[]
var cursor=Vector2(-10,-10)
var time=0.0
var keyboard=""
var app

func _init(host):
	app=host
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	typeface.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","Droid Sans Fallback"])
	brush_font.font_names=PackedStringArray(["STKaiti","KaiTi","Kaiti SC","STSong","Noto Serif CJK SC","SimSun","Microsoft YaHei"])
	latin.font_names=PackedStringArray(["Georgia","Cambria","Times New Roman","Noto Serif"])
	if OS.has_feature("android"):
		typeface.font_names=PackedStringArray(["Noto Sans CJK SC","Noto Sans SC","Noto Sans CJK","Droid Sans Fallback","Roboto"])
		brush_font.font_names=PackedStringArray(["Noto Serif CJK SC","Noto Serif SC","Noto Sans CJK SC"])
		typeface.fallbacks=[CALLIG]
		brush_font.fallbacks=[CALLIG]
	for font in [typeface,brush_font,latin]:
		font.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
		font.hinting=TextServer.HINTING_LIGHT

func grad(rect:Rect2,c:Color,d:Color,vert=false):
	var points=PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
	draw_polygon(points,PackedColorArray([c,c,d,d] if vert else [c,d,d,c]))

func txt(message,x,y,w,size_,color=P,align=0,font=null,line=0):
	if font==null:font=typeface
	var h=[HORIZONTAL_ALIGNMENT_LEFT,HORIZONTAL_ALIGNMENT_CENTER,HORIZONTAL_ALIGNMENT_RIGHT][align]
	var p=Vector2(x,y+(font.get_ascent(size_)-font.get_descent(size_))*.5)
	if line>0:draw_string_outline(font,p,str(message),h,w,size_,line,SHADOW)
	draw_string(font,p,str(message),h,w,size_,color)

func last_line(hero:int,won:bool,at:Vector2,pt:int,timed=false):
	var line=R.AFTER_WIN[hero] if won else R.AFTER_TIME[hero] if timed else R.AFTER_LOSS[hero]
	if not won and not timed:
		txt(line,at.x,at.y+15,699,pt,Color("47372c"),1,CALLIG)
		return
	var col=Color("b03224") if won else Color("455a66")
	stamp(Rect2(at-Vector2(0,39),Vector2(44,78)),["剑仙","嫁衣","雷符","御兽","炼器","琴心"][hero],col)
	txt(line,at.x+59,at.y+3,633,pt,Color(INK,.65),0,CALLIG,4)
	txt(line,at.x+57,at.y,633,pt,BONE,0,CALLIG)

func cut(rect:Rect2,bevel=10.) -> PackedVector2Array:
	var a=rect.position
	var z=rect.end
	var b=minf(bevel,minf(rect.size.y,rect.size.x)*.5)
	return PackedVector2Array([a+Vector2(b,0),Vector2(z.x-b,a.y),Vector2(z.x,a.y+b),z-Vector2(0,b),z-Vector2(b,0),Vector2(a.x+b,z.y),Vector2(a.x,z.y-b),a+Vector2(0,b)])

func pad(rect:Rect2,c:Color,stroke=Color.TRANSPARENT,b=9.,th=1.):
	var pts=cut(rect,b)
	draw_colored_polygon(pts,c)
	if stroke.a>0:
		pts.append(pts[0])
		draw_polyline(pts,stroke,th,true)

func diamond(p:Vector2,r:float,c:Color,width=-1.):
	var pts=PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p-Vector2(r,0)])
	if width<0:draw_colored_polygon(pts,c)
	else:
		pts.append(pts[0])
		draw_polyline(pts,c,width,true)

func rule(x,y,w,c=FAINT):
	draw_line(Vector2(x,y),Vector2(x+w,y),c,1,true)
	diamond(Vector2(x,y),3,c)
	diamond(Vector2(x+w,y),3,c)

func region(id:String,rect:Rect2) -> bool:
	hits.append([id,rect])
	return rect.has_point(cursor) or (keyboard!="" and keyboard==id)

func hit_at(pt:Vector2) -> String:
	for i in range(hits.size()-1,-1,-1):
		var h=hits[i]
		if not h[1].has_point(pt):continue
		if h.size()>2:
			var delta:Vector2=(pt-h[1].get_center()).abs()
			if delta.x+delta.y>h[2]:continue
		return h[0]
	return ""

func button(id,rect:Rect2,label,primary=false,size_=23):
	var hot=region(id,rect)
	var bg=CINNABAR if primary else Color("172529")
	if hot:bg=Color("cc4d32") if primary else Color("375050")
	var dx=clampf(rect.size.x*.092,7.,29.)
	swoosh(rect.grow_individual(dx,rect.size.y*.18,dx,rect.size.y*.16),bg,-.027,true)
	if primary or hot:
		swoosh(rect.grow_individual(dx+7.,rect.size.y*.15,dx+6.,rect.size.y*.15),Color(bg,.74),.011)
		var p=rect.position+Vector2(rect.size.x*.22,rect.size.y*.89)
		blade(p,p+Vector2(rect.size.x*.56,-3.),1.,GOLD)
	txt(label,rect.position.x,rect.get_center().y,rect.size.x,size_,PAPER if not hot else GOLD,1,CALLIG if size_>19 else typeface)

func round_portrait(who:int,center:Vector2,radius:float,c:Color):
	var tint=R.COLORS[who]
	draw_circle(center,radius+3,Color("071b23"),true,-1,true)
	draw_circle(center,radius,tint.darkened(.63),true,-1,true)
	var points=PackedVector2Array()
	var coords=PackedVector2Array()
	for i in 44:
		var q=Vector2.from_angle(i*TAU/44)
		points.append(center+q*radius)
		coords.append((Vector2.ONE+q)*.5)
	draw_colored_polygon(points,Color.WHITE,coords,PORTRAITS[who])
	draw_arc(center,radius,0,TAU,48,c,1.9,true)

func badge(x,y,msg):
	stamp(Rect2(x,y,44,49),msg)

func circle_icon(pos,radius,c):
	draw_arc(pos,radius,0,TAU,48,c,1.4,true)
	for i in 4:
		var a=i*PI*.5
		var u=Vector2.from_angle(a)
		draw_line(pos+u*(radius-4),pos+u*(radius+4),c,2,true)
	diamond(pos,radius*.48,c,1.3)


func slanted(id:String,p:Vector2,r:float) -> bool:
	hits.append([id,Rect2(p-Vector2.ONE*r,Vector2.ONE*(2.*r)),r])
	var dist=(p-cursor).abs()
	return dist.x+dist.y<=r or keyboard==id

func swoosh(r:Rect2,col:Color,angle:float=.0,solid:bool=false,reverse:bool=false):
	draw_set_transform(r.get_center(),angle,Vector2(-1 if reverse else 1,1))
	draw_texture_rect(WASH if solid else BRUSH,Rect2(-.5*r.size,r.size),false,col)
	draw_set_transform(Vector2.ZERO)

func stamp(r:Rect2,words:String,col:Color=OXIDE,angle:float=-.045):
	draw_set_transform(r.get_center(),angle)
	draw_texture_rect(SEAL,Rect2(-r.size*.5,r.size),false,col)
	var n=maxi(1,words.length())
	var spacing=r.size.y*.79/n
	var pt=roundi(minf(r.size.x*.68,spacing*.96))
	for i in n:
		txt(words[i],-r.size.x*.5,spacing*(i-(n-1)*.5),r.size.x,pt,PAPER,1,CALLIG)
	draw_set_transform(Vector2.ZERO)

func arc_ink(p:Vector2,r:float,col:Color,angle:float=.0):
	draw_set_transform(p,angle)
	draw_texture_rect(ORBIT,Rect2(Vector2.ONE*(-r*1.21),Vector2.ONE*(r*2.42)),false,col)
	draw_set_transform(Vector2.ZERO)

func blade(a:Vector2,b:Vector2,width_:float,col:Color):
	var n=(b-a).orthogonal().normalized()*width_
	var center_=a.lerp(b,.39)
	var pts=PackedVector2Array([a,center_+n*.74,b,center_-n])
	draw_colored_polygon(pts,col)
	pts.append(a)
	draw_polyline(pts,Color(col,col.a*.8),.93,true)

func sprig(p:Vector2,sz:float,col:Color,angle:float=.0):
	for i in 5:
		var u=Vector2.from_angle(i*TAU*.20+angle)
		draw_circle(p+u*sz*.59,sz*.407,col,true,-1,true)
		draw_line(p+u*sz*.19,p+u*sz*.52,Color(BONE,.52*col.a),1.,true)
	draw_circle(p,sz*.16,Color(GOLD,col.a),true,-1,true)

func paper_rule(x,y,w):
	grad(Rect2(x,y,w*.83,1.2),Color(STONE,.52),Color(COPPER,.41))
	grad(Rect2(x+w*.83,y,.17*w,1.2),Color(COPPER,.41),Color(COPPER,.03))
	diamond(Vector2(x,y+.6),3.8,COPPER)

func _focus_brackets():
	for pair in hits:
		if pair[0]!=keyboard:continue
		var box:Rect2=pair[1]
		var at=box.get_center()
		var width_=box.size.x*.5-(4. if box.size.x>75 else .0)
		for d in [-1,1]:
			var pt=at+Vector2(d*width_,0)
			diamond(pt,8,DEEP)
			diamond(pt,6,GOLD)
			diamond(pt,3,OXIDE)
		return
