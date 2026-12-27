## city_kit.gd (v8.0): the materials and the repeated pieces of the realistic city (world/real/city.gd).
## ------------------------------------------------------------------
## Pieces are MultiMeshes of small unit meshes; a Bin gathers one chunk's instances of one piece:
##   BOX     a unit cube: slabs, parapets, handrails, chimneys, machines, pools (its shader draws them by kind: B_*); FINE the same, for
##           small parts that aren't drawn far away: handrails, brackets, antennas
##   RAIL    an iron or stone railing (a quad), GLASS a glass one, AWNING, PARASOL (dishes too), LEAF plants
## Styles (the facade shader's table) come from data/sites/city_kinds.json, so every place shares them.
extends RefCounted

enum { BOX, RAIL, GLASS, AWNING, PARASOL, LEAF, FINE }
enum { B_PLAIN, B_MACHINE, B_SOLAR, B_POOL, B_METAL, B_CLOTH, B_WINDOW, B_DECK }
const NAMES: PackedStringArray = ["box", "rail", "glass", "awning", "parasol", "leaf", "fine"]
const STRIDE := 20
const TEXELS := 12

static var _kinds: Dictionary = {}
static var _mats: Dictionary = {}
static var _meshes: Array[Mesh] = []
static var _lock := Mutex.new()


## One chunk's instances of one piece, ready for MultiMesh.buffer.
class Bin:
	var buf := PackedFloat32Array()
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)

	func put(o: Vector3, x: Vector3, y: Vector3, z: Vector3, c: Color, a := 0.0, b := 0.0, d := 0.0, e := 0.0) -> void:
		buf.append_array(PackedFloat32Array([x.x, y.x, z.x, o.x, x.y, y.y, z.y, o.y, x.z, y.z, z.z, o.z, c.r, c.g, c.b, c.a, a, b, d, e]))
		var q := o + x + y + z
		lo = lo.min(o).min(q)
		hi = hi.max(o).max(q)


static func kinds() -> Dictionary:
	_lock.lock()
	if _kinds.is_empty():
		_kinds = JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/city_kinds.json"))
	_lock.unlock()
	return _kinds


static func lin(hex: String) -> Color:
	return Color.from_string("#" + hex, Color.WHITE).srgb_to_linear()


## The kinds' styles as the facade shader's table: a row each, TEXELS wide.
static func style_table() -> ImageTexture:
	var k := kinds()
	var names: Array = k.styles.keys()
	var layers: Array = k.layers
	var img := Image.create_empty(TEXELS, names.size(), false, Image.FORMAT_RGBAF)
	for row in names.size():
		var s: Dictionary = k.style_defaults.duplicate()
		s.merge(k.styles[names[row]], true)
		var fc := lin(s.frame_col)
		var tr := lin(s.trim)
		var rc := lin(s.rail_col)
		var t: Array[Color] = [
			Color(s.win[0], s.win[1], s.win[2], s.win[3]), Color(s.mode, s.leaves, s.bars, s.frame), Color(fc.r, fc.g, fc.b, s.arch),
			Color(s.surround[0], s.surround[1], s.surround[2], s.ledge), Color(s.shutter, s.closed, s.half, s.guard),
			Color(layers.find(s.wall), s.tile, s.bump, s.rough), Color(layers.find(s.gf_wall), s.rust, s.band, s.quoin),
			Color(tr.r, tr.g, tr.b, s.dirt), Color(s.rail, s.deep, s.fins, s.slab), Color(rc.r, rc.g, rc.b, s.crown),
			Color(s.curtain, s.glass, s.shine, s.blind), Color(s.gf_open[0], 1.05 - 0.4 * float(s.gf_open[1]), s.gf_tone, 0.0)]
		for i in TEXELS:
			img.set_pixel(i, row, t[i])
	return ImageTexture.create_from_image(img)


## facade | roof | box | rail | glass | cloth | leaf
static func mat(id: String) -> ShaderMaterial:
	_lock.lock()
	var m: ShaderMaterial = _mats.get(id)
	_lock.unlock()
	if m != null:
		return m
	m = ShaderMaterial.new()
	var file: String = {"facade": "real_facade", "roof": "real_cityroof", "box": "real_cityroof", "rail": "real_cityrail", "glass": "real_cityglass",
		"cloth": "real_citycloth", "leaf": "real_cityleaf"}[id]
	m.shader = load("res://world/shaders/%s.gdshader" % file)
	var tex := "res://assets/real/tex/"
	if id in ["facade", "roof", "box"]:
		m.set_shader_parameter("tex_alb", load(tex + "tr_city/albedo.webp"))
		m.set_shader_parameter("tex_det", load(tex + "tr_city/detail.webp"))
		m.set_shader_parameter("tex_noise", load(tex + "tr_city/noise.png"))
		m.set_shader_parameter("boxes", id == "box")
	if id == "facade":
		m.set_shader_parameter("tex_sign", load(tex + "tr_citysign/albedo.png"))
		m.set_shader_parameter("tex_shop", load(tex + "tr_cityshop/albedo.png"))
		m.set_shader_parameter("styles", style_table())
	elif id == "rail":
		m.set_shader_parameter("tex", load(tex + "tr_cityrail/albedo.png"))
	elif id == "leaf":
		m.set_shader_parameter("tex", load(tex + "tr_cityleaf/albedo.png"))
	elif id == "cloth":
		m.set_shader_parameter("tex_noise", load(tex + "tr_city/noise.png"))
	_lock.lock()
	_mats[id] = m
	_lock.unlock()
	return m


static func mesh(piece: int) -> Mesh:
	_lock.lock()
	if _meshes.is_empty():
		_meshes.assign([_box(), _quad(), _quad(), _awning(), _parasol(), _cards()])
		_meshes.append(_meshes[BOX])
	_lock.unlock()
	return _meshes[piece]


static func piece_mat(piece: int) -> ShaderMaterial:
	return mat(["box", "rail", "glass", "cloth", "cloth", "leaf", "box"][piece])


## The chunk's instances as a node.
static func node(piece: int, bin: Bin) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh(piece)
	mm.instance_count = bin.buf.size() / STRIDE
	mm.buffer = bin.buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = piece_mat(piece)
	mi.custom_aabb = AABB(bin.lo, bin.hi - bin.lo).grow(0.6)
	mi.name = NAMES[piece]
	return mi


static func _commit(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## A flat-shaded mesh from quads and triangles (corner lists, clockwise seen from their front).
static func _faces(faces: Array, uvs: Array = []) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for k in faces.size():
		var f: Array = faces[k]
		var at := v.size()
		var no := ((f[2] - f[0]) as Vector3).cross(f[1] - f[0]).normalized()
		for i in f.size():
			v.append(f[i])
			n.append(no)
			uv.append(uvs[k][i] if uvs.size() > k else Vector2.ZERO)
		for i in range(2, f.size()):
			idx.append_array([at, at + i - 1, at + i])
	return _commit(v, n, uv, idx)


static func _box() -> ArrayMesh:
	var f := []
	for q: Array in [[0, 4, 5, 1], [2, 6, 4, 0], [3, 7, 6, 2], [1, 5, 7, 3], [4, 6, 7, 5], [2, 0, 1, 3]]:   # back is z = 0
		var c := []
		for i: int in q:
			c.append(Vector3(1 - (i & 1) if false else (i & 1), i >> 2, (i >> 1) & 1))
		if ((c[2] - c[0]) as Vector3).cross(c[1] - c[0]).dot(c[0] - Vector3(0.5, 0.5, 0.5)) < 0.0:
			c.reverse()
		f.append(c)
	return _faces(f)


static func _quad() -> ArrayMesh:
	return _faces([[Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0)]], [[Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]])


## A cloth from the wall (y = 0) outwards along z and down to y = -1, a hanging edge, and its two cheeks.
static func _awning() -> ArrayMesh:
	var a := Vector3(0, 0, 0)
	var b := Vector3(1, 0, 0)
	var c := Vector3(1, -0.78, 1)
	var d := Vector3(0, -0.78, 1)
	var dn := Vector3(0, -0.22, 0)
	return _faces([[a, b, c, d], [d, c, c + dn, d + dn], [a, d, d + dn], [b, c + dn, c]],
		[[Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.8), Vector2(0, 0.8)], [Vector2(0, 0.8), Vector2(1, 0.8), Vector2(1, 1), Vector2(0, 1)],
		[Vector2(0, 0), Vector2(0, 0.8), Vector2(0, 1)], [Vector2(1, 0), Vector2(1, 1), Vector2(1, 0.8)]])


## Eight ribs, 1 m across, from y = 1 at the top to 0.8, and a pole to the ground.
static func _parasol() -> ArrayMesh:
	var f := []
	var uv := []
	for i in 8:
		var a := TAU * i / 8.0
		var b := TAU * (i + 1) / 8.0
		var p := Vector3(cos(a) * 0.5, 0.8, sin(a) * 0.5)
		var q := Vector3(cos(b) * 0.5, 0.8, sin(b) * 0.5)
		f.append([Vector3(0, 1, 0), p, q])
		uv.append([Vector2(i + 0.5, 0) / 8.0, Vector2(i, 1) / 8.0, Vector2(i + 1, 1) / 8.0])
	for k in 2:
		var o := Vector3(0.012, 0, 0) if k == 0 else Vector3(0, 0, 0.012)
		f.append([-o, -o + Vector3.UP, o + Vector3.UP, o])
		uv.append([Vector2(0, 2), Vector2(0, 2), Vector2(0, 2), Vector2(0, 2)])
	return _faces(f, uv)


## Three crossed cards, 1 m high and wide.
static func _cards() -> ArrayMesh:
	var f := []
	var uv := []
	for k in 3:
		var a := PI * k / 3.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a)) * 0.5
		f.append([-d, -d + Vector3.UP, d + Vector3.UP, d])
		uv.append([Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)])
	return _faces(f, uv)
