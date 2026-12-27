## plants.gd (v8.0): the trees, bushes, hedges, flowers and grass around a real track.
## ------------------------------------------------------------------
## What and where: data/sites/<id>/plants.json (tools/real/plants/positions.py: the real trees of the map, filled up by
## rules). The models, their textures and pictures: assets/real/models/plants/ (tools/real/plants/, a kit that every
## track can use: kit.json has its species). Heights come from site.height() here, so the ground may change.
##
## A plant shows one of three things by its own distance to the camera, dissolving from one to the next in the shaders:
##   near     the full model                   up to q.real.plant_near
##   middle   a light model                    up to q.real.plant_far; it also throws the shadows up to SHADE
##   far      a picture that faces the camera  beyond (shadows: from SHADE), a FAR_CELL chunk in one draw call
## Near and middle plants stand in one MultiMesh a model, filled with what is around the camera while it moves
## (world/real/plants_view.gd): some forty draw calls wherever one looks, however many plants the map has.
## Bushes change earlier than trees (BUSH), hedges and flower beds have no picture and end at LOW_END, grass blades
## only grow up to q.real.grass from the camera.
##
## Another layer can keep plants off its things: node.set_meta("keep_clear", [[x, z, radius], ...]) before this one builds.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const DIR := "res://assets/real/models/plants/"
const SHADER = preload("res://world/shaders/plants.gdshader")
const FAR_SHADER = preload("res://world/shaders/plants_far.gdshader")
const View = preload("res://world/real/plants_view.gd")
const Trackside = preload("res://world/real/trackside.gd")
const FAR_CELL := {"tree": 512.0, "bush": 1536.0}
const FADE := 7.0          # m over which one model dissolves into the next
const SHADE := 0.4         # shadows: from the light model up to this share of the way from plant_near to plant_far, then the card
const BUSH := 0.62         # bushes use this share of the trees' distances
const LOW_END := 150.0     # m: hedges, flowers and agaves are drawn up to here (at quality high)
const STEEP := 1.9         # no tree on ground steeper than this (rise over run)
## How far a species gives way to the wind (1 = a palm's fronds).
const SWAY := {"cypress": 0.55, "hedge": 0.12, "planter": 0.1, "agave": 0.05, "umbrella_pine": 0.6, "pine": 0.6, "olive": 0.7, "evergreen": 0.6, "lawn": 0.5,
	"date_palm": 0.9, "palm_slim": 1.15, "fan_palm": 1.0, "wild_grass": 0.9, "plane": 0.75}
## How much fuller its leaves get with every mipmap (far off the edge of a thin leaf would fall under the cut).
const THICKEN := {"umbrella_pine": 0.07, "pine": 0.08, "plane": 0.02, "cypress": 0.12, "olive": 0.42, "evergreen": 0.24, "feather": 0.3,
	"date_palm": 0.2, "palm_slim": 0.16, "fan_palm": 0.05, "dwarf_palm": 0.05, "scrub": 0.36, "oleander": 0.3, "bush": 0.26,
	"bougainvillea": 0.24, "hedge": 0.24, "planter": 0.24}
## Its colour against the pictures of its leaves (tools/real/plants/far.gd bakes it into the far ones).
const TONE := {"lawn": Color(0.80, 0.84, 0.74), "hedge": Color(0.60, 0.66, 0.62), "evergreen": Color(0.84, 0.82, 0.86), "bush": Color(0.86, 0.86, 0.88), "plane": Color(0.86, 0.88, 0.80),
	"planter": Color(0.70, 0.74, 0.70), "cypress": Color(0.86, 0.90, 0.88), "feather": Color(0.80, 0.82, 0.76), "bougainvillea": Color(0.94, 0.92, 0.94)}
## These lie on the ground: they lean with it.
const FLAT := {"hedge": true, "planter": true, "lawn": true, "wild_grass": true, "flowers_pink": true, "flowers_red": true, "flowers_white": true,
	"flowers_orange": true}

static var _kit: Dictionary = {}
static var _lock := Mutex.new()


static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	if not FileAccess.file_exists(site.path("plants.json")):
		return
	var root := RealTrack.root(node, "plants")
	var data: Dictionary = site.json("plants")
	var names: Array = data.species
	var k := kit()
	var mats := {}
	var clear := _clear_grid(node.get_meta("keep_clear", []))
	var taken := Trackside.areas(site)
	var boxes: Array[Rect2] = []
	for a in taken:
		var box := Rect2(a[0], Vector2.ZERO)
		for p in a:
			box = box.expand(p)
		boxes.append(box)
	var counts := {"trees": 0, "fill": 0, "grass": 0}
	var view := View.new()
	view.name = "view"
	root.add_child(view)
	for layer: String in ["trees", "fill", "grass"]:
		var what := "tree" if layer == "trees" else "bush" if layer == "fill" else "grass"
		# {[model, variant]: its numbers}, 16 an instance as MultiMesh.buffer has them
		var far := {}
		for it: Array in data.get(layer, []):
			var x := float(it[2])
			var z := float(it[3])
			if not clear.is_empty() and _is_clear(clear, x, z):
				continue
			var on := false
			for j in taken.size():
				if boxes[j].has_point(Vector2(x, z)) and Geometry2D.is_point_in_polygon(Vector2(x, z), taken[j]):
					on = true
					break
			if on:
				continue
			var id: String = names[int(it[0])]
			var m: Dictionary = k[id][int(it[1])]
			var y := site.height(x, z)
			var gx := (site.height(x + 1.5, z) - site.height(x - 1.5, z)) / 3.0
			var gz := (site.height(x, z + 1.5) - site.height(x, z - 1.5)) / 3.0
			var s := float(it[4])
			var flat := FLAT.has(id)
			if layer == "trees" and float(m.h) > 3.6:
				if maxf(absf(gx), absf(gz)) > STEEP:
					continue
				y -= minf(0.35, (absf(gx) + absf(gz)) * 0.25)
			elif not flat:
				y -= minf(0.25, (absf(gx) + absf(gz)) * 0.18)
			if y < 0.35:
				continue # (the sea)
			counts[layer] += 1
			var yaw := deg_to_rad(float(it[5]))
			var c := cos(yaw) * s
			var n := sin(yaw) * s
			var tint := float(it[6]) / 99.0
			var dry := float(it[7]) / 99.0
			# what lies on the ground (hedges, beds, grass) leans with it: sheared, so that hedge pieces still meet
			var ux := gx * c - gz * n if flat else 0.0
			var uz := gx * n + gz * c if flat else 0.0
			var one := PackedFloat32Array([c, 0.0, n, x, ux, s, uz, y, -n, 0.0, c, z,
				tint, dry, fposmod(x * 0.137 + z * 0.291, 1.0), float(m.h) * s / 32.0])
			view.put(what, "%s|%d" % [id, int(it[1])], x, y, z, one)
			if m.has("far") and layer != "grass":
				var w := float(m.far.w) * s
				var cell := Vector2i(floori(x / FAR_CELL[what]), floori(z / FAR_CELL[what]))
				if not far.has(cell):
					far[cell] = PackedFloat32Array()
				far[cell].append_array(PackedFloat32Array([w, 0.0, 0.0, x, 0.0, float(m.far.h) * s, 0.0, y - 0.02, 0.0, 0.0, w, z,
					tint, dry, yaw / TAU, float(m.far.i) / 255.0]))
		_far(root, far, what, mats)
		for key: String in view.models(what):
			var id := key.get_slice("|", 0)
			var v := int(key.get_slice("|", 1))
			for lod: String in ["near", "mid", "shade"] if what != "grass" else ["near"]:
				var ends := what + lod + ("_only" if lod == "mid" and not k[id][v].has("far") else "")
				var mat := _mat(mats, ends, lod, id)
				view.model(what, lod, key, mesh(id, v, 0 if lod == "near" else 1), mat, ends)
	root.set_meta("mats", mats)
	node.stats["plants"] = counts
	apply_quality(node, load("res://world/themes.gd").get_quality("high"))


## Distances, shares and shadows of a quality level (themes.gd: real.plants, plant_near, plant_far, grass).
static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var root: Node3D = node.get_node_or_null("plants")
	if root == null or not root.has_meta("mats"):
		return
	var r: Dictionary = q["real"]
	var near := float(r["plant_near"])
	var far := float(r["plant_far"])
	var share := float(r["plants"])
	var low: bool = int(r["shadow"]) <= 2048
	var ends := {}
	for what: String in ["tree", "bush"]:
		var f := 1.0 if what == "tree" else BUSH
		ends[what + "near"] = [0.0, near * f]
		ends[what + "mid"] = [near * f, far * f]
		ends[what + "far"] = [far * f, 0.0 if what == "tree" else far * f + 260.0]
		# (these have no picture: the light model stays to the end)
		ends[what + "mid_only"] = [near * f, maxf(LOW_END * far / 130.0, far * f)]
	ends["grassnear"] = [0.0, float(r["grass"])]
	# shadows: trees always (without them they float), small things not on low, grass never
	var shade := lerpf(near, far, SHADE)
	ends["treeshade"] = [0.0, shade]
	ends["bushshade"] = [0.0, 0.0 if low else shade * BUSH]
	var mats: Dictionary = root.get_meta("mats")
	for key: String in mats:
		var e: Array = ends[key.get_slice("|", 0)]
		var m: ShaderMaterial = mats[key]
		m.set_shader_parameter("from", e[0])
		m.set_shader_parameter("to", e[1])
		if m.shader == FAR_SHADER:
			m.set_shader_parameter("shade_from", shade)
		m.set_shader_parameter("fade", minf(FADE, maxf(e[1] if e[1] > 0.0 else 99.0, 1.0) * 0.4))
	(root.get_node("view") as View).set_up(ends, {"tree": 1.0, "bush": share, "grass": 1.0})
	for mi: GeometryInstance3D in root.get_children().filter(func(n: Node) -> bool: return n is MultiMeshInstance3D):
		var what: String = mi.get_meta("what")
		var e: Array = ends[what + "far"]
		var reach: float = mi.get_meta("reach")
		mi.visibility_range_begin = maxf(0.0, (shade if what == "tree" else float(e[0])) - FADE - reach)
		mi.visibility_range_end = 0.0 if e[1] == 0.0 else float(e[1]) + reach
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if what == "tree" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The pictures of the plants far away, a chunk in one draw call.
static func _far(root: Node3D, cells: Dictionary, what: String, mats: Dictionary) -> void:
	for cell: Vector2i in cells:
		var b: PackedFloat32Array = cells[cell]
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for i in range(0, b.size(), 16):
			var p := Vector3(b[i + 3], b[i + 7], b[i + 11])
			lo = lo.min(p)
			hi = hi.max(p + Vector3(0.0, b[i + 5], 0.0))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _card()
		mm.instance_count = b.size() / 16
		mm.buffer = b
		mm.custom_aabb = AABB(lo - Vector3(8.0, 1.0, 8.0), hi - lo + Vector3(16.0, 2.0, 16.0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.name = "%s_far_%d_%d" % [what, cell.x, cell.y]
		mi.material_override = _mat(mats, what + "far", "far")
		mi.set_meta("what", what)
		mi.set_meta("reach", Vector2(mm.custom_aabb.size.x, mm.custom_aabb.size.z).length() * 0.5)
		root.add_child(mi)


## One material a species for all that starts and ends at the same distances.
static func _mat(mats: Dictionary, ends: String, lod: String, id := "") -> ShaderMaterial:
	var key := ends + "|" + id
	if not mats.has(key):
		var m := ShaderMaterial.new()
		if lod == "far":
			m.shader = FAR_SHADER
			var tex: Texture2D = load(DIR + "far_albedo.png")
			m.set_shader_parameter("far_albedo", tex)
			m.set_shader_parameter("far_normal", load(DIR + "far_normal.png"))
			m.set_shader_parameter("cells", Vector2(tex.get_width() / 128.0, tex.get_height() / 128.0))
		else:
			_leaves(m)
			m.set_shader_parameter("sway", float(SWAY.get(id, 0.8)))
			m.set_shader_parameter("tone", TONE.get(id, Color.WHITE))
			m.set_shader_parameter("thicken", float(THICKEN.get(id, 0.12)))
		mats[key] = m
	return mats[key]


static func _leaves(m: ShaderMaterial) -> void:
	m.shader = SHADER
	m.set_shader_parameter("leaf_albedo", load(DIR + "leaves_albedo.png"))
	m.set_shader_parameter("leaf_normal", load(DIR + "leaves_normal.png"))


## What the kit has: {id: [{tris: [near, middle], h, r, kind, far: {i, w, h}}, ...one for each variant]}.
static func kit() -> Dictionary:
	_lock.lock()
	if _kit.is_empty():
		_kit = JSON.parse_string(FileAccess.get_file_as_string(DIR + "kit.json"))
	_lock.unlock()
	return _kit


static func mesh(id: String, v: int, lod: int) -> ArrayMesh:
	return load("%s%s_%d_%d.res" % [DIR, id, v, lod])


## The upright card of the far pictures: 1 x 1, standing on its middle.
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


# ---- places other layers keep clear -------------------------------------------------

static func _clear_grid(list: Array) -> Dictionary:
	var g := {}
	for c: Array in list:
		var r := float(c[2])
		for i in range(floori((c[0] - r) / 16.0), floori((c[0] + r) / 16.0) + 1):
			for k in range(floori((c[1] - r) / 16.0), floori((c[1] + r) / 16.0) + 1):
				if not g.has(Vector2i(i, k)):
					g[Vector2i(i, k)] = []
				g[Vector2i(i, k)].append(c)
	return g


static func _is_clear(g: Dictionary, x: float, z: float) -> bool:
	for c: Array in g.get(Vector2i(floori(x / 16.0), floori(z / 16.0)), []):
		if (x - c[0]) * (x - c[0]) + (z - c[1]) * (z - c[1]) < c[2] * c[2]:
			return true
	return false


## One plant on its own (pictures, tests): lod "0", "1" or "far".
static func single(id: String, v := 0, lod := "0") -> MultiMeshInstance3D:
	var m: Dictionary = kit()[id][v]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var mats := {}
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if lod == "far" and m.has("far"):
		mm.mesh = _card()
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(m.far.w, m.far.h, m.far.w)), Vector3.ZERO))
		mm.set_instance_custom_data(0, Color(0.5, 0.0, 0.0, float(m.far.i) / 255.0))
		mi.material_override = _mat(mats, "", "far")
	else:
		mm.mesh = mesh(id, v, 0 if lod == "far" else int(lod))
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_custom_data(0, Color(0.5, 0.0, 0.3, float(m.h) / 32.0))
		mi.material_override = _mat(mats, "", "near", id)
	(mi.material_override as ShaderMaterial).set_shader_parameter("from", 0.0)
	(mi.material_override as ShaderMaterial).set_shader_parameter("to", 0.0)
	mi.extra_cull_margin = 8.0
	return mi
