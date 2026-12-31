## village_kit.gd (v8.2): the models of the wild places (assets/real/models/wild/, made by tools/real/wild_places/) and their materials.
## ------------------------------------------------------------------
##   var kit := WildKit.of("alpine")            the materials dressed for a biome (snow, dust, moss, lamps), shared by all layers
##   kit.mesh("chalet_a", "near") -> Mesh       a level of a model: base, near, snow, move_<part>; null when it has none
##   kit.place(root, "chalet_a", xform, paint)  the model as nodes (base, near details, snow), with their ranges
##   kit.many(root, "bale", xforms, paints)     the same thing many times: a MultiMesh a chunk
##   kit.mesh("chalet_a", "shade")              the simple shape that throws its shadow (tools/real/wild_places/bake_shade.gd), null: it does so itself;
##                                              many(..., shades) gathers them, shades.build() makes them
##   WildKit.info("chalet_a")                   its entry of kinds.json: size [x0, x1, z0, z1, high], box, round, smoke, light
extends RefCounted

const Self = preload("res://world/wild/village_kit.gd")
const Shade = preload("res://world/wild/shade.gd")
const DIR := "res://assets/real/models/wild/"
const TEX := "res://assets/real/tex/tr_wildplaces/"
const CHUNK := 260.0
const NEAR_CHUNK := 80.0
## A model without a simple shape for its shadow: up to so many triangles (one; all of its kind) it goes to the patch's shadow as it is.
const PLAIN := 2600
const PLAIN_ALL := 60000
## Surfaces that are small things on a model (lamps, railings, panes): how far they are seen (m); they throw no shadow.
const SMALL := {"glow": 230.0, "cut": 300.0, "glass": 260.0}

## What the place does to everything people have built there. dust: colour (sRGB) and strength; lamps: share of the lit windows, their power.
const LOOKS := {
	"alpine": {"snow": 0.35, "dust": Color(0.36, 0.30, 0.22, 0.45), "moss": 0.12, "lamps": 0.12, "power": 0.8},
	"pass": {"snow": 0.55, "dust": Color(0.42, 0.40, 0.37, 0.4), "moss": 0.15, "lamps": 0.22, "power": 0.9},
	"desert": {"snow": 0.0, "dust": Color(0.62, 0.36, 0.22, 0.75), "moss": 0.0, "lamps": 0.05, "power": 0.6},
	"canyon": {"snow": 0.0, "dust": Color(0.60, 0.34, 0.20, 0.7), "moss": 0.0, "lamps": 0.2, "power": 0.9},
	"autumn": {"snow": 0.0, "dust": Color(0.33, 0.24, 0.15, 0.5), "moss": 0.42, "lamps": 0.2, "power": 0.8},
	"arctic": {"snow": 1.0, "dust": Color(0.75, 0.80, 0.88, 0.5), "moss": 0.0, "lamps": 0.85, "power": 2.6},
	"highland": {"snow": 0.0, "dust": Color(0.24, 0.20, 0.13, 0.5), "moss": 0.5, "lamps": 0.35, "power": 1.0},
	"pinewood": {"snow": 0.0, "dust": Color(0.42, 0.34, 0.23, 0.4), "moss": 0.2, "lamps": 0.1, "power": 0.7},
	"dunes": {"snow": 0.0, "dust": Color(0.80, 0.62, 0.40, 0.8), "moss": 0.0, "lamps": 0.12, "power": 0.8},
	"frozen": {"snow": 1.0, "dust": Color(0.78, 0.82, 0.88, 0.5), "moss": 0.0, "lamps": 0.55, "power": 1.5},
	"jungle": {"snow": 0.0, "dust": Color(0.45, 0.22, 0.12, 0.75), "moss": 0.62, "lamps": 0.55, "power": 1.4},
	# (v8.3) the walled tracks
	"farmland": {"snow": 0.0, "dust": Color(0.30, 0.25, 0.16, 0.35), "moss": 0.25, "lamps": 0.06, "power": 0.6},
	"vineyards": {"snow": 0.0, "dust": Color(0.58, 0.46, 0.31, 0.45), "moss": 0.06, "lamps": 0.06, "power": 0.7},
	"speedway": {"snow": 0.0, "dust": Color(0.38, 0.33, 0.24, 0.25), "moss": 0.05, "lamps": 0.7, "power": 1.6},
	"quarry": {"snow": 0.0, "dust": Color(0.66, 0.56, 0.40, 0.75), "moss": 0.0, "lamps": 0.05, "power": 0.6},
	"bay": {"snow": 0.0, "dust": Color(0.55, 0.46, 0.34, 0.3), "moss": 0.05, "lamps": 0.4, "power": 1.2},
	"city": {"snow": 0.0, "dust": Color(0.20, 0.20, 0.21, 0.3), "moss": 0.0, "lamps": 0.7, "power": 2.0},
	"cliffs": {"snow": 0.0, "dust": Color(0.30, 0.27, 0.20, 0.35), "moss": 0.3, "lamps": 0.08, "power": 0.7},
	"beach": {"snow": 0.0, "dust": Color(0.76, 0.66, 0.48, 0.35), "moss": 0.0, "lamps": 0.04, "power": 0.6},
	# (v8.4) the real circuits
	"parkland": {"snow": 0.0, "dust": Color(0.30, 0.25, 0.16, 0.3), "moss": 0.2, "lamps": 0.05, "power": 0.6},
	"styria": {"snow": 0.0, "dust": Color(0.33, 0.28, 0.19, 0.3), "moss": 0.15, "lamps": 0.05, "power": 0.6},
	"sarthe": {"snow": 0.0, "dust": Color(0.42, 0.34, 0.22, 0.35), "moss": 0.12, "lamps": 0.5, "power": 1.4},
}
static var _kits := {}
static var _meshes := {}
static var _kinds := {}
static var _lock := Mutex.new()

var biome := ""
var look: Dictionary
var mats := {}


## snowy: everything there lies under snow, whatever the biome has elsewhere.
static func of(p_biome: String, snowy := false) -> Self:
	_lock.lock()
	var key := p_biome + ("*" if snowy else "")
	var k: Self = _kits.get(key)
	if k == null:
		k = Self.new()
		k._dress(p_biome, snowy)
		_kits[key] = k
	_lock.unlock()
	return k


static func info(id: String) -> Dictionary:
	_lock.lock()
	if _kinds.is_empty():
		_kinds = JSON.parse_string(FileAccess.get_file_as_string(DIR + "kinds.json"))
	_lock.unlock()
	return _kinds.get(id, {})


static func mesh(id: String, level := "base") -> Mesh:
	_lock.lock()
	if not _meshes.has(id):
		_meshes[id] = load(DIR + id + ".res") if ResourceLoader.exists(DIR + id + ".res") else null
		if _meshes[id] == null:
			push_warning("no model " + id)
	if level == "shade" and not _meshes.has(id + "|shade"):
		var path := DIR + "shade/" + id + ".res"
		_meshes[id + "|shade"] = load(path) if ResourceLoader.exists(path) else null
	var m: Mesh = _meshes[id]
	var simple: Mesh = _meshes.get(id + "|shade")
	_lock.unlock()
	if level == "shade":
		return simple
	if m == null or level == "base":
		return m if m != null and m.get_surface_count() > 0 else null
	return m.get_meta(level) if m.has_meta(level) else null


func _dress(p_biome: String, snowy := false) -> void:
	biome = p_biome
	look = (LOOKS.get(biome, LOOKS.alpine) as Dictionary).duplicate()
	if snowy:
		look.snow = 1.0
		look.dust = LOOKS.frozen.dust
	elif float(look.snow) < 0.8:
		look.snow = 0.0
	for w: String in ["arch", "many"]:
		var s := ShaderMaterial.new()
		s.shader = load("res://world/wild/village_%s.gdshader" % ("build" if w == "arch" else "many"))
		s.set_shader_parameter("albedo_tex", load(TEX + "albedo.jpg"))
		s.set_shader_parameter("nr_tex", load(TEX + "nr.jpg"))
		s.set_shader_parameter("snow", look.snow)
		s.set_shader_parameter("dust", look.dust)
		s.set_shader_parameter("moss", Color(0.36, 0.42, 0.20, look.moss))
		s.set_shader_parameter("lamps", look.lamps)
		s.set_shader_parameter("lamp_power", look.power)
		mats[w] = s
	var c := ShaderMaterial.new()
	c.shader = load("res://world/wild/village_cut.gdshader")
	c.set_shader_parameter("cut_tex", load(TEX + "cut.png"))
	mats["cut"] = c
	var g := StandardMaterial3D.new()
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.vertex_color_use_as_albedo = true
	g.albedo_color = Color(1.4, 1.6, 1.7, 0.16)
	g.roughness = 0.04
	g.metallic_specular = 0.9
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["glass"] = g
	var l := StandardMaterial3D.new()
	l.vertex_color_use_as_albedo = true
	l.albedo_color = Color(1.6, 1.6, 1.6)
	l.emission_enabled = true
	l.emission = Color(1.0, 0.66, 0.32)
	l.emission_energy_multiplier = 0.25 + (3.5 if biome == "arctic" else 1.2 * float(look.power) * smoothstep(0.1, 0.6, float(look.lamps)))
	l.roughness = 0.3
	mats["glow"] = l


func dress(mi: GeometryInstance3D, m: Mesh, crowd := false) -> void:
	if mi is MultiMeshInstance3D or m.get_surface_count() == 1:
		if m.get_surface_count() == 1:
			mi.material_override = _mat(m.surface_get_name(0) if m is ArrayMesh else "arch", crowd)
			return
	for i in m.get_surface_count():
		(mi as MeshInstance3D).set_surface_override_material(i, _mat((m as ArrayMesh).surface_get_name(i), crowd))


func _mat(what: String, crowd: bool) -> Material:
	return mats["many" if crowd and what == "arch" else what]


## A model where it stands: returns its nodes {level: MeshInstance3D}. near: how far its details are seen (m).
func place(root: Node3D, id: String, at: Transform3D, paint := Color.WHITE, near := 95.0, far := 0.0) -> Dictionary:
	var out := {}
	for level: String in ["base", "near", "snow"]:
		var m := Self.mesh(id, level)
		if m == null or (level == "snow" and float(look.snow) < 0.5):
			continue
		var mi := MeshInstance3D.new()
		mi.name = "%s_%s_%d" % [id, level, root.get_child_count()]
		mi.mesh = m
		mi.transform = at
		dress(mi, m)
		mi.set_instance_shader_parameter("own_paint", paint)
		if level == "near":
			mi.visibility_range_end = near
			mi.visibility_range_end_margin = 6.0
			mi.set_meta("near", true)
		elif far > 0.0:
			mi.visibility_range_end = far
		if level == "snow":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		out[level] = mi
	return out


## The same thing many times. Every surface is an own MultiMesh (a MultiMesh has one material) for each cluster of them, `chunk` m wide
## (the near details: smaller ones, so that few are drawn); returns the nodes, each with the meta "index": the places in `xforms` its
## instances have. far: how far it is seen; its lamps, railings and panes not so far.
func many(root: Node3D, id: String, xforms: Array, paints: Array = [], far := 260.0, near := 70.0, shadow := true, chunk := CHUNK, shades: Shade = null) -> Array:
	var cells := {"base": clusters(xforms, chunk)}
	cells["snow"] = cells.base
	var out := []
	var simple := Self.mesh(id, "shade") if shadow and shades != null else null
	var gathered := simple != null
	var faces := PackedVector3Array()
	if simple != null:
		faces = simple.get_faces()
	elif shadow and shades != null:   # no simple shape: small things as they are, all kinds of a patch in one draw call
		faces = _casting(id)
		gathered = faces.size() / 3 <= PLAIN and faces.size() / 3 * xforms.size() <= PLAIN_ALL and not faces.is_empty()
	if gathered:
		for x: Transform3D in xforms:
			shades.add(faces, x, far if simple == null and far < 500.0 else 0.0)
	for level: String in ["base", "near", "snow"]:
		var m := Self.mesh(id, level) as ArrayMesh
		if m == null or (level == "snow" and float(look.snow) < 0.5):
			continue
		if level == "near":
			cells["near"] = clusters(xforms, NEAR_CHUNK)
		for s in m.get_surface_count():
			var part := surface(id, level, s)
			var what := m.surface_get_name(s)
			var end := near if level == "near" else far
			if level == "base" and SMALL.has(what) and m.get_surface_count() > 1:
				end = minf(end if end > 0.0 else INF, float(SMALL[what]) * (3.0 if what == "glow" and float(look.power) > 2.0 else 1.0))
			var n := 0
			for list: PackedInt32Array in cells[level]:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true
				mm.mesh = part
				mm.instance_count = list.size()
				var lo := Vector3(INF, INF, INF)
				var hi := -lo
				for k in list.size():
					var x: Transform3D = xforms[list[k]]
					mm.set_instance_transform(k, x)
					mm.set_instance_custom_data(k, paints[list[k]] if paints.size() > list[k] else Color.WHITE)
					lo = lo.min(x.origin)
					hi = hi.max(x.origin)
				var r := maxf(part.get_aabb().size.length(), 0.5)
				mm.custom_aabb = AABB(lo, hi - lo).grow(r)
				var mi := MultiMeshInstance3D.new()
				mi.name = "%s_%s%d_%d" % [id, level, s, n]
				n += 1
				mi.multimesh = mm
				mi.material_override = _mat(what, true)
				if end > 0.0:
					mi.visibility_range_end = end + (hi - lo).length() * 0.5
					if end < 600.0:
						mi.set_meta("reach", mi.visibility_range_end)
				if level == "near":
					mi.set_meta("near", true)
				if not shadow or gathered or level != "base" or SMALL.has(what):
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.set_meta("index", list)
				root.add_child(mi)
				out.append(mi)
	return out


## What of a model throws a shadow, as corners of triangles.
static func _casting(id: String) -> PackedVector3Array:
	var m := Self.mesh(id, "base") as ArrayMesh
	var out := PackedVector3Array()
	if m != null:
		for s in m.get_surface_count():
			if not SMALL.has(m.surface_get_name(s)):
				out.append_array(surface(id, "base", s).get_faces())
	return out


## Which stand together: groups at most `wide` m across, begun at the first that is in none yet; very many are cut along a grid.
static func clusters(xforms: Array, wide: float) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var mid := PackedVector2Array()
	var cells := {}
	for i in xforms.size():
		var o: Vector3 = (xforms[i] as Transform3D).origin
		var p := Vector2(o.x, o.z)
		var c := -1
		if xforms.size() > 400:
			c = cells.get_or_add(Vector2i((p / wide).floor()), out.size())
		else:
			for k in mid.size():
				if p.distance_squared_to(mid[k]) < wide * wide * 0.25:
					c = k
					break
			if c < 0:
				c = out.size()
		if c == out.size():
			out.append(PackedInt32Array())
			mid.append(p)
		out[c].append(i)
	return out


static var _parts := {}


## One surface of a level as a mesh of its own (the mesh itself when it is the only one).
static func surface(id: String, level: String, s: int) -> Mesh:
	var m := Self.mesh(id, level) as ArrayMesh
	if m.get_surface_count() == 1:
		return m
	var key := "%s|%s|%d" % [id, level, s]
	_lock.lock()
	if not _parts.has(key):
		var a := ArrayMesh.new()
		a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(s), [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		_parts[key] = a
	var out: Mesh = _parts[key]
	_lock.unlock()
	return out
