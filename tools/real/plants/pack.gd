extends SceneTree
## pack.gd (v8.0): the plants' models from trees.py as Godot meshes, and what plants.gd wants to know of them.
##   python3 tools/real/plants/trees.py /tmp/plants_mesh
##   godot --headless --path . --script res://tools/real/plants/pack.gd -- /tmp/plants_mesh
## -> assets/real/models/plants/<id>_<variant>_<0 near | 1 middle>.res and kit.json (kinds, triangles, heights, radii)

const OUT := "res://assets/real/models/plants/"


func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "/tmp/plants_mesh"
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/meshes.json"))
	var bytes := 0
	for id: String in info:
		for v in (info[id] as Array).size():
			for lod in 2:
				var m := _mesh("%s/%s_%d_%d.bin" % [dir, id, v, lod])
				var p := "%s%s_%d_%d.res" % [OUT, id, v, lod]
				var e := ResourceSaver.save(m, p, ResourceSaver.FLAG_COMPRESS)
				if e != OK:
					push_error("%s: %s" % [p, error_string(e)])
				bytes += FileAccess.get_file_as_bytes(p).size()
	var f := FileAccess.open(OUT + "kit.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(info, "\t"))
	print("%d species, %.1f MB of meshes" % [info.size(), bytes / 1048576.0])
	quit()


static func _mesh(path: String) -> ArrayMesh:
	var f := FileAccess.open(path, FileAccess.READ)
	var nv := f.get_32()
	var ni := f.get_32()
	var pos := f.get_buffer(nv * 12).to_vector3_array()
	var nor := f.get_buffer(nv * 12).to_vector3_array()
	var uv := f.get_buffer(nv * 8).to_vector2_array()
	var layer := f.get_buffer(nv * 4).to_float32_array()
	var col := f.get_buffer(nv * 16).to_color_array()
	var idx := f.get_buffer(ni * 4).to_int32_array()
	var uv2 := PackedVector2Array()
	uv2.resize(nv)
	for i in nv:
		uv2[i] = Vector2(layer[i], 0.0)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nor
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = idx
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	st.generate_tangents()
	st.optimize_indices_for_cache()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	return m
