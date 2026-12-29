extends SceneTree
## pack_car.gd: turns what tools/real/car/racer.py wrote (car.json, car.bin) into one Godot resource, assets/real/cars/<car>.res:
## the meshes with their levels of detail, skinned to the car's bones (world/car_kit.gd), the rig and the side view.
##
##   godot --headless --path . --script res://tools/real/car/pack_car.gd -- in=/tmp/car/racer car=racer
##
## marks=1: the parts' marks lod 1 (little things: only in the full mesh) and 4 (lib.py stand_in: coarse copies for the lighter meshes) are heeded.
## The resource is a plain Resource with metadata: opaque, glass (ArrayMesh, LODs inside), mid (rivals, ghosts), low, low_glass (for "low"
## graphics), shadow (what casts the shadow), fleet_paint, fleet_dark (Geo arrays for the AI fleet), rig, profile, decals.
## One surface each; per vertex: COLOR = albedo (sRGB) and the baked ambient occlusion in alpha, UV = rest (x, z),
## UV2 = (kind, rest y), CUSTOM0.xy = the texture atlas' UV or a pattern's.

const WORLD_LODS := [[60000, 0.0016], [34000, 0.005], [15000, 0.013], [7000, 0.032], [2600, 0.09]]
const FAR := {"far": 8, "farther": 16} # (bake.py's bits)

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
	var op := _load_set(sets["opaque"])
	# (the parts racer.py marks THIN give half their triangles where it shows least)
	# marks=1: the marks 1 (only in the full mesh) and 4 (stand-ins: only in the lighter ones, never simplified: lib.py stand_in) count too
	var stand := PackedInt32Array()
	if o.has("marks"):
		op["mark"] = PackedInt32Array()
		op["mark"].resize(op["pos"].size())
		for t in op["lod"].size():
			for j in 3:
				op["mark"][op["idx"][t * 3 + j]] = op["lod"][t]
	var keep := PackedInt32Array()
	var thin := PackedInt32Array()
	for t in op["lod"].size():
		if o.has("marks") and op["lod"][t] & 4:
			stand.append_array(op["idx"].slice(t * 3, t * 3 + 3))
			continue
		(thin if op["lod"][t] & 2 else keep).append_array(op["idx"].slice(t * 3, t * 3 + 3))
	print("whole: ", op["idx"].size() / 3, ", thinned: ", thin.size() / 3)
	if thin.size() > 0:
		var half: Array = _steps(op, thin)[0]
		print("  to ", half[0].size() / 3, " error ", half[1])
		keep.append_array(half[0])
		keep.append_array(stand)
		op = _compact(op, keep)
	elif o.has("marks"):
		op = _compact(op, keep + stand)
	if head.get("small", false): # (a car can ask that its little things, lod 1, are still known after the thinning: the coarser levels leave them out)
		op = _load_set(sets["opaque"])
		var flags: PackedInt32Array = op["lod"]
		var all := PackedInt32Array()
		var lods := PackedInt32Array()
		for little in 2:
			for soft in 2:
				var part := PackedInt32Array()
				for t in flags.size():
					if (flags[t] & 25) == little and (flags[t] >> 1 & 1) == soft:
						part.append_array(op["idx"].slice(t * 3, t * 3 + 3))
				if soft == 1 and part.size() > 0:
					part = _steps(op, part)[0][0]
				all.append_array(part)
				for t in part.size() / 3:
					lods.append(little)
		for t in flags.size(): # the coarse levels' own parts (bake.py far())
			for k: String in FAR:
				if flags[t] & int(FAR[k]):
					if not op.has(k):
						op[k] = PackedInt32Array()
					op[k].append_array(op["idx"].slice(t * 3, t * 3 + 3))
		op = _sub(op, all)
		op["lod"] = lods
	var levels := _levels(op, WORLD_LODS)
	res.set_meta("opaque", _mesh(op, op["idx"], levels))
	print("opaque: ", op["idx"].size() / 3, " triangles; levels ", levels.map(func(l: Array) -> String: return "%d at %.4f" % [l[0].size() / 3, l[1]]))
	# rivals and ghosts: the second level in a mesh of its own (so only its corners are moved by the bones)
	var mid := _sub(op, _pick(op, 48000))
	res.set_meta("mid", _mesh(mid, _all(mid), _levels(mid, WORLD_LODS.slice(1))))
	print("mid: ", _all(mid).size() / 3)
	# the light model: the 24k level and what is under it, in a mesh of its own
	# (a car may bring its own, "light": bake.py save's `low`)
	var low := _load_set(sets["light"]) if sets.has("light") else _sub(op, _pick(op, 24000))
	var low_levels := _levels(low, [[9000, 0.02], [3500, 0.07]])
	res.set_meta("low", _mesh(low, _all(low), low_levels))
	print("low: ", _all(low).size() / 3)
	var sh := _sub(op, _pick(op, 16000))
	res.set_meta("shadow", _mesh(sh, _all(sh), _levels(sh, [[6000, 0.02], [2500, 0.07]]), true))
	print("shadow: ", sh["idx"].size() / 3)
	if sets.has("glass"):
		var gl := _load_set(sets["glass"])
		res.set_meta("glass", _mesh(gl, gl["idx"], _levels(gl, [[500, 0.008]])))
		var g2 := _compact(gl, _pick(gl, 600))
		res.set_meta("low_glass", _mesh(g2, g2["idx"], []))
	for f: String in ["fleet_paint", "fleet_dark"]:
		if sets.has(f):
			var s: Dictionary = sets[f]
			res.set_meta(f, {"pos": _v3(s["pos"]), "nor": _v3(s["nor"]), "idx": _ints(s["idx"])})
	res.set_meta("rig", _rig(head["rig"]))
	res.set_meta("profile", _profile(head["profile"]))
	var decals := []
	for d: Array in head.get("decals", []):
		decals.append(d.map(func(q: Array) -> Vector4: return Vector4(q[0], q[1], q[2], q[3])))
	res.set_meta("decals", decals)
	var path := "res://assets/real/cars/%s.res" % car
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/real/cars"))
	var err := ResourceSaver.save(res, path, ResourceSaver.FLAG_COMPRESS)
	print("saved ", path, " ", error_string(err), " ", FileAccess.get_file_as_bytes(path).size() / 1024, " KB")
	quit(0 if err == OK else 1)


static func _vec(q: Array) -> Vector3:
	return Vector3(q[0], q[1], q[2])


## The rig as CarBuild._rig makes it (vectors for the JSON's lists).
static func _rig(r: Dictionary) -> Dictionary:
	var out := {"open": bool(r["open"]), "lean": float(r["lean"]), "roof": float(r.get("roof", INF)), "flap": _vec(r["flap"]) if r.has("flap") else Vector3.ZERO, "seams": [], "stripe": float(r.get("stripe", 0.0))}
	for k: String in ["hip", "u", "f", "neck", "head", "wheel_c", "eye"]:
		out[k] = _vec(r[k])
	for k: String in ["shoulders", "elbows", "hands", "poles", "lamps"]:
		out[k] = r[k].map(_vec)
	if r.has("bonnet"):
		out["bonnet"] = _vec(r["bonnet"])
	out["mounts"] = r.get("mounts", {}) # (plain numbers, as docs/3d-cars.md lists them)
	var b: Array = r["wheel_basis"] # (rows)
	out["wheel_basis"] = Basis(Vector3(b[0][0], b[1][0], b[2][0]), Vector3(b[0][1], b[1][1], b[2][1]), Vector3(b[0][2], b[1][2], b[2][2]))
	out["wheels"] = r["wheels"].map(func(w: Dictionary) -> Dictionary: return {"c": _vec(w["c"]), "r": float(w["r"]), "w": float(w["w"]), "front": bool(w["front"])})
	out["nozzles"] = r["nozzles"].map(func(n: Array) -> Array: return [_vec(n[0]), float(n[1])])
	var f: Vector3 = out["wheels"][0]["c"]
	var a: Vector3 = out["wheels"][2]["c"]
	out["axles"] = Vector4(f.z, f.y, a.z, a.y)
	return out


static func _profile(p: Dictionary) -> Dictionary:
	var parts := []
	for e: Dictionary in p["parts"]:
		var pts := PackedVector2Array()
		for q: Array in e["pts"]:
			pts.append(Vector2(q[0], q[1]))
		var o := {"mat": e["mat"], "pts": pts}
		if e.has("color"):
			o["color"] = Color.hex((int(e["color"]) << 8) | 0xff)
		parts.append(o)
	return {"parts": parts, "wheels": p["wheels"].map(func(w: Dictionary) -> Vector2: return Vector2(w["z"], w["r"])), "rim": Color.hex((int(p["rim"]) << 8) | 0xff)}


func _floats(r: Array) -> PackedFloat32Array:
	return _raw.slice(int(r[0]), int(r[0]) + int(r[1]) * 4).to_float32_array()


func _ints(r: Array) -> PackedInt32Array:
	return _raw.slice(int(r[0]), int(r[0]) + int(r[1]) * 4).to_int32_array()


func _v3(r: Array) -> PackedVector3Array:
	var f := _floats(r)
	var out := PackedVector3Array()
	out.resize(f.size() / 3)
	for i in out.size():
		out[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2]).snappedf(1.0 / 16384.0) # (0.06 mm: the file packs better)
	return out


## One set of the file: {pos, nor, col, uv, uv2, atlas, bones, weights, idx (clockwise, Godot's), lod}.
func _load_set(s: Dictionary) -> Dictionary:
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
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(s, idx, light), [], lods, flags) # (compressed attributes and bones don't go together)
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


## All triangles of a lighter set: its own and the stand-ins.
func _all(s: Dictionary) -> PackedInt32Array:
	return s["idx"] + s["stand"] if s.has("stand") else s["idx"]


## The simplified triangles nearest to `want` in number (the coarse levels' own parts, where the car has some; with the stand-ins, where there are any, as they are).
func _pick(s: Dictionary, want: int) -> PackedInt32Array:
	if s.has("far") and want <= 16000:
		return s["far" if want > 8000 else "farther"]
	if s.has("stand") and s["stand"].size() > 0 and want <= 50000:
		var rest := s.duplicate()
		rest.erase("stand")
		return _pick(rest, maxi(want - s["stand"].size() / 3, want / 4)) + s["stand"]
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
		if s["size"][t] >= d and (lod.is_empty() or (lod[t] & 1) == 0):
			out.append_array([idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]])
	return out


## _compact, with the coarse levels' own parts kept beside the triangles `idx`.
func _sub(s: Dictionary, idx: PackedInt32Array) -> Dictionary:
	var all := idx.duplicate()
	for k: String in FAR:
		if s.has(k):
			all.append_array(s[k])
	var o := _compact(s, all)
	var at := idx.size()
	for k: String in FAR:
		if s.has(k):
			o[k] = o["idx"].slice(at, at + s[k].size())
			at += s[k].size()
	o["idx"] = o["idx"].slice(0, idx.size())
	return o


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
	if s.has("mark"): # (the marks go with the corners; the stand-ins keep to themselves)
		var mark := PackedInt32Array()
		mark.resize(map.size())
		for i: int in map:
			mark[map[i]] = s["mark"][i]
		o["mark"] = mark
		var all: PackedInt32Array = o["idx"]
		o["idx"] = PackedInt32Array()
		o["stand"] = PackedInt32Array()
		for t in range(0, all.size(), 3):
			var k := mark[all[t]]
			(o["stand"] if k & 4 else o["idx"]).append_array(all.slice(t, t + 3))
			if not k & 4:
				o["lod"].append(k & 1)
	return o
