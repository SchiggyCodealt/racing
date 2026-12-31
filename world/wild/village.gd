## village.gd (v8.2): what people have built and left in the wild lands: villages, farms, landmarks, fences, walls, vehicles, wires, worn ways.
## ------------------------------------------------------------------
## Data: data/sites/<id>/places.json (tools/land/places.py says what is in it), models and materials: village_kit.gd. Pieces:
##   many()        everything that stands there, as MultiMeshes a model and chunk, whatever it is
##   village_give.gd    fences, signs, bales, pots ... that fall over when a car touches them, until the restart
##   village_moves.gd   wheels, the telescope, cable cars, the train
##   village_ways.gd    worn ways on the ground, wires between poles
##   village_smoke.gd   smoke from chimneys, camp fires, lamps at night
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const Themes = preload("res://world/themes.gd")
const Kit = preload("res://world/wild/village_kit.gd")
const Shade = preload("res://world/wild/shade.gd")
const Give = preload("res://world/wild/village_give.gd")
const Moves = preload("res://world/wild/village_moves.gd")
const Ways = preload("res://world/wild/village_ways.gd")
const Smoke = preload("res://world/wild/village_smoke.gd")
const SOLID_LINES: PackedStringArray = ["wall_dry", "wall_mud"]
## What rolls away instead of falling over, and what is thrown through the air.
const ROLLS: PackedStringArray = ["bale_round", "bale_round2"]
## (v8.3) Where it is warm only one chimney in so many smokes.
const HEARTHS := {"vineyards": 6, "bay": 6, "beach": 6, "farmland": 2, "cliffs": 3, "parkland": 6, "styria": 4, "sarthe": 6}


static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	var root := RealTrack.root(node, "village")
	var d: Dictionary = site.json("places")
	var biome: String = site.info.get("biome", "alpine")
	node.set_meta("keep_clear", d.get("clear", []))
	var by := {}                                                # [kind, snowy] -> [xforms, paints]
	var smokes: Array[Vector3] = []
	var lights: Array[Vector3] = []
	var fires: Array[Vector3] = []
	var moves := Moves.new()
	moves.name = "moves"
	for t: Array in d.get("things", []):
		var id: String = t[0]
		var info := Kit.info(id)
		if info.is_empty():
			continue
		var s := float(t[5])
		var at := Transform3D(Basis(Vector3.UP, float(t[4])).scaled(Vector3.ONE * s), Vector3(t[1], t[3], t[2]))
		var snowy := snow_at(site, at.origin)
		var high := float((info.size as Array)[4])
		var off: bool = not site.track.open_edges and high < 14.0 and site.near(t[1], t[2]).d > (28.0 if high < 5.0 else 52.0)   # (v8.3) too far from the road for its shadow to be missed
		var e: Array = by.get_or_add([id, snowy, off], [[], []])
		e[0].append(at)
		e[1].append(paint(t[6]))
		if info.has("smoke") and HEARTHS.has(biome) and hash(at.origin) % int(HEARTHS[biome]) != 0 and (info.size as Array)[4] < 14.0 and id != "grill":
			info = info.duplicate()
			info.erase("smoke")
		for q: Array in info.get("smoke", []):
			smokes.append(at * Vector3(q[0], q[1], q[2]))
		for q: Array in info.get("light", []):
			lights.append(at * Vector3(q[0], q[1], q[2]))
		for q: Array in info.get("fire", []):
			fires.append(at * Vector3(q[0], q[1], q[2]))
		if info.has("move"):
			moves.parts(Kit.of(biome, snowy), id, at, info.move, paint(t[6]))
		if info.has("beam"):
			moves.lighthouse(at * Vector3(info.beam[0][0], info.beam[0][1], info.beam[0][2]))
		if info.has("beacon"):
			moves.beacon(at * Vector3(info.beacon[0][0], info.beacon[0][1], info.beacon[0][2]))
	var shades := Shade.new(Kit.CHUNK)
	for key: Array in by:
		var nodes := _many(root, Kit.of(biome, key[1]), key[0], by[key][0], by[key][1], not key[2], null if Kit.info(key[0]).has("float") else shades)
		if Kit.info(key[0]).has("float"):                    # (v8.3) boats rock
			moves.rock(nodes, by[key][0], float(Kit.info(key[0]).float))
	shades.build(root, "shade")
	# fences and walls, and what gives way
	var give := Give.new()
	give.name = "give"
	give.setup(node, site)
	var walls := {}
	for l: Array in d.get("lines", []):
		var id: String = l[0]
		var list := pieces(site, id, l[1])
		if SOLID_LINES.has(id):
			var e: Array = walls.get_or_add([id, list.size() > 0 and snow_at(site, (list[0] as Transform3D).origin)], [])
			e.append_array(list)
		else:
			for x: Transform3D in list:
				give.add(id, x, Color.WHITE)
	for key: Array in walls:
		var half := [[], []]
		for i in (walls[key] as Array).size():
			half[i % 2].append(walls[key][i])
		for i in 2:
			var id: String = key[0] + ("2" if i == 1 and not Kit.info(key[0] + "2").is_empty() else "")
			_many(root, Kit.of(biome, key[1]), id, half[i], [])
	for id: String in d.get("soft", {}):
		var lit: Array = Kit.info(id).get("light", [])
		for t: Array in d.soft[id]:
			var x := Transform3D(Basis(Vector3.UP, float(t[2])).scaled(Vector3.ONE * float(t[3])), Vector3(t[0], site.height(t[0], t[1]), t[1]))
			x.basis = lean(site, x)
			give.add(id, x, paint(t[4]))
			for q: Array in lit:
				lights.append(x * Vector3(q[0], q[1], q[2]))
	give.done(biome)
	root.add_child(give)
	for f: Array in d.get("fire", []):
		fires.append(Vector3(f[0], site.height(f[0], f[1]) + 0.12, f[1]))
	moves.setup(site, d, Kit.of(biome))
	root.add_child(moves)
	root.add_child(Ways.build(site, d.get("paths", []), Kit.of(biome).look))
	var w := Ways.wires(d.get("wires", []))
	if w != null:
		root.add_child(w)
	var sm := Smoke.new()
	sm.name = "smoke"
	sm.setup(smokes, fires, lights, Kit.of(biome).look, biome)
	sm.dust(d.get("dust", []), Color(Kit.of(biome).look.dust))
	root.add_child(sm)


## The same model wherever it stands. Large things are seen from everywhere, small ones up to some hundred metres.
static func _many(root: Node3D, kit: RefCounted, id: String, xforms: Array, paints: Array, shadow := true, shades: Shade = null) -> Array:
	var s: Array = Kit.info(id).size
	var big := maxf(maxf(float(s[1]) - float(s[0]), float(s[3]) - float(s[2])), float(s[4]))
	var thin := (float(s[1]) - float(s[0])) * (float(s[3]) - float(s[2])) < 2.5       # poles, masts of boards
	var far := 0.0 if big > 16.0 else (1500.0 if big > 7.0 else (420.0 if big > 3.0 else 200.0))
	if Kit.info(id).has("far"):
		far = float(Kit.info(id).far)
	return kit.many(root, id, xforms, paints, minf(far, 520.0) if thin and big < 14.0 else far, 75.0 if big > 7.0 else 45.0, shadow and big > 1.2, Kit.CHUNK, shades)


static func paint(hex: String) -> Color:
	return Color(hex).srgb_to_linear() if hex != "" else Color.WHITE


## Does snow lie there? The cold places always; elsewhere where the road nearest to it is snowy.
static func snow_at(site: Site, p: Vector3) -> bool:
	var b: String = site.info.get("biome", "")
	if b in ["arctic", "frozen"]:
		return true
	if not b in ["alpine", "pass", "highland"]:
		return false
	return p.y > snow_line(site)


## The height above which the snow lies: the middle between the lowest snowy metre of the road and the highest bare one below it.
static func snow_line(site: Site) -> float:
	if not site.has_meta("snow_line"):
		var lo := INF
		var snow := Surfaces.index_of("snow")
		for i in site.track.count:
			if not site.track.surface.is_empty() and site.track.surface[i] == snow:
				lo = minf(lo, site.track.py[i])
		site.set_meta("snow_line", lo + 2.0)
	return site.get_meta("snow_line")


## Its basis leaning with the ground.
static func lean(site: Site, x: Transform3D) -> Basis:
	var o := x.origin
	var n := Vector3(site.height(o.x - 0.7, o.z) - site.height(o.x + 0.7, o.z), 1.4, site.height(o.x, o.z - 0.7) - site.height(o.x, o.z + 0.7)).normalized()
	return Basis(Quaternion(Vector3.UP, n)) * x.basis


## A line of points as pieces of `len` m: each stands upright and shears with the ground, so they meet.
static func pieces(site: Site, id: String, pts: Array) -> Array:
	var out := []
	var long: float = Kit.info(id).get("len", 3.0)
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		var n := maxi(1, roundi(a.distance_to(b) / long))
		for k in n:
			var p := a.lerp(b, float(k) / n)
			var q := a.lerp(b, float(k + 1) / n)
			var u := Vector3(p.x, site.height(p.x, p.y), p.y)
			var v := Vector3(q.x, site.height(q.x, q.y), q.y)
			var flat := Vector3(q.x - p.x, 0.0, q.y - p.y).normalized()
			out.append(Transform3D(Basis((v - u) / long, Vector3.UP, flat.cross(Vector3.UP)), (u + v) * 0.5))
	return out


static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var root: Node3D = node.get_node("village")
	var level: Variant = Themes.QUALITY.find_key(q)
	var low: bool = level == "low"
	var share: float = {"low": 0.55, "medium": 0.8}.get(level, 1.0)
	for m: Node in root.get_children() + root.get_node("give").get_children():
		if m.has_meta("near"):
			(m as Node3D).visible = not low
		if m.has_meta("reach"):                             # small things vanish sooner, houses where they do at High
			(m as GeometryInstance3D).visibility_range_end = float(m.get_meta("reach")) * share
	(root.get_node("smoke") as Smoke).set_level(String(level) if level != null else "high")
