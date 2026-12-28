extends RefCounted
## Articulated sword stroke shared by the stage, trail and hit wave.
## Position in stage units (one pixel on the plane of the shoulders).
## +Y is up. The positive Z axis runs toward the perspective lens.
const LENGTH=455.
const EYE=1530.
const SCALE=.955
const HIT=.9
const PROFILE_SIZE=257
const SWEEP_BEGIN=.810
const SWEEP_END=.942
const TRACE_HZ=2000.
static var edge_map:ImageTexture
static var sweep_x=PackedFloat32Array()
static var sweep_time_height=PackedVector2Array()
# Right arm in degrees. Camera-space forearm yaw, elevation and elbow
# plane, then elbow flexion, pronation and angle of the blade to the arm.
# The knuckles drive the hilt. The blade never rolls separately.
const UPPER=159.
const FORE=159.
const SHOULDER=Vector3(-117,22,0)
const WRIST=Vector3(0,-24,-38)
const CUT=[
	[0.000,Vector3(-9.7,12.4,10.1),Vector3(101.8,-25.7,77.2)],
	[0.240,Vector3(-12.1,14.0,13.6),Vector3(98.6,-31.7,76.8)],
	[0.402,Vector3(-19.5,29.3,16.3),Vector3(103.1,-38.7,78.4)],
	[0.560,Vector3(-34.2,49.6,9.9),Vector3(98.9,-44.4,79.1)],
	[0.658,Vector3(-32.9,49.9,0.8),Vector3(80.0,-42.8,79.7)],
	[0.711,Vector3(-17.5,29.9,20.7),Vector3(50.4,-45.2,57.0)],
	[0.756,Vector3(-17.7,8.6,48.5),Vector3(23.8,-47.1,34.9)],
	[0.785,Vector3(-19.3,2.1,70.9),Vector3(15.0,-44.4,32.0)],
	[0.812,Vector3(-20.0,-2.5,90.9),Vector3(13.2,-38.1,31.0)],
	[0.849,Vector3(-14.1,-5.0,109.9),Vector3(17.7,-22.8,33.1)],
	[0.876,Vector3(-8.4,-5.4,116.0),Vector3(21.3,-11.2,33.4)],
	[0.900,Vector3(-2.2,-6.0,115.9),Vector3(24.3,-2.5,34.5)],
	[0.925,Vector3(5.0,-7.1,112.1),Vector3(27.9,5.3,36.3)],
	[0.951,Vector3(13.4,-8.5,105.8),Vector3(32.1,12.3,38.5)],
	[0.998,Vector3(29.9,-11.4,92.5),Vector3(40.6,23.9,41.9)],
	[1.058,Vector3(52.9,-16.1,76.3),Vector3(51.2,36.1,45.5)],
	[1.178,Vector3(85.3,-18.9,57.1),Vector3(66.6,54.4,44.2)],
	[1.390,Vector3(89.6,-17.7,48.7),Vector3(86.6,61.4,48.0)],
	[1.800,Vector3(84.9,-15.6,47.9),Vector3(80.9,65.0,51.1)],
	[2.240,Vector3(83.8,-14.2,50.9),Vector3(81.8,65.0,52.0)],
]
# Seconds, torso yaw / pitch / bank, chest shift, off-hand at the wrist.
const TURN=[
	[.0,Vector3(.09,.04,-.035),Vector3(10,-50,-70),Vector3(136,-122,48)],
	[.35,Vector3(-.405,-.086,-.081),Vector3(6,-15,-16),Vector3(129,-71,178)],
	[0.650,Vector3(-0.744,-0.12,0.01),Vector3(3,24,-18),Vector3(63,-18,228)],
	[0.743,Vector3(-0.408,-0.041,-0.148),Vector3(10,47,7),Vector3(124,-31,213)],
	[0.820,Vector3(0.112,0.072,-0.239),Vector3(26,40,34),Vector3(207,-77,93)],
	[0.889,Vector3(0.51,0.15,-0.184),Vector3(41,1,51),Vector3(255,-162,-75)],
	[1.027,Vector3(1.127,0.235,-0.18),Vector3(57,-53,49),Vector3(189,-144,-220)],
	[1.206,Vector3(1.106,.181,-.147),Vector3(50,-40,31),Vector3(180,-123,-211)],
	[1.55,Vector3(.81,.096,-.08),Vector3(31,-19,27),Vector3(201,-111,-153)],
	[2.12,Vector3(.534,-.04,-.036),Vector3(15,18,-10),Vector3(202,-102,-113)]]
const LOOK=[
	[.0,Vector3(.06,.36,-.133)],[.357,Vector3(.03,.04,-.045)],
	[.635,Vector3(-.142,.116,.056)],[.777,Vector3(.041,.092,-.035)],
	[.89,Vector3(.32,.255,-.166)],[1.023,Vector3(.414,.388,-.233)],
	[1.27,Vector3(.321,.21,-.166)],[1.676,Vector3(.165,.025,-.07)],
	[2.2,Vector3(.067,-.079,.0)]]

static func phase(track:Array,t:float)->int:
	for i in range(track.size()-2,-1,-1):
		if t>=track[i][0]:return i
	return 0

static func bezier(track:Array,i:int,t:float,index:int)->Vector3:
	var l=track[maxi(0,i-1)]
	var a=track[i]
	var b=track[i+1]
	var r=track[mini(track.size()-1,i+2)]
	var dt:float=b[0]-a[0]
	var u=clampf((t-a[0])/dt,0.,1.)
	# Chord tangents account for the very short acceleration keys.
	var v0:Vector3=(b[index]-l[index])*(dt/(b[0]-l[0]))
	var v1:Vector3=(r[index]-a[index])*(dt/(r[0]-a[0]))
	return a[index].bezier_interpolate(a[index]+v0/3.,b[index]-v1/3.,b[index],u)

static func chest(t:float)->Transform3D:
	var i=phase(TURN,t)
	return Transform3D(pose(bezier(TURN,i,t,1)),bezier(TURN,i,t,2))

class SwordArm:
	var shoulder:Vector3
	var elbow:Vector3
	var wrist:Vector3
	var forearm:Transform3D
	var hand:Transform3D

static func sword_arm(t:float,torso:Transform3D)->SwordArm:
	var i=phase(CUT,t)
	var aim=bezier(CUT,i,t,1)*(PI/180.)
	var bend=bezier(CUT,i,t,2)*(PI/180.)
	# Local +Z runs down the forearm and +Y is the thumb side of a
	# neutral right fist. Pronation turns the palm in the elbow frame.
	var fore=Basis.from_euler(Vector3(-aim.y,aim.x,-aim.z),EULER_ORDER_YXZ)
	var rolled=fore*Basis(Vector3.BACK,-bend.y)
	var fist=rolled*Basis(Vector3.RIGHT,PI*.5-bend.z)
	var arm=SwordArm.new()
	arm.shoulder=torso*SHOULDER
	arm.elbow=arm.shoulder+fore*Vector3(0.,-sin(bend.x),cos(bend.x))*UPPER
	arm.wrist=arm.elbow+fore.z*FORE
	arm.forearm=Transform3D(rolled,arm.wrist)
	arm.hand=Transform3D(fist,arm.wrist-fist*WRIST)
	return arm

static func grip(t:float)->Transform3D:
	return sword_arm(t,chest(t)).hand

static func pose(a:Vector3)->Basis:
	return Basis(Vector3.BACK,a.z)*Basis(Vector3.UP,a.x)*Basis(Vector3.RIGHT,a.y)

static func project(pt:Vector3)->Vector2:
	return Vector2(400,450)+Vector2(pt.x,-pt.y)*(EYE*SCALE/(EYE-pt.z*SCALE))

static func elbow(a:Vector3,b:Vector3,pole:Vector3)->Vector3:
	var d=a.distance_to(b)
	var normal=pole.slide(a.direction_to(b)).normalized()
	var side=sqrt(maxf(0.,159.*159.-.25*d*d))
	return a.lerp(b,.5)+normal*side

# Trace the monotone part of the stroke once, at half-millisecond intervals.
# The wave and each impact spark can then invert the projection without
# posing the whole arm again for every enemy on the clear frame.
static func passage(x:float)->Vector2:
	if sweep_x.is_empty():
		for tick in range(roundi(SWEEP_BEGIN*TRACE_HZ),roundi(SWEEP_END*TRACE_HZ)+1):
			var t=tick/TRACE_HZ
			var point=project(grip(t)*(Vector3.UP*LENGTH))
			sweep_x.append(point.x)
			sweep_time_height.append(Vector2(t,point.y))
	var i=clampi(sweep_x.bsearch(x),1,sweep_x.size()-1)
	var f=clampf(inverse_lerp(sweep_x[i-1],sweep_x[i],x),0.,1.)
	return sweep_time_height[i-1].lerp(sweep_time_height[i],f)

static func profile()->ImageTexture:
	if not edge_map:
		var image=Image.create(PROFILE_SIZE,1,false,Image.FORMAT_RGBAF)
		var curve=PackedVector2Array()
		var step=800./float(PROFILE_SIZE-1)
		for i in PROFILE_SIZE+2:curve.append(passage((i-1)*step))
		for i in PROFILE_SIZE:
			var p=curve[i+1]
			var slope=(curve[i+2]-curve[i])/(2.*step)
			image.set_pixel(i,0,Color(p.x,p.y,slope.y,slope.x))
		edge_map=ImageTexture.create_from_image(image)
	return edge_map
