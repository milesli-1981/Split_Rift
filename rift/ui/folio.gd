extends "res://rift/ui/ink.gd"
## A continuous painted character sheet. Buttons and portraits use the same
## coordinates as mouse hit testing, touch and the keyboard focus order.
const Realm=preload("res://rift/stages/realm.gd")
const MEDALS=["壹","贰","叁"]
const NUMBERS=["一","二","三","四","五","六"]
const PETAL_SHAPE=[Vector2(-.91,-.07),Vector2(-.46,-.44),Vector2(.36,-.53),Vector2(.87,-.15),Vector2(.68,.24),Vector2(.13,.50),Vector2(-.39,.35)]
const PIGMENTS=[Color("305155"),Color("643432"),Color("6a5334"),Color("51583d"),Color("263c4d"),Color("574555")]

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
	if app.message_time>0:
		swoosh(Rect2(353,631,676,81),Color(DEEP,.94),-.007,true)
		txt(app.message,405,674,575,20,PAPER,1)

func _top():
	swoosh(Rect2(-111,-9,470,146),Color(DEEP,.94),-.044)
	swoosh(Rect2(-83,6,428,123),Color(SOOT,.69),.01,true)
	txt("裂隙斗法",36,56,268,60,BONE,0,CALLIG)
	stamp(Rect2(279,34,35,42),"界")
	txt("S  P  L  I  T     R  I  F  T",50,99,220,14,GOLD,1,latin)
	# A translucent strip of paper keeps branch tips out of the mode labels.
	swoosh(Rect2(354,0,860,119),Color(BONE,.75),-.006,true)
	swoosh(Rect2(367,11,790,94),Color(BONE,.52),.011,true)
	for i in 4:
		var box=Rect2(421+i*174,25,167,65)
		var hot=region("mode"+str(i),box)
		var chosen=app.mode==i
		if chosen:
			swoosh(box.grow_individual(27,13,27,11),OXIDE,-.055)
			swoosh(box.grow_individual(19,9,19,7),Color(OXIDE,.77),-.014)
		elif hot:
			swoosh(box.grow(9),Color(CINNABAR,.14),-.03)
		txt(R.MODES[i],box.position.x,57,167,31 if chosen else 28,BONE if chosen else (OXIDE if hot else SOOT),1,CALLIG)
		if i<3 and app.mode not in [i,i+1]:
			diamond(Vector2(box.end.x+5,57),3,COPPER)
	button("lan",Rect2(1127,32,119,49),"手机对战",false,23)
	if not app.handset:txt("F6",1127,96,119,15,SOOT,1,latin)
	for i in 4:
		var p=Vector2(1295+i*79,55)
		var hot=region(["lesson","help","settings","quit"][i],Rect2(p-Vector2(34,29),Vector2(68,82)))
		var c=OXIDE if hot else SOOT
		if hot:arc_ink(p,25,Color(CINNABAR,.82),-.9)
		_glyph(i,p,c)
		txt(["入门","玩法","设置","退出"][i],p.x-34,92,68,17,c,1)
		if hot and app.modal=="" and (i in [0,1] or (i==3 and app.selecting==0)):
			txt(["F1","H","","Esc"][i],p.x-34,117,68,16,OXIDE,1,latin)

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
		if hot and not picked:
			swoosh(Rect2(p.x-81,p.y+14,162,52),Color(DEEP,.94),-.025,true)
			txt(R.NAMES[i],p.x-72,p.y+42,144,24,PAPER,1,CALLIG)
		if app.mode==2 and app.clears[i]>=0:
			stamp(Rect2(p+Vector2(40,-67),Vector2(38,42)),MEDALS[app.clears[i]])
		if app.mode==1 and app.selecting==1 and app.left==i:
			stamp(Rect2(p+Vector2(40,-67),Vector2(38,42)),"壹")
	swoosh(Rect2(-92,751,472,140),Color(DEEP,.73),-.044,true)
	var caption="选择角色" if app.mode!=1 else ("一号选角" if app.selecting==0 else "二号选角")
	txt(caption,53,795,147,32,BONE,0,CALLIG)
	if not app.handset:txt("A   /   D",207,797,103,20,GOLD,0,latin)
	elif app.choice() in [R.BRIDE,R.SWORD]:
		var bride=app.choice()==R.BRIDE
		region("lanterns" if bride else "sword_focus",Rect2(211,756,137,64))
		txt("收魂" if bride else "破界",209,793,140,30,GOLD,1,CALLIG)
	if app.mode==2 and app.checkpoint>0:
		var btn=Rect2(33,822,335,56)
		var hot=region("load",btn)
		swoosh(btn.grow(15),CINNABAR if hot else OXIDE,-.03,true)
		txt("续战   "+R.NAMES[app.progress[1]]+"  ·  第"+NUMBERS[app.checkpoint]+"关",33,850,335,21,PAPER,1)
	else:
		var trial=app.mode==2
		var score=app.trial_record if trial else app.record
		if score>0:txt(("试炼最高" if trial else "最佳战绩")+"     "+str(score),55,840,320,19,PAPER)
		elif app.handset:txt("点按头像换人",55,837,322,22,Color(PAPER,.9))
		else:txt("数字键  1 – 6  快选",55,837,322,18,Color(PAPER,.9))

func _description(who:int):
	var x=1050.
	var name_=R.NAMES[who]
	var fs=90 if name_.length()<4 else 84
	var width_=CALLIG.get_string_size(name_,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	txt(name_,x-9,201,442,fs,SOOT,0,CALLIG)
	stamp(Rect2(x+width_+13,140,40,121),R.TITLES[who],OXIDE,.046)
	paper_rule(x,279,464)
	var mark=Vector2(x+34,333)
	arc_ink(mark,33,SOOT,-.81)
	_skill(mark,who,OXIDE)
	txt(R.SKILLS[who],x+88,314,355,33,OXIDE,0,CALLIG)
	var one=R.DESC[who].trim_suffix("。")
	var pt=20
	while pt>16 and typeface.get_string_size(one,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>390.:pt-=1
	txt(one,x+88,350,394,pt,SOOT)
	var area=Rect2(x+1.,376.,465.,57.)
	var hover=region("bomb_card",area)
	swoosh(Rect2(x-13.,376.,130.,56.),CINNABAR if hover else OXIDE,-.021,true)
	var key="O" if app.mode==1 and app.selecting==1 else "X"
	txt("大招" if app.handset else key+"  大招",x+3,404,98,26 if app.handset else 23,BONE,1,CALLIG)
	txt(R.BOMBS[who],x+113,404,155,33,CINNABAR if hover else OXIDE,0,CALLIG)
	txt("清场  ·  无敌 3 秒",x+274,404,186,21,SOOT,2)
	_trait(x,463,"身法",float(R.SPEED[who])/550.)
	_trait(x+162,463,"射速",.13/float(R.FIRE[who]))
	_trait(x+324,463,"聚气",1.15/float(R.CHARGE[who]))
	paper_rule(x,503,470)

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
			for i in 9:
				var v=Vector2.from_angle(i*TAU/9)
				draw_line(p+v*14.,p+v*21.,c,6.,true)
			draw_arc(p,14.,.0,TAU,33,c,4.,true)
			diamond(p,9,c,1.8)
			diamond(p,4,c)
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
		txt("各控一侧，左手移动，右手出招" if app.handset else "1P   WASD / 空格 / X      2P   IJKL / U / O",x,702,478,23 if app.handset else 19,STONE,1)

func _chevron(p:Vector2,d:int,col:Color):
	var end_=p+Vector2(5*d,0)
	blade(p+Vector2(-5*d,-12),end_,2.1,col)
	blade(end_,p+Vector2(-5*d,12),2.3,col)

func _below():
	for i in 4:
		var b=Rect2(372+i*159,783,141,65)
		var hot=region(["demo","study","ultimate","flight"][i],b)
		swoosh(b.grow_individual(17,10,17,11),Color(OXIDE if hot or i==2 else DEEP,.94),-.042,true)
		txt(["试演","观招","看大招","试飞"][i],b.position.x+2,817,137 if app.handset else 90,31 if app.handset else 26,BONE,1,CALLIG)
		if not app.handset:txt(["空格","V","F3","F5"][i],b.position.x+88,817,47,17,GOLD,1,typeface if i==0 else latin)
	swoosh(Rect2(523,852,353,47),Color(BONE,.88),-.014,true)
	var a=Vector2(610,877)
	draw_set_transform(a,.0,Vector2(1.,.37))
	draw_arc(Vector2.ZERO,18.,-1.06,PI*1.41,27,STONE,2.4,true)
	draw_set_transform(Vector2.ZERO)
	blade(a+Vector2(7,-10),a+Vector2(14,-5),2.,STONE)
	txt("拖动人物可旋转",636,876,218,18,STONE,0)
	var label=["开始对决","确认一号角色" if app.selecting==0 else "双人开战","挑战五关","进入演武场"][app.mode]
	var r=Rect2(1200,754,339,104) if app.mode==0 else Rect2(1049,754,482,104)
	_launch("start",r,label)
	if app.mode==0:
		var b=Rect2(1032,776,130,65)
		var hot=region("watch",b)
		txt("观战",b.position.x,808,125 if app.handset else 84,28,OXIDE if hot else SOOT,1,CALLIG)
		if not app.handset:txt("G",b.position.x+85,809,25,20,OXIDE if hot else STONE,1,latin)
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
