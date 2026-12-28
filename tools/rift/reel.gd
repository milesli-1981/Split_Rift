extends SceneTree
## Render the actual game choreography with Godot Movie Maker, at 30 fps.
## No saved game is touched. The studio and the duel use the same rigs.
const Study=preload("res://rift/presentation/study.gd")
const Sound=preload("res://rift/presentation/sound.gd")
const R=preload("res://rift/game/roster.gd")
const LENGTH=[386,386,114,114,114,114]
const REALM=[0,1,3,2,1,0]
var caption
var audio
var actor

class Card extends "res://rift/ui/ink.gd":
	var who=0
	var progress=0.
	var shot=0
	var cover=0.
	var tag=""
	func _draw():
		var x=73.
		grad(Rect2(0,0,513,900),Color(INK,.71),Color(INK,0))
		grad(Rect2(0,629,1600,271),Color(INK,0.),Color(INK,.59),true)
		grad(Rect2(0,0,1600,150),Color(INK,.62),Color(INK,.0),true)
		var c=R.COLORS[who].lerp(PAPER,.21)
		txt("S P L I T    R I F T",x,66,420,22,PAPER,0,latin,2)
		txt("裂 隙 斗 法",1155,67,374,30,PAPER,2,brush_font,2)
		rule(x,112,263,Color(BRASS,.67))
		var yy=698.
		var shift_=16.*(1.-smoothstep(.0,.113,progress))
		badge(x,yy-133,"招")
		txt("0"+str(who+1),x+59,yy-111,165,32,BRASS,0,latin,1)
		txt(R.NAMES[who],x-shift_,yy-17,491,67,PAPER,0,brush_font,4)
		txt(R.SKILLS[who],x,yy+73,419,35,c,0,brush_font,3)
		txt(tag,1106,804,423,25,PAPER,2,brush_font,3)
		rule(x,842,1456,Color(BRASS,.52))
		draw_line(Vector2(x,842),Vector2(x+1456*progress,842),BRASS,2,true)
		diamond(Vector2(x+1456*progress,842),5.,BRASS)
		if cover>0:draw_rect(Rect2(0,0,1600,900),Color(INK,cover))

func _initialize():go.call_deferred()

func go():
	var layer=CanvasLayer.new()
	root.add_child(layer)
	caption=Card.new(self)
	layer.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	audio=Sound.new()
	root.add_child(audio)
	audio.mix(.86,.75)
	var mix_state={"screen":"study","stage":0}
	for hero in 6:
		mix_state.stage=REALM[hero]
		actor=Study.new(REALM[hero],hero)
		root.add_child(actor)
		actor.clean=true
		actor.zoom=.97 if hero in [0,1] else 1.035
		caption.who=hero
		var last_take=-1
		var cast=false
		for frame in LENGTH[hero]:
			var seconds=frame/30.
			var progress=float(frame)/LENGTH[hero]
			var take=2
			var t=seconds
			var view=0
			var rad=.49+.27*sin(progress*PI)
			var dt=1./30.
			var tag=R.TITLES[hero]
			if hero in [0,1]:
				if frame<87:
					take=0
					rad=(.33 if hero==0 else -.45)+smoothstep(-.23,3.71,seconds)*(1.59 if hero==0 else 1.03)
					tag="待 机"
				elif frame<152:
					take=1
					t=(frame-87)/30.+.4
					view=3
					rad=PI
					tag="御 剑" if hero==0 else "凌 空"
				elif frame>=285:
					take=5
					t=(frame-285)/30.
					rad=(.064 if hero==0 else .84)+(.86 if hero==0 else -1.06)*smoothstep(-.31,3.84,t)
					tag="掸 袖" if hero==0 else "掩 面"
				else:
					t=(frame-152)/30.
					rad=(.79 if hero==0 else -.31)+.58*smoothstep(-.4,5.1,t)
					tag="出 剑" if hero==0 else "开 伞"
			if take!=last_take:
				actor.point(view)
				actor.select(take)
				last_take=take
			actor.orbit_offset=rad-actor.yaw
			actor.seek(t)
			audio.score.step(dt,mix_state,false)
			audio.preview_step(dt)
			if take==5 and frame==309:audio.sound("cloth",-1,-12,.92)
			if take==2 and not cast and t>=actor.marker:
				audio.audition(hero)
				cast=true
			if take==2 and absf(t-.46)<dt*.5:audio.sound("ready",-1,-11,.9)
			var crop=9.02+.48*sin(progress*PI)
			actor.stage.camera.size=crop
			actor.stage.camera.position.x=-.66
			actor.stage.backdrop.scale=Vector3(20.,1.,10.7)
			actor.stage.paper.set_shader_parameter("dim",.27)
			caption.tag=tag
			caption.progress=progress
			caption.cover=1.-smoothstep(0.,10.,float(mini(frame,LENGTH[hero]-1-frame)))
			caption.queue_redraw()
			if hero==5 and frame>83:audio.mix(.86*(113-frame)/30.,.64)
			await process_frame
		actor.free()
	audio.silence()
	for i in 6:await process_frame
	quit()
