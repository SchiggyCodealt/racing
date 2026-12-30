extends SceneTree
## drive.gd (v8.2): does a car get round? The medal autopilot over a small grid of settings on drafts of tracks:
##   godot --headless --path . --script res://tools/land/drive.gd [-- track=a,b cars=thunder,quadra json=/tmp/draft.json noland=1 jobs=2 lat=14,16,20,26 look=0.55,0.75,1 why=1]
## Prints per track and car the best race time (all laps), its average speed, how far it got off the road (m beyond the edge
## of the road, the car's middle) and where, and where it flew outside the jumps (m from the line, s in the air). why=1: one
## line per run too, with every trip off the road (from m, at km/h, how far) and where the run ended.

var _lats := PackedFloat64Array([14.0, 16.0, 20.0, 26.0])
var _looks := PackedFloat64Array([0.55, 0.75, 1.0])

var _jobs: Array[Callable] = []
var _next := 0
var _why := false
var _lines: Dictionary = {}
var _mutex := Mutex.new()


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var only := String(o.get("track", "")).split(",", false)
	var cars := String(o.get("cars", "thunder,quadra")).split(",")
	_why = o.has("why")
	if o.has("lat"):
		_lats = PackedFloat64Array(Array(String(o.lat).split_floats(",")))
	if o.has("look"):
		_looks = PackedFloat64Array(Array(String(o.look).split_floats(",")))
	var k := 0
	for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(String(o.get("json", "res://data/tracks.json")))):
		if d.get("site", "") in ["", "monaco"] or (not only.is_empty() and not only.has(String(d.id))):
			continue
		if o.has("noland"):
			d.site = ""
		var t := TrackBuilder.build_track(d)
		for c in cars:
			_jobs.append(_race.bind(t, c, k))
			k += 1
	var pool: Array[Thread] = []
	for i in int(o.get("jobs", "2")):
		var th := Thread.new()
		th.start(_work)
		pool.append(th)
	for th in pool:
		th.wait_to_finish()
	quit()


func _work() -> void:
	while true:
		_mutex.lock()
		var j := _next
		_next += 1
		_mutex.unlock()
		if j >= _jobs.size():
			return
		_jobs[j].call()


func _race(t: BuiltTrack, car_id: String, slot: int) -> void:
	var best := {}
	var done := 0
	var clean := 0
	for lk in _looks:
		for al in _lats:
			var r := _run(t, al, lk, car_id, INF if best.is_empty() or _why else best.time)
			if _why:
				print("  %s %s lat %.0f look %.2f: %s %.1f s, ended at %.0f; %s" % [t.id, car_id, al, lk, "finished" if r.finished else "NOT FINISHED", r.time, r.end, r.trips])
			if not r.finished:
				continue
			done += 1
			if r.off < 0.0:
				clean += 1
			if best.is_empty() or r.time < best.time:
				best = r
	var s := "%-16s %-8s " % [t.id, car_id]
	if best.is_empty():
		s += "NO RUN FINISHED"
	else:
		s += "%7.2f s  %3.0f km/h  finished %d/%d, clean %d  off %+.1f m at %.0f  walls %d  flights %s" % [best.time, t.race_length() / best.time * 3.6, done, _lats.size() * _looks.size(), clean,
			best.off, best.off_at, best.wall, best.air]
	_mutex.lock()
	print(s)
	_lines[slot] = s
	_mutex.unlock()


static func _run(t: BuiltTrack, a_lat: float, k: float, car_id: String, limit: float) -> Dictionary:
	var car := Car.new(t, -1, Cars.spec(car_id))
	var race := RaceState.new(t)
	var pilot := Autopilot.medal(t, a_lat, k, true, Autopilot.DECEL, car.spec)
	var score := ScoreState.new(t, true)
	var steps := 0
	var best := car.prog
	var gained := 0
	var off := -INF
	var off_at := 0.0
	var wall := 0
	var air := ""
	var up := 0
	var up_at := 0
	var trips := ""
	var out := 0.0
	while not race.finished and steps < 60 * 900 and race.time < limit * 1.15 and steps - gained <= 240:
		car.step(t, pilot.drive(car), 1.0 / 60.0)
		race.update(car, 1.0 / 60.0)
		score.update(car, race, 1.0 / 60.0)
		steps += 1
		var i := t.wrap(car.idx)
		var d := absf((car.x - t.px[i]) * t.nx[i] + (car.z - t.pz[i]) * t.nz[i]) - t.hw[i]
		if d > off:
			off = d
			off_at = i * t.seg_len
		if d > 0.0:
			if out == 0.0:
				trips += "%.0f m at %.0f km/h" % [i * t.seg_len, car.speed * 3.6]
			out = maxf(out, d)
		elif out > 0.0:
			trips += " (%.1f), " % out
			out = 0.0
		if car.hit_wall:
			wall += 1
		if not car.grounded:
			if up == 0:
				up_at = i
			up += 1
		else:
			if up > 8:
				var jump := false
				for q in t.kickers:
					jump = jump or posmod(up_at - int(q.foot), t.count) < posmod(int(q.land) - int(q.foot), t.count) + 60
				if not jump and air.length() < 90:
					air += "%.0f:%.1f " % [up_at * t.seg_len, up / 60.0]
			up = 0
		if car.prog > best + 3.0:
			best = car.prog
			gained = steps
	return {trips = trips, end = t.wrap(car.idx) * t.seg_len, finished = race.finished, time = race.finish_time if race.finished else race.time, off = off, off_at = off_at, wall = wall, air = air}
