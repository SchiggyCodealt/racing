## trackside_circuit.gd (v8.4): what stands beside a real circuit: trackside_race.gd's things, but behind barriers that are set back from the
## road, and the few that stand before them (brake boards, the checkpoints' lights), which give way to a car (road_things.gd).
## ------------------------------------------------------------------
## Marshal posts with their light panels at the corners and every 400 m, the corners' names (road.json "corners") over the barriers, brake boards
## 300 / 200 / 100, hoardings, camera towers, big screens, flags at the start. By rules from the road, its edges and its corners.
extends "res://world/wild/trackside_race.gd"

const Things = preload("res://world/wild/road_things.gd")
## the corners' names in the order they lie in wr_circuit (tools/real/wild_road/textures_circuit.py)
const NAMES: PackedStringArray = ["Abbey", "Farm", "Village", "The Loop", "Aintree", "Brooklands", "Luffield", "Woodcote", "Copse", "Maggotts", "Becketts", "Chapel", "Stowe", "Vale", "Club",
	"Turn 1", "Turn 2", "Remus", "Schlossgold", "Turn 5", "Turn 6", "Turn 7", "Turn 8", "Rindt", "Turn 10",
	"La Passerelle", "Chicane de la Passerelle", "La Chapelle", "Esses de la Forêt", "Tertre Rouge", "Première chicane", "Deuxième chicane", "Mulsanne", "Indianapolis", "Arnage",
	"Virage du Pont", "Virage du Karting", "Les Hunières", "Maison Blanche", "Chicanes des Stands"]
const REACH := 40.0  # m: farther out than this no board or post is worth its place

var things: Things
var taken: Array[Vector2] = []


static func _circuit(node: Node3D, p_root: Node3D, look: RoadLook) -> RefCounted:
	var s := new()
	s.k = look
	s.p = look.plan
	s.t = look.t
	s.c = look.c
	s.site = look.site
	s.root = p_root
	s.b = RoadKit.Batch.new(RoadKit.of(look), 240.0)
	s.far = RoadKit.Batch.new(RoadKit.of(look), 480.0)
	s.rng.seed = look.c.seed + 77
	s.things = Things.of(node)
	for q: Dictionary in look.site.json("spots"):
		if q.kind != "lookout":
			s._spots.append(Vector3(float(q.x), float(q.r), float(q.z)))
	return s


static func gates(node: Node3D, p_root: Node3D, look: RoadLook) -> void:
	var s := _circuit(node, p_root, look)
	s._gantry(0, true)
	s._checkpoints(node)
	s.b.build(p_root, "gates")
	s.far.build(p_root, "gates-far")


static func build_for(node: Node3D, p_root: Node3D, look: RoadLook) -> void:
	var s := _circuit(node, p_root, look)
	s._names()
	s._brakes()
	s._marshals()
	s._cameras()
	s._hoardings()
	s._flags()
	s._fire()
	s.b.build(p_root, "small")
	s.far.build(p_root, "far")


# ---- where things stand ------------------------------------------------------------------------------

func _wall(i: int, side: float) -> float:
	return k.edges.wall[c.wrap(i) * 2 + (0 if side > 0.0 else 1)]


## Behind the barrier; where none stands near, out on the grass.
func _behind(i: int, side: float) -> float:
	var w := _wall(i, side)
	return 12.0 if w < 0.0 or w > REACH else w + Walls.depth(k, i, side) + 0.35


func _stand(i: int, side: float, e: float, turn := 0.12) -> Transform3D:
	i = c.wrap(i)
	var z := -Vector3(t.tx[i], 0.0, t.tz[i]).normalized()
	return Transform3D(Basis(Vector3.UP, side * turn) * Basis(Vector3.UP.cross(z), Vector3.UP, z), k.edges.ground(i, side, e))


## Nothing else of the track where it stands, nothing else of ours nearer than r.
func _place(v: Vector3, r: float, near: float) -> bool:
	if float(site.near(v.x, v.z, 30.0).d) < near:
		return false
	for q in taken:
		if q.distance_squared_to(Vector2(v.x, v.z)) < r * r:
			return false
	taken.append(Vector2(v.x, v.z))
	return true


## The frame of a piece whose z points away from the road, its origin at the barrier's face.
func _at_wall(i: int, side: float) -> Transform3D:
	i = c.wrap(i)
	var z := Vector3(t.nx[i], 0.0, t.nz[i]).normalized() * side
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), k.edges.ground(i, side, maxf(_wall(i, side), 0.0)))


# ---- the line, the checkpoints --------------------------------------------------------------------------

## The legs of the gantry stand behind the barriers, each as far out as its own is.
func _beam(i: int, high: float, thick := 1.0) -> Transform3D:
	var f := _facing(i)
	var out := [0.0, 0.0]
	for o in 2:
		out[o] = t.hw[i] + clampf(_behind(i, 1.0 if o == 0 else -1.0), 1.2, 16.0) + 0.55
	# (x runs to the right of the way the cars go)
	var a := -float(out[0])
	var z := float(out[1])
	var n := ceili((z - a) / 2.0)
	for q in n:
		far.add("truss", f * Transform3D(Basis.from_scale(Vector3((z - a) / (2.0 * n), thick, thick)), Vector3(a + (q + 0.5) * (z - a) / n, high, 0.0)), Color.WHITE, 0.0, 0.1)
	for x: float in [a, z]:
		var v := f * Vector3(x, 0.0, 0.0)
		var g := site.height(v.x, v.z) - f.origin.y
		far.add("leg_foot", f * Transform3D(Basis.IDENTITY, Vector3(x, g - 0.1, 0.0)), Color.WHITE, 0.0, 0.3)
		far.add("leg", f * Transform3D(Basis.from_scale(Vector3(1.0, high + 0.3 - g, 1.0)), Vector3(x, g, 0.0)), Color.WHITE, 0.0, 0.2)
	return f * Transform3D(Basis.IDENTITY, Vector3(0.0, high, 0.0))


## The checkpoints' lights stand beside the kerb, or behind a barrier that is near; those before it give way.
func _checkpoints(node: Node3D) -> void:
	node.cp_materials.resize(t.cp_samples.size())
	for q in t.cp_samples.size():
		var m := Gates.light_material(node)
		node.cp_materials[q] = m
		var i := t.cp_samples[q]
		for side: float in [1.0, -1.0]:
			var w := _wall(i, side)
			var e := k.edges.kerb[i * 2 + (0 if side > 0.0 else 1)] + 2.4
			var behind := w >= 0.0 and w < e + 1.2
			var x := _stand(i, side, _behind(i, side) + 0.12 if behind else e, 0.22)
			x.basis = x.basis.scaled_local(Vector3(1.32, 1.32, 1.0))
			var h := far.add("cp_stand", x, Color.WHITE, 0.0, 0.1)
			var light := Gates.light(root, x, m, q, side)
			if not behind:
				things.nodes(things.add(x.origin, 0.6, [[far, h]], 0.8), [light])


# ---- boards -------------------------------------------------------------------------------------------------------

func _corners_named() -> Array:
	if not FileAccess.file_exists(site.path("road.json")):
		return []
	return (site.json("road") as Dictionary).get("corners", [])


## Each corner's name over the barrier on its outside, where one looks before it.
func _names() -> void:
	for q: Dictionary in _corners_named():
		var n := NAMES.find(String(q.name))
		if n < 0:
			continue
		var side := -float(q.side)
		var s := lerpf(float(q.a), float(q.s), 0.55)
		var done := false
		for o: float in [0.0, 12.0, -12.0, 26.0, -26.0, 44.0, -44.0]:
			for sd: float in [side, -side]:
				var i := p.at(s + o)
				var w := _wall(i, sd)
				if done or w < 0.0 or w > REACH:
					continue
				var x := _stand(i, sd, _behind(i, sd) + 0.35, 0.0)
				if not _place(x.origin, 5.0, minf(w * 0.7, 6.0) + 0.5):
					continue
				# it faces the cars some way before it
				var eye := c.wrap(i - roundi(clampf(w * 3.0 + 25.0, 40.0, 110.0) / t.seg_len))
				var z := Vector3(t.px[eye] - x.origin.x, 0.0, t.pz[eye] - x.origin.z).normalized()
				var big := clampf(0.8 + w * 0.045, 1.0, 2.0)
				x.basis = Basis(Vector3.UP.cross(z), Vector3.UP, z).scaled_local(Vector3(big, big, big))
				if p.fenced(sd)[i] != 0:
					x.origin.y += 1.6
				far.sign("corner_board", x, Vector2(n % 4 * 2, 3.0 + n / 4 * 0.5), 0.0, 0.0, 0.2)
				done = true


func _brakes() -> void:
	for q in p.corners.size():
		var o: Dictionary = p.corners[q]
		if o.radius > 85.0 or absf(o.turn) < 0.6:
			continue
		var last: Dictionary = p.corners[posmod(q - 1, p.corners.size())]
		var room := fposmod((int(o.from) - int(last.to)) * t.seg_len, p.lap)
		var side := -signf(o.turn)
		for d: float in [300.0, 200.0, 100.0]:
			if room < d + 20.0:
				continue
			var i := c.wrap(int(o.from) - roundi((d - 8.0) / t.seg_len))
			var w := _wall(i, side)
			var e := k.edges.kerb[i * 2 + (0 if side > 0.0 else 1)] + 3.2
			var behind := w >= 0.0 and w < e + 0.8
			var x := _stand(i, side, _behind(i, side) if behind else e)
			x.basis = x.basis.scaled_local(Vector3.ONE * 1.35)
			var h := far.sign("sign", x, SIGNS["%d" % int(d)], 0.0, 0.0, 0.15)
			if not behind:
				things.add(x.origin, 0.35, [[far, h]], 0.45)


func _hoarding(i: int, side: float, _e: float, cell: Vector2, seen: int) -> bool:
	var w := _wall(i, side)
	if w < 0.0 or w > REACH or p.on_bridge[i] != 0:
		return false
	var e := _behind(i, side) + 1.6
	var x := _stand(i, side, e, 0.3)
	x.origin.y = site.height(x.origin.x, x.origin.z)
	if not _room(x, 2.5, minf(e * 0.7, 9.0)) or not _place(x.origin, 9.0, 1.0):
		return false
	var z := Vector3(t.px[seen] - x.origin.x, 0.0, t.pz[seen] - x.origin.z).normalized()
	x.basis = Basis(Vector3.UP.cross(z), Vector3.UP, z)
	far.sign("hoarding", x, cell, 0.0, 0.0, 0.2)
	return true


# ---- people of the race ----------------------------------------------------------------------------------------------

## Posts behind the barrier before every corner and 420 m apart at most, on the outside if there is one; a panel of lights beside each.
func _marshals() -> void:
	var at := PackedFloat32Array()
	for o in p.corners:
		at.append(int(o.from) * t.seg_len - 12.0)
		if absf(o.turn) > 1.2:
			at.append(int(o.to) * t.seg_len + 14.0)
	at.sort()
	var all := PackedFloat32Array()
	var s := 60.0
	for v in at:
		while v - s > 420.0:
			s += 330.0
			all.append(s)
		all.append(v)
		s = v
	while p.lap - s > 420.0:
		s += 330.0
		all.append(s)
	var last := -1000.0
	var n := 0
	for v in all:
		if v - last < 110.0:
			continue
		for o in 6:
			var i := p.at(v + (o / 2) * 14.0)
			var side := (-signf(c.kappa[i]) if absf(c.kappa[i]) > 0.002 else (1.0 if n % 2 == 0 else -1.0)) * (1.0 if o % 2 == 0 else -1.0)
			var w := _wall(i, side)
			if w < 0.0 or w > REACH or p.walls(side)[i] == "gate":
				continue
			var x := _at_wall(i, side).translated_local(Vector3(0.0, -0.05, 0.25 if p.fenced(side)[i] == 0 else 0.5))
			if not _place(x * Vector3(0.4, 0.0, 1.7), 5.0, minf(w * 0.7, 5.0) + 1.0):
				continue
			far.add("marshal", x, Color.WHITE, 0.0, 0.15)
			far.flag(_stand(i + 2, side, _behind(i + 2, side) + 1.1, -0.5), 1 if n % 2 == 0 else 4)
			# (its lamps are the piece's own: dark panels, a green one lit)
			var y := _stand(i - 3, side, _behind(i - 3, side) + 0.2, 0.2)
			far.add("light_panel", y, Color.WHITE, 0.0, 0.1)
			b.add("extinguishers", x.translated_local(Vector3(-2.3, 0.05, -0.1)), Color.WHITE, 0.0, 0.1)
			last = v
			n += 1
			break


## Towers for the cameras inside the corners, screens where people watch.
func _cameras() -> void:
	var last := -1000.0
	for o in p.corners:
		var s: float = int(o.apex) * t.seg_len
		if absf(o.turn) < 0.55 or s - last < 280.0:
			continue
		for side: float in [signf(o.turn), -signf(o.turn)]:
			var i := p.at(s + 25.0)
			var w := _wall(i, side)
			if w < 0.0 or w > REACH:
				continue
			var x := _at_wall(i, side).translated_local(Vector3(0.0, 0.0, 0.7))
			if not _room(x.translated_local(Vector3(0.0, 0.0, 2.0)), 2.0, 1.5) or not _place(x * Vector3(0.0, 0.0, 2.2), 6.0, minf(w * 0.7, 5.0) + 1.0):
				continue
			far.add("camera", x, Color.WHITE, 0.0, 0.2)
			last = s
			break
	var n := 0
	for q: Dictionary in site.json("spots"):
		if not String(q.kind).contains("stand") or n >= 6:
			continue
		# opposite the stand, across the road
		var by := site.near(float(q.x), float(q.z), 90.0)
		if int(by.i) < 0:
			continue
		var side := -float(by.side)
		var i := c.wrap(int(by.i) + roundi(18.0 / t.seg_len))
		var w := _wall(i, side)
		if w < 0.0 or w > REACH:
			continue
		var x := _at_wall(i, side).translated_local(Vector3(0.0, 0.0, 6.5))
		x.origin.y = site.height(x.origin.x, x.origin.z)
		if not _room(x, 4.0, 5.0) or not _place(x.origin, 9.0, 5.0):
			continue
		far.add("big_screen", x, Color.WHITE, 0.0, 0.1)
		n += 1


func _flags() -> void:
	for q in 6:
		var i := c.wrap(roundi((q * 11.0 - 30.0) / t.seg_len))
		for side: float in [1.0, -1.0]:
			var w := _wall(i, side)
			if w < 0.0 or w > 14.0:
				continue
			var x := _stand(i, side, _behind(i, side) + 0.5, -0.5)
			if not _place(x.origin, 2.5, 1.0):
				continue
			x.basis = x.basis.scaled_local(Vector3.ONE * 1.35)
			far.flag(x, [0, 1, 4, 2, 6, 3][q])


## Extinguishers on the barriers close to the road.
func _fire() -> void:
	var s := 14.0
	while s < p.lap:
		var i := p.at(s)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var w := _wall(i, side)
		if w >= 0.0 and w < 6.0 and p.fenced(side)[i] == 0 and ["armco", "concrete"].has(p.walls(side)[i]):
			b.add("extinguishers", _at_wall(i, side), Color.WHITE, 0.0, 0.1)
		s += rng.randf_range(90.0, 160.0)
