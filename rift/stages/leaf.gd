extends RefCounted
## Seven lobes and a central fold catch the light as the leaf tumbles.
## The scenery baker and the airborne leaves share this outline.
static var _tips:Texture2D

static func tips()->Texture2D:
	if not _tips:
		_tips=ImageTexture.create_from_image(preload("res://rift/stages/botany.res"))
	return _tips

static func edge(red:bool)->PackedVector3Array:
	var vertices=PackedVector3Array()
	if red:
		for j in 7:
			var a=(j-3.)*.704
			var width=[.40,.66,.84,1.,.84,.66,.40][j]
			for k in 4:
				var t=a+[-.352,-.256,.0,.192][k]
				var d=width*[.266,.553,1.,.603][k]
				vertices.append(Vector3(sin(t)*d,cos(t)*d-.267,.19*d*d+.09*d*cos(t*5.)))
	else:
		for j in 16:
			var a=j*TAU/16.
			var blade=.37*signf(sin(a))*pow(absf(sin(a)),1.51)
			vertices.append(Vector3(blade*(.9+.22*cos(a)),.96*cos(a),.099*cos(a*2.)+.111*cos(a)))
	return vertices

static func make(red:bool)->ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim=edge(red)
	for i in rim.size():
		st.set_color(Color(1.,.94,.76))
		st.set_uv(Vector2(.0,-.26))
		st.add_vertex(Vector3(.0,-.26,.073))
		st.set_color(Color(.76,.67,.49))
		st.set_uv(Vector2(rim[i].x,rim[i].y))
		st.add_vertex(rim[i])
		st.set_color(Color(.98,.92,.81))
		var end=rim[(i+1)%rim.size()]
		st.set_uv(Vector2(end.x,end.y))
		st.add_vertex(end)
	st.set_color(Color(.54,.37,.22))
	st.set_uv(Vector2.ZERO)
	st.add_vertex(Vector3(.0,-.11,.072))
	st.add_vertex(Vector3(.04,-.29,.052))
	st.add_vertex(Vector3(-.213,-1.03,.16))
	st.generate_normals()
	return st.commit()
