## city_walls.gd (v8.0): builds one chunk of the realistic city from the plan (data/sites/<id>/city.bin).
## ------------------------------------------------------------------
## The plan (tools/real/city/plan.py) knows outlines, storeys, kinds and roofs, but no heights above the sea:
## here every wall looks up the ground (site.height), so storeys are counted from the front door, the ground
## floor steps up or down with a sloping street, and the foot of each wall goes below the lowest ground there.
## Fills plain arrays (safe on a worker thread); city.gd makes the meshes and MultiMeshes of them.
extends RefCounted

const Kit = preload("res://world/real/city_kit.gd")
enum { GF_NONE, GF_SHOP, GF_HOME, GF_GARAGE, GF_ARCADE, GF_CAFE, GF_PLAIN }
const HEAD := 2.6            # least height of a ground floor (m)
const UP := Vector3.UP
const AWNINGS: Array[Color] = [Color(0.45, 0.2, 0.07, 1), Color(0.05, 0.16, 0.11, 1), Color(0.3, 0.05, 0.05, 1), Color(0.55, 0.42, 0.2, 0),
	Color(0.62, 0.55, 0.42, 0), Color(0.05, 0.09, 0.2, 1), Color(0.5, 0.24, 0.08, 0), Color(0.6, 0.56, 0.48, 0)]

const PARASOLS: Array[Color] = [Color(0.8, 0.78, 0.72, 0), Color(0.04, 0.08, 0.2, 0), Color(0.6, 0.2, 0.06, 0), Color(0.75, 0.73, 0.66, 1), Color(0.06, 0.2, 0.18, 0)]

## The plan's tables (rows of floats, widths below), shared by every chunk.
class Plan:
	const WB := 29
	const WV := 14
	const WP := 2
	const WR := 12
	const WT := 5
	const WI := 8
	var b := PackedFloat32Array()
	var v := PackedFloat32Array()
	var p := PackedFloat32Array()
	var r := PackedFloat32Array()
	var t := PackedFloat32Array()
	var i := PackedFloat32Array()
	var ids: Array = []
	var info: Array = []
	var kinds: Array[Dictionary] = []      # each building's kind
	var items: Dictionary = {}             # building -> rows of i
	var cornices: Array[PackedVector2Array] = []

	func load_from(site: Site) -> void:
		var head: Dictionary = site.json("city")
		var raw := FileAccess.get_file_as_bytes(site.path("city.bin"))
		for k: String in head.tables:
			var row: Array = head.tables[k]
			set(k, raw.slice(int(row[0]), int(row[0]) + int(row[1]) * int(row[2]) * 4).to_float32_array())
		ids = head.ids
		info = head.info
		var table := Kit.kinds()
		for x: Array in info:
			kinds.append(table.kinds[x[0]])
		for name: String in table.cornices:
			var c := PackedVector2Array()
			for q: Array in table.cornices[name]:
				c.append(Vector2(q[0], q[1]))
			cornices.append(c)
		for k in i.size() / WI:
			var at := int(i[k * WI + 1])
			if not items.has(at):
				items[at] = []
			(items[at] as Array).append(k)

var plan: Plan
var site: Site
var bins: Array[Kit.Bin] = []
# facade surface
var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var c0 := PackedFloat32Array()
var c1 := PackedFloat32Array()
var c2 := PackedByteArray()
var col := PackedColorArray()
var idx := PackedInt32Array()
# roof surface
var rv := PackedVector3Array()
var rn := PackedVector3Array()
var ruv := PackedVector2Array()
var rc := PackedColorArray()
var rl := PackedFloat32Array()
var ridx := PackedInt32Array()
# the building at work
var _rng := RandomNumberGenerator.new()
var _tier := 0
var _wall: Color
var _trim: Color
var _rail: Color
var _rail_kind := 0
var _deep := 1.0
var _road_y := 0.0
var _tight := false          # a wall close to the road: no plants, nothing deep under 9 m
var _kd: Dictionary


func _init(p_plan: Plan, p_site: Site) -> void:
	plan = p_plan
	site = p_site
	for k in 7:
		bins.append(Kit.Bin.new())


func building(at: int) -> void:
	var o := at * Plan.WB
	var b := plan.b
	_tier = int(b[o + 7])
	_kd = plan.kinds[at]
	_rng.seed = int(b[o + 11] * 1e6) + at
	_wall = Color(b[o + 8], b[o + 9], b[o + 10], b[o + 11])
	_trim = _wall.lerp(Color(0.86, 0.83, 0.75), 0.7)
	_rail = Color(b[o + 25], b[o + 26], b[o + 27])
	_rail_kind = int(b[o + 24])
	_deep = b[o + 28]
	var sh := b[o + 5]
	# column 15: 1 stands on the tunnel's roof, 2 has its door at the road's height
	var y0 := b[o + 16] if b[o + 15] > 0.5 else maxf(site.height(b[o + 2], b[o + 3]), 1.2) + 0.03
	var y1 := y0 + b[o + 4]                    # where the storeys begin at the front door
	var top := y1
	for k in int(b[o + 18]):
		var w := (int(b[o + 17]) + k) * Plan.WV
		var f0 := int(plan.v[w])
		var f1 := int(plan.v[w + 1])
		top = y1 + (f1 - 1) * sh
		if plan.v[w + 3] > 0.5:
			var bottom := NAN if f0 == 0 and absf(b[o + 15] - 1.0) > 0.5 else (y0 if f0 == 0 else y1 + (f0 - 1) * sh)
			_volume(o, w, f0, y0, y1, bottom, top, sh)
		_roof(o, w, top)
	if plan.items.has(at):
		for k: int in plan.items[at]:
			_item(k * Plan.WI, top, o)


# ------------------------------------------------------------ walls

func _volume(o: int, w: int, f0: int, y0: float, y1: float, bottom: float, top: float, sh: float) -> void:
	var pv := plan.v
	var pt0 := int(pv[w + 2])
	var np := int(pv[w + 3])
	var flags := int(pv[w + 9])
	var parapet := plan.b[o + 19] if flags & 8 else 0.0
	if flags & 16:
		parapet *= 0.55
	var ring := PackedVector2Array()
	ring.resize(np)
	for i in np:
		ring[i] = Vector2(plan.p[(pt0 + i) * 2], plan.p[(pt0 + i) * 2 + 1])
	var party := PackedByteArray()
	party.resize(np)
	var r0 := int(pv[w + 4])
	var nr := int(pv[w + 5])
	for k in nr:
		var r := (r0 + k) * Plan.WR
		var s := int(plan.r[r])
		var q := int(plan.r[r + 1])
		if int(plan.r[r + 9]) & 2:
			for j in q:
				party[(s + j) % np] = 1
		_run(o, ring, r, (r0 + posmod(k - 1, nr)) * Plan.WR, (r0 + (k + 1) % nr) * Plan.WR, f0, y0, y1, bottom, top, sh, parapet)
	if _tier < 3 and parapet > 0.0:
		_parapet(ring, top, parapet)
	if _tier < 2 and np > 2:
		_sweep(ring, party, top, plan.cornices[int(pv[w + 10])], _trim)
	if flags & 2:
		_eaves(ring, top, pv[w + 12])


## One run of walls: whole bays from end to end, cut only where the ground floor's level changes.
func _run(o: int, ring: PackedVector2Array, r: int, rp: int, rq: int, f0: int, y0: float, y1: float, bottom: float, top: float, sh: float, parapet: float) -> void:
	var pr := plan.r
	var np := ring.size()
	var s := int(pr[r])
	var q := int(pr[r + 1])
	var nb := int(pr[r + 3])
	var bw := pr[r + 4]
	var mg := pr[r + 5]
	var style := pr[r + 6]
	var pattern := int(pr[r + 7])
	var gf := int(pr[r + 8])
	var flags := int(pr[r + 9])
	var road := pr[r + 10]
	var pts := PackedVector2Array()
	var us := PackedFloat32Array([-mg])
	var dirs := PackedVector2Array()
	for j in q + 1:
		pts.append(ring[(s + j) % np])
		if j > 0:
			us.append(us[j - 1] + pts[j - 1].distance_to(pts[j]))
			dirs.append((pts[j] - pts[j - 1]).normalized())
	var end := us[q]
	# where the storeys begin, bay by bay: at least HEAD above the ground
	var cuts := PackedFloat32Array([-mg])
	var lines := PackedInt32Array()
	if f0 > 0 or not is_nan(bottom):
		lines.append(f0 - 1 if f0 > 0 else 0)
	else:
		var last := roundi((top - y1) / sh)
		var steps := nb if nb > 0 and _tier < 3 else 1
		var ga := _ground(pts, us, -mg)
		for b in steps:
			var ub := end if b == steps - 1 else (b + 1) * bw
			var gb := _ground(pts, us, ub)
			var k := mini(ceili((maxf(ga, gb) + HEAD - y1) / sh - 0.001), last)
			ga = gb
			if lines.is_empty():
				lines.append(k)
			elif lines[lines.size() - 1] != k:
				cuts.append(b * bw)
				lines.append(k)
	cuts.append(end)
	var geo := 8.0 if _tier < 2 else 0.0
	if _tier < 1 and nb > 0:                         # how far the road's edge is, and how high (nothing hangs over it)
		road = INF
		for t in 13:
			var c := pts[0].lerp(pts[q], t / 12.0)
			var near := site.near(c.x, c.y, 25.0)
			if near.d < road:
				road = near.d
				_road_y = site.track.py[near.i]
	var real := _tier < 2 and nb > 0 and pattern > 0 and f0 == 0
	for g in lines.size():
		var line0 := y1 + lines[g] * sh
		var kind := gf
		if lines[g] < 0 and flags & 5 == 0 and gf != GF_NONE and gf != GF_PLAIN:
			kind = GF_HOME
		if f0 > 0:
			kind = GF_NONE
		for j in q:
			var ua := maxf(cuts[g], us[j])
			var ub := minf(cuts[g + 1], us[j + 1])
			if ub - ua < 0.02:
				continue
			var a := pts[j] + dirs[j] * (ua - us[j])
			var e := pts[j] + dirs[j] * (ub - us[j])
			var na := _out(dirs[j]) if j == 0 or ua > us[j] + 0.01 else _out((dirs[j] + dirs[j - 1]).normalized())
			var ne := _out(dirs[j]) if j == q - 1 or ub < us[j + 1] - 0.01 else _out((dirs[j] + dirs[j + 1]).normalized())
			var ha := bottom
			var he := bottom
			if is_nan(bottom):
				ha = site.height(a.x, a.y)
				he = site.height(e.x, e.y)
				var dip := 0.0
				var m := int((ub - ua) / 4.0)
				for x in m:
					var t := (x + 1.0) / (m + 1.0)
					var c := a.lerp(e, t)
					dip = maxf(dip, lerpf(ha, he, t) - site.height(c.x, c.y))
				_wall_quad(a, e, na, ne, ua, ub, ha - dip - 0.6, he - dip - 0.6, ha, he, top + parapet, y0, o, style, nb, bw, sh, line0, top, kind + geo, mg, pattern)
			else:
				_wall_quad(a, e, na, ne, ua, ub, ha, he, ha, he, top + parapet, y0, o, style, nb, bw, sh, line0, top, kind + geo, mg, pattern)
		if real:
			_balconies(ring, pts, us, dirs, cuts[g], cuts[g + 1], line0, top, sh, nb, bw, pattern, road, rp, rq, s, q)
		if _tier < 1 and nb > 0 and (kind == GF_SHOP or kind == GF_CAFE) and road > 4.0 and is_nan(bottom):
			_shop_awnings(pts, us, dirs, cuts[g], cuts[g + 1], line0, nb, bw, kind, road)
	if _tier < 2 and f0 == 0 and nb > 1 and int(plan.info[o / Plan.WB][3] == "mansard"):
		_dormers(pts, us, dirs, nb, bw, top)


static func _out(d: Vector2) -> Vector3:
	return Vector3(-d.y, 0.0, d.x)


func _ground(pts: PackedVector2Array, us: PackedFloat32Array, u: float) -> float:
	for j in pts.size() - 1:
		if u <= us[j + 1] or j == pts.size() - 2:
			var c := pts[j].lerp(pts[j + 1], clampf((u - us[j]) / maxf(us[j + 1] - us[j], 0.01), 0.0, 1.0))
			return site.height(c.x, c.y)
	return 0.0


func _wall_quad(a: Vector2, e: Vector2, na: Vector3, ne: Vector3, ua: float, ub: float, ya: float, ye: float, ha: float, he: float, top: float,
		y0: float, o: int, style: float, nb: int, bw: float, sh: float, line0: float, eave: float, gk: float, mg: float, pattern: int) -> void:
	var at := v.size()
	v.append_array(PackedVector3Array([Vector3(a.x, ya, a.y), Vector3(a.x, top, a.y), Vector3(e.x, top, e.y), Vector3(e.x, ye, e.y)]))
	n.append_array(PackedVector3Array([na, na, ne, ne]))
	uv.append_array(PackedVector2Array([Vector2(ua, ya - y0), Vector2(ua, top - y0), Vector2(ub, top - y0), Vector2(ub, ye - y0)]))
	uv2.append_array(PackedVector2Array([Vector2(ya - ha, mg), Vector2(top - ha, mg), Vector2(top - he, mg), Vector2(ye - he, mg)]))
	var b := plan.b
	var seed := b[o + 11]
	var shut := PackedByteArray([int(b[o + 12] * 255.0), int(b[o + 13] * 255.0), int(b[o + 14] * 255.0), pattern])
	for k in 4:
		c0.append_array(PackedFloat32Array([style, seed, nb, bw]))
		c1.append_array(PackedFloat32Array([sh, line0 - y0, eave - y0, gk]))
		c2.append_array(shut)
		col.append(_wall)
	idx.append_array(PackedInt32Array([at, at + 1, at + 2, at, at + 2, at + 3]))


# ------------------------------------------------------------ what sticks out

## The same rule as balcony() in real_facade.gdshader.
static func has_balcony(p: int, b: int, nb: int, f: int, nf: int) -> bool:
	match p:
		0:
			return false
		2:
			return (b if b < nb * 0.5 else nb - 1 - b) % 2 == 0
		3:
			return absf(b - (nb - 1) * 0.5) <= maxf(0.5, nb / 6.0)
		5:
			return f == 0 or f == nf - 1 or absf(b - (nb - 1) * 0.5) <= maxf(0.5, nb / 6.0)
	return true


func _balconies(ring: PackedVector2Array, pts: PackedVector2Array, us: PackedFloat32Array, dirs: PackedVector2Array, ua: float, ub: float, line0: float, top: float,
		sh: float, nb: int, bw: float, pattern: int, road: float, rp: int, rq: int, s: int, q: int) -> void:
	var nf := roundi((top - line0) / sh)
	var b0 := maxi(0, roundi(ua / bw))
	var b1 := mini(nb, roundi(ub / bw)) if ub < us[us.size() - 1] - 0.01 else nb
	var np := ring.size()
	# long balconies meet round the corner when the next wall has them too
	var long := pattern == 4 or pattern == 7
	for f in nf:
		var y := line0 + f * sh
		_tight = _tier < 1 and road < 6.1 and y < _road_y + 14.0
		var deep := clampf(road - 4.0, 0.16, _deep) if _tight else _deep
		var j0 := 0.0
		var j1 := 0.0
		if long and b0 == 0 and int(plan.r[rp + 7]) in [4, 7]:
			j0 = _corner(ring[posmod(s - 1, np)], pts[0], pts[1]) * deep + us[0] * -1.0
		if long and b1 == nb and int(plan.r[rq + 7]) in [4, 7]:
			j1 = _corner(pts[q - 1], pts[q], ring[(s + q + 1) % np]) * deep + us[q] - nb * bw
		var b := b0
		while b < b1:
			if not has_balcony(pattern, b, nb, f, nf):
				b += 1
				continue
			var e := b + 1
			var joined := pattern == 4 or pattern == 7 or pattern == 5 and (f == 0 or f == nf - 1) or pattern == 3 or pattern == 5
			while joined and e < b1 and has_balcony(pattern, e, nb, f, nf):
				e += 1
			var x0 := b * bw + (0.12 if not joined else 0.04)
			var x1 := e * bw - (0.12 if not joined else 0.04)
			var c0_ := 0.0
			var c1_ := 0.0
			if b == 0 and j0 > 0.0:
				x0 = -j0
				c0_ = 1.0
			if e == nb and j1 > 0.0:
				x1 = nb * bw + j1
				c1_ = 1.0
			_balcony(pts, us, dirs, x0, x1, y, sh, bw, deep, c0_ > 0.0, c1_ > 0.0, f == nf - 1, nb)
			b = e


## tan of half the turn at b (0 for a corner that goes inwards or hardly bends).
static func _corner(a: Vector2, b: Vector2, c: Vector2) -> float:
	var t := (b - a).angle_to(c - b)
	return tan(minf(t, 2.0) * 0.5) if t > 0.05 else 0.0


func _balcony(pts: PackedVector2Array, us: PackedFloat32Array, dirs: PackedVector2Array, x0: float, x1: float, y: float, sh: float, bw: float, deep: float,
		open0: bool, open1: bool, last: bool, nb: int) -> void:
	var box: Kit.Bin = bins[Kit.BOX]
	var last_j := dirs.size() - 1
	for j in dirs.size():
		var a := x0 if j == 0 else maxf(x0, us[j])
		var e := x1 if j == last_j else minf(x1, us[j + 1])
		if e - a < 0.15:
			continue
		if j > 0 and a > x0:                         # a curved front: close the wedge between two pieces
			a -= deep * absf(tan(dirs[j - 1].angle_to(dirs[j]) * 0.5))
		if j < last_j and e < x1:
			e += deep * absf(tan(dirs[j].angle_to(dirs[j + 1]) * 0.5))
		var d := Vector3(dirs[j].x, 0, dirs[j].y)
		var no := _out(dirs[j])
		var p := Vector3(pts[j].x, y, pts[j].y) + d * (a - us[j])
		var l := e - a
		var first := a <= x0 + 0.01 and not open0
		var final := e >= x1 - 0.01 and not open1
		var belle: bool = int(_kd.balcony.consoles) > 0
		var slab := 0.16 if belle else 0.2
		var c := _trim if belle else _wall.lerp(Color(0.8, 0.78, 0.74), 0.5)
		box.put(p - UP * slab, d * (l - (deep if open1 and e >= x1 - 0.01 else 0.0)), UP * slab, no * deep, c, 0.0, 0.3)
		if belle:
			(bins[Kit.FINE] as Kit.Bin).put(p - UP * (slab + 0.07) + d * 0.05, d * (l - 0.1), UP * 0.07, no * (deep - 0.1), c, 0.0, 0.3)
			if _tier < 1:
				var m := maxi(2, roundi(l / bw) + 1)
				for k in m:
					(bins[Kit.FINE] as Kit.Bin).put(p + d * (0.12 + (l - 0.4) * k / (m - 1.0)) - UP * (slab + 0.42), d * 0.16, UP * 0.36, no * deep * 0.55, c, 0.0, 0.3)
		_railing(p, d, no, l, deep - 0.05, first, final)
		# plants, blinds, dividing walls
		if _tier < 1:
			var bays := maxi(1, roundi(l / bw))
			var cont := bays > 2 and not belle
			for k in bays:
				var u := (k + 0.5) * l / bays
				if not _tight and _rng.randf() < float(_kd.plants):
					for x in _rng.randi_range(1, 3):
						_plant(p + d * (u + _rng.randf_range(-0.42, 0.42) * bw) + no * (deep - 0.32), _rng.randf_range(0.6, 1.25), Color(1, 1, 1))
				if not belle and not last and not _tight and _rng.randf() < float(_kd.awnings) * 0.4:
					var w := AWNINGS[int(_wall.a * 977.0) % AWNINGS.size()]
					(bins[Kit.AWNING] as Kit.Bin).put(p + d * (k * l / bays + 0.12) + UP * (sh - 0.24), d * (l / bays - 0.24), UP * 0.62, no * _rng.randf_range(0.8, 1.45), w, l / bays, _rng.randf())
				if cont and k > 0 and k % 2 == 0:
					box.put(p + d * (k * l / bays - 0.05), d * 0.1, UP * (sh - 0.2), no * (deep - 0.12), c, 0.0, 0.3)


func _railing(p: Vector3, d: Vector3, no: Vector3, l: float, deep: float, left: bool, right: bool) -> void:
	var box: Kit.Bin = bins[Kit.BOX]
	var q := p + no * deep
	if _rail_kind == -2:                              # a parapet
		var c := _wall.lerp(Color(0.8, 0.78, 0.74), 0.35)
		box.put(q - no * 0.06, d * l, UP * 0.92, no * 0.11, c, 0.0, 0.6)
		box.put(q - no * 0.1 + UP * 0.92, d * l, UP * 0.07, no * 0.19, _trim, 0.0, 0.6)
		if left:
			box.put(p, d * 0.1, UP * 0.92, no * (deep - 0.05), c, 0.0, 0.6)
		if right:
			box.put(p + d * (l - 0.1), d * 0.1, UP * 0.92, no * (deep - 0.05), c, 0.0, 0.6)
		return
	var glass := _rail_kind == -1
	var bin: Kit.Bin = bins[Kit.GLASS if glass else Kit.RAIL]
	var h := 1.0
	var c := Color(0.3, 0.4, 0.42, 0.34) if glass else _rail
	var k := 1.45 if glass else float(_rail_kind)
	var s := _rng.randf()
	bin.put(q, d * l, UP * h, no * 0.001, c, l, h, k, s)
	if left:
		bin.put(p, no * deep, UP * h, d * -0.001, c, deep, h, k, s)
	if right:
		bin.put(p + d * l + no * deep, no * -deep, UP * h, d * 0.001, c, deep, h, k, s)
	if _tier < 1 or glass:
		box = bins[Kit.FINE]
		var m := Color(0.5, 0.5, 0.5) if glass else _rail
		box.put(q + UP * (h - 0.02) - no * 0.025, d * l, UP * 0.045, no * 0.05, m, 0.0, 0.5, Kit.B_METAL)
		if left:
			box.put(p + UP * (h - 0.02), d * 0.045, UP * 0.045, no * deep, m, 0.0, 0.5, Kit.B_METAL)
		if right:
			box.put(p + d * (l - 0.045) + UP * (h - 0.02), d * 0.045, UP * 0.045, no * deep, m, 0.0, 0.5, Kit.B_METAL)


func _shop_awnings(pts: PackedVector2Array, us: PackedFloat32Array, dirs: PackedVector2Array, ua: float, ub: float, line0: float, nb: int, bw: float, kind: int, road: float) -> void:
	var c := AWNINGS[_rng.randi() % AWNINGS.size()]
	var share := float(_kd.awnings) * (1.7 if kind == GF_CAFE else 1.0)
	for b in nb:
		if (b + 0.2) * bw < ua or (b + 0.8) * bw > ub or _rng.randf() > share:
			continue
		var u := (b + 0.5) * bw
		for j in dirs.size():
			if u >= us[j] and u <= us[j + 1]:
				var d := Vector3(dirs[j].x, 0, dirs[j].y)
				var no := _out(dirs[j])
				var w := bw * 0.92
				var p := Vector3(pts[j].x, line0 - 0.82, pts[j].y) + d * (u - w * 0.5 - us[j]) + no * 0.02
				(bins[Kit.AWNING] as Kit.Bin).put(p, d * w, UP * 0.7, no * minf(road - 3.2, 1.5), c, w, _rng.randf())


func _dormers(pts: PackedVector2Array, us: PackedFloat32Array, dirs: PackedVector2Array, nb: int, bw: float, top: float) -> void:
	var box: Kit.Bin = bins[Kit.BOX]
	for b in nb:
		if nb > 4 and b % 2 == 1 and bw < 3.4:
			continue
		var u := (b + 0.5) * bw
		for j in dirs.size():
			if u >= us[j] and u <= us[j + 1] and us[j + 1] - us[j] > 2.4:
				var d := Vector3(dirs[j].x, 0, dirs[j].y)
				var no := _out(dirs[j])
				var p := Vector3(pts[j].x, top + 0.35, pts[j].y) + d * (u - 0.75 - us[j]) - no * 1.45
				box.put(p, d * 1.5, UP * 1.95, no * 1.25, _trim, 0.0, 0.4, Kit.B_WINDOW)
				box.put(p + UP * 1.95 - d * 0.12, d * 1.74, UP * 0.13, no * 1.4, Color(0.27, 0.3, 0.32), 0.0, 0.4, Kit.B_METAL)


func _plant(p: Vector3, s: float, c: Color) -> void:
	var a := _rng.randf() * TAU
	var x := Vector3(cos(a), 0, sin(a)) * s
	(bins[Kit.LEAF] as Kit.Bin).put(p + UP * 0.02, x, UP * s * _rng.randf_range(0.85, 1.3), x.cross(UP), c * _rng.randf_range(0.8, 1.15), [0, 0, 0, 2, 3][_rng.randi() % 5])


# ------------------------------------------------------------ roofs

func _rquad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, no: Vector3, tint: Color, layer: float, u0 := 0.0, u1 := 1.0, w0 := 0.0, w1 := 1.0) -> void:
	var at := rv.size()
	rv.append_array(PackedVector3Array([a, b, c, d]))
	rn.append_array(PackedVector3Array([no, no, no, no]))
	ruv.append_array(PackedVector2Array([Vector2(u0, w0), Vector2(u0, w1), Vector2(u1, w1), Vector2(u1, w0)]))
	for k in 4:
		rc.append(tint)
		rl.append(layer)
		rl.append(tint.a)
	ridx.append_array(PackedInt32Array([at, at + 1, at + 2, at, at + 2, at + 3]))


func _roof(o: int, w: int, top: float) -> void:
	var t0 := int(plan.v[w + 6])
	var nt := int(plan.v[w + 7])
	var layer := plan.v[w + 8]
	var c := Color(plan.b[o + 20], plan.b[o + 21], plan.b[o + 22], plan.b[o + 11])
	if int(plan.v[w + 9]) == 4 and plan.v[w + 3] < 0.5:
		c = Color(0.3, 0.32, 0.34, c.a)          # the flat top of a mansard
		layer = 9.0
	var pt := plan.t
	for k in range(t0, t0 + nt, 3):
		var at := rv.size()
		for j in 3:
			var q := (k + j) * Plan.WT
			rv.append(Vector3(pt[q], top + pt[q + 2], pt[q + 1]))
			ruv.append(Vector2(pt[q + 3], pt[q + 4]))
			rc.append(c)
			rl.append(layer)
			rl.append(c.a)
			ridx.append(at + j)
		var no := (rv[at + 2] - rv[at]).cross(rv[at + 1] - rv[at]).normalized()
		rn.append_array(PackedVector3Array([no, no, no]))


## The ring's corners moved by one metre outwards, mitred (Vector2 a corner).
static func _mitres(ring: PackedVector2Array) -> PackedVector2Array:
	var m := PackedVector2Array()
	var np := ring.size()
	for i in np:
		var a := (ring[i] - ring[posmod(i - 1, np)]).normalized()
		var b := (ring[(i + 1) % np] - ring[i]).normalized()
		var na := Vector2(-a.y, a.x)
		var s := na + Vector2(-b.y, b.x)
		var k := s.dot(na)
		m.append(s / k if k > 0.3 else s.normalized() * 1.4 if s.length_squared() > 1e-4 else na)
	return m


func _parapet(ring: PackedVector2Array, top: float, h: float) -> void:
	var np := ring.size()
	var m := _mitres(ring)
	var y := top + h
	for i in np:
		var j := (i + 1) % np
		var a := ring[i]
		var b := ring[j]
		var ai := a - m[i] * 0.24
		var bi := b - m[j] * 0.24
		var d := (b - a).normalized()
		if (bi - ai).dot(d) < 0.05:
			continue
		var l := a.distance_to(b)
		_rquad(Vector3(a.x, y, a.y), Vector3(ai.x, y, ai.y), Vector3(bi.x, y, bi.y), Vector3(b.x, y, b.y), UP, _trim, 4.0, 0.0, l, 0.0, 0.24)
		_rquad(Vector3(bi.x, top, bi.y), Vector3(bi.x, y, bi.y), Vector3(ai.x, y, ai.y), Vector3(ai.x, top, ai.y), -_out(d), _wall, 0.0, 0.0, l, 0.0, h)


## A moulding along the ring: profile = (out, up) from below to above.
func _sweep(ring: PackedVector2Array, party: PackedByteArray, y: float, profile: PackedVector2Array, tint: Color) -> void:
	var np := ring.size()
	var m := _mitres(ring)
	for i in np:
		if party[i]:
			continue
		var j := (i + 1) % np
		var a := ring[i]
		var b := ring[j]
		var no := _out((b - a).normalized())
		var l := a.distance_to(b)
		if l < 0.1:
			continue
		var w := 0.0
		for k in profile.size() - 1:
			var p := profile[k]
			var q := profile[k + 1]
			var s := p.distance_to(q)
			var fn := (no * (q.y - p.y) - UP * (q.x - p.x)).normalized()
			var a0 := a + m[i] * p.x
			var a1 := a + m[i] * q.x
			var b0 := b + m[j] * p.x
			var b1 := b + m[j] * q.x
			_rquad(Vector3(a0.x, y + p.y, a0.y), Vector3(a1.x, y + q.y, a1.y), Vector3(b1.x, y + q.y, b1.y), Vector3(b0.x, y + p.y, b0.y), fn, tint, 0.0, 0.0, l, w, w + s)
			w += s


## Under a tiled roof that reaches over the wall: its edge and its underside.
func _eaves(ring: PackedVector2Array, top: float, over: float) -> void:
	var np := ring.size()
	var m := _mitres(ring)
	var c := _trim * 0.75
	for i in np:
		var j := (i + 1) % np
		var a := ring[i]
		var b := ring[j]
		var ao := a + m[i] * over
		var bo := b + m[j] * over
		var no := _out((b - a).normalized())
		var l := a.distance_to(b)
		_rquad(Vector3(ao.x, top - 0.16, ao.y), Vector3(ao.x, top + 0.01, ao.y), Vector3(bo.x, top + 0.01, bo.y), Vector3(bo.x, top - 0.16, bo.y), no, c, 0.0, 0.0, l, 0.0, 0.17)
		_rquad(Vector3(a.x, top - 0.16, a.y), Vector3(ao.x, top - 0.16, ao.y), Vector3(bo.x, top - 0.16, bo.y), Vector3(b.x, top - 0.16, b.y), -UP, c, 0.0, 0.0, l, 0.0, over)


## A thing on the roof (types: tools/real/city/plan.py roof_items).
func _item(k: int, top: float, _o: int) -> void:
	var pi := plan.i
	var yaw := pi[k + 5]
	var x := Vector3(cos(yaw), 0, -sin(yaw))
	var z := Vector3(sin(yaw), 0, cos(yaw))
	var sx := pi[k + 6]
	var sz := pi[k + 7]
	var c := Vector3(pi[k + 2], top + pi[k + 4], pi[k + 3])
	var p := c - x * sx * 0.5 - z * sz * 0.5
	var box: Kit.Bin = bins[Kit.BOX]
	var s := _rng.randf()
	match int(pi[k]):
		0:                                             # outdoor unit
			box.put(p + UP * 0.12, x * sx, UP * _rng.randf_range(0.6, 1.1), z * sz, Color(0.72, 0.72, 0.7), 0.0, s, Kit.B_MACHINE)
		1:                                             # lift and stair house
			var h := _rng.randf_range(2.5, 3.1)
			box.put(p, x * sx, UP * h, z * sz, _wall.lerp(Color(0.72, 0.7, 0.66), 0.55), 0.0, s)
			box.put(p - x * 0.12 - z * 0.12 + UP * h, x * (sx + 0.24), UP * 0.16, z * (sz + 0.24), _trim * 0.8, 4.0, s)
			if _tier < 2:
				box.put(p + x * sx * 0.3 + z * (sz - 0.01), x * 0.9, UP * 2.05, z * 0.05, Color(0.2, 0.23, 0.25), 0.0, s, Kit.B_METAL)
		2:                                             # antenna
			var h := _rng.randf_range(2.5, 5.0)
			var m := Color(0.3, 0.3, 0.3)
			(bins[Kit.FINE] as Kit.Bin).put(c, x * 0.05, UP * h, z * 0.05, m, 0.0, s, Kit.B_METAL)
			for i in 4:
				var l := 0.9 - i * 0.16
				(bins[Kit.FINE] as Kit.Bin).put(c + UP * (h - 0.2 - i * 0.24) - z * l * 0.5, x * 0.025, UP * 0.025, z * l, m, 0.0, s, Kit.B_METAL)
		3:                                             # dish, looking south
			var a := Vector3(0.1, 0.62, 0.78).normalized()
			var u := a.cross(Vector3.RIGHT).normalized()
			(bins[Kit.FINE] as Kit.Bin).put(c, x * 0.06, UP * 0.95, z * 0.06, Color(0.4, 0.4, 0.4), 0.0, s, Kit.B_METAL)
			(bins[Kit.PARASOL] as Kit.Bin).put(c + UP * 1.0 + a * 0.75, u.cross(a) * 0.85, -a * 0.9, u * 0.85, Color(0.72, 0.72, 0.7, 0), 1.0, s, 0.0, 1.0)
		4:                                             # solar panels, tilted south
			var q := Vector3(pi[k + 2], c.y + 0.25, pi[k + 3])
			box.put(q - x * sx * 0.5, x * sx, (UP * 0.9 + z * 0.35).normalized() * 0.04, (z * 0.94 - UP * 0.34) * sz * 0.98 + UP * 0.001, Color(0.1, 0.1, 0.12), 0.0, s, Kit.B_SOLAR)
		5:                                             # parasol
			var w := PARASOLS[int(_wall.a * 733.0) % PARASOLS.size()]
			(bins[Kit.PARASOL] as Kit.Bin).put(c, x * sx, UP * 2.5, z * sx, w, sx, s, 0.0, 1.0)
		6:                                             # a planter with a hedge
			box.put(p, x * sx, UP * 0.5, z * sz, Color(0.45, 0.4, 0.34) if s < 0.5 else Color(0.7, 0.68, 0.62), 4.0, s)
			for i in maxi(1, int(sx / 0.75)):
				_plant(p + x * (0.4 + i * 0.75) + z * sz * 0.5 + UP * 0.4, _rng.randf_range(0.9, 1.5), Color(1, 1, 1))
		7:                                             # pool
			box.put(p - x * 0.5 - z * 0.5, x * (sx + 1.0), UP * 0.55, z * (sz + 1.0), Color(0.75, 0.7, 0.62), 0.0, s, Kit.B_POOL)
		8:                                             # pergola
			var m := Color(0.4, 0.25, 0.14) if s < 0.6 else Color(0.75, 0.74, 0.7)
			for i in 4:
				box.put(p + x * (sx - 0.12) * (i & 1) + z * (sz - 0.12) * (i >> 1), x * 0.12, UP * 2.4, z * 0.12, m, 0.0, s, Kit.B_CLOTH)
			for i in 7:
				box.put(p + z * (sz - 0.08) * i / 6.0 + UP * 2.4 - x * 0.2, x * (sx + 0.4), UP * 0.14, z * 0.07, m, 0.0, s, Kit.B_CLOTH)
		9:                                             # chimney
			var h := _rng.randf_range(0.9, 1.6)
			box.put(p - UP * 0.6, x * sx, UP * (h + 0.6), z * sz, _wall * 0.9, 1.0, s)
			box.put(p - x * 0.06 - z * 0.06 + UP * h, x * (sx + 0.12), UP * 0.08, z * (sz + 0.12), Color(0.5, 0.47, 0.42), 4.0, s)
			for i in maxi(1, int(sx / 0.35)):
				box.put(p + x * (0.1 + i * 0.33) + z * (sz * 0.5 - 0.09) + UP * (h + 0.08), x * 0.18, UP * 0.32, z * 0.18, Color(0.5, 0.22, 0.12), 0.0, s, Kit.B_CLOTH)
		11:                                            # air plant
			box.put(p + UP * 0.2, x * sx, UP * 1.5, z * sz, Color(0.62, 0.63, 0.62), 0.0, s, Kit.B_MACHINE)
			box.put(p + UP * 0.9 + x * sx, x * _rng.randf_range(1.0, 3.0), UP * 0.45, z * 0.45, Color(0.6, 0.61, 0.62), 0.0, s, Kit.B_METAL)
		12:                                            # sunbed
			(bins[Kit.FINE] as Kit.Bin).put(p + UP * 0.22, x * sx * 0.65, UP * 0.08, z * sz, Color(0.75, 0.73, 0.68), 0.0, s, Kit.B_CLOTH)
			(bins[Kit.FINE] as Kit.Bin).put(p + UP * 0.22 + x * sx * 0.65, x * sx * 0.3 + UP * 0.35, UP * 0.08, z * sz, Color(0.75, 0.73, 0.68), 0.0, s, Kit.B_CLOTH)
		13:                                            # another floor on part of the roof
			if s < 0.3:                                # a wooden deck
				box.put(p, x * sx, UP * 0.09, z * sz, Color(0.33, 0.2, 0.11).lerp(Color(0.4, 0.36, 0.31), _rng.randf()), 0.0, s, Kit.B_DECK)
			elif s < 0.6:                              # planting: sedum and grass in a kerb
				box.put(p, x * sx, UP * 0.16, z * sz, Color(0.5, 0.48, 0.44), 4.0, s)
				box.put(p + x * 0.15 + z * 0.15, x * (sx - 0.3), UP * 0.2, z * (sz - 0.3), Color(0.1, 0.16, 0.045).lerp(Color(0.2, 0.2, 0.07), _rng.randf()), 6.0, s)
				if _tier < 2:
					for i in int(sx * sz / 7.0):
						_plant(p + x * _rng.randf_range(0.6, sx - 0.6) + z * _rng.randf_range(0.6, sz - 0.6) + UP * 0.15, _rng.randf_range(0.7, 1.7), Color(1, 1, 1))
			else:                                      # tiles or fresh felt
				box.put(p, x * sx, UP * 0.06, z * sz, [Color(0.5, 0.3, 0.19), Color(0.55, 0.52, 0.46), Color(0.2, 0.2, 0.21), Color(0.62, 0.6, 0.56)][_rng.randi() % 4], [7.0, 7.0, 4.0, 7.0][_rng.randi() % 4], s)
