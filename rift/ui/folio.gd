extends "res://rift/ui/ink.gd"
## A continuous painted character sheet. Buttons and portraits use the same
## coordinates as mouse hit testing, touch and the keyboard focus order.
const Realm=preload("res://rift/stages/realm.gd")
const MenuTips=preload("res://rift/ui/menu_tips.gd")
const MODE_LABELS=["单人","双人","试炼","演武"]
const MEDALS=["壹","贰","叁"]
const NUMBERS=["一","二","三","四","五","六"]
const PETAL_SHAPE=[Vector2(-.91,-.07),Vector2(-.46,-.44),Vector2(.36,-.53),Vector2(.87,-.15),Vector2(.68,.24),Vector2(.13,.50),Vector2(-.39,.35)]
const PIGMENTS=[Color("305155"),Color("643432"),Color("6a5334"),Color("51583d"),Color("263c4d"),Color("574555")]
var menu_tips=MenuTips.new()

func _petals():
	if app.reduced:return
	for i in 13:
		var t=fposmod(time*(.051+i%4*.009)+i*.174,1.)
		var x=185.+fposmod(i*191.,510.)+t*225.+45.*sin(11.*t+float(i))
		var p=Vector2(x,855*t-17.)
		var a=t*(6.+i%3*2.8)+i*1.8
		var w=(3.5+fmod(i*7.38,5.))*(1.-.46*t)
		var pts=PackedVector2Array()
		for q in PETAL_SHAPE:pts.append(p+Vector2(q.x,q.y*(.62+.42*cos(2.1*a))).rotated(a)*w)
		draw_colored_polygon(pts,Color(OXIDE,(.49+.19*sin(a))*smoothstep(.03,.19,t)*(1.-smoothstep(.74,1.,t))))

func _selection():
	var who=app.choice()
	region("turn",Rect2(315,111,709,663))
	# Flying props disappear into the painted page before reaching the type.
	# These strips sample the same paper coordinates as the 3D backdrop.
	if app.world.demo_age<R.CHARGE[who]+2.8:
		_paper_edge(Rect2(965,0,78,900),0.,1.)
		_paper_edge(Rect2(1043,0,557,900),1.,1.)
		_paper_edge(Rect2(0,0,289,900),1.,1.)
		_paper_edge(Rect2(289,0,63,900),1.,0.)
		_paper_edge(Rect2(289,0,754,75),1.,1.,true)
		_paper_edge(Rect2(289,75,754,53),1.,0.,true)
	_petals()
	_top()
	_portfolio(who)
	_description(who)
	_lineup()
	_below()
	var hint=menu_tips.visible_id(self) if app.modal=="" and app.message_time<=0 and not menu_tips.show_notes(app) else ""
	# Reserve the trait line for long notes. Both preview buttons, the
	# opponent and the current player's selection stay visible and usable.
	var inline_note=hint in ["arts","bomb_card","stage-","stage+"] or (hint=="start" and app.mode==1)
	if not inline_note:
		_trait(1050,466,"身法",float(R.SPEED[who])/550.)
		_trait(1212,466,"射速",.13/float(R.FIRE[who]))
		_trait(1374,466,"聚气",1.15/float(R.CHARGE[who]))
	if app.message_time>0:
		swoosh(Rect2(353,631,676,81),Color(DEEP,.94),-.007,true)
		txt(app.message,405,674,575,20,PAPER,1)
	elif hint!="":_menu_tip(hint,inline_note)

func _menu_tip(id:String,inline_note:bool):
	var words=menu_tips.content(app,id)
	if words.is_empty():return
	for item in hits:
		if item[0]!=id:continue
		var box:Rect2=item[1]
		var text_w=ceilf(typeface.get_string_size(words[0],HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)
		var key_w=ceilf(typeface.get_string_size(words[1],HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)
		var w=text_w+40.+(key_w+32. if key_w else .0)
		var above=box.get_center().y>640.
		var p=Vector2(box.get_center().x,box.position.y-38. if above else box.end.y+38.)
		if inline_note:p=Vector2(1285,466)
		elif id.begins_with("pick"):p=Vector2(box.end.x+w*.5+16.,box.get_center().y)
		elif id=="turn":p=Vector2(881,156)
		elif id=="watch":p.x=1118.-w*.5
		p.x=clampf(p.x,16.+w*.5,1584.-w*.5)
		var b=Rect2((p-Vector2(w*.5,24)).round(),Vector2(w,48))
		pad(b,Color(DEEP,.97),Color(BRASS,.93),6.)
		if id!="turn" and not inline_note:
			var at=Vector2(b.position.x,p.y) if id.begins_with("pick") else Vector2(clampf(box.get_center().x,b.position.x+15,b.end.x-15),p.y+(24 if above else -24))
			diamond(at,5.5,BRASS)
		txt(words[0],b.position.x+19,p.y,text_w+2,20,BONE,1)
		if key_w:
			var x=b.position.x+36.+text_w
			draw_line(Vector2(x,p.y-10),Vector2(x,p.y+10),Color(BRASS,.58),1.2,true)
			txt(words[1],x+15,p.y,key_w+2,19,GOLD,1)
		return

func _note_button(p:Vector2,large:bool=false):
	var r=42. if large else 32.
	region("moves",Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2.))
	var c=OXIDE if app.ui.menu_tips.show_notes(app) else STONE
	arc_ink(p,r*.6,c,-.18)
	draw_circle(p+Vector2.UP*r*.25,r*.078,c,true,-1,true)
	draw_line(p-Vector2.DOWN*r*.05,p+Vector2.DOWN*r*.32,c,r*.105,true)

func _top():
	swoosh(Rect2(-111,-9,470,146),Color(DEEP,.94),-.044)
	swoosh(Rect2(-83,6,428,123),Color(SOOT,.69),.01,true)
	txt("裂隙斗法",36,64,268,60,BONE,0,CALLIG)
	stamp(Rect2(279,43,35,42),"界")
	# A translucent strip of paper keeps branch tips out of the mode labels.
	swoosh(Rect2(354,0,860,119),Color(BONE,.75),-.006,true)
	swoosh(Rect2(367,11,790,94),Color(BONE,.52),.011,true)
	for i in 4:
		var box=Rect2(431+i*174,25,147,65)
		var hot=region("mode"+str(i),box)
		var chosen=app.mode==i
		if chosen:
			swoosh(box.grow_individual(13,13,13,11),OXIDE,-.055)
			swoosh(box.grow_individual(6,9,6,7),Color(OXIDE,.77),-.014)
		elif hot:
			swoosh(box.grow(9),Color(CINNABAR,.14),-.03)
		txt(MODE_LABELS[i],box.position.x,57,box.size.x,36 if chosen else 32,BONE if chosen else (OXIDE if hot else SOOT),1,CALLIG)
		if i<3 and app.mode not in [i,i+1]:
			diamond(Vector2(box.end.x+13,57),3,COPPER)
	button("online",Rect2(1098,32,76,49),"在线",false,22)
	button("lan",Rect2(1178,32,76,49),"手机",false,22)
	for i in 4:
		var p=Vector2(1295+i*79,55)
		var hot=region(["lesson","help","settings","quit"][i],Rect2(p-Vector2(34,32),Vector2(68,64)))
		var c=OXIDE if hot else SOOT
		if hot:arc_ink(p,25,Color(CINNABAR,.82),-.9)
		_glyph(i,p,c)

func _glyph(idx:int,p:Vector2,c:Color):
	match idx:
		0:
			for d in [-1,1]:
				var edge=p+Vector2(16*d,0)
				draw_line(edge+Vector2(0,-13),edge+Vector2(0,12),c,3.,true)
				for y in [-9,9]:draw_line(edge+Vector2(0,y),p+Vector2(0,y+3),c,2.,true)
				for y in [-4,0,4]:
					blade(p+Vector2(4*d,y+1.9),p+Vector2(12*d,y+.2),1.1,c)
			draw_line(p+Vector2(0,-6),p+Vector2(0,12),c,2.,true)
		1:
			arc_ink(p,15,c,-.32)
			txt("?",p.x-18,p.y-.6,36,27,c,1,CALLIG)
		2:
			draw_arc(p,11.,.0,TAU,28,c,2.3,true)
			draw_arc(p,4.5,.0,TAU,24,c,2.,true)
			for i in 8:
				var v=Vector2.from_angle(TAU/8*i+.15)
				draw_line(p+10.*v,p+15.*v,c,4.5,true)
		3:
			draw_polyline(PackedVector2Array([p+Vector2(4,-6),p+Vector2(4,-13),p+Vector2(-13,-13),p+Vector2(-13,13),p+Vector2(4,13),p+Vector2(4,6)]),c,2.3,true)
			blade(p+Vector2(-6,0),p+Vector2(17,0),1.8,c)
			draw_polyline(PackedVector2Array([p+Vector2(10,-7),p+Vector2(17,0),p+Vector2(10,7)]),c,2.5,true)

func _portfolio(who:int):
	for i in 6:
		var p=Vector2(124.+(i%2)*132,235.+i*88.)
		var picked=who==i
		var hot=slanted("pick"+str(i),p,88.)
		var r=88. if picked else (84. if hot else 78.)
		if picked:
			arc_ink(p,85.,Color(OXIDE,.91),-.65)
			diamond(p,r+9,BONE,1.8)
			sprig(p+Vector2(r+11.,.0),11.,CINNABAR)
		diamond(p+Vector2(.0,4.),r+5.,Color(SOOT,.52))
		diamond(p,r+4.5,OXIDE if picked else SOOT)
		diamond(p,r+2.,GOLD if picked or hot else Color("c4b390"),1.75)
		diamond(p,r-2.,CINNABAR if picked else PIGMENTS[i].lerp(SOOT,.40))
		var art=r-3.
		var vertices=PackedVector2Array()
		var coords=PackedVector2Array()
		for corner in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			vertices.append(p+corner*art)
			coords.append(Vector2(.5,.477)+corner*.466)
		draw_colored_polygon(vertices,Color.WHITE if picked or hot else Color(.82,.85,.84),coords,PORTRAITS[i])
		diamond(p,r-3.,Color(BONE,.64 if picked else .33),1.)
		if app.mode==2 and app.clears[i]>=0:
			stamp(Rect2(p+Vector2(40,-67),Vector2(38,42)),MEDALS[app.clears[i]])
		if app.mode==1 and app.selecting==1 and app.left==i:
			stamp(Rect2(p+Vector2(40,-67),Vector2(38,42)),"壹")
	if app.mode==2 and app.checkpoint>0:
		var btn=Rect2(33,792,335,62)
		var hot=region("load",btn)
		swoosh(btn.grow(15),CINNABAR if hot else OXIDE,-.03,true)
		txt("续战   "+R.NAMES[app.progress[1]]+"  ·  第"+NUMBERS[app.checkpoint]+"关",33,823,335,23,PAPER,1)
	elif app.mode in [0,2]:
		var trial=app.mode==2
		var score=app.trial_record if trial else app.record
		if score>0:
			swoosh(Rect2(-76,780,392,89),Color(DEEP,.83),-.044,true)
			txt("最高",46,822,76,25,GOLD,0,CALLIG)
			txt(str(score),123,822,170,25,BONE,0,latin)

func _description(who:int):
	var x=1050.
	var name_=R.NAMES[who]
	var fs=90 if name_.length()<4 else 84
	var width_=CALLIG.get_string_size(name_,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	txt(name_,x-9,201,442,fs,SOOT,0,CALLIG)
	stamp(Rect2(x+width_+13,140,40,121),R.TITLES[who],OXIDE,.046)
	paper_rule(x,279,464)
	_move_row(x,326,who,false)
	_move_row(x,402,who,true)
	if app.handset or app.touch_ui:_note_button(Vector2(x+437,211))
	paper_rule(x,503,470)

func _move_row(x:float,y:float,who:int,bomb:bool):
	var hot=region("bomb_card" if bomb else "arts",Rect2(x,y-35,470,70))
	var mark=Vector2(x+34,y)
	var ink=CINNABAR if hot else (OXIDE if bomb else DEEP)
	arc_ink(mark,29,ink,-.81)
	if bomb:txt("绝",x+4,y,60,35,ink,1,CALLIG)
	else:_skill(mark,who,ink)
	var notes=menu_tips.show_notes(app)
	txt(R.BOMBS[who] if bomb else R.SKILLS[who],x+88,y-13 if notes else y,240,28 if notes else 35,ink,0,CALLIG)
	if notes:txt(menu_tips.note(who,bomb),x+88,y+16,246,20,SOOT)
	var b=Rect2(x+344,y-24,125,48)
	swoosh(b.grow(6 if hot else 3),ink,-.025,true)
	var p=Vector2(x+373,y)
	draw_colored_polygon(PackedVector2Array([p+Vector2(-4,-7),p+Vector2(7,0),p+Vector2(-4,7)]),GOLD)
	txt("大招" if bomb else "试招",x+386,y,67,25,BONE,1,CALLIG)

func _skill(p:Vector2,who:int,c:Color):
	# The six insignia share a seal ring, but are readable at thumbnail size.
	match who:
		R.SWORD:
			for i in [-1,0,1]:
				var v=Vector2.from_angle(-1.02+.16*i)
				var k=v.orthogonal()
				var q=p-12.*v-9.*k*i
				blade(q,q+v*(37. if i==0 else 28.),2.38,c)
				blade(q-5.*k,q+5.*k,1.6,c)
				draw_line(q,q-v*7.,c,2.1,true)
		R.BRIDE:
			var v=Vector2(.48,-.88)
			var end_=p+v*20.
			draw_line(end_,p-v*24.,c,2.2,true)
			var k=v.orthogonal()
			var rib=end_+k*22.-v*19.
			for j in range(1,9):
				var start_=rib
				var a=j*PI/8.
				rib=p+k*cos(a)*22.+v*(1.+sin(a)*4.)
				draw_colored_polygon(PackedVector2Array([end_,start_,rib]),c)
				draw_line(rib,rib-v*4.5,c,1.7,true)
				if j<8 and j%2==0:draw_line(end_.lerp(rib,.25),rib,BONE,.9,true)
		R.SEAL:
			draw_set_transform(p,.27)
			draw_rect(Rect2(-12,-19,24,38),c,false,2.,true)
			for i in 3:blade(Vector2(-8,-13+i*5),Vector2(7,-17+i*5),1.6,c)
			draw_polyline(PackedVector2Array([Vector2(3,-7),Vector2(-6,6),Vector2(6,1),Vector2(-5,16)]),c,2.6,true)
			draw_set_transform(Vector2.ZERO)
		R.BEAST:
			for d in [-1,1]:
				var pts=PackedVector2Array()
				for pt in [Vector2(0,19),Vector2(19,-2),Vector2(21,-18),Vector2(7,-9),Vector2(0,-11)]:
					pts.append(p+pt*Vector2(d,1))
				draw_colored_polygon(pts,c)
				blade(p+Vector2(d*14,-4),p+Vector2(d*3,4),2.,BONE)
			diamond(p+Vector2(0,-6),3,BONE)
		R.FORGE:
			# Heavy square head above a wrapped handle, visible at icon size.
			draw_set_transform(p,.62)
			draw_line(Vector2(0,-9),Vector2(0,20),c,5.,true)
			draw_line(Vector2(-4,17),Vector2(4,17),c,3.,true)
			draw_rect(Rect2(-14,-15,28,13),c)
			for d in [-1.,1.]:
				draw_rect(Rect2(d*15.-2.,-17,4,17),c)
			diamond(Vector2(0,-8),5,BONE)
			draw_set_transform(Vector2.ZERO)
		R.QIN:
			for i in 5:
				var q=p+Vector2(1.,3.2)*(i-2)
				blade(q+Vector2(-22,7),q+Vector2(22,-7),1.1,c)
			for i in [-1,1]:
				var q=p+Vector2(11.,-3.)*i
				blade(q+Vector2(-3,-13),q+Vector2(3,13),2.1,c)

func _trait(x,y,caption,ratio):
	txt(caption,x-2,y,55,20,STONE)
	var units=clampf((ratio-.34)*7.58,0.,5.)
	for i in 5:
		var p=Vector2(x+59.+i*16.,y+8.)
		var v=Vector2(6,-16)
		var a=clampf(units-i,0.,1.)
		var side=Vector2(6,0)
		var points=PackedVector2Array([p-side,p+side,p+side+v,p-side+v])
		draw_colored_polygon(points,Color(SOOT,.20))
		if a>.01:
			var u=side*(a*2.-1.)
			draw_colored_polygon(PackedVector2Array([p-side,p+u,p+u+v,p-side+v]),SOOT)

func _lineup():
	var x=1050
	for i in 2:
		var y=555+i*74
		var id="stage" if i==0 else "enemy"
		var can_cycle=i==0 or app.mode!=1
		var foe=(app.left if app.selecting==1 else app.right) if app.mode==1 else app.enemy()
		var heading="战境" if i==0 else ["对手","一号" if app.selecting==1 else "二号","首战","对练"][app.mode]
		var option=R.STAGES[app.stage] if i==0 else R.NAMES[foe]
		txt(heading,x-1,y,78,24,STONE,0,CALLIG)
		var p=Vector2(x+178,y)
		if i==0:
			var tex=Realm.BACKS[app.stage]
			var stamp_=Rect2(p-Vector2(44,24),Vector2(88,48))
			draw_texture_rect_region(tex,stamp_,Rect2(0.,tex.get_height()*.13,tex.get_width(),tex.get_width()*.54545),Color(1.,.93,.86))
			draw_rect(stamp_.grow(3),Color(COPPER,.64),false,1.,true)
			draw_rect(stamp_,Color(SOOT,.61),false,1.,true)
		else:
			round_portrait(foe,p,26,GOLD)
			arc_ink(p,30,SOOT,.24)
		txt(option,x+243,y,174,29,SOOT,0,CALLIG)
		if can_cycle:
			for d in [-1,1]:
				var box=Rect2(x+(66 if d<0 else 126),y-32,(60 if d<0 else 346),64)
				var hot=region(id+("-" if d<0 else "+"),box)
				var tip=Vector2(x+(94 if d<0 else 445),y)
				if hot:arc_ink(tip,21,CINNABAR,.9)
				_chevron(tip,d,CINNABAR if hot else SOOT)
	if app.mode!=1:
		txt("难度",x-1,702,78,24,STONE,0,CALLIG)
		for i in 3:
			var b=Rect2(x+84+i*129,673,123,57)
			var hot=region("level"+str(i),b)
			var picked=i==app.level
			if picked:swoosh(b.grow_individual(9,11,11,8),OXIDE,-.035)
			elif hot:swoosh(b.grow(8),Color(CINNABAR,.15),-.04)
			txt(R.DIFFICULTIES[i],b.position.x,702,123,26,PAPER if picked else (OXIDE if hot else SOOT),1,CALLIG)
	else:
		# Keep the current player visible even with the controls tucked away.
		for i in 2:
			var active=i==app.selecting
			var cx=x+118+i*234
			if active:swoosh(Rect2(cx-90,668,180,68),OXIDE,-.035)
			txt("一号选角" if i==0 else "二号选角",cx-88,702,176,26,PAPER if active else STONE,1,CALLIG)
		_chevron(Vector2(x+235,702),1,COPPER)

func _chevron(p:Vector2,d:int,col:Color):
	var end_=p+Vector2(5*d,0)
	blade(p+Vector2(-5*d,-12),end_,2.1,col)
	blade(end_,p+Vector2(-5*d,12),2.3,col)

func _below():
	var sword=app.choice()==R.SWORD
	var extra=sword or (app.handset and app.choice()==R.BRIDE)
	var count=4 if extra else 3
	var span_=count*146.
	var left=684.-span_*.5
	swoosh(Rect2(left-41,778,span_+82,94),Color(DEEP,.95),-.014,true)
	for i in count:
		var b=Rect2(left+146.*i,786,146,76)
		var hot=region(["demo","study","flight","sword_focus" if sword else "lanterns"][i],b)
		if i>0:diamond(Vector2(b.position.x,824),3.5,BRASS)
		if hot:swoosh(b.grow(-6.),OXIDE,-.03,true)
		txt(["试演","观招","试飞","试剑" if sword else "收魂"][i],b.position.x,824,146,29,GOLD if hot else BONE,1,CALLIG)
	var label=["开始对决","选定一号" if app.selecting==0 else "双人开战","挑战五关","进入演武场"][app.mode]
	var r=Rect2(1200,754,339,104) if app.mode==0 else Rect2(1049,754,482,104)
	_launch("start",r,label)
	if app.mode==0:
		var b=Rect2(1032,776,130,65)
		var hot=region("watch",b)
		txt("观战",b.position.x,808,130,28,OXIDE if hot else SOOT,1,CALLIG)
		if hot:blade(Vector2(1036,831),Vector2(1148,829),1.7,OXIDE)

func _launch(id:String,r:Rect2,label:String):
	var hot=region(id,r)
	var c=CINNABAR if hot else DEEP
	swoosh(r.grow_individual(58,14,68,23),c,-.043)
	swoosh(r.grow_individual(39,8,49,4),Color(c,.87),-.018)
	var p=r.get_center()
	if app.handset:
		txt(label,r.position.x,p.y,r.size.x,47,GOLD,1,CALLIG)
		return
	txt(label,r.position.x+1,p.y,r.size.x-37,47,BONE if hot else GOLD,1,CALLIG)
	var tip=p+Vector2(r.size.x*.354,3)
	if hot and not app.reduced:tip.x+=3.7+sin(time*6.)*2.7
	draw_polyline(PackedVector2Array([tip+Vector2(10,-11),tip+Vector2(10,3),tip+Vector2(-12,3)]),GOLD,2.3,true)
	draw_polyline(PackedVector2Array([tip+Vector2(-4,-4),tip+Vector2(-12,3),tip+Vector2(-4,10)]),GOLD,2.3,true)

func _paper_edge(rect:Rect2,start:float,end_:float,vertical=false):
	var q=rect.position
	var z=rect.end
	var pts=PackedVector2Array([q,Vector2(z.x,q.y),z,Vector2(q.x,z.y)])
	var uv=PackedVector2Array()
	for point in pts:uv.append(point/Vector2(1600,900))
	var c=Color(1,1,1,start)
	var d=Color(1,1,1,end_)
	draw_polygon(pts,PackedColorArray([c,c,d,d] if vertical else [c,d,d,c]),uv,PLUM)
