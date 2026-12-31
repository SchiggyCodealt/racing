## road_works.gd (v8.3): what is built under, round and over the road of a walled track: bridges and viaducts, the city's tunnel, the
## open gallery by the sea, flyovers and footbridges across it, what holds the stunt ramps up.
## ------------------------------------------------------------------
## Where they are says road_plan.gd (site.json's "bridges", "tunnel", "gallery", else rules). Swept along the road (sweep()) or built
## of boxes in one mesh a structure (class Works), drawn by shaders/race_works.gdshader. At least 7 m stay free above the road.
## Nothing here is solid but the barriers; the land under a bridge is the land's own.
extends RefCounted

const RoadLook = preload("res://world/wild/road_look.gd")
const Plan = preload("res://world/wild/road_plan.gd")
const RoadKit = preload("res://world/wild/road_kit.gd")
const Real = preload("res://world/real/road.gd")
const RealGates = preload("res://world/real/gates.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const CONCRETE := 0
const STONE := 1
const PANEL := 2
const STEEL := 3
const PLANK := 4
const LIGHT := 5
const TURF := 6
const GREY := Color(0.36, 0.355, 0.34)
const PALE := Color(0.46, 0.45, 0.43)
const CLEAR := 7.3     # m free above the road


## One structure's mesh: quads with flat faces, seen from both sides.
class Works:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()

	## a b along, d c the other edge; u0..u1 metres along it, v0..v1 across
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: float, u1: float, v0: float, v1: float, what: int, color := GREY, lit := 0.0) -> void:
		var n := (c - a).cross(b - a)
		if n.length_squared() < 1e-10:
			n = (d - a).cross(c - a)
		n = n.normalized()
		var o := pos.size()
		for e in 4:
			pos.append([a, b, c, d][e])
			nor.append(n)
			uv.append(Vector2(u0 if e == 0 or e == 3 else u1, v0 if e < 2 else v1))
			uv2.append(Vector2(what, lit))
			col.append(color)
		idx.append_array(PackedInt32Array([o, o + 1, o + 2, o, o + 2, o + 3]))

	## a box: x its frame (scaled), size in metres, the middle of its foot at the origin
	func box(x: Transform3D, size: Vector3, what: int, color := GREY, lit := 0.0, faces := "xXyYzZ") -> void:
		var h := size * 0.5
		var p := func(a: float, b: float, c: float) -> Vector3: return x * Vector3(a * h.x, (b + 1.0) * h.y, c * h.z)
		var f := {"X": [[1, -1, -1], [1, -1, 1], [1, 1, 1], [1, 1, -1], size.z, size.y], "x": [[-1, -1, 1], [-1, -1, -1], [-1, 1, -1], [-1, 1, 1], size.z, size.y],
			"Z": [[1, -1, 1], [-1, -1, 1], [-1, 1, 1], [1, 1, 1], size.x, size.y], "z": [[-1, -1, -1], [1, -1, -1], [1, 1, -1], [-1, 1, -1], size.x, size.y],
			"Y": [[-1, 1, -1], [1, 1, -1], [1, 1, 1], [-1, 1, 1], size.x, size.z], "y": [[-1, -1, 1], [1, -1, 1], [1, -1, -1], [-1, -1, -1], size.x, size.z]}
		var off := x.origin.x * 0.31 + x.origin.z * 0.17
		for k in faces:
			var q: Array = f[k]
			quad(p.callv(q[0]), p.callv(q[1]), p.callv(q[2]), p.callv(q[3]), off, off + q[4], size.y - q[5] if "yY".contains(k) else size.y, 0.0 if not "yY".contains(k) else size.y, what, color, lit)

	func instance(mat: Material, name: String) -> MeshInstance3D:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_NORMAL] = nor
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = m
		return mi


var k: RoadLook
var p: Plan
var t: BuiltTrack
var c: TrackCtx
var root: Node3D
var b: RoadKit.Batch
var mat: ShaderMaterial
var site: Site


static func build(p_root: Node3D, look: RoadLook, batch: RoadKit.Batch) -> void:
	var s := new()
	s.k = look
	s.p = look.plan
	s.t = look.t
	s.c = look.c
	s.site = look.site
	s.root = p_root
	s.b = batch
	s.mat = ShaderMaterial.new()
	s.mat.shader = load("res://world/wild/shaders/race_works.gdshader")
	s.mat.set_shader_parameter("grain_tex", Real._tex("asphalt_pit_lane", "albedo.jpg"))
	s.mat.set_shader_parameter("macro_tex", Real._tex("tr_road_macro", "map.png"))
	s.mat.set_shader_parameter("masonry_tex", Real._tex("wr_masonry", "map.webp"))
	s.mat.set_shader_parameter("stone", Color.html(look.place.get("stone", "#9a8f7c")).lightened(0.12))
	for q in s.p.bridges.size():
		s._bridge(s.p.bridges[q], q)
	if not s.p.tunnel.is_empty():
		s._tunnel()
		s._cutting()
	if not s.p.gallery.is_empty():
		s._gallery()
	for q in s.p.flyovers.size():
		s._flyover(s.p.flyovers[q], q)
	for q in s.p.footbridges.size():
		s._footbridge(s.p.footbridges[q], q)
	for q in t_kickers(look).size():
		s._ramp(t_kickers(look)[q], q)


static func t_kickers(look: RoadLook) -> Array:
	return look.t.kickers if look.place.get("show", false) else []


func _done(w: Works, name: String, shadow := true) -> void:
	if w.idx.is_empty():
		return
	var mi := w.instance(mat, name)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## The point lat m left of the middle and dy above the road at s metres; level: dy counts from the middle's height, whatever the bank.
func at(s: float, lat: float, dy: float, level := false) -> Vector3:
	var f := s / t.seg_len
	var i := floori(f)
	f -= i
	var q := c.wrap(i)
	var r := c.wrap(i + 1)
	return Vector3(lerpf(t.px[q] + t.nx[q] * lat, t.px[r] + t.nx[r] * lat, f),
		lerpf(t.py[q] - (0.0 if level else lat * c.tan_b[q]), t.py[r] - (0.0 if level else lat * c.tan_b[r]), f) + dy,
		lerpf(t.pz[q] + t.nz[q] * lat, t.pz[r] + t.nz[r] * lat, f))


func hw(s: float) -> float:
	return t.hw[p.at(s)]


func ground(v: Vector3) -> float:
	return site.height(v.x, v.z)


## Metres from s0 to s1, cut every `step` m.
static func cuts(s0: float, s1: float, step: float) -> PackedFloat32Array:
	var n := maxi(1, roundi((s1 - s0) / step))
	var out := PackedFloat32Array()
	for q in n + 1:
		out.append(lerpf(s0, s1, float(q) / n))
	return out


## Sweeps a line across the road along it: prof(s) -> points (m left of the middle, m above the road); bits: [what, colour, lit] a segment.
func sweep(w: Works, list: PackedFloat32Array, prof: Callable, bits: Array, level := false) -> void:
	var old := PackedVector3Array()
	for q in list.size():
		var s := list[q]
		var now := PackedVector3Array()
		for v: Vector2 in prof.call(s):
			now.append(at(s, v.x, v.y, level))
		if q > 0:
			var v0 := 0.0
			for e in now.size() - 1:
				var v1 := v0 + now[e].distance_to(now[e + 1])
				if bits[e] != null:
					w.quad(old[e], now[e], now[e + 1], old[e + 1], list[q - 1], s, v0, v1, bits[e][0], bits[e][1], bits[e][2] if bits[e].size() > 2 else 0.0)
				v0 = v1
		old = now


func _frame(s: float) -> Transform3D:
	var z := -Vector3(t.tx[p.at(s)], 0.0, t.tz[p.at(s)]).normalized()
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), at(s, 0.0, 0.0))


# ---- bridges --------------------------------------------------------------------------------------------

func _bridge(r: Array, q: int) -> void:
	var s0 := float(r[0]) - 3.0
	var s1 := float(r[1]) + 3.0
	if not t.closed:
		s0 = maxf(s0, 0.0)
		s1 = minf(s1, p.lap)
	var w := Works.new()
	if k.place.get("bridge", "steel") == "stone":
		_viaduct(w, s0, s1)
	else:
		_girders(w, s0, s1)
	_done(w, "bridge-%d" % q)


## Stone arches on piers, as high as the land lies below.
func _viaduct(w: Works, s0: float, s1: float) -> void:
	var deep := 0.0
	for s in cuts(s0, s1, 4.0):
		deep = maxf(deep, at(s, 0.0, 0.0).y - ground(at(s, 0.0, 0.0)))
	var span := clampf(deep * 1.25, 7.0, 17.0)
	var pier := clampf(span * 0.17, 1.2, 2.6)
	var n := maxi(1, roundi((s1 - s0) / (span + pier)))
	span = (s1 - s0 - pier * (n + 1)) / n
	var out := 0.98
	# the cornice under the road's edge
	var list := cuts(s0, s1, 2.0)
	for side: float in [1.0, -1.0]:
		sweep(w, list, func(s: float) -> Array:
			var h := hw(s) + out
			return [Vector2(side * (h - 0.1), -0.02), Vector2(side * (h + 0.16), -0.02), Vector2(side * (h + 0.16), -0.42), Vector2(side * h, -0.52)], [[STONE, Color(1.15, 1.13, 1.08)], [STONE, Color(1.15, 1.13, 1.08)], [STONE, Color(0.8, 0.8, 0.8)]])
	for q in n + 1:
		# a pier, a little wider at its foot
		var a := s0 + q * (span + pier)
		_block(w, a, a + pier, 0.0, 0.0, -0.5)
	for q in n:
		var a := s0 + pier + q * (span + pier)
		var rise := span * 0.5
		var m := 12
		var before: Array = []
		for e in m + 1:
			var u := float(e) / m
			var s := a + span * (0.5 - 0.5 * cos(u * PI))
			var y := -1.15 - rise + sqrt(maxf(rise * rise - pow(s - a - rise, 2.0), 0.0))
			var h := hw(s) + out
			var now := [at(s, h, y), at(s, -h, y), at(s, h, -0.5), at(s, -h, -0.5), s, y]
			if e > 0:
				var u0 := float(before[4])
				# (a ring of longer stones round the arch: only its shade)
				w.quad(before[0], now[0], now[2], before[2], u0, s, -float(before[5]), 0.5, STONE, Color.WHITE)
				w.quad(before[1], now[1], now[3], before[3], u0, s, -float(before[5]), 0.5, STONE, Color.WHITE)
				w.quad(before[0], now[0], now[1], before[1], u0, s, 0.0, h * 2.0, STONE, Color(0.72, 0.72, 0.72))
				for side in 2:
					# the ring stands a hand's breadth out
					var d: Vector3 = (now[side] - now[1 - side]).normalized() * 0.10
					var up := Vector3.UP * 0.55
					w.quad(before[side] + d, now[side] + d, now[side] + d + up, before[side] + d + up, u0 * 0.7, s * 0.7, 0.0, 0.5, STONE, Color(1.18, 1.16, 1.10))
			before = now


## A pier of a stone bridge from s = a to e, across the whole road, down into the land.
func _block(w: Works, a: float, e: float, _o: float, _i: float, top: float) -> void:
	var m := (a + e) * 0.5
	var h := hw(m) + 0.98
	var low := INF
	for lat: float in [-h, 0.0, h]:
		low = minf(low, ground(at(m, lat, 0.0)))
	low = minf(low - 1.5 - at(m, 0.0, 0.0).y, top - 1.0)
	var deep := -low
	var q := func(s: float, lat: float, y: float) -> Vector3: return at(s, lat, y, y < -2.0)
	var foot := clampf(deep * 0.03, 0.05, 0.7)
	for side: float in [1.0, -1.0]:
		w.quad(q.call(a - foot, side * (h + foot + 0.12), low), q.call(e + foot, side * (h + foot + 0.12), low), q.call(e, side * (h + 0.12), top), q.call(a, side * (h + 0.12), top), a, e, deep, 0.5, STONE, Color(0.95, 0.95, 0.95))
	for s: float in [a, e]:
		var f := foot * (-1.0 if s == a else 1.0)
		w.quad(q.call(s + f, h + foot + 0.12, low), q.call(s + f, -h - foot - 0.12, low), q.call(s, -h - 0.12, top), q.call(s, h + 0.12, top), 0.0, h * 2.0, deep, 0.5, STONE, Color(0.85, 0.85, 0.85))


## Concrete on steel girders, round columns under a cross-beam.
func _girders(w: Works, s0: float, s1: float) -> void:
	var list := cuts(s0, s1, 2.0)
	sweep(w, list, func(s: float) -> Array:
		var h := hw(s) + 0.9
		return [Vector2(h, 0.0), Vector2(h + 0.22, 0.0), Vector2(h + 0.22, -0.62), Vector2(h - 1.6, -0.78), Vector2(h - 1.9, -2.1), Vector2(-h + 1.9, -2.1), Vector2(-h + 1.6, -0.78), Vector2(-h - 0.22, -0.62), Vector2(-h - 0.22, 0.0), Vector2(-h, 0.0)],
		[[CONCRETE, PALE], [CONCRETE, PALE], [CONCRETE, GREY], [STEEL, Color(0.16, 0.22, 0.25)], [STEEL, Color(0.10, 0.13, 0.15)], [STEEL, Color(0.16, 0.22, 0.25)], [CONCRETE, GREY], [CONCRETE, PALE], [CONCRETE, PALE]])
	var n := maxi(1, roundi((s1 - s0) / 30.0))
	for q in range(0, n + 1):
		var s := lerpf(s0, s1, float(q) / n)
		var h := hw(s)
		var f := _frame(s)
		var end := q == 0 or q == n
		var low := INF
		for lat: float in [-h, 0.0, h]:
			low = minf(low, ground(at(s, lat, 0.0)))
		var top := at(s, 0.0, 0.0).y - 2.1 - absf(c.tan_b[p.at(s)]) * h
		if end:
			# abutments
			w.box(Transform3D(f.basis, Vector3(f.origin.x, low - 1.5, f.origin.z)), Vector3(h * 2.0 + 2.6, maxf(at(s, 0.0, 0.0).y - 0.4 - low + 1.5, 0.5), 2.4), CONCRETE, GREY)
			continue
		w.box(Transform3D(f.basis, Vector3(f.origin.x, top - 1.3, f.origin.z)), Vector3(h * 1.7, 1.35, 1.7), CONCRETE, GREY)
		for lat: float in ([-0.55, 0.55] if h > 6.0 else [0.0]):
			var foot := at(s, lat * h, 0.0)
			column(w, Vector3(foot.x, ground(foot) - 1.5, foot.z), top - 1.2, 0.75)


## A round column.
func column(w: Works, foot: Vector3, top: float, r: float) -> void:
	for q in 12:
		var a := q / 12.0 * TAU
		var e := (q + 1) / 12.0 * TAU
		var p0 := foot + Vector3(sin(a), 0.0, cos(a)) * r
		var p1 := foot + Vector3(sin(e), 0.0, cos(e)) * r
		w.quad(p0, p1, Vector3(p1.x, top, p1.z), Vector3(p0.x, top, p0.z), a * r, e * r, top - foot.y, 0.0, CONCRETE, PALE)


# ---- the tunnel ------------------------------------------------------------------------------------------------

func _tunnel() -> void:
	var s0 := float(p.tunnel[0])
	var s1 := float(p.tunnel[1])
	var list := cuts(s0, s1, 4.0)
	const LIT := 0.62
	var q := 0
	var step := 25
	while q < list.size() - 1:
		var part := list.slice(q, mini(q + step, list.size() - 1) + 1)
		var w := Works.new()
		for side: float in [1.0, -1.0]:
			sweep(w, part, func(s: float) -> Array:
				var h := hw(s) + 0.64
				return [Vector2(side * h, -0.1), Vector2(side * h, 3.3), Vector2(side * (h + 0.06), 3.3), Vector2(side * (h + 0.06), CLEAR), Vector2(0.0, CLEAR)],
				[[PANEL, Color(0.66, 0.65, 0.58), LIT], [CONCRETE, Color(0.03, 0.03, 0.03)], [CONCRETE, Color(0.20, 0.20, 0.20), LIT * 0.7], [CONCRETE, Color(0.13, 0.13, 0.135), LIT * 0.45]])
			# the two rows of lamps, a cable tray beside each
			sweep(w, part, func(s: float) -> Array:
				var x := side * hw(s) * 0.44
				return [Vector2(x - 0.24, CLEAR), Vector2(x - 0.24, CLEAR - 0.14), Vector2(x + 0.24, CLEAR - 0.14), Vector2(x + 0.24, CLEAR)],
				[[STEEL, Color(0.2, 0.2, 0.2), LIT * 0.5], [LIGHT, Color.WHITE], [STEEL, Color(0.2, 0.2, 0.2), LIT * 0.5]])
			# outside: walls down into the ground, a planted slab on top
			sweep(w, part, func(s: float) -> Array:
				var h := hw(s) + 1.5
				var v := at(s, side * h, 0.0)
				# (the town's ground beside it lies a little lower than the slab: a grass bank between them)
				var o := at(s, side * (h + 15.0), 0.0)
				return [Vector2(side * (h + 15.0), ground(o) - v.y - 0.25), Vector2(side * (h + 1.0), CLEAR + 1.15), Vector2(0.0, CLEAR + 1.4)],
				[[TURF, Color(0.075, 0.105, 0.045)], [TURF, Color(0.075, 0.105, 0.045)]])
		_done(w, "tunnel-%d" % (q / step))
		q += step
	for e in 2:
		_portal(s0 if e == 0 else s1, 1.0 if e == 0 else -1.0)
	# fans, ways out
	var s := s0 + 30.0
	var n := 0
	while s < s1 - 20.0:
		var f := _frame(s)
		for x: float in [-0.12, 0.12]:
			b.add("fan", f * Transform3D(Basis.IDENTITY, Vector3(x * hw(s), CLEAR - 0.85, 0.0)), Color.WHITE, 0.0, 0.2)
		var side := 1.0 if n % 2 == 0 else -1.0
		var g := _frame(s + 14.0)
		b.sign("small_sign", g * Transform3D(Basis(Vector3.UP, -side * 0.5).scaled(Vector3.ONE * 0.8), Vector3(side * (hw(s) + 0.38), 2.7, 0.0)), RoadKit.BOARDS.way_out)
		s += 46.0
		n += 1
	# what lights the cars in it
	s = s0 + 6.0
	while s < s1:
		var l := OmniLight3D.new()
		l.name = "tunnel-lamp"
		l.position = at(s, 0.0, CLEAR - 0.9)
		l.omni_range = 17.0
		l.light_color = Color(1.0, 0.93, 0.80)
		l.light_energy = 6.5
		l.light_specular = 0.6
		l.light_cull_mask = 0xFFFFF ^ 2
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 40.0
		root.add_child(l)
		s += 20.0


## Upright walls along the ramps down to the tunnel, a rail on them, and what bridges the gap to the town's ground behind.
func _cutting() -> void:
	for side: float in [1.0, -1.0]:
		var f := PackedByteArray()
		f.resize(t.count)
		for i in t.count:
			var v := at(i * t.seg_len, side * (t.hw[i] + 14.0), 0.0)
			f[i] = 1 if ground(v) - t.py[i] > 0.9 and p.in_tunnel[i] == 0 and p.on_bridge[i] == 0 else 0
		var n := 0
		for r: Array in p._runs(f, 12.0, 6.0):
			var w := Works.new()
			sweep(w, cuts(r[0], r[1], 4.0), func(s: float) -> Array:
				var h := hw(s) + 1.35
				var v := at(s, side * h, 0.0)
				var g := maxf(ground(at(s, side * (h + 15.0), 0.0)) - v.y, 0.5)
				return [Vector2(side * h, -0.4), Vector2(side * h, g + 0.95), Vector2(side * (h + 0.35), g + 0.95), Vector2(side * (h + 0.35), g), Vector2(side * (h + 15.0), g - 0.2)],
				[[CONCRETE, PALE], [CONCRETE, PALE], [CONCRETE, GREY], [CONCRETE, Color(0.25, 0.25, 0.25)]])
			_done(w, "cutting-%s-%d" % ["l" if side > 0.0 else "r", n])
			n += 1


## A tunnel's mouth, facing the cars (way +1: where they drive in).
func _portal(s: float, way: float) -> void:
	var w := Works.new()
	var f := _frame(s)
	if way < 0.0:
		f.basis = f.basis.rotated(Vector3.UP, PI)
	var h := hw(s) + 0.64
	var wide := h + 4.2
	var top := CLEAR + 2.9
	var col := Color(0.40, 0.40, 0.39)
	var y0 := minf(ground(f * Vector3(-wide, 0, 0)), ground(f * Vector3(wide, 0, 0))) - f.origin.y - 1.5
	y0 = minf(y0, -1.0)
	for x: float in [-1.0, 1.0]:
		w.box(f * Transform3D(Basis.IDENTITY, Vector3(x * (h + wide) * 0.5, y0, -0.1)), Vector3(wide - h, top - y0, 1.0), CONCRETE, col)
	w.box(f * Transform3D(Basis.IDENTITY, Vector3(0.0, CLEAR, -0.1)), Vector3(h * 2.0, top - CLEAR, 1.0), CONCRETE, col)
	# a dark band round the mouth, a coping
	w.box(f * Transform3D(Basis.IDENTITY, Vector3(0.0, CLEAR, 0.42)), Vector3(h * 2.0 + 1.2, 0.6, 0.10), STEEL, Color(0.75, 0.50, 0.04))
	w.box(f * Transform3D(Basis.IDENTITY, Vector3(0.0, top, -0.1)), Vector3(wide * 2.0 + 0.4, 0.28, 1.4), CONCRETE, PALE)
	_done(w, "tunnel-mouth-%s" % ("in" if way > 0.0 else "out"))
	if way > 0.0:
		for q in 4:
			b.sign("small_sign", f * Transform3D(Basis.from_scale(Vector3.ONE * 1.05), Vector3((q - 1.5) * h * 0.46, CLEAR + 1.62, 0.50)), [RoadKit.BOARDS.go, RoadKit.BOARDS["80"], RoadKit.BOARDS["80"], RoadKit.BOARDS.closed][q])
		b.sign("small_sign", f * Transform3D(Basis.from_scale(Vector3.ONE * 1.3), Vector3(h + 2.2, 3.4, 0.50)), RoadKit.BOARDS.tunnel)


# ---- the gallery ---------------------------------------------------------------------------------------------------

## Open towards the water: a wall on the land's side, pillars on the other, a slab with beams under it.
func _gallery() -> void:
	var s0 := float(p.gallery[0])
	var s1 := float(p.gallery[1])
	var sea := p.gallery_side
	var list := cuts(s0, s1, 4.0)
	var w := Works.new()
	sweep(w, list, func(s: float) -> Array:
		var h := hw(s) + 1.25
		var o := at(s, -sea * (h + 13.0), 0.0, true)
		return [Vector2(-sea * (h - 0.1), -0.1), Vector2(-sea * (h - 0.1), CLEAR + 0.6), Vector2(sea * (h + 0.7), CLEAR + 0.6), Vector2(sea * (h + 0.7), CLEAR + 1.5), Vector2(-sea * (h + 1.5), CLEAR + 1.7), Vector2(-sea * (h + 13.0), ground(o) - o.y - 0.3)],
		[[STONE, Color.WHITE], [CONCRETE, PALE], [CONCRETE, PALE], [TURF, Color(0.11, 0.13, 0.06)], [TURF, Color(0.12, 0.125, 0.065)]], true)
	var n := roundi((s1 - s0) / 6.0)
	for q in n + 1:
		var s := lerpf(s0 + 0.4, s1 - 0.4, float(q) / n)
		var f := _frame(s)
		f.origin.y = at(s, 0.0, 0.0).y
		var h := hw(s) + 1.25
		# (the frame's x is to the right of the way the cars go)
		var x := -sea * (h + 0.1)
		var g := ground(f * Vector3(x, 0, 0)) - f.origin.y
		w.box(f * Transform3D(Basis.IDENTITY, Vector3(x, minf(g, 0.0) - 1.2, 0.0)), Vector3(0.85, CLEAR + 0.6 - minf(g, 0.0) + 1.2, 0.75), CONCRETE, PALE)
		w.box(f * Transform3D(Basis.IDENTITY, Vector3(0.0, CLEAR, 0.0)), Vector3(h * 2.0 + 0.6, 0.62, 0.55), CONCRETE, PALE)
	_done(w, "gallery")


# ---- across the road ---------------------------------------------------------------------------------------------------

## A road on columns crosses 7.3 m and more above this one, 74 m to each side, where it comes down on an abutment.
func _flyover(q: Dictionary, n: int) -> void:
	var s := float(q.s)
	var f := _frame(s)
	f.basis = f.basis.rotated(Vector3.UP, float(q.turn))
	var h := hw(s)
	var y := CLEAR + 1.75 + absf(c.tan_b[p.at(s)]) * h
	var half := 5.4
	var reach := 74.0
	var w := Works.new()
	var prof := [Vector2(half, y + 0.95), Vector2(half, y - 0.6), Vector2(half - 1.4, y - 0.75), Vector2(half - 1.9, y - 1.75), Vector2(-half + 1.9, y - 1.75), Vector2(-half + 1.4, y - 0.75), Vector2(-half, y - 0.6), Vector2(-half, y + 0.95), Vector2(-half + 0.25, y + 0.95), Vector2(-half + 0.45, y), Vector2(half - 0.45, y), Vector2(half - 0.25, y + 0.95), Vector2(half, y + 0.95)]
	var kinds := [PALE, GREY, GREY, Color(0.30, 0.30, 0.29), GREY, GREY, PALE, PALE, GREY, Color(0.10, 0.10, 0.105), GREY, PALE]
	var xs := cuts(-reach, reach, 12.0)
	for e in xs.size() - 1:
		var v := 0.0
		for o in prof.size() - 1:
			var a: Vector2 = prof[o]
			var d: Vector2 = prof[o + 1]
			var l := a.distance_to(d)
			w.quad(f * Vector3(xs[e], a.y, a.x), f * Vector3(xs[e + 1], a.y, a.x), f * Vector3(xs[e + 1], d.y, d.x), f * Vector3(xs[e], d.y, d.x), xs[e], xs[e + 1], v, v + l, CONCRETE, kinds[o])
			v += l
	# columns: beside the road, then every 24 m; none on another stretch of the road
	var x := h / cos(float(q.turn)) + 4.2
	while x < reach:
		for side: float in [1.0, -1.0]:
			var g := f * Vector3(side * x, 0.0, 0.0)
			if float(site.near(g.x, g.z, 25.0).d) > 2.6:
				column(w, Vector3(g.x, ground(g) - 1.5, g.z), f.origin.y + y - 1.7, 0.85)
				var cap := f * Transform3D(Basis.IDENTITY, Vector3(side * x, y - 2.45, 0.0))
				w.box(cap, Vector3(1.6, 0.75, half * 1.5), CONCRETE, GREY)
		x += 24.0
	for side: float in [1.0, -1.0]:
		var g := f * Vector3(side * reach, 0.0, 0.0)
		var low := ground(g) - f.origin.y - 1.5
		w.box(f * Transform3D(Basis.IDENTITY, Vector3(side * (reach + 1.0), low, 0.0)), Vector3(3.0, maxf(y - 0.05 - low, 1.0), half * 2.0 + 1.4), CONCRETE, GREY)
	_done(w, "flyover-%d" % n)
	# a sign for the drivers below on the side they see
	b.sign("way_sign", f * Transform3D(Basis(Vector3.UP, -float(q.turn)), Vector3(h * 0.35, y + 0.4, half + 0.9)), RoadKit.BOARDS.city if n % 2 == 0 else RoadKit.BOARDS.airport)
	b.add("mast_double", f * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-h - 14.0, y, 0.0)), Color.WHITE, 0.0, 0.2)
	b.add("mast_double", f * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(h + 16.0, y, 0.0)), Color.WHITE, 0.0, 0.2)


## A bridge of trusses for the people, printed boards on both its sides, stairs down at both ends.
func _footbridge(q: Dictionary, n: int) -> void:
	var s := float(q.s)
	var f := _frame(s)
	var h := hw(s) + 2.7
	var y := CLEAR + 0.25 + absf(c.tan_b[p.at(s)]) * h
	var w := Works.new()
	var frame := Color.html(k.place.gantry).srgb_to_linear()
	w.box(f * Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), Vector3(h * 2.0 + 2.4, 0.16, 2.6), PLANK, Color(0.24, 0.20, 0.15))
	var m := ceili(h)
	for side: float in [1.0, -1.0]:
		for e in m:
			b.add("truss", f * Transform3D(Basis.from_scale(Vector3(h / m, 2.0, 0.5)), Vector3(-h + (e + 0.5) * 2.0 * h / m, y + 0.62, side * 1.25)), Color.WHITE, 0.0, 0.1)
		w.box(f * Transform3D(Basis.IDENTITY, Vector3(0.0, y + 2.75, side * 1.25)), Vector3(h * 2.0 + 0.4, 0.10, 0.10), STEEL, frame)
		var show: Vector2 = RoadKit.BOARDS.show if k.place.get("show", false) else RoadKit.BOARDS.track_rush
		var turn := Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
		var wide := minf((h * 2.0 - 5.0) / 8.0, 1.55)
		b.sign("long_board", f * Transform3D(turn * Basis.from_scale(Vector3(wide, 0.95, 1.0)), Vector3(0.0, y + 0.72, side * 1.60)), show)
		# the tower: four legs, the stairs along the road
		for z: float in [1.15, -1.15]:
			for o: float in [0.0, 2.0]:
				var x := side * (h + o - 0.6)
				var g := ground(f * Vector3(x, 0.0, z)) - f.origin.y - 0.4
				b.add("leg", f * Transform3D(Basis.from_scale(Vector3(0.6, y - g, 0.6)), Vector3(x, g, z)), Color.WHITE, 0.0, 0.2)
		var g := ground(f * Vector3(side * (h + 0.4), 0.0, -9.0)) - f.origin.y
		var a := f * Vector3(side * (h - 0.55), y + 0.1, -1.2)
		var d := f * Vector3(side * (h + 1.35), y + 0.1, -1.2)
		var run := (y - g) * 1.35
		var down := f * Vector3(side * (h + 1.35), g, -1.2 - run)
		var over := f * Vector3(side * (h - 0.55), g, -1.2 - run)
		w.quad(a, d, down, over, 0.0, 1.9, 0.0, run * 1.25, PLANK, Color(0.24, 0.20, 0.15))
		for e in 2:
			var u := a if e == 0 else d
			var v := over if e == 0 else down
			w.quad(u + Vector3.UP * 1.0, v + Vector3.UP * 1.0, v + Vector3.UP * 0.9, u + Vector3.UP * 0.9, 0.0, 1.0, 0.0, 0.1, STEEL, frame)
			w.quad(u, v, v - Vector3.UP * 0.25, u - Vector3.UP * 0.25, 0.0, 1.0, 0.0, 0.2, STEEL, frame)
	_done(w, "footbridge-%d" % n)


# ---- stunt ramps ------------------------------------------------------------------------------------------------------------

## What holds a stunt ramp up: posts and braces beside it, planks over them at the front, tubes of light along its edges, an arch of
## lamps high over its foot.
func _ramp(j: Dictionary, n: int) -> void:
	var s0 := int(j.foot) * t.seg_len
	var s1 := int(j.lip) * t.seg_len
	var w := Works.new()
	var red := Color(0.50, 0.03, 0.03)
	var wood := Color(0.36, 0.27, 0.17)
	for side: float in [1.0, -1.0]:
		var out := 0.55
		# its side: planks from the road's edge down to the ground, a painted beam along the top
		sweep(w, cuts(s0, s1 + 0.4, t.seg_len), func(s: float) -> Array:
			var h := hw(s) + out
			var v := at(s, side * h, 0.0)
			var g := minf(ground(v) - v.y, 0.0) - 0.3
			return [Vector2(side * (h - out), 0.0), Vector2(side * h, 0.0), Vector2(side * h, -0.28), Vector2(side * (h - 0.06), -0.28), Vector2(side * (h - 0.06), maxf(-0.95, g)), Vector2(side * (h - 0.35), maxf(-0.95, g)), Vector2(side * (h - 0.35), g)],
			[[PLANK, wood], [STEEL, red], null, [PLANK, wood], null, [PLANK, Color(0.05, 0.04, 0.03)]])
		var s := s0 + 2.0
		while s < s1 + 0.1:
			var h := hw(s) + out + 0.12
			var v := at(s, side * h, 0.0)
			var g := ground(v)
			var high := v.y - g
			if high > 0.7:
				b.add("timber", Transform3D(Basis.from_scale(Vector3(1.0, high + 0.3, 1.0)), Vector3(v.x, g - 0.4, v.z)), Color.WHITE, 0.0, 0.4)
				var e := at(s - 2.0, side * h, 0.0)
				if high > 1.3:
					_beam("timber", Vector3(v.x, v.y - 0.3, v.z), Vector3(e.x, ground(e) - 0.1, e.z), 0.55)
				# a raking strut out to the side
				var o := at(s, side * (h + high * 0.45), 0.0)
				_beam("timber", Vector3(v.x, v.y - 0.4, v.z), Vector3(o.x, ground(o) - 0.2, o.z), 0.6)
			s += 2.0
		s = s0
		while s < s1 - 0.4:
			var a := at(s, side * (hw(s) + 0.42), 0.36)
			var e := at(minf(s + 1.9, s1), side * (hw(s) + 0.42), 0.36)
			var x := (e - a).normalized()
			var z := -Vector3(t.nx[p.at(s)], 0.0, t.nz[p.at(s)]) * side
			b.add("led_tube", Transform3D(Basis(x * (e - a).length(), z.cross(x).normalized(), z), (a + e) * 0.5), Color.WHITE, 0.0, 0.1)
			s += 1.9
	# the lip's back, seen from the landing
	var lip := s1 + 0.4
	var h := hw(s1) + 0.55
	var a := at(s1, h, -0.02)
	var d := at(s1, -h, -0.02)
	w.quad(a, d, Vector3(d.x, d.y - 0.35, d.z), Vector3(a.x, a.y - 0.35, a.z), 0.0, h * 2.0, 0.0, 0.35, STEEL, red)
	_done(w, "ramp-%d" % n)
	lip += 0.0


func _beam(piece: String, from: Vector3, to: Vector3, thick: float) -> void:
	var d := to - from
	var x := d.cross(Vector3.UP)
	x = (x if x.length() > 0.01 else Vector3.RIGHT).normalized()
	b.add(piece, Transform3D(Basis(x * thick, d, x.cross(d.normalized()) * thick), from), Color.WHITE, 0.0, 0.4)
