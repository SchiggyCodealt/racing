extends RefCounted
## test_offroad.gd (v8.2.0): driving off the road, on the tracks with loose surfaces (BuiltTrack.open_edges), run by
## tests/run_tests.gd:
##   godot --headless --path <copy> --script res://tests/run_tests.gd -- offroad
## How far one can go, the ground and its slopes, drag and grip out there, being put back on the road, the
## barriers along the asphalt and their ends, trees and houses, what a trip costs, the cones, replays of such runs,
## the native library driving the same, and a save file from before the new roads. Every check works on
## whatever roads and land there are (it looks for a fitting place itself). About a minute.

const DT: float = 1.0 / 60.0

var t: Variant
var tracks: Array[BuiltTrack] = []


func run(checker: Variant) -> bool:
	t = checker
	for id: String in Tracks.ids():
		var tr := Tracks.build(id)
		if tr.open_edges and tr.edges == null: # (the real circuits' run-off: tests/test_circuits.gd)
			tracks.append(tr)
	_limits()
	_ground()
	_slopes()
	_drag_and_grip()
	_put_back()
	_barriers()
	_solids()
	_penalty()
	_cones()
	_replay()
	_native()
	_old_save()
	return true


# ---- helpers

## Car (id) beside sample i of track tr, `out` m beyond the edge on `side` (+1 left), turned by `turn` (rad, + left)
## from the road's direction, at v m/s.
static func _car(tr: BuiltTrack, i: int, side: float, out: float, turn: float, v: float, id: String = "racer") -> Car:
	var car := Car.new(tr, i, Cars.spec(id))
	var lat: float = side * (tr.hw[i] + out)
	var yaw: float = tr.heading(i) + turn
	car.place(tr, i, {x = tr.px[i] + tr.nx[i] * lat, z = tr.pz[i] + tr.nz[i] * lat, yaw = yaw, vx = sin(yaw) * v, vz = cos(yaw) * v,
		idx = mini(i, tr.seg_count - 1), laps = 0})
	return car


static func _room(tr: BuiltTrack, i: int, side: float) -> float:
	return tr.runoff[2 * i + (0 if side > 0.0 else 1)]


## Whether nothing solid stands within r m of (x, z).
static func _clear(tr: BuiltTrack, x: float, z: float, r: float) -> bool:
	if tr.land == null:
		return true
	var c := Collision.Contact.new()
	return not Collision.collide_solids(tr.land, x, z, x, z, r, INF, c)


## [track, sample, side] of a place where beside a straight, open stretch the land is free of solids and (`steep`, m/m)
## at least / at most so steep along the way out; [] none.
func _spot(room: float, least: float, most: float) -> Array:
	for tr in tracks:
		if tr.land == null:
			continue
		for i in range(40, tr.count - 60, 7):
			for side: float in [1.0, -1.0]:
				if _room(tr, i, side) < room or tr.fenced[i] != 0 or tr.fenced[i + 20] != 0 or absf(wrapf(tr.heading(i + 15) - tr.heading(i), -PI, PI)) > 0.1:
					continue
				var ok := true
				for d in range(12, int(room), 6):
					var x: float = tr.px[i] + tr.nx[i] * side * (tr.hw[i] + d)
					var z: float = tr.pz[i] + tr.nz[i] * side * (tr.hw[i] + d)
					tr.land.slope(x, z)
					var up: float = (tr.land.grad_x * tr.nx[i] + tr.land.grad_z * tr.nz[i]) * side
					if up < least or up > most or not _clear(tr, x, z, 8.0):
						ok = false
						break
				if ok:
					return [tr, i, side]
	return []


# ---- where one can go

func _limits() -> void:
	t.section("open land: how far")
	var lo := INF
	var hi := 0.0
	var wide := 0
	var all := 0
	var bad: PackedStringArray = []
	for tr in tracks:
		for v: float in tr.runoff:
			lo = minf(lo, v)
			hi = maxf(hi, v)
			wide += 1 if v >= 30.0 else 0
			all += 1
		# up to the limit a place beside sample i belongs to the road there and nowhere else
		for i in range(0, tr.count, 23):
			for side: float in [1.0, -1.0]:
				var lat: float = side * (tr.hw[i] + _room(tr, i, side))
				var x: float = tr.px[i] + tr.nx[i] * lat
				var z: float = tr.pz[i] + tr.nz[i] * lat
				var d2: float = lat * lat
				for j in range(0, tr.count, 3):
					var gap: int = absi(i - j)
					if tr.closed:
						gap = mini(gap, tr.N - gap)
					var dx: float = tr.px[j] - x
					var dz: float = tr.pz[j] - z
					if dx * dx + dz * dz < d2 - 0.5 and gap > 12:
						bad.append("%s %d%s nearer to %d" % [tr.id, i, "L" if side > 0.0 else "R", j])
						break
	t.check(tracks.size() == 11 and lo >= TrackBuilder.RUNOFF_MIN and hi == TrackBuilder.RUNOFF and wide > all * 0.8,
		"%.1f to %.0f m beyond the edge, 30 m or more on %d %% of the way" % [lo, hi, 100 * wide / all])
	t.check(bad.is_empty(), "no place inside the limits is nearer to another part of the road%s" % ("" if bad.is_empty() else ": " + ", ".join(bad.slice(0, 5))))
	# across country: the progress never jumps
	var jump := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var sane := true
	var under := 0.0
	var high := 0.0
	for tr in tracks:
		for k in 6:
			var i := rng.randi_range(5, tr.seg_count - 5)
			var car := _car(tr, i, 1.0 if rng.randf() < 0.5 else -1.0, rng.randf_range(-6.0, 0.0), rng.randf_range(-1.2, 1.2), rng.randf_range(10.0, 80.0))
			var c := Car.Controls.new(0.0, 1.0)
			for s in 400:
				if s % 40 == 0:
					c.steer = rng.randf_range(-0.5, 0.5)
				var p0: float = car.prog
				car.step(tr, c, DT)
				sane = sane and is_finite(car.x) and is_finite(car.y) and is_finite(car.speed) and is_finite(car.yaw)
				if not car.put_back:
					jump = maxf(jump, absf(car.prog - p0) * tr.seg_len)
				under = minf(under, car.y - car.ground_y)
				high = maxf(high, car.y - car.ground_y)
	t.check(sane and jump < 16.0 and under > -1e-6 and high < 25.0,
		"%d cars at up to 80 m/s over the land: the progress moves on by %.1f m a step at most, never under the ground, never thrown (%.1f m up at most)" % [tracks.size() * 6, jump, high])


func _ground() -> void:
	t.section("the ground beside the road")
	var loc := Collision.Loc.new()
	var worst := 0.0
	var at_edge := 0.0
	var kink := 0.0
	for tr in tracks:
		if tr.land == null:
			continue
		for i in range(10, tr.count - 10, 37):
			for side: float in [1.0, -1.0]:
				var before := INF
				for m in 40:
					var e: float = m * 0.25
					if e > _room(tr, i, side):
						break
					var lat: float = side * (tr.hw[i] + e)
					var x: float = tr.px[i] + tr.nx[i] * lat
					var z: float = tr.pz[i] + tr.nz[i] * lat
					Collision.locate_near(tr, x, z, i, loc)
					if e == 0.0:
						at_edge = maxf(at_edge, absf(loc.ground_y - (tr.py[i] - lat * tan(tr.bank[i]))))
					else:
						kink = maxf(kink, absf(loc.ground_y - before))
					before = loc.ground_y
					if e >= Collision.OFF_SLOPE_MAX:
						worst = maxf(worst, absf(loc.ground_y - tr.land.height(x, z)))
	t.check(at_edge < 0.06 and worst < 1e-6 and kink < 0.6, "it begins at the road's edge (%.3f m off at most), is the land from %.0f m on (%.6f), with no step (%.2f m over 0.25 m at most)" % [
		at_edge, Collision.OFF_SLOPE_MAX, worst, kink])
	# a road without land: a flat run-off
	var d: Dictionary = tracks[0].def.duplicate(true)
	d.erase("site")
	var flat := Tracks.build_def(d)
	var i0: int = flat.count / 3
	var y_far: float = Collision.locate_near(flat, flat.px[i0] + flat.nx[i0] * (flat.hw[i0] + 9.0), flat.pz[i0] + flat.nz[i0] * (flat.hw[i0] + 9.0), i0, loc).ground_y
	t.check(flat.land == null and flat.open_edges and absf(y_far - flat.side_y[i0]) < 0.05, "a road without land has a flat strip beside it")


func _slopes() -> void:
	t.section("slopes")
	var hill := _spot(48.0, 0.06, 0.4)
	if not t.check(not hill.is_empty(), "there is a hillside to try"):
		return
	var tr: BuiltTrack = hill[0]
	var i: int = hill[1]
	var side: float = hill[2]
	# rolling, no pedal: straight out (up) and straight in (down) at the same place
	var up := _car(tr, i, side, 14.0, side * PI * 0.5, 14.0)
	var down := _car(tr, i, side, 40.0, -side * PI * 0.5, 14.0)
	var none := Car.Controls.new()
	var y0: float = up.y
	for k in 60:
		up.step(tr, none, DT)
		down.step(tr, none, DT)
	t.check(up.speed < down.speed - 1.0 and up.y > y0 + 0.4, "%s, %s of sample %d: after a second of rolling 14 m/s have become %.1f uphill and %.1f downhill" % [
		tr.id, "left" if side > 0.0 else "right", i, up.speed, down.speed])
	# along the hillside: it pulls down to the road, and the car leans with it
	var along := _car(tr, i, side, 25.0, 0.0, 12.0)
	tr.land.slope(along.x, along.z)
	var from := Vector2(along.x, along.z)
	for k in 90:
		along.step(tr, none, DT)
	# (from its own straight line: the road may bend a little)
	var up_by: float = (Vector2(along.x, along.z) - from).dot(Vector2(tr.nx[i], tr.nz[i])) * side
	t.check(up_by < 0.0 and along.roll * side > 0.03, "along it the car leans (%.0f°) and drifts down (%.2f m)" % [rad_to_deg(along.roll), -up_by])


func _drag_and_grip() -> void:
	t.section("drag and grip")
	var level := _spot(48.0, -0.03, 0.03)
	if not t.check(not level.is_empty(), "there is level land to try"):
		return
	var tr: BuiltTrack = level[0]
	var i: int = level[1]
	var side: float = level[2]
	var none := Car.Controls.new()
	var car := _car(tr, i, side, 25.0, 0.0, 30.0)
	for k in 60:
		car.step(tr, none, DT)
	var drag: float = (30.0 - car.speed) / Car.G
	var gas := _car(tr, i, side, 25.0, 0.0, 30.0)
	for k in 90:
		gas.step(tr, Car.Controls.new(0.0, 1.0), DT)
	t.check(drag > 0.12 and drag < 0.45 and gas.speed > 28.0, "%s, sample %d: rolling costs %.2f g at 30 m/s with the air, the engine keeps the speed (%.1f m/s)" % [tr.id, i, drag, gas.speed])
	# every car, every loose surface: worse than asphalt, off it still 0.8 of that
	var ok := true
	var least := INF
	var best := 0.0
	for id: String in Cars.ids():
		var sp := Cars.spec(id)
		for si in range(1, Surfaces.count()):
			var g: float = Surfaces.car_grips(sp)[si]
			ok = ok and g <= 1.0
			least = minf(least, g)
			best = maxf(best, g)
	var racer := Surfaces.car_grips(Cars.spec("racer"))
	t.check(ok and absf(racer[Surfaces.index_of("dirt")] - 0.85) < 1e-9 and racer[Surfaces.index_of("snow")] < racer[Surfaces.index_of("mud")] and racer[Surfaces.index_of("ice")] < racer[Surfaces.index_of("snow")] and Car.VERGE_GRIP == 0.8,
		"the loose ground's grip is %.2f to %.2f of the asphalt's over all the cars (the Racer's %s), and off the road %.1f of that" % [least, best, racer, Car.VERGE_GRIP])


# ---- put back

func _put_back() -> void:
	t.section("put back on the road")
	var ok := true
	var said: PackedStringArray = []
	var closed_in: PackedStringArray = [] # (trees all along)
	var worst := 0
	for tr in tracks:
		# off the road at 25 m/s and straight on, over an open side without solids or a steep climb on the way
		var car: Car = null
		var side := 1.0
		var i := 0
		for k in range(30, tr.count - 60, 11):
			for s: float in [1.0, -1.0]:
				if car != null or tr.fence_near[k] != 0 or tr.fence_near[k + 15] != 0 or _room(tr, k, s) < 25.0:
					continue
				# (no bend that way: the line has to lead away from the road)
				var bend: float = maxf(wrapf(tr.heading(k + 20) - tr.heading(k), -PI, PI) * s, wrapf(tr.heading(k + 45) - tr.heading(k), -PI, PI) * s)
				if bend > 0.15:
					continue
				var a := _car(tr, k, s, -2.0, s * 0.9, 25.0)
				var free := true
				for m in range(0, 110, 6):
					var x: float = a.x + sin(a.yaw) * m
					var z: float = a.z + cos(a.yaw) * m
					free = free and _clear(tr, x, z, 9.0)
					if tr.land != null:
						tr.land.slope(x, z)
						free = free and tr.land.grad_x * sin(a.yaw) + tr.land.grad_z * cos(a.yaw) < 0.25
				if free:
					car = a
					side = s
					i = k
		if car == null:
			closed_in.append(tr.id)
			continue
		var out := 0.0
		var left := car.prog
		var steps := 0
		while car.put_backs == 0 and steps < 900:
			car.step(tr, Car.Controls.new(0.0, 1.0), DT)
			steps += 1
			if absf(car.lat) <= car._hw and not car.put_back:
				left = car.prog
			if not car.put_back:
				out = maxf(out, absf(car.lat) - car._hw)
		var ahead: float = cos(car.yaw - tr.heading(car.idx))
		var fine: bool = car.put_back and car.put_backs == 1 and absf(car.prog - left) * tr.seg_len < 3.0 and absf(car.lat) < car._hw * 0.5 and ahead > 0.99 and \
			is_equal_approx(car.speed, Car.BACK_V) and car.lat * side > 0.0 and out < TrackBuilder.RUNOFF + 0.1 and not car.off_road and car.grounded
		car.step(tr, Car.Controls.new(), DT)
		fine = fine and not car.put_back and car.put_backs == 1
		worst = maxi(worst, steps)
		if not fine:
			ok = false
			said.append("%s sample %d: %d steps, %d backs, %.1f m out, %.1f m from where it left, %.1f m/s" % [tr.id, i, steps, car.put_backs, out, absf(car.prog - left) * tr.seg_len, car.speed])
	t.check(ok and closed_in.size() <= 3, "driven straight off the road on %d tracks: past the limit the car rolls along the road at %.0f m/s where it left it, on that side, the flag for one step (%.1f s at most)%s" % [
		tracks.size() - closed_in.size(), Car.BACK_V, worst * DT, "" if said.is_empty() else "; " + "; ".join(said)])
	# the state goes through a snapshot
	var tr0: BuiltTrack = tracks[0]
	var c0 := _car(tr0, 60, 1.0, 3.0, 0.3, 20.0)
	for k in 5:
		c0.step(tr0, Car.Controls.new(), DT)
	var c1 := Car.new(tr0, 0)
	c1.from_state(JSON.parse_string(JSON.stringify(c0.to_state(), "", true, true)))
	for k in 200:
		c0.step(tr0, Car.Controls.new(0.3, 1.0), DT)
		c1.step(tr0, Car.Controls.new(0.3, 1.0), DT)
	t.check(absf(c0.x - c1.x) < 1e-6 and absf(c0.prog - c1.prog) < 1e-6 and c0.put_backs == c1.put_backs, "a car saved out there and read back drives on the same")


# ---- barriers

## The [sample, side] pairs where a barrier stands for the next `len` samples of a nearly straight road.
static func _fenced(tr: BuiltTrack, len: int) -> Array:
	var out: Array = []
	for i in range(2, tr.count - len - 2, 9):
		for side: float in [1.0, -1.0]:
			var bit: int = 1 if side > 0.0 else 2
			var ok: bool = absf(wrapf(tr.heading(i + len) - tr.heading(i), -PI, PI)) < 0.15
			for k in range(0, len, 3):
				ok = ok and (tr.fenced[i + k] & bit) != 0
			if ok:
				out.append([i, side])
	return out


func _barriers() -> void:
	t.section("barriers along the asphalt")
	var tries := 0
	var held := true
	var most := -INF
	var hits := 0
	var behind := 0
	var behind_ok := 0
	var over := 0
	for tr in tracks:
		var list := _fenced(tr, 30)
		for n in mini(4, list.size()):
			var at: Array = list[n * list.size() / mini(4, list.size())]
			for v: float in [15.0, 40.0, 80.0]:
				var car := _car(tr, at[0], at[1], -3.0, at[1] * 0.45, v)
				var hit := false
				for k in roundi(40.0 / v / DT):
					car.step(tr, Car.Controls.new(at[1] * 0.3, 1.0), DT)
					hit = hit or car.hit_wall
					most = maxf(most, absf(car.lat) - car._hw)
				tries += 1
				hits += 1 if hit else 0
				held = held and car.put_backs == 0
			# from behind it stops nobody: put back
			var b := _car(tr, at[0], at[1], 4.0, -at[1] * 0.6, 12.0)
			var steps := 0
			var bump := false
			while b.put_backs == 0 and steps < 30:
				b.step(tr, Car.Controls.new(), DT)
				bump = bump or b.hit_wall
				steps += 1
			behind += 1
			behind_ok += 1 if b.put_backs == 1 and not bump and absf(b.lat) < b._hw else 0
			# and in the air above it: over it, then put back
			var f := _car(tr, at[0], at[1], -2.0, at[1] * 0.8, 30.0)
			f.grounded = false
			f.y += 4.0
			f.vy = 1.0
			for k in 120:
				f.step(tr, Car.Controls.new(), DT)
			over += 1 if f.put_backs == 1 else 0
	t.check(tries >= 60 and held and hits == tries and most < 0.0, "%d hits at 15 to 80 m/s and 26°: the car stays on the road (its middle %.2f m inside the edge at least)" % [tries, -most])
	t.check(behind > 0 and behind_ok == behind, "a car behind one is put back on the road, not stopped by it (%d of %d)" % [behind_ok, behind])
	t.check(over == behind, "a car that flies over one lands behind it and is put back (%d of %d)" % [over, behind])
	# the ends: a car coming along just outside the edge is led in by the funnel, one further out passes behind it
	var led := 0
	var outside := 0
	var ends := 0
	var said: PackedStringArray = []
	for tr in tracks:
		for i in range(30, tr.count - 40):
			for side: float in [1.0, -1.0]:
				var bit: int = 1 if side > 0.0 else 2
				if (tr.fenced[i] & bit) == 0 or (tr.fenced[i - 1] & bit) != 0 or absf(wrapf(tr.heading(i + 12) - tr.heading(i - 18), -PI, PI)) > 0.2 or _room(tr, i - 15, side) < 12.0:
					continue
				ends += 1
				var car := _car(tr, i - 16, side, 2.0, 0.0, 25.0)
				var ap := Car.Controls.new(0.0, 0.5)
				var inside := false
				for k in 160:
					# hold the line along the road, 2 m outside its edge, until the barrier leads in
					var want: float = tr.heading(car.idx) + clampf((side * (car._hw + 2.0) - car.lat) * 0.06, -0.2, 0.2)
					ap.steer = clampf(wrapf(want - car.yaw, -PI, PI) * 2.0, -1.0, 1.0) if absf(car.lat) > car._hw else 0.0
					car.step(tr, ap, DT)
					inside = inside or ((tr.fenced[car.idx] & bit) != 0 and absf(car.lat) < car._hw)
				if car.put_backs == 0 and inside:
					led += 1
				else:
					said.append("%s %d%s lat %.1f backs %d" % [tr.id, i, "L" if side > 0.0 else "R", absf(car.lat) - car._hw, car.put_backs])
				var far := _car(tr, i - 16, side, 9.0, 0.0, 25.0)
				for k in 120:
					var want: float = tr.heading(far.idx) + clampf((side * (far._hw + 9.0) - far.lat) * 0.06, -0.2, 0.2)
					far.step(tr, Car.Controls.new(clampf(wrapf(want - far.yaw, -PI, PI) * 2.0, -1.0, 1.0), 0.5), DT)
					if far.put_backs > 0:
						break
				outside += 1 if far.put_backs == 1 else 0
	t.check(ends >= 8 and led == ends, "%d of %d barriers' beginnings lead a car that comes along 2 m outside the edge back onto the road%s" % [led, ends, "" if said.is_empty() else " (" + ", ".join(said) + ")"])
	t.check(outside == ends, "9 m outside it passes behind and is put back (%d of %d)" % [outside, ends])


# ---- trees, rocks, houses

func _solids() -> void:
	t.section("trees, rocks and houses")
	var tries := 0
	var through := 0
	var stuck := 0
	var bounce := 0.0
	var boxes := 0
	var flown := 0
	var fly_ok := 0
	var loc := Collision.Loc.new()
	for tr in tracks:
		if tr.land == null:
			continue
		var land: Land = tr.land
		var n: int = land.round_.size() / 4
		var done := 0
		for m in range(0, n, maxi(1, n / 60)):
			var sx: float = land.round_[m * 4]
			var sz: float = land.round_[m * 4 + 1]
			var r: float = land.round_[m * 4 + 2]
			if done >= 4:
				break
			# the road beside it
			var near := -1
			var d2 := 80.0 * 80.0
			for i in range(0, tr.seg_count, 3):
				var q: float = (tr.px[i] - sx) * (tr.px[i] - sx) + (tr.pz[i] - sz) * (tr.pz[i] - sz)
				if q < d2:
					d2 = q
					near = i
			if near < 0:
				continue
			Collision.locate_near(tr, sx, sz, near, loc)
			var side: float = signf(loc.lat)
			if loc.t_raw < 0.0 or loc.t_raw > 1.0 or absf(loc.lat) > loc.hw + _room(tr, loc.idx, side) - 8.0 or (tr.fence_near[loc.idx] & (1 if side > 0.0 else 2)) != 0:
				continue
			var i := loc.idx
			var e: float = absf(loc.lat) - loc.hw
			done += 1
			for v: float in [12.0, 45.0, 90.0]:
				for off: float in [0.0, 0.6]:
					# from the road's side straight at its middle, or `off` of the way beside it
					var car := Car.new(tr, i)
					var yaw: float = atan2(loc.nx * side, loc.nz * side)
					var go: float = minf(e - 1.0, 9.0 + r)
					var x: float = sx - sin(yaw) * go + cos(yaw) * r * off
					var z: float = sz - cos(yaw) * go - sin(yaw) * r * off
					if not _clear(tr, x, z, 2.6):
						continue
					car.place(tr, i, {x = x, z = z, yaw = yaw, vx = sin(yaw) * v, vz = cos(yaw) * v, idx = i, laps = 0})
					tries += 1
					var inside := false
					var v1 := 0.0
					for k in 90:
						car.step(tr, Car.Controls.new(), DT)
						if car.put_back:
							break
						var dx: float = car.x - sx
						var dz: float = car.z - sz
						inside = inside or dx * dx + dz * dz < r * r
						v1 = maxf(v1, -(car.vx * sin(yaw) + car.vz * cos(yaw)))
					through += 1 if inside else 0
					bounce = maxf(bounce, v1 / v)
			# in the air above its height the car passes
			var hop := _car(tr, i, side, maxf(0.5, e - 9.0 - r), side * PI * 0.5, 30.0)
			if _clear(tr, hop.x, hop.z, 2.6):
				flown += 1
				hop.grounded = false
				hop.y = land.height(sx, sz) + land.round_[m * 4 + 3] + 2.0
				hop.vy = 3.0
				var hit := false
				for k in 24:
					hop.step(tr, Car.Controls.new(), DT)
					hit = hit or (hop.hit_wall and not hop.grounded and Vector2(hop.x - sx, hop.z - sz).length() < r + 3.0)
				fly_ok += 0 if hit else 1
		# the houses: from all round
		for m in mini(3, land.box.size() / 7):
			var o := m * 7
			var bx: float = land.box[o]
			var bz: float = land.box[o + 1]
			var near := 0
			var d2 := INF
			for i in range(0, tr.seg_count, 3):
				var q: float = (tr.px[i] - bx) * (tr.px[i] - bx) + (tr.pz[i] - bz) * (tr.pz[i] - bz)
				if q < d2:
					d2 = q
					near = i
			for a in 8:
				var yaw: float = a * TAU / 8.0
				var go: float = land.box[o + 2] + land.box[o + 3] + 6.0
				var x: float = bx - sin(yaw) * go
				var z: float = bz - cos(yaw) * go
				Collision.locate_near(tr, x, z, near, loc)
				if absf(loc.lat) > loc.hw + _room(tr, loc.idx, signf(loc.lat)) - 2.0 or absf(loc.lat) < loc.hw + 2.0 or not _clear(tr, x, z, 2.6):
					continue
				var car := Car.new(tr, loc.idx)
				car.place(tr, loc.idx, {x = x, z = z, yaw = yaw, vx = sin(yaw) * 60.0, vz = cos(yaw) * 60.0, idx = loc.idx, laps = 0})
				boxes += 1
				var inside := false
				for k in 60:
					car.step(tr, Car.Controls.new(), DT)
					if car.put_back:
						break
					var dx: float = car.x - bx
					var dz: float = car.z - bz
					var u: float = dx * land.box[o + 4] + dz * land.box[o + 5]
					var w: float = dx * land.box[o + 5] - dz * land.box[o + 4]
					inside = inside or (absf(u) < land.box[o + 2] and absf(w) < land.box[o + 3])
				through += 1 if inside else 0
	t.check(tries > 100 and through == 0 and bounce < 0.35, "%d times at a tree or rock at 12, 45 and 90 m/s and %d times at a house at 60: never into it; it throws back %d %% of the speed at most" % [tries, boxes, roundi(100.0 * bounce)])
	t.check(flown > 10 and fly_ok == flown, "a car flying higher than a tree passes over it (%d of %d)" % [fly_ok, flown])
	# two trees a car's width apart: in between, then back out
	var at := _spot(48.0, -0.2, 0.2)
	if at.is_empty():
		return
	var own := Tracks.build_def((at[0] as BuiltTrack).def)
	var i1: int = at[1]
	var s1: float = at[2]
	var mx: float = own.px[i1] + own.nx[i1] * s1 * (own.hw[i1] + 26.0)
	var mz: float = own.pz[i1] + own.nz[i1] * s1 * (own.hw[i1] + 26.0)
	own.land = _own_land(own.land, [[mx + own.tx[i1] * 1.2, mz + own.tz[i1] * 1.2, 0.4, 9.0], [mx - own.tx[i1] * 1.2, mz - own.tz[i1] * 1.2, 0.4, 9.0]])
	var car2 := _car(own, i1, s1, 15.0, s1 * PI * 0.5, 14.0)
	for k in 90:
		car2.step(own, Car.Controls.new(0.0, 1.0), DT)
	var held_at: float = absf(car2.lat) - car2._hw
	var stood: float = car2.speed
	for k in 150:
		car2.step(own, Car.Controls.new(0.0, -1.0), DT)
	stuck = 1 if absf(car2.lat) - car2._hw > held_at - 4.0 else 0
	t.check(held_at < 26.5 and stood < 1.5 and stuck == 0, "between two trees 2.4 m apart it stands (%.1f m out, %.1f m/s) and gets out backwards (%.1f m out)" % [held_at, stood, absf(car2.lat) - car2._hw])


## `src` with only these round solids [x, z, radius, height].
static func _own_land(src: Land, rounds: Array) -> Land:
	var l := Land.new()
	for k: String in ["x0", "z0", "step", "nx", "nz", "h"]:
		l.set(k, src.get(k))
	l.set_solids(rounds, [])
	return l


# ---- the clock

func _penalty() -> void:
	t.section("off the road costs time")
	var tr: BuiltTrack = tracks[0]
	var car := Car.new(tr)
	var race := RaceState.new(tr)
	# (the rule itself, with the car's flags set by hand)
	var go := func(n: int, off: bool, ground: bool) -> void:
		for k in n:
			car.off_road = off
			car.grounded = ground
			race.update(car, DT)
	go.call(60, false, true)
	var a: float = race.penalty
	go.call(18, true, true) # 0.3 s
	var b: float = race.penalty
	go.call(60, true, true)
	var c: float = race.penalty
	var trips: int = race.penalties
	t.check(a == 0.0 and b < 1e-6 and absf(c - 1.0) < 1e-6 and trips == 1 and absf(race.time - (138.0 * DT + c)) < 1e-6,
		"the first %.1f s of a trip are free, then a second costs a second, on the clock at once (+%.2f after 1.3 s)" % [RaceState.OFF_FREE, c])
	go.call(60, false, false) # a jump out there: nothing, and the trip isn't over
	var d: float = race.penalty
	go.call(30, true, true)
	var e: float = race.penalty
	go.call(1, false, true) # a wheel on the road: over
	go.call(17, true, true)
	var f: float = race.penalty
	go.call(31, true, true)
	t.check(d == c and absf(e - c - 0.5) < 1e-6 and race.penalties == 2 and f == e and absf(race.penalty - e - 0.5) < 1e-6,
		"in the air it doesn't count (and landing out there costs at once); back on the road a new trip has its own free start")
	race.finished = true
	go.call(60, true, true)
	t.check(absf(race.penalty - e - 0.5) < 1e-6, "nothing after the finish")
	# the car's own word for it: all of its outline beyond the edge, on the ground
	var i := 0
	var side := 1.0
	for k in range(30, tr.count - 30):
		if tr.fence_near[k] == 0 and _room(tr, k, 1.0) > 20.0 and absf(wrapf(tr.heading(k + 6) - tr.heading(k), -PI, PI)) < 0.05:
			i = k
			break
	var sp := Cars.spec("racer")
	var said: PackedStringArray = []
	var ok := true
	for test: Array in [[0.0, sp.radius - 0.15, false], [0.0, sp.radius + 0.15, true], [PI * 0.5, sp.half_length - 0.2, false], [PI * 0.5, sp.half_length + 0.2, true], [0.0, -1.0, false]]:
		var q := _car(tr, i, side, test[1], test[0], 0.0)
		q.step(tr, Car.Controls.new(0.0, 0.0, true), DT)
		ok = ok and q.off_road == test[2]
		said.append("%.2f m out, turned %d°: %s" % [test[1], roundi(rad_to_deg(test[0])), "off" if q.off_road else "on"])
	t.check(ok, "a car with a corner over the road is on it (%s)" % "; ".join(said))
	var fly := _car(tr, i, side, 8.0, 0.0, 20.0)
	fly.grounded = false
	fly.y += 3.0
	fly.step(tr, Car.Controls.new(), DT)
	t.check(not fly.off_road and not fly.grounded, "in the air it is not off the road")
	# the style score: the run is no longer clean, no points lost, nothing scores out there
	var sc := ScoreState.new(tr)
	var r2 := RaceState.new(tr)
	var q2 := _car(tr, i, side, 8.0, 0.0, 20.0)
	var events: Array = []
	r2.update(q2, 0.0) # (the gates before that place)
	sc.update(q2, r2, DT)
	for k in 60:
		q2.step(tr, Car.Controls.new(0.0, 0.5), DT)
		r2.update(q2, DT)
		events.append_array(sc.update(q2, r2, DT))
	var kinds := events.map(func(ev: Dictionary) -> String: return ev.kind)
	t.check(kinds.count("off") == 1 and sc.counts.off == 1 and not (1 in events.map(func(ev: Dictionary) -> int: return signi(int(ev.points)))) and r2.penalty > 0.3,
		"the style score says it once a trip (%s) and nothing scores out there" % [kinds])


# ---- the cones

func _cones() -> void:
	t.section("cones at sharp corners")
	var ok := true
	var total := 0
	var said: PackedStringArray = []
	var rows := 0
	for tr in tracks:
		var cones := Cones.new(tr)
		total += cones.count()
		var run := 0
		for k in cones.count():
			var i: int = cones.sample[k]
			var side: float = cones.side[k]
			var lat: float = (cones.x[k] - tr.px[i]) * tr.nx[i] + (cones.z[k] - tr.pz[i]) * tr.nz[i]
			var a: int = tr.wrap(i - 12)
			var b: int = tr.wrap(i + 12)
			var turn: float = wrapf(tr.heading(b) - tr.heading(a), -PI, PI) # + = to the left
			var fine: bool = absf(absf(lat) - tr.hw[i] - Cones.EDGE) < 0.02 and signf(lat) == side and tr.surface[i] != Surfaces.ASPHALT and \
				(tr.fence_near[i] & (1 if side > 0.0 else 2)) == 0 and signf(turn) == side and absf(turn) > 0.3
			if not fine:
				ok = false
				said.append("%s %d: lat %.2f, turn %.0f°" % [tr.id, i, lat, rad_to_deg(turn)])
			if k == 0 or absi(i - cones.sample[k - 1]) > 4 or side != cones.side[k - 1]:
				ok = ok and (k == 0 or run <= Cones.MANY)
				run = 0
				rows += 1
			run += 1
	t.check(ok and total > 60 and total < 600 and float(total) / rows <= Cones.MANY and float(total) / rows >= 3.0,
		"%d cones in %d corners of the %d tracks: on the inside, %.1f m beyond the edge, on loose ground, none by a barrier%s" % [total, rows, tracks.size(), Cones.EDGE, "" if said.is_empty() else "; " + ", ".join(said.slice(0, 6))])
	t.check(Cones.new(Tracks.build("rookie-oval")).count() == 0, "none on the asphalt tracks")
	for tr in tracks:
		var cones := Cones.new(tr)
		if cones.count() == 0:
			continue
		var k0: int = cones.count() / 2
		var si: int = cones.sample[k0]
		var car := Car.new(tr, si)
		car.place(tr, si, {x = cones.x[k0], z = cones.z[k0], yaw = tr.heading(si), vx = 0.0, vz = 0.0, idx = si, laps = 0})
		var first := cones.hit(car)
		var again := cones.hit(car)
		var was_down: bool = cones.down[k0] == 1
		cones.reset()
		t.check(k0 in first and again.is_empty() and was_down and not (1 in cones.down), "%s: a car on a cone knocks it over once; reset() stands every cone up again" % tr.id)
		break


# ---- replays

## A run that leaves the road twice, is put back and pays for it: recorded, packed, read back.
func _replay() -> void:
	t.section("replays of runs off the road")
	var tr: BuiltTrack = null
	for x in tracks:
		if tr == null and not x.closed:
			tr = x
	var car := Car.new(tr)
	var race := RaceState.new(tr)
	var rec := Replay.GhostRecorder.new()
	rec.reset()
	rec.add(0, car, true)
	var ap := Autopilot.medal(tr, 16.0, 1.0, true, Autopilot.DECEL, Cars.spec("racer"))
	var n := 0
	var at: Array[Vector3] = [Vector3(car.x, car.y, car.z)]
	var back_at := -1
	while not race.finished and n < 60 * 300:
		var c: Car.Controls = ap.drive(car)
		if race.time > 12.0 and car.put_backs < 1 or (race.time > 30.0 and race.time < 32.0):
			c.steer = 0.35
			c.throttle = 1.0
			c.nitro = 0.0
		car.step(tr, c, DT)
		race.update(car, DT)
		n += 1
		rec.add(n, car, race.finished)
		at.append(Vector3(car.x, car.y, car.z))
		if car.put_back and back_at < 0:
			back_at = n
	var pack: Variant = JSON.parse_string(JSON.stringify(Replay.pack_ghost(rec, {track = tr, laps = race.laps, time = race.finish_time, car = "racer", up = [], penalty = race.penalty})))
	var ghost: Dictionary = Replay.unpack_ghost(pack, tr, race.laps, "racer")
	t.check(race.finished and car.put_backs >= 1 and race.penalty > 0.5 and absf(race.finish_time - (n * DT + race.penalty)) < 0.02,
		"%s: finished in %.2f s, %.2f of it for being off the road, put back %d times" % [tr.id, race.finish_time, race.penalty, car.put_backs])
	if not t.check(not ghost.is_empty() and int(ghost.end) == n, "its ghost is read back, %d steps" % n):
		return
	var player := Replay.GhostPlayer.new(ghost)
	var worst := 0.0
	for k in range(0, n, 7):
		player.pose(k)
		worst = maxf(worst, Vector2(player.car.x - at[k].x, player.car.z - at[k].z).length())
	# the jump back is a cut: half a step before it the ghost is still out there
	player.pose(back_at - 0.5)
	var before := Vector2(player.car.x - at[back_at - 1].x, player.car.z - at[back_at - 1].z).length()
	player.pose(back_at)
	var after := Vector2(player.car.x - at[back_at].x, player.car.z - at[back_at].z).length()
	t.check(worst < 0.6 and before < 1.5 and after < 0.3, "it drives the same way (%.2f m off at most) and is put back in one go (%.2f and %.2f m off round it)" % [worst, before, after])


# ---- the native library

## The same wild drives in GDScript and in FleetSim (native/): bit for bit.
func _native() -> void:
	t.section("the native library off the road")
	if not Trainer.native_available():
		t.check(true, "FleetSim not loaded: only the GDScript simulation is checked")
		return
	const STEPS := 600
	const FIELDS := 14
	var n := {drives = 0, off = 0, back = 0, wall = 0, air = 0}
	var first := ""
	var k := 0
	for tr in tracks:
		for id: String in [Cars.ids()[k % Cars.ids().size()], Cars.ids()[(k + 4) % Cars.ids().size()]]:
			var spec := Cars.spec(id)
			var fs: Object = ClassDB.instantiate("FleetSim")
			fs.call("set_spec", Trainer.spec_data(spec))
			fs.call("set_track", Trainer.track_data(tr, 1, spec))
			var rng := RandomNumberGenerator.new()
			rng.seed = 100 + k
			k += 1
			for r in 6:
				var i := rng.randi_range(0, tr.seg_count - 1)
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var a: float = atan2(tr.tx[i], tr.tz[i]) + rng.randf_range(-1.0, 1.0)
				var v := rng.randf_range(5.0, 85.0)
				var lat: float = side * (tr.hw[i] + rng.randf_range(-6.0, maxf(0.0, _room(tr, i, side) - 2.0)))
				var from := PackedFloat64Array([tr.px[i] + tr.nx[i] * lat, tr.pz[i] + tr.nz[i] * lat, a, sin(a) * v, cos(a) * v, i])
				var car := Car.new(tr, i, spec)
				car.place(tr, i, {x = from[0], z = from[1], yaw = a, vx = from[3], vz = from[4], idx = i, laps = 0})
				var tape := PackedFloat64Array()
				var want := PackedFloat64Array()
				var c := Car.Controls.new()
				for s in STEPS:
					if s % 40 == 0:
						c.steer = rng.randf_range(-0.6, 0.6)
						c.throttle = 1.0 if rng.randf() < 0.8 else rng.randf_range(-1.0, 0.5)
						c.handbrake = rng.randf() < 0.08
						c.nitro = 1.0 if rng.randf() < 0.2 else 0.0
					tape.append_array([c.steer, c.throttle, 1.0 if c.handbrake else 0.0, c.nitro])
					car.step(tr, c, DT)
					want.append_array([car.x, car.y, car.z, car.yaw, car.vx, car.vz, car.speed, car.yaw_rate, car.prog, car.slip, car.lat, car.vy, car.put_backs, car.wall_hits])
					n.off += 1 if car.off_road else 0
					n.back += 1 if car.put_back else 0
					n.wall += 1 if car.hit_wall else 0
					n.air += 0 if car.grounded else 1
				var got: PackedFloat64Array = fs.call("debug_drive", i, tape, DT, from)
				n.drives += 1
				if got != want and first == "":
					var q := 0
					while q < mini(got.size(), want.size()) and got[q] == want[q]:
						q += 1
					first = "%s %s sample %d: step %d field %d" % [tr.id, id, i, q / FIELDS, q % FIELDS]
	t.check(first == "" and n.drives > 100 and n.off > 10000 and n.back > 50 and n.wall > 3000 and n.air > 300,
		"%d wild drives of %d steps: %d steps off the road, %d in the air, %d against something, put back %d times: every number the same%s" % [
			n.drives, STEPS, n.off, n.air, n.wall, n.back, "" if first == "" else "; first difference " + first])


# ---- a save file from v8.1

## Money, cars, upgrades and open tracks stay; the times, ghosts and medals of the tracks laid out anew start empty
## and their medals pay again.
func _old_save() -> void:
	t.section("a save file from 8.1.0")
	var p := "user://test_offroad.json"
	var copy := "user://test_offroad.before-8.json"
	var gone := func() -> void:
		for f: String in [p, copy]:
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	gone.call()
	var pv: int = Car.PHYSICS_VERSION
	var records := {}
	var ghosts := {}
	var paid := {}
	var fresh := {}
	var tops := {}
	for id: String in Tracks.ids():
		var tr := Tracks.build(id)
		var sig: String = "81:81" if tr.has_surfaces() else Tracks.signature(id)
		records[id] = {racer = {time = 100.0, splits = [], physics = pv, sig = sig}}
		ghosts[id] = {racer = {format = 3, sig = sig, physics = pv}}
		tops[id] = {sig = sig, physics = pv, laps = [{time = 50.0, car = "racer", up = [], date = ""}], sectors = [[], [], []]}
		paid[id] = {racer = ["bronze", "silver"]}
		if Tracks.rebuilt(id) and not tr.has_surfaces():
			fresh[id] = sig
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(JSON.stringify({version = 5, records = records, ghosts = ghosts, tops = tops, tops_seeded = true, career = {money = 4321, points = 700, cars = ["racer", "dune", "apex"], paid = paid, fresh = fresh,
		tracks_open = Array(Tracks.ids()), tracks_known = Tracks.ids().size(), upgrades = {dune = [3, 2, 0, 0, 1]}}}))
	f.close()
	SaveData.use_file(p)
	var keeps: bool = SaveData.get_money() == 4321 and SaveData.get_points() == 700 and SaveData.owns_car("dune") and SaveData.owns_car("apex") and SaveData.get_upgrades("dune")[0] == 3
	var empty := true
	var others := true
	for id: String in Tracks.ids():
		keeps = keeps and Unlocks.is_open(id)
		var none: bool = SaveData.get_record(id).is_empty() and SaveData.load_ghost(id) == null and SaveData.paid_rewards(id, "racer").is_empty() and (SaveData.get_tops(id).laps as Array).is_empty()
		if Tracks.build(id).has_surfaces():
			empty = empty and none and float(SaveData.get_archived("records", id, "racer")["81:81"].time) == 100.0
		else:
			others = others and SaveData.get_record(id).time == 100.0 and SaveData.paid_rewards(id, "racer").size() == 2 and (SaveData.get_tops(id).laps as Array).size() == 1
	t.check(keeps, "money, points, cars, upgrades and open tracks stay")
	t.check(empty, "the eleven tracks start empty: no time, no ghost, no top 10, medals that pay again (the old times are in the archive)")
	t.check(others, "the twelve others keep theirs")
	SaveData.use_file(SaveData.DEFAULT_PATH)
	gone.call()
