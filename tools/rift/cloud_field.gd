extends SceneTree
## Periodic band-limited fields for the moving cloud volume.
const N=96
func _initialize():
	var data=[]
	for j in 4:
		var n=FastNoiseLite.new()
		n.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency=[.046,.052,.041,.12][j]
		n.fractal_type=FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves=3 if j==3 else 2
		n.fractal_gain=.48
		n.seed=51491+j*281
		var tex=n.get_seamless_image_3d(N,N,N,false,.19,true)
		print("Field ",j," ",tex.size()," ",tex[0].get_size()," ",tex[0].get_format())
		data.append(tex)
	var pixels:Array[Image]=[]
	for z in N:
		var layer=Image.create(N,N,false,Image.FORMAT_RGBA8)
		for y in N:
			for x in N:
				layer.set_pixel(x,y,Color(data[0][z].get_pixel(x,y).r,data[1][z].get_pixel(x,y).r,data[2][z].get_pixel(x,y).r,data[3][z].get_pixel(x,y).r))
		pixels.append(layer)
	# Keep slices CPU-readable so an offline/headless bake never needs to
	# read back an empty texture from the dummy renderer.
	var v=Resource.new()
	v.set_meta("slices",pixels)
	var file="res://rift/models/vapour.res"
	var err=ResourceSaver.save(v,file,ResourceSaver.FLAG_COMPRESS)
	print("Volume ",file," ",pixels.size()," ",err)
	quit(err)
