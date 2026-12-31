extends RefCounted
## test_circuits.gd (v8.4): the run-off beside a real circuit's road (data/sites/<id>/edges.json, sim/track_edges.gd,
## BuiltTrack.edges), run by tests/run_tests.gd:
##   godot --headless --path <copy> --script res://tests/run_tests.gd -- circuits
## The reader, grip and drag on asphalt, grass and gravel, kerbs, barriers set back from the road, being put back, the
## clock, no cones, the native library driving the same. On a small made-up circuit and on every track that has such
## edges: every check finds a fitting place itself on whatever edges there are.

const DT: float = 1.0 / 60.0
const EDGE_KEYS: PackedStringArray = ["asphalt", "painted", "pit", "grass", "gravel"]

var t: Variant
var made: BuiltTrack = null
var tracks: Array[BuiltTrack] = []


func run(checker: Variant) -> bool:
	t = checker
	made = Tracks.build_def(made_up())
	tracks = [made]
	for id: String in Tracks.ids():
		if Tracks.build(id).edges != null:
			tracks.append(Tracks.build(id))
	_reader()
	_untouched()
	_grip_and_drag()
	_out_of_gravel()
	_kerbs()
	_barriers()
	_put_back()
	_penalty()
	_score()
	_native()
	return true


# ---- the made-up circuit and helpers

## A flat circuit: two straights of 700 m and two bends of 110 m radius, 14 m wide; its edges from the letters below.
static func made_up(with_edges: bool = true) -> Dictionary:
	var pts: Array = []
	for k in 8:
		pts.append([0.0, k * 100.0])
	for k in range(1, 6):
		pts.append([110.0 - 110.0 * cos(PI * k / 6.0), 700.0 + 110.0 * sin(PI * k / 6.0)])
	for k in 8:
		pts.append([220.0, 700.0 - k * 100.0])
	for k in range(1, 6):
		pts.append([110.0 + 110.0 * cos(PI * k / 6.0), -110.0 * sin(PI * k / 6.0)])
	var def := {id = "made-up", name = "Made up", type = "circuit", laps = 2, width = 14.0, points = pts, checkpoints = [5, 11, 18], theme = "meadow"}
	if not with_edges:
		return def
	var n := int(Tracks.build_def(def).length / 4.0)
	# a stretch each: [wall, kerb, kind, to, kind2] on the left (the outside; the lap turns right) and on the right
	var outside: Array = [[40.0, 1.2, "a", 14.0, "s"], [45.0, 1.0, "g", 999.0, "g"], [-1.0, 0.0, "g", 999.0, "g"], [30.0, 1.5, "s", 999.0, "s"],
		[60.0, 1.0, "e", 25.0, "g"], [3.0, 0.8, "a", 999.0, "a"], [0.0, 0.0, "a", 999.0, "a"], [20.0, 1.0, "p", 999.0, "p"]]
	var inside: Array = [[2.0, 0.0, "g", 999.0, "g"], [25.0, 1.0, "s", 999.0, "s"], [12.0, 1.0, "a", 6.0, "g"], [-1.0, 1.0, "g", 999.0, "g"]]
	var d := {step = 4.0, wall = [[], []], kerb = [[], []], kind = [[""], [""]], to = [[], []], kind2 = [[""], [""]]}
	for o in 2:
		var parts: Array = outside if o == 0 else inside
		var wall: float = 0.0
		for i in n:
			var p: Array = parts[int(float(i) * parts.size() / n)]
			# (a wall that opens goes out by at most 1 m in 4)
			wall = float(p[0]) if float(p[0]) < 0.0 or wall < 0.0 or i == 0 else minf(float(p[0]), wall + 1.0)
			d.wall[o].append(wall)
			d.kerb[o].append(p[1])
			d.kind[o][0] += String(p[2])
			d.to[o].append(p[3])
			d.kind2[o][0] += String(p[4])
	def.edge_data = d
	return def


## Car (id) beside sample i of track tr, `out` m beyond the edge on `side` (+1 left), turned by `turn` (rad, + left).
static func _car(tr: BuiltTrack, i: int, side: float, out: float, turn: float, v: float, id: String = "racer") -> Car:
	var car := Car.new(tr, i, Cars.spec(id))
	var lat: float = side * (tr.hw[i] + out)
	var yaw: float = tr.heading(i) + turn
	car.place(tr, i, {x = tr.px[i] + tr.nx[i] * lat, z = tr.pz[i] + tr.nz[i] * lat, yaw = yaw, vx = sin(yaw) * v, vz = cos(yaw) * v,
		idx = mini(i, tr.seg_count - 1), laps = 0})
	car.nitro = 0.0
	return car


## [track, sample, side] of a straight stretch of `len` m with `kind` all the way from `a` to `b` m beyond the edge and no
## barrier nearer than b + 3; `land` true: also on tracks with hills there. [] none.
func _spot(kind: int, a: float, b: float, len: float, tr: BuiltTrack = null) -> Array:
	for c: BuiltTrack in (tracks if tr == null else ([tr] as Array[BuiltTrack])):
		var m: int = int(len / c.seg_len)
		for i in range(10, c.count - m - 10, 5):
			if absf(wrapf(c.heading(i + m) - c.heading(i), -PI, PI)) > 0.12:
				continue
			for o in 2:
				var ok := true
				for k in range(0, m + 1, 2):
					var q: int = (i + k) * 2 + o
					ok = ok and c.edges.beyond(q, a) == kind and c.edges.beyond(q, b) == kind and (c.edges.to[q] <= a or c.edges.to[q] >= b) and \
						c.wall_at[q] > b + 3.0 and c.runoff[q] > b + 1.0 and c.wall_from[q] > b + 3.0
				if ok:
					return [c, i, 1.0 if o == 0 else -1.0]
	return []


# ---- checks

func _reader() -> void:
	t.section("circuits: edges.json")
	for tr in tracks:
		var e := tr.edges
		var n: int = tr.count
		var ok := tr.open_edges and not tr.has_surfaces() and tr.verge == Surfaces.ASPHALT and tr.surfaces_used() == PackedStringArray(["asphalt"])
		for a: PackedFloat32Array in [e.wall, e.kerb, e.to, tr.wall_at, tr.wall_from, tr.runoff]:
			ok = ok and a.size() == 2 * n
		ok = ok and e.kind.size() == 2 * n and e.kind2.size() == 2 * n and tr.fenced.size() == n and tr.fence_near.size() == n
		t.check(ok and tr.signature().contains("|edges" + e.sig), "%s: %d samples have their edges, the road is all asphalt, the signature knows them (%s)" % [tr.id, n, tr.signature()])
		var bad := 0
		var walls := 0
		for q in 2 * n:
			bad += 1 if e.wall[q] < 0.0 and e.wall[q] != -1.0 or e.wall[q] > 60.0 or e.kerb[q] < 0.0 or e.kerb[q] > 4.0 or e.to[q] < 0.0 or e.kind[q] > 4 or e.kind2[q] > 4 else 0
			walls += 1 if tr.wall_at[q] < 900.0 else 0
			if tr.wall_at[q] < 900.0 and tr.wall_at[q] != e.wall[q]:
				bad += 1
		t.check(bad == 0 and walls > n / 8 and not tr.fences.is_empty() and tr.fence_grid != null, "%s: sensible numbers, a barrier along %d %% of its sides (%d lines)" % [tr.id, 50 * walls / n, tr.fences.size()])
	var d: Dictionary = made_up().edge_data
	var worst := 0.0
	for i in range(3, made.count - 3):
		var s: float = i * made.seg_len / 4.0
		var k := int(s)
		if k + 1 < (d.wall[0] as Array).size() and d.wall[0][k] >= 0.0 and d.wall[0][k + 1] >= 0.0:
			worst = maxf(worst, absf(lerpf(d.wall[0][k], d.wall[0][k + 1], s - k) - made.edges.wall[2 * i]))
	t.check(worst < 1e-3, "the numbers between two entries lie on the line between them (%.5f m off)" % worst)
	var bare := Tracks.build_def(made_up(false))
	t.check(bare.edges == null and not bare.open_edges and bare.runoff.is_empty() and bare.signature() == bare.layout_signature(), "without such a file a road keeps its walls")
	var empty := made_up(false)
	empty.edge_data = {}
	var plain := Tracks.build_def(empty)
	t.check(plain.edges.wall.count(-1.0) == 2 * plain.count and plain.edges.kind.count(TrackEdges.GRASS) == 2 * plain.count and plain.edges.kerb.count(0.0) == 2 * plain.count and plain.fences.is_empty(),
		"an empty file: grass, no kerbs, no barriers")
	t.check(Cones.new(made).count() == 0, "no cones on a circuit")


## On the road itself a car drives as between walls: the same doubles.
func _untouched() -> void:
	t.section("circuits: on the road nothing changes")
	var bare := Tracks.build_def(made_up(false))
	var ctrl := Car.Controls.new()
	var ends: Array = []
	for tr: BuiltTrack in [made, bare]:
		var car := Car.new(tr, 20, Cars.spec("racer"))
		var pilot := Autopilot.basic(tr, 10.0, 7.0, 60.0)
		for k in 1500:
			ctrl = pilot.drive(car)
			car.step(tr, ctrl, DT)
		ends.append([car.x, car.z, car.yaw, car.vx, car.vz, car.prog, car.wall_hits])
	t.check(ends[0] == ends[1] and ends[0][6] == 0, "25 s of driving on the road are bit for bit those between walls (%.1f m)" % (ends[0][5] * made.seg_len))


## m a car rolls (thr 0) or brakes (thr -1) from v along `kind`, its middle `at` m beyond the edge, on the made-up circuit's flat.
func _run_out(kind: int, at: float, v: float, thr: float, id: String = "racer") -> float:
	var tr := Tracks.build_def(_all(EDGE_KEYS[kind]))
	var car := _car(tr, 40, 1.0, at, 0.0, v, id)
	var x0 := car.x
	var z0 := car.z
	var ctrl := Car.Controls.new(0.0, thr)
	var way := 0.0
	for k in 1800:
		if car.speed < 0.5 or car.forward_speed < 0.0:
			break
		car.step(tr, ctrl, DT)
		way = Vector2(car.x - x0, car.z - z0).length()
		if car.put_back or way > 640.0:
			return INF
	return way


## The made-up circuit with one kind everywhere and no barriers.
static func _all(kind: String) -> Dictionary:
	var def := made_up(false)
	def.edge_data = {kind = [[TrackEdges.LETTERS[EDGE_KEYS.find(kind)]], [TrackEdges.LETTERS[EDGE_KEYS.find(kind)]]]}
	return def


func _grip_and_drag() -> void:
	t.section("circuits: grip and drag beside the road")
	var braked: Array[float] = []
	var rolled: Array[float] = []
	for k in TrackEdges.DEFS.size():
		braked.append(_run_out(k, 20.0, 200.0 / 3.6, -1.0))
		rolled.append(_run_out(k, 20.0, 200.0 / 3.6, 0.0))
	var road := _run_out(0, -7.0, 200.0 / 3.6, -1.0)
	print("     from 200 km/h, braking: road %.0f m; %s" % [road, ", ".join(range(5).map(func(k: int) -> String: return "%s %.0f" % [EDGE_KEYS[k], braked[k]]))])
	print("     from 200 km/h, rolling (a closed throttle): %s" % ", ".join(range(5).map(func(k: int) -> String: return "%s %s" % [EDGE_KEYS[k], "over 640" if is_inf(rolled[k]) else "%.0f" % rolled[k]])))
	t.check(braked[TrackEdges.ASPHALT] < road * 1.12 and braked[TrackEdges.PAINTED] < road * 1.15, "asphalt run-off brakes nearly like the road (%.0f m from 200 km/h, road %.0f)" % [braked[0], road])
	t.check(braked[TrackEdges.GRASS] > road * 1.25, "grass takes longer (%.0f m)" % braked[TrackEdges.GRASS])
	t.check(rolled[TrackEdges.GRAVEL] < 260.0 and rolled[TrackEdges.GRAVEL] < 0.55 * rolled[TrackEdges.GRASS], "gravel stops a car that only rolls (%.0f m; grass %.0f)" % [rolled[TrackEdges.GRAVEL], rolled[TrackEdges.GRASS]])
	# a corner on each: the sideways grip
	var lat_g: Array[float] = []
	for k in TrackEdges.DEFS.size():
		var tr := Tracks.build_def(_all(EDGE_KEYS[k]))
		var car := _car(tr, 60, 1.0, 25.0, 0.0, 28.0)
		var best := 0.0
		for m in 60:
			car.step(tr, Car.Controls.new(0.6, 0.4), DT)
			if m > 25:
				best = maxf(best, absf(car.yaw_rate * car.speed))
		lat_g.append(best / 9.81)
	print("     cornering: %s" % ", ".join(range(5).map(func(k: int) -> String: return "%s %.2f g" % [EDGE_KEYS[k], lat_g[k]])))
	t.check(lat_g[0] > 1.4 * lat_g[TrackEdges.GRASS] and lat_g[TrackEdges.GRASS] >= lat_g[TrackEdges.GRAVEL], "asphalt holds, grass and gravel slide")
	# no jump of the grip from the road out to it: a car going slowly across
	for tr in tracks:
		var s := _spot(TrackEdges.GRASS, 4.0, 9.0, 30.0, tr)
		if s.is_empty():
			continue
		var car := _car(tr, int(s[1]) + 4, s[2], -4.0, s[2] * PI / 2.0, 6.0)
		var last := 1.0
		var jump := 0.0
		for m in 90:
			car.step(tr, Car.Controls.new(0.0, 0.15), DT)
			var g: float = (car._env_gf + car._env_gr) * 0.5 if car._env_loose else 1.0
			jump = maxf(jump, absf(g - last))
			last = g
		t.check(jump < 0.08 and last < 0.7, "%s: the grip fades over the wheels (steps of at most %.3f, to %.2f)" % [tr.id, jump, last])


## From a standstill in the middle of gravel every car drives out by itself, uphill too.
func _out_of_gravel() -> void:
	t.section("circuits: out of the gravel")
	var tr := Tracks.build_def(_all("gravel"))
	var bad: PackedStringArray = []
	var slowest := 0.0
	var who := ""
	for id: String in Cars.ids():
		for turn: float in [-PI / 2.0, 0.0, PI / 2.0]: # (towards the road, along it, away from it)
			var car := _car(tr, 60, 1.0, 40.0, turn, 0.0, id)
			var time := 0.0
			while time < 30.0 and absf(car.lat) > car._hw - 1.0:
				# steer for a point on the road 25 m on
				var j: int = tr.wrap(car.idx + 12)
				var gx: float = tr.px[j] - car.x
				var gz: float = tr.pz[j] - car.z
				car.step(tr, Car.Controls.new(clampf(2.0 * atan2(gx * cos(car.yaw) - gz * sin(car.yaw), gx * sin(car.yaw) + gz * cos(car.yaw)), -1.0, 1.0), 1.0), DT)
				time += DT
				if car.put_back:
					time = 99.0
			if time >= 30.0:
				bad.append("%s %.1f" % [id, turn])
			elif time > slowest:
				slowest = time
				who = id
	t.check(bad.is_empty(), "every car drives out of 40 m of gravel from a standstill, whichever way it stands (slowest %s, %.1f s)%s" % [who, slowest, "" if bad.is_empty() else ": not " + ", ".join(bad)])


func _kerbs() -> void:
	t.section("circuits: kerbs")
	for tr in tracks:
		# a stretch with a kerb and room beside it
		var at: Array = []
		for i in range(10, tr.count - 60, 5):
			for o in 2:
				var ok := at.is_empty()
				for k in range(0, 24) if ok else []:
					ok = ok and tr.edges.kerb[(i + k) * 2 + o] >= 0.7 and tr.wall_from[(i + k) * 2 + o] > 4.0 and absf(wrapf(tr.heading(i + k) - tr.heading(i), -PI, PI)) < 0.03
				if ok:
					at = [i, 1.0 if o == 0 else -1.0]
		if at.is_empty():
			print("     %s: no straight kerb of 46 m" % tr.id)
			continue
		var i: int = at[0]
		# its outer wheels on the kerb, the inner ones on the road
		var half: float = tr.edges.kerb[i * 2 + (0 if at[1] > 0.0 else 1)] * 0.5
		var car := _car(tr, i, at[1], half - Car.WHEEL_OUT * Cars.spec("racer").radius, 0.0, 50.0)
		var lat0 := absf(car.lat) - car._hw
		var most := 0.0
		var loose := 0
		for m in 50:
			var outer: float = absf(car.lat) - car._hw + Car.WHEEL_OUT * car.spec.radius # (the road bends a little)
			var on: bool = outer < tr.edges.kerb[car.idx * 2 + (0 if at[1] > 0.0 else 1)] - 0.1
			car.step(tr, Car.Controls.new(0.0, 0.3), DT)
			most = maxf(most, maxf(absf(car.yaw_rate), absf(car.side_speed) * 0.1))
			loose += 1 if car._env_loose and on else 0
		var track_turn: float = absf(wrapf(tr.heading(car.idx) - tr.heading(i), -PI, PI))
		t.check(most < 0.06 and loose == 0 and car.grounded and not car.off_road and absf(absf(car.lat) - car._hw - lat0) < 0.8 + 50.0 * track_turn,
			"%s: at 180 km/h along a kerb (yaw %.3f rad/s at most)" % [tr.id, most])


func _barriers() -> void:
	t.section("circuits: barriers")
	for tr in tracks:
		# a head-on, a glancing and a slow hit at every distance there is
		var hits: Dictionary = {}
		var bad: PackedStringArray = []
		var tried := 0
		for i in range(8, tr.count - 40, 9 if tr == made else 37):
			for o in 2:
				var w: float = tr.wall_at[i * 2 + o]
				if w > 900.0 or w < 4.0:
					continue
				var side := 1.0 if o == 0 else -1.0
				# (nothing solid of the land in the way, the line not opening or ending here)
				var even := true
				for k in range(-6, 26):
					even = even and tr.wall_at[tr.wrap(i + k) * 2 + o] < 900.0 and absf(tr.wall_at[tr.wrap(i + k) * 2 + o] - w) < 8.0
				if not even:
					continue
				for how: Array in [[PI / 2.0, 40.0], [0.25, 70.0], [0.9, 95.0], [PI / 2.0, 8.0]]:
					var car := _car(tr, i, side, minf(w - 3.0, 2.0), side * float(how[0]), how[1])
					var hit := false
					var far := 0.0
					var solid := false
					for m in 150:
						car.step(tr, Car.Controls.new(0.0, 0.5), DT)
						solid = solid or car.hit_solid
						hit = hit or car.hit_wall
						if car.put_back or solid or absf(wrapf(car.idx - i, -tr.count / 2.0, tr.count / 2.0)) > 20.0:
							break
						var wall: float = maxf(tr.wall_at[car.idx * 2 + o], tr.wall_at[tr.wrap(car.idx + 1) * 2 + o])
						if wall < 900.0 and signf(car.lat) == side:
							far = maxf(far, absf(car.lat) - car._hw - wall)
					if solid:
						continue
					tried += 1
					hits[int(w / 10.0)] = true
					if car.put_back or far > 0.05:
						bad.append("%d%s %s: %.2f m beyond%s" % [i, "LR"[o], how, far, ", put back" if car.put_back else ""])
		t.check(tried > 10 and bad.is_empty(), "%s: no car gets through a barrier, whatever its distance (%d tries, distances %s x 10 m)%s" % [tr.id, tried, hits.keys(), "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 5))])
	# along a wall that opens at 1 m in 4 a car slides on
	var slid := _car(made, 0, 1.0, 0.0, 0.0, 0.0)
	var q := -1
	for i in range(20, made.count - 80):
		if made.wall_at[i * 2] < 1.0 and made.wall_at[(i + 30) * 2] > 10.0:
			q = i
			break
	if t.check(q >= 0, "the made-up circuit has a barrier that opens"):
		slid = _car(made, q, 1.0, -1.2, 0.1, 50.0)
		var v0 := slid.speed
		for m in 60:
			slid.step(made, Car.Controls.new(0.05, 0.6), DT)
		t.check(slid.speed > 0.75 * v0 and slid.put_backs == 0, "a car along it keeps its speed (%.0f of %.0f m/s)" % [slid.speed, v0])


func _put_back() -> void:
	t.section("circuits: put back")
	for tr in tracks:
		var n := 0
		var bad: PackedStringArray = []
		for i in range(8, tr.count - 40, 11 if tr == made else 61):
			for o in 2:
				if tr.wall_from[i * 2 + o] < 900.0 or tr.wall_at[tr.wrap(i + 12) * 2 + o] < 900.0 or n > 40:
					continue
				var side := 1.0 if o == 0 else -1.0
				var car := _car(tr, i, side, 0.0, side * PI / 2.0, 30.0)
				var far := 0.0
				var solid := false
				for m in 900:
					car.step(tr, Car.Controls.new(0.0, 0.8), DT)
					solid = solid or car.hit_solid or car.hit_wall
					if car.put_back or solid:
						break
					far = maxf(far, absf(car.lat) - car._hw)
				if solid:
					continue
				n += 1
				if not car.put_back or far > 61.0 or absf(car.lat) > car._hw * 0.5:
					bad.append("%d%s %.0f m, %s" % [i, "LR"[o], far, car.put_back])
		t.check(bad.is_empty() and (n > 0 or tr != made), "%s: where no barrier stands a car is put back on the road within 60 m (%d tries)%s" % [tr.id, n, "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 5))])
	# behind a barrier (it flew over it): back as well
	var s := _spot(TrackEdges.ASPHALT, 2.0, 2.5, 20.0, made)
	for i in range(20, made.count - 20):
		if made.wall_at[i * 2] > 15.0 and made.wall_at[i * 2] < 50.0 and made.wall_at[(i + 8) * 2] == made.wall_at[i * 2]:
			var car := _car(made, i, 1.0, made.wall_at[i * 2] + 3.0, 0.0, 5.0)
			car.step(made, Car.Controls.new(), DT)
			t.check(car.put_back and absf(car.lat) < car._hw, "behind a barrier a car is put back")
			break
	t.check(not s.is_empty(), "the made-up circuit has asphalt run-off")


func _penalty() -> void:
	t.section("circuits: the clock")
	for tr in tracks:
		var s: Array = [] # (the same kerb and room beside it for 40 m)
		for k in range(10, tr.count - 40):
			for side: int in [0, 1]:
				var ok := s.is_empty()
				for m in range(0, 20) if ok else []:
					ok = ok and tr.edges.kerb[(k + m) * 2 + side] >= 0.7 and tr.edges.kerb[(k + m) * 2 + side] == tr.edges.kerb[k * 2 + side] and \
						tr.wall_from[(k + m) * 2 + side] > 6.0 and absf(wrapf(tr.heading(k + m) - tr.heading(k), -PI, PI)) < 0.05
				if ok:
					s = [tr, k, 1.0 if side == 0 else -1.0]
		if s.is_empty():
			print("     %s: no place" % tr.id)
			continue
		var i: int = s[1]
		var o := 0 if s[2] > 0.0 else 1
		var kerb: float = tr.edges.kerb[i * 2 + o]
		var R: float = Cars.spec("racer").radius
		var got: Array = []
		for out: float in [kerb + R - 0.25, kerb + R + 0.25]: # the car's inner side just on the kerb, just beyond it
			var race := RaceState.new(tr)
			var car := _car(tr, i, s[2], out, 0.0, 20.0)
			var secs := 0
			for m in 60:
				car.vx = tr.tx[car.idx] * 20.0
				car.vz = tr.tz[car.idx] * 20.0
				car.yaw = tr.heading(car.idx)
				car.yaw_rate = 0.0
				car.step(tr, Car.Controls.new(), DT)
				race.update(car, DT)
				secs += 1 if car.off_road else 0
			got.append([race.penalty, secs])
		t.check(got[0][0] == 0.0 and absf(got[1][0] - 0.7) < 0.05 and got[1][1] > 55, "%s: a kerb (%.1f m) counts as road, beyond it the clock runs: +%.2f s after 1 s" % [tr.id, kerb, got[1][0]])


func _score() -> void:
	t.section("circuits: style")
	var score := ScoreState.new(made)
	var near := INF
	var none := false
	for i in range(10, made.count - 10):
		for o in 2:
			var w: float = made.wall_at[i * 2 + o]
			var side := 1.0 if o == 0 else -1.0
			if w > 5.0 and w < 900.0 and near == INF:
				near = score._clearance(_car(made, i, side, w - 1.4, 0.0, 40.0))
			if w > 900.0:
				none = none or is_inf(score._clearance(_car(made, i, side, 3.0, 0.0, 40.0)))
	t.check(near > 0.2 and near < 0.5 and none, "a close call is measured to the barrier where it stands (%.2f m)" % near)


## The same drives by the native library, bit for bit: wild ones, on and off the road, into barriers.
func _native() -> void:
	t.section("circuits: the native library")
	if not Trainer.native_available():
		t.check(true, "FleetSim not loaded: only the GDScript simulation is checked")
		return
	const KEYS: PackedStringArray = ["x", "y", "z", "yaw", "vx", "vz", "speed", "yaw_rate", "prog", "slip", "lat", "vy", "put_backs", "wall_hits"]
	for tr in tracks:
		var seen: Dictionary = {}
		var steps := 0
		var walls := 0
		var backs := 0
		var first := ""
		var rng := RandomNumberGenerator.new()
		rng.seed = 84
		for id: String in ["racer", "dune", "apex"]:
			var fs: Object = ClassDB.instantiate("FleetSim")
			fs.call("set_spec", Trainer.spec_data(Cars.spec(id)))
			fs.call("set_track", Trainer.track_data(tr, 1, Cars.spec(id)))
			for run in (24 if tr == made else 10):
				var i: int = rng.randi_range(5, tr.count - 60)
				var side := 1.0 if run % 2 == 0 else -1.0
				var car := _car(tr, i, side, rng.randf_range(-6.0, 1.0), side * rng.randf_range(-0.1, 0.5), rng.randf_range(15.0, 80.0), id)
				var from := PackedFloat64Array([car.x, car.z, car.yaw, car.vx, car.vz, float(car.idx)])
				var tape := PackedFloat64Array()
				for k in 420:
					if k % 30 == 0:
						tape.append_array([rng.randf_range(-0.5, 0.5) if k > 60 else 0.2 * side, rng.randf_range(-0.6, 1.0), 1.0 if rng.randf() < 0.06 else 0.0, 0.0])
					else:
						tape.append_array(tape.slice(tape.size() - 4))
				var out: PackedFloat64Array = fs.call("debug_drive", i, tape, DT, from)
				var c := Car.Controls.new()
				var pure := Car.new(tr, i, Cars.spec(id))
				pure.place(tr, i, {x = from[0], z = from[1], yaw = from[2], vx = from[3], vz = from[4], idx = int(from[5]), laps = 0})
				for k in 420:
					c.set_to(tape[k * 4], tape[k * 4 + 1], tape[k * 4 + 2] != 0.0, tape[k * 4 + 3])
					pure.step(tr, c, DT)
					steps += 1
					walls += 1 if pure.hit_wall else 0
					backs += 1 if pure.put_back else 0
					seen[tr.edges.at(tr, pure.idx, pure.lat)] = true
					for m in KEYS.size():
						if first == "" and out[k * KEYS.size() + m] != float(pure.get(KEYS[m])):
							first = "%s run %d step %d %s: %s, native %s" % [id, run, k, KEYS[m], pure.get(KEYS[m]), out[k * KEYS.size() + m]]
		t.check(first == "" and steps > 1000, "%s: %d steps the same bit for bit (%d against barriers, %d put back, on %s)%s" % [tr.id, steps, walls, backs,
			", ".join(seen.keys().map(func(k: int) -> String: return "road" if k < 0 else EDGE_KEYS[k])), "" if first == "" else "; first difference " + first])
