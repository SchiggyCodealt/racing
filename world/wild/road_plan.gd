## road_plan.gd (v8.3): what lies where along a walled track (docs/3d-walled.md): worked out once from the road, its land and the place.
## ------------------------------------------------------------------
## All by rules, so it fits any road. Ranges are [from, to] in metres along the road; on a circuit `to` may run past the lap's length.
##   var p := RoadLook.of(site, ctx).plan            (null on the off-road tracks)
##   p.bridges, p.tunnel, p.gallery, p.towns         ranges, from site.json's bridges, tunnels, villages (samples; tools/land/walled.py)
##   p.on_bridge[i], p.in_tunnel[i], p.town[i]       the same per sample; p.water_l[i], p.water_r[i]: water is seen on that side
##   p.corners                                       [{from, to, apex (samples), radius, turn (+ = left)}], radius under 150 m
##   p.kerbs                                         [[side, from, to (m), width], ...]
##   p.walls(side) -> PackedStringArray              the barrier's kind at every sample; p.fenced(side): a catch fence on it
##   p.lamps                                         [{at: Vector3 (the lamp), foot: Transform3D, side, i}], in even steps along the road
##   p.flyovers, p.footbridges                       [{s, turn}]: what crosses above the road
extends RefCounted

const TrackCtx = preload("res://world/track_ctx.gd")

var k: RefCounted  # RoadLook, while this is made
var site: Site
var kick: PackedFloat32Array
var t: BuiltTrack
var c: TrackCtx
var n := 0
var sl := 2.0
var lap := 0.0
var place: Dictionary
var bridges: Array = []
var tunnel: Array = []
var gallery: Array = []
var gallery_side := 1.0
var towns: Array = []
var on_bridge := PackedByteArray()
var in_tunnel := PackedByteArray()
var town := PackedByteArray()
var water_l := PackedByteArray()
var water_r := PackedByteArray()
var corners: Array[Dictionary] = []
var kerbs: Array = []
var lamps: Array[Dictionary] = []
var lamp_every := 0.0
var flyovers: Array[Dictionary] = []
var footbridges: Array[Dictionary] = []
var _walls := {}
var _fences := {}


func _init(p_k: RefCounted) -> void:
	k = p_k
	t = k.t
	c = k.c
	site = k.site
	kick = k.kick
	n = t.count
	sl = t.seg_len
	lap = (n if t.closed else n - 1) * sl
	place = k.place
	corners = _corners()
	_water()
	_bridges()
	_towns()
	_tunnel()
	_over()
	_kerbs()
	for side: float in [1.0, -1.0]:
		if k.circuit:
			_set_back(side)
		else:
			_wall(side)
	_lamps()
	k = null


## Metres from s to the start line or the finish, whichever is nearer.
func to_line(s: float) -> float:
	var d := INF
	for i: int in ([0] if t.closed else [t.start_line, t.finish_idx]):
		var e := absf(s - i * sl)
		d = minf(d, minf(e, lap - e) if t.closed else e)
	return d


## No earth beside the road at sample i.
func bare(i: int) -> bool:
	return on_bridge[i] != 0 or in_tunnel[i] != 0 or (kick[i] > 0.05 and place.get("show", false))


func at(s: float) -> int:
	return c.wrap(roundi(s / sl))


static func _hit(list: Array, a: float, b: float, clear: float) -> bool:
	for r: Array in list:
		if a < float(r[1]) + clear and b > float(r[0]) - clear:
			return true
	return false


func _mark(list: Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(n)
	for r: Array in list:
		for i in range(ceili(float(r[0]) / sl), floori(float(r[1]) / sl) + 1):
			if t.closed or (i >= 0 and i < n):
				out[c.wrap(i)] = 1
	return out


## Runs of samples where `f` holds, at least `least` m long, holes of up to `hole` m closed: ranges in metres.
func _runs(f: PackedByteArray, least: float, hole: float) -> Array:
	var out: Array = []
	var i := 0
	while i < n:
		if f[i] == 0:
			i += 1
			continue
		var a := i
		var e := i
		while i < n and (i - e) * sl <= hole:
			if f[i] != 0:
				e = i
			i += 1
		if (e - a) * sl >= least:
			out.append([a * sl, e * sl])
	return out


func _corners() -> Array[Dictionary]:
	var slow := 1.0 / 150.0
	var kap: PackedFloat32Array = k.smooth(c.kappa, 3)
	var out: Array[Dictionary] = []
	var i := 0
	while t.closed and i < n and absf(kap[i]) > slow:
		i += 1
	var last := n + i if t.closed else n
	while i < last:
		var v := kap[c.wrap(i)]
		if absf(v) < slow:
			i += 1
			continue
		var s := signf(v)
		var a := i
		var turn := 0.0
		var best := 0.0
		var apex := i
		while i < last and kap[c.wrap(i)] * s > slow:
			turn += c.kappa[c.wrap(i)] * sl
			if kap[c.wrap(i)] * s > best:
				best = kap[c.wrap(i)] * s
				apex = i
			i += 1
		if absf(turn) > 0.30:
			out.append({"from": a, "to": i, "apex": apex, "radius": 1.0 / best, "turn": turn})
	return out


## Where water lies 15 to 110 m off to a side, below the road.
func _water() -> void:
	water_l.resize(n)
	water_r.resize(n)
	var levels: Array = []
	for w: Dictionary in site.info.get("water", []):
		if w.kind == "sea" or w.kind == "lake":
			levels.append(float(w.level))
	if levels.is_empty():
		return
	var level: float = levels.max()
	for o in 2:
		var side := 1.0 if o == 0 else -1.0
		var f := PackedByteArray()
		f.resize(n)
		for i in n:
			for e: float in [18.0, 40.0, 70.0, 110.0]:
				var d := side * (t.hw[i] + e)
				if site.height(t.px[i] + t.nx[i] * d, t.pz[i] + t.nz[i] * d) < level - 0.15:
					f[i] = 1
					break
		var out := _mark(_runs(f, 40.0, 60.0))
		if o == 0:
			water_l = out
		else:
			water_r = out


func _bridges() -> void:
	for r: Array in site.info.get("bridges", []):
		bridges.append([float(r[0]) * sl, float(r[1]) * sl])
	if not site.info.has("bridges"):
		var f := PackedByteArray()
		f.resize(n)
		for i in n:
			var low := -INF
			for q: float in [-0.7, 0.0, 0.7]:
				low = maxf(low, site.height(t.px[i] + t.nx[i] * t.hw[i] * q, t.pz[i] + t.nz[i] * t.hw[i] * q))
			f[i] = 1 if t.py[i] - low > 3.2 and kick[i] < 0.05 else 0
		bridges = _runs(f, 14.0, 8.0)
	on_bridge = _mark(bridges)


## Where the road runs through houses: villages and harbours of the land's spots that lie at the road, the whole of a town's.
func _towns() -> void:
	var f := PackedByteArray()
	f.resize(n)
	if place.get("street") is String:
		f.fill(1)
	elif site.info.has("villages"):
		for r: Array in site.info.villages:
			for i in range(int(r[0]), int(r[1]) + 1):
				f[c.wrap(i)] = 1
	elif place.has("street"):
		for s: Dictionary in site.json("spots"):
			if not (s.kind == "village" or (place.street as Array).has(s.kind)):
				continue
			for i in n:
				var d := Vector2(t.px[i] - float(s.x), t.pz[i] - float(s.z)).length()
				if d < float(s.r) + 26.0:
					f[i] = 1
	towns = _runs(f, 40.0, 40.0)
	town = _mark(towns)


func _tunnel() -> void:
	in_tunnel.resize(n)
	var there: Array = site.info.get("tunnels", [])
	for r: Array in there:
		var o := [float(r[0]) * sl, float(r[1]) * sl]
		if String(r[2]) == "tunnel":
			tunnel = o
		else:
			gallery = o
			gallery_side = 1.0 if String(r[2]).ends_with("left") else -1.0
	if site.info.has("tunnels"):
		pass
	elif float(place.get("tunnel", 0.0)) > 0.0:
		tunnel = _best_run(float(place.tunnel), func(i: int) -> float:
			var g := 0.0
			for e: float in [-22.0, -12.0, 12.0, 22.0]:
				var d := e + signf(e) * t.hw[i]
				g += site.height(t.px[i] + t.nx[i] * d, t.pz[i] + t.nz[i] * d) - t.py[i]
			return -absf(g) * 0.05 - absf(c.kappa[i]) * 60.0)
	if not tunnel.is_empty():
		in_tunnel = _mark([tunnel])
	if site.info.has("tunnels"):
		return
	if float(place.get("gallery", 0.0)) > 0.0 and (water_l.has(1) or water_r.has(1)):
		gallery = _best_run(float(place.gallery), func(i: int) -> float:
			var one := water_l[i] != water_r[i]
			return (1.0 if one else -3.0) - absf(c.kappa[i]) * 25.0 - town[i] * 0.2)
	if not gallery.is_empty():
		var l := 0
		for i in range(roundi(float(gallery[0]) / sl), roundi(float(gallery[1]) / sl)):
			l += water_l[c.wrap(i)] - water_r[c.wrap(i)]
		gallery_side = 1.0 if l > 0 else -1.0
		if l == 0:
			gallery = []


## The best place for something `length` m long, well away from the lines, the bridges and any other stretch of road: [from, to] or [].
func _best_run(length: float, score: Callable) -> Array:
	var m := roundi(length / sl)
	var v := PackedFloat32Array()
	v.resize(n)
	for i in n:
		var x: float = score.call(i)
		if on_bridge[i] != 0 or kick[i] > 0.05 or to_line(i * sl) < 130.0:
			x -= 50.0
		# (nothing else of the track within 34 m of its walls)
		for e: float in [-30.0, 30.0]:
			var d := e + signf(e) * t.hw[i]
			var o := site.near(t.px[i] + t.nx[i] * d, t.pz[i] + t.nz[i] * d, 25.0)
			if float(o.d) < 22.0:
				x -= 50.0
		v[i] = x
	var best := -INF
	var at0 := -1
	for i in range(0, n - m - 1, 3):
		var sum := 0.0
		for q in range(0, m, 3):
			sum += v[i + q]
		if sum > best:
			best = sum
			at0 = i
	if at0 < 0 or best < -50.0:
		return []
	return [at0 * sl, (at0 + m) * sl]


func _over() -> void:
	var fly := int(place.get("flyovers", 0))
	var foot := int(place.get("footbridges", 0))
	var taken: Array = bridges.duplicate()
	if not tunnel.is_empty():
		taken.append([float(tunnel[0]) - 70.0, float(tunnel[1]) + 70.0])
	if not gallery.is_empty():
		taken.append(gallery)
	for q in fly + foot:
		var want := lap * (q + 0.62) / (fly + foot)
		for o in 60:
			var s := want + (o + 1) / 2 * 12.0 * (1.0 if o % 2 == 0 else -1.0)
			if s < 60.0 or s > lap - 60.0 or to_line(s) < 90.0 or _hit(taken, s - 6.0, s + 6.0, 45.0):
				continue
			var i := at(s)
			var ok := absf(c.kappa[i]) < 0.006 and _jump_free(i)
			for e: float in [14.0, 30.0, 45.0] if q < fly else [8.0]:
				for side: float in [1.0, -1.0]:
					var d := side * (t.hw[i] + e)
					ok = ok and float(site.near(t.px[i] + t.nx[i] * d, t.pz[i] + t.nz[i] * d, 50.0).d) > e * 0.55
			if not ok:
				continue
			taken.append([s - 60.0, s + 60.0])
			if q < fly:
				flyovers.append({"s": s, "turn": 0.32 if q % 2 == 0 else -0.24})
			else:
				footbridges.append({"s": s, "turn": 0.0})
			break


func _jump_free(i: int) -> bool:
	for q in range(-12, 13):
		if kick[c.wrap(i + q)] > 0.02:
			return false
	return true


func _kerbs() -> void:
	if k.circuit or not place.has("kerbs"):  # (a real circuit's are in its edges: road_circuit.gd)
		return
	for q: Dictionary in corners:
		if absf(q.turn) < 0.42 or q.radius > float(place.get("kerb_radius", 125.0)):
			continue
		var side := signf(q.turn)  # its inside
		var w := 1.35 if t.hw[c.wrap(q.apex)] > 7.0 else 1.0
		var half := clampf(absf(q.turn) * q.radius * 0.30, 7.0, 26.0)
		_kerb(side, q.apex * sl - half * 1.05, q.apex * sl + half, w)
		if absf(q.turn) > 0.6:
			_kerb(-side, q.to * sl - 6.0, q.to * sl + clampf(q.radius * 0.6, 16.0, 40.0), w * 0.9)
		if absf(q.turn) > 0.8 and q.radius < 70.0:
			_kerb(-side, q.from * sl - 24.0, q.from * sl + 2.0, w * 0.8)


func _kerb(side: float, a: float, b: float, w: float) -> void:
	if not t.closed:
		a = maxf(a, 2.0)
		b = minf(b, lap - 2.0)
	var mid := at((a + b) * 0.5)
	if on_bridge[mid] != 0 or kick[mid] > 0.02 or b - a < 8.0:
		return
	for q: Array in kerbs:
		if float(q[0]) == side and a < float(q[2]) + 6.0 and b > float(q[1]) - 6.0:
			return
	kerbs.append([side, a, b, w])


# ---- barriers ---------------------------------------------------------------------------------

func walls(side: float) -> PackedStringArray:
	return _walls[side]


func fenced(side: float) -> PackedByteArray:
	return _fences[side]


## place.walls: {base: kinds that take turns, outside: of the slower corners, town, water, start, bridge: a kind each; fence: "kinds with a fence"}
func _wall(side: float) -> void:
	var w: Dictionary = place.walls
	var kind := PackedStringArray()
	var fence := PackedByteArray()
	kind.resize(n)
	fence.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = c.seed + (11 if side > 0.0 else 12)
	# the plain ones in runs of 120 to 320 m
	var base: Array = w.base
	var i := 0
	var q := rng.randi_range(0, 7)
	while i < n:
		var j := mini(n, i + roundi(rng.randf_range(120.0, 320.0) / sl))
		for e in range(i, j):
			kind[e] = base[q % base.size()]
		i = j
		q += 1
	var water := water_l if side > 0.0 else water_r
	for e in n:
		if town[e] != 0 and w.has("town"):
			kind[e] = w.town
		if water[e] != 0 and w.has("water"):
			kind[e] = w.water
	# round the outside of the slower corners, from before their middle to a way past them
	if w.has("outside"):
		for o: Dictionary in corners:
			if signf(o.turn) == side or absf(o.turn) < 0.6 or o.radius > float(w.get("sharp", 75.0)):
				continue
			var a := int(o.from) + roundi((int(o.apex) - int(o.from)) * 0.35)
			var b := mini(int(o.to) + roundi(14.0 / sl), a + roundi(130.0 / sl))
			for e in range(a, b):
				if t.closed or (e >= 0 and e < n):
					kind[c.wrap(e)] = w.outside
	for e in n:
		var s := e * sl
		if to_line(s) < 85.0 and w.has("start"):
			kind[e] = w.start
		if on_bridge[e] != 0 and w.has("bridge"):
			kind[e] = w.bridge
		if kick[e] > 0.02 and w.has("ramp"):
			kind[e] = w.ramp
		if in_tunnel[e] != 0:
			kind[e] = "step"
	# no run shorter than 10 m
	i = 0
	while i < n:
		var j := i
		while j < n and kind[j] == kind[i]:
			j += 1
		if (j - i) * sl < 10.0 and i > 0:
			for e in range(i, j):
				kind[e] = kind[i - 1]
		i = j
	# openings, closed for the race with blocks
	var gate := rng.randf_range(150.0, 300.0)
	while gate < lap - 60.0:
		var e := at(gate)
		if ["club", "armco", "wood", "stone", "rail", "lego", "rail_posts", "concrete"].has(kind[e]) and kind[e] == kind[c.wrap(e + 3)] and on_bridge[e] == 0 and absf(c.kappa[e]) < 0.01 and to_line(gate) > 90.0 and water[e] == 0:
			for o in 3:
				kind[c.wrap(e + o)] = "gate"
		gate += rng.randf_range(330.0, 620.0)
	var with: Array = w.get("fence", [])
	var outer := side == outside()
	for e in n:
		fence[e] = 1 if with.has(kind[e]) or (with.has("outer") and outer) or (with.has("start") and to_line(e * sl) < 110.0) else 0
		if in_tunnel[e] != 0:
			fence[e] = 0
	_walls[side] = kind
	_fences[side] = fence


## (v8.4) A real circuit's barriers, set back from the road (BuiltTrack.edges): "" where none stands. place.walls: {base, near: kinds that
## take turns, near those within 4 m of the road; ranges: [[from, to (shares of the lap), kind]]; outside: where cars run off into them;
## start; fence: as above, and "folk": where people stand close behind}
func _set_back(side: float) -> void:
	var w: Dictionary = place.walls
	var far: PackedFloat32Array = k.edges.wall
	var o := 0 if side > 0.0 else 1
	var kind := PackedStringArray()
	var fence := PackedByteArray()
	kind.resize(n)
	fence.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = c.seed + (11 if side > 0.0 else 12)
	var base: Array = w.base
	var near: Array = w.get("near", w.base)
	var i := 0
	var q := rng.randi_range(0, 7)
	while i < n:
		var j := mini(n, i + roundi(rng.randf_range(180.0, 420.0) / sl))
		for m in range(i, j):
			kind[m] = near[q % near.size()] if far[m * 2 + o] < 4.0 else base[q % base.size()]
		i = j
		q += 1
	for r: Array in w.get("ranges", []):
		for m in range(roundi(float(r[0]) * n), roundi(float(r[1]) * n)):
			kind[c.wrap(m)] = r[2]
	# where cars run into them: outside the corners, from before the apex to well past the end
	for a: Dictionary in corners:
		if signf(a.turn) == side or absf(a.turn) < 0.45:
			continue
		var i0 := int(a.from) + roundi((int(a.apex) - int(a.from)) * 0.3)
		var i1 := int(a.to) + roundi(clampf(float(a.radius) * 0.7, 20.0, 90.0) / sl)
		for m in range(i0, i1):
			if far[c.wrap(m) * 2 + o] > (4.0 if a.radius < 60.0 else 7.0):
				kind[c.wrap(m)] = w.outside
	var with: Array = w.get("fence", [])
	var folk: Array = []
	for s: Dictionary in site.json("spots"):
		if String(s.kind).contains("stand") or s.kind == "lookout" or String(s.kind).contains("pits") or s.kind == "start":
			folk.append(Vector3(float(s.x), float(s.r) + 14.0, float(s.z)))
	for m in n:
		var s := m * sl
		if to_line(s) < 260.0 and w.has("start"):
			kind[m] = w.start
		if on_bridge[m] != 0 and w.has("bridge"):
			kind[m] = w.bridge
		if far[m * 2 + o] < 0.0:
			kind[m] = ""
			continue
		var f := with.has(kind[m]) or (with.has("start") and to_line(s) < 330.0)
		if not f and with.has("folk"):
			var d := side * (t.hw[m] + far[m * 2 + o])
			var x := t.px[m] + t.nx[m] * d
			var z := t.pz[m] + t.nz[m] * d
			for v: Vector3 in folk:
				if Vector2(v.x - x, v.z - z).length_squared() < v.y * v.y:
					f = true
					break
		fence[m] = 1 if f else 0
	# holes of the fence under 30 m are closed
	for r: Array in _runs(fence, 2.0, 30.0):
		for m in range(roundi(float(r[0]) / sl), roundi(float(r[1]) / sl)):
			fence[c.wrap(m)] = 1 if kind[c.wrap(m)] != "" else 0
	# no run of a kind shorter than 12 m
	i = 0
	while i < n:
		var j := i
		while j < n and kind[j] == kind[i]:
			j += 1
		if (j - i) * sl < 12.0 and i > 0 and kind[i] != "" and kind[i - 1] != "":
			for m in range(i, j):
				kind[m] = kind[i - 1]
		i = j
	_walls[side] = kind
	_fences[side] = fence


## The side that lies outside on a circuit: +1 left, -1 right.
func outside() -> float:
	var sum := 0.0
	for v in c.kappa:
		sum += v
	return -1.0 if sum > 0.0 else 1.0


# ---- lamps -------------------------------------------------------------------------------------

func _lamps() -> void:
	if not place.has("lamps"):
		return
	var l: Dictionary = place.lamps
	var m := maxi(4, roundi(lap / float(l.every)))
	lamp_every = lap / m
	for q in m:
		var s := (q + 0.5) * lamp_every
		var i := at(s)
		var side := 1.0
		match String(l.get("side", "left")):
			"turns":
				side = 1.0 if q % 2 == 0 else -1.0
			"right":
				side = -1.0
			"outside":
				side = outside()
			"inland":
				side = -1.0 if water_l[i] != 0 and water_r[i] == 0 else 1.0
		var out := float(l.get("out", 1.15))
		var no := in_tunnel[i] != 0 or kick[i] > 0.02 or (not gallery.is_empty() and s > float(gallery[0]) - 6.0 and s < float(gallery[1]) + 6.0)
		for r: Array in l.get("only", []):
			no = no or not (s > float(r[0]) and s < float(r[1]))
		for f in flyovers:
			no = no or absf(float(f.s) - s) < 13.0
		var z := Vector3(t.nx[i], 0.0, t.nz[i]).normalized() * side
		var foot := Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), k.edge(i, side, out))
		if out < 2.6:
			foot.origin.y = c.edge_y(i, side) - 0.02
		else:
			foot.origin.y = site.height(foot.origin.x, foot.origin.z)
			# (no other stretch of the road where it stands)
			no = no or float(site.near(foot.origin.x, foot.origin.z, 25.0).d) < 2.2
		lamps.append({"at": foot * Vector3(0.0, float(l.high), -float(l.get("reach", 0.0))), "foot": foot, "side": side, "i": i, "off": no})
