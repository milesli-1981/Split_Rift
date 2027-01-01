extends SceneTree
## A controlled damage demonstration. Once the three dummies exist, this
## script only presses buttons and reads the live HP / armour and cues.
const Stage=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const FIRE=[132,202,272]
var impacts=[]
var strikes=[]

class Guide extends Control:
	const BRUSH=preload("res://rift/ui/MaShanZheng-Regular.ttf")
	const INK=Color("0a161e")
	const PAPER=Color("fff2da")
	const GOLD=Color("ffd183")
	const JADE=Color("9bf7ea")
	var targets=[]
	var tick=0
	var veil=.0
	func label(x,y,sz,t,c=PAPER):
		var pos=Vector2(x-360,y)
		draw_string_outline(BRUSH,pos,t,HORIZONTAL_ALIGNMENT_CENTER,720,sz,4,Color(INK,.92))
		draw_string(BRUSH,pos,t,HORIZONTAL_ALIGNMENT_CENTER,720,sz,c)
	func bead(at,sz,col):
		draw_colored_polygon(PackedVector2Array([at+Vector2(0,-sz),at+Vector2(sz,0),at+Vector2(0,sz),at-Vector2(sz,0)]),col)
	func _draw():
		for v in 69:
			var a=pow(1.-v/69.,1.48)
			draw_rect(Rect2(0,v*2,800,2),Color(INK,.9*a))
			draw_rect(Rect2(0,898-v*2,800,2),Color(INK,.96*a))
		var caption="松手留弦"
		var footer="听两声　留下一金一青两根弦"
		var tint=PAPER
		if tick>=79:footer="还没拨弦　三个目标都满血"
		if tick>=133:
			caption="普攻拨弦"
			footer="按下普攻　单音向前"
		if tick>=143:
			caption="金弦震动"
			tint=GOLD
			footer="左侧少一血　右侧先破甲"
		if tick>=158:
			caption="双弦共鸣"
			tint=JADE
			footer="音波继续前行　穿青弦分三路"
		if tick>=172:footer="前方目标受到两点音波伤害"
		if tick>=213:
			caption="再拨一弦"
			tint=GOLD
			footer="护甲已破　这次两侧各少一血"
		if tick>=242:
			caption="音波向前"
			tint=JADE
			footer="两侧是弦震　前方是音波"
		if tick>=273:
			caption="最后一拨"
			tint=GOLD
			footer="同一根弦　最多震响三次"
		if tick>=317:
			caption="余音渐歇"
			tint=PAPER
			footer="金弦震伤两侧　音波击破前排"
		label(400,66,41,caption,tint)
		for side in [-1,1]:
			var at=Vector2(400+side*117,51)
			bead(at,4,GOLD)
			draw_line(at+Vector2(side*10,0),at+Vector2(side*85,0),Color(GOLD,.68),1.4,true)
		for i in targets.size():
			var enemy=targets[i]
			var limit=[3,2,6][i]
			var hp=clampi(enemy.hp,0,limit)
			var at=enemy.pos-Vector2(0,67)
			if i==0:at.x-=48.
			if i==1:at.x+=48.
			var colour=GOLD if i!=2 else JADE
			var title="有甲" if enemy.armor else ("音波" if i==2 else "震伤")
			if enemy.dead:title="击破"
			draw_rect(Rect2(at.x-79,at.y-47,158,66),Color(INK,.74))
			label(at.x,at.y-14,26,title+"  %d / %d"%[hp,limit],colour if hp>0 else PAPER)
			var dx=123./limit
			for j in limit:
				var start=Vector2(at.x-61.5+dx*j,at.y)
				draw_line(start,start+Vector2(dx-3.,0.),colour if j<hp else Color(PAPER,.25),5.5)
		label(400,858,34,footer,tint)
		if veil>.0:draw_rect(Rect2(0,0,800,900),Color(INK,veil))

func _initialize():run.call_deferred()
func dummy(sim,x,y,hp,armour):
	var q=sim.make(0,D.FOE,Vector2(x,y))
	q.radius=20.
	q.variant=1 if x==400 else 0
	q.velocity=Vector2.ZERO
	q.armor=armour
	q.scale_hp(hp)
	return q
func cue(kind,lane,_where,info):
	if lane==0 and kind==&"resonate":impacts.append(info.mask)
	if lane==0 and kind==&"shoot":strikes.append(1)

func run():
	if not OS.get_cmdline_user_args().has("--qin-cross"):
		quit(2)
		return
	var app=Stage.instantiate()
	root.add_child(app)
	app.set_process(false)
	app.set_process_input(false)
	app.ui.hide()
	app.audio.mix(.0,.76,.0)
	var sim=app.sim
	sim.pieces.clear()
	sim.pilots[0].pos=Vector2(400,710)
	var layer=CanvasLayer.new()
	layer.layer=104
	var g=Guide.new()
	root.add_child(layer)
	layer.add_child(g)
	g.targets=[dummy(sim,260,562,3,false),dummy(sim,540,562,2,true),dummy(sim,400,195,6,false)]
	sim.cue.connect(cue)
	var frames=0
	var previous=[]
	var actual=[]
	var ok=true
	app.holds[66]=true
	while sim.tick<364:
		if sim.tick==78:app.holds.clear()
		if sim.tick in FIRE:app.pending_shot[0]=true
		app._process(D.STEP+.0000000001)
		var t=sim.tick
		g.tick=t
		var hp=g.targets.map(func(o):return maxi(0,o.hp))
		hp.append(g.targets[1].armor)
		if previous!=hp:
			print("sample ",t," frame ",frames," hp ",hp)
			actual.append(hp.duplicate())
			previous=hp
		if t==131:ok=ok and strikes.is_empty() and actual.size()==1 and sim.pilots[0].qin_ringing.size()==2
		if (t<132 or t>=324) and t%2==1:continue
		g.veil=maxf(1.-smoothstep(.0,12.,t),smoothstep(345.,364.,t))
		g.queue_redraw()
		for i in (2 if t>=132 and t<176 else 1):
			await process_frame
			frames+=1
	var wanted=[[3,2,6,true],[2,2,6,false],[2,2,4,false],[1,1,4,false],[1,1,2,false],[0,0,2,false],[0,0,0,false]]
	ok=ok and actual==wanted and strikes.size()==3 and impacts==[1,3,1,3,1,3]
	print("Damage demonstration ",frames," frames ",ok)
	if not ok:push_error("unexpected live damage "+str(actual))
	sim.cue.disconnect(cue)
	layer.queue_free()
	app._close_game()
