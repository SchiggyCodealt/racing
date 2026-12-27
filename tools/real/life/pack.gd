extends SceneTree
## pack.gd (v8.0): the people from bake.py as Godot meshes, and their skeletons as a picture of matrices.
##   godot --headless --path . --script res://tools/real/life/pack.gd -- /tmp/life_out
## -> assets/real/models/life/<look>_<0 near | 1 middle>.res, bones.res, kit.json

const OUT := "res://assets/real/models/life/"


func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var kit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/kit.json"))
	for id: String in kit.looks:
		for lod in 2:
			var f := FileAccess.open("%s/%s_%d.bin" % [dir, id, lod], FileAccess.READ)
			var n := f.get_32()
			var k := f.get_32()
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
			a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
			var c := PackedColorArray()
			for i in n:
				c.append(Color8(f.get_8(), f.get_8(), f.get_8(), f.get_8()))
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(n * 4)
			a[Mesh.ARRAY_INDEX] = f.get_buffer(k * 4).to_int32_array()
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			m.custom_aabb = AABB(Vector3(-0.9, -0.5, -0.9), Vector3(1.8, 3.0, 1.8))
			var e := ResourceSaver.save(m, "%s%s_%d.res" % [OUT, id, lod], ResourceSaver.FLAG_COMPRESS)
			if e != OK:
				push_error(error_string(e))
	# birds, helicopter ... (things.py)
	for file in DirAccess.get_files_at(dir + "/things"):
		var f := FileAccess.open(dir + "/things/" + file, FileAccess.READ)
		var n := f.get_32()
		var k := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		var c := PackedColorArray()
		for i in n:
			c.append(Color8(f.get_8(), f.get_8(), f.get_8(), f.get_8()))
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = f.get_buffer(k * 4).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		ResourceSaver.save(m, OUT + file.get_basename() + ".res", ResourceSaver.FLAG_COMPRESS)
	var b: Array = kit.bones
	var img := Image.create_from_data(int(b[0]), int(b[1]), false, Image.FORMAT_RGBAH, FileAccess.get_file_as_bytes(dir + "/bones.bin"))
	ResourceSaver.save(ImageTexture.create_from_image(img), OUT + "bones.res", ResourceSaver.FLAG_COMPRESS)
	FileAccess.open(OUT + "kit.json", FileAccess.WRITE).store_string(JSON.stringify(kit, "\t"))
	print("people packed: ", kit.tris)
	quit()
