## town_fair.gd (v8.3): the funfair: a ferris wheel, a roller coaster, a carousel, a swing ride, a drop tower, booths. What stands still goes
## into one mesh; what turns is handed to town_moves.gd. Data: town.json "fair".
extends RefCounted

const Kit = preload("res://world/wild/town_kit.gd")
const UP := Vector3.UP
const GAY := [0xd8342c, 0xf0b428, 0x2b8fb8, 0x3fa060, 0xe86a9a, 0xf07a28, 0x7a4fa8, 0xf4f0e4]


static func frame(p: Dictionary, yaw: float) -> Transform3D:
	return Transform3D(Basis(UP, yaw), Vector3(p.x, p.y, p.z))


static func build(root: Node3D, f: Dictionary, light: String, lights: Kit.Lights, moves: Node3D) -> void:
	var g := Kit.Geo.new()
	var yaw: float = f.yaw
	if f.has("wheel"):
		_wheel(g, frame(f.wheel, float(f.wheel.get("yaw", yaw))), float(f.wheel.high), light, moves)
	if f.has("carousel"):
		_carousel(g, frame(f.carousel, yaw), light, moves)
	if f.has("swing"):
		_swing(g, frame(f.swing, yaw), light, moves)
	if f.has("drop"):
		_drop(g, frame(f.drop, yaw), light, moves)
	if f.has("coaster"):
		_coaster(g, f.coaster, light, moves)
	for b: Array in f.get("booths", []):
		_booth(g, b)
	root.add_child(g.node("fair", light))


static func _mesh(g: Kit.Geo, light: String, name: String, shadow := true) -> MeshInstance3D:
	return g.node(name, light, shadow)


static func _wheel(g: Kit.Geo, at: Transform3D, high: float, light: String, moves: Node3D) -> void:
	var r := high - 4.0
	var white := Color(0.82, 0.83, 0.83)
	g.at = at
	g.look(Kit.STEEL, white, 0.2)
	for e: float in [-1.0, 1.0]:
		for x: float in [-1.0, 1.0]:
			g.beam(Vector3(x * r * 0.42, -1.0, e * 4.6), Vector3(0, high, e * 2.3), 0.62, 0.62)
			g.look(Kit.CONCRETE, Color(0.5, 0.49, 0.47), 0.4)
			g.box(Vector3(x * r * 0.42, -2.0, e * 4.6), Vector3(2.4, 2.6, 2.4))
			g.look(Kit.STEEL, white, 0.2)
		g.beam(Vector3(-r * 0.21, high * 0.5, e * 3.45), Vector3(r * 0.21, high * 0.5, e * 3.45), 0.36, 0.36)
		g.lathe(Vector3(0, high, e * 1.9), PackedVector2Array([Vector2(1.5, 0), Vector2(1.5, 0.7), Vector2(0.02, 0.9)]) if e > 0.0 else PackedVector2Array([Vector2(1.5, -0.7), Vector2(1.5, 0.0), Vector2(0.02, 0.2)]), 16, Basis(Vector3.RIGHT, PI / 2.0))
	g.look(Kit.WOOD, Color(0.45, 0.33, 0.22), 0.3, 0.0, 0.2)
	g.box(Vector3(0, -1.5, 0), Vector3(12.0, 2.4, 9.5))
	g.look(Kit.WOOD, Kit.lin(0x2b8fb8), 0.2, 0.0, 0.2)
	g.box(Vector3(8.0, 0, 3.0), Vector3(2.6, 2.8, 2.6))
	var w := Kit.Geo.new()
	var n := 24
	for e: float in [-1.55, 1.55]:
		var ring := PackedVector3Array()
		var inner := PackedVector3Array()
		for k in 48:
			var a := TAU * k / 48.0
			ring.append(Vector3(cos(a) * r, sin(a) * r, e))
			inner.append(Vector3(cos(a) * r * 0.9, sin(a) * r * 0.9, e))
		w.look(Kit.STEEL, white, 0.1)
		w.tube(ring, 0.17, 5, true)
		w.tube(inner, 0.13, 5, true)
		for k in n:
			var a := TAU * k / n
			var d := Vector3(cos(a), sin(a), 0)
			w.look(Kit.STEEL, white, 0.1)
			w.beam(Vector3(0, 0, e * 1.15) + d * 1.0, d * r + Vector3(0, 0, e), 0.11, 0.11)
			w.beam(d * r * 0.9 + Vector3(0, 0, e), Vector3(cos(a + TAU / n * 0.5), sin(a + TAU / n * 0.5), 0) * r + Vector3(0, 0, e), 0.08, 0.08)
			w.look(Kit.LAMP, Kit.lin(GAY[k % 4]), 0.0, 3.0, 0.35)
			for q in 5:
				w.box(d * r * (0.3 + q * 0.14) + Vector3(0, -0.1, e * 1.09), Vector3(0.24, 0.24, 0.1), Basis.IDENTITY, 0)
	w.look(Kit.STEEL, white, 0.1)
	for k in n:
		var a := TAU * k / n
		w.beam(Vector3(cos(a) * r, sin(a) * r, -1.6), Vector3(cos(a) * r, sin(a) * r, 1.6), 0.13, 0.13)
	w.look(Kit.STEEL, Kit.lin(0xd8342c), 0.1)
	w.lathe(Vector3(0, 0, -2.1), PackedVector2Array([Vector2(0.9, 0), Vector2(0.9, 4.2)]), 14, Basis(Vector3.RIGHT, PI / 2.0))
	var wheel := _mesh(w, light, "wheel")
	wheel.transform = at * Transform3D(Basis.IDENTITY, Vector3(0, high, 0))
	moves.add_child(wheel)
	# a gondola: a round tub under a roof, open at the sides
	var c := Kit.Geo.new()
	c.look(Kit.STEEL, Color.WHITE, 0.1)
	c.lathe(Vector3(0, -2.5, 0), PackedVector2Array([Vector2(0.02, 0), Vector2(0.9, 0.05), Vector2(1.12, 0.35), Vector2(1.12, 1.0)]), 12)
	c.lathe(Vector3(0, -2.5, 0), PackedVector2Array([Vector2(1.06, 1.0), Vector2(1.04, 0.35), Vector2(0.02, 0.3)]), 12)
	c.lathe(Vector3(0, -0.72, 0), PackedVector2Array([Vector2(1.3, 0), Vector2(0.7, 0.42), Vector2(0.03, 0.62)]), 12)
	c.lathe(Vector3(0, -0.72, 0), PackedVector2Array([Vector2(0.02, 0.4), Vector2(1.3, 0.0)]), 12)
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0
		c.beam(Vector3(cos(a) * 1.05, -1.5, sin(a) * 1.05), Vector3(cos(a) * 1.05, -0.65, sin(a) * 1.05), 0.06, 0.06)
	c.beam(Vector3(0, -0.2, 0), Vector3(0, 0.05, 0), 0.1, 0.1)
	var many := Kit.Many.new()
	var tints := []
	for k in n:
		tints.append(Kit.lin(GAY[k % GAY.size()]))
		many.put(Transform3D(Basis.IDENTITY, wheel.transform * Vector3(cos(TAU * k / n) * r, sin(TAU * k / n) * r, 0)), tints[k])
	var gon := many.node("gondolas", c.mesh(light), true, 0.0, null, 4.0)
	moves.add_child(gon)
	moves.wheel(wheel, gon, r, n)


static func _carousel(g: Kit.Geo, at: Transform3D, light: String, moves: Node3D) -> void:
	g.at = at
	g.look(Kit.WOOD, Kit.lin(0x8d2530), 0.2, 0.0, 0.3)
	g.cyl(Vector3(0, -1.5, 0), 6.8, 6.8, 1.9, 24)
	var t := Kit.Geo.new()
	t.look(Kit.WOOD, Color(0.45, 0.3, 0.18), 0.2, 0.0, 0.2)
	t.cyl(Vector3(0, 0.4, 0), 6.3, 6.3, 0.3, 24)
	t.look(Kit.CHROME, Color(0.85, 0.8, 0.65), 0.0)
	t.cyl(Vector3(0, 0.7, 0), 1.7, 1.7, 4.2, 10, false)
	t.look(Kit.STEEL, Kit.lin(0xf4e6c0), 0.1)
	t.lathe(Vector3(0, 4.3, 0), PackedVector2Array([Vector2(6.7, 0), Vector2(6.8, 1.1)]), 24)
	t.lathe(Vector3(0, 4.3, 0), PackedVector2Array([Vector2(0.1, 0.3), Vector2(6.7, 0.0)]), 24)
	for k in 24:
		var a0 := TAU * k / 24.0
		var a1 := TAU * (k + 1) / 24.0
		t.look(Kit.CLOTH, Kit.lin(0xc8283a) if k % 2 else Kit.lin(0xf4ead0), 0.1, 0.0, 100.0)
		var p0 := Vector3(cos(a0) * 6.9, 5.3, sin(a0) * 6.9)
		var p1 := Vector3(cos(a1) * 6.9, 5.3, sin(a1) * 6.9)
		t.quad(p1, Vector3(0, 8.0, 0), Vector3(0, 8.0, 0), p0, Vector2(1, 0), Vector2(1, 1), Vector2(1, 1), Vector2(2, 0))
		t.look(Kit.LAMP, Color(1.0, 0.8, 0.45), 0.0, 3.0, 0.5)
		t.box(p0 * Vector3(0.995, 1, 0.995) - UP * 0.35, Vector3(0.16, 0.16, 0.16), Basis.IDENTITY, 0)
	for k in 20:   # horses in two rings, high and low
		var r := 5.3 if k % 2 else 3.7
		var a := TAU * k / 20.0
		var b := Basis(UP, -a)
		var y := 1.35 + 0.35 * sin(k * 2.4)
		var o := Vector3(cos(a) * r, y, sin(a) * r)
		var col: Color = Kit.lin([0xf2eee4, 0x5a3a26, 0x2a2624, 0xd8c09a][k % 4])
		t.look(Kit.CHROME, Color(0.85, 0.7, 0.35), 0.0)
		t.beam(Vector3(o.x, 0.7, o.z), Vector3(o.x, 4.5, o.z), 0.05, 0.05)
		t.look(Kit.STEEL, col, 0.05)
		t.box(o + b * Vector3(0, 0, 0), Vector3(0.36, 0.42, 1.05), b, 0)
		t.beam(o + b * Vector3(0, 0.3, 0.42), o + b * Vector3(0, 0.95, 0.75), 0.2, 0.3)
		t.beam(o + b * Vector3(0, 0.98, 0.66), o + b * Vector3(0, 0.78, 1.1), 0.16, 0.2)
		for q: Vector2 in [Vector2(-0.12, 0.42), Vector2(0.12, 0.45), Vector2(-0.12, -0.42), Vector2(0.12, -0.45)]:
			t.beam(o + b * Vector3(q.x, 0.06, q.y), o + b * Vector3(q.x, -0.55, q.y * 1.55), 0.09, 0.09)
		t.look(Kit.STEEL, Kit.lin(GAY[k % 7]), 0.0)
		t.box(o + b * Vector3(0, 0.40, -0.05), Vector3(0.40, 0.10, 0.46), b, 0)
	var mi := _mesh(t, light, "carousel")
	mi.transform = at
	moves.add_child(mi)
	moves.turn(mi, UP, 0.5)


static func _swing(g: Kit.Geo, at: Transform3D, light: String, moves: Node3D) -> void:
	g.at = at
	g.look(Kit.STEEL, Kit.lin(0x2b8fb8), 0.2)
	g.cyl(Vector3(0, -1.5, 0), 3.2, 3.0, 2.0, 16)
	g.look(Kit.STEEL, Kit.lin(0xf4f0e4), 0.2)
	g.cyl(Vector3(0, 0.4, 0), 0.8, 0.6, 12.0, 12, false)
	var t := Kit.Geo.new()
	t.look(Kit.STEEL, Kit.lin(0xf0b428), 0.1)
	t.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.9, -1.6), Vector2(5.6, 0.0), Vector2(5.8, 0.9)]), 16)
	for k in 16:
		var a0 := TAU * k / 16.0
		var a1 := TAU * (k + 1) / 16.0
		t.look(Kit.CLOTH, Kit.lin(0xd8342c) if k % 2 else Kit.lin(0xf4f0e4), 0.1, 0.0, 100.0)
		t.quad(Vector3(cos(a1) * 5.8, 0.9, sin(a1) * 5.8), Vector3(0, 3.2, 0), Vector3(0, 3.2, 0), Vector3(cos(a0) * 5.8, 0.9, sin(a0) * 5.8), Vector2(1, 0), Vector2(1, 1), Vector2(1, 1), Vector2(2, 0))
	for k in 22:   # chairs hang out on their chains
		var r := 5.3 if k % 2 else 4.0
		var a := TAU * k / 22.0
		var b := Basis(UP, -a)
		var top := b * Vector3(r, 0.1, 0)
		var low := top + b * Vector3(3.6, -6.2, 0)
		t.look(Kit.STEEL, Color(0.4, 0.4, 0.4), 0.0)
		for e: float in [-0.22, 0.22]:
			t.beam(top + b * Vector3(0, 0, e), low + b * Vector3(0, 0.5, e), 0.035, 0.035)
		t.look(Kit.STEEL, Kit.lin(GAY[k % 7]), 0.0)
		t.box(low, Vector3(0.5, 0.08, 0.5), b, 0)
		t.box(low + b * Vector3(0.25, 0, 0), Vector3(0.06, 0.6, 0.5), b, 0)
		if k % 5 != 3:   # people in them
			t.look(Kit.CLOTH, Kit.lin([0x2f4a7c, 0xb8443a, 0xe8e2d4, 0x3b6b4c, 0xd8a83a][k % 5]), 0.0, 0.0, 100.0)
			t.box(low + UP * 0.1, Vector3(0.32, 0.62, 0.4), b, 0)
			t.box(low + b * Vector3(-0.35, -0.25, 0), Vector3(0.2, 0.42, 0.34), b, 0)
			t.look(Kit.PLASTER, Color(0.52, 0.34, 0.24), 0.0)
			t.box(low + UP * 0.76, Vector3(0.22, 0.26, 0.2), b, 0)
	var mi := _mesh(t, light, "swing")
	mi.transform = at * Transform3D(Basis(Vector3.RIGHT, 0.07), Vector3(0, 12.6, 0))
	moves.add_child(mi)
	moves.turn(mi, UP, 1.05)


static func _drop(g: Kit.Geo, at: Transform3D, light: String, moves: Node3D) -> void:
	var h := 42.0
	g.at = at
	g.look(Kit.STEEL, Kit.lin(0xd8d8d4), 0.2)
	g.lattice(Vector3(0, -1.5, 0), Vector3(0, h, 0), 2.2, 2.6)
	g.look(Kit.STEEL, Kit.lin(0xd8342c), 0.2)
	g.cyl(Vector3(0, -1.5, 0), 4.4, 4.2, 2.0, 16)
	g.cyl(Vector3(0, h, 0), 2.2, 1.6, 2.4, 12)
	g.look(Kit.STEEL, Kit.lin(0xf0b428), 0.1)
	g.lathe(Vector3(0, h + 2.4, 0), PackedVector2Array([Vector2(1.0, 0), Vector2(0.1, 5.0)]), 8)
	var t := Kit.Geo.new()
	t.look(Kit.STEEL, Kit.lin(0x7a4fa8), 0.1)
	t.lathe(Vector3.ZERO, PackedVector2Array([Vector2(1.7, 0), Vector2(2.3, 0.2), Vector2(2.3, 1.7), Vector2(1.7, 1.9)]), 16)
	for k in 14:
		var b := Basis(UP, TAU * k / 14.0)
		t.look(Kit.STEEL, Kit.lin(0xf0b428), 0.0)
		t.box(b * Vector3(2.62, 0.2, 0), Vector3(0.55, 1.5, 0.6), b, 0)
		t.look(Kit.CLOTH, Kit.lin([0x2f4a7c, 0xb8443a, 0xe8e2d4, 0x3b6b4c][k % 4]), 0.0, 0.0, 100.0)
		t.box(b * Vector3(2.95, 0.5, 0), Vector3(0.35, 0.7, 0.42), b, 0)
	var mi := _mesh(t, light, "drop")
	mi.transform = at
	moves.add_child(mi)
	moves.drop(mi, at.origin.y + 1.0, at.origin.y + h - 4.0)


static func _coaster(g: Kit.Geo, c: Dictionary, light: String, moves: Node3D) -> void:
	g.at = Transform3D.IDENTITY
	var curve := Curve3D.new()
	var p: Array = c.pts
	var n := p.size()
	curve.bake_interval = 0.5
	for i in n + 1:
		var a := Vector3(p[(i - 1 + n) % n][0], p[(i - 1 + n) % n][1], p[(i - 1 + n) % n][2])
		var o := Vector3(p[i % n][0], p[i % n][1], p[i % n][2])
		var b := Vector3(p[(i + 1) % n][0], p[(i + 1) % n][1], p[(i + 1) % n][2])
		var la := a.distance_to(o)
		var lb := b.distance_to(o)
		var d := (b - a).normalized()
		curve.add_point(o, -d * la * 0.33, d * lb * 0.33)
	var long := curve.get_baked_length()
	var step := 2.0
	var m := int(long / step)
	var way: Array[Transform3D] = []
	for i in m:
		var s := long * i / m
		var a := curve.sample_baked(fposmod(s - 1.0, long), true)
		var b := curve.sample_baked(fposmod(s + 1.0, long), true)
		var a2 := curve.sample_baked(fposmod(s - 5.0, long), true)
		var b2 := curve.sample_baked(fposmod(s + 5.0, long), true)
		var o := curve.sample_baked(s, true)
		var z := (b - a).normalized()
		var turn := Vector2(o.x - a2.x, o.z - a2.z).angle_to(Vector2(b2.x - o.x, b2.z - o.z)) / 5.0
		var x := UP.cross(z).normalized()
		var bank := clampf(turn * 7.0, -0.9, 0.9)
		x = x.rotated(z, -bank)
		way.append(Transform3D(Basis(x, z.cross(x), z), o))
	var red: Color = Kit.lin(0xc8202c)
	var cream: Color = Kit.lin(0xf4ecd8)
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	var spine := PackedVector3Array()
	for x: Transform3D in way:
		left.append(x * Vector3(0.55, 0, 0))
		right.append(x * Vector3(-0.55, 0, 0))
		spine.append(x * Vector3(0, -0.55, 0))
	g.look(Kit.STEEL, red, 0.15)
	g.tube(left, 0.085, 5, true)
	g.tube(right, 0.085, 5, true)
	g.tube(spine, 0.16, 5, true)
	for i in m:
		var x := way[i]
		g.beam(x * Vector3(0.55, 0, 0), x * Vector3(0, -0.55, 0), 0.07, 0.07)
		g.beam(x * Vector3(-0.55, 0, 0), x * Vector3(0, -0.55, 0), 0.07, 0.07)
	g.look(Kit.STEEL, cream, 0.3)
	var foot: float = c.feet
	for i in range(0, m, 4):   # columns: straight ones, the high ones braced to both sides
		var x := way[i]
		var top := x * Vector3(0, -0.65, 0)
		var clash := false
		for q in range(0, m, 2):   # (none through the track below)
			if absi(q - i) > 5 and absi(q - i) < m - 5 and Vector2(way[q].origin.x - top.x, way[q].origin.z - top.z).length() < 1.5 and way[q].origin.y < top.y:
				clash = true
		if clash:
			continue
		var side := Vector3(x.basis.x.x, 0, x.basis.x.z).normalized()
		var h := top.y - foot
		if h > 12.0:
			for e: float in [-1.0, 1.0]:
				g.beam(Vector3(top.x, foot, top.z) + side * e * h * 0.13, top, 0.26, 0.26)
			for q in range(1, int(h / 6.0)):
				var w := h * 0.13 * (1.0 - q * 6.0 / h)
				g.beam(Vector3(top.x, foot + q * 6.0, top.z) - side * w, Vector3(top.x, foot + q * 6.0, top.z) + side * w, 0.12, 0.12)
		else:
			g.beam(Vector3(top.x, foot, top.z), top, 0.24, 0.24)
	# the train
	var t := Kit.Geo.new()
	t.look(Kit.STEEL, Color.WHITE, 0.05)
	t.box(Vector3(0, 0.12, 0), Vector3(1.25, 0.5, 2.1), Basis.IDENTITY, 0)
	t.look(Kit.STEEL, Color(0.06, 0.06, 0.07), 0.0)
	for z: float in [-0.65, 0.35]:
		t.box(Vector3(0, 0.6, z - 0.28), Vector3(1.15, 0.75, 0.12), Basis.IDENTITY, 0)
		for x: float in [-0.3, 0.3]:
			t.look(Kit.CLOTH, Kit.lin(0x2f4a7c if x * z > 0.0 else 0xe8b64a), 0.0, 0.0, 100.0)
			t.box(Vector3(x, 0.6, z), Vector3(0.42, 0.55, 0.28), Basis.IDENTITY, 0)
			t.beam(Vector3(x - 0.18, 1.1, z), Vector3(x - 0.24, 1.75, z + 0.1), 0.09, 0.09)
			t.beam(Vector3(x + 0.18, 1.1, z), Vector3(x + 0.24, 1.75, z + 0.1), 0.09, 0.09)
			t.look(Kit.PLASTER, Color(0.52, 0.34, 0.24), 0.0)
			t.box(Vector3(x, 1.2, z), Vector3(0.2, 0.26, 0.22), Basis.IDENTITY, 0)
			t.look(Kit.STEEL, Color(0.06, 0.06, 0.07), 0.0)
	var many := Kit.Many.new()
	var cars := 7
	for k in cars:
		many.put(way[k], Kit.lin(0xf0b428 if k else 0x2b8fb8))
	var mi := many.node("coaster_train", t.mesh(light), true, 0.0, null, 3.0)
	moves.add_child(mi)
	moves.coaster(mi, way, long, cars)


## [x, z, y, yaw, number]: a booth of boards under an awning, a sign over it, its goods inside. Its front is -z... of the open side.
static func _booth(g: Kit.Geo, b: Array) -> void:
	g.at = Transform3D(Basis(UP, float(b[3])), Vector3(b[0], b[2], b[1]))
	var k := int(b[4])
	var c: Color = Kit.lin(GAY[k % 7])
	var c2: Color = Kit.lin(GAY[(k + 3) % 7])
	g.look(Kit.WOOD, c, 0.25, 0.0, 0.2)
	g.box(Vector3(0, -1.0, -1.5), Vector3(6.0, 3.9, 0.15))
	for e: float in [-1.0, 1.0]:
		g.box(Vector3(e * 2.95, -1.0, 0), Vector3(0.12, 3.9, 3.0))
	g.box(Vector3(0, -1.0, 1.4), Vector3(6.0, 2.0, 0.2))
	g.look(Kit.WOOD, Color(0.7, 0.66, 0.58), 0.3, 0.0, 0.2)
	g.box(Vector3(0, 1.0, 1.5), Vector3(6.1, 0.07, 0.6), Basis.IDENTITY, 0)
	g.box(Vector3(0, -0.98, 0), Vector3(5.8, 1.0, 2.8))
	for q in 3:   # shelves full of prizes
		for i in 9:
			g.look(Kit.CLOTH, Kit.lin(GAY[(i * 5 + q * 3 + k) % 8]), 0.0, 0.0, 100.0)
			g.box(Vector3(-2.5 + i * 0.62, 1.1 + q * 0.55, -1.25), Vector3(0.36, 0.42, 0.3), Basis.IDENTITY, 0)
	g.look(Kit.CLOTH, c2, 0.15, 0.0, 0.5)
	var p := Vector3(-3.1, 2.35, 2.6)
	g.face(p, Vector3(6.2, 0, 0), Vector3(0, 0.85, -1.3), true)
	g.face(p - UP * 0.3, Vector3(6.2, 0, 0), UP * 0.3, true)
	g.look(Kit.SHEET, Color(0.75, 0.74, 0.7), 0.3)
	g.box(Vector3(0, 2.9, -0.1), Vector3(6.3, 0.14, 3.3), Basis.IDENTITY, 0)
	g.look(Kit.SIGN, Color.WHITE, 0.0, 1.6, 0.25)
	if k % 3 == 0:
		g.sign(Vector3(-2.4, 3.2, 1.35), Vector3(4.8, 0, 0), Vector3(0, 1.2, 0), 1, 14)
		g.look(Kit.WOOD, c, 0.2, 0.0, 0.2)
		g.face(Vector3(2.4, 3.2, 1.3), Vector3(-4.8, 0, 0), Vector3(0, 1.2, 0))
	else:
		g.sign(Vector3(-1.5, 3.1, 1.35), Vector3(3.0, 0, 0), Vector3(0, 1.5, 0), 0, [1, 9, 13, 14, 15][k % 5])
		g.look(Kit.WOOD, c, 0.2, 0.0, 0.2)
		g.face(Vector3(1.5, 3.1, 1.3), Vector3(-3.0, 0, 0), Vector3(0, 1.5, 0))
