## car_real.gd
## ------------------------------------------------------------------
## The realistic cars: their meshes, made by the scripts in tools/real/car/ and packed into one resource a car
## (assets/real/cars/<car>.res), as the rest of the game wants them. A car that has none here keeps its
## look from world/car_shapes.gd (CarBuild and CarModel ask has() first).
##
##   CarReal.has("racer")              # true: it comes from a resource
##   CarReal.warm("racer")             # starts loading it on another thread (so a race's start doesn't wait)
##   CarReal.mesh("racer", "opaque")   # the ArrayMesh: "opaque" (150k triangles, its levels of detail inside), "mid"
##                                     # (rivals and ghosts), "low" (low graphics), "glass", "low_glass", "shadow"
##   CarReal.rig("racer")              # CarBuild.rig's fields, and eye (the driver's eyes), lamps, stripe
##   CarReal.kit("racer", 1)           # the opaque mesh as a CarKit (the upgrades' fitting, the tests)
##   CarReal.material(id) / glass_material()
##
## The meshes are skinned to CarKit's bones and laid out like its own (see car_real.gdshader), in one surface each.
extends RefCounted

const Geo = preload("res://world/geo.gd")
const Kit = preload("res://world/car_kit.gd")
const SHADER = preload("res://world/shaders/car_real.gdshader")
const GLASS := preload("res://world/shaders/car_real_glass.gdshader")

const CARS := ["racer"]
const PATH := "res://assets/real/cars/%s.res"
const ATLAS := "res://assets/real/cars/car_atlas.png"

static var _data: Dictionary = {}
static var _kits: Dictionary = {}
static var _asked: Dictionary = {}


static func has(id: String) -> bool:
	return CARS.has(id)


## Starts loading car `id` (or all of them) in the background.
static func warm(id := "") -> void:
	for c: String in CARS:
		if (id == "" or id == c) and not _data.has(c) and not _asked.has(c):
			_asked[c] = true
			ResourceLoader.load_threaded_request(PATH % c)
			ResourceLoader.load_threaded_request(ATLAS)


static func data(id: String) -> Resource:
	if not _data.has(id):
		var path := PATH % id
		_data[id] = ResourceLoader.load_threaded_get(path) if _asked.has(id) else load(path)
	return _data[id]


static func mesh(id: String, what: String) -> ArrayMesh:
	return data(id).get_meta(what)


static func rig(id: String) -> Dictionary:
	return data(id).get_meta("rig")


static func profile(id: String) -> Dictionary:
	return data(id).get_meta("profile")


static func triangles(m: ArrayMesh) -> int:
	return m.surface_get_array_index_len(0) / 3 if m != null and m.get_surface_count() > 0 else 0


## The AI fleet's body in paint and its dark parts (the wheels are the fleet's own business: CarBuild).
static func fleet(id: String) -> Array:
	var out := []
	for k: String in ["fleet_paint", "fleet_dark"]:
		var d: Dictionary = data(id).get_meta(k)
		var g := Geo.new()
		g.pos = d["pos"]
		g.nor = d["nor"]
		g.idx = d["idx"]
		g.indexed = true
		out.append(g)
	return out


## The opaque (or `glass`) mesh as a CarKit; detail 1 full, 0 light.
static func kit(id: String, detail := 1, glass := false) -> Kit:
	var key := "%s:%d:%s" % [id, detail, glass]
	if _kits.has(key):
		return _kits[key]
	var m := mesh(id, ("glass" if detail > 0 else "low_glass") if glass else ("opaque" if detail > 0 else "low"))
	var a := m.surface_get_arrays(0)
	var k := Kit.new()
	k.pos = a[Mesh.ARRAY_VERTEX]
	k.nor = a[Mesh.ARRAY_NORMAL]
	k.bones = a[Mesh.ARRAY_BONES]
	k.weights = a[Mesh.ARRAY_WEIGHTS]
	k.idx = a[Mesh.ARRAY_INDEX]
	k.col = a[Mesh.ARRAY_COLOR]
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	k.kind.resize(k.pos.size())
	for i in k.pos.size():
		k.col[i] = k.col[i].srgb_to_linear()
		k.kind[i] = roundf(uv2[i].x)
	for t in range(0, k.idx.size() - 2, 3): # (the kit winds the other way)
		var b := k.idx[t + 1]
		k.idx[t + 1] = k.idx[t + 2]
		k.idx[t + 2] = b
	_kits[key] = k
	return k


## A material for car `id`: its decals, stripe and wheels are set; the colours are CarModel's.
static func material(id: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var r := rig(id)
	m.set_shader_parameter("atlas", load(ATLAS))
	m.set_shader_parameter("stripe_half", r.get("stripe", 0.0))
	m.set_shader_parameter("axles", r["axles"])
	var d: Array = data(id).get_meta("decals", [])
	m.set_shader_parameter("decal_count", mini(d.size(), 14))
	for k in 3:
		var a := PackedVector4Array()
		for i in 14:
			a.append(d[i][k] if i < d.size() else Vector4.ZERO)
		m.set_shader_parameter(["decal_a", "decal_b", "decal_c"][k], a)
	return m


static func glass_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLASS
	return m
