## trackside.gd (v8.0): what stands beside a street circuit: grandstands, the pits, marshal posts, cranes, television
## towers, big screens, extinguishers, street lamps, signs, signals and street furniture; all kit pieces (kit.gd).
## ------------------------------------------------------------------
## The site's data says where (data/sites/<id>/trackside.json, by hand after the real place):
##   stands   [side, from, to (m), rows (in fours), gap to the barrier (m), seat colour, roof 0/1]
##   pits     {side, from, to, lane (m wide)}: pit lane, the garages behind it, the teams' stands at the pit wall
##   posts    [piece, side, m]: "marshal", "crane", "camera", "big_screen"; each looks for free, level ground near there
##   tunnels, bare   [from, to] m without street furniture;  keep_out [x, z, r]: places others furnish
## and furniture.json the real benches, bollards, bins, hydrants, signals and lamps (tools/real/road/furniture.py).
## For others:
##   Trackside.seats(site) -> Array[Transform3D]   every seat: its origin on the seat, -z the way the spectator looks
##   Trackside.areas(site) -> Array[PackedVector2Array]   the ground taken by stands and pits (x, z), for the plants and the city
extends RefCounted

const Self = preload("res://world/real/trackside.gd")
const RealTrack = preload("res://world/real/real_track.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const Kit = preload("res://world/real/kit.gd")
const Road = preload("res://world/real/road.gd")
const RoadMesh = preload("res://world/real/road_mesh.gd")
const Barriers = preload("res://world/real/barriers.gd")
const DEEP := 0.9  # m the barrier takes
const RISE := 0.40
const ROW := 0.80
const FOUR := 4.0  # rows a block
const SEAT_COL := {"blue": Color(0.035, 0.12, 0.34), "white": Color(0.78, 0.78, 0.76), "red": Color(0.50, 0.03, 0.03), "sky": Color(0.20, 0.42, 0.58)}

static var _plans := {}  # site id -> {track, stands}


static func build(node: Node3D, site: Site, c: RefCounted) -> void:
	var root := RealTrack.root(node, "trackside")
	var data := Road.site_data(site)
	var line := Road.line_data(site, c)
	var b := Kit.Batch.new(340.0)
	var place := Placer.new(site, c, data)
	for s: Dictionary in plan(site):
		_stand(b, site, s)
	if data.has("pits"):
		_pits(root, b, site, c, line, data.pits)
	for p: Array in data.get("posts", []):
		_post(b, place, p)
	_along(b, place)
	_furniture(b, place)
	b.build(root, "trackside")


static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var low: bool = float(q.get("scenery", 1.0)) < 0.5
	for n in node.get_node("trackside").get_children():
		if n is MultiMeshInstance3D and n.visibility_range_end > 0.0:
			if not n.has_meta("far"):
				n.set_meta("far", n.visibility_range_end)
			n.visibility_range_end = float(n.get_meta("far")) * (0.6 if low else 1.0)


static func seats(site: Site) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for s: Dictionary in plan(site):
		var x: Transform3D = s.at
		for k in int(s.n):
			var aisle: bool = k % 3 == 1
			for r in int(s.rows):
				for i in (8 if aisle else 10):
					out.append(x * Transform3D(Basis.IDENTITY, Vector3((k + 0.5) * 5.0 - 2.25 + i * 0.5, r * RISE + 0.43, r * ROW + 0.52)))
	return out


static func areas(site: Site) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for s: Dictionary in plan(site):
		out.append(_ground(s.at, -0.5, s.n * 5.0 + 0.5, -1.6, s.rows * ROW + 0.8))
	var data := Road.site_data(site)
	if data.has("pits"):
		var p: Dictionary = data.pits
		var t := site.track
		var m := PackedVector2Array()
		var back := PackedVector2Array()
		for k in range(roundi(float(p.from) / t.seg_len), roundi(float(p.to) / t.seg_len) + 1, 4):
			var i := t.wrap(k)
			var o := float(p.side) * (t.hw[i] + DEEP)
			var e := float(p.side) * (t.hw[i] + DEEP + float(p.lane) + 9.5)
			m.append(Vector2(t.px[i] + t.nx[i] * o, t.pz[i] + t.nz[i] * o))
			back.append(Vector2(t.px[i] + t.nx[i] * e, t.pz[i] + t.nz[i] * e))
		back.reverse()
		m.append_array(back)
		out.append(m)
	return out


static func _ground(x: Transform3D, x0: float, x1: float, z0: float, z1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Vector3 in [Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1)]:
		var p := x * q
		out.append(Vector2(p.x, p.z))
	return out


# ---- grandstands -----------------------------------------------------------------

## Where the stands are: [{at: Transform3D (front left corner of the first row; x along, z up the rows), n: blocks of
## 5 m, rows, color, roof}].
static func plan(site: Site) -> Array:
	var old: Dictionary = _plans.get(site.id, {})
	if old.get("track") == site.track:
		return old.stands
	var out := []
	var t := site.track
	for s: Array in Road.site_data(site).get("stands", []):
		var side := float(s[0])
		var i0 := roundi(float(s[1]) / t.seg_len)
		var i1 := roundi(float(s[2]) / t.seg_len)
		var rows := int(s[3])
		var gap := DEEP + float(s[4]) + 1.2  # (1.2 m of walkway before the first row)
		var a := _edge(t, i0, side)
		var e := _edge(t, i1, side)
		if side > 0.0:
			var h := a
			a = e
			e = h
		var x := Vector3(e.x - a.x, 0.0, e.z - a.z)
		var n := floori(x.length() / 5.0)
		x = x.normalized()
		var z := x.cross(Vector3.UP)
		var out_by := 0.0
		var top := -INF
		for k in range(i0 - 2, i1 + 3):
			var p := _edge(t, k, side)
			out_by = maxf(out_by, (p - a).dot(z))
			top = maxf(top, p.y)
		var o := (a + e) * 0.5 - x * n * 2.5 + z * (out_by + gap)
		# the floor of the first row: clear of the ground under every row, and a little above the road, to see over the barrier
		var y := top + 0.45
		for u in range(0, n * 5 + 1, 5):
			for v in range(0, rows + 1, 2):
				var g := o + x * float(u) + z * (v * ROW)
				y = maxf(y, site.height(g.x, g.z) + 0.25 - v * RISE)
		out.append({"at": Transform3D(Basis(x, Vector3.UP, z), Vector3(o.x, y, o.z)), "n": n, "rows": rows, "color": SEAT_COL.get(s[5], SEAT_COL.blue), "roof": int(s[6]) > 0})
	_plans[site.id] = {"track": t, "stands": out}
	return out


static func _edge(t: BuiltTrack, k: int, side: float) -> Vector3:
	var i := t.wrap(k)
	return Vector3(t.px[i] + t.nx[i] * side * t.hw[i], t.py[i] - side * t.hw[i] * tan(t.bank[i]), t.pz[i] + t.nz[i] * side * t.hw[i])


static func _stand(b: Kit.Batch, site: Site, s: Dictionary) -> void:
	var at: Transform3D = s.at
	var blocks := int(s.rows) / 4
	var high := RISE * FOUR
	var deep := ROW * FOUR
	var row := int(abs(at.origin.x)) % 8
	var put := func(piece: String, p: Vector3, basis := Basis.IDENTITY, tint := Color.WHITE, old := 0.15) -> void:
		b.add(piece, at * Transform3D(basis, p), tint, old)
	var low := func(x: float, z: float) -> float:
		var p := at * Vector3(x, 0.0, z)
		return site.height(p.x, p.z) - at.origin.y
	var dark: Color = [Color(0.045, 0.075, 0.16), Color(0.52, 0.53, 0.52), Color(0.055, 0.057, 0.062), Color(0.03, 0.115, 0.10)][int(abs(at.origin.z)) % 4]
	for k in int(s.n):
		var x := (k + 0.5) * 5.0
		for r in blocks:
			var z := r * deep
			put.call("stand_aisle" if k % 3 == 1 else "stand_rows", Vector3(x, r * high, z), Basis.IDENTITY, s.color, 0.2)
			# the scaffold under it, down into the ground
			var y := r * high - 0.35
			var g: float = minf(low.call(x, z), low.call(x, z + deep)) - 0.3
			while y > g and r > 0:
				put.call("stand_scaffold", Vector3(x, y - 2.0, z))
				y -= 2.0
		var back := blocks * deep
		put.call("stand_front", Vector3(x, 0.0, 0.0))
		put.call("stand_back", Vector3(x, blocks * high, back + 0.05))
		# printed cloth on the front railing and along the back, dark cloth down behind
		for q in 2:
			var w := k * 2 + q
			var cell := Color(3 - w % 4, row, 0.0)
			put.call("banner", Vector3(x - 1.25 + q * 2.5, -0.02, -1.19), Basis.from_scale(Vector3(1.25, 1.0, 1.0)), cell, 0.1)
			put.call("banner", Vector3(x - 1.25 + q * 2.5, blocks * high + 0.05, back - 0.02), Basis.from_scale(Vector3(1.25, 1.0, 1.0)), Color(3 - w % 4, (row + 3) % 8, 0.0), 0.1)
		var foot: float = minf(low.call(x - 2.5, back), low.call(x + 2.5, back)) - 0.2
		put.call("scrim", Vector3(x, foot, back + 0.12), Basis.from_scale(Vector3(1.0, blocks * high - foot + 1.1, 1.0)), dark)
		# the name again, large, for the road behind the stand
		if blocks * high - foot > 3.0:
			for q in 2:
				put.call("banner", Vector3(x + 1.25 - q * 2.5, blocks * high - 1.15, back + 0.2), Basis(Vector3.UP, PI).scaled_local(Vector3(1.25, 2.0, 1.0)), Color(3 - (k * 2 + 1 - q) % 4, (row + 5) % 8, 0.0), 0.15)
		var f0: float = minf(low.call(x - 2.5, -1.15), low.call(x + 2.5, -1.15)) - 0.2
		if f0 < -0.15:
			put.call("scrim", Vector3(x, f0, -1.14), Basis.from_scale(Vector3(1.0, -f0, 1.0)), dark)
		if s.roof:
			var ry := blocks * high + 2.6
			for r in blocks:
				put.call("stand_roof", Vector3(x, ry - (blocks - 1 - r) * 0.30, r * deep))
			for z: float in [0.55 * back, back - 0.05]:
				var floor_y := (z / ROW) * RISE
				var ty := ry - (blocks - 1) * 0.30 + z / deep * 0.30 - 0.36
				put.call("pole", Vector3(x - 2.5, floor_y, z), Basis.from_scale(Vector3(1.3, ty - floor_y, 1.3)))
	# the sides: railings, and cloth down to the ground
	for e: float in [0.0, s.n * 5.0]:
		for r in blocks:
			var z := r * deep
			put.call("stand_side", Vector3(e, r * high, z))
			var foot: float = minf(low.call(e, z), low.call(e, z + deep)) - 0.2
			var h := r * high + 0.55 - foot
			put.call("scrim", Vector3(e, foot, z + deep * 0.5), Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(deep / 5.0, h, 1.0)), dark)


# ---- the pits ----------------------------------------------------------------------

static func _pits(root: Node3D, b: Kit.Batch, site: Site, c: TrackCtx, line: Dictionary, p: Dictionary) -> void:
	var t := c.track
	var side := float(p.side)
	var s0 := float(p.from)
	var s1 := float(p.to)
	var lane := float(p.lane)
	# how much the ground there stands above the road's edge: the lane lies on it
	var lift := 0.05
	var s := s0
	while s <= s1:
		var i := t.wrap(roundi(s / t.seg_len))
		for q: float in [2.0, lane, lane + 7.0]:
			var g := c.P(i, side * (t.hw[i] + DEEP + q))
			lift = maxf(lift, minf(site.height(g.x, g.z) - c.edge_y(i, side) + 0.05, 0.6))
		s += 6.0
	# the lane: its own asphalt, a white line along the garages, the boxes
	var m := RoadMesh.new(c, line)
	var over := RoadMesh.new(c, line)
	var o0 := func(q: float) -> float: return side * (m.hw(q) + DEEP + (0.0 if side < 0.0 else lane + 0.6))
	var o1 := func(q: float) -> float: return side * (m.hw(q) + DEEP + (lane + 0.6 if side < 0.0 else 0.0))
	m.strip(s0 - 6.0, s1 + 6.0, o0, o1, Color.WHITE, Vector4.ZERO, lift)
	var band := func(a: float, e: float, f: float, w: float, col: Color, worn: float) -> void:
		over.strip(a, e, func(q: float) -> float: return side * (m.hw(q) + DEEP + f) + w * 0.5, func(q: float) -> float: return side * (m.hw(q) + DEEP + f) - w * 0.5, col, Vector4(worn, 0, 0, 0), lift + 0.006)
	band.call(s0 - 6.0, s1 + 6.0, lane * 0.52, 0.12, Road.WHITE, 0.15)
	band.call(s0 - 6.0, s1 + 6.0, 1.1, 0.10, Road.YELLOW, 0.2)
	band.call(s0 - 6.0, s1 + 6.0, lane + 0.1, 0.10, Road.WHITE, 0.15)
	var e := Barriers.Edge.new(c, side, DEEP + lane + 0.6)
	var wall := Barriers.Edge.new(c, side, DEEP + 0.06)
	var n := floori((s1 - s0) / 5.0)
	var k := t.wrap(roundi(s0 / t.seg_len))
	var from := e.m[k]
	var colors := [Color(0.04, 0.10, 0.34), Color(0.55, 0.03, 0.03), Color(0.03, 0.30, 0.26), Color(0.80, 0.80, 0.78), Color(0.72, 0.30, 0.02), Color(0.03, 0.03, 0.035), Color(0.10, 0.32, 0.55), Color(0.62, 0.48, 0.02), Color(0.04, 0.22, 0.09), Color(0.32, 0.05, 0.32)]
	var turn := e.m[e.m.size() - 1]
	var up := Vector3(0.0, lift, 0.0)
	var last := Transform3D.IDENTITY
	for q in n:
		var r0 := e.at(fposmod(from + q * 5.0, turn), 0)
		var r1 := e.at(fposmod(from + (q + 1) * 5.0, turn), 0)
		var x: Transform3D = Barriers.place_piece(r0[0], r1[0], side, 5.0)
		x.origin.y = maxf(r0[0].y, r1[0].y) + lift
		x.basis = Basis(x.basis.z.cross(Vector3.UP) * -1.0, Vector3.UP, x.basis.z)
		var team := q / 3
		var col: Color = colors[team % colors.size()]
		b.add("pit_shut" if q % 3 == 2 and team % 2 == 1 else "pit_bay", x, col, 0.08)
		if (q + 1) % 7 < 5:
			b.add("pit_awning", x.translated_local(Vector3(0.0, 10.73, 1.2)), Color(0.85, 0.85, 0.83) if (q / 7) % 2 == 0 else col, 0.05)
		if q == 0:
			b.add("pit_end", x.translated_local(Vector3(2.5 if side > 0.0 else -2.5, 0.0, 0.0)), col, 0.1)
		last = x
		# names over the garages and on the balconies
		for w in 2:
			b.add("banner", x * Transform3D(Basis.from_scale(Vector3(1.2, 0.56, 1.0)), Vector3(-1.25 + w * 2.5, 3.30, -0.02)), Color(3 - posmod(q * 2 + w, 4), team % 8, 0.0), 0.05)
		# the team's box on the lane, its stand at the wall
		if q % 3 == 1:
			var ss := s0 + (q + 0.5) * 5.0
			band.call(ss - 6.0, ss + 6.0, lane * 0.52 + 0.5, 0.10, Road.YELLOW if team % 2 else Road.WHITE, 0.15)
			var end := wall.m[wall.m.size() - 1]
			var rw := wall.at(fposmod(wall.m[k] + (q + 0.5) * 5.0 - 1.0, end), 0)
			var rv := wall.at(fposmod(wall.m[k] + (q + 0.5) * 5.0 + 1.0, end), 0)
			var y: Transform3D = Barriers.place_piece(rw[0], rv[0], side, 2.0)
			b.add("pit_perch", y.translated(up), col, 0.08)
	b.add("pit_end", last.translated_local(Vector3(-2.5 if side > 0.0 else 2.5, 0.0, 0.0)), colors[0], 0.1)
	# blocks across the lane's ends
	for q: float in [s0 - 5.0, s1 + 5.0]:
		var i := t.wrap(roundi(q / t.seg_len))
		var d := 1.0 if q < s0 else -1.0
		var y := Vector3.UP
		var z := -Vector3(t.tx[i], 0.0, t.tz[i]) * d
		var f := Basis(y.cross(z), y, z)
		var w := 0
		while w * 2.0 + 1.0 < lane + 0.4:
			b.add("tecpro", Transform3D(f, c.P(i, side * (t.hw[i] + DEEP + 1.0 + w * 2.0), lift)), Barriers.TECPRO[(w * 2 + 1) % 6], 0.2)
			w += 1
	m.nor.fill(Vector3.UP)
	# (the lane isn't the road's gutter, and has its own dark line down the middle of its fast half)
	for r: RoadMesh in [m, over]:
		for v in r.uv.size():
			r.c0[v * 4] = signf(r.uv[v].x) * (r.c0[v * 4 + 3] + DEEP + lane * 0.28)
			r.c0[v * 4 + 1] = 0.35
			r.c0[v * 4 + 2] = 0.1
			r.c0[v * 4 + 3] = 100.0
	root.add_child(m.instance(Road.mat("asphalt"), "pit-lane"))
	root.add_child(over.instance(Road.mat("overlay"), "pit-lane-paint"))


# ---- finding room ------------------------------------------------------------------

## Looks for free ground: not on the road, not in a house, a stand, the pits or someone else's square, not in the water.
class Placer:
	var site: Site
	var c: TrackCtx
	var data: Dictionary
	var lap := 0.0
	var houses: Array = []  # [AABB as Rect2, ring]
	var taken: Array = []
	var keep: Array = []
	var rng := RandomNumberGenerator.new()

	func _init(p_site: Site, p_c: TrackCtx, p_data: Dictionary) -> void:
		site = p_site
		c = p_c
		data = p_data
		lap = c.count * c.track.seg_len
		keep = data.get("keep_out", [])
		rng.seed = c.seed + 21
		for h: Dictionary in site.json("buildings").buildings:
			if float(h.d) < 45.0:
				_ring(houses, h.ring)
		for a in Self.areas(site):
			var r := Rect2(a[0], Vector2.ZERO)
			for p in a:
				r = r.expand(p)
			taken.append([r.grow(0.5), a])

	func _ring(into: Array, ring: Array) -> void:
		var pts := PackedVector2Array()
		for p: Array in ring:
			pts.append(Vector2(p[0], p[1]))
		var r := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			r = r.expand(p)
		into.append([r.grow(0.6), pts])

	## True when a round thing of radius r may stand at (x, z).
	func clear(x: float, z: float, r := 0.4, stands := true) -> bool:
		if site.near(x, z, 25.0).d < DEEP + r * 0.5:
			return false
		for k: Array in keep:
			if Vector2(x - float(k[0]), z - float(k[1])).length() < float(k[2]):
				return false
		var p := Vector2(x, z)
		for list: Array in ([houses, taken] if stands else [houses]):
			for h: Array in list:
				if (h[0] as Rect2).has_point(p) or (h[0] as Rect2).grow(r).has_point(p):
					for q: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
						if Geometry2D.is_point_in_polygon(p + q, h[1]):
							return false
		return true

	func bare(s: float) -> bool:
		for r: Array in data.get("tunnels", []) + data.get("bare", []):
			if s > float(r[0]) and s < float(r[1]):
				return true
		return false

	## The barrier frame at s (x along, z away from the road, the origin on the road's edge) for a side.
	func frame(s: float, side: float) -> Transform3D:
		var t := c.track
		var i := c.wrap(roundi(s / t.seg_len))
		var z := Vector3(t.nx[i], 0.0, t.nz[i]).normalized() * side
		return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), c.P(i, side * t.hw[i]))

	## A level, free rectangle (x -w..w, z z0..z1 in the barrier's frame) as near as possible to s: its frame, on the ground;
	## null when there is none within 40 m.
	func room(s: float, side: float, w: float, z0: float, z1: float, slope := 0.7) -> Variant:
		for k in 41:
			var q := s + (k + 1) / 2 * 2.0 * (1.0 if k % 2 else -1.0)
			var f := frame(q, side)
			var lo := INF
			var hi := -INF
			var ok := not bare(fposmod(q, lap))
			for u: float in [-w, 0.0, w]:
				for v: float in [maxf(z0, DEEP + 0.2), (z0 + z1) * 0.5, z1]:
					if not ok:
						break
					var p := f * Vector3(u, 0.0, v)
					ok = clear(p.x, p.z, 0.35)
					var g := site.height(p.x, p.z)
					lo = minf(lo, g)
					hi = maxf(hi, g)
			if ok and hi - lo < slope and absf(hi - f.origin.y) < 1.6:
				f.origin.y = maxf(hi, f.origin.y - 0.3) if hi - f.origin.y < 0.3 else hi
				taken.append(_mark(f, w, z0, z1))
				return f
		return null

	func _mark(f: Transform3D, w: float, z0: float, z1: float) -> Array:
		var a := Self._ground(f, -w, w, z0, z1)
		var r := Rect2(a[0], Vector2.ZERO)
		for p in a:
			r = r.expand(p)
		return [r.grow(0.5), a]


# ---- posts, lamps, signs, street furniture ---------------------------------------------

const ROOM := {"marshal": [2.3, 1.0, 2.5], "camera": [0.9, 1.05, 2.8], "crane": [2.4, 1.2, 5.0], "big_screen": [3.9, 1.2, 3.6]}


static func _post(b: Kit.Batch, place: Placer, p: Array) -> void:
	var piece := String(p[0])
	var r: Array = ROOM[piece]
	var f: Variant = place.room(float(p[2]), float(p[1]), r[0], r[1], r[2], 1.0)
	if f == null:
		return
	b.add(piece, (f as Transform3D).translated_local(Vector3(0.0, 0.0, 1.0 if piece == "big_screen" else 0.0)), Color.WHITE, 0.2)


## Along the whole lap, wherever there is room: extinguishers on the barriers, street lamps, signals at the
## crossings, signs. The street goes on behind the barriers.
static func _along(b: Kit.Batch, place: Placer) -> void:
	var c := place.c
	var rng := place.rng
	var s := 14.0
	while s < place.lap:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		if not c.near_gate(c.wrap(roundi(s / c.track.seg_len)), 3):
			b.add("extinguishers", place.frame(s, side), Color.WHITE, 0.1)
		s += rng.randf_range(38.0, 62.0)
	for side: float in [1.0, -1.0]:
		s = 8.0 if side > 0.0 else 21.0
		while s < place.lap:
			if not place.bare(s):
				var f := place.frame(s, side)
				for z: float in [2.0, 1.5, 3.0]:
					var p := f * Vector3(0.0, 0.0, z)
					var g := place.site.height(p.x, p.z)
					if absf(g - f.origin.y) < 1.8 and place.clear(p.x, p.z, 0.75):
						b.add("lamp", Transform3D(f.basis.rotated(Vector3.UP, PI / 2.0), Vector3(p.x, g, p.z)), Color.WHITE, 0.1)
						break
			s += 27.0
	var crossings: Array = place.site.json("furniture").crossings if FileAccess.file_exists(place.site.path("furniture.json")) else []
	for q: float in crossings:
		for side: float in [1.0, -1.0]:
			if rng.randf() < 0.7 and not place.bare(q):
				var f := place.frame(q - side * 2.4, side)
				_stand_up(b, place, "signal" if fmod(q, 5.0) < 3.0 else "sign", f, 1.35, rng, side, Color(5, 4, 0))
	s = 33.0
	while s < place.lap:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		if not place.bare(s):
			var kind := rng.randi_range(0, 9)
			if kind < 6:
				_stand_up(b, place, "sign", place.frame(s, side), 1.4, rng, side, [Color(5, 2, 0), Color(6, 2, 0), Color(7, 2, 0), Color(5, 3, 0), Color(7, 3, 0), Color(6, 4, 0), Color(7, 4, 0)][rng.randi_range(0, 6)])
			elif kind < 8:
				_stand_up(b, place, "sign_board", place.frame(s, side), 2.6, rng, side, Color(4 * rng.randi_range(0, 1), rng.randi_range(5, 6), 0))
			else:
				_stand_up(b, place, "sign_street", place.frame(s, side), 1.6, rng, side, Color(4 * rng.randi_range(0, 1), 7.0 + 0.5 * rng.randi_range(0, 1), 0))
		s += rng.randf_range(24.0, 52.0)


## A post behind the barrier facing the street's traffic (half of it comes the other way: this is no one-way street).
static func _stand_up(b: Kit.Batch, place: Placer, piece: String, f: Transform3D, z: float, rng: RandomNumberGenerator, side: float, cell: Color) -> void:
	var p := f * Vector3(0.0, 0.0, z)
	var g := place.site.height(p.x, p.z)
	if absf(g - f.origin.y) > 1.8 or not place.clear(p.x, p.z, 1.3 if piece == "sign_board" else 0.4):
		return
	# (what faces the drivers: against the way they go)
	var turn := -PI / 2.0 * side if rng.randf() < 0.75 else PI / 2.0 * side
	b.add(piece, Transform3D(f.basis.rotated(Vector3.UP, turn + rng.randf_range(-0.12, 0.12)), Vector3(p.x, g, p.z)), cell, 0.1)


static func _furniture(b: Kit.Batch, place: Placer) -> void:
	if not FileAccess.file_exists(place.site.path("furniture.json")):
		return
	var pieces := {"bench": "bench", "bollard": "bollard", "bin": "bin", "hydrant": "hydrant", "lamp": "lamp", "signal": "signal"}
	for it: Array in place.site.json("furniture").items:
		if pieces.has(it[0]) and place.clear(it[1], it[2], 0.3):
			b.add(pieces[it[0]], Transform3D(Basis(Vector3.UP, float(it[3])), Vector3(it[1], place.site.height(it[1], it[2]), it[2])), Color.WHITE, 0.1)
