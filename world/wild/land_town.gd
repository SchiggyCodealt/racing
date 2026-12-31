## land_town.gd (v8.3): houses, churches and towers beyond the map (land_things.bin, tools/land/far.py): villages on the hills, a town along
## the bay, a city's skyline with lit windows. For the eye only: a MultiMesh for each of three shapes, pulled nearer as the far land is.
extends RefCounted

const FarLand = preload("res://world/wild/land_far.gd")
const HOUSE := 0
const CHURCH := 1
const BLOCK := 2 # and tower (3), lighthouse (4)
## walls (four), roofs (two), share of lit windows
const LOOKS := {
	"farmland": [[0xb9aa94, 0x9a5a44, 0xd8d0c0, 0xa88a6e], [0x6b4538, 0x55504b], 0.0],
	"vineyards": [[0xc9b08a, 0xbfa37c, 0xd8c39c, 0xb59a78], [0x9a5f42, 0x8a553c], 0.0],
	"speedway": [[0xd8d5cc, 0xb8b2a4, 0xc4c8ca, 0x9c5a48], [0x5d5a56, 0x74706a], 0.25],
	"quarry": [[0xc9b89a, 0xb8a486, 0xd4c6aa, 0xb09a7c], [0x9c6a4c, 0x8a5c42], 0.0],
	"bay": [[0xe0bf94, 0xd9a184, 0xe8dcc4, 0xd8c07c], [0xa8593e, 0x96503a], 0.16],
	"cliffs": [[0xe6e4dc, 0xdedbd0, 0xb4aca0, 0xd8d2c0], [0x4c4b4c, 0x5c554c], 0.0],
	"beach": [[0xe8e4da, 0xe0d4bc, 0xd8dcdc, 0xe4c8a8], [0xa86a4c, 0x8c8880], 0.0],
	"city": [[0x6a6864, 0x7c7670, 0x5a5e64, 0x807468], [0x3c3c3e, 0x4a4844], 0.34],
}


static func make(site: Site, biome: String) -> Node3D:
	var f := FileAccess.get_file_as_bytes(site.path("land_things.bin"))
	if f.is_empty():
		return null
	var n := f.decode_u32(0)
	var a := f.slice(4).decompress(n * 40, FileAccess.COMPRESSION_DEFLATE).to_float32_array()
	var root := Node3D.new()
	root.name = "town"
	var look: Array = LOOKS.get(biome, LOOKS["farmland"])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://world/wild/land_town.gdshader")
	var walls := PackedVector3Array()
	for h: int in look[0] + look[1]:
		var c := Color.hex((h << 8) | 255).srgb_to_linear()
		walls.append(Vector3(c.r, c.g, c.b))
	mat.set_shader_parameter("paint", walls)
	mat.set_shader_parameter("lit", look[2])
	root.set_meta("mat", mat)
	var eyes := FarLand._eyes(site.track)
	for shape in 3:
		var buf := PackedFloat32Array()
		var box := AABB()
		var count := 0
		for i in n:
			var o := i * 10
			var kind := int(a[o])
			if mini(kind, BLOCK) != shape:
				continue
			var c := cos(a[o + 7])
			var s := sin(a[o + 7])
			var l := a[o + 4]
			var h := a[o + 5]
			var d := a[o + 6]
			buf.append_array(PackedFloat32Array([c * l, 0.0, s * d, a[o + 1], 0.0, h, 0.0, a[o + 2], -s * l, 0.0, c * d, a[o + 3], a[o + 8], a[o + 9], kind, 0.0]))
			var at := Vector3(a[o + 1], a[o + 2] + h * 0.5, a[o + 3])
			box = AABB(at, Vector3.ZERO) if count == 0 else box.expand(at)
			count += 1
		if count == 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _shape(shape)
		mm.instance_count = count
		mm.buffer = buf
		mm.custom_aabb = FarLand._box(box.grow(120.0), eyes)
		var mi := MultiMeshInstance3D.new()
		mi.name = ["houses", "churches", "blocks"][shape]
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


## One metre long, high and deep, standing on y = 0. CUSTOM0: the place on it, part (0 wall, 1 roof).
static func _shape(kind: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedFloat32Array()
	var idx := PackedInt32Array()
	var face := func(p: Array, part: float) -> void:
		var b := v.size()
		var nn: Vector3 = ((p[2] as Vector3) - p[0]).cross((p[1] as Vector3) - p[0]).normalized()
		for q: Vector3 in p:
			v.append(q)
			n.append(nn)
			c.append_array(PackedFloat32Array([q.x, q.y, q.z, part]))
		for k in range(1, p.size() - 1):
			idx.append_array(PackedInt32Array([b, b + k, b + k + 1]))
	var box := func(x0: float, x1: float, y1: float, z0: float, z1: float, top: bool) -> void:
		var q := [Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(x0, 0, z0)]
		for k in 4:
			var a: Vector3 = q[k]
			var b: Vector3 = q[(k + 1) % 4]
			face.call([a, a + Vector3(0, y1, 0), b + Vector3(0, y1, 0), b], 0.0)
		if top:
			face.call([Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1)], 1.0)
	var gable := func(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
		var m := (z0 + z1) * 0.5
		face.call([Vector3(x0, y0, z1), Vector3(x0, y1, m), Vector3(x1, y1, m), Vector3(x1, y0, z1)], 1.0)
		face.call([Vector3(x1, y0, z0), Vector3(x1, y1, m), Vector3(x0, y1, m), Vector3(x0, y0, z0)], 1.0)
		face.call([Vector3(x1, y0, z1), Vector3(x1, y1, m), Vector3(x1, y0, z0)], 0.0)
		face.call([Vector3(x0, y0, z0), Vector3(x0, y1, m), Vector3(x0, y0, z1)], 0.0)
	match kind:
		HOUSE:
			box.call(-0.5, 0.5, 0.64, -0.5, 0.5, false)
			gable.call(-0.54, 0.54, 0.62, 1.0, -0.56, 0.56)
		CHURCH:
			box.call(-0.5, 0.5, 0.70, -0.5, 0.5, false)
			for k in 4: # the spire
				var a := Vector3(-0.55, 0.70, 0.55).rotated(Vector3.UP, k * PI * 0.5)
				var b := Vector3(0.55, 0.70, 0.55).rotated(Vector3.UP, k * PI * 0.5)
				face.call([a, Vector3(0, 1.0, 0), b], 1.0)
			box.call(0.5, 3.2, 0.30, -0.8, 0.8, false)
			gable.call(0.5, 3.3, 0.30, 0.50, -0.9, 0.9)
		_:
			box.call(-0.5, 0.5, 1.0, -0.5, 0.5, true)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_CUSTOM0] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m
