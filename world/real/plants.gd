## plants.gd (v8.0): the trees, hedges, flowers and grass around a real track.
extends RefCounted

const DIR := "res://assets/real/models/plants/"
const SHADER = preload("res://world/shaders/plants.gdshader")

static var _kit: Dictionary = {}
static var _mats: Dictionary = {}
static var _lock := Mutex.new()


## What the kit has: {id: [{tris: [near, middle], h, r, kind}, ...one for each variant]}.
static func kit() -> Dictionary:
	_lock.lock()
	if _kit.is_empty():
		_kit = JSON.parse_string(FileAccess.get_file_as_string(DIR + "kit.json"))
	_lock.unlock()
	return _kit


static func mesh(id: String, v: int, lod: int) -> ArrayMesh:
	return load("%s%s_%d_%d.res" % [DIR, id, v, lod])


static func material(from: float, to: float, sway := 1.0) -> ShaderMaterial:
	var key := "%s|%s|%s" % [from, to, sway]
	_lock.lock()
	var m: ShaderMaterial = _mats.get(key)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("leaf_albedo", load(DIR + "leaves_albedo.png"))
		m.set_shader_parameter("leaf_normal", load(DIR + "leaves_normal.png"))
		m.set_shader_parameter("from", from)
		m.set_shader_parameter("to", to)
		m.set_shader_parameter("sway", sway)
		_mats[key] = m
	_lock.unlock()
	return m


## One plant on its own (pictures, tests).
static func single(id: String, v := 0, lod := "0") -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh(id, v, int(lod))
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_custom_data(0, Color(0.5, 0.0, 0.3, float(kit()[id][v].h) / 32.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material(0.0, 0.0)
	return mi
