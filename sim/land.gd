class_name Land
extends RefCounted
## land.gd (v8.2): the land around a track the car can drive on: its heights and the solid things standing on it.
## ------------------------------------------------------------------
## Made by tools/land/ (make.py) into data/sites/<id>/ for a track whose def.site has a site.json of kind "wild":
##   ground.json, ground.bin    heights on a grid of `step` m (float32, rows along x); carved round the road
##   solids.json                what a car hits out there: round [x, z, radius, height, kind], box [x, z, half
##                              length, half width, yaw, height, kind] (none within CLEAR m of the road's edge)
## Pure data, shared read-only by threads; the native library gets the same arrays. The look reads the same files
## (world/site.gd), so what one sees is what one drives on.
##
##   var l := Land.of("dune-sea")            null when there is no such land
##   l.height(x, z) -> float                 the ground, bilinear (float32 heights, 64-bit arithmetic)
##   l.grad_x / grad_z after l.slope(x, z)   its gradient there (m per m)

## no solid thing stands nearer to the road's edge than this (m)
const CLEAR := 10.0
## the hash grid of the solids (m)
const CELL := 16.0

static var _cache: Dictionary = {}
static var _lock := Mutex.new()

var id := ""
var x0 := 0.0
var z0 := 0.0
var step := 4.0
var nx := 0
var nz := 0
var h := PackedFloat32Array()
## fingerprint of the ground and the solids (part of the track's signature)
var sig := ""
var grad_x := 0.0
var grad_z := 0.0
## round solids: x, z, radius, height, 4 numbers each
var round_ := PackedFloat32Array()
## boxes: x, z, half length (along yaw), half width, sin yaw, cos yaw, height, 7 numbers each
var box := PackedFloat32Array()
## the hash: cell (ix, iz) holds items[start[c]] .. items[start[c + 1] - 1]; item < 0 is box -1 - item
var gx0 := 0
var gz0 := 0
var gnx := 0
var gnz := 0
var start := PackedInt32Array()
var items := PackedInt32Array()


static func of(sid: String) -> Land:
	if sid == "":
		return null
	_lock.lock()
	var l: Land = null
	if _cache.has(sid):
		l = _cache[sid]
	else:
		if kind(sid) == "wild":
			l = Land.new()
			l._load(sid)
		_cache[sid] = l
	_lock.unlock()
	return l


## "wild" (land made up round an invented road), "real" (a place on the map, e.g. Monaco) or "" (none).
static func kind(sid: String) -> String:
	if sid == "":
		return ""
	var p := "res://data/sites/%s/site.json" % sid
	if not FileAccess.file_exists(p):
		return "real" if FileAccess.file_exists("res://data/sites/%s/ground.json" % sid) else ""
	return String((JSON.parse_string(FileAccess.get_file_as_string(p)) as Dictionary).get("kind", "wild"))


func _load(sid: String) -> void:
	id = sid
	var dir := "res://data/sites/%s/" % sid
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "ground.json"))
	x0 = g.x0
	z0 = g.z0
	step = g.step
	nx = int(g.nx)
	nz = int(g.nz)
	h = read_heights(dir + "ground.bin")
	sig = String(g.get("sig", ""))
	var s: Dictionary = {}
	if FileAccess.file_exists(dir + "solids.json"):
		s = JSON.parse_string(FileAccess.get_file_as_string(dir + "solids.json"))
		sig += String(s.get("sig", ""))
	set_solids(s.get("round", []), s.get("box", []))


## The heights of a ground.bin: float32 as they are, or (v8.3, in the released game: tools/pack_ground.gd) their four bytes as the four channels
## of a PNG, bit for bit the same and a fifth smaller.
static func read_heights(path: String) -> PackedFloat32Array:
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.slice(0, 8).hex_encode() != "89504e470d0a1a0a":
		return raw.to_float32_array()
	var img := Image.new()
	if img.load_png_from_buffer(raw) != OK or img.get_format() != Image.FORMAT_RGBA8:
		push_error("%s: not a ground" % path)
	return img.get_data().to_float32_array()


## The solids and their hash grid (each listed in every cell its bounding circle touches).
func set_solids(rounds: Array, boxes: Array) -> void:
	round_.clear()
	box.clear()
	var reach := PackedFloat64Array()
	var cx := PackedFloat64Array()
	var cz := PackedFloat64Array()
	for r: Array in rounds:
		round_.append_array(PackedFloat32Array([r[0], r[1], r[2], r[3]]))
		cx.append(r[0])
		cz.append(r[1])
		reach.append(r[2])
	for b: Array in boxes:
		box.append_array(PackedFloat32Array([b[0], b[1], b[2], b[3], sin(float(b[4])), cos(float(b[4])), b[5]]))
		cx.append(b[0])
		cz.append(b[1])
		reach.append(sqrt(float(b[2]) * float(b[2]) + float(b[3]) * float(b[3])))
	start.clear()
	items.clear()
	gnx = 0
	gnz = 0
	if cx.is_empty():
		return
	var a := Vector2i(1 << 30, 1 << 30)
	var b2 := Vector2i(-(1 << 30), -(1 << 30))
	for k in cx.size():
		a = a.min(Vector2i(floori((cx[k] - reach[k]) / CELL), floori((cz[k] - reach[k]) / CELL)))
		b2 = b2.max(Vector2i(floori((cx[k] + reach[k]) / CELL), floori((cz[k] + reach[k]) / CELL)))
	gx0 = a.x
	gz0 = a.y
	gnx = b2.x - a.x + 1
	gnz = b2.y - a.y + 1
	var cells: Array[PackedInt32Array] = []
	cells.resize(gnx * gnz)
	for k in cx.size():
		var item := k if k < rounds.size() else -1 - (k - rounds.size())
		for iz in range(floori((cz[k] - reach[k]) / CELL), floori((cz[k] + reach[k]) / CELL) + 1):
			for ix in range(floori((cx[k] - reach[k]) / CELL), floori((cx[k] + reach[k]) / CELL) + 1):
				cells[(iz - gz0) * gnx + ix - gx0].append(item)
	start.append(0)
	for c in cells:
		items.append_array(c)
		start.append(items.size())


func height(x: float, z: float) -> float:
	var fx: float = (x - x0) / step
	var fz: float = (z - z0) / step
	fx = 0.0 if fx < 0.0 else (nx - 1.001 if fx > nx - 1.001 else fx)
	fz = 0.0 if fz < 0.0 else (nz - 1.001 if fz > nz - 1.001 else fz)
	var i := int(fx)
	var k := int(fz)
	fx -= i
	fz -= k
	var a := k * nx + i
	var h0: float = h[a] + (h[a + 1] - h[a]) * fx
	var h1: float = h[a + nx] + (h[a + nx + 1] - h[a + nx]) * fx
	return h0 + (h1 - h0) * fz


## height(x, z), and the ground's gradient into grad_x, grad_z (not from several threads at once: slope_at).
func slope(x: float, z: float) -> float:
	var o := Collision.Loc.new()
	var y: float = slope_at(x, z, o)
	grad_x = o.gx
	grad_z = o.gz
	return y


## The same into o.gx, o.gz (the cars', which run on several threads).
func slope_at(x: float, z: float, o: Collision.Loc) -> float:
	var fx: float = (x - x0) / step
	var fz: float = (z - z0) / step
	fx = 0.0 if fx < 0.0 else (nx - 1.001 if fx > nx - 1.001 else fx)
	fz = 0.0 if fz < 0.0 else (nz - 1.001 if fz > nz - 1.001 else fz)
	var i := int(fx)
	var k := int(fz)
	fx -= i
	fz -= k
	var a := k * nx + i
	var d0: float = h[a + 1] - h[a]
	var d1: float = h[a + nx + 1] - h[a + nx]
	var h0: float = h[a] + d0 * fx
	var h1: float = h[a + nx] + d1 * fx
	o.gx = (d0 + (d1 - d0) * fz) / step
	o.gz = (h1 - h0) / step
	return h0 + (h1 - h0) * fz
