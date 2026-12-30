## road_barriers.gd (v8.2): the barriers along the asphalt of the off-road tracks (track.fences: where the car hits them).
## ------------------------------------------------------------------
## Kit pieces of 2 m end to end, their inner face on the line, measured out so there are no gaps. What stands there is the place's
## (RoadLook.PLACES "barriers"): the first kind where the land falls away beside the road, the second elsewhere:
##   rail, rail_wood, rail_rust   a steel guardrail on steel or timber posts
##   wood                         two round logs on posts;   blocks   concrete, every other one striped
##   stone, parapet               a dry stone wall; a lower one capped with slabs
## An open end leads away from the road; its last metres are straw bales or tyre stacks.
extends RefCounted

const RoadLook = preload("res://world/wild/road_look.gd")
const RoadKit = preload("res://world/wild/road_kit.gd")
const Barriers = preload("res://world/real/barriers.gd")
const PIECE := 2.0
const SOFT := 7.0       # m of bales or tyres at an open end
const RED := Color(0.62, 0.035, 0.03)
const WHITE := Color(0.86, 0.86, 0.84)
const YELLOW := Color(0.80, 0.52, 0.03)
const RUSTY := Color(0.80, 0.70, 0.62)


## One barrier's line, measured in metres.
class Line:
	var side := 1.0
	var closed := false
	var pts := PackedVector3Array()
	var idx := PackedInt32Array()
	var m := PackedFloat32Array()

	func _init(k: RoadLook, f: Dictionary) -> void:
		var t := k.t
		side = f.side
		closed = f.closed
		var lead: int = 0 if closed else roundi(TrackBuilder.FENCE_LEAD / t.seg_len)
		var a := int(f.from)
		var b := int(f.to)
		for i in range(a - lead, b + lead + 1):
			if not t.closed and (i < 0 or i >= t.count):
				continue
			var u := float(maxi(maxi(a - i, i - b), 0)) / maxi(lead, 1)
			var p := k.edge(t.wrap(i), side, TrackBuilder.FENCE_FLARE * u * u)
			m.append(0.0 if pts.is_empty() else m[m.size() - 1] + Vector2(p.x - pts[pts.size() - 1].x, p.z - pts[pts.size() - 1].z).length())
			pts.append(p)
			idx.append(t.wrap(i))

	func length() -> float:
		return m[m.size() - 1]

	## The point d m along: [point, sample]; k: where to begin looking.
	func at(d: float, k: int) -> Array:
		while k < pts.size() - 2 and m[k + 1] < d:
			k += 1
		return [pts[k].lerp(pts[k + 1], clampf((d - m[k]) / maxf(m[k + 1] - m[k], 1e-4), 0.0, 1.0)), k]


static func build(root: Node3D, k: RoadLook) -> void:
	var b := RoadKit.Batch.new(RoadKit.of(k), 230.0)
	var kinds: Array = k.place.barriers
	var rng := RandomNumberGenerator.new()
	for f: Dictionary in k.t.fences:
		rng.seed = k.c.seed + int(f.from) * 2 + (1 if f.side > 0.0 else 0)
		_line(b, k, Line.new(k, f), kinds, rng)
	b.build(root, "barriers")


## Which of the two kinds at each point of the line: by how the land falls away behind it, in runs of 60 m or more.
static func _plan(k: RoadLook, l: Line) -> PackedByteArray:
	var n := l.pts.size()
	var fall := PackedFloat32Array()
	fall.resize(n)
	for q in n:
		var i := l.idx[q]
		var e := k.t.hw[i] + 11.0
		fall[q] = l.pts[q].y - k.site.height(k.t.px[i] + k.t.nx[i] * l.side * e, k.t.pz[i] + k.t.nz[i] * l.side * e)
	var out := PackedByteArray()
	out.resize(n)
	var run := 0
	var now := -1
	for q in n:
		var sum := 0.0
		for r in range(-15, 16):
			sum += fall[clampi(q + r, 0, n - 1)]
		var want := 0 if sum / 31.0 > 0.7 else 1
		if now < 0 or (want != now and (q - run) * k.t.seg_len > 60.0 and (n - q) * k.t.seg_len > 50.0):
			now = want
			run = q
		out[q] = now
	return out


static func _line(b: RoadKit.Batch, k: RoadLook, l: Line, kinds: Array, rng: RandomNumberGenerator) -> void:
	var t := k.t
	var plan := _plan(k, l)
	# (at the very ends of a sprint nothing drives past the end)
	var soft0 := 0.0 if l.closed or (not t.closed and l.idx[0] == 0) else SOFT
	var soft1 := 0.0 if l.closed or (not t.closed and l.idx[l.idx.size() - 1] == t.count - 1) else SOFT
	if soft0 > 0.0:
		_soft(b, k, l, 0.0, soft0, rng)
	if soft1 > 0.0:
		_soft(b, k, l, l.length() - soft1, l.length(), rng)
	var from := soft0 - (0.6 if soft0 > 0.0 else 0.0)
	var length := l.length() - soft1 + (0.6 if soft1 > 0.0 else 0.0) - from
	var n := maxi(1, roundi(length / PIECE))
	var a := l.at(from, 0)
	var was := ""
	for q in n:
		var p := l.at(from + length * (q + 1) / n, a[1])
		var i := l.idx[p[1]]
		var kind: String = kinds[plan[p[1]] % kinds.size()]
		var x := Barriers.place_piece(a[0], p[0], l.side)
		var snow := k.snow[i]
		var sharp := absf(k.c.kappa[i]) > 0.012
		var old := clampf(0.25 + rng.randf() * 0.5 + (0.2 if sharp else 0.0), 0.05, 0.95)
		var first := kind != was
		var next: String = kinds[plan[mini(p[1] + 2, plan.size() - 1)] % kinds.size()]
		match kind:
			"wood":
				b.add("wood_a" if q % 2 == 0 or first else "wood_b", x, Color.WHITE, snow, old)
				if q == n - 1 or next != kind:
					b.add("wood_post", x.translated_local(Vector3(0.98, 0.0, 0.0)), Color.WHITE, snow, old)
			"stone":
				b.add(["stone_a", "stone_b", "stone_c", "stone_b"][q % 4], x, Color.WHITE, snow, old)
			"parapet":
				b.add("parapet_a" if q % 2 == 0 else "parapet_b", x, Color.WHITE, snow, old)
			"blocks":
				var stripe: Color = YELLOW if k.place.get("yellow", false) else RED
				b.add("block_paint" if q % 2 == 0 else "block", x, stripe if sharp or (q / 2) % 2 == 0 else WHITE, snow, old)
			_:
				var tint := RUSTY if kind == "rail_rust" else Color.WHITE
				b.add(("rail_wood" if kind == "rail_wood" else "rail_a") if q % 2 == 0 or first else "rail_b", x, tint, snow, 0.95 if kind == "rail_rust" else old)
				if q % 6 == 3:
					b.add("reflector", x, Color.WHITE, snow, 0.1)
		was = kind
		a = p


## Bales or tyre stacks along the line from d0 to d1 m, two high.
static func _soft(b: RoadKit.Batch, k: RoadLook, l: Line, d0: float, d1: float, rng: RandomNumberGenerator) -> void:
	var bales := String(k.place.ends) == "bale"
	var step := 1.02 if bales else 0.63
	var n := floori((d1 - d0) / step)
	var at := 0
	for q in n:
		var u := l.at(d0 + (q + 0.5) * step, at)
		at = u[1]
		var v := l.at(d0 + (q + 0.5) * step + 0.3, at)
		var x := Barriers.place_piece(u[0], v[0], l.side, 0.3)
		x.basis = Basis(x.basis.z.cross(Vector3.UP) * -1.0, Vector3.UP, x.basis.z)
		x.origin = u[0]
		var snow := k.snow[l.idx[u[1]]]
		if bales:
			for h in 2:
				if h == 1 and (q == 0 or q == n - 1 or rng.randf() < 0.12):
					continue
				var y := x * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)), Vector3(rng.randf_range(-0.04, 0.04) + (0.45 if h == 1 else 0.0), -0.04 + h * 0.455, 0.29 + rng.randf_range(-0.02, 0.03)))
				b.add("bale", y, Color.WHITE, snow, rng.randf_range(0.2, 0.7))
		else:
			b.add("tyre_stack", x * Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(0.0, -0.03, 0.34)), RED if q % 2 == 0 else WHITE, snow, rng.randf_range(0.3, 0.8))
