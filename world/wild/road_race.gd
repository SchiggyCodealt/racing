## road_race.gd (v8.3): the road of a walled track: its asphalt with the racing line, patches, paint, kerbs, cobbles, and the strip that
## runs on under the barriers. What lies where is road_plan.gd's, the colours are the place's (RoadLook.WALLED).
## ------------------------------------------------------------------
## Everything lies on the road the car drives on (world/real/road_mesh.gd) and is drawn by shaders/race_*.gdshader, which also hold
## the light of the road's own lamps and the wet. Its meshes are on render layer 2 (LAYER), which the lamps' real lights leave out.
extends RefCounted

const RoadLook = preload("res://world/wild/road_look.gd")
const Plan = preload("res://world/wild/road_plan.gd")
const RoadMesh = preload("res://world/real/road_mesh.gd")
const Real = preload("res://world/real/road.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const LAYER := 2
const PATCH := Color(1, 1, 1, 0.0)
const DECAL := Color(1, 1, 1, 1.0)
const YELLOW := Color(0.70, 0.46, 0.07, 0.5)
const BLACK := Color(0.030, 0.030, 0.031, 0.5)

var chunk := 84  # samples a mesh
var tuck := true # the road runs on under what stands at its edge
var k: RoadLook
var p: Plan
var t: BuiltTrack
var c: TrackCtx
var line := {}
var lap := 0.0
var parts: Array[RoadMesh] = []
var white: Color
var mats := {}
var rng := RandomNumberGenerator.new()


static func build(root: Node3D, look: RoadLook) -> RefCounted:
	var s := new()
	s.k = look
	s.p = look.plan
	s.t = look.t
	s.c = look.c
	s.line = {"lat": look.lat, "brake": look.brake, "power": look.power}
	s.lap = s.c.segs * s.t.seg_len
	s.rng.seed = s.c.seed + 8
	var w := Color.html(look.place.paint).srgb_to_linear()
	s.white = Color(w.r * 0.86, w.g * 0.86, w.b * 0.86, 0.5)
	s._materials()
	s._surface(root)
	s._paint(root)
	s._kerbs(root)
	return s


# ---- materials ----------------------------------------------------------------------------------

func _materials() -> void:
	var place := k.place
	for f: String in ["road", "paint", "kerb"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://world/wild/shaders/race_%s.gdshader" % f)
		m.set_shader_parameter("grain_tex", Real._tex("asphalt_pit_lane", "albedo.jpg"))
		m.set_shader_parameter("grain_nrm", Real._tex("asphalt_pit_lane", "normal.jpg"))
		m.set_shader_parameter("macro_tex", Real._tex("tr_road_macro", "map.png"))
		m.set_shader_parameter("cracks_tex", Real._tex("wr_cracks", "map.webp"))
		m.set_shader_parameter("setts_tex", Real._tex("wr_setts", "map.webp"))
		m.set_shader_parameter("tone", Color.html(place.tone))
		m.set_shader_parameter("stone", Color.html(place.get("stone", "#8a8276")))
		var d := Color.html(place.dust[0]).srgb_to_linear()
		m.set_shader_parameter("dust", Vector4(d.r, d.g, d.b, float(place.dust[1])))
		m.set_shader_parameter("rubbered", float(place.rubber))
		m.set_shader_parameter("groove", float(place.get("groove", 5.0)))
		m.set_shader_parameter("aged", float(place.aged))
		m.set_shader_parameter("joints", float(place.get("joints", 0.0)))
		m.set_shader_parameter("lanes", float(place.get("lanes", 0.0)))
		m.set_shader_parameter("wet", float(place.get("wet", 0.0)))
		if p.lamps.size() > 0:
			m.set_shader_parameter("lamps_tex", _lamps_tex())
			m.set_shader_parameter("lamp_every", p.lamp_every)
			m.set_shader_parameter("lamp_count", p.lamps.size())
			m.set_shader_parameter("lamp_ahead", 3 if float(place.get("wet", 0.0)) > 0.0 else 1)
			m.set_shader_parameter("lamp_cone", float(place.lamps.cone))
		if f == "paint":
			m.set_shader_parameter("decal_tex", Real._tex("tr_road_decals", "albedo.png"))
			m.set_shader_parameter("decal_nrm", Real._tex("tr_road_decals", "normal.jpg"))
			var a: Array = p.tunnel if not p.tunnel.is_empty() else [-1000.0, -1000.0]
			var b: Array = p.gallery if not p.gallery.is_empty() else [-1000.0, -1000.0]
			m.set_shader_parameter("tunnel", Vector4(a[0], a[1], b[0], b[1]))
		if f == "kerb" and place.has("kerbs"):
			m.set_shader_parameter("red", Color.html(place.kerbs[0]))
			m.set_shader_parameter("white", Color.html(place.kerbs[1]))
		mats[f] = m


var _lamps: ImageTexture = null


func _lamps_tex() -> ImageTexture:
	if _lamps == null:
		var l: Dictionary = k.place.lamps
		var im := Image.create(p.lamps.size(), 2, false, Image.FORMAT_RGBAF)
		var hue := Color.html(l.color).srgb_to_linear()
		for q in p.lamps.size():
			var at: Vector3 = p.lamps[q].at
			im.set_pixel(q, 0, Color(at.x, at.y, at.z, 0.0 if p.lamps[q].off else float(l.power)))
			im.set_pixel(q, 1, hue)
		_lamps = ImageTexture.create_from_image(im)
	return _lamps


# ---- the surface ----------------------------------------------------------------------------------

func _add(root: Node3D, m: RoadMesh, mat: String, name: String, shadow := false) -> void:
	var mi := m.instance(mats[mat], name, shadow)
	if mi != null:
		mi.layers = LAYER
		root.add_child(mi)


## The road from wall to wall, what runs on under the barriers and a skirt down into the ground (none on bridges: road_works.gd).
func _surface(root: Node3D) -> void:
	var apron := float(k.place.apron)
	# across: shares of half the width, and m from it. (Where a band is painted inside, the road has edges under the band's own: between
	# rows that turn from level to banked its triangles are not flat, and came through the paint in teeth.)
	var cols := [Vector2(1.0, 0.0), Vector2(0.5, 0.0), Vector2.ZERO, Vector2(-0.5, 0.0), Vector2(-1.0, 0.0)]
	if k.place.has("band"):
		var side := -p.outside()
		for m: float in [float(k.place.band[0]) + 0.45, float(k.place.band[0])]:
			cols.append(Vector2(side, -side * m))
		cols.append(Vector2(-side, side * 0.9))
		cols.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x * 8.0 + a.y > b.x * 8.0 + b.y)
	var q := 0
	var i0 := 0
	# cobbles: in the towns where the place has them
	var setts := PackedFloat32Array()
	setts.resize(t.count)
	if k.place.has("cobbles"):
		if k.place.cobbles is Array:
			for s: Dictionary in k.site.json("spots"):
				if (k.place.cobbles as Array).has(s.kind):
					for i in t.count:
						if Vector2(t.px[i] - float(s.x), t.pz[i] - float(s.z)).length() < float(s.r) + 45.0:
							setts[i] = 1.0
		else:
			for i in t.count:
				setts[i] = p.town[i]
	while i0 < c.segs:
		var i1 := mini(i0 + chunk, c.segs)
		var m := RoadMesh.new(c, line)
		var under := RoadMesh.new(c, line)
		var per := cols.size()
		for r in range(i0, i1 + 1):
			var i := c.wrap(r)
			var s := r * m.sl
			var h := t.hw[i]
			var e := Vector4(setts[i], p.in_tunnel[i], t.nx[i], t.nz[i])
			var a := 0.9 if p.on_bridge[i] != 0 else apron
			var down := -0.5 if p.on_bridge[i] != 0 else -1.7
			if k.kick[i] > 0.05 and k.place.get("show", false):
				a = 0.3  # (road_works.gd builds its sides)
				down = -0.2
			var dry := Color(0.0 if p.in_tunnel[i] != 0 or Plan._hit([p.gallery] if not p.gallery.is_empty() else [], s, s, 0.0) else 1.0, 1.0, 1.0)
			for f: Vector2 in cols:
				m.vert(s, f.x * h + f.y, 0.0, dry, Vector2.ZERO, e)
			for v: Vector2 in [] if not tuck else [Vector2(h + a, down), Vector2(h + a, 0.0), Vector2(h, 0.0), Vector2(-h, 0.0), Vector2(-h - a, 0.0), Vector2(-h - a, down)]:
				under.vert(s, v.x, v.y, dry, Vector2.ZERO, e)
		for r in i1 - i0:
			for v in per - 1:
				var a := r * per + v
				m.face(a, a + per, a + 1, a + per + 1)
			for v: int in [0, 1, 3, 4] if tuck else []:
				var a := r * 6 + v
				under.face(a, a + 6, a + 1, a + 7)
		var shadow := false   # (only a ramp throws one)
		for r in range(i0, i1 + 1):
			shadow = shadow or k.kick[c.wrap(r)] > 0.01
		_add(root, m, "road", "road-surface-%d" % q, shadow)
		if tuck:
			_add(root, under, "road", "road-apron-%d" % q, shadow)
		q += 1
		i0 = i1


# ---- patches, paint, decals --------------------------------------------------------------------------

func at(s: float) -> RoadMesh:
	return parts[clampi(int(fposmod(s, lap) / (chunk * t.seg_len)), 0, parts.size() - 1)]


func hw(s: float) -> float:
	return parts[0].hw(s)


## A band along the road, cut where the meshes meet.
func band(a: float, b: float, la: Variant, lb: Variant, color: Color, worn: float) -> void:
	var step := chunk * t.seg_len
	if t.closed and a < 0.0:
		band(a + lap, minf(b, 0.0) + lap, _shift(la, -lap), _shift(lb, -lap), color, worn)
		a = 0.0
	if t.closed and b > lap:
		band(0.0, b - lap, _shift(la, lap), _shift(lb, lap), color, worn)
		b = lap
	a = maxf(a, 0.0)
	b = minf(b, lap)
	while a < b - 0.05:
		var e := minf((floorf((a + 0.01) / step) + 1.0) * step, b)
		at(a + 0.01).strip(a, e, la, lb, color, Vector4(worn, 0, 0, 0))
		a = e


func _shift(l: Variant, by: float) -> Variant:
	return (func(q: float) -> float: return (l as Callable).call(q + by)) if l is Callable else l


func _paint(root: Node3D) -> void:
	var n := ceili(float(c.segs) / chunk)
	for q in n:
		parts.append(RoadMesh.new(c, line))
	_patches()
	_bands()
	_lines()
	if float(k.place.get("lanes", 0.0)) > 0.0:
		_motorway()
	elif k.place.has("street") and k.place.get("zebra", true):
		_street()
	_ramps()
	_grid()
	_decals()
	for q in n:
		_add(root, parts[q], "paint", "road-paint-%d" % q)


func _bare(s: float) -> bool:
	return p.town[p.at(s)] != 0 and k.place.has("cobbles") and not (k.place.cobbles is Array)


func _patches() -> void:
	var s := 40.0
	var aged := float(k.place.aged)
	while s < lap - 90.0:
		var l := rng.randf_range(18.0, 90.0)
		if not _bare(s) and not _bare(s + l):
			var shade := rng.randf_range(0.74, 0.92) if rng.randf() < 0.7 else rng.randf_range(1.06, 1.16)
			_lay(s, l, func(q: float) -> float: return hw(q) + 0.3, func(q: float) -> float: return -hw(q) - 0.3, Vector4(13.0, l, shade, rng.randf_range(0.1, 0.5)))
		s += l + rng.randf_range(60.0, 190.0) / (0.5 + aged)
	s = 12.0
	while s < lap - 60.0:
		var h := hw(s)
		var w := rng.randf_range(0.55, 1.2)
		var l := rng.randf_range(6.0, 42.0)
		if rng.randf() < 0.3:
			w = rng.randf_range(1.6, 3.4)
			l = rng.randf_range(2.0, 6.0)
		var x := rng.randf_range(-h + 1.0, h - 1.0 - w)
		if not _bare(s) and not _bare(s + l) and s + l < lap - 1.0:
			if rng.randf() < 0.18:
				at(s).strip(s, s + w, h + 0.1, -h - 0.1, PATCH, Vector4(h * 2.0, w, rng.randf_range(0.62, 0.8), 0.45))
			else:
				_lay(s, l, x + w, x, Vector4(w, l, rng.randf_range(0.64, 0.88), rng.randf_range(0.2, 0.6)))
		s += rng.randf_range(18.0, 70.0) / (0.4 + aged)


func _lay(s: float, l: float, la: Variant, lb: Variant, extra: Vector4) -> void:
	var step := chunk * t.seg_len
	var a := s
	while a < s + l - 0.01:
		var b := minf(s + l, (floorf((a + 0.01) / step) + 1.0) * step)
		at(a + 0.01).strip(a, minf(b, lap), la, lb, PATCH, extra, 0.006, Rect2(0.0, 1.0 - (b - s) / l, 1.0, (b - a) / l))
		a = b


## The speedway's apron: its inner metres painted, two yellow lines beside it.
func _bands() -> void:
	if not k.place.has("band"):
		return
	var w := float(k.place.band[0])
	var col := Color.html(k.place.band[1]).srgb_to_linear()
	col.a = 0.5
	var side := -p.outside()
	band(0.0, lap, func(q: float) -> float: return maxf(side * hw(q), side * (hw(q) - w)), func(q: float) -> float: return minf(side * hw(q), side * (hw(q) - w)), col, 0.27)
	for o: float in [0.0, 0.34]:
		band(0.0, lap, func(q: float) -> float: return side * (hw(q) - w - o) + 0.07, func(q: float) -> float: return side * (hw(q) - w - o) - 0.07, YELLOW, 0.22)
	# and a white line below the outer wall
	band(0.0, lap, func(q: float) -> float: return -side * (hw(q) - 0.9) + 0.06, func(q: float) -> float: return -side * (hw(q) - 0.9) - 0.06, white, 0.22)


## The lines at the edges (round the kerbs), the middle one.
func _lines() -> void:
	var off := float(k.place.edge[0])
	var half := float(k.place.edge[1])
	for side: float in [1.0, -1.0]:
		if half <= 0.0 or (k.place.has("band")):
			break
		var a := PackedFloat32Array()
		a.resize(t.count)
		a.fill(off)
		for q: Array in p.kerbs:
			if float(q[0]) == side:
				var i0 := floori(float(q[1]) / t.seg_len) - 1
				var i1 := ceili(float(q[2]) / t.seg_len) + 1
				for i in range(i0 - 9, i1 + 10):
					var f := 1.0 - smoothstep(0.0, 9.0, float(maxi(i0 - i, i - i1)))
					a[c.wrap(i)] = maxf(a[c.wrap(i)], lerpf(off, float(q[3]) + 0.16, f))
		var x := func(q: float, e: float) -> float:
			var f := q / t.seg_len
			return side * (hw(q) - lerpf(a[c.wrap(floori(f))], a[c.wrap(floori(f) + 1)], f - floorf(f))) + e
		# (none on cobbles)
		var from := 0
		while from < c.segs:
			var to := from
			while to < c.segs and _bare(to * t.seg_len) == _bare(from * t.seg_len):
				to += 1
			if not _bare(from * t.seg_len):
				band(from * t.seg_len, to * t.seg_len, func(q: float) -> float: return x.call(q, half), func(q: float) -> float: return x.call(q, -half), white, 0.24)
			from = to
	var mid: Array = k.place.centre
	if float(mid[2]) <= 0.0:
		return
	var w := float(mid[2])
	var s := 30.0
	while s < lap - 40.0:
		if not _bare(s) and p.to_line(s) > 40.0 and k.kick[p.at(s)] < 0.05:
			var solid := absf(c.kappa[p.at(s)]) > 0.012
			at(s).strip(s, minf(s + (float(mid[1]) if solid else float(mid[0])), lap), w, -w, white, Vector4(0.34 + 0.18 * rng.randf(), 0, 0, 0))
		s += float(mid[1])


## A motorway's: lane lines, the hard shoulder's solid one with its ribs, arrows before the exits.
func _motorway() -> void:
	var l := float(k.place.lanes)
	var s := 0.0
	var h := t.hw[0]
	var n := floori(h * 2.0 / l)
	while s < lap - 8.0:
		for q in range(2, n):
			at(s).strip(s, s + 6.0, h - q * l + 0.075, h - q * l - 0.075, white, Vector4(0.20 + 0.1 * rng.randf(), 0, 0, 0))
		s += float(k.place.centre[1])
	# (the shoulder is on the right)
	band(0.0, lap, func(q: float) -> float: return -(hw(q) - l) + 0.10, func(q: float) -> float: return -(hw(q) - l) - 0.10, white, 0.18)
	s = 4.0
	while s < lap - 6.0:
		if fmod(s, 420.0) < 90.0:
			at(s).strip(s, s + 2.0, func(q: float) -> float: return -hw(q) + l - 0.5, func(q: float) -> float: return -hw(q) + 0.6, white, Vector4(0.34, 0, 0, 0))
			s += 6.0
		else:
			s += 12.0
	s = 160.0
	while s < lap - 100.0:
		if p.to_line(s) > 90.0:
			for q in range(1, n - 1):
				_arrow(s, h - (q + 0.5) * l, 1.0, 1 if q == n - 2 else 0, 0.26)
		s += 310.0


## Zebra crossings with their dashes, arrows, yellow kerbside lines.
func _street() -> void:
	for r: Array in p.towns:
		var s := float(r[0]) + rng.randf_range(16.0, 60.0)
		while s < float(r[1]) - 10.0:
			var i := p.at(s)
			if p.to_line(s) > 60.0 and k.kick[i] < 0.02 and absf(c.kappa[i]) < 0.02 and p.on_bridge[i] == 0:
				var h := hw(s)
				var m := at(s)
				var x := -h + 0.55
				var worn := 0.24 + 0.2 * rng.randf()
				while x < h - 0.9:
					m.strip(s - 1.6, s + 1.6, x + 0.5, x, white, Vector4(worn, 0, 0, 0))
					x += 1.0
				if s > 20.0:
					_arrow(s - 14.0, -h * 0.5, 1.0, rng.randi_range(0, 2), worn + 0.05)
			s += rng.randf_range(110.0, 260.0)
	var s := 90.0
	while s < lap - 120.0:
		var l := rng.randf_range(24.0, 80.0)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var clear := p.town[p.at(s)] != 0 and not Plan._hit(p.kerbs.map(func(q: Array) -> Array: return [q[1], q[2]]), s, s + l, 14.0)
		if clear:
			band(s, s + l, func(q: float) -> float: return side * (hw(q) - 0.9) + 0.06, func(q: float) -> float: return side * (hw(q) - 0.9) - 0.06, YELLOW, 0.36 + 0.2 * rng.randf())
		s += l + rng.randf_range(90.0, 300.0)


func _arrow(s: float, lat: float, dir: float, kind: int, worn: float) -> void:
	if s < 4.0 or s > lap - 4.0 or _bare(s):
		return
	Real._arrow(at(s), s, lat, dir, kind, worn)


## A ramp: painted boards in the show's colours, arrows up it, a striped lip, the place where one lands.
func _ramps() -> void:
	for j: Dictionary in t.kickers:
		var a := int(j.foot) * t.seg_len
		var b := int(j.lip) * t.seg_len
		var h := hw(b) - 0.25
		if k.place.get("show", false):
			var blue := Color(0.03, 0.13, 0.42, 0.5)
			band(a, b, h, -h, blue, 0.16)
			var s := a + 1.5
			while s < b - 3.0:
				# chevrons right across, pointing up it
				for side: float in [1.0, -1.0]:
					var m := at(s)
					for q in 6:
						var x0 := h * q / 6.0
						var x1 := h * (q + 1) / 6.0
						var y0 := 2.2 - 2.2 * q / 6.0
						var y1 := 2.2 - 2.2 * (q + 1) / 6.0
						m.shape(s, 0.0, PackedVector2Array([Vector2(side * x0, y0), Vector2(side * x1, y1), Vector2(side * x1, y1 + 1.0), Vector2(side * x0, y0 + 1.0)]), YELLOW, Vector4(0.16, 0, 0, 0))
				s += 4.6
		var x := -h
		var q := 0
		while x < h - 0.05:
			at(b - 0.5).strip(b - 0.95, b - 0.08, minf(x + 0.9, h), x, Color(0.62, 0.035, 0.03, 0.5) if q % 2 == 0 else white, Vector4(0.12, 0, 0, 0))
			x += 0.9
			q += 1


func _grid() -> void:
	var first := t.start_idx * t.seg_len
	for q in range(-19 if t.closed else 0, 4 if t.closed else 1):
		var s := first + q * Field.SLOT_GAP
		var i := c.wrap(roundi(s / t.seg_len))
		var lat := (1.0 if posmod(q, 2) == 1 else -1.0) * minf(Field.LANE, Field.LANE_SHARE * t.hw[i])
		s = fposmod(s, lap)
		var m := at(s)
		var w := Vector4(0.18, 0, 0, 0)
		var nose := s + 2.7
		m.strip(nose, nose + 0.16, lat + 1.3, lat - 1.3, white, w)
		m.strip(nose - 1.1, nose, lat + 1.3, lat + 1.16, white, w)
		m.strip(nose - 1.1, nose, lat - 1.16, lat - 1.3, white, w)
		var o := 1.0 if lat > 0.0 else -1.0
		m.strip(nose - 1.5, nose - 1.36, lat + o * 2.6, lat + o * 1.45, YELLOW, w)
	for g: int in ([0] if t.closed else [t.start_line, t.finish_idx]):
		var s := g * t.seg_len
		var m := at(s)
		var h := t.hw[g]
		var cells := ceili(2.0 * h / 0.5)
		var cw := 2.0 * h / cells
		for row in 4:
			for q in cells:
				m.strip(s - 0.8 + row * 0.5, s - 0.3 + row * 0.5, h - q * cw, h - (q + 1) * cw, white if (row + q) % 2 else BLACK, Vector4(0.08, 0, 0, 0))


func _put(s: float, lat: float, w: float, l: float, what: String, strength := 1.0, turned := false) -> void:
	if s - l * 0.5 < 0.5 or s + l * 0.5 > lap - 0.5:
		return
	var r: Rect2 = Real.DECALS[what]
	r = Rect2((r.position + Vector2(1, 1)) / 1024.0, (r.size - Vector2(2, 2)) / 1024.0)
	at(s).strip(s - l / 2.0, s + l / 2.0, lat + w / 2.0, lat - w / 2.0, DECAL, Vector4(strength, 0, 0, 0), 0.008, r, turned)


func _decals() -> void:
	var s := 20.0
	while s < lap - 12.0:
		var i := p.at(s)
		# gullies in the gutter, covers in the lanes: streets only
		if p.town[i] != 0 and p.on_bridge[i] == 0 and k.kick[i] < 0.02:
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			if absf(c.kappa[i]) < 0.012:
				_put(s, side * (t.hw[i] - 0.65), 0.62, 0.62, "grate")
			if rng.randf() < 0.5 and not k.place.has("lanes"):
				var big := rng.randf() < 0.6
				_put(s + rng.randf_range(4.0, 12.0), rng.randf_range(-0.7, 0.7) * t.hw[i], 0.84 if big else 0.72, 0.84 if big else 0.72, "cover" if big else "hatch")
		s += rng.randf_range(17.0, 38.0)
	s = 5.0
	while s < lap - 8.0:
		var i := p.at(s)
		var w := rng.randf_range(0.7, 2.2)
		var what: String = ["oil", "drips", "drips", "spill"][rng.randi_range(0, 3)]
		_put(s, clampf(k.lat[i] + rng.randf_range(-2.5, 2.5), -t.hw[i] + 1.4, t.hw[i] - 1.4), w, w * rng.randf_range(1.0, 1.8), what, rng.randf_range(0.35, 0.8))
		s += rng.randf_range(14.0, 48.0)
	var i := 0
	while i < t.count:
		if (k.brake[i] > 0.45 and rng.randf() < 0.42) or (k.power[i] > 0.6 and rng.randf() < 0.10):
			var l := rng.randf_range(14.0, 38.0)
			_put((i + 0.5) * t.seg_len, clampf(k.lat[i] + rng.randf_range(-1.5, 1.5), -t.hw[i] + 1.6, t.hw[i] - 1.6), 1.9, l, "skid", rng.randf_range(0.45, 0.95), true)
			i += 3
		i += 1
	for q in range(-19 if t.closed else 0, 4 if t.closed else 1):
		var g := t.start_idx * t.seg_len + q * Field.SLOT_GAP
		var lat := (1.0 if posmod(q, 2) == 1 else -1.0) * minf(Field.LANE, Field.LANE_SHARE * t.hw[p.at(g)])
		_put(fposmod(g + 6.0, lap), lat, 1.9, rng.randf_range(9.0, 16.0), "skid", rng.randf_range(0.6, 1.0), true)


# ---- kerbs ---------------------------------------------------------------------------------------------

## Low kerbs against the wall: a chamfer up from the road, a gentle crown.
func _kerbs(root: Node3D) -> void:
	var shape := [Vector2(0.0, 0.0), Vector2(0.05, 0.016), Vector2(0.14, 0.028), Vector2(0.45, 0.044), Vector2(0.85, 0.052), Vector2(1.0, 0.050)]
	var per := shape.size()
	var n := 0
	for q: Array in p.kerbs:
		var side := float(q[0])
		var s0 := float(q[1])
		var s1 := float(q[2])
		var w := float(q[3])
		var m := RoadMesh.new(c, line)
		var rows := ceili((s1 - s0) / 1.0)
		for r in rows + 1:
			var s := s0 + (s1 - s0) * r / rows
			var end := clampf(minf(s - s0, s1 - s) / 3.0, 0.0, 1.0)
			end = end * end * (3.0 - 2.0 * end)
			var h := m.hw(s)
			for v: Vector2 in shape:
				var ww := w * (0.45 + 0.55 * end)
				m.vert(s, side * (h - ww * (1.0 - v.x)), v.y * end + 0.004, Color(end, 1.0, 1.0), Vector2(ww * v.x, s - s0))
		for r in rows:
			for e in per - 1:
				var a := r * per + e
				if side < 0.0:
					m.face(a, a + per, a + 1, a + per + 1)
				else:
					m.face(a + 1, a + per + 1, a, a + per)
		m.smooth_normals()
		_add(root, m, "kerb", "kerb-%d" % n)
		n += 1
