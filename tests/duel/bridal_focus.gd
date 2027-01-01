extends SceneTree
## Inspect the same shoulder / veil marks in the duel, the 3D actor
## and the phone stream. A tossed paper sheet is not a completed tier.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Board=preload("res://rift/network/board.gd")
const Battle=preload("res://rift/presentation/battle.gd")
const HOLD={"fire":false,"hold":true}
const STILL={"fire":false}
var checks=0
var errors=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<7:printerr("FAIL ",label)

func _initialize():run.call_deferred()

func inspect(s,world,side:int,rank:int):
	var p=s.pilots[side]
	var marks=p.bridal_lights(s.tick)
	var focus=world.bridal_lights[side]
	check(marks.size()==rank and p.tier==rank,"one persistent wick per completed tier")
	check(focus.visible==(rank!=0),"no residual flame after interruption")
	var robe=world.actors[side].face.material_override.get_shader_parameter("held_souls")
	var parasol=world.actors[side].canopy.material_override.get_shader_parameter("held_souls")
	check(robe==parasol and absf(robe.x-rank/3.)<.001,"matching sleeve and parasol")
	check(robe.y==float(rank>0 and rank==p.limit()),"finish accent at actual energy limit")
	var packet=Board.snapshot(s,true).me.get("wicks",[]) if side==1 else []
	if side==1:check(packet.size()==marks.size(),"correct LAN count")
	for i in 3:
		var wick=focus.wicks[i]
		check(wick.visible==(i<rank),"wick visibility")
		if i>=rank or i>=marks.size():continue
		var point=marks[i]
		var offset=Vector2(point.x,point.y)
		check(Vector2(wick.position.x,-wick.position.y).distance_to(offset*.01)<.0001,"3D anchor")
		check(offset.length()>=34. and Rect2(15.,101.,770.,732.).has_point(p.pos+offset),"safe core and walls")
		if side==1 and i<packet.size():
			check(packet[i]==[roundi(point.x),roundi(point.y),roundi(point.z*100.),roundi(point.w*100.)],"LAN anchor")
		if s.tick==p.tier_tick and i==rank-1:check(point.w>.99,"same tick as chime")
		for j in i:
			check(offset.distance_to(Vector2(marks[j].x,marks[j].y))>34.,"separate silhouettes")

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	var s=D.new(R.BRIDE,R.BRIDE,1,484)
	s.waves=false
	s.pilots[0].energy=0
	s.pilots[1].energy=30
	var world=Battle.new(s,1)
	root.add_child(world)
	var interval=roundi(R.CHARGE[R.BRIDE]/D.STEP)
	var edges=[Vector2(46.,143.),Vector2(754.,143.),Vector2(46.,825.),Vector2(754.,825.),Vector2(400.,575.)]
	for t in range(1,387):
		s.pilots[1].pos=edges[t%5] if t>=interval*3 else Vector2(371.,612.)
		s.advance([HOLD,HOLD])
		world.present(D.STEP)
		inspect(s,world,0,mini(1,floori(t/float(interval))))
		inspect(s,world,1,mini(3,floori(t/float(interval))))
		if t%90==0:await process_frame
	s._hurt(s.pilots[1],1,D.FOE)
	s.advance([STILL,HOLD])
	world.present(D.STEP)
	inspect(s,world,0,0)
	inspect(s,world,1,0)
	check(s.pilots[1].stun>0. and s.pilots[0].casts==1,"interruption and voluntary release are distinct")
	s.pilots[1].energy=20
	for t in 284:s.advance([STILL,HOLD])
	world.present(D.STEP)
	inspect(s,world,1,2)
	check(D.Pilot.new(1,R.SEAL).bridal_lights(99).is_empty(),"no mark on other heroes")
	world.free()
	await process_frame
	print("Bridal focus ",checks," checks, ",errors," failures")
	quit(int(errors>0))
