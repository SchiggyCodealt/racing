## town_harbour.gd (v8.3): the harbour town's own things: jetties and boats, the breakwater with its light, the church with its dome, what
## makes the grand hotel grand, lamps, benches and tubs along the promenade; and the pier of the seaside resort.
extends RefCounted

const Kit = preload("res://world/wild/town_kit.gd")
const Marks = preload("res://world/real/landmarks.gd")
const UP := Vector3.UP
const BOATS := "res://assets/real/models/monaco/boat_%s.glb"
const PAINT := {"paints": [[1.0, 1.0, 1.0], [0.96, 0.96, 0.94], [0.09, 0.14, 0.30], [1.0, 0.99, 0.95], [0.55, 0.08, 0.08], [0.98, 0.98, 0.98], [0.10, 0.34, 0.36], [0.93, 0.89, 0.80], [0.15, 0.16, 0.18]],
	"accents": [[0.08, 0.13, 0.30], [0.75, 0.70, 0.60], [0.45, 0.08, 0.08], [0.10, 0.28, 0.26]]}


static func boats(root: Node3D, list: Array, level: float) -> void:
	var meshes := {}
	for b: Array in list:
		var kind: String = b[0]
		if not meshes.has(kind):
			if not ResourceLoader.exists(BOATS % kind):
				continue
			var scene: Node = (load(BOATS % kind) as PackedScene).instantiate()
			var two: Array = [null, null]
			for n: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				two[1 if String(n.name).ends_with("_near") else 0] = n.mesh
			scene.free()
			meshes[kind] = two
		for k in 2:
			var m: Mesh = meshes[kind][k]
			if m == null:
				continue
			var mi: MeshInstance3D = Marks._boat(m, [b[1], b[2], b[3], b[4]], (meshes[kind][0] as Mesh).get_aabb().size.x, PAINT)
			mi.position.y = level
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 700.0 if k == 0 else 60.0
			root.add_child(mi)


## [x, z, yaw, long, wide]
static func jetties(g: Kit.Geo, list: Array, level: float) -> void:
	for j: Array in list:
		g.at = Transform3D(Basis(UP, float(j[2])), Vector3(j[0], level, j[1]))
		var long: float = j[3]
		var w: float = j[4]
		g.look(Kit.WOOD, Color(0.36, 0.29, 0.21), 0.5, 0.0, 0.14)
		g.quad(Vector3(-w * 0.5, 0.95, long), Vector3(w * -0.5, 0.95, 0), Vector3(w * 0.5, 0.95, 0), Vector3(w * 0.5, 0.95, long), Vector2(0, long), Vector2(0, 0), Vector2(w, 0), Vector2(w, long))
		for e: float in [-1.0, 1.0]:
			g.face(Vector3(e * w * 0.5, 0.65, long * 0.5 * (1.0 + e)), Vector3(0, 0, -e * long), Vector3(0, 0.3, 0))
			g.look(Kit.WOOD, Color(0.2, 0.16, 0.12), 0.8, 0.0, 0.3)
			for k in range(0, int(long / 6.0) + 1):
				g.cyl(Vector3(e * w * 0.5, -4.0, k * 6.0), 0.17, 0.15, 5.7, 6)
			g.look(Kit.STEEL, Color(0.75, 0.76, 0.76), 0.2)
			for k in range(1, int(long / 12.0) + 1):        # posts with water and power, a little light on each
				g.box(Vector3(e * w * 0.38, 0.95, k * 12.0), Vector3(0.22, 1.0, 0.22))
			g.look(Kit.WOOD, Color(0.36, 0.29, 0.21), 0.5, 0.0, 0.14)
		g.look(Kit.LAMP, Color(1.0, 0.85, 0.6), 0.0, 3.0, 0.05)
		for k in range(1, int(long / 12.0) + 1):
			g.box(Vector3((1 if k % 2 else -1) * w * 0.38, 1.95, k * 12.0), Vector3(0.2, 0.14, 0.2))


## The breakwater: blocks of stone with a way on top, a green light on its head.
static func mole(g: Kit.Geo, m: Dictionary, lights: Kit.Lights) -> void:
	g.at = Transform3D.IDENTITY
	var pts: Array = m.pts
	var y: float = m.y
	var low: float = m.low
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in pts.size() - 1:
		var a := Vector3(pts[i][0], y, pts[i][1])
		var b := Vector3(pts[i + 1][0], y, pts[i + 1][1])
		var d := (b - a).normalized()
		var x := UP.cross(d)
		var l := a.distance_to(b)
		var bas := Basis(x, UP, d)
		g.look(Kit.STONE, Color(0.52, 0.48, 0.41), 0.5)
		g.box((a + b) * 0.5 + UP * (low - y), Vector3(6.0, y - low, l + 5.6), bas)
		g.box((a + b) * 0.5 + x * 2.4, Vector3(0.9, 1.2, l + 5.6), bas)
		# rocks along both feet
		for k in int(l / 1.7):
			for e: float in [-1.0, 1.0]:
				var p := a + d * (k * 1.7 + rng.randf()) + x * e * (3.4 + rng.randf() * 3.2)
				var s := rng.randf_range(1.3, 2.6)
				g.look(Kit.STONE, Color(0.40, 0.37, 0.32) * rng.randf_range(0.7, 1.2), 0.8)
				g.box(Vector3(p.x, y - 3.4 - (p - a).dot(x * e) * 0.22 + rng.randf(), p.z), Vector3(s, s * 0.9, s * 1.1),
					Basis.from_euler(Vector3(rng.randf() - 0.5, rng.randf() * TAU, rng.randf() - 0.5)), 0)
	var h := Vector3(pts[-1][0], y, pts[-1][1])
	light_house(g, h, Kit.lin(0x1f7a4c), lights, Color(0.1, 1.0, 0.45))


static func light_house(g: Kit.Geo, h: Vector3, band: Color, lights: Kit.Lights, glow: Color) -> void:
	g.look(Kit.STONE, Color(0.6, 0.57, 0.5), 0.4)
	g.cyl(h, 5.0, 4.6, 1.4, 14)
	g.look(Kit.PLASTER, Color(0.82, 0.81, 0.77), 0.4)
	g.cyl(h + UP * 1.4, 1.5, 1.2, 4.2, 14, false)
	g.look(Kit.PLASTER, band, 0.3)
	g.cyl(h + UP * 5.6, 1.2, 1.05, 2.4, 14, false)
	g.look(Kit.PLASTER, Color(0.82, 0.81, 0.77), 0.4)
	g.cyl(h + UP * 8.0, 1.05, 0.95, 1.6, 14, false)
	g.look(Kit.STEEL, Color(0.75, 0.75, 0.73), 0.2)
	g.cyl(h + UP * 9.6, 1.6, 1.6, 0.2, 14)
	g.look(Kit.GLASS, Color(0.4, 0.42, 0.42), 0.0, 0.0, 0.7, 0.0)
	g.cyl(h + UP * 9.8, 0.75, 0.75, 1.3, 10, false)
	g.look(Kit.STEEL, band, 0.2)
	g.lathe(h + UP * 11.1, PackedVector2Array([Vector2(1.0, 0), Vector2(0.55, 0.5), Vector2(0.02, 0.8)]), 12)
	lights.add(h + UP * 10.5, 2.2, glow, 3.0, 1, 0.0, 0.004)


## A baroque church: nave under tiles, a dome on its drum, a bell tower, steps before the door (+z).
static func church(g: Kit.Geo, c: Dictionary, lights: Kit.Lights) -> void:
	g.at = Transform3D(Basis(UP, float(c.yaw)), Vector3(c.x, c.y, c.z))
	var foot := float(c.low) - float(c.y) - 1.0
	var wall := Kit.lin(0xefd9a8)
	var trim := Kit.lin(0xf6efe0)
	var tile := Kit.lin(0xb5633f)
	var h := 13.0
	g.look(Kit.PLASTER, wall, 0.45)
	g.box(Vector3(0, foot, 0), Vector3(12.0, h - foot, 34.0))
	for e: float in [-1.0, 1.0]:
		g.look(Kit.WINDOWS, wall, 0.45, 1.0, 5.6, 7.5)
		g.box(Vector3(e * 8.0, foot, -1.0), Vector3(4.2, 7.5 - foot, 26.0))
		g.look(Kit.TILES, tile, 0.4)
		g.face(Vector3(e * 10.4, 7.3, -1.0 + e * 13.3), Vector3(0, 0, -e * 26.6), Vector3(-e * 4.4, 2.6, 0))
		# the gable roof
		g.face(Vector3(e * 6.5, h - 0.2, e * 17.2), Vector3(0, 0, -e * 34.4), Vector3(-e * 6.5, 3.6, 0))
	# the front: two storeys with pilasters, a pediment, the door, a round window
	g.look(Kit.PLASTER, trim, 0.35)
	for z: float in [17.1, -17.1]:
		var s := signf(z)
		g.quad(Vector3(-6.4 * s, h, z), Vector3(0, h + 4.6, z), Vector3(0, h + 4.6, z), Vector3(6.4 * s, h, z), Vector2(0, 0), Vector2(6.4, 4.6), Vector2(6.4, 4.6), Vector2(12.8, 0))
	g.box(Vector3(0, h - 0.6, 17.2), Vector3(13.2, 0.8, 0.9), Basis.IDENTITY, 0)
	g.box(Vector3(0, 7.2, 17.2), Vector3(12.8, 0.6, 0.7), Basis.IDENTITY, 0)
	for x: float in [-5.8, -2.9, 2.9, 5.8]:
		g.box(Vector3(x, 0, 17.15), Vector3(0.9, h, 0.5))
	g.look(Kit.STONE, Color(0.5, 0.46, 0.4), 0.3)
	g.box(Vector3(0, foot, 19.4), Vector3(9.0, -foot + 0.15, 5.0))
	g.box(Vector3(0, foot, 18.6), Vector3(7.4, -foot + 0.45, 3.4))
	g.look(Kit.WOOD, Color(0.12, 0.07, 0.04), 0.3, 0.0, 0.25)
	g.face(Vector3(-1.35, 0.45, 17.12), Vector3(2.7, 0, 0), Vector3(0, 4.4, 0))
	g.look(Kit.GLASS, Color(0.5, 0.45, 0.35), 0.0, 0.9, 0.6, 0.9)
	g.lathe(Vector3(0, 10.0, 17.05), PackedVector2Array([Vector2(1.4, 0.0), Vector2(1.4, 0.18), Vector2(0.01, 0.2)]), 18, Basis(Vector3.RIGHT, PI / 2.0))
	# the dome
	g.look(Kit.WINDOWS, trim, 0.4, 1.0, 2.36, 5.0)
	g.lathe(Vector3(0, h + 0.5, -8.0), PackedVector2Array([Vector2(6.0, 0), Vector2(6.0, 5.0)]), 16)
	g.look(Kit.PLASTER, trim, 0.4)
	g.lathe(Vector3(0, h + 5.5, -8.0), PackedVector2Array([Vector2(6.0, 0), Vector2(6.5, 0.3), Vector2(6.5, 0.7)]), 20)
	var dome := PackedVector2Array()
	for k in 9:
		var a := k / 8.0 * PI * 0.47
		dome.append(Vector2(cos(a) * 6.2, 0.7 + sin(a) * 6.6))
	g.look(Kit.TILES, Kit.lin(0x3f7f78), 0.3)
	g.lathe(Vector3(0, h + 5.5, -8.0), dome, 24)
	g.look(Kit.PLASTER, trim, 0.3)
	g.lathe(Vector3(0, h + 12.6, -8.0), PackedVector2Array([Vector2(1.0, 0), Vector2(1.0, 2.2), Vector2(1.25, 2.4), Vector2(0.6, 3.1), Vector2(0.02, 3.6)]), 12)
	g.look(Kit.STEEL, Color(0.5, 0.38, 0.12), 0.1)
	g.box(Vector3(0, h + 16.0, -8.0), Vector3(0.12, 2.0, 0.12))
	g.box(Vector3(0, h + 17.1, -8.0), Vector3(0.9, 0.12, 0.12))
	# the bell tower
	g.look(Kit.PLASTER, wall, 0.5)
	var tx := 10.4
	g.box(Vector3(tx, foot, 13.4), Vector3(5.6, 20.0 - foot, 5.6))
	g.look(Kit.PLASTER, trim, 0.4)
	for y: float in [9.0, 19.6, 26.6]:
		g.box(Vector3(tx, y, 13.4), Vector3(6.3, 0.6, 6.3), Basis.IDENTITY, 0)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			g.box(Vector3(tx + x * 2.0, 20.2, 13.4 + z * 2.0), Vector3(1.5, 6.4, 1.5))
	g.box(Vector3(tx, 25.2, 13.4), Vector3(5.4, 1.4, 5.4), Basis.IDENTITY, 0)
	g.look(Kit.STEEL, Color(0.30, 0.22, 0.08), 0.2)
	g.lathe(Vector3(tx, 22.4, 13.4), PackedVector2Array([Vector2(0.95, 0), Vector2(0.75, 0.5), Vector2(0.5, 1.3), Vector2(0.05, 1.7)]), 12)
	g.look(Kit.TILES, Kit.lin(0x3f7f78), 0.3)
	g.lathe(Vector3(tx, 27.2, 13.4), PackedVector2Array([Vector2(2.9, 0), Vector2(2.7, 1.4), Vector2(1.6, 3.0), Vector2(0.5, 3.9), Vector2(0.03, 5.2)]), 8)
	g.look(Kit.LAMP, Color(1.0, 0.92, 0.75), 0.0, 1.2, 0.6)
	g.lathe(Vector3(tx, 16.4, 16.24), PackedVector2Array([Vector2(1.05, 0.0), Vector2(0.01, 0.02)]), 20, Basis(Vector3.RIGHT, PI / 2.0))
	lights.add(g.at * Vector3(0, 3.0, 21.0), 4.0, Color(1.0, 0.72, 0.4), 0.5)


## The planner builds the hotel's body (7 storeys, a mansard roof): here its name, cupolas, flags, the canopy over the door.
static func hotel(g: Kit.Geo, c: Dictionary, lights: Kit.Lights) -> void:
	g.at = Transform3D(Basis(UP, float(c.yaw)), Vector3(c.x, c.y, c.z))
	var h := 25.4
	var trim := Kit.lin(0xf6efe0)
	for e: float in [-1.0, 1.0]:
		g.look(Kit.WINDOWS, trim, 0.3, 1.0, 2.6, 3.6)
		g.lathe(Vector3(e * 30.0, 8.0, 8.4), PackedVector2Array([Vector2(3.4, 0), Vector2(3.4, h - 5.0)]), 14)
		g.look(Kit.PLASTER, trim, 0.2)
		g.lathe(Vector3(e * 30.0, h + 3.0, 8.4), PackedVector2Array([Vector2(3.4, 0), Vector2(3.9, 0.3), Vector2(3.9, 0.7)]), 14)
		g.look(Kit.TILES, Kit.lin(0x5b6a70), 0.3)
		g.lathe(Vector3(e * 30.0, h + 3.7, 8.4), PackedVector2Array([Vector2(3.6, 0), Vector2(3.3, 1.6), Vector2(2.2, 3.2), Vector2(0.7, 4.2), Vector2(0.03, 6.4)]), 14)
	g.look(Kit.SIGN, Color.WHITE, 0.0, 3.0, 0.3)
	g.sign(Vector3(-11.0, h + 1.6, 9.4), Vector3(22.0, 0, 0), Vector3(0, 5.5, 0), 1, 12)
	g.look(Kit.STEEL, Color(0.1, 0.1, 0.1), 0.0)
	g.face(Vector3(11.0, h + 1.6, 9.3), Vector3(-22.0, 0, 0), Vector3(0, 5.5, 0))
	g.look(Kit.CLOTH, Kit.lin(0x7d1f2a), 0.1, 0.25, 100.0)
	g.box(Vector3(0, 3.6, 12.6), Vector3(7.0, 0.5, 5.2), Basis.IDENTITY, 0)
	g.look(Kit.CHROME, Color(0.7, 0.55, 0.25), 0.0)
	for x: float in [-3.2, 3.2]:
		g.beam(Vector3(x, -1.0, 15.0), Vector3(x, 3.6, 15.0), 0.12, 0.12)
	g.look(Kit.LAMP, Color(1.0, 0.8, 0.5), 0.0, 2.5, 0.1)
	g.box(Vector3(0, 3.5, 12.6), Vector3(6.0, 0.08, 4.2), Basis.IDENTITY, 0)
	for k in 9:
		lights.add(g.at * Vector3(-28.0 + k * 7.0, 1.0, 11.2), 1.6, Color(1.0, 0.7, 0.4), 0.7)


## A lamp of the promenade: an iron post with two globes.
static func lantern() -> Kit.Geo:
	var g := Kit.Geo.new()
	g.look(Kit.STEEL, Color(0.03, 0.07, 0.06), 0.2)
	g.lathe(Vector3(0, -0.2, 0), PackedVector2Array([Vector2(0.24, 0), Vector2(0.24, 0.5), Vector2(0.10, 0.9), Vector2(0.06, 4.1)]), 8)
	g.beam(Vector3(-0.55, 3.9, 0), Vector3(0.55, 3.9, 0), 0.05, 0.05)
	g.look(Kit.LAMP, Color(1.0, 0.84, 0.62), 0.0, 5.0, 0.10)
	for e: float in [-0.55, 0.55]:
		g.lathe(Vector3(e, 3.95, 0), PackedVector2Array([Vector2(0.05, 0), Vector2(0.2, 0.12), Vector2(0.2, 0.28), Vector2(0.02, 0.42)]), 8)
	return g


static func bench() -> Kit.Geo:
	var g := Kit.Geo.new()
	g.look(Kit.WOOD, Color(0.33, 0.2, 0.1), 0.3, 0.0, 0.1)
	g.box(Vector3(0, 0.42, 0), Vector3(1.8, 0.05, 0.45), Basis.IDENTITY, 0)
	g.box(Vector3(0, 0.55, -0.27), Vector3(1.8, 0.36, 0.05), Basis.IDENTITY, 0)
	g.look(Kit.STEEL, Color(0.03, 0.07, 0.06), 0.2)
	for e: float in [-0.75, 0.75]:
		g.box(Vector3(e, -0.2, 0), Vector3(0.07, 0.62, 0.42))
		g.box(Vector3(e, 0.4, -0.25), Vector3(0.07, 0.5, 0.06))
	return g


## A tub of terracotta with a small palm (crossed fans of leaves).
static func tub() -> Kit.Geo:
	var g := Kit.Geo.new()
	g.look(Kit.PLASTER, Kit.lin(0xb0603c), 0.4)
	g.lathe(Vector3(0, -0.1, 0), PackedVector2Array([Vector2(0.42, 0), Vector2(0.55, 0.75), Vector2(0.62, 0.8), Vector2(0.62, 0.95), Vector2(0.5, 0.95), Vector2(0.02, 0.85)]), 10)
	g.look(Kit.WOOD, Color(0.2, 0.14, 0.08), 0.6, 0.0, 0.1)
	g.cyl(Vector3(0, 0.8, 0), 0.12, 0.08, 1.3, 6, false)
	g.look(Kit.STEEL, Color(0.07, 0.16, 0.05), 0.0)
	for k in 13:
		var a := TAU * k / 13.0 + 0.2 * (k % 3)
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * 0.10
		var p: Array[Vector3] = [Vector3(0, 2.05, 0), d * 0.55 + UP * (2.6 + 0.12 * (k % 3)), d * 1.15 + UP * (2.35 + 0.1 * (k % 4)), d * 1.5 + UP * 1.75]
		for q in 3:
			var s0: Vector3 = side * [0.35, 1.0, 0.8][q]
			var s1: Vector3 = side * [1.0, 0.8, 0.05][q]
			g.quad(p[q] - s0, p[q + 1] - s1, p[q + 1] + s1, p[q] + s0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
			g.quad(p[q] + s0, p[q + 1] + s1, p[q + 1] - s1, p[q] - s0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
	return g


static func promenade(root: Node3D, d: Dictionary, light: String, lights: Kit.Lights) -> void:
	var by := {"lamp": Kit.Many.new(), "bench": Kit.Many.new(), "tub": Kit.Many.new()}
	for l: Array in d.get("lamps", []):
		by.lamp.put(Transform3D(Basis(UP, float(l[3])), Vector3(l[0], l[2], l[1])))
		if light != "day":
			lights.add(Vector3(l[0], float(l[2]) + 4.1, l[1]), 1.5, Color(1.0, 0.76, 0.46), 1.0)
	for l: Array in d.get("props", []):
		if by.has(l[0]):
			by[l[0]].put(Transform3D(Basis(UP, float(l[4])), Vector3(l[1], l[3], l[2])))
	for k: String in by:
		if by[k].count() > 0:
			var m: ArrayMesh = {"lamp": lantern, "bench": bench, "tub": tub}[k].call().mesh(light)
			root.add_child(by[k].node("prom_" + k, m, k == "tub", {"lamp": 450.0, "bench": 180.0, "tub": 260.0}[k]))


## The pier: x, z, y (deck), yaw (+z out to sea), long, half, level
static func pier(root: Node3D, p: Dictionary, site: Site, light: String, lights: Kit.Lights) -> void:
	var g := Kit.Geo.new()
	g.at = Transform3D(Basis(UP, float(p.yaw)), Vector3(p.x, p.y, p.z))
	var long: float = p.long
	var half: float = p.half
	var end := 17.0
	var deck := Color(0.46, 0.38, 0.29)
	var iron := Color(0.72, 0.74, 0.73)
	var deep := func(x: float, z: float) -> float:
		var q := g.at * Vector3(x, 0, z)
		return site.height(q.x, q.z) - q.y - 1.5
	g.look(Kit.WOOD, deck, 0.4, 0.0, 0.15)
	var body := long - end
	for k in int(body / 12.0) + 1:
		var z0 := k * 12.0
		var z1 := minf(z0 + 12.0, body)
		if z1 - z0 < 0.1:
			break
		g.quad(Vector3(-half, 0, z1), Vector3(-half, 0, z0), Vector3(half, 0, z0), Vector3(half, 0, z1), Vector2(0, z1), Vector2(0, z0), Vector2(half * 2, z0), Vector2(half * 2, z1))
	g.look(Kit.WOOD, deck * 0.55, 0.7, 0.0, 0.3)
	for e: float in [-1.0, 1.0]:
		g.face(Vector3(e * half, -0.7, body * 0.5 * (1.0 + e)), Vector3(0, 0, -e * body), Vector3(0, 0.7, 0))
	g.quad(Vector3(half, -0.7, body), Vector3(half, -0.7, 0), Vector3(-half, -0.7, 0), Vector3(-half, -0.7, body), Vector2(0, 0), Vector2(0, 9), Vector2(9, 9), Vector2(9, 0))
	for k in int(body / 9.0) + 1:
		var z := k * 9.0 + 1.0
		for x: float in [-half + 0.5, 0.0, half - 0.5]:
			var d: float = deep.call(x, z)
			if d < -1.0:
				g.look(Kit.WOOD, Color(0.17, 0.14, 0.11), 0.9, 0.0, 0.4)
				g.cyl(Vector3(x, d, z), 0.24, 0.22, -d - 0.6, 7, false)
		var low: float = deep.call(0.0, z)
		if low < -3.0:
			g.beam(Vector3(-half + 0.5, -0.9, z), Vector3(half - 0.5, maxf(low * 0.7, -4.6), z), 0.14, 0.14)
			g.beam(Vector3(half - 0.5, -0.9, z), Vector3(-half + 0.5, maxf(low * 0.7, -4.6), z), 0.14, 0.14)
			g.box(Vector3(0, -1.0, z), Vector3(half * 2.0, 0.32, 0.3), Basis.IDENTITY, 0)
	# railings with their posts and lamps
	g.look(Kit.STEEL, iron, 0.4)
	for e: float in [-1.0, 1.0]:
		for y: float in [0.45, 0.75, 1.08]:
			g.box(Vector3(e * (half - 0.1), y, body * 0.5), Vector3(0.05, 0.05, body), Basis.IDENTITY, 0)
		for k in int(body / 2.4) + 1:
			g.box(Vector3(e * (half - 0.1), 0, k * 2.4), Vector3(0.07, 1.1, 0.07))
	for k in range(1, int(body / 18.0) + 1):
		for e: float in [-1.0, 1.0]:
			g.look(Kit.STEEL, Color(0.05, 0.16, 0.22), 0.2)
			g.cyl(Vector3(e * (half - 0.25), 0, k * 18.0), 0.08, 0.05, 4.4, 6, false)
			g.look(Kit.LAMP, Color(1.0, 0.92, 0.78), 0.0, 4.0, 0.12)
			g.lathe(Vector3(e * (half - 0.25), 4.4, k * 18.0), PackedVector2Array([Vector2(0.06, 0), Vector2(0.24, 0.16), Vector2(0.24, 0.34), Vector2(0.02, 0.5)]), 8)
			if light != "day":
				lights.add(g.at * Vector3(e * (half - 0.25), 4.7, k * 18.0), 1.4, Color(1.0, 0.8, 0.5), 1.0)
	# kiosks on the way
	for k in 4:
		var z := body * (0.24 + k * 0.17)
		var c: Color = Kit.lin([0x3f8fa8, 0xd8605a, 0xe8b64a, 0x5aa07a][k])
		g.look(Kit.WOOD, c, 0.25, 0.0, 0.18)
		g.box(Vector3((-1.0 if k % 2 else 1.0) * (half - 1.6), 0, z), Vector3(2.4, 2.7, 4.6))
		g.look(Kit.CLOTH, c, 0.1, 0.0, 0.5)
		var e := 1.0 if k % 2 else -1.0
		var x0 := (-1.0 if k % 2 else 1.0) * (half - 1.6) + e * 1.2
		g.face(Vector3(x0 + e * 1.3, 2.0, z + e * 2.3), Vector3(0, 0, -e * 4.6), Vector3(-e * 1.3, 0.6, 0), true)
		g.look(Kit.STEEL, Color(0.92, 0.92, 0.9), 0.2)
		g.box(Vector3((-1.0 if k % 2 else 1.0) * (half - 1.6), 2.7, z), Vector3(2.8, 0.16, 5.0), Basis.IDENTITY, 0)
		g.look(Kit.SIGN, Color.WHITE, 0.0, 0.6, 0.1)
		g.sign(Vector3(x0 + e * 0.03, 0.9, z + e * 1.2), Vector3(0, 0, -e * 2.4), Vector3(0, 1.2, 0), 0, [9, 1, 13, 14][k])
	# the gate at the shore
	g.look(Kit.WOOD, Color(0.85, 0.85, 0.82), 0.2, 0.0, 0.3)
	for e: float in [-1.0, 1.0]:
		g.box(Vector3(e * (half + 0.6), -4.0, 1.0), Vector3(2.0, 11.0, 2.0))
		g.look(Kit.TILES, Kit.lin(0x3b7f8c), 0.2)
		g.lathe(Vector3(e * (half + 0.6), 7.0, 1.0), PackedVector2Array([Vector2(1.7, 0), Vector2(1.3, 1.2), Vector2(0.4, 2.2), Vector2(0.03, 3.6)]), 8)
		g.look(Kit.WOOD, Color(0.85, 0.85, 0.82), 0.2, 0.0, 0.3)
	g.box(Vector3(0, 5.0, 1.0), Vector3(half * 2.0, 2.6, 0.5), Basis.IDENTITY, 0)
	g.look(Kit.SIGN, Color.WHITE, 0.0, 2.0, 0.5)
	g.sign(Vector3(half - 0.4, 5.1, 0.72), Vector3(-half * 2 + 0.8, 0, 0), Vector3(0, 2.4, 0), 1, 15)
	g.sign(Vector3(-half + 0.4, 5.1, 1.28), Vector3(half * 2 - 0.8, 0, 0), Vector3(0, 2.4, 0), 1, 15)
	# the pavilion at the end, on a round platform of its own
	var o := Vector3(0, 0, long)
	g.look(Kit.WOOD, deck, 0.4, 0.0, 0.15)
	g.lathe(o, PackedVector2Array([Vector2(end, -0.7), Vector2(end, 0.0), Vector2(0.01, 0.01)]), 24)
	for k in 16:
		var a := TAU * k / 16.0
		var q := Vector3(cos(a) * (end - 0.8), 0, sin(a) * (end - 0.8))
		var d: float = deep.call(q.x, o.z + q.z)
		g.look(Kit.WOOD, Color(0.17, 0.14, 0.11), 0.9, 0.0, 0.4)
		if d < -1.0:
			g.cyl(o + q + UP * d, 0.28, 0.26, -d - 0.6, 7, false)
		var q2 := q * 1.02
		var a2 := TAU * (k + 1) / 16.0
		var q3 := Vector3(cos(a2) * (end - 0.8), 0, sin(a2) * (end - 0.8)) * 1.02
		g.look(Kit.STEEL, iron, 0.4)
		if k != 11 and k != 12:
			g.beam(o + q2 + UP * 1.08, o + q3 + UP * 1.08, 0.06, 0.06)
			g.beam(o + q2 + UP * 0.6, o + q3 + UP * 0.6, 0.05, 0.05)
		g.box(o + q2, Vector3(0.09, 1.1, 0.09))
	var white := Color(0.82, 0.82, 0.79)
	g.look(Kit.WINDOWS, white, 0.3, 1.0, 2.6, 4.6)
	g.lathe(o, PackedVector2Array([Vector2(9.6, 0), Vector2(9.6, 4.6)]), 12)
	g.look(Kit.STEEL, white, 0.2)
	g.lathe(o + UP * 4.4, PackedVector2Array([Vector2(12.2, 0), Vector2(12.2, 0.25)]), 12)
	g.look(Kit.SHEET, Kit.lin(0x3b7f8c), 0.35)
	g.lathe(o + UP * 4.65, PackedVector2Array([Vector2(12.2, 0), Vector2(6.0, 2.4)]), 12)
	g.look(Kit.WINDOWS, white, 0.2, 1.0, 1.6, 2.4)
	g.lathe(o + UP * 7.0, PackedVector2Array([Vector2(5.4, 0), Vector2(5.4, 2.4)]), 12)
	g.look(Kit.SHEET, Kit.lin(0x3b7f8c), 0.35)
	g.lathe(o + UP * 9.4, PackedVector2Array([Vector2(6.3, 0), Vector2(5.4, 1.6), Vector2(3.4, 3.2), Vector2(1.0, 4.4), Vector2(0.05, 6.6)]), 12)
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		g.look(Kit.STEEL, white, 0.2)
		g.cyl(o + Vector3(cos(a) * 11.6, 0, sin(a) * 11.6), 0.12, 0.12, 4.5, 6, false)
	for k in 24:
		var a := TAU * k / 24.0
		if light != "day":
			lights.add(g.at * (o + Vector3(cos(a) * 12.2, 4.7, sin(a) * 12.2)), 0.7, Color(1.0, 0.8, 0.5), 1.0)
	g.look(Kit.STEEL, Color(0.7, 0.1, 0.1), 0.0)
	g.beam(o + UP * 15.6, o + UP * 20.0, 0.08, 0.08)
	g.face(o + UP * 18.6, Vector3(2.2, 0, 0), UP * 1.3, true)
	root.add_child(g.node("pier", light))
