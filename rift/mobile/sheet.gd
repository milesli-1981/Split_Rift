extends "res://rift/ui/interface.gd"
## The 3D surface keeps the original 1600 x 900 composition. Reuse each
## player's source rectangle without changing the projection or physics.
const WORLD=Rect2(0,0,1600,900)
const HOME=Rect2(0,0,800,900)
const AWAY=Rect2(800,0,800,900)
const DIM_INK=Color("0d2127")
const NOTE=Color("e2d5b7")
const REPLAY=preload("res://rift/game/tape.gd")
var device
var lane=HOME
var inset=Rect2()
var track=Rect2()
var deck=0.
var world_texture:ViewportTexture

func _init(owner_game):
	super(owner_game)
	device=owner_game.handset
	world_texture=device.field.get_texture()
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR

func arrange():
	var free=size.y-900.
	var top=floor(clampf(free*.438,214.,388.))
	lane=Rect2(0,top,800,900)
	deck=lane.end.y
	var w=floor(minf(263.,(top-30.)*8./9.))
	inset=Rect2(780.-w,(top-w*9./8.)*.5,w,w*9./8.)

func track_position(id:String,pos:Vector2)->Vector2:
	if id not in ["timeline","scrub"]:return pos
	var f=clampf((pos.x-track.position.x)/maxf(track.size.x,1.),0.,1.)
	return Vector2(330.+745.*f if id=="scrub" else 343.+632.*f,0.)

func _surface(rect:Rect2,source:Rect2=WORLD,modulate_=Color.WHITE):
	var factor=Vector2(device.field.size)/WORLD.size
	draw_texture_rect_region(world_texture,rect,Rect2(source.position*factor,source.size*factor),modulate_,false,true)

func _draw():
	time=app.clock
	hits.clear()
	var bounds=Rect2(Vector2.ZERO,size)
	# Fill only the unused safe-area margins, never stretch the playfield.
	draw_rect(bounds.grow(3000.),Color("071316"))
	if device.upright and device.overlay_only():
		_surface(external_box())
		return
	if device.upright:
		match app.screen:
			"menu":_front()
			"study":_inspect()
			"result":_results()
			_:_combat()
	else:
		_surface(bounds)
		if app.screen=="battle" and app.modal=="" and app.sim.outcome<0 and not app.touring:
			if not app.spectator:_wide_controls()
			if app.sim.practice and not app.lesson:_choices()
	if app.modal!="":
		hits.clear()
		if device.owns_modal():_panel()
	if device.upright and app.fade>.0:draw_rect(bounds,Color(INK,app.fade))

func external_box():
	return Rect2(0,size.y*.5-225.,800,450)

func _paper(rect:Rect2):
	draw_rect(rect,BONE)
	var ratio=rect.size.x/rect.size.y
	var source=Rect2(0,0,900*ratio,900)
	if ratio>1.77:source=Rect2(0,0,1600,1600./ratio)
	draw_texture_rect_region(PLUM,rect,source,Color(1.,1.,1.,.54))

func _label(id:String,box:Rect2,caption:String,active=false,pt=32):
	if id!="":region(id,box)
	if active:
		swoosh(box.grow_individual(6,-4,6,-4),OXIDE,-.023)
		swoosh(box.grow_individual(14,-10,14,-10),Color(CINNABAR,.65),.02,true)
	txt(caption,box.position.x,box.get_center().y,box.size.x,pt,PAPER if active else SOOT,1,CALLIG)

func _dark_button(id:String,box:Rect2,caption:String,active=false,pt=28):
	region(id,box)
	swoosh(box.grow_individual(6,0,6,1),Color(OXIDE if active else INK,.93),-.016,true)
	txt(caption,box.position.x,box.get_center().y,box.size.x,pt,BONE if active else GOLD,1,CALLIG)

func _portraits(y:float,viewing:bool=false):
	# All six entries are visible together. The red brush ring marks the
	# choice. The silhouette and label use the same stable roster index.
	var role=app.world.hero if viewing else app.choice()
	for i in 6:
		var center=Vector2(75.+130.*i,y)
		region(("show" if viewing else "pick")+str(i),Rect2(center-Vector2(63,58),Vector2(126,154)))
		if role==i:
			swoosh(Rect2(center-Vector2(56,49),Vector2(112,98)),Color(OXIDE,.87),-.05)
		round_portrait(i,center,44 if role==i else 38,BRASS if role==i else COPPER)
		if role==i:arc_ink(center,48.,OXIDE,.2)
		txt(R.NAMES[i],center.x-63,y+74,126,27,OXIDE if role==i else SOOT,1,CALLIG)

func _front():
	var who=app.choice()
	var base=size.y-500.
	_paper(Rect2(0,0,800,size.y))
	var hero_h=minf(910.,base-118.)
	var start=(base-hero_h+140.)*.5
	var stage=Rect2(0,start,800,hero_h)
	var span_=minf(900.,hero_h*1.08)
	var span_x=span_*800./hero_h
	_surface(stage,Rect2(684.-span_x*.5,445.-span_*.5,span_x,span_))
	grad(Rect2(0,start,800,99),Color(BONE,.9),Color(BONE,0.),true)
	grad(Rect2(0,stage.end.y-103.,800,103),Color(BONE,0.),Color(BONE,.89),true)
	region("turn",stage)
	swoosh(Rect2(-65,1,398,110),DEEP,-.035)
	txt("裂隙斗法",22,51,256,59,BONE,0,CALLIG)
	stamp(Rect2(270,24,38,47),"界")
	for i in 4:
		var pos=Vector2(401+110*i,45.)
		_glyph(i,pos,SOOT)
		region(["lesson","help","settings","quit"][i],Rect2(pos-Vector2(49,40),Vector2(98,96)))
		txt(["入门","玩法","设置","退出"][i],pos.x-48,86,96,25,SOOT,1,CALLIG)
	for i in 4:
		_label("mode"+str(i),Rect2(14+194*i,116,186,78),R.MODES[i],app.mode==i,34)
	var tag_y=maxf(start+58,238)
	swoosh(Rect2(24,tag_y-43.,120,292),Color(BONE,.88),-.05)
	grad(Rect2(0,tag_y-66.,147,320),Color(BONE,.85),Color(BONE,.14))
	for i in R.NAMES[who].length():
		txt(R.NAMES[who][i],37,tag_y+i*64.,73,64,SOOT,1,CALLIG)
	stamp(Rect2(50,tag_y+R.NAMES[who].length()*64.-9,45,86),"一号" if app.mode==1 and not app.selecting else ("二号" if app.mode==1 else "出阵"))
	for i in 4:
		txt(R.TITLES[who][i],108,tag_y+i*34.,37,29,OXIDE,1,CALLIG)
	var special=who in [R.BRIDE,R.SWORD]
	for i in (5 if special else 4):
		var top=tag_y-11.+i*93.
		_dark_button(["demo","study","ultimate","flight","lanterns" if who==R.BRIDE else "sword_focus"][i],Rect2(639,top,148,79),["试演","观招","看大招","试飞","收魂" if who==R.BRIDE else "破界"][i],i==2,31)
	var skill_y=base-54.
	swoosh(Rect2(78,skill_y-36.,644,70),Color(BONE,.94),.015)
	txt(R.SKILLS[who]+"    ·    "+R.BOMBS[who],115,skill_y,570,36,OXIDE,1,CALLIG)
	draw_rect(Rect2(0,base-5,800,505),Color(BONE,.83))
	_portraits(base+58)
	rule(39,base+168,722,Color(COPPER,.48))
	var y=base+222.
	_cycle_line("stage",Vector2(34,y),R.STAGES[app.stage])
	if app.mode!=1:_cycle_line("enemy",Vector2(420,y),R.NAMES[app.enemy()])
	else:txt("双人横屏对战",412,y,348,30,OXIDE,1,CALLIG)
	if app.mode!=1:
		for k in 3:
			_label("level"+str(k),Rect2(102+k*203,base+273,184,79),R.DIFFICULTIES[k],k==app.level,31)
	else:
		txt("各操一侧，左移右攻",70,base+310,660,29,STONE,1,CALLIG)
	var caption=["开始对决","选定一号" if app.selecting==0 else "双人开战","挑战五关","进入演武场"][app.mode]
	var left_id="load" if app.checkpoint>0 and app.mode==2 else ("back" if app.mode==1 and app.selecting==1 else "watch")
	if app.mode==1 and app.selecting==0:left_id="settings"
	if app.mode==3:left_id="fire_drill"
	var title={"load":"续关","back":"上一步","watch":"观战","settings":"设置","fire_drill":"练接球"}
	_label(left_id,Rect2(27,base+376,194,100),title[left_id],false,35)
	_dark_button("start",Rect2(253,base+370,494,104),caption,false,47)
	if app.message_time>0:
		swoosh(Rect2(70,skill_y-38,660,77),DEEP,.01)
		txt(app.message,83,skill_y,635,26,PAPER,1)

func _cycle_line(kind:String,point:Vector2,title:String):
	for d in [-1,1]:
		var pos=point+Vector2(173.+135.*d,0)
		region(kind+("-" if d<0 else "+"),Rect2(pos-Vector2(43,45),Vector2(86,90)))
		_chevron(pos,d,OXIDE)
	txt(title,point.x+72,point.y,201,33,SOOT,1,CALLIG)

func _scene_paper():
	# Tinted landscape wash continues into the margins, completely separate
	# from the aiming area. Only live game pixels appear between the rules.
	draw_rect(Rect2(Vector2.ZERO,size),DIM_INK)
	var upper=Rect2(0,0,800,lane.position.y)
	var lower=Rect2(0,deck,800,size.y-deck)
	draw_texture_rect_region(PLUM,upper,Rect2(0,0,1120,upper.size.y*1.4),Color(.36,.54,.54,.32))
	draw_texture_rect_region(PLUM,lower,Rect2(0,900-lower.size.y*1.35,1080,lower.size.y*1.35),Color(.39,.56,.54,.57))
	grad(upper,Color("152831aa"),Color("081720dc"),true)
	grad(lower,Color("06131fe4"),Color("0d282f64"),true)

func _combat():
	_scene_paper()
	var match_=app.sim
	var top=lane.position.y
	if app.touring:
		# In the flight study the second lane is empty. Keep the full path.
		_surface(lane,HOME)
		txt(R.STAGES[app.stage],20,top*.47,760,59,GOLD,1,CALLIG)
		_dark_button("prev",Rect2(35,deck+30,170,85),"上一个")
		_dark_button("route_step",Rect2(235,deck+30,330,85),"切换场景",true)
		_dark_button("next",Rect2(595,deck+30,170,85),"下一个")
		_dark_button("menu",Rect2(287,deck+163,226,90),"返回选角")
		return
	_surface(lane,HOME)
	if device.needs_landscape():
		draw_rect(lane,Color(INK,.76))
		var y=lane.get_center().y
		txt("双人同屏请横握",57,y-130.,686,60,GOLD,1,CALLIG)
		txt("对局已暂停，横屏后继续",44,y-47.,712,31,BONE,1,CALLIG)
		_dark_button("orient2",Rect2(122,y+42,275,96),"切换横屏",true,38)
		_dark_button("menu",Rect2(413,y+42,265,96),"返回选角",false,36)
		return
	for y in [top,deck]:
		draw_line(Vector2(0,y),Vector2(800,y),Color(GOLD,.62),2.)
		diamond(Vector2(400,y),5,GOLD)
	# The frame shows the entire other lane, never a second simulation.
	var focus=app.showing_ultimate and app.bomb_pattern!=null
	draw_rect(inset.grow(7),Color("061319"))
	_surface(inset,AWAY)
	draw_rect(inset.grow(3),Color(BRASS,.71),false,1.7)
	for corner in [inset.position,inset.end,Vector2(inset.position.x,inset.end.y),Vector2(inset.end.x,inset.position.y)]:
		diamond(corner,5.,BRASS)
	# Small side tag stays clear of the opponent's entry lane.
	stamp(Rect2(inset.position.x-31,inset.get_center().y-29,35,58),"招" if focus else "敌")
	var shade=inset.position.x-42.
	var stat_h=(top-76.)*.5
	var practice=match_.practice
	var display_time=maxi(0,ceili(D.LIMIT-match_.time))
	var text_="%d:%02d"%[display_time/60,display_time%60] if not practice else ("试招" if app.showing_ultimate else "演武")
	txt(text_,22,45,154,44,CRIMSON if not practice and display_time<=15 else GOLD,0,CALLIG if practice else latin)
	if app.mode==2:txt("第"+N[app.round_no]+"关",167,45,158,28,BONE,1,CALLIG)
	else:txt(R.STAGES[app.live_stage],155,45,184,27,Color(NOTE,.84),1,CALLIG)
	if app.screen=="battle" and match_.outcome<0:
		var pause=Vector2(shade-38,45)
		region("pause",Rect2(pause-Vector2(47,42),Vector2(94,84)))
		device.key_art(self,11,pause,1.)
	for i in 2:
		var cy=73.+(i+.5)*stat_h
		var p=match_.pilots[i]
		if app.lesson:break
		if i==1 and focus:
			txt(R.BOMBS[app.left],16,cy,shade,42,GOLD,1,CALLIG)
			continue
		_rider(p,cy,shade,stat_h)
	if app.lesson:_course(shade)
	if app.screen=="intro":
		_duel_title()
		return
	if app.screen=="review":
		_replay_panel()
		return
	if match_.outcome>=0:
		swoosh(Rect2(170,top+371,460,136),Color(INK,.9),-.036)
		txt("平局" if match_.outcome==2 else "胜负已分",149,top+438,502,60,GOLD,1,CALLIG)
		return
	if app.lesson:
		var done=app.lesson.finished()
		_dark_button("school_reset",Rect2(25,deck+9,365,72),"重新练习" if done else "重练此式")
		_dark_button("school_duel" if done else "menu",Rect2(410,deck+9,365,72),"开始对决" if done else "返回选角",done)
	elif app.sim.practice or app.showing_ultimate:_choices()
	else:_scoreline()
	if app.spectator:
		_dark_button("menu",Rect2(251,deck+142,298,99),"结束观战",true,35)
		return
	var room=size.y-deck-110.
	var mid=deck+89.+room*.5
	var r=minf(62.,(room-10.)*.25)
	var dist=minf(88.,room*.5-r)
	_pad(0,Vector2(161,mid),1.06)
	_action_key(0,0,Vector2(670,mid),83)
	_action_key(0,1,Vector2(483,mid-dist),r)
	_action_key(0,2,Vector2(483,mid+dist),r)

func _course(w:float):
	var course=app.lesson
	var done=course.finished()
	var title="六式已成" if done else "%s   %s"%[N[course.current],course.TITLES[course.current]]
	var step=course.hint(app.sim,true,app.auto_fire)[0].replace("拖动左半屏","拖动摇杆").trim_suffix("。")
	var tall=lane.position.y>292.
	var y=88. if tall else 73.
	txt(title,23,y+30,w-26,39,TEAL if done or course.wait>=0. else GOLD,0,CALLIG)
	var split=step.length() if step.length()<=15 else maxi(step.find("，")+1,9)
	txt(step.left(split),23,y+84,w-20,29,BONE)
	if split<step.length():txt(step.substr(split),23,y+124,w-20,29,BONE)
	if tall:
		for i in 6:diamond(Vector2(38.+i*43.,y+169),8,TEAL if i<course.current else (BRASS if i==course.current else STONE))

func _rider(p,y:float,w:float,h:float):
	var origin=Vector2(57,y)
	var radius=minf(36,h*.39)
	device.portrait(self,p.hero,origin,radius,p.side)
	if p.guarded():_status_ring(origin,radius+5.,1.-p.blast_age/D.BOMB_TIME,GOLD)
	var step=32.
	for i in 5:_vital(Vector2(117+i*step,y-11.),p.hp>i,.32 if p.hp==1 else .0)
	for i in 3:
		var a=Vector2(104+i*53.,y+16)
		draw_line(a,a+Vector2(45,0),Color("485053"),8.)
		var v=clampf((p.energy-i*10.)*.1,.0,1.)
		if v>0.:draw_line(a,a+Vector2(45.*v,0),[R.COLORS[p.hero],BRASS,CRIMSON][i],8.)
	if not app.sim.practice:
		for i in range(3):_talisman(Vector2(w-83+30*i,y),.11*(i-1),p.bombs>i)
	else:txt(R.NAMES[p.hero],267,y,w-275.,28,NOTE,1,CALLIG)

func _scoreline():
	var p=app.sim.pilots[0]
	var y=deck+47.
	var other=app.sim.pilots[1]
	diamond(Vector2(34,y),7.,TEAL)
	txt(str(p.score),55,y,197,38,BONE,0,latin)
	diamond(Vector2(766,y),7.,CRIMSON)
	txt(str(other.score),550,y,194,35,NOTE,2,latin)
	if p.chain>1:
		_chain_mark(Vector2(345,y),GOLD)
		txt(str(p.chain),368,y,68,32,GOLD,0,latin)
	if p.streak_depth>1:
		_burst_mark(Vector2(451,y),TEAL)
		txt(str(p.streak_depth),477,y,65,32,TEAL,0,latin)

func _duel_title():
	var y=lane.get_center().y
	var p=app.sim.pilots[0]
	swoosh(Rect2(69,y-79.,666,151),Color(INK,.88),-.031)
	txt(R.NAMES[p.hero],84,y,263,44,BONE,1,CALLIG)
	txt("战",352,y,96,61,CRIMSON,1,CALLIG)
	txt(R.NAMES[app.sim.pilots[1].hero],454,y,263,44,BONE,1,CALLIG)
	region("advance",Rect2(0,lane.position.y,size.x,size.y-lane.position.y))
	txt("轻触出阵",110,deck+123.,580,40,GOLD,1,CALLIG)

func _pad(side,rest:Vector2,factor:float):
	var active=(app.stick if side==0 else device.r_stick)>=0
	var offset=app.stick_vec if side==0 else device.r_direction
	var origin=(app.stick_base if side==0 else device.r_base) if active else rest
	var a=.84 if active else (.69 if device.upright else .32)
	var radius=75.*factor
	device.key_art(self,9,origin,radius/72.,a)
	var thumb=origin+offset*radius*.75
	device.key_art(self,10,thumb,factor,a)

func _action_key(side:int,k:int,pos:Vector2,r:float):
	var hero=app.sim.pilots[side]
	var primary=side==0
	var name_=["cast","blast","hold_fire" if app.auto_fire else "shoot"][k] if primary else ["right_cast","right_blast","right_shot"][k]
	var pressed=[not (app.holds if primary else device.r_charge).is_empty(),hero.blast_age<.32,not (app.triggers if primary else device.r_shoot).is_empty()][k]
	var spent=k==1 and not app.sim.practice and hero.bombs<=0
	var tile=k if k!=2 or app.auto_fire else 3
	if pressed:tile+=4
	elif spent:tile=8
	region(name_,Rect2(pos-Vector2.ONE*r,Vector2.ONE*r*2.))
	device.key_art(self,tile,pos,r/74.,1. if device.upright or pressed else .84)
	if k==0:
		var v=clampf(hero.charge/R.CHARGE[hero.hero],.0,3.)
		for n in 3:
			var a=Vector2.from_angle(PI*.5+(n-1)*.32)
			diamond(pos+a*(r-9),8.,R.BEADS[n] if v>=n+1 else Color("544b3b"))
		if v>.0:
			draw_arc(pos,r+1.,-PI*.5,-PI*.5+TAU*(v-floorf(v)),42,R.BEADS[mini(floori(v),2)],5.2,true)
	if k==1 and hero.bombs>0:
		for n in mini(3,hero.bombs):diamond(pos+Vector2((n-(mini(hero.bombs,3)-1)*.5)*15,r-10),4.8,GOLD)

func _wide_controls():
	if device.two_local():
		for i in 2:
			var x=i*800.
			_pad(i,Vector2(x+108,748),.9)
			_action_key(i,0,Vector2(x+696,731),69.)
			_action_key(i,1,Vector2(x+590,627),52.)
			_action_key(i,2,Vector2(x+554,761),51.)
	else:
		_pad(0,Vector2(145,726),1.)
		_action_key(0,0,Vector2(1456,737),76.)
		_action_key(0,1,Vector2(1465,579),59.)
		_action_key(0,2,Vector2(1299,765),57.)

func _choices():
	var y=deck+10. if device.upright else 818.
	var h=74 if device.upright else 72
	var keys=[]
	var labels=[]
	if app.showing_ultimate:
		keys=["auto1","auto2","auto3","ultimate","menu"]
		labels=["一阶","二阶","三阶","大招","选角"]
	elif app.fire_drill:
		keys=["auto1","auto2","auto3","auto4","menu"]
		labels=["一球","三球","连发","反弹","选角"]
	else:
		keys=["prev","next","dummy","menu"]
		labels=["上一位","下一位","出手" if app.passive else "停手","选角"]
	var split=ceili(keys.size()*.5)
	var w=770./keys.size() if device.upright else 481./split
	for j in keys.size():
		var active=(app.showing_ultimate and ((j<3 and app.auto_tier==j+1) or (j==3 and app.bomb_pattern!=null))) or (app.fire_drill>0 and app.fire_drill==j+1)
		var left=16.+j*w if device.upright else (730.-(split-j)*w if j<split else 870.+(j-split)*w)
		_dark_button(keys[j],Rect2(left+4.,y,w-8.,h),labels[j],active,30)

func _replay_panel():
	var tape=app.tape
	track=Rect2(49,deck+44,702,77)
	_scrubber("scrub",float(app.sim.tick)/maxi(1,tape.length()))
	for i in 5:
		var labels=["上帧","停" if tape.playing else "播","下帧",str(REPLAY.SPEEDS[tape.speed])+"×","返回"]
		_dark_button(["review_prev","review_play","review_next","review_rate","review_done"][i],Rect2(20+i*153,deck+154,144,87),labels[i],i==1)

func _scrubber(id:String,value:float):
	region(id,track)
	var pos=track.position+Vector2(0,track.size.y*.5)
	var end_=pos+Vector2(track.size.x,0.)
	var tip=pos.lerp(end_,clampf(value,.0,1.))
	draw_line(pos,end_,Color(BRASS,.43),4.)
	draw_line(pos,tip,TEAL,5.)
	diamond(tip,14.,GOLD)

func _inspect():
	var viewer=app.world
	_paper(Rect2(Vector2.ZERO,size))
	var y=size.y-533.
	var h=y-90.
	var wide=viewer.view in [3,viewer.RELIC] or viewer.take in [2,3]
	var sy=minf(h,900.)
	var sx=sy*800./h
	var source=Rect2(800.-sx*.5,(900.-sy)*.5,sx,sy)
	var frame=Rect2(0,100,800,h)
	if wide:
		# Widen framing for the floating canopy and the procession.
		source=Rect2(229,0,1142,900)
		frame=Rect2(0,100+(h-630.)*.5,800,630)
		draw_rect(Rect2(0,98,800,h+8),DEEP)
	_surface(frame,source)
	region("turn",Rect2(0,98,800,h))
	_label("close_study",Rect2(10,8,137,82),"返回",false)
	draw_rect(Rect2(0,y+103.,800,430),Color(BONE,.86))
	txt(R.NAMES[viewer.hero],182,48,435,44,SOOT,1,CALLIG)
	_label("study_bomb",Rect2(626,8,158,83),"试大招",true,31)
	var lane_y=y-95.
	if viewer.hero==R.BRIDE:_dark_button("parasol_lens",Rect2(20,119,184,80),"伞面",viewer.view==viewer.RELIC)
	for i in 2:
		_dark_button(["smaller","larger"][i],Rect2(593+95*i,119,87,80),["−","＋"][i],false,43)
	_dark_button("switch_lens",Rect2(29,lane_y,215,82),"换角度")
	_dark_button("play",Rect2(288,lane_y,226,82),"暂停" if viewer.playing else "播放",true)
	_dark_button("switch_rate",Rect2(554,lane_y,216,82),str(viewer.SPEEDS[viewer.rate])+"×")
	draw_rect(Rect2(0,y,800,103),DEEP)
	track=Rect2(52,y+9.,696,85)
	_scrubber("timeline",viewer.time/maxf(.001,viewer.duration))
	for i in 6:
		var box=Rect2(32+(i%3)*247,y+137.+floorf(i/3.)*92.,235,83)
		_label("take"+str(i),box,viewer.ACTIONS[i],viewer.take==i,36)
	rule(45,y+338,710,HAIRLINE)
	_portraits(y+420,true)

func _results():
	var g=app.sim
	var even=g.outcome==2
	var y=size.y-739.
	_paper(Rect2(Vector2.ZERO,size))
	if not even:
		var h=minf(900.,y+3.)
		var span_=minf(890.,h*1.235)
		var sx=800.*span_/h
		_surface(Rect2(0,(y-h)*.5,800,h),Rect2(522.-sx*.5,445.-span_*.5,sx,span_))
		grad(Rect2(0,(y+h)*.5-138,800,138),Color(BONE,0),BONE,true)
	var title="平局" if even else ("胜" if g.outcome==0 else "败")
	grad(Rect2(0,y-110,800,110),Color(BONE,0.),Color(BONE,.88),true)
	draw_rect(Rect2(0,y,800,size.y-y),Color(BONE,.88))
	if device.two_local() or app.spectator:title="平局" if even else ("一号胜" if g.outcome==0 else "二号胜")
	swoosh(Rect2(-36,33,366,161),DEEP,-.06)
	txt(title,17,110,245,77,GOLD,1,CALLIG)
	stamp(Rect2(261,72,50,71),"结算")
	for i in 2:
		var fighter=g.pilots[i]
		var x=183.+434.*i
		round_portrait(fighter.hero,Vector2(x,y+25.),47,BRASS)
		txt(R.NAMES[fighter.hero],x-146.,y+113,292,40,OXIDE if g.outcome==i else SOOT,1,CALLIG)
		var stats=[fighter.score,fighter.hp,fighter.kills,fighter.best,fighter.best_depth,fighter.returns,fighter.conversions]
		for n in stats.size():
			var cy=y+190+46*n
			if i==0:txt(["总分","生命","击破","最高连击","最高连爆","反弹","转化"][n],295,cy,210,28,STONE,1)
			txt(str(stats[n]),x-104,cy,208,39 if n==0 else 31,OXIDE if n==0 else SOOT,1,latin)
	rule(62,y+508,676,HAIRLINE)
	if app.mode==2:txt("第"+N[app.round_no]+"关    ·    "+str(app.run_score+(g.pilots[0].score if g.outcome==0 else 0)),144,y+544,512,28,OXIDE,1,CALLIG)
	elif app.new_record:txt("新纪录",144,y+542,512,35,OXIDE,1,CALLIG)
	_label("menu",Rect2(17,y+598,170,94),"选角",false,35)
	if app.tape:_label("review",Rect2(189,y+598,166,94),"回放",false,35)
	_dark_button("again",Rect2(415,y+588,340,105),"下一关" if app.mode==2 and g.outcome==0 and app.round_no<4 else "再战",false,43)

func _panel():
	var small=app.modal=="quit"
	var frame=Rect2(size.x*.5-368,size.y*.5-(204 if small else 405),736,408 if small else 810)
	draw_rect(Rect2(Vector2.ZERO,size),Color("041115c4"))
	_paper(frame)
	draw_rect(frame.grow(-13),Color(BONE,.78))
	draw_rect(frame.grow(-11),Color(COPPER,.57),false,1.7)
	var x=frame.position.x
	var y=frame.position.y
	var title={"settings":"设置","help":"斗法要诀","pause":"暂歇","quit":"退出游戏"}
	txt(title[app.modal],x+99,y+62,538,51,SOOT,1,CALLIG)
	_label("back",Rect2(x+585,y+25,121,78),"返回",false,30)
	rule(x+55,y+126,626,HAIRLINE)
	match app.modal:
		"settings":
			for i in 3:
				var label=["music","fx","speech"][i]
				var cy=y+182+i*85
				txt(["乐曲","音效","人声"][i],x+53,cy,122,34,SOOT,1,CALLIG)
				_label(label+"-",Rect2(x+179,cy-40,81,80),"−",false,41)
				_label(label+"+",Rect2(x+606,cy-40,81,80),"＋",false,41)
				for j in 10:
					var a=Vector2(x+291.+j*31,cy)
					draw_line(a+Vector2(-4,13),a+Vector2(4,-13),OXIDE if app.get(label)>j else Color(STONE,.25),12.,true)
			for i in 3:
				var cy=y+449+i*82.
				var key=["auto_fire","lowfx","shot_trails"][i]
				var value=[app.auto_fire,app.reduced,app.shot_trails][i]
				region(key,Rect2(x+30,cy-37,676,74))
				txt(["自动射击","简化特效","飞剑拖尾"][i],x+62,cy,335,34,SOOT,0,CALLIG)
				if value:swoosh(Rect2(x+505,cy-30,153,64),OXIDE,-.04)
				txt("开" if value else "关",x+501,cy,162,36,BONE if value else STONE,1,CALLIG)
			rule(x+56,y+669,620,HAIRLINE)
			for i in 3:
				_label("orient"+str(i),Rect2(x+34+i*227,y+693,208,83),["跟随手机","竖屏","横屏"][i],device.direction==i)
		"pause":
			var choices=["resume","retry","settings","help","menu"]
			for i in choices.size():
				_label(choices[i],Rect2(x+120,y+179+i*106,496,95),["继续斗法","重新开始","设置","玩法","返回选角"][i],i==0,39)
			txt(R.STAGES[app.live_stage]+"     ·     11.ai",x+69,y+739,598,28,STONE,1,CALLIG)
		"help":
			var how=[
				["移","拖动自己一侧，避开敌弹。","角色中心的菱形是受击点。"],
				["蓄","按住蓄力，松手施放。","关掉自动射击后，短按也能普攻。"],
				["绝","消耗一张符，清场并短暂无敌。","右手单独出招，移动无需松开。"],
				["返","击破火球送回去。反弹三次后，","谁再击破，就化为谁的专属攻击。"]]
			for i in how.size():
				var cy=y+201+i*130
				stamp(Rect2(x+50,cy-38,72,84),how[i][0])
				txt(how[i][1],x+149,cy-19,535,28,SOOT)
				txt(how[i][2],x+149,cy+23,535,26,STONE)
			_label("lesson" if app.screen=="menu" else "back",Rect2(x+183,y+676,370,89),"入门练习" if app.screen=="menu" else "返回",true,39)
		"quit":
			txt("要离开这局斗法吗？",x+72,y+206,592,36,SOOT,1,CALLIG)
			_label("back",Rect2(x+62,y+268,273,87),"留下",true,37)
			_label("confirm",Rect2(x+383,y+268,279,87),"退出",false,37)
