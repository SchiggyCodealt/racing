extends SceneTree
## pack_car.gd: turns what tools/real/car/racer.py wrote (car.json, car.bin) into one Godot resource, assets/real/cars/<car>.res:
## the meshes with their levels of detail, skinned to the car's bones (world/car_kit.gd), the rig and the side view.
##
##   godot --headless --path . --script res://tools/real/car/pack_car.gd -- in=/tmp/car/racer car=racer
##
## The resource is a plain Resource with metadata: opaque, glass (ArrayMesh, LODs inside), low, low_glass (for "low"
## graphics), shadow (what casts the shadow), fleet_paint, fleet_dark (Geo arrays for the AI fleet), rig, profile, decals.
## One surface each; per vertex: COLOR = albedo (sRGB) and the baked ambient occlusion in alpha, UV = rest (x, z),
## UV2 = (kind, rest y), CUSTOM0.xy = the texture atlas' UV or a pattern's.

const WORLD_LODS := [[60000, 0.0016], [34000, 0.005], [15000, 0.013], [7000, 0.032], [2600, 0.09]]

var _dir := ""
var _raw := PackedByteArray()


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_dir = o.get("in", "/tmp/car/racer")
	var car: String = o.get("car", "racer")
	var head: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join("car.json")))
	_raw = FileAccess.get_file_as_bytes(_dir.path_join("car.bin"))
	var res := Resource.new()
	res.resource_name = car
	var sets: Dictionary = head["sets"]
	var op := _set(sets["opaque"])
	var levels := _levels(op, WORLD_LODS)
	res.set_meta("opaque", _mesh(op, op["idx"], levels))
	print("opaque: ", op["idx"].size() / 3, " triangles; levels ", levels.map(func(l: Array) -> String: return "%d at %.4f" % [l[0].size() / 3, l[1]]))
	# the light model: the 24k level and what is under it, in a mesh of its own
	var light := _pick(op, 24000)
	var low := _compact(op, light)
	var low_levels := _levels(low, [[9000, 0.02], [3500, 0.07]])
	res.set_meta("low", _mesh(low, low["idx"], low_levels))
	print("low: ", low["idx"].size() / 3)
	var sh := _compact(op, _pick(op, 16000))
	res.set_meta("shadow", _mesh(sh, sh["idx"], _levels(sh, [[6000, 0.02], [2500, 0.07]]), true))
	print("shadow: ", sh["idx"].size() / 3)
	if sets.has("glass"):
		var gl := _set(sets["glass"])
		res.set_meta("glass", _mesh(gl, gl["idx"], _levels(gl, [[500, 0.008]])))
		var g2 := _compact(gl, _pick(gl, 600))
		res.set_meta("low_glass", _mesh(g2, g2["idx"], []))
	for f: String in ["fleet_paint", "fleet_dark"]:
		if sets.has(f):
			var s: Dictionary = sets[f]
			res.set_meta(f, {"pos": _v3(s["pos"]), "nor": _v3(s["nor"]), "idx": _ints(s["idx"])})
	for k: String in ["rig", "profile", "decals", "stripe"]:
		if head.has(k):
			res.set_meta(k, head[k])
	var path := "res://assets/real/cars/%s.res" % car
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/real/cars"))
	var err := ResourceSaver.save(res, path, ResourceSaver.FLAG_COMPRESS)
	print("saved ", path, " ", error_string(err), " ", FileAccess.get_file_as_bytes(path).size() / 1024, " KB")
	quit(0 if err == OK else 1)


func _floats(r: Array) -> PackedFloat32Array:
	return _raw.slice(int(r[0]), int(r[0]) + int(r[1]) * 4).to_float32_array()


func _ints(r: Array) -> PackedInt32Array:
	return _raw.slice(int(r[0]), int(r[0]) + int(r[1]) * 4).to_int32_array()


func _v3(r: Array) -> PackedVector3Array:
	var f := _floats(r)
	var out := PackedVector3Array()
	out.resize(f.size() / 3)
	for i in out.size():
		out[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return out


## One set of the file: {pos, nor, col, uv, uv2, atlas, bones, weights, idx (clockwise, Godot's), lod}.
func _set(s: Dictionary) -> Dictionary:
	var n := int(s["n"])
	var pos := _v3(s["pos"])
	var cf := _floats(s["col"])
	var kf := _floats(s["kind"])
	var uf := _floats(s["uv"])
	var bi := _ints(s["bones"])
	var wf := _floats(s["weights"])
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	col.resize(n)
	uv.resize(n)
	uv2.resize(n)
	bones.resize(n * 4)
	weights.resize(n * 4)
	for i in n:
		var c := Color(cf[i * 4], cf[i * 4 + 1], cf[i * 4 + 2]).linear_to_srgb()
		c.a = cf[i * 4 + 3]
		col[i] = c
		uv[i] = Vector2(pos[i].x, pos[i].z)
		uv2[i] = Vector2(kf[i], pos[i].y)
		bones[i * 4] = bi[i * 2]
		bones[i * 4 + 1] = bi[i * 2 + 1]
		weights[i * 4] = wf[i * 2]
		weights[i * 4 + 1] = wf[i * 2 + 1]
	return {"pos": pos, "nor": _v3(s["nor"]), "col": col, "uv": uv, "uv2": uv2, "atlas": uf, "bones": bones, "weights": weights,
		"idx": _turned(_ints(s["idx"])), "lod": _ints(s["lod"])}


static func _turned(idx: PackedInt32Array) -> PackedInt32Array:
	var out := idx.duplicate()
	for t in range(0, idx.size() - 2, 3):
		out[t + 1] = idx[t + 2]
		out[t + 2] = idx[t + 1]
	return out


func _arrays(s: Dictionary, idx: PackedInt32Array, light := false) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = s["pos"]
	a[Mesh.ARRAY_NORMAL] = s["nor"]
	if not light:
		a[Mesh.ARRAY_COLOR] = s["col"]
		a[Mesh.ARRAY_TEX_UV] = s["uv"]
		a[Mesh.ARRAY_TEX_UV2] = s["uv2"]
		a[Mesh.ARRAY_CUSTOM0] = s["atlas"]
	a[Mesh.ARRAY_BONES] = s["bones"]
	a[Mesh.ARRAY_WEIGHTS] = s["weights"]
	a[Mesh.ARRAY_INDEX] = idx
	return a


## levels: [[indices, the error it is good for (m)]]
func _mesh(s: Dictionary, idx: PackedInt32Array, levels: Array, light := false) -> ArrayMesh:
	var lods := {}
	for l: Array in levels:
		lods[float(l[1])] = l[0]
	var m := ArrayMesh.new()
	var flags := 0 if light else Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(s, idx, light), [], lods, flags | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return m


## The simplifier's own steps for the triangles `idx` of a set, each about half the one before.
func _steps(s: Dictionary, idx: PackedInt32Array) -> Array:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(s, idx), [], {}, null, "", Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	im.generate_lods(25.0, 60.0, [])
	var out := []
	for l in im.get_surface_lod_count(0):
		out.append([im.get_surface_lod_indices(0, l), im.get_surface_lod_size(0, l)])
	return out


## The simplified triangles nearest to `want` in number.
func _pick(s: Dictionary, want: int) -> PackedInt32Array:
	var big := _without_small(s, 0.0 if want > 50000 else 0.012 if want > 20000 else 0.03 if want > 9000 else 0.06 if want > 4000 else 0.12)
	if big.size() / 3 <= want:
		return big
	var best := big
	for l: Array in _steps(s, big):
		if absi(l[0].size() / 3 - want) < absi(best.size() / 3 - want):
			best = l[0]
	return best


func _levels(s: Dictionary, wanted: Array) -> Array:
	var out := []
	var last: int = s["idx"].size() / 3
	for w: Array in wanted:
		var l := _pick(s, w[0])
		if l.size() / 3 < last * 0.85 and l.size() > 0:
			out.append([l, w[1]])
			last = l.size() / 3
	return out


## The set's triangles without the pieces (joined by their corners) smaller than `d` across, and without the
## little things (lod 1) when d > 0.
func _without_small(s: Dictionary, d: float) -> PackedInt32Array:
	var idx: PackedInt32Array = s["idx"]
	if d <= 0.0:
		return idx
	if not s.has("size"):
		var pos: PackedVector3Array = s["pos"]
		var par := PackedInt32Array()
		par.resize(pos.size())
		var at := {}
		for i in pos.size():
			var k := Vector3i((pos[i] * 5000.0).round())
			if not at.has(k):
				at[k] = i
			par[i] = at[k]
		var root := func(i: int) -> int:
			while par[i] != i:
				par[i] = par[par[i]]
				i = par[i]
			return i
		for t in range(0, idx.size(), 3):
			var a: int = root.call(idx[t])
			for j in [1, 2]:
				var b: int = root.call(idx[t + j])
				par[b] = a
		var box := {}
		for i in pos.size():
			var r: int = root.call(i)
			box[r] = (box[r] as AABB).expand(pos[i]) if box.has(r) else AABB(pos[i], Vector3.ZERO)
		var size := PackedFloat32Array()
		size.resize(idx.size() / 3)
		for t in size.size():
			size[t] = (box[root.call(idx[t * 3])] as AABB).size.length()
		s["size"] = size
	var out := PackedInt32Array()
	var lod: PackedInt32Array = s["lod"]
	for t in idx.size() / 3:
		if s["size"][t] >= d and (lod.is_empty() or lod[t] == 0):
			out.append_array([idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]])
	return out


## A set with only the vertices that `idx` uses.
func _compact(s: Dictionary, idx: PackedInt32Array) -> Dictionary:
	var map := {}
	var o := {"pos": PackedVector3Array(), "nor": PackedVector3Array(), "col": PackedColorArray(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(),
		"atlas": PackedFloat32Array(), "bones": PackedInt32Array(), "weights": PackedFloat32Array(), "idx": PackedInt32Array(), "lod": PackedInt32Array()}
	for i in idx:
		if not map.has(i):
			map[i] = map.size()
			for k: String in ["pos", "nor", "col", "uv", "uv2"]:
				o[k].append(s[k][i])
			for j in 2:
				o["atlas"].append(s["atlas"][i * 2 + j])
			for j in 4:
				o["bones"].append(s["bones"][i * 4 + j])
				o["weights"].append(s["weights"][i * 4 + j])
		o["idx"].append(map[i])
	return o
