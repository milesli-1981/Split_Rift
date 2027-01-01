extends RefCounted
## Shared input format. Quantize once, before either simulation sees it.
const GAME="split-rift"
const VERSION="split-rift/online/3"
const IDENTITY="split-rift-duel"
static func integer(n,high:int)->bool:
	return typeof(n) in [TYPE_INT,TYPE_FLOAT] and n>=0 and n<=high and n==floor(n)

static func pack(cmd:Dictionary)->Array:
	var v:Vector2=cmd.move.limit_length()
	return [roundi(v.x*1000),roundi(v.y*1000),int(cmd.hold)+2*int(cmd.fire)+4*int(cmd.bomb)+8*int(cmd.shake)]

static func valid(a)->bool:
	return a is Array and a.size()==3 and integer(a[2],15) and number(a[0]) and number(a[1])

static func number(n)->bool:
	return typeof(n) in [TYPE_INT,TYPE_FLOAT] and absf(n)<=1000 and n==floor(n)

static func unpack(a:Array)->Dictionary:
	var bits=int(a[2])
	return {"move":(Vector2(a[0],a[1])/1000.).limit_length(),"hold":bool(bits&1),"fire":bool(bits&2),"bomb":bool(bits&4),"shake":bool(bits&8)}

static func score(sim)->Array:
	var a=sim.pilots[0]
	var b=sim.pilots[1]
	return [sim.tick,sim.outcome,a.hp,b.hp,a.score,b.score,sim.last_id]

static func agrees(report,sim)->bool:
	var expected=score(sim)
	if not report is Array or report.size()!=expected.size():return false
	for i in expected.size():
		if report[i]!=expected[i]:return false
	return true
