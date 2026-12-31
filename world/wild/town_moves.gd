## town_moves.gd (v8.3): what moves in the towns: the rides of the funfair (turned here, a few nodes) and everything on the town's ways: cars,
## lorries, buses and trains, moved on the graphics card (town_path.gdshaderinc). Goes on in the pause; knows nothing of the simulation.
extends Node3D

const Kit = preload("res://world/wild/town_kit.gd")
const WildKit = preload("res://world/wild/village_kit.gd")
const Shade = preload("res://world/wild/shade.gd")
const STEP := 4.0
const UP := Vector3.UP
const PAINTS := [0x15171a, 0xd8d8d4, 0x8f9498, 0x2a3140, 0x6e1218, 0xc4c8cc, 0x1c3a5c, 0x3a3c3e, 0xe8e6e0, 0x5a4a3a]

var _turns := []        # [node, axis, speed]
var _wheel: Node3D
var _gondolas: MultiMeshInstance3D
var _r := 0.0
var _n := 0
var _angle := 0.0
var _drop: Node3D
var _low := 0.0
var _high := 0.0
var _train: MultiMeshInstance3D
var _way: Array[Transform3D] = []
var _long := 0.0
var _cars := 0
var _at := 40.0
var _speed := 3.0
var _t := 0.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func wheel(w: Node3D, g: MultiMeshInstance3D, r: float, n: int) -> void:
	_wheel = w
	_gondolas = g
	_r = r
	_n = n
	g.multimesh.custom_aabb = AABB(w.position - Vector3.ONE * (r + 4.0), Vector3.ONE * 2.0 * (r + 4.0))


func turn(n: Node3D, axis: Vector3, speed: float) -> void:
	_turns.append([n, axis, speed])


func drop(n: Node3D, low: float, high: float) -> void:
	_drop = n
	_low = low
	_high = high


func coaster(mi: MultiMeshInstance3D, way: Array[Transform3D], long: float, cars: int) -> void:
	_train = mi
	_way = way
	_long = long
	_cars = cars
	var b := AABB(way[0].origin, Vector3.ZERO)
	for x in way:
		b = b.expand(x.origin)
	mi.multimesh.custom_aabb = b.grow(4.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt := minf(delta, 0.1)
	_t += dt
	for q: Array in _turns:
		(q[0] as Node3D).rotate_object_local(q[1], float(q[2]) * dt)
	if _wheel != null:
		_angle = fposmod(_angle + dt * 0.11, TAU)
		var b := _wheel.transform.basis
		_wheel.basis = Basis(b.z.normalized(), dt * 0.11) * b
		var side := b.z.normalized()
		var x := UP.cross(side).normalized()
		for k in _n:
			var a := _angle + TAU * k / _n
			_gondolas.multimesh.set_instance_transform(k, Transform3D(Basis(x, UP, side), _wheel.position + (x * cos(a) + UP * sin(a)) * _r))
	if _drop != null:   # slowly up, a pause, down in a rush, and softly out
		var c := fposmod(_t, 26.0)
		var h := 0.0
		if c < 12.0:
			h = smoothstep(0.0, 12.0, c)
		elif c < 15.5:
			h = 1.0
		elif c < 18.0:
			h = 1.0 - 0.88 * minf(1.0, pow((c - 15.5) / 2.0, 2.0))
		else:
			h = 0.12 * (1.0 - smoothstep(18.0, 22.0, c))
		_drop.position.y = lerpf(_low, _high, h)
	if _train != null:
		var m := _way.size()
		var o := _on(_at)
		var pull := -9.8 * o.basis.z.y - 0.0019 * _speed * _speed - 0.10
		_speed = clampf(_speed + pull * dt, 0.0, 26.0)
		if o.basis.z.y > 0.05 and _speed < 4.0:
			_speed = 4.0                  # the chain lift
		elif _speed < 3.0:
			_speed = 3.0
		_at = fposmod(_at + _speed * dt, _long)
		for k in _cars:
			var x := _on(fposmod(_at - k * 2.35 + (_cars - 1) * 1.17, _long))
			_train.multimesh.set_instance_transform(k, x)


func _on(s: float) -> Transform3D:
	var m := _way.size()
	var f := s / _long * m
	var i := int(f) % m
	return _way[i].interpolate_with(_way[(i + 1) % m], f - floorf(f))


# ---- traffic -------------------------------------------------------------------------------

## Cars at the kerbs of the streets before the houses: the villages' models (village_kit.gd), a few hundred triangles each.
func parked(root: Node3D, d: Dictionary, site: Site) -> void:
	var list: Array = d.get("parked", [])
	if list.is_empty():
		return
	var kit := WildKit.of(site.info.get("biome", "bay"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	var by := {}
	for p: Array in list:
		var kind: String = "van" if rng.randf() < 0.10 else ["car_a", "car_b", "car_c"][rng.randi() % 3]
		var at := Vector3(p[0], site.height(p[0], p[1]) + 0.12, p[1])
		var yaw := float(p[2])
		var x := Vector3(sin(yaw), 0, cos(yaw))
		var to := at + x * 2.0
		to.y = site.height(to.x, to.z) + 0.12
		x = (to - at).normalized()
		var z := x.cross(Vector3.UP).normalized()
		var e: Array = by.get_or_add(kind, [[], []])
		e[0].append(Transform3D(Basis(x, z.cross(x), z), at))
		e[1].append(Kit.lin(PAINTS[rng.randi() % PAINTS.size()]))
	var holder := Node3D.new()
	holder.name = "parked"
	root.add_child(holder)
	var night: bool = d.light == "night"
	var shades := Shade.new(130.0)
	for kind: String in by:
		for mi: MultiMeshInstance3D in kit.many(holder, kind, by[kind][0], by[kind][1], 260.0, 40.0, not night, 130.0, shades):
			mi.set_meta("reach", mi.visibility_range_end)
	shades.build(holder, "shade")


func traffic(d: Dictionary, light: String) -> int:
	var list: Array = d.get("ways", [])
	if list.is_empty():
		return 0
	var rows: Array[PackedVector3Array] = []
	var info := PackedVector4Array()
	var most := 0
	for w: Dictionary in list.slice(0, 8):
		# points of even spacing along it
		var pts := PackedVector3Array()
		var src: Array = w.pts
		var n := src.size()
		var closed: bool = w.closed
		var left := 0.0
		for i in (n if closed else n - 1):
			var a := Vector3(src[i][0], src[i][1], src[i][2])
			var b := Vector3(src[(i + 1) % n][0], src[(i + 1) % n][1], src[(i + 1) % n][2])
			var l := a.distance_to(b)
			while left < l:
				pts.append(a.lerp(b, left / l))
				left += STEP
			left -= l
		rows.append(pts)
		info.append(Vector4(pts.size(), 1.0 if closed else 0.0, 0, 0))
		most = maxi(most, pts.size())
	info.resize(8)
	var img := Image.create_empty(most, rows.size(), false, Image.FORMAT_RGBF)
	for r in rows.size():
		for i in rows[r].size():
			var p := rows[r][i]
			img.set_pixel(i, r, Color(p.x, p.y, p.z))
	var tex := ImageTexture.create_from_image(img)
	var mats := []
	for k in 3:
		var m := ShaderMaterial.new()
		m.shader = load("res://world/wild/%s.gdshader" % ["town_traffic", "town_traffic", "town_traffic_glow"][k])
		m.set_shader_parameter("path", tex)
		m.set_shader_parameter("ways", info)
		m.set_shader_parameter("step_m", STEP)
		m.set_shader_parameter("bend", k == 1)
		if k < 2:
			m.set_shader_parameter("night", 1.0 if light == "night" else 0.4)
		mats.append(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var kinds := {"car": Kit.Many.new(), "van": Kit.Many.new(), "truck": Kit.Many.new(), "bus": Kit.Many.new()}
	var train := Kit.Many.new()
	var glow := Kit.Many.new()
	var total := 0
	for r in rows.size():
		var w: Dictionary = list[r]
		var long := rows[r].size() * STEP
		if w.kind == "rail":
			for dir: float in [1.0, -1.0]:
				for k in 2:
					train.put(Transform3D.IDENTITY, Color.WHITE, Color(r, long * (0.22 + k * 0.5) + (120.0 if dir < 0.0 else 0.0), dir * 21.0, -2.1))
			continue
		var lanes := int(w.lanes)
		var half: float = w.half
		var lw := (2.0 * half - 1.4) / lanes
		var one: bool = w.kind == "motorway"
		var way := 1.0
		if one and w.has("side"):     # beside the race road the others come towards us
			way = -1.0
		for l in lanes:
			var mid := -half + 0.7 + (l + 0.5) * lw
			var dir := way
			if not one:
				dir = 1.0 if l >= lanes / 2 else -1.0
			var fast := (l + 0.5) / lanes if one else absf(mid) / half
			var speed := lerpf(29.0, 22.0, fast) * dir
			# (metres to the left of its own way; on a two-way road everybody keeps right)
			var lat := mid * dir if one else -absf(mid)
			var s := rng.randf_range(0.0, 40.0)
			while s < long - 20.0:
				var u := rng.randf()
				var kind := "car" if u < 0.74 else ("van" if u < 0.87 else ("truck" if u < 0.95 else "bus"))
				var c := Color(r, s, speed, lat)
				(kinds[kind] as Kit.Many).put(Transform3D.IDENTITY, Kit.lin(PAINTS[rng.randi() % PAINTS.size()]), c)
				if light != "day":
					glow.put(Transform3D.IDENTITY, Color.WHITE, c)
				total += 1
				s += rng.randf_range(16.0, 75.0) + (10.0 if kind == "truck" else 0.0)
	var box := AABB(rows[0][0], Vector3.ZERO)
	for r in rows:
		for i in range(0, r.size(), 8):
			box = box.expand(r[i])
	box = box.grow(20.0)
	for kind: String in kinds:
		if (kinds[kind] as Kit.Many).count() > 0:
			var mi: MultiMeshInstance3D = kinds[kind].node("traffic_" + kind, vehicle(kind), false, 0.0, mats[0])
			mi.multimesh.custom_aabb = box
			add_child(mi)
	if train.count() > 0:
		var mi := train.node("trains", rail_train(), false, 0.0, mats[1])
		mi.multimesh.custom_aabb = box
		add_child(mi)
	if glow.count() > 0:
		var mi := glow.node("traffic_glow", glows(), false, 0.0, mats[2])
		mi.multimesh.custom_aabb = box
		add_child(mi)
	return total


## A mesh for town_traffic.gdshader: v, n, uv, colour (a = what it is), uv2 (x: 1 a tail lamp).
class Body:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col_: Color, tail := 0.0) -> void:
		# (given counterclockwise as seen from outside)
		var no := (b - a).cross(c - a).normalized()
		var k := v.size()
		v.append_array(PackedVector3Array([a, b, c, d]))
		n.append_array(PackedVector3Array([no, no, no, no]))
		uv.append_array(PackedVector2Array([Vector2(a.z, a.y), Vector2(b.z, b.y), Vector2(c.z, c.y), Vector2(d.z, d.y)]))
		uv2.append_array(PackedVector2Array([Vector2(tail, 0), Vector2(tail, 0), Vector2(tail, 0), Vector2(tail, 0)]))
		col.append_array(PackedColorArray([col_, col_, col_, col_]))
		idx.append_array(PackedInt32Array([k, k + 2, k + 1, k, k + 3, k + 2]))

	## A body from cross-sections along z: [z, half width below, half width above, y0, y1], what its sides and top are made of.
	func hull(s: Array, side: Color, top: Color) -> void:
		for i in s.size() - 1:
			var a: Array = s[i]
			var b: Array = s[i + 1]
			quad(Vector3(a[1], a[3], a[0]), Vector3(a[2], a[4], a[0]), Vector3(b[2], b[4], b[0]), Vector3(b[1], b[3], b[0]), side)
			quad(Vector3(-b[1], b[3], b[0]), Vector3(-b[2], b[4], b[0]), Vector3(-a[2], a[4], a[0]), Vector3(-a[1], a[3], a[0]), side)
			quad(Vector3(a[2], a[4], a[0]), Vector3(-a[2], a[4], a[0]), Vector3(-b[2], b[4], b[0]), Vector3(b[2], b[4], b[0]), top)
		var f: Array = s[-1]
		quad(Vector3(f[1], f[3], f[0]), Vector3(f[2], f[4], f[0]), Vector3(-f[2], f[4], f[0]), Vector3(-f[1], f[3], f[0]), top)
		var r: Array = s[0]
		quad(Vector3(-r[1], r[3], r[0]), Vector3(-r[2], r[4], r[0]), Vector3(r[2], r[4], r[0]), Vector3(r[1], r[3], r[0]), top)

	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


static func vehicle(kind: String) -> ArrayMesh:
	var b := Body.new()
	var paint := Color(1, 1, 1, 0.0)
	var glass := Color(0, 0, 0, 0.25)
	var dark := Color(0, 0, 0, 0.5)
	var lamp := Color(1, 1, 1, 0.9)
	var win := Color(1, 1, 1, 0.75)
	var l := 2.2
	var w := 0.88
	var y := 0.7
	match kind:
		"car":
			b.hull([[-2.2, 0.80, 0.78, 0.3, 0.92], [-1.5, 0.9, 0.84, 0.22, 0.98], [0.75, 0.9, 0.84, 0.22, 0.93], [1.9, 0.88, 0.76, 0.25, 0.74], [2.2, 0.74, 0.66, 0.34, 0.62]], paint, paint)
			b.hull([[-1.75, 0.80, 0.76, 0.95, 0.98], [-1.0, 0.82, 0.62, 0.95, 1.42], [0.15, 0.82, 0.62, 0.92, 1.45], [1.05, 0.80, 0.72, 0.88, 0.90]], glass, glass)
			b.quad(Vector3(0.62, 1.455, -0.95), Vector3(-0.62, 1.455, -0.95), Vector3(-0.62, 1.475, 0.12), Vector3(0.62, 1.475, 0.12), paint)
			y = 0.62
		"van":
			b.hull([[-2.5, 0.96, 0.9, 0.3, 2.15], [1.0, 0.96, 0.9, 0.3, 2.15]], paint, paint)
			b.hull([[1.0, 0.96, 0.92, 0.3, 1.15], [2.3, 0.94, 0.86, 0.3, 1.1], [2.5, 0.86, 0.8, 0.35, 0.95]], paint, paint)
			b.hull([[1.0, 0.92, 0.88, 1.15, 2.13], [1.7, 0.9, 0.8, 1.13, 1.7], [2.2, 0.86, 0.82, 1.1, 1.13]], glass, glass)
			l = 2.5
			w = 0.95
			y = 0.75
		"truck":
			b.hull([[-6.2, 1.24, 1.24, 1.0, 3.9], [3.3, 1.24, 1.24, 1.0, 3.9]], Color(0.75, 0.75, 0.73, 0.0), Color(0.6, 0.6, 0.6, 0.0))
			b.hull([[-6.0, 1.0, 1.0, 0.35, 1.0], [3.6, 1.0, 1.0, 0.35, 1.0]], dark, dark)
			b.hull([[3.7, 1.2, 1.16, 0.4, 3.0], [5.9, 1.2, 1.1, 0.4, 2.9]], paint, paint)
			b.quad(Vector3(1.05, 1.7, 5.92), Vector3(1.0, 2.65, 5.91), Vector3(-1.0, 2.65, 5.91), Vector3(-1.05, 1.7, 5.92), glass)
			l = 6.0
			w = 1.2
			y = 0.9
		"bus":
			b.hull([[-5.8, 1.24, 1.2, 0.35, 3.05], [5.8, 1.24, 1.2, 0.35, 3.05]], paint, paint)
			for e: float in [1.0, -1.0]:
				var x := e * 1.245
				if e > 0.0:
					b.quad(Vector3(x, 1.35, -5.4), Vector3(x, 2.6, -5.4), Vector3(x, 2.6, 5.3), Vector3(x, 1.35, 5.3), win)
				else:
					b.quad(Vector3(x, 1.35, 5.3), Vector3(x, 2.6, 5.3), Vector3(x, 2.6, -5.4), Vector3(x, 1.35, -5.4), win)
			b.quad(Vector3(1.1, 1.2, 5.82), Vector3(1.05, 2.7, 5.82), Vector3(-1.05, 2.7, 5.82), Vector3(-1.1, 1.2, 5.82), glass)
			l = 5.8
			w = 1.2
			y = 0.85
	# wheels, dark blocks between the car and the road; lamps
	for z: float in [-l * 0.62, l * 0.62]:
		b.hull([[z - 0.33, w + 0.02, w + 0.02, 0.02, 0.62], [z + 0.33, w + 0.02, w + 0.02, 0.02, 0.62]], dark, dark)
	for e: float in [-1.0, 1.0]:
		var x := e * (w - 0.24)
		var z := l + 0.02
		b.quad(Vector3(x + 0.2, y - 0.08, z), Vector3(x + 0.2, y + 0.06, z - 0.03), Vector3(x - 0.2, y + 0.06, z - 0.03), Vector3(x - 0.2, y - 0.08, z), lamp)
		b.quad(Vector3(x - 0.2, y + 0.02, -z), Vector3(x - 0.2, y + 0.18, -z), Vector3(x + 0.2, y + 0.18, -z), Vector3(x + 0.2, y + 0.02, -z), lamp, 1.0)
	return b.mesh()


## Four cars of 24 m, bending with the line (points every 3 m along z).
static func rail_train() -> ArrayMesh:
	var b := Body.new()
	var body := Color(0.62, 0.64, 0.66, 0.0)
	var stripe := Color(0.55, 0.03, 0.05, 0.0)
	for c in 4:
		var z0 := c * 25.0 - 50.0
		for k in 8:
			var a := z0 + k * 3.0
			var e := a + 3.0
			var nose0 := 0.75 if (c == 0 and k == 0) else 1.0
			var nose1 := 0.75 if (c == 3 and k == 7) else 1.0
			for s: float in [1.0, -1.0]:
				var rows := [[0.55, 1.35, stripe], [1.35, 2.0, body], [2.0, 3.0, Color(1, 1, 1, 0.75)], [3.0, 3.7, body]]
				for q: Array in rows:
					var x0 := s * 1.42 * nose0
					var x1 := s * 1.42 * nose1
					if s > 0.0:
						b.quad(Vector3(x0, q[0], a), Vector3(x0, q[1], a), Vector3(x1, q[1], e), Vector3(x1, q[0], e), q[2])
					else:
						b.quad(Vector3(x1, q[0], e), Vector3(x1, q[1], e), Vector3(x0, q[1], a), Vector3(x0, q[0], a), q[2])
			b.quad(Vector3(1.42 * nose0, 3.7, a), Vector3(-1.42 * nose0, 3.7, a), Vector3(-1.42 * nose1, 3.7, e), Vector3(1.42 * nose1, 3.7, e), Color(0.25, 0.25, 0.26, 0.0))
			b.quad(Vector3(1.2, 0.1, a), Vector3(1.3, 0.55, a), Vector3(1.3, 0.55, e), Vector3(1.2, 0.1, e), Color(0, 0, 0, 0.5))
			b.quad(Vector3(-1.2, 0.1, e), Vector3(-1.3, 0.55, e), Vector3(-1.3, 0.55, a), Vector3(-1.2, 0.1, a), Color(0, 0, 0, 0.5))
	for s: float in [1.0, -1.0]:
		var z := 49.05 if s > 0.0 else -50.05
		var x := 1.06 * s
		b.quad(Vector3(x, 0.5, z), Vector3(x, 3.7, z), Vector3(-x, 3.7, z), Vector3(-x, 0.5, z), body)
		b.quad(Vector3(x * 0.85, 1.9, z + 0.03 * s), Vector3(x * 0.8, 3.2, z + 0.03 * s), Vector3(-x * 0.8, 3.2, z + 0.03 * s), Vector3(-x * 0.85, 1.9, z + 0.03 * s), Color(0, 0, 0, 0.25))
		for e: float in [-0.7, 0.7]:
			b.quad(Vector3((e + 0.18) * s, 1.0, z + 0.04 * s), Vector3((e + 0.18) * s, 1.3, z + 0.04 * s), Vector3((e - 0.18) * s, 1.3, z + 0.04 * s), Vector3((e - 0.18) * s, 1.0, z + 0.04 * s), Color(1, 1, 1, 0.9), 0.0 if s > 0.0 else 1.0)
	return b.mesh()


## The halos of a car's lamps and its light on the road (town_traffic_glow.gdshader).
static func glows() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for q: Array in [[Vector3(0.66, 0.64, 2.25), 0.0], [Vector3(-0.66, 0.64, 2.25), 0.0], [Vector3(0.66, 0.74, -2.25), 1.0], [Vector3(-0.66, 0.74, -2.25), 1.0], [Vector3(0, 0.05, 11.5), 2.0], [Vector3(0, 0.05, -4.6), 3.0]]:
		var k := v.size()
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(q[0])
			uv.append(c)
			uv2.append(Vector2(q[1], 0))
		idx.append_array(PackedInt32Array([k, k + 2, k + 1, k, k + 3, k + 2]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
