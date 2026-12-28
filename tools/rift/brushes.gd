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


# Diagram of three storm peaks, a seal and the lightning stroke from
# Fighter.GLYPH. The same original artwork shows through the reverse.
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

func talisman():
	var img=Image.create(160,384,false,Image.FORMAT_RGBA8)
	img.fill(Color(1.,1.,1.,0.))
	rng.seed=8726
	for i in 3:
		var x=34+i*42
		var y=55-18*int(i==1)
		trace(img,[[x-18,y+7,.18],[x-6,y-4,1.],[x,y-15,.8],[x+14,y+6,.29]],5.4)
		trace(img,[[x+1,y-2,.7],[x-2,y+12,1.2],[x+4,y+19,.3]],3.6)
	trace(img,[[21,94,.6],[52,85,1.2],[126,76,1.],[107,95,.21]],7.)
	trace(img,[[78,58,.2],[82,79,.79],[69,102,1.2],[41,116,.7],[108,109,.42]],6.3)
	trace(img,[[103,94,.4],[85,113,1.1],[126,130,.52],[136,123,.071]],6.3)
	trace(img,[[42,137,.33],[75,132,1.2],[111,126,.6]],6.1)
	trace(img,[[34,150,.08],[42,155,.6],[112,141,1.08],[81,177,1.],[53,186,.49]],7.8)
	trace(img,[[50,190,.74],[115,180,1.],[70,217,1.13],[44,225,.33]],7.1)
	trace(img,[[108,155,.28],[95,183,1.4],[51,253,.74],[42,278,.1]],6.)
	trace(img,[[42,164,.2],[63,202,.68],[87,234,1.3],[118,266,1.05],[127,250,.078]],6.8)
	trace(img,[[121,213,.3],[96,236,1.],[47,252,.63],[31,241,.18]],6.2)
	trace(img,[[72,243,.4],[80,266,1.],[53,281,.71],[40,279,.42],[33,270,.8],[41,262,.31]],5.1)
	trace(img,[[82,251,.3],[87,266,1.1],[103,277,1.],[130,273,.28]],5.8)
	trace(img,[[86,241,.49],[71,292,1.23],[84,356,.41],[89,362,.04]],6.3)
	trace(img,[[47,309,.18],[113,297,.94],[107,342,.7],[47,347,1.],[45,308,.46]],4.)
	trace(img,[[47,329,1.1],[109,318,.52]],3.1)
	for d in [15,144]:
		trace(img,[[d,17,.21],[d,105,1.],[d,334,.49],[d,368,.64]],1.6)
	save(img,"talisman")
