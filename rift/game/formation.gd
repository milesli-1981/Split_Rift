extends RefCounted
## Each file follows its own clock. A killed leader, a stopped replay or a
## half-speed cast cannot pull a surviving follower off the shared trail.
const FIRST = 5
const FORK = 10
const FLANK = 11
const RATE = 260.
const FLANK_Y = 180.

static func flank_direction(span:float)->int:
	return -1 if span<0. else 1

static func bank(x_speed:float)->float:
	return .46*tanh(x_speed/332.)

# (arrival time at RATE, signed lateral spans from the entrance, height).
# The long steps open a file out. Shorter steps pack it back together while
# the head rounds a corner. Keep the fast changes above the player.
const PATHS = [
	# 月牙 — start down the sightline, bow out, cut across it, then peel off.
	[Vector3(0,0,50),Vector3(.29,0,112),Vector3(.65,.27,181),
	 Vector3(1.05,.78,235),Vector3(1.43,1,314),Vector3(1.8,.82,393),
	 Vector3(2.15,.40,447),Vector3(2.48,0,493),Vector3(3.16,-.83,619),
	 Vector3(3.84,-1.02,829),Vector3(4.4,-.96,1030)],
	# 雁回 — diagonal, hard climb back through the upper field, falling tail.
	[Vector3(0,0,50),Vector3(.55,.54,190),Vector3(1.18,1.31,363),
	 Vector3(1.62,1.72,414),Vector3(1.96,1.94,364),Vector3(2.29,1.88,283),
	 Vector3(2.67,1.59,258),Vector3(3.18,1.15,432),Vector3(3.72,.96,682),
	 Vector3(4.46,.90,1030)],
	# 盘涡 — travel around an empty eye, pass the incoming file, break out.
	[Vector3(0,0,50),Vector3(.48,.19,213),Vector3(1.02,.60,392),
	 Vector3(1.52,1.17,452),Vector3(1.98,1.66,393),Vector3(2.4,1.75,277),
	 Vector3(2.87,1.42,186),Vector3(3.31,.99,184),Vector3(3.76,.66,279),
	 Vector3(4.28,.54,514),Vector3(5.29,.69,1030)],
	# 合流 — a long oblique approach and a shared, nearly vertical run.
	[Vector3(0,0,50),Vector3(.6,.51,214),Vector3(1.22,.97,336),
	 Vector3(1.7,1.10,432),Vector3(2.21,1.07,540),Vector3(2.81,.84,732),
	 Vector3(3.51,.49,1030)],
	# 游龙 — wide crossing, drift along the crest, race to the other wall.
	[Vector3(0,0,50),Vector3(.43,.12,177),Vector3(1.16,1.20,248),
	 Vector3(1.66,1.82,222),Vector3(2.07,1.97,287),Vector3(2.41,1.74,370),
	 Vector3(3.26,.43,495),Vector3(3.79,.28,708),Vector3(4.42,.48,1030)],
	# 分燕 — alternate slots peel in opposite directions from one mouth.
	[Vector3(0,0,50),Vector3(.44,.36,183),Vector3(1.04,1.,262),
	 Vector3(1.48,.92,364),Vector3(2.04,.37,417),Vector3(2.38,.0,431),
	 Vector3(2.96,-.56,575),Vector3(3.83,-.85,1030)],
	# 横渡 — arrive from outside a lateral edge, sweep past the far bank.
	[Vector3(0,-.27,168),Vector3(.22,0,FLANK_Y),Vector3(.89,1.07,236),
	 Vector3(1.43,1.79,219),Vector3(1.89,2.08,279),Vector3(2.31,2.0,380),
	 Vector3(2.98,1.46,554),Vector3(3.88,1.19,1030)],
	# 探海 — dive deep, climb to one shoulder, then cut down the other side.
	[Vector3(0,0,50),Vector3(.61,.05,281),Vector3(1.13,.26,438),
	 Vector3(1.56,.63,461),Vector3(2.06,1.08,334),Vector3(2.52,1.51,298),
	 Vector3(2.93,1.84,394),Vector3(3.46,1.92,644),Vector3(4.29,1.81,1030)]
]

# The tuning panel allows very slow runs. Do not despawn a slow loop
# mid-turn just because the ordinary 15-second lifespan expired.
static func duration(style:int, speed:float)->float:
	return PATHS[style-FIRST][-1].x*RATE/speed

# Hermite interpolation with velocities in seconds, including at nonuniform
# joins. Position and tangent are from the same sample even on the first tick.
static func sample(q, age:float)->Vector4:
	var path:Array=PATHS[q.style-FIRST]
	var rate:float=q.flight_speed/RATE
	var t=maxf(.0,age*rate)
	var i=0
	while i<path.size()-2 and path[i+1].x<t:i+=1
	var a:Vector3=path[i]
	var b:Vector3=path[i+1]
	var prev:Vector3=path[maxi(0,i-1)]
	var next:Vector3=path[mini(path.size()-1,i+2)]
	var h=b.x-a.x
	var u=clampf((t-a.x)/h,.0,1.)
	var v0=(b-prev)*(h/(b.x-prev.x))
	var v1=(next-a)*(h/(next.x-a.x))
	var c=3.*(b-a)-2.*v0-v1
	var d=v0+v1-2.*(b-a)
	var p=a+u*(v0+u*(c+u*d))
	var velocity=(v0+u*(2.*c+3.*u*d))*(rate/h)
	var span:float=q.phase
	if q.style==FORK:
		# Over and under through the crossing. Smooth value and tangent at
		# both ends, including when the clock is dilated by an ultimate.
		if q.file_index%2:span=-span
		var lift=-87. if q.file_index%2 else 87.
		var u_cross=(t-2.38)/.97
		var bump=maxf(0.,1.-u_cross*u_cross)
		p.z+=lift*bump*bump
		velocity.z-=4.*lift*bump*u_cross*rate/.97
	var x:float=q.start.x+span*p.y
	# Allow an offscreen approach only before the lateral warning marker.
	if q.style!=FLANK or t>=.22:
		var inside=clampf(x,30.,770.)
		if inside!=x:velocity.y=0.
		x=inside
	return Vector4(x,p.z,span*velocity.y,velocity.z)
