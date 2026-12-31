## plants.gd (v8.2): the trees, bushes, rocks and grass of invented land (docs/3d-offroad.md).
## ------------------------------------------------------------------
## What and where: data/sites/<id>/plants.json (the kinds, their colours, snow line, what grass grows) and plants.bin
## (tens of thousands of places, packed), both made by tools/land/plants.py. The models and their pictures: assets/real/models/plants/wild/
## (tools/real/plants/wild_*.py). The drawing follows world/real/plants.gd (Monaco's kit, which stays as it is):
##
##   near     the full model                   up to q.real.plant_near x the class's share
##   middle   a light model                    up to q.real.plant_far x the class's share; it also throws the shadows up to SHADE
##   far      a picture that faces the camera  beyond, a FAR_CELL chunk in one draw call (CLASSES with "far")
##
## Near and middle ones stand in one MultiMesh a model, filled with what is around the camera (world/wild/plants_view.gd).
## Grass, heath and flowers are one carpet that moves with the camera (plants_grass.gd). Cars push bushes and grass aside and
## tear off leaves (plants_push.gd, by TrackMesh.touchers).
##
## Fields (v8.3, class "crop"): pieces of rows LONG m long and squares of corn SIDE m wide (tools/real/plants/wild_crops.py), near and middle like the
## others, without shadows; far away plain ridges and slabs (plants_crop.gdshader), a chunk of all kinds in one or two draw calls.
##
## Rocks: assets/real/models/plants/wild/rock_*.res, kinds of rock in plants.json "rock" (one a biome).
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const View = preload("res://world/wild/plants_view.gd")
const Grass = preload("res://world/wild/plants_grass.gd")
const Push = preload("res://world/wild/plants_push.gd")
const SHADER = preload("res://world/wild/plants.gdshader")
const FAR_SHADER = preload("res://world/wild/plants_far.gdshader")
const ROCK_SHADER = preload("res://world/wild/plants_rock.gdshader")
const CROP_SHADER = preload("res://world/wild/plants_crop.gdshader")
const DIR := "res://assets/real/models/plants/wild/"
## By the class number in plants.bin. near, far: share of the trees' distances; cell: m, for the view; pic: far pictures up to this many m
## beyond (0 = as far as one sees), -1 none; shade: throws shadows; soft: gives way to cars; share: thinned by q.real.plants
const CLASSES := {
	"tree": {"near": 1.0, "far": 1.0, "cell": 32.0, "pic": 0.0, "shade": true, "share": false},
	"bush": {"near": 0.55, "far": 0.62, "cell": 24.0, "pic": 320.0, "shade": true, "share": true},
	"low": {"near": 0.45, "far": 0.75, "cell": 20.0, "pic": -1.0, "shade": true, "share": true},
	"rock": {"near": 0.75, "far": 4.2, "cell": 64.0, "pic": -1.0, "shade": true, "share": false},
	"pebble": {"near": 0.35, "far": 0.60, "cell": 20.0, "pic": -1.0, "shade": false, "share": true},
	"crop": {"near": 0.85, "far": 0.95, "cell": 32.0, "pic": -1.0, "shade": false, "share": false},
}
const ORDER: PackedStringArray = ["tree", "bush", "low", "rock", "pebble", "crop"]
const FAR_CELL := {"tree": 512.0, "bush": 1024.0}
const CROP_CELL := 640.0
const CORNERS := 24 # of a far piece
const FADE := 9.0          # m over which one model gives way to the next, branch by branch
const SHADE := 0.2         # shadows: from the light model up to this share of the way from near to far, then the far picture
## Places so thickly planted that less has to do: near: share of the distance up to which a tree is the full model; shade: instead of SHADE.
const SPARE := {"vineyards": {"near": 0.72, "shade": -0.12}, "sarthe": {"near": 0.72, "shade": 0.06}, "styria": {"near": 0.8, "shade": 0.1}}

static var _kit: Dictionary = {}
static var _lock := Mutex.new()


static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	if not FileAccess.file_exists(site.path("plants.bin")):
		return
	var root := RealTrack.root(node, "plants")
	var info: Dictionary = site.json("plants")
	var raw := FileAccess.get_file_as_bytes(site.path("plants.bin"))
	raw = raw.slice(4).decompress(raw.decode_u32(0), FileAccess.COMPRESSION_DEFLATE)
	var view := View.new()
	view.name = "view"
	root.add_child(view)
	var mats := {}
	var far_mat := _far_mat(info)
	var counts := _read(site, info, raw, view, root, far_mat)
	for what in ORDER:
		for m: int in view.models(what):
			var id: String = info.models[m][0]
			var v := int(info.models[m][1])
			for lod: String in ["near", "mid", "shade"]:
				if lod == "shade" and not CLASSES[what].shade:
					continue
				var key := what + lod
				view.model(what, lod, m, mesh(id, v, 0 if lod == "near" else 1), _mat(mats, info, key, m))
	var push := Push.new()
	push.name = "push"
	root.add_child(push)
	push.setup(node, view, info)
	var grass: Grass = null
	if info.has("grass") and not (info.grass as Array).is_empty():
		grass = Grass.new()
		grass.name = "grass"
		root.add_child(grass)
		var ground := node.get_node_or_null("land/near")
		grass.setup(site, info, raw, push.map, ground.get("mat") if ground != null else null)
	for key: String in mats:
		if mats[key].shader == SHADER:
			mats[key].set_shader_parameter("push", push.map)
	root.set_meta("mats", mats)
	root.set_meta("far_mat", far_mat)
	root.set_meta("spare", SPARE.get(site.info.get("biome", ""), {}))
	node.stats["plants"] = counts
	apply_quality(node, load("res://world/themes.gd").get_quality("high"))


## plants.bin: runs (class, cell x, cell z, model, count), then the plants of all runs in their order, 3 numbers each: x and z (16 bits each, over the
## grid's width), y (cm over the lowest) with scale and turn, tint with hue and lean. Each run becomes the numbers of a MultiMesh.
static func _read(site: Site, info: Dictionary, raw: PackedByteArray, view: View, root: Node3D, far_mat: ShaderMaterial) -> Dictionary:
	var runs := raw.decode_u32(0)
	var n := raw.decode_u32(4)
	var at := 16
	var run := raw.slice(at, at + runs * 20).to_int32_array()
	at += runs * 20
	var a := raw.slice(at, at + n * 4).to_int32_array()
	var b := raw.slice(at + n * 4, at + n * 8).to_int32_array()
	var c := raw.slice(at + n * 8, at + n * 12).to_int32_array()
	var kx: float = float(info.wide) / 65535.0
	var kz: float = float(info.deep) / 65535.0
	var x0: float = info.x0
	var y0: float = info.y0
	var z0: float = info.z0
	var turns := PackedFloat32Array()
	for i in 256:
		turns.append(cos(i * TAU / 256.0))
	var counts := {}
	var far := {}
	var p := 0
	for r in runs:
		var o := r * 5
		var what := ORDER[run[o]]
		var m := run[o + 3]
		var count := run[o + 4]
		counts[what] = counts.get(what, 0) + count
		var buf := PackedFloat32Array()
		buf.resize(count * 16)
		var which := m / 255.0
		var lo := INF
		var hi := -INF
		var w := 0
		for i in range(p, p + count):
			var qa := a[i]
			var qb := b[i]
			var qc := c[i]
			var x := x0 + (qa & 0xffff) * kx
			var z := z0 + ((qa >> 16) & 0xffff) * kz
			var y := y0 + (qb & 0xffff) * 0.01
			var s := ((qb >> 16) & 0xff) * 0.01
			var t := (qb >> 24) & 0xff
			var cs := turns[t] * s
			var sn := turns[(t + 192) & 0xff] * s
			buf[w] = cs
			buf[w + 2] = sn
			buf[w + 3] = x
			buf[w + 5] = s
			buf[w + 7] = y
			buf[w + 8] = -sn
			buf[w + 10] = cs
			buf[w + 11] = z
			var lean := (qc >> 16) & 0xffff
			if lean != 0x8080:
				var gx := ((lean & 0xff) - 128) * 0.0125
				var gz := ((lean >> 8) - 128) * 0.0125
				buf[w + 4] = gx * cs - gz * sn
				buf[w + 6] = gx * sn + gz * cs
			buf[w + 12] = (qc & 0xff) / 255.0
			buf[w + 13] = ((qc >> 8) & 0xff) / 255.0
			buf[w + 14] = fposmod(x * 0.137 + z * 0.291, 1.0)
			buf[w + 15] = which
			lo = minf(lo, y)
			hi = maxf(hi, y)
			w += 16
		p += count
		var cell := Vector2i(run[o + 1], run[o + 2])
		view.put(what, m, cell, lo, hi, buf)
		if FAR_CELL.has(what) and info.far[m] != null:
			var big := Vector2i((Vector2(cell) * float(CLASSES[what].cell) / float(FAR_CELL[what])).floor())
			var key := [what, big]
			if not far.has(key):
				far[key] = [PackedFloat32Array(), INF, -INF]
			far[key][0].append_array(buf)
			far[key][1] = minf(far[key][1], lo)
			far[key][2] = maxf(far[key][2], hi)
		elif what == "crop":
			var key := [what, Vector2i((Vector2(cell) * float(CLASSES[what].cell) / CROP_CELL).floor()), _corners(info.models[m])]
			if not far.has(key):
				far[key] = [PackedFloat32Array(), INF, -INF]
			far[key][0].append_array(buf)
			far[key][1] = minf(far[key][1], lo)
			far[key][2] = maxf(far[key][2], hi)
	for key: Array in far:
		if key[0] == "crop":
			_far_crop(root, key[1], far[key], info, key[2])
			continue
		_far(root, key[0], key[1], far[key], far_mat)
	return counts


## The pictures of the plants far away, a chunk in one draw call.
static func _far(root: Node3D, what: String, cell: Vector2i, of: Array, base: ShaderMaterial) -> void:
	var size: float = FAR_CELL[what]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _card()
	mm.instance_count = (of[0] as PackedFloat32Array).size() / 16
	mm.buffer = of[0]
	mm.custom_aabb = AABB(Vector3(cell.x * size - 24.0, float(of[1]) - 2.0, cell.y * size - 24.0), Vector3(size + 48.0, float(of[2]) - float(of[1]) + 42.0, size + 48.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.name = "%s_far_%d_%d" % [what, cell.x, cell.y]
	mi.material_override = base if what == "tree" else base.get_meta("bush")
	mi.set_meta("what", what)
	mi.set_meta("reach", size * 0.75)
	root.add_child(mi)


## The fields far away, a chunk of all kinds in one or two draw calls: every piece a ridge or a slab.
static func _far_crop(root: Node3D, cell: Vector2i, of: Array, info: Dictionary, corners: int) -> void:
	if not root.has_meta("crop_mat"):
		root.set_meta("crop_mat", _crop_mat(info))
		root.set_meta("crop_mesh", {8: _crop_mesh(8), CORNERS: _crop_mesh(CORNERS)})
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = root.get_meta("crop_mesh")[corners]
	mm.instance_count = (of[0] as PackedFloat32Array).size() / 16
	mm.buffer = of[0]
	mm.custom_aabb = AABB(Vector3(cell.x * CROP_CELL - 9.0, float(of[1]) - 2.0, cell.y * CROP_CELL - 9.0), Vector3(CROP_CELL + 18.0, float(of[2]) - float(of[1]) + 6.0, CROP_CELL + 18.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.name = "crop_far_%d_%d_%d" % [corners, cell.x, cell.y]
	mi.material_override = root.get_meta("crop_mat")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("what", "crop")
	mi.set_meta("reach", CROP_CELL * 0.75)
	root.add_child(mi)


## How many corners the far form of a model has: two faces for a piece of one row, six for the others.
static func _corners(e: Array) -> int:
	var k: Array = kit()[e[0]]
	return CORNERS if k[0].kind == "tile" or int((k[int(e[1])].far as Array)[3]) > 1 else 8


## The mesh of the far pieces: four-sided faces whose corners stand in the material's picture "forms", a line for each model.
static func _crop_mesh(corners: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var n := PackedVector3Array()
	v.resize(corners)
	for i in corners:
		n.append(Vector3.UP)
		uv.append(Vector2(i, 0.0))
	for q in corners / 4:
		idx.append_array([q * 4, q * 4 + 1, q * 4 + 2, q * 4 + 1, q * 4 + 3, q * 4 + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Colours and forms of all the crops, a line for each model of the track.
static func _crop_mat(info: Dictionary) -> ShaderMaterial:
	var many: int = info.models.size()
	var forms := Image.create_empty(CORNERS * 2, many, false, Image.FORMAT_RGBAF)
	var looks := Image.create_empty(3, many, false, Image.FORMAT_RGBAF)
	for i in many:
		var e: Array = info.models[i]
		var k: Dictionary = kit()[e[0]][int(e[1])]
		if not k.has("far"):
			continue
		_form(forms, i, kit()[e[0]][0].kind == "tile", k.far)
		var c: Array = info.look.get(e[2], {}).get("far", [[0.1, 0.15, 0.03], [0.05, 0.07, 0.02]])
		var rough := minf(0.12 * float(k.far[1]), 0.16)
		for j in 3:
			var rgb: Vector3 = _v3(c[j]) if j < c.size() else Vector3.ZERO
			looks.set_pixel(j, i, Color(rgb.x, rgb.y, rgb.z, rough))
	var m := ShaderMaterial.new()
	m.shader = CROP_SHADER
	m.set_shader_parameter("forms", ImageTexture.create_from_image(forms))
	m.set_shader_parameter("looks", ImageTexture.create_from_image(looks))
	return m


## The far form of a piece of a row along x (a tent with a narrow top; or several) or of a square field (a lid with its four sides): corners (alpha: 0 at
## the foot .. 1 on top), then their normals. of: [width, height, length, rows, m from row to row], as tools/real/plants/wild_crops.py gives it.
static func _form(into: Image, line: int, square: bool, of: Array) -> void:
	var high := float(of[1])
	var half := float(of[2]) * 0.5
	var at := [0]
	var quad := func(p: Array, q: Array, shade: Array) -> void:
		for i in 4:
			var n: Vector3 = (q[i] as Vector3).normalized()
			into.set_pixel(at[0], line, Color(p[i].x, p[i].y, p[i].z, shade[i]))
			into.set_pixel(at[0] + CORNERS, line, Color(n.x, n.y, n.z))
			at[0] += 1
	if square:
		var top := [Vector3(-half, high, -half), Vector3(half, high, -half), Vector3(-half, high, half), Vector3(half, high, half)]
		quad.call(top, [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], [1.0, 1.0, 1.0, 1.0])
		for e: Array in [[0, 1, Vector3.FORWARD], [2, 3, Vector3.BACK], [0, 2, Vector3.LEFT], [1, 3, Vector3.RIGHT]]:
			var a: Vector3 = top[e[0]]
			var b: Vector3 = top[e[1]]
			var o: Vector3 = e[2]
			quad.call([a, b, a - Vector3(0.0, high, 0.0), b - Vector3(0.0, high, 0.0)], [o + Vector3.UP, o + Vector3.UP, o + Vector3.UP * 0.3, o + Vector3.UP * 0.3], [0.9, 0.9, 0.0, 0.0])
		return
	var w := float(of[0]) * 0.5
	for r in mini(int(of[3]), CORNERS / 8):
		var z := (r - (float(of[3]) - 1.0) * 0.5) * float(of[4])
		for s: float in [-1.0, 1.0]:
			quad.call([Vector3(-half, high, z + s * w * 0.12), Vector3(half, high, z + s * w * 0.12), Vector3(-half, 0.0, z + s * w), Vector3(half, 0.0, z + s * w)],
				[Vector3(0.0, 1.0, s * 0.35), Vector3(0.0, 1.0, s * 0.35), Vector3(0.0, 0.45, s), Vector3(0.0, 0.45, s)], [1.0, 1.0, 0.0, 0.0])


## Distances, shares and shadows of a quality level (themes.gd: real.plants, plant_near, plant_far, grass).
static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var root: Node3D = node.get_node_or_null("plants")
	if root == null or not root.has_meta("mats"):
		return
	var r: Dictionary = q["real"]
	var near := float(r["plant_near"])
	var far := float(r["plant_far"])
	var low: bool = int(r["shadow"]) <= 2048
	var spare: Dictionary = root.get_meta("spare")
	var shade := lerpf(near, far, float(spare.get("shade", SHADE)))
	var ends := {}
	var share := {}
	var from := {}
	for what: String in CLASSES:
		var c: Dictionary = CLASSES[what]
		var full: float = near * c.near * (float(spare.get("near", 1.0)) if what == "tree" else 1.0)
		ends[what + "near"] = [0.0, full]
		ends[what + "mid"] = [full, far * c.far]
		# shadows: trees and big rocks always (without them they float), small things not on low
		ends[what + "shade"] = [0.0, shade if what in ["tree", "rock"] else 0.0 if low else shade * (0.62 if what == "bush" else 0.35)]
		share[what] = float(r["plants"]) if c.share else 1.0
		from[what] = far * c.far
	var mats: Dictionary = root.get_meta("mats")
	for key: String in mats:
		_reach(mats[key], ends[key.get_slice("|", 0)])
	if root.has_meta("crop_mat"):
		_reach(root.get_meta("crop_mat"), [from["crop"], 0.0])
	var fm: ShaderMaterial = root.get_meta("far_mat")
	for what: String in ["tree", "bush"]:
		var m: ShaderMaterial = fm if what == "tree" else fm.get_meta("bush")
		_reach(m, [from[what], 0.0 if CLASSES[what].pic == 0.0 else from[what] + CLASSES[what].pic * far / 130.0])
		m.set_shader_parameter("shade_from", shade)
	(root.get_node("view") as View).set_up(ends, share)
	if root.has_node("grass"):
		(root.get_node("grass") as Grass).set_up(float(r["grass"]) * 1.35)
	for mi: GeometryInstance3D in root.get_children().filter(func(n: Node) -> bool: return n is MultiMeshInstance3D):
		var what: String = mi.get_meta("what")
		var reach: float = mi.get_meta("reach")
		var stop: float = 0.0 if CLASSES[what].pic == 0.0 or what == "crop" else from[what] + CLASSES[what].pic * far / 130.0
		mi.visibility_range_begin = maxf(0.0, (shade if what == "tree" else from[what]) - FADE - reach)
		mi.visibility_range_end = 0.0 if stop == 0.0 else stop + reach
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if what == "tree" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _reach(m: ShaderMaterial, e: Array) -> void:
	m.set_shader_parameter("from", e[0])
	m.set_shader_parameter("to", e[1])
	m.set_shader_parameter("fade", minf(FADE, maxf(e[1] if e[1] > 0.0 else 99.0, 1.0) * 0.3))


# ---- materials ---------------------------------------------------------------------

## One material a model (its number in plants.json) for each class and distance.
static func _mat(mats: Dictionary, info: Dictionary, ends: String, model: int) -> ShaderMaterial:
	var key := "%s|%d" % [ends, model]
	if mats.has(key):
		return mats[key]
	var e: Array = info.models[model]
	var of: Dictionary = kit()[e[0]][int(e[1])]
	var m := ShaderMaterial.new()
	if kit()[e[0]][0].kind == "rock":
		rock_mat(m, info.rock)
	else:
		leaf_mat(m, info.look.get(e[2], {}), of)
	m.set_shader_parameter("snow", _snow(info, e[2]))
	mats[key] = m
	return m


static func leaf_mat(m: ShaderMaterial, look: Dictionary, model: Dictionary) -> void:
	m.shader = SHADER
	m.set_shader_parameter("leaf_albedo", load(DIR + "leaves_albedo.png"))
	m.set_shader_parameter("leaf_normal", load(DIR + "leaves_normal.png"))
	m.set_shader_parameter("height", float(model.h))
	var t := _tones(look)
	m.set_shader_parameter("tone_a", t[0])
	m.set_shader_parameter("tone_m", t[1])
	m.set_shader_parameter("tone_b", t[2])
	m.set_shader_parameter("vary", Vector2(look.get("vary", 0.3), look.get("vout", 0.15)))
	m.set_shader_parameter("bark_tone", _v3(look.get("bark", [1, 1, 1])))
	if look.has("bark_top"):
		m.set_shader_parameter("bark_top", _v3(look.bark_top))
		m.set_shader_parameter("bark_at", Vector2(look.bark_at[0], look.bark_at[1]))
	m.set_shader_parameter("sway", float(look.get("sway", 0.7)))
	m.set_shader_parameter("thicken", float(look.get("thicken", 0.03)))
	m.set_shader_parameter("glow_through", float(look.get("glow", 0.5)))
	m.set_shader_parameter("soft", clampf(1.5 - float(model.h) * 0.22, 0.0, 1.0) * float(look.get("soft", 1.0)))


## The leaves' colours against their picture: [lush, between, dry or turned].
static func _tones(look: Dictionary) -> Array[Vector3]:
	var a := _v3(look.get("a", [1, 1, 1]))
	var b := _v3(look.get("b", look.get("a", [1, 1, 1])))
	return [a, _v3(look.m) if look.has("m") else (a + b) * 0.5, b]


static func rock_mat(m: ShaderMaterial, rock: Dictionary) -> void:
	m.shader = ROCK_SHADER
	m.set_shader_parameter("rock_albedo", load(DIR + "rock_albedo.png"))
	m.set_shader_parameter("rock_normal", load(DIR + "rock_normal.png"))
	for k: String in ["layer", "tile", "covered", "strata"]:
		if rock.has(k):
			m.set_shader_parameter(k, float(rock[k]))
	for k: String in ["tone_a", "tone_b", "cover", "earth"]:
		if rock.has(k):
			m.set_shader_parameter(k, _v3(rock[k]))


static func _far_mat(info: Dictionary) -> ShaderMaterial:
	var f: Dictionary = far_info()
	var m := ShaderMaterial.new()
	m.shader = FAR_SHADER
	m.set_shader_parameter("far_albedo", load(DIR + "far_albedo.png"))
	m.set_shader_parameter("far_normal", load(DIR + "far_normal.png"))
	m.set_shader_parameter("cells", Vector2(f.cells[0], f.cells[1]))
	m.set_shader_parameter("cell_px", Vector2(f.px[0], f.px[1]))
	var size := PackedVector4Array()
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var mid := PackedVector4Array()
	var bark := [PackedVector4Array(), PackedVector4Array()]
	var vary := PackedVector4Array()
	var pics := []
	for e: Array in info.models:
		var of: Array = f.of.get(e[0], [])
		var p: Variant = of[int(e[1])] if int(e[1]) < of.size() else null
		pics.append(p)
		size.append(Vector4(p.w, p.h, p.i, 0.0) if p != null else Vector4.ZERO)
		var look: Dictionary = info.look.get(e[2], {})
		var t := _tones(look)
		a.append(Vector4(t[0].x, t[0].y, t[0].z, _snow(info, e[2]).w))
		mid.append(Vector4(t[1].x, t[1].y, t[1].z, 0.0))
		b.append(Vector4(t[2].x, t[2].y, t[2].z, 0.0))
		vary.append(Vector4(look.get("vary", 0.3), look.get("vout", 0.15), 0.0, 0.0))
		var foot: Array = look.get("bark", [1, 1, 1])
		var top: Array = look.get("bark_top", foot)
		var to: Array = look.get("bark_at", [2.0, 3.0])
		bark[0].append(Vector4(foot[0], foot[1], foot[2], to[0]))
		bark[1].append(Vector4(top[0], top[1], top[2], to[1]))
	info["far"] = pics
	m.set_shader_parameter("model", size)
	m.set_shader_parameter("tone_a", a)
	m.set_shader_parameter("tone_m", mid)
	m.set_shader_parameter("tone_b", b)
	m.set_shader_parameter("vary", vary)
	m.set_shader_parameter("bark_a", bark[0])
	m.set_shader_parameter("bark_b", bark[1])
	m.set_shader_parameter("snow", _snow(info, ""))
	m.set_meta("bush", m.duplicate())
	return m


## The snow line: [m, band m, how much]; w: how much of it stays on the leaves (spruces that carry their own: less).
static func _snow(info: Dictionary, look: String) -> Vector4:
	var s: Array = info.get("snow", [1e6, 20.0, 0.0])
	return Vector4(s[0], s[1], s[2], float((info.look.get(look, {}) as Dictionary).get("snow", 0.8)))


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ---- the kit -----------------------------------------------------------------------

## What the kit has: {id: [{tris: [near, middle], h, r, kind}, ...one for each variant]}.
static func kit() -> Dictionary:
	return _table("kit.json")


static func far_info() -> Dictionary:
	return _table("far.json")


static func _table(file: String) -> Dictionary:
	_lock.lock()
	if not _kit.has(file):
		_kit[file] = JSON.parse_string(FileAccess.get_file_as_string(DIR + file))
	_lock.unlock()
	return _kit[file]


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
