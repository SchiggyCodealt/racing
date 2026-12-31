## road_walls.gd (v8.3): the barriers of the walled tracks: along every metre of both edges something a car bounces off, its face at
## the road's edge (track.hw, where the car is stopped).
## ------------------------------------------------------------------
## Kit pieces of 2 m end to end, measured out along the edge (world/real/barriers.gd Edge). What stands where is road_plan.gd's; a kind:
##   club, armco      three steel rails, the middle one in the club's two colours / bare       rail, rail_posts  one low rail; + white posts
##   white            the speedway's painted wall with its steel tubes, a tall curved fence    step, step_noise(_b)  a motorway's; + a noise wall
##   concrete, tecpro, tyres, bales    street circuit blocks, plastic blocks, belted tyres, straw bales two high
##   lego, lego_high  a quarry's blocks, one row or two;   rw  red and white blocks filled with water;   ramp  painted planks
##   stone, parapet, wood, sea         dry stone, a capped wall, logs, the promenade's wall with its rail
##   gate             an opening closed with striped blocks
extends RefCounted

const RoadLook = preload("res://world/wild/road_look.gd")
const Plan = preload("res://world/wild/road_plan.gd")
const RoadKit = preload("res://world/wild/road_kit.gd")
const Barriers = preload("res://world/real/barriers.gd")
const PIECE := 2.0
const RED := Color(0.62, 0.035, 0.03)
const WHITE := Color(0.86, 0.86, 0.84)
const YELLOW := Color(0.80, 0.52, 0.03)
## how deep each kind is, m: what stands behind it keeps clear (depth())
const DEEP := {"club": 0.40, "armco": 0.40, "rail": 0.50, "rail_posts": 0.70, "white": 0.62, "step": 0.62, "step_noise": 1.55, "step_noise_b": 1.55, "concrete": 0.70, "tecpro": 1.0, "tyres": 1.05,
	"bales": 0.65, "lego": 0.95, "lego_high": 0.95, "rw": 0.60, "ramp": 0.25, "stone": 0.60, "parapet": 0.60, "wood": 0.50, "sea": 0.50, "gate": 0.75}
const PRINTED := ["club", "armco", "concrete", "tecpro"]

var k: RoadLook
var p: Plan
var b: RoadKit.Batch
var club: Array[Color] = []
var belts: Array[Color] = []
var rng := RandomNumberGenerator.new()


static func build(root: Node3D, look: RoadLook) -> void:
	var s := new()
	s.k = look
	s.p = look.plan
	s.b = RoadKit.Batch.new(RoadKit.of(look), 200.0 if look.c.segs * look.t.seg_len < 6500.0 else 280.0)
	for h: String in look.place.club:
		s.club.append(Color.html(h).srgb_to_linear())
	for h: String in look.place.belts:
		s.belts.append(Color.html(h).srgb_to_linear())
	for side: float in [1.0, -1.0]:
		if look.circuit:
			break
		s.rng.seed = look.c.seed + (3 if side > 0.0 else 5)
		s._side(side)
	if look.circuit:  # (v8.4) set back from the road, where the physics have them
		var q := 0
		for f: Dictionary in look.t.fences:
			s.rng.seed = look.c.seed + q * 7 + 3
			s._line(Line.new(look, f), bool(f.closed))
			q += 1
	if not look.t.closed:
		s._end(1, -1.0)
		s._end(look.t.count - 2, 1.0)
	s.b.build(root, "barriers")


## How far out from the edge the barrier reaches at sample i.
static func depth(look: RoadLook, i: int, side: float) -> float:
	var d: float = DEEP.get(look.plan.walls(side)[i], 0.6)
	return maxf(d, 1.0) if look.plan.fenced(side)[i] != 0 else d


func _side(side: float) -> void:
	var e := Barriers.Edge.new(k.c, side)
	var kinds := p.walls(side)
	var fences := p.fenced(side)
	var i := 0
	while i < k.c.segs:
		var j := i
		while j < k.c.segs and kinds[j] == kinds[i] and fences[j] == fences[i]:
			j += 1
		_run(e, i, j, kinds[i], fences[i] != 0)
		i = j


## (v8.4) One barrier of a real circuit, set back from the road (BuiltTrack.fences), as Barriers.Edge has the road's edge.
class Line:
	var side := 1.0
	var pts := PackedVector3Array()
	var out := PackedVector3Array()
	var m := PackedFloat32Array()
	var idx := PackedInt32Array()

	func _init(k: RoadLook, f: Dictionary) -> void:
		var t := k.t
		side = f.side
		var p: PackedFloat32Array = f.pts
		var n := p.size() / 2
		var i := t.wrap(int(f.from) - (0 if f.closed else roundi(TrackBuilder.FENCE_LEAD / t.seg_len)))
		for q in n:
			var v := Vector2(p[q * 2], p[q * 2 + 1])
			# (the sample it belongs to: on from the last one's while that comes nearer)
			for step in 40:
				var u := t.wrap(i + 1)
				if (v.x - t.px[i]) * t.tx[i] + (v.y - t.pz[i]) * t.tz[i] < t.seg_len * 0.5 or u == i:
					break
				i = u
			var e := absf((v.x - t.px[i]) * t.nx[i] + (v.y - t.pz[i]) * t.nz[i]) - t.hw[i]
			var at := k.edges.ground(i, side, e)
			at = Vector3(v.x, at.y, v.y)
			# (inside a tight bend the line may run back on itself)
			if not pts.is_empty():
				var d := at - pts[pts.size() - 1]
				if d.x * t.tx[i] + d.z * t.tz[i] < 0.12:
					continue
			m.append(0.0 if pts.is_empty() else m[m.size() - 1] + pts[pts.size() - 1].distance_to(at))
			pts.append(at)
			idx.append(i)
		for q in pts.size():
			var d := pts[mini(q + 1, pts.size() - 1)] - pts[maxi(q - 1, 0)]
			out.append(Vector3(d.z, 0.0, -d.x).normalized() * side)

	func at(d: float, k: int) -> Array:
		while k < pts.size() - 2 and m[k + 1] < d:
			k += 1
		var f := clampf((d - m[k]) / maxf(m[k + 1] - m[k], 1e-4), 0.0, 1.0)
		return [pts[k].lerp(pts[k + 1], f), k, out[k].lerp(out[k + 1], f).normalized()]


func _line(e: Line, closed: bool) -> void:
	var n := e.pts.size() - 1
	if n < 2:
		return
	var kinds := p.walls(e.side)
	var fences := p.fenced(e.side)
	# (its leads are of the kind of its ends)
	var of := PackedStringArray()
	var net := PackedByteArray()
	var last := ""
	for q in n + 1:
		var w := kinds[e.idx[q]]
		last = w if w != "" else last
		of.append(last)
		net.append(fences[e.idx[q]] if w != "" else 0)
	for q in range(n, -1, -1):
		if of[q] == "":
			of[q] = of[mini(q + 1, n)] if of[mini(q + 1, n)] != "" else "armco"
	var i := 0
	while i < n:
		var j := i
		while j < n and of[j] == of[i] and net[j] == net[i]:
			j += 1
		_run(e, i, j, of[i], net[i] != 0)
		i = j
	if closed:
		return
	# an open end: tyres, bolted together, round its nose
	for o in 2:
		var q := 0 if o == 0 else n
		var way := (e.pts[1] - e.pts[0] if o == 0 else e.pts[n - 1] - e.pts[n]).normalized()
		for u in 4:
			var at := e.pts[q] - way * (0.38 + 0.62 * (u / 2)) + e.out[q] * (0.05 + 0.62 * (u % 2))
			at.y = k.site.height(at.x, at.z)
			b.add("tyre_stack", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at), Color.WHITE, 0.0, rng.randf_range(0.2, 0.6))


func _run(e: Variant, i: int, j: int, kind: String, fence: bool) -> void:
	var length: float = e.m[j] - e.m[i]
	var n := maxi(1, roundi(length / PIECE))
	var q0 := i
	var a: Vector3 = e.pts[i]
	var oa: Vector3 = e.out[i]
	var share := float(k.place.get("banner", 0.0)) if PRINTED.has(kind) else 0.0
	var row := rng.randi_range(0, 7)
	var run := 0
	var left := 0
	var bare := rng.randi_range(0, 6)
	var tone := rng.randi_range(0, 2)
	for q in n:
		var r: Array = e.at(e.m[i] + length * (q + 1) / n, q0)
		var at: Vector3 = r[0]
		q0 = r[1]
		var o: Vector3 = r[2]
		var x := Barriers.place_piece(a, at, e.side)
		var here: int = e.idx[q0] if k.circuit else k.c.wrap(q0)
		var sharp := absf(k.c.kappa[here]) > 0.012
		var old := clampf(0.25 + rng.randf() * 0.45 + (0.2 if sharp else 0.0), 0.05, 0.95)
		if share > 0.0 and left == 0 and bare == 0:
			run = mini(4 * rng.randi_range(2, 7), n - q - (n - q) % 4)
			left = run
			bare = 1 + roundi(rng.randf_range(0.4, 1.6) * 16.0 * (1.0 - share) / maxf(share, 0.05))
			row = (row + rng.randi_range(1, 7)) % 8
		var printed := left > 0
		if printed:
			var w := (run - left) % 4
			b.add("banner", x, Color(w if e.side > 0.0 else 3 - w, row, 0.0), 0.0, old)
			left -= 1
		elif bare > 0:
			bare -= 1
		match kind:
			"club":
				b.add("armco_back" if printed else "armco_paint", x, club[(q / 2) % club.size()], 0.0, old)
			"armco":
				b.add("armco_back" if printed else "armco", x, Color.WHITE, 0.0, old)
				if q % 5 == 2 and k.place.get("reflectors", false) and not printed:
					b.add("reflector", x, Color.WHITE, 0.0, 0.1)
			"white":
				b.add("white_wall", x, club[0], 0.0, old * 0.6)
			"step", "step_noise", "step_noise_b":
				b.add("step", x, Color.WHITE, 0.0, old)
				if kind != "step" and q % 2 == 1 and q > 0 and q < n - 1:
					var y := x.translated_local(Vector3(-1.0, 0.0, 0.0))
					# (on the outside of a bend the panels are stretched to meet)
					y.basis.x *= 1.0 + 1.35 * maxf(-k.c.kappa[here] * e.side, 0.0)
					b.add("noise_a" if kind == "step_noise" else "noise_b", y, [Color(0.36, 0.44, 0.42), Color(0.46, 0.47, 0.50), Color(0.40, 0.46, 0.55)][tone], 0.0, old * 0.7)
			"concrete":
				b.add("block_a" if q % 2 == 0 else "block_b", x, Color.WHITE, 0.0, old)
				if not printed and (not k.circuit or sharp):
					b.add("block_paint", x, club[(q / 2) % 2], 0.0, old)
			"tecpro":
				b.add("tecpro", x, [belts[1], belts[1], belts[0]][q % 3], 0.0, old)
				b.add("armco_back", Barriers.place_piece(a + oa * 0.6, at + o * 0.6, e.side), Color.WHITE, 0.0, 0.2)
			"tyres":
				b.add("belt_wall", x, belts[q % 2], 0.0, old)
				b.add("armco_back", Barriers.place_piece(a + oa * 0.66, at + o * 0.66, e.side), Color.WHITE, 0.0, 0.2)
			"bales":
				_bales(x, q == 0 or q == n - 1)
			"lego", "lego_high":
				b.add("lego_a" if kind == "lego" else "lego_b", x, Color.WHITE, 0.0, old)
				if sharp or q % 6 == 0:
					b.add("block_paint", x.translated_local(Vector3(0.0, -0.18, 0.012)), club[(q / 2) % 2], 0.0, 0.7)
			"rw":
				b.add("rw", x, club[0], 0.0, old * 0.8)
			"ramp":
				b.add("ramp_rail", x, club[q % 2], 0.0, old)
			"stone":
				b.add(["stone_a", "stone_b", "stone_c", "stone_b"][q % 4], x, Color.WHITE, 0.0, old)
			"parapet":
				b.add("parapet_a" if q % 2 == 0 else "parapet_b", x, Color.WHITE, 0.0, old)
			"wood":
				b.add("wood_a" if q % 2 == 0 else "wood_b", x, Color.WHITE, 0.0, old)
				if q == n - 1 or q == 0:
					b.add("wood_post", x.translated_local(Vector3(0.98 if q > 0 else -0.98, 0.0, 0.0)), Color.WHITE, 0.0, old)
			"sea":
				b.add("sea_wall", x, Color.WHITE, 0.0, old * 0.6)
			"gate":
				b.add("block", x, Color.WHITE, 0.0, old)
				b.add("block_paint", x.translated_local(Vector3(0.0, -0.12, 0.17)), club[q % 2], 0.0, old)
			_:
				b.add("rail_a" if q % 2 == 0 else "rail_b", x, Color.WHITE, 0.0, old)
				if q % 6 == 3:
					b.add("reflector", x, Color.WHITE, 0.0, 0.1)
				if kind == "rail_posts" and q % 2 == 0:
					b.add("white_post", x, Color.WHITE, 0.0, old * 0.5)
		if fence:
			if kind == "white":
				b.add("oval_net", Barriers.place_piece(a + oa * 0.34, at + o * 0.34, e.side).translated_local(Vector3(0.0, 0.0, -0.34)))
				if q % 2 == 0:
					b.add("oval_post", x.translated_local(Vector3(-1.0, 0.0, 0.0)), Color.WHITE, 0.0, 0.2)
			else:
				var by := 0.35 if ["tyres", "tecpro", "lego", "lego_high"].has(kind) else 0.0
				b.add("fence_net", Barriers.place_piece(a + oa * (0.545 + by), at + o * (0.545 + by), e.side).translated_local(Vector3(0.0, 0.0, -0.545)))
				if q % 2 == 0:
					b.add("fence_post", x.translated_local(Vector3(-1.0, 0.0, by)), Color.WHITE, 0.0, 0.2)
		a = at
		oa = o


## Straw bales along the edge, two high, their joints apart.
func _bales(x: Transform3D, end: bool) -> void:
	for h in 2:
		for q in 2:
			if h == 1 and end and q == 0:
				continue
			var y := x * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.04, 0.04)), Vector3(-0.5 + q + (0.5 if h == 1 else 0.0), -0.03 + h * 0.455, 0.27 + rng.randf_range(-0.01, 0.04)))
			b.add("straw", y, Color.WHITE, 0.0, rng.randf_range(0.2, 0.7))


## A sprint's road ends: striped blocks right across it.
func _end(i: int, way: float) -> void:
	var t := k.t
	var z := Vector3(t.tx[i], 0.0, t.tz[i]).normalized() * way
	var n := ceili(t.hw[i] + 0.6)
	for q in n:
		var x := Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), k.c.P(i, ((q + 0.5) * 2.0 / n - 1.0) * (t.hw[i] + 0.6)))
		x.basis.x *= (t.hw[i] + 0.6) / n
		b.add("block", x, Color.WHITE, 0.0, 0.4)
		b.add("block_paint", x.translated_local(Vector3(0.0, -0.12, 0.17)), RED if q % 2 == 0 else WHITE, 0.0, 0.4)
