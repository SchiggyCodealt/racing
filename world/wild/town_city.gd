## town_city.gd (v8.3): streets of houses (city.bin, drawn by Monaco's city_walls.gd with town_facade.gdshader), towers, the town's own
## roads, railway and bridge with their lamps, billboards and neon, cranes. Data: town.json (tools/land/town.py).
extends RefCounted

const Kit = preload("res://world/wild/town_kit.gd")
const RoadKit = preload("res://world/wild/road_kit.gd")
const CityKit = preload("res://world/real/city_kit.gd")
const Walls = preload("res://world/real/city_walls.gd")
const CHUNK: Array[float] = [170.0, 170.0, 280.0, 560.0]
const REACH: Array[float] = [450.0, 200.0, 260.0, 200.0, 220.0, 150.0, 170.0]
const CASTS: Array[bool] = [true, false, false, true, false, false, false]
const EVENING := {"day": 0.0, "dusk": 0.42, "night": 0.85}
const SHINE := {"day": 0.0, "dusk": 0.9, "night": 1.6}
const UP := Vector3.UP

static var _facades := {}
static var _lock := Mutex.new()


# ---- houses --------------------------------------------------------------------------------

static func facade(light: String) -> ShaderMaterial:
	_lock.lock()
	var m: ShaderMaterial = _facades.get(light)
	if m == null:
		var old := CityKit.mat("facade")
		m = ShaderMaterial.new()
		m.shader = load("res://world/wild/town_facade.gdshader")
		for p: String in ["tex_alb", "tex_det", "tex_noise", "tex_sign", "tex_shop", "styles"]:
			m.set_shader_parameter(p, old.get_shader_parameter(p))
		m.set_shader_parameter("evening", EVENING[light])
		m.set_shader_parameter("shine", SHINE[light])
		m.set_shader_parameter("street", 0.5 if light == "night" else 0.0)
		_facades[light] = m
	_lock.unlock()
	return m


static func houses(root: Node3D, site: Site, light: String) -> Dictionary:
	var stats := {"houses": 0, "triangles": 0}
	if not FileAccess.file_exists(site.path("city.bin")):
		return stats
	var plan := Walls.Plan.new()
	plan.load_from(site)
	var chunks := {}
	for i in plan.ids.size():
		var o := i * Walls.Plan.WB
		var t := int(plan.b[o + 7])
		var size := CHUNK[t]
		var key := Vector3i(maxi(t, 1), floori(plan.b[o] / size), floori(plan.b[o + 1] / size))
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append(i)
	var keys := chunks.keys()
	var made: Array[Walls] = []
	made.resize(keys.size())
	var work := func(k: int) -> void:
		var w := Walls.new(plan, site)
		for i: int in chunks[keys[k]]:
			w.building(i)
		made[k] = w
	var id := WorkerThreadPool.add_group_task(work, keys.size(), -1, true, "town")
	WorkerThreadPool.wait_for_group_task_completion(id)
	stats.houses = plan.ids.size()
	for k in keys.size():
		_chunk(root, made[k], keys[k], light, stats)
	return stats


static func _chunk(root: Node3D, w: Walls, key: Vector3i, light: String, stats: Dictionary) -> void:
	var mesh := ArrayMesh.new()
	var f := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
			| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	if not w.v.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = w.v
		a[Mesh.ARRAY_NORMAL] = w.n
		a[Mesh.ARRAY_TEX_UV] = w.uv
		a[Mesh.ARRAY_TEX_UV2] = w.uv2
		a[Mesh.ARRAY_CUSTOM0] = w.c0
		a[Mesh.ARRAY_CUSTOM1] = w.c1
		a[Mesh.ARRAY_CUSTOM2] = w.c2
		a[Mesh.ARRAY_COLOR] = w.col
		a[Mesh.ARRAY_INDEX] = w.idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, f)
		mesh.surface_set_material(0, facade(light))
	if not w.rv.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = w.rv
		a[Mesh.ARRAY_NORMAL] = w.rn
		a[Mesh.ARRAY_TEX_UV] = w.ruv
		a[Mesh.ARRAY_CUSTOM0] = w.rl
		a[Mesh.ARRAY_COLOR] = w.rc
		a[Mesh.ARRAY_INDEX] = w.ridx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.surface_set_material(mesh.get_surface_count() - 1, CityKit.mat("roof"))
	stats.triangles += (w.idx.size() + w.ridx.size()) / 3
	var part := Node3D.new()
	part.name = "h%d_%d_%d" % [key.x, key.y, key.z]
	root.add_child(part)
	var mi := MeshInstance3D.new()
	mi.name = "walls"
	mi.mesh = mesh
	if light == "night" and key.x > 1:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.add_child(mi)
	for p in w.bins.size():
		if w.bins[p].buf.is_empty() or (light == "night" and p == CityKit.LEAF):
			continue
		var m := CityKit.node(p, w.bins[p])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if CASTS[p] and light != "night" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = REACH[p]
		if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON: # shutters, balconies: their shadows only on the houses near by
			part.add_child(RoadKit.near_shade(m, 90.0 + CHUNK[key.x] * 0.5))
		part.add_child(m)


# ---- towers --------------------------------------------------------------------------------

const WALLS: Array[Color] = [Color(0.05, 0.06, 0.075), Color(0.16, 0.15, 0.14), Color(0.22, 0.19, 0.16), Color(0.10, 0.105, 0.115), Color(0.26, 0.245, 0.225), Color(0.13, 0.09, 0.075)]


static func towers(root: Node3D, list: Array, lights: Kit.Lights) -> void:
	var by := {}
	for t: Array in list:
		var key := Vector2i(floori(float(t[0]) / 420.0), floori(float(t[1]) / 420.0))
		if not by.has(key):
			by[key] = Kit.Geo.new()
		_tower(by[key], t, lights)
	for key: Vector2i in by:
		var g: Kit.Geo = by[key]
		var m := g.mesh("tower")
		var mi := MeshInstance3D.new()
		mi.name = "towers_%d_%d" % [key.x, key.y]
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


## [x, z, y, yaw, w, d, h, style, seed, lit]
static func _tower(g: Kit.Geo, t: Array, lights: Kit.Lights) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(float(t[8]) * 1e6)
	var h: float = t[6]
	var w: float = t[4]
	var d: float = t[5]
	var style := int(t[7])
	var c := WALLS[rng.randi() % WALLS.size()] if style > 0 else WALLS[[0, 3, 0][rng.randi() % 3]]
	g.at = Transform3D(Basis(UP, float(t[3])), Vector3(t[0], t[2], t[1]))
	var form := rng.randi() % 5 if h > 75.0 else 0
	var put := func(x: float, y0: float, z: float, bw: float, bd: float, y1: float, s: int) -> void:
		g.look(s, c, 1.0, float(t[8]), h, float(t[9]))
		var o := Vector3(x, 0, z)
		var u := 0.0
		for r in 4:   # the four walls, metres going on round the corners
			var b := Basis(UP, r * PI / 2.0)
			var l := bw if r % 2 == 0 else bd
			var e := bd if r % 2 == 0 else bw
			var bay: float = [1.5, 3.0, 2.9, 3.7, 1.0][mini(s, 4)]
			var n := maxf(1.0, roundf(l / bay)) * bay      # whole windows on every side
			var a := o + b * Vector3(-l * 0.5, 0, e * 0.5)
			var x1 := b * Vector3(l, 0, 0)
			g.quad(a + UP * y0, a + UP * y1, a + UP * y1 + x1, a + UP * y0 + x1, Vector2(u, y0), Vector2(u, y1), Vector2(u + n, y1), Vector2(u + n, y0))
			u += n + bay * 20.0
		g.look(9, c * 0.5, 1.0, float(t[8]), h, 0.0)
		g.face(o + Vector3(-bw * 0.5, y1, bd * 0.5), Vector3(bw, 0, 0), Vector3(0, 0, -bd))
	var top := h
	match form:
		0:
			put.call(0.0, -8.0, 0.0, w, d, h, style)
		1:   # a slimmer top
			put.call(0.0, -8.0, 0.0, w, d, h * 0.68, style)
			put.call(0.0, h * 0.68, 0.0, w * 0.74, d * 0.74, h, style)
			w *= 0.74
			d *= 0.74
		2:   # two slabs side by side, one higher
			put.call(-w * 0.24, -8.0, 0.0, w * 0.52, d, h, style)
			put.call(w * 0.26, -8.0, d * 0.06, w * 0.48, d * 0.86, h * 0.84, style)
		3:   # steps
			put.call(0.0, -8.0, 0.0, w, d, h * 0.5, style)
			put.call(0.0, h * 0.5, 0.0, w * 0.82, d * 0.82, h * 0.78, style)
			put.call(0.0, h * 0.78, 0.0, w * 0.6, d * 0.6, h, style)
			w *= 0.6
			d *= 0.6
		4:   # on a broad foot
			put.call(0.0, -8.0, 0.0, w * 1.25, d * 1.2, 15.0, style)
			put.call(0.0, 15.0, 0.0, w * 0.92, d * 0.92, h, style)
	var x0 := -w * 0.24 if form == 2 else 0.0
	put.call(x0, h, 0.0, minf(w * 0.45, 12.0), minf(d * 0.45, 12.0), h + 4.5, 9)
	var at := g.at
	if h > 110.0 and rng.randf() < 0.6:
		put.call(x0, h + 4.5, 0.0, 0.7, 0.7, h + 4.5 + h * 0.17, 9)
		top = h + 4.5 + h * 0.17
	if h > 62.0:
		var red := Color(1.0, 0.05, 0.03)
		lights.add(at * Vector3(x0, top + 1.0, 0), 1.6, red, 3.0, 1, rng.randf(), 0.0045)
		if h > 95.0:
			for q: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, 0.5)]:
				lights.add(at * Vector3(q.x * w * 0.96 * (0.5 if form == 2 else 1.0) + x0, h + 0.8, q.y * d * 0.96), 1.1, red, 2.2, 0, 0.0, 0.003)
	# a lit crown, or a brand's name on the top
	if h > 80.0 and rng.randf() < 0.5:
		var hue: Color = [Color(0.4, 0.7, 1.0), Color(1.0, 0.85, 0.6), Color(0.95, 0.95, 1.0), Color(0.3, 1.0, 0.8), Color(1.0, 0.35, 0.6)][rng.randi() % 5]
		_crowns.append([at, x0, w * (0.52 if form == 2 else (0.92 if form == 4 else 1.0)), d * (0.92 if form == 4 else 1.0), h, hue])
	elif h > 55.0 and rng.randf() < 0.55:
		_names.append([at, x0, w * (0.52 if form == 2 else 1.0), d, h, rng.randi() % 16, rng.randi() % 4])


static var _crowns := []
static var _names := []


## What is made of parts on the towers: rows of light round their tops, names.
static func tower_tops(g: Kit.Geo) -> void:
	for c: Array in _crowns:
		g.at = c[0]
		g.look(Kit.LAMP, c[5], 0.0, 1.8, 0.0)
		for r in 4:
			var b := Basis(UP, r * PI / 2.0)
			var l: float = c[2] if r % 2 == 0 else c[3]
			var e: float = c[3] if r % 2 == 0 else c[2]
			g.face(Vector3(c[1], c[4] - 0.9, 0) + b * Vector3(-l * 0.5 - 0.1, 0, e * 0.5 + 0.12), b * Vector3(l + 0.2, 0, 0), Vector3(0, 0.55, 0))
	for c: Array in _names:
		g.at = c[0]
		g.look(Kit.SIGN, Color.WHITE, 0.0, 2.0, 0.0)
		for r in 2:
			var b := Basis(UP, (r * 2 + int(c[6])) * PI / 2.0)
			var l: float = c[2] if int(c[6]) % 2 == 0 else c[3]
			var e: float = c[3] if int(c[6]) % 2 == 0 else c[2]
			var w := minf(l * 0.8, 17.0)
			g.sign(Vector3(c[1], c[4] - w * 0.5 - 1.2, 0) + b * Vector3(-w * 0.5, 0, e * 0.5 + 0.25), b * Vector3(w, 0, 0), Vector3(0, w * 0.5, 0), 0, c[5])
	_crowns.clear()
	_names.clear()


# ---- ways ----------------------------------------------------------------------------------

static var _way_mats := {}


static func way_mat(light: String) -> ShaderMaterial:
	_lock.lock()
	var m: ShaderMaterial = _way_mats.get(light)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = load("res://world/wild/town_way.gdshader")
		m.set_shader_parameter("tex_alb", load(Kit.TEX + "tr_city/albedo.webp"))
		m.set_shader_parameter("tex_det", load(Kit.TEX + "tr_city/detail.webp"))
		m.set_shader_parameter("tex_noise", load(Kit.TEX + "tr_city/noise.png"))
		m.set_shader_parameter("night", 1.0 if light == "night" else 0.0)
		_way_mats[light] = m
	_lock.unlock()
	return m


class Strip:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var idx := PackedInt32Array()

	## on: lay both edges on this ground (streets), not level across.
	func add(pts: PackedVector3Array, half: float, lanes: float, kind: float, lamps: float, closed := false, on: Site = null) -> void:
		var k := v.size()
		var s := 0.0
		var m := pts.size()
		var rows := m + (1 if closed else 0)
		for r in rows:
			var i := r % m
			var a := pts[(i - 1 + m) % m] if closed else pts[maxi(i - 1, 0)]
			var b := pts[(i + 1) % m] if closed else pts[mini(i + 1, m - 1)]
			var x := UP.cross(b - a)
			x.y = 0.0
			x = x.normalized()                       # to the left
			var no := (b - a).cross(x).normalized()
			for e: float in [half, -half]:
				var p := pts[i] + x * e
				if on != null:
					p.y = on.height(p.x, p.z) + (0.11 if kind < 3.5 else 0.2)
				v.append(p)
				n.append(no)
				uv.append(Vector2(-e, s))
				c0.append_array(PackedFloat32Array([half, lanes, kind, lamps]))
			if r < rows - 1:
				s += pts[i].distance_to(pts[(i + 1) % m])
				var q := k + r * 2
				idx.append_array(PackedInt32Array([q, q + 2, q + 1, q + 1, q + 2, q + 3]))

	func node(name: String, mat_: Material) -> MeshInstance3D:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_CUSTOM0] = c0
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_material(0, mat_)
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi


static func points(w: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Array in w.pts:
		out.append(Vector3(p[0], p[1], p[2]))
	return out


static func ways(root: Node3D, site: Site, d: Dictionary, light: String, lights: Kit.Lights) -> void:
	var strip := Strip.new()
	var streets := Strip.new()
	var posts := Kit.Many.new()
	var conc := Color(0.36, 0.355, 0.34)
	var n := 0
	for w: Dictionary in d.get("ways", []):
		var pts := points(w)
		var half: float = w.half
		var closed: bool = w.closed
		var kind: String = w.kind
		strip.add(pts, half, float(w.lanes), {"motorway": 0.0, "flyover": 1.0, "rail": 2.0}[kind], 36.0 if kind != "rail" else 0.0, closed)
		var keep := {}
		for k: int in w.get("keep", []):
			for q in range(k - 2, k + 3):
				keep[q] = true
		var span: Array = w.get("bridge", [-1, -1])
		# its edges and sides in pieces of about 200 m
		var m := pts.size()
		var g := Kit.Geo.new()
		var long := 0.0
		for i in (m if closed else m - 1):
			var a := pts[i]
			var b := pts[(i + 1) % m]
			var a0 := pts[(i - 1 + m) % m] if closed or i > 0 else a - (b - a)
			var b1 := pts[(i + 2) % m] if closed or i + 2 < m else b + (b - a)
			var xa := UP.cross(b - a0)
			xa = Vector3(xa.x, 0, xa.z).normalized()
			var xb := UP.cross(b1 - a)
			xb = Vector3(xb.x, 0, xb.z).normalized()
			var l := a.distance_to(b)
			for e: float in [1.0, -1.0]:
				var pa := a + xa * e * half
				var pb := b + xb * e * half
				var on := kind != "motorway"
				var foot := 1.7
				var ga := pa.y - site.height(pa.x, pa.z)
				if not on:
					foot = clampf(ga + 1.2, 0.8, 14.0)
				elif ga < 3.2:
					foot = ga + 1.5
				var top := 0.95 if kind != "rail" else 0.8
				g.look(Kit.CONCRETE, conc, 0.5)
				var ia := pa - xa * e * 0.25
				var ib := pb - xb * e * 0.25
				var u0 := Vector2(long, 0)
				var u1 := Vector2(long + l, 0)
				var f := Vector2(0, -foot)
				var t := Vector2(0, top)
				if e > 0.0:    # the left side, seen from outside: b is on the left
					g.quad(pb - UP * foot, pb + UP * top, pa + UP * top, pa - UP * foot, u1 + f, u1 + t, u0 + t, u0 + f)
					g.quad(ia, ia + UP * top, ib + UP * top, ib, u0, u0 + t, u1 + t, u1)
					g.quad(ia + UP * top, pa + UP * top, pb + UP * top, ib + UP * top, u0, u0 + Vector2(0, .25), u1 + Vector2(0, .25), u1)
				else:
					g.quad(pa - UP * foot, pa + UP * top, pb + UP * top, pb - UP * foot, u0 + f, u0 + t, u1 + t, u1 + f)
					g.quad(ib, ib + UP * top, ia + UP * top, ia, u1, u1 + t, u0 + t, u0)
					g.quad(pa + UP * top, ia + UP * top, ib + UP * top, pb + UP * top, u0, u0 + Vector2(0, .25), u1 + Vector2(0, .25), u1)
			if kind != "motorway":
				var h := a.y - site.height(a.x, a.z)
				if h > 3.0:
					var u := Vector2(long, 0)
					g.look(Kit.CONCRETE, conc * 0.8, 0.6)
					g.quad(a + xa * half - UP * 1.7, a - xa * half - UP * 1.7, b - xb * half - UP * 1.7, b + xb * half - UP * 1.7, u, u + Vector2(0, half * 2), u + Vector2(l, half * 2), u + Vector2(l, 0))
				if i % 8 == 4 and h > 3.0 and not keep.has(i) and not (i > int(span[0]) and i < int(span[1])):
					_pier(g, a, xa, h, half, kind == "rail", conc)
			# lamps: an arm over the road every 36 m
			if kind != "rail" and i % 9 == 5:
				var sd := 1.0 if (i / 9) % 2 == 0 or kind == "motorway" else -1.0
				if w.has("side"):
					sd = float(w.side) * (1.0 if _with(site, a, b) else -1.0)
				var p := a + xa * sd * (half - 0.1)
				posts.put(Transform3D(Basis(UP, atan2(-xa.x * sd, -xa.z * sd)), p))
				lights.add(p - xa * sd * 2.3 + UP * 8.75, 2.1, Color(1.0, 0.82, 0.58), 1.5 if light == "night" else 0.0)
			long += l
			if i % 52 == 51:
				root.add_child(g.node("%s_%d_%d" % [kind, n, i], light, light != "night"))
				g = Kit.Geo.new()
		if kind == "motorway" and not closed:
			_portal(g, pts[0], pts[0] - pts[1], half, conc)
			_portal(g, pts[m - 1], pts[m - 1] - pts[m - 2], half, conc)
		if not g.empty():
			root.add_child(g.node("%s_%d_end" % [kind, n], light, light != "night"))
		n += 1
	for s: Array in d.get("streets", []):  # (at night only: straight ones through the blocks)
		var a := Vector2(s[0], s[1])
		var b := Vector2(s[2], s[3])
		var m := maxi(2, ceili(a.distance_to(b) / 8.0))
		var pts := PackedVector3Array()
		for i in m + 1:
			var p := a.lerp(b, float(i) / m)
			var x := (b - a).normalized().orthogonal() * float(s[4]) * 0.5
			var y := maxf(site.height(p.x, p.y), maxf(site.height(p.x + x.x, p.y + x.y), site.height(p.x - x.x, p.y - x.y)))
			pts.append(Vector3(p.x, y + 0.09, p.y))
		streets.add(pts, float(s[4]) * 0.5, 2.0, 3.0, 30.0)
		var dir := (b - a).normalized()
		for i in range(0, int(a.distance_to(b) / 30.0) + 1):
			var sd := 1.0 if i % 2 == 0 else -1.0
			var p := a + dir * (i * 30.0) + dir.orthogonal() * sd * (float(s[4]) * 0.5 + 0.8)
			var o := Vector3(p.x, site.height(p.x, p.y), p.y)
			var to := -dir.orthogonal() * sd
			posts.put(Transform3D(Basis(UP, atan2(to.x, to.y)).scaled(Vector3.ONE * 0.8), o))
			lights.add(o + Vector3(to.x * 1.9, 7.0, to.y * 1.9), 1.5, Color(1.0, 0.72, 0.42), 1.1)
	for f: Dictionary in d.get("fronts", []):
		var pts := PackedVector3Array()
		for q: Array in f.pts:
			pts.append(Vector3(q[0], site.height(q[0], q[1]) + 0.1, q[1]))
		streets.add(pts, f.half, 2.0, float(f.kind), 30.0 if int(f.kind) == 3 and light == "night" else 0.0, false, site)
		if int(f.kind) == 3 and light == "night":
			for i in range(3, pts.size(), 6):
				var x := UP.cross(pts[i] - pts[i - 1]).normalized()
				if site.near(pts[i].x + x.x * 3.0, pts[i].z + x.z * 3.0, 60.0).d > site.near(pts[i].x, pts[i].z, 60.0).d:
					x = -x                                # the posts stand on the side of the race road
				var o := pts[i] + x * (float(f.half) + 0.7)
				o.y = site.height(o.x, o.z)
				posts.put(Transform3D(Basis(UP, atan2(-x.x, -x.z)).scaled(Vector3.ONE * 0.8), o))
				lights.add(o + Vector3(-x.x * 1.9, 7.0, -x.z * 1.9), 1.5, Color(1.0, 0.72, 0.42), 1.1)
	if not strip.v.is_empty():
		root.add_child(strip.node("ways", way_mat(light)))
	if not streets.v.is_empty():
		root.add_child(streets.node("streets", way_mat(light)))
	if posts.count() > 0:
		root.add_child(posts.node("lamp_posts", lamp_post().mesh(light), false, 420.0))


## Does the race road run the same way here as a -> b?
static func _with(site: Site, a: Vector3, b: Vector3) -> bool:
	var n := site.near(a.x, a.z, 60.0)
	if n.i < 0:
		return true
	return site.track.tx[n.i] * (b.x - a.x) + site.track.tz[n.i] * (b.z - a.z) > 0.0


static func _pier(g: Kit.Geo, a: Vector3, x: Vector3, h: float, half: float, rail: bool, c: Color) -> void:
	var b := Basis(x, UP, x.cross(UP))
	g.look(Kit.CONCRETE, c * 0.95, 0.7)
	g.box(a - UP * 2.9, Vector3(half * 1.75, 1.25, 2.2), b, 0)
	if rail:
		g.box(a - UP * (h + 1.0), Vector3(half * 0.95, h - 1.9, 1.7), b, 12)
	else:
		for e: float in [-0.5, 0.5]:
			g.box(a + x * e * half - UP * (h + 1.0), Vector3(1.5, h - 1.9, 1.6), b, 12)


## Where the other carriageway goes underground: a frame of concrete round the dark.
static func _portal(g: Kit.Geo, p: Vector3, out: Vector3, half: float, c: Color) -> void:
	out.y = 0.0
	out = out.normalized()
	var b := Basis(UP.cross(out).normalized(), UP, out)
	g.look(Kit.CONCRETE, c, 0.6)
	for e: float in [-1.0, 1.0]:
		g.box(p + b.x * e * (half + 0.9) + out * 6.0 - UP * 2.0, Vector3(1.8, 8.6, 14.0), b)
	g.box(p + out * 6.0 + UP * 5.4, Vector3(half * 2 + 3.6, 2.4, 14.0), b, 0)
	g.look(Kit.STEEL, Color(0.004, 0.004, 0.005), 0.0)
	g.face(p + b.x * half + out * 9.0 - UP * 1.0, -b.x * half * 2.0, UP * 6.6)
	g.look(Kit.LAMP, Color(1.0, 0.8, 0.5), 0.0, 1.6, 0.0)
	for e: float in [-0.5, 0.5]:
		g.box(p + b.x * e * half + out * 3.0 + UP * 5.2, Vector3(0.3, 0.12, 8.0), b, 0)


## A lamp post 9 m high, its arm to +z.
static func lamp_post() -> Kit.Geo:
	var g := Kit.Geo.new()
	g.look(Kit.STEEL, Color(0.30, 0.31, 0.32), 0.2)
	g.cyl(Vector3(0, -0.5, 0), 0.11, 0.06, 9.3, 6, false)
	g.beam(Vector3(0, 8.7, 0), Vector3(0, 8.95, 1.9), 0.07, 0.07)
	g.box(Vector3(0, 8.85, 2.2), Vector3(0.28, 0.12, 0.75))
	g.look(Kit.LAMP, Color(1.0, 0.86, 0.66), 0.0, 7.0, 0.02)
	g.face(Vector3(-0.12, 8.84, 1.9), Vector3(0.24, 0, 0), Vector3(0, 0, 0.6))
	return g


# ---- bridge, station -----------------------------------------------------------------------

## A cable-stayed bridge: two pylons like an A, fans of cables with lamps at their feet.
static func bridge(root: Node3D, b: Dictionary, half: float, light: String, lights: Kit.Lights) -> void:
	var g := Kit.Geo.new()
	g.at = Transform3D(Basis(UP, float(b.yaw)), Vector3(b.x, b.y, b.z))
	var foot := float(b.foot) - float(b.y) - 6.0
	var s: float = b.span * 0.52
	var h := clampf(float(b.span) * 0.62, 58.0, 84.0)
	var c := Color(0.62, 0.62, 0.6)
	for e: float in [-1.0, 1.0]:
		var z := e * s
		g.look(Kit.CONCRETE, c, 0.3)
		for x: float in [-1.0, 1.0]:
			g.beam(Vector3(x * (half + 5.0), foot, z), Vector3(x * (half + 1.6), 6.0, z), 3.0, 3.6)
			g.beam(Vector3(x * (half + 1.6), 5.0, z), Vector3(x * 1.4, h, z), 2.4, 3.0)
			lights.add(g.at * Vector3(x * (half + 1.0), 3.0, z + 2.5), 3.5, Color(0.45, 0.65, 1.0), 1.2, 0, 0.0, 0.003)
		g.box(Vector3(0, -3.2, z), Vector3(half * 2.0 + 6.0, 2.2, 3.4), Basis.IDENTITY, 0)
		g.box(Vector3(0, h * 0.62, z), Vector3(half * 0.95, 1.8, 2.6), Basis.IDENTITY, 0)
		g.box(Vector3(0, h - 9.0, z), Vector3(3.2, 13.0, 3.2), Basis.IDENTITY, 0)
		# light running up the inside of the legs, as on the pictures of every new bridge
		g.look(Kit.LAMP, Color(0.35, 0.6, 1.0), 0.0, 2.4, 0.0)
		for x: float in [-1.0, 1.0]:
			for f: float in [-1.0, 1.0]:
				g.beam(Vector3(x * (half + 0.4), 7.0, z + f * 1.55), Vector3(x * 1.2, h - 1.0, z + f * 1.55), 0.22, 0.22)
		lights.add(g.at * Vector3(0, h + 5.0, z), 1.8, Color(1.0, 0.05, 0.03), 3.0, 1, e * 0.3, 0.005)
		g.look(Kit.CHROME, Color(0.75, 0.77, 0.8), 0.0, 0.0)
		for k in 11:
			var t := (k + 1.0) / 11.0
			for f: float in [-1.0, 1.0]:
				var to := z + f * t * (s * 0.97)
				var y := h - 1.5 - (1.0 - t) * 9.0
				for x: float in [-1.0, 1.0]:
					g.beam(Vector3(x * 1.2, y, z), Vector3(x * (half - 0.3), 0.9, to), 0.2, 0.2)
					if k % 2 == 1 and x > 0.0:
						lights.add(g.at * Vector3(x * half, 1.3, to), 0.8, Color(0.55, 0.75, 1.0), 1.0)
						lights.add(g.at * Vector3(-x * half, 1.3, to), 0.8, Color(0.55, 0.75, 1.0), 1.0)
	root.add_child(g.node("bridge", light, light != "night"))


## A station on the viaduct: two platforms, a glazed roof on arches, stairs' towers with the clock, the name in lights.
static func station(root: Node3D, s: Dictionary, half: float, light: String, lights: Kit.Lights) -> void:
	var g := Kit.Geo.new()
	g.at = Transform3D(Basis(UP, float(s.yaw)), Vector3(s.x, s.y, s.z))
	var long: float = s.long
	var foot := float(s.foot) - float(s.y) - 2.0
	var plat := 5.4
	for e: float in [-1.0, 1.0]:
		var x := e * (half + plat * 0.5)
		g.look(Kit.CONCRETE, Color(0.5, 0.49, 0.47), 0.3)
		g.box(Vector3(x, 0.0, 0), Vector3(plat, 1.0, long), Basis.IDENTITY, 0)
		g.box(Vector3(x, foot, 0), Vector3(plat - 0.6, -foot, long * 0.94), Basis.IDENTITY, 12)
		g.look(Kit.GLASS, Color(0.45, 0.46, 0.48), 0.0, 1.5, 3.0, 0.9)      # shops under the platforms
		g.face(Vector3(x + e * (plat * 0.5 - 0.28), foot + 2.0, long * 0.46 * e), Vector3(0, 0, -long * 0.92 * e), Vector3(0, minf(-foot - 2.4, 5.4), 0))
		g.look(Kit.GLASS, Color(0.55, 0.57, 0.6), 0.0, 0.9, 2.5, 0.0)
		g.face(Vector3(x + e * plat * 0.5, 1.0, long * 0.5 * e), Vector3(0, 0, -long * e), Vector3(0, 2.6, 0), true)
		g.look(Kit.LAMP, Color(1.0, 0.94, 0.82), 0.0, 3.2, 0.1)
		g.box(Vector3(x, 4.7, 0), Vector3(0.35, 0.12, long * 0.95), Basis.IDENTITY, 0)
		for k in 6:
			g.look(Kit.SIGN, Color.WHITE, 0.0, 1.6, 0.4)
			g.sign(Vector3(x - e * 0.1, 2.2, -long * 0.42 + k * long * 0.17 + 2.0 * e), Vector3(0, 0, -4.0 * e), Vector3(0, 1.0, 0), 1, 13)
			lights.add(g.at * Vector3(x, 4.4, -long * 0.42 + k * long * 0.17), 3.0, Color(1.0, 0.9, 0.72), 0.55)
	# the roof: a flat vault of glass on steel arches
	var w := half + plat + 1.0
	var steps := 8
	var ribs := 14
	for r in ribs + 1:
		var z := -long * 0.5 + long * r / ribs
		var last := Vector3.ZERO
		for q in steps + 1:
			var a := PI * q / steps
			var p := Vector3(-cos(a) * w, 3.8 + sin(a) * 6.6, z)
			if q > 0:
				g.look(Kit.STEEL, Color(0.6, 0.62, 0.64), 0.2)
				g.beam(last, p, 0.28, 0.34)
				if r < ribs:
					var n := Vector3(0, 0, long / ribs)
					g.look(Kit.GLASS, Color(0.5, 0.55, 0.6), 0.1, 0.9, 1.5, 0.35)
					g.face(last + n, p - last, -n, true)
			last = p
	for e: float in [-1.0, 1.0]:
		g.look(Kit.STONE, Color(0.55, 0.52, 0.47), 0.4)
		g.box(Vector3(w + 3.0, foot, e * long * 0.36), Vector3(6.5, -foot + 11.0, 9.0))
		g.look(Kit.LAMP, Color(1.0, 0.95, 0.85), 0.0, 2.2, 0.5)
		g.face(Vector3(w + 6.28, 6.0, e * long * 0.36 + 1.7), Vector3(0, 0, -3.4), Vector3(0, 3.4, 0))
		g.look(Kit.SIGN, Color.WHITE, 0.0, 3.4, 0.4)
		g.sign(Vector3(e * (w + 0.4), 5.4, 14.0 * e), Vector3(0, 0, -28.0 * e), Vector3(0, 7.0, 0), 1, 13)
	root.add_child(g.node("station", light, light != "night"))


# ---- billboards, neon, cranes --------------------------------------------------------------

static func boards(g: Kit.Geo, d: Dictionary, site: Site, lights: Kit.Lights) -> void:
	for b: Array in d.get("boards", []):
		var o := Vector3(b[0], b[2], b[1])
		g.at = Transform3D(Basis(UP, float(b[3])), o)
		var w: float = b[4]
		var y := 6.0
		var foot := site.height(o.x, o.z) - o.y - 1.5
		g.look(Kit.STEEL, Color(0.16, 0.165, 0.17), 0.4)
		g.cyl(Vector3(0, foot, -0.8), 0.45, 0.4, y - foot + w * 0.25, 10, false)
		g.box(Vector3(0, y - 0.3, -0.45), Vector3(w + 0.5, w * 0.5 + 0.6, 0.7), Basis.IDENTITY, 0)
		g.look(Kit.SIGN, Color.WHITE, 0.0, 1.5, 0.12)
		g.sign(Vector3(-w * 0.5, y, -0.08), Vector3(w, 0, 0), Vector3(0, w * 0.5, 0), 0, int(b[5]))


## Neon on the houses near the road: upright signs at their corners, words over the roofs.
static func neon(g: Kit.Geo, site: Site, light: String) -> void:
	if not FileAccess.file_exists(site.path("city.bin")):
		return
	var plan := Walls.Plan.new()
	plan.load_from(site)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	g.at = Transform3D.IDENTITY
	for i in plan.ids.size():
		var o := i * Walls.Plan.WB
		if int(plan.b[o + 7]) > 1:
			continue
		var w := int(plan.b[o + 17]) * Walls.Plan.WV
		var np := int(plan.v[w + 3])
		if np != 4 or rng.randf() > (0.55 if light == "night" else 0.0):
			continue
		var f0 := int(plan.v[w + 2])
		var ring := PackedVector2Array()
		for k in np:
			ring.append(Vector2(plan.p[(f0 + k) * 2], plan.p[(f0 + k) * 2 + 1]))
		# the wall that looks at the road, or along it against the traffic
		var best := -1
		var near := INF
		for k in np:
			var m := (ring[k] + ring[(k + 1) % np]) * 0.5
			var q := site.near(m.x, m.y, 80.0)
			if q.d < near:
				near = q.d
				best = k
		if best < 0 or near > 70.0:
			continue
		var a := ring[best]
		var b := ring[(best + 1) % np]
		var l := a.distance_to(b)
		var dir := Vector3(b.x - a.x, 0, b.y - a.y) / l
		var out := Vector3(-dir.z, 0, dir.x)
		var y0 := maxf(site.height(plan.b[o + 2], plan.b[o + 3]), 1.2)
		var top := y0 + plan.b[o + 4] + (plan.b[o + 6] - 1.0) * plan.b[o + 5]
		var at := Vector3(a.x, 0, a.y)
		if rng.randf() < 0.62 and top - y0 > 9.0:
			var h := minf(top - y0 - 5.0, rng.randf_range(5.0, 9.5))
			var wide := h * 0.25
			var p := at + dir * (0.5 if rng.randf() < 0.5 else l - 0.5) + out * 0.35 + UP * (y0 + 4.6)
			var n := rng.randi() % 16
			g.look(Kit.SIGN, Color.WHITE, 0.0, 3.6, 0.1)
			g.sign(p + dir * 0.12, out * wide, UP * h, 2, n)          # seen from both ways along the road
			g.sign(p + out * wide - dir * 0.12, -out * wide, UP * h, 2, n)
			g.look(Kit.STEEL, Color(0.05, 0.05, 0.055), 0.1)
			g.face(p + out * wide - dir * 0.12, dir * 0.24, UP * h)
		elif l > 10.0:
			var wide := minf(l * 0.8, rng.randf_range(9.0, 18.0))
			var h := wide * 0.25
			var p := at + dir * (l - wide) * 0.5 + out * 0.3 + UP * (top + 1.6)
			g.look(Kit.SIGN, Color.WHITE, 0.0, 3.6, 0.1)
			g.sign(p, dir * wide, UP * h, 1, rng.randi() % 14)
			g.look(Kit.STEEL, Color(0.05, 0.05, 0.055), 0.1)
			g.face(p + dir * wide - out * 0.1, -dir * wide, UP * h)
			for k in 4:
				g.beam(p + dir * wide * (0.1 + k * 0.266) - UP * 2.0 - out * 0.9, p + dir * wide * (0.1 + k * 0.266) + UP * h * 0.8 - out * 0.1, 0.1, 0.1)


## [x, z, y, yaw, height]: a tower crane of lattice, with its lamps.
static func cranes(g: Kit.Geo, d: Dictionary, lights: Kit.Lights) -> void:
	for c: Array in d.get("cranes", []):
		g.at = Transform3D(Basis(UP, float(c[3])), Vector3(c[0], c[2], c[1]))
		var h: float = c[4]
		g.look(Kit.STEEL, Color(0.72, 0.42, 0.04), 0.3, 0.035)
		g.lattice(Vector3(0, -1, 0), Vector3(0, h, 0), 1.9, 2.4)
		g.lattice(Vector3(0, h + 1.2, 1.0), Vector3(0, h + 1.2, 52.0), 1.4, 2.2)
		g.lattice(Vector3(0, h + 1.2, -1.0), Vector3(0, h + 1.2, -15.0), 1.4, 2.2)
		g.lattice(Vector3(0, h, 0), Vector3(0, h + 9.0, 0), 1.3, 2.0)
		g.beam(Vector3(0, h + 9.0, 0), Vector3(0, h + 1.9, 36.0), 0.09, 0.09)
		g.beam(Vector3(0, h + 9.0, 0), Vector3(0, h + 1.9, -14.0), 0.09, 0.09)
		g.look(Kit.CONCRETE, Color(0.4, 0.4, 0.39), 0.4)
		g.box(Vector3(0, h - 1.8, -13.0), Vector3(1.6, 2.6, 3.0), Basis.IDENTITY, 0)
		g.box(Vector3(0, -2, 0), Vector3(6, 2.6, 6))
		g.look(Kit.GLASS, Color(0.6, 0.4, 0.1), 0.0, 1.2, 0.8, 1.0)
		g.box(Vector3(1.4, h - 0.6, 0.8), Vector3(1.4, 2.1, 1.8), Basis.IDENTITY, 0)
		g.look(Kit.CHROME, Color(0.3, 0.3, 0.3), 0.0)
		g.beam(Vector3(0, h + 0.6, 31.0), Vector3(0, h * 0.55, 31.0), 0.07, 0.07)
		for p: Vector3 in [Vector3(0, h + 9.4, 0), Vector3(0, h + 2.2, 52.0), Vector3(0, h + 2.2, -15.0)]:
			lights.add(g.at * p, 1.2, Color(1.0, 0.06, 0.03), 2.6, 0, 0.0, 0.0035)
		lights.add(g.at * Vector3(0, h * 0.8, 1.6), 2.4, Color(1.0, 0.95, 0.85), 1.6, 0, 0.0, 0.004)
