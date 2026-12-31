## road_circuit.gd (v8.4): the road of a real circuit and everything on the ground beside it: road_race.gd's surface with the lines at its
## edges, kerbs outside them, and the run-off out to the barriers (gravel, paving, worn grass), drawn by shaders/race_ground.gdshader.
## ------------------------------------------------------------------
## Where things lie: look.edges (road_edges.gd, from edges.json); the colours are the place's (RoadLook.WALLED): `public`: stretches [from,
## to] (shares of the lap) that are an ordinary road the rest of the year: old asphalt, a middle line; `kerb_sets`: pairs of colours.
extends "res://world/wild/road_race.gd"

const RoadEdges = preload("res://world/wild/road_edges.gd")
## the run-off mesh's columns, m from the road's edge
const OUT: PackedFloat32Array = [0.0, 0.35, 1.0, 2.0, 3.5, 5.5, 8.0, 11.0, 15.0, 19.0, 23.0, 28.0, 33.0, 39.0, 45.0, 52.0, 62.0]
const LINE_OUT := 0.02

var e: RoadEdges
var old := PackedByteArray()  # per sample: an ordinary road
var second := {}              # the materials of the race circuit's own asphalt where the rest is public road


static func build(root: Node3D, look: RoadLook) -> RefCounted:
	var s := new()
	s.k = look
	s.p = look.plan
	s.t = look.t
	s.c = look.c
	s.e = look.edges
	s.line = {"lat": look.lat, "brake": look.brake, "power": look.power}
	s.lap = s.c.segs * s.t.seg_len
	s.chunk = 160
	s.tuck = false
	s.rng.seed = s.c.seed + 8
	var w := Color.html(look.place.paint).srgb_to_linear()
	s.white = Color(w.r * 0.86, w.g * 0.86, w.b * 0.86, 0.5)
	s.old.resize(s.t.count)
	for r: Array in look.place.get("public", []):
		for i in range(roundi(float(r[0]) * s.t.count), roundi(float(r[1]) * s.t.count)):
			s.old[s.t.wrap(i)] = 1
	s._materials()
	if look.place.has("fresh"):
		var was: Dictionary = look.place
		s.second = s.mats
		s.mats = {}
		look.place = was.merged(was.fresh, true)
		s._materials()
		look.place = was
	s._surface(root)
	s._paint(root)
	s._kerbs(root)
	s._ground(root)
	s._sink(root)
	return s


## The chunk's own asphalt: on a public road the old one.
func _add(root: Node3D, m: RoadMesh, mat: String, name: String, shadow := false) -> void:
	var from := mats
	if not second.is_empty() and mat != "kerb" and old[t.wrap(int(name.get_slice("-", 2)) * chunk + chunk / 2)] != 0:
		mats = second
	super(root, m, mat, name, shadow)
	mats = from


# ---- lines ------------------------------------------------------------------------------------------------

## White lines at the very edge, the kerbs outside them; the middle line of the public road, white, yellow where one may not pass.
func _lines() -> void:
	var half := float(k.place.edge[1])
	for side: float in [1.0, -1.0]:
		band(0.0, lap, func(q: float) -> float: return side * (hw(q) - half - LINE_OUT) + half, func(q: float) -> float: return side * (hw(q) - half - LINE_OUT) - half, white, 0.16)
	var i := 0
	while i < t.count:
		if old[i] == 0:
			i += 1
			continue
		var s := i * t.seg_len
		var solid := absf(c.kappa[i]) > 0.003 or absf(c.kappa[t.wrap(i + 20)]) > 0.004 or absf(c.kappa[t.wrap(i - 14)]) > 0.004
		if solid:
			at(s).strip(s, minf(s + t.seg_len * 3.0, lap), 0.075, -0.075, YELLOW, Vector4(0.30, 0, 0, 0))
			i += 3
		else:
			at(s).strip(s, minf(s + 3.0, lap), 0.07, -0.07, white, Vector4(0.28 + 0.16 * rng.randf(), 0, 0, 0))
			i += maxi(1, roundi(10.0 / t.seg_len))
	# loops in the road where the time is taken: fine sealed cuts right across, at the line and the thirds of the lap
	for f: float in [0.0, 0.333, 0.667]:
		for q in 3:
			var s := fposmod(f * lap + 1.7 + q * 0.62, lap)
			at(s).strip(s, s + 0.045, func(u: float) -> float: return hw(u), func(u: float) -> float: return -hw(u), BLACK, Vector4(0.10, 0, 0, 0))
	_pit_lines()


## Where a pit lane or a yard meets the road: a solid line half a metre out of the way of the cars, blue at its ends.
func _pit_lines() -> void:
	for o in 2:
		var side := 1.0 if o == 0 else -1.0
		var f := PackedByteArray()
		f.resize(t.count)
		for i in t.count:
			f[i] = 1 if e.yard[i * 2 + o] > 0.5 and e.hard1[i * 2 + o] > 0.5 else 0
		for r: Array in p._runs(f, 16.0, 8.0):
			band(float(r[0]), minf(float(r[1]), lap), func(q: float) -> float: return side * (hw(q) - 0.55) + 0.06, func(q: float) -> float: return side * (hw(q) - 0.55) - 0.06, Color(0.05, 0.16, 0.50, 0.5), 0.16)


# ---- kerbs --------------------------------------------------------------------------------------------------------

## Kerbs outside the white line, as wide as edges.kerb says, low: the cars drive over them.
func _kerbs(root: Node3D) -> void:
	var sets: Array = k.place.get("kerb_sets", [k.place.get("kerbs", ["#b02020", "#e6e5df"])])
	var by: Array[ShaderMaterial] = []
	for q: Array in sets:
		var m: ShaderMaterial = mats.kerb.duplicate()
		m.set_shader_parameter("red", Color.html(q[0]))
		m.set_shader_parameter("white", Color.html(q[1]))
		m.set_shader_parameter("stripe", float(k.place.get("stripe", 1.6)))
		m.set_shader_parameter("beyond", 1.0)
		by.append(m)
	var shape := [Vector2(0.0, 0.0), Vector2(0.10, 0.016), Vector2(0.35, 0.024), Vector2(0.75, 0.034), Vector2(0.94, 0.030), Vector2(1.0, -0.02)]
	var per := shape.size()
	var n := 0
	var pieces := {}
	for o in 2:
		var side := 1.0 if o == 0 else -1.0
		var f := PackedByteArray()
		f.resize(t.count)
		for i in t.count:
			f[i] = 1 if e.kerb[i * 2 + o] > 0.25 else 0
		for r: Array in p._runs(f, 4.0, 4.0):
			var s0 := float(r[0]) - 1.0
			var s1 := float(r[1]) + 1.0
			var which := n % by.size() if not k.place.get("kerb_by_corner", false) else 0
			n += 1
			var key := Vector2i(which, int(s0 / 400.0))
			if not pieces.has(key):
				pieces[key] = RoadMesh.new(c, line)
			var m: RoadMesh = pieces[key]
			var rows := maxi(2, ceili((s1 - s0) / 1.0))
			var first := m.pos.size()
			for row in rows + 1:
				var s := s0 + (s1 - s0) * row / rows
				var end := smoothstep(0.0, 3.5, minf(s - s0, s1 - s))
				var h := m.hw(s)
				var w := maxf(e.mix_at(e.kerb, s, side), 0.3) * (0.55 + 0.45 * end)
				for v: Vector2 in shape:
					var x := w * v.x
					m.vert(s, side * (h + x), 0.0, Color(end, 1.0, 1.0), Vector2(x, s - s0))
					var g := e.ground_s(s, side, x)
					g.y += v.y * (end if v.y > 0.0 else 1.0) + 0.012
					m.pos[m.pos.size() - 1] = g
			for row in rows:
				for q in per - 1:
					var a := first + row * per + q
					if side > 0.0:
						m.face(a + 1, a + per + 1, a, a + per)
					else:
						m.face(a, a + per, a + 1, a + per + 1)
	for key: Vector2i in pieces:
		var m: RoadMesh = pieces[key]
		m.smooth_normals()
		var mi := m.instance(by[key.x], "kerb-%d-%d" % [key.x, key.y])
		if mi != null:
			mi.layers = LAYER
			root.add_child(mi)


# ---- the run-off -----------------------------------------------------------------------------------------------------

func _ground_material() -> ShaderMaterial:
	var place := k.place
	var m := ShaderMaterial.new()
	m.shader = load("res://world/wild/shaders/race_ground.gdshader")
	m.set_shader_parameter("grain_tex", Real._tex("asphalt_pit_lane", "albedo.jpg"))
	m.set_shader_parameter("grain_nrm", Real._tex("asphalt_pit_lane", "normal.jpg"))
	m.set_shader_parameter("macro_tex", Real._tex("tr_road_macro", "map.png"))
	m.set_shader_parameter("cracks_tex", Real._tex("wr_cracks", "map.webp"))
	m.set_shader_parameter("stones_tex", Real._tex("wr_gravel", "albedo.jpg"))
	m.set_shader_parameter("stones_map", Real._tex("wr_gravel", "map.webp"))
	m.set_shader_parameter("tone", Color.html(place.tone))
	var d := Color.html(place.dust[0]).srgb_to_linear()
	m.set_shader_parameter("dust", Vector4(d.r, d.g, d.b, float(place.dust[1])))
	for q: Array in [["paved", "paved"], ["pebble", "gravel"], ["earth", "dirt"], ["band_a", "band_a"], ["band_b", "band_b"], ["back", "kerb_back"]]:
		if place.has(q[1]):
			m.set_shader_parameter(q[0], Color.html(place[q[1]]))
	m.set_shader_parameter("back_wide", float(place.get("back_wide", 1.6)))
	if place.has("bands"):
		m.set_shader_parameter("bands", Vector4(place.bands[0], place.bands[1], 0.0, 0.0))
	var turf := RoadLook.Biomes.colour(String(k.site.info.get("biome", t.theme)), "verge", 0.4)
	m.set_shader_parameter("turf", turf.linear_to_srgb())
	return m


## The land lies on the same heights as what is drawn here: where that covers it for sure, it sinks out of the way (land.gdshader run_off).
func _sink(root: Node3D) -> void:
	var near := root.get_parent().get_node_or_null(^"land/near")
	if near == null:
		return
	var g := k.site
	var mark := PackedByteArray()
	mark.resize(g.nx * g.nz)
	for i in t.count:
		for o in 2:
			var j := i * 2 + o
			var side := 1.0 if o == 0 else -1.0
			var full1 := e.hard1[j] + e.stone1[j] > 0.99
			var full2 := e.hard2[j] + e.stone2[j] > 0.99
			var d := -t.hw[i]
			while d < e.reach[j] - 0.8:
				if d < 0.0 or (full1 if d < e.to[j] - 1.0 else (full2 and (d > e.to[j] + 1.0 or full1))):
					var lat := side * (t.hw[i] + d)
					var ix := roundi((t.px[i] + t.nx[i] * lat - g.x0) / g.step)
					var iz := roundi((t.pz[i] + t.nz[i] * lat - g.z0) / g.step)
					if ix > 0 and iz > 0 and ix < g.nx - 1 and iz < g.nz - 1:
						mark[iz * g.nx + ix] = 1
				d += 3.0
	# (only where all round it is covered too)
	var out := PackedByteArray()
	out.resize(mark.size())
	var at := mark.find(1)
	while at >= 0:
		var all := true
		for b: int in [-g.nx - 1, -g.nx, -g.nx + 1, -1, 1, g.nx - 1, g.nx, g.nx + 1]:
			if mark[at + b] == 0:
				all = false
				break
		if all:
			out[at] = 255
		at = mark.find(1, at + 1)
	near.mat.set_shader_parameter("run_off", ImageTexture.create_from_image(Image.create_from_data(g.nx, g.nz, false, Image.FORMAT_L8, out)))


func _ground(root: Node3D) -> void:
	var mat := _ground_material()
	var q := 0
	var i0 := 0
	while i0 < c.segs:
		var i1 := mini(i0 + chunk, c.segs)
		var mi := _sheet(i0, i1, mat, "run-off-%d" % q)
		if mi != null:
			root.add_child(mi)
		q += 1
		i0 = i1


const FLAGS := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)


func _sheet(i0: int, i1: int, mat: Material, name: String) -> MeshInstance3D:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var tan := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var idx := PackedInt32Array()
	for o in 2:
		var side := 1.0 if o == 0 else -1.0
		var before := -1
		var many := 0
		var r := i0
		while r <= i1:
			var i := c.wrap(r)
			var j := i * 2 + o
			var far := e.reach[j]
			var first := pos.size()
			var row := 0
			var here := Vector4(e.hot[j], e.cut[j], e.kerb[j], e.painted[j])
			var k0 := Vector4(e.hard1[j], e.stone1[j], e.hard2[j], e.stone2[j])
			var wall := e.wall[j] if e.wall[j] >= 0.0 else 99.0
			for u in OUT.size():
				var out := minf(OUT[u], far)
				var v := e.ground(i, side, out)
				v.y += 0.010 + minf(out, 1.0) * 0.016
				pos.append(v)
				uv.append(Vector2(out, r * t.seg_len))
				uv2.append(Vector2(e.to[j], wall))
				col.append(Color(e.yard[j], far / 80.0, 0.0, 1.0 if o == 0 else 0.0))
				c0.append_array(PackedFloat32Array([k0.x, k0.y, k0.z, k0.w]))
				c1.append_array(PackedFloat32Array([here.x, here.y, here.z, here.w]))
				tan.append_array(PackedFloat32Array([t.tx[i], 0.0, t.tz[i], 1.0]))
				row += 1
				if OUT[u] >= far:
					break
			for u in row:
				var a := pos[first + maxi(u - 1, 0)]
				var b := pos[first + mini(u + 1, row - 1)]
				var along := Vector3(t.tx[i], t.py[c.wrap(i + 1)] - t.py[c.wrap(i - 1)], t.tz[i])
				along.y /= 2.0 * t.seg_len
				var w := along.cross(b - a) * side
				nor.append(w.normalized() if w.y > 0.0 else (-w).normalized() if w.length_squared() > 1e-9 else Vector3.UP)
			if before >= 0:
				# (rows of different length: the shorter one's last corner is shared by what is left of the longer)
				for u in maxi(row, many) - 1:
					var a := before + mini(u, many - 1)
					var a1 := before + mini(u + 1, many - 1)
					var b := first + mini(u, row - 1)
					var b1 := first + mini(u + 1, row - 1)
					if side > 0.0:
						if a != a1:
							idx.append_array([a, a1, b1])
						if b != b1:
							idx.append_array([a, b1, b])
					else:
						if a != a1:
							idx.append_array([a, b1, a1])
						if b != b1:
							idx.append_array([a, b, b1])
			before = first
			many = row
			if r == i1:
				break
			r = mini(r + (1 if absf(c.kappa[i]) > 0.004 else 2), i1)
	if idx.is_empty():
		return null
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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
