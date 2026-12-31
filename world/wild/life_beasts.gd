## life_beasts.gd (v8.2): the animals of a wild track: herds that graze, walk about a little, lie down, and run from cars.
## ------------------------------------------------------------------
## Models: assets/real/models/wild/animals/ (tools/real/wild_places/animals.py), moved by life_beast.gdshader. A MultiMesh a kind and
## level of detail holds those the camera can see; each animal's 16 numbers are kept (_row) and only made again when it moves.
## Where they go: never nearer than ROAD m to the road, not through fences, walls or houses. Goes on in the pause, not in the simulation.
extends Node3D

const DIR := "res://assets/real/models/wild/animals/"
const SHADER = preload("res://world/wild/life_beast.gdshader")
const VillageLook = preload("res://world/wild/village.gd")
const ROAD := 8.5
const LEVELS := {"ultra": [45.0, 420.0], "high": [34.0, 340.0], "medium": [22.0, 240.0], "low": [0.0, 140.0]}
enum {STAY, WALK, RUN, FILE}
## shy: how near (m) a car may come; far: how far it is drawn (share of the level's); extra: share with bell, antlers ...
const KINDS := {
	"cow": {"shy": 17.0, "far": 1.0, "wide": 0.45},
	"buffalo": {"shy": 15.0, "far": 1.0, "wide": 0.5},
	"horse": {"shy": 28.0, "far": 1.0, "wide": 0.45},
	"camel": {"shy": 17.0, "far": 1.2, "wide": 0.5},
	"reindeer": {"shy": 32.0, "far": 0.9, "wide": 0.4},
	"deer": {"shy": 40.0, "far": 0.9, "wide": 0.35},
	"ibex": {"shy": 32.0, "far": 0.75, "wide": 0.3},
	"goat": {"shy": 20.0, "far": 0.7, "wide": 0.3},
	"sheep": {"shy": 24.0, "far": 0.75, "wide": 0.35},
	"dog": {"shy": 13.0, "far": 0.5, "wide": 0.25},
	"hen": {"shy": 9.0, "far": 0.3, "wide": 0.15},
}
## Coats [first colour, second], sRGB; dapple: how much of the second.
const COATS := {
	"cow": {"alpine": [["a3937f", "b8a893"], ["85735f", "9c8a75"], ["b3a390", "c6b7a3"], ["94826e", "a89681"]], "highland": [["7a3a1a", "8d4a24"], ["8f4a20", "a05c30"], ["5a2c16", "7a3a1a"], ["2a1d16", "3a2a20"]],
		"canyon": [["7b3b22", "d8c8ae"], ["33231b", "cbbba4"], ["96512f", "e0d2ba"], ["5c2d1b", "c9b79c"]],
		"farmland": [["e6dfd2", "15110f"], ["e2dacb", "1c1815"], ["e6dfd2", "191412"], ["e4ddd0", "5e2f1c"]], "cliffs": [["1b1614", "e2dace"], ["6e3a20", "e0d6c6"], ["241c18", "2f2520"], ["7d4526", "8f5534"]],
		"speedway": [["2a1d17", "3a2a22"], ["6b3820", "7d4526"], ["1a1513", "e2dace"], ["8a5636", "a06a46"]], "": [["e4ddd0", "1c1815"], ["e2dacb", "231c18"], ["e6dfd2", "7a4024"], ["ddd3c2", "16120f"]]},
	"goat": {"quarry": [["5a4634", "2c221a"], ["3b2e24", "8c7a64"], ["7a6248", "3a2c20"], ["9a8a74", "4a3a2c"]], "cliffs": [["d8d0c2", "4a4038"], ["3b3029", "9a8c7a"], ["e4dccb", "cdbfa6"], ["6a5846", "2e251e"]],
		"": [["e4dccb", "cdbfa6"], ["8a5a34", "d8c8ac"], ["2a221c", "8c7a64"], ["b79468", "efe6d4"], ["d9cfbd", "5a4330"]]},
	"horse": {"": [["6b3a1e", "7a4526"], ["3b2214", "4a2b1a"], ["8a5230", "965e3a"], ["b9b2a8", "8d877f"], ["1f1713", "2a1f19"]]},
	"dog": {"arctic": [["dcd8d0", "4a4a4c"], ["cfcac2", "2c2c2e"], ["8f8a84", "e0dcd6"]], "": [["7a5232", "d9cbb4"], ["1c1815", "cbb48e"], ["b08a5a", "e2d6c0"], ["d8d0c2", "5a4030"]]},
	"hen": {"": [["7a3a1c", "8d4a26"], ["e2dccf", "d6cfc0"], ["2a221d", "5a3a24"], ["a8683a", "c08a52"]]},
	"": {"cliffs": [["f4eee2", "f4eee2"], ["e8dfd0", "e8dfd0"], ["fffaf0", "fffaf0"], ["d9d0c2", "d9d0c2"]], "": [["ffffff", "ffffff"], ["f0e8dc", "f0e8dc"], ["e2dace", "e2dace"], ["fff6ea", "fff6ea"]]},
}
const DAPPLE := {"cow": 1.0, "goat": 0.8, "horse": 0.25, "dog": 1.0, "hen": 0.7}
const MANES := {"horse": Color(0.03, 0.022, 0.018), "dog": Color(0.30, 0.24, 0.18), "hen": Color(0.05, 0.05, 0.04), "goat": Color(0.45, 0.38, 0.30), "reindeer": Color(0.62, 0.57, 0.50), "ibex": Color(0.12, 0.08, 0.05)}

static var _joints := {}

var _site: Site
var _kind := PackedInt32Array()
var _ids := PackedStringArray()          # the kinds there are here
var _p := PackedVector2Array()
var _yaw := PackedFloat32Array()
var _size := PackedFloat32Array()
var _w := PackedFloat32Array()           # the last of its numbers
var _rests := PackedByteArray()
var _state := PackedByteArray()
var _v := PackedFloat32Array()
var _phase := PackedFloat32Array()
var _to := PackedVector2Array()          # where it walks to; running: which way
var _left := PackedFloat32Array()        # s it still runs
var _herd := PackedInt32Array()
var _row: Array[PackedFloat32Array] = []
var _first := []                         # [places, yaws, states] before anybody moved
var _herds: Array[Dictionary] = []       # {c, r, who, shy, walls}
var _files: Array[Dictionary] = []
var _busy := {}                          # animal -> true
var _mm := []                            # per kind [near MultiMeshInstance3D, far]
var _level: Array = LEVELS.high
var _cars := PackedVector4Array()
var _ways := PackedVector4Array()
var _next := 0.0
var _was := Transform3D()
var _dirty := true
var _rng := RandomNumberGenerator.new()
var _solid: Land
var _files_seen := false


static func joints(id: String) -> Dictionary:
	if _joints.is_empty():
		_joints = JSON.parse_string(FileAccess.get_file_as_string(DIR + "kinds.json"))
	return _joints.get(id, {})


func setup(site: Site, d: Dictionary) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_site = site
	_solid = site.track.land
	_rng.seed = 91
	var biome: String = site.info.get("biome", "")
	for q: Array in d.get("animals", []):
		var id: String = q[0]
		if joints(id).is_empty():
			continue
		var k := _ids.find(id)
		if k < 0:
			k = _ids.size()
			_ids.append(id)
		if q[5] == "file":
			_file(k, q)
		else:
			_add(k, Vector2(q[1], q[2]), float(q[3]), float(q[4]), q[5], false)
	_groups(d)
	for i in _p.size():
		_put(i)
	_first = [_p.duplicate(), _yaw.duplicate()]
	for id in _ids:
		_mm.append(_nodes(id, biome))


func count() -> int:
	return _p.size()


func _add(k: int, p: Vector2, yaw: float, size: float, act: String, loaded: bool) -> int:
	var id := _ids[k]
	var extra := loaded
	if id in ["deer", "reindeer"]:
		extra = _rng.randf() < (0.35 if id == "deer" else 0.8)
	elif id == "cow":
		extra = _rng.randf() < 0.6 and _site.info.get("biome", "") in ["alpine", "pass"]
	_kind.append(k)
	_p.append(p)
	_yaw.append(yaw)
	_size.append(size)
	_w.append(float(_rng.randi() % 4 + (8 if extra else 0) + 16 * (_rng.randi() % 32)))
	_rests.append(1 if act == "rest" else (2 if act == "stand" else 0))
	_state.append(STAY)
	_v.append(0.0)
	_phase.append(_rng.randf())
	_to.append(p)
	_left.append(0.0)
	_herd.append(-1)
	_row.append(PackedFloat32Array())
	return _p.size() - 1


## Camels in a row on a wide round over the dunes.
func _file(k: int, q: Array) -> void:
	var f := {"c": Vector2(q[1], q[2]), "r": float(q[3]), "v": float(q[6]), "a": _rng.randf() * TAU, "who": []}
	for n in int(q[4]):
		var i := _add(k, f.c, 0.0, _rng.randf_range(0.95, 1.06), "stand", true)
		_state[i] = FILE
		f.who.append(i)
	_files.append(f)
	_step_file(f, 0.0)


func _step_file(f: Dictionary, dt: float) -> void:
	f.a = fposmod(float(f.a) + dt * float(f.v) / float(f.r), TAU)
	for n in (f.who as Array).size():
		var i: int = f.who[n]
		var a: float = float(f.a) - n * 4.4 / float(f.r)
		_p[i] = (f.c as Vector2) + Vector2(cos(a), sin(a)) * float(f.r)
		_yaw[i] = -a
		_v[i] = f.v
		_phase[i] = fposmod(_phase[i] + dt * float(f.v) / float(joints(_ids[_kind[i]]).stride), 1.0)
		_put(i)


## Animals that belong together (within 14 m of each other, of a kind), and the fences and walls round them.
func _groups(d: Dictionary) -> void:
	var walls := []
	for l: Array in d.get("lines", []):
		var pts: Array = l[1]
		for i in pts.size() - 1:
			walls.append([Vector2(pts[i][0], pts[i][1]), Vector2(pts[i + 1][0], pts[i + 1][1])])
	for i in _p.size():
		if _herd[i] >= 0 or _state[i] == FILE:
			continue
		var who := [i]
		_herd[i] = _herds.size()
		var k := 0
		while k < who.size():
			for j in range(i + 1, _p.size()):
				if _herd[j] < 0 and _kind[j] == _kind[i] and _state[j] != FILE and _p[j].distance_squared_to(_p[who[k]]) < 196.0:
					_herd[j] = _herds.size()
					who.append(j)
			k += 1
		var lo := _p[i]
		var hi := _p[i]
		for j: int in who:
			lo = lo.min(_p[j])
			hi = hi.max(_p[j])
		var c := (lo + hi) * 0.5
		var r := lo.distance_to(hi) * 0.5
		var near := []
		for w: Array in walls:
			if Geometry2D.get_closest_point_to_segment(c, w[0], w[1]).distance_to(c) < r + 45.0:
				near.append(w)
		_herds.append({"c": c, "r": r, "who": who, "shy": float(KINDS[_ids[_kind[i]]].shy), "walls": near})


func _nodes(id: String, biome: String) -> Array:
	var j := joints(id)
	var tall: float = maxf(float(j.neck[0]), float(j.tail[0]))
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("fore", Vector4(j.fore[0], j.fore[1], j.fore[2], j.fore[3]))
	m.set_shader_parameter("hind", Vector4(j.hind[0], j.hind[1], j.hind[2], j.hind[3]))
	m.set_shader_parameter("neck", Vector4(j.neck[0], j.neck[1], j.neck[2], j.neck[3]))
	m.set_shader_parameter("graze", Vector3(j.graze[0], j.graze[1], j.graze[2]))
	m.set_shader_parameter("tail", Vector2(j.tail[0], j.tail[1]))
	m.set_shader_parameter("rest", float(j.rest))
	m.set_shader_parameter("tall", tall)
	m.set_shader_parameter("amble", clampf(0.3 * float(j.stride) / float(j.fore[0]), 0.2, 0.5))
	m.set_shader_parameter("dapple", 0.35 if id == "cow" and biome in ["alpine", "pass", "highland"] else float(DAPPLE.get(id, 0.0)))
	m.set_shader_parameter("mane", MANES.get(id, Color(0.1, 0.08, 0.06)))
	m.set_shader_parameter("wet", 1.0 if biome == "jungle" else 0.0)
	var set_: Dictionary = COATS.get(id, COATS[""])
	var l: Array = set_.get({"pass": "alpine", "desert": "canyon", "frozen": "arctic"}.get(biome, biome), set_[""])
	var a := PackedColorArray()
	var b := PackedColorArray()
	for i in 8:
		a.append(Color(l[i % l.size()][0]).srgb_to_linear())
		b.append(Color(l[i % l.size()][1]).srgb_to_linear())
	m.set_shader_parameter("coat", a)
	m.set_shader_parameter("patches", b)
	var near: Mesh = load(DIR + id + ".res")
	var out := []
	for mesh: Mesh in [near, near.get_meta("far")]:
		var mi := MultiMeshInstance3D.new()
		mi.name = id + ("_near" if out.is_empty() else "_far")
		mi.multimesh = MultiMesh.new()
		mi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		mi.multimesh.use_custom_data = true
		mi.multimesh.mesh = mesh
		mi.material_override = m
		mi.visible = false
		if tall < 0.6:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		out.append(mi)
	return out


func set_level(level: String) -> void:
	_level = LEVELS.get(level, LEVELS.high)
	_dirty = true


## Its 16 numbers: the place, leaning with the ground, and what it does.
func _put(i: int) -> void:
	var p := _p[i]
	var s := _size[i]
	var sn := sin(_yaw[i]) * s
	var cs := cos(_yaw[i]) * s
	var y := _site.height(p.x, p.y)
	var gx := (_site.height(p.x + 0.6, p.y) - _site.height(p.x - 0.6, p.y)) / 1.2
	var gz := (_site.height(p.x, p.y + 0.6) - _site.height(p.x, p.y - 0.6)) / 1.2
	var v := _v[i]
	var pace := 0.0
	var head := 0.0
	if v > 0.05:
		var j: Dictionary = joints(_ids[_kind[i]])
		pace = minf(v / float(j.walk), 1.0) + clampf((v - float(j.walk) * 1.6) / (float(j.run) * 0.5), 0.0, 1.0)
	elif _rests[i] == 1:
		pace = -1.0
	elif _rests[i] == 0:
		head = 1.0
	_row[i] = PackedFloat32Array([cs, 0.0, sn, p.x, cs * gx - sn * gz, s, sn * gx + cs * gz, y, -sn, 0.0, cs, p.y, _phase[i], pace, head, _w[i]])


func cars(at: PackedVector4Array, way: PackedVector4Array) -> void:
	_cars = at
	_ways = way


func reset() -> void:
	for i in _p.size():
		if _state[i] == FILE:
			continue
		_state[i] = STAY
		_v[i] = 0.0
		_p[i] = _first[0][i]
		_yaw[i] = _first[1][i]
		_put(i)
	_busy.clear()
	_dirty = true


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or _p.is_empty():
		return
	var dt := minf(delta, 0.05)
	var at := cam.global_transform
	var eye := Vector2(at.origin.x, at.origin.z)
	_next -= delta
	if _next <= 0.0:
		_next = 0.2
		_dirty = true
		_look_out()
		# somebody near by takes a few steps
		if _herds.size() > 0:
			for t in 3:
				var h: Dictionary = _herds[_rng.randi() % _herds.size()]
				if (h.c as Vector2).distance_squared_to(eye) < 22500.0:
					_amble((h.who as Array)[_rng.randi() % (h.who as Array).size()], h)
	for f in _files:
		if (f.c as Vector2).distance_squared_to(eye) < 250000.0:
			_step_file(f, dt)
			_dirty = true
	if not _busy.is_empty():
		for i: int in _busy.keys():
			_step(i, dt)
		_dirty = true
	if _dirty or at.origin.distance_squared_to(_was.origin) > 9.0 or at.basis.z.dot(_was.basis.z) < 0.99:
		_was = at
		_dirty = false
		_show(at, eye)


## Who has a car too near?
func _look_out() -> void:
	for h in _herds:
		for n in _cars.size():
			var c := Vector2(_cars[n].x, _cars[n].z)
			var reach: float = float(h.shy) + _cars[n].w * 0.35
			if (h.c as Vector2).distance_to(c) > float(h.r) + reach + 40.0:
				continue
			for i: int in h.who:
				var r := _p[i] - c
				var d := r.length()
				var f := Vector2(_ways[n].x, _ways[n].y)
				# (it minds a car on the road less than one that comes at it)
				var on := r.dot(f)
				var aside := absf(r.x * f.y - r.y * f.x)
				var comes := on > 0.0 and aside < 9.0 and _cars[n].w > 2.0
				if d < (reach if comes else float(h.shy) * 0.62):
					_flee(i, r / maxf(d, 0.1), f, r.x * f.y - r.y * f.x, comes)


func _flee(i: int, away: Vector2, f: Vector2, side: float, comes: bool) -> void:
	var way := away
	if comes:
		way = (Vector2(f.y, -f.x) * (1.0 if side >= 0.0 else -1.0) + away * 0.5).normalized()
	var n := _site.near(_p[i].x, _p[i].y, 30.0)
	if n.i >= 0 and n.d < 22.0:
		var out := Vector2(_site.track.nx[n.i], _site.track.nz[n.i]) * float(n.side)
		way = (way + out * (1.4 - n.d / 22.0)).normalized()
	_to[i] = way.rotated(_rng.randf_range(-0.25, 0.25))
	_left[i] = _rng.randf_range(1.6, 3.4)
	_state[i] = RUN
	_busy[i] = true


func _amble(i: int, h: Dictionary) -> void:
	if _state[i] != STAY or _rests[i] == 1:
		return
	var p := _p[i] + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.5, 5.0)
	if p.distance_to(h.c) > float(h.r) + 2.0:
		p = _p[i].lerp(h.c, 0.4)
	_to[i] = p
	_state[i] = WALK
	_busy[i] = true


func _step(i: int, dt: float) -> void:
	var id := _ids[_kind[i]]
	var j := joints(id)
	var p := _p[i]
	var want := 0.0
	var way := Vector2(sin(_yaw[i]), cos(_yaw[i]))
	if _state[i] == WALK:
		var d := _to[i] - p
		if d.length() < 0.35:
			_state[i] = STAY
		else:
			way = d.normalized()
			want = j.walk
	elif _state[i] == RUN:
		_left[i] -= dt
		way = _to[i]
		want = float(j.run) * (0.9 + 0.2 * fposmod(_w[i] * 0.37, 1.0))
		if _left[i] <= 0.0:
			_state[i] = STAY
	_v[i] = move_toward(_v[i], want, dt * (9.0 if want > _v[i] else 4.5))
	var yaw := atan2(way.x, way.y)
	var turn := wrapf(yaw - _yaw[i], -PI, PI)
	_yaw[i] += clampf(turn, -dt * (5.5 if _state[i] == RUN else 1.8), dt * (5.5 if _state[i] == RUN else 1.8))
	var go := Vector2(sin(_yaw[i]), cos(_yaw[i]))
	if _v[i] > 0.0:
		var q := p + go * _v[i] * dt
		if _free(i, p, q + go * 0.8):
			p = q
		else:
			# round whatever is in the way, or it stops
			_v[i] *= 0.8
			var side := 1.0 if int(_w[i]) & 16 else -1.0
			var found := false
			for a: float in [0.7, -0.7, 1.4, -1.4]:
				var e := go.rotated(a * side)
				if _free(i, p, p + e * 1.6):
					_to[i] = e if _state[i] == RUN else p + e * 2.0
					found = true
					break
			if not found:
				_state[i] = STAY
				_v[i] = 0.0
	_phase[i] = fposmod(_phase[i] + _v[i] * dt / (float(j.stride) * (1.0 + 1.1 * clampf(_v[i] / float(j.run), 0.0, 1.0))), 1.0)
	# never under a car: out of its way, whatever else
	var wide: float = 1.25 + float(KINDS[id].wide)
	for n in _cars.size():
		var r := p - Vector2(_cars[n].x, _cars[n].z)
		var f := Vector2(_ways[n].x, _ways[n].y)
		var on := r.dot(f)
		var lat := r.x * f.y - r.y * f.x
		if on > -3.4 and on < 3.4 + _cars[n].w * 0.06 and absf(lat) < wide:
			p += Vector2(f.y, -f.x) * (1.0 if lat >= 0.0 else -1.0) * (wide - absf(lat))
			_state[i] = RUN
			_left[i] = maxf(_left[i], 1.0)
	_p[i] = p
	if _state[i] == STAY and _v[i] <= 0.0:
		_busy.erase(i)
	_put(i)


## May it go from p to q? Not on the road, not through a fence, wall, house, trunk, nor into deep water.
func _free(i: int, p: Vector2, q: Vector2) -> bool:
	var n := _site.near(q.x, q.y, 25.0)
	if n.d < ROAD and n.d < _site.near(p.x, p.y, 25.0).d:
		return false
	var h: Dictionary = _herds[_herd[i]]
	for w: Array in h.walls:
		if Geometry2D.segment_intersects_segment(p, q, w[0], w[1]) != null:
			return false
	if _solid != null and _solid.gnx > 0:
		var cx := floori(q.x / Land.CELL) - _solid.gx0
		var cz := floori(q.y / Land.CELL) - _solid.gz0
		if cx >= 0 and cz >= 0 and cx < _solid.gnx and cz < _solid.gnz:
			var c := cz * _solid.gnx + cx
			for t in range(_solid.start[c], _solid.start[c + 1]):
				var e := _solid.items[t]
				if e >= 0:
					var r := _solid.round_[e * 4 + 2] + 0.5
					if Vector2(_solid.round_[e * 4], _solid.round_[e * 4 + 1]).distance_squared_to(q) < r * r:
						return false
				else:
					var b := (-1 - e) * 7
					var o := q - Vector2(_solid.box[b], _solid.box[b + 1])
					var sn := _solid.box[b + 4]
					var cs := _solid.box[b + 5]
					if absf(o.x * sn + o.y * cs) < _solid.box[b + 2] + 0.5 and absf(o.x * cs - o.y * sn) < _solid.box[b + 3] + 0.5:
						return false
	return absf(_site.height(q.x, q.y) - _site.height(p.x, p.y)) < 0.9 * maxf(p.distance_to(q), 0.5)


## Fills the MultiMeshes: who is in range and roughly in view.
func _show(at: Transform3D, eye: Vector2) -> void:
	var ahead := Vector2(-at.basis.z.x, -at.basis.z.z).normalized()
	var lists := []
	for k in _ids.size():
		lists.append([PackedFloat32Array(), PackedFloat32Array(), Vector3(INF, INF, INF), -Vector3(INF, INF, INF)])
	for h: Dictionary in _herds:
		var d := (h.c as Vector2).distance_to(eye)
		var id := _ids[_kind[(h.who as Array)[0]]]
		var far: float = _level[1] * float(KINDS[id].far)
		if d - float(h.r) > far + 20.0 or (d > float(h.r) + 60.0 and ((h.c as Vector2) - eye).dot(ahead) < -float(h.r)):
			continue
		for i: int in h.who:
			_pick(i, eye, ahead, far, lists[_kind[i]])
	for f in _files:
		for i: int in f.who:
			_pick(i, eye, ahead, _level[1] * 1.2, lists[_kind[i]])
	for k in _ids.size():
		var l: Array = lists[k]
		for n in 2:
			var mi: MultiMeshInstance3D = _mm[k][n]
			var b: PackedFloat32Array = l[n]
			var c := b.size() / 16
			mi.visible = c > 0
			if c == 0:
				continue
			if mi.multimesh.instance_count < c:
				mi.multimesh.instance_count = nearest_po2(c + 3)
			b.resize(mi.multimesh.instance_count * 16)
			mi.multimesh.buffer = b
			mi.multimesh.visible_instance_count = c
			mi.multimesh.custom_aabb = AABB(l[2], l[3] - l[2]).grow(2.6)


func _pick(i: int, eye: Vector2, ahead: Vector2, far: float, l: Array) -> void:
	var o := _p[i] - eye
	var d := o.length()
	if d > far or (d > 14.0 and o.dot(ahead) < d * 0.25):
		return
	l[0 if d < float(_level[0]) else 1].append_array(_row[i])   # (no `as`: that would append to a copy)
	var r := _row[i]
	var p := Vector3(r[3], r[7], r[11])
	l[2] = (l[2] as Vector3).min(p)
	l[3] = (l[3] as Vector3).max(p)
