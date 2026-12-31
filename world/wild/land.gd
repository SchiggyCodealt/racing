## land.gd (v8.2): the land round an invented road, from under the wheels to the horizon (docs/3d-offroad.md).
## ------------------------------------------------------------------
## Data (data/sites/<id>/): ground.bin (what the cars drive on), cover.png, and land_look.bin, made by tools/land/look.py.
##   near    land_view.gd + land.gdshader: the grid, 2 m fine near the camera, always the very ground of the simulation
##   far     land_far.gd + land_far.gdshader: from the grid's edge to the horizon (land_far.bin, tools/land/far.py)
##   rocks   land_rocks.scn (tools/land/rocks.py) + land_rocks.gdshader: rock faces standing out of the steep parts
##   water   land_water.gd + land_water.gdshader: lakes and rivers of site.json
##   sea     (v8.3) land_sea.gd + land_sea.gdshader: the open sea of a coast; lots: asphalt and paving round the buildings (land_lots.bin)
##   town    (v8.3) land_town.gd + land_town.gdshader: villages and a skyline beyond the grid
## All of it has one look, land.gdshaderinc, with the numbers of the place's biome from land_biomes.gd.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const Biomes = preload("res://world/wild/land_biomes.gd")
const View = preload("res://world/wild/land_view.gd")
const Far = preload("res://world/wild/land_far.gd")
const Water = preload("res://world/wild/land_water.gd")
const Sea = preload("res://world/wild/land_sea.gd")
const Town = preload("res://world/wild/land_town.gd")
const TEX := "res://assets/real/tex/tr_wild/"


static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	var root := RealTrack.root(node, "land")
	var look := unpack(site)
	var n := Vector2(site.nx, site.nz)
	var biome := String(site.info.get("biome", "alpine"))
	look.sea = Sea.of(site)
	look.lots = _fields(site)
	look.fields = look.lots != null
	if look.lots == null:
		look.lots = _lots(site)
	look.heights = _tex(site.nx, site.nz, Image.FORMAT_RF, site.h.to_byte_array())
	look.cover = load(site.path("cover.png"))
	var mat := _here(material(site, "land", look), site, look)
	var v := View.new()
	v.setup(mat, Vector2(site.x0, site.z0), (n - Vector2.ONE) * site.step, look.tiles, look.tx, look.tz)
	root.add_child(v)
	if ResourceLoader.exists(site.path("land_rocks.scn")):
		var rocks: Node3D = load(site.path("land_rocks.scn")).instantiate()
		var m := _here(material(site, "land_rocks", look), site, look)
		for g: GeometryInstance3D in rocks.get_children():
			g.material_override = m
		root.add_child(rocks)
	var sheets := Water.meshes(site)
	for ice in 2:
		if sheets[ice] == null:
			continue
		var m := _here(material(site, "land_water", look), site, look)
		m.set_shader_parameter("frozen", float(ice))
		Biomes.apply_water(m, String(site.info.get("biome", "alpine")))
		var mi := MeshInstance3D.new()
		mi.name = "ice" if ice == 1 else "water"
		mi.mesh = sheets[ice]
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	if not (look.sea as Dictionary).is_empty():
		var m := _here(material(site, "land_sea", look), site, look)
		Biomes.apply_sea(m, biome)
		look.sea_mat = m
		root.add_child(Sea.make(site, look.sea, m))
		var wall := Sea.quays(site, look.sea)
		if wall != null:
			root.add_child(wall)
	var town := Town.make(site, biome)
	var d := Far.load_bin(site.path("land_far.bin"))
	if not d.is_empty():
		var f := Far.new()
		var m := material(site, "land_far", look)
		m.set_shader_parameter("cover", look.cover)
		m.set_shader_parameter("grid", Vector4(site.x0, site.z0, site.step, 0.0))
		m.set_shader_parameter("grid_n", n)
		var w := ShaderMaterial.new()
		w.shader = load("res://world/wild/land_woods.gdshader")
		w.set_shader_parameter("woods", load(TEX + "woods.png"))
		w.set_shader_parameter("noise_tex", load(TEX + "noise.png"))
		Biomes.apply_woods(w, String(site.info.get("biome", "alpine")), look.snow)
		f.setup(m, w, d, site.track)
		if look.has("sea_mat"):
			f.hazy.append(look.sea_mat)
		if town != null:
			f.hazy.append(town.get_meta("mat"))
			town.remove_meta("mat")
			f.add_child(town)
		root.add_child(f)


static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var root := node.get_node_or_null(^"land")
	if root == null:
		return
	(root.get_node(^"near") as View).apply_quality(q)
	var far := root.get_node_or_null(^"far") as Far
	if far != null:
		far.apply_quality(q)


## The maps of the grid for a material of land_here.gdshaderinc.
static func _here(m: ShaderMaterial, site: Site, look: Dictionary) -> ShaderMaterial:
	for k: String in ["heights", "dist", "beside", "shape", "cover", "line"]:
		m.set_shader_parameter(k, look[k])
	m.set_shader_parameter("grid", Vector4(site.x0, site.z0, site.step, 0.0))
	m.set_shader_parameter("grid_n", Vector2(site.nx, site.nz))
	if Biomes.of(String(site.info.get("biome", ""))).has("fields"):
		m.set_shader_parameter("laid_out", 0.0)
		var f: Vector4 = m.get_shader_parameter("fields")
		m.set_shader_parameter("fields", Vector4(f.x, f.y * (1.0 if Biomes.of(String(site.info.biome)).has("streets") else 0.6), f.z, f.w))
	if look.lots != null:
		m.set_shader_parameter("lots", look.lots)
		m.set_shader_parameter("has_lots", 2.0 if look.get("fields", false) else 1.0)
	if look.get("fields", false): # (the real fields are on the map: no patchwork there)
		m.set_shader_parameter("fields", Vector4.ZERO)
	return m


## A material of the land's look (`shader`: land, land_far, land_rocks) in the colours of the place's biome.
static func material(site: Site, shader: String, look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://world/wild/%s.gdshader" % shader)
	m.set_shader_parameter("tex_a", load(TEX + "albedo.jpg"))
	m.set_shader_parameter("tex_d", load(TEX + "detail.png"))
	m.set_shader_parameter("noise_tex", load(TEX + "noise.png"))
	Biomes.apply(m, String(site.info.get("biome", "alpine")), look.low, look.high, look.snow)
	if not (look.sea as Dictionary).is_empty():
		Biomes.apply_shore(m, String(site.info.get("biome", "alpine")), float(look.sea.level))
	return m


## (v8.4) land_fields.bin (tools/land/nature.py): the fields, meadows, car parks, old runways and service roads of a real place; null where there is none.
static func _fields(site: Site) -> ImageTexture:
	var f := FileAccess.get_file_as_bytes(site.path("land_fields.bin"))
	if f.is_empty() or f.decode_u32(0) != site.nx or f.decode_u32(4) != site.nz:
		return null
	return _tex(site.nx, site.nz, Image.FORMAT_RGBA8, f.slice(8).decompress(site.nx * site.nz * 4, FileAccess.COMPRESSION_DEFLATE))


## (v8.3) land_lots.bin: m into a lot, paving; null where the place has none.
static func _lots(site: Site) -> ImageTexture:
	var f := FileAccess.get_file_as_bytes(site.path("land_lots.bin"))
	if f.is_empty() or f.decode_u32(0) != site.nx or f.decode_u32(4) != site.nz:
		return null
	return _tex(site.nx, site.nz, Image.FORMAT_RG8, f.slice(8).decompress(site.nx * site.nz * 2, FileAccess.COMPRESSION_DEFLATE))


## land_look.bin: {dist, beside, shape, line: textures; tiles, tx, tz; low, high: the ground's lowest and highest; snow: the snow line far away}
static func unpack(site: Site) -> Dictionary:
	var f := FileAccess.get_file_as_bytes(site.path("land_look.bin"))
	var nx := f.decode_u32(0)
	var nz := f.decode_u32(4)
	var hx := (nx + 1) / 2
	var hz := (nz + 1) / 2
	var tx := ceili((nx - 1) / 16.0)
	var tz := ceili((nz - 1) / 16.0)
	var lx := (nx + 7) / 8
	var lz := (nz + 7) / 8
	var parts := PackedInt32Array([nx * nz * 2, nx * nz * 2, hx * hz * 3, tx * tz * 8, lx * lz * 2, 4])
	var size := 0
	for n in parts:
		size += n
	var b := f.slice(8).decompress(size, FileAccess.COMPRESSION_DEFLATE)
	var at := 0
	var o := {"tx": tx, "tz": tz}
	o.dist = _tex(nx, nz, Image.FORMAT_RH, b.slice(at, at + parts[0]))
	at += parts[0]
	o.beside = _tex(nx, nz, Image.FORMAT_RG8, b.slice(at, at + parts[1]))
	at += parts[1]
	o.shape = _tex(hx, hz, Image.FORMAT_RGB8, b.slice(at, at + parts[2]))
	at += parts[2]
	var lh := b.slice(at, at + parts[3]).to_float32_array()
	at += parts[3]
	o.line = _tex(lx, lz, Image.FORMAT_RH, b.slice(at, at + parts[4]))
	o.snow = b.decode_float(at + parts[4])
	var tiles := PackedVector2Array()
	tiles.resize(tx * tz)
	o.low = INF
	o.high = -INF
	for i in tx * tz:
		tiles[i] = Vector2(lh[i * 2], lh[i * 2 + 1])
		o.low = minf(o.low, tiles[i].x)
		o.high = maxf(o.high, tiles[i].y)
	o.tiles = tiles
	return o


static func _tex(w: int, h: int, format: Image.Format, data: PackedByteArray) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, format, data))
