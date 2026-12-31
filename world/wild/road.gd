## road.gd (v8.2): the road through invented land: its surface, the verge beside it, barriers, cones, gates.
## ------------------------------------------------------------------
## The road itself lies exactly where the cars drive (TrackCtx.surf_y); the verge (RoadLook: ridges, snow banks, the flanks of
## the jumps) runs from its edge down onto the land and thins out there by alpha, ragged, so there is no straight line between
## road and land and no gap. What it looks like is shaders/road.gdshaderinc; road_look.gd says what lies where.
## (v8.3) A track with walls all the way (RoadLook.walled) is put together by _walled(): road_race.gd (the surface, paint, kerbs),
## road_walls.gd (barriers), road_works.gd (bridges, tunnel, ramps), trackside_race.gd; only the verge below them is the same.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const RoadLook = preload("res://world/wild/road_look.gd")
const RoadKit = preload("res://world/wild/road_kit.gd")
const Gates = preload("res://world/wild/road_gates.gd")
const Barriers = preload("res://world/wild/road_barriers.gd")
const Things = preload("res://world/wild/road_things.gd")
const Race = preload("res://world/wild/road_race.gd")
const Circuit = preload("res://world/wild/road_circuit.gd")
const Walls = preload("res://world/wild/road_walls.gd")
const Works = preload("res://world/wild/road_works.gd")
const RaceSide = preload("res://world/wild/trackside_race.gd")
const CircuitSide = preload("res://world/wild/trackside_circuit.gd")
const CHUNK := 200  # samples a mesh (about 400 m)
const ACROSS: PackedFloat32Array = [1.0, 0.5, 0.0, -0.5, -1.0]
const TUCK := 0.35  # m that the road's own mesh runs on under the verge


static func build(node: Node3D, site: Site, c: RefCounted) -> void:
	var root := RealTrack.root(node, "road")
	var ms := {}
	var t0 := Time.get_ticks_usec()
	var k := RoadLook.of(site, c)
	ms["look"] = (Time.get_ticks_usec() - t0) / 1000
	if k.walled:
		_walled(node, root, k, ms)
		return
	t0 = Time.get_ticks_usec()
	var mats := materials(k)
	var i := 0
	var q := 0
	while i < c.segs:
		var j := mini(i + CHUNK, c.segs)
		root.add_child(_surface(k, i, j, mats[0], q))
		root.add_child(_verge(k, i, j, mats[1], q))
		i = j
		q += 1
	ms["mesh"] = (Time.get_ticks_usec() - t0) / 1000
	t0 = Time.get_ticks_usec()
	Barriers.build(root, k)
	ms["barriers"] = (Time.get_ticks_usec() - t0) / 1000
	t0 = Time.get_ticks_usec()
	Gates.build(node, root, k, Things.of(node))
	_cones(node, k)
	ms["gates"] = (Time.get_ticks_usec() - t0) / 1000
	node.stats["road_ms"] = ms


## The road of a walled track.
static func _walled(node: Node3D, root: Node3D, k: RoadLook, ms: Dictionary) -> void:
	var step := func(what: String, f: Callable) -> void:
		var t0 := Time.get_ticks_usec()
		f.call()
		ms[what] = (Time.get_ticks_usec() - t0) / 1000
	step.call("mesh", func() -> void:
		if k.circuit:  # (v8.4) its run-off is its verge
			Circuit.build(root, k)
			return
		Race.build(root, k)
		var mat := materials(k)[1]
		var i := 0
		var q := 0
		while i < k.c.segs:
			var j := mini(i + CHUNK, k.c.segs)
			root.add_child(_verge(k, i, j, mat, q))
			i = j
			q += 1)
	step.call("barriers", func() -> void: Walls.build(root, k))
	step.call("works", func() -> void:
		var b := RoadKit.Batch.new(RoadKit.of(k), 300.0)
		Works.build(root, k, b)
		b.build(root, "works"))
	step.call("gates", func() -> void:
		Things.of(node)  # (nothing gives way here, all of it is behind the walls; and there are no cones)
		_cones(node, k)
		if k.circuit:
			CircuitSide.gates(node, root, k)
		else:
			RaceSide.gates(node, root, k))
	node.stats["road_ms"] = ms


## The cones (sim/cones.gd; TrackMesh throws them about) as real ones, on the ground as it is drawn.
static func _cones(node: Node3D, k: RoadLook) -> void:
	node._build_cones()
	if node.cone_mmi == null:
		return
	var mm: MultiMesh = node.cone_mmi.multimesh
	mm.mesh = RoadKit.of(k).mesh("cone")
	for q in mm.instance_count:
		var x: Transform3D = node.cone_rest[q]
		x.origin.y = k.edge(k.cones.sample[q], k.cones.side[q], Cones.EDGE).y - 0.005
		x.basis = x.basis * Basis(Vector3.UP, fposmod(q * 2.4, TAU))
		node.cone_rest[q] = x
		mm.set_instance_transform(q, x)
	node.cone_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.cone_mmi.visibility_range_end = 0.0


static func _tex(id: String, file: String) -> Texture2D:
	return load("res://assets/real/tex/%s/%s" % [id, file])


## [the road's material, the verge's]
static func materials(k: RoadLook) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var s: Array = [k.ground(0), k.ground(1)]
	for f: String in ["road", "road_verge"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://world/wild/shaders/%s.gdshader" % f)
		m.set_shader_parameter("grain_tex", _tex("asphalt_pit_lane", "albedo.jpg"))
		m.set_shader_parameter("grain_nrm", _tex("asphalt_pit_lane", "normal.jpg"))
		m.set_shader_parameter("macro_tex", _tex("tr_road_macro", "map.png"))
		m.set_shader_parameter("cracks_tex", _tex("wr_cracks", "map.webp"))
		m.set_shader_parameter("tracks_tex", _tex("wr_tracks", "map.webp"))
		m.set_shader_parameter("stones_tex", _tex("wr_gravel", "albedo.jpg"))
		for q in 2:
			var kind: int = RoadLook.KINDS[s[q]]
			m.set_shader_parameter("kind_%d" % (q + 1), kind)
			m.set_shader_parameter("map_%d" % (q + 1), _tex(RoadLook.MAPS[kind], "map.webp"))
			m.set_shader_parameter("tint_%d" % (q + 1), k.color(s[q]))
		var p := k.place
		m.set_shader_parameter("tone", Color.html(p.tone))
		m.set_shader_parameter("paint", Color.html(p.paint))
		m.set_shader_parameter("centre", Vector4(p.centre[0], p.centre[1], p.centre[2], p.centre[3]))
		m.set_shader_parameter("edge_line", Vector2(p.edge[0], p.edge[1]))
		m.set_shader_parameter("paint_worn", float(p.get("worn", 0.4)))
		m.set_shader_parameter("aged", float(p.get("aged", 0.5)))
		var lips := Vector4.ONE * -1000.0
		var feet := lips
		for q in mini(k.t.kickers.size(), 4):
			lips[q] = float(k.t.kickers[q].lip) * k.sl
			feet[q] = float(k.t.kickers[q].foot) * k.sl
		m.set_shader_parameter("lips", lips)
		m.set_shader_parameter("feet", feet)
		m.set_shader_parameter("spray", Color(0.75, 0.05, 0.10) if ["snow", "ice"].has(k.ground(0)) or ["snow", "ice"].has(k.ground(1)) else Color(0.84, 0.82, 0.76))
		var r := RandomNumberGenerator.new()
		r.seed = k.c.seed * 7 + 3
		m.set_shader_parameter("seed", Vector4(r.randf(), r.randf(), r.randf(), r.randf()))
		m.set_shader_parameter("gates", Vector2(k.t.start_line * k.sl, k.t.finish_idx * k.sl))
		out.append(m)
	return out


const FLAGS := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)


## The arrays of a mesh with `rows` rows of `per` vertices, and what the shader wants to know of each row's sample.
class Sheet:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var tan := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var idx := PackedInt32Array()

	func _init(size: int) -> void:
		pos.resize(size)
		nor.resize(size)
		tan.resize(size * 4)
		uv.resize(size)
		uv2.resize(size)
		col.resize(size)
		c0.resize(size * 4)
		c1.resize(size * 4)

	func put(v: int, k: RoadLook, i: int, p: Vector3, lat: float, s: float, rim: Vector2, alpha: float) -> void:
		pos[v] = p
		uv[v] = Vector2(lat, s)
		uv2[v] = rim
		col[v] = Color(k.near[i], k.bend[i], k.snow[i], alpha)
		var q := v * 4
		tan[q] = k.t.nx[i]
		tan[q + 2] = k.t.nz[i]
		tan[q + 3] = 1.0
		c0[q] = k.lat[i]
		c0[q + 1] = k.brake[i]
		c0[q + 2] = k.power[i]
		c0[q + 3] = k.t.hw[i]
		c1[q] = k.w1[i]
		c1[q + 1] = k.w2[i]
		c1[q + 2] = k.v1[i]
		c1[q + 3] = k.v2[i]

	func instance(mat: Material, name: String) -> MeshInstance3D:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_NORMAL] = nor
		arr[Mesh.ARRAY_TANGENT] = tan
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_CUSTOM0] = c0
		arr[Mesh.ARRAY_CUSTOM1] = c1
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, FLAGS)
		m.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = m
		return mi


## The road's normal at sample i.
static func _up(c: TrackCtx, i: int) -> Vector3:
	var t := c.track
	var a := c.wrap(i - 1)
	var b := c.wrap(i + 1)
	var u := Vector3(t.px[b] - t.px[a], t.py[b] - t.py[a], t.pz[b] - t.pz[a]).cross(Vector3(t.nx[i], -c.tan_b[i], t.nz[i])).normalized()
	return u if u.y > 0.0 else -u


static func _surface(k: RoadLook, i0: int, i1: int, mat: Material, q: int) -> MeshInstance3D:
	var c := k.c
	var t := k.t
	var per := ACROSS.size()
	var g := Sheet.new((i1 - i0 + 1) * per)
	var v := 0
	for r in range(i0, i1 + 1):
		var i := c.wrap(r)
		var up := _up(c, i)
		for f in ACROSS:
			var lat := f * t.hw[i]
			g.put(v, k, i, c.P(i, lat), lat, r * k.sl, Vector2.ZERO, 1.0)
			g.nor[v] = up
			v += 1
	for r in i1 - i0:
		for f in per - 1:
			var a := r * per + f
			g.idx.append_array(PackedInt32Array([a, a + per, a + 1, a + per, a + per + 1, a + 1]))
	var mi := g.instance(mat, "road-surface-%d" % q)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if t.kickers.size() > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Both strips beside the road between samples i0 and i1.
static func _verge(k: RoadLook, i0: int, i1: int, mat: Material, q: int) -> MeshInstance3D:
	var c := k.c
	var t := k.t
	var m := RoadLook.COLS.size()
	var rows := i1 - i0 + 1
	var g := Sheet.new(rows * m * 2)
	for o in 2:
		var side := 1.0 if o == 0 else -1.0
		var y := k.y_l if o == 0 else k.y_r
		var ext := k.ext_l if o == 0 else k.ext_r
		var ridge := k.ridge_l if o == 0 else k.ridge_r
		var first := o * rows * m
		for r in rows:
			var i := c.wrap(i0 + r)
			var s := (i0 + r) * k.sl
			var sx := t.nx[i] * side
			var sz := t.nz[i] * side
			var x0 := t.px[i] + sx * t.hw[i]
			var z0 := t.pz[i] + sz * t.hw[i]
			var f := ext[i]
			var far := RoadLook.out(m - 1, f)
			# how far it reaches out over the land: loose roads fray more; beyond its ridge
			var reach := (far - 1.1) if f > 1.05 else lerpf(1.0, 1.7, clampf(k.w1[i] + k.w2[i], 0.0, 1.0)) + ridge[i] * 1.2
			for e in m:
				var d := RoadLook.out(e, f)
				g.put(first + r * m + e, k, i, Vector3(x0 + sx * d, y[i * m + e], z0 + sz * d), side * (t.hw[i] + d), s, Vector2(reach, ridge[i]), 0.0 if e == m - 1 else 1.0)
		# its own normals, from its neighbours
		for r in rows:
			var ra := maxi(r - 1, 0)
			var rb := mini(r + 1, rows - 1)
			g.nor[first + r * m] = _up(c, c.wrap(i0 + r))
			for e in range(1, m):
				var v := first + r * m + e
				var along := g.pos[first + rb * m + e] - g.pos[first + ra * m + e]
				var way := g.pos[mini(v + 1, first + r * m + m - 1)] - g.pos[v - 1]
				g.nor[v] = (along.cross(way) * side).normalized()
		for r in rows - 1:
			if k.walled and k.plan.bare(c.wrap(i0 + r)):
				continue  # (a bridge, a tunnel, a ramp on posts)
			for e in m - 1:
				var a := first + r * m + e
				if o == 0:
					g.idx.append_array(PackedInt32Array([a, a + 1, a + m, a + 1, a + m + 1, a + m]))
				else:
					g.idx.append_array(PackedInt32Array([a, a + m, a + 1, a + m, a + m + 1, a + 1]))
	var mi := g.instance(mat, "road-verge-%d" % q)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
