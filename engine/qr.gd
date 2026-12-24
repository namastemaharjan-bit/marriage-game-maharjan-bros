class_name QR
extends RefCounted

## Minimal QR code encoder: byte mode, error-correction level L,
## versions 1-5 (enough for short invite texts, up to ~100 bytes).
## [code]modules[y][x][/code] is true for dark modules.

const DATA_CAPACITY := {1: 19, 2: 34, 3: 55, 4: 80, 5: 108}
const ECC_CODEWORDS := {1: 7, 2: 10, 3: 15, 4: 20, 5: 26}

var version := 1
var size := 21
var modules: Array = []

var _reserved: Array = []


static func encode(text: String) -> QR:
	var qr := QR.new()
	qr._build(text.to_utf8_buffer())
	return qr


func _push(bits: Array[int], value: int, count: int) -> void:
	for i in range(count - 1, -1, -1):
		bits.append((value >> i) & 1)


# --- Reed-Solomon over GF(256), primitive polynomial 0x11D -----------------

static func _gf_mul(a: int, b: int) -> int:
	var p := 0
	for i in 8:
		if b & 1:
			p ^= a
		var hi := a & 0x80
		a = (a << 1) & 0xFF
		if hi:
			a ^= 0x1D
		b >>= 1
	return p


static func _gf_pow(a: int, n: int) -> int:
	var r := 1
	for i in n:
		r = _gf_mul(r, a)
	return r


static func _rs_generator(n: int) -> Array[int]:
	var g: Array[int] = [1]
	for i in n:
		var ng: Array[int] = []
		ng.resize(g.size() + 1)
		ng.fill(0)
		var root := _gf_pow(2, i)
		for j in g.size():
			ng[j] ^= g[j]
			ng[j + 1] ^= _gf_mul(g[j], root)
		g = ng
	return g


static func _reed_solomon(data: Array[int], ecc_len: int) -> Array[int]:
	var gen := _rs_generator(ecc_len)
	var msg := data.duplicate()
	for i in ecc_len:
		msg.append(0)
	for i in data.size():
		var factor: int = msg[i]
		if factor == 0:
			continue
		for j in gen.size():
			msg[i + j] ^= _gf_mul(gen[j], factor)
	return msg.slice(data.size())


# --- Matrix construction ----------------------------------------------------

func _build(data: PackedByteArray) -> void:
	version = 5
	var fits := false
	for v in range(1, 6):
		if 12 + data.size() * 8 <= DATA_CAPACITY[v] * 8:
			version = v
			fits = true
			break
	if not fits:
		data = data.slice(0, DATA_CAPACITY[5] - 2)

	var capacity: int = DATA_CAPACITY[version]
	var bits: Array[int] = []
	_push(bits, 0b0100, 4)  # byte mode
	_push(bits, data.size(), 8)
	for b in data:
		_push(bits, b, 8)
	_push(bits, 0, mini(4, capacity * 8 - bits.size()))  # terminator
	while bits.size() % 8 != 0:
		bits.append(0)
	var pads := [0xEC, 0x11]
	var pi := 0
	while bits.size() < capacity * 8:
		_push(bits, pads[pi % 2], 8)
		pi += 1
	var codewords: Array[int] = []
	for i in range(0, bits.size(), 8):
		var value := 0
		for k in 8:
			value = (value << 1) | bits[i + k]
		codewords.append(value)
	codewords.append_array(_reed_solomon(codewords, ECC_CODEWORDS[version]))

	size = 17 + 4 * version
	modules = []
	_reserved = []
	for y in size:
		var row: Array[bool] = []
		var rrow: Array[bool] = []
		for x in size:
			row.append(false)
			rrow.append(false)
		modules.append(row)
		_reserved.append(rrow)

	_place_function_patterns()
	_place_data(codewords)

	var best_mask := 0
	var best_penalty := 1 << 30
	for mask in 8:
		_apply_mask(mask)
		_write_format(mask)
		var penalty := _penalty()
		if penalty < best_penalty:
			best_penalty = penalty
			best_mask = mask
		_apply_mask(mask)
	_apply_mask(best_mask)
	_write_format(best_mask)


func _set_function(x: int, y: int, dark: bool) -> void:
	modules[y][x] = dark
	_reserved[y][x] = true


func _place_function_patterns() -> void:
	for origin: Vector2i in [Vector2i(0, 0), Vector2i(size - 7, 0), Vector2i(0, size - 7)]:
		for dy in range(-1, 8):
			for dx in range(-1, 8):
				var x := origin.x + dx
				var y := origin.y + dy
				if x < 0 or y < 0 or x >= size or y >= size:
					continue
				var dark := false
				if dx >= 0 and dx <= 6 and dy >= 0 and dy <= 6:
					dark = dx == 0 or dx == 6 or dy == 0 or dy == 6 \
						or (dx >= 2 and dx <= 4 and dy >= 2 and dy <= 4)
				_set_function(x, y, dark)
	for i in range(8, size - 8):
		_set_function(i, 6, i % 2 == 0)
		_set_function(6, i, i % 2 == 0)
	if version >= 2:
		var ax := size - 7
		var ay := size - 7
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				_set_function(ax + dx, ay + dy, maxi(absi(dx), absi(dy)) != 1)
	# Reserve the format information areas (written after masking).
	for i in 9:
		_reserved[8][i] = true
		_reserved[i][8] = true
	for i in 8:
		_reserved[8][size - 1 - i] = true
		_reserved[size - 1 - i][8] = true
	_reserved[size - 8][8] = true


func _place_data(codewords: Array[int]) -> void:
	var bit_index := 0
	var total := codewords.size() * 8
	var upward := true
	var col := size - 1
	while col > 0:
		if col == 6:
			col -= 1
		for i in size:
			var y := (size - 1 - i) if upward else i
			for dx in 2:
				var x := col - dx
				if _reserved[y][x]:
					continue
				var dark := false
				if bit_index < total:
					var byte: int = codewords[bit_index >> 3]
					dark = ((byte >> (7 - (bit_index & 7))) & 1) == 1
					bit_index += 1
				modules[y][x] = dark
		col -= 2
		upward = not upward


func _mask_bit(mask: int, x: int, y: int) -> bool:
	match mask:
		0:
			return (x + y) % 2 == 0
		1:
			return y % 2 == 0
		2:
			return x % 3 == 0
		3:
			return (x + y) % 3 == 0
		4:
			return (floori(x / 3.0) + floori(y / 2.0)) % 2 == 0
		5:
			return (x * y) % 2 + (x * y) % 3 == 0
		6:
			return ((x * y) % 2 + (x * y) % 3) % 2 == 0
		_:
			return ((x + y) % 2 + (x * y) % 3) % 2 == 0


func _apply_mask(mask: int) -> void:
	for y in size:
		for x in size:
			if not _reserved[y][x] and _mask_bit(mask, x, y):
				modules[y][x] = not modules[y][x]


func _write_format(mask: int) -> void:
	var data := (0b01 << 3) | mask  # error correction level L
	var rem := data
	for i in 10:
		rem = (rem << 1) ^ ((rem >> 9) * 0x537)
	var bits := ((data << 10) | rem) ^ 0x5412
	for i in 6:
		modules[i][8] = _bit(bits, i)
	modules[7][8] = _bit(bits, 6)
	modules[8][8] = _bit(bits, 7)
	modules[8][7] = _bit(bits, 8)
	for i in range(9, 15):
		modules[8][14 - i] = _bit(bits, i)
	for i in 8:
		modules[8][size - 1 - i] = _bit(bits, i)
	for i in range(8, 15):
		modules[size - 15 + i][8] = _bit(bits, i)
	modules[size - 8][8] = true  # dark module


static func _bit(value: int, i: int) -> bool:
	return ((value >> i) & 1) == 1


# --- Mask penalty -----------------------------------------------------------

func _penalty() -> int:
	var score := 0
	# N1: runs of five or more equal modules.
	for y in size:
		score += _run_penalty(func(x: int) -> bool: return modules[y][x])
	for x in size:
		score += _run_penalty(func(y: int) -> bool: return modules[y][x])
	# N2: 2x2 blocks of one colour.
	for y in range(size - 1):
		for x in range(size - 1):
			var c: bool = modules[y][x]
			if c == modules[y][x + 1] and c == modules[y + 1][x] and c == modules[y + 1][x + 1]:
				score += 3
	# N3: finder-like patterns.
	var p1 := [true, false, true, true, true, false, true, false, false, false, false]
	var p2 := [false, false, false, false, true, false, true, true, true, false, true]
	for y in size:
		for x in range(size - 10):
			var seq: Array = []
			for i in 11:
				seq.append(modules[y][x + i])
			if seq == p1 or seq == p2:
				score += 40
	for x in size:
		for y in range(size - 10):
			var seq: Array = []
			for i in 11:
				seq.append(modules[y + i][x])
			if seq == p1 or seq == p2:
				score += 40
	# N4: balance of dark modules.
	var dark := 0
	for y in size:
		for x in size:
			if modules[y][x]:
				dark += 1
	var percent := dark * 100.0 / (size * size)
	score += int(absf(percent - 50.0) / 5.0) * 10
	return score


func _run_penalty(getter: Callable) -> int:
	var score := 0
	var run := 1
	var prev: bool = getter.call(0)
	for i in range(1, size):
		var cur: bool = getter.call(i)
		if cur == prev:
			run += 1
		else:
			if run >= 5:
				score += 3 + (run - 5)
			run = 1
			prev = cur
	if run >= 5:
		score += 3 + (run - 5)
	return score
