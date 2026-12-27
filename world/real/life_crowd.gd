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
extends Node3D

const DIR := "res://assets/real/models/life/"
const SHADER = preload("res://world/real/life_people.gdshader")
const FAR_SHADER = preload("res://world/real/life_people_far.gdshader")
const CELL := 7.0
const AREA := 90.0
const FADE := 2.5
## near, mid: how far (m) the two meshes reach; share: how many of the people are there; shadow: do they cast one
const LEVELS := {
	"ultra": {"near": 22.0, "mid": 48.0, "share": 1.0, "shadow": true},
	"high": {"near": 13.0, "mid": 30.0, "share": 1.0, "shadow": true},
	"medium": {"near": 8.0, "mid": 22.0, "share": 0.8, "shadow": true},
	"low": {"near": 0.0, "mid": 12.0, "share": 0.5, "shadow": false},
}
static var _kit := {}
## Pictures and tests: everybody cheers as if a car came by at this speed (0..1).
static var always := -1.0

var mats := {}
var rows := PackedFloat32Array()   # 16 numbers a person, as MultiMesh.buffer has them
var who := PackedByteArray()       # the look
var rank := PackedFloat32Array()   # 0..1: with a smaller share those above it stay at home
var _cells := {}                   # Vector2i -> [middle, radius, {look: rows}]
var _live := {"near": [], "mid": []}
var _room := {}
var _shown := {"near": [], "mid": []}
var _level := {}
var _share := -1.0
var _was := Vector3.INF
var _trail := Vector3.INF
var _rush := 0.0


static func kit() -> Dictionary:
	if _kit.is_empty():
		_kit = JSON.parse_string(FileAccess.get_file_as_string(DIR + "kit.json"))
	return _kit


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


## Everybody is there: makes the pictures' MultiMeshes and the empty ones of the two meshes.
func done() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var k := kit()
	var seconds := PackedFloat32Array()
	for s: float in k.seconds:
		seconds.append(s)
	for lod: String in ["near", "mid", "far"]:
		var m := ShaderMaterial.new()
		m.shader = FAR_SHADER if lod == "far" else SHADER
		m.set_shader_parameter("bones", load(DIR + "bones.res"))
		m.set_shader_parameter("colours", load(DIR + "colours.png"))
		m.set_shader_parameter("seconds", seconds)
		m.set_shader_parameter("fade", FADE)
		if lod == "far":
			var p := PackedVector4Array()
			for q: Array in k.far.poses:
				p.append(Vector4(q[1], q[2], q[3], 0.0))
			m.set_shader_parameter("poses", p)
			m.set_shader_parameter("looks", float((k.looks as Array).size()))
			m.set_shader_parameter("far_parts", load(DIR + "far_parts.png"))
			m.set_shader_parameter("far_shape", load(DIR + "far_shape.png"))
			m.set_shader_parameter("cells", Vector2(float(k.far.across), ceilf(p.size() * (k.looks as Array).size() * 8.0 / float(k.far.across))))
		else:
			m.set_shader_parameter("faces", load(DIR + "faces.png"))
			m.set_shader_parameter("folds", load(DIR + "folds.png"))
		mats[lod] = m
	for lod: String in ["near", "mid"]:
		for i in (k.looks as Array).size():
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s_%s" % [lod, k.looks[i]]
			mi.multimesh = _multi(load("%s%s_%d.res" % [DIR, k.looks[i], 0 if lod == "near" else 1]))
			mi.material_override = mats[lod]
			mi.visible = false
			add_child(mi)
			(_live[lod] as Array).append(mi)
			_room[mi] = 0
	set_level("high")


## The level of detail and how many come (LEVELS).
func set_level(level: String) -> void:
	_level = LEVELS.get(level, LEVELS.high)
	mats.near.set_shader_parameter("to", _level.near)
	mats.mid.set_shader_parameter("from", _level.near)
	mats.mid.set_shader_parameter("to", _level.mid)
	mats.far.set_shader_parameter("from", _level.mid)
	for mi: MultiMeshInstance3D in _live.near:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi: MultiMeshInstance3D in _live.mid:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _level.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		var by: Dictionary = cell[2]
		if not by.has(who[i]):
			by[who[i]] = PackedFloat32Array()
		by[who[i]].append_array(r)  # (no `as`: that would append to a copy)
		var a := Vector2i(floori(p.x / AREA), floori(p.z / AREA))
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
