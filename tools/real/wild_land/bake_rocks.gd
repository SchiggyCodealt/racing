extends SceneTree
## bake_rocks.gd (v8.2): the raw triangles of tools/land/rocks.py -> a scene of chunks with levels of detail.
##   godot --headless --path . --script res://tools/real/wild_land/bake_rocks.gd -- in=.land/<id>.rocks.bin out=data/sites/<id>/land_rocks.scn


## Share of the raw triangles that stays in the finest level: marching cubes makes many slivers on plain faces.
const SHARE := 0.42
var _kept := 0


## The first level with at most SHARE of the triangles as the new finest one.
func _lighter(im: ImporterMesh, arr: Array, full: int) -> ImporterMesh:
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for l in im.get_surface_lod_count(0):
		idx = im.get_surface_lod_indices(0, l)
		if idx.size() <= full * SHARE:
			break
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var to := PackedInt32Array()
	to.resize(v.size())
	to.fill(-1)
	var v2 := PackedVector3Array()
	var n2 := PackedVector3Array()
	for i in idx.size():
		var a := idx[i]
		if to[a] < 0:
			to[a] = v2.size()
			v2.append(v[a])
			n2.append(n[a])
		idx[i] = to[a]
	_kept += idx.size() / 3
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v2
	out[Mesh.ARRAY_NORMAL] = n2
	out[Mesh.ARRAY_INDEX] = idx
	var r := ImporterMesh.new()
	r.add_surface(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, null, "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	r.generate_lods(60.0, 25.0, [])
	return r


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	var b := FileAccess.get_file_as_bytes(o["in"])
	var root := Node3D.new()
	root.name = "rocks"
	var at := 4
	for g in b.decode_u32(0):
		var nv := b.decode_u32(at)
		var nt := b.decode_u32(at + 4)
		at += 8
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.slice(at, at + nv * 12).to_vector3_array()
		at += nv * 12
		arr[Mesh.ARRAY_NORMAL] = b.slice(at, at + nv * 12).to_vector3_array()
		at += nv * 12
		arr[Mesh.ARRAY_INDEX] = b.slice(at, at + nt * 12).to_int32_array()
		at += nt * 12
		# (its own place, so that 16 bits are enough for the corners)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var mid := v[0].snappedf(1.0)
		for i in v.size():
			v[i] -= mid
		arr[Mesh.ARRAY_VERTEX] = v
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		im.generate_lods(60.0, 25.0, [])
		im = _lighter(im, arr, nt * 3)
		var mi := MeshInstance3D.new()
		mi.name = "rock_%d" % g
		mi.mesh = im.get_mesh()
		mi.position = mid
		root.add_child(mi)
		mi.owner = root
	print("kept ", _kept, " triangles")
	var p := PackedScene.new()
	p.pack(root)
	var err := ResourceSaver.save(p, ProjectSettings.localize_path(o["out"]), ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("can't save " + String(o["out"]))
	root.free()
	quit(0 if err == OK else 1)
