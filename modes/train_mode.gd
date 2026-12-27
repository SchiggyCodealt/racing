extends Node
## train_mode.gd (a port of web/src/game/trainMode.js; v7.2.0: the page instead of a dashboard)
## ------------------------------------------------------------------
## An AI while it trains: the whole crowd of cars on the track in the 3D view, and over it the page
## (ui/pages/train_run_page.gd): how the round goes, the car you look at with its network at work, the score
## from round to round, the speed. How it trains was picked before, on ui/pages/train_page.gd.
##
## Speeds:
##   1×    real time (fixed 60 Hz steps, the cars drawn between the last two steps)
##   6×    six physics steps per drawn frame
##   Max   nothing of the 3D view is drawn (`resting`): the session runs on a background thread (MaxRun
##         below), so the screen stays smooth; the page follows it a few times a second. The trainer's
##         simulation is the native FleetSim (native/, several threads) when it is loaded, else GDScript
##         (much slower: the page says so).
## Pause, another speed, Watch, Race or leaving takes the session back from the thread first: the thread
## stops after its current slice of steps (a few hundredths of a second) and the run carries on here from
## exactly where it was (the thread and the screen share one Trainer, never at the same time).
##
## Several tracks: every car drives every ticked track in turn and its score is the average
## (ai/trainer.gd). Walls: "ride" (a car that hits one drives on) or "crash" (it is out). The best network is
## the car's own from then on (SaveData.save_network, one per car) whenever it improves; leaving saves what
## isn't saved yet.
##
## (v7.6.0) The page's Tune panel changes how it breeds from the next round on (Trainer.set_evolution). When the
## trainer stops by itself (Trainer stop_after / stop_stale: a round's history entry has "stop"), the session
## pauses there, what isn't saved yet is saved, and the page says why; a speed picked goes on.
##
## Upgrades (v6.11.0): the crowd drives the car with the upgrades the player bought for it
## (sim/upgrades.gd), fixed for the session.
##
## The session (its Trainer, the scores, the speed and camera) is static, so it is still there after Watch,
## Race or the menu; it waits meanwhile. The app (game/app.gd) begins one and shows it:
##   var Train = load("res://modes/train_mode.gd")
##   Train.goes_on(form)                 the session kept from before is what `form` asks for
##   Train.begin(form, {net, meta})      a new one: `form` as ui/pages/train_page.gd hands it over, and the
##                                       network it goes on from ({}: beginners)
##   var mode = Train.new(); mode.setup(app); app.add_child(mode)
##   mode.enter()                        # then mode.update(dt) every frame
##   mode.exit()                         # when it is left (then free it)
## app: `world` (World), `ui` (UiRoot: the page shows in ui.race), `input` and show_track(track). The mode
## makes its own ChaseCamera, AIFleet and SensorRays under app.world and frees them in exit().
## Signals for the app:
##   exit_requested                       Done, Esc, pad B
##   watch_requested(track, net, car_id)  Watch it: the AI drives `track` alone, in the session's car
##   race_requested(track, net, car_id)   Race it: the player races that AI
##   network_saved(network, car_id)       {net, meta}: car car_id's network changed (already written with
##                                        SaveData.save_network, or tried: session.save_failed)
## Uses the ai/ classes (Trainer...): load this script only when the AI scripts load (AiLink).

signal exit_requested
signal watch_requested(track: BuiltTrack, net: NeuralNetwork, car_id: String)
signal race_requested(track: BuiltTrack, net: NeuralNetwork, car_id: String)
signal network_saved(network: Dictionary, car_id: String)

const RunPage := preload("res://ui/pages/train_run_page.gd")

const STEP := 1.0 / 60.0
const FAST_STEPS := 6
const FAST_BUDGET_USEC := 30000   # 6× on the GDScript path: at most this long stepping per frame
const STATS_EVERY := 0.2          # s between the page's new numbers (and Max snapshots)
const CHASE_DISTANCE := 15.0      # further back and higher than in a race to see the cars around;
const CHASE_HEIGHT := 4.4         # low enough to pass under the gate beams (start gate 6.2 m, checkpoints 5.6 m)
const OVERVIEW_ROOM := 1.15       # from above: the track with some ground around it (the near side looks bigger)
const STUCK_ROUNDS := 25          # rounds without a new best until the page says what may help
const TOLD_FOR := 6.0             # s a refusal (a locked track) stays on the page


## The training session, kept across visits (see the header).
class Session:
	var trainer: Trainer = null
	var car := ""                # the car it trains
	var form: Dictionary = {}    # what it was begun with
	var levels := PackedInt32Array() # the car's upgrades it trains with
	var speed := "1"             # "1" | "6" | "max"
	var paused := false
	var cam := "chase"           # "chase" | "overview"
	var selected := -1           # the car picked to look at (-1: the one in the lead)
	var history: Array = []      # the page's copy of trainer.history (the Max thread appends to the trainer's)
	var before := 0              # how many of them it began with
	var best_round := 0          # the generation (from 1) the best network came in
	var last_saved := -INF       # the score of the network saved last
	var save_failed := false     # the last write of the session's network failed
	var stopped := ""            # (v7.6.0) why it stopped by itself ("" it didn't), until it goes on


## Max speed: the session's Trainer stepped on a background thread. The thread owns the
## Trainer until finish() returns; it publishes a snapshot for the page every
## STATS_EVERY seconds (a new Dictionary each time, never changed after it is published).
class MaxRun:
	var trainer: Trainer
	var thread := Thread.new()
	var mutex := Mutex.new()
	var stop := false
	var selected := -1
	var snapshot: Dictionary = {}
	var ended := false            # the thread returned (stopped, or failed)
	var _slice := 60              # steps per slice, adapted to take about SLICE_USEC
	const SLICE_USEC := 25000

	func _init(tr: Trainer, sel: int) -> void:
		trainer = tr
		selected = sel

	func start() -> void:
		thread.start(_loop)

	func _loop() -> void:
		var last_snap := 0
		while true:
			mutex.lock()
			var s := stop
			mutex.unlock()
			if s:
				break
			var t0 := Time.get_ticks_usec()
			trainer.step_many(_slice)
			if trainer.stop_reason != "":
				break # (v7.6.0: it stopped by itself; the page pauses the session)
			var took := maxi(1, Time.get_ticks_usec() - t0)
			_slice = clampi(int(_slice * clampf(float(SLICE_USEC) / took, 0.5, 2.0)), 1, 20000)
			if Time.get_ticks_usec() - last_snap > int(STATS_EVERY * 1e6):
				last_snap = Time.get_ticks_usec()
				_snap()
		_snap()
		mutex.lock()
		ended = true
		mutex.unlock()

	## The page's numbers and the shown car's network (copies: the thread goes on).
	func _snap() -> void:
		var tr := trainer
		tr.sync_agents()
		mutex.lock()
		var sel := selected
		mutex.unlock()
		var a: Trainer.Agent = tr.agents[sel] if sel >= 0 and sel < tr.agents.size() else tr.agents[tr.leader_index()]
		tr.sync_shown(a)
		var weights: Array = []
		var acts: Array = []
		for w in a.net.weights:
			weights.append(w.duplicate())
		for v in a.net.acts:
			acts.append(v.duplicate())
		var snap := {
			stats = tr.live_stats(),
			shown = TrainModeInfo.shown_info(a, sel),
			net = {sizes = Array(tr.sizes), weights = weights, acts = acts},
			steps = tr.steps_done(),
			usec = Time.get_ticks_usec(),
		}
		mutex.lock()
		snapshot = snap
		mutex.unlock()

	func get_snapshot() -> Dictionary:
		mutex.lock()
		var s := snapshot
		mutex.unlock()
		return s

	func set_selected(k: int) -> void:
		mutex.lock()
		selected = k
		mutex.unlock()

	## Stop the thread and wait for it (at most one slice). The Trainer is the caller's again.
	func finish() -> void:
		mutex.lock()
		stop = true
		mutex.unlock()
		if thread.is_started():
			thread.wait_to_finish()

	func is_ended() -> bool:
		mutex.lock()
		var e := ended
		mutex.unlock()
		return e


## What the page says about the car it shows (plain data, also built on the Max thread).
class TrainModeInfo:
	static func shown_info(a: Trainer.Agent, selected: int) -> Dictionary:
		return {index = a.index, clicked = a.index == selected, alive = a.alive, death_reason = a.death_reason, speed = a.car.speed}


static var session: Session = null

var app: Object = null
var page: TrainRunPage = null
var camera: ChaseCamera = null
var rays: SensorRays = null
var fleet: AIFleet = null
## The track the page shows and Watch and Race go to: the one being driven; at Max, where several can pass
## in a second, the one that was driven when it began.
var shown_track: BuiltTrack = null

var _active := false
var _max: MaxRun = null
var _max_broken := false         # the Max thread failed: Max simulates on the main thread instead
var _events: Array = []          # from the Trainer's callbacks (main or Max thread): ["generation", ...] / ["track", t]
var _ev_mutex := Mutex.new()
var _pending_track: BuiltTrack = null
var _acc := 0.0
var _sim_rate := 0.0
var _stats_timer := 0.0
var _chart_dirty := true
var _chase_car: Object = null
var _line_for: Array = []        # what the track's line from above was made for: [track, page size, camera]
var _last_steps := -1
var _last_usec := 0
var _told := ""                  # a refusal on the page, and how long it still stays (s)
var _told_for := 0.0


# ================================================================= the session

## Begin a session: `form` {car, tracks [ids], walls, population_size, laps, mutation_rate, hidden, fresh}
## (ui/pages/train_page.gd), going on from network `from` {net, meta}, {}: beginners.
static func begin(form: Dictionary, from: Dictionary = {}) -> Session:
	var s := Session.new()
	s.car = String(form.car) if Cars.has_car(String(form.car)) else Cars.DEFAULT_CAR
	s.form = form.duplicate(true)
	s.levels = SaveData.get_upgrades(s.car).duplicate()
	var cfg := form.duplicate(true)
	cfg.tracks = (form.tracks as Array).map(func(id: String) -> BuiltTrack: return Tracks.build(id))
	cfg.car_id = s.car
	# (v6.11) the AI learns the car as the player has it, for the whole session
	cfg.spec = Upgrades.spec(s.car, s.levels)
	cfg.threads = 0
	if not from.is_empty():
		cfg.seed = from.net
		cfg.seed_meta = from.get("meta")
	var tr := Trainer.new(cfg)
	s.trainer = tr
	s.history = tr.history.map(func(h: Dictionary) -> Dictionary: return h.duplicate())
	s.before = s.history.size()
	s.best_round = tr.generation
	# (only a network scored on the same tracks counts as already saved, see Trainer)
	s.last_saved = tr.population.best_ever.fitness if tr.population.best_ever != null else -INF
	session = s
	return s


## The session kept from before does what `form` asks for: the same car with the same upgrades, on the same
## tracks with the same settings, going on with the car's AI (or with the beginners it began with, as long
## as they haven't finished a round). It then carries on with its whole crowd.
static func goes_on(form: Dictionary) -> bool:
	var s := session
	if s == null or s.trainer == null or SaveData.get_upgrades(s.car) != s.levels:
		return false
	# (v7.6.0) how it breeds can change while it goes on (carry_on); the scoring, the rules and variety can't
	for k: String in ["car", "tracks", "walls", "population_size", "laps"] + Array(Trainer.SCORING) + Array(Trainer.RULE_KEYS) + ["variety"]:
		if k.begins_with("wall_") and form.get(k) == null:
			continue
		if form.get(k) != s.form.get(k):
			return false
	var learned := s.trainer.best_net != null
	if bool(form.get("fresh", false)):
		return bool(s.form.get("fresh", false)) and not learned and form.get("hidden") == s.form.get("hidden")
	return learned or not bool(s.form.get("fresh", false))


## (v7.6.0) The kept session goes on (goes_on) with how `form` breeds: from its next round on.
static func carry_on(form: Dictionary) -> void:
	var s := session
	if s == null or s.trainer == null:
		return
	var d := {}
	for k: String in Trainer.EVOLUTION:
		if form.has(k):
			d[k] = form[k]
			s.form[k] = form[k]
	s.trainer.set_evolution(d)


## Called by the app before the mode joins the tree. A session has begun (begin).
func setup(p_app: Object) -> void:
	app = p_app
	name = "TrainMode"


func enter() -> void:
	_active = true
	var world: World = app.get("world")
	camera = ChaseCamera.new()
	camera.name = "TrainCamera"
	camera.distance = CHASE_DISTANCE
	camera.height = CHASE_HEIGHT
	world.add_child(camera)
	camera.make_current()
	rays = SensorRays.new(PackedFloat32Array(Sensors.SENSOR_ANGLES))
	rays.visible = false
	world.add_child(rays)
	var tr := session.trainer
	tr.on_track_change = _on_track_change
	tr.on_generation = _on_generation
	fleet = AIFleet.new(tr.population.size(), tr.cfg.car_id) # (the training car's shape)
	world.add_child(fleet)
	page = RunPage.new()
	page.chosen.connect(_on_chosen)
	page.tuned.connect(_on_tuned)
	page.set_tune(tr.evolution())
	tr.sync_agents()
	_attach_track(tr.track)
	_sync_page()
	_stats_timer = 0.0
	_chart_dirty = true
	_show_numbers()
	(app.get("ui") as UiRoot).race.open_page(page)


func exit() -> void:
	_stop_max()
	_drain_events()
	_active = false
	if session != null and session.trainer != null:
		session.trainer.on_generation = Callable()
		session.trainer.on_track_change = Callable()
	if page != null:
		(app.get("ui") as UiRoot).race.drop_page(page)
		page = null
	(app.get("world") as World).haze = true
	for n: Node in [camera, rays, fleet]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	camera = null
	rays = null
	fleet = null


func _exit_tree() -> void:
	_stop_max() # (never leave the thread running: the app may free the mode without exit())


## Nothing of the 3D view is seen (Max): the app stops drawing it.
var resting: bool:
	get:
		return page != null and page.rest_box.is_visible_in_tree()


func _at_max() -> bool:
	return session.speed == "max" and not session.paused


## Show the track the session drives now. At Max nothing is drawn, so building the next
## track's 3D scene would only stall the training (multi-track training switches track every
## run): it is shown when the view comes back (another speed, or pause).
func _attach_track(t: BuiltTrack) -> void:
	session.selected = -1
	if _max != null:
		_max.set_selected(-1)
	if _at_max() or not _active:
		_pending_track = t
		if shown_track == null:
			_name_track(t)
		return
	_pending_track = null
	app.call("show_track", t)
	camera.set_track(t)
	var tr := session.trainer
	tr.sync_agents()
	if not tr.agents.is_empty():
		camera.snap(tr.agents[tr.leader_index()].car, t)
	_chase_car = null
	_name_track(t)


## The page's stamp: which track, which car, and how many tracks take turns.
func _name_track(t: BuiltTrack) -> void:
	shown_track = t
	var tr := session.trainer
	var words := PackedStringArray([t.name, Cars.get_car(session.car).name])
	if tr.tracks.size() > 1:
		words.append("%d tracks in turn" % tr.tracks.size() if _at_max() else "track %d of %d" % [tr.tracks.find(t) + 1, tr.tracks.size()])
	page.set_track(t.id, UiFormat.track_number(Tracks.ids().find(t.id)), " · ".join(words))
	page.set_race("" if Unlocks.is_open(t.id) else "%s is still locked: win %s or better on %s to race there." % [
		t.name, Unlocks.MEDAL, String(Tracks.def(Unlocks.previous(t.id)).get("name", ""))])


# ================================================================= the Trainer's callbacks

## (main thread, or the Max thread) A generation ended: autosave when the best improved.
func _on_generation(entry: Dictionary) -> void:
	var tr := session.trainer
	var data: Variant = null
	if tr.best_fitness > session.last_saved:
		session.last_saved = tr.best_fitness
		data = tr.export_best()
	_ev_mutex.lock()
	_events.append(["generation", entry.duplicate(), data])
	_ev_mutex.unlock()


## (main thread, or the Max thread) A track run started.
func _on_track_change(t: BuiltTrack) -> void:
	_ev_mutex.lock()
	_events.append(["track", t])
	_ev_mutex.unlock()


## Handle what the callbacks reported (main thread).
func _drain_events() -> void:
	_ev_mutex.lock()
	var evs := _events
	_events = []
	_ev_mutex.unlock()
	var s := session
	var best: Variant = null
	var stop := ""
	for ev: Array in evs:
		if ev[0] == "generation":
			s.history.append(ev[1])
			stop = String(ev[1].get("stop", stop))
			s.selected = -1
			if _max != null:
				_max.set_selected(-1)
			_chart_dirty = true
			if ev[2] != null:
				best = ev[2]
				s.best_round = int(ev[1].gen) + 1
		elif s.trainer != null:
			_attach_track(ev[1])
	if best != null: # (the last of them: at Max several can come in one frame)
		_keep_network(best)
	if stop != "" and s.trainer != null:
		# (v7.6.0) it stopped by itself: pause there and keep the best (the Max thread ends on its own and is
		# taken back on the next _sync_max)
		s.stopped = stop
		s.paused = true
		_stats_timer = 0.0
		if page != null:
			_sync_page()
		if _max == null:
			_save_rest()


## `data` (a network file) is the session's car's network from now on: written to the save file, and the game
## is told.
func _keep_network(data: Dictionary) -> void:
	session.save_failed = not SaveData.save_network(data, session.car)
	var parsed := Trainer.parse_network_file(data)
	if not parsed.has("error"):
		network_saved.emit(parsed, session.car)


# ================================================================= per frame

func update(dt: float) -> void:
	var frame: RaceMenu = (app.get("ui") as UiRoot).race
	frame.advance(dt)
	frame.handle_keys(app.get("input"), dt)
	if not _active:
		return # (it was left)
	_told_for = maxf(0.0, _told_for - dt)
	_drain_events()
	if not session.paused and session.stopped != "" and _max == null:
		session.stopped = "" # (v7.6.0: it goes on after stopping by itself)
		session.trainer.stop_reason = ""
	_sync_max()
	if _max != null:
		_update_max(dt)
		return

	var s := session
	var tr := s.trainer
	var steps := 0
	var alpha := 1.0 # between the last two physics steps (1× only)
	if not s.paused:
		if s.speed == "max":
			# the Max thread failed: simulate here for most of the frame
			var t0 := Time.get_ticks_usec()
			while Time.get_ticks_usec() - t0 < 28000:
				tr.step_many(20)
				steps += 20
		elif s.speed == "1":
			# fixed 60 Hz steps; agent.prev is each car's pose before its last step, so the
			# fleet is drawn in between for smooth motion
			_acc += minf(dt, 0.1)
			while _acc >= STEP and tr.stop_reason == "":
				_acc -= STEP
				tr.step(STEP)
				steps += 1
			alpha = _acc / STEP
		elif tr.is_native():
			tr.step_many(FAST_STEPS)
			steps = FAST_STEPS
		else:
			var t0 := Time.get_ticks_usec()
			while steps < FAST_STEPS and Time.get_ticks_usec() - t0 < FAST_BUDGET_USEC:
				tr.step(STEP)
				steps += 1
	elif s.speed == "1":
		alpha = _acc / STEP
	_sim_rate = _sim_rate * 0.9 + (steps / maxf(dt, 1e-3) / 60.0) * 0.1
	_drain_events()
	tr.sync_agents()
	var shown := _shown_agent()
	tr.sync_shown(shown)
	page.rest(_at_max(), roundi(_sim_rate), not tr.is_native()) # (Max without its thread draws nothing either)
	if not _at_max():
		if _pending_track != null:
			_attach_track(_pending_track)
		fleet.update(tr.agents, tr.track, shown.index, Time.get_ticks_msec() / 1000.0, alpha)
		var view: Variant = fleet.selected_view if fleet.has_selected_view else shown.car # (the shown car between two steps)
		rays.visible = s.cam == "chase"
		(app.get("world") as World).haze = s.cam == "chase"
		rays.update(view, shown.rays, Sensors.SENSOR_RANGE)
		# the view is one copy reused for whichever car is shown: when that changes (a new
		# leader, a click), the new car's earlier wall contacts are no news (no shake)
		if shown.car != _chase_car:
			_chase_car = shown.car
			camera.wall.ready = false
		if s.cam == "chase":
			camera.update(view, dt, tr.track)
			page.set_dots(PackedVector2Array())
		else:
			_overview_pose(tr.track)
		_fit_camera()
		if s.cam != "chase":
			_show_dots(shown.index)
	# the network every frame (cheap), the numbers a few times a second
	page.draw_net({sizes = Array(tr.sizes), weights = shown.net.weights, acts = shown.net.acts})
	_stats_timer -= dt
	if _stats_timer <= 0.0:
		_stats_timer = STATS_EVERY
		_show_numbers()


## A frame while the Max thread trains: nothing to simulate or draw here but the page.
func _update_max(dt: float) -> void:
	page.rest(true, roundi(_sim_rate), not session.trainer.is_native())
	page.set_dots(PackedVector2Array())
	_stats_timer -= dt
	if _stats_timer > 0.0:
		return
	_stats_timer = STATS_EVERY
	var snap := _max.get_snapshot()
	if snap.is_empty():
		return
	if _last_steps >= 0 and int(snap.usec) > _last_usec:
		var rate := (int(snap.steps) - _last_steps) / 60.0 / ((int(snap.usec) - _last_usec) / 1e6)
		_sim_rate = _sim_rate * 0.6 + rate * 0.4 if _sim_rate > 0.0 else rate
	_last_steps = int(snap.steps)
	_last_usec = int(snap.usec)
	page.draw_net(snap.net)
	_show_round(snap.stats, snap.shown)


## Start or end the Max thread so it matches the speed and the pause.
func _sync_max() -> void:
	var want := _at_max() and _active and not _max_broken
	if want and _max == null:
		_max = MaxRun.new(session.trainer, session.selected)
		_last_steps = -1
		_sim_rate = 0.0
		_stats_timer = 0.0
		_max.start()
	elif _max != null and (not want or _max.is_ended()):
		_max_broken = _max.is_ended() and want
		_stop_max()


## Take the session back from the Max thread (it stops after its current slice).
func _stop_max() -> void:
	if _max == null:
		return
	_max.finish()
	_max = null
	_drain_events()
	if session != null and session.stopped != "":
		_save_rest() # (v7.6.0: it stopped by itself at Max)
	_acc = 0.0
	if not _active or page == null:
		return
	_pending_track = session.trainer.track # shown, and the camera put behind the leader, when the view is back
	# the session's numbers as they are now, at once: the thread's last snapshot can be
	# a few generations old (it is published every STATS_EVERY seconds)
	_stats_timer = 0.0
	session.trainer.sync_agents(false)
	_show_numbers()


# ================================================================= the page

## The page's numbers as the session is now (not while the Max thread has it).
func _show_numbers() -> void:
	var tr := session.trainer
	var a := _shown_agent()
	_show_round(tr.live_stats(), TrainModeInfo.shown_info(a, session.selected))
	page.draw_net({sizes = Array(tr.sizes), weights = a.net.weights, acts = a.net.acts})


func _show_round(stats: Dictionary, shown: Dictionary) -> void:
	var tr := session.trainer
	var times := tr.tracks.map(func(t: BuiltTrack) -> Dictionary:
		var b: Dictionary = stats.best_times.get(t.id, {})
		return {name = t.name, time = b.get("finish"), lap = b.get("lap") if t.closed and int(tr.cfg.laps) > 1 else null})
	page.set_round(stats, shown_track.open_edges, tr.cfg.walls == "crash", times)
	page.set_shown(shown)
	if _chart_dirty:
		_chart_dirty = false
		page.set_history(session.history, bool(tr.cfg.cooling))
	_say()


## The line under the generation: what happened last, or what may help.
func _say() -> void:
	var s := session
	if _told_for > 0.0:
		page.set_note(_told, UiStyle.BAD)
	elif s.stopped != "":
		page.set_note("It stopped by itself: %s. The best is saved. Pick a speed to go on." % s.stopped, UiStyle.GOOD)
	elif s.save_failed:
		page.set_note("It can't be saved: the save file can't be written.", UiStyle.BAD)
	elif s.history.size() == s.before:
		if not s.trainer.is_native():
			page.set_note("The fast trainer didn't load, so this goes slowly.", UiStyle.BAD)
		elif s.trainer.generation == 0:
			page.set_note("Most get stuck at first. Max gets them through the first rounds quickly.")
		else:
			page.set_note("It goes on from generation %d." % s.trainer.generation)
	else:
		var since := int(s.history[-1].gen) + 1 - s.best_round
		if since == 0:
			page.set_note("New best: %s. Saved." % UiFormat.points(s.last_saved), UiStyle.GOOD)
		elif since < STUCK_ROUNDS:
			page.set_note("The best so far is from generation %d." % s.best_round)
		else:
			page.set_note("No new best for %d generations. More cars or bigger changes may help." % since)


func _sync_page() -> void:
	page.sync(session.speed, session.paused, session.cam)


## The car the page and the camera follow: the picked one, else the one in the lead.
func _shown_agent() -> Trainer.Agent:
	var tr := session.trainer
	var k := session.selected
	return tr.agents[k] if k >= 0 and k < tr.agents.size() else tr.agents[tr.leader_index()]


# ================================================================= the camera

## The cars show between the page's panels: an off-axis frustum puts the camera's centre in the
## middle of that part, with the camera's vertical field of view over its height.
func _fit_camera() -> void:
	var fs := (app.get("ui") as UiRoot).frame.size
	if fs.x <= 0.0 or fs.y <= 0.0:
		return
	var v := page.view_rect(session.cam != "chase")
	var h := 2.0 * camera.near * tan(deg_to_rad(camera.fov) / 2.0) * fs.y / v.size.y
	var mid := v.get_center() / fs
	camera.projection = Camera3D.PROJECTION_FRUSTUM
	camera.size = h
	camera.frustum_offset = Vector2((0.5 - mid.x) * h * fs.x / fs.y, (mid.y - 0.5) * h)


## Above the whole track, which fills the free part of the page.
func _overview_pose(t: BuiltTrack) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in t.count:
		var q := Vector2(t.px[i], t.pz[i])
		lo = lo.min(q)
		hi = hi.max(q)
	var v := page.view_rect(true)
	var mid := (lo + hi) / 2.0
	var high := maxf((hi.x - lo.x) * v.size.y / v.size.x, hi.y - lo.y) / 2.0 / tan(deg_to_rad(camera.fov) / 2.0) * OVERVIEW_ROOM + 20.0
	var p := Vector3(mid.x, high, mid.y + high * 0.25)
	camera.far = maxf(6000.0, high * 2.0)
	camera.global_transform = Transform3D(Basis.looking_at(Vector3(mid.x, 0.0, mid.y) - p, Vector3.UP), p)
	camera.shake = 0.0


## From up there the cars are specks: a dot on the page for each (not those that have finished), and the line
## of the track.
func _show_dots(shown: int) -> void:
	var to_page := page.get_global_transform().affine_inverse()
	var t := session.trainer.track
	var sight := [t, page.size, camera.global_position]
	if sight != _line_for:
		_line_for = sight
		var line := PackedVector2Array()
		for i in range(0, t.count, 4):
			line.append(to_page * camera.unproject_position(Vector3(t.px[i], t.py[i], t.pz[i])))
		var end := 0 if t.closed else t.count - 1
		line.append(to_page * camera.unproject_position(Vector3(t.px[end], t.py[end], t.pz[end])))
		page.dots.line = line
	var at := PackedVector2Array()
	var out := PackedByteArray()
	var mine := -1
	for a in session.trainer.agents:
		if a.finished and a.index != shown:
			continue
		if a.index == shown:
			mine = at.size()
		at.append(to_page * camera.unproject_position(Vector3(a.car.x, a.car.y, a.car.z)))
		out.append(0 if a.alive else 1)
	page.set_dots(at, out, mine)


# ================================================================= what you do

func _on_chosen(id: String) -> void:
	var s := session
	match id:
		"done": _leave()
		"watch", "race": _play_best(id == "race")
		"pause":
			s.paused = true
			_set_pace()
		"speed_1", "speed_6", "speed_max":
			if s.speed != id.trim_prefix("speed_"):
				_acc = 0.0
			s.speed = id.trim_prefix("speed_")
			s.paused = false
			if s.stopped != "":
				_stop_max() # (the thread that stopped by itself)
				s.stopped = ""
				s.trainer.stop_reason = "" # (v7.6.0: it goes on after stopping by itself)
			_set_pace()
		"cam_chase", "cam_overview":
			s.cam = id.trim_prefix("cam_")
			if s.cam == "chase" and _max == null:
				camera.snap(_shown_agent().car, s.trainer.track)
			_sync_page()
		"next", "prev": _step_shown(1 if id == "next" else -1)
		"best": _look_at(-1)


func _set_pace() -> void:
	_sync_page()
	_sync_max()
	_stats_timer = 0.0 # (the numbers follow on the next frame)
	if _pending_track == null:
		_name_track(shown_track) # (its words differ at Max)


## (v7.6.0) A setting of the Tune panel moved: from the next round on.
func _on_tuned(key: String, value: Variant) -> void:
	session.trainer.set_evolution({key: value})
	session.form[key] = value
	_chart_dirty = key == "cooling" or _chart_dirty


## Look at car `k` (-1: whichever is in the lead).
func _look_at(k: int) -> void:
	if _max != null:
		return
	session.selected = k
	_stats_timer = 0.0


## The next of the cars still driving in the order they stand: the one behind (dir 1) or before (-1).
func _step_shown(dir: int) -> void:
	if _max != null:
		return
	var tr := session.trainer
	tr.sync_agents(false)
	var list := tr.agents.filter(func(a: Trainer.Agent) -> bool: return a.alive)
	if list.is_empty():
		return
	list.sort_custom(func(a: Trainer.Agent, b: Trainer.Agent) -> bool: return a.fitness > b.fitness if a.fitness != b.fitness else a.index < b.index)
	var k := list.find(_shown_agent())
	_look_at(list[posmod(k + dir, list.size())].index if k >= 0 else list[0].index)


## Click a car in the 3D view to look at it (not at Max: nothing is drawn).
func _unhandled_input(e: InputEvent) -> void:
	if not _active or fleet == null or _max != null or page == null or not page.visible:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var k := fleet.pick(camera, (e as InputEventMouseButton).position)
		if k >= 0:
			_look_at(k)
			get_viewport().set_input_as_handled()


## Watch the best network drive alone, or race it: on the track the page shows. In the first round, before
## there is a best one: the one in the lead.
func _play_best(ghost: bool) -> void:
	if ghost and page.race_off != "": # (v6.8.0: you race only on open tracks; watching works everywhere)
		UiSound.play("ui_error")
		_told = page.race_off
		_told_for = TOLD_FOR
		_stats_timer = 0.0
		return
	_stop_max()
	var tr := session.trainer
	var net: NeuralNetwork = tr.best_net if tr.best_net != null else tr.agents[tr.leader_index()].net
	if ghost:
		race_requested.emit(shown_track, net.clone(), session.car)
	else:
		watch_requested.emit(shown_track, net.clone(), session.car)


## Done: save what isn't yet, then back to the AI lab. The session waits there.
func _leave() -> void:
	_stop_max()
	_save_rest()
	exit_requested.emit()


## Save what the session has learned and not saved yet: the best network when it couldn't be written before,
## or (on one track) a car of this round that already scores more than the best so far.
func _save_rest() -> void:
	var s := session
	var tr := s.trainer
	if tr.best_net == null:
		return # (the first round isn't over: they haven't learned anything)
	var lead := _round_leader()
	if lead == null and not s.save_failed:
		return
	var data := tr.export_network(lead.net, lead.fitness) if lead != null else tr.export_best()
	_keep_network(data)
	if not s.save_failed:
		s.last_saved = maxf(s.last_saved, float(data.fitness))


## The car of this round that scores more than the best so far, or null. (Its score can only grow, so it
## would be the new best; with several tracks a car's score on one of them says nothing about its average.)
func _round_leader() -> Trainer.Agent:
	var tr := session.trainer
	if tr.tracks.size() != 1:
		return null
	tr.sync_agents(false)
	var best: Trainer.Agent = null
	for a in tr.agents:
		if a.fitness > tr.best_fitness and (best == null or a.fitness > best.fitness):
			best = a
	return best
