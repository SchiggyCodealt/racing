## life_crowd.gd (v8.0): draws all the people of a real track, thousands of them, at three levels of detail.
## ------------------------------------------------------------------
##   var c := LifeCrowd.new();  c.add(at, look, dress, clip, up)...;  c.done();  c.set_level(LEVELS.high)
##
## The models (assets/real/models/life/, made by tools/real/life/): 20 looks, each a mesh near by (about 1000 triangles) and a light
## one (about 190), and a picture from eight sides far away. All move by the same clips, on the graphics card (life_people.gdshaderinc).
##   far      one MultiMesh for each AREA m of the town: a card for everybody; those nearer than `mid` hide theirs
##   mid, near   one MultiMesh for each look, filled again whenever the camera comes to other CELLs: only who is in range and in
##            view costs anything. The levels dissolve into each other (each person by its own distance), so nobody pops.
## The people look at the car and cheer when it comes by: `focus` is a point in front of the camera, `rush` its speed.
## Goes on while the race is paused; knows nothing of the simulation.
## (v8.2) The wild tracks have their own kit (assets/real/models/wild/people/, LifeCrowd.new(its folder)): the same looks and more, for
## cold, sand and rain; there people stand on slopes, walk about and step out of a car's way (cars()).
extends Node3D

const DIR := "res://assets/real/models/life/"
const SHADER = preload("res://world/real/life_people.gdshader")
const FAR_SHADER = preload("res://world/real/life_people_far.gdshader")
const FLAG_SHADER = preload("res://world/real/life_flag.gdshader")
const CELL := 7.0
const AREA := 90.0
const FADE := 1.4
const WALK := 17        # the clip of those who walk, and how far (life_people.gdshaderinc)
const WAY := 12.0
## near, mid: how far (m) the two meshes reach; share: how many of the people are there; shadow: do they cast one
const LEVELS := {
	"ultra": {"near": 16.0, "mid": 38.0, "share": 1.0, "shadow": true},
	"high": {"near": 11.0, "mid": 27.0, "share": 1.0, "shadow": true},
	"medium": {"near": 8.0, "mid": 22.0, "share": 0.8, "shadow": true},
	"low": {"near": 0.0, "mid": 12.0, "share": 0.65, "shadow": false},
}
static var _kits := {}
## Pictures and tests: everybody cheers as if a car came by at this speed (0..1).
static var always := -1.0

var dir := DIR
var reach := 0.0                   # m: beyond this nobody is drawn (0: everybody)
var area := AREA                   # (v8.4) m: how much town one far MultiMesh takes; a circuit with its stands far apart takes more
var mats := {}
var rows := PackedFloat32Array()   # 16 numbers a person, as MultiMesh.buffer has them
var who := PackedByteArray()       # the look
var rank := PackedFloat32Array()   # 0..1: with a smaller share those above it stay at home
var flags := PackedFloat32Array()
var lamps := []                    # Transform3D of the street lamps, for the gulls (life_moving.gd)
var _cells := {}                   # Vector2i -> [middle, radius, {look: rows}]
var _live := {"near": [], "mid": []}
var _room := {}
var _shown := {"near": [], "mid": []}
var _level := {}
var _share := -1.0
var _was := Vector3.INF
var _trail := Vector3.INF
var _rush := 0.0


func _init(p_dir := DIR) -> void:
	dir = p_dir


static func kit(p_dir := DIR) -> Dictionary:
	if not _kits.has(p_dir):
		_kits[p_dir] = JSON.parse_string(FileAccess.get_file_as_string(p_dir + "kit.json"))
	return _kits[p_dir]


## A person: at = where (its origin on the ground, or on the seat; -z the way it looks), look = its number in kit.looks,
## dress = [top, bottom, hat, hair, skin, glasses] (rows of colours.png), clip and up = what it does, and when a car comes by.
func add(at: Transform3D, look: int, dress: Array, clip: int, up: int, phase: int, p_rank: float) -> void:
	var b := at.basis
	var o := at.origin
	rows.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z,
		float(int(dress[0]) + 64 * int(dress[1])), float(int(dress[2]) + 16 * int(dress[3]) + 256 * int(dress[4])),
		float(clip + 32 * up + 1024 * int(dress[5])), float((phase & 31) + 32 * look)]))
	who.append(look)
	rank.append(p_rank)


## The flag in this person's right hand (its own numbers as in add); design: the picture of flags.png, size: 1 = 0.95 m wide.
func flag(at: Transform3D, look: int, clip: int, up: int, phase: int, design: int, size: float) -> void:
	var b := at.basis
	var o := at.origin
	flags.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z,
		float(design), roundf(size * 100.0), float(clip + 32 * up), float((phase & 31) + 32 * look)]))


## A flag on a pole of its own: at = the pole's foot, tall = its height, wide = the cloth's width (m).
func pole(at: Vector3, tall: float, wide: float, design: int) -> void:
	flags.append_array(PackedFloat32Array([1.0, 0.0, 0.0, at.x, 0.0, 1.0, 0.0, at.y, 0.0, 0.0, 1.0, at.z,
		float(design), roundf(wide * 100.0), 2000.0, roundf(tall * 100.0)]))


## Everybody is there: makes the pictures' MultiMeshes and the empty ones of the two meshes.
func done() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var k := kit(dir)
	var seconds := PackedFloat32Array()
	for s: float in k.seconds:
		seconds.append(s)
	seconds.resize(24)
	for lod: String in ["near", "mid", "far"]:
		var m := ShaderMaterial.new()
		m.shader = FAR_SHADER if lod == "far" else SHADER
		m.set_shader_parameter("bones", load(dir + "bones.res"))
		m.set_shader_parameter("clips", (k.clips as Array).size())
		m.set_shader_parameter("colours", load(DIR + "colours.png"))
		m.set_shader_parameter("seconds", seconds)
		m.set_shader_parameter("fade", FADE)
		if lod == "far":
			var p := PackedVector4Array()
			for q: Array in k.far.poses:
				p.append(Vector4(q[1], q[2], q[3], 0.0))
			var many := p.size()
			p.resize(4)
			m.set_shader_parameter("poses", p)
			m.set_shader_parameter("first", 4 - many)
			m.set_shader_parameter("looks", float((k.looks as Array).size()))
			m.set_shader_parameter("far_parts", load(dir + "far_parts.png"))
			m.set_shader_parameter("far_shape", load(dir + "far_shape.png"))
			m.set_shader_parameter("cells", Vector2(float(k.far.across), ceilf(many * (k.looks as Array).size() * 8.0 / float(k.far.across))))
		else:
			m.set_shader_parameter("faces", load(DIR + "faces.png"))
			m.set_shader_parameter("folds", load(DIR + "folds.png"))
		mats[lod] = m
	var used := {}
	for w in who:
		used[w] = true
	for lod: String in ["near", "mid"]:
		for i in (k.looks as Array).size():
			if dir != DIR and not used.has(i):
				(_live[lod] as Array).append(null)
				continue
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s_%s" % [lod, k.looks[i]]
			mi.multimesh = _multi(load("%s%s_%d.res" % [DIR if i < int(k.get("own", 1000)) else dir, k.looks[i], 0 if lod == "near" else 1]))
			mi.material_override = mats[lod]
			mi.visible = false
			add_child(mi)
			(_live[lod] as Array).append(mi)
			_room[mi] = 0
	_flags()
	set_level("high")


func _flags() -> void:
	if flags.is_empty():
		return
	var m := ShaderMaterial.new()
	m.shader = FLAG_SHADER
	m.set_shader_parameter("bones", load(dir + "bones.res"))
	m.set_shader_parameter("clips", (kit(dir).clips as Array).size())
	m.set_shader_parameter("seconds", (mats.far as ShaderMaterial).get_shader_parameter("seconds"))
	m.set_shader_parameter("designs", load(DIR + "flags.png"))
	mats.flags = m
	var mi := MultiMeshInstance3D.new()
	mi.name = "flags"
	mi.multimesh = _multi(_flag_mesh())
	_fill(mi.multimesh, flags)
	mi.multimesh.custom_aabb = mi.multimesh.custom_aabb.grow(3.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## A pole (UV.y < 0) and a cloth of 9 x 4 fields: x along it, y down from the pole's top, both 0..1.
static func _flag_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for k in 2:
		for i in 3:
			v.append(Vector3(cos(i * TAU / 3.0), float(k), sin(i * TAU / 3.0)))
			uv.append(Vector2(0.0, -1.0))
	for i in 3:
		var j := (i + 1) % 3
		idx.append_array([i, j, i + 3, j, j + 3, i + 3])
	for x in 10:
		for y in 5:
			v.append(Vector3(x / 9.0, y / 4.0, 0.0))
			uv.append(Vector2(x / 9.0, y / 4.0))
	for x in 9:
		for y in 4:
			var a := 6 + x * 5 + y
			idx.append_array([a, a + 5, a + 1, a + 5, a + 6, a + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## (v8.2) The cars near by, at most 6: where [x, y, z, speed], and which way [x, z, 0, 0].
func cars(where: PackedVector4Array, way: PackedVector4Array) -> void:
	var n := where.size()
	where.resize(6)
	way.resize(6)
	for m: ShaderMaterial in mats.values():
		m.set_shader_parameter("near_cars", n)
		m.set_shader_parameter("cars", where)
		m.set_shader_parameter("ways", way)


## The level of detail and how many come (LEVELS).
func set_level(level: String) -> void:
	_level = LEVELS.get(level, LEVELS.high)
	mats.near.set_shader_parameter("to", _level.near)
	mats.mid.set_shader_parameter("from", _level.near)
	mats.mid.set_shader_parameter("to", _level.mid)
	mats.far.set_shader_parameter("from", _level.mid)
	for mi: MultiMeshInstance3D in _live.near:
		if mi != null:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi: MultiMeshInstance3D in _live.mid:
		if mi != null:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _level.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if has_node("flags"):
		(get_node("flags") as Node3D).visible = level != "low"
	if _share != float(_level.share):
		_share = _level.share
		_sort()
	_shown = {"near": [], "mid": []}


func _sort() -> void:
	_cells.clear()
	for n in get_children():
		if String(n.name).begins_with("far"):
			remove_child(n)
			n.free()
	var far := {}
	for i in who.size():
		if rank[i] > _share:
			continue
		var r := rows.slice(i * 16, i * 16 + 16)
		var p := Vector3(r[3], r[7], r[11])
		var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		if not _cells.has(c):
			_cells[c] = [p, p, {}]
		var cell: Array = _cells[c]
		cell[0] = (cell[0] as Vector3).min(p)
		cell[1] = (cell[1] as Vector3).max(p)
		if (int(r[14]) & 31) == WALK:   # (it goes to and fro along its -z)
			var e := p - Vector3(r[2], r[6], r[10]) * WAY
			cell[0] = (cell[0] as Vector3).min(e)
			cell[1] = (cell[1] as Vector3).max(e)
		var by: Dictionary = cell[2]
		if not by.has(who[i]):
			by[who[i]] = PackedFloat32Array()
		by[who[i]].append_array(r)  # (no `as`: that would append to a copy)
		var a := Vector2i(floori(p.x / area), floori(p.z / area))
		if not far.has(a):
			far[a] = PackedFloat32Array()
		far[a].append_array(r)
	for c: Vector2i in _cells:
		var cell: Array = _cells[c]
		var lo: Vector3 = cell[0]
		var hi: Vector3 = cell[1]
		cell[0] = (lo + hi) * 0.5 + Vector3(0.0, 0.7, 0.0)
		cell[1] = (hi - lo).length() * 0.5 + 1.2
	var card := _card()
	for a: Vector2i in far:
		var mi := MultiMeshInstance3D.new()
		mi.name = "far_%d_%d" % [a.x, a.y]
		mi.multimesh = _multi(card)
		_fill(mi.multimesh, far[a])
		if reach > 0.0:
			mi.multimesh.custom_aabb = mi.multimesh.custom_aabb.grow(WAY)
			mi.visibility_range_end = reach + area * 0.5
		mi.material_override = mats.far
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or _level.is_empty():
		return
	var at := cam.global_position
	var focus := at - cam.global_basis.z * 7.0
	if _was.distance_to(at) > 60.0:  # (another camera, a new start)
		_trail = focus
		_was = at
	var speed := _was.distance_to(at) / maxf(delta, 0.001)
	_was = at
	_rush = lerpf(_rush, clampf((speed - 8.0) / 32.0, 0.0, 1.0), 1.0 - exp(-delta * 2.0))
	_trail = _trail.lerp(focus, 1.0 - exp(-delta * 0.7))
	for m: ShaderMaterial in mats.values():
		m.set_shader_parameter("focus", focus)
		m.set_shader_parameter("trail", _trail)
		m.set_shader_parameter("rush", always if always >= 0.0 else _rush)
	_show(cam, at)


## Which cells are in range and in view: when these change, the meshes' MultiMeshes are filled again.
func _show(cam: Camera3D, at: Vector3) -> void:
	var planes := cam.get_frustum()
	var near := []
	var mid := []
	var reach: float = _level.mid
	var n := ceili((reach + 2.0) / CELL)
	var c := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	for i in range(c.x - n, c.x + n + 1):
		for j in range(c.y - n, c.y + n + 1):
			var cell: Variant = _cells.get(Vector2i(i, j))
			if cell == null:
				continue
			var p: Vector3 = cell[0]
			var r: float = cell[1]
			var d := p.distance_to(at) - r
			if d > reach:
				continue
			var seen := true
			for q: Plane in planes:
				if q.distance_to(p) > r + 1.5:
					seen = false
					break
			if seen:
				mid.append(cell)
				if d < _level.near:
					near.append(cell)
	_put("near", near)
	_put("mid", mid)


func _put(lod: String, cells: Array) -> void:
	if cells.size() == (_shown[lod] as Array).size():
		var same := true
		for i in cells.size():
			if not is_same(cells[i], _shown[lod][i]):
				same = false
				break
		if same:
			return
	_shown[lod] = cells
	var by := {}
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for cell: Array in cells:
		lo = lo.min((cell[0] as Vector3) - Vector3.ONE * (float(cell[1]) + 1.0))
		hi = hi.max((cell[0] as Vector3) + Vector3.ONE * (float(cell[1]) + 1.0))
		for look: int in cell[2]:
			if not by.has(look):
				by[look] = PackedFloat32Array()
			by[look].append_array(cell[2][look])
	for look in (_live[lod] as Array).size():
		var mi: MultiMeshInstance3D = _live[lod][look]
		if mi == null:
			continue
		mi.visible = by.has(look)
		if not by.has(look):
			continue
		var b: PackedFloat32Array = by[look]
		var count := b.size() / 16
		if count > int(_room[mi]):
			_room[mi] = nearest_po2(count + 7)
			mi.multimesh.instance_count = _room[mi]
		b.resize(int(_room[mi]) * 16)
		mi.multimesh.buffer = b
		mi.multimesh.visible_instance_count = count
		mi.multimesh.custom_aabb = AABB(lo, hi - lo)


static func _multi(mesh: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	return mm


static func _fill(mm: MultiMesh, b: PackedFloat32Array) -> void:
	mm.instance_count = b.size() / 16
	mm.buffer = b
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for i in range(0, b.size(), 16):
		var p := Vector3(b[i + 3], b[i + 7], b[i + 11])
		lo = lo.min(p)
		hi = hi.max(p)
	mm.custom_aabb = AABB(lo - Vector3(1.0, 0.8, 1.0), hi - lo + Vector3(2.0, 3.5, 2.0))


## 1 x 1, standing on its middle.
static func _card() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
