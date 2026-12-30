## site.gd (v8.0): the real place around a track (data/sites/<id>/, made by tools/site/).
## ------------------------------------------------------------------
## The site's frame is the track's own: x = east, z = south, y = metres above the sea, in metres
## from the origin (lon, lat) in road.json. Nothing here touches the simulation.
##
##   var s := Site.of(track)               null for a track without a real place (def.site)
##   s.height(x, z) -> float               the ground (bilinear on ground.bin; the sea bed is below 0)
##   s.json("buildings") -> Variant        data/sites/<id>/buildings.json, parsed once
##   s.near(x, z) -> Dictionary            {d: m from the road's edge (< 0 on it), i: sample, side: +1 left / -1 right}
##   s.ll(lon, lat) -> Vector2             longitude and latitude in the frame (x, z)
## (v8.2) Or invented land round an invented road (tools/land/, docs/3d-offroad.md): kind "wild", without road.json;
## s.info is its site.json {kind, biome, ...}, the frame is the track's own, y above an arbitrary level.
class_name Site
extends RefCounted

const CELL := 25.0
static var _cache: Dictionary = {}
static var _lock := Mutex.new()

var id := ""
## "real" or "wild", and the site.json of a wild one
var kind := "real"
var info: Dictionary = {}
var track: BuiltTrack
var x0 := 0.0
var z0 := 0.0
var step := 4.0
var nx := 0
var nz := 0
var h := PackedFloat32Array()
var origin: Dictionary = {}
var _json: Dictionary = {}
var _grid: Dictionary = {}


static func of(p_track: BuiltTrack) -> Site:
	var sid := String(p_track.def.get("site", "")) if p_track != null else ""
	if sid == "":
		return null
	_lock.lock()
	var s: Site = _cache.get(sid)
	if s == null or s.track != p_track:
		s = Site.new()
		s._load(sid, p_track)
		_cache[sid] = s
	_lock.unlock()
	return s


func _load(sid: String, p_track: BuiltTrack) -> void:
	id = sid
	track = p_track
	var g: Dictionary = json("ground")
	x0 = g.x0
	z0 = g.z0
	step = g.step
	nx = int(g.nx)
	nz = int(g.nz)
	h = p_track.land.h if p_track.land != null else FileAccess.get_file_as_bytes(path("ground.bin")).to_float32_array()
	kind = Land.kind(sid)
	if FileAccess.file_exists(path("site.json")):
		info = json("site")
	if kind == "real":
		origin = json("road").origin
	for i in track.count:
		var k := Vector2i(floori(track.px[i] / CELL), floori(track.pz[i] / CELL))
		if not _grid.has(k):
			_grid[k] = PackedInt32Array()
		var l: PackedInt32Array = _grid[k]
		l.append(i)
		_grid[k] = l


func path(file: String) -> String:
	return "res://data/sites/%s/%s" % [id, file]


func json(what: String) -> Variant:
	if not _json.has(what):
		_json[what] = JSON.parse_string(FileAccess.get_file_as_string(path(what + ".json")))
	return _json[what]


func height(x: float, z: float) -> float:
	var fx := clampf((x - x0) / step, 0.0, nx - 1.001)
	var fz := clampf((z - z0) / step, 0.0, nz - 1.001)
	var i := int(fx)
	var k := int(fz)
	fx -= i
	fz -= k
	var a := k * nx + i
	return lerpf(lerpf(h[a], h[a + 1], fx), lerpf(h[a + nx], h[a + nx + 1], fx), fz)


## The road nearest to (x, z), looked for up to about `reach` m away: {d, i, side} (d INF: none that near).
func near(x: float, z: float, reach := 75.0) -> Dictionary:
	var c := Vector2i(floori(x / CELL), floori(z / CELL))
	var n := ceili(reach / CELL)
	var best := INF
	var at := -1
	for a in range(-n, n + 1):
		for b in range(-n, n + 1):
			for i: int in _grid.get(c + Vector2i(a, b), PackedInt32Array()):
				var dx := track.px[i] - x
				var dz := track.pz[i] - z
				var d := sqrt(dx * dx + dz * dz) - track.hw[i]
				if d < best:
					best = d
					at = i
	if at < 0:
		return {"d": INF, "i": -1, "side": 1.0}
	var lat := (x - track.px[at]) * track.nx[at] + (z - track.pz[at]) * track.nz[at]
	return {"d": absf(lat) - track.hw[at] if absf(best) < 6.0 else best, "i": at, "side": 1.0 if lat >= 0.0 else -1.0}


func ll(lon: float, lat: float) -> Vector2:
	return Vector2((lon - float(origin.lon)) * float(origin.kx), -(lat - float(origin.lat)) * float(origin.ky))
