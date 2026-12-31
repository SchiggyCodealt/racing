## land_sea.gd (v8.3): the sea of a place on the coast (site.json water {kind: "sea", level, out, shore}; docs/3d-walled.md).
## ------------------------------------------------------------------
## One sheet to the horizon in one draw call: rings round wherever the camera is (the shader moves them), fine near it, 34 km wide; what is
## further away than land_far.gd's FAR is pulled nearer as the far land is. land_shore.bin (tools/land/far.py) tells the shader how far off
## the shore is, how rocky, how deep the water and how open to the waves; near the road the ground itself says how deep.
extends RefCounted

const FarLand = preload("res://world/wild/land_far.gd")
const SECTORS := 128


## The sea of the site, or {}.
static func of(site: Site) -> Dictionary:
	for w: Dictionary in site.info.get("water", []):
		if w.kind == "sea":
			return w
	return {}


static func mesh() -> ArrayMesh:
	var rings := PackedFloat32Array([0.0])
	var r := 4.0
	while r < 34000.0:
		rings.append(r)
		r *= 1.10 if r < 320.0 else 1.24
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for k in rings.size():
		for i in SECTORS:
			var a := (i + 0.5 * (k % 2)) * TAU / SECTORS
			v.append(Vector3(cos(a) * rings[k], 0.0, sin(a) * rings[k]))
	for k in rings.size() - 1:
		for i in SECTORS:
			var j := (i + 1) % SECTORS
			var a := k * SECTORS + i
			var b := k * SECTORS + j
			var c := a + SECTORS
			var d := b + SECTORS
			if k % 2 == 0:
				idx.append_array(PackedInt32Array([a, b, c, b, d, c]))
			else:
				idx.append_array(PackedInt32Array([a, b, d, a, d, c]))
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## mat: a material of land_sea.gdshader that knows the grid's maps already (land.gd).
static func make(site: Site, sea: Dictionary, mat: ShaderMaterial) -> MeshInstance3D:
	mat.set_shader_parameter("level", float(sea.level))
	mat.set_shader_parameter("waves", load("res://assets/real/tex/land/water.png"))
	var f := FileAccess.get_file_as_bytes(site.path("land_shore.bin"))
	if not f.is_empty():
		var nx := f.decode_u32(0)
		var nz := f.decode_u32(4)
		var b := f.slice(24).decompress(nx * nz * 5, FileAccess.COMPRESSION_DEFLATE)
		mat.set_shader_parameter("shore", ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RH, b.slice(0, nx * nz * 2))))
		mat.set_shader_parameter("coast", ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RGB8, b.slice(nx * nz * 2))))
		mat.set_shader_parameter("shore_area", Vector4(f.decode_float(8), f.decode_float(12), f.decode_float(16), 1.0))
		mat.set_shader_parameter("shore_n", Vector2(nx, nz))
	var mi := MeshInstance3D.new()
	mi.name = "sea"
	mi.mesh = mesh()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t := site.track
	var mid := Vector3(t.px[t.count / 2], float(sea.level), t.pz[t.count / 2])
	mi.custom_aabb = AABB(mid - Vector3(9000, 30, 9000), Vector3(18000, 60, 18000))
	return mi


## The harbour walls along the stretches sea.quay (walled.py): the ground there drops 3 m within a step of the grid; an upright wall of stone
## stands before that, with a coping on top. null where there are none.
static func quays(site: Site, sea: Dictionary) -> MeshInstance3D:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var level := float(sea.level)
	var out := Vector2(sea.out[0], sea.out[1])
	for q: Array in sea.get("quay", []):
		var pts := PackedVector2Array()
		for i in range(int(q[0]), int(q[1]) + 1):
			pts.append(Vector2(sea.shore[i][0], sea.shore[i][1]))
		if pts.size() < 3:
			continue
		var along := 0.0
		for i in pts.size():
			var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var o := Vector2(-d.y, d.x) # to the water: where the ground is lower
			var a := pts[i] + o * 7.0
			var b := pts[i] - o * 7.0
			if site.height(a.x, a.y) > site.height(b.x, b.y) + 0.2 or (absf(site.height(a.x, a.y) - site.height(b.x, b.y)) <= 0.2 and o.dot(out) < 0.0):
				o = -o
			b = pts[i] - o * 5.0
			var y := maxf(site.height(b.x, b.y), level + 0.7) + 0.10
			if i > 0:
				along += pts[i].distance_to(pts[i - 1])
			var f := pts[i] + o * 1.9 # the wall's face
			var r := pts[i] - o * 1.1
			for c: Array in [[f, level - 3.2, 0.0, o], [f, y, 0.0, o], [f, y, 1.0, Vector2.ZERO], [r, y, 1.0, Vector2.ZERO], [r, y - 1.5, 1.0, Vector2.ZERO]]:
				v.append(Vector3(c[0].x, c[1], c[0].y))
				n.append(Vector3(c[3].x, 0.0, c[3].y) if c[2] < 0.5 else Vector3.UP)
				uv.append(Vector2(along, float(c[1]) - level))
				col.append(Color(c[2], 0, 0))
			if i > 0:
				var k := v.size() - 10
				for e: int in [0, 2, 3]:
					idx.append_array(PackedInt32Array([k + e, k + e + 1, k + e + 6, k + e, k + e + 6, k + e + 5]))
	if idx.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://world/wild/land_quay.gdshader")
	for k: String in ["tex_a:albedo.jpg", "tex_d:detail.png", "noise_tex:noise.png"]:
		mat.set_shader_parameter(k.get_slice(":", 0), load("res://assets/real/tex/tr_wild/" + k.get_slice(":", 1)))
	var mi := MeshInstance3D.new()
	mi.name = "quay"
	mi.mesh = m
	mi.material_override = mat
	return mi
