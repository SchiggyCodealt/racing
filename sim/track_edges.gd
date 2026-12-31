class_name TrackEdges
extends RefCounted
## track_edges.gd (v8.4): what lies beside the road of a real circuit: its kerbs, its run-off (asphalt, grass, gravel)
## and how far off the barrier stands (docs/3d-circuits.md, "What is new: run-off instead of walls").
## ------------------------------------------------------------------
## Read from data/sites/<id>/edges.json (made by tools/land/) by TrackBuilder into BuiltTrack.edges; null on every track
## without that file, which has its walls (or open land) as before. A test's definition can carry the same data itself
## (def.edge_data). All arrays hold two numbers a sample (left at 2 i, right at 2 i + 1):
##
##   wall    metres from the road's edge to the barrier's face; -1 = none within 60 m
##   kerb    width of the kerb outside the white line (0 = none); it drives like the road and counts as road
##   kind    what lies from the kerb on (ASPHALT, PAINTED, PIT, GRASS, GRAVEL: an index of DEFS)
##   to      metres from the road's edge where that ends (999: it goes on to the barrier)
##   kind2   what lies from there to the barrier
##
##   track.edges.at(track, i, lat) -> int   what a point `lat` m beside the middle at sample i stands on: ROAD (the kerb
##                                          included) or an index of DEFS;  beyond(2 i + side, e): e m beyond the edge
##   track.edges.loose(track, i, lat)       Vector2(gravel, grass): how much of a car there stands on them (0..1; the
##                                          sound, the dust and the tyre marks)
##   TrackEdges.def(kind)                   its entry of DEFS
##
## The numbers of DEFS (sim/car.gd _edge_mix, the same in native/, which gets them as columns):
##   grip       share of the grip on the road; `loose` ones × the car's own share on dirt against the Racer's
##   roll       rolling resistance × the car's roll_resist (0.013) from `fast` m/s up; below, it falls in proportion to
##              `slow` at a standstill, so every car can drive out by itself
##   stiffness, esc, brake, abs, wall    as in Surfaces.DEFS

const ROAD := -1
const ASPHALT := 0
const PAINTED := 1
const PIT := 2
const GRASS := 3
const GRAVEL := 4
## the letters of edges.json, in DEFS order
const LETTERS := "aepgs"
## "goes on to the barrier"
const ON := 999.0
## The Racer's share of the grip on dirt: a car with a better one is as much better on grass and gravel.
const DIRT := 0.85

const DEFS: Array[Dictionary] = [
	{id = "asphalt", name = "Asphalt run-off", loose = false, grip = 0.95, roll = 1.6, slow = 1.6, fast = 1.0, stiffness = 1.0, esc = 1.0, brake = 1.0, abs = 0.97, wall = 1.0},
	{id = "painted", name = "Painted run-off", loose = false, grip = 0.93, roll = 1.8, slow = 1.8, fast = 1.0, stiffness = 1.0, esc = 1.0, brake = 1.0, abs = 0.97, wall = 1.0},
	{id = "pit", name = "Paved yard", loose = false, grip = 0.95, roll = 1.6, slow = 1.6, fast = 1.0, stiffness = 1.0, esc = 1.0, brake = 1.0, abs = 0.97, wall = 1.0},
	{id = "grass", name = "Grass", loose = true, grip = 0.5, roll = 13.0, slow = 3.0, fast = 8.0, stiffness = 0.7, esc = 0.6, brake = 0.8, abs = 0.92, wall = 0.8},
	{id = "gravel", name = "Gravel", loose = true, grip = 0.5, roll = 55.0, slow = 10.0, fast = 14.0, stiffness = 0.65, esc = 0.5, brake = 1.0, abs = 0.92, wall = 0.8},
]

var wall := PackedFloat32Array()
var kerb := PackedFloat32Array()
var to := PackedFloat32Array()
var kind := PackedByteArray()
var kind2 := PackedByteArray()
## fingerprint of the file (part of the track's signature)
var sig := ""


## The edges of a track whose samples (count, seg_len, length, closed) are laid out, or null: from def.edge_data, else from
## data/sites/<def.site or def.id>/edges.json. Not for a road with loose surfaces, nor with def.edges = "walls".
static func of(t: BuiltTrack, def: Dictionary) -> TrackEdges:
	if String(def.get("edges", "")) == "walls": # (a test: the same road between walls)
		return null
	var data: Variant = def.get("edge_data")
	var text := ""
	if data == null:
		var sid := String(def.get("site", ""))
		if sid == "":
			sid = String(def.get("id", ""))
		var path := "res://data/sites/%s/edges.json" % sid
		if sid == "" or not FileAccess.file_exists(path):
			return null
		text = FileAccess.get_file_as_string(path)
		data = JSON.parse_string(text)
	else:
		text = JSON.stringify(data)
	if not (data is Dictionary) or t.has_surfaces():
		push_error("TrackEdges: %s: %s" % [def.get("id", "?"), "a road with loose surfaces has no edges.json" if t.has_surfaces() else "cannot read its edges.json"])
		return null
	var e := TrackEdges.new()
	e.sig = text.md5_text().left(6)
	e._sample(t, data)
	return e


static func def(k: int) -> Dictionary:
	return DEFS[k]


## The DEFS' numbers as a column, for the physics.
static func column(field: String) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for d: Dictionary in DEFS:
		out.append(float(d[field]))
	return out


## The file's entries (one every `step` m) onto the track's samples: the numbers in between, the kinds of the nearer entry.
func _sample(t: BuiltTrack, d: Dictionary) -> void:
	var step: float = maxf(0.5, float(d.get("step", 4.0)))
	for a: PackedFloat32Array in [wall, kerb, to]:
		a.resize(t.count * 2)
	kind.resize(t.count * 2)
	kind2.resize(t.count * 2)
	for o in 2:
		var w := _numbers(d.get("wall"), o)
		var kb := _numbers(d.get("kerb"), o)
		var ends := _numbers(d.get("to"), o)
		var k1 := _kinds(d.get("kind"), o)
		var k2 := _kinds(d.get("kind2"), o)
		for i in t.count:
			var s: float = i * t.seg_len
			var q: int = i * 2 + o
			var ww: float = _at(w, s, step, t, -1.0, true)
			wall[q] = minf(ww, TrackBuilder.RUNOFF) if ww >= 0.0 else -1.0
			var kk: float = maxf(0.0, _at(kb, s, step, t, 0.0, false))
			kerb[q] = minf(kk, ww) if ww >= 0.0 else kk
			var tt: float = _at(ends, s, step, t, ON, true)
			to[q] = maxf(0.0, tt) if tt < 900.0 else ON
			kind[q] = _kind_at(k1, s, step, t, GRASS)
			kind2[q] = _kind_at(k2, s, step, t, kind[q])


static func _numbers(v: Variant, o: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if v is Array and (v as Array).size() > o and v[o] is Array:
		for x: Variant in v[o]:
			out.append(float(x))
	return out


## One side's letters: a string, or an array of strings.
static func _kinds(v: Variant, o: int) -> PackedByteArray:
	var out := PackedByteArray()
	if not (v is Array) or (v as Array).size() <= o:
		return out
	var s: String = "".join(PackedStringArray(v[o])) if v[o] is Array else String(v[o])
	for c in s:
		out.append(maxi(0, LETTERS.find(c)))
	return out


## The two entries round s and how far s is between them: [a, b, share].
static func _between(n: int, s: float, step: float, t: BuiltTrack) -> Array:
	var f: float = s / step
	var a: int = mini(int(f), n - 1)
	var b: int = a + 1
	var gap: float = step
	if b >= n: # (the last entry of a lap reaches to the first)
		b = 0 if t.closed else n - 1
		gap = maxf(step * 0.5, t.length - a * step)
	return [a, b, clampf((s - a * step) / gap, 0.0, 1.0)]


## `v`'s value at s metres. `apart`: a value that stands for "none" (below 0, or 900 and more) is not mixed with its neighbour.
static func _at(v: PackedFloat64Array, s: float, step: float, t: BuiltTrack, missing: float, apart: bool) -> float:
	if v.is_empty():
		return missing
	var b := _between(v.size(), s, step, t)
	var x: float = v[b[0]]
	var y: float = v[b[1]]
	if apart and (x < 0.0 or y < 0.0 or x >= 900.0 or y >= 900.0):
		return x if b[2] < 0.5 else y
	return x + (y - x) * b[2]


static func _kind_at(v: PackedByteArray, s: float, step: float, t: BuiltTrack, missing: int) -> int:
	if v.is_empty():
		return missing
	var b := _between(v.size(), s, step, t)
	return v[b[0]] if b[2] < 0.5 else v[b[1]]


## What a point e m beyond the road's edge stands on, from the numbers at place q (2 i + side): ROAD on the kerb.
func beyond(q: int, e: float) -> int:
	if e <= kerb[q]:
		return ROAD
	return kind[q] if e <= to[q] else kind2[q]


## What a car at `lat` m beside the road's middle (half width hw) at sample i stands on.
func at(track: BuiltTrack, i: int, lat: float) -> int:
	i = track.wrap(i)
	return beyond(i * 2 + (0 if lat > 0.0 else 1), absf(lat) - track.hw[i])


## How much of a car at `lat` stands on gravel (x) and on grass (y), its wheels a good metre apart.
func loose(track: BuiltTrack, i: int, lat: float) -> Vector2:
	var out := Vector2.ZERO
	for d: float in [-0.8, 0.8]:
		var k := at(track, i, lat + d)
		if k == GRAVEL:
			out.x += 0.5
		elif k == GRASS:
			out.y += 0.5
	return out
