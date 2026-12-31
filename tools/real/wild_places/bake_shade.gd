extends SceneTree
## bake_shade.gd (v8.3): the simple shapes that throw the shadows of the big models of the wild places: assets/real/models/wild/shade/<id>.res.
##
##   godot --headless --path . --script res://tools/real/wild_places/bake_shade.gd -- mas_a,mas_b
##
## Shutters, pots, beams and railings (parts under LEAST m) are left out, the rest is thinned to walls and roofs. village_kit.gd many() draws these
## into the sun's shadow maps instead of the model, once instead of once for every material: a third of the triangles or less, the same shadow.
## Make them again when tools/real/wild_places makes a model again.

const DIR := "res://assets/real/models/wild/"
const IDS := "mas_a,mas_b,mas_c,mas_d,mas_e,mas_f,belfry,cafe,chateau,winery,church,cottage_a,cottage_b,cottage_c,cottage_d,fish_a,fish_b,lighttower"
const LEAST := 2.6
const OFF := 0.018  # how wrong the thinned shape may be, against its size


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "shade"))
	for id: String in (args[0] if args.size() > 0 else IDS).split(","):
		if not ResourceLoader.exists(DIR + id + ".res"):
			print(id, ": no such model")
			continue
		var m: ArrayMesh = load(DIR + id + ".res")
		var pos := PackedVector3Array()
		var at := {}
		var idx := PackedInt32Array()
		var all := 0
		for s in m.get_surface_count():
			if not m.surface_get_name(s) in ["arch", ""]:
				continue
			var a := m.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i: int in (a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else range(v.size())):
				var q := Vector3i((v[i] * 100.0).round())
				if not at.has(q):
					at[q] = pos.size()
					pos.append(v[i])
				idx.append(at[q])
		all = idx.size() / 3
		idx = _large(pos, idx)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_INDEX] = idx
		var whole := ArrayMesh.new()
		whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var st := SurfaceTool.new()
		st.create_from(whole, 0)
		var few := st.generate_lod(OFF, maxi(idx.size() / 8, 90))
		if few.size() < 90 or few.size() > idx.size():
			few = idx
		# only the corners still in use
		var use := {}
		var p2 := PackedVector3Array()
		var i2 := PackedInt32Array()
		for i in few:
			if not use.has(i):
				use[i] = p2.size()
				p2.append(pos[i])
			i2.append(use[i])
		arr = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = p2
		arr[Mesh.ARRAY_INDEX] = i2
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		ResourceSaver.save(out, DIR + "shade/" + id + ".res", ResourceSaver.FLAG_COMPRESS)
		print("%s: %d triangles, large parts %d, thinned %d; box %s -> %s" % [id, all, idx.size() / 3, i2.size() / 3, m.get_aabb(), out.get_aabb()])
	quit()


## The triangles of the connected parts that are LEAST m or more across.
func _large(pos: PackedVector3Array, idx: PackedInt32Array) -> PackedInt32Array:
	var up := range(pos.size())
	var top := func(i: int) -> int:
		while up[i] != i:
			up[i] = up[up[i]]
			i = up[i]
		return i
	for t in idx.size() / 3:
		var a: int = top.call(idx[t * 3])
		for k: int in [1, 2]:
			up[top.call(idx[t * 3 + k])] = a
	var box := {}
	for i in pos.size():
		var r: int = top.call(i)
		box[r] = (box[r] as AABB).expand(pos[i]) if box.has(r) else AABB(pos[i], Vector3.ZERO)
	var out := PackedInt32Array()
	for t in idx.size() / 3:
		if (box[top.call(idx[t * 3])] as AABB).size.length() > LEAST:
			for k in 3:
				out.append(idx[t * 3 + k])
	return out
