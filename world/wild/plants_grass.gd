## plants_grass.gd (v8.2): the carpet of grass, heath, reeds and flowers round the camera on invented land.
## ------------------------------------------------------------------
## TILE x TILE m squares of standing cards move along with the camera; the shader (plants_grass.gdshader) puts every card on the
## ground and decides by a map (plants.bin: how thick it grows, the share of the second kind and of the flowers, the distance from the road)
## what it is, so thousands of them cost a draw call a square and nothing on the processor. plants.json "grass" names the kinds:
## [{layer, uv, w, h, a, b, mean, own, wave, lean}, ...]: the first grows everywhere, the second in its own places, the rest are flowers and the like.
extends Node3D

const SHADER = preload("res://world/wild/plants_grass.gdshader")
const Biomes = preload("res://world/wild/land_biomes.gd")
const TILE := 16.0
const COUNT := 640       # groups of cards a tile
const FEW := 0.42        # share of them farther off (THIN m), wider ones
const THIN := 18.0
const CARDS := 5         # cards a group
const SPREAD := 0.55     # m from its middle

var _site: Site
var _mat: ShaderMaterial
var _tiles := {}         # {Vector2i: MultiMeshInstance3D}
var _free: Array[MultiMeshInstance3D] = []
var _sets: Array[MultiMesh] = []
var _few: Array[MultiMesh] = []
var _reach := 0.0
var _at := Vector2(INF, INF)


## land: the ground's material (null: without its hollows and crests).
func setup(site: Site, info: Dictionary, raw: PackedByteArray, push: Texture2D, land: ShaderMaterial) -> void:
	_site = site
	_mat = ShaderMaterial.new()
	_mat.render_priority = Material.RENDER_PRIORITY_MIN # (before the veil: air.gd)
	_mat.shader = SHADER
	_mat.set_shader_parameter("leaf_albedo", load("res://assets/real/models/plants/wild/leaves_albedo.png"))
	_mat.set_shader_parameter("push", push)
	var h := Image.create_from_data(site.nx, site.nz, false, Image.FORMAT_RF, site.h.to_byte_array())
	_mat.set_shader_parameter("heights", ImageTexture.create_from_image(h))
	var at := raw.decode_u32(8)
	var grows := Image.create_from_data(site.nx, site.nz, false, Image.FORMAT_RGBA8, raw.slice(at, at + site.nx * site.nz * 4))
	_mat.set_shader_parameter("grows", ImageTexture.create_from_image(grows))
	_mat.set_shader_parameter("grid", Vector4(site.x0, site.z0, site.step, site.nx))
	_mat.set_shader_parameter("grid_z", float(site.nz))
	_mat.set_shader_parameter("edge", float(info.get("grass_edge", 1.2)))
	_mat.set_shader_parameter("thin", THIN)
	# the ground's own look: its maps and the biome's colours
	_mat.set_shader_parameter("cover", load(site.path("cover.png")))
	_mat.set_shader_parameter("noise_tex", load("res://assets/real/tex/tr_wild/noise.png"))
	if land != null:
		_mat.set_shader_parameter("shape", land.get_shader_parameter("shape"))
	var biome := String(site.info.get("biome", "alpine"))
	for role: String in ["open", "patch", "woods"]:
		for q in 2:
			var c := Biomes.colour(biome, role, float(q))
			_mat.set_shader_parameter("%s_%s" % [role, "ab"[q]], Vector3(c.r, c.g, c.b))
	_mat.set_shader_parameter("patchy", float(Biomes.of(biome).get("patchy", 0.4)))
	var uv := PackedVector4Array()
	var size := PackedVector4Array()
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var mean := PackedVector3Array()
	for k: Dictionary in info.grass:
		uv.append(Vector4(k.uv[0], k.uv[1], k.uv[2], k.uv[3]))
		size.append(Vector4(k.w, k.h, k.layer, k.get("lean", 1.0)))
		a.append(Vector4(k.a[0], k.a[1], k.a[2], k.own))
		b.append(Vector4(k.b[0], k.b[1], k.b[2], k.wave))
		mean.append(Vector3(1.0 / k.mean[0], 1.0 / k.mean[1], 1.0 / k.mean[2]))
	_mat.set_shader_parameter("kinds", uv.size())
	_mat.set_shader_parameter("kind_uv", uv)
	_mat.set_shader_parameter("kind_size", size)
	_mat.set_shader_parameter("kind_a", a)
	_mat.set_shader_parameter("kind_b", b)
	_mat.set_shader_parameter("kind_mean", mean)
	var s: Array = info.get("snow", [1e6, 20.0, 0.0])
	_mat.set_shader_parameter("snow_line", Vector3(s[0], s[1], s[2]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 3:
		var mesh := _group(rng)
		var all := _scatter(rng)
		_sets.append(_many(mesh, all))
		_few.append(_many(mesh, all.slice(0, int(COUNT * FEW) * 16)))


## How far it grows from the camera (m, 0 = none).
func set_up(reach: float) -> void:
	_reach = reach
	_mat.set_shader_parameter("reach", reach)
	_at = Vector2(INF, INF)
	visible = reach > 0.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1001


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _reach <= 0.0:
		return
	var p := Vector2(cam.global_position.x, cam.global_position.z)
	if p.distance_squared_to(_at) < 9.0:
		return
	_at = p
	var want := {}
	var r := _reach + 3.0
	for i in range(floori((p.x - r) / TILE), floori((p.x + r) / TILE) + 1):
		for k in range(floori((p.y - r) / TILE), floori((p.y + r) / TILE) + 1):
			var gap := Vector2(maxf(absf((i + 0.5) * TILE - p.x) - TILE * 0.5, 0.0), maxf(absf((k + 0.5) * TILE - p.y) - TILE * 0.5, 0.0))
			if gap.length() < r:
				want[Vector2i(i, k)] = gap.length()
	for c: Vector2i in _tiles.keys():
		if not want.has(c):
			_free.append(_tiles[c])
			_tiles[c].visible = false
			_tiles.erase(c)
	for c: Vector2i in want:
		if not _tiles.has(c):
			_tiles[c] = _place(c)
		var near: bool = want[c] < THIN + 9.0 + 3.0
		var sets := _sets if near else _few
		var mm := sets[absi(c.x * 7919 + c.y * 104729) % sets.size()]
		if _tiles[c].multimesh != mm:
			_tiles[c].multimesh = mm


func _place(c: Vector2i) -> MultiMeshInstance3D:
	var mi: MultiMeshInstance3D
	if _free.is_empty():
		mi = MultiMeshInstance3D.new()
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	else:
		mi = _free.pop_back()
	var h := absi(c.x * 7919 + c.y * 104729)
	var x := (c.x + 0.5) * TILE
	var z := (c.y + 0.5) * TILE
	var lo := INF
	var hi := -INF
	for i in 5:
		for k in 5:
			var y := _site.height(x + (i - 2) * 4.2, z + (k - 2) * 4.2)
			lo = minf(lo, y)
			hi = maxf(hi, y)
	mi.transform = Transform3D(Basis(Vector3.UP, (h / 3 % 4) * PI / 2.0), Vector3(x, 0.0, z))
	mi.custom_aabb = AABB(Vector3(-TILE * 0.5 - 1.0, lo - 1.0, -TILE * 0.5 - 1.0), Vector3(TILE + 2.0, hi - lo + 3.0, TILE + 2.0))
	mi.visible = true
	return mi


## Some cards 1 x 1 m, standing about, each a little aslant. UV2: a card's middle.
static func _group(rng: RandomNumberGenerator) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in CARDS:
		var mid := Vector2.from_angle(i * 2.4 + rng.randf() * 1.2) * sqrt((i + rng.randf()) / CARDS) * SPREAD
		var a := rng.randf() * PI
		var side := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.42, 0.58)
		var up := Vector3(-sin(a), 0.0, cos(a)) * rng.randf_range(-0.45, 0.45) + Vector3.UP
		var f := v.size()
		for t: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(Vector3(mid.x, 0.0, mid.y) + side * t.x + up * t.y)
			n.append(Vector3.UP)
			uv.append(Vector2(t.x * 0.5 + 0.5, 1.0 - t.y))
			u2.append(mid)
		idx.append_array(PackedInt32Array([f, f + 2, f + 1, f, f + 3, f + 2]))
	var a2 := []
	a2.resize(Mesh.ARRAY_MAX)
	a2[Mesh.ARRAY_VERTEX] = v
	a2[Mesh.ARRAY_NORMAL] = n
	a2[Mesh.ARRAY_TEX_UV] = uv
	a2[Mesh.ARRAY_TEX_UV2] = u2
	a2[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	return m


## COUNT groups on a tile, as the numbers of a MultiMesh.
static func _scatter(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	# (every part of the list lies all over the tile, so that the first few of it are a thinner tile, not a corner)
	for i in COUNT:
		var x := (fposmod(i * 0.754877666 + rng.randf() * 0.02, 1.0) - 0.5) * TILE
		var z := (fposmod(i * 0.569840291 + rng.randf() * 0.02, 1.0) - 0.5) * TILE
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		out.append_array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, 0.0, b.x.z, b.y.z, b.z.z, z,
			rng.randf(), rng.randf(), rng.randf(), (i + 0.5) / COUNT])
	return out


static func _many(mesh: Mesh, numbers: PackedFloat32Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = numbers.size() / 16
	mm.buffer = numbers
	return mm
