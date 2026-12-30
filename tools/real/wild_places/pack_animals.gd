extends SceneTree
## pack_animals.gd (v8.2): the animals of animals.py (.bin) as Godot meshes.
##   godot --headless --path . --script res://tools/real/wild_places/pack_animals.gd -- /tmp/places/an
## -> assets/real/models/wild/animals/<name>.res (the mesh near by, the light one in its meta "far"), kinds.json (their joints)

const OUT := "res://assets/real/models/wild/animals/"


func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(OUT)
	var kinds := {}
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() != "bin":
			continue
		var id := file.get_basename()
		var f := FileAccess.open(dir + "/" + file, FileAccess.READ)
		var levels := {}
		for s in f.get_32():
			var level := f.get_buffer(24).get_string_from_ascii()
			var n := f.get_32()
			var k := f.get_32()
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
			var raw := f.get_buffer(n * 4)
			var c := PackedColorArray()
			for i in n:
				c.append(Color8(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3]))
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(n * 4)
			a[Mesh.ARRAY_INDEX] = f.get_buffer(k * 4).to_int32_array()
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			levels[level] = m
		(levels.near as ArrayMesh).set_meta("far", levels.far)
		var e := ResourceSaver.save(levels.near, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
		if e != OK:
			push_error(error_string(e))
		kinds[id] = JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + id + ".json"))
	kinds.sort()
	var lines := PackedStringArray()
	for k: String in kinds:
		lines.append("%s: %s" % [JSON.stringify(k), JSON.stringify(kinds[k])])
	FileAccess.open(OUT + "kinds.json", FileAccess.WRITE).store_string("{\n" + ",\n".join(lines) + "\n}\n")
	print("%d animals packed" % kinds.size())
	quit()
