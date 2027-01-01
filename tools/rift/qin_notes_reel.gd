extends SceneTree
## Explanatory film only. Every note comes from Arts.drive and Duel.
## Record at 30 fps, then crop to the left bank. No game HUD is changed.
const A=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
var app

class Guide extends Control:
	const BRUSH=preload("res://rift/ui/MaShanZheng-Regular.ttf")
	const GOLD=Color("f3cb7e")
	const JADE=Color("a1f6ee")
	const IVORY=Color("fff3d4")
	const INK=Color("081319")
	var slow=false
	var current=-1
	var tick=0
	var light=-100
	var note=-1
	var mark=-100
	var veil=.0
	var targets=[]
	func word(x,y,w,size_,label,ink=IVORY):
		var p=Vector2(x-w*.5,y)
		draw_string_outline(BRUSH,p,label,HORIZONTAL_ALIGNMENT_CENTER,w,size_,3,Color(INK,.78))
		draw_string(BRUSH,p,label,HORIZONTAL_ALIGNMENT_CENTER,w,size_,ink)
	func badge(at:Vector2,width,col):
		draw_colored_polygon(PackedVector2Array([at+Vector2(0,-width),at+Vector2(width,0),at+Vector2(0,width),at+Vector2(-width,0)]),col)
	func heading(label):
		word(400,65,560,38,label)
		var len=.5*BRUSH.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,38).x
		for d in [-1,1]:
			var at=Vector2(400+d*(len+24),52)
			badge(at,4.2,GOLD)
			draw_line(at+Vector2(d*9,0),at+Vector2(d*83,0),Color(GOLD,.66),1.2,true)
	func _draw():
		for v in 60:
			var u=1.-v/60.
			draw_rect(Rect2(0,v*2,800,2),Color(INK,.84*u*u))
			draw_rect(Rect2(0,897-v*2,800,3),Color(INK,.95*pow(u,1.48)))
		if tick<248 and not slow:
			heading("五音古篆" if tick<129 else "四拨一组")
			var hold=1.-smoothstep(9.,29.,float(tick-light))
			for i in 5:
				var x=80.+i*160.
				var selected=hold if current==i else .0
				var shade=GOLD.lerp(JADE,i*.25)
				var color=Color(IVORY,.47).lerp(shade,selected)
				var b=sin(.52*(tick-light))*selected*5.
				for d in [-1,1]:
					draw_line(Vector2(x+18.*d,827+b),Vector2(x+80.*d,827),Color(color,.26+.36*selected),1.34,true)
				badge(Vector2(x,827+b),3.3+3.2*selected,color)
				word(x,873,146,26+roundi(5.*selected),["宫","商","角","徵","羽"][i],color)
		elif not slow:
			heading("移身留弦" if tick<366 else "普攻拨弦")
			if tick<287:word(400,866,710,29,"按住蓄力　听第一声",GOLD)
			elif tick<327:word(400,866,710,29,"第一声后横移　第二声松手",JADE)
			elif tick<366:word(400,866,710,29,"松手只留弦　此时没有伤害")
			else:word(400,866,710,29,"普攻穿弦　震伤近敌　音波分路")
		else:
			if note<0:
				heading("留弦慢放")
				if tick<287:word(400,866,716,29,"金弦随身展开",GOLD)
				elif tick<326:word(400,866,716,29,"金弦留在左路　青弦移向右路",IVORY)
				elif tick<366:word(400,866,716,29,"松手留弦　回到中间")
				else:word(400,866,716,29,"按 C　单音出手")
			else:
				var tint=[GOLD,JADE,IVORY][note]
				heading(["普攻触弦","双弦共鸣","余音渐歇"][note])
				if tick-mark<14:
					for at in targets:
						var r=50.+minf(.8,(tick-mark)*.077)*10.
						for k in 4:
							var q=k*PI*.5+.14
							draw_arc(at,r,q,q+.87,18,Color(tint,.93),2.1,true)
				word(400,866,710,29,["金弦震伤近敌　单音化波","再过青弦　分向三路","三次用尽　弦光消散"][note],tint)
		if veil>0.:draw_rect(Rect2(0,0,800,900),Color(INK,veil))

func _initialize():run.call_deferred()
func run():
	var opts=OS.get_cmdline_user_args()
	if not opts.has("--test") or not opts.has("--qin-notes"):
		quit(1)
		return
	app=A.instantiate()
	root.add_child(app)
	root.unresizable=true
	app.set_process(false)
	app.set_process_input(false)
	app.audio.mix(.0,.91,.0)
	app.ui.hide()
	var layer=CanvasLayer.new()
	layer.layer=110
	var overlay=Guide.new()
	root.add_child(layer)
	layer.add_child(overlay)
	var j=0
	for round_ in 2:
		if round_:
			app.audio.mix(.0,.0,.0)
			while app.sim.tick>=440:app._process(D.STEP+.0000000001)
			while app.sim.tick<246:app._process(D.STEP*mini(5,246-app.sim.tick)+.0000000001)
			app.ui.hide()
			app.audio.mix(.0,.91,.0)
		overlay.slow=bool(round_)
		overlay.note=-1
		var events=[]
		var track=func(kind,side,point,info):
			if side!=0:return
			if kind==&"shoot":
				overlay.current=D.R.qin_degree(point.x)
				overlay.light=app.sim.tick
			if kind==&"resonate" and info.level>0:
				events.append(info.level-1)
				overlay.note=info.level-1
				overlay.mark=app.sim.tick
				print("crossing ",app.sim.tick," at ",point)
				overlay.targets=[point]
		app.sim.cue.connect(track)
		var stop=505 if round_ else 518
		while app.sim.tick<stop:
			app._process((D.STEP if round_ else 2.*D.STEP)+.0000000001)
			var tick=app.sim.tick
			overlay.tick=tick
			overlay.veil=maxf(1.-smoothstep(246. if round_ else .0,254. if round_ else 9.,tick),smoothstep(stop-11.,stop,tick))
			overlay.queue_redraw()
			await process_frame
			j+=1
			if round_ and overlay.note>=0 and tick==overlay.mark+1:
				print("hold ",tick," ",overlay.targets)
				for frame in (13 if overlay.note==2 else 10):
					await process_frame
					j+=1
		app.sim.cue.disconnect(track)
		if events!=[0,1,0,1,0,2] or app.sim.pilots[0].kills!=5:
			push_error("Missed contact")
			quit(1)
			return
	print("Presentation frames ",j)
	layer.queue_free()
	app._close_game()
