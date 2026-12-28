extends SceneTree
## Compare simulated positions, inputs, damage, RNG and the complete active
## projectile list before and after forward playback and nonmonotone seeks.
const D=preload("res://rift/game/duel.gd")
const Tape=preload("res://rift/game/tape.gd")
const AI=preload("res://rift/game/opponent.gd")
var errors=0
var count=0
var largest=.0
func _initialize():
	for h in 6:one(h)
	print("Replay snapshots ",count," errors ",errors," max seek ms ",largest)
	quit(1 if errors else 0)

func snapshot(s):
	var out=[s.tick,s.rng.state,s.outcome,s.ended_by,s.wave,s.next_wave,s.last_id]
	for p in s.pilots:
		out.append([p.pos,p.hp,p.energy,p.bombs,p.bombs_cast,p.best,p.returns,p.chain,p.tier,p.score,p.cast_age,p.casts,p.kills,p.stun,p.charge,p.sent,p.bosses,p.streak_depth,p.streak_bonus,p.best_depth,p.bonus_score,p.fire_timer,p.idle_fire])
	for q in s.pieces:
		out.append([q.uid,q.side,q.kind,q.owner,q.age,q.hp,q.start,q.pos,q.velocity,q.target,q.radius,q.step,q.variant,q.phase,q.hits.duplicate(),q.salvo.duplicate(true),q.chain,q.damage])
	return out

func same(sample,wanted,note):
	count+=1
	if sample!=wanted:
		errors+=1
		if errors<8:printerr("FAIL ",note," ",sample[0]," vs ",wanted[0]," state ",sample[1]," / ",wanted[1]," counts ",sample.size()," / ",wanted.size())

func one(h):
	var s=D.new(h,(h+1)%6,1,405+17*h)
	s.formation_start=[0,1,3,5,9,0][h]
	var a=AI.new(38+h,1)
	var b=AI.new(39+h,1)
	var tape=Tape.new(s)
	var data={0:snapshot(s)}
	while s.outcome<0 and s.tick<7201:
		var left=a.command(s,s.pilots[0])
		var right=b.command(s,s.pilots[1])
		if s.tick%7==0:right["shake"]=true
		tape.record(s,left,right,2.1+s.time)
		s.advance([left,right])
		if s.tick%41==0 or s.tick%120==0 or s.outcome>=0:data[s.tick]=snapshot(s)
	var fresh=D.new(h,(h+1)%6,1,s.sim_seed)
	tape.seek(fresh,0)
	same(snapshot(fresh),data[0],"initial")
	for frame in tape.length():
		tape.step(fresh)
		if data.has(frame+1):same(snapshot(fresh),data[frame+1],"linear")
	var points=data.keys()
	for i in points.size():
		var at=points[i/2] if i%2==0 else points[-1-i/2]
		var start=Time.get_ticks_usec()
		tape.seek(fresh,at)
		largest=maxf(largest,(Time.get_ticks_usec()-start)*.001)
		same(snapshot(fresh),data[at],"jump "+str(at))
	tape.seek(fresh,0)
	tape.seek(fresh,s.tick)
	same(snapshot(fresh),data[s.tick],"final")
	print("hero ",h," ticks ",s.tick," checkpoints ",tape.markers.size()," events ",tape.events.size()," schema ",tape.schema[0].size(),"/",tape.schema[1].size(),"/",tape.schema[2].size())
