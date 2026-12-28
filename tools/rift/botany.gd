extends SceneTree
## Original cutout pigments for the small, folded tips of 3D plants.
## Curves, paired petals and needle strokes are painted at bake time.
const OUT="res://rift/stages/botany.res"
var rng=RandomNumberGenerator.new()
var art=""
var origin=Vector2.ZERO

func _initialize():
	rng.seed=739361
	art='<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024">'
	_pine()
	origin=Vector2(512,0)
	_wisteria()
	origin=Vector2(0,512)
	_crab()
	origin=Vector2(512,512)
	_bamboo()
	art+="</svg>"
	var im=Image.new()
	var result=im.load_svg_from_string(art)
	if result!=OK:
		push_error(error_string(result))
		quit(2)
		return
	im.fix_alpha_edges()
	im.generate_mipmaps()
	if ResourceSaver.save(im,OUT,ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(3)
		return
	var args=OS.get_cmdline_user_args()
	if args.size()==2 and args[0]=="--proof":im.save_png(args[1])
	print("Botany ",im.get_size()," ",im.get_mipmap_count()," mip levels")
	quit()

func _p(p:Vector2)->String:
	var tip=p
	if origin==Vector2.ZERO or origin==Vector2(512,512):
		tip=Vector2(256,499)+(p-Vector2(256,499))*Vector2(.763,.817)
	var q=tip.clamp(Vector2(6,6),Vector2(506,506))+origin
	return "%.1f %.1f"%[q.x,q.y]

func _hex(tint:Color)->String:
	return "#"+tint.to_html(false)

func _stem(a:Vector2,b:Vector2,bend:float,w:float,c:Color):
	var axis=(b-a).orthogonal().normalized()
	var m=a.lerp(b,.468)+axis*bend
	art+='<path d="M%s Q%s %s" stroke="%s" stroke-width="%.1f" stroke-linecap="round" fill="none"/>'%[_p(a),_p(m),_p(b),_hex(c),w]

func _petal(a:Vector2,b:Vector2,bend:float,w:float,tone:Color):
	var axis=(b-a).orthogonal().normalized()
	var s=axis*w
	var m=a.lerp(b,.591)+axis*bend
	art+='<path d="M%s Q%s %s Q%s %sZ" fill="%s"/>'%[_p(a),_p(m+s),_p(b),_p(m-s*.869),_p(a),_hex(tone)]

func _disc(p:Vector2,r:float,tone:Color):
	var q=p.clamp(Vector2.ONE*(r+5.),Vector2.ONE*(507.-r))+origin
	art+='<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>'%[q.x,q.y,r,_hex(tone)]

func _pine():
	var bark=Color("392e25")
	var dark=Color("1b3931")
	var light=Color("92aa56")
	var stem=Vector2(253,498)
	for j in 9:
		var p=Vector2(257+21*sin(j*.74),455-43*j)
		_stem(stem,p,rng.randf_range(-6.,6.),16.-1.25*j,bark)
		for side in [-1.,1.]:
			var a=rng.randf_range(.61,1.27)*side
			var dir=Vector2.UP.rotated(a)
			var tip=p+dir*rng.randf_range(95.,158.)*(1.-j*.043)
			_stem(p,tip,7.*side,6.1,Color("3c4329"))
			for i in 7:
				var u=(i+1)/7.
				var branch=p.lerp(tip,u)
				var d=dir.rotated((.66 if i%2 else -.673)+.14)
				var start=branch+d*rng.randf_range(11.,39.)
				_stem(branch,start,2.,3.,dark)
				var tone=dark.lerp(light,rng.randf_range(.0,.39)+.032*j)
				for k in 15:
					var angle=rng.randf_range(-1.41,1.33)
					var end=start+d.rotated(angle)*rng.randf_range(19.,58.)
					var color=tone.lerp(light,rng.randf_range(.0,.41)) if k>8 else tone.darkened(.28)
					_petal(start,end,rng.randf_range(-6.,6.),rng.randf_range(2.8,6.7),color)
					if k%4==1:_stem(start.lerp(end,.34),end,1.,1.12,light.lightened(.1))
		stem=p

func _wisteria():
	var last=Vector2(256,3)
	var plum=Color("422850")
	var pale=Color("dfc8ed")
	for i in 24:
		var u=i/23.
		var p=Vector2(255+12*sin(6.*u)+19*sin(2.65*u),9.+454.*u)
		_stem(last,p,.43,7.7-5.8*u,Color("4f5e36"))
		last=p
		if i==0:continue
		for side in [-1.,1.,.0]:
			var scale_=(.977-.761*u)*rng.randf_range(.71,1.22)
			var end=p+Vector2(side*rng.randf_range(58.,177.)+rng.randf_range(-46.,46.),rng.randf_range(43.,122.))*scale_
			var color=plum.lerp(pale,rng.randf_range(.12,.56)+.31*u)
			_stem(p,end,4.*side,2.,plum)
			for j in range(3,0,-1):
				var bud=p.lerp(end,j*.317)+Vector2(rng.randf_range(-14.,14.),rng.randf_range(-9.,17.))*scale_
				var r=scale_*rng.randf_range(21.,49.)
				_petal(bud,bud+Vector2(side*.396,1.)*r,4.,r*.817,color.darkened(.264))
				_petal(bud+Vector2(0,r*.21),bud+Vector2(-.63,.724)*r,5.,r*.504,color)
				_petal(bud,bud+Vector2(.69,.795)*r,-6.,r*.551,color.lightened(.154))
				_disc(bud+Vector2(-.134,.692)*r,r*.128,pale)

func _crab():
	var bark=Color("432635")
	var p=Vector2(245,496)
	var flowers=[]
	for i in 7:
		var end=Vector2(213+86*sin(i*.82),419-54*i)
		_stem(p,end,rng.randf_range(-11.,11.),14.-1.55*i,bark)
		for s in [-1.,1.]:
			var tip=p+Vector2(s*rng.randf_range(57.,142.),-rng.randf_range(38.,87.))
			_stem(p,tip,8.*s,5.,bark)
			for j in 5:
				var bud=p.lerp(tip,.38+.151*j)+Vector2(rng.randf_range(-31.,31.),rng.randf_range(-45.,34.))
				bud=bud.clamp(Vector2(36,46),Vector2(466,462))
				_stem(p,bud,j*2.,2.8,bark)
				var d=Vector2.UP.rotated(rng.randf_range(-1.83,1.83))
				_petal(bud,bud+d*43.,5.,18.,Color("702d3c"))
				flowers.append(bud)
		p=end
	for bud in flowers:
		var tint=Color("a23850").lerp(Color("feb3b0"),rng.randf())
		var size=rng.randf_range(12.9,32.3)
		var turn=rng.randf_range(.0,TAU)
		for j in 5:
			var d=Vector2.RIGHT.rotated(j*TAU/5.+turn)*size
			_petal(bud,bud+d,-1.,size*.863,tint.darkened(rng.randf_range(-.151,.259)))
			_stem(bud,bud+d*.654,-1.,1.62,tint.lightened(.27))
		_disc(bud,size*.29,Color("a23547"))
		for j in 4:_disc(bud+Vector2.from_angle(j*1.57+turn)*size*.23,size*.076,Color("ffd19e"))

func _bamboo():
	var start=Vector2(258,501)
	for i in 8:
		var p=Vector2(243+47*sin(i*.512),462.-54.*i)
		_stem(start,p,3.,11.-i*.9,Color("3a542d"))
		for s in [-1.,1.]:
			var end=p+Vector2(s*rng.randf_range(58.,114.),-rng.randf_range(26.,71.))
			_stem(p,end,-1.5,4.,Color("445938"))
			for j in 5:
				var a=p.lerp(end,.38+j*.147)
				var tip=a+Vector2.UP.rotated(s*(.361+j*.364))*rng.randf_range(94.,164.)
				var c=Color("274234").lerp(Color("a3ba54"),rng.randf_range(.08,.87))
				_petal(a,tip,30.*s,22.,c)
				_stem(a,tip,30.*s,1.6,c.lightened(.174))
		start=p
