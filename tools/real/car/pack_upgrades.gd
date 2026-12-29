extends SceneTree
## pack_upgrades.gd: turns what tools/real/car/upgrades.py wrote (parts.json, parts.bin) into assets/real/cars/upgrades.res, then measures the
## cars for them (fit_upgrades.gd's work, when "fit" is given).
##
##   godot --headless --path . --script res://tools/real/car/pack_upgrades.gd -- in=/tmp/car/upgrades
##
## The resource is a plain Resource with one entry a mesh (its name in upgrades.py): {pos, nor, col (sRGB, the baked occlusion in alpha),
## kind, atlas (UVs), idx (Godot's winding), far (the same corners, about half the triangles, for a distance), low (the light model: the same fields)}.

var _raw := PackedByteArray()


func _initialize() -> void:
	var dir := "/tmp/car/upgrades"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("in="):
			dir = a.substr(3)
	var head: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("parts.json")))
	_raw = FileAccess.get_file_as_bytes(dir.path_join("parts.bin"))
	var res := Resource.new()
	res.resource_name = "upgrades"
	var parts := {}
	var sum := [0, 0, 0]
	for name: String in head:
		var h: Dictionary = head[name]
		var m := {"pos": _v3(h["pos"], 32768.0), "nor": _v3(h["nor"], 1024.0), "kind": _floats(h["kind"]), "atlas": _floats(h["uv"])}
		var cf := _floats(h["col"])
		var col := PackedColorArray()
		for i in cf.size() / 4:
			var c := Color(cf[i * 4], cf[i * 4 + 1], cf[i * 4 + 2]).linear_to_srgb()
			c.a = cf[i * 4 + 3]
			col.append(c)
		m["col"] = col
		var idx := _ints(h["idx"])
		idx.reverse() # (the other winding)
		m["idx"] = idx
		if name.ends_with(".low"):
			parts[name.trim_suffix(".low")]["low"] = m
			sum[2] += idx.size() / 3
			continue
		m["far"] = idx
		for s: PackedInt32Array in _steps(m, idx):
			if s.size() > idx.size() * 0.4:
				m["far"] = s
		parts[name] = m
		sum[0] += idx.size() / 3
		sum[1] += m["far"].size() / 3
	res.set_meta("parts", parts)
	var path := "res://assets/real/cars/upgrades.res"
	var err := ResourceSaver.save(res, path, ResourceSaver.FLAG_COMPRESS)
	print("saved ", path, " ", error_string(err), " ", FileAccess.get_file_as_bytes(path).size() / 1024, " KB; triangles ", sum)
	quit(0 if err == OK else 1)


func _floats(r: Array) -> PackedFloat32Array:
	return _raw.slice(int(r[0]), int(r[0]) + int(r[1]) * 4).to_float32_array()


func _ints(r: Array) -> PackedInt32Array:
	return _raw.slice(int(r[0]), int(r[0]) + int(r[1]) * 4).to_int32_array()


func _v3(r: Array, grid: float) -> PackedVector3Array:
	var f := _floats(r)
	var out := PackedVector3Array()
	out.resize(f.size() / 3)
	for i in out.size():
		out[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2]).snappedf(1.0 / grid) # (the file packs better)
	return out


## The simplifier's steps for a mesh, each about half the one before.
static func _steps(m: Dictionary, idx: PackedInt32Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = m["pos"]
	a[Mesh.ARRAY_NORMAL] = m["nor"]
	a[Mesh.ARRAY_COLOR] = m["col"]
	a[Mesh.ARRAY_INDEX] = idx
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(25.0, 60.0, [])
	var out := []
	for l in im.get_surface_lod_count(0):
		out.append(im.get_surface_lod_indices(0, l))
	return out

