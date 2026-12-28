extends RefCounted
## A perspective pass beneath the orthographic combat plane. Coordinates in
## the painting are already foreshortened at 45 degrees. Lifting a prop by h
## subtracts h from its screen row and brings it h closer to the lens.
## Keep both directions in sync with valley.gdshaderinc and the prop shaders.
const Terrain=preload("res://rift/stages/terrain.gd")
const PIVOT=Vector2(400.,510.)
const STRIP=850.
const WIDTH=896.
# Basalt uses two adjacent aerial plates, each with 1/8 overlap.
const BASALT_HEIGHT=1344.
const BASALT_RUN=1176.
const HEIGHT=1041.6666667
const HISTORY=108
var level:int
var side:int
var offset:float
var phase:float
var view=Vector4.ZERO # distance, fixed heading, scale at the pivot, curvature
var bend=Vector4.ZERO # reciprocal focal length, projected slope, phase, valley centre
var wind=.0
var lean=.0
var climb=.0
var altitude=.76
var zoom=1.
var section:Vector2
var pitch=Vector2.ONE
var active=false
var touring=false
var previous=Vector4.ZERO
var previous_point=Vector2.ZERO
var hull=Rect2()
var soft=false
var turn=.0
var clock=.0
var gain=1.
var count=0
var step=0
var footprint=Vector2.ZERO
var rider=Vector2.ZERO
var track=PackedVector2Array()
var distance=PackedFloat32Array()
var force=PackedFloat32Array()
var wet=PackedFloat32Array()
var activity=Vector4.ZERO # passing air, water, nearby prop, dry ground
var reflection=Vector4.ZERO
var lights=PackedVector3Array() # projected lamp positions and strengths

func _init(stage:int,lane:int):
	level=stage
	side=lane
	section=Terrain.SECTIONS[level]
	offset=[83.,194.,65.,342.][level]
	phase=stage*1.7
	track.resize(HISTORY)
	distance.resize(HISTORY)
	force.resize(HISTORY)
	wet.resize(HISTORY)

func _axis(d:float)->float:
	return 130.*sin(d*.0046+phase)+39.*sin(d*.0079+phase*1.81)

func _orient(d:float,h:float=altitude):
	# As the camera follows the flight arc, its distance to the pilot stays
	# fixed. Only the ground recedes. Both distances are measured along the
	# viewing ray. No part of this calculation depends on steering or aim.
	var high=clampf((h-.035)/.93,.0,1.)
	var low_scale=1.51 if touring else 1.445
	var focal=1250. if touring else 2310.
	var inverse=lerpf(1./low_scale,1./(.944 if touring else 1.045),high)
	var slope=lerpf(.715 if touring else .858,1.245 if touring else 1.175,high)
	if soft:
		inverse=lerpf(1./1.13,inverse,.214)
		slope=lerpf(1.,slope,.24)
		focal*=1.56
	pitch=Vector2(slope,sqrt(2.-slope*slope))
	view=Vector4(d,.0,1./inverse,[.278,.116,.205,.238][level])
	bend=Vector4(1./focal,slope,phase,-28. if level==1 else .0)

func line(row:float)->float:
	return _axis(view.x-row)*view.w+bend.w

func scale_at(row:float,height:=.0)->float:
	return view.z/maxf(.29,1.-(row*pitch.y+height*pitch.x)*view.z*bend.x)

# 3D props are rigid and gravity stays vertical. Their feet sit on the bank,
# while only the texture, wake and debris follow the arc between the feet.
func space(x:float,row:float,height:float)->Vector2:
	return PIVOT+Vector2(x,pitch.x*row-pitch.y*height)*scale_at(row,height)

func project(pt:Vector2,layer:=1.,height:=.0)->Vector2:
	var row=pt.y+view.x*layer
	var spot=Terrain.bank(pt.x+line(row),section)
	return space(spot.x,row,height+spot.y*Terrain.COS45)

# Ray against the matching flat bed or circular wall. The smaller root is
# written in rationalized form so the transition at the waterline is smooth.
func ground(screen:Vector2,height:=.0)->Vector2:
	var delta=screen-PIVOT
	var denominator=pitch.x+pitch.y*delta.y*bend.x
	var x=delta.x*(pitch.x/view.z-2.*height*bend.x)/denominator
	var run=absf(x)-section.x
	if run>.0:
		var b=absf(delta.x)*sqrt(2.)*bend.x/denominator
		var r=section.y
		var root=sqrt(maxf(.0,r*r+2.*r*run*b-run*run))
		var lift=run*run/(r+run*b+root)
		x=signf(delta.x)*(section.x+r*atan2(run-lift*b,r-lift))
		height+=lift*Terrain.COS45
	var row=(delta.y/view.z+height*(pitch.y-delta.y*pitch.x*bend.x))/denominator
	return Vector2(x-line(row),row-view.x)

# Bring a rigid model on the hit plane into the viewing direction of
# its own ray. This changes the visible faces, never the model's size
# or the screen position of the point it rotates around.
const VIEW=Vector3(.0,.70710678119,.70710678119)
const UP=Vector3(.0,.70710678119,-.70710678119)
func attitude(at:Vector2)->Basis:
	if gain<=.0:return Basis.IDENTITY
	var delta=(at-PIVOT)*bend.x
	var off_axis=(VIEW-Vector3.RIGHT*delta.x+UP*delta.y).normalized()
	var pitch_change=Basis(Vector3.RIGHT,atan2(pitch.x,pitch.y)-PI*.25)
	var full=Basis(Quaternion(off_axis,VIEW))*pitch_change
	return full if gain>=1. else Basis.IDENTITY.slerp(full,gain)

# Project the brightest nearby lantern into the same light plane used
# by combat. This only supplies a material parameter, never a hit volume.
func lamplight(center:Vector2,energy:float):
	if not active or soft:return
	var brightness=gain*energy*(1.-smoothstep(.09,.831,altitude))
	if brightness<.001:return
	if not touring and center.x> -178. and center.x<978. and center.y> -231. and center.y<1121.:
		lights.append(Vector3(center.x,center.y,brightness))
	var dist=center.distance_squared_to(rider-Vector2(0.,21.))
	if dist>42436.:return
	var level=(1.-smoothstep(1296.,42436.,dist))*brightness
	if level>reflection.w:
		reflection=Vector4((center.x+800.*side-800.)*.01,(450.-center.y)*.01,.0,level)

# Weighted direction and strength of warm light on a passing mask.
func light_at(point:Vector2)->Vector3:
	var glow=Vector3.ZERO
	for lamp in lights:
		var delta=Vector2(lamp.x-point.x,point.y-lamp.y)
		var d=delta.length_squared()
		if d>31684.:continue
		var value=lamp.z*(1.-smoothstep(169.,31684.,d))
		glow+=value*Vector3(delta.x,delta.y,41.).normalized()
	return glow.limit_length(1.)

func _shadow(pos:Vector2,f:Vector4)->Vector2:
	# The rider draws away from their shadow on a rising arc.
	return pos+Vector2(-f.y*15.+f.w*21.,56.+132.*f.w+(9. if touring else .0))

func terrain(pt:Vector2)->Vector2:
	if level==3:
		return Vector2(.5+pt.x/WIDTH,fposmod(pt.y+offset+PIVOT.y,BASALT_RUN)/BASALT_HEIGHT)
	return Vector2(.5+pt.x/WIDTH,fposmod(pt.y+offset+PIVOT.y,STRIP)/HEIGHT)

func over_crater(pt:Vector2)->float:
	if level!=3:return .0
	var y=fposmod(pt.y+offset+PIVOT.y,2.*BASALT_RUN)
	var u=(y-BASALT_RUN)/BASALT_HEIGHT
	var x=absf(terrain(pt).x-.5)
	return smoothstep(.117,.213,u)*(1.-smoothstep(.738,.849,u))*(1.-smoothstep(.164,.384,x))

# The survey is much longer than one painted plate. Footprints, displaced
# spray and the surface shader all use unwrapped terrain coordinates.
const River=preload("res://rift/stages/river.gd")
static func channel(pt:Vector2)->float:
	return River.wet(pt)

static func banks()->ImageTexture:
	return River.texture()


func sample(p,tick:int,reduced:bool,hidden:bool,curtain:float):
	var delta=tick-step
	var held=count
	var refresh=delta<0 or delta>=HISTORY or reduced!=soft or held==0
	soft=reduced
	active=not hidden and tick>0 and p.hp>0
	step=tick
	clock=tick/60.
	gain=(1.-curtain)*float(active)
	activity=Vector4.ZERO
	reflection=Vector4.ZERO
	lights.clear()
	var f:Vector4=p.course
	altitude=f.w
	wind=clampf(.32+.622*f.z+.064*absf(f.y),.0,1.)
	turn=f.y
	count=mini(p.bearings.size(),HISTORY) if active else 0
	# Reuse samples that are already in world coordinates. Seeking,
	# changing quality or replacing a pilot rebuilds from the same ring.
	if not refresh and delta<count:
		var idx=p.at_age(delta)
		refresh=previous!=p.bearings[idx] or previous_point!=p.track[idx] or held+delta<count
	else:refresh=true
	if refresh:delta=count
	elif delta>0:
		for i in range(count-1,delta-1,-1):
			track[i]=track[i-delta]
			distance[i]=distance[i-delta]
			force[i]=force[i-delta]
			wet[i]=wet[i-delta]
	previous=p.course
	previous_point=p.pos
	for i in delta:
		var k=p.at_age(i)
		var then:Vector4=p.bearings[k]
		_orient(then.x,then.w)
		var foot=_shadow(p.track[k],then)
		var stone=ground(foot)
		track[i]=stone
		distance[i]=then.x
		force[i]=(1.-smoothstep(.10,.664,then.w))*clampf(.85+.29*then.z+.26*absf(then.y),.35,1.2)
		if level==1:wet[i]=channel(stone)
	_orient(f.x,f.w)
	zoom=view.z
	rider=p.pos
	footprint=_shadow(p.pos,f)
	if count>0:
		hull=Rect2(track[0],Vector2.ZERO)
		for i in range(0,count,3):hull=hull.expand(track[i])
	var slope=(line(32.)-line(-100.))/132.
	lean=clampf(-.56*slope+.044*f.y,-.126,.126)*gain
	climb=.0
	if count>=7:
		climb=clampf((altitude-p.bearings[p.at_age(6)].w)*8.6,-1.,1.)*gain
	if active:
		activity.x=wind*gain
		if level==1:activity.y=wet[0]*force[0]*gain
		activity.w=force[0]*gain*(1.-wet[0])

# Ground litter is very light. Sample the passing eddy over half a second,
# without evaluating the long oscillation used for a hanging lantern.
func leaf_gust(anchor:Vector2)->Vector2:
	if count<2 or not hull.grow(182.).has_point(anchor):return Vector2.ZERO
	var sway=.0
	var lift=.0
	for i in range(0,mini(38,count),6):
		var delta=anchor-track[i]
		var r2=delta.length_squared()
		if r2>29241.:continue
		var power=force[i]*(1.-smoothstep(64.,29241.,r2))
		lift=maxf(lift,power*(1.-i*.021))
		sway+=clampf(delta.x/49.,-1.,1.)*power*(.96-i*.023)
	return Vector2(sway*.267,lift)*gain*(.54 if soft else 1.)

# Signed damped response to a nearby airborne body. Integrate past
# pressure at the prop's OWN ground position. A pendulum keeps swinging
# when a pilot pulls away or reverses and cannot react across the split.
func gust(anchor:Vector2,layer:float,radius:float,edge:float,velocity=Vector2.ZERO)->Vector2:
	if count<2 or gain<.001:return Vector2.ZERO
	if layer==1. and not hull.grow(radius+29.).has_point(anchor):return Vector2.ZERO
	var angle=.0
	var blast=.0
	for i in range(0,count,3):
		var gap=anchor-track[i]-velocity*(i/60.)
		# Compensate for the prop's faster layer at the instant of contact.
		gap.y+=(layer-1.)*distance[i]+28.
		var r2=gap.x*gap.x+gap.y*gap.y*1.35
		if r2>=radius*radius:continue
		var u=i/60.
		var push=(.085+.915*force[i])*(1.-smoothstep(.0,radius*radius,r2))
		var toward=clampf((gap.x-15.*edge)/82.,-1.,1.)
		angle+=toward*push*exp(-2.46*u)*sin(9.31*u)*.277
		blast=maxf(blast,push*exp(-2.71*u))
	return Vector2(clampf(angle,-1.,1.),blast)*gain*(.54 if soft else 1.)
