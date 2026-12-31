extends RefCounted
## test_places.gd (v8.2): what people have built round the wild tracks, the people and the animals: everything stands on the ground and
## off the road, what looks solid is solid, what gives way does and stands again after a restart, animals run from cars.

const Kit = preload("res://world/wild/village_kit.gd")
const Give = preload("res://world/wild/village_give.gd")
const Crowd = preload("res://world/real/life_crowd.gd")
const Folk = preload("res://world/wild/life_folk.gd")
const Beasts = preload("res://world/wild/life_beasts.gd")
## They stand on piers or poles, hang over water, or are let into a hillside.
const ODD: PackedStringArray = ["viaduct_arch", "viaduct_end", "cable_pylon", "bridge", "jetty", "arch", "temple", "castle", "dam", "mill", "rowboat", "fishboat", "longboat"]
const FOLK_OFF := 12.0
const BEAST_OFF := 9.0
## (v8.3) On the tracks with walls all the way nobody can leave the road: things and people may stand close behind the wall, nothing has to be solid.
const WALL_THINGS := 1.9
const WALL_FOLK := 1.5
const WALL_BEASTS := 2.5

var t: Variant


class Listener:
	extends Node3D
	var touchers: Array[Callable] = []
	var resetters: Array[Callable] = []


func run(checker: Variant) -> bool:
	t = checker
	var n := 0
	for def: Dictionary in Tracks.defs():
		if Land.kind(String(def.get("site", ""))) != "wild":
			continue
		var track := Tracks.build(def.id)
		var site := Site.of(track)
		if not FileAccess.file_exists(site.path("places.json")):
			continue
		n += 1
		t.section(def.id)
		var d: Dictionary = site.json("places")
		_things(site, d)
		if track.edges == null:
			_folk(site, d)
		else:
			_folk_behind(site)
		_herds(site, d)
		if n == 1:
			_gives_way(site, d)
	t.check(n >= 11, "%d wild tracks have places" % n)
	return true


func _things(site: Site, d: Dictionary) -> void:
	var near := PackedStringArray()
	var high := PackedStringArray()
	var open := PackedStringArray()
	var solids := {}
	var s: Dictionary = site.json("solids")
	for q: Array in s.get("round", []) + s.get("box", []):
		if q[-1] is String:
			solids.get_or_add(q[-1], []).append(Vector2(q[0], q[1]))
	var unknown := {}
	for q: Array in d.things:
		var info := Kit.info(q[0])
		if info.is_empty():
			unknown[q[0]] = true
			continue
		var at := Transform3D(Basis(Vector3.UP, float(q[4])).scaled(Vector3.ONE * float(q[5])), Vector3(q[1], q[3], q[2]))
		var b: Array = info.size
		var lo := INF
		var hi := -INF
		var off := INF
		for u: float in [float(b[0]), (float(b[0]) + float(b[1])) * 0.5, float(b[1])]:
			for w: float in [float(b[2]), (float(b[2]) + float(b[3])) * 0.5, float(b[3])]:
				var p := at * Vector3(u, 0.0, w)
				var h := site.height(p.x, p.z)
				lo = minf(lo, h)
				hi = maxf(hi, h)
				off = minf(off, site.near(p.x, p.z).d)
		var hard: bool = not (info.box as Array).is_empty() or not (info.round as Array).is_empty()
		var name := "%s (%.0f, %.0f)" % [q[0], q[1], q[2]]
		var walled := not site.track.open_edges
		var wet := lo < _sea(site) + 0.3                       # out in the water or on a quay
		if off < (WALL_THINGS if walled else (Land.CLEAR - 0.6 if hard else 4.0)) and not ODD.has(q[0]):
			near.append("%s %.1f m" % [name, off])
		if not ODD.has(q[0]) and not wet and (at.origin.y > hi + 0.5 or at.origin.y < lo - 0.5):
			high.append("%s %.2f in %.2f .. %.2f" % [name, at.origin.y, lo, hi])
		if hard and off < 60.0 and not walled:
			var found := false
			for box: Array in info.box + info.round:
				var p := at * Vector3(box[0], 0.0, box[1])
				for o: Vector2 in solids.get(q[0], []):
					found = found or o.distance_squared_to(Vector2(p.x, p.z)) < 1.0
			if not found and not ODD.has(q[0]):
				open.append(name)
	t.check(unknown.is_empty(), "all models are known %s" % [unknown.keys()])
	t.check(near.is_empty(), "%d buildings and things are off the road %s" % [d.things.size(), near.slice(0, 4)])
	t.check(high.is_empty(), "none floats or is buried %s" % [high.slice(0, 4)])
	t.check(open.is_empty(), "what looks solid near the road is solid %s" % [open.slice(0, 6)])


## The level of the sea at a track that has one, else far below everything.
static func _sea(site: Site) -> float:
	for w: Variant in site.info.get("water", []):
		if w is Dictionary and w.get("kind", "") == "sea":
			return float(w.level)
	return -1e9


## (v8.4) the real circuits: their people are in town.json; those on the ground stand behind the barrier, wherever that is.
func _folk_behind(site: Site) -> void:
	var tr := site.track
	var people: Array = site.json("town").people
	var inside := 0
	for q: Array in people:
		var n := site.near(q[0], q[2])
		if n.i < 0 or q[1] > site.height(q[0], q[2]) + 1.5: # (on a stand, a roof, a bridge)
			continue
		var o: int = 0 if n.side > 0 else 1
		var wall: float = tr.edges.wall[n.i * 2 + o]
		for k in range(1, 14 if wall < 0.0 else 1): # (between one barrier and the next behind it)
			wall = maxf(wall, maxf(tr.edges.wall[tr.wrap(n.i - k) * 2 + o], tr.edges.wall[tr.wrap(n.i + k) * 2 + o]))
		inside += int(n.d < wall)
	t.check(people.size() > 2000 and inside == 0, "%d people, %d of them this side of the barriers" % [people.size(), inside])


func _folk(site: Site, d: Dictionary) -> void:
	var near := 0
	var least := INF
	var inside := 0
	for q: Array in d.people:
		var off: float = site.near(q[0], q[1]).d
		least = minf(least, off)
		near += 1 if off < (WALL_FOLK if not site.track.open_edges else FOLK_OFF - 0.3) else 0
		inside += 1 if site.track.land != null and _in_solid(site.track.land, Vector2(q[0], q[1]), 0.0) else 0
	t.check(d.people.size() > 300 and near == 0, "%d people, none nearer than %.1f m to the road" % [d.people.size(), least])
	t.check(inside <= d.people.size() / 100, "nobody stands in a wall (%d)" % inside)
	var crowd := Crowd.new(Folk.DIR)
	Folk.fill(crowd, site, d, 1)
	var raised := {}                                             # (v8.3) on a camper's roof
	for q: Array in d.people:
		if q[3] == "roof":
			raised[Vector2(q[0], q[1]).snapped(Vector2(0.1, 0.1))] = true
	var off_ground := 0
	var bad := 0
	for i in crowd.who.size():
		var r := crowd.rows.slice(i * 16, i * 16 + 16)
		for v in r:
			bad += 0 if is_finite(v) else 1
		var up := r[7] - site.height(r[3], r[11])
		off_ground += 1 if up < -0.02 or up > 0.75 and not raised.has(Vector2(r[3], r[11]).snapped(Vector2(0.1, 0.1))) and site.height(r[3], r[11]) > _sea(site) + 0.3 else 0
	t.check(bad == 0 and off_ground == 0 and crowd.who.size() >= d.people.size(), "they stand on the ground (%d not, %d with those who walk)" % [off_ground, crowd.who.size()])
	crowd.free()


func _herds(site: Site, d: Dictionary) -> void:
	var b := Beasts.new()
	b.setup(site, d)
	var least := INF
	for i in b._p.size():
		if b._state[i] != Beasts.FILE:
			least = minf(least, site.near(b._p[i].x, b._p[i].y).d)
	var walled := not site.track.open_edges
	t.check((walled or b.count() > 40) and least > (WALL_BEASTS if walled else BEAST_OFF), "%d animals, none nearer than %.1f m to the road" % [b.count(), least])
	# a car drives through the middle of the three herds nearest to the road
	var order := []
	for k in b._herds.size():
		if b._herds[k].who.size() >= 3:
			order.append([site.near(b._herds[k].c.x, b._herds[k].c.y).d, k])
	order.sort()
	var hit := 0
	var road := 0
	var wall := 0
	var ran := 0
	for o: Array in order.slice(0, 3):
		var h: Dictionary = b._herds[o[1]]
		var way := Vector2.from_angle(float(o[1]))
		var p: Vector2 = h.c - way * (float(h.r) + 45.0)
		for step in 240:
			p += way * 22.0 / 60.0
			b.cars(PackedVector4Array([Vector4(p.x, site.height(p.x, p.y), p.y, 22.0)]), PackedVector4Array([Vector4(way.x, way.y, 0.0, 0.0)]))
			if step % 12 == 0:
				b._look_out()
			for i: int in b._busy.keys():
				b._step(i, 1.0 / 60.0)
			for i: int in h.who:
				var r := b._p[i] - p
				if absf(r.dot(way)) < 2.3 and absf(r.x * way.y - r.y * way.x) < 1.0:
					hit += 1
		for i: int in h.who:
			ran += 1 if b._p[i].distance_to(b._first[0][i]) > 1.0 else 0
			road += 1 if site.near(b._p[i].x, b._p[i].y).d < 3.0 else 0
			wall += 1 if site.track.land != null and _in_solid(site.track.land, b._p[i], 0.0) else 0
	t.check((ran > 0 or order.is_empty()) and hit == 0, "a car through a herd touches none, %d run" % ran)
	t.check(road == 0 and wall <= 1, "they run neither onto the road nor into walls (%d, %d)" % [road, wall])
	b.reset()
	var back := true
	for i in b._p.size():
		if b._state[i] != Beasts.FILE and b._p[i] != b._first[0][i]:
			back = false
	t.check(back, "after a restart they stand where they stood")
	b.free()


static func _in_solid(l: Land, q: Vector2, grow: float) -> bool:
	for k in l.round_.size() / 4:
		if Vector2(l.round_[k * 4], l.round_[k * 4 + 1]).distance_to(q) < l.round_[k * 4 + 2] + grow - 0.05:
			return true
	for k in l.box.size() / 7:
		var o := q - Vector2(l.box[k * 7], l.box[k * 7 + 1])
		var sn := l.box[k * 7 + 4]
		var cs := l.box[k * 7 + 5]
		if absf(o.x * sn + o.y * cs) < l.box[k * 7 + 2] + grow - 0.05 and absf(o.x * cs - o.y * sn) < l.box[k * 7 + 3] + grow - 0.05:
			return true
	return false


## Everything that gives way falls when a car drives through it, comes to rest on the ground, and stands again after a restart.
func _gives_way(site: Site, d: Dictionary) -> void:
	var node := Listener.new()
	var g := Give.new()
	g.setup(node, site)
	var at := []
	var x := 0.0
	var ids := (d.soft as Dictionary).keys()
	for id: String in ["fence_rail", "tape", "bale_round", "laundry", "board_marshal", "crates", "pots"]:
		if not ids.has(id):
			ids.append(id)
	var used := []
	for id: String in ids:
		if Kit.info(id).is_empty():
			continue
		var i := 40 + used.size() * 30
		var p := Vector3(site.track.px[i], 0.0, site.track.pz[i])
		p.y = site.height(p.x, p.z)
		at.append(Transform3D(Basis(Vector3.UP, used.size() * 1.0), p))
		g.add(id, at[-1], Color.WHITE)
		used.append(id)
	g.done(site.info.biome)
	t.tree.root.add_child(node)
	node.add_child(g)
	for k in used.size():
		for touch: Callable in node.touchers:
			touch.call((at[k] as Transform3D).origin, Vector3(12.0, 0.0, 9.0))
	t.check(not g._down.has(0), "all %d kinds give way to a car" % used.size())
	for step in 900:
		g._process(1.0 / 60.0)
	var lies := PackedStringArray()
	for k in used.size():
		var o: Vector3 = (g._moved.get(k, Transform3D()) as Transform3D).origin
		if absf(o.y - site.height(o.x, o.z)) > 1.6 or not o.is_finite():
			lies.append("%s %.1f" % [used[k], o.y - site.height(o.x, o.z)])
	t.check(g._live.is_empty() and lies.is_empty(), "they come to rest on the ground %s" % lies)
	for r: Callable in node.resetters:
		r.call()
	t.check(g._moved.is_empty() and not g._down.has(1), "and stand again after a restart")
	node.free()
