## plants_view.gd (v8.0): the plants around the camera (made and filled by world/real/plants.gd).
## ------------------------------------------------------------------
## Every model of the kit has one MultiMesh for its near and one for its middle form. All plants wait in small cells
## as ready numbers; when the camera has moved or turned a little, the cells in reach are strung together into those
## MultiMeshes again (well under a millisecond). So the number of draw calls is that of the models in sight, and nothing
## is drawn for plants that are out of reach or behind the camera. The exact distances are the shader's work.
extends Node3D

const CELL := {"tree": 32.0, "bush": 24.0, "grass": 12.0}
const STEP := {"near": 5.0, "mid": 12.0}   # m the camera moves until a set is filled again
const TURN := 0.3                          # rad it turns until then
const BEHIND := 34.0                       # m: middle plants behind the camera up to here (their shadows fall into view)

var _cells := {}   # {what: {cell: {"lo": y, "hi": y, model: PackedFloat32Array}}}
var _names := {}   # {what: {model: true}}
var _sets := []    # [{what, lod, ends, to, mis: {model: MultiMeshInstance3D}, at, dir}]
var _share := {}


## One plant (its 16 numbers) of a model; before model() is called for it.
func put(what: String, key: String, x: float, y: float, z: float, one: PackedFloat32Array) -> void:
	if not _cells.has(what):
		_cells[what] = {}
		_names[what] = {}
	_names[what][key] = true
	var g: Dictionary = _cells[what]
	var c := Vector2i(floori(x / CELL[what]), floori(z / CELL[what]))
	if not g.has(c):
		g[c] = {"lo": y, "hi": y}
	var d: Dictionary = g[c]
	d.lo = minf(d.lo, y)
	d.hi = maxf(d.hi, y)
	if not d.has(key):
		d[key] = PackedFloat32Array()
	d[key].append_array(one)


func models(what: String) -> Array:
	return _names.get(what, {}).keys()


func model(what: String, lod: String, key: String, mesh: Mesh, mat: Material, ends: String) -> void:
	var set_ := {}
	for s: Dictionary in _sets:
		if s.what == what and s.ends == ends:
			set_ = s
	if set_.is_empty():
		set_ = {"what": what, "lod": lod, "ends": ends, "to": 0.0, "mis": {}, "at": Vector3(INF, 0.0, 0.0), "dir": Vector2.ZERO}
		_sets.append(set_)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.name = "%s_%s_%s" % [what, lod, key.replace("|", "_")]
	mi.multimesh = mm
	mi.material_override = mat
	mi.visible = false
	set_.mis[key] = mi
	add_child(mi)


## ends: {"treenear": [from, to], ...}; share: how much of what is shown; shadow: what throws one (its middle form does).
func set_up(ends: Dictionary, share: Dictionary, shadow: Dictionary) -> void:
	_share = share
	for s: Dictionary in _sets:
		var e: Array = ends[s.ends]
		s.to = float(e[1]) if e[1] > e[0] else 0.0
		s.at = Vector3(INF, 0.0, 0.0)
		for key: String in s.mis:
			var mi: MultiMeshInstance3D = s.mis[key]
			mi.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if s.lod == "mid" and shadow[s.what]
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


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
	for s: Dictionary in _sets:
		var step: float = STEP[s.lod]
		var at: Vector3 = s.at
		if at.x != INF and p.distance_squared_to(at) < step * step and (dir == s.dir or absf(dir.angle_to(s.dir)) < TURN and dir != Vector2.ZERO):
			continue
		s.at = p
		s.dir = dir
		_fill(s, p, dir, step)


func _fill(s: Dictionary, p: Vector3, dir: Vector2, step: float) -> void:
	var g: Dictionary = _cells.get(s.what, {})
	var cell: float = CELL[s.what]
	var reach: float = s.to + step
	var share: float = _share[s.what]
	var bufs := {}
	var lo := INF
	var hi := -INF
	if s.to > 0.0:
		var behind := -(BEHIND if s.lod == "mid" else 8.0) - cell * 0.71 - step
		for i in range(floori((p.x - reach) / cell), floori((p.x + reach) / cell) + 1):
			for k in range(floori((p.z - reach) / cell), floori((p.z + reach) / cell) + 1):
				var c := Vector2i(i, k)
				if not g.has(c):
					continue
				var to := Vector2((i + 0.5) * cell - p.x, (k + 0.5) * cell - p.z)
				var gap := Vector2(maxf(absf(to.x) - cell * 0.5, 0.0), maxf(absf(to.y) - cell * 0.5, 0.0))
				if gap.length_squared() > reach * reach or to.dot(dir) < behind:
					continue
				var d: Dictionary = g[c]
				lo = minf(lo, d.lo)
				hi = maxf(hi, d.hi)
				for key: String in d:
					if not s.mis.has(key):
						continue
					if not bufs.has(key):
						bufs[key] = PackedFloat32Array()
					if share >= 1.0:
						bufs[key].append_array(d[key])
					else:
						bufs[key].append_array(d[key].slice(0, ceili(d[key].size() / 16 * share) * 16))
	var box := AABB(Vector3(p.x - reach - 6.0, lo - 2.0, p.z - reach - 6.0), Vector3(reach * 2.0 + 12.0, hi - lo + 26.0, reach * 2.0 + 12.0))
	for key: String in s.mis:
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
