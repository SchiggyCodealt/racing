## road_edges.gd (v8.4): what lies beside the road of a real circuit as it is drawn (docs/3d-circuits.md): BuiltTrack.edges (its kerbs,
## its run-off, how far out the barriers stand) made smooth along the road, and the ground out there.
## ------------------------------------------------------------------
## RoadLook makes one (look.edges; null on every other track). All arrays hold two numbers a sample, left at 2 i, right at 2 i + 1:
##   kerb, to, wall       m from the road's edge, as in edges.json; `to` never jumps: where the first kind goes on, the second is the same
##   hard1, stone1        how much what lies beside the kerb is paved, or stones: 0..1, half-way between two kinds along the road
##   hard2, stone2        the same of what lies beyond `to`;  painted: painted asphalt;  yard: a pit lane or paved yard
##   reach                how far out the run-off's own mesh is drawn
##   hot                  0..1: where cars leave the road (the outside of the corners, from the braking zone to well past the exit)
##   cut                  0..1: where they run over the kerb and wear the grass away (insides at the apex, outsides at the exit)
##   ground(i, side, e)   the ground e m outside the road's edge, exactly as the car drives on it (Collision.off_slope)
extends RefCounted

const FAR := 70.0
## kinds of TrackEdges.DEFS
const ASPHALT := 0
const PAINTED := 1
const PIT := 2
const GRASS := 3
const GRAVEL := 4

var t: BuiltTrack
var land: Site
var c: RefCounted
var n := 0
var kerb := PackedFloat32Array()
var to := PackedFloat32Array()
var wall := PackedFloat32Array()
var hard1 := PackedFloat32Array()
var stone1 := PackedFloat32Array()
var hard2 := PackedFloat32Array()
var stone2 := PackedFloat32Array()
var painted := PackedFloat32Array()
var yard := PackedFloat32Array()
var reach := PackedFloat32Array()
var hot := PackedFloat32Array()
var cut := PackedFloat32Array()


func _init(k: RefCounted) -> void:
	t = k.t
	c = k.c
	land = k.site
	n = t.count
	var e: Object = t.get("edges")
	kerb = e.kerb
	wall = e.wall
	for a: PackedFloat32Array in [to, hard1, stone1, hard2, stone2, painted, yard, reach, hot, cut]:
		a.resize(n * 2)
	for o in 2:
		_kinds(e, o)
		_reach(o)


## Samples before and after which a kind has faded into its neighbour, 2 m each way.
func _soft(a: PackedFloat32Array, o: int) -> void:
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		b[i] = (a[t.wrap(i - 1) * 2 + o] + a[i * 2 + o] * 2.0 + a[t.wrap(i + 1) * 2 + o]) * 0.25
	for i in n:
		a[i * 2 + o] = b[i]


func _kinds(e: Object, o: int) -> void:
	# where a kind goes on to the barrier, the second one is the same and `to` is the nearest one's along the road
	var last := -1.0
	var side := PackedFloat32Array()
	side.resize(n)
	for i in n:
		var v: float = e.to[i * 2 + o]
		side[i] = v if v < FAR else -1.0
	var there := false
	for v in side:
		there = there or v >= 0.0
	if not there:
		side.fill(12.0)
	else:
		for way: int in [1, -1]:
			last = -1.0
			var gap := 0
			var had := side.duplicate()
			for q in n * 2:
				var i := posmod(q * way, n)
				if had[i] >= 0.0:
					last = had[i]
					gap = 0
				elif last >= 0.0:
					gap += 1
					if side[i] < 0.0 or gap < 12:
						side[i] = last
	for i in n:
		var q := i * 2 + o
		to[q] = side[i]
		var k1: int = e.kind[q]
		var k2: int = e.kind2[q] if float(e.to[q]) < FAR else k1
		hard1[q] = 1.0 if k1 <= PIT else 0.0
		stone1[q] = 1.0 if k1 == GRAVEL else 0.0
		hard2[q] = 1.0 if k2 <= PIT else 0.0
		stone2[q] = 1.0 if k2 == GRAVEL else 0.0
		painted[q] = 1.0 if k1 == PAINTED or (k2 == PAINTED and k1 <= PIT) else 0.0
		yard[q] = 1.0 if k1 == PIT or k2 == PIT else 0.0
	for a: PackedFloat32Array in [hard1, stone1, hard2, stone2, painted, yard]:
		_soft(a, o)


func _reach(o: int) -> void:
	var raw := PackedFloat32Array()
	raw.resize(n)
	for i in n:
		var q := i * 2 + o
		var most: float = t.runoff[q] + 1.2 if t.runoff.size() > q else 20.0
		var w := wall[q]
		var beyond := 9.0 if yard[q] > 0.0 else 2.6
		raw[i] = minf(most, w + beyond if w >= 0.0 else 62.0)
	for i in n:
		# (no saw's teeth: the widest near by)
		var v := raw[i]
		for d: int in [-2, -1, 1, 2]:
			v = maxf(v, minf(raw[t.wrap(i + d)], (t.runoff[i * 2 + o] + 1.2) if t.runoff.size() > i * 2 else 20.0))
		reach[i * 2 + o] = v


## Where cars run off and where they cut, from the corners (road_plan.gd).
func corners(list: Array[Dictionary]) -> void:
	for q in list:
		var turn: float = q.turn
		var out := 1 if turn > 0.0 else 0     # its outside
		var len := clampf(float(q.radius) * 1.1, 40.0, 170.0)
		var a := int(q.from) - roundi(30.0 / t.seg_len)
		var b := int(q.to) + roundi(len / t.seg_len)
		for i in range(a, b + 1):
			var f := minf(smoothstep(0.0, 25.0, (i - a) * t.seg_len), smoothstep(0.0, 45.0, (b - i) * t.seg_len))
			var j := t.wrap(i) * 2 + out
			hot[j] = maxf(hot[j], f * clampf(absf(turn) * 1.4, 0.25, 1.0))
		var half := roundi(clampf(absf(turn) * float(q.radius) * 0.35, 8.0, 45.0) / t.seg_len)
		for i in range(int(q.apex) - half, int(q.apex) + half + 1):
			var j := t.wrap(i) * 2 + 1 - out
			cut[j] = maxf(cut[j], 1.0 - smoothstep(0.5, 1.0, absf(i - int(q.apex)) / maxf(half, 1.0)))
		for i in range(int(q.to) - roundi(10.0 / t.seg_len), int(q.to) + roundi(55.0 / t.seg_len)):
			var d := (i - int(q.to)) * t.seg_len
			var j := t.wrap(i) * 2 + out
			cut[j] = maxf(cut[j], smoothstep(-10.0, 5.0, d) * (1.0 - smoothstep(20.0, 55.0, d)))


## The ground e m outside the road's edge at sample i on side s (+1 left), as the car drives on it.
func ground(i: int, s: float, e: float) -> Vector3:
	var x := t.px[i] + t.nx[i] * s * (t.hw[i] + e)
	var z := t.pz[i] + t.nz[i] * s * (t.hw[i] + e)
	var edge: float = c.edge_y(i, s)
	if e <= 0.0:
		return Vector3(x, c.surf_y(i, s * (t.hw[i] + e)), z)
	var g := land.height(x, z)
	return Vector3(x, edge + (g - edge) * Collision.off_slope(absf(edge - g), e), z)


## The same between two samples, s m along the lap.
func ground_s(s: float, side: float, e: float) -> Vector3:
	var f := s / t.seg_len
	var i := floori(f)
	return ground(t.wrap(i), side, e).lerp(ground(t.wrap(i + 1), side, e), f - i)


func mix_at(a: PackedFloat32Array, s: float, side: float) -> float:
	var f := s / t.seg_len
	var i := floori(f)
	var o := 0 if side > 0.0 else 1
	return lerpf(a[t.wrap(i) * 2 + o], a[t.wrap(i + 1) * 2 + o], f - i)
