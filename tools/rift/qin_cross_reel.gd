extends SceneTree
## Playback of the first-tier teaching duel. Never move, hit or spawn
## anything from the overlay. Both passes use the normal input path.
const D=preload("res://rift/game/duel.gd")
const Stage=preload("res://rift/Rift.tscn")
class Guide extends Control:
	const INK=Color("09141e")
	const PAPER=Color("fff4dc")
	const GOLD=Color("ffcf82")
	const JADE=Color("96f3df")
	const BRUSH=preload("res://rift/ui/MaShanZheng-Regular.ttf")
	var tick=0
	var slow=false
	var veil=0.
	var kills=[0,0]
	func label(x,y,size_,s,ink=PAPER):
		var pos=Vector2(x-370,y)
		draw_string_outline(BRUSH,pos,s,HORIZONTAL_ALIGNMENT_CENTER,740,size_,5,Color(INK,.92))
		draw_string(BRUSH,pos,s,HORIZONTAL_ALIGNMENT_CENTER,740,size_,ink)
	func dot(at,w,col):
		draw_colored_polygon(PackedVector2Array([at+Vector2.UP*w,at+Vector2.RIGHT*w,at+Vector2.DOWN*w,at+Vector2.LEFT*w]),col)
	func _draw():
		for i in 80:
			var k=1.-i/80.
			draw_rect(Rect2(0,i*2,1600,2),Color(INK,k*k*.9))
			draw_rect(Rect2(0,898-i*2,1600,2),Color(INK,pow(k,1.45)*.96))
		draw_line(Vector2(800,0),Vector2(800,804),Color(GOLD,.6),1.42)
		for i in 2:
			var x=400+i*800
			var col=JADE if i==0 else PAPER
			var name_="穿过两弦" if i==0 else "只过一弦"
			if tick>=223:name_="击破 %d / 5"%kills[i]
			label(x,70,42,name_,col)
			for s in [-1,1]:
				var pos=Vector2(x+s*124,55)
				dot(pos,3.8,GOLD)
				draw_line(pos+Vector2(s*9,0),pos+Vector2(s*77,0),Color(GOLD,.53),1.2,true)
		var line="按住 Z　留两根弦"
		var tint=PAPER
		if tick>=67:line="右侧琴师飞过了金弦"
		if tick>=142:line="松手留弦　小兵无伤"
		if tick>=183:
			line="普攻穿弦　弦边震伤"
			tint=GOLD
		if tick>=200:
			line="再过青弦　分向三路"
			tint=JADE
		if tick>=223:
			line="左侧两翼击中远处小兵"
			tint=PAPER
		if tick>=255:line="每根弦可拨三次"
		if slow:
			if tick>=183 and tick<186:line="按 C　单音出手"
			if tick>=186 and tick<200:line="左屏金弦震动　无甲扣血　有甲破甲"
			if tick>=219:line="再拨金弦　击破剩下的小兵"
			if tick>=239:line="右屏只穿青弦　没有分路"
			if tick>=174 and tick<200:
				var alpha=smoothstep(174.,182.,tick)*(1.-smoothstep(193.,200.,tick))
				for at in [Vector2(260,532),Vector2(540,532)]:
					for k in 4:
						var q=k*PI*.5+.18
						draw_arc(at,49.,q,q+.87,18,Color(GOLD,.91*alpha),2.3,true)
			if tick>=186 and tick<200:
				label(260,466,26,"震伤",GOLD)
				label(540,466,26,"破甲",GOLD)
		if slow:draw_rect(Rect2(762,0,76,73),Color(INK,.95))
		if slow:label(800,50,27,"慢放",GOLD)
		label(800,865,37,line,tint)
		if veil>.0:draw_rect(Rect2(0,0,1600,900),Color(INK,veil))

func _initialize():run.call_deferred()
func run():
	var app=Stage.instantiate()
	root.add_child(app)
	app.set_process(false)
	app.set_process_input(false)
	app.ui.hide()
	app.audio.mix(.0,.74,.0)
	var layer=CanvasLayer.new()
	layer.layer=106
	var board=Guide.new()
	root.add_child(layer)
	layer.add_child(board)
	var frames=0
	var ok=true
	for pass_ in 2:
		board.slow=bool(pass_)
		var game=app.sim
		if pass_:
			app.audio.mix(.0,.0,.0)
			while app.sim==game and game.tick<360:app._process(D.STEP*4+.00000001)
			if app.sim==game:
				push_error("Use -- --test --qin-cross")
				quit(1)
				return
			game=app.sim
			while game.tick<133:app._process(mini(5,133-game.tick)*D.STEP+.00000001)
			app.ui.hide()
			app.audio.mix(.0,.78,.0)
		var stop=270 if pass_ else 326
		while game.tick<stop:
			app._process((D.STEP if pass_ else D.STEP*2)+.00000001)
			var k=game.tick
			board.tick=k
			board.kills=[game.pilots[0].kills,game.pilots[1].kills]
			board.veil=maxf(1.-smoothstep(133. if pass_ else .0,141. if pass_ else 10.,k),smoothstep(stop-13.,stop,k))
			if pass_ and k in [153,183,186,188,200,212,218,223,245]:print("frame ",frames," tick ",k," kills ",board.kills)
			board.queue_redraw()
			var repeat=1
			if pass_:
				repeat=3 if k>=182 and k<220 else 1
				if k in [183,188,211,225]:repeat+=14
			for i in repeat:
				await process_frame
				frames+=1
		ok=ok and board.kills==[5,1]
	print("Cross rehearsal ",frames," frames, actual kills ",board.kills," ok ",ok)
	if not ok:push_error("Unexpected practice result")
	layer.queue_free()
	app._close_game()
