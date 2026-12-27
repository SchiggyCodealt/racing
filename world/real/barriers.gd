## barriers.gd (v8.0): the walls of a street circuit, kit pieces laid end to end along both edges of the road.
## ------------------------------------------------------------------
## The site's trackside.json "barriers" says what stands where: [side, from, to (m), kind, debris fence, share under
## banners]; the rest is plain guardrail. Kinds: armco (triple steel rails on posts), armco_paint (its middle rail pale
## blue, red and white in corners), concrete, tecpro and tyres (blocks and belted tyre walls, a guardrail behind).
## Every piece's inner face stands at the road's edge (track.hw: where the car hits), 0.9 m deep at most; the edge is
## measured out in pieces of about 2 m, so there are no gaps and nothing gets stretched in a corner.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const Kit = preload("res://world/real/kit.gd")
const KINDS := ["armco", "armco_paint", "concrete", "tecpro", "tyres"]
const PIECE := 2.0  # m
const BLUE := Color(0.36, 0.60, 0.78)
const RED := Color(0.62, 0.035, 0.03)
const WHITE := Color(0.86, 0.86, 0.84)
const TECPRO := [Color(0.80, 0.80, 0.78), Color(0.80, 0.80, 0.78), Color(0.56, 0.03, 0.03), Color(0.80, 0.80, 0.78), Color(0.80, 0.80, 0.78), Color(0.04, 0.10, 0.34)]


## One side's edge of the road as a line measured in metres.
class Edge:
	var c: TrackCtx
	var side := 1.0
	var pts := PackedVector3Array()
	var out := PackedVector3Array()  # away from the road
	var m := PackedFloat32Array()

	## by: m further out than the road's edge
	func _init(p_c: TrackCtx, p_side: float, by := 0.0) -> void:
		c = p_c
		side = p_side
		for k in c.segs + 1:
			var i := c.wrap(k)
			var p := Vector3(c.track.px[i], c.edge_y(i, side), c.track.pz[i]) + Vector3(c.track.nx[i], 0.0, c.track.nz[i]) * side * (c.track.hw[i] + by)
			m.append(0.0 if k == 0 else m[k - 1] + pts[k - 1].distance_to(p))
			pts.append(p)
			out.append(Vector3(c.track.nx[c.wrap(k)], 0.0, c.track.nz[c.wrap(k)]) * side)

	## The point `d` m along the line, from sample `k` on: [point, sample, the way out].
	func at(d: float, k: int) -> Array:
		while k < pts.size() - 2 and m[k + 1] < d:
			k += 1
		var f := clampf((d - m[k]) / maxf(m[k + 1] - m[k], 1e-4), 0.0, 1.0)
		return [pts[k].lerp(pts[k + 1], f), k, out[k].lerp(out[k + 1], f).normalized()]


static func build(node: Node3D, _site: Site, c: RefCounted, data: Dictionary) -> void:
	var root := RealTrack.root(node, "road")
	var T := Time.get_ticks_msec()
	var b := Kit.Batch.new()
	for side: float in [1.0, -1.0]:
		_side(b, Edge.new(c, side), data.get("barriers", []))
	print("plan ", Time.get_ticks_msec() - T)
	b.build(root, "barriers")
	print("mm ", Time.get_ticks_msec() - T)


static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var low: bool = float(q.get("scenery", 1.0)) < 0.5
	for n in node.get_node("road").get_children():
		if n is MultiMeshInstance3D:
			var nm := String(n.name)
			if nm.contains("-fence_"):
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if nm.contains("post") and q.get("scenery_shadows", true) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if low:
					n.visibility_range_end = 160.0


static func _side(b: Kit.Batch, e: Edge, sections: Array) -> void:
	var c := e.c
	var sl := c.track.seg_len
	var plan: Array = []
	plan.resize(c.segs)
	for s: Array in sections:
		if float(s[0]) == e.side:
			for i in range(roundi(float(s[1]) / sl), roundi(float(s[2]) / sl)):
				if i >= 0 and i < c.segs:
					plan[i] = s
	var plain := [e.side, 0, 0, "armco", 0, 0.3]
	var rng := RandomNumberGenerator.new()
	rng.seed = c.seed + (3 if e.side > 0.0 else 5)
	var i := 0
	while i < c.segs:
		var s: Array = plan[i] if plan[i] != null else plain
		var j := i
		while j < c.segs and (plan[j] if plan[j] != null else plain) == s:
			j += 1
		_run(b, e, i, j, String(s[3]), int(s[4]) > 0, float(s[5]), rng)
		i = j


## A run of one kind from sample i to j.
static func _run(b: Kit.Batch, e: Edge, i: int, j: int, kind: String, fence: bool, banners: float, rng: RandomNumberGenerator) -> void:
	var length := e.m[j] - e.m[i]
	var n := maxi(1, roundi(length / PIECE))
	var k := i
	var a: Vector3 = e.pts[i]
	var oa: Vector3 = e.out[i]
	# banners: stretches of one sponsor, in whole 8 m prints, with bare wall between them
	var row := rng.randi_range(0, 7)
	var run := 0
	var left := 0
	var bare := rng.randi_range(0, 4)
	for q in n:
		var r := e.at(e.m[i] + length * (q + 1) / n, k)
		var p: Vector3 = r[0]
		k = r[1]
		var op: Vector3 = r[2]
		var x := place_piece(a, p, e.side)
		var sharp := absf(e.c.kappa[e.c.wrap(k)]) > 0.012
		var battered := clampf(0.25 + rng.randf() * 0.5 + (0.25 if sharp else 0.0), 0.02, 1.0)
		if banners > 0.0 and left == 0 and bare == 0:
			run = mini(4 * rng.randi_range(2, 7), n - q - (n - q) % 4)
			left = run
			bare = 1 + roundi(rng.randf_range(0.4, 1.6) * 16.0 * (1.0 - banners) / maxf(banners, 0.05))
			row = (row + rng.randi_range(1, 7)) % 8
		var printed := left > 0
		if printed:
			var w := (run - left) % 4
			b.add("banner", x, Color(w if e.side > 0.0 else 3 - w, row, 0.0), battered)
			left -= 1
		elif bare > 0:
			bare -= 1
		match kind:
			"concrete":
				b.add("block_a" if q % 2 == 0 else "block_b", x, Color.WHITE, battered)
				if not printed:
					b.add("block_paint", x, RED if (q / 2) % 2 == 0 else WHITE, battered)
			"tecpro":
				b.add("tecpro", x, TECPRO[q % TECPRO.size()], battered)
				b.add("armco_back", place_piece(a + oa * 0.6, p + op * 0.6, e.side), Color.WHITE, 0.2)
			"tyres":
				b.add("tyres", x, RED if q % 2 == 0 else WHITE, battered)
			_:
				if printed:
					b.add("armco_back", x, Color.WHITE, battered)
				elif kind == "armco_paint":
					b.add("armco_paint", x, (RED if q % 2 == 0 else WHITE) if sharp else BLUE, battered)
				else:
					b.add("armco", x, Color.WHITE, battered)
		if fence:
			# (measured where the net hangs: no slits between the pieces on the outside of a corner)
			b.add("fence_net", place_piece(a + oa * 0.545, p + op * 0.545, e.side).translated_local(Vector3(0.0, 0.0, -0.545)))
			if q % 2 == 0:
				b.add("fence_post", x.translated_local(Vector3(-1.0, 0.0, 0.0)), Color.WHITE, 0.2)
		a = p
		oa = op


## The frame of a piece `length` m long between two points of the edge: x along it (outward = z), upright.
static func place_piece(a: Vector3, p: Vector3, side: float, length := PIECE) -> Transform3D:
	var d := (a - p if side > 0.0 else p - a) / length
	var z := Vector3(d.x, 0.0, d.z).cross(Vector3.UP).normalized()
	return Transform3D(d, Vector3.UP, z, (a + p) * 0.5)
