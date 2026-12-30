extends SceneTree
## pack.gd (v8.2): the models of wkit.py (.bin) as Godot meshes.
##   godot --headless --path . --script res://tools/real/wild_places/pack.gd -- /tmp/places/out [name ...]
## -> assets/real/models/wild/<name>.res: the base mesh, its other levels in its meta ("near", "snow", "move_<part>"); the surfaces are
## named after their material (arch, cut, glass, glow). kinds.json: size, what is solid, where smoke and light come from.

const OUT := "res://assets/real/models/wild/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0]
	DirAccess.make_dir_recursive_absolute(OUT)
	var kinds := {}
	if FileAccess.file_exists(OUT + "kinds.json"):
		kinds = JSON.parse_string(FileAccess.get_file_as_string(OUT + "kinds.json"))
	var bytes := 0
	var n := 0
	for file in DirAccess.get_files_at(dir):
		var id := file.get_basename()
		if file.get_extension() != "bin" or (args.size() > 1 and not args.slice(1).has(id)):
			continue
		var f := FileAccess.open(dir + "/" + file, FileAccess.READ)
		var levels := {}
		for s in f.get_32():
			var level := f.get_buffer(24).get_string_from_ascii()
			var mat := f.get_buffer(24).get_string_from_ascii()
			var nv := f.get_32()
			var ni := f.get_32()
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = f.get_buffer(nv * 12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL] = f.get_buffer(nv * 12).to_vector3_array()
			a[Mesh.ARRAY_TEX_UV] = f.get_buffer(nv * 8).to_vector2_array()
			a[Mesh.ARRAY_TEX_UV2] = f.get_buffer(nv * 8).to_vector2_array()
			var raw := f.get_buffer(nv * 4)
			var c := PackedColorArray()
			c.resize(nv)
			for i in nv:
				c[i] = Color8(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3])
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_INDEX] = f.get_buffer(ni * 4).to_int32_array()
			if not levels.has(level):
				levels[level] = ArrayMesh.new()
			var m: ArrayMesh = levels[level]
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			m.surface_set_name(m.get_surface_count() - 1, mat)
		var base: ArrayMesh = levels.get("base", ArrayMesh.new())
		for level: String in levels:
			if level != "base":
				base.set_meta(level, levels[level])
		var e := ResourceSaver.save(base, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
		if e != OK:
			push_error(error_string(e))
		bytes += FileAccess.open(OUT + id + ".res", FileAccess.READ).get_length()
		kinds[id] = JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + id + ".json"))
		n += 1
	kinds.sort()
	var lines := PackedStringArray()
	for k: String in kinds:
		lines.append("%s: %s" % [JSON.stringify(k), JSON.stringify(kinds[k])])
	FileAccess.open(OUT + "kinds.json", FileAccess.WRITE).store_string("{\n" + ",\n".join(lines) + "\n}\n")
	print("%d models packed, %d KB" % [n, bytes / 1024])
	quit()
