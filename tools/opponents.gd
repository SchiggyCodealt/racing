extends SceneTree
## opponents.gd: makes the AI opponents of Race the AI (v6.5.0) and writes
## data/opponents/<car>.json (read by sim/opponents.gd).
## ------------------------------------------------------------------
##   godot --headless --path . --script res://tools/opponents.gd -- --train [options]
##       train a network from nothing for every track with every car: FleetSim, 80 cars, walls
##       that cost points (ai/trainer.gd's defaults), two laps a run on a circuit raced over several
##       (RUN_LAPS: the second one arrives at the first corner at full speed), a fixed seed per
##       track and car. From --gens on, every --every generations the best network so far drives a
##       whole race the way the game runs the opponent (ai/opponent_race.gd); training stops once
##       that race beats the gold medal, its walls counted (cost_of), and at --max-gens in any case,
##       and the best race's network is kept. A retrained track loses its levels: --tune it, then
##       run the levels again.
##   godot --headless --path . --script res://tools/opponents.gd -- --tune [options]
##       (v6.25) train every stored network on. (v7.5.0) The networks of all the cars on that track
##       and mutated copies of them start the run (crowd(): what one car's network has learned about
##       a corner helps the others; same seed as --train); every --every generations the best network
##       drives a whole race, and the run stops when --patience generations went by without a race
##       PATIENCE_GAIN better than the best so far (and at --tune-gens more generations in any case).
##       Every car drives flat out and then again held to the speed caps of
##       SLOW_LEVELS: a network that only ever drove flat out leans on the inside walls when a level's
##       cap makes it slower than it learned to steer for (--flat-out leaves these runs out, a third of
##       the work: for the first passes). The network with the best race is kept, its walls counted,
##       those in the slower levels' races too (cost_of; the stored one when nothing beat it). A tuned
##       track loses its levels: run the levels again (--missing).
##   godot --headless --path . --script res://tools/opponents.gd -- [options]
##       the levels: from Elite down to Rookie, a speed cap is searched so the race takes
##       Opponents.LEVELS pace × the car's author time, and at least Opponents.MIN_GAP × the level
##       above (within TOLERANCE); a level the network flat out doesn't beat has no cap. (v7.5.0)
##       A cap at which the car touches a wall is moved a little when it doesn't there. Each
##       level's cap, measured finish time and seconds against walls (v8.2: and off the road) are stored,
##       each track as soon as it is done: a run that was stopped goes on with --missing.
##   ... -- --check     re-run every stored level's race and compare the times (writes nothing;
##                      exits 1 on a difference)
## Options: --cars=a,b  --tracks=a,b (only these), --threads=N (FleetSim threads when training,
##          race threads otherwise; default 3), --gens=80 --every=20 --max-gens=300, --retrain
##          (train tracks that already have a network for the current version of the track),
##          --tune-gens=240 --patience=80 --flat-out (--tune), --pass=N (--tune: skip what has been through N
##          passes, so a stopped one goes on where it was), --from=<folder> (--tune: the other cars'
##          networks come from the files there, a copy made before the pass, so the order the cars are
##          tuned in makes no difference), --share=k/n (--train and --tune: every n-th job from the
##          k-th on, 1/n .. n/n: n processes side by side, one --threads=1 each, share the work),
##          --walls-cost=N (--train and --tune: walls count N times as much, for a corner a car keeps
##          crashing in because it is quicker everywhere else: Le Mans' Mulsanne corner took 4),
##          --missing (the levels: only the tracks whose networks have none, after --train or --tune)
## Every run drives the AI's car (v6.25: Opponents.spec, the car with Opponents.UPGRADES).
## Re-run after changing the physics, a car, the sensors, the network or a track (a track whose
## signature changed has no opponents until it is trained again: --train --tracks=<id>, then
## the levels with --tracks=<id>), and after changing Opponents.LEVELS (the levels only).

const FORMAT: String = Opponents.FORMAT
const METHOD: String = "one network per track and car, trained on that track in the AI's car (every part at upgrade level 3; " + \
	"FleetSim, 80 cars, mutation 0.1, hidden 12, seed 1000 × (car index + 1) + track index) until the best network's whole race " + \
	"beats the gold medal, then trained on until many generations bring no race 0.3 % better; on tracks with walls (v7.5.0) from " + \
	"all nine cars' networks, two laps a run on circuits, and the walls cost points (each second against one 4 s, each m/s one takes " + \
	"0.2 s), those that leaned on walls at a slower level flat out and held to a Pro's and a Rookie's speed cap; each level drives it in that car with a speed cap set so the race takes the level's pace × the stock car's author time " + \
	"(at least 1.04 × the level above; no cap where the network is not faster); times measured with ai/opponent_race.gd (the " + \
	"game's AI ghost race)"
## A level's race is accepted within this share of its target time.
const TOLERANCE: float = 0.012
## (--tune) A race counts as better when it beats the best so far by this share.
const PATIENCE_GAIN: float = 0.003
## (v7.5.0) Laps a training run on a circuit raced over several laps.
const RUN_LAPS: int = 2
## (v7.5.0, --tune) The levels whose speed caps every car also trains at.
const SLOW_LEVELS: PackedStringArray = ["pro", "rookie"]

## (--walls-cost) How many times the usual walls cost in this run.
static var walls_times: float = 1.0

var _opt: Dictionary = {}
var _jobs: Array[Dictionary] = []
var _next: int = 0
var _t0: int = 0
var _results: Dictionary = {}
var _mutex: Mutex = Mutex.new()


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		_opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	walls_times = float(_opt.get("walls-cost", 1.0))
	var cars: PackedStringArray = String(_opt.cars).split(",") if _opt.has("cars") else Cars.ids()
	var tracks: PackedStringArray = String(_opt.tracks).split(",") if _opt.has("tracks") else Tracks.ids()
	for c: String in cars:
		if not Cars.has_car(c):
			printerr("unknown car ", c)
			quit(1)
			return
	for id: String in tracks:
		if Tracks.build(id) == null:
			printerr("unknown track ", id)
			quit(1)
			return
	var code: int = 0
	if _opt.has("tune"):
		code = _tune(cars, tracks)
	elif _opt.has("train"):
		code = _train(cars, tracks)
	else:
		code = _levels(cars, tracks, _opt.has("check"))
	quit(code)


# ---------------------------------------------------------------- the files

static func file_path(car_id: String, dir: String = Opponents.DATA_DIR) -> String:
	return "%s/%s.json" % [dir, car_id]


static func read_file(car_id: String, dir: String = Opponents.DATA_DIR) -> Dictionary:
	var p: String = file_path(car_id, dir)
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
	if v is Dictionary and (v as Dictionary).get("format") == FORMAT and (v as Dictionary).get("tracks") is Dictionary:
		return v
	return {format = FORMAT, car = car_id, tracks = {}}


## The file's text: the header, then one line per track in menu order (so a retrained track is a
## one-line change).
static func file_text(d: Dictionary) -> String:
	var lines: PackedStringArray = []
	lines.append("{")
	lines.append('"format": %s, "car": %s, "physics": %d, "upgrades": %s,' % [JSON.stringify(FORMAT), JSON.stringify(d.car), Car.PHYSICS_VERSION,
		JSON.stringify(Array(Opponents.UPGRADES))])
	lines.append('"generated": "by tools/opponents.gd: don\'t edit by hand; re-run it after changing the physics, a car, the sensors, the network or a track",')
	lines.append('"method": %s,' % JSON.stringify(METHOD))
	lines.append('"tracks": {')
	var ids: PackedStringArray = []
	for id: String in Tracks.ids():
		if (d.tracks as Dictionary).has(id):
			ids.append(id)
	for id: Variant in d.tracks:
		if not ids.has(str(id)):
			ids.append(str(id))
	for k in ids.size():
		lines.append("  %s: %s%s" % [JSON.stringify(ids[k]), JSON.stringify(d.tracks[ids[k]], "", true, false), "," if k < ids.size() - 1 else ""])
	lines.append("}}")
	return "\n".join(lines) + "\n"


## `forget`: the game's copy of the files read so far goes too (not from a thread while others race).
static func write_file(d: Dictionary, forget: bool = true) -> void:
	var f := FileAccess.open(file_path(d.car), FileAccess.WRITE)
	f.store_string(file_text(d))
	f.close()
	if forget:
		Opponents.reload()


static func _ms(t: float) -> float:
	return JsMath.round(t * 1000.0) / 1000.0


## A cap to 0.01 m/s as the number the file's text reads back as (k / 100.0 is the double nearest
## to k/100, as parsing "25.9" is; snappedf's 25.900000000000002 would not survive the file and
## the race would drive another line).
static func _cap(v: float) -> float:
	return roundi(v * 100.0) / 100.0


static func _fmt(t: float) -> String:
	return RaceState.format_time(t)


# ---------------------------------------------------------------- training

## The tracks and cars to train or tune, the longest races first; with --share=k/n every n-th from the
## k-th on (n processes with their own k share the work evenly).
func _share(cars: PackedStringArray, track_ids: PackedStringArray) -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	for id: String in track_ids:
		var t: BuiltTrack = Tracks.build(id)
		for car_id: String in cars:
			jobs.append({track = id, car = car_id, km = TrackBuilder.race_length(t, run_laps(t))})
	jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.km > b.km or (a.km == b.km and a.track + a.car < b.track + b.car))
	var kn: PackedStringArray = String(_opt.get("share", "1/1")).split("/")
	var out: Array[Dictionary] = []
	for i in range(int(kn[0]) - 1, jobs.size(), int(kn[1])):
		out.append(jobs[i])
	return out


## Laps of a training run on track `t`.
static func run_laps(t: BuiltTrack) -> int:
	return mini(RUN_LAPS, t.laps) if t.closed else 1


## (v7.5.0) What a race (OpponentRace.run's result) counts as: its time and what its walls cost, in seconds,
## with what the walls cost in the slower levels' races (trial()).
static func cost_of(r: Dictionary) -> float:
	return r.time + wall_cost(r) + float(r.get("slow_cost", 0.0)) if r.finished else INF


## The speed caps a race of the levels below Elite takes, estimated from the flat-out race `r` (with its trace):
## {level: cap}, INF where it is too slow to need one.
static func slow_caps(t: BuiltTrack, car_id: String, r: Dictionary) -> Dictionary:
	var author: float = float(Medals.medal_times(t, car_id).author)
	var out: Dictionary = {}
	for id: String in Opponents.ids():
		var target: float = float(Opponents.level(id).pace) * author
		if id != "elite":
			out[id] = _cap(_solve_cap(r.speeds, target, r.top)) if r.time < target * (1.0 - TOLERANCE) else INF
	return out


## `net`'s whole race flat out and what walls and (v8.2) the red seconds off the road cost it in the races at `caps`:
## OpponentRace.run's result with slow_cost (s; INF when one doesn't finish), slow_walls (s against a wall in them) and slow_off.
static func trial(net: NeuralNetwork, t: BuiltTrack, car_id: String, caps: Dictionary) -> Dictionary:
	var r: Dictionary = OpponentRace.run(net, t, car_id)
	r.slow_cost = 0.0
	r.slow_walls = 0.0
	r.slow_off = 0.0
	for id: String in caps:
		if caps[id] < INF and r.finished:
			var s: Dictionary = OpponentRace.run(net, t, car_id, caps[id])
			r.slow_cost += wall_cost(s) + s.off if s.finished else INF
			r.slow_off += s.off
			r.slow_walls += s.wall_steps / 60.0
	return r


static func wall_cost(r: Dictionary) -> float:
	return walls_times * Trainer.wall_seconds(r.wall_steps, r.wall_speed)


## Put one entry into the car's file, read again just before: other processes may have stored theirs.
static func store(car_id: String, track_id: String, e: Dictionary, forget: bool = true) -> void:
	var d: Dictionary = read_file(car_id)
	d.tracks[track_id] = e
	write_file(d, forget)


## The trainer of both steps: in the AI's car, no nitro, walls that cost points. `more`: how it starts.
static func trainer_for(t: BuiltTrack, car_id: String, threads: int, more: Dictionary) -> Trainer:
	var opts: Dictionary = {tracks = [t], population_size = 80, mutation_rate = 0.1, hidden = [12], laps = run_laps(t), walls = "ride", nitro = false,
		car_id = car_id, native = true, threads = threads, spec = Opponents.spec(car_id),
		wall_second = walls_times * Trainer.DEFAULT_TRAINING.wall_second, wall_hit = walls_times * Trainer.DEFAULT_TRAINING.wall_hit}
	opts.merge(more, true)
	return Trainer.new(opts)


## The network file an entry keeps: the trainer's export without its chart.
static func kept_file(f: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: String in ["format", "version", "sensorVersion", "inputs", "car", "generation", "fitness", "trainedOn", "settings", "bestTimes", "network"]:
		if f.has(k):
			out[k] = f[k]
	return out


## A race for the log: its time and, if it touched walls, the seconds against them and the m/s they took.
static func _race_text(r: Dictionary) -> String:
	if not r.finished:
		return "dnf"
	return _fmt(r.time) + (" (walls %.1f s, %.0f m/s)" % [r.wall_steps / 60.0, r.wall_speed] if r.wall_steps > 0 else "") + \
		(" (off the road %.1f s)" % r.off if r.off > 0.0 else "") + \
		(" (slower %.1f s)" % r.slow_walls if float(r.get("slow_walls", 0.0)) > 0.0 else "") + \
		(" (slower off %.1f s)" % r.slow_off if float(r.get("slow_off", 0.0)) > 0.0 else "")


func _train(cars: PackedStringArray, track_ids: PackedStringArray) -> int:
	var threads: int = int(_opt.get("threads", 3))
	var gens: int = int(_opt.get("gens", 80))
	var every: int = int(_opt.get("every", 20))
	var max_gens: int = int(_opt.get("max-gens", 300))
	var t_all: int = Time.get_ticks_msec()
	for j: Dictionary in _share(cars, track_ids):
		var t: BuiltTrack = Tracks.build(j.track)
		var old: Variant = (read_file(j.car).tracks as Dictionary).get(j.track)
		if old is Dictionary and JsMath.same(old.get("sig"), t.signature()) and not _opt.has("retrain"):
			print("%s %s: trained already (generation %s), skipped" % [j.car, j.track, str(old.get("generation"))])
			continue
		var e: Dictionary = train_one(t, j.car, gens, every, max_gens, threads)
		if e.is_empty():
			print("%s %s: NO network finished a race" % [j.car, j.track])
			continue
		store(j.car, j.track, e)
	print("training done in %.0f s" % ((Time.get_ticks_msec() - t_all) / 1000.0))
	return 0


## The seed of a track and car's training (the same run every time).
static func seed_of(car_id: String, track_id: String) -> int:
	return 1000 * (Cars.ids().find(car_id) + 1) + Tracks.ids().find(track_id)


## Train track `t`'s network with car `car_id`; the entry for the file, or {} when no network
## finished a race.
static func train_one(t: BuiltTrack, car_id: String, gens: int, every: int, max_gens: int, threads: int) -> Dictionary:
	var seed: int = seed_of(car_id, t.id)
	NeuralNetwork.rng.seed = seed
	var trainer: Trainer = trainer_for(t, car_id, threads, {})
	var medals: Dictionary = Medals.medal_times(t, car_id)
	var gold: float = float(medals.get("gold", INF))
	var t0: int = Time.get_ticks_msec()
	var best: Dictionary = {}
	var evaluated: float = -INF
	var next_check: int = gens
	var line: PackedStringArray = []
	while true:
		while trainer.generation < next_check:
			trainer.step_many(1200)
		if trainer.best_fitness > evaluated:
			evaluated = trainer.best_fitness
			var file: Dictionary = trainer.export_best()
			var r: Dictionary = OpponentRace.run(Trainer.parse_network_file(file).net, t, car_id)
			line.append("gen %d %s" % [trainer.generation, _race_text(r)])
			if r.finished and (best.is_empty() or cost_of(r) < best.cost):
				best = {cost = cost_of(r), race = r, file = file, gen = trainer.generation}
		if trainer.generation >= max_gens or (not best.is_empty() and best.cost <= gold):
			break
		next_check += every
	var secs: float = (Time.get_ticks_msec() - t0) / 1000.0
	print("%-8s %-16s %s | kept %s (gold %s, author %s) in %.0f s, %s" % [car_id, t.id, ", ".join(line),
		_race_text(best.race) if not best.is_empty() else "none", _fmt(gold), _fmt(float(medals.get("author", INF))), secs,
		"native" if trainer.is_native() else "GDSCRIPT"])
	if best.is_empty():
		return {}
	return {sig = t.signature(), laps = t.laps if t.closed else 1, seed = seed, generation = best.gen, trainSeconds = roundi(secs),
		network = kept_file(best.file), levels = {}}


# ---------------------------------------------------------------- tuning (v6.25)

func _tune(cars: PackedStringArray, track_ids: PackedStringArray) -> int:
	var threads: int = int(_opt.get("threads", 3))
	var every: int = int(_opt.get("every", 20))
	var more: int = int(_opt.get("tune-gens", 240))
	var patience: int = int(_opt.get("patience", 80))
	var pass_no: int = int(_opt.get("pass", 0))
	var from: String = String(_opt.get("from", Opponents.DATA_DIR))
	var t_all: int = Time.get_ticks_msec()
	for j: Dictionary in _share(cars, track_ids):
		var t: BuiltTrack = Tracks.build(j.track)
		var old: Variant = (read_file(j.car).tracks as Dictionary).get(j.track)
		if not (old is Dictionary) or not JsMath.same(old.get("sig"), t.signature()):
			print("%s %s: no network for this version of the track (run --train)" % [j.car, j.track])
			continue
		var done: int = int(((old as Dictionary).get("tuned", {}) as Dictionary).get("pass", 0))
		if pass_no > 0 and done >= pass_no:
			print("%s %s: been through pass %d already, skipped" % [j.car, j.track, done])
			continue
		var others: Array[NeuralNetwork] = []
		for c: String in Cars.ids():
			var o: Variant = (read_file(c, from).tracks as Dictionary).get(j.track) if c != j.car else null
			if o is Dictionary and JsMath.same(o.get("sig"), t.signature()):
				others.append(Trainer.parse_network_file(o.network).net)
		var e: Dictionary = tune_one(t, j.car, old, others, every, more, patience, threads, not _opt.has("flat-out"))
		if pass_no > 0:
			e.tuned.pass = pass_no
		store(j.car, j.track, e)
	print("tuning done in %.0f s" % ((Time.get_ticks_msec() - t_all) / 1000.0))
	return 0


## (v7.5.0) The population a tuning run starts with: `own` network, the `others` and `size` - that many
## mutated copies of them (twice as many of its own as of any other).
static func crowd(own: NeuralNetwork, others: Array[NeuralNetwork], size: int, mutation_rate: float) -> Population:
	var parents: Array[NeuralNetwork] = [own, own]
	parents.append_array(others)
	var pop := Population.new({sizes = own.sizes, mutation_rate = mutation_rate, silent_outputs = PackedInt32Array([Sensors.NITRO_OUTPUT])})
	for k in size:
		var turn: int = k / parents.size()
		var net: NeuralNetwork = parents[k % parents.size()].clone()
		if turn > 0 or k == 1:
			net.mutate(mutation_rate if turn % 2 == 1 else mutation_rate * 2.0)
		pop.genomes.append(Population.Genome.new(net))
	return pop


## Train track `t`'s stored network (`old`, the file's entry) on with the `others`' help, with `slow` also at the
## slower levels' speed caps; the new entry (the old network when nothing beat its race; its levels cleared
## either way).
static func tune_one(t: BuiltTrack, car_id: String, old: Dictionary, others: Array[NeuralNetwork], every: int, more: int, patience: int,
		threads: int, slow: bool) -> Dictionary:
	NeuralNetwork.rng.seed = seed_of(car_id, t.id)
	var parsed: Dictionary = Trainer.parse_network_file(old.network)
	var caps: Dictionary = {}
	if slow:
		var flat: Dictionary = OpponentRace.run(parsed.net, t, car_id, INF, OpponentRace.MAX_TIME, true)
		if flat.finished:
			caps = slow_caps(t, car_id, flat)
	var runs: Array = [t]
	var run_caps: Array = [INF]
	for id: String in SLOW_LEVELS:
		if caps.get(id, INF) < INF:
			runs.append(t)
			run_caps.append(caps[id])
	var first: Dictionary = trial(parsed.net, t, car_id, caps)
	var meta: Dictionary = (old.network as Dictionary).duplicate()
	meta.erase("fitness") # (scored by itself: the first generation decides)
	var trainer: Trainer = trainer_for(t, car_id, threads, {tracks = runs, speed_caps = run_caps,
		population = crowd(parsed.net, others, 80, 0.1), seed_meta = meta})
	var g0: int = trainer.generation
	var t0: int = Time.get_ticks_msec()
	var best: Dictionary = {cost = cost_of(first), race = first, file = {}, gen = g0}
	var line: PackedStringArray = ["start %s" % _race_text(first)]
	var last_gain: int = g0
	var evaluated: float = -INF
	var next_check: int = g0 + every
	while true:
		while trainer.generation < next_check:
			trainer.step_many(1200)
		if trainer.best_fitness > evaluated:
			evaluated = trainer.best_fitness
			var file: Dictionary = trainer.export_best()
			var r: Dictionary = trial(Trainer.parse_network_file(file).net, t, car_id, caps)
			line.append("%d %s" % [trainer.generation - g0, _race_text(r)])
			if cost_of(r) < best.cost:
				if cost_of(r) < best.cost * (1.0 - PATIENCE_GAIN):
					last_gain = trainer.generation
				best = {cost = cost_of(r), race = r, file = file, gen = trainer.generation}
		if trainer.generation - g0 >= more or trainer.generation - last_gain >= patience:
			break
		next_check += every
	var secs: float = (Time.get_ticks_msec() - t0) / 1000.0
	var author: float = float(Medals.medal_times(t, car_id).get("author", INF))
	print("%-8s %-16s %s | kept %s (%.3f × author %s) in %.0f s, %s" % [car_id, t.id, ", ".join(line), _race_text(best.race),
		best.race.time / author, _fmt(author), secs, "native" if trainer.is_native() else "GDSCRIPT"])
	var e: Dictionary = old.duplicate(true)
	e.levels = {}
	e.tuned = {from = g0, generations = trainer.generation - g0, seconds = roundi(secs)}
	if not (best.file as Dictionary).is_empty():
		e.network = kept_file(best.file)
		e.generation = best.gen
	return e


# ---------------------------------------------------------------- the levels

func _levels(cars: PackedStringArray, track_ids: PackedStringArray, check: bool) -> int:
	var threads: int = int(_opt.get("threads", 3))
	var t_all: int = Time.get_ticks_msec()
	_t0 = t_all
	var files: Dictionary = {}
	for car_id: String in cars:
		files[car_id] = read_file(car_id)
		for id: String in track_ids:
			var t: BuiltTrack = Tracks.build(id)
			var e: Variant = (files[car_id].tracks as Dictionary).get(id)
			if not (e is Dictionary) or not JsMath.same(e.get("sig"), t.signature()):
				print("%s %s: no network for this version of the track (run --train)" % [car_id, id])
				continue
			if _opt.has("missing") and not (e.get("levels", {}) as Dictionary).is_empty():
				continue
			# (the caches the race threads read, filled here)
			Car.track_phys(t)
			Sensors.track_headings(t)
			TrackBuilder.get_gates(t, t.laps if t.closed else 1)
			_jobs.append({car = car_id, track = id, entry = e, km = t.race_length(), check = check})
	_jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.km > b.km)
	if threads <= 1:
		_work()
	else:
		var pool: Array[Thread] = []
		for k in threads:
			var th := Thread.new()
			th.start(_work)
			pool.append(th)
		for th in pool:
			th.wait_to_finish()
	var code: int = 0
	var walled: int = 0
	var clean: int = 0
	var most: float = 0.0
	for car_id: String in cars:
		print("\n%s  %-16s %-9s %-9s %s" % [car_id, "track", "author", "gold", "  ".join(PackedStringArray(Array(Opponents.ids()).map(
			func(l: String) -> String: return "%-22s" % Opponents.level_name(l))))])
		for id: String in track_ids:
			var key: String = car_id + " " + id
			if not _results.has(key):
				continue
			var r: Dictionary = _results[key]
			var t: BuiltTrack = Tracks.build(id)
			var m: Dictionary = Medals.medal_times(t, car_id)
			var cells: PackedStringArray = []
			for l: String in Opponents.ids():
				var lv: Variant = (r.levels as Dictionary).get(l)
				if lv is Dictionary:
					cells.append("%-22s" % ("%s %.3f%s%s" % [_fmt(float(lv.time)), float(lv.time) / float(m.author),
						(" @%.1f" % float(lv.cap)) if lv.cap != null else "", (" w%.1f" % float(lv.walls)) if float(lv.get("walls", 0.0)) > 0.0 else ""]))
					if (lv as Dictionary).has("walls"):
						walled += 1
						clean += 1 if float(lv.walls) == 0.0 else 0
						most = maxf(most, float(lv.walls))
				else:
					cells.append("%-22s" % "none")
			print("%s  %-16s %-9s %-9s %s%s" % ["        ", id, _fmt(float(m.author)), _fmt(float(m.gold)), "  ".join(cells),
				("  " + r.note) if str(r.get("note", "")) != "" else ""])
			if not r.ok:
				code = 1
		if not check:
			write_file(read_file(car_id)) # (its header of today)
	print("\n%s in %.0f s" % ["checked" if check else "levels written", (Time.get_ticks_msec() - t_all) / 1000.0])
	if walled > 0:
		print("%d of %d races between walls without touching one, at most %.1f s against them" % [clean, walled, most])
	if check:
		print("every stored time is reproduced" if code == 0 else "SOME STORED TIMES DIFFER: run tools/opponents.gd")
	return code


func _work() -> void:
	while true:
		_mutex.lock()
		var j: int = _next
		_next += 1
		_mutex.unlock()
		if j >= _jobs.size():
			return
		var job: Dictionary = _jobs[j]
		var t: BuiltTrack = Tracks.build(job.track)
		var r: Dictionary = check_levels(t, job.car, job.entry) if job.check else make_levels(t, job.car, job.entry)
		_mutex.lock()
		_results[job.car + " " + job.track] = r
		if not job.check: # (v8.2: stored at once, so a run that is stopped goes on where it was with --missing)
			var e: Dictionary = (job.entry as Dictionary).duplicate()
			e.levels = r.levels
			store(job.car, job.track, e, false)
			print("%s %s: levels stored, %d of %d after %.0f s%s" % [job.car, job.track, _results.size(), _jobs.size(),
				(Time.get_ticks_msec() - _t0) / 1000.0, (" (%s)" % r.note) if r.note != "" else ""])
		_mutex.unlock()


## Each level's cap, time and (v7.5.0) seconds against a wall and (v8.2, with open land) off the road for a track and car:
## {ok, levels {id: {cap, time, walls, off}}, note}. From the
## fastest level down: the target is pace × author, at least MIN_GAP × the level above; a level
## the network flat out does not beat by more than TOLERANCE drives with no cap.
## (v8.2) The caps are tried with the native simulation (QuickRace, some 50 times faster) when it is loaded; what is
## stored comes from the game's own race at the cap found. Where the two differ (the game put the car back at a checkpoint) that
## cap is out and the search runs again: `known` has the game's races so far {cap: race, "top": flat out}.
static func make_levels(t: BuiltTrack, car_id: String, e: Dictionary, known: Dictionary = {}) -> Dictionary:
	var net: NeuralNetwork = Trainer.parse_network_file(e.network).net
	var racer := QuickRace.new(net, t, car_id, Trainer.native_available(), known)
	var author: float = float(Medals.medal_times(t, car_id).author)
	var top: Dictionary = known.top if known.has("top") else OpponentRace.run(net, t, car_id, INF, OpponentRace.MAX_TIME, true)
	known.top = top
	var levels: Dictionary = {}
	if not top.finished:
		return {ok = false, levels = levels, note = "the network does not finish"}
	var ids: PackedStringArray = Opponents.ids()
	var above: float = 0.0
	var notes: PackedStringArray = []
	var ok: bool = true
	for k in range(ids.size() - 1, -1, -1):
		var lv: Dictionary = Opponents.level(ids[k])
		var target: float = maxf(float(lv.pace) * author, above * Opponents.MIN_GAP)
		var best: Dictionary = {}
		var runs: Array[Vector2] = [] # (v6.27) every finished capped race: (cap, time)
		if top.time >= target * (1.0 - TOLERANCE):
			best = {cap = null, time = top.time, err = absf(top.time - target), race = top}
		else:
			var est_target: float = target
			for it in 8:
				var cap: float = _cap(_solve_cap(top.speeds, est_target, top.top))
				var r: Dictionary = racer.run(cap)
				if not r.finished:
					est_target *= 0.97 # (too slow to finish: aim a little faster)
					continue
				runs.append(Vector2(cap, r.time))
				var err: float = absf(r.time - target)
				if _better(r.time, err, best, above):
					best = {cap = cap, time = r.time, err = err, race = r}
				if err <= TOLERANCE * target:
					break
				est_target *= target / r.time
			# (v6.23) a race's time does not always fall as the cap rises: at one speed the network
			# clips a bank that it misses a little slower or faster (the Apex on Dune Sea: 2:07.5 at
			# 33 m/s, 2:20.1 at 34, 2:02.4 at 34.5), and the steps above can hop over the cap that
			# fits. Still off: try the caps around the best one, the nearest first, up to 15 % away.
			if not best.is_empty() and best.err > TOLERANCE * target:
				var c0: float = float(best.cap)
				for i in 24:
					var cap2: float = _cap(c0 * (1.0 + 0.0125 * float(i / 2 + 1) * (1.0 if i % 2 == 0 else -1.0)))
					var r2: Dictionary = racer.run(cap2)
					if not r2.finished:
						continue
					runs.append(Vector2(cap2, r2.time))
					var err2: float = absf(r2.time - target)
					if _better(r2.time, err2, best, above):
						best = {cap = cap2, time = r2.time, err = err2, race = r2}
					if best.err <= TOLERANCE * target:
						break
			# (v6.27) still off: halve the gap between the highest cap whose race was slower than the
			# target and the lowest above it whose race was faster (on open land a capped
			# network can run wide where it never does flat out, so the race time is
			# far from what its flat-out speeds predict and the steps above miss)
			if not best.is_empty() and best.err > TOLERANCE * target:
				var lo: float = -1.0
				for v: Vector2 in runs:
					if v.y > target and v.x > lo:
						lo = v.x
				var hi: float = top.top
				for v: Vector2 in runs:
					if v.y < target and v.x > lo and v.x < hi:
						hi = v.x
				for i in 12:
					if lo < 0.0 or hi - lo < 0.05:
						break
					var cap3: float = _cap(0.5 * (lo + hi))
					var r3: Dictionary = racer.run(cap3)
					if not r3.finished or r3.time > target:
						lo = cap3
					else:
						hi = cap3
					if not r3.finished:
						continue
					var err3: float = absf(r3.time - target)
					if _better(r3.time, err3, best, above):
						best = {cap = cap3, time = r3.time, err = err3, race = r3}
					if best.err <= TOLERANCE * target:
						break
			# (v7.5.0) it fits but touches a wall: the caps next to it, up to 2 % away, that fit too, for one
			# that doesn't, or least
			if not best.is_empty() and best.err <= TOLERANCE * target and best.race.wall_steps > 0:
				var c1: float = float(best.cap)
				for i in 12:
					var cap4: float = _cap(c1 * (1.0 + 0.0033 * float(i / 2 + 1) * (1.0 if i % 2 == 0 else -1.0)))
					var r4: Dictionary = racer.run(cap4)
					var err4: float = absf(r4.time - target)
					if r4.finished and err4 <= TOLERANCE * target and (above <= 0.0 or r4.time > above) and wall_cost(r4) < wall_cost(best.race):
						best = {cap = cap4, time = r4.time, err = err4, race = r4}
					if best.race.wall_steps == 0:
						break
		if best.is_empty():
			notes.append("%s does not finish" % ids[k])
			ok = false
			break
		if best.race.get("quick", false):
			var real: Dictionary = OpponentRace.run(net, t, car_id, float(best.cap), best.race.time + 1.0)
			known[float(best.cap)] = real
			if not real.finished or real.time != best.race.time or real.wall_steps != best.race.wall_steps:
				real.merge({finished = false, time = INF}, true)
				print("%s %s: %s not at %.2f m/s, the car is put back at a checkpoint there" % [car_id, t.id, ids[k], best.cap])
				return make_levels(t, car_id, e, known)
			best.race = real
		if best.err > TOLERANCE * target and best.cap != null:
			notes.append("%s %.1f %% off" % [ids[k], 100.0 * best.err / target])
		if above > 0.0 and best.time <= above:
			notes.append("%s NOT slower than the level above" % ids[k])
			ok = false
		levels[ids[k]] = {cap = best.cap, time = _ms(best.time)}
		levels[ids[k]].walls = _ms(best.race.wall_steps / 60.0)
		if t.open_edges:
			levels[ids[k]].off = _ms(best.race.off)
		above = best.time
	return {ok = ok, levels = levels, note = ", ".join(notes)}


## (v6.27) Whether a race of `time` (`err` from the target) beats `best` for a level: one slower than
## the level above (`above`, 0 for the fastest) beats one that is not, then the smaller error.
static func _better(time: float, err: float, best: Dictionary, above: float) -> bool:
	if best.is_empty():
		return true
	var ok_new: bool = above <= 0.0 or time > above
	var ok_old: bool = above <= 0.0 or float(best.time) > above
	if ok_new != ok_old:
		return ok_new
	return err < float(best.err)


## The cap whose estimated race time (OpponentRace.estimate) is `target`: bisection between
## 3 m/s and the run's top speed.
static func _solve_cap(speeds: PackedFloat32Array, target: float, top: float) -> float:
	var lo: float = 3.0
	var hi: float = top
	for it in 40:
		var mid: float = 0.5 * (lo + hi)
		if OpponentRace.estimate(speeds, mid) > target:
			lo = mid
		else:
			hi = mid
	return 0.5 * (lo + hi)


## Re-run every stored level: {ok, levels (as measured now), note}.
static func check_levels(t: BuiltTrack, car_id: String, e: Dictionary) -> Dictionary:
	var net: NeuralNetwork = Trainer.parse_network_file(e.network).net
	var levels: Dictionary = {}
	var notes: PackedStringArray = []
	for id: String in Opponents.ids():
		var lv: Variant = (e.levels as Dictionary).get(id)
		if not (lv is Dictionary):
			notes.append("%s missing" % id)
			continue
		var cap: float = float(lv.cap) if lv.cap != null else INF
		var r: Dictionary = OpponentRace.run(net, t, car_id, cap)
		var now: float = _ms(r.time) if r.finished else INF
		levels[id] = {cap = lv.cap, time = now}
		if not is_finite(now) or JsMath.roundi(now * 1000.0) != JsMath.roundi(float(lv.time) * 1000.0):
			notes.append("%s %s, stored %s" % [id, _fmt(now), _fmt(float(lv.time))])
		levels[id].walls = _ms(r.wall_steps / 60.0)
		if not JsMath.same(lv.get("walls"), levels[id].walls):
			notes.append("%s %.3f s against walls, stored %s" % [id, levels[id].walls, str(lv.get("walls"))])
		if t.open_edges:
			levels[id].off = _ms(r.off)
			if not JsMath.same(lv.get("off"), levels[id].off):
				notes.append("%s %.3f s off the road, stored %s" % [id, levels[id].off, str(lv.get("off"))])
	return {ok = notes.is_empty(), levels = levels, note = ", ".join(notes)}


## (v8.2) Races of one network at different speed caps for the levels' search: natively (FleetSim, one car, the race's laps, no
## nitro), marked `quick`, without the seconds off the road; by OpponentRace.run when `native` is off. A cap at which the car gets
## stuck counts as not finished here (the game puts it back at a checkpoint, where it mostly gets stuck again: --tune it).
class QuickRace:
	var net: NeuralNetwork
	var track: BuiltTrack
	var car_id: String
	var fleet: Object = null
	var rules: Dictionary = {}
	var known: Dictionary = {}

	func _init(p_net: NeuralNetwork, t: BuiltTrack, p_car: String, native: bool, p_known: Dictionary = {}) -> void:
		known = p_known
		net = p_net
		track = t
		car_id = p_car
		if not native:
			return
		var laps: int = t.laps if t.closed else 1
		var spec: CarSpec = Opponents.spec(car_id)
		fleet = ClassDB.instantiate("FleetSim")
		if String(fleet.call("version")) != Trainer.NATIVE_VERSION:
			fleet = null
			return
		rules = Trainer.RULES.duplicate()
		# (only a car that stands still ends a race early)
		rules.merge({stall_time = OpponentRace.PlayMode.STUCK_TIME - 0.1, backwards = INF, min_pace = 1000.0, gate_slack = OpponentRace.MAX_TIME,
			time_slack = OpponentRace.MAX_TIME, laps = laps, nitro = false}, true)
		fleet.call("set_spec", Trainer.spec_data(spec))
		fleet.call("set_threads", 1)
		fleet.call("set_track", Trainer.track_data(t, laps, spec))
		fleet.call("set_networks", net.sizes, net.params(), 1)

	func run(cap: float) -> Dictionary:
		if known.has(cap):
			return known[cap]
		if fleet != null:
			rules.speed_cap = cap
			fleet.call("set_rules", rules)
			fleet.call("begin_run")
			while not bool(fleet.call("is_run_over")):
				if int(fleet.call("step", 6000, OpponentRace.STEP)) == 0:
					break
			var a: Dictionary = fleet.call("get_agent", 0)
			var c: Dictionary = fleet.call("get_car_state", 0)
			var there: bool = bool(a.get("race_finished", false))
			return {finished = there, time = float(a.finish_time) if there else INF, wall_steps = int(c.get("wallHits", 0)),
				wall_speed = float(a.get("wall_speed", 0.0)), quick = true}
		return OpponentRace.run(net, track, car_id, cap)
