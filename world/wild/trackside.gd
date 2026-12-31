## trackside.gd (v8.2): what a rally puts beside the road of an off-road track: arrows and chevrons at the corners, warnings,
## reflector posts or snow poles, marshals' tents, tape and banners where people watch, boards at the start and the finish, stones.
## ------------------------------------------------------------------
## All by rules from the road (curvature, surfaces, jumps, barriers), so it fits any road. Nothing here is solid: signs, posts,
## tape and tents give way to the cars (road_things.gd). For others:
##   Trackside.marshals(site, c) -> Array[Transform3D]    where marshals stand: at their tents, -z towards the road
##   Trackside.corners(k) -> Array[Dictionary]            {from, to, apex (samples), radius (m), turn (rad, + = left)}
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const RoadLook = preload("res://world/wild/road_look.gd")
const RoadKit = preload("res://world/wild/road_kit.gd")
const Things = preload("res://world/wild/road_things.gd")
const Gates = preload("res://world/wild/road_gates.gd")
const Barriers = preload("res://world/real/barriers.gd")
const SIGNS := RoadKit.SIGNS
const SLOW := 90.0       # m: radius under which a corner gets an arrow
const SHARP := 58.0      # and chevrons round its outside
const TENTS := [Color(0.05, 0.14, 0.38), Color(0.80, 0.80, 0.77), Color(0.50, 0.04, 0.04)]

var k: RoadLook
var t: BuiltTrack
var b: RoadKit.Batch      # small things
var far: RoadKit.Batch    # those seen from afar: larger patches, fewer draw calls
var things: Things
var rng := RandomNumberGenerator.new()


static func build(node: Node3D, site: Site, c: RefCounted) -> void:
	var root := RealTrack.root(node, "trackside")
	RealTrack.root(node, "road")
	var look := RoadLook.of(site, c)
	if look.circuit:  # (v8.4)
		load("res://world/wild/trackside_circuit.gd").build_for(node, root, look)
		return
	if look.walled:  # (v8.3)
		load("res://world/wild/trackside_race.gd").build(root, look)
		return
	var s := new()
	s.k = RoadLook.of(site, c)
	s.t = s.k.t
	s.b = RoadKit.Batch.new(RoadKit.of(s.k), 160.0)
	s.far = RoadKit.Batch.new(RoadKit.of(s.k), 420.0)
	s.things = Things.of(node)
	s.rng.seed = c.seed + 77
	s._start_finish()
	s._corners()
	s._jumps()
	s._changes()
	s._marshals()
	s._lookouts()
	s._kilometres()
	s._posts()
	s._stones()
	s.b.build(root, "small")
	s.far.build(root, "far")


static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var share := clampf(float(q.get("scenery", 1.0)), 0.4, 1.0)
	for l: String in ["trackside", "road"]:
		var r := node.get_node_or_null(NodePath(l))
		if r == null:
			continue
		for n in r.get_children():
			if n is MultiMeshInstance3D and n.visibility_range_end > 0.0:
				if not n.has_meta("far"):
					n.set_meta("far", n.visibility_range_end)
				n.visibility_range_end = float(n.get_meta("far")) * lerpf(0.45, 1.0, share)
			if n is MultiMeshInstance3D and String(n.name).contains("pebble"):
				n.visible = share > 0.55
			# (v8.3) the lamps of the walled tracks: on Low they light the road only (its shader), fewer are mirrored in the wet
			if n is Light3D:
				n.visible = share > 0.55
			if n is MeshInstance3D and n.layers == 2 and n.mesh != null:
				var m := n.mesh.surface_get_material(0) as ShaderMaterial
				if m != null and m.get_shader_parameter("lamps_tex") != null:
					if not m.has_meta("ahead"):
						m.set_meta("ahead", m.get_shader_parameter("lamp_ahead"))
					m.set_shader_parameter("lamp_ahead", int(m.get_meta("ahead")) if share > 0.55 else 1)


# ---- where things may stand ----------------------------------------------------------------

## Is the ground round p free: no other stretch of road nearer than `clear` m, no solid, nothing that stands there already?
func _free(p: Vector3, r: float, clear := 1.2) -> bool:
	if float(k.site.near(p.x, p.z, 25.0).d) < clear or not things.is_free(p.x, p.z, r):
		return false
	return not _solid(p.x, p.z, r)


func _solid(x: float, z: float, r: float) -> bool:
	var l := t.land
	if l == null or l.gnx == 0:
		return false
	for iz in range(floori((z - r) / Land.CELL) - l.gz0, floori((z + r) / Land.CELL) - l.gz0 + 1):
		for ix in range(floori((x - r) / Land.CELL) - l.gx0, floori((x + r) / Land.CELL) - l.gx0 + 1):
			if ix < 0 or iz < 0 or ix >= l.gnx or iz >= l.gnz:
				continue
			for q in range(l.start[iz * l.gnx + ix], l.start[iz * l.gnx + ix + 1]):
				var o := l.items[q]
				var d := 0.0
				if o >= 0:
					d = Vector2(l.round_[o * 4] - x, l.round_[o * 4 + 1] - z).length() - l.round_[o * 4 + 2]
				else:
					o = (-1 - o) * 7
					d = Vector2(l.box[o] - x, l.box[o + 1] - z).length() - maxf(l.box[o + 2], l.box[o + 3])
				if d < r:
					return true
	return false


func _fence(i: int, side: float) -> bool:
	return not t.fence_near.is_empty() and (t.fence_near[i] & (1 if side > 0.0 else 2)) != 0


## A sign that gives way: `piece` with cell `at`, e m beyond the edge at sample i. false: no room there.
func _sign(piece: String, at: Vector2, i: int, side: float, e: float, turn := 0.12, face := Vector3.ZERO, lift := 0.0) -> bool:
	if not t.closed and (i < 0 or i >= t.count):
		return false
	i = t.wrap(i)
	var x := Gates.stand(k, i, side, e, turn)
	if not _free(x.origin, 0.45):
		return false
	if face != Vector3.ZERO:
		face.y = 0.0
		var z := face.normalized()
		x.basis = Basis(Vector3.UP.cross(z), Vector3.UP, z)
	x.origin.y += lift
	x.basis = x.basis * Basis(Vector3.BACK, rng.randf_range(-0.03, 0.03)) * Basis(Vector3.RIGHT, rng.randf_range(-0.03, 0.03))
	var h := far.sign(piece, x, at, k.snow[i], 0.0, rng.randf_range(0.1, 0.6))
	things.add(x.origin - Vector3(0.0, lift, 0.0), 0.32, [[far, h]], 0.45)
	return true


func _put(batch: RoadKit.Batch, piece: String, x: Transform3D, r: float, weight: float, tint := Color.WHITE, snow := 0.0, old := 0.3) -> int:
	return things.add(x.origin, r, [[batch, batch.add(piece, x, tint, snow, old)]], weight)


func _flag(x: Transform3D, row: int) -> void:
	things.add(x.origin, 0.2, [[far, far.flag(x, row)]], 0.15)


## The line e m beyond the road's edge from sample i on, `n` samples of it, measured in metres.
class Row:
	var line := PackedVector3Array()
	var m := PackedFloat32Array()

	func _init(look: RoadLook, i: int, n: int, side: float, e: float) -> void:
		for q in n:
			var p := look.edge(look.t.wrap(i + q), side, e)
			m.append(0.0 if q == 0 else m[q - 1] + Vector2(p.x - line[q - 1].x, p.z - line[q - 1].z).length())
			line.append(p)

	func at(d: float) -> Vector3:
		for q in range(1, m.size()):
			if m[q] >= d:
				return line[q - 1].lerp(line[q], (d - m[q - 1]) / maxf(m[q] - m[q - 1], 1e-3))
		return line[line.size() - 1]


# ---- corners -------------------------------------------------------------------------------

static func corners(look: RoadLook) -> Array[Dictionary]:
	var tr := look.t
	var n := look.n
	var kap := look.smooth(look.c.kappa, 3)
	var out: Array[Dictionary] = []
	var i := 0
	while tr.closed and i < n and absf(kap[i]) > 1.0 / SLOW:
		i += 1
	var first := i
	var last := n + first if tr.closed else n
	while i < last:
		var v := kap[tr.wrap(i)]
		if absf(v) < 1.0 / SLOW:
			i += 1
			continue
		var s := signf(v)
		var a := i
		var e := i
		var gap := 0
		var turn := 0.0
		var best := 0.0
		var apex := i
		while i < last and gap < 7:
			v = kap[tr.wrap(i)]
			if v * s < -1.0 / SLOW:
				break
			gap = 0 if v * s > 1.0 / SLOW else gap + 1
			if gap == 0:
				e = i
			turn += v * tr.seg_len
			if v * s > best:
				best = v * s
				apex = i
			i += 1
		if absf(turn) > 0.40:
			out.append({"from": a, "to": e, "apex": apex, "radius": 1.0 / best, "turn": turn})
	return out


func _corners() -> void:
	var list := corners(k)
	for q in list.size():
		var c: Dictionary = list[q]
		var left: bool = c.turn > 0.0
		var side := -1.0 if left else 1.0   # its outside
		var way := "left" if left else "right"
		var deg := rad_to_deg(absf(c.turn))
		var sharp: bool = c.radius < SHARP
		# the arrow before it, as far ahead as there is road since the last corner
		var room: int = 1000
		if q > 0:
			room = int(c.from) - int(list[q - 1].to)
		elif t.closed:
			room = int(c.from) + t.count - int(list[list.size() - 1].to)
		var ahead := mini(roundi((72.0 if sharp else 50.0) / t.seg_len), maxi(room - 4, 6))
		var cell := "hairpin_" if deg > 135.0 and c.radius < 40.0 else ("" if deg > 60.0 and sharp else "easy_")
		var piece := "sign" if _fence(t.wrap(int(c.from) - ahead), side) else "sign_low"
		if k.kick[t.wrap(int(c.from) - ahead)] < 0.05:
			_sign(piece, SIGNS[cell + way], int(c.from) - ahead, side, 2.3)
		if not sharp:
			continue
		# chevrons round the outside, facing the cars that come
		var chev: Vector2 = SIGNS[("arrow_" if k.place.get("yellow", false) else "chevron_") + way]
		var n := clampi(roundi((int(c.to) - int(c.from)) * t.seg_len / 9.0), 3, 9)
		for m in n:
			var i := t.wrap(int(c.from) + roundi((int(c.to) - int(c.from)) * (m + 0.8) / (n + 0.3)))
			var before := t.wrap(i - roundi(minf(26.0, float(c.radius) * 0.8) / t.seg_len))
			var p := k.edge(i, side, 3.2)
			var fenced := _fence(i, side)
			_sign("chevron", chev, i, side, 3.2, 0.0, Vector3(t.px[before] - p.x, 0.0, t.pz[before] - p.z), 0.42 if fenced else 0.0)


# ---- jumps, other ground ahead ------------------------------------------------------------------

func _jumps() -> void:
	for j: Dictionary in t.kickers:
		var foot := int(j.foot)
		for side: float in [1.0, -1.0]:
			_sign("sign_low", SIGNS.crest, foot - roundi(62.0 / t.seg_len), side, 2.2)
			_sign("sign_low", SIGNS.caution, foot - roundi(28.0 / t.seg_len), side, 2.2)
			# flags at the lip, seen from far before it
			for q in 2:
				var i := t.wrap(int(j.lip) - q * roundi(9.0 / t.seg_len))
				var x := Gates.stand(k, i, side, 2.4 + q * 0.3, -0.6 * side)
				if _free(x.origin, 0.3):
					_flag(x, 2 if q == 0 else 4)
		if t.has_surfaces() and t.surface[int(j.lip)] != Surfaces.ASPHALT:
			_ramp(j)
		# printed cloth along the landing
		_banners(t.wrap(int(j.lip) + roundi((int(j.land) - int(j.lip)) * 0.4)), 1.0 if rng.randf() < 0.5 else -1.0, 5.0, 4, rng.randi_range(0, 7))


## What holds a ramp of earth or snow: baulks of timber along its edges up to the lip, bales on both sides of it.
func _ramp(j: Dictionary) -> void:
	var lip := int(j.lip)
	for side: float in [1.0, -1.0]:
		var row := Row.new(k, lip - roundi(12.0 / t.seg_len), roundi(20.0 / t.seg_len), side, 0.10)
		for q in 7:
			var x := Barriers.place_piece(row.at(q * 2.01), row.at((q + 1) * 2.01), side)
			x = x * Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05)), Vector3(0.0, rng.randf_range(-0.03, 0.02), 0.0))
			b.add("sleeper", x, Color.WHITE, k.snow[t.wrap(lip)], rng.randf_range(0.3, 0.8))
		for q in 3:
			var x := Gates.stand(k, t.wrap(lip - 1), side, 1.75 + (q % 2) * 1.04 + (0.5 if q == 2 else 0.0), rng.randf_range(-0.08, 0.08))
			x.origin.y += 0.455 * (1.0 if q == 2 else 0.0) - 0.05
			if q == 2 or _free(x.origin, 0.3, 0.9):
				_put(b, "bale", x, 0.45, 0.95, Color.WHITE, k.snow[t.wrap(lip)], rng.randf_range(0.2, 0.7))


## `n` printed banners of 2.5 m in a row along the road, from sample i on, e m beyond its edge.
func _banners(i: int, side: float, e: float, n: int, row: int) -> void:
	var many := ceili(n * 2.5 / t.seg_len) + 4
	if not t.closed and i + many > t.count:
		return
	var run := Row.new(k, i, many, side, e)
	for q in many:
		# (nor behind a sign: one would hide the other)
		var before := k.edge(t.wrap(i + q), side, 3.0)
		if _fence(t.wrap(i + q), side) or not _free(run.line[q], 0.3, e * 0.6) or not things.is_free(before.x, before.z, 0.9):
			return
	var at := func(d: float) -> Vector3:
		var p := run.at(d)
		return Vector3(p.x, k.foot(p.x, p.z), p.z)
	for q in n:
		var a: Vector3 = at.call(q * 2.5)
		var p: Vector3 = at.call((q + 1) * 2.5)
		var d := (p - a) / 2.5 * side
		var z := Vector3(d.x, 0.0, d.z).cross(Vector3.UP).normalized()
		var f := Transform3D(Basis(d, Vector3.UP, z), (a + p) * 0.5)
		var w := q % 4
		# (the print is Monaco's cloth of 2 m, seen from -z)
		var y := f * Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(1.25, 0.84, 1.0)), Vector3(0.0, 0.16, 0.03))
		things.add(f.origin, 1.1, [[b, b.add("banner_frame", f, Color.WHITE, 0.0, 0.3)],
			[b, b.add("banner", y, Color(w if side > 0.0 else 3 - w, row, 0.0), 0.0, 0.4)]], 0.6)


## A warning where the road's ground changes, and the place's own.
func _changes() -> void:
	var last := -1000
	for i in t.count if t.has_surfaces() else 0:
		var j := t.wrap(i + 1)
		if t.surface[i] == t.surface[j] or i - last < roundi(90.0 / t.seg_len):
			continue
		var to := Surfaces.id(t.surface[j])
		if to == "asphalt" or (not t.closed and i < t.start_line + 60):
			continue
		last = i
		var at: Vector2 = SIGNS.snow if to == "snow" else (SIGNS.ice if to == "ice" else SIGNS.slippery)
		_sign("sign_tri", at, i - roundi(45.0 / t.seg_len), -1.0, 2.2)
	if k.place.has("sign"):
		for q in 3:
			var i := roundi(t.count * (0.22 + q * 0.27))
			if k.bend[i] < 0.1:
				_sign("sign_tri", SIGNS[k.place.sign], i, -1.0 if q % 2 == 0 else 1.0, 2.5)


func _kilometres() -> void:
	for km in range(1, 5):
		var i := t.start_line + roundi(km * 1000.0 / t.seg_len)
		if i < (t.count if t.closed else t.finish_idx - 40):
			_sign("sign_low", SIGNS.km + Vector2(km - 1, 0), i, -1.0, 2.4)


# ---- the start and the finish -----------------------------------------------------------------

func _start_finish() -> void:
	var s := t.start_line
	var step := func(m: float) -> int: return roundi(m / t.seg_len)
	_sign("sign", SIGNS.time, s - step.call(14.0), -1.0, 2.0)
	var x := Gates.stand(k, t.wrap(s - step.call(3.0)), 1.0, 2.2, 0.35)
	if _free(x.origin, 0.6):
		_put(far, "clock", x, 0.9, 0.7)
	for side: float in [1.0, -1.0]:
		for q in 3:
			x = Gates.stand(k, t.wrap(s + step.call(9.0 + q * 7.0)), side, 2.6, -0.5 * side)
			if _free(x.origin, 0.3):
				_flag(x, [0, 1, 4][q])
	if t.closed:
		return
	var f := t.finish_idx
	for side: float in [1.0, -1.0]:
		for q in 4:
			_sign("sign_low", SIGNS[["300", "200", "100", "50"][q]], f - step.call([300.0, 200.0, 100.0, 50.0][q]), side, 2.3)
		_sign("sign", SIGNS.flag, f, side, 3.4)
		_sign("sign", SIGNS.stop, f + step.call(150.0), side, 2.3)
		for q in 3:
			x = Gates.stand(k, t.wrap(f - step.call(8.0 + q * 7.0)), side, 2.6, -0.5 * side)
			if _free(x.origin, 0.3):
				_flag(x, [2, 6, 3][q])


# ---- marshals -----------------------------------------------------------------------------------

## Where the marshals' tents stand: near every second checkpoint, on the more level side, 12-16 m out.
static func tents(look: RoadLook) -> Array[Transform3D]:
	var tr := look.t
	var out: Array[Transform3D] = []
	for q in range(0, tr.cp_samples.size(), 2):
		var best := INF
		var at := Transform3D.IDENTITY
		for o: int in [0, 6, -6, 12, -12]:
			for side: float in [1.0, -1.0]:
				for e: float in [12.2, 14.5]:
					var i := tr.wrap(tr.cp_samples[q] + o)
					var p := look.edge(i, side, e)
					if float(look.site.near(p.x, p.z, 30.0).d) < 11.0:
						continue
					var lo := INF
					var hi := -INF
					for a in 5:
						var u := p + (Vector3(sin(a * 1.571), 0.0, cos(a * 1.571)) * 2.0 if a < 4 else Vector3.ZERO)
						var y := look.site.height(u.x, u.z)
						lo = minf(lo, y)
						hi = maxf(hi, y)
					var cost := (hi - lo) + absf(p.y - look.t.py[i]) * 0.12 + absi(o) * 0.01
					if cost < best and hi - lo < 1.0:
						best = cost
						var z := (Vector3(tr.px[i], 0.0, tr.pz[i]) - Vector3(p.x, 0.0, p.z)).normalized()
						at = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(p.x, (lo + hi) * 0.5, p.z))
		if best < INF:
			out.append(at)
	return out


static func marshals(site: Site, c: RefCounted) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for x in tents(RoadLook.of(site, c)):
		for q in 2:
			var p := x * Vector3(-0.7 + q * 1.5, 0.0, 2.3)
			p.y = site.height(p.x, p.z)
			out.append(Transform3D(x.basis * Basis(Vector3.UP, PI), p))
	return out


func _marshals() -> void:
	var n := 0
	for x in tents(k):
		if _solid(x.origin.x, x.origin.z, 2.3) or not things.is_free(x.origin.x, x.origin.z, 2.2):
			continue
		var i := int(k.site.near(x.origin.x, x.origin.z, 30.0).i)
		_put(far, "tent", x, 1.6, 0.9, TENTS[n % TENTS.size()], k.snow[i], 0.12)
		var y := x * Transform3D(Basis(Vector3.UP, 0.2), Vector3(2.9, 0.0, 1.6))
		y.origin.y = k.site.height(y.origin.x, y.origin.z)
		if _free(y.origin, 0.6, 5.0):
			_put(far, "firepoint", y, 0.5, 0.6, Color.WHITE, k.snow[i], 0.1)
		y = x * Transform3D(Basis(Vector3.UP, 0.7), Vector3(-2.7, 0.0, 1.9))
		y.origin.y = k.site.height(y.origin.x, y.origin.z)
		if _free(y.origin, 0.3, 5.0):
			_flag(y, 1)
		n += 1


# ---- where people watch ---------------------------------------------------------------------------

## Tape on stakes between the road and the people of each lookout, a warning on it, printed cloth beside it.
func _lookouts() -> void:
	var n := 0
	for s: Dictionary in k.site.json("spots"):
		if s.kind != "lookout":
			continue
		var side := float(s.side)
		var o := k.site.near(float(s.x), float(s.z), 60.0)
		if int(o.i) < 0:
			continue
		var i0 := int(o.i)
		var e := clampf(float(o.d) - float(s.r) - 0.5, 5.5, 12.0)
		var half := roundi((float(s.r) + 5.0) / t.seg_len)
		var before := -1
		var foot := Vector3.ZERO
		var net := n % 2 == 1
		var step := maxi(1, roundi(3.0 / t.seg_len))
		for q in range(-half, half + 1, step):
			if not t.closed and (i0 + q < 0 or i0 + q >= t.count):
				continue
			var i := t.wrap(i0 + q)
			# (its ends bend back from the road)
			var u := maxf(absf(float(q)) / half - 0.7, 0.0) / 0.3
			var p := k.edge(i, side, e + u * u * 3.5)
			if not _free(p, 0.15, 4.0) or _fence(i, side):
				before = -1
				continue
			var x := Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.06)), p)
			var id := _put(b, "stake", x, 0.10, 0.1, Color.WHITE, k.snow[i], 0.4)
			if before >= 0 and foot.distance_to(p) < 6.5:
				var d := p - foot
				var z := Vector3(d.x, 0.0, d.z).cross(Vector3.UP).normalized()
				var y := Transform3D(Basis(d, Vector3.UP, z), foot + z * 0.03)
				var tape := things.add(foot + d * 0.5, 0.0, [[b, b.sign("net" if net else "tape", y, SIGNS.net if net else SIGNS.tape, 0.0, 0.0 if net else 0.10)]], 0.0)
				things.link(id, tape)
				things.link(before, tape)
			if absi(q) < step:
				# read by the people: it faces away from the road
				var z := Vector3(k.t.nx[i], 0.0, k.t.nz[i]) * side
				_sign("sign_wide", SIGNS.danger, i, side, e + 0.5, 0.0, z)
			before = id
			foot = p
		_banners(t.wrap(i0 + (half + 3) * (1 if n % 2 == 0 else -1) - (0 if n % 2 == 0 else 6)), side, minf(e, 6.5), 4, (n * 3 + 1) % 8)
		n += 1


# ---- posts and stones ---------------------------------------------------------------------------------

func _posts() -> void:
	var every := float(k.place.get("every", 25.0))
	for side: float in [1.0, -1.0]:
		var s := rng.randf() * every
		var i := 0 if t.closed else t.start_line
		var end := t.count if t.closed else t.count - 2
		while i < end:
			s += t.seg_len
			var bend := k.bend[i]
			var outside := k.c.kappa[i] * side < 0.0
			var gap := lerpf(every, 11.0 if outside else 17.0, smoothstep(0.15, 0.6, bend))
			if s < gap:
				i += 1
				continue
			s = 0.0
			var snowy: bool = k.place.poles == "snow" and k.snow[i] > 0.35
			var x := Gates.stand(k, i, side, (1.9 if snowy else 1.5) + rng.randf_range(-0.12, 0.2), 0.0)
			if not _fence(i, side) and k.kick[i] < 0.05 and not k.c.near_gate(i, 3) and _free(x.origin, 0.35, 0.9):
				x.basis = x.basis * Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05) * (1.6 if snowy else 1.0)) * Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05))
				if snowy:
					_put(b, "snow_pole", x, 0.08, 0.05, Color.WHITE, 0.0, 0.3)
				else:
					_put(b, "delineator", x, 0.08, 0.15, Color.WHITE, k.snow[i], rng.randf_range(0.2, 0.7))
			i += 1


## Stones the wheels have thrown out, and those that were pushed there when the road was made.
func _stones() -> void:
	var stone: Color = k.stone()
	for i in t.count:
		var kind: int = t.surface[i] if t.has_surfaces() else Surfaces.ASPHALT
		var share: float = {"dirt": 0.55, "gravel": 0.8, "mud": 0.4, "asphalt": 0.25, "sand": 0.08, "snow": 0.10}.get(Surfaces.id(kind), 0.0)
		share *= 1.0 - 0.8 * k.snow[i]
		for side: float in [1.0, -1.0]:
			var fenced := _fence(i, side)
			for q in 2:
				if rng.randf() > share:
					continue
				var e := 0.55 + pow(rng.randf(), 1.6) * 2.6
				var size := 0.07 + pow(rng.randf(), 4.0) * 0.38 * smoothstep(0.5, 1.6, e)
				if fenced:
					size *= 0.6
				var p := k.edge(i, side, e) + Vector3(t.tx[i], 0.0, t.tz[i]) * rng.randf_range(-1.0, 1.0)
				p.y -= size * 0.16
				var shade := rng.randf_range(0.7, 1.2)
				b.add("pebble_%s" % ["a", "b", "c", "d"][rng.randi_range(0, 3)], Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))).scaled_local(Vector3(size, size * rng.randf_range(0.7, 1.0), size * rng.randf_range(0.7, 1.1))), p),
					Color(stone.r * shade, stone.g * shade, stone.b * shade), k.snow[i], 0.02)
