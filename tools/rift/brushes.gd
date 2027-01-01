extends SceneTree
## Deterministic ink stamps for CanvasItem. White coverage masks are tinted
## by the UI and the character stage. Rebuild with --headless --script.
var rough=FastNoiseLite.new()
var pool=FastNoiseLite.new()
var rng=RandomNumberGenerator.new()
func _initialize():
	rng.seed=70019
	rough.seed=713
	rough.frequency=.105
	rough.fractal_octaves=4
	pool.seed=149
	pool.frequency=.023
	pool.fractal_octaves=3
	if not OS.get_cmdline_user_args().has("--talisman"):
		swipe(false)
		swipe(true)
		circle()
		seal()
	talisman()
	quit()

func save(stamp:Image,name_:String):
	var path="res://rift/ui/"+name_+".png"
	var err=stamp.save_png(path)
	if err!=OK:push_error(path)
	print(path," ",stamp.get_size()," save ",err)

func dot(im:Image,at:Vector2,r:float,tint:float):
	var radius=ceili(r*1.5)
	var w=rng.randf_range(.67,1.36)
	for y in range(maxi(0,int(at.y)-radius),mini(im.get_height(),int(at.y)+radius+1)):
		for x in range(maxi(0,int(at.x)-radius),mini(im.get_width(),int(at.x)+radius+1)):
			var offset=Vector2(x-at.x,y-at.y)
			offset.y*=w
			var k=1.-smoothstep(.58,1.2,offset.length()/r)
			if k>.001:
				im.set_pixel(x,y,Color(1,1,1,maxf(im.get_pixel(x,y).a,k*tint)))

func swipe(loaded:bool):
	var width=1024
	var height=212
	var im=Image.create(width,height,false,Image.FORMAT_RGBA8)
	im.fill(Color(1,1,1,0))
	for y in height:
		for x in width:
			var u=x/float(width)
			var q=y/float(height)-.5
			var fade=rough.get_noise_2d(x*.078,y*1.6+300)
			var grain=rough.get_noise_2d(x,y)
			var broad=pool.get_noise_2d(x,y*1.37)
			var belly=.352+.019*sin(u*5.)+.019*broad+.013*grain
			var tilt=.025*sin(PI*u)+(.049 if not loaded else .006)*(u-.5)+.006*fade
			var l=(q-tilt)/belly
			var edge=smoothstep(.64,1.09,absf(l))
			var fibre=rough.get_noise_2d(140*u,406*l)
			var shape=rough.get_noise_2d(13.*u,77.*l)
			var ls=.075+.048*l+.057*shape+.034*fade+.014*fibre
			var rs=.903-.015*l+.077*shape+.091*fade+.055*fibre
			if loaded:
				ls=.052-.022*l+.041*shape+.026*fade+.017*fibre
				rs=.943-.016*l+.043*shape+.045*fade+.021*fibre
			var open_=minf(u-ls,rs-u)+.009*grain
			var dry=smoothstep(.48,.98,u)*(.33 if loaded else .94)
			var fibre_edge=absf(l)+(.04+dry*.098)*fibre+.032*shape+.008*grain
			var brush=smoothstep(-.008,.019,open_)*(1.-smoothstep(.929,1.011,fibre_edge))
			var margin=smoothstep(-.054,.036,open_)*(1.-smoothstep(.88,1.09,fibre_edge))
			var opacity=clampf(.974+.097*broad+.053*grain+.082*fade+.044*fibre,.0,1.)
			var broken=(.16+.86*edge+.75*dry)*(1.-smoothstep(.012,.089,open_))+.49*edge+.39*dry
			var scratches=smoothstep(.097,.584,fibre+.22*grain+.10*shape)
			opacity*=1.-clampf(broken*scratches*1.6,.0,1.)
			opacity*=.99-.112*edge
			var k=maxf(brush*opacity,margin*(.29+.29*broad))
			k*=smoothstep(.0,.016,minf(u,1.-u))
			if k>.001:im.set_pixel(x,y,Color(1,1,1,k))
	for j in 76:
		var x=rng.randf_range(17,239) if j%2==0 else rng.randf_range(718,1012)
		var y=110.+rng.randf_range(51,97)*(-1 if j%4<2 else 1)
		dot(im,Vector2(x,y),rng.randf_range(.84,4.16),rng.randf_range(.39,.97))
	save(im,"wash" if loaded else "brush")

func circle():
	var im=Image.create(768,768,false,Image.FORMAT_RGBA8)
	im.fill(Color(1,1,1,0))
	for y in 768:
		for x in 768:
			var q=Vector2(x-383.5,y-383.5)
			var d=q.length()/318.
			if d<.64 or d>1.195:continue
			var a=wrapf(atan2(q.y,q.x)-2.32,.0,TAU)/TAU
			var pulse=sin(4.77*a+1.02)*.36+.64
			var wave=.025*sin(17.*a+.3)+.013*sin(41.*a+2.4)
			var radius=d+.022*sin(TAU*a)+wave+.007*rough.get_noise_2d(x,y)
			var line=rough.get_noise_2d(a*170,radius*1341)
			var edge=rough.get_noise_2d(a*128,radius*422)
			var grain=rough.get_noise_2d(x,y)
			var breadth=.028+.080*pulse+.041*edge
			var b=1.-smoothstep(.64,1.,absf((radius-1.+breadth*.24)/breadth)-.45*line)
			var cover=clampf(.59+.52*pulse+.5*line+.2*grain,.0,1.)
			cover*=smoothstep(-.028,.05,a+.025*edge)*(1.-smoothstep(.85,1.,a+.209*line))
			var sub=1.-smoothstep(.004,.012,absf(radius-1.098+.07*a-.004*line))
			var c=maxf(b*cover,sub*.6*smoothstep(.73,.19,a))
			if c>.001:im.set_pixel(x,y,Color(1,1,1,c))
	for i in 127:
		var ang=rng.randf_range(1.82,4.11)
		var rad=rng.randf_range(262.,372.)
		var sz=pow(rng.randf(),3.)*8.+1.
		dot(im,Vector2(384,384)+Vector2.from_angle(ang)*rad,sz,rng.randf_range(.31,.94))
	save(im,"orbit")

func seal():
	var im=Image.create(172,172,false,Image.FORMAT_RGBA8)
	im.fill(Color(1,1,1,0))
	for y in 172:
		for x in 172:
			var f=rough.get_noise_2d(x*1.73,y*1.73)
			var d=(Vector2(x-86,y-86).abs()-Vector2(70,70)).max(Vector2.ZERO).length()+3.68*f
			var c=(1.-smoothstep(9.4,11.,d))*(.91+f*.32)
			if d>2. and d<5.:c*=.08
			c*=1.-smoothstep(.45,.66,rough.get_noise_2d(x*5.9,y*5.9))
			if c>.001:im.set_pixel(x,y,Color(1,1,1,clampf(c,.0,1.)))
	save(im,"chop")


# The path on the paper is the same one the scribe draws in space.
const ScriptInk=preload("res://rift/presentation/thunder_script.gd")
func trace(im:Image,points:Array,width:float):
	for i in points.size()-1:
		var p=Vector2(points[i][0],points[i][1])
		var q=Vector2(points[i+1][0],points[i+1][1])
		var length=maxf(1.,p.distance_to(q))
		for j in ceili(length):
			var u=j/length
			var here=p.lerp(q,u)
			var end=float(i+u)/(points.size()-1.)
			var r=width*lerpf(points[i][2],points[i+1][2],u)
			r*=.93+.18*rough.get_noise_2d(here.x,here.y)
			dot(im,here,maxf(.38,r),.98-.06*end)

func loop(img,center:Vector2,radius:Vector2,start:float,end:float,weight:float):
	var curve=[]
	for j in 37:
		var p=center+Vector2.from_angle(lerpf(start,end,j/36.))*radius
		curve.append([p.x,p.y,.85+.19*sin(.34*j)])
	trace(img,curve,weight)

func talisman():
	var img=Image.create(160,384,false,Image.FORMAT_RGBA8)
	img.fill(Color(1.,1.,1.,0.))
	rng.seed=8726
	ScriptInk.prepare()
	var path=[]
	for pt in ScriptInk.paper:path.append([pt.x,pt.y,pt.z])
	trace(img,path,5.44)
	# Four rain drops, three descending hooks. Sun and moon flank the head.
	for x in [42,59,95,111]:
		var y=58-.041*(x-40.)
		trace(img,[[x-3,y,.46],[x+1,y+5,1.24],[x+2,y+12,.13]],3.38)
	for j in 3:
		var x=29+j*51
		var y=11 if j!=1 else 6
		trace(img,[[x-8,y,.23],[x-2,y+7,1.24],[x+10,y-2,.19]],2.86)
	loop(img,Vector2(29,100),Vector2(12,13),-.84,TAU-.59,2.73)
	dot(img,Vector2(29,100),3.9,.95)
	loop(img,Vector2(126,96),Vector2(15,16),-1.65,1.62,2.55)
	loop(img,Vector2(122,96),Vector2(9,16),-1.29,1.31,2.68)
	# Earlier Heaven trigrams. The low line of each trigram faces inward.
	var center=Vector2(81,141)
	var codes=[7,6,2,4,0,1,5,3]
	for i in 8:
		var normal=Vector2.from_angle(-PI*.5+i*TAU/8.)
		var along=normal.orthogonal()
		for j in 3:
			var mid=center+normal*(18.+j*4.8)
			var w=5.7+j*1.07
			var solid=codes[i]&(1<<j)
			for s in [-1.,1.]:
				var a=mid+along*w*s
				var b=mid+along*(.0 if solid else 2.4)*s
				trace(img,[[a.x,a.y,.88],[b.x,b.y,1.01]],1.72)
	for s in [-1,1]:
		var x=80+60*s
		trace(img,[[x-5*s,129,.12],[x+1*s,143,1.12],[x-12*s,166,.12]],3.2)
		trace(img,[[x-7*s,218,.21],[x-2*s,239,1.],[x-4*s,273,.14]],3.)
		trace(img,[[x-5*s,254,.18],[x-11*s,272,.87],[x-14*s,285,.1]],2.97)
		# Open the inverted flame at the foot and leave a little flying white.
		trace(img,[[80+48*s,291,.01],[80+24*s,309,1.1],[80+18*s,326,.11]],3.9)
		trace(img,[[80+61*s,302,.16],[80+48*s,318,.99],[80+32*s,319,.05]],3.03)
	# A small fictitious registration seal, apart from the wet line.
	trace(img,[[106,332,.6],[141,329,.9],[142,365,.86],[108,369,.94],[106,331,.75]],2.31)
	trace(img,[[113,339,.5],[135,336,.92],[135,346,.82],[114,348,.73],[115,360,.89],[136,358,.52]],1.95)
	trace(img,[[124,339,.52],[126,361,1.09]],1.83)
	save(img,"talisman")
