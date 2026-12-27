extends SceneTree
## bake.gd (v8.0): the meshes made by tools/real/land/*.py (TMP/<name>.bin + .json) as one compressed scene.
##   godot --headless --path . --script res://tools/real/land/bake.gd -- /tmp/land/land_meshes,/tmp/land/far_meshes,/tmp/land/tunnel_meshes res://data/sites/monaco/land.scn
## Every mesh becomes a MeshInstance3D with the meta "mat" (the material's name); world/real/land.gd puts the materials on.

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var blob := PackedByteArray()
	var list := []
	for part in a[0].split(","):
		var at0 := blob.size()
		blob.append_array(FileAccess.get_file_as_bytes(part + ".bin"))
		for r: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(part + ".json")):
			r.at = int(r.at) + at0
			list.append(r)
	var root := Node3D.new()
	root.name = "baked"
	var tris := 0
	for r: Dictionary in list:
		if r.has("inst"):
			root.add_child(_many(r, blob))
			root.get_child(-1).owner = root
			continue
		var n := int(r.verts)
		var at := int(r.at)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = blob.slice(at, at + n * 12).to_vector3_array()
		at += n * 12
		arr[Mesh.ARRAY_NORMAL] = blob.slice(at, at + n * 12).to_vector3_array()
		at += n * 12
		arr[Mesh.ARRAY_TEX_UV] = blob.slice(at, at + n * 8).to_vector2_array()
		at += n * 8
		var c := PackedColorArray()
		c.resize(n)
		for i in n:
			c[i] = Color8(blob[at + i * 4], blob[at + i * 4 + 1], blob[at + i * 4 + 2], blob[at + i * 4 + 3])
		arr[Mesh.ARRAY_COLOR] = c
		at += n * 4
		arr[Mesh.ARRAY_INDEX] = blob.slice(at, at + int(r.tris) * 12).to_int32_array()
		tris += int(r.tris)
		var m := ArrayMesh.new()
		if r.get("lod", false):
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
			im.generate_lods(50.0, 25.0, [])
			m = im.get_mesh()
		else:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = r.name
		mi.mesh = m
		mi.set_meta("mat", r.mat)
		root.add_child(mi)
		mi.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, a[1], ResourceSaver.FLAG_COMPRESS)
	print("baked ", list.size(), " meshes, ", tris, " triangles -> ", a[1], " ", FileAccess.get_file_as_bytes(a[1]).size() / 1024, " KB, error ", err)
	root.free()
	quit()


## Repeated things: x, y, z, yaw, width, height, depth, random -> a MultiMesh of unit boxes (or of the mesh `r.mesh`).
func _many(r: Dictionary, blob: PackedByteArray) -> MultiMeshInstance3D:
	var n := int(r.inst)
	var f := blob.slice(int(r.at), int(r.at) + n * 32).to_float32_array()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = load(r.mesh) if r.has("mesh") else _box()
	mm.instance_count = n
	for i in n:
		var k := i * 8
		var c := cos(f[k + 3])
		var s := sin(f[k + 3])
		mm.set_instance_transform(i, Transform3D(Vector3(c * f[k + 4], 0.0, s * f[k + 4]), Vector3(0.0, f[k + 5], 0.0),
			Vector3(-s * f[k + 6], 0.0, c * f[k + 6]), Vector3(f[k], f[k + 1], f[k + 2])))
		mm.set_instance_custom_data(i, Color(f[k + 7], f[k + 4] / 64.0, f[k + 5] / 64.0, f[k + 6] / 64.0))
	var mi := MultiMeshInstance3D.new()
	mi.name = r.name
	mi.multimesh = mm
	mi.set_meta("mat", r.mat)
	return mi


## A box from 0 to 1 upwards, without a floor. UV: 0..1 along each wall; UV2.x = 1 on the walls along z, 2 on the roof.
func _box() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := [[Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5), Vector3.BACK, 0.0], [Vector3(0.5, 0, 0.5), Vector3(0.5, 0, -0.5), Vector3.RIGHT, 1.0],
		[Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, -0.5), Vector3.FORWARD, 0.0], [Vector3(-0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3.LEFT, 1.0]]
	for w: Array in q:
		for v: Array in [[w[0], 0.0, 0.0], [w[1], 1.0, 1.0], [w[1], 1.0, 0.0], [w[0], 0.0, 0.0], [w[0], 0.0, 1.0], [w[1], 1.0, 1.0]]:
			st.set_normal(w[2])
			st.set_uv(Vector2(v[1], v[2]))
			st.set_uv2(Vector2(w[3], 0.0))
			st.add_vertex(v[0] + Vector3(0, v[2], 0))
	for v: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		st.set_normal(Vector3.UP)
		st.set_uv(v + Vector2(0.5, 0.5))
		st.set_uv2(Vector2(2.0, 0.0))
		st.add_vertex(Vector3(v.x, 1.0, v.y))
	st.index()
	return st.commit()
