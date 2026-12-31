## town_built.gd (v8.4): the buildings of the real circuits: baked by tools/land/town_real.py from the real outlines.
## ------------------------------------------------------------------
## data/sites/<id>/built.bin (deflated floats) and built.json, its index (tools/real/town/geo.py, class Bake):
##   chunks   faces of town_parts.gdshader, four corners each: at (origin), n (quads), o (byte offset), reach, shadow, begin
##   meshes   the same, for what stands there many times: low cars, tents, campers, racing cars ...
##   many     a patch of one of them: n places of 20 floats (Kit.Many's), box, reach, shadow; "house": the house of town_house.gdshader,
##            whose custom numbers say how wide, deep, high it is and how high its roof
extends RefCounted

const Kit = preload("res://world/wild/town_kit.gd")
const Shade = preload("res://world/wild/shade.gd")
const SHADES := 700.0  # m: no shadow of a tent or a lorry is seen from further away
const PLAIN := 24  # quads: what has no more of them throws its own shape as its shadow, anything else a box or two


static func build(root: Node3D, site: Site, light: String) -> Dictionary:
	var d: Dictionary = site.json("built")
	var raw := FileAccess.get_file_as_bytes(site.path("built.bin")).decompress(int(d.size), FileAccess.COMPRESSION_DEFLATE)
	var most := 1
	for c: Dictionary in d.chunks:
		most = maxi(most, int(c.n))
	for id: String in d.meshes:
		most = maxi(most, int(d.meshes[id].n))
	var idx := PackedInt32Array()
	idx.resize(most * 6)
	for i in most:
		var k := i * 4
		var q := i * 6
		idx[q] = k
		idx[q + 1] = k + 1
		idx[q + 2] = k + 2
		idx[q + 3] = k
		idx[q + 4] = k + 2
		idx[q + 5] = k + 3
	var quads := 0
	for c: Dictionary in d.chunks:
		var mi := MeshInstance3D.new()
		mi.name = "built_" + String(c.name)
		mi.mesh = _mesh(raw, c, idx, light)
		mi.position = Vector3(c.at[0], c.at[1], c.at[2])
		if float(c.reach) > 0.0:
			mi.visibility_range_end = c.reach
			mi.set_meta("reach", float(c.reach))
		if float(c.begin) > 0.0:
			mi.visibility_range_begin = c.begin
		mi.cast_shadow = [GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY][int(c.shadow)]
		root.add_child(mi)
		quads += int(c.n)
	var meshes := {"house": house()}
	for id: String in d.meshes:
		meshes[id] = _mesh(raw, d.meshes[id], idx, light)
	var houses := 0
	var shade := Shade.new(220.0)
	var shapes := {}
	for m: Dictionary in d.many:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = meshes[m.mesh]
		mm.instance_count = int(m.n)
		var f := raw.slice(int(m.o), int(m.o) + int(m.n) * 80).to_float32_array()
		mm.buffer = f
		mm.custom_aabb = AABB(Vector3(m.box[0], m.box[1], m.box[2]), Vector3(m.box[3], m.box[4], m.box[5]))
		var mi := MultiMeshInstance3D.new()
		mi.name = "many_%s_%d" % [m.mesh, root.get_child_count()]
		mi.multimesh = mm
		if m.mesh == "house":
			mi.material_override = Kit.mat("house_" + light)
			houses += int(m.n)
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if int(m.shadow) != 0:
				if not shapes.has(m.mesh):
					shapes[m.mesh] = _shape(String(m.mesh), meshes[m.mesh], int(d.meshes[m.mesh].n))
				for k in int(m.n):
					var o := k * 20
					shade.add(shapes[m.mesh], Transform3D(Basis(Vector3(f[o], f[o + 4], f[o + 8]), Vector3(f[o + 1], f[o + 5], f[o + 9]), Vector3(f[o + 2], f[o + 6], f[o + 10])),
						Vector3(f[o + 3], f[o + 7], f[o + 11])), minf(float(m.reach), SHADES))
		if m.mesh == "house" and int(m.shadow) == 0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if float(m.reach) > 0.0:
			mi.visibility_range_end = m.reach
			mi.set_meta("reach", float(m.reach))
		root.add_child(mi)
	shade.build(root, "built_shade")
	return {"baked_quads": quads, "baked_houses": houses}


## The simple shape that throws the shadow of mesh `id`: its own faces when it has few, for a car, a van or a lorry a low box and one for its cabin.
static func _shape(id: String, mesh: Mesh, quads: int) -> PackedVector3Array:
	if quads <= PLAIN:
		return mesh.get_faces()
	var b := mesh.get_aabb()
	if not (id.begins_with("car") or id.begins_with("racer")):
		return Shade.box(b, 0.12)
	var low := b.size.y * 0.58
	var out := Shade.box(AABB(b.position, Vector3(b.size.x, low, b.size.z)), 0.06)
	var long := b.size.x > b.size.z
	var c := b.size * Vector3(0.46 if long else 0.80, 1.0, 0.80 if long else 0.46)
	out.append_array(Shade.box(AABB(Vector3(b.get_center().x - c.x * 0.5, b.position.y, b.get_center().z - c.z * 0.5), c), 0.06))
	return out


static func _mesh(raw: PackedByteArray, c: Dictionary, idx: PackedInt32Array, light: String) -> ArrayMesh:
	var n := int(c.n) * 4
	var o := int(c.o)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = raw.slice(o, o + n * 12).to_vector3_array()
	o += n * 12
	a[Mesh.ARRAY_NORMAL] = raw.slice(o, o + n * 12).to_vector3_array()
	o += n * 12
	a[Mesh.ARRAY_TEX_UV] = raw.slice(o, o + n * 8).to_vector2_array()
	o += n * 8
	a[Mesh.ARRAY_COLOR] = raw.slice(o, o + n * 16).to_color_array()
	o += n * 16
	a[Mesh.ARRAY_CUSTOM0] = raw.slice(o, o + n * 16).to_float32_array()
	a[Mesh.ARRAY_INDEX] = idx.slice(0, int(c.n) * 6)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	m.surface_set_material(0, Kit.mat(light + "_real"))
	return m


static var _house: ArrayMesh = null
static var _lock := Mutex.new()


## The house every ordinary building is made of: its corners are codes, town_house.gdshader puts them where they belong.
## VERTEX = the code (see there), UV2.x = the part: 0 long walls, 1 gable walls, 2 slopes, 3 hips, 4 eaves, 5 verges, 6 soffits, 7 chimney.
static func house() -> ArrayMesh:
	_lock.lock()
	if _house == null:
		var v := PackedVector3Array()
		var part := PackedVector2Array()
		var idx := PackedInt32Array()
		var put := func(p: int, pts: Array) -> void:
			var k := v.size()
			for q: Vector3 in pts:
				v.append(q)
				part.append(Vector2(p, 0))
			idx.append_array(PackedInt32Array([k, k + 1, k + 2]))
			if pts.size() == 4:
				idx.append_array(PackedInt32Array([k, k + 2, k + 3]))
		for e: float in [-1.0, 1.0]:
			put.call(0, [Vector3(-e, 0, e), Vector3(-e, 1, e), Vector3(e, 1, e), Vector3(e, 0, e)])
			put.call(1, [Vector3(e, 0, e), Vector3(e, 1, e), Vector3(e, 1, -e), Vector3(e, 0, -e)])
			put.call(1, [Vector3(e, 1, e), Vector3(e, 2, 0), Vector3(e, 1, -e)])
			put.call(2, [Vector3(-e, 0, e), Vector3(-e, 1, e), Vector3(e, 1, e), Vector3(e, 0, e)])
			put.call(3, [Vector3(e, 0, e), Vector3(e, 1, 0), Vector3(e, 0, -e)])
			put.call(4, [Vector3(-e, 0, e), Vector3(-e, 1, e), Vector3(e, 1, e), Vector3(e, 0, e)])
			put.call(6, [Vector3(-e, 1, e), Vector3(-e, 0, e), Vector3(e, 0, e), Vector3(e, 1, e)])
			for s: float in [-1.0, 1.0]:   # verge: x the end, y bit 0 ridge or eave, +2 its lower edge, z the slope
				var a := [Vector3(e, 2, s), Vector3(e, 0, s), Vector3(e, 1, s), Vector3(e, 3, s)]
				if s * e < 0.0:
					a.reverse()
				put.call(5, a)
			put.call(7, [Vector3(-e, 0, e), Vector3(-e, 1, e), Vector3(e, 1, e), Vector3(e, 0, e)])
			put.call(7, [Vector3(e, 0, e), Vector3(e, 1, e), Vector3(e, 1, -e), Vector3(e, 0, -e)])
		put.call(7, [Vector3(-1, 1, 1), Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_TEX_UV2] = part
		a[Mesh.ARRAY_INDEX] = idx
		_house = ArrayMesh.new()
		_house.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var out := _house
	_lock.unlock()
	return out
