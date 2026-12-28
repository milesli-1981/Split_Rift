extends Resource
## Baked irradiance for the riverbank or the distant cliffs. A 2 x 2
## array of models per block. Both sides share one set of probes even
## when viewed through two different lenses.
@export var planes:Array[Image]=[]
@export var emitters:Array[PackedVector4Array]=[]
var _volume:ImageTexture3D

func volume()->ImageTexture3D:
	if _volume:return _volume
	assert(not planes.is_empty())
	var field=ImageTexture3D.new()
	var result=field.create(Image.FORMAT_RGBA8,planes[0].get_width(),planes[0].get_height(),planes.size(),false,planes)
	if result!=OK:
		push_error(error_string(result))
		return null
	_volume=field
	return field
