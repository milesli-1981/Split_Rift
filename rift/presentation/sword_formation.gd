extends Node3D
## Three blades fire up this lane. At rank three the two outriders
## pass directly to their matching cross-field projectiles.
const Duel=preload("res://rift/game/duel.gd")
const Blade=preload("res://rift/presentation/sword_focus.gd")
const F=preload("res://rift/presentation/form.gd")
const INK=preload("res://rift/presentation/sword_ink.gdshader")
const SHADE=preload("res://rift/presentation/sword_shade.gdshader")
static var brush:ShaderMaterial
static var relic:ShaderMaterial
const FACE=Blade.FACE
const SPAN=Blade.FIRST
const DELAY=Blade.DELAY
var blades=[]
var rifts=[]
var echoes=[]
var centers=PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])

func _init():
	if not brush:
		brush=ShaderMaterial.new()
		brush.shader=INK
		brush.render_priority=-7
		relic=ShaderMaterial.new()
		relic.shader=SHADE
	for j in 3:
		var blade=Blade.new()
		add_child(blade)
		blades.append(blade)
	for j in 2:
		var cut=F.put(self,F.primitive("quad"),brush,Vector3.ZERO)
		cut.hide()
		var echo=Blade.new()
		echo.steel.material_override=relic
		add_child(echo)
		rifts.append(cut)
		echoes.append(echo)

func follow(p,tick:int,depth:float,low:bool):
	if not p.charging and not p.cast_level:
		for blade in blades:blade.hide()
		for n in rifts:n.hide()
		for n in echoes:n.hide()
		return
	var age=p.held_time(tick)
	var state=p.sword_pose(tick)
	var tier=int(state.y)
	var elapsed=maxf(.0,state.z)
	var align=.0 if p.charging else smoothstep(.0,DELAY,p.cast_age)
	var opening=smoothstep(1.67,1.996,state.x)
	var summit=smoothstep(2.66,2.998,state.x)
	var flash=(1.-smoothstep(.026,.225,elapsed)) if tier>=2 else .0
	var margin=minf(p.pos.x,800.-p.pos.x)
	var narrow=1.-smoothstep(46.,156.,margin)
	var move=signf(400.-p.pos.x)*.76*narrow
	var squeeze=1.-.37*narrow
	var headroom=smoothstep(143.,245.,p.pos.y)
	var height=.645+.355*headroom
	var center_y=lerpf(.372,.0,headroom)
	for j in 3:
		var slot=1-j
		var pos=Blade.orbit(age,j,low)
		pos-=FACE.y*(.137*(1.-headroom))
		pos.x=pos.x*(1.-.43*narrow)+signf(400.-p.pos.x)*.302*narrow
		if opening>.0:
			var drift=sin(age*3.69+j*1.97)
			var x=lerpf(1.026+.042*drift,.601+.022*drift,summit)*slot
			var y=lerpf(.98 if not slot else .105,1.081 if not slot else .783,summit)
			y=(y+.048*drift)*height-center_y
			y+=.141*headroom*summit
			var fixed=FACE*Vector3(x*squeeze+move,y,-.228-.19*summit)
			pos=pos.lerp(fixed,opening)
		centers[j]=pos
	for j in 3:
		var item=blades[j]
		item.visible=age>.017*j
		if not item.visible:continue
		var a=Blade.angle(age,j,low)
		var growth=Blade.growth(age,j)
		var slot=1-j
		var pose=centers[j]
		var tilt=lerpf(-.25,.316,summit)*slot+.042*sin(4.1*age+2.*j)
		var pitch=lerpf(.27*cos(a)-.91*sin(a),tilt,opening)
		var size=lerpf(.855 if slot else .778,1.01 if slot else 1.29,summit)*height
		var span=lerpf(.095+.556*growth,size,opening)
		var width=lerpf(.025+.070*sqrt(growth),.108+.017*summit,opening)
		if not p.charging:
			# Sort the current lateral positions, even mid-transition at a bank.
			var lane=-1
			for k in 3:
				if centers[k].x<pose.x or (centers[k].x==pose.x and k<j):lane+=1
			var dx=Duel.sword_x(p,lane)-p.pos.x
			var target=Vector3(.01*dx,.22-depth,-.33*sqrt(2.)+.22-depth)
			pose=pose.lerp(target,align)
			span=lerpf(span,.42,align)
			width=lerpf(width,.073,align)
			pitch*=1.-align
		item.point(age,j,pose,pitch,span,width,align,low,flash)
	var fold=1.-smoothstep(.0,.97,align)
	for k in 2:
		var s=k*2-1
		var cut=rifts[k]
		var echo=echoes[k]
		cut.visible=tier==2 and fold>.015
		echo.visible=tier==3
		if cut.visible:
			var drift=.042*sin(3.69*age+(0 if k else 3.94))
			var angle=.32*s+.035*cos(4.42*age+k*1.35)
			var lift=.77+.23*smoothstep(.0,.097,elapsed)
			cut.position=FACE*Vector3((1.026+drift)*s*squeeze+move,(.103+drift)*height-center_y,-.53)
			cut.basis=FACE*Basis(Vector3.BACK,PI*.5+angle)
			var width=(1.12+.097*sin(age*4.8+k*1.35))*(1.-.65*summit)
			cut.scale=Vector3(1.93*height*lift,width*squeeze,1.)*fold
			cut.set_instance_shader_parameter("stroke",Vector4(age,s,flash,float(low)))
		if echo.visible:
			var lift=.48+.52*smoothstep(.0,.142,elapsed)
			var x=(.834+.261*lift+.019*sin(3.2*age+k))*s
			var y=(.351+.043*cos(age*3.82+2.31*k))*height-center_y
			var pose=FACE*Vector3(x*squeeze+move,y,-.395)
			var tilt=s*(.764+.04*sin(3.88*age+k))
			var span=.932*height*lift
			var width=.091
			# Condense the two silhouettes into the same steel as the pursuit.
			echo.steel.material_override=relic if p.charging else blades[0].steel.material_override
			if not p.charging:
				var path=Duel.sword_entry(p.pos,s)
				var to=Vector3((path.x-p.pos.x)*.01,1.69-depth,(path.y-p.pos.y)*.01414213562+1.69-depth)
				pose=pose.lerp(to,align)
				tilt=lerpf(tilt,Vector2.UP.angle_to(Vector2(path.z,path.w)),align)
				span=lerpf(span,Duel.ENTRY_LEN*.01,align)
				width=lerpf(width,.144,align)
			echo.point(age,3+k,pose,tilt,span,width,align,low,flash)
