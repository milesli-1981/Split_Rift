extends RefCounted
## Offline pairing labels. QR version 3-L, byte mode, mask 0, one RS block.
## Up to 53 UTF-8 bytes including the URL fragment. Four-module quiet zone.
const N = 29
const DATA = 55
const ECC = 15

static func _mul(a: int, b: int) -> int:
	var x := 0
	while b:
		if b & 1:
			x ^= a
		a <<= 1
		if a & 256:
			a ^= 0x11d
		b >>= 1
	return x

static func _append_bits(bits: Array, value: int, count: int) -> void:
	for i in range(count - 1, -1, -1):
		bits.append((value >> i) & 1)

static func _codewords(raw: PackedByteArray) -> Array:
	var bits := []
	_append_bits(bits, 4, 4)
	_append_bits(bits, raw.size(), 8)
	for b in raw:
		_append_bits(bits, b, 8)
	_append_bits(bits, 0, 4)
	var pad := 0xec
	while bits.size() < DATA * 8:
		_append_bits(bits, pad, 8)
		pad ^= 0xec ^ 0x11
	var generator := [1]
	var root := 1
	for i in ECC:
		generator.append(0)
		for j in range(i + 1, 0, -1):
			generator[j] ^= _mul(generator[j - 1], root)
		root = _mul(root, 2)
	var remainder := []
	remainder.resize(ECC)
	remainder.fill(0)
	for i in DATA:
		var b := 0
		for j in 8:
			b = (b << 1) | bits[i * 8 + j]
		var factor: int = b ^ remainder.pop_front()
		remainder.append(0)
		for j in ECC:
			remainder[j] ^= _mul(generator[j + 1], factor)
	for b in remainder:
		_append_bits(bits, b, 8)
	return bits

static func image(text: String) -> Image:
	var raw := text.to_utf8_buffer()
	assert(raw.size() <= 53)
	var bits := _codewords(raw)
	var grid := []
	for y in N:
		var row := []
		row.resize(N)
		grid.append(row)
	for i in N:
		grid[6][i] = i % 2 == 0
		grid[i][6] = i % 2 == 0
	for center in [Vector2i(3, 3), Vector2i(N - 4, 3), Vector2i(3, N - 4)]:
		for y in range(maxi(0, center.y - 4), mini(N, center.y + 5)):
			for x in range(maxi(0, center.x - 4), mini(N, center.x + 5)):
				grid[y][x] = maxi(absi(x - center.x), absi(y - center.y)) in [0, 1, 3]
	for y in range(20, 25):
		for x in range(20, 25):
			grid[y][x] = maxi(absi(x - 22), absi(y - 22)) != 1
	var format_bits := 0x77c4
	for i in 15:
		var black := bool((format_bits >> i) & 1)
		if i < 8:
			grid[i if i < 6 else i + 1][8] = black
			grid[8][N - i - 1] = black
		else:
			grid[8][7 if i == 8 else 14 - i] = black
			grid[N - 15 + i][8] = black
	grid[N - 8][8] = true
	var column := N - 1
	var index := 0
	var upwards := true
	while column > 0:
		if column == 6:
			column -= 1
		for step in N:
			var y := N - 1 - step if upwards else step
			for x in [column, column - 1]:
				if grid[y][x] != null:
					continue
				var bit := index < bits.size() and bool(bits[index])
				grid[y][x] = bit != ((x + y) % 2 == 0)
				index += 1
		column -= 2
		upwards = not upwards
	var out := Image.create(N + 8, N + 8, false, Image.FORMAT_RGB8)
	out.fill(Color.WHITE)
	for y in N:
		for x in N:
			if grid[y][x]:
				out.set_pixel(x + 4, y + 4, Color("122524"))
	out.resize((N + 8) * 10, (N + 8) * 10, Image.INTERPOLATE_NEAREST)
	return out
