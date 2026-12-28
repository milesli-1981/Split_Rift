extends RefCounted
## One bout, memory only. Commands are captured after all input mappings and
## AI decisions. Checkpoints include RNG and each weapon's hit registry.
## A replay does not ask the AI to make the same decisions a second time.
const D=preload("res://rift/game/duel.gd")
const GAP=15
const SPEEDS=[.25,.50,1.]
var moves=PackedVector2Array()
var flags=PackedByteArray()
var events=[]
var markers=[]
var schema=[]
var cursor=-1
var playing=true
var speed=2
var origin=0.

func _fields(obj,skip=[]):
	var fields=[]
	for prop in obj.get_property_list():
		if prop.usage&PROPERTY_USAGE_SCRIPT_VARIABLE and prop.name not in skip:
			fields.append(StringName(prop.name))
	return fields

func _init(game):
	schema=[_fields(game,["pieces","pilots","_pending","rng"]),_fields(game.pilots[0]),_fields(D.Piece.new(0,0,D.SHOT,Vector2.ZERO))]
	game.cue.connect(_mark)

func _mark(kind,side,pos,info):
	if kind in [&"hurt",&"summon",&"bomb",&"cast"]:
		if kind==&"summon":side=1-side
		events.append([length(),kind,side])

func _copy(value):
	return value.duplicate(true) if typeof(value) in [TYPE_ARRAY,TYPE_DICTIONARY] else value

func _take(obj,fields):
	var row=[]
	for key in fields:row.append(_copy(obj.get(key)))
	return row

func _put(obj,fields,values):
	for i in fields.size():obj.set(fields[i],_copy(values[i]))

func _save(game):
	var shots=[]
	for o in game.pieces:shots.append(_take(o,schema[2]))
	markers.append([game.tick,game.rng.state,_take(game,schema[0]),_take(game.pilots[0],schema[1]),_take(game.pilots[1],schema[1]),shots])

func _restore(game,snap):
	_put(game,schema[0],snap[2])
	game.rng.state=snap[1]
	for i in 2:_put(game.pilots[i],schema[1],snap[3+i])
	game.pieces.clear()
	game._pending.clear()
	for row in snap[5]:
		var item=D.Piece.new(0,0,D.SHOT,Vector2.ZERO)
		_put(item,schema[2],row)
		game.pieces.append(item)

func _bits(cmd):
	# Four bits per player. A replay uses the actual trigger state, even
	# when automatic fire was toggled in the middle of the recorded match.
	return int(cmd.get("hold",false))+2*int(cmd.get("bomb",false))+4*int(cmd.get("shake",false))+8*int(cmd.get("fire",true))

func record(game,a,b,clock):
	if game.tick==0:origin=clock
	if game.tick%GAP==0:_save(game)
	moves.append(a.get("move",Vector2.ZERO))
	moves.append(b.get("move",Vector2.ZERO))
	flags.append(_bits(a)+16*_bits(b))

func length():return flags.size()

func _cmd(idx,mask):
	return {"move":moves[idx],"hold":bool(mask&1),"bomb":bool(mask&2),"shake":bool(mask&4),"fire":bool(mask&8)}

func step(game):
	var at=game.tick
	if at>=length() or game.outcome>=0:
		playing=false
		return false
	var keys=flags[at]
	game.advance([_cmd(at*2,keys),_cmd(at*2+1,keys>>4)])
	if game.tick>=length() or game.outcome>=0:playing=false
	return true

func seek(game,dest):
	if markers.is_empty():return
	dest=clampi(dest,0,length())
	var idx=mini(dest/GAP,markers.size()-1)
	# A seek never replays skipped sounds or awards. Only forward playback
	# dispatches battle feedback to the presentation.
	game.set_block_signals(true)
	if game.tick>dest or game.tick<markers[idx][0] or cursor<0:_restore(game,markers[idx])
	while game.tick<dest and step(game):pass
	game.set_block_signals(false)
	cursor=game.tick
