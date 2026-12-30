## plants_view.gd (v8.2): the wild plants and rocks around the camera (made and filled by world/wild/plants.gd).
## ------------------------------------------------------------------
## As world/real/plants_view.gd: every model has one MultiMesh for its near and one for its middle form, and one that only
## throws the shadows of what is close by. All plants wait in small cells as ready numbers; when the camera has moved or
## turned a little, the cells in reach and in sight are strung together into those MultiMeshes again. The exact distances are
## the shader's work. Here the cells come ready from plants.bin, and only the wedge the camera sees is taken.
extends Node3D

const Self = preload("res://world/wild/plants_view.gd")
const STEP := {"near": 5.0, "mid": 12.0, "shade": 8.0}   # m the camera moves until a set is filled again
const TURN := 0.3                          # rad it turns until then
const BEHIND := {"near": 5.0, "mid": 0.0, "shade": 30.0}   # m: how far behind the camera (shadows fall into view)

var _cells := {}   # {what: {cell: [lowest, highest, {model: PackedFloat32Array}]}}
var _size := {}    # {what: m}
var _names := {}   # {what: {model: true}}
var _sets := []    # [{what, lod, to, mis: {model: MultiMeshInstance3D}, at, dir}]
var _share := {}


## A run of plants of one model in one cell; before model() is called for it.
func put(what: String, m: int, cell: Vector2i, lo: float, hi: float, buf: PackedFloat32Array) -> void:
	if not _cells.has(what):
		_cells[what] = {}
		_names[what] = {}
		_size[what] = float(load("res://world/wild/plants.gd").CLASSES[what].cell)
	_names[what][m] = true
	var g: Dictionary = _cells[what]
	if not g.has(cell):
		g[cell] = [lo, hi, {}]
	var d: Array = g[cell]
	d[0] = minf(d[0], lo)
	d[1] = maxf(d[1], hi)
	d[2][m] = buf


func models(what: String) -> Array:
	return _names.get(what, {}).keys()


## The plants of a class in the cell of (x, z): {model: numbers}, for what a car touches.
func around(what: String, x: float, z: float) -> Dictionary:
	if not _cells.has(what):
		return {}
	var s: float = _size[what]
	var d: Variant = _cells[what].get(Vector2i(floori(x / s), floori(z / s)))
	return d[2] if d != null else {}


func model(what: String, lod: String, m: int, mesh: Mesh, mat: Material) -> void:
	var set_ := {}
	for s: Dictionary in _sets:
		if s.what == what and s.lod == lod:
			set_ = s
	if set_.is_empty():
		set_ = {"what": what, "lod": lod, "to": 0.0, "mis": {}, "at": Vector3(INF, 0.0, 0.0), "dir": Vector2.ZERO}
		_sets.append(set_)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.name = "%s_%s_%d" % [what, lod, m]
	mi.multimesh = mm
	mi.material_override = mat
	mi.visible = false
	mi.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if lod == "shade"
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	set_.mis[m] = mi
	add_child(mi)


## ends: {"treenear": [from, to], ...}, to <= from: not shown; share: how much of what is shown.
func set_up(ends: Dictionary, share: Dictionary) -> void:
	_share = share
	for s: Dictionary in _sets:
		var e: Array = ends[s.what + s.lod]
		s.from = float(e[0])
		s.to = float(e[1]) if e[1] > e[0] else 0.0
		s.at = Vector3(INF, 0.0, 0.0)


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000 # after the camera


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	var f := -cam.global_basis.z
	var dir := Vector2(f.x, f.z)
	dir = dir.normalized() if dir.length() > 0.6 else Vector2.ZERO # (looking down: everything around)
	var size := get_viewport().get_visible_rect().size
	var half := atan(tan(deg_to_rad(cam.fov * 0.5)) * size.x / maxf(size.y, 1.0)) + TURN + 0.06
	for s: Dictionary in _sets:
		var step: float = STEP[s.lod]
		var at: Vector3 = s.at
		if at.x != INF and p.distance_squared_to(at) < step * step and (dir == s.dir or absf(dir.angle_to(s.dir)) < TURN and dir != Vector2.ZERO):
			continue
		s.at = p
		s.dir = dir
		_fill(s, p, dir, step, half)


func _fill(s: Dictionary, p: Vector3, dir: Vector2, step: float, half: float) -> void:
	var g: Dictionary = _cells.get(s.what, {})
	var cell: float = _size.get(s.what, 32.0)
	var reach: float = s.to + step
	var inner: float = maxf(0.0, float(s.from) - step - 8.0)
	var share: float = _share[s.what]
	var bufs := {}
	var lo := INF
	var hi := -INF
	if s.to > 0.0:
		var behind: float = -BEHIND[s.lod] - cell * 0.71 - step
		# the wedge's two edges, moved outwards by what the camera may do until the next time
		var wedge: bool = s.lod != "shade" and half < 1.4 and dir != Vector2.ZERO
		var el := dir.rotated(half - PI / 2.0)
		var er := dir.rotated(PI / 2.0 - half)
		var out: float = -(cell * 0.71 + step + float(BEHIND[s.lod]))
		for i in range(floori((p.x - reach) / cell), floori((p.x + reach) / cell) + 1):
			for k in range(floori((p.z - reach) / cell), floori((p.z + reach) / cell) + 1):
				var c := Vector2i(i, k)
				if not g.has(c):
					continue
				var to := Vector2((i + 0.5) * cell - p.x, (k + 0.5) * cell - p.z)
				var gap := Vector2(maxf(absf(to.x) - cell * 0.5, 0.0), maxf(absf(to.y) - cell * 0.5, 0.0))
				if gap.length_squared() > reach * reach or to.dot(dir) < behind:
					continue
				if wedge and (to.dot(el) < out or to.dot(er) < out):
					continue
				if inner > 0.0 and Vector2(absf(to.x) + cell * 0.5, absf(to.y) + cell * 0.5).length() < inner:
					continue
				var d: Array = g[c]
				lo = minf(lo, d[0])
				hi = maxf(hi, d[1])
				var of: Dictionary = d[2]
				for key: int in of:
					if not bufs.has(key):
						bufs[key] = PackedFloat32Array()
					if share >= 1.0:
						bufs[key].append_array(of[key])
					else:
						bufs[key].append_array(of[key].slice(0, ceili(of[key].size() / 16 * share) * 16))
	var box := AABB(Vector3(p.x - reach - 6.0, lo - 2.0, p.z - reach - 6.0), Vector3(reach * 2.0 + 12.0, hi - lo + 40.0, reach * 2.0 + 12.0))
	for key: int in s.mis:
		var mi: MultiMeshInstance3D = s.mis[key]
		mi.visible = bufs.has(key)
		if not mi.visible:
			continue
		var b: PackedFloat32Array = bufs[key]
		var mm := mi.multimesh
		var n := b.size() / 16
		if mm.instance_count < n: # (room in steps: a new size is a new buffer on the card)
			mm.instance_count = (n / 64 + 1) * 64
		b.resize(mm.instance_count * 16)
		mm.buffer = b
		mm.visible_instance_count = n
		mm.custom_aabb = box
