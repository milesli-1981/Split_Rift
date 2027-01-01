extends Node
## A second presentation of the real duel. JavaScript only sends commands and
## draws snapshots. Network clients and the native game use this same clock.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Board=preload("res://rift/network/board.gd")
const Bot=preload("res://rift/game/opponent.gd")
var api
var duel:D
var brain:Bot
var mode:String
var effects=[]
var dirty=false
var epoch=0
var hits=[0,0]

func _ready():
	api=JavaScriptBridge.get_interface("RiftWeb")
	var palette=[]
	for tone in R.COLORS:palette.append("#"+tone.to_html(false))
	var rites=[]
	for i in R.NAMES.size():rites.append(R.aspect_hint(i))
	api.boot(JSON.stringify({"names":R.NAMES,"salute":R.AFTER_WIN,"farewell":R.AFTER_LOSS,"timeLoss":R.AFTER_TIME,"keys":R.KEYS,"titles":R.TITLES,
		"skills":R.SKILLS,"tips":R.TIPS,"hint":R.ART_HINT,"bombs":R.BOMBS,
		"rites":rites,"bosses":R.BOSSES,"forge":R.FORGE_ARTS,"stages":R.STAGES,
		"levels":R.DIFFICULTIES,"palette":palette,"charge":R.CHARGE,
		"contact":D.CONTACT,"version":ProjectSettings.get_setting("application/config/version")}))

func _effect(kind:StringName,side:int,at:Vector2,info:Dictionary):
	if kind==&"hurt":hits[side]+=1
	var key=0
	for prop in ["style","hero","level","beat","hop","rank","note","chain","rally","amount"]:
		if info.has(prop):
			key=info[prop]
			break
	var event=[kind,side,roundi(at.x),roundi(at.y),key]
	if kind in [&"volley",&"prepare"] and key==5:event.append_array([info.get("note",0),info.get("beat",0)])
	if kind==&"summon":event.append(info.passive)
	effects.append(event)

func _start(args:Array):
	epoch+=1
	mode=str(args[4])
	var seed_=int(args[5])
	var level=clampi(int(args[3]),0,2)
	var left=clampi(int(args[1]),0,R.NAMES.size()-1)
	var right=R.FORGE if mode=="mirror" else clampi(int(args[2]),0,R.NAMES.size()-1)
	duel=D.new(left,right,level,seed_)
	brain=Bot.new(seed_+114,level)
	hits=[0,0]
	effects.clear()
	duel.cue.connect(_effect)
	if mode in ["practice","mirror"]:
		duel.practice=true
		duel.waves=false
		for p in duel.pilots:p.energy=30
		if mode=="mirror":duel.summon(duel.pilots[1])
		else:_dummies()
	dirty=true

func _dummies():
	# Keep the upper half populated but let a stationary player finish a full
	# charge. The dummy pieces are ordinary destructible, chainable spirits.
	var music=duel.pilots[0].hero==R.QIN
	var choir=[Vector2(165,186),Vector2(260,562),Vector2(400,236),Vector2(540,562),Vector2(635,186)]
	for j in (choir.size() if music else 7):
		var spot=choir[j] if music else Vector2(112.+96.*j,275.+62.*absf(j-3)*.5)
		if spot.distance_to(duel.pilots[0].pos)<130.:continue
		var occupied=false
		for q in duel.pieces:
			if q.kind==D.FOE and not q.dead and q.pos.distance_to(spot)<30.:
				occupied=true
				break
		if occupied:continue
		var spirit=duel.make(0,D.FOE,spot)
		spirit.scale_hp((1 if j==1 or j==3 else 2) if music else (5 if j==3 else 3))
		spirit.armor=music and j==3
		spirit.radius=20. if music else 22.
		spirit.variant=j%3
		spirit.life=12.
		spirit.velocity=Vector2.ZERO

func _command(data:Array,i:int):
	var bits=int(data[i+2])
	return {"move":Vector2(data[i],data[i+1]).limit_length(),"fire":bool(bits&1),
		"hold":bool(bits&2),"bomb":bool(bits&4),"shake":bool(bits&8)}

func _physics_process(_seconds):
	var payload=api.poll()
	if not payload:return
	var data=JSON.parse_string(payload)
	if not data is Array or data.is_empty():return
	match data[0]:
		"start":
			if data.size()==6:_start(data)
			return
		"stop":
			duel=null
			brain=null
			effects.clear()
			dirty=false
			return
		"play":
			if not duel or duel.outcome>=0 or data.size()!=8:return
		_:return
	var cmd=_command(data,1)
	var rival
	match mode:
		"pair":rival=_command(data,4)
		"mirror":
			if duel.tick>0 and duel.tick%648==0:duel.summon(duel.pilots[1])
			rival={"fire":false}
		"practice":
			if duel.tick>0 and duel.tick%(288 if duel.pilots[0].hero==R.QIN else 200)==0:_dummies()
			var p=duel.pilots[0]
			var rank=clampi(int(data[7]),0,3)
			# Use the actual release pose, cooldown and casting delay, including
			# the two EX escorts. The shortcut fills only the practice meter.
			if rank>0 and p.cooldown<=0. and p.stun<=0. and not p.guarded():
				p.charging=true
				p.focus_origin=p.pos
				p.charge=rank*R.CHARGE[p.hero]
				p.tier=rank
				p.focus_tick=duel.tick-roundi(p.charge/D.STEP)
				if p.hero==R.QIN:p.qin_stops=[p.stop_at(0),p.stop_at(1)]
				cmd.hold=false
			var dx=400.+sin(duel.time*1.23)*235.-duel.pilots[1].pos.x
			rival={"move":Vector2(clampf(dx*.06,-1.,1.),.0),"fire":false}
		_:rival=brain.command(duel,duel.pilots[1])
	duel.advance([cmd,rival])
	dirty=true

func _process(_seconds):
	if not dirty or not duel:return
	var lanes=[]
	for side in 2:
		var s=Board.snapshot(duel,true,side)
		var p=duel.pilots[side]
		s.epoch=epoch
		s.me["move"]=[roundi(p.move.x*100.),roundi(p.move.y*100.)]
		s.me["recoil"]=roundi(1000.*p.recoil)
		s.me["swing"]=roundi(1000.*p.cast_age)
		s.me["focus"]=p.charging
		s.me["hits"]=hits[side]
		s.me["why"]=p.ko_by
		s.me["bosses"]=p.bosses
		lanes.append(s)
	api.frame(JSON.stringify([lanes,effects],"",false))
	effects.clear()
	dirty=false
