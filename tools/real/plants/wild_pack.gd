extends SceneTree
## wild_pack.gd (v8.2): the wild plants' and rocks' models (wild_trees.py, wild_rocks.py) as Godot meshes, and what is known of them.
##   godot --headless --path . --script res://tools/real/plants/wild_pack.gd [-- /tmp/plants/mesh [id ...: only these]]
## -> assets/real/models/plants/wild/<id>_<variant>_<0 near | 1 middle>.res and kit.json {id: [{h, r, tris, kind, girth, solid}, ...]}

const Pack = preload("res://tools/real/plants/pack.gd")
const OUT := "res://assets/real/models/plants/wild/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0] if not args.is_empty() else "/tmp/plants/mesh"
	var only := args.slice(1)
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/meshes.json"))
	var bytes := 0
	for f in DirAccess.get_files_at(OUT):
		if f.ends_with(".res") and only.is_empty():
			DirAccess.remove_absolute(OUT + f)
	if not only.is_empty(): # (what is there stays as it is)
		var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT + "kit.json"))
		for id in only:
			old[id] = info[id]
		info = old
	for id: String in info:
		if not only.is_empty() and not id in only:
			continue
		for v in (info[id] as Array).size():
			for lod in 2:
				var path := "%s/%s_%d_%d.bin" % [dir, id, v, lod]
				var m: ArrayMesh = _rock(path) if info[id][0].kind == "rock" else Pack._mesh(path)
				var p := "%s%s_%d_%d.res" % [OUT, id, v, lod]
				var e := ResourceSaver.save(m, p, ResourceSaver.FLAG_COMPRESS)
				if e != OK:
					push_error("%s: %s" % [p, error_string(e)])
				bytes += FileAccess.get_file_as_bytes(p).size()
	var f := FileAccess.open(OUT + "kit.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(info))
	print("%d species, %.1f MB of meshes" % [info.size(), bytes / 1048576.0])
	quit()


## A rock needs no pictures of its own: only points, normals and shade.
static func _rock(path: String) -> ArrayMesh:
	var f := FileAccess.open(path, FileAccess.READ)
	var nv := f.get_32()
	var ni := f.get_32()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = f.get_buffer(nv * 12).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = f.get_buffer(nv * 12).to_vector3_array()
	f.get_buffer(nv * 12)
	a[Mesh.ARRAY_COLOR] = f.get_buffer(nv * 16).to_color_array()
	var idx := f.get_buffer(ni * 4).to_int32_array()
	for i in range(0, ni, 3): # (Godot's front faces run the other way round)
		var q := idx[i + 1]
		idx[i + 1] = idx[i + 2]
		idx[i + 2] = q
	a[Mesh.ARRAY_INDEX] = idx
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	st.optimize_indices_for_cache()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	return m
