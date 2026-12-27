## kit.gd (v8.0): the trackside kit: its pieces (assets/real/models/trackside.glb, made by tools/real/road/kit.py),
## their materials, and batches of them.
## ------------------------------------------------------------------
## A piece stands in the frame x along the track, y up, z away from the track, metres.
##   Kit.mesh("tecpro") -> Mesh             with its materials, LODs made by the import
##   var b := Kit.Batch.new(chunk m)        many pieces: one MultiMesh a piece and patch of ground
##   b.add("tecpro", xform, tint, battered 0..1)
##   b.build(root, "barriers")              -> the MultiMeshInstance3Ds, named <prefix>-<piece>-<n>
extends RefCounted

const Kit = preload("res://world/real/kit.gd")
const FILE := "res://assets/real/models/trackside.glb"
## pieces that cast no shadow
const NO_SHADOW := ["fence_net", "banner", "block_paint", "led_board", "bollard", "bench", "bin", "hydrant", "cone", "extinguishers", "sign_street", "stand_side", "stand_front", "stand_back", "pit_awning"]
## how far away small things are still drawn (m); the rest always
const FAR := {"bollard": 130.0, "bench": 160.0, "bin": 140.0, "hydrant": 120.0, "cone": 140.0, "extinguishers": 160.0, "sign": 220.0, "sign_street": 160.0, "signal": 260.0,
	"stand_scaffold": 260.0, "stand_side": 260.0, "pit_perch": 300.0}

static var _meshes := {}
static var _mats := {}
static var _lock := Mutex.new()


static func mat(which: String) -> Material:
	_lock.lock()
	var m: ShaderMaterial = _mats.get(which)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = load("res://world/real/shaders/%s.gdshader" % {"kit": "kit", "thin": "kit_thin", "banner": "kit_banner", "net": "kit_net", "clean": "kit",
			"sign": "kit_sign", "led": "kit_sign", "screen": "kit_sign", "light": "kit_light", "glass": "kit_glass"}[which])
		var tex := func(p: String) -> Texture2D: return load("res://assets/real/tex/" + p)
		match which:
			"banner":
				m.set_shader_parameter("banner_tex", tex.call("tr_banners/albedo.jpg"))
			"net":
				m.set_shader_parameter("net_tex", tex.call("tr_fence/albedo.png"))
			"sign", "led", "screen":
				m.set_shader_parameter("sign_tex", tex.call("tr_signs/albedo.png"))
				if which != "sign":
					m.set_shader_parameter("glow", 1.8 if which == "led" else 1.1)
				if which == "screen":
					m.set_shader_parameter("cell", Vector2(0.0, 2.0))
			"light", "glass":
				pass
			_:
				for k: String in ["albedo", "normal", "arm"]:
					m.set_shader_parameter(k + "_tex", tex.call("tr_trackside/%s.jpg" % k))
		if which in ["kit", "thin", "clean", "banner"]:
			m.set_shader_parameter("macro_tex", tex.call("tr_road_macro/map.png"))
		if which == "clean":
			m.set_shader_parameter("scrapes", 0.0)
			m.set_shader_parameter("grime", 0.4)
		_mats[which] = m
	_lock.unlock()
	return m


static func mesh(piece: String) -> Mesh:
	_lock.lock()  # (Godot's Mutex may be locked again by the same thread: mat() does)
	if _meshes.is_empty():
		var root: Node = (load(FILE) as PackedScene).instantiate()
		for n in root.get_children():
			if n is MeshInstance3D:
				var m: Mesh = n.mesh
				for i in m.get_surface_count():
					var old := m.surface_get_material(i)
					m.surface_set_material(i, mat(old.resource_name if old != null else "kit"))
				_meshes[String(n.name)] = m
		root.free()
	var out: Mesh = _meshes.get(piece)
	_lock.unlock()
	if out == null:
		push_error("no kit piece " + piece)
	return out


class Batch:
	var cell := 170.0
	var data := {}  # piece -> {chunk Vector2i -> PackedFloat32Array (16 floats an instance)}

	func _init(p_cell := 170.0) -> void:
		cell = p_cell

	func add(piece: String, x: Transform3D, tint := Color.WHITE, battered := 0.5) -> void:
		var by: Dictionary = data.get_or_add(piece, {})
		var key := Vector2i(floori(x.origin.x / cell), floori(x.origin.z / cell))
		if not by.has(key):
			by[key] = PackedFloat32Array()
		var b := x.basis
		by[key].append_array([b.x.x, b.y.x, b.z.x, x.origin.x, b.x.y, b.y.y, b.z.y, x.origin.y, b.x.z, b.y.z, b.z.z, x.origin.z, tint.r, tint.g, tint.b, battered])

	func count(piece: String) -> int:
		var n := 0
		for k: Vector2i in data.get(piece, {}):
			n += data[piece][k].size() / 16
		return n

	func build(root: Node3D, prefix: String) -> void:
		for piece: String in data:
			var n := 0
			var m: Mesh = Kit.mesh(piece)
			if m == null:
				continue
			for key: Vector2i in data[piece]:
				var buf: PackedFloat32Array = data[piece][key]
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true
				mm.mesh = m
				mm.instance_count = buf.size() / 16
				mm.buffer = buf
				var mi := MultiMeshInstance3D.new()
				mi.name = "%s-%s-%d" % [prefix, piece, n]
				mi.multimesh = mm
				if FAR.has(piece):
					mi.visibility_range_end = FAR[piece] + cell * 0.5
				if NO_SHADOW.has(piece):
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mi)
				n += 1
