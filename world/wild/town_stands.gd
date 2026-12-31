## town_stands.gd (v8.3): what belongs to motor racing: grandstands (a small wooden one, scaffolding, steel, the giants of a speedway),
## the pit building, the control tower, the scoring pylon, big screens. Where: town.json "stands", "pits", "tower", "pylon", "screens".
## ------------------------------------------------------------------
## A stand is made of bays of BAY m, the same mesh side by side (a MultiMesh a stand), in the frame x along the road, z away from it,
## y = 0 the floor of the first row. seats() says where people sit (town_life.gd).
extends RefCounted

const Kit = preload("res://world/wild/town_kit.gd")
const BAY := 6.0
## rows, rise, depth of a row (m), z of the first row
const KINDS := {
	"wood": {"rows": 5, "rise": 0.36, "row": 0.85},
	"scaffold": {"rows": 11, "rise": 0.42, "row": 0.8},
	"steel": {"rows": 20, "rise": 0.46, "row": 0.82},
	"giant": {"rows": 26, "rise": 0.42, "row": 0.84},
}
const SEAT := [0x1d4f9e, 0xb3202a, 0x2a7a4c, 0xd9d9d4, 0xd88a18]
const CONC := Color(0.42, 0.41, 0.39)
const DARK := Color(0.05, 0.055, 0.065)


static func build(root: Node3D, d: Dictionary, light: String) -> Dictionary:
	var stats := {"bays": 0}
	var meshes := {}
	var k := 0
	for s: Dictionary in d.get("stands", []):
		var tint := int(s.get("tint", 0))
		var key := "%s%d" % [s.kind, tint]
		if not meshes.has(key):
			meshes[key] = [bay(s.kind, tint).mesh(light), end(s.kind, false).mesh(light), end(s.kind, true).mesh(light)]
		var at := frame(s)
		var many := Kit.Many.new()
		for i in int(s.n):
			many.put(at * Transform3D(Basis.IDENTITY, Vector3((i + 0.5 - int(s.n) * 0.5) * BAY, 0, 0)))
		root.add_child(many.node("stand_%d" % k, meshes[key][0], true, 0.0, null, 45.0))
		for e in 2:
			var mi := MeshInstance3D.new()
			mi.name = "stand_%d_%d" % [k, e]
			mi.mesh = meshes[key][1 + e]
			mi.transform = at * Transform3D(Basis.IDENTITY, Vector3((e - 0.5) * int(s.n) * BAY, 0, 0))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		stats.bays += int(s.n)
		k += 1
	var g := Kit.Geo.new()
	if d.has("pits"):
		_pits(g, d.pits)
	if d.has("tower"):
		_tower(g, d.tower)
	if d.has("pylon"):
		_pylon(g, d.pylon)
	for s: Array in d.get("screens", []):
		_screen(g, s)
	if not g.empty():
		root.add_child(g.node("race_buildings", light))
	return stats


static func frame(s: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(s.yaw)), Vector3(s.x, s.y, s.z))


## Where people sit: seats of the decks one can come near to.
static func seats(d: Dictionary) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for s: Dictionary in d.get("stands", []):
		var at := frame(s)
		var k: Dictionary = KINDS[s.kind]
		for b in int(s.n):
			for r in int(k.rows):
				if s.kind == "giant" and r % 8 == 7:
					continue
				for i in 11:
					if i == 0 and b % 2 == 0:
						continue
					out.append(at * Transform3D(Basis.IDENTITY, Vector3((b - int(s.n) * 0.5) * BAY + 0.25 + i * 0.52, r * float(k.rise) + 0.44, r * float(k.row) + 0.5)))
	return out


static func _rows(g: Kit.Geo, rows: int, rise: float, row: float, y: float, z: float, seat: Color, printed := false, w := BAY, wood := false) -> void:
	var x := Vector3(w, 0, 0)
	var h := Vector3(-w * 0.5, 0, 0)
	for r in rows:
		var o := Vector3(0, y + r * rise, z + r * row)
		if wood:
			g.look(Kit.WOOD, Color(0.36, 0.25, 0.15), 0.5, 0.0, 0.15)
			g.face(o + h + Vector3(0, 0, row), x, Vector3(0, 0, -row))
			g.box(o + Vector3(0, 0.40, 0.42), Vector3(w, 0.045, 0.34))
			g.face(o - h, -x, Vector3(0, -rise, 0) * -1.0)
			continue
		g.look(Kit.CONCRETE, CONC, 0.4)
		g.face(o + h + Vector3(0, 0, row), x, Vector3(0, 0, -row))
		if r > 0:
			g.face(o - h - Vector3(0, rise, 0), -x, Vector3(0, rise, 0))
		if printed:
			g.look(Kit.PEOPLE, seat, 0.0, 0.0, 0.9)
			g.quad(o - h + Vector3(0, 0.1, 0.42), o - h + Vector3(0, 1.02, 0.42), o + h + Vector3(0, 1.02, 0.42), o + h + Vector3(0, 0.1, 0.42),
				Vector2(r * 17.0, 0), Vector2(r * 17.0, 1), Vector2(r * 17.0 + w, 1), Vector2(r * 17.0 + w, 0))
		else:
			g.look(Kit.SEATS, seat, 0.0)
			g.quad(o - h + Vector3(0, 0.12, 0.5), o - h + Vector3(0, 0.82, 0.62), o + h + Vector3(0, 0.82, 0.62), o + h + Vector3(0, 0.12, 0.5),
				Vector2(0, 0), Vector2(0, 1), Vector2(w, 1), Vector2(w, 0))


static func bay(kind: String, tint: int) -> Kit.Geo:
	var g := Kit.Geo.new()
	var k: Dictionary = KINDS[kind]
	var rows: int = k.rows
	var high: float = rows * float(k.rise)
	var deep: float = rows * float(k.row)
	var seat := Kit.lin(SEAT[tint % SEAT.size()])
	var w := Vector3(BAY, 0, 0)
	var l := Vector3(-BAY * 0.5, 0, 0)
	var steel := Color(0.55, 0.56, 0.57)
	_rows(g, rows, k.rise, k.row, 0.0, 0.0, seat, false, BAY, kind == "wood")
	match kind:
		"wood":
			var paint := Color(0.62, 0.62, 0.57)
			var green := Color(0.035, 0.12, 0.065)
			g.look(Kit.WOOD, green, 0.35, 0.0, 0.16)
			g.face(-l + Vector3(0, -3.0, -0.4), -w, Vector3(0, 3.75, 0))
			g.face(l + Vector3(0, -3.0, deep + 0.02), w, Vector3(0, high + 3.0 + 1.9, 0), true)
			g.look(Kit.WOOD, paint, 0.3, 0.0, 0.2)
			g.box(Vector3(0, 0.75, -0.4), Vector3(BAY, 0.09, 0.14))
			for q: float in [-0.35, deep]:
				var top := high + 2.95 - (deep - q) * -0.12 - 0.3
				g.beam(Vector3(l.x, -3.0, q), Vector3(l.x, top, q), 0.16, 0.16)
				g.beam(Vector3(l.x + 0.08, top - 0.75, q), Vector3(l.x + 0.75, top - 0.05, q), 0.09, 0.09)
				g.beam(Vector3(-l.x - 0.08, top - 0.75, q), Vector3(-l.x - 0.75, top - 0.05, q), 0.09, 0.09)
			# the roof, falling to the back, with a painted board along its front
			var f := Vector3(0, high + 3.15 + 0.5, -1.3)
			var b := Vector3(0, high + 2.75, deep + 0.6)
			g.look(Kit.SHEET, Kit.lin(0x5d3a2c), 0.6)
			g.face(b + l, w, f - b)
			g.look(Kit.WOOD, paint, 0.4, 0.0, 0.2)
			g.face(f + l - Vector3(0, 0.1, 0), w, b - f)
			g.face(f - l - Vector3(0, 0.42, 0.01), -w, Vector3(0, 0.5, 0))
			g.look(Kit.WOOD, green, 0.3, 0.0, 0.2)
			for i in 8:   # pointed boards hang from it
				var o := f + Vector3(-BAY * 0.5 + i * 0.75, -0.42, -0.02)
				g.quad(o + Vector3(0.7, 0, 0), o + Vector3(0.7, 0.2, 0), o + Vector3(0.05, 0.2, 0), o + Vector3(0.37, -0.28, 0), Vector2(0, 0), Vector2(0, 0.2), Vector2(0.7, 0.2), Vector2(0.4, 0))
		"scaffold":
			g.look(Kit.CLOTH, Color(0.8, 0.8, 0.78), 0.2, 0.0, 100.0)
			g.look(Kit.SIGN, Color.WHITE, 0.2, 0.25, 0.0)
			g.sign(-l + Vector3(0, -0.35, -0.95), -w, Vector3(0, 1.3, 0), 0, 10 + tint)
			g.look(Kit.STEEL, Color(0.09, 0.1, 0.11), 0.4)
			g.face(-l + Vector3(0, -4.0, -0.9), -w, Vector3(0, 3.7, 0))
			# tubes under it: standards every 2 m, ledgers, braces
			g.look(Kit.STEEL, steel, 0.5)
			for q in 5:
				var z := 0.2 + q * deep / 4.2
				g.beam(Vector3(l.x, -5.0, z), Vector3(l.x, z / deep * high - 0.1, z), 0.06, 0.06)
				g.beam(Vector3(0, -5.0, z), Vector3(0, z / deep * high - 0.1, z), 0.06, 0.06)
			g.beam(Vector3(l.x, -3.5, 0.2), Vector3(l.x, high * 0.8, deep), 0.05, 0.05)
			g.beam(Vector3(l.x, -3.5, deep), Vector3(-l.x, high - 0.5, deep), 0.05, 0.05)
			for y: float in [-1.5, 0.4, 2.3]:
				g.beam(Vector3(l.x, y, deep), Vector3(-l.x, y, deep), 0.05, 0.05)
			# cloth down the back, a railing on top of it
			g.look(Kit.STEEL, Color(0.04, 0.085, 0.16), 0.5)
			g.face(l + Vector3(0, -5.0, deep + 0.1), w, Vector3(0, high + 6.1, 0), true)
			g.look(Kit.SIGN, Color.WHITE, 0.2, 0.25, 0.0)
			g.sign(l + Vector3(0.4, high - 1.75, deep + 0.14), Vector3(BAY - 0.8, 0, 0), Vector3(0, 2.6, 0), 0, 3 + tint)
			g.look(Kit.STEEL, steel, 0.4)
			g.beam(Vector3(l.x, high + 1.1, deep + 0.1), Vector3(-l.x, high + 1.1, deep + 0.1), 0.05, 0.05)
		"steel", "giant":
			var giant := kind == "giant"
			g.look(Kit.CONCRETE, CONC, 0.5)
			g.face(-l + Vector3(0, -7.0, -0.9), -w, Vector3(0, 7.9, 0))
			g.face(l + Vector3(0, 0.9, -0.72), w, Vector3(0, 0, -0.18))
			g.look(Kit.SIGN, Color.WHITE, 0.1, 0.5 if giant else 0.3, 0.0)
			g.sign(-l + Vector3(0, -0.75, -0.94), -w, Vector3(0, 1.5, 0), 0, 1 + tint * 3)
			g.look(Kit.CHROME, Color(0.6, 0.6, 0.6), 0.0)
			g.box(Vector3(0, 1.0, -0.8), Vector3(BAY, 0.05, 0.05), Basis.IDENTITY, 11)
			var top := high
			var back := deep
			if giant:
				# suites behind glass over the lower deck, then the upper deck, leaning out over them
				g.look(Kit.CONCRETE, CONC, 0.3)
				g.face(l + Vector3(0, high, deep + 1.6), w, Vector3(0, 0, -1.6))
				g.look(Kit.GLASS, Color(0.5, 0.52, 0.55), 0.0, 1.6, 2.0, 0.8)
				g.face(-l + Vector3(0, high, deep + 1.6), -w, Vector3(0, 3.5, 0))
				g.face(-l + Vector3(0, high + 3.9, deep + 1.6), -w, Vector3(0, 3.4, 0))
				g.look(Kit.STEEL, Color(0.75, 0.76, 0.76), 0.2)
				g.box(Vector3(0, high + 3.5, deep + 1.5), Vector3(BAY, 0.4, 1.0), Basis.IDENTITY, 0)
				g.look(Kit.LAMP, Color(0.55, 0.75, 1.0), 0.0, 3.0, 0.15)
				g.face(-l + Vector3(0, high + 3.62, deep + 0.98), -w, Vector3(0, 0.1, 0))
				var y1 := high + 7.6
				g.look(Kit.CONCRETE, CONC, 0.4)
				g.face(-l + Vector3(0, y1 - 0.5, deep + 0.2), -w, Vector3(0, 1.3, 0))
				g.face(l + Vector3(0, y1 - 0.5, deep + 0.2), w, Vector3(0, 0, 3.0))
				g.look(Kit.SIGN, Color.WHITE, 0.0, 1.2, 0.35)
				g.sign(-l + Vector3(0, y1 - 0.45, deep + 0.15), -w, Vector3(0, 1.2, 0), 0, tint * 5 + 4)
				_rows(g, 24, 0.55, 0.84, y1, deep + 0.6, seat, true)
				top = y1 + 24 * 0.55
				back = deep + 0.6 + 24 * 0.84
			# columns, the wall behind with the lit walk under it
			g.look(Kit.CONCRETE, CONC, 0.5)
			g.face(l + Vector3(0, -7.0, back + 0.3), w, Vector3(0, top + 7.0 - 3.0, 0), true)
			g.look(Kit.GLASS, Color(0.4, 0.42, 0.45), 0.0, 1.0, 1.5, 0.7)
			g.face(l + Vector3(0, top - 3.0, back + 0.32), w, Vector3(0, 2.4, 0))
			g.look(Kit.SHEET, Color(0.5, 0.52, 0.54), 0.3)
			g.face(l + Vector3(0, top - 0.6, back + 0.3), w, Vector3(0, 4.6 if not giant else 6.5, 0), true)
			# the roof: a sheet on girders that reach out from the back
			var ry := top + (4.4 if not giant else 6.4)
			var f := Vector3(0, ry + 1.6, 1.5 if not giant else deep - 4.0)
			var b := Vector3(0, ry - 0.2, back + 1.0)
			g.look(Kit.SHEET, Color(0.72, 0.73, 0.73), 0.35)
			g.face(b + l, w, f - b)
			g.look(Kit.SHEET, Color(0.42, 0.44, 0.47), 0.2)
			g.face(f + l - Vector3(0, 0.12, 0), w, b - f)
			g.look(Kit.STEEL, Color(0.75, 0.76, 0.77), 0.15)
			g.box(f - Vector3(0, 0.55, 0), Vector3(BAY, 0.9, 0.25), Basis.IDENTITY, 0)
			g.look(Kit.STEEL, Color(0.6, 0.62, 0.64), 0.3)
			g.beam(Vector3(l.x, ry - 1.4, back + 0.1), Vector3(l.x, f.y - 0.6, f.z), 0.22, 0.4)
			g.lattice(Vector3(l.x, ry - 0.5, back + 0.1), f + l - Vector3(0, 1.0, 0), 1.5, 2.0, 1)
			if not giant:
				g.beam(Vector3(l.x, -7.0, back * 0.62), Vector3(l.x, b.lerp(f, 0.38).y - 1.0, back * 0.62), 0.34, 0.34)
			g.look(Kit.LAMP, Color(1.0, 0.93, 0.8), 0.0, 3.0, 0.1)
			for q: float in [0.3, 0.65]:
				var p := f.lerp(b, q) - Vector3(0, 0.2, 0)
				g.box(p, Vector3(1.6, 0.1, 0.3), Basis.IDENTITY, 0)
	return g


## The side of a stand (left: x- end), closed down to the ground.
static func end(kind: String, right: bool) -> Kit.Geo:
	var g := Kit.Geo.new()
	var k: Dictionary = KINDS[kind]
	var rows: int = k.rows
	var high: float = rows * float(k.rise)
	var deep: float = rows * float(k.row)
	var x := 0.06 if right else -0.06
	var side := func(pts: PackedVector2Array) -> void:   # a wall through (z, y) points: from y = -7 up
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var o := [Vector3(x, -7.0, a.x), Vector3(x, a.y, a.x), Vector3(x, b.y, b.x), Vector3(x, -7.0, b.x)]
			var u := [Vector2(a.x, -7), Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(b.x, -7)]
			g.quad(o[0], o[1], o[2], o[3], u[0], u[1], u[2], u[3])
			g.quad(o[3], o[2], o[1], o[0], u[3], u[2], u[1], u[0])
	match kind:
		"wood":
			g.look(Kit.WOOD, Color(0.035, 0.12, 0.065), 0.4, 0.0, 0.16)
			side.call(PackedVector2Array([Vector2(-0.4, 0.75), Vector2(deep, high + 1.0)]))
			g.look(Kit.WOOD, Color(0.62, 0.62, 0.57), 0.3, 0.0, 0.2)
			for z: float in [-0.35, deep]:
				g.beam(Vector3(x, -3.0, z), Vector3(x, high + 2.65 + (deep - z) * 0.14, z), 0.16, 0.16)
		"scaffold":
			g.look(Kit.STEEL, Color(0.04, 0.085, 0.16), 0.5)
			side.call(PackedVector2Array([Vector2(-0.9, 0.9), Vector2(deep + 0.1, high + 1.1)]))
		_:
			g.look(Kit.CONCRETE, CONC, 0.55)
			side.call(PackedVector2Array([Vector2(-0.9, 1.0), Vector2(deep, high + 1.0)]))
			if kind == "giant":
				var y1 := high + 7.6
				side.call(PackedVector2Array([Vector2(deep, high + 7.8), Vector2(deep + 0.6 + 24 * 0.84, y1 + 24 * 0.55 + 1.0)]))
				g.look(Kit.SIGN, Color.WHITE, 0.1, 1.0, 0.5)
				if right:
					g.sign(Vector3(x + 0.08, high + 1.0, deep + 17.0), Vector3(0, 0, -14.0), Vector3(0, 7.0, 0), 0, 10)
				else:
					g.sign(Vector3(x - 0.08, high + 1.0, deep + 3.0), Vector3(0, 0, 14.0), Vector3(0, 7.0, 0), 0, 10)
			else:
				g.look(Kit.CHROME, Color(0.6, 0.6, 0.6), 0.0)
				g.beam(Vector3(x, 1.5, -0.8), Vector3(x, high + 1.9, deep), 0.06, 0.06)
	return g


# ---- the pits ------------------------------------------------------------------------------

## p: x, z, y (the lane's level), yaw (z away from the road), n garages of 7 m, lane m from the front of the garages to the barrier
static func _pits(g: Kit.Geo, p: Dictionary) -> void:
	g.at = frame(p)
	var n := int(p.n)
	var w := n * 7.0
	var lane: float = p.lane
	var white := Color(0.68, 0.69, 0.69)
	# the lane, a painted line along it, the wall with the teams' stands
	g.look(Kit.ASPHALT, Color(0.16, 0.16, 0.165), 0.3)
	g.box(Vector3(0, -3.0, -lane * 0.5), Vector3(w + 24.0, 3.04, lane))
	g.look(Kit.STEEL, Color(0.75, 0.75, 0.72), 0.3)
	g.face(Vector3(-w * 0.5 - 6, 0.055, -2.4), Vector3(w + 12, 0, 0), Vector3(0, 0, -0.15))
	g.face(Vector3(-w * 0.5 - 6, 0.055, -lane + 2.6), Vector3(w + 12, 0, 0), Vector3(0, 0, -0.15))
	g.look(Kit.CONCRETE, Color(0.55, 0.55, 0.54), 0.4)
	g.box(Vector3(0, 0.0, -lane + 1.0), Vector3(w + 6, 1.05, 0.25))
	for i in n:
		if i % 2 == 1:
			continue
		var x := (i + 0.5) * 7.0 - w * 0.5
		var c: Color = Kit.lin([0xb3202a, 0x1d4f9e, 0xe0a018, 0x20242a, 0x2a8a6a, 0xd8d8d4][(i / 2) % 6])
		g.look(Kit.STEEL, c, 0.15)
		g.box(Vector3(x, 0.0, -lane + 1.75), Vector3(3.4, 1.2, 0.7))
		g.box(Vector3(x, 2.55, -lane + 1.6), Vector3(3.8, 0.12, 1.7), Basis.IDENTITY, 0)
		for e: float in [-1.75, 1.75]:
			g.beam(Vector3(x + e, 0, -lane + 2.3), Vector3(x + e, 2.55, -lane + 2.2), 0.08, 0.08)
		g.look(Kit.LAMP, Color(0.6, 0.8, 1.0), 0.0, 1.4, 0.5)
		g.face(Vector3(x + 1.4, 1.35, -lane + 1.98), Vector3(-2.8, 0, 0), Vector3(0, 0.5, 0.05), true)
	# the garages: open fronts with the cars' lit boxes behind, piers between them
	var deep := 13.0
	for i in n:
		var x0 := i * 7.0 - w * 0.5
		var c: Color = Kit.lin([0xb3202a, 0x1d4f9e, 0xe0a018, 0x30343a, 0x2a8a6a, 0xd8d8d4][(i / 2) % 6])
		g.look(Kit.PLASTER, white, 0.2)
		g.box(Vector3(x0, 0, 0.3), Vector3(0.7, 3.7, 0.6))
		var open := (i * 7 + 3) % 5 != 0
		if open:
			g.look(Kit.PLASTER, Color(0.62, 0.63, 0.63), 0.1, 0.0)
			g.face(Vector3(x0 + 6.65, 0.05, 5.0), Vector3(-6.3, 0, 0), Vector3(0, 3.3, 0))
			g.look(Kit.STEEL, Color(0.2, 0.2, 0.21), 0.1)
			g.face(Vector3(x0 + 0.35, 0.05, 5.0), Vector3(6.3, 0, 0), Vector3(0, 0, -5.0))
			g.look(Kit.STEEL, c, 0.05)
			g.face(Vector3(x0 + 0.36, 0.05, 0), Vector3(0, 0, 5.0), Vector3(0, 3.3, 0), true)
			g.face(Vector3(x0 + 6.64, 0.05, 0), Vector3(0, 0, 5.0), Vector3(0, 3.3, 0), true)
			g.face(Vector3(x0 + 6.4, 1.0, 4.98), Vector3(-5.8, 0, 0), Vector3(0, 1.6, 0))
			g.look(Kit.LAMP, Color(1.0, 0.98, 0.92), 0.0, 2.4, 0.5)
			for q in 2:
				g.face(Vector3(x0 + 1.2 + q * 2.8, 3.32, 1.2), Vector3(1.8, 0, 0), Vector3(0, 0, 2.6))
			g.look(Kit.STEEL, Color(0.25, 0.26, 0.28), 0.1)      # benches and cabinets
			g.box(Vector3(x0 + 1.2, 0.05, 4.4), Vector3(1.6, 1.0, 0.7))
			g.box(Vector3(x0 + 5.6, 0.05, 3.9), Vector3(1.0, 1.5, 1.4))
		else:
			g.look(Kit.SHEET, Color(0.55, 0.56, 0.57), 0.3)
			g.face(Vector3(x0 + 6.7, 0.0, 0.25), Vector3(-6.4, 0, 0), Vector3(0, 3.5, 0))
		g.look(Kit.STEEL, c, 0.05)
		g.face(Vector3(x0 + 6.65, 3.35, -0.02), Vector3(-6.3, 0, 0), Vector3(0, 0.55, 0))
	g.look(Kit.PLASTER, white, 0.2)
	g.box(Vector3(w * 0.5, 0, 0.3), Vector3(0.7, 3.7, 0.6))
	g.face(Vector3(w * 0.5, 3.45, 0.0), Vector3(-w, 0, 0), Vector3(0, 0.75, 0))
	# upstairs: a glass front, a balcony, a floating roof with a terrace
	g.look(Kit.CONCRETE, white, 0.2)
	g.box(Vector3(0, 4.0, 5.2), Vector3(w + 2.0, 0.35, deep + 4.0), Basis.IDENTITY, 0)
	g.look(Kit.GLASS, Color(0.5, 0.52, 0.55), 0.0, 1.3, 2.3, 0.75)
	g.face(Vector3(w * 0.5, 4.35, 1.6), Vector3(-w, 0, 0), Vector3(0, 3.35, 0))
	g.face(Vector3(-w * 0.5, 4.35, deep), Vector3(w, 0, 0), Vector3(0, 3.35, 0))
	g.look(Kit.CHROME, Color(0.7, 0.7, 0.7), 0.0)
	g.box(Vector3(0, 5.35, -1.2), Vector3(w + 1.6, 0.06, 0.06))
	for i in n * 2 + 1:
		g.box(Vector3(-w * 0.5 + i * 3.5, 4.35, -1.2), Vector3(0.05, 1.0, 0.05), Basis.IDENTITY, 12)
	g.look(Kit.STEEL, Color(0.8, 0.81, 0.81), 0.15)
	g.box(Vector3(0, 7.7, 5.0), Vector3(w + 5.0, 0.45, deep + 6.5), Basis.IDENTITY, 0)
	g.look(Kit.LAMP, Color(1.0, 0.9, 0.75), 0.0, 2.6, 0.15)
	g.face(Vector3(w * 0.5 + 2.4, 7.86, -4.78 + 3.0), Vector3(-w - 4.8, 0, 0), Vector3(0, 0.12, 0))
	g.look(Kit.PLASTER, white, 0.3)
	for e: float in [-w * 0.5, w * 0.5]:
		g.box(Vector3(e, -4.0, deep * 0.5 + 0.4), Vector3(0.5, 11.7, deep))
	g.look(Kit.WINDOWS, white, 0.3, 1.0, 3.5, 3.6)
	g.face(Vector3(-w * 0.5, -4.0, deep + 0.05), Vector3(w, 0, 0), Vector3(0, 8.0, 0))
	g.look(Kit.SIGN, Color.WHITE, 0.0, 1.0, 0.25)
	g.sign(Vector3(10.0, 8.2, -0.8), Vector3(-20.0, 0, 0), Vector3(0, 3.0, 0), 0, 10)
	g.look(Kit.STEEL, DARK, 0.2)
	g.face(Vector3(-10.0, 8.2, -0.75), Vector3(20.0, 0, 0), Vector3(0, 3.0, 0))
	for i in 6:
		g.beam(Vector3(-9.5 + i * 3.8, 8.1, -0.3), Vector3(-9.5 + i * 3.8, 11.1, -0.72), 0.12, 0.12)


## Race control: a shaft with a glass cab on top; s: storeys
static func _tower(g: Kit.Geo, p: Dictionary) -> void:
	g.at = frame(p)
	var h: float = p.h
	var w: float = p.get("w", 9.0)
	g.look(Kit.CONCRETE, Color(0.6, 0.6, 0.59), 0.4)
	g.box(Vector3(0, -5, 0), Vector3(w * 0.62, h + 5.0, w * 0.62))
	g.look(Kit.GLASS, Color(0.5, 0.52, 0.55), 0.0, 1.3, 1.3, 0.6)
	g.box(Vector3(0, 0.2, -w * 0.31 - 0.03), Vector3(w * 0.34, h, 0.12), Basis.IDENTITY, 8)
	g.look(Kit.STEEL, Color(0.75, 0.76, 0.77), 0.2)
	for i in 3:
		var y := h + i * 4.0
		g.box(Vector3(0, y, 0), Vector3(w * 1.28 + 1.2, 0.5, w * 1.28 + 1.2), Basis.IDENTITY, 0)
	g.look(Kit.GLASS, Color(0.5, 0.52, 0.55), 0.0, 1.5, 1.7, 0.85)
	g.box(Vector3(0, h + 0.5, 0), Vector3(w * 1.28, 3.5, w * 1.28))
	g.box(Vector3(0, h + 4.5, 0), Vector3(w * 1.1, 3.5, w * 1.1))
	g.look(Kit.SIGN, Color.WHITE, 0.0, 1.1, 0.35)
	for r in 4:
		var b := Basis(Vector3.UP, r * PI / 2.0)
		g.sign(b * Vector3(-w * 0.31, h - w * 0.42 - 1.2, w * 0.31 + 0.12), b * Vector3(w * 0.62, 0, 0), Vector3(0, w * 0.31, 0), 0, 10 + r)
	g.look(Kit.STEEL, Color(0.5, 0.5, 0.5), 0.2)
	g.beam(Vector3(0, h + 8.4, 0), Vector3(0, h + 17.0, 0), 0.18, 0.18)
	g.lathe(Vector3(w * 0.4, h + 8.5, -w * 0.3), PackedVector2Array([Vector2(0.3, 0), Vector2(1.2, 0.9)]), 10)


## The scoring pylon: a mast with the numbers of the first on its four sides.
static func _pylon(g: Kit.Geo, p: Dictionary) -> void:
	g.at = frame(p)
	var h: float = p.h
	var w := h * 0.105
	g.look(Kit.STEEL, Color(0.03, 0.032, 0.036), 0.1)
	g.box(Vector3(0, -3, 0), Vector3(w + 0.5, h + 3.4, w + 0.5))
	g.look(Kit.CONCRETE, Color(0.5, 0.5, 0.49), 0.3)
	g.box(Vector3(0, -3, 0), Vector3(w + 3.0, 4.2, w + 3.0))
	for r in 4:
		var b := Basis(Vector3.UP, r * PI / 2.0)
		var z := w * 0.5 + 0.28
		var rows := 14
		var rh := (h * 0.80) / rows
		g.look(Kit.NUMBERS, Color(1.0, 0.72, 0.2), 0.0, 5.0, w, rh)
		g.face(b * Vector3(-w * 0.5, h * 0.05, z), b * Vector3(w, 0, 0), Vector3(0, rh * rows, 0))
		g.look(Kit.SIGN, Color.WHITE, 0.0, 1.6, 0.5)
		g.sign(b * Vector3(-w * 0.5 - 0.2, h * 0.87, z + 0.02), b * Vector3(w + 0.4, 0, 0), Vector3(0, w * 0.55, 0), 0, 10)
		g.sign(b * Vector3(-w * 0.5 - 0.2, h * 0.87 + w * 0.58, z + 0.02), b * Vector3(w + 0.4, 0, 0), Vector3(0, w * 0.55, 0), 0, 0)
	g.look(Kit.LAMP, Color(1.0, 0.1, 0.05), 0.0, 4.0, 0.4)
	g.box(Vector3(0, h + 0.4, 0), Vector3(0.5, 0.5, 0.5))


## A big screen on a trestle: [x, z, y, yaw, width, picture]
static func _screen(g: Kit.Geo, s: Array) -> void:
	g.at = Transform3D(Basis(Vector3.UP, float(s[3])), Vector3(s[0], s[2], s[1]))
	var w: float = s[4]
	var h := w * 0.5
	var y := 3.6
	g.look(Kit.STEEL, DARK, 0.2)
	g.box(Vector3(0, y - 0.3, 0.45), Vector3(w + 0.6, h + 0.6, 0.8), Basis.IDENTITY, 0)
	g.look(Kit.SIGN, Color.WHITE, 0.0, 2.2, 0.8)
	g.sign(Vector3(w * 0.5, y, 0.02), Vector3(-w, 0, 0), Vector3(0, h, 0), 0, int(s[5]))
	g.look(Kit.STEEL, Color(0.5, 0.51, 0.52), 0.4)
	for e: float in [-w * 0.42, -w * 0.14, w * 0.14, w * 0.42]:
		g.beam(Vector3(e, -3, 0.4), Vector3(e, y + h, 0.7), 0.16, 0.16)
		g.beam(Vector3(e, -3, 4.0), Vector3(e, y + h * 0.75, 0.9), 0.12, 0.12)
	g.box(Vector3(0, 0, 2.6), Vector3(w * 0.8, 1.1, 1.2))
