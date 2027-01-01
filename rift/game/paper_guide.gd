extends RefCounted
## The bride's attendant is visual only. The orbit and handoff use the duel's
## tick so the two cameras, a replay and a reconnect see one gesture.
## All offsets are measured on the view plane. One unit is 100 lane pixels.
const PICKUP=19
const GLIDE=.0235
const LEAD=18
const SIZE=.63

# At 500 px/s the bride can move 117 px in the last 14 frames. Commit
# to a clear side while there's still time to bank, before raising the paper.
const RESERVE=212.
const TURN=14

static func _aim(p,step:int,side:float,lean:float):
	p.guide_start=p.guide_phase
	p.guide_turn=step-1
	var target=lean if side>0. else PI+lean
	# Take the shorter arc when interrupted. Alternate by half-turns in
	# open water; do not change direction because of a roundoff at PI.
	var delta=wrapf(target-p.guide_start,-PI,PI)
	if delta< -PI+.002:delta+=TAU
	p.guide_goal=p.guide_start+delta

static func advance(p,step:int,beat:int):
	if step<=0:
		p.guide_phase=wrapf(p.guide_phase+GLIDE,-PI,PI)
		return
	var first=beat-LEAD
	if step>first+2*beat:
		p.guide_phase+=GLIDE*(.28+.72*smoothstep(.0,19.,step-(first+2*beat)))
		return
	var release=PICKUP if step<=PICKUP else first+maxi(0,ceili((step-first)/float(beat)))*beat
	var start=0 if release==PICKUP else (PICKUP if release==first else release-beat)
	var lean=-.24 if release==PICKUP else .18
	var clear= -1. if p.pos.x<RESERVE else (1. if p.pos.x>800.-RESERVE else .0)
	if step==start+1:
		var side=1. if cos(p.guide_phase)>=.0 else -1.
		if release>first:side*=-1.
		if clear!=.0:side=clear
		_aim(p,step,side,lean)
	if step==release-TURN and clear!=.0 and cos(p.guide_goal)*clear<.0:
		_aim(p,step,clear,lean)
	var u=(step-p.guide_turn)/float(release-p.guide_turn)
	var turn=.16*u+.84*smoothstep(.09,.92,u)
	p.guide_phase=lerpf(p.guide_start,p.guide_goal,turn)
	# Near a wall the attendant swoops on the open side between throws.
	if release>first and absf(p.guide_start-p.guide_goal)<.03:
		p.guide_phase+=.69*sin(PI*u)*sin(PI*u)

# x gathers, y thrusts, z shows the stack before release, w catches the light.
static func gesture(age:float)->Vector4:
	var gather=smoothstep(-19.,-9.,age)*(1.-smoothstep(-9.,-3.,age))
	var lift=smoothstep(-7.,.0,age)*(1.-smoothstep(3.,16.,age))
	var paper=smoothstep(-16.,-8.,age) if age<.0 else .0
	return Vector4(gather,lift,paper,smoothstep(-19.,-3.,age)*(1.-smoothstep(2.,25.,age)))

static func toss_age(p,tick:int,beat:int)->float:
	var age:float=tick-p.paper_now.z if p.paper_now.w>0. else 999.
	if p.charging:
		var step=tick-int(p.focus_tick)
		var next=PICKUP if step<PICKUP else (floori((step+LEAD)/float(beat))+1)*beat-LEAD
		if next<=p.limit()*beat-LEAD and next-step<=PICKUP and age>=16.:
			age=step-next
	return age

static func action(p,tick:int,beat:int)->Vector4:
	return gesture(toss_age(p,tick,beat))

static func visibility(p,pose:Vector4)->float:
	if p.hp<=0:return .0
	var active=maxf(pose.w,smoothstep(.0,.16,p.charge))
	var dim=1.-smoothstep(.17,.62,p.stun)
	dim*=1.-.35*smoothstep(.38,.96,sin(p.guide_phase))
	dim*=1.-.66*(1.-smoothstep(1.3,1.95,p.blast_age))*(1.-active)
	return (.79+.21*active)*dim

static func centre(p,tick:int,pose:Vector4)->Vector3:
	var theta:float=p.guide_phase
	var back=sin(theta)
	var t=tick/60.+p.side*1.173
	var wide=cos(theta)
	var x=-wide*(.902+.048*sin(3.12*t))
	# Narrow the ellipse close to a bank. Rise along the wall rather than
	# spilling into the other lane or turning into a second hit marker.
	var bank=clampf(x,(19.-p.pos.x)*.01,(781.-p.pos.x)*.01)
	var squeeze=absf(x-bank)
	var y=-.053+.535*back+.056*sin(4.48*t-.8)+.032*sin(1.37*t+theta)
	y+=.168*pose.y-.104*pose.x
	y+=squeeze*(1.02-.51*back)
	# Dive low by the top edge so the paper has space to rise.
	var high=1.-smoothstep(143.,244.,p.pos.y)
	y=lerpf(y,-.545+.45*back-.26*squeeze+.15*pose.y,high)
	var top=(p.pos.y-104.)*.01-.29*SIZE*pose.y
	var bottom=(p.pos.y-855.)*.01
	y=clampf(y,bottom,top)
	return Vector3(bank,y,1.12-1.59*back)

# The same point drives both cuffs, the stack and the first free paper.
static func palms(phase:float,pose:Vector4)->Vector3:
	var turn=cos(phase)
	return Vector3(turn*(.068+.026*pose.x+.159*pose.y),-.014-.08*pose.x+.298*pose.y,.165+.058*pose.x-.039*pose.y)

static func release_pin(p,tick:int)->Vector2:
	var toss=gesture(.0)
	var tip=centre(p,tick,toss)+palms(p.guide_phase,toss)*SIZE
	return Vector2(tip.x,tip.y)

static func remember(p,tick:int,beat:int):
	# Local positions only. The pilot already owns a circular flight record.
	# This shorter history bends the smoke around her on skipped render frames.
	if p.guide_wake.size()>=19:p.guide_wake.pop_front()
	p.guide_wake.push_back(centre(p,tick,action(p,tick,beat)))
