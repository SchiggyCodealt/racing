extends Node
## play_mode.gd (port of web/src/game/playMode.js)
## ------------------------------------------------------------------
## A race on one track. Three flavours:
##   driver "human"                  you drive (Drive)
##   driver "human" + ghost network  you race a see-through AI car (Race the AI ghost)
##   driver "ai"                     watch the AI drive with its live network (Watch the AI:
##                                   modes/watch_mode.gd, which only adds its view)
## The player drives with the keyboard or a gamepad (game/input.gd actions: View restart,
## B respawn, Y ghost, Menu back; the HUD names them while the pad is the last input used).
##
## The player drives the car picked on the menu (the "car" setting); Shift / X / RB burns its
## nitro tank, full at every start and kept on respawn. The watched AI and the AI ghost drive
## the car their network belongs to (opts.ai_car: the menu's car, whose network it is, or the
## training session's car), in that car's own colours. v6.15: the watched AI uses nitro as it
## learned to (a full tank at the start, refilled from clean gates: ai/sensors.gd NitroRefill;
## the HUD shows its tank). In a field race (`nitro_on` false: modes/field_mode.gd's field and cups)
## nobody has nitro: every tank starts empty, the style points and the AI refill nothing, the HUD
## shows "No nitro in field races" where the gauge was and the key hints leave nitro out. v6.31:
## against a single AI (the AI ghost of any level or My AI, the training screen's Race best; it was
## without nitro from v6.15) you have your nitro again, as in Drive; the AI car still has none (its
## levels were measured without, and the shipped networks never boost). The run counts as in Drive
## (record, ghost, medal).
##
## Best times, ghosts and medals are per track and car: the player's runs are recorded
## (sim/replay.gd); a new personal best with the car is saved (sim/save.gd) with its ghost.
## In plain Drive the best run's ghost of the car you drive races along (G / Y shows or hides
## it, remembered as the "ghost" setting), drawn as that car with its nitro flames. It is only
## drawn: it never collides and counts for nothing. It runs on the race clock: physics steps
## since GO, the same count the recording was made with.
##
## Medal times (sim/medals.gd, data/medals.json): the HUD shows the next medal above your best
## time with the car, the finish panel the medal the run earned and whether it is new.
##
## Style score (sim/score.gd): the player's runs (Drive and Race the AI ghost, not Watch the
## AI) score points for clean checkpoints (with a combo), drifts, jumps and close calls, and
## lose some for wall contacts and respawns; banked points refill the nitro tank. The HUD shows
## the score, the combo, what is building up and a popup per event; the finish panel the
## breakdown and the best score for this track and car (saved when beaten).
##
## Car upgrades (v6.11.0, sim/upgrades.gd): the player's car is the picked car with the levels bought
## for it (SaveData.get_upgrades), and so is a car driven by the player's own network (Watch / Race
## my AI, the training screen's Watch best / Race best). An AI opponent level always drives the AI's
## car (v6.25: Opponents.spec, every part at level 3; it was the stock car), and the medal times are
## the stock car's. A new best time and its ghost keep the levels
## of the run (`up`). `levels` / `ai_levels` are the levels of the player's car and of the AI's.
##
## Money and points (v6.5.0, sim/economy.gd): at the finish the player's run is paid the medal
## it won (and the medals below it) and, racing an AI opponent level, that level and the levels
## below it when you finish ahead of it (or it has not finished); each reward once per track and
## car. The finish panel shows what was paid and why (`payout`). The AI opponent is the shipped
## network of the track and car with its level's speed cap (opts.level, opts.cap); without a
## level the AI ghost is the car's own trained network and pays nothing.
##
## Sound (v6.12.0, audio/): the race plays its theme's music (SoundBank.RACE_MUSIC, a little lower
## than on the menu); the main car has its CarAudio (the engine synthesized from its rpm, tyres,
## ground, wind, walls, nitro) and so has the AI ghost (quieter, from where it is); the best-run
## ghost is silent. The countdown beeps (3, 2, 1, GO; holding the throttle revs the engine), each
## checkpoint and lap chimes, the finish rings and lowers the music, and a new medal or best time
## and an opened track follow it with their stingers.
##
## Physics runs at a fixed 60 Hz with an accumulator (the step the AI trains with); the
## frame draws the cars between the last two steps (render interpolation), so any display
## rate stays smooth. AI cars (watched or ghost) are not eliminated by walls: one that makes
## no progress for STUCK_TIME seconds is put back at its last checkpoint.
##
## Mode protocol (game/app.gd): setup(app, opts) before it joins the tree, enter() when it
## becomes the active mode, update(dt) every frame, exit() when it is left (then freed).
## opts: {track: BuiltTrack, driver: "human" | "ai", net: NeuralNetwork (AI and the AI ghost),
## ai_car: the car id the network drives (default the racer), ghost: bool (race the AI ghost),
## car: the player's car id (default: the picked car), return_to: Callable, level: the AI
## opponent's level id ("" or none: the car's own network), cap: its speed cap (m/s, INF none)}

const AiLink := preload("res://game/ai_link.gd")

const STEP := 1.0 / 60.0
const COUNTDOWN := 3.0
const STUCK_TIME := 3.0 # s without progress before an AI car is respawned
const PB_COLOR := Color("#8fd6ff") # the best-run ghost (the AI ghost is purple)
const AI_GHOST_COLOR := Color("#b36bff")
## (v6.26) s a finished lap's sector times stay on the minimap into the next lap
const HOLD_SECTORS := 4.0
const NOTE_TIME := 2.5 # s a HUD note (ghost on / off) stays up
const POPS_KEPT := 8 # score events kept for the HUD between two frames
const RESPAWN_AHEAD := 6 # samples a respawned car is moved past its checkpoint (12 m)
const MUSIC_DB := -3.0 # (v6.12) the race music's level against the menu's
const FINISH_DUCK_DB := -8.0 # the music under the finish panel
const STINGER_AT := 0.9 # s after the finish sound: the medal or best-time stinger

## The app shows the race HUD for this mode.
var uses_hud := true
## (v6.13) Plain Drive races the best-run ghost; Race the field (modes/field_mode.gd) doesn't.
var uses_pb := true
## (v6.33) The race's laps (-1: the track's own); an endurance race sets 10 to 40.
var race_laps := -1
## (v6.33) Paused (an endurance race: modes/field_mode.gd): nothing steps, the HUD reads PAUSED.
var paused := false
var app: GameApp
var track: BuiltTrack
var driver := "human"
var net: Object = null
## The car the AI network drives (Watch the AI: car_def is this car; the AI ghost).
var ai_def: Dictionary = {}
var with_ghost := false
## (v6.15) Nitro in this race: off in races against the AI (the AI ghost, the field), for everyone.
var nitro_on := true
## The AI opponent's level ("" : the player's own network, or no AI) and its speed cap (m/s).
var level := ""
var cap := INF
var car_def: Dictionary = {}
## (v6.11) the upgrade levels and spec of the main car (the player's, or the watched AI's) and of
## the AI ghost: the player's levels for the player's car and own network, Opponents.UPGRADES for an
## AI opponent (v6.25; stock before)
var levels: PackedInt32Array = Upgrades.stock()
## (v6.41) the car's cosmetics (SaveData.get_looks; {} for an opponent level's car)
var looks: Dictionary = {}
## (v6.39) the tyre compounds (sim/tyres.gd) of the main car and of the AI ghost: they wear as they go
var compound: int = Tyres.DEFAULT
var ai_compound: int = Tyres.DEFAULT
var car_spec: CarSpec = null
var ai_levels: PackedInt32Array = Upgrades.stock()
var ai_spec: CarSpec = null
var rec: Replay.GhostRecorder = null
var pb_shown := true
var medals: Dictionary = {}
var return_to: Callable
var ctrl := Car.Controls.new()

# nodes
var model: CarModel
var ghost_model: CarModel = null
var pb_model: CarModel = null
var camera: ChaseCamera
## (v6.10) mud and snow on the screen (a track with dirt or snow only)
var grime: ScreenGrime = null
## (v6.12) the sounds of the main car and of the AI ghost (null: none)
var car_audio: CarAudio = null
var ghost_audio: CarAudio = null

# the run
var car: Car
var race: RaceState
var record: Dictionary = {}       # your best with this car ({} none)
var medal_target: Variant = null  # the HUD's medal target, fixed for the run
var pb: Replay.GhostPlayer = null
var next_pb: Replay.GhostPlayer = null
var race_step := 0                # physics steps since GO: the clock the ghost replays on
var score: ScoreState = null
var score_events: Array = []
var best_score: Dictionary = {}
var note: Dictionary = {}         # {t, text} a HUD note, {} none
var ghost: Dictionary = {}        # the AI ghost: {car, race, ai, watch}, {} none
var watch: Dictionary = {}        # the stuck watchdog of the main car
var ai: Object = null             # the AI's driver (Watch the AI)
var ai_note := 0.0
var phase := "countdown"
var clock := COUNTDOWN
var go_timer := 0.0
var acc := 0.0
var ghost_text := ""
## The finish panel's state of the last finish ({} before), kept for tests.
var finish_state: Dictionary = {}
## (v6.26) the sectors (sim/sectors.gd): this run's clock, the track's records when it began (SaveData
## get_sectors), the best of each sector so far (records and this run), the HUD's cells for the lap,
## when the finished lap's cells give way to the next one's (race time; -1 none), and whether this
## run's sector times are saved yet (the player's runs only: at the finish, a restart or leaving)
var sectors: Sectors.Clock = null
var sector_rec: Array[Dictionary] = []
var sector_top := PackedFloat64Array()
var sector_cells: Array = []
var sector_hold := -1.0
var sectors_saved := true
## (v6.27) the cones along a track without barriers (sim/cones.gd; null on a track with walls), one set
## for every car of the race: a knocked cone stays down until a restart and costs the car that knocked
## it Cones.PENALTY s (RaceState.penalize); the world (world/track_mesh.gd) throws it aside
var cones: Cones = null
## Physics steps and wall-clock time spent in them (the e2e runs measure the script cost).
var steps_run := 0
var step_usec := 0

var _prev := {}       # "car" / "ghost" -> the pose before the last step
var _gates_done := -1
var _coast := Car.Controls.new()
var _spec_info: Dictionary = {}
var _rev_spec: Dictionary = {}


## Called by the app before the mode joins the tree.
func setup(p_app: GameApp, opts: Dictionary) -> void:
	app = p_app
	name = "PlayMode"
	track = opts.track
	driver = str(opts.get("driver", "human"))
	net = opts.get("net")
	with_ghost = bool(opts.get("ghost", false)) and net != null and driver == "human"
	nitro_on = true # (v6.31: yours against a single AI too; v6.15-v6.30 it was off there; field_mode.gd turns it off)
	level = str(opts.get("level", "")) if Opponents.rank(str(opts.get("level", ""))) >= 0 else ""
	cap = float(opts.get("cap", INF)) if (opts.get("cap") is float or opts.get("cap") is int) and float(opts.get("cap")) > 0.0 else INF
	# the player's car (opts.car or the one picked on the menu); the AI drives its network's car
	ai_def = Cars.get_car(str(opts.get("ai_car", Cars.DEFAULT_CAR)))
	var cid: String = str(opts.get("car", UiData.picked_car())) if driver == "human" else String(ai_def.id)
	car_def = Cars.get_car(cid)
	rec = Replay.GhostRecorder.new() if driver == "human" else null
	pb_shown = bool(UiData.get_setting("ghost"))
	medals = Medals.medal_times(track, car_def.id)
	return_to = opts.get("return_to", Callable()) if opts.get("return_to") is Callable else Callable()
	if not return_to.is_valid():
		return_to = app.show_menu
	# the AI ghost / the watched AI: an opponent level drives the AI's car (v6.25: Opponents.UPGRADES; it
	# was the stock car), the player's own network the player's car (its upgrades)
	# ((v6.38) your car, and your own network's, with your setup for this track: the wing turned down)
	ai_levels = Upgrades.race_levels(String(ai_def.id), track.id) if level == "" else Opponents.UPGRADES
	# ((v6.39) and on the tyres you chose for this track; an opponent level on Medium, the stock tyre)
	ai_compound = int(SaveData.get_setup(String(ai_def.id), track.id).compound) if level == "" else Tyres.DEFAULT
	ai_spec = Tyres.fit(Upgrades.spec(String(ai_def.id), ai_levels), ai_compound)
	levels = Upgrades.race_levels(String(car_def.id), track.id) if driver == "human" else ai_levels
	compound = int(SaveData.get_setup(String(car_def.id), track.id).compound) if driver == "human" else ai_compound
	car_spec = Tyres.fit(Upgrades.spec(String(car_def.id), levels), compound)
	# (v6.41) your car in the looks you gave it (your own network's too); an opponent level's car as it comes
	looks = SaveData.get_looks(String(car_def.id)) if driver == "human" or level == "" else {}
	var sp: CarSpec = car_spec
	_rev_spec = {"idle_rpm": sp.idle_rpm, "redline": sp.redline, "upshift_rpm": sp.upshift_rpm}
	cones = Cones.new(track) if track.open_edges else null


func enter() -> void:
	app.show_track(track)
	var world := app.world
	# the player's car (or the watched AI's) in its own colours; the AI ghost is its car in purple
	model = CarModel.new(car_def.id, {"levels": levels, "looks": looks}) # (v6.11: its upgrades show on the model; v6.41: its looks)
	world.add_child(model)
	car_audio = CarAudio.new(app.audio, car_def.id)
	model.add_child(car_audio)
	if with_ghost:
		ghost_model = CarModel.new(ai_def.id, {"ghost": true, "color": AI_GHOST_COLOR, "dust": true})
		world.add_child(ghost_model)
		ghost_audio = CarAudio.new(app.audio, ai_def.id, {"positional": true})
		ghost_model.add_child(ghost_audio)
	elif driver == "human" and uses_pb:
		# your best run on this track with this car (if there is one yet), drawn as that car
		pb = _load_pb()
		pb_model = CarModel.new(car_def.id, {"ghost": true, "color": PB_COLOR})
		pb_model.visible = false
		world.add_child(pb_model)
	camera = ChaseCamera.new()
	camera.name = "ChaseCamera"
	camera.set_track(track)
	world.add_child(camera)
	camera.make_current()
	if track.has_surfaces():
		grime = ScreenGrime.new(track)
		world.add_child(grime)
	app.audio.music(SoundBank.race_music(track.theme))
	app.audio.music_level(MUSIC_DB)
	_enter_view()
	var hud := app.ui.hud
	var cname: String = car_def.name
	hud.set_mode(_mode_text(cname))
	hud.set_minimap(track) # (v6.26)
	var keys: Array = []
	if driver == "human" and nitro_on:
		keys.append(["Shift", "nitro", "X / RB"])
	keys.append(["R", "restart", "View"])
	if driver == "human":
		keys.append(["Enter", "respawn", "B"])
	if pb_model != null:
		keys.append(["G", "ghost", "Y"])
	keys.append(["Esc", "menu", "Menu"])
	hud.set_keys(keys, app.input.pad_active)
	restart()


## The HUD's top line.
func _mode_text(cname: String) -> String:
	if with_ghost:
		var who := ("%s AI" % Opponents.level_name(level).to_upper()) if level != "" else "AI GHOST"
		var vs := "VS " + who if ai_def.id == car_def.id else "VS %s (%s)" % [who, ai_def.name]
		return "%s · %s · %s" % [vs, track.name, cname]
	return "%s · %s" % [track.name, cname]


## What the HUD and the finish panel call the AI car: "Pro AI", or "AI ghost" (the player's own network).
func ai_name() -> String:
	return "%s AI" % Opponents.level_name(level) if level != "" else "AI ghost"


## Hook for the AI view (watch_mode.gd).
func _enter_view() -> void:
	pass


func exit() -> void:
	_save_sectors()
	for a: CarAudio in [car_audio, ghost_audio]:
		if a != null and is_instance_valid(a):
			a.silence()
	app.audio.clear_queue()
	app.audio.duck(0.0)
	for n: Node in [model, ghost_model, pb_model, camera, grime]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_exit_view()
	app.ui.hud.hide_panel()


func _exit_view() -> void:
	pass


func restart() -> void:
	var tops := _save_sectors() # (v6.26: the sector times of the run left behind count; v6.32: its laps too)
	car = Car.new(track, track.start_idx, car_spec) # a full nitro tank (the player's upgrades, v6.11)
	car.fit_tyres(compound) # (v6.39) a new set of tyres
	if not nitro_on:
		car.nitro = 0.0 # (v6.15: no nitro in races against the AI)
	race = RaceState.new(track, race_laps)
	_new_sectors()
	if cones != null: # (v6.27) every cone standing again
		cones.reset()
		var tn: Object = app.world.track_node
		if tn != null:
			tn.call("reset_cones")
	_place_start()
	record = SaveData.get_record(track.id, car_def.id) if counts_for_records() else {} # your best with this car
	medal_target = _aim_for() # fixed for the run: the HUD ticks it at the finish if won
	# a best run saved during the last race is raced from now on
	if next_pb != null:
		pb = next_pb
		next_pb = null
	race_step = 0
	if rec != null:
		rec.reset()
		rec.add(0, car, true)
	# the player's style score (its points refill the nitro tank, not in a race against the AI); the AI
	# scores nothing
	score = ScoreState.new(track, nitro_on) if driver == "human" else null
	score_events.clear()
	best_score = SaveData.get_best_score(track.id, car_def.id) if score != null else {}
	note = {}
	if int(tops.get("points", 0)) > 0: # (v6.32) what the run left behind put in the top 10s
		note = {"t": NOTE_TIME, "text": "Top 10: %s, +%d points" % [_tops_count(tops), int(tops.points)]}
	if with_ghost:
		ghost = {"car": Car.new(track, track.start_idx, ai_spec), "race": RaceState.new(track), "ai": AiLink.driver(net, cap)}
		ghost.watch = _new_watch(ghost.car, 0.0)
		# (v6.27) its own cones, so its race is the one OpponentRace measures (the world shows its knocks)
		ghost.cones = Cones.new(track) if track.open_edges else null
		(ghost.car as Car).nitro = 0.0 # (v6.15: the AI races without nitro, as its levels were measured; v6.31: you have yours)
		(ghost.car as Car).fit_tyres(ai_compound)
		(ghost.ai as Object).set("refill", false)
	watch = _new_watch(car, 0.0)
	ai_note = 0.0
	phase = "countdown"
	clock = COUNTDOWN
	go_timer = 0.0
	acc = 0.0
	ghost_text = ""
	finish_state = {}
	app.ui.hud.hide_panel()
	app.ui.hud.reset_score()
	app.input.steer = 0.0
	_restart_view()
	_save_prev()
	model.reset_effects()
	if ghost_model != null:
		ghost_model.reset_effects() # (its dust, v6.10)
	camera.snap(car, track)
	if grime != null:
		grime.clear()
	_update_gates(true)
	# (v6.12) sound: the engines start over, the finish's stingers are dropped, the music comes back up,
	# and the countdown's first beep ("3")
	for a: CarAudio in [car_audio, ghost_audio]:
		if a != null:
			a.reset()
	app.audio.clear_queue()
	app.audio.duck(0.0)
	app.audio.play("count")


func _restart_view() -> void:
	pass


## (v6.13) Hook: put the car on its start (the field race: its grid slot, and the field's cars on theirs).
func _place_start() -> void:
	pass


## Back to the last checkpoint. The player keeps the speed they had there; a stuck AI restarts standing.
func respawn(standing: bool = false) -> void:
	if score != null:
		_add_score_events(score.respawn()) # (the player only: the AI scores nothing)
	if rec != null:
		rec.before_jump(race_step, car)
	respawn_car(car, race, track, not standing)
	if rec != null:
		rec.after_jump(race_step, car)
	app.input.steer = 0.0
	watch = _new_watch(car, race.time)
	_save_prev()
	camera.snap(car, track)
	if grime != null:
		grime.clear()
	if car_audio != null:
		car_audio.reset()
	app.audio.play("respawn")


func update(dt: float) -> void:
	var inp := app.input
	if inp.consume(["menu"]):
		return_to.call()
		return
	if inp.consume(["restart"]):
		restart()
	if driver == "human" and phase == "race" and inp.consume(["respawn"]):
		respawn()
	if pb_model != null and inp.consume(["ghost"]):
		toggle_ghost()
	inp.clear_pressed()
	if not note.is_empty():
		note.t = float(note.t) - dt
		if float(note.t) <= 0.0:
			note = {}

	acc += dt
	var t0 := Time.get_ticks_usec()
	while acc >= STEP:
		acc -= STEP
		_save_prev()
		fixed_step(STEP)
		steps_run += 1
	step_usec += Time.get_ticks_usec() - t0
	render(dt, acc / STEP)


func fixed_step(dt: float) -> void:
	if phase == "countdown":
		var shown := ceili(clock)
		clock -= dt
		if clock <= 0.0:
			phase = "race"
			go_timer = 0.8
			app.audio.play("go")
		elif ceili(clock) < shown:
			app.audio.play("count") # (2, 1; restart() beeps the 3)
		return
	if go_timer > 0.0:
		go_timer -= dt
	_race_step(dt)


## One race step after the countdown (modes/field_mode.gd steps its whole field instead).
func _race_step(dt: float) -> void:
	race_step += 1

	# --- the main car ---
	var c: Car.Controls
	if phase == "finished":
		c = roll_out(car, track, _coast)
	else:
		c = _drive(dt)
	car.step(track, c, dt)
	_cone_hits(car, race, driver == "human")
	if phase == "race":
		var events := race.update(car, dt)
		if score != null:
			_add_score_events(score.update(car, race, dt)) # before _on_finish, which shows the score
		if rec != null:
			rec.add(race_step, car, race.finished) # before _on_finish, which saves the run
		_sector_step()
		for ev: Dictionary in events:
			_on_gate(ev)
		_watchdog()
	if ai_note > 0.0:
		ai_note -= dt

	# --- the AI ghost ---
	if not ghost.is_empty():
		var gcar: Car = ghost.car
		var grace: RaceState = ghost.race
		var gc: Car.Controls = roll_out(gcar, track, _coast) if grace.finished else ghost.ai.call("drive", track, gcar, grace)
		gcar.step(track, gc, dt)
		_cone_hits(gcar, grace, false, ghost.cones)
		grace.update(gcar, dt)
		if not grace.finished and is_stuck(ghost.watch, gcar, grace):
			respawn_car(gcar, grace, track, false)
			ghost.watch = _new_watch(gcar, grace.time)
			_store_pose(_prev.ghost, gcar)


## (v6.27) The cones car `c` knocked over in its last step: each costs its race Cones.PENALTY s (none
## once it has finished) and the world throws it aside (unless it is down already). `mine`: the player's
## car, which gets the style score's event (a popup "Cone +0.5 s") and a knock. `own`: the car's own
## cones instead of the race's (the AI ghost's).
func _cone_hits(c: Car, r: RaceState, mine: bool, own: Cones = null) -> void:
	var pool: Cones = own if own != null else cones
	if pool == null:
		return
	var ks := pool.hit(c)
	if ks.is_empty():
		return
	var was_on := not r.finished
	var tn: Object = app.world.track_node
	for k in ks:
		r.penalize(Cones.PENALTY)
		if tn != null:
			tn.call("knock_cone", k, c.vx, c.vz)
	if mine and was_on:
		_cone_score(ks.size())


## (v6.27) The player knocked `count` cones over: the style score's event (the run is no longer clean;
## its popup says "Cone +0.5 s") and a knock.
func _cone_score(count: int) -> void:
	if score != null:
		_add_score_events(score.cones(count, count * Cones.PENALTY))
	app.audio.play("hit_light", {"db": -6.0})


## "0.5", "1", "1.5": a penalty in seconds, short.
static func _secs(v: float) -> String:
	return str(snappedf(v, 0.1)).trim_suffix(".0")


## The main car's controls for this step: the player's input (watch_mode.gd: the AI).
func _drive(dt: float) -> Car.Controls:
	return app.input.controls(dt, ctrl, car.speed)


## After a race step (watch_mode.gd: put a stuck AI back on the road).
func _watchdog() -> void:
	pass


func _on_gate(ev: Dictionary) -> void:
	var hud := app.ui.hud
	var gi: int = ev.gate_index
	var gate: Dictionary = race.gates[gi]
	var splits: Array = record.get("splits", [])
	var best: Variant = splits[gi] if gi < splits.size() else null
	var delta: Variant = float(ev.time) - float(best) if best != null else null
	var label: String
	if ev.kind == "cp":
		label = "SPLIT %d" % (int(gate.cp) + 1) # (v6.27: "CP %d" before; no checkpoint gates or counter now)
		app.audio.play("checkpoint")
	elif ev.kind == "lap":
		label = "LAP %d" % (int(gate.lap) + 1)
		app.audio.play("lap")
	else:
		label = "FINISH"
	hud.split(label, ev.time, delta)
	if not ghost.is_empty():
		var gs: PackedFloat64Array = (ghost.race as RaceState).splits
		ghost_text = ("%s %s" % [ai_name(), RaceState.format_delta(float(ev.time) - gs[gi])]) if gi < gs.size() else "%s behind you" % ai_name()
	_update_gates(ev.kind != "cp")
	if ev.kind == "finish":
		_on_finish()


func _on_finish() -> void:
	phase = "finished"
	model.celebrate() # the driver's fist pump (reset_effects() on restart ends it)
	var t: float = race.finish_time
	var s := {"title": "AI finished" if driver == "ai" else "Finish", "time": t, "ai": driver == "ai"}
	if driver == "human" and not counts_for_records():
		# (v6.33) an endurance race: its laps and sectors go in the top 10s and it pays its place and score;
		# no record, medal, ghost or opened track (those are for the track's own laps)
		s.payout = _finish_payout(t, s)
		s.score = _score_state(false)
		_tops_payout(s.payout, _save_sectors())
	elif driver == "human":
		var is_record := SaveData.submit_record(track.id, car_def.id, t, race.splits, levels)
		var prev: Variant = record.get("time")
		s.medal = _medal_line(t, prev)
		if is_record:
			s.record = {"prev": prev}
			s.ghost_note = _save_run(t)
		else:
			s.best = {"car": car_def.name, "time": prev}
		var nx := _next_medal(t, t if is_record else prev)
		if not nx.is_empty():
			s.next = nx
		s.payout = _finish_payout(t, s)
		# bronze or better opens the next track (v6.8.0, sim/unlocks.gd)
		var opened := Unlocks.claim(track.id, String(s.payout.medal))
		if opened != "":
			s.unlocked = {"id": opened, "name": String(Tracks.def(opened).get("name", opened)),
				"number": UiFormat.track_number(Tracks.index_of(opened)), "medal": Unlocks.MEDAL, "from": track.name}
			UiData.mark_new_track(opened)
		s.score = _score_state()
		record = SaveData.get_record(track.id, car_def.id)
		# (v6.26) the run's sector times: those that beat the track's records (any car's) are kept;
		# (v6.32) its laps and sectors go in the track's top 10s, each place paying points
		var tops := _save_sectors()
		var better: PackedInt32Array = tops.get("records", PackedInt32Array())
		if not better.is_empty():
			var names := PackedStringArray()
			for k in better:
				names.append(Sectors.name(k))
			var l: Array = s.get("lines", [])
			l.append("New sector record%s: %s (any car on this track)" % ["s" if names.size() > 1 else "", ", ".join(names)])
			s.lines = l
		_tops_payout(s.payout, tops)
	else:
		s.medal = _medal_line(t, null)
		if not record.is_empty():
			s.best = {"car": car_def.name, "time": record.time}
	_cone_line(s, race)
	if race.lap_times.size() > 1:
		s.laps = Array(race.lap_times)
	s.pad = app.input.pad_connected # name the gamepad buttons too
	finish_state = s
	app.ui.hud.show_panel(s)
	_finish_sounds(s)


## (v6.27) On a track with cones, the finish panel's line on them: how many the run knocked over and
## the time they added (the time shown includes it).
func _cone_line(s: Dictionary, r: RaceState) -> void:
	if cones == null:
		return
	var l: Array = s.get("lines", [])
	if r.penalties == 0:
		l.append("No cones knocked over")
	else:
		l.append("%d cone%s knocked over: +%s s (in the time)" % [r.penalties, "" if r.penalties == 1 else "s", _secs(r.penalty)])
	s.lines = l


## The run's payout (and, racing the AI car, the line saying who won, in `s`).
func _finish_payout(t: float, s: Dictionary) -> Dictionary:
	var won := false
	if not ghost.is_empty():
		var gr: RaceState = ghost.race
		won = not gr.finished or t <= gr.finish_time
		if gr.finished:
			var by := absf(gr.finish_time - t)
			s.lines = ["%s: %s, %s" % [ai_name(), RaceState.format_time(gr.finish_time),
				("you win by %s s!" % JsMath.to_fixed(by, 3)) if won else ("the AI wins by %s s" % JsMath.to_fixed(by, 3))]]
		else:
			s.lines = ["%s hasn't finished: you win!" % ai_name()]
	return _payout(t, level if won else "")


## (v6.12) The finish rings and the music goes down under the finish panel; then a new medal (or,
## without one, a new best time) gets its stinger, and an opened track its own after that.
func _finish_sounds(s: Dictionary) -> void:
	var au := app.audio
	au.play("finish")
	au.duck(FINISH_DUCK_DB)
	var at := STINGER_AT
	var m: Dictionary = s.get("medal", {})
	if driver == "human" and bool(m.get("new", false)):
		au.play_after("medal", at)
		at += 1.6
	elif driver == "human" and s.has("record"):
		au.play_after("best", at)
		at += 1.3
	if s.has("unlocked"):
		au.play_after("unlock", at)


## Pay the run (Economy.claim): the medal time `t` won and the AI level `beaten` ("" none). The
## finish panel's payout: {items [{id, kind, label, money, points}], money, points, money_total,
## points_total, repeat [reward ids earned before], medal (the run's), level (the AI raced, "" none),
## won (beat it)}.
func _payout(t: float, beaten: String) -> Dictionary:
	var medal := Medals.medal_for(medals, t)
	var under := Economy.under_ms(float(medals.get("author", 0.0)), t)
	var p := Economy.claim(track.id, car_def.id, medal, beaten, "", 0, under, score.total if score != null else 0)
	p.medal = medal
	p.level = level
	p.won = beaten != ""
	return p


## Queue score events for the HUD's popups (only the last few are kept between frames).
func _add_score_events(events: Array) -> void:
	if events.is_empty():
		return
	score_events.append_array(events)
	if score_events.size() > POPS_KEPT:
		score_events = score_events.slice(score_events.size() - POPS_KEPT)


## The finish panel's score: total, breakdown, the nitro it refilled and the best score for
## this track and car (saved if beaten; (v6.33) `keep` false: not saved, an endurance race's).
func _score_state(keep: bool = true) -> Dictionary:
	var sc := score
	var prev := best_score
	var is_best := SaveData.submit_score(track.id, car_def.id, sc.total) if keep else false
	var now := SaveData.get_best_score(track.id, car_def.id)
	best_score = now if not now.is_empty() else prev
	var rows: Array = []
	for r: Dictionary in sc.breakdown():
		rows.append({"label": r.label, "note": r.note, "points": r.points})
	return {
		"total": sc.total, "new_best": is_best, "prev": int(prev.score) if not prev.is_empty() else -1,
		"car": car_def.name, "rows": rows, "nitro_earned": sc.nitro_earned, "nitro_lost": sc.nitro_earned - sc.nitro,
		"nitro_off": not nitro_on,
	}


## (v6.39) The HUD's tyre note: {name, grip (the share of new grip left)} once the tyres have started to
## wear (in long races), else null (hidden).
func _tyre_state() -> Variant:
	if car == null or car.tyre_compound < 0 or car.tyre_grip >= 1.0:
		return null
	return {"name": String(Tyres.def(car.tyre_compound).name), "grip": car.tyre_grip}


## (v6.33) Whether this run counts for the records, medals, ghost and unlocks (false: an endurance race,
## whose laps aren't the track's own).
func counts_for_records() -> bool:
	return race_laps < 0


## The HUD's medal target for this run: the next medal above your best time ({medal, time};
## all: every medal won), or null.
func _aim_for() -> Variant:
	if medals.is_empty() or driver != "human" or not counts_for_records():
		return null
	var n := Medals.next_medal(medals, float(record.get("time", INF)))
	return n if not n.is_empty() else {"medal": "author", "time": float(medals.author), "all": true}


## The medal time `t` earns ({got, new} / {got: "", bronze} / {} no medal times); NEW when it
## beats the medal of the best time before (`prev`; never for the AI).
func _medal_line(t: float, prev: Variant) -> Dictionary:
	if medals.is_empty():
		return {}
	var got := Medals.medal_for(medals, t)
	if got == "":
		return {"got": "", "bronze": float(medals.bronze)}
	var had := Medals.medal_for(medals, float(prev) if prev != null else INF)
	var is_new := driver == "human" and (had == "" or Medals.ORDER.find(got) < Medals.ORDER.find(had))
	return {"got": got, "new": is_new}


## The next medal above best time `best` ({medal, time}; none before the first medal).
func _next_medal(_t: float, best: Variant) -> Dictionary:
	var b := float(best) if best != null else INF
	if Medals.medal_for(medals, b) == "":
		return {}
	return Medals.next_medal(medals, b)


## The best-run ghost saved for this track and the player's car, ready to play, or null.
func _load_pb() -> Replay.GhostPlayer:
	var cid: String = car_def.id
	var laps: int = race.laps if race != null else (track.laps if track.closed else 1)
	var g := Replay.unpack_ghost(SaveData.load_ghost(track.id, cid), track, laps, cid)
	return Replay.GhostPlayer.new(g) if not g.is_empty() else null


## Save the run that just set a personal best as the ghost of this track and car. Returns the
## line for the finish panel.
func _save_run(time: float) -> String:
	var cid: String = car_def.id
	if rec == null or rec.full:
		return "Run too long to keep as a ghost"
	var data := Replay.pack_ghost(rec, {"track": track, "laps": race.laps, "time": time, "car": cid, "up": levels, "penalty": race.penalty})
	if not SaveData.save_ghost(track.id, cid, data):
		return "Ghost not saved: the save file can't be written"
	var g := Replay.unpack_ghost(data, track, race.laps, cid)
	# the ghost that is still racing keeps going; the new one starts with the next race
	if not g.is_empty():
		next_pb = Replay.GhostPlayer.new(g)
	if not pb_shown:
		return "Ghost saved (ghosts are off: %s)" % ('tick "Race my best-run ghost" on the menu' if with_ghost
			else "%s shows it" % ("Y" if app.input.pad_active else "G"))
	return "Ghost saved: race it in Drive" if with_ghost else "Ghost saved: race it with R"


func toggle_ghost() -> void:
	var k := "Y" if app.input.pad_active else "G"
	# nothing to show yet: the remembered setting stays as it is (a best time can lack a ghost
	# when its run was too long to keep or the save failed)
	if pb == null and next_pb == null:
		note = {"t": NOTE_TIME, "text": "No ghost: beat your best to save one" if not record.is_empty()
			else "No %s ghost yet: set a best time first" % car_def.name}
		return
	pb_shown = not pb_shown
	UiData.set_setting("ghost", pb_shown)
	note = {"t": NOTE_TIME, "text": ("Ghost on (%s)" if pb_shown else "Ghost off (%s)") % k}


## Colour the checkpoint gates: passed this lap = green, next = cyan.
func _update_gates(force: bool) -> void:
	var n := track.cp_samples.size()
	var done := n if race.finished else race.cp_in_lap()
	if not force and done == _gates_done:
		return
	_gates_done = done
	for k in n:
		app.world.set_checkpoint_state(k, "passed" if k < done else ("next" if k == done else "idle"))


func _save_prev() -> void:
	if not _prev.has("car"):
		_prev.car = {}
	_store_pose(_prev.car, car)
	if not ghost.is_empty():
		if not _prev.has("ghost"):
			_prev.ghost = {}
		_store_pose(_prev.ghost, ghost.car)


static func _store_pose(p: Dictionary, c: Car) -> void:
	p.x = c.x
	p.y = c.y
	p.z = c.z
	p.yaw = c.yaw
	p.pitch = c.pitch
	p.roll = c.roll
	p.steer_angle = c.steer_angle
	p.wheel_rot = c.wheel_rot


func render(dt: float, alpha: float) -> void:
	model.update(car, _prev.get("car"), alpha, dt, track)
	var view: CarEffects.Pose = model.pose # the car between the last two steps
	camera.update(view, dt, track)
	var cam := camera.global_position
	var at := Vector3(view.x, view.y, view.z)
	if not ghost.is_empty():
		ghost_model.update(ghost.car, _prev.get("ghost"), alpha, dt, track)
		var gp := ghost_model.pose
		ghost_model.set_fade(CarModel.ghost_fade(Vector3(gp.x, gp.y, gp.z), at, cam, true))
	if pb_model != null:
		# the frame shows the car between the last two steps: race time (race_step - 1 + alpha)
		# steps; after its finish the ghost is gone
		var on := pb != null and pb_shown and pb.pose(maxf(0.0, race_step - 1 + alpha))
		if on:
			pb_model.update(pb.car, null, 1.0, dt, track)
			var pp := pb_model.pose
			pb_model.set_fade(CarModel.ghost_fade(Vector3(pp.x, pp.y, pp.z), at, cam, true))
		else:
			pb_model.set_fade(0.0)
	_render_others(dt, alpha, at, cam)
	# (v6.12) the cars' sounds; in the countdown the throttle revs the player's engine
	if car_audio != null:
		var rev := -1.0
		if phase == "countdown" and driver == "human":
			rev = maxf(1.0 if app.input.is_down("accelerate") else 0.0, app.input.pad_throttle)
		car_audio.update(car, track, dt, rev)
	if ghost_audio != null and not ghost.is_empty():
		ghost_audio.update(ghost.car, track, dt)
	if grime != null:
		# mud and snow on the screen: from the car the camera follows and the AI car close ahead
		grime.update(dt, view, track, _grime_ahead(view))
	_render_view(view)
	_render_hud(dt)


## (v6.13) Hook: draw the other cars of the race (the field race's AI); `at` is where the main car is
## drawn, `cam` the camera.
func _render_others(_dt: float, _alpha: float, _at: Vector3, _cam: Vector3) -> void:
	pass


## The dust or spray of the car ahead that reaches the screen (ScreenGrime.ahead_of): the AI car
## (the field race: any car of the field).
func _grime_ahead(view: CarEffects.Pose) -> Vector2:
	if not ghost.is_empty():
		return ScreenGrime.ahead_of(view, ghost_model.pose, track)
	return Vector2.ZERO


## (v6.13) Hook: more for the HUD's state (the field race: its positions).
func _hud_extra(_s: Dictionary) -> void:
	pass


# ---------------------------------------------------------------- sectors (v6.26.0)

## A new run's sector clock, the records it is measured against and the HUD's cells.
func _new_sectors() -> void:
	sectors = Sectors.Clock.new(track, race.laps)
	sector_rec = SaveData.get_sectors(track.id)
	sector_top = PackedFloat64Array()
	for k in Sectors.COUNT:
		sector_top.append(float(sector_rec[k].time) if not sector_rec[k].is_empty() else INF)
	sector_cells = _lap_cells()
	sector_hold = -1.0
	sectors_saved = driver != "human"


static func _lap_cells() -> Array:
	return [{"state": "now"}, {"state": "next"}, {"state": "next"}]


## After the race step: the sectors the car finished (each one green on the HUD when it is the fastest
## yet, records and this run alike); a finished lap's cells stay up HOLD_SECTORS s into the next lap.
func _sector_step() -> void:
	if sectors == null:
		return
	if sector_hold >= 0.0 and race.time >= sector_hold:
		sector_hold = -1.0
		sector_cells = _lap_cells()
	for ev: Dictionary in sectors.update(car.prog, race.time):
		var k: int = ev.sector
		if k == 0 and sector_hold >= 0.0:
			sector_hold = -1.0
			sector_cells = _lap_cells()
		var best: bool = float(ev.time) < sector_top[k]
		if best:
			sector_top[k] = float(ev.time)
		sector_cells[k] = {"time": float(ev.time), "state": "best" if best else "done"}
		if k < Sectors.COUNT - 1:
			sector_cells[k + 1] = {"state": "now"}
		elif sectors.sector() < Sectors.COUNT:
			sector_hold = race.time + HOLD_SECTORS


## Keep this run's sector times where they beat the track's records (the player's runs, once) and,
## (v6.32) with its laps, put them in the track's top-10 lists, paying their places (SaveData
## submit_tops: {laps, sectors, records, points, points_total}; {} when there was nothing to keep).
func _save_sectors() -> Dictionary:
	if sectors_saved or sectors == null:
		return {}
	sectors_saved = true
	return SaveData.submit_tops(track.id, car_def.id, race.lap_times, sectors.times, levels)


## (v6.32) The finish panel's payout gets one item per top-10 list the run made (kind "top", points
## only): "Top 10 laps: 1st, 4th" +43.
func _tops_payout(p: Dictionary, tops: Dictionary) -> void:
	if tops.is_empty() or int(tops.get("points", 0)) <= 0:
		return
	var lists: Array = [tops.laps]
	lists.append_array(tops.sectors)
	var items: Array = p.get("items", [])
	for i in lists.size():
		var places: PackedInt32Array = lists[i]
		if places.is_empty():
			continue
		var names := PackedStringArray()
		var pts := 0
		for pl: int in places:
			names.append(Field.place_name(pl))
			pts += TopLists.points_for(pl)
		items.append({"id": "top-" + TopLists.LISTS[i], "kind": "top", "money": 0, "points": pts,
			"label": "Top 10 %s: %s" % ["laps" if i == 0 else TopLists.list_name(i), ", ".join(names)]})
	p.items = items
	p.points = int(p.get("points", 0)) + int(tops.points)
	p.points_total = int(tops.points_total)


## (v6.32) "2 laps, 3 sectors": how many of a run's times made a top 10.
static func _tops_count(tops: Dictionary) -> String:
	var n_laps: int = (tops.get("laps", PackedInt32Array()) as PackedInt32Array).size()
	var n_sec := 0
	for pl: Variant in tops.get("sectors", []):
		n_sec += (pl as PackedInt32Array).size()
	var parts := PackedStringArray()
	if n_laps > 0:
		parts.append("%d lap%s" % [n_laps, "" if n_laps == 1 else "s"])
	if n_sec > 0:
		parts.append("%d sector time%s" % [n_sec, "" if n_sec == 1 else "s"])
	return ", ".join(parts)


## The minimap's cars: yours (or the watched AI's) and the AI ghost (field_mode.gd: the field).
func _map_cars() -> Array:
	var out: Array = [{"x": car.x, "z": car.z, "me": true}]
	if not ghost.is_empty():
		out.append({"x": (ghost.car as Car).x, "z": (ghost.car as Car).z, "color": AI_GHOST_COLOR})
	return out


func _minimap_state() -> Dictionary:
	if sectors == null:
		return {}
	var recs: Array = []
	for k in Sectors.COUNT:
		recs.append(sector_top[k] if is_finite(sector_top[k]) else null)
	return {"sector": sectors.sector(), "cells": sector_cells, "records": recs, "cars": _map_cars()}


## The HUD of this frame.
func _render_hud(dt: float) -> void:
	var hud := app.ui.hud
	if paused:
		hud.countdown("PAUSED")
	elif phase == "countdown":
		hud.countdown(str(ceili(clock)))
	elif go_timer > 0.0:
		hud.countdown("GO!")
	else:
		hud.countdown("")
	_update_gates(false)
	var live: Variant = null
	var sc: Variant = null
	if score != null:
		var l := score.live()
		live = l if not l.is_empty() else null
		sc = {"total": score.total, "mult": score.multiplier(), "live": live}
	var gt := ghost_text
	if ai_note > 0.0:
		gt = "AI was stuck: back to its last checkpoint"
	elif not note.is_empty():
		gt = note.text
	var s := {
		"time": race.finish_time if race.finished else race.time,
		"lap": race.lap(),
		"laps": race.laps,
		"sprint": not track.closed,
		"speed": car.speed,
		"gear": car.gear,
		"rpm": car.rpm,
		"spec": _rev_spec, # the rev bar's scale
		"nitro": car.nitro if nitro_on else null, # (v6.15: the watched AI's tank too; none in an AI race)
		"nitro_off": not nitro_on,
		"boosting": car.boosting,
		"score": sc, # none when watching the AI
		"best": record.get("time"),
		"medal": medal_target,
		"finished": race.finished,
		"ghost_text": gt,
		"pad": app.input.pad_active, # key hints name the gamepad buttons
		"minimap": _minimap_state(), # (v6.26)
		"tyres": _tyre_state(), # (v6.39)
	}
	_hud_extra(s)
	hud.update(s, dt)
	if not score_events.is_empty():
		hud.score_pops(score_events)
		score_events = []


## Hook for the AI view (sensor rays, the network): watch_mode.gd.
func _render_view(_view: CarEffects.Pose) -> void:
	pass


# ---------------------------------------------------------------- helpers (playMode.js)

## Progress watchdog for an AI car (`time`: the race time now).
static func _new_watch(c: Car, time: float) -> Dictionary:
	return {"best": c.prog, "at": time}


## True when the car has made no real progress for STUCK_TIME seconds of race time.
static func is_stuck(w: Dictionary, c: Car, r: RaceState) -> bool:
	if c.prog > float(w.best) + 2.0:
		w.best = c.prog
		w.at = r.time
		return false
	return r.time - float(w.at) > STUCK_TIME


## Put a car back at its last checkpoint (or the start), with the speed it had there or
## standing. It reappears RESPAWN_AHEAD samples past the gate with the same offset and angle
## to the road it had when it crossed it.
static func respawn_car(c: Car, r: RaceState, t: BuiltTrack, keep_speed: bool) -> void:
	var s: Dictionary = r.respawn
	if s.is_empty():
		c.place(t, t.start_idx)
		return
	var i: int = s.idx
	var j := i + RESPAWN_AHEAD
	var laps: int = s.laps
	if t.closed and j >= t.N:
		j -= t.N
		laps += 1
	if not t.closed:
		j = mini(j, mini(t.finish_idx - 1, t.count - 2))
	var lat: float = (float(s.x) - t.px[i]) * t.nx[i] + (float(s.z) - t.pz[i]) * t.nz[i]
	var turn: float = atan2(t.tx[j], t.tz[j]) - atan2(t.tx[i], t.tz[i])
	turn = atan2(sin(turn), cos(turn))
	var co := cos(turn)
	var si := sin(turn) # rotate the velocity with the road (+ = left)
	var vx: float = float(s.vx) * co + float(s.vz) * si if keep_speed else 0.0
	var vz: float = -float(s.vx) * si + float(s.vz) * co if keep_speed else 0.0
	c.place(t, j, {"x": t.px[j] + t.nx[j] * lat, "z": t.pz[j] + t.nz[j] * lat, "yaw": float(s.yaw) + turn,
		"vx": vx, "vz": vz, "idx": j, "laps": laps})


## After the finish: follow the road and brake to a stop (never into reverse), then coast.
## Sprints brake hard: the road ends 250 m after the finish line. The car keeps its own lane
## (at least 2.5 m inside the barrier) instead of aiming at the centre line.
static func roll_out(c: Car, t: BuiltTrack, out: Car.Controls) -> Car.Controls:
	var look := maxi(3, JsMath.roundi((6.0 + c.speed * 0.3) / t.seg_len))
	var i := (c.idx + look) % t.N if t.closed else mini(t.count - 1, c.idx + look)
	var room := maxf(0.0, t.hw[i] - 2.5)
	var lat := clampf(c.lat, -room, room)
	var gx: float = t.px[i] + t.nx[i] * lat - c.x
	var gz: float = t.pz[i] + t.nz[i] * lat - c.z
	var fx := sin(c.yaw)
	var fz := cos(c.yaw)
	var ang := atan2(gx * fz - gz * fx, gx * fx + gz * fz)
	out.steer = clampf(2.5 * ang, -1.0, 1.0) if c.forward_speed > 1.0 else 0.0
	out.throttle = ((-0.5 if t.closed else -1.0) if c.speed > 2.0 and c.forward_speed > 0.0 else 0.0)
	out.handbrake = false
	out.nitro = 0.0
	return out
