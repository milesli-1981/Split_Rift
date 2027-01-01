extends RefCounted
## A single transient hint, owned by the menu. Never adds mouse or focus targets.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const HOVER_DELAY=.34
const TURN_DELAY=.68
const TURN_END=2.65
var target=""
var since=.0
var pad=false
var turned=false
var notes_until=.0

func clear():
	target=""
	notes_until=.0

func toggle_notes(now:float):
	target=""
	notes_until=.0 if notes_until>now else now+5.

func show_notes(app)->bool:
	return app.clock<notes_until and app.modal=="" and app.screen=="menu"

func visible_id(page)->String:
	var app=page.app
	var focus=page.keyboard!=""
	var id=page.keyboard if focus else page.hit_at(page.cursor)
	if app.turn_pointer!=-1 or app.fade>0. or (app.handset and not focus):
		id=""
	if id=="turn" and (turned or app.world.demo_age<R.CHARGE[app.choice()]+2.8):id=""
	if id!=target:
		target=id
		since=app.clock
	var age=app.clock-since
	if id=="turn":return id if age>=TURN_DELAY and age<TURN_END else ""
	return id if focus or age>=HOVER_DELAY else ""

func guard_text()->String:
	return "无敌 %s 秒，命中清场"%str(D.BOMB_TIME).trim_suffix(".0")

func note(who:int,bomb:bool)->String:
	return guard_text() if bomb else R.ART_HINT[who]

# The label describes the action. The gold key calls it from the menu,
# while any in-battle binding is explicitly named within the text.
func content(app,id:String)->Array:
	var second=app.mode==1 and app.selecting==1
	var who=app.choice()
	if id.begins_with("pick"):
		var index=int(id.right(1))
		return [R.NAMES[index],"左右" if pad else "A / D  ·  "+str(index+1)]
	if id.begins_with("mode"):
		var mode=int(id.right(1))
		var label="同屏双人，依次选角" if mode==1 else R.MODES[mode]
		return [label,"上下切换" if pad else "W / S"]
	match id:
		"turn":return ["拖动人物转身",""]
		"online":return ["快速匹配或凭房间码与好友斗法","" if pad else "F9"]
		"lan":return ["用手机加入同一局域网的对战","" if pad else "F6"]
		"lesson":return ["入门练习","" if pad else "F1"]
		"help":return ["玩法与操作","Y" if pad else "H"]
		"settings":return ["设置",""]
		"quit":return ["退出游戏","" if second else ("B" if pad else "Esc")]
		"load":return ["从上次的关卡继续","" if pad else "C"]
		"arts":return [R.DESC[who].trim_suffix("。"),"" if pad else "F7"]
		"bomb_card":
			var key="B" if pad else ("O" if second else "X")
			return ["实战按 "+key+"  "+guard_text(),"" if pad else "F3 演示"]
		"moves":return ["招式说明",""]
		"stage-","stage+":return ["切换战境","" if pad else "Q / E"]
		"demo":return ["原地试演蓄力动作","X" if pad else "空格"]
		"study":return ["慢放、转身与逐帧观招","LB" if pad else "V"]
		"flight":return ["自由试飞，沿途可换战境","" if pad else "F5"]
		"sword_focus":return ["依次演示三档蓄力剑招",""]
		"watch":return ["观看双方自动对战","" if pad else "G"]
		"start":
			if app.mode!=1:return []
			if pad:return ["方向键移动 · A 蓄力 · B 大招",""]
			return ["二号  IJKL 移动 · U 蓄力 · O 大招" if second else "一号  WASD 移动 · 空格蓄力 · X 大招","Enter"]
	return []
