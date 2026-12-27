## road.gd (v8.0): the street a real track runs on: asphalt, patches, paint, kerbs, barriers and gates.
## ------------------------------------------------------------------
## Everything lies on the road the car drives on (road_mesh.gd). The site's data decides what goes where:
##   road_line.json   the racing line, braking and power per sample (tools/real/road/line.py): the dark rubber
##   trackside.json   kerbs, barrier sections, fences (by hand after the real place; see barriers.gd)
##   furniture.json   the real zebra crossings (tools/real/road/furniture.py)
## Without them a track gets a line in the middle, no kerbs and plain guardrail.
## Shaders: shaders/road_asphalt (the surface), road_overlay (patches, paint, decals), road_kerb.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const RoadMesh = preload("res://world/real/road_mesh.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const CHUNK := 84  # samples a mesh (about 170 m)
const APRON := 0.95  # m of asphalt under the barriers
const SKIRT := 1.6  # m down from the apron's edge, into the ground
# kinds of overlay (the vertex colour's alpha)
const PATCH := Color(1, 1, 1, 0.0)
const DECAL := Color(1, 1, 1, 1.0)
const WHITE := Color(0.62, 0.61, 0.58, 0.5)
const YELLOW := Color(0.70, 0.46, 0.07, 0.5)
const BLACK := Color(0.030, 0.030, 0.031, 0.5)
## places in tr_road_decals (px of 1024; tools/real/road/textures.py)
const DECALS := {
	"cover": Rect2(0, 0, 340, 340), "hatch": Rect2(340, 0, 340, 340), "grate": Rect2(680, 0, 340, 340),
	"oil": Rect2(0, 340, 340, 340), "drips": Rect2(340, 340, 340, 340), "spill": Rect2(680, 340, 340, 340),
	"crack": Rect2(0, 684, 1024, 100), "skid": Rect2(0, 788, 1024, 236),
}


static func build(node: Node3D, site: Site, c: RefCounted) -> void:
	var root := RealTrack.root(node, "road")
	var data := site_data(site)
	var line := line_data(site, c)
	_surface(root, c, line)
	_overlay(root, site, c, line, data)
	_kerbs(root, c, line, data)
	var barriers := "res://world/real/barriers.gd"
	if ResourceLoader.exists(barriers):
		load(barriers).build(node, site, c, data)
	else:
		node._build_barriers()
	var gates := "res://world/real/gates.gd"
	if ResourceLoader.exists(gates):
		load(gates).build(node, site, c, data)
	else:
		node._build_gates()


static func apply_quality(node: Node3D, q: Dictionary) -> void:
	for f: String in ["barriers", "gates"]:
		var p := "res://world/real/%s.gd" % f
		if ResourceLoader.exists(p):
			load(p).apply_quality(node, q)


## The site's trackside.json ({} when it has none).
static func site_data(site: Site) -> Dictionary:
	return site.json("trackside") if FileAccess.file_exists(site.path("trackside.json")) else {}


## The racing line for the rubber: {lat, brake, power} per sample.
static func line_data(site: Site, c: TrackCtx) -> Dictionary:
	var out := {"lat": PackedFloat32Array(), "brake": PackedFloat32Array(), "power": PackedFloat32Array()}
	if FileAccess.file_exists(site.path("road_line.json")):
		var j: Dictionary = site.json("road_line")
		if int(j.n) == c.count:
			for k: String in out:
				out[k] = PackedFloat32Array(j[k])
			return out
	for k: String in out:
		out[k].resize(c.count)
	return out


static func _tex(id: String, file: String) -> Texture2D:
	return load("res://assets/real/tex/%s/%s" % [id, file])


static var _mats := {}


## The road's shader materials, made once: "asphalt", "overlay", "kerb".
static func mat(which: String) -> ShaderMaterial:
	if _mats.has(which):
		return _mats[which]
	var m := ShaderMaterial.new()
	m.shader = load("res://world/real/shaders/road_%s.gdshader" % which)
	m.set_shader_parameter("grain_tex", _tex("asphalt_pit_lane", "albedo.jpg"))
	m.set_shader_parameter("grain_nrm", _tex("asphalt_pit_lane", "normal.jpg"))
	m.set_shader_parameter("macro_tex", _tex("tr_road_macro", "map.png"))
	if which == "overlay":
		m.set_shader_parameter("decal_tex", _tex("tr_road_decals", "albedo.png"))
		m.set_shader_parameter("decal_nrm", _tex("tr_road_decals", "normal.jpg"))
	_mats[which] = m
	return m


# ---- the surface ----------------------------------------------------------------

## The asphalt from wall to wall, a strip under the barriers and a skirt down into the ground.
static func _surface(root: Node3D, c: TrackCtx, line: Dictionary) -> void:
	var t := c.track
	var cols := [1.0, 0.5, 0.0, -0.5, -1.0]
	var white := Color.WHITE
	var n := 0
	var k0 := 0
	while k0 < c.segs:
		var k1 := mini(k0 + CHUNK, c.segs)
		var m := RoadMesh.new(c, line)
		var per := cols.size() + 4
		for k in range(k0, k1 + 1):
			var s := k * m.sl
			var h := t.hw[c.wrap(k)]
			m.vert(s, h + APRON, -SKIRT, white)
			m.vert(s, h + APRON, 0.0, white)
			for f: float in cols:
				m.vert(s, f * h, 0.0, white)
			m.vert(s, -h - APRON, 0.0, white)
			m.vert(s, -h - APRON, -SKIRT, white)
		for k in k1 - k0:
			for q in per - 1:
				var a := k * per + q
				m.face(a, a + per, a + 1, a + per + 1)
		root.add_child(m.instance(mat("asphalt"), "road-surface-%d" % n))
		n += 1
		k0 = k1


# ---- patches, paint, decals -----------------------------------------------------

static func _overlay(root: Node3D, site: Site, c: TrackCtx, line: Dictionary, data: Dictionary) -> void:
	var n := ceili(float(c.segs) / CHUNK)
	var parts: Array[RoadMesh] = []
	for k in n:
		parts.append(RoadMesh.new(c, line))
	var lap := parts[0].lap
	var chunk_m := CHUNK * parts[0].sl
	var at := func(s: float) -> RoadMesh: return parts[clampi(int(fposmod(s, lap) / chunk_m), 0, n - 1)]
	var rng := RandomNumberGenerator.new()
	rng.seed = c.seed + 8
	var gates: Array[float] = []
	_patches(at, rng, lap)
	var crossings := PackedFloat32Array()
	if FileAccess.file_exists(site.path("furniture.json")):
		for q: float in site.json("furniture").crossings:
			if not data.get("tunnels", []).any(func(r: Array) -> bool: return q > float(r[0]) and q < float(r[1])):
				crossings.append(q)
	_street_paint(at, c, rng, lap, crossings, data.get("kerbs", []))
	_race_paint(at, c, lap, data)
	_decals(at, c, rng, lap, line)
	for k in n:
		var mi := parts[k].instance(mat("overlay"), "road-overlay-%d" % k)
		if mi != null:
			root.add_child(mi)


## Stretches laid at another time, trenches dug and closed, squares around covers.
static func _patches(at: Callable, rng: RandomNumberGenerator, lap: float) -> void:
	var s := 40.0
	while s < lap - 90.0:
		var l := rng.randf_range(14.0, 75.0)
		var m: RoadMesh = at.call(s)
		var e := func(q: float) -> float: return m.hw(q) + 0.3
		var f := func(q: float) -> float: return -m.hw(q) - 0.3
		var shade := rng.randf_range(0.72, 0.92) if rng.randf() < 0.65 else rng.randf_range(1.06, 1.18)
		_lay(at, lap, s, l, e, f, Vector4(13.0, l, shade, rng.randf_range(0.1, 0.55)))
		s += l + rng.randf_range(40.0, 170.0)
	s = 12.0
	while s < lap - 60.0:
		var m: RoadMesh = at.call(s)
		var h := m.hw(s)
		var w := rng.randf_range(0.55, 1.1)
		var l := rng.randf_range(6.0, 42.0)
		if rng.randf() < 0.3:
			w = rng.randf_range(1.6, 3.2)
			l = rng.randf_range(2.0, 5.0)
		var x := rng.randf_range(-h + 1.0, h - 1.0 - w)
		if rng.randf() < 0.22:
			# a trench across the road
			m.strip(s, s + w, h + 0.1, -h - 0.1, PATCH, Vector4(h * 2.0, w, rng.randf_range(0.62, 0.8), 0.45))
		else:
			_lay(at, lap, s, l, x + w, x, Vector4(w, l, rng.randf_range(0.62, 0.86), rng.randf_range(0.2, 0.6)))
		s += rng.randf_range(16.0, 58.0)


## A patch, cut where the meshes meet (or one mesh's patch would lie on the next one's paint).
static func _lay(at: Callable, lap: float, s: float, l: float, la: Variant, lb: Variant, extra: Vector4) -> void:
	var a := s
	while a < s + l - 0.01:
		var m: RoadMesh = at.call(a + 0.01)
		var b := minf(s + l, (floorf((a + 0.01) / (CHUNK * m.sl)) + 1.0) * CHUNK * m.sl)
		m.strip(a, minf(b, lap), la, lb, PATCH, extra, 0.006, Rect2(0.0, 1.0 - (b - s) / l, 1.0, (b - a) / l))
		a = b


## What the public road has: lane lines, yellow kerbside lines, arrows, zebra crossings; worn, some blacked out for the race.
static func _street_paint(at: Callable, c: TrackCtx, rng: RandomNumberGenerator, lap: float, crossings: PackedFloat32Array, kerbs: Array) -> void:
	var near_cross := func(s: float, r: float) -> bool:
		for q in crossings:
			if absf(q - s) < r:
				return true
		return s < 60.0 or s > lap - 110.0
	# dashed middle line, 3 m and 4.5 m gaps; solid for stretches
	var s := 60.0
	while s < lap - 110.0:
		var i := c.wrap(roundi(s / 2.0))
		var solid := fmod(s, 420.0) < 90.0 or absf(c.kappa[i]) > 0.012
		if not near_cross.call(s + 1.5, 6.0):
			var m: RoadMesh = at.call(s)
			var ghost := rng.randf() < 0.10
			m.strip(s, s + (7.5 if solid else 3.0), 0.07, -0.07, BLACK if ghost else WHITE, Vector4(0.40 + 0.22 * rng.randf(), 0, 0, 0))
		s += 7.5
	# yellow lines along the gutter (no stopping), here and there on one side
	s = 250.0
	while s < lap - 200.0:
		var l := rng.randf_range(24.0, 90.0)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var m: RoadMesh = at.call(s)
		var w := 0.36 + 0.2 * rng.randf()
		# cut short in front of a kerb: the race's paint crew took it off there
		var end := s + l
		for k: Array in kerbs:
			if float(k[0]) == side and s < float(k[2]) + 12.0 and end > float(k[1]) - 12.0:
				end = float(k[1]) - 12.0
		if end > s + 6.0:
			m.strip(s, end, func(q: float) -> float: return side * (m.hw(q) - 0.95) + 0.06, func(q: float) -> float: return side * (m.hw(q) - 0.95) - 0.06, YELLOW, Vector4(w, 0, 0, 0))
		s += l + rng.randf_range(60.0, 240.0)
	# arrows before some crossings, zebras on them
	for q in crossings:
		var m: RoadMesh = at.call(q)
		var h := m.hw(q)
		var faded := 0.30 + 0.22 * rng.randf()
		var black := rng.randf() < 0.28
		var x := -h + 0.55
		while x < h - 0.9:
			m.strip(q - 1.6, q + 1.6, x + 0.5, x, BLACK if black else WHITE, Vector4(0.2 if black else faded, 0, 0, 0))
			x += 1.0
		if not black:
			# the give-way line of dashes before it
			x = -h + 0.6
			while x < h - 0.8:
				m.strip(q - 3.3, q - 3.15, x + 0.5, x, WHITE, Vector4(faded + 0.05, 0, 0, 0))
				x += 1.0
		if rng.randf() < 0.55:
			_arrow(at.call(q - 14.0), q - 14.0, -h * 0.5, 1.0, rng.randi_range(0, 2), faded + 0.04)
			if rng.randf() < 0.7:
				_arrow(at.call(q + 12.0), q + 12.0, h * 0.5, -1.0, rng.randi_range(0, 2), faded + 0.04)


## A lane arrow 4 m long at (s, lat), pointing along dir (+1 with the race); kind 0 ahead, 1 ahead and right, 2 ahead and left.
static func _arrow(m: RoadMesh, s: float, lat: float, dir: float, kind: int, worn: float) -> void:
	var e := Vector4(worn, 0, 0, 0)
	var add := func(pts: Array) -> void:
		var p := PackedVector2Array()
		for q: Vector2 in pts:
			p.append(q * dir)
		m.shape(s, lat, p, WHITE, e)
	add.call([Vector2(0.075, -2.0), Vector2(0.075, 0.7), Vector2(-0.075, 0.7), Vector2(-0.075, -2.0)])
	add.call([Vector2(0.30, 0.7), Vector2(0.0, 2.0), Vector2(-0.30, 0.7)])
	if kind > 0:
		var q := -1.0 if kind == 1 else 1.0
		add.call([Vector2(q * 0.075, -0.95), Vector2(q * 0.075, -0.55), Vector2(q * 0.62, -0.10), Vector2(q * 0.62, -0.42)])
		add.call([Vector2(q * 0.60, -0.62), Vector2(q * 0.60, 0.30), Vector2(q * 1.05, -0.10)])


## The white lines at the road's edges, the grid and the start line.
static func _race_paint(at: Callable, c: TrackCtx, lap: float, data: Dictionary) -> void:
	var t := c.track
	# how far the edge line keeps from the wall: more beside a kerb
	var keep := {1.0: PackedFloat32Array(), -1.0: PackedFloat32Array()}
	for side: float in keep:
		var a := PackedFloat32Array()
		a.resize(t.count)
		a.fill(0.42)
		for k: Array in data.get("kerbs", []):
			if float(k[0]) == side:
				var i0 := floori(float(k[1]) / t.seg_len) - 1
				var i1 := ceili(float(k[2]) / t.seg_len) + 1
				for i in range(i0 - 9, i1 + 10):  # (it swings out and back over 18 m)
					var f := 1.0 - smoothstep(0.0, 9.0, float(maxi(i0 - i, i - i1)))
					a[c.wrap(i)] = maxf(a[c.wrap(i)], lerpf(0.42, float(k[3]) + 0.16, f))
		keep[side] = a
	var step := CHUNK * t.seg_len
	var s := 0.0
	while s < lap - 0.1:
		var e := minf(s + step, lap)
		var m: RoadMesh = at.call(s + 1.0)
		for side: float in keep:
			var a: PackedFloat32Array = keep[side]
			var x0 := func(q: float) -> float: return side * (m.hw(q) - a[c.wrap(roundi(q / t.seg_len))]) + 0.06
			var x1 := func(q: float) -> float: return side * (m.hw(q) - a[c.wrap(roundi(q / t.seg_len))]) - 0.06
			m.strip(s, e, x0, x1, WHITE, Vector4(0.24, 0, 0, 0))
		s = e
	# the grid: where Field.grid puts the cars, and on behind the line as on a real one
	var first := t.start_idx * t.seg_len
	for k in range(-15, 6):
		var q := first + k * Field.SLOT_GAP
		var lat := (1.0 if posmod(k, 2) == 1 else -1.0) * minf(Field.LANE, Field.LANE_SHARE * t.hw[c.wrap(roundi(q / t.seg_len))])
		var m: RoadMesh = at.call(fposmod(q, lap))
		var w := Vector4(0.20, 0, 0, 0)
		q = fposmod(q, lap)
		var nose := q + 2.7
		m.strip(nose, nose + 0.16, lat + 1.3, lat - 1.3, WHITE, w)
		m.strip(nose - 1.1, nose, lat + 1.3, lat + 1.16, WHITE, w)
		m.strip(nose - 1.1, nose, lat - 1.16, lat - 1.3, WHITE, w)
		# a yellow mark for the driver to stop at, on the wall's side
		var o := 1.0 if lat > 0.0 else -1.0
		m.strip(nose - 1.5, nose - 1.36, lat + o * 2.9, lat + o * 1.45, YELLOW, w)
	# the line: three rows of chequers
	var m: RoadMesh = at.call(0.0)
	var h := t.hw[0]
	var cells := ceili(2.0 * h / 0.45)
	var cw := 2.0 * h / cells
	for row in 3:
		for k in cells:
			m.strip(-0.6 + row * 0.4, -0.2 + row * 0.4, h - k * cw, h - (k + 1) * cw, WHITE if (row + k) % 2 else BLACK, Vector4(0.10, 0, 0, 0))


## Covers, gratings, cracks, oil and skid marks.
static func _decals(at: Callable, c: TrackCtx, rng: RandomNumberGenerator, lap: float, line: Dictionary) -> void:
	var t := c.track
	var put := func(s: float, lat: float, w: float, l: float, what: String, strength := 1.0, turned := false) -> void:
		var r: Rect2 = DECALS[what]
		r = Rect2((r.position + Vector2(1, 1)) / 1024.0, (r.size - Vector2(2, 2)) / 1024.0)
		var m: RoadMesh = at.call(s)
		m.strip(s - l / 2.0, s + l / 2.0, lat + w / 2.0, lat - w / 2.0, DECAL, Vector4(strength, 0, 0, 0), 0.008, r, turned)
	var s := 9.0
	while s < lap - 12.0:
		put.call(s, rng.randf_range(-3.5, 3.5), rng.randf_range(0.5, 0.9), rng.randf_range(6.0, 16.0), "crack", 0.8, true)
		s += rng.randf_range(20.0, 75.0)
	s = 20.0
	while s < lap - 12.0:
		# gullies in the gutter, covers in the lanes
		var i := c.wrap(roundi(s / t.seg_len))
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		if absf(c.kappa[i]) < 0.012:
			put.call(s, side * (t.hw[i] - 0.75), 0.62, 0.62, "grate")
		if rng.randf() < 0.6:
			var big := rng.randf() < 0.6
			put.call(s + rng.randf_range(4.0, 12.0), rng.randf_range(-0.72, 0.72) * t.hw[i], 0.84 if big else 0.72, 0.84 if big else 0.72, "cover" if big else "hatch")
		s += rng.randf_range(17.0, 34.0)
	s = 5.0
	while s < lap - 8.0:
		var i := c.wrap(roundi(s / t.seg_len))
		var w := rng.randf_range(0.7, 2.2)
		var what: String = ["oil", "drips", "drips", "spill"][rng.randi_range(0, 3)]
		put.call(s, clampf(line.lat[i] + rng.randf_range(-2.5, 2.5), -t.hw[i] + 1.4, t.hw[i] - 1.4), w, w * rng.randf_range(1.0, 1.8), what, rng.randf_range(0.35, 0.8))
		s += rng.randf_range(9.0, 34.0)
	# skid marks: braking for the corners, and away from the grid
	var i := 0
	while i < t.count:
		if line.brake[i] > 0.55 and rng.randf() < 0.42:
			var l := rng.randf_range(14.0, 38.0)
			put.call(fposmod((i + 0.5) * t.seg_len, lap), clampf(line.lat[i] + rng.randf_range(-1.3, 1.3), -t.hw[i] + 1.6, t.hw[i] - 1.6), 1.9, l, "skid", rng.randf_range(0.45, 0.95), true)
			i += 3
		i += 1
	for k in range(-15, 6):
		var q := t.start_idx * t.seg_len + k * Field.SLOT_GAP
		var lat := (1.0 if posmod(k, 2) == 1 else -1.0) * minf(Field.LANE, Field.LANE_SHARE * t.hw[c.wrap(roundi(q / t.seg_len))])
		put.call(fposmod(q + 6.0, lap), lat, 1.9, rng.randf_range(9.0, 16.0), "skid", rng.randf_range(0.6, 1.0), true)


# ---- kerbs ----------------------------------------------------------------------

## Low kerbs against the wall, only where the data has them: [side, from, to (m), width (m)].
static func _kerbs(root: Node3D, c: TrackCtx, line: Dictionary, data: Dictionary) -> void:
	var list: Array = data.get("kerbs", [])
	# across: share of the width, height (m): a chamfer up from the road, a gentle crown, a drop at the wall
	var shape := [Vector2(0.0, 0.0), Vector2(0.05, 0.016), Vector2(0.14, 0.026), Vector2(0.45, 0.038), Vector2(0.85, 0.046), Vector2(1.0, 0.044)]
	var n := 0
	for k: Array in list:
		var side := float(k[0])
		var s0 := float(k[1])
		var s1 := float(k[2])
		var w := float(k[3])
		var m := RoadMesh.new(c, line)
		var rows := ceili((s1 - s0) / 0.5)
		for r in rows + 1:
			var s := s0 + (s1 - s0) * r / rows
			var end := clampf(minf(s - s0, s1 - s) / 2.4, 0.0, 1.0)
			end = end * end * (3.0 - 2.0 * end)
			var h := m.hw(s)
			for p: Vector2 in shape:
				var ww := w * (0.55 + 0.45 * end)
				m.vert(s, side * (h - ww * (1.0 - p.x)), p.y * end + 0.003, Color(end, 1.0, 1.0), Vector2(ww * p.x, s - s0))
		var per := shape.size()
		for r in rows:
			for q in per - 1:
				var a := r * per + q
				if side < 0.0:
					m.face(a, a + per, a + 1, a + per + 1)
				else:
					m.face(a + 1, a + per + 1, a, a + per)
		m.smooth_normals()
		root.add_child(m.instance(mat("kerb"), "kerb-%d" % n))
		n += 1
