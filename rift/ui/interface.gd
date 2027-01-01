extends "res://rift/ui/folio.gd"
const D=preload("res://rift/game/duel.gd")
const Score=preload("res://rift/presentation/score.gd")
const CHARM_WORDS=preload("res://rift/ui/talisman.png")
const N=["一","二","三","四","五","六"]
const LOCAL_HINTS=["WASD 移动    空格 蓄力    X 大招","IJKL 移动    U 蓄力    O 大招"]

func _shown_tier()->int:
	if app.arts and app.arts.running:return app.arts.rank
	if app.left==R.SWORD and app.sim:
		var pilot=app.sim.pilots[0]
		return pilot.tier if pilot.charging else pilot.cast_level
	return app.auto_tier

func _draw():
	hits.clear()
	time=app.clock
	if app.handset and app.handset.upright and not app.handset.overlay_only():
		# Only lane-local cues belong in the source texture. The phone
		# sheet paints the two HUDs and finger targets at native resolution.
		if app.sim and app.screen!="result" and not app.touring:_duel()
		return
	if app.screen=="study":_study()
	elif app.screen=="result":_finish()
	elif app.screen=="album":_album()
	elif not app.sim:
		_selection()
	elif app.touring:_flight()
	else:
		_duel()
		if app.screen=="intro":_ready_panel()
		elif app.screen=="battle" and app.hitboxes and not app.online and not app.direct and not app.duet_framed and not app.duet_only and not app.moon_framed:
			_collision_view()
	if app.modal!="" and not (app.handset and app.handset.owns_modal()):
		hits.clear()
		draw_rect(Rect2(0,0,1600,900),Color(.019,.035,.042,.65))
		match app.modal:
			"online": _online()
			"lan": _lan()
			"pause": _pause()
			"settings": _settings()
			"listen": _listen()
			"help": _guide()
			"quit": _quit_prompt()
	if keyboard!="":_focus_brackets()
	if app.fade>0:
		draw_rect(Rect2(0,0,1600,900),Color(.012,.035,.041,app.fade))

func _flight():
	if app.clear_sky:
		if app.touch_ui:
			region("flight_hud",Rect2(1460,780,140,120))
			txt("显",1510,852,62,22,Color(PAPER,.67),1,CALLIG,2)
		return
	grad(Rect2(0,784,1600,116),Color(INK,.0),Color(INK,.77),true)
	button("prev",Rect2(31,827,60,49),"Q",false,19)
	txt(R.NAMES[app.left],92,851,148,29,PAPER,1,CALLIG,2)
	button("next",Rect2(240,827,60,49),"E",false,19)
	for i in 4:
		var r=Rect2(453+177*i,827,165,49)
		button("route"+str(i),r,str(i+1)+"  "+R.STAGES[i],app.stage==i,20)
	button("flight_hud",Rect2(1263,827,130,49),"H  隐藏",false,19)
	button("menu",Rect2(1412,827,150,49),"Esc  返回",false,19)
	var f=1.-smoothstep(3.,5.,app.sim.time)
	if f>.01:txt("方向键移动      ·      自动起伏，低空掠过会惊动四周",412,782,776,22,Color(BONE,f),1,null,3)
	if app.stick>=0:
		draw_circle(app.stick_base,66,Color(INK,.33))
		draw_circle(app.stick_base+app.stick_vec*61,22,Color(PAPER,.79))

func _duel():
	var game=app.sim
	var live=app.screen in ["battle","review"]
	if app.moon_framed or app.duet_framed:
		button("duet_lens" if app.duet_framed else "moon_lens",Rect2(38,840,164,43),"V  回双屏",false,18)
		button("auto3",Rect2(1214,840,132,43),"3  重放",false,18)
		button("menu",Rect2(1364,840,202,43),"Esc  返回选角",false,18)
		return
	# Restrained split with enough contrast on both bright snow and dark cliffs.
	var start=0. if game.practice else 55.
	grad(Rect2(778,start,22,900-start),Color(INK,0),Color(INK,.36))
	grad(Rect2(800,start,22,900-start),Color(INK,.36),Color(INK,0))
	draw_line(Vector2(800,start),Vector2(800,900),Color(BRASS,.73),1.6,true)
	grad(Rect2(0,822,1600,78),Color(INK,0.),Color(INK,.76),true)
	var warnings=[]
	var seam_alpha=Vector3.ONE
	var pause_alpha=1.
	for item in game.pieces:
		if app.world.closeup and item.side==1:continue
		if item.dead or item.age<0:continue
		var at=item.pos+Vector2(item.side*800,0)
		if item.tethered():_silk(item,at,game.tick)
		if item.kind in [D.ORB,D.RETURN] or item.twin_flower():
			if item.twin_flower():
				if not item.reflected_extra:
					# Let the petals cross the low divider without hiding the heart.
					pause_alpha=minf(pause_alpha,lerpf(.17,1.,smoothstep(48.,105.,at.distance_to(PAUSE_POS))))
				var trace=item.flower_warning()
				if trace.size()>1:
					var alpha=smoothstep(.13,.39,item.age)*smoothstep(.0,.37,item.transit)
					var offset=Vector2(item.side*D.WIDTH,0.)
					for j in range(1,trace.size()):
						var a=trace[j-1]+offset
						var b=trace[j]+offset
						draw_line(a,b,Color("440615",alpha*.54),3.4,true)
						draw_line(a,b,Color("ff8878",alpha*.71),1.4,true)
			# Keep the divider ornaments off the moving flame and its wake.
			if item.transit>0 and item.flight>0:
				var tail=item.cross(maxf(0.,1.-item.transit/item.flight-.30))+Vector2(item.side*800,0)
				for i in 3:
					var gem=Vector2(800,181+269*i)
					var distance=gem.distance_to(Geometry2D.get_closest_point_to_segment(gem,at,tail))
					seam_alpha[i]=minf(seam_alpha[i],smoothstep(1.75*item.radius,3.3*item.radius,distance))
			continue
		if item.transit>0:
			var q=item.target+Vector2(item.side*800,0)
			var t=item.transit/item.flight
			if item.kind==D.EXTRA:
				# Jade fissures are already visible exactly where the sword
				# will emerge. A displaced cross would give a second origin.
				if item.style==R.SWORD:continue
				if item.style==R.BRIDE and item.pos.distance_squared_to(item.target)<78.*78.:continue
				warnings.append([item,q,t])
			else:
				draw_arc(q,13+t*31,0,TAU,28,Color(BRASS,.86),2,true)
				diamond(q,10+t*6,Color(P,.75),2)
		elif item.kind==D.RELIC:
			_forge_mark(item,at,game.pilots[item.side])
		elif item.kind==D.BOSS and not item.is_mirror():
			if not item.salvo.is_empty():_volley_marks(item)
		elif item.kind==D.EXTRA or item.kind==D.FIEND:
			if item.kind==D.EXTRA and item.age<.40 and item.step>0:_extra_track(item)
			if item.kind==D.EXTRA and item.style==R.SEAL and item.age>=1.1 and item.age<1.62:
				var foot=Vector2(at.x,847.)
				_telegraph(PackedVector2Array([at+Vector2.DOWN*26.,foot]),Color("ffce77",.37+.4*smoothstep(1.26,1.6,item.age)),2.)
			if item.kind==D.EXTRA and item.style in [R.SWORD,R.BRIDE]:continue
			var r=item.radius+9+3*sin(app.world.local_clock*8.)
			for t in 4:
				var angle=time*2+t*PI*.5
				draw_arc(at,r,angle,angle+.63,8,_extra_color(item) if item.kind==D.EXTRA else P,1.8,true)
			if item.kind==D.FIEND:_danger(at+Vector2(0,-52))
	for i in 3:
		var gem=Vector2(800,181+269*i)
		diamond(gem,6,Color(BRASS,seam_alpha[i]))
		diamond(gem,4,Color(SEA,seam_alpha[i]))
	_place_warnings(warnings)
	if live:
		for item in app.world.ui_events:
			_event(item)
	if live:
		for p in game.pilots:
			if app.world.closeup and p.side==1:continue
			if p.hp>0:
				if p.guarded():_bomb_name(p)
				_cast_marks(p,game.tick)
				_pilot(p)
	if app.handset and app.handset.upright:
		if app.lesson and live:_lesson_targets()
		return
	_header()
	if app.bomb_pattern:_spell_study(game.pilots[0])
	if app.screen=="review":
		_review_bar()
		for p in game.pilots:_stats(p,807.)
		return
	if live and not app.lesson and not app.fire_drill and not app.showing_ultimate:
		for p in game.pilots:_stats(p,867.)
	if live and game.outcome>=0:
		var t=app.finish_age
		var col=Color(BRASS,.32*(1.-smoothstep(.0,.198,t)) if not app.reduced else 0.)
		draw_rect(Rect2(0,0,1600,900),col)
		if t>.16:
			var k=smoothstep(.16,.31,t)
			var alpha=k*(1.-smoothstep(.68,.87,t))
			var y=423-(1.-k)*16
			swoosh(Rect2(565,y-66,470,132),Color(INK,.88*alpha),-.043)
			txt("胜负已分" if game.outcome!=2 else "平局",661,y,278,48,Color(GOLD,alpha),1,CALLIG)
	elif live:
		_pause_icon(pause_alpha)
		if app.online and app.modal=="" and app.sim.outcome<0:
			if app.online.received==0:_pill(Vector2(800,740),"等待双方就绪",GOLD,225)
			elif app.sim.tick<150:_pill(Vector2(800,740),"我方在左侧" if app.online.seat==0 else "我方在右侧",GOLD,210)
		if app.direct and app.direct.stalled() and app.modal=="":
			_pill(Vector2(800,740),"等待手机同步",GOLD,225)
		if app.spectator:return
		if app.handset:
			# Thumb controls are painted in the safe area outside this viewport.
			if app.lesson:_lesson()
			return
		if app.touch_ui and app.mode!=1:
			for i in (2 if app.auto_fire else 3):
				var q=[Vector2(1456,748),Vector2(1467,604),Vector2(1315,778)][i]
				var hot=region(["cast","blast","shoot"][i],Rect2(q-Vector2(60,60),Vector2(120,120)))
				var pressed=(i==0 and not app.holds.is_empty()) or (i==2 and not app.triggers.is_empty())
				draw_circle(q,56,Color(INK,.84 if hot else .48))
				draw_arc(q,53,0,TAU,48,[TEAL,BRASS,P][i],4 if pressed else 2,true)
				txt(["蓄力","大招","射击"][i],q.x-56,q.y,112,24,P,1)
			if app.stick>=0:
				draw_circle(app.stick_base,68,Color(INK,.35))
				draw_circle(app.stick_base+app.stick_vec*61,25,Color(PAPER,.8))
		elif app.lesson:
			txt(LOCAL_HINTS[0] if app.auto_fire else "WASD 移动    C 射击    空格 蓄力    X 大招",25,871,673,19,PAPER,1,null,2)
		elif game.practice:
			if app.formation_preview>=0:
				button("wave_prev",Rect2(41,851,78,40),"PgUp",false,17)
				txt("第 %02d 波"%(app.preview_wave()+1),122,871,94,20,PAPER,1,brush_font,2)
				button("wave_next",Rect2(219,851,78,40),"PgDn",false,17)
				button("wave_retry",Rect2(307,851,94,40),"R 重试",false,17)
				txt("C 射击",1254,871,108,18,PAPER,1,null,2)
			var cx=50 if app.fire_drill or app.arts else (204 if app.showing_ultimate else 414)
			button("prev",Rect2(cx,851,63,40),"Q",false,17)
			txt(R.NAMES[app.left],cx+68,871,135,21,PAPER,1,brush_font,2)
			button("next",Rect2(cx+207,851,63,40),"E",false,17)
			if not app.fire_drill:
				var keys=["1 三剑","2 破界","3 剑冢"] if app.left==R.SWORD else ["1 绝技","2 破界","3 法相"]
				if app.left==R.FORGE:
					for j in 3:keys[j]=str(j+1)+" "+R.FORGE_ARTS[j]
				var current=_shown_tier()
				for k in 3:
					var r=Rect2(891+139*k,851,129,40) if app.showing_ultimate else Rect2(848+85*k,851,79,40)
					button("auto"+str(k+1),r,keys[k],current==k+1,17)
			if app.showing_ultimate:
				var preview=game.pilots[0]
				if app.arts:
					var hint=app.arts.tip(game.tick)
					if app.duet_only and game.tick<app.arts.release:
						hint="IJKL 躲招　Y 还击" if not app.arts.defending else "已接手右侧　找水纹缺口"
					if app.duet_only and not app.arts.defending:
						txt(hint,333,871,329,19,PAPER,1,brush_font,2)
						button("duet_lens",Rect2(673,851,152,40),"V  取消近景" if app.duet_close else "V  近看合奏",app.duet_close,17)
					else:txt(hint,333,871,407,22,PAPER,1,brush_font,2)
				elif app.moon_preview:
					button("moon_lens",Rect2(540,851,187,40),"V  取消近景" if app.moon_close else "V  近看白狐",app.moon_close,18)
				elif not app.lantern_preview and preview.charging and preview.tier>0:
					var role=preview.hero
					var name_=[R.SKILLS[role],R.EX[role],"法相 "+R.BOSSES[role]][preview.tier-1]
					if role==R.FORGE:name_=R.FORGE_ARTS[preview.tier-1]
					txt(name_,500,871,346,21,BRASS,1,brush_font,2)
				if app.lantern_preview:
					var title="引魂伞  ·  小鬼引路" if app.paper_preview else "引魂伞  ·  走马灯"
					txt("百鬼送嫁" if app.bomb_pattern else title,500,871,346,21,GOLD,1,brush_font,2)
				if app.bomb_pattern:
					if app.bomb_pattern.pending:_pill(Vector2(400,792),"按 X   ·   施放大招",GOLD,253)
					elif not game.pilots[0].guarded():
						button("ultimate",Rect2(238,778,324,58),"F3  再放「"+R.BOMBS[app.left]+"」",true,22)
				button("menu",Rect2(1324,851,231,40),"Esc  返回选角",false,18)
			elif not app.fire_drill:button("dummy",Rect2(1103,851,111,40),"T 继续" if app.passive else "T 停手",app.passive,17)
		if app.fire_drill:_fire_drill()
		if app.lesson:_lesson()

func _fire_drill():
	var tier=app.fire_drill
	var at=23 if app.touch_ui else 845
	for j in 4:
		button("auto"+str(j+1),Rect2(at+115*j,851,107,40),["1  往返","2  夹击","3  连发","4  取舍"][j],tier==j+1,18)
	button("fire_drill",Rect2(at+460,851,116,40),"F4  重练",false,18)
	button("menu",Rect2(at+584,851,139,40),"返回选角",false,18)
	var fire="按住射击" if app.touch_ui else "按住 C"
	if tier==4:
		# The instruction belongs under the fight, away from the approach.
		var next_=app.choice_rank
		var tip="提前侧移，让过金火" if next_==2 else "对准青白火，击破后追击"
		if not app.auto_fire:
			tip="松开射击，侧移让过金火" if next_==2 else fire+"，对准青白火击破"
		var dye=GOLD if next_==2 else TEAL
		for q in app.sim.pieces:
			if q.kind==D.EXTRA:
				tip=R.DODGE_HINT[q.style] if q.side==0 else R.NAMES[q.style]+" · "+R.EX[q.style]
				dye=R.COLORS[q.style]
			elif q.kind==D.RETURN and q.side==1:
				tip="青白火已送到对面，准备躲避"
		txt(tip,839 if app.touch_ui else 326,871,391 if app.touch_ui else 427,19,dye,1,null,2)
	elif tier==1:
		var hint="反弹三次后，谁击破就用谁的招式"
		var hue=PAPER
		for item in app.sim.pieces:
			if item.kind==D.EXTRA:
				hint=R.DODGE_HINT[item.style] if item.side==0 else R.NAMES[item.style]+" · "+R.EX[item.style]
				hue=R.COLORS[item.style]
			elif item.side==0 and item.offers_finish():
				hint="打回金火会给对手追击机会，可侧移避让"
				hue=GOLD
			elif item.side==0 and item.can_convert():
				hint="击破青白火，施展"+R.EX[app.left]
				hue=TEAL
			elif item.side==1 and item.can_convert():
				hint="对方击破青白火，可使出"+R.EX[app.right]
				hue=GOLD
			elif not app.auto_fire:hint=fire+"，瞄准火球"
		txt(hint,839 if app.touch_ui else 326,871,404 if app.touch_ui else 427,18,hue,1,null,2)
	elif app.sim.tick<68:
		var tip="三路合围，从空隙穿过" if tier==2 else "三枚一组，留意下个落点"
		_pill(Vector2(400,800),tip,GOLD,483,1.-smoothstep(46.,67.,app.sim.tick))

func _review_bar():
	var track=app.tape
	var total=track.length()
	var tick=app.sim.tick
	var label="暂停" if track.playing else ("重播" if tick>=total else "播放")
	swoosh(Rect2(-175,795,1950,146),Color(DEEP,.94),.0,true)
	draw_rect(Rect2(0,827,1600,73),Color(DEEP,.54))
	rule(0,827,1600,Color(BRASS,.74))
	button("review_play",Rect2(26,840,116,47),label,true,21)
	button("review_prev",Rect2(152,840,74,47),"-1 帧",false,17)
	button("review_next",Rect2(234,840,74,47),"+1 帧",false,17)
	var hot=region("scrub",Rect2(320,832,765,67))
	var now=330.+745.*tick/total
	draw_rect(Rect2(330,854,745,4),Color(DIM,.37))
	draw_rect(Rect2(330,854,now-330.,4),Color(TEAL,.95))
	for event in track.events:
		var at=330.+745.*event[0]/total
		var s=1 if event[2] else -1
		var cc=CRIMSON if event[1]==&"hurt" else (BRASS if event[1] in [&"summon",&"bomb"] else TEAL)
		diamond(Vector2(at,856+s*9.),5 if event[1]!=&"cast" else 3.,cc)
	draw_circle(Vector2(now,856),9. if hot else 7.,PAPER)
	txt("%.2f / %.2f s"%[tick/60.,total/60.],330,882,162,16,P,0,latin)
	txt("上排 1P  ·  下排对手",490,882,185,15,DIM)
	for i in 3:
		var cc=[TEAL,CRIMSON,BRASS][i]
		var x=700.+[.0,103.,221.][i]
		diamond(Vector2(x,882),5,cc)
		txt(["绝技","受击","大招或法相"][i],x+15.,882,139,16,PAPER)
	button("review_rate",Rect2(1117,840,149,47),["¼ 速","½ 速","原速"][track.speed],false,20)
	button("review_done",Rect2(1284,840,288,47),"返回结算    Esc",false,21)

func _lesson():
	var course=app.lesson
	var done=course.finished()
	var step=course.current
	var passed=course.wait>=0
	var hints=course.hint(app.sim,app.touch_ui,app.auto_fire)
	var color_=TEAL if passed or done else BRASS
	var title="六式已成" if done else course.TITLES[step]
	var num="入门练习" if done else "入门练习     %02d / 06"%[step+1]
	_slip(Rect2(862,200,662,365))
	var ink_color=Color("326459") if passed or done else OXIDE
	txt(num,1052,246,243,20,ink_color,0)
	for k in 6:
		var yes=done or k<step or (passed and k==step)
		var here=not done and k==step
		if yes:sprig(Vector2(1299+33*k,248),11.,Color("326459"))
		else:diamond(Vector2(1299+33*k,248),8,OXIDE if here else HAIRLINE,-1. if here else 1.5)
	rule(903,287,580,HAIRLINE)
	txt(title,904,338,570,45,SOOT,0,CALLIG)
	txt(hints[0],904,400,584,23,ink_color)
	txt(hints[1],904,439,584,20,SOOT)
	if done:
		button("school_reset",Rect2(904,480,199,55),"重新练习",false,21)
		button("school_duel",Rect2(1123,480,360,55),"开始对决   ↵",true,23)
	else:
		button("school_reset",Rect2(904,480,199,55),"重练此式   R",false,19)
		button("menu",Rect2(1123,480,180,55),"返回选角",false,19)
		if passed:txt("已完成",1311,508,172,24,ink_color,2,CALLIG)
		elif step in [3,5]:
			var p=app.sim.pilots[0]
			for k in 3:
				var x=1342+k*56
				circle_icon(Vector2(x,507),14,ink_color if p.tier>k else STONE)
				if p.tier>k:diamond(Vector2(x,507),6,ink_color)
	_lesson_targets()

func _lesson_targets():
	var course=app.lesson
	if course.finished() or course.wait>=0.:return
	var step=course.current
	var color_=BRASS
	if step in [0,1,2]:
		var at=course.point
		var radius=52+6*sin(4.8*time)
		if step in [1,2]:
			var start=Vector2(at.x,at.y+67)
			if step==2:start.y=143.
			draw_dashed_line(start,Vector2(at.x,784),Color(BRASS,.58),2,11)
			at=Vector2(at.x,682)
			var pos=app.sim.pilots[0].pos
			if absf(pos.x-at.x)<32 and pos.y>at.y-185:color_=TEAL
		for k in 4:draw_arc(at,radius,k*PI*.5+time,k*PI*.5+time+.97,16,color_,2.5,true)
		var text_=["拾取","移动到下方","对准弹道"][step]
		_pill(at+Vector2(0,83),text_,color_,162)

func _telegraph(points,c,width):
	if points.size()<2:return
	draw_polyline(points,Color(INK,c.a*.56),width+1.9,true)
	draw_polyline(points,c,width,true)
	var tip=points[points.size()-1]
	var dir=(tip-points[points.size()-2]).normalized()
	var normal=dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([tip+dir*9.,tip-dir*6.+normal*5.,tip-dir*6.-normal*5.]),Color(c,minf(1.,c.a+.37)))

# Marks share the real entry X. Keep simultaneous warnings on separate
# rows, below the portraits and above the active flight whenever possible.
func _place_warnings(marks:Array):
	if marks.is_empty():return
	var slots=[[],[],[],[]]
	for mark in marks:
		var pt:Vector2=mark[1]
		if mark[0].style==R.QIN:
			_entry_mark(mark[0],pt,mark[2])
			continue
		var row=0
		for bucket in slots:
			var clear=true
			for other in bucket:
				if absf(pt.x-other)<43.:
					clear=false
					break
			if clear:break
			row+=1
		row=mini(row,slots.size()-1)
		slots[row].append(pt.x)
		_entry_mark(mark[0],pt+Vector2(0,row*28.),mark[2])

func _extra_color(item):
	return R.COLORS[item.style].lightened(.21)

# Only an unblockable follow-up receives an entry cross.
func _entry_mark(item,at:Vector2,k:float):
	var c=_extra_color(item)
	var r=7.68+6.21*k
	for d in [-1.,1.]:
		var diagonal=Vector2(r*.55*d,r*.8)
		draw_line(at-diagonal,at+diagonal,Color(INK,.82),5.,true)
		draw_line(at-diagonal,at+diagonal,c,2.1,true)
	var reach=r+4
	for d in [-1.,1.]:
		var a=PI*.5+PI*.5*d
		draw_arc(at,reach,a-.57,a+.57,9,Color(c,.75),1.71,true)

func _extra_track(item):
	if item.style==R.SWORD:
		var ray=item.sword_trace()
		if ray.size()==2:
			var shift=Vector2(item.side*800.,.0)
			_sword_line(ray[0]+shift,ray[1]+shift,smoothstep(.0,.40,item.age))
		return
	var points=PackedVector2Array()
	var to=1.12 if item.style!=R.BEAST else .33
	if item.style==R.SEAL:to=1.81
	if item.style==R.FORGE:to=1.92
	if item.style==R.QIN:return # the snapped string is the path itself
	for j in 31:
		var p=D.extra_path(item,to*j/30.)
		if p.x<4. or p.x>796. or p.y>898. or p.y<92.:break
		points.append(p+Vector2(item.side*800,0))
	if item.style==R.BRIDE:
		# Project the incoming weave below the petals. Do not put a
		# spinning reticle over the flower or its filaments.
		if points.size()>7:_telegraph(points.slice(6),Color("ff9585",.76),2.2)
		return
	_telegraph(points,Color(_extra_color(item),.58),1.7)
	draw_arc(item.pos+Vector2(item.side*800,0),item.radius+12,-PI*.5,-PI*.5+TAU*item.age/.40,26,BRASS,2.5,true)

# Seven silk threads start at the locked launch position. Leave the
# lantern paper visible and carry the warning on the rest of each curve.
func _silk_warning(path:PackedVector2Array,center:Vector2,charge:float):
	if path.size()<2:return
	var border=PackedColorArray()
	var thread=PackedColorArray()
	var end=path.size()-1
	for i in path.size():
		var u=i/float(end)
		var clear=smoothstep(32.,67.,path[i].distance_to(center))
		var a=(.32+.31*charge)*lerpf(.12,1.,clear)*(.61+.39*smoothstep(.0,.22,u))
		border.append(Color(.108,.013,.024,a*.85))
		thread.append(Color(1.,.258+.217*u,.19+.134*u,a+.104*clear))
	draw_polyline_colors(path,border,3.64,true)
	draw_polyline_colors(path,thread,1.48,true)
	var tip=path[end]
	var dir=(tip-path[end-1]).normalized()
	var side=dir.orthogonal()
	var bud=PackedVector2Array([tip+dir*6.,tip+side*3.02,tip-dir*7.,tip-side*3.02])
	draw_colored_polygon(bud,Color(.97,.15,.108,.76+.19*charge))
	draw_line(tip-dir*2.,tip+dir*4.,Color(1.,.887,.66,.76),1.68,true)

# A single change of direction per phrase. The filaments from the
# players are faint. The warm edge alone shows where to move.
func _song_warning(item,shot:Array,offset:Vector2,charge:float):
	var mark:Vector2=item.target+offset
	var voice=D.qin_voice(item.step)
	var tone=Color(["8de8fa","ffd086","ffdeab"][voice])
	var start:Vector2=shot[0]+offset
	if voice!=2:
		draw_circle(start,2.6+1.3*charge,Color(tone,.49+.45*charge),true,-1.,true)
	if voice==2:
		var a=shot[1].angle()
		var radius=D.ripple_size(.0)
		var warn=Color("ff976c",.4+.44*charge)
		var circle=PackedVector2Array()
		for j in 65:
			var d=Vector2.from_angle(a+lerpf(D.RIPPLE_GAP,TAU-D.RIPPLE_GAP,j/64.))
			var v=mark+d*radius
			if v.x>=offset.x+2. and v.x<=offset.x+798.:
				circle.append(v)
			else:
				if circle.size()>1:draw_polyline(circle,warn,2.,true)
				circle.clear()
		if circle.size()>1:draw_polyline(circle,warn,2.,true)
		for sign_ in [-1.,1.]:
			var direction=Vector2.from_angle(a+D.RIPPLE_GAP*sign_)
			var lip=mark+direction*radius
			if lip.x<offset.x+6. or lip.x>offset.x+794.:continue
			var end=(lip+direction*(17.+39.*charge)).clamp(offset+Vector2(6.,98.),offset+Vector2(794.,885.))
			draw_line(lip,end,Color("baf7e7",.26+.44*charge),1.8,true)
			draw_circle(lip,3.45,Color("ffefd0",.94),true,-1.,true)
		draw_circle(mark,4.+13.*(1.-charge),Color(tone,.72),false,1.45,true)
		return
	var path=D.qin_trace(shot)
	for i in path.size():path[i]+=offset
	if path.size()<2:return
	draw_polyline(path,Color(INK,.23),3.1,true)
	draw_polyline(path,Color(tone,.32+.22*charge),1.55,true)
	var peak=path[roundi((path.size()-1)*(.03+.25*charge))]
	var axis=D.qin_axis(shot[1],shot[2])
	var front=PackedVector2Array()
	for j in 23:
		var f=j/11.-1.
		var tip=peak+f*axis-shot[1].normalized()*5.*f*f
		if tip.x>offset.x+4. and tip.x<offset.x+796.:front.append(tip)
	if front.size()>1:
		draw_polyline(front,Color("ff6653",.23+.22*charge),5.,true)
		draw_polyline(front,Color("ffe7aa",.6+.27*charge),1.8,true)
	draw_circle(mark,3.6,Color(tone,.64),true,-1.,true)

func _volley_marks(item):
	var x=Vector2(item.side*800,0)
	var charge=smoothstep(.0,D.WINDUP,D.WINDUP-(item.next_hit-item.age))
	var alpha=.3+.28*charge
	for shot in item.salvo:
		if item.style==R.QIN:
			_song_warning(item,shot,x,charge)
			continue
		if item.style==R.SEAL:
			_thunder_omen(shot[0]+x,charge)
			continue
		if item.style==R.SWORD:
			_sword_line(shot[0]+x,D.peak_guide(shot)+x,charge,.78 if shot[2]==2 else .62)
			continue
		var path=PackedVector2Array()
		for j in 13:
			var p=D.bolt_path(shot[0],shot[1],item.style,shot[2],j*.043)
			if p.x<0 or p.x>800 or p.y<92.:break
			path.append(p+x)
		if item.style==R.BRIDE:
			_silk_warning(path,item.pos+x,charge)
			continue
		if item.style==R.BEAST:
			if path.size()<2:continue
			var d=path[-1]-path[0]
			var tail=PackedVector2Array([path[0],path[0]+d*.24,path[0]+d*.69,path[-1]])
			var ice=Color("a2e5e9")
			draw_polyline_colors(tail,PackedColorArray([Color(ice,.0),Color(ice,alpha),
				Color("ffb16c",alpha),Color(ice,.0)]),2.2,true)
			var glint=path[0]+d*(.15+.59*charge)
			draw_circle(glint,2.5,Color("ffdfbc",.61))
			continue
		_telegraph(path,Color("ff876b",alpha),1.65)
		draw_arc(shot[0]+x,11.,0.,TAU,24,Color(P,alpha),1.6,true)

func _thunder_omen(at:Vector2,charge:float):
	# The red boundary stays fixed. The inner divination marks close
	# around the seal in time with the swing, including on a replay seek.
	var r=D.THUNDER_DANGER
	var gold=Color("ffe3a0")
	var hot=Color("ff6742").lerp(Color("ffb05e"),charge*.66)
	var glow=.56+.42*charge
	draw_circle(at,r,Color("8f122c",.16+.096*charge))
	draw_arc(at,r,.0,TAU,64,Color("460821",.71),5.,true)
	draw_arc(at,r,.0,TAU,64,Color(hot,glow),2.8,true)
	var inner=r*(.91-.45*charge)
	for i in 8:
		var a=i*TAU/8.+.27*(1.-charge)
		var dir=Vector2.from_angle(a)
		var tangent=dir.orthogonal()
		var code=[7,6,2,4,0,1,5,3][i]
		for j in 3:
			var p=at+dir*(inner-j*4.1)
			if code & (1<<j):
				draw_line(p-tangent*7.,p+tangent*7.,Color(gold,glow),1.9,true)
			else:
				for sign_ in [-1.,1.]:
					draw_line(p+tangent*sign_*2.,p+tangent*sign_*7.,Color(gold,glow),1.9,true)
		draw_arc(at,r-4.,a-.28,a+.28,10,Color(gold,glow*.74),1.8,true)
	var size=Vector2(25.,53.)*(.81+.19*charge)
	draw_texture_rect(CHARM_WORDS,Rect2(at-size*.5,size),false,Color(gold,glow*.9))

# A thread of light runs down the locked line and disappears into mist.
# No opaque pointer over the defender, even when five marks coincide.
func _sword_line(base:Vector2,tip:Vector2,charge:float,strength:=1.):
	var ink=Color("092433")
	var jade=Color("87ecdc")
	var alpha=(.30+.13*charge)*strength
	var ray=PackedVector2Array([base,base.lerp(tip,.14),base.lerp(tip,.78),tip])
	var tones=PackedColorArray([Color(jade,.13*alpha),Color(jade,alpha),Color(jade,.84*alpha),Color(jade,.0)])
	if base.distance_squared_to(tip)>9700.:
		draw_polyline_colors(ray,PackedColorArray([Color(ink,.0),Color(ink,.48*alpha),Color(ink,.32*alpha),Color(ink,.0)]),2.2,true)
	draw_polyline_colors(ray,tones,1.18,true)
	var at=base.lerp(tip,.11+.80*charge)
	var length_=minf(33.,base.distance_to(at))
	var dir=base.direction_to(tip)
	var glint=Color("d5fff3",alpha*.90)
	draw_polyline_colors(PackedVector2Array([at-dir*length_,at,at+dir*minf(6.,at.distance_to(tip))]),
		PackedColorArray([Color(glint,.0),glint,Color(glint,.0)]),1.51,true)
# The entire status display fits into the strip above the playable sky.
# Only individual glyphs have keylines. The scenery is the background.
const PORTRAIT_Y=32.
const HUD_R=23.
const HUD_INK=Color(.024,.067,.087,.92)

func _vital(pos:Vector2,alive:bool,glow:float):
	if app.handset:
		app.handset.icon(self,(1 if glow>.13 else 0) if alive else 2,pos)
		return
	var red=Color("ec5039").lerp(Color("ffda8f"),glow)
	if alive:
		sprig(pos,13.3,HUD_INK,-.29)
		sprig(pos,11.7,Color("ffdfae"),-.29)
		sprig(pos,9.9,red,-.29)
		draw_circle(pos,2.3,PAPER,true,-1,true)
	else:
		# Keep empty petals subdued even over bright sky.
		for i in 5:
			var u=Vector2.from_angle(i*TAU*.2-.29)
			draw_circle(pos+u*6.2,5.2,Color(INK,.76),true,-1,true)
		for i in 5:
			var a=i*TAU*.2-.29
			draw_arc(pos+Vector2.from_angle(a)*6.2,4.,a-1.9,a+1.9,10,Color(PAPER,.51),1.,true)

func _talisman(pos:Vector2,turn:float,active:bool,hot=false,alpha=1.):
	draw_set_transform(pos,turn)
	if app.handset:
		app.handset.icon(self,(5 if hot else 3) if active else 4,Vector2.ZERO,alpha)
		draw_set_transform(Vector2.ZERO)
		return
	var outline=Color(HUD_INK,alpha*.91)
	var rim=Color(BONE if hot else GOLD,alpha) if active else Color(DIM,alpha*.63)
	var paper=Color("ffdc84" if hot else "ffbf55",alpha) if active else Color(INK,alpha*.53)
	var border=PackedVector2Array([Vector2(-8,-14),Vector2(8,-14),Vector2(8,14),Vector2(0,11),Vector2(-8,14)])
	draw_colored_polygon(border,paper)
	border.append(border[0])
	draw_polyline(border,outline,3.9,true)
	draw_polyline(border,rim,1.18,true)
	if active:
		var cinnabar=Color("ae3324",alpha)
		draw_line(Vector2(-5,-9),Vector2(5,-9),cinnabar,2.,true)
		draw_polyline(PackedVector2Array([Vector2(0,-11),Vector2(0,-5),Vector2(-4,-2),Vector2(4,-2),Vector2(-2,3),Vector2(3,3),Vector2(0,8)]),cinnabar,1.85,true)
		draw_line(Vector2(-6,-12),Vector2(6,-12),Color(BONE,alpha*.9),1.,true)
	draw_set_transform(Vector2.ZERO)

func _bomb_bounds(side:int)->Rect2:
	return Rect2(218 if side==0 else 1274,3,108,59)

func _bomb_slot(p):
	var local_play=app.screen=="battle" and not app.spectator and app.sim.outcome<0 and (p.side==0 or (app.mode==1 and not app.direct))
	if app.online:local_play=local_play and p.side==app.online.seat
	var rc=_bomb_bounds(p.side)
	var hover=local_play and region("bomb"+str(p.side),rc)
	var d=1-2*p.side
	var center=rc.get_center()
	var hot=hover or p.blast_age<.34
	if app.sim.practice:
		_talisman(center-Vector2(16*d,0),.12*d,true,hot)
		txt("∞",center.x+15*d-18,center.y-1,36,29,GOLD,1,latin,3)
	else:
		for j in 3:
			var pos=center+Vector2((j-1)*24*d,1.5*absf(j-1))
			_talisman(pos,.14*(j-1)*d,p.bombs>j,hot)
	if hover:
		for edge in [-1,1]:diamond(center+Vector2(edge*47,0),4,GOLD)
		draw_line(center+Vector2(-32,22),center+Vector2(32,22),GOLD,1.6,true)

func _bomb_name(p):
	var t=p.blast_age
	var left=p.side*800.
	var alpha=smoothstep(.0,.14,t)*(1.-smoothstep(1.17,1.61,t))
	# The name is a piece of the illustrated scroll. Let the pilot fly over it.
	if alpha>.0:
		var d=1 if p.blast_origin.x>223. else -1
		if p.hero==R.SWORD:
			# Leave the rising sword clear, then yield to the arc.
			d=-1
			alpha*=1.-smoothstep(.667,.871,t)
		if p.hero==R.BRIDE:alpha*=1.-smoothstep(.454,.714,t)
		var x=left+400.-304.*d
		var y=250.
		var dist=absf(p.pos.x+left-x)
		alpha*=lerpf(.19,1.,smoothstep(51.,135.,dist))
		var sw=Rect2(x-267.,y+64.,528.,173.)
		swoosh(sw,Color("101a21",.88*alpha),PI*.5+.022,true,d<0)
		swoosh(sw.grow(-13),Color(PIGMENTS[p.hero],.73*alpha),PI*.5-.032,false,d<0)
		for j in 4:
			var u=smoothstep(.04+j*.067,.19+j*.067,t)
			var ink=alpha*u
			var drift=0. if app.reduced else (1.-u)*29.
			var at=Vector2(x+6.*sin(j*2.16)-drift*d,y+83.*j+drift*.62)
			var col=GOLD if j==3 else BONE
			txt(R.BOMBS[p.hero][j],at.x-62.,at.y,124,89,Color(col,ink),1,CALLIG)
		if t>.32:
			var seal_pos=Vector2(x+50*d,y+273.)
			draw_texture_rect(SEAL,Rect2(seal_pos-Vector2(19.,33.),Vector2(38.,66.)),false,Color(OXIDE,alpha))
			for j in 2:txt("大招"[j],seal_pos.x-18.,seal_pos.y-12.+24.*j,36,22,Color(BONE,alpha),1,CALLIG)

func _gauge(p,c:Color):
	var d=1-2*p.side
	_energy_bar(p,c,Vector2(800.-728.*d,48.),d,42.,5.)

# The lower tint records stored energy. A bright front travels over the
# same facets while charging, so even a free cast at zero qi reads clearly.
func _energy_bar(p,c:Color,start:Vector2,d:int,span:float,gutter:float):
	var lift=Vector2(3.5*d,-8.)
	var run=Vector2(span*d,0.)
	var value=p.meter()
	var capacity=p.limit()
	for j in 3:
		var a=start+Vector2((span+gutter)*j*d,0)
		var stored=clampf((p.energy-j*10.)*.1,.0,1.)
		var col=[c,Color("ffcf74"),Color("ff664b")][j]
		var ready=p.charging and j<p.tier
		var active=p.charging and j<capacity
		var pts=PackedVector2Array([a,a+lift,a+lift+run,a+run,a])
		draw_colored_polygon(pts,Color(INK,.86))
		draw_polyline(pts,HUD_INK,3.7,true)
		if stored>.001:
			var e=run*stored
			draw_colored_polygon(PackedVector2Array([a,a+lift,a+lift+e,a+e]),Color(col,.34 if p.charging else 1.))
			draw_line(a+lift*.84,a+e+lift*.84,Color(P,.34 if p.charging else .67),1.1,true)
		if active:
			var fill=1. if ready else clampf(value-j,.0,1.)
			var end=run*fill
			if fill>.001:
				draw_colored_polygon(PackedVector2Array([a,a+lift,a+lift+end,a+end]),col.lerp(P,.32 if ready else .07))
				draw_line(a+lift*.56,a+lift*.56+end,Color(P,.86),2.,true)
			if not ready and value>=j:
				draw_line(a+end-lift*.17,a+end+lift*1.17,HUD_INK,5.,true)
				draw_line(a+end-lift*.17,a+end+lift*1.17,P,2.6,true)
		draw_polyline(pts,Color(PAPER,1. if ready else (.76 if active else (.94 if stored>=1. and not p.charging else .49))),1.55 if ready else 1.,true)
		var pt=a+run*.5+lift*.5
		if ready:
			diamond(pt,7.4,HUD_INK)
			diamond(pt,5.65,col)
			diamond(pt,3.72,P)
		elif not p.charging and j>0 and stored>=1.:
			diamond(pt,5.,HUD_INK)
			diamond(pt,3.,PAPER)

func _spell_study(p):
	# Keep the close-up and the flight lanes open above the subtitle.
	grad(Rect2(802,682,798,218),Color(INK,0.),Color(INK,.87),true)
	txt(R.BOMBS[p.hero],920,720,560,38,GOLD,1,CALLIG,4)
	swoosh(Rect2(899,756,605,79),Color(DEEP,.87),-.009,true,true)
	var spoken=p.hero==R.SWORD and app.audio.heard>=0 and p.blast_age<2.21
	var words="「 "+app.audio.WORDS[app.audio.heard]+" 」" if spoken else R.BOMBS_DESC[p.hero]
	txt(words,880,793,640,34 if spoken else 29,GOLD if spoken else PAPER,1,CALLIG)
	for d in [-1,1]:
		sprig(Vector2(1200+d*257,792),10.,BRASS,-.23*d)

# The linking rings, burst and crossed blades also appear in the guide.
func _chain_mark(pos:Vector2,tint:Color):
	if app.handset:
		app.handset.icon(self,6,pos)
		return
	for weight in [5.4,2.2]:
		var color_=tint if weight<3. else HUD_INK
		for j in [-1.,1.]:
			draw_arc(pos+Vector2(5.1,-3.4)*j,6.8,0,TAU,22,color_,weight,true)
		draw_line(pos-Vector2(4.,-2.6),pos+Vector2(4.,-2.6),color_,weight,true)

func _burst_mark(pos:Vector2,tint:Color):
	if app.handset:
		app.handset.icon(self,8 if tint==GOLD else 7,pos)
		return
	var pts=PackedVector2Array()
	for i in 16:
		var radius=5.8 if i%2 else (13. if i%4==0 else 9.8)
		pts.append(pos+Vector2.from_angle(TAU*i/16.)*radius)
	draw_colored_polygon(pts,tint)
	pts.append(pts[0])
	draw_polyline(pts,HUD_INK,1.55,true)
	diamond(pos,4.1,HUD_INK)
	diamond(pos,2.2,BONE)

func _blade_mark(pos:Vector2,tint:Color):
	if app.handset:
		app.handset.icon(self,9,pos)
		return
	var border=Color(HUD_INK,tint.a*.92)
	var hilt=Color(GOLD,tint.a)
	for d in [-1.,1.]:
		var u=Vector2(.66*d,-.75)
		var h=pos-u*6.
		var n=u.orthogonal()*4.8
		draw_line(pos-u*12.,pos+u*13.,border,5.,true)
		draw_line(h-n,h+n,border,4.,true)
		draw_line(pos-u*12.,h,hilt,2.,true)
		blade(h,pos+u*14.,2.22,tint)
		draw_line(h-n,h+n,hilt,2.,true)

const CASCADE_DISPLAY_TICKS=90
const CASCADE_FLASH_TICKS=18

func _stats(p,y:float):
	var d=1-2*p.side
	var left=p.side==0
	var align=0 if left else 2
	var score_x=800-778*d
	var chain=p.chain>1
	var cascading=p.cascade>=2 and app.sim.tick-p.cascade_tick<CASCADE_DISPLAY_TICKS
	var has_bonus=chain and p.streak_depth>1
	# Scores read outwards-to-inwards on both sides. No padded zeroes.
	if p.score>0 or not app.sim.practice:
		txt(str(p.score),score_x-134*p.side,y-9 if has_bonus else y,134,27,PAPER,align,latin,4)
	if not chain and not cascading:return
	if has_bonus:
		txt("+"+str(p.streak_bonus),score_x-126*p.side,y+14,126,19,GOLD,align,latin,3)
	var at=Vector2(800.-638*d,y)
	var scale_=clampf(p.streak/D.STREAK_TIME,.0,1.)
	_chain_mark(at,GOLD)
	txt(str(p.chain),at.x+20*d-53*p.side,at.y-1,53,26,GOLD,align,latin,4)
	var base=at+Vector2(-10*d,19)
	draw_line(base,base+Vector2(57*d,0),HUD_INK,4.,true)
	draw_line(base,base+Vector2(57*d*scale_,0),GOLD,2.2,true)
	if cascading:
		at.x+=90.*d
		var tint=GOLD if p.cascade>=D.CASCADE_START or p.fever>0 else TEAL
		var flash_age=app.sim.tick-p.cascade_fire_tick
		if flash_age>=0 and flash_age<CASCADE_FLASH_TICKS:
			var u=float(flash_age)/CASCADE_FLASH_TICKS
			draw_arc(at,12.+u*13.,0,TAU,28,Color(GOLD,1.-u),2.4,true)
		_burst_mark(at,tint)
		txt(str(p.cascade),at.x+17*d-44*p.side,at.y,44,24,tint,align,latin,3)
		at.x+=74.*d
		_blade_mark(at,BONE)
		txt(str(D.blast_damage(p.streak_depth)),at.x+18*d-35*p.side,at.y,35,24,BONE,align,latin,3)

# Keep the open sky clear. Broken arcs are earned marks. The complete
# ring becomes a clock on the OWNER'S portrait, even in a mirror match.
func _aspect_ring(p,pos:Vector2,r:float):
	var active=app.sim.manifestation(p.side)
	var color=R.COLORS[p.hero].lerp(BONE,.22)
	if active:
		var remain=clampf(1.-active.age/active.life,.0,1.)
		_status_ring(pos,r,remain,color)
		var hand=pos+Vector2.from_angle(TAU*remain-PI*.5)*r
		diamond(hand,3.,HUD_INK)
		diamond(hand,2.4,BONE)
		return
	var goal:int=R.ASPECT_GOALS[p.aspect_role()]
	for k in goal:
		var start=TAU*k/goal-PI*.5
		var finish=start+TAU/goal
		var fill=color if k<p.aspect_points else Color(BONE,.38)
		draw_arc(pos,r,start+.05,finish-.05,28,HUD_INK,4.5,true)
		draw_arc(pos,r,start+.063,finish-.063,28,fill,3. if k<p.aspect_points else 1.45,true)

func _danger(at:Vector2):
	for w in [6.,3.]:
		var shade=HUD_INK if w>3. else Color("ff8664")
		draw_line(at-Vector2(0,9),at+Vector2(0,2),shade,w,true)
		draw_circle(at+Vector2(0,8),w*.69,shade,true,-1,true)

func _status_ring(pos:Vector2,radius:float,amount:float,col:Color):
	draw_arc(pos,radius,.0,TAU,52,HUD_INK,4.,true)
	draw_arc(pos,radius,-PI*.5,-PI*.5+TAU*clampf(amount,0.,1.),52,col,2.6,true)

func _header():
	var game=app.sim
	for p in game.pilots:
		if app.world.closeup and p.side==1:continue
		var d=1-2*p.side
		var pos=Vector2(800.-765.*d,PORTRAIT_Y)
		if app.handset:app.handset.portrait(self,p.hero,pos,HUD_R,2)
		else:round_portrait(p.hero,pos,HUD_R,PAPER)
		if p.guarded():
			_status_ring(pos,23.5,1.-p.blast_age/D.BOMB_TIME,GOLD if p.blast_age<2.45 else CRIMSON)
		if p.fever>0:
			_status_ring(pos,26. if p.guarded() else 24.,p.fever/10.,TEAL)
		_aspect_ring(p,pos,28.)
		var glow=(.38+.29*sin(6.*time)) if p.hp==1 and not app.reduced else .0
		for k in 5:_vital(pos+Vector2((49+28*k)*d,-11),p.hp>k,glow)
		_gauge(p,R.COLORS[p.hero])
		_bomb_slot(p)
	if game.practice:return
	var remain=maxi(0,ceili(D.LIMIT-game.time))
	txt("%d:%02d"%[remain/60,remain%60],735,27,130,34,Color("ff8067") if remain<=15 else BONE,1,latin,5)
	if app.mode==2:
		for k in 5:
			var pt=Vector2(768.+k*16.,51.)
			diamond(pt,5.,HUD_INK)
			diamond(pt,3.6,GOLD if k<=app.round_no else Color(PAPER,.45))

const PAUSE_POS=Vector2(800,858)
func _pause_icon(alpha:float):
	var pos=PAUSE_POS
	var active=region("pause",Rect2(pos-Vector2(31,30),Vector2(62,60)))
	if active:alpha=1.
	draw_circle(pos,27,Color(CINNABAR if active else DEEP,alpha),true,-1,true)
	arc_ink(pos,26.,Color(GOLD,alpha),1.08)
	for d in [-1,1]:
		draw_line(pos+Vector2(d*5,-9),pos+Vector2(d*5,9),Color(PAPER,alpha),4.,true)

func _silk(item,at:Vector2,tick:int):
	var tip=item.thread_tip+Vector2(800*item.side,0.)
	var end=tip.move_toward(at,12.)
	var start=at.move_toward(end,46.)
	draw_line(start,end,Color("4d001d",.85),4.2,true)
	draw_line(start,end,Color("ff5367",.93),2.35,true)
	# A cold glint runs toward the bride while the strand can still parry.
	for j in 3:
		var u=fposmod(tick*.017+j/3.,1.)
		var knot=start.lerp(end,u)
		draw_line(start.lerp(end,maxf(0.,u-.084)),knot,Color("ffdddb",.9),1.5,true)
		diamond(knot,3.,Color("aefff6",.95))

func _forge_mark(tool,at:Vector2,p):
	var corner=Vector2(800.*p.side,0.)
	if tool.variant==D.HAMMER:
		var lead=p.pos+Vector2.UP*23.+corner
		var far=tool.target+corner if tool.step==0 else at
		var ink=Color("ffce7a",.48 if tool.step else .235)
		if far.distance_to(lead)>109.:
			draw_dashed_line(far.move_toward(lead,48.),lead.move_toward(far,53.),ink,1.9,9.,true)
	elif tool.variant==D.KILN:
		var within=absf(p.pos.x-tool.pos.x)<=D.KILN_MOUTH and p.pos.y-25.>=tool.pos.y
		var alive=smoothstep(.0,.211,tool.life-tool.age)
		var c=Color("ffcd77" if within else "94e4ff",alive*(.88 if within else .5))
		for d in [-1.,1.]:
			var x=clampf(tool.pos.x+d*D.KILN_MOUTH,9.,791.)
			var lip=Vector2(corner.x+x,at.y)
			draw_line(lip+Vector2.DOWN*9.,lip+Vector2.DOWN*24.,c,2.,true)
			diamond(lip,4.+tool.flash*15.,c)
			if not within:
				draw_line(lip+Vector2.DOWN*24.,lip+Vector2(-d*6.,17.),c,2.,true)

func _cast_marks(p,tick:int):
	var side=Vector2(p.side*D.WIDTH,0.)
	var origin=p.pos+side
	var tint=R.COLORS[p.hero]
	if p.hero==R.BEAST:
		if p.call_ready:
			for d in [-1,1]:
				var a=origin+Vector2(22.*d,-73.)
				draw_line(a,a+Vector2(9.*d,11.),Color(tint,.9),2.6,true)
				diamond(a,4.,Color(P,.9))
		var age=tick-p.call_at
		if age>=0 and age<26:
			var k=age/26.
			var aim=p.call_point+side
			for j in 4:
				var turn=j*PI*.5+k
				draw_arc(aim,27.+(1.-k)*31.,turn,turn+.89,12,Color(tint,1.-k*k),3.,true)
		return
	if p.hero==R.BRIDE or (not p.charging and p.cast_level==0):return
	var opacity=.78 if p.cast_level>0 or p.tier>0 else .58*smoothstep(.12,.42,p.charge)
	if opacity<=0.:return
	var anchors=D.cast_points(p)
	match p.hero:
		R.SWORD:
			for pt in anchors:
				var start=pt+side+Vector2.UP*66.
				var end=Vector2(start.x,maxf(84.,start.y-59.))
				if start.y-end.y<12.:continue
				_sword_line(start,end,.51,opacity)
		R.SEAL:
			var drawing=not D.drawn_seals(p).is_empty()
			for i in anchors.size():
				var mark=anchors[i]+side
				if i>0 and drawing:
					draw_line(anchors[i-1]+side,mark,Color("eb4c24",opacity*.85),2.,true)
				var radius=14.-i*.9
				diamond(mark,radius+1.,Color("672218",opacity))
				diamond(mark,radius,Color("ffce78",opacity),2.)
				draw_line(mark+Vector2.UP*6.,mark+Vector2.DOWN*6.,Color(P,opacity),2.,true)
				draw_line(mark+Vector2(-4.,-1.),mark+Vector2(4.,-1.),Color(P,opacity),1.5,true)
		R.FORGE:
			var rank=D.forge_rank(p)
			var point=anchors[0]
			var at=side+point
			var ink=Color("ffcd79",opacity)
			var blue=Color("84e3ff",opacity*.78)
			match rank:
				D.HAMMER:
					if origin.y-at.y>99.:
						draw_dashed_line(origin+Vector2.UP*70.,at+Vector2.DOWN*15.,blue,1.6,11.,true)
					for d in [-1.,1.]:
						var x=clampf(point.x+d*D.HAMMER_REACH,6.,794.)
						draw_line(Vector2(x+side.x,at.y),Vector2(x+side.x,at.y+14.),blue,2.,true)
					diamond(at,7.,ink,2.)
				D.ANVIL:
					for i in range(-4,5):
						var arm=Vector2.UP.rotated(D.flower_angle(i))
						var reach=minf(113. if i%2==0 else 69.,maxf(0.,(point.y-75.)/-arm.y))
						if i!=0:reach=minf(reach,((point.x if i<0 else D.WIDTH-point.x)-7.)/absf(arm.x))
						if reach>20.:draw_line(at+arm*15.,at+arm*reach,ink,1.8,true)
					diamond(at,9.,ink)
					diamond(at,5.,INK)
				D.KILN:
					var target=side+anchors[1]
					if at.y-target.y>42.:
						for i in 3:
							var angle=TAU*i/3.
							draw_arc(target,22.,angle,angle+.90,9,ink,2.,true)
						diamond(target,4.,ink)
					for d in [-1.,1.]:
						var x=side.x+clampf(point.x+d*D.KILN_MOUTH,9.,791.)
						var lip=Vector2(x,at.y)
						draw_line(lip,lip+Vector2.DOWN*49.,blue,2.,true)
						draw_line(lip,lip+Vector2(-d*13.,0.),blue,2.,true)
						diamond(lip,5.,ink)
					draw_arc(at,27.,.0,PI,18,ink,2.8,true)
					diamond(at+Vector2.UP*5.,10.,blue)
		R.QIN:
			var u=float(p.beat_phase(tick))/p.beat_interval()
			var flash=p.on_beat(tick) or (p.cast_level>0 and p.resounding)
			var y=origin.y+50.
			for d in [-1.,1.]:
				var space=(D.WIDTH-p.pos.x if d>0. else p.pos.x)-9.
				var edge=origin.x+d*minf(space,89.)
				var knot=Vector2(origin.x+d*minf(space,15.+74.*(1.-u)),y)
				draw_line(Vector2(origin.x,y),Vector2(edge,y),Color(INK,.58),5.,true)
				draw_line(Vector2(origin.x,y),Vector2(edge,y),P if flash else Color(tint,opacity),3. if flash else 1.8,true)
				diamond(knot,7. if flash else 4.5,P if flash else tint)
			diamond(Vector2(origin.x,y),10. if flash else 6.,tint,2.)

func _pilot(p):
	var at=p.pos+Vector2(800*p.side,0)
	if p.guarded():
		var fraction=clampf(1.-p.blast_age/D.BOMB_TIME,.0,1.)
		draw_arc(at,61.,-.5*PI,-.5*PI+TAU*fraction,62,Color(INK,.69),5.,true)
		draw_arc(at,61.,-.5*PI,-.5*PI+TAU*fraction,62,GOLD,2.2,true)
		diamond(at+Vector2.from_angle(-.5*PI+TAU*fraction)*61.,4.,GOLD)
	elif p.immune>0:
		draw_arc(at,54,-PI*.5,-PI*.5+TAU*minf(p.immune/2.5,1),36,Color(PAPER,.79),2,true)
	if p.stun>0:
		_pill(_near(p,at,89),"连按脱困",PAPER,127)

func _near(p,at,margin):
	return Vector2(clampf(at.x,p.side*800.+margin,p.side*800.+800.-margin),at.y+(-90 if at.y>781 else 79))

func _pill(at,label,color_,width=148,opacity=1.):
	var r=Rect2(at.x-width*.5-19,at.y-27,width+38,54)
	swoosh(r,Color(INK,.93*opacity),-.022,true)
	blade(at+Vector2(-width*.40,17),at+Vector2(width*.38,15),1.1,Color(color_,opacity*.7))
	txt(label,at.x-width*.5,at.y,width,21,Color(color_,opacity),1,CALLIG)

# Brush and seal are confined to the opposite bank from the caster.
# Ink thins when a player, enemy shot, or visible pilot enters that bank.
func _invocation(e,t:float,fade_:float):
	var who=e.info.hero
	var left_bank=e.bank.x<400.
	var d=1 if left_bank else -1
	var k=smoothstep(.0,.145,t)
	var dim=1.
	var anchor_=Vector2(e.lane*800.,.0)+e.bank
	for q in app.sim.pieces:
		if q.side!=e.lane or q.kind not in [D.BOLT,D.ORB,D.EXTRA,D.RETURN,D.FIEND,D.FOE,D.BOSS]:continue
		var distance_=q.pos.distance_to(e.bank)
		dim=minf(dim,lerpf(.17,1.,smoothstep(91.,177.,distance_)))
	var dist=app.sim.pilots[e.lane].pos.distance_to(anchor_-Vector2(e.lane*800,0))
	var alpha=fade_*smoothstep(.0,.059,t)*minf(dim,smoothstep(88.,178.,dist))
	if alpha<.008:return
	var j=.0 if app.reduced else 1.-k
	var shift_=Vector2(d*(37.*j+5.*t),21.*j-7.*t)
	var portrait=anchor_+shift_+Vector2(-27*d,18.)
	var mark=anchor_+shift_+Vector2(62*d,-71.)
	var c=R.COLORS[who].lerp(BONE,.21)
	var pigment=[Color("122f31"),Color("340d20"),Color("281b32"),Color("17372c"),Color("102234"),Color("261e39")][who]
	# Keep the full sweep, feather and portrait inside the caster’s lane.
	var bank=e.lane*800.
	portrait.x=clampf(portrait.x,bank+126.,bank+674.)
	var run=Rect2(Vector2(clampf(portrait.x-143.,bank+27.,bank+485.),portrait.y-90.),Vector2(288,209))
	swoosh(run,Color(pigment,.93*alpha),-.11*d,true,not left_bank)
	swoosh(run.grow(-21),Color(INK,.86*alpha),-.29*d,false,not left_bank)
	arc_ink(portrait,94.,Color(c,.61*alpha),-.67*d-.251*t)
	var rect=Rect2(portrait-Vector2(88,126),Vector2(176,205))
	var dyes=PackedColorArray([Color(1.,1.,1.,alpha),Color(1.,1.,1.,alpha),Color(1.,1.,1.,.0),Color(1.,1.,1.,.0)])
	for row in 2:
		var u=[.0,.726,1.]
		var pt=rect.position+Vector2(.0,u[row]*rect.size.y)
		var east=Vector2(rect.size.x,.0)
		var down=Vector2(.0,(u[row+1]-u[row])*rect.size.y)
		var points=PackedVector2Array([pt,pt+east,pt+east+down,pt+down])
		var tex=PackedVector2Array([Vector2(0,u[row]),Vector2(1,u[row]),Vector2(1,u[row+1]),Vector2(0,u[row+1])])
		draw_polygon(points,dyes if row==1 else PackedColorArray([dyes[0]]),tex,PORTRAITS[who])
	var title=R.BOSSES[who]
	var len_=title.length()
	var height_=54.*len_
	mark.y+=.5*(162.-height_)
	var wash=Rect2(mark-Vector2(93.,43.),Vector2(height_+98.,101.))
	wash.position=mark+Vector2(.0,.5*height_-18.)-wash.size*.5
	swoosh(wash,Color(INK,.91*alpha),PI*.5-.05*d,true)
	for n in len_:
		var pen=mark+Vector2(-d*4.*n,54.*n)
		var opacity=smoothstep(.028*n,.104+.036*n,t)
		txt(title[n],pen.x-44.,pen.y,88,59,Color(BONE if n==0 else c,opacity*alpha),1,CALLIG,2)
	var stamp_=mark+Vector2(18.*d,height_-1.)
	draw_texture_rect(SEAL,Rect2(stamp_-Vector2(16.,21.),Vector2(32.,46.)),false,Color("b6231b",alpha))
	var seal_text=R.ASPECT_MARKS[app.sim.pilots[e.lane].aspect_role()] if e.info.passive else "法相"
	for n in 2:txt(seal_text[n],stamp_.x-18,stamp_.y+19.*n-9.,36,17,Color(BONE,alpha),1,CALLIG)

func _event(e):
	var t=(app.world.local_clock-e.at)/e.life
	var f=1.-smoothstep(.56,1.,t)
	var x=800*e.lane
	var at=e.pos+Vector2(x,0)
	var p=app.sim.pilots[e.lane]
	match e.kind:
		&"hurt":
			if not app.reduced:
				grad(Rect2(x,779,800,121),Color(CRIMSON,0),Color(CRIMSON,f*.43),true)
			if e.info.amount<10:
				txt("−"+str(e.info.amount),at.x-52,at.y-91-47*t,104,39,Color(P,f),1,latin,roundi(4*f))
		&"warning":
			var q=Vector2(at.x,96)
			var z=6.+5.*(1.-t)
			var tip=Vector2.DOWN*z
			if e.info.has("dir"):
				q=at
				tip=Vector2.RIGHT*e.info.dir*z
			var wing=tip.orthogonal()
			draw_colored_polygon(PackedVector2Array([q-tip-wing,q-tip+wing,q+tip]),Color(BRASS,f))
		&"reflect":
			if e.info.pursuit:
				var hero=e.info.get("hero",p.hero)
				var ink=R.COLORS[hero].lightened(.31)
				var mid=clampf(at.x,x+64.,x+736.)
				var y=maxf(89.,at.y-48-t*47)
				txt(R.EX[hero],mid-62.,y,124.,26,Color(ink,f),1,brush_font,roundi(3.*f))
		&"pickup":
			_talisman(at-Vector2(0,48+t*57),.15,true,true,f)
		&"summon":
			if not p.guarded():_invocation(e,t,f)

func _ready_panel():
	var a=app.intro
	var f=smoothstep(.0,.21,a)*(1.-smoothstep(1.62,2.08,a))
	draw_rect(Rect2(0,0,1600,900),Color(INK,f*.28))
	for i in 2:
		var who=app.sim.pilots[i].hero
		var c=R.COLORS[who].lerp(PAPER,.37)
		var dx=(1-i*2)*(smoothstep(0,.43,a)-1)*175
		var x=800*i+dx
		var r=Rect2(x-173 if i==0 else x-130,307,1103,265)
		swoosh(r,Color(DEEP,.9*f),-.035,false,i==1)
		swoosh(r.grow(-21.),Color(SOOT,.53*f),-.009,true,i==1)
		txt(R.NAMES[who],x,418,800,76,Color(P,f),1,CALLIG)
		var text_=R.BOMBS[who]
		if not app.spectator and not app.touch_ui and (i==0 or app.mode==1):
			text_=LOCAL_HINTS[i] if app.auto_fire else ["WASD 移动   C 射击   空格 蓄力   X 大招","IJKL 移动   Y 射击   U 蓄力   O 大招"][i]
		if app.online:
			text_="我方    WASD 移动    空格蓄力    X 大招" if i==app.online.seat else "对手"
		if i==1 and app.direct:text_="手机触控    左手移动    右手蓄力与大招"
		txt(text_,x,496,800,27,Color(c,f),1,CALLIG)
	var mid=Vector2(800,444)
	draw_circle(mid,77.,Color(OXIDE,f),true,-1,true)
	arc_ink(mid,86,Color(GOLD,f),-.43)
	txt("战",722,444,156,82,Color(BONE,f),1,CALLIG)
	txt(R.STAGES[app.live_stage],650,278,300,33,Color(BONE,f),1,CALLIG,3)
	txt("轻触出阵" if app.handset else "回车或点击跳过",650,848,300,24 if app.handset else 18,P,1,null,3)
	region("skip",Rect2(0,0,1600,900))

func _album():
	var lobby=app.world
	var hero=lobby.hero
	var win=lobby.victorious
	var mid=1174.
	var accent=OXIDE if win else Color("354954")
	var heading="胜" if win else "惨败"
	region("turn" if win else "repeat_pose",Rect2(0,0,754,900))
	if win or lobby.ending.landed:last_line(hero,win,Vector2(41,823),40)
	rule(mid-336,72,198,HAIRLINE)
	rule(mid+138,72,198,HAIRLINE)
	txt("胜 负 十 二 幕",mid-166,72,332,29,COPPER,1,CALLIG)
	arc_ink(Vector2(mid,196),81.,Color(accent,.196),-.7)
	txt(heading,mid-220,191,440,113,accent,1,CALLIG)
	stamp(Rect2(mid+heading.length()*56+19,182,42,84),"留影",accent,.044)
	for id in R.NAMES.size():
		var x=mid+(id%3-1)*222
		var y=365+171*floori(id/3.)
		var point=Vector2(x,y)
		var on=id==hero
		var hot=region("portrait"+str(id),Rect2(x-100,y-67,200,153))
		round_portrait(id,point,51 if on else 46,GOLD)
		arc_ink(point,59. if on else 52.,accent if on or hot else HAIRLINE,.32+id)
		if on:
			arc_ink(point,62.,Color(accent,.49),-.944)
			swoosh(Rect2(x-116,y+59,232,54),Color(accent,.93),-.021,true)
		txt(R.NAMES[id],x-93,y+86,186,31,PAPER if on else OXIDE if hot else SOOT,1,CALLIG)
		var digit=point+Vector2(-45,-37)
		draw_circle(digit,15,accent if on else STONE,true,-1,true)
		txt(str(id+1),digit.x-15,digit.y,30,19,BONE,1,latin)
	rule(mid-336,666,672,HAIRLINE)
	for j in 2:
		var x=mid-135+270*j
		var active=win==(j==0)
		var pick=region("wins" if j==0 else "loses",Rect2(x-107,680,214,78))
		if active:swoosh(Rect2(x-101,681,202,76),accent,-.041)
		txt("胜" if j==0 else "惨败",x-99,719,198,39,BONE if active else CINNABAR if pick else SOOT,1,CALLIG)
	_ghost_button("menu",Rect2(mid-342,786,174,78),"返回选角",27)
	_ghost_button("roll",Rect2(mid-156,786,202,78),"停止轮播" if app.album_auto else "轮播十二幕",27)
	_launch("repeat_pose",Rect2(mid+91,779,254,87),"重看")
	if app.album_auto:
		rule(mid-325,874,650*clampf(lobby.clock/app.ALBUM_HOLD,.0,1.),accent)

func _finish():
	var game=app.sim
	var first=game.outcome==0
	var even=game.outcome==2
	var champ=app.mode==2 and first and app.round_no==4
	var side=app.result_side
	var won=game.outcome==side
	var timed=game.ended_by==&"time"
	var heading="平分秋色" if even else ("五关尽破" if champ and won else "胜" if won else "惜败" if timed else "惨败")
	var accent=OXIDE if won or even else Color("354954")
	var mid=1176.
	var seats=["一号","二号"] if app.mode==1 or app.spectator else ["我方","对手"]
	if app.online:seats=["我方","对手"] if app.online.seat==0 else ["对手","我方"]
	if app.direct:seats=["电脑","手机"]
	if even:
		draw_texture_rect(PLUM,Rect2(0,0,1600,900),false)
		var pos=Vector2(408,424)
		arc_ink(pos,258,Color(OXIDE,.5),-.53)
		for p in game.pilots:
			var at=pos+Vector2(149,68)*(2*p.side-1)
			round_portrait(p.hero,at,107,GOLD)
			arc_ink(at,117.,SOOT,.7)
		txt("和",342,422,132,89,OXIDE,1,CALLIG)
		_petals()
	else:
		region("turn" if won or timed else "repeat_pose",Rect2(0,0,754,900))
		if won or timed or app.world.ending.landed:last_line(game.pilots[side].hero,won,Vector2(41,823),40,timed)
	var rank="第"+N[app.round_no]+"关" if app.mode==2 else R.MODES[app.mode]
	if app.online:rank="在线斗法"
	if app.direct:rank="手机对战"
	if app.spectator:rank="观战"
	var stage_name=R.STAGES[app.live_stage]+"    ·    "+rank
	if app.mode!=1:stage_name+="    ·    "+R.DIFFICULTIES[app.level]
	var subtitle=("%02d:%02d" % [int(game.time)/60,int(game.time)%60])+"    ·    "+("限时判定" if game.ended_by==&"time" else ("同归于尽" if even else "决胜一击"))
	if not even and game.ended_by==&"ko":
		var attacker=game.pilots[game.outcome].hero
		var final_hit=game.pilots[1-game.outcome].ko_by
		var cause={D.FOE:"撞击",D.BOSS:R.BOSSES[attacker],D.BOLT:R.BOSSES[attacker],D.EXTRA:R.EX[attacker],D.FIEND:"死神",D.ORB:"火球",D.RETURN:"反击火球"}
		subtitle+="  "+cause.get(final_hit,"")
	txt(stage_name,mid-355,40,710,21,STONE,1)
	var glow=1.-smoothstep(.0,.48,app.result_age) if not app.reduced else .0
	var radius=61.+9.*glow
	arc_ink(Vector2(mid-4,128),radius,Color(accent,.20),-.6)
	txt(heading,mid-288,125,570,103 if heading.length()<3 else 78,accent,1,CALLIG)
	if not even:
		stamp(Rect2(mid+heading.length()*51+13,114,36,68),seats[side],accent,.07)
	txt(subtitle,mid-359,215,718,20,STONE,1)
	rule(mid-342,246,684,HAIRLINE)
	sprig(Vector2(mid,246),10,OXIDE,.05)
	for p in game.pilots:
		var i=p.side
		var x=mid-205+410*i
		var selected=not even and side==i
		var tint=OXIDE if game.outcome==i else SOOT
		var hot=not even and region("result"+str(i),Rect2(x-152,252,304,149))
		var at=Vector2(x-70,316)
		if selected or hot:
			swoosh(Rect2(x-163.,267,335,102),Color(tint,.119 if selected else .064),-.034,true)
		round_portrait(p.hero,at,40,GOLD)
		arc_ink(at,46. if selected or hot else 43.,tint if selected or hot else HAIRLINE,.71)
		if selected:arc_ink(at,49.,Color(tint,.62),-1.04)
		txt(seats[i]+("   ·   胜" if game.outcome==i else ""),x-10,295,167,18,tint)
		txt(R.NAMES[p.hero],x-13,333,176,34,tint,0,CALLIG)
		var stats=[p.score,p.bonus_score,p.hp,p.kills,p.best,p.best_cascade,p.returns,p.casts]
		for k in stats.size():
			var y=384 if k==0 else 393+34*k
			if i==0:
				if k%2==1:swoosh(Rect2(mid-370,y-22,740,44),Color(COPPER,.089),.0,true)
				txt(["总分","连爆加分","剩余生命","击破","最高连击","最高连爆","反弹 / 转化","施法"][k],mid-91,y,182,23 if k==0 else 20,STONE,1)
			var value=str(int(stats[k]))
			if k==1:value="+"+value
			if k==5:value=value+" 重" if stats[k]>1 else "—"
			if k==6:value=str(p.returns)+" / "+str(p.conversions)
			txt(value,x-109,y,218,36 if k==0 else 23,tint if k==0 else SOOT,1,typeface if k==5 else latin)
	rule(mid-342,665,684,HAIRLINE)
	if app.mode==2:
		var total=app.run_score+(game.pilots[0].score if first else 0)
		var merit="    ·    获得"+R.DIFFICULTIES[app.level]+"印" if champ and app.earned else ""
		txt("试炼总分    "+str(total)+("    ·    已保存下一关" if first and not champ else merit),mid-359,708,718,21,OXIDE,1)
	else:
		var info="新的最佳战绩" if app.new_record else ("轻点头像，查看另一方的结局" if not even else "换位再战")
		if app.direct:info="一号 · 电脑      二号 · 手机" if app.direct.available() else "手机已离开，重新连接后可再战"
		txt(info,mid-359,708,718,21,OXIDE,1)
	var can_watch=app.tape and app.tape.length()>0
	_ghost_button("menu",Rect2(mid-363,764,143 if can_watch else 231,79),"重选角色",26)
	if can_watch:_ghost_button("review",Rect2(mid-206,764,189,79),"战局回看   R",25)
	var label="再看一局" if app.spectator else "再来一局"
	if app.online:label="返回匹配"
	if app.direct and not app.direct.available():
		txt("等待重连",mid+33,803,326,33,STONE,1,CALLIG)
		return
	if app.mode==2:label=("再次挑战" if champ else "进入下一关") if first else "重试本关"
	_launch("again",Rect2(mid+(33 if can_watch else -82),755,326 if can_watch else 425,98),label)

func _ghost_button(id:String,r:Rect2,caption:String,size_:int):
	var hot=region(id,r)
	if hot:swoosh(r,Color(OXIDE,.14),-.046)
	txt(caption,r.position.x,r.get_center().y,r.size.x,size_,OXIDE if hot else SOOT,1,CALLIG)
	if hot:blade(r.position+Vector2(17,r.size.y-15),r.end-Vector2(19,17),1.7,OXIDE)

func _slip(r:Rect2):
	var p=r.position
	var edge=r.end
	var shadow=r
	shadow.position+=Vector2(3,7)
	draw_rect(shadow.grow(9),Color(SOOT,.24))
	draw_rect(shadow.grow(3),Color(INK,.34))
	draw_rect(r.grow(2),Color("e5c895"))
	draw_texture_rect_region(PLUM,r,Rect2(959,34,712,907))
	draw_rect(r,Color(BONE,.32))
	draw_rect(r.grow(-9),Color(COPPER,.68),false,1.,true)
	# Ink plum branch crossing the upper inner border.
	var branch=p+Vector2(0,49)
	for path in [[Vector2(37,-6),Vector2(69,8),Vector2(103,-1),Vector2(147,5),Vector2(173,-2)],[Vector2(37,-6),Vector2(56,-19),Vector2(49,-37)],[Vector2(37,-6),Vector2(69,8),Vector2(89,25),Vector2(117,38)]]:
		var last=branch
		for j in path.size():
			var at=path[j]+branch
			blade(last,at,4.8-.84*j,Color(SOOT,.9))
			last=at
	for a in [Vector2(97,1),Vector2(145,6),Vector2(61,-19),Vector2(92,31),Vector2(162,-3)]:
		sprig(branch+a,7+fmod(a.x,9.),Color(CINNABAR,.91),a.y*.1)
	for ix in [-1,1]:
		var q=Vector2(r.get_center().x+(r.size.x*.5-24)*ix,edge.y-24)
		diamond(q,6.,COPPER,1.15)

func _heading(title,rect:Rect2,can_back=true):
	_slip(rect)
	var y=rect.position.y+63
	txt(title,rect.position.x,y,rect.size.x,47,SOOT,1,CALLIG)
	if can_back:_ghost_button("back",Rect2(rect.end.x-129,rect.position.y+33,94,56),"返回",24)
	rule(rect.position.x+49,rect.position.y+111,rect.size.x-98,HAIRLINE)

func _online():
	var net=app.online
	_heading("在线斗法",Rect2(376,133,848,630))
	txt(R.NAMES[app.choice()]+"    ·    "+R.STAGES[app.stage],400,289,800,30,SOOT,1,CALLIG)
	if net.state=="choose":
		_launch("quick",Rect2(464,342,322,85),"快速匹配")
		_ghost_button("create",Rect2(816,346,320,77),"创建房间",30)
		rule(458,476,684,HAIRLINE)
		txt("输入好友的六位房间码",450,519,700,23,STONE,1)
		txt(net.code.rpad(6,"·"),455,595,245,44,OXIDE,1,latin)
		_ghost_button("paste_code",Rect2(708,561,132,66),"粘贴",24)
		_ghost_button("join",Rect2(865,555,270,78),"加入房间",29)
		txt(net.note if net.note!="" else "双方均使用一号键位，场景由房主决定",405,697,790,22,STONE,1)
	else:
		txt(net.note,400,396,800,32,OXIDE,1,CALLIG)
		if net.code!="":
			txt(net.code,430,503,740,64,SOOT,1,latin)
			_ghost_button("copy_code",Rect2(665,566,270,66),"复制房间码",25)
		txt("返回可取消等待",400,697,800,21,STONE,1)

func _lan(rejoin=false):
	var net=app.direct
	_heading("手机重连" if rejoin else "手机对战",Rect2(242,70,1116,760),not rejoin)
	if not net.problem.is_empty():
		txt(net.problem,300,402,1000,31,OXIDE,1)
		if net.addresses.size()>1:button("lan_ip",Rect2(676,520,248,63),"切换地址重试")
		return
	var local=net.addresses[net.index]=="127.0.0.1"
	draw_texture_rect(net.qr,Rect2(312,229,370,370),false)
	draw_rect(Rect2(312,229,370,370),Color(COPPER,.52),false,1.)
	txt(net.url,262,639,470,23,SOOT,1,latin)
	txt("房间码",339,690,118,22,STONE,1)
	txt(net.room.pin,455,690,196,36,OXIDE,1,latin)
	if not rejoin and not net.room.online:
		_ghost_button("lan_ip",Rect2(310,731,375,49),"切换地址" if net.addresses.size()>1 else "重新开房",23)
	draw_line(Vector2(728,224),Vector2(728,778),HAIRLINE,1.0)
	var x=774
	txt(R.STAGES[app.stage]+"    ·    直连",x,249,507,34,SOOT,0,CALLIG)
	round_portrait(app.left,Vector2(x+41,340),40,COPPER)
	txt("本机" if app.handset else "电脑",x+108,321,137,19,STONE)
	txt(R.NAMES[app.left],x+108,359,193,32,SOOT,0,CALLIG)
	txt("一号",x+339,341,149,22,STONE,2)
	rule(x,407,493,HAIRLINE)
	if net.room.online or rejoin:
		round_portrait(net.hero,Vector2(x+41,473),40,OXIDE)
	else:
		arc_ink(Vector2(x+41,473),39,COPPER,-.6)
		txt("待",x,472,82,33,COPPER,1,CALLIG)
	txt("手机",x+108,455,137,19,STONE)
	txt(R.NAMES[net.hero] if net.room.online or rejoin else "等待加入",x+108,493,264,32,SOOT,0,CALLIG)
	txt("二号",x+339,474,149,22,STONE,2)
	rule(x,539,493,HAIRLINE)
	if rejoin:
		txt("请回到原来的手机页面。" if net.away and net.room.online else "请回到手机浏览器，或重新扫码。",x,597,515,23,OXIDE)
		txt("对局已暂停，重连后在电脑上继续。",x,644,515,20,STONE)
		button("menu",Rect2(x+120,705,240,58),"结束并返回选角")
	elif net.available() and net.ready:
		txt("双方已就位，按回车开始。",x,601,489,24,OXIDE,1)
		_launch("lan_start",Rect2(x+63,666,363,87),"开始斗法")
	elif net.room.online:
		txt("等待手机选角并准备" if net.available() else "等待手机回到对战页面",x,628,489,31,OXIDE,1,CALLIG)
		txt("电脑控制左侧，手机控制右侧。",x,697,489,20,STONE,1)
	elif local:
		txt("本机测试地址，手机无法访问。",x,608,515,24,OXIDE)
		txt("请连接局域网后重新开房。",x,669,514,22,STONE)
	else:
		txt("同一局域网内，用手机相机扫码。",x,595,515,23,OXIDE)
		txt("也可用浏览器输入左侧网址和房间码。",x,646,515,21,SOOT)
		txt("安卓用 Chrome，iPhone 用 Safari。",x,700,515,20,STONE)
		txt("请只在可信网络中开房，返回即关闭。",x,751,515,18,STONE)

func _pause():
	if app.online:
		_heading("在线斗法",Rect2(506,210,588,480))
		txt("对战仍在进行，离开将结束本局",520,372,560,24,OXIDE,1)
		_launch("resume",Rect2(598,423,404,80),"继续斗法")
		_ghost_button("menu",Rect2(598,540,404,68),"退出本局",27)
		return
	if app.direct and not app.direct.available():
		_lan(true)
		return
	_heading("暂歇",Rect2(506,125,588,650))
	var options=["resume","retry","help","settings","menu"]
	var titles=["继续","重新开始","玩法说明","设置","返回选角"]
	for i in 5:
		var r=Rect2(598,269+i*83,404,68)
		if i==0:_launch(options[i],r,titles[i])
		else:
			_ghost_button(options[i],r,titles[i],28)
			if i<4:rule(669,r.end.y+7,262,Color(COPPER,.23))
	var mode_label="御风试飞" if app.touring else ("入门练习" if app.lesson else R.MODES[app.mode])
	if app.direct:mode_label="手机请求暂停" if app.direct.pause_reason=="手机请求暂停" else "手机已连接"
	txt(R.STAGES[app.live_stage]+"    ·    "+mode_label,543,719,514,18,STONE,1)

func _settings():
	_heading("设置",Rect2(384,121,832,658))
	for i in 3:
		var y=270+65*i
		var value=[app.music,app.fx,app.speech][i]
		var key=["music","fx","speech"][i]
		txt(["乐曲","音效","人声"][i],453,y,122,27,SOOT,0,CALLIG)
		for sign_ in [-1,1]:
			var m=Vector2(821+200*sign_,y)
			var hot=region(key+("-" if sign_<0 else "+"),Rect2(m-Vector2(25,25),Vector2(50,50)))
			arc_ink(m,19,CINNABAR if hot else SOOT,-.2)
			draw_line(m-Vector2(10,0),m+Vector2(10,0),CINNABAR if hot else SOOT,2.,true)
			if sign_>0:draw_line(m-Vector2(0,10),m+Vector2(0,10),CINNABAR if hot else SOOT,2.,true)
		for j in 10:
			var r=Rect2(661+j*32,y-25,32,50)
			var hot=region(key+str(j+1),r)
			var at=r.get_center()
			blade(at+Vector2(-6,15),at+Vector2(6,-15),11.1,CINNABAR if hot else SOOT if j<value else Color(SOOT,.19))
		txt(str(value*10)+"%",1063,y,93,24,OXIDE,1,latin)
	rule(453,440,691,HAIRLINE)
	for i in 2:
		var y=482+65*i
		var active=app.auto_fire if i==0 else app.shot_trails
		var hint="自动连射，蓄力时暂停" if active else "一号 C    二号 Y    手柄 RT"
		if i==1:hint="尾迹颜色随角色变化" if active else "保留原有法器与光效"
		var state=("开" if active else "关") if i==0 else ("流光" if active else "原貌")
		var hot=region("auto_fire" if i==0 else "shot_trails",Rect2(444,y-30,705,60))
		txt("自动射击" if i==0 else "普攻外观",453,y,141,25,SOOT)
		txt(hint,608,y,322,19,STONE)
		var b=Rect2(945,y-25,182,50)
		swoosh(b.grow(8),CINNABAR if hot else (OXIDE if active else Color(SOOT,.73)),-.027)
		txt(state,b.position.x,y,b.size.x,25,PAPER,1,CALLIG)
	rule(453,587,691,HAIRLINE)
	for i in 3:
		var x=[452,629,927][i]
		var active=[app.full,app.reduced,app.touch_ui][i]
		var hot=region(["fullscreen","lowfx","touch"][i],Rect2(x-10,603,[162,282,231][i],65))
		var at=Vector2(x+17,635)
		var ink=CINNABAR if hot else (OXIDE if active else STONE)
		arc_ink(at,16,ink,-.36)
		if active:
			sprig(at,11,ink)
			diamond(at,3,PAPER)
		txt(["全屏","减少闪光及震动","显示虚拟摇杆"][i],x+49,635,[111,231,161][i],23,ink)
	rule(453,685,691,HAIRLINE)
	if app.screen=="menu":
		txt("设置自动保存    ·    F11  切换全屏",453,730,475,18,STONE)
		_ghost_button("listen",Rect2(939,701,191,56),"听音   M",26)
	else:txt("设置自动保存    ·    F11  切换全屏",430,733,740,18,STONE,1)

func _listen():
	_heading("听音",Rect2(225,59,1150,782))
	var a=app.audio
	var labels=["选角",R.STAGES[0],R.STAGES[1],R.STAGES[2],R.STAGES[3],"演武"]
	var quiet=a.solo or app.music==0
	txt("场景乐曲",314,214,218,31,SOOT,0,CALLIG)
	txt("左右键换曲",551,214,199,18,STONE,2)
	txt("破阵大招",851,214,201,31,SOOT,0,CALLIG)
	txt("数字键  1 – 6  试招",1071,214,220,18,STONE,2)
	draw_line(Vector2(800,210),Vector2(800,691),HAIRLINE,1.,true)
	for col in 2:
		var x=304+col*537
		for i in 6:
			var y=288+i*70
			var rect=Rect2(x,y-29,454,58)
			var hot=region(("track" if col==0 else "hear")+str(i),rect)
			var active=(a.selection==i and not quiet) if col==0 else a.preview_role==i
			if active:
				var tone=DEEP if col==0 else OXIDE
				swoosh(rect.grow_individual(31,5,29,5),Color(tone,.87),-.005,true)
				swoosh(rect.grow_individual(28,9,31,8),tone,-.012)
			elif hot:swoosh(rect.grow(9),Color(OXIDE,.14),-.021)
			var ink=BONE if active else (CINNABAR if hot else SOOT)
			txt(NUMBERS[i] if col==0 else str(i+1),x+29,y,40,21,GOLD if active else COPPER,1,CALLIG if col==0 else latin)
			txt(Score.TITLES[i] if col==0 else R.BOMBS[i],x+86,y,192,29,ink,0,CALLIG)
			txt(labels[i] if col==0 else R.NAMES[i],x+248,y,155,19,BONE if active else STONE,2)
			if i<5:rule(x+15,y+35,422,Color(COPPER,.23))
			if active and col==1:
				var progress=clampf(a.preview_age/3.45,.0,1.)
				var at=D.CONTACT[i]*D.STEP/3.45
				draw_line(Vector2(x+88,y+21),Vector2(x+88+progress*309,y+21),GOLD,2.,true)
				diamond(Vector2(x+88+at*309,y+21),4.,GOLD)
	rule(282,691,1036,HAIRLINE)
	var status="独听招式" if a.solo else "正在播放    "+Score.TITLES[a.selection]
	var muted=PackedStringArray()
	if app.music==0:muted.append("乐曲")
	if app.fx==0:muted.append("音效")
	if app.speech==0:muted.append("人声")
	if not muted.is_empty():status="、".join(muted)+"已静音"
	if not quiet:
		var pair=a.score.music
		var length=Score.SONGS[Score.PLAYLIST[a.selection]].get_length()
		var t=pair.players[pair.current].get_playback_position() if pair.selected()==Score.PLAYLIST[a.selection] else 0.
		var tone=OXIDE if region("position",Rect2(311,757,440,43)) else COPPER
		var x=319+clampf(t/length,.0,1.)*423.
		txt(status,315,735,510,21,SOOT)
		txt("%d:%02d  /  %d:%02d"%[int(t)/60,int(t)%60,int(length)/60,int(length)%60],573,735,168,18,STONE,2,latin)
		rule(319,778,423,HAIRLINE)
		draw_line(Vector2(319,778),Vector2(x,778),tone,2.,true)
		diamond(Vector2(x,778),6.,tone)
	else:txt(status,315,756,622,23,SOOT)
	var speaking=a.preview_role==R.SWORD and a.heard>=0 and app.speech>0
	if speaking:txt("「 "+a.WORDS[a.heard]+" 」",838,726,458,24,OXIDE,1,CALLIG)
	_ghost_button("solo",Rect2(884,750 if speaking else 724,365,55),"空格    "+("恢复乐曲" if a.solo else "单听招式"),25)

func _guide():
	_heading("斗法要诀",Rect2(233,57,1134,786))
	for i in 3:
		var x=295+339*i
		var r=Rect2(x,192,322,61)
		var label=["身法与操作","连击与反击","灵气与绝技"][i]
		if i==app.page:
			var hot=region("page"+str(i),r)
			swoosh(r.grow(13),CINNABAR if hot else OXIDE,-.016)
			txt(label,x,222,322,27,PAPER,1,CALLIG)
		else:_ghost_button("page"+str(i),r,label,26)
	var entries=[
		[
			["一人一境","守住自己这半边，以连锁爆炸把火球送到对面。五朵梅花是生命，耗尽即败。"],
			["自动射击" if app.auto_fire else "手动射击","角色自动连射，蓄力时暂停普攻。躲避时留意角色中心。" if app.auto_fire else "短按蓄力键也能普攻。C、二号 Y、手柄 RT 或触屏「射击」按住连射。"],
			["一号玩家","WASD 或方向键移动。按住空格或 Z 蓄力，松开发招。按 X 或点击上方金符开大。"],
			["二号玩家","同屏双人时，IJKL 移动，U 蓄力，O 施放大招。也可分别使用两个手柄。"],
			["脱困与暂停","受创后连按方向键脱困。Esc 暂停，回车确认。演武场资源无限。"],
		],[
			["连爆","星芒是同串连爆数，双剑是最高爆伤。首爆伤害 3，每多一重，伤害加 1，每只多奖 50 分。五重封顶，伤害 7，额外 200 分。"],
			["连爆送火","双环计连杀。单串炸到第 4、6、8… 个目标各送一球，来球也能接爆。炸破月轮后十秒内，每串从第 2 个起逐个送火。"],
			["反击","火球依次变为碧火、金火、青白火。谁击破青白火，谁施展专属追击。带交叉预警的追击无法反弹。"],
			["避让","撞上小怪失去一点生命。火球、法相和追击造成三点伤害。开大可清弹并无敌三秒，法相本体仍在。"],
			["最后时刻","死神能穿透受伤保护。开大可挡，连锁爆炸可把它送走。两分钟后先比剩余生命，再比得分。"]
		],[
			["聚气","灵气条每段十点，击破小怪得两点。"+R.aspect_hint(app.choice())],
			["壹 · 绝技","按住时，灵气条上白光向前扫。第一颗菱形亮起即可松手，不消耗灵气。"],
			["贰 · 破界","耗二十点灵气，追加四次跨界攻击。御兽、琴师三追一火，炼器一追三火，其余各二。"],
			["叁 · 法相","蓄满三档花三十灵气，或点满头像外圈自动召唤。双方各限一尊，无法击破。光环走完退场。"],
			["独立大招","亮金符计次数，开局两张。按 X 清场，无敌三秒。头像外的金环耗完时护体结束。选角按 F3 试放。"]
		]
	][app.page]
	for i in 5:
		var y=313+91*i
		sprig(Vector2(310,y),7,OXIDE,.38)
		txt(entries[i][0],334,y,195,27,OXIDE,0,CALLIG)
		if app.page==0 and i==0:_vital(Vector2(482,y),true,0.)
		if (app.page==0 and i==2) or (app.page==2 and i==4):_talisman(Vector2(482,y),.14,true)
		if app.page==1:
			if i==0:
				_burst_mark(Vector2(441,y),GOLD)
				_blade_mark(Vector2(482,y),BONE)
			if i==1:_chain_mark(Vector2(482,y),GOLD)
		var line_=entries[i][1]
		var n=0
		for j in line_.length():
			if typeface.get_string_size(line_.left(j+1),HORIZONTAL_ALIGNMENT_LEFT,-1,21).x>756:break
			n+=1
		var two=n<line_.length()
		txt(line_.left(n),529,y-(14 if two else 0),769,21,SOOT)
		if two:txt(line_.substr(n),529,y+16,769,21,SOOT)
		if i<4:rule(309,y+45,976,HAIRLINE)
	if app.sim:
		_launch("back",Rect2(639,731,322,77),"返回")
	else:
		button("lesson",Rect2(297,742,224,65),"入门练习  F1",true,23)
		button("showcase",Rect2(545,742,251,65),"飞剑与火球  F2",false,22)
		button("fire_drill",Rect2(820,742,239,65),"火球对练  F4",false,23)
		button("practice",Rect2(1083,742,219,65),"自由演武",false,23)

func _quit_prompt():
	_slip(Rect2(495,285,610,329))
	txt("退出裂隙斗法？",512,397,576,43,SOOT,1,CALLIG)
	_ghost_button("back",Rect2(558,467,190,75),"取消",26)
	button("confirm",Rect2(773,465,268,81),"退出游戏",true,27)

func _study():
	var s=app.world
	var who=s.hero
	var c=R.COLORS[who]
	region("turn",Rect2(0,0,1600,900))
	if s.clean:
		if app.handset or (cursor.x>1390. and cursor.y<125.):button("clean",Rect2(1420,42,139,49),"显示界面",false,18)
		return
	grad(Rect2(0,0,1600,158),Color(INK,.86),Color(INK,.0),true)
	grad(Rect2(0,704,1600,196),Color(INK,0.),Color(INK,.91),true)
	swoosh(Rect2(-67,-8,458,154),Color(DEEP,.81),-.018,true)
	badge(49,49,"招")
	txt(R.NAMES[who],114,62,284,47,PAPER,0,CALLIG,2)
	var art=R.BOMBS[who] if s.take==3 else R.SKILLS[who]
	if who==R.BRIDE and s.take<2:art="朱伞引路"
	txt(art,118,107,319,23,c,0,CALLIG,3)
	button("clean",Rect2(1246,42,151,49),"隐藏界面" if app.handset else "隐藏界面  H",false,18)
	button("close_study",Rect2(1412,42,139,49),"返回选角",false,19)
	swoosh(Rect2(-240,363,688,184),Color(DEEP,.71),PI*.5,true)
	for i in 6:
		var center=Vector2(104,229+i*90)
		var hot=region("show"+str(i),Rect2(center-Vector2(41,41),Vector2(82,82)))
		round_portrait(i,center,37 if who==i else 32,BRASS if who==i or hot else Color(DIM,.63))
		if who==i or hot:
			arc_ink(center,42. if who==i else 37.,GOLD,.12)
			sprig(center+Vector2(43,0),7.,CINNABAR,.31)
	swoosh(Rect2(1182,268,528,276),Color(DEEP,.89),PI*.502,true)
	if who==R.BRIDE:button("parasol_lens",Rect2(1364,153,165,48),"引魂伞  P",s.view==s.RELIC,20)
	txt("镜头",1343,235,206,26,GOLD,1,CALLIG)
	var lens_step=40 if s.lens_count()==6 else (48 if s.lens_count()>4 else 58)
	for i in s.lens_count():
		var lens_title=s.ANGLES[i]
		if i==s.HANDS:
			match who:
				R.BRIDE:lens_title="指间"
				R.SEAL:lens_title="执笔"
				R.BEAST:lens_title="听铃"
		button("lens"+str(i),Rect2(1364,275+i*lens_step,165,lens_step-5 if lens_step<=48 else 45),lens_title,s.view==i,22)
	rule(1365,517,161)
	button("smaller",Rect2(1365,540,44,45),"−",false,23)
	txt(str(roundi(s.zoom*100.))+"%",1412,562,66,17,BRASS,1,latin)
	button("larger",Rect2(1483,540,44,45),"+",false,20)
	button("study_bomb",Rect2(1364,603,165,41),"实战大招" if app.handset else "实战大招  F3",false,18)
	txt("拖动旋转" if app.handset else "拖动旋转  ·  滚轮缩放",1244,673,305,18,PAPER,2,null,3)
	for i in s.ACTIONS.size():
		button("take"+str(i),Rect2(399+i*136,36,128,51),s.ACTIONS[i],s.take==i,21)
	swoosh(Rect2(23,708,1554,196),Color(DEEP,.94),-.004,true)
	swoosh(Rect2(5,713,1584,187),Color(INK,.53),.006)
	button("play",Rect2(205,777,107,65),"暂停" if s.playing else "播放",true,21)
	var pg=clampf(s.time/s.duration,0.,1.)
	var x=343.
	var w=632.
	var at=x+w*pg
	var hot=region("timeline",Rect2(x-10,775,w+20,66))
	draw_rect(Rect2(x,795,w,4),Color(P,.22))
	draw_rect(Rect2(x,795,w*pg,4),c)
	for j in 41:
		var h=8 if j%5==0 else 3
		var a=x+j*w/40.
		draw_line(Vector2(a,795-h),Vector2(a,794),Color(P,.48),1,true)
	if s.marker>=0:
		var mx=x+w*s.marker/s.duration
		diamond(Vector2(mx,797),7,BRASS)
		var label="出手" if s.take!=4 else "受击"
		if who==R.QIN and s.take==2:
			for k in [1,2]:diamond(Vector2(mx+w*k*D.QIN_INTERVAL/s.duration,797),5,BRASS)
			label="三叠"
			mx+=w*D.QIN_INTERVAL/s.duration
		if who==R.BRIDE and s.take==3:
			label="起手"
			var sweep=mx+w*D.CONTACT[who]*D.STEP/s.duration
			diamond(Vector2(sweep,797),7,GOLD)
			txt("清场",sweep-36,828,72,16,GOLD,1)
		if who==R.QIN and s.take==3:
			label="引弦"
			var sweep=mx+w*D.CONTACT[who]*D.STEP/s.duration
			diamond(Vector2(sweep,797),7,GOLD)
			txt("横扫",sweep-39,828,78,16,GOLD,1)
		txt(label,mx-39,754 if mx<544. else 828,78,16,BRASS,1)
	elif who==R.BRIDE and s.take==0:
		for event in [.74,1.56,1.87,3.04,3.58]:
			diamond(Vector2(x+w*event/s.duration,797),4,BRASS)
	elif who==R.QIN and s.take==0:
		for beat in s.actor.qin_player.IDLE_NOTES:
			diamond(Vector2(x+w*beat/s.duration,797),5,BRASS)
	draw_circle(Vector2(at,797),9 if hot else 7,P)
	txt("%.2f  /  %.2f s"%[s.time,s.duration],341,829,172,18,PAPER,0,latin)
	txt("空格暂停   ·   ← →  逐帧",749,829,232,16,DIM,2)
	for i in 3:
		button("speed"+str(i),Rect2(1009+95*i,782,89,52),["¼ 速","½ 速","原速"][i],s.rate==i,20)
	button("rewind",Rect2(1301,782,94,52),"重播",false,19)

# Debug geometry uses lane coordinates, before the cosmetic 3D perspective.
const BOX_DANGER=Color("ff604e")
const BOX_ATTACK=Color("3ef5ff")
const BOX_BODY=Color("fff276")
const BOX_OTHER=Color("a7b3cd")

func _box_ring(at:Vector2,r:float,c:Color):
	if r<=0.:return
	draw_circle(at,r,Color(c,.14))
	draw_arc(at,r,0,TAU,40,Color(.02,.02,.03,.86),4.,true)
	draw_arc(at,r,0,TAU,40,c,2.,true)

func _box_line(a:Vector2,b:Vector2,r:float,c:Color):
	if a.is_equal_approx(b):
		_box_ring(a,r,c)
		return
	var angle=(b-a).angle()
	var n=(b-a).normalized().orthogonal()*r
	draw_line(a,b,Color(c,.15),2.*r)
	for v in [n,-n]:draw_line(a+v,b+v,c,2.,true)
	draw_arc(a,r,angle+PI*.5,angle+PI*1.5,20,c,2.,true)
	draw_arc(b,r,angle-PI*.5,angle+PI*.5,20,c,2.,true)

func _box_wave(at:Vector2,r:float):
	var points=PackedVector2Array()
	for dir in [1.,-1.]:
		for i in 33:
			var x=dir*r*(i/16.-1.)
			points.append(at+Vector2(x,D.WAVE_BEND*x*x+14.*dir))
	points.append(points[0])
	draw_polyline(points,BOX_ATTACK,2.,true)

func _box_piece(q:D.Piece,offset:Vector2):
	if q.dead or q.age<0.:return
	var at=q.pos+offset
	var r=q.radius
	if q.kind in D.ATTACK_KINDS:
		if q.transit>0. or not D.attack_live(q):return
		match q.kind:
			D.SWORD:
				draw_rect(Rect2(at-Vector2(r,42),Vector2(2*r,42+D.sword_tail(q))),BOX_ATTACK,false,2.)
			D.SOUND:
				_box_wave(at,r)
				if q.wing.z>=1.:
					for sign_x in [-1.,1.]:_box_wave(at+Vector2(sign_x*q.wing.x,q.wing.y),q.wing.z)
			D.FAN:
				_box_ring(at,r,BOX_ATTACK)
				for tip in q.salvo:_box_ring(tip+offset,D.SILK_RADIUS,BOX_ATTACK)
				if q.tethered():_box_line(at,q.thread_tip+offset,D.THREAD_RADIUS,BOX_ATTACK)
			_:_box_ring(at,r,BOX_ATTACK)
		return
	if q.kind==D.BOSS and q.style==R.FORGE:
		if q.mirror_caught:return
		for i in q.salvo.size():
			var time_on=D.Glass.age_of(q,i)
			if D.Glass.live(time_on):
				var ray=q.salvo[i]
				_box_line(offset+ray[0],offset+ray[0].lerp(ray[1],D.Glass.reach(time_on)),D.Glass.RADIUS,BOX_DANGER)
		return
	if q.kind==D.MOON and q.transit<=0.:
		_box_ring(at,r,BOX_OTHER)
		return
	if not D.contact_ready(q) or not D.contact_shape_live(q):
		if q.kind in [D.ORB,D.RETURN] and q.transit>0.:
			for i in 12:
				draw_arc(at,r,TAU*i/12.,TAU*(i+.58)/12.,5,Color(.82,.84,.9,.95),2.2,true)
		return
	if q.kind==D.COIN:
		_box_ring(at,r,BOX_OTHER)
	elif q.kind==D.BOLT and q.style==R.QIN:
		if q.variant==D.RIPPLE:
			var start_angle=q.velocity.angle()+D.RIPPLE_GAP
			var end_angle=start_angle+TAU-2.*D.RIPPLE_GAP
			var radius=D.ripple_size(q.age)
			for rr in [radius-r,radius+r]:draw_arc(q.start+offset,rr,start_angle,end_angle,96,BOX_DANGER,2.,true)
			for edge in [start_angle,end_angle]:
				var a=edge if edge==start_angle else edge+PI
				draw_arc(q.start+offset+Vector2.from_angle(edge)*radius,r,a-PI,a,20,BOX_DANGER,2.,true)
		else:
			var centre=offset+D.bolt_path(q.start,q.velocity,R.QIN,q.variant,q.age)
			var axis=D.qin_axis(q.velocity,q.variant)
			_box_line(centre-axis,centre+axis,r,BOX_DANGER)
	elif q.kind==D.EXTRA and q.style==R.SWORD:
		var axis=q.velocity.normalized()*33.
		_box_line(at-axis,at+axis,r,BOX_DANGER)
	elif q.twin_flower():
		_box_line(offset+q.flower_at(q.age-D.STEP),at,r,BOX_DANGER)
	else:_box_ring(at,r,BOX_DANGER)

func _collision_view():
	var bounds=D.MOVE_RECT
	var sim=app.sim
	for lane in 2:
		var box=Rect2(bounds.position+Vector2(lane*D.WIDTH,0),bounds.size)
		draw_rect(box,Color("86ecb609"))
		draw_rect(box,Color("86ecb6cc"),false,1.6)
	for q in sim.pieces:_box_piece(q,Vector2(q.side*D.WIDTH,0))
	for pilot in sim.pilots:
		var x=pilot.side*D.WIDTH
		var pos=pilot.pos+Vector2(x,0)
		_box_ring(pos,D.HURT_RADIUS,BOX_BODY)
		draw_circle(pos,3.,Color.WHITE)
		if pilot.guarded() or pilot.immune>0.:draw_arc(pos,D.HURT_RADIUS+5.,0,TAU,32,Color.WHITE,1.5,true)
		draw_rect(Rect2(x,851,800,49),Color(.015,.035,.05,.99))
		txt("P%d   (%d, %d)"%[pilot.side+1,roundi(pilot.pos.x),roundi(pilot.pos.y)],x+21,874,173,18,Color.WHITE)
		if pilot.side==0:
			txt("受击 R%d"%D.HURT_RADIUS,x+196,874,96,18,BOX_BODY)
			txt("攻击",x+294,874,55,18,BOX_ATTACK)
			txt("危险",x+353,874,55,18,BOX_DANGER)
			txt("移动 %d × %d   面积 %d"%[bounds.size.x,bounds.size.y,bounds.get_area()],x+420,874,366,18,Color("86ecb6"))
		else:
			txt("帧 %d"%sim.tick,x+199,874,126,18,Color.WHITE)
			txt("F6  继续     .  单帧     F10  隐藏" if app.inspect_hold else "F6  冻结     F10  隐藏判定",x+334,874,435,18,BOX_BODY,2)
