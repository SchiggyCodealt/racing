extends RefCounted
## test_game.gd: headless checks of the game shell (game/, modes/): the input layer (InputMap
## actions, keyboard steering ramps, the stick and trigger curves, key presses), the save data
## wiring of the interface (UiData -> SaveData), the app's mode switching and the race modes'
## helpers (respawn, roll-out, the stuck watchdog, a short race through the play mode), and
## (v6.5.0) the career in the app: the car shop, races against the AI opponents and their payout;
## (v6.7.0) the terminal's commands (game/terminal.gd: every command, bad input, Tab, the save file)
## and the terminal in the app (opened from the menu and the settings, the menu redrawn, ` in a race);
## (v6.11.0) car upgrades: the garage in the app (bought at once, money short, a
## locked car, the top level), the races driving the upgraded car (the AI opponents stock), and the
## terminal's upgrade and buy <car> <part>; (v7.1.0) the pause and the results as the race modes open them,
## with real key and gamepad presses (their looks and words: tests/test_race_ui.gd); (v6.12.0) sound: the buses and their limiter, the volume
## settings (applied, saved, read back, old files), the background mute, the sound files, pooled
## effects, the music's cross-fade and ducking, and in the app the sounds of the countdown, the
## checkpoints, a wall hit, the finish and its stinger, the shop's cash and refusals, the menu's
## clicks (all on the dummy audio driver: headless, nothing is heard and nothing is printed).
## The real game under a display is checked by tests/e2e/game_e2e.gd.

const AiLink := preload("res://game/ai_link.gd")
const PlayMode := preload("res://modes/play_mode.gd")
const Terminal := preload("res://game/terminal.gd")
const SAVE := "user://test_game_save.json"


func run(t) -> bool:
	_input(t)
	_save_wiring(t)
	_helpers(t)
	CarAudio.off = true # (these races are long and run inside one frame of the engine; _app_audio turns it on)
	_app(t)
	CarAudio.off = false
	_terminal(t)
	_terminal_upgrades(t)
	_audio(t)
	UiData.reset()
	SaveData.use_file(SaveData.DEFAULT_PATH)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	return true


func _key(k: Key, down: bool = true, shift: bool = false) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	e.shift_pressed = shift
	return e


func _input(t) -> void:
	t.section("input: InputMap actions")
	GameInput.setup_actions()
	var missing := []
	for a: String in GameInput.ACTIONS:
		if not InputMap.has_action(a):
			missing.append(a)
	t.check(missing.is_empty(), "every action exists (%d): %s" % [GameInput.ACTIONS.size(), missing])
	var binds := {
		"steer_left": [KEY_LEFT, KEY_A], "steer_right": [KEY_RIGHT, KEY_D], "accelerate": [KEY_UP, KEY_W], "brake": [KEY_DOWN, KEY_S],
		"handbrake": [KEY_SPACE], "nitro": [KEY_SHIFT], "restart": [KEY_R], "respawn": [KEY_ENTER, KEY_BACKSPACE, KEY_KP_ENTER],
		"ghost": [KEY_G], "menu": [KEY_ESCAPE], "menu_accept": [KEY_ENTER, KEY_SPACE], "menu_back": [KEY_ESCAPE, KEY_BACKSPACE],
		"menu_terminal": [KEY_QUOTELEFT],
	}
	var bad := []
	for a: String in binds:
		for k: Key in binds[a]:
			if not InputMap.event_is_action(_key(k), a):
				bad.append("%s:%s" % [a, OS.get_keycode_string(k)])
	t.check(bad.is_empty(), "keys map to their actions %s" % [bad])
	t.check(InputMap.event_is_action(_key(KEY_A, true, true), "steer_left") and InputMap.event_is_action(_key(KEY_W, true, true), "accelerate"),
		"steering and throttle keys still count with Shift (nitro) held")
	var pad := {"handbrake": JOY_BUTTON_A, "respawn": JOY_BUTTON_B, "nitro": JOY_BUTTON_X, "ghost": JOY_BUTTON_Y, "view": JOY_BUTTON_LEFT_SHOULDER,
		"restart": JOY_BUTTON_BACK, "menu": JOY_BUTTON_START, "steer_left": JOY_BUTTON_DPAD_LEFT, "steer_right": JOY_BUTTON_DPAD_RIGHT}
	bad = []
	for a: String in pad:
		var e := InputEventJoypadButton.new()
		e.button_index = pad[a]
		e.pressed = true
		e.device = 2
		if not InputMap.event_is_action(e, a):
			bad.append(a)
	var rb := InputEventJoypadButton.new()
	rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	rb.pressed = true
	t.check(bad.is_empty() and InputMap.event_is_action(rb, "nitro"), "pad buttons map to their actions on any pad (RB nitro too) %s" % [bad])
	var ax := InputEventJoypadMotion.new()
	ax.axis = JOY_AXIS_LEFT_X
	ax.axis_value = -0.7
	var tr := InputEventJoypadMotion.new()
	tr.axis = JOY_AXIS_TRIGGER_RIGHT
	tr.axis_value = 0.6
	t.check(ax.is_action_pressed("pad_steer_left") and not ax.is_action_pressed("pad_steer_right") and tr.is_action_pressed("pad_throttle") and
		is_equal_approx(ax.get_action_strength("pad_steer_left"), 0.7), "stick and trigger axes map to the analogue actions (no dead zone of their own)")

	t.section("input: curves (input.js stickCurve / triggerValue)")
	t.check(GameInput.stick_curve(0.1) == 0.0 and GameInput.stick_curve(-0.12) == 0.0, "stick dead zone 0.12")
	t.check(is_equal_approx(GameInput.stick_curve(0.96), 1.0) and is_equal_approx(GameInput.stick_curve(-1.0), -1.0), "full lock from 0.96")
	t.check(absf(GameInput.stick_curve(0.5) - pow((0.5 - 0.12) / 0.84, 1.5)) < 1e-12 and absf(GameInput.stick_curve(0.5) - 0.304) < 0.01,
		"half travel ~ 0.30 steer (%.3f)" % GameInput.stick_curve(0.5))
	t.check(GameInput.trigger_value(0.03) == 0.0 and is_equal_approx(GameInput.trigger_value(1.0), 1.0) and
		absf(GameInput.trigger_value(0.52) - 0.5) < 1e-9, "trigger rest noise under 0.04 ignored, scaled to 0..1")

	t.section("input: keyboard steering ramps (input.js controls)")
	var inp := GameInput.new()
	var c := Car.Controls.new()
	inp.held = {"steer_left": true}
	for i in 6:
		inp.controls(1.0 / 60.0, c, 0.0)
	t.check(absf(c.steer - 7.0 * 6.0 / 60.0) < 1e-9, "at a standstill a key builds 7 /s (%.3f after 0.1 s)" % c.steer)
	inp.steer = 0.0
	for i in 6:
		inp.controls(1.0 / 60.0, c, 60.0)
	t.check(absf(c.steer - 3.2 * 6.0 / 60.0) < 1e-9, "from 50 m/s it builds 3.2 /s (%.3f)" % c.steer)
	inp.steer = 0.0
	for i in 6:
		inp.controls(1.0 / 60.0, c, 25.0)
	t.check(absf(c.steer - (7.0 + (3.2 - 7.0) * 0.5) * 0.1) < 1e-9, "half way at 25 m/s (%.3f)" % c.steer)
	for i in 60:
		inp.controls(1.0 / 60.0, c, 25.0)
	t.check(c.steer == 1.0, "held: full lock")
	inp.held = {"steer_right": true}
	inp.controls(1.0 / 60.0, c, 25.0)
	t.check(absf(c.steer - (1.0 - 10.0 / 60.0)) < 1e-9, "reversing turns back at 10 /s")
	inp.held = {}
	inp.steer = 0.5
	inp.controls(0.05, c, 25.0)
	t.check(is_equal_approx(c.steer, 0.0), "released: back to the centre at 10 /s")
	inp.held = {"accelerate": true, "handbrake": true, "nitro": true}
	inp.controls(1.0 / 60.0, c, 0.0)
	t.check(c.throttle == 1.0 and c.handbrake and c.nitro == 1.0, "↑ throttle, Space handbrake, Shift nitro")
	inp.held = {"brake": true}
	inp.pad_throttle = 0.4
	inp.controls(1.0 / 60.0, c, 0.0)
	t.check(is_equal_approx(c.throttle, 0.4 - 1.0), "keyboard and pad together: throttle = max(keys, RT) - max(keys, LT)")
	inp.held = {"steer_left": true}
	inp.steer = 0.0
	inp.pad_steer = -0.6
	inp.pad_throttle = 0.0
	inp.controls(1.0 / 60.0, c, 0.0)
	t.check(c.steer == -0.6, "steering: the stronger of keyboard and stick")
	inp.pad_steer = 0.0
	var fed := [0]
	inp.feed = func(_s: float) -> void:
		fed[0] += 1
		inp.pad_steer = 0.25
	inp.held = {}
	inp.steer = 0.0
	inp.controls(1.0 / 60.0, c, 0.0)
	t.check(fed[0] == 1 and c.steer == 0.25, "feed (the e2e autopilot) is asked once per step")
	inp.feed = Callable()

	t.section("input: presses (consume once, no repeat)")
	inp.clear_pressed()
	inp._input(_key(KEY_R))
	t.check(inp.consume(["restart"]) and not inp.consume(["restart"]), "R: one 'restart' press, consumed once")
	inp._input(_key(KEY_ENTER))
	t.check(inp.pressed.has("respawn") and inp.pressed.has("Enter") and inp.pressed.has("menu_accept"), "Enter: respawn, menu_accept and the menu's Enter")
	inp.clear_pressed()
	var echo := _key(KEY_G)
	echo.echo = true
	inp._input(echo)
	t.check(not inp.pressed.has("ghost"), "a key's auto-repeat is not a press")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_Y
	b.pressed = true
	inp._input(b)
	t.check(inp.consume(["ghost"]), "pad Y: ghost")
	inp.free()


func _save_wiring(t) -> void:
	t.section("save data wiring (UiData -> SaveData)")
	var path := SAVE
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	UiData.reset()
	UiData.store.records["rookie-oval|racer"] = {"time": 99.0}
	t.check(UiData.record("rookie-oval", "racer") != null, "before wiring: the in-memory store")
	UiData.use_save_data(true)
	t.check(UiData.record("rookie-oval", "racer") == null and UiData.best_score("rookie-oval", "racer") == -1 and
		not UiData.has_ghost("rookie-oval", "racer"), "wired: an empty save file has no records, scores or ghosts")
	SaveData.submit_record("rookie-oval", "racer", 130.5, [40.0, 80.0, 130.5])
	SaveData.submit_score("rookie-oval", "racer", 12345.0)
	var r: Variant = UiData.record("rookie-oval", "racer")
	t.check(r != null and is_equal_approx(float(r.time), 130.5) and (r.splits as Array).size() == 3 and UiData.best_score("rookie-oval", "racer") == 12345,
		"records and best scores come from the save file")
	t.check(UiData.record("rookie-oval", "kestrel") == null, "per car")
	# a ghost: a real (short) recording packed for this track
	var track := Tracks.build("rookie-oval")
	UiData.use_tracks([track])
	var rec := Replay.GhostRecorder.new()
	var car := Car.new(track)
	var pilot := Autopilot.basic(track)
	rec.add(0, car, true)
	for s in range(1, 120):
		car.step(track, pilot.drive(car), 1.0 / 60.0)
		rec.add(s, car, s == 119)
	SaveData.save_ghost("rookie-oval", "racer", Replay.pack_ghost(rec, {"track": track, "laps": 3, "time": 119 / 60.0, "car": "racer"}))
	t.check(UiData.has_ghost("rookie-oval", "racer"), "Ghost: Saved when a fitting ghost is in the file")
	SaveData.save_ghost("rookie-oval", "racer", Replay.pack_ghost(rec, {"track": track, "laps": 1, "time": 119 / 60.0, "car": "racer"}))
	t.check(not UiData.has_ghost("rookie-oval", "racer"), "a ghost for other laps doesn't count")
	# settings
	t.check(UiData.get_setting("quality") == "high", "quality 'auto' (the file's default) reads as High")
	UiData.set_setting("quality", "low")
	UiData.set_setting("ui_scale", 1.25)
	UiData.set_setting("fullscreen", true)
	UiData.set_setting("ghost", false)
	SaveData.use_file(path) # read back from the file
	t.check(UiData.get_setting("quality") == "low" and is_equal_approx(float(UiData.get_setting("ui_scale")), 1.25) and
		UiData.get_setting("fullscreen") == true and UiData.get_setting("ghost") == false, "settings are written to the file and read back")
	SaveData.set_setting("vsync", "yes")
	SaveData.set_setting("ui_scale", [1])
	t.check(UiData.get_setting("vsync") == true and UiData.get_setting("ui_scale") == "auto", "a stored value of the wrong type reads as the default")
	var got := []
	UiData.on_setting_changed = func(k: String, v: Variant) -> void: got.append([k, v])
	UiData.set_setting("car", "drifter")
	UiData.on_setting_changed = Callable()
	t.check(got == [["car", "drifter"]] and UiData.picked_car() == "drifter" and SaveData.get_setting("car") == "drifter", "the picked car: saved, and the game is told")
	UiData.set_ai_status({"generation": 8, "fitness": 1500.0, "sizes": [18, 12, 2], "trained_on": ["rookie-oval"], "walls": "ride", "best_times": {"rookie-oval": {"lap": 47.0, "finish": 47.0}}})
	t.check(UiData.ai_status().ready and UiData.ai_best(0) == 47.0, "the AI status and its best lap reach the menu")
	var labels := UiData.network_labels()
	t.check((labels.inputs as Array).size() == 20 and labels.inputs[18] == "nitro tank" and labels.inputs[19] == "braking margin" and labels.outputs == ["steer", "throttle", "nitro"],
		"network labels from ai/sensors.gd (v6.15: the nitro tank input and the nitro output; v7.5.0: the braking margin)")
	UiData.reset()
	t.check(UiData.record("rookie-oval", "racer") == null and UiData.get_setting("quality") == "high", "reset(): back to the in-memory store (tests)")
	UiData.use_tracks([])


func _helpers(t) -> void:
	t.section("race helpers (playMode.js)")
	var track := Tracks.build("rookie-oval")
	var car := Car.new(track)
	var race := RaceState.new(track)
	var pilot := Autopilot.medal(track, 24.0, 1.3, false)
	while race.next_gate < 1:
		car.step(track, pilot.drive(car), 1.0 / 60.0)
		race.update(car, 1.0 / 60.0)
	var r: Dictionary = race.respawn
	for i in 120:
		car.step(track, pilot.drive(car), 1.0 / 60.0)
	var speed := JsMath.hypot2(float(r.vx), float(r.vz))
	PlayMode.respawn_car(car, race, track, true)
	t.check(absf(car.idx - (int(r.idx) + PlayMode.RESPAWN_AHEAD)) <= 1 and absf(car.speed - speed) < 1e-6,
		"respawn: 6 samples past the checkpoint at the speed it had there (sample %d -> %d, %.2f m/s)" % [int(r.idx), car.idx, car.speed])
	PlayMode.respawn_car(car, race, track, false)
	t.check(car.speed == 0.0, "a stuck AI respawns standing")
	var w := {"best": car.prog, "at": 0.0}
	race.time = 2.9
	t.check(not PlayMode.is_stuck(w, car, race), "not stuck before 3 s")
	race.time = 3.1
	t.check(PlayMode.is_stuck(w, car, race), "stuck after 3 s without 2 samples of progress")
	car.place(track, 100, {"x": track.px[100], "z": track.pz[100], "yaw": track.heading(100), "vx": sin(track.heading(100)) * 40.0,
		"vz": cos(track.heading(100)) * 40.0, "idx": 100, "laps": 0})
	var ctl := Car.Controls.new()
	var steps := 0
	while car.speed > 0.5 and steps < 1200:
		car.step(track, PlayMode.roll_out(car, track, ctl), 1.0 / 60.0)
		steps += 1
	t.check(car.speed <= 2.0 and car.forward_speed >= -0.1 and not car.hit_wall, "roll-out after the finish brakes to a stop, never into reverse (%d steps)" % steps)


func _app(t) -> void:
	t.section("the app: modes")
	var path := SAVE
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	SaveData.set_setting("vol_music", 0.3) # (v6.12: a saved volume is on its bus from the start)
	var app: GameApp = (load("res://main.tscn") as PackedScene).instantiate()
	t.tree.root.add_child(app)
	t.check(app.mode == app.menu_mode and app.ui.menu.visible and not app.ui.hud.visible, "starts on the menu")
	var music_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	t.check(is_equal_approx(music_db, GameAudio.volume_db(0.3)), "a saved volume applies from the start (music 30%%: %.1f dB)" % music_db)
	UiData.set_setting("vol_music", 0.7) # (the app applies it)
	t.check(app.tracks.size() == 23 and app.world.track == app.tracks[0], "23 tracks, the first one shown")
	t.check(app.ui.input == app.input and app.ui.menu.input == app.input, "the interface reads the game's input")
	# (the player's own network first: the opponent "My AI"; the AI levels are checked in _app_career)
	app.ui.menu.select_opponent(UiData.MY_AI)
	var races: RacePage = app.ui.menu.race_page
	var mine := func() -> Dictionary: return races.ai_c.options.back()
	app.ui.menu.open_races("duel")
	t.check(mine.call().id == UiData.MY_AI and mine.call().off and mine.call().sub == "not trained" and app.network.is_empty(), "no AI network yet: My AI can't be picked for a duel")
	app.ui.menu.go_tab("race")
	app.play("ai", false)
	var msg: Label = app.message.text_l
	t.check(app.mode == app.menu_mode and (not AiLink.ready() or (app.message.visible and msg.text.contains("Racer has no AI you trained yet") and
		msg.text.contains("AI Lab"))), "Watch the AI without a network stays on the menu, saying so (and how to get one)")
	app.message.close()
	var m: Node = app.start_play({"track": app.tracks[0], "driver": "human"})
	t.check(app.mode == m and m.get("phase") == "countdown" and app.ui.hud.visible and not app.ui.menu.visible, "Drive: the race mode with the HUD")
	app.input.held = {"accelerate": true}
	for i in 60 * 4:
		app.mode.update(1.0 / 60.0)
	app.input.held = {}
	var car: Car = m.get("car")
	t.check(m.get("phase") == "race" and car.speed > 10.0 and int(m.get("race_step")) > 0, "after the countdown the car drives (%.1f m/s)" % car.speed)
	_app_views(t, app)
	_app_pause(t, app)
	t.check(app.mode == app.menu_mode and app.ui.menu.visible and not app.ui.hud.visible and app.ui.race.page() == null and not app.ui.race.driving,
		"the pause's last row: back to the menu")
	var fixture := "res://tests/fixtures/game_net.json"
	if FileAccess.file_exists(fixture):
		var err := app.load_network_file(ProjectSettings.globalize_path(fixture))
		app.ui.menu.open_races("duel")
		t.check(err == "" and not app.network.is_empty() and not mine.call().off and str(mine.call().sub).begins_with("generation "), "a network file loads: My AI can be picked (%s)" % mine.call().sub)
		app.play("ai", false)
		t.check(app.mode != app.menu_mode and app.mode.get("driver") == "ai", "Watch the AI")
		for i in 60 * 6:
			app.mode.update(1.0 / 60.0)
		t.check((app.mode.get("car") as Car).prog > 20.0, "the AI drives")
		app.show_menu()
		app.play("human", true)
		t.check(app.mode.get("with_ghost") == true, "Race the AI ghost")
		app.show_menu()
		var saved: Variant = SaveData.load_network()
		t.check(saved is Dictionary and AiLink.parse_network_file(saved).has("net"), "the loaded network is kept in the save file")
	# GAME_ONLY=offroad,cup (environment): only these parts of what follows (to run a failed one again)
	var only := OS.get_environment("GAME_ONLY").split(",", false)
	var ai := AiLink.ready()
	var net := ai and FileAccess.file_exists(fixture)
	for part: Array in [["training", _app_training.bind(t, app), true], ["cars", _app_cars.bind(t, app, fixture), net], ["nitro", _app_nitro.bind(t, app, fixture), net],
			["career", _app_career.bind(t, app), ai], ["terminal", _app_terminal.bind(t, app), true], ["upgrades", _app_upgrades.bind(t, app), true],
			["unlock", _app_unlock.bind(t, app), true], ["field", _app_field.bind(t, app), ai], ["endurance", _app_endurance.bind(t, app), ai], ["cup", _app_cup.bind(t, app), ai],
			["offroad", _app_offroad.bind(t, app), true]]:
		if part[2] and (only.is_empty() or only.has(part[0])):
			(part[1] as Callable).call()
			if app.mode != app.menu_mode:
				app.show_menu()
	_app_audio(t, app)
	if app.mode != app.menu_mode:
		app.show_menu()
	# (a track still being built on a worker thread runs an app method: wait for it before freeing the app)
	app.show_track(app.world.track)
	app.free()
	UiData.reset()


## Training an AI (v7.2.0: from the AI lab by its page to modes/train_mode.gd and back; the training itself:
## tests/test_ai.gd).
func _app_training(t, app: GameApp) -> void:
	t.section("training an AI from the AI lab")
	var menu := app.ui.menu
	var msg: MessageScreen = app.message
	if not AiLink.ready() or not ResourceLoader.exists(app.TRAIN_MODE_PATH):
		app.start_training({})
		t.check(msg.visible, "without the AI's scripts: a message")
		msg.close()
		return
	var Train: GDScript = load(app.TRAIN_MODE_PATH)
	Train.session = null
	app.train()
	t.check(app.mode == app.menu_mode and menu.page() == menu.train, "with no training to go back to: the page where one begins")
	var own := app.network
	t.check(menu.train.form().fresh == own.is_empty() and menu.train.form().car == UiData.picked_car(), "it starts with the car's own AI when there is one")
	menu.train.strip.tick([0])
	TrainPage.picks.population = 20
	menu.train.refresh()
	menu.train.go_on()
	var tm := app.train_mode
	var s: Object = Train.session
	t.check(app.mode == tm and tm.get_parent() == app and app.ui.race.page() == tm.page and not menu.visible and not app.ui.hud.visible and not app.ui.race.driving, "START TRAINING: the AI trains, its page instead of the menu and the race display")
	t.check(s.trainer.population.size() == 20 and s.trainer.tracks.size() == 1 and app.world.track == app.tracks[0] and (own.is_empty() or s.trainer.generation == int(own.meta.get("generation", 0))), "as picked there")
	tm.update(1.0 / 60.0)
	if not own.is_empty():
		tm.emit_signal("watch_requested", app.tracks[1], own.net, "racer")
		t.check(app.mode != tm and app.mode.get("driver") == "ai" and app.mode.get("track") == app.tracks[1], "Watch it: the AI drives alone")
		t.check(tm.is_queued_for_deletion() and app.ui.race.page() == null, "the training's view is gone (the session is kept)")
		(app.mode.get("return_to") as Callable).call()
		t.check(app.mode == app.train_mode and app.train_mode != tm and Train.session == s, "and back to the same training")
		app.train_mode.emit_signal("race_requested", app.tracks[1], own.net, "racer")
		t.check(app.mode.get("driver") == "human" and app.mode.get("with_ghost") == true, "Race it: the player against the AI")
		(app.mode.get("return_to") as Callable).call()
		t.check(app.mode == app.train_mode, "and back")
		var gen0: Variant = UiData.ai_status().get("generation")
		var kept := {"net": own.net, "meta": {"generation": 42, "fitness": 2000.0}}
		app.train_mode.emit_signal("network_saved", kept, "racer")
		t.check(app.network == kept and UiData.ai_status().get("generation") == 42, "what it saves is the menu's AI (generation %s -> 42)" % str(gen0))
		var kept_t := {"net": own.net, "meta": {"generation": 5, "fitness": 900.0, "car": "thunder"}}
		app.train_mode.emit_signal("network_saved", kept_t, "thunder")
		t.check(app.network == kept and UiData.ai_status().get("generation") == 42 and app.network_for("thunder") == kept_t, "another car's (the Thunder's) is that car's: the menu's Racer AI stays")
	# Max: nothing of the 3D view shows, so it isn't drawn
	app.train_mode.page.rest(true, 100)
	app._sync_3d()
	t.check(app.get_viewport().disable_3d, "training at Max: no 3D drawing")
	app.train_mode.page.rest(false)
	app._sync_3d()
	t.check(not app.get_viewport().disable_3d, "at 1× and 6× the 3D view draws again")
	app.train_mode.page.rest(true, 100)
	app._sync_3d()
	app.train_mode.emit_signal("exit_requested")
	t.check(app.mode == app.menu_mode and menu.visible and menu.page() == menu.ai and not msg.visible, "Done: back at the AI lab")
	app._sync_3d()
	var covered := app.get_viewport().disable_3d
	menu.go_tab("race")
	app._sync_3d()
	t.check(covered and not app.get_viewport().disable_3d, "the AI lab covers the 3D view (not drawn); on the tracks page it draws again")
	# started again with the same settings the same crowd goes on; paused before, it runs again
	var form: Dictionary = s.form.duplicate()
	form.fresh = false
	s.paused = true
	if s.trainer.best_net == null: # (it has learned a round)
		s.form.fresh = false
	app.start_training(form)
	t.check(app.mode == app.train_mode and Train.session == s and not s.paused, "the same training again: the crowd from before goes on")
	app.train_mode.emit_signal("exit_requested")
	form.walls = "crash"
	app.start_training(form)
	t.check(Train.session != s and Train.session.trainer.cfg.walls == "crash", "with another setting: a new one")
	# it can't be saved: said once on leaving
	Train.session.save_failed = true
	app.train_mode.emit_signal("exit_requested")
	t.check(msg.visible and msg.title_l.text == "The AI isn't saved", "leaving it when it couldn't be saved: a message")
	msg.close()
	# beginners in place of an AI: asked first
	if not app.network_for("racer").is_empty():
		s = Train.session
		form.fresh = true
		app.start_training(form)
		t.check(msg.visible and app.mode == app.menu_mode and Train.session == s and msg.title_l.text == "Start over with beginners?" and msg.text().contains("the Racer's AI (generation 42)"), "beginners where there is an AI: it asks first (%s)" % msg.text())
		app.input.press("Enter")
		msg.handle_keys(app.input)
		t.check(not msg.visible and app.mode == app.menu_mode and Train.session == s, "Enter is Cancel: nothing changed")
		app.start_training(form)
		msg.confirm()
		t.check(app.mode == app.train_mode and Train.session != s and Train.session.trainer.generation == 0, "Start over: beginners")
		app.train_mode.emit_signal("exit_requested")
		# another AI loaded for the car: the kept training would go on with the old one
		var file := ProjectSettings.globalize_path("res://tests/fixtures/game_net.json")
		app.load_network_file(file)
		t.check(Train.session == null and app.network.meta.get("generation") != 42, "an AI loaded from a file: the training from before is dropped")
		msg.close()
	Train.session = null


## The AI networks per car: the AI lab, Watch the AI, Race the AI ghost and Load
## network… use the picked car's network, which drives that car.
func _app_cars(t, app: GameApp, fixture: String) -> void:
	t.section("the app: an AI network per car")
	var menu: MainMenu = app.ui.menu
	var lab: AiPage = menu.ai
	var learned := func() -> Array: return lab.facts.rows.filter(func(r: Dictionary) -> bool: return r.text == "Learned with")
	var msg: Label = app.message.text_l
	SaveData.give_car("dune") # (the shop is checked in _app_career)
	menu.select_car("racer")
	var racer_net: Dictionary = app.network
	menu.select_car("dune")
	menu.open_races("duel")
	var off: bool = menu.race_page.ai_c.options.back().off
	menu.go_tab("ai")
	var st := UiData.ai_status()
	t.check(app.network.is_empty() and not st.ready and off and lab.name_l.text == "Dune AI" and lab.text_l.text.contains("no AI of its own yet") and
		lab.train_btn.text == "Train one" and not lab.watch_btn.visible and not lab.race_btn.visible and not lab.save_btn.visible and lab.load_btn.visible,
		"pick the Dune (no network): the AI lab says so and offers to train or load one; My AI can't be picked for a race")
	app.play("human", true)
	t.check(app.mode == app.menu_mode and app.message.visible and msg.text.contains("The Dune has no AI you trained yet"), "Race the AI ghost with the Dune: a note, still on the menu")
	app.message.close()
	t.check(app.load_network_file(ProjectSettings.globalize_path(fixture)) == "" and app.message.visible and msg.text.contains("learned to drive with the Racer") and
		msg.text.contains("drives the Dune"), "loading a Racer network with the Dune picked: allowed, with a note")
	app.message.close()
	st = UiData.ai_status()
	var dune_saved: Variant = SaveData.load_network("dune")
	t.check(not app.network.is_empty() and app.network != racer_net and st.ready and st.get("car") == "dune" and st.get("trained_car") == "racer" and
		learned.call().size() == 1 and learned.call()[0].value == "the Racer" and dune_saved is Dictionary and SaveData.load_network("racer") is Dictionary and
		lab.watch_btn.visible and lab.race_btn.visible and lab.save_btn.visible, "it is the Dune's network now (in the save file); the AI lab says it learned with the Racer")
	# another file for it: the AI it has would be gone, so that is asked first (v7.2.0), with Cancel lit
	var had: Object = app.network.net
	app.replace_network(ProjectSettings.globalize_path(fixture))
	var asked: bool = app.message.asking and app.message.title_l.text == "Replace the Dune's AI?" and app.network.net == had
	app.input.press("Enter")
	app.message.handle_keys(app.input)
	asked = asked and not app.message.visible and app.network.net == had
	app.replace_network("res://project.godot")
	var said: bool = not app.message.asking and app.message.title_l.text == "Not loaded" and app.network.net == had
	app.message.close()
	app.replace_network(ProjectSettings.globalize_path(fixture))
	app.message.confirm()
	t.check(asked and said and app.network.net != had and app.message.title_l.text == "AI loaded", "a file over the Dune's AI: asked first (Enter cancels), a broken one is refused at once; Replace loads it")
	app.message.close()
	app.play("ai", false)
	var car: Car = app.mode.get("car")
	t.check(app.mode != app.menu_mode and app.mode.get("driver") == "ai" and car.spec == Cars.get_car("dune").spec and
		(app.mode.get("model") as CarModel).car_id == "dune" and app.ui.hud.start_card.stamp.text == "Rookie Oval · Watching your AI · Dune", "Watch the AI: the Dune's network drives the Dune (%s)" % app.ui.hud.start_card.stamp.text)
	for i in 60 * 6:
		app.mode.update(1.0 / 60.0)
	t.check(car.prog > 20.0, "and drives it (%.0f m)" % car.prog)
	app.show_menu()
	app.play("human", true)
	var gh: Dictionary = app.mode.get("ghost")
	t.check(app.mode.get("with_ghost") == true and (gh.car as Car).spec == Cars.get_car("dune").spec and (app.mode.get("ghost_model") as CarModel).car_id == "dune" and
		(app.mode.get("car") as Car).spec == Cars.get_car("dune").spec, "Race the AI ghost: the Dune against the Dune AI's ghost")
	app.show_menu()
	menu.go_tab("ai")
	menu.select_car("racer")
	t.check(app.network == racer_net and UiData.ai_status().get("car") == "racer" and UiData.ai_status().get("trained_car") == "racer" and
		lab.name_l.text == "Racer AI" and lab.facts.visible and learned.call().is_empty(), "back to the Racer: its own network again")
	menu.select_car("kestrel")
	t.check(app.network.is_empty() and SaveData.network_cars() == PackedStringArray(["racer", "dune"]), "the Kestrel has none; the save file holds the Racer's and the Dune's")
	menu.select_car("racer")
	menu.go_tab("race")



## v6.15: the AI uses nitro in Watch the AI (its tank on the HUD); v6.31: racing a single AI (the AI ghost of
## My AI or a level, the training screen's Race best) you have your nitro, the AI none; Drive keeps it.
func _app_nitro(t, app: GameApp, fixture: String) -> void:
	t.section("the app: AI nitro; your nitro against a single AI (v6.31), none in the field (v6.15)")
	var menu: MainMenu = app.ui.menu
	var hud: RaceHud = app.ui.hud
	menu.select_car("racer")
	menu.select(0)
	menu.open_races("grid")
	var grid_line := menu.race_page.info_l.text
	menu.open_races("duel")
	t.check(grid_line.ends_with("No nitro.") and not menu.race_page.info_l.text.contains("nitro"), "the race page says a grid race has no nitro (\"%s\"); a duel's line doesn't" % grid_line)
	menu.go_tab("race")
	RacePage.kind = "trial"
	# a network that leans on nitro: the test file's network with its nitro output's bias raised
	var parsed := AiLink.parse_network_file(JSON.parse_string(FileAccess.get_file_as_string(fixture)))
	var net: NeuralNetwork = (parsed.net as NeuralNetwork).clone()
	net.biases[net.biases.size() - 1][Sensors.NITRO_OUTPUT] = 3.0
	app.adopt_network({"net": net, "meta": parsed.meta}, {}, "racer")
	menu.select_opponent(UiData.MY_AI)
	app.play("ai", false)
	var m: Node = app.mode
	var car: Car = m.get("car")
	var boosted := false
	var refilled := false
	var low := 1.0
	var gauge_shown := false
	for i in 60 * 30:
		var before := car.nitro
		m.update(1.0 / 60.0)
		boosted = boosted or car.boosting
		low = minf(low, car.nitro)
		refilled = refilled or (car.nitro > before + 1e-9 and m.get("phase") == "race")
		gauge_shown = gauge_shown or (hud.speedo.level > 0.0 and hud.speedo.level < 1.0 and hud.speedo.boosting)
	t.check(m.get("driver") == "ai" and m.get("nitro_on") == true and boosted and low < 0.5 and gauge_shown and not hud.speedo.no_nitro,
		"Watch the AI: the AI burns its nitro (the tank down to %d %%) and the HUD shows its tank" % roundi(low * 100.0))
	t.check(refilled, "and its tank refills at clean checkpoints, as in training")
	app.show_menu()
	# Race my AI (v6.31): your nitro as in Drive, the AI car none
	app.play("human", true)
	m = app.mode
	car = m.get("car")
	var gh: Dictionary = m.get("ghost")
	var gcar: Car = gh.car
	t.check(m.get("with_ghost") == true and m.get("nitro_on") == true and car.nitro == 1.0 and gcar.nitro == 0.0 and (gh.ai as Object).get("refill") == false
		and hud.start_card.texts().has("Shift Nitro") and (m.get("score") as ScoreState).refill, "Race my AI (v6.31): your tank full, the style points refill it, the nitro key hint; the AI's tank empty with no refills")
	app.input.held = {"accelerate": true, "nitro": true}
	var burned := false
	var ai_boost := false
	for i in 60 * 12:
		m.update(1.0 / 60.0)
		burned = burned or (car.boosting and car.nitro < 1.0)
		ai_boost = ai_boost or gcar.boosting or gcar.nitro > 0.0
	app.input.held = {}
	t.check(burned and not ai_boost and m.get("phase") == "race", "12 s with the nitro key held: your nitro burns (tank %d %%); the AI's never does and its tank stays empty" % roundi(car.nitro * 100.0))
	t.check(absf(hud.speedo.level - car.nitro) < 0.005 and hud.speedo.nitro_text.begins_with("NITRO"), "the race display shows your tank")
	app.show_menu()
	# an AI level: the same
	menu.select_opponent("rookie")
	app.play("human", true)
	m = app.mode
	t.check(m.get("level") == "rookie" and m.get("nitro_on") == true and (m.get("car") as Car).nitro == 1.0 and ((m.get("ghost") as Dictionary).car as Car).nitro == 0.0,
		"Race the Rookie AI: your nitro too, the AI none")
	app.show_menu()
	# Drive keeps it
	m = app.start_play({"track": app.tracks[0], "driver": "human"})
	m.update(1.0 / 60.0)
	t.check(m.get("nitro_on") == true and (m.get("car") as Car).nitro == 1.0 and hud.start_card.texts().has("Shift Nitro") and hud.speedo.level == 1.0
		and hud.speedo.nitro_text == "NITRO", "Drive: a full tank on the race display, and the nitro key")
	app.show_menu()
	menu.select_opponent(UiData.MY_AI)


## Feed the race in progress with `pilot` (the e2e tests' way: the input layer's stick and
## triggers, so the car goes through the game's own controls()); an invalid pilot stops it.
func _feed(app: GameApp, pilot: Autopilot) -> void:
	var inp := app.input
	inp.held.clear()
	inp.pad_steer = 0.0
	inp.pad_throttle = 0.0
	inp.pad_brake = 0.0
	if pilot == null:
		inp.feed = Callable()
		return
	inp.feed = func(_speed: float) -> void:
		var c: Car.Controls = pilot.drive(app.mode.get("car"))
		inp.pad_steer = c.steer
		inp.pad_throttle = maxf(0.0, c.throttle)
		inp.pad_brake = maxf(0.0, -c.throttle)
		if c.nitro > 0.0:
			inp.held["nitro"] = true
		else:
			inp.held.erase("nitro")


## Run the race mode `m` until cond() or `max_s` seconds of race steps.
func _run_until(m: Node, cond: Callable, max_s: float) -> void:
	var n := 0
	while not cond.call() and n < int(max_s * 60.0):
		m.update(1.0 / 60.0)
		n += 1


## A key pressed during a race, the real way: the event goes through the game's input, then a frame.
func _tap(app: GameApp, k: Key) -> void:
	app.input.clear_pressed()
	app.input._input(_key(k))
	app.mode.update(1.0 / 60.0)


## The same with a button of the gamepad (its race action comes with the event, its menu name with the poll
## of the pads in the same frame: ui/menu_input.gd).
func _tap_pad(app: GameApp, b: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = true
	app.input.clear_pressed()
	app.input._input(e)
	app.input.press(MenuInput.PAD_BUTTONS[b])
	app.mode.update(1.0 / 60.0)


## Row `id` of the pause page, with the arrows and Enter (Esc first). False: there is no such row.
func _pause_row(app: GameApp, id: String) -> bool:
	var pages: RaceMenu = app.ui.race
	if pages.page() == null:
		_tap(app, KEY_ESCAPE)
	if pages.page() != pages.pause or pages.pause.index_of(id) < 0:
		return false
	for i in 10:
		if pages.pause.picked == id:
			break
		_tap(app, KEY_DOWN)
	if pages.pause.picked != id:
		return false
	_tap(app, KEY_ENTER)
	return true


## What the results say, every word of the page, on one line.
func _results(app: GameApp) -> String:
	return " | ".join(app.ui.race.results.texts())


## Whether the results' buttons are these, in this order.
func _has_buttons(app: GameApp, ids: Array) -> bool:
	return app.ui.race.results.buttons.keys() == ids


## The cameras of a time trial under way: V and LB step through them at once, the pause's settings pick one, the save file
## keeps it, a restart and a respawn stay in it.
func _app_views(t, app: GameApp) -> void:
	t.section("the app: the cameras")
	var m: Node = app.mode
	var cam: ChaseCamera = m.get("camera")
	var model: CarModel = m.get("model")
	var stored := func() -> Variant: return (JSON.parse_string(FileAccess.get_file_as_string(SaveData.path)) as Dictionary).settings.get("view")
	var in_car := func() -> bool: return cam.global_position.distance_to(model.global_position + Vector3(0, 0.8, 0)) < 1.6
	var was: String = cam.view
	_tap(app, KEY_V)
	var hood: bool = cam.view == "bonnet" and model.view == "bonnet" and in_car.call()
	var said: String = app.ui.hud.clock.lines[app.ui.hud.clock.lines.size() - 1] if app.ui.hud.clock.lines.size() > 0 else ""
	_tap_pad(app, JOY_BUTTON_LEFT_SHOULDER)
	var seat: bool = cam.view == "cockpit" and in_car.call()
	t.check(was == "chase" and hood and seat and app.ui.hud.start_card.texts().is_empty() == false, "V: from behind the car onto the bonnet, LB: into the cockpit, at once (%s)" % said)
	_tap(app, KEY_ENTER)
	var after: bool = cam.view == "cockpit" and in_car.call()
	_tap(app, KEY_ESCAPE)
	var kept: Variant = stored.call()
	t.check(after and kept == "cockpit", "the last checkpoint stays in the cockpit; the pause writes it down (%s)" % kept)
	_tap(app, KEY_O)
	var set_page: SettingsPage = app.ui.race.settings
	set_page.show_part("game")
	set_page.set_value("view", "bonnet")
	t.check(set_page.controls.has("view") and cam.view == "bonnet" and in_car.call() and stored.call() == "bonnet", "the pause's settings change it at once")
	set_page.set_value("view", "cockpit")
	set_page.show_part("display")
	_tap(app, KEY_ESCAPE)
	_tap(app, KEY_ESCAPE)
	_tap(app, KEY_R)
	var again: bool = m.get("phase") == "countdown" and cam.view == "cockpit" and in_car.call()
	m.set("phase", "finished")
	m.call("render", 1.0 / 60.0, 1.0)
	var end: bool = cam.view == "chase" and model.view == "chase" and not in_car.call()
	m.set("phase", "race")
	m.call("render", 1.0 / 60.0, 1.0)
	t.check(again and end and cam.view == "cockpit", "a restart stays in the cockpit, the finish is seen from behind the car")
	_tap(app, KEY_V)
	t.check(cam.view == "chase" and not in_car.call(), "V again: behind the car")
	# (as before: under way)
	for i in 60:
		m.update(1.0 / 60.0)


## v7.1.0: the pause of a time trial that is under way, with real keys and gamepad buttons: Esc stands the race
## still and goes on again; Restart, Last checkpoint and Settings do what they say; its last row leaves.
func _app_pause(t, app: GameApp) -> void:
	t.section("the app: the pause (v7.1.0)")
	var m: Node = app.mode
	var pages: RaceMenu = app.ui.race
	var page: PausePage = pages.pause
	var hud: RaceHud = app.ui.hud
	var go := func(frames: int) -> void:
		for i in frames:
			m.update(1.0 / 60.0)
	_tap(app, KEY_ESCAPE)
	var step := int(m.get("race_step"))
	go.call(20)
	var facts: Array = page.facts.rows.map(func(r: Dictionary) -> String: return r.text)
	t.check(app.mode == m and m.get("paused") == true and pages.page() == page and page.picked == "resume" and int(m.get("race_step")) == step and hud.covered and pages.bar.visible and
		page.stamp.text == "Rookie Oval · Time trial · Racer" and facts == ["This race", "Lap", "Time", "Bronze medal"],
		"Esc: the race stands still under the pause (%s: %s)" % [page.stamp.text, ", ".join(PackedStringArray(facts))])
	_tap(app, KEY_ESCAPE)
	go.call(20)
	t.check(m.get("paused") == false and pages.page() == null and int(m.get("race_step")) > step and not hud.covered and not pages.bar.visible, "Esc again: it goes on")
	_tap_pad(app, JOY_BUTTON_START)
	var by_pad: bool = pages.page() == page
	_tap_pad(app, JOY_BUTTON_B)
	t.check(by_pad and pages.page() == null and m.get("paused") == false, "the pad: Start pauses, B goes on")
	# the settings from the pause: a change counts at once, back to the pause
	_tap(app, KEY_ESCAPE)
	step = int(m.get("race_step"))
	_tap(app, KEY_O)
	var on_settings: bool = pages.page() == pages.settings
	pages.settings.set_value("vol_music", 0.2)
	var at_once := is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), GameAudio.volume_db(0.2))
	pages.settings.set_value("vol_music", 0.7)
	_tap(app, KEY_ESCAPE)
	t.check(on_settings and at_once and pages.page() == page and m.get("paused") == true and int(m.get("race_step")) == step, "O: the settings; a volume counts at once; Esc: back on the pause, the race still standing")
	# Last checkpoint: once past the first one
	_tap(app, KEY_ESCAPE)
	var track: BuiltTrack = m.get("track")
	var medals := Medals.medal_times(track, "racer")
	var race: RaceState = m.get("race")
	_feed(app, Autopilot.medal(track, float(medals.run.aLat), float(medals.run.lookK), true, Autopilot.DECEL, Cars.spec("racer")))
	_run_until(m, func() -> bool: return race.splits.size() > 0, 60.0)
	_run_until(m, func() -> bool: return false, 2.0)
	_feed(app, null)
	var car: Car = m.get("car")
	var gone := car.prog
	var back := _pause_row(app, "respawn")
	t.check(back and pages.page() == null and m.get("paused") == false and car.prog < gone - 20.0 and m.get("phase") == "race", "Last checkpoint: the car is back there (%.0f m) and the race goes on" % ((gone - car.prog) * track.seg_len))
	# Restart: R, and its row; before the start there is no checkpoint to go to
	_tap(app, KEY_ESCAPE)
	_tap(app, KEY_R)
	var again: bool = m.get("phase") == "countdown" and pages.page() == null and m.get("paused") == false and int(m.get("race_step")) == 0
	go.call(40)
	_tap(app, KEY_ESCAPE)
	var clock := float(m.get("clock"))
	go.call(60)
	var waits: bool = float(m.get("clock")) == clock and page.index_of("respawn") < 0 and page.index_of("restart") == 1
	t.check(again and waits, "R on the pause: the race starts again; Esc in the countdown holds it, without a checkpoint to go back to")
	t.check(_pause_row(app, "restart") and m.get("phase") == "countdown" and m.get("paused") == false and float(m.get("clock")) > clock, "Restart: the countdown from the beginning")
	t.check(_pause_row(app, "menu"), "the last row can be picked with the arrows")


## v6.13.0: Race the field. The race page's card (with My AI picked it falls back to a level, a locked track's
## race is refused, an unowned car offered), a Pro grid on Rookie Oval through the app: five AI cars ahead of you, the
## race display's place and standings, the results with the order across the line and pay by place,
## the podium, the medal and the track it opens counting as in Drive, R and Esc.
func _app_field(t, app: GameApp) -> void:
	t.section("the app: Race the field (v6.13.0)")
	var path := "user://test_game_field.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	var menu: MainMenu = app.ui.menu
	var msg: Label = app.message.text_l
	menu.select_car("racer")
	menu.select(0)
	menu.select_opponent(UiData.MY_AI)
	app.play_field()
	var refused_my: bool = app.mode == app.menu_mode and app.message.visible and msg.text.contains("Pick how good they are first")
	app.message.close()
	menu.open_races("grid")
	var falls_back: bool = menu.race_page.field_c.value == "rookie" and RacePage.field_level() == "rookie"
	menu.select_opponent("pro")
	var win_pay := UiData.field_pays(Tracks.ids()[0], "racer", "pro", 1)
	var card := menu.race_page.cards.cards[2]
	t.check(refused_my and falls_back and menu.race_page.field_c.value == "pro" and card.title == "Grid race" and card.foot == "A win pays %s" % UiFormat.money(int(win_pay.money)),
		"the race page: with My AI picked a grid race takes the Rookies (started without a level it is refused); with the Pro AI picked its card says \"%s\"" % card.foot)
	menu.go_tab("race")
	RacePage.kind = "trial"
	menu.select(1)
	app.play_field()
	t.check(app.mode == app.menu_mode and app.message.visible and msg.text.contains("opens when you win"), "a locked track's field race is refused, saying what opens it")
	app.message.close()
	menu.select(0)
	menu.select_car("kestrel")
	app.play_field()
	t.check(app.mode == app.menu_mode and app.message.visible and msg.text.contains("costs"), "a car not owned: the shop's message, no race")
	app.message.close()
	menu.select_car("racer")
	app.play_field()
	var m: Node = app.mode
	var fr: FieldRace = m.get("field") if m != app.menu_mode else null
	var hud: RaceHud = app.ui.hud
	t.check(fr != null and m.name == "FieldMode" and hud.start_card.stamp.text == "Rookie Oval · Pro grid · Racer" and fr.racers.size() == 6 and (m.get("ai_models") as Array).size() == 5,
		"a grid race: the grid race's mode, \"%s\", six cars (five AI models in the world)" % hud.start_card.stamp.text)
	if fr == null:
		return
	var track: BuiltTrack = m.get("track")
	var car: Car = m.get("car")
	var ahead := true
	for k in 5:
		ahead = ahead and fr.racers[k].car.prog > car.prog and fr.racers[k].car != car
	var tyres_ok := car.tyre_compound == Tyres.DEFAULT # (v6.39) every car on new tyres that wear: the AI's on Medium
	for k in 5:
		tyres_ok = tyres_ok and fr.racers[k].car.tyre_compound == Tyres.DEFAULT and fr.racers[k].car.tyre_km == 0.0
	t.check(fr.racers[fr.player_index].car == car and absf(car.prog - float(track.start_idx)) < 0.05 and ahead and m.get("phase") == "countdown" and tyres_ok,
		"the grid: your car last, on the usual start spot (sample %d), the five AI ahead of it; every car on new tyres (the AI on Medium)" % track.start_idx)
	for i in 5:
		m.update(1.0 / 60.0)
	t.check(m.get("nitro_on") == false and car.nitro == 0.0 and hud.speedo.level < 0.0 and hud.speedo.nitro_text == RaceSpeed.NO_NITRO and
		not hud.start_card.texts().has("Shift Nitro"), "no nitro on the grid (v6.15): your tank empty, \"%s\" in its place and no nitro key named" % hud.speedo.nitro_text)
	var empty := true
	for r: FieldRace.Racer in fr.racers:
		empty = empty and r.car.nitro == 0.0 and (r.player or r.driver.get("refill") == false)
	t.check(empty and m.get("nitro_on") == false and not (m.get("score") as ScoreState).refill, "no nitro in the field (v6.15): every tank empty, no refills")
	var medals := Medals.medal_times(track, "racer")
	_feed(app, Autopilot.medal(track, float(medals.run.aLat), float(medals.run.lookK), true, Autopilot.DECEL, Cars.spec("racer")))
	_run_until(m, func() -> bool: return float((m.get("race") as RaceState).time) > 20.0, 40.0)
	var tower: TimingTower = hud.tower
	var bd: Dictionary = m.get("board")
	t.check(tower.place == int(bd.pos) and int(bd.of) == 6 and tower.lines.size() == 6 and tower.lines[0].ends_with("Leader") and tower.lines[int(bd.pos) - 1].contains(" YOU ") and
		tower.head.begins_with("LAP ") and hud.clock.lines[1].contains("ahead " if int(bd.pos) > 1 else "behind "),
		"20 s in, the race display: %s, %s; %s" % [tower.head, ", ".join(tower.lines), hud.clock.lines[1]])
	var money0 := UiData.money()
	_run_until(m, func() -> bool: return m.get("phase") == "finished", 200.0)
	_feed(app, null)
	var place := fr.position(fr.player_index)
	var fs: Dictionary = m.get("finish_state")
	var pay: Dictionary = fs.get("payout", {})
	var fids: PackedStringArray = []
	for it: Dictionary in pay.get("items", []):
		if String(it.kind) == "field":
			fids.append(String(it.id))
	var page: ResultsPage = app.ui.race.results
	var place_line := "%s | of 6 · Pro grid" % Field.place_name(place)
	t.check(m.get("phase") == "finished" and fids == Economy.field_ids("pro", place) and UiData.money() == money0 + int(pay.money) and int(pay.place) == place and
		app.ui.race.finished and _results(app).contains(place_line) and page.shown == "result" and page.table.rows.size() == 7 and bool(page.table.rows[place].on) and page.table.rows[place].text == "You",
		"the finish: %s, paid by place (%s: %s in all with the medal), the results with the order across the line (\"%s\")" % [
		Field.place_name(place), ", ".join(fids), UiFormat.money(int(pay.money)), place_line])
	var out_of_sight: bool = app.ui.race.page() == null
	t.check(String(pay.get("medal", "")) != "" and float(SaveData.get_record(track.id, "racer").get("time", 0.0)) > 0.0 and UiData.track_open(1),
		"the run counts as in Drive: its %s medal, the record (%s) and the track it opens (Hairpin Valley)" % [String(pay.get("medal", "")), UiFormat.time(float(SaveData.get_record(track.id, "racer").get("time", 0.0)))])
	_run_until(m, func() -> bool: return m.get("podium_on") == true and fr.all_done(), 30.0)
	t.check(out_of_sight and app.ui.race.page() == page and hud.covered and _has_buttons(app, ["next", "retry", "garage", "menu"] if place <= 3 else ["retry", "next", "garage", "menu"]) and
		page.at == page.buttons.values()[0], "the results come with the podium; the yellow button: %s" % page.buttons.values()[0].text)
	var pod: Podium = m.get("podium")
	var done := 0
	for r: Dictionary in fr.results():
		if is_finite(float(r.time)):
			done += 1
	var rows_now: Array = (m.get("finish_state") as Dictionary).get("field", {}).get("rows", [])
	var timed := 0
	for r: Dictionary in rows_now:
		if is_finite(float(r.time)):
			timed += 1
	t.check(pod != null and pod.visible and pod.has(1) and pod.has(2) and pod.has(3) and pod.camera.current and done == 6 and timed == 6,
		"the podium: the top three on their blocks, its camera on; every AI finished out of sight, the times filled in (%d of 6)" % timed)
	var gaps: Array = page.table.rows.slice(1).filter(func(r: Dictionary) -> bool: return String(r.value) != "On track")
	t.check(gaps.size() == 6, "and the page has them all: %s" % ", ".join(PackedStringArray(gaps.map(func(r: Dictionary) -> String: return "%s %s" % [r.text, r.value]))))
	_tap(app, KEY_R)
	var fr2: FieldRace = m.get("field")
	t.check(m.get("phase") == "countdown" and fr2 != fr and not pod.visible and m.get("podium_on") == false and app.ui.race.page() == null and not hud.covered and hud.tower.place == 6,
		"R: the same drivers on the grid again, the podium and the results gone")
	t.check(_pause_row(app, "menu") and app.mode == app.menu_mode and app.ui.menu.visible, "the pause's last row: back to the menu")
	SaveData.use_file(SAVE)


## Whether a car can leave the road at sample i towards `side` and drive on straight past the limit of the open land.
static func way_out(tr: BuiltTrack, i: int, side: float) -> bool:
	for k in range(0, 50, 5):
		var j := tr.wrap(i + k)
		if tr.runoff[2 * j + (0 if side > 0.0 else 1)] < 35.0 or tr.fenced[j] != 0:
			return false
	if absf(wrapf(tr.heading(tr.wrap(i + 30)) - tr.heading(i), -PI, PI)) > 0.25:
		return false
	var yaw := tr.heading(i) + side * 0.6
	return tr.land == null or not Collision.collide_solids(tr.land, tr.px[i], tr.pz[i], tr.px[i] + sin(yaw) * 130.0, tr.pz[i] + cos(yaw) * 130.0, 4.0, INF, Collision.Contact.new())


## v8.2.0: a time trial that leaves the road: the land beside it hears of the car (TrackMesh.touchers), the
## red seconds start 0.3 s after the whole car is off, the limit puts it back (a cut, a short fade, a sound, a word),
## and the finish, the record and the ghost know what it cost; then a grid race there, if its opponents are trained.
## A car that stands against a tree or a rock beside the road with the pedal down is put back after a while.
func _against_a_solid(t, m: Node, track: BuiltTrack, car: Car, inp: Object) -> void:
	var loc := Collision.Loc.new()
	var land: Land = track.land
	for k in land.round_.size() / 4:
		var x: float = land.round_[k * 4]
		var z: float = land.round_[k * 4 + 1]
		var near := -1
		var d2 := 45.0 * 45.0
		for i in range(car.idx, track.seg_count, 3): # (further on, so that no checkpoint is left out)
			var q := (track.px[i] - x) * (track.px[i] - x) + (track.pz[i] - z) * (track.pz[i] - z)
			if q < d2:
				d2 = q
				near = i
		if near < 0 or near > car.idx + 250:
			continue
		Collision.locate_near(track, x, z, near, loc)
		var side := signf(loc.lat)
		var i := loc.idx
		if absf(loc.lat) < loc.hw + 8.0 or absf(loc.lat) > loc.hw + track.runoff[2 * i + (0 if side > 0.0 else 1)] - 6.0 or track.fence_near[i] != 0:
			continue
		var backs := car.put_backs
		var d := land.round_[k * 4 + 2] + 3.5
		var yaw := atan2(track.nx[i] * side, track.nz[i] * side)
		car.place(track, i, {"x": x - sin(yaw) * d, "z": z - cos(yaw) * d, "yaw": yaw, "vx": 0.0, "vz": 0.0, "idx": i, "laps": 0})
		inp.feed = func(_speed: float) -> void:
			inp.pad_steer = clampf(wrapf(atan2(x - car.x, z - car.z) - car.yaw, -PI, PI) * 3.0, -1.0, 1.0)
			inp.pad_throttle = 1.0
			inp.pad_brake = 0.0
		var slow := [0]
		_run_until(m, func() -> bool:
			slow[0] += 1 if car.off_road and car.speed < 1.5 else 0
			return car.put_backs > backs, 12.0)
		t.check(car.put_backs == backs + 1 and absf(car.lat) < track.hw[car.idx], "against a tree or a rock with the pedal down: back on the road after %.1f s" % (slow[0] / 60.0))
		return
	print("  (nothing solid near enough beside the road)")


func _app_offroad(t, app: GameApp) -> void:
	t.section("the app: off the road (v8.2.0)")
	var path := "user://test_game_offroad.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	SaveData.unlock_tracks(true)
	var at := Tracks.index_of("dune-sea")
	app.ui.menu.select_car("racer")
	app.ui.menu.select(at)
	var track: BuiltTrack = app.tracks[at] if app.tracks[at] != null else Tracks.build("dune-sea")
	app.show_track(track)
	app.start_play({"track": track, "driver": "human"})
	var m: Node = app.mode
	var hud: RaceHud = app.ui.hud
	var car: Car = m.get("car")
	var race: RaceState = m.get("race")
	var touches: Array[Vector3] = []
	var tn: Object = app.world.track_node
	(tn.get("touchers") as Array).append(func(pos: Vector3, _vel: Vector3) -> void: touches.append(pos))
	_feed(app, Autopilot.medal(track, 18.0, 1.3, true, Autopilot.DECEL, Cars.spec("racer")))
	_run_until(m, func() -> bool: return m.get("phase") == "race", 10.0)
	var side := [0.0, 0.0]
	_run_until(m, func() -> bool:
		if race.time > 6.0 and absf(car.lat) < 3.0 and car.grounded and car.speed > 22.0:
			for s: float in [1.0, -1.0]:
				if side[0] == 0.0 and way_out(track, car.idx, s):
					side[0] = s
					side[1] = track.heading(car.idx) + s * 0.6
		return side[0] != 0.0, 80.0)
	t.check(side[0] != 0.0 and race.penalty == 0.0 and hud.clock.lines[3] == "", "Dune Sea: %.1f s on the road: no seconds on the clock" % race.time)
	touches.clear()
	var inp := app.input
	inp.held.clear()
	inp.feed = func(_speed: float) -> void:
		inp.pad_steer = clampf(wrapf(side[1] - car.yaw, -PI, PI) * 3.0, -1.0, 1.0)
		inp.pad_throttle = 1.0
		inp.pad_brake = 0.0
	_run_until(m, func() -> bool: return race.off > 0.0, 10.0)
	var step0: int = m.get("race_step")
	var free := race.penalty
	_run_until(m, func() -> bool: return race.penalty > 0.0, 2.0)
	var free_s := (int(m.get("race_step")) - step0) / 60.0
	_run_until(m, func() -> bool: return race.penalty >= 0.5, 2.0)
	var live := bool(hud.clock.get("_pen_live"))
	var shown: String = hud.clock.lines[3]
	t.check(free == 0.0 and absf(free_s - RaceState.OFF_FREE) < 0.04 and live and shown == UiFormat.penalty(race.penalty) and touches.size() > 20,
		"off the road: %.2f s are free, then \"%s\" runs up in red beside the time; the land hears of the car (%d times)" % [free_s, shown, touches.size()])
	var heard: int = app.audio.total
	var far := [0.0]
	_run_until(m, func() -> bool:
		far[0] = maxf(far[0], absf(car.lat) - track.hw[car.idx] if car.put_backs == 0 else 0.0)
		return car.put_backs > 0, 20.0)
	var cam: Camera3D = m.get("camera").get("cam") if m.get("camera").get("cam") is Camera3D else app.get_viewport().get_camera_3d()
	var pops := " ".join(hud.goals.pops.map(func(p: Dictionary) -> String: return String(p.text)))
	t.check(car.put_backs == 1 and far[0] > 30.0 and absf(car.lat) < track.hw[car.idx] and car.speed < 12.0 and cam.global_position.distance_to(Vector3(car.x, car.y, car.z)) < 12.0,
		"%.0f m out: back on the road, %d km/h along it, the camera with it" % [far[0], roundi(car.speed * 3.6)])
	t.check(app.audio.sounds_since(heard).has("respawn") and (hud.get("_black") as CanvasItem).visible and pops.contains("Put back on the road"), "with a sound, a short fade from black and a word (\"%s\")" % pops)
	var pen := race.penalty
	_feed(app, Autopilot.medal(track, 18.0, 1.3, true, Autopilot.DECEL, Cars.spec("racer")))
	_run_until(m, func() -> bool: return race.time > 1e9, 1.0)
	t.check(race.penalty == pen and not bool(hud.clock.get("_pen_live")) and hud.clock.lines[3] == UiFormat.penalty(pen) and not (hud.get("_black") as CanvasItem).visible,
		"on the road again \"%s\" stands still, the picture is clear" % hud.clock.lines[3])
	_against_a_solid(t, m, track, car, inp)
	_feed(app, Autopilot.medal(track, 18.0, 1.3, true, Autopilot.DECEL, Cars.spec("racer")))
	_run_until(m, func() -> bool: return m.get("phase") == "finished", 200.0)
	_feed(app, null)
	var fs: Dictionary = m.get("finish_state")
	var rec := SaveData.get_record(track.id, "racer")
	_run_until(m, func() -> bool: return app.ui.race.page() == app.ui.race.results, 10.0)
	var said := _results(app)
	t.check(m.get("phase") == "finished" and is_equal_approx(float(fs.get("penalty", 0.0)), race.penalty) and is_equal_approx(float(rec.get("time", 0.0)), race.finish_time) and
		absf(float(rec.get("pen", 0.0)) - race.penalty) < 0.001 and said.contains(UiFormat.penalty(race.penalty)) and said.contains("for being off the road"),
		"the finish %s, %s s of it for being off the road: on the results and in the record" % [UiFormat.time(race.finish_time), UiFormat.penalty(race.penalty)])
	var g: Dictionary = Replay.unpack_ghost(SaveData.load_ghost(track.id, "racer"), track, race.laps, "racer")
	var play := Replay.GhostPlayer.new(g) if not g.is_empty() else null
	var jump := 0.0
	if play != null:
		var last := Vector3.ZERO
		for k in range(0, int(g.end) + 1):
			play.pose(k)
			var p := Vector3(play.car.x, play.car.y, play.car.z)
			if k > 0:
				jump = maxf(jump, p.distance_to(last))
			last = p
	t.check(play != null and jump > 20.0, "its ghost is kept and jumps back onto the road as the car did (%.0f m in one step)" % jump)
	app.show_menu()
	if not AiLink.ready() or not Opponents.has_track(track.id, "racer"):
		print("  (no trained opponents on Dune Sea yet: the grid race there is left out)")
		SaveData.use_file(SAVE)
		return
	app.ui.menu.select(at)
	app.ui.menu.select_opponent("pro")
	app.play_field()
	m = app.mode
	car = m.get("car")
	race = m.get("race")
	_feed(app, null)
	inp.feed = func(_speed: float) -> void: # (straight on and off to the right)
		inp.pad_steer = -0.3 if car.idx > track.start_idx + 70 else 0.0
		inp.pad_throttle = 1.0
	_run_until(m, func() -> bool: return race.penalty > 1.0, 60.0)
	_feed(app, null)
	_run_until(m, func() -> bool: return race.time > 1e9, 1.0)
	var fr: FieldRace = m.get("field")
	var mine: Dictionary = {}
	for row: Dictionary in fr.board(fr.player_index).rows:
		if bool(row.me):
			mine = row
	var line: String = hud.tower.lines[int((m.get("board") as Dictionary).pos) - 1]
	t.check(race.penalty > 1.0 and is_equal_approx(float(mine.get("pen", 0.0)), race.penalty) and line.contains(" YOU ") and line.contains("(+"),
		"a grid race there: the standings show the seconds too: \"%s\"" % line)
	app.show_menu()
	SaveData.use_file(SAVE)


## v6.33.0: an endurance race through the app, on a new save file: the race page's laps (on a
## circuit only), Start with 10 laps: ten cars, every race 10 laps, no medal target or best time; Esc
## pauses (nothing steps), Enter goes on; R while racing pauses too, with Restart lit (so one key can't
## throw a long race away), and R again starts it again; a finish (put in by hand) pays the endurance
## places and no medal, saves no record or best score, and the results say "of 10 · Pro grid" and "10 laps".
func _app_endurance(t, app: GameApp) -> void:
	t.section("the app: endurance races (v6.33.0)")
	var path := "user://test_game_endurance.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	var menu: MainMenu = app.ui.menu
	var races: RacePage = menu.race_page
	var page: CarPage = menu.car_page
	RacePage.laps = 0
	menu.select_car("racer")
	menu.select(0)
	menu.select_opponent("pro")
	menu.open_races("trial")
	var none_trial := not races.laps_c.visible
	menu.open_races("grid")
	var laps_of: Array = races.laps_c.options.map(func(o: Dictionary) -> int: return int(o.id))
	var shown: bool = races.laps_c.visible and laps_of == [0, 10, 20, 30, 40] and int(races.laps_c.value) == 0
	races.laps_c.pick(4)
	var forty := RacePage.laps == 40 and races.info_l.text.begins_with("Endurance: ten cars")
	races.laps_c.pick(1)
	races.go_on()
	t.check(none_trial and shown and forty and RacePage.laps == 10 and menu.page() == page and page.stamp.text == "Rookie Oval · Pro grid, 10 laps",
		"the race page: no laps to pick for a time trial; a grid race on Rookie Oval has its own 3, 10, 20, 30 or 40; with 10 the car page says \"%s\"" % page.stamp.text)
	page.go_on()
	RacePage.laps = 0
	RacePage.kind = "trial"
	var m: Node = app.mode
	var fr: FieldRace = m.get("field") if m != app.menu_mode else null
	if fr == null:
		t.check(false, "the endurance race starts")
		return
	var race: RaceState = m.get("race")
	var laps_ok := fr.endurance and fr.racers.size() == 10 and (m.get("ai_models") as Array).size() == 9 and race.laps == 10
	for r: FieldRace.Racer in fr.racers:
		laps_ok = laps_ok and r.race.laps == 10
	var hud: RaceHud = app.ui.hud
	var mode_text := hud.start_card.stamp.text
	t.check(laps_ok and int(m.get("endurance")) == 10 and mode_text == "Rookie Oval · Pro grid, 10 laps · Racer" and m.get("medal_target") == null and
		(m.get("record") as Dictionary).is_empty() and m.get("rec") == null and not m.counts_for_records() and not menu.visible,
		"Start: ten cars (nine AI models), every race 10 laps (\"%s\"); no medal target, best time or ghost recording" % mode_text)
	_run_until(m, func() -> bool: return m.get("phase") == "race" and race.time > 1.0, 10.0)
	t.check(hud.tower.lines.size() == 10 and hud.goals.lines.has("Last lap —") and hud.goals.lines.has("Best lap —"), "the race display: ten in the standings, the last and the best lap in place of a medal")
	var pages: RaceMenu = app.ui.race
	_tap(app, KEY_ESCAPE)
	var t0 := race.time
	for i in 30:
		m.update(1.0 / 60.0)
	var held: bool = m.get("paused") == true and app.mode == m and race.time == t0 and pages.page() == pages.pause and pages.pause.picked == "resume"
	_tap(app, KEY_ENTER)
	for i in 30:
		m.update(1.0 / 60.0)
	var going: bool = m.get("paused") == false and race.time > t0 + 0.3 and pages.page() == null
	_tap(app, KEY_R)
	var r_pauses: bool = m.get("paused") == true and race.time > 1.0 and m.get("phase") == "race" and pages.pause.picked == "restart" and pages.pause.hint_l.text == "The race starts again from the grid."
	var warned := String(m.call("restart_words", 14))
	_tap(app, KEY_R)
	var race2: RaceState = m.get("race")
	t.check(held and going, "Esc pauses (nothing steps), Enter goes on")
	t.check(r_pauses and warned.ends_with("you lose the 14 laps you have done.") and String(m.call("restart_words", 1)).ends_with("you lose the lap you have done.") and
		m.get("paused") == false and m.get("phase") == "countdown" and race2 != race and race2.laps == 10,
		"R while racing pauses too, with Restart lit (after 14 laps: \"%s\"); R again starts the race again (10 laps)" % warned)
	# a finish put in by hand: the endurance places, no medal, no record or best score
	_run_until(m, func() -> bool: return m.get("phase") == "race" and race2.time > 1.0, 10.0)
	race2.lap_times = PackedFloat64Array([70.0, 70.0, 70.0, 70.0, 70.0, 70.0, 70.0, 70.0, 70.0, 70.0])
	race2.finished = true
	race2.finish_time = 700.0
	var money0 := UiData.money()
	m.call("_on_finish")
	var fs: Dictionary = m.get("finish_state")
	var pay: Dictionary = fs.get("payout", {})
	var kinds: Dictionary = {}
	for it: Dictionary in pay.get("items", []):
		kinds[String(it.kind)] = true
	t.check(m.get("phase") == "finished" and int(pay.place) == 1 and kinds.has("endurance") and not kinds.has("medal") and not kinds.has("field") and
		String(pay.get("medal", "x")) == "" and SaveData.get_record("rookie-oval", "racer").is_empty() and SaveData.get_best_score("rookie-oval", "racer").is_empty() and
		int((fs.get("field", {}) as Dictionary).get("laps", 0)) == 10 and _results(app).contains("1st | of 10 · Pro grid") and _results(app).contains("| 10 laps |") and
		pages.results.table.rows.size() == 11 and not fs.has("medal") and not fs.has("unlocked") and UiData.money() == money0 + int(pay.money),
		"the finish: 1st (ten cars in the results), paid the 10-lap endurance places (%s) and no medal; no record or best score saved; \"1st of 10 · Pro grid, 10 laps\"" % UiFormat.money(int(pay.money)))
	_tap(app, KEY_ESCAPE)
	var up: bool = pages.page() == pages.results and app.mode == m
	_tap(app, KEY_ESCAPE)
	t.check(up and app.mode == app.menu_mode, "Esc after the finish: the results at once; Esc on them: back to the menu")
	SaveData.use_file(SAVE)


## v6.14.0 (the menu: v7.0.0): championships through the app, on a new save file: T opens the cups, with no
## trophy yet; a shut cup is refused; with the tracks open a Pro Rookie Cup asks for the car, then starts
## its first race (you last on the grid); race 1 driven by the medal autopilot: the results'
## cup line, their one button, R doesn't race it again, Enter goes to the standings (the cups page over the
## menu, the next track picked, the cup in the save file); race 2 from your slot by the standings, left from
## the pause: it doesn't count; race 2's results given, race 3 left at once: the trophy moment
## (the top three of the standings with their trophies on the podium, the final standings and the cup's
## pay in the results, the trophy on the cups page), Esc to the menu; the same cup again pays nothing new;
## Quit cup asks, then drops the cup and pays nothing.
func _app_cup(t, app: GameApp) -> void:
	t.section("the app: championships (v6.14.0)")
	var path := "user://test_game_cups.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	app.cup = null
	var menu: MainMenu = app.ui.menu
	var cups: CupPage = menu.cups
	var msg: Label = app.message.text_l
	CupPage.picked_cup = ""
	CupPage.picked_level = ""
	menu.go_tab("race")
	menu.select_car("racer")
	menu.select(0)
	app.input.press("KeyT")
	menu.handle_keys(app.input)
	var no_trophy := cups.strip.tiles.size() == Cups.ids().size() and cups.strip.tiles.all(func(x: UiTile) -> bool: return x.medal == "")
	t.check(menu.page() == cups and not cups.is_standings and CupPage.picked_cup == "rookie" and cups.strip.tiles[0].locked and cups.go_btn.text == "Go to Rookie Oval" and
		cups.pay_l.text.begins_with("Still shut: it opens with Hairpin Valley") and no_trophy and cups.note() == "0 of 35 trophies",
		"T opens the cups on a new career: 7 cups, 0 of 35 trophies; the Rookie Cup is picked and shut (\"%s\"), its button goes to Rookie Oval" % cups.pay_l.text)
	app.start_cup("rookie", "pro")
	t.check(app.mode == app.menu_mode and app.cup == null and app.message.visible and msg.text.contains("Hairpin Valley"), "a locked cup is refused, naming the tracks still locked")
	app.message.close()
	SaveData.unlock_tracks(true)
	CupPage.picked_level = "pro"
	menu.refresh()
	var win := UiData.cup_pays("rookie", "pro", 1)
	t.check(cups.go_btn.text == "Start cup" and not cups.go_btn.disabled and cups.level_c.value == "pro" and cups.pay_l.text.contains(UiFormat.money(int(win.money))),
		"with the tracks open the button reads Start cup: \"%s\"" % cups.pay_l.text)
	app.input.press("Enter")
	menu.handle_keys(app.input)
	t.check(menu.page() == menu.car_page and app.cup == null and app.mode == app.menu_mode and menu.car_page.stamp.text == "Rookie Cup · Pro drivers",
		"v6.19: Enter asks for the car first: the car page (\"%s\"); no cup yet" % menu.car_page.stamp.text)
	app.input.press("Enter")
	menu.handle_keys(app.input)
	var m: Node = app.mode
	var fr: FieldRace = m.get("field") if m != app.menu_mode else null
	var hud: RaceHud = app.ui.hud
	var pages: RaceMenu = app.ui.race
	t.check(fr != null and not menu.visible and app.cup != null and m.get("cup") == app.cup and hud.start_card.stamp.text == "Rookie Cup, race 1 of 3 · Rookie Oval · Pro grid · Racer" and
		fr.racers[fr.player_index].slot == 5 and SaveData.get_cup_run().get("cup") == "rookie",
		"Enter starts it: \"%s\", you last on the grid, the cup in the save file" % hud.start_card.stamp.text)
	if fr == null:
		return
	var track: BuiltTrack = m.get("track")
	var medals := Medals.medal_times(track, "racer")
	_feed(app, Autopilot.medal(track, float(medals.run.aLat), float(medals.run.lookK), true, Autopilot.DECEL, Cars.spec("racer")))
	var money0 := UiData.money()
	_run_until(m, func() -> bool: return m.get("phase") == "finished", 200.0)
	_feed(app, null)
	var place := fr.position(fr.player_index)
	var fs: Dictionary = m.get("finish_state")
	var cup_line := "Race 1 of 3 in the Rookie Cup: +%d points." % Cups.points_for(place)
	t.check(m.get("phase") == "finished" and _results(app).contains(cup_line) and _has_buttons(app, ["standings"]) and
		UiData.money() == money0 + int((fs.payout as Dictionary).money) and String((fs.payout as Dictionary).get("medal", "")) != "" and app.cup.races_done() == 0,
		"race 1 driven to the finish: %s, paid as a grid race (%s with the medal), \"%s\", and one button: Standings" % [
		Field.place_name(place), UiFormat.money(int((fs.payout as Dictionary).money)), cup_line])
	_tap(app, KEY_R)
	var still: bool = app.mode == m and m.get("phase") == "finished"
	_run_until(m, func() -> bool: return m.get("podium_on") == true, 5.0)
	_tap(app, KEY_R)
	still = still and app.mode == m and pages.page() == pages.results
	_tap(app, KEY_ENTER)
	var after1: Array = app.cup.races[0].keys() if app.cup != null and app.cup.races.size() > 0 else []
	t.check(still and app.mode == app.menu_mode and menu.page() == cups and cups.is_standings and app.cup.races_done() == 1 and after1.size() == 6 and
		int(app.cup.races[0]["you"].place) == place and menu.selected_track == 1 and CupRun.from_dict(SaveData.get_cup_run()).to_dict() == app.cup.to_dict() and
		cups.table.rows.size() == 7 and cups.go_btn.text == "Race 2" and cups.text_l.text.contains("Next: Hairpin Valley") and cups.cards.at == 1,
		"R after the finish doesn't race it again; Enter: the standings over the menu (six rows, you %s), Hairpin Valley picked behind them, the cup saved; the button reads Race 2" % Field.place_name(app.cup.place()))
	# race 2: from your slot by the standings; Esc before the finish doesn't count it (v6.19: Enter on the
	# standings opens the car page, Enter there starts the race)
	app.input.press("Enter")
	menu.handle_keys(app.input)
	app.input.press("Enter")
	menu.handle_keys(app.input)
	m = app.mode
	fr = m.get("field") if m != app.menu_mode else null
	var slot_ok := false
	if fr != null:
		var g := app.cup.grid()
		var me: Car = m.get("car")
		var tr2: BuiltTrack = m.get("track")
		slot_ok = fr.racers[fr.player_index].slot == g.find(Cups.PLAYER) and absf(me.prog - float(tr2.start_idx)) < 0.05 and tr2.id == "hairpin-valley"
		for k in Field.AI_COUNT:
			var r: FieldRace.Racer = fr.racers[k]
			slot_ok = slot_ok and String(r.info.id) == g[r.slot] and ((r.car.prog > me.prog) == (r.slot < fr.racers[fr.player_index].slot))
	t.check(slot_ok and hud.start_card.stamp.text.begins_with("Rookie Cup, race 2 of 3 · Hairpin Valley"),
		"race 2 on Hairpin Valley: the grid in standings order (%s), you %s on the usual start spot, the cars ahead of you in the standings ahead of you" % [", ".join(app.cup.grid()), Field.place_name(app.cup.grid().find(Cups.PLAYER) + 1)])
	_run_until(m, func() -> bool: return m.get("phase") == "race", 5.0)
	_tap(app, KEY_ESCAPE)
	var away: String = pages.pause.list.rows.back().text
	t.check(_pause_row(app, "menu") and away == "Quit to the standings" and app.mode == app.menu_mode and cups.is_standings and app.cup.races_done() == 1,
		"the pause of race 2 has \"%s\": the race doesn't count (still 1 of 3 done)" % away)
	# race 2's results given (you win it), race 3 started and left at once: the trophy moment
	var rows2: Array = [{"id": Cups.PLAYER, "place": 1}]
	for k in Field.AI_COUNT:
		rows2.append({"id": app.cup.drivers[k], "place": k + 2})
	app.cup_result(rows2)
	app.cup_standings()
	# (v6.19) the car page comes up before every cup race, with the cup's car picked: another car you own
	# becomes the cup's car from this race on; one you don't own is offered for sale and nothing starts
	menu.select_car("kestrel")
	cups.next_race.emit()
	var page: CarPage = menu.car_page
	var page_ok: bool = menu.page() == page and UiData.picked_car() == "racer" and app.mode == app.menu_mode and page.stamp.text == "Rookie Cup · Race 3: Ramp Rally"
	menu.select_car("kestrel")
	var price := UiData.car_price("kestrel")
	SaveData.add_money(maxi(0, price - UiData.money()))
	menu.refresh()
	page.go_on()
	var refused: bool = app.mode == app.menu_mode and app.cup.car == "racer" and app.message.visible and app.message.asking and msg.text.contains("Kestrel costs")
	app.message.close()
	SaveData.give_car("kestrel")
	menu.refresh()
	var reads_race: bool = page.go_btn.text == "Race"
	app.input.press("Enter")
	menu.handle_keys(app.input)
	m = app.mode
	fr = m.get("field") if m != app.menu_mode else null
	if fr == null:
		t.check(false, "race 3 starts")
		return
	t.check(page_ok and refused and reads_race and app.cup.car == "kestrel" and SaveData.get_cup_run().get("car") == "kestrel" and str((m.get("car_def") as Dictionary).id) == "kestrel" and
		app.cup.races_done() == 2 and not menu.visible,
		"v6.19: Race 3 opens the car page with the cup's car (the Racer); the Kestrel is offered for sale until it is yours, then race 3 runs with it and the cup keeps it (2 races stay counted)")
	var money1 := UiData.money()
	m.set("phase", "finished")
	m.call("cup_continue")
	var cplace := app.cup.place() if app.cup != null else 0
	var pod: Podium = m.get("podium")
	var fs3: Dictionary = m.get("finish_state")
	var pay: Dictionary = fs3.get("payout", {})
	var cupids := Economy.cup_ids("rookie", "pro", cplace)
	var pids: PackedStringArray = []
	for it: Dictionary in pay.get("items", []):
		pids.append(String(it.id))
	var podium_ok := (pod != null and pod.visible and pod.has(1) and pod.has(2) and pod.has(3) and pod.trophy(1) != null and pod.trophy(1).kind == "gold" and
		pod.trophy(3).kind == "bronze" and pod.camera.current)
	t.check(m.get("trophy_on") == true and podium_ok and fs3.has("cup_final") and pages.page() == pages.results and _results(app).contains("%s | of 6 · Pro drivers" % Field.place_name(cplace)) and
		pages.results.shown == "standings" and pages.results.table.rows.size() == 7 and _has_buttons(app, ["cups", "menu"]) and pids == cupids and UiData.money() == money1 + int(pay.get("money", 0)) and SaveData.cup_place("rookie", "pro") == cplace and SaveData.get_cup_run().is_empty(),
		"race 3 left at once: the trophy moment: the top three of the standings on the podium with gold, silver and bronze trophies, the results with the final standings (you %s) and the cup's pay (%s: %s), the place kept, the cup gone from the save file" % [
		Field.place_name(cplace), ", ".join(pids), UiFormat.money(int(pay.get("money", 0)))])
	_tap(app, KEY_ESCAPE)
	var on_menu: bool = app.mode == app.menu_mode and app.cup == null and menu.visible and menu.page() == menu.track_page
	menu.show_cups(true)
	var got := Cups.trophy(cplace)
	t.check(on_menu and not cups.is_standings and int((UiData.cup_trophies().get("rookie", {}) as Dictionary).get("pro", 0)) == cplace and cups.strip.tiles[0].medal == got and
		cups.cabinet.cup == "rookie" and cups.note() == "%d of 35 trophies" % (1 if got != "" else 0),
		"Esc: the menu; the cups page shows the Rookie Cup's %s (%s)" % [got if got != "" else "place", cups.note()])
	# the same cup and place again pays nothing new
	var again := Economy.cup_payout("rookie", "pro", cplace, SaveData.cup_paid())
	# Quit cup: asks, then drops the cup without pay
	app.start_cup("asphalt", "amateur")
	var money2 := UiData.money()
	app.cup_result(rows2.map(func(r: Dictionary) -> Dictionary: return {"id": String(r.id) if String(r.id) == Cups.PLAYER else app.cup.drivers[int(r.place) - 2], "place": r.place}))
	app.cup_standings()
	var quit_shown: bool = cups.quit_btn.visible
	cups.quit_btn.pressed.emit()
	var asked: bool = app.message.visible and app.message.asking and msg.text.contains("pays nothing")
	app.message.confirm()
	t.check(again.items.is_empty() and quit_shown and asked and app.cup == null and SaveData.get_cup_run().is_empty() and UiData.money() == money2 and menu.page() == cups and
		not cups.is_standings and not cups.quit_btn.visible,
		"the same place in the same cup again pays nothing new; Quit cup asks first, then the cup is gone, nothing paid, the cups to pick from back")
	menu.show_cups(false)
	# (a sound's minimum gap is real time: the next section's first Buy confirm isn't held back by Quit cup's)
	(app.audio.get("_last") as Dictionary).clear()
	SaveData.use_file(SAVE)


## v6.8.0 (the menu: v7.0.0): the tracks open one at a time, on a new save file. Only Rookie Oval is open;
## the other tiles have a padlock. A shut track can be picked: its page says what opens it and its button
## goes to the track to win first; Drive and Race the AI are refused with a message, while
## Watch the AI and the training screen (but not its Race best) work there. A bronze on Rookie
## Oval opens Hairpin Valley: the results say so and their yellow button goes there; its tile is NEW until it is picked.
func _app_unlock(t, app: GameApp) -> void:
	t.section("the app: the tracks open one at a time (v6.8.0)")
	var path := "user://test_game_unlock.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	var menu: MainMenu = app.ui.menu
	var msg: Label = app.message.text_l
	var page: TrackPage = menu.track_page
	var tiles: Array[UiTile] = page.strip.tiles
	menu.go_tab("race")
	menu.select_car("racer")
	menu.select_opponent("rookie")
	menu.select(1)
	var locked := tiles.filter(func(x: UiTile) -> bool: return x.locked).size()
	t.check(not tiles[0].locked and locked == 22 and tiles[1].tooltip_text.contains("bronze or better on Rookie Oval to open it") and
		tiles[2].tooltip_text.contains("Hairpin Valley") and UiData.open_track_count() == 1 and page.note() == "1 of 23 tracks open",
		"a new career: only Rookie Oval is open; 22 tiles locked (Hairpin Valley: %s)" % tiles[1].tooltip_text)
	t.check(menu.selected_track == 1 and page.lock_row.visible and page.lock_l.text == "Win bronze or better on Rookie Oval to open it" and
		page.race_btn.text == "Go to Rookie Oval" and page.watch_btn.visible,
		"Hairpin Valley can be picked: the page says what opens it, its button goes to Rookie Oval, and the AI can be watched there")
	app.play("human", false)
	t.check(app.mode == app.menu_mode and app.message.visible and msg.text.contains("Hairpin Valley opens when you win a bronze medal or better on Rookie Oval") and
		msg.text.contains("You can watch the AI drive it"), "Drive there: refused with a message saying what opens it")
	app.message.close()
	app.play("human", true)
	t.check(app.mode == app.menu_mode and app.message.visible and msg.text.contains("Hairpin Valley opens"), "Race the Rookie AI there: refused too")
	app.message.close()
	inp_enter(app)
	t.check(app.mode == app.menu_mode and not app.message.visible and menu.page() == page and menu.selected_track == 0, "Enter on the shut track: to Rookie Oval, the one to win first")
	menu.select(1)
	page.watch_btn.pressed.emit()
	menu.race_page.pick("trial")
	var shut: Array = menu.race_page.cards.cards.map(func(c: Control) -> bool: return c.get("locked"))
	t.check(menu.page() == menu.race_page and RacePage.kind == "watch" and shut == [true, true, true, false], "Watch the AI there: the race page, with every other kind shut")
	menu.go_tab("race")
	RacePage.kind = "trial"
	if AiLink.ready():
		app.play("ai", false)
		t.check(app.mode != app.menu_mode and app.mode.get("driver") == "ai" and app.mode.get("track") == app.tracks[1],
			"Watch the Rookie AI on Hairpin Valley: it works (the AI lab works on every track)")
		app.show_menu()
		menu.go_tab("ai")
		menu.link("train")
		t.check(menu.page() == menu.train and menu.train.tracks() == ["hairpin-valley"] and not menu.train.start_btn.disabled, "an AI can train there too: the page where it begins has Hairpin Valley ticked")
		menu.go_tab("race")
	# a bronze on Rookie Oval opens Hairpin Valley
	menu.select(0)
	var track: BuiltTrack = app.tracks[0]
	var medals := Medals.medal_times(track, "racer")
	var reads_race: bool = page.race_btn.text == "Race" and not page.watch_btn.visible and not page.lock_row.visible
	app.play("human", false)
	var m: Node = app.mode
	t.check(m != app.menu_mode and m.get("track") == track and reads_race, "Rookie Oval drives")
	# (the medal autopilot's author run: any medal from bronze up opens the next track)
	_feed(app, Autopilot.medal(track, float(medals.run.aLat), float(medals.run.lookK), true, Autopilot.DECEL, Cars.spec("racer")))
	_run_until(m, func() -> bool: return m.get("phase") == "finished", 200.0)
	_feed(app, null)
	var fs: Dictionary = m.get("finish_state")
	var u: Dictionary = fs.get("unlocked", {})
	t.check(m.get("phase") == "finished" and String(fs.get("payout", {}).get("medal", "")) != "" and u.get("id") == "hairpin-valley" and u.get("name") == "Hairpin Valley" and
		_results(app).contains("Hairpin Valley is now open.") and _has_buttons(app, ["next", "retry", "garage", "menu"]),
		"the %s medal on Rookie Oval: \"Hairpin Valley is now open.\", and the first button goes on to it" % String(fs.get("payout", {}).get("medal", "")))
	_run_until(m, func() -> bool: return app.ui.race.page() != null, 5.0)
	_tap(app, KEY_ENTER)
	t.check(app.mode == app.menu_mode and menu.selected_track == 1 and menu.page() == menu.car_page and menu.car_page.stamp.text.begins_with("Hairpin Valley"),
		"Enter: Hairpin Valley picked, at its car page (\"%s\")" % menu.car_page.stamp.text)
	UiData.mark_new_track("hairpin-valley")
	menu.go_tab("race")
	menu.select(0)
	menu.refresh()
	t.check(not tiles[1].locked and tiles[1].tag == "NEW" and tiles[2].locked and UiData.open_track_count() == 2 and SaveData.opened_tracks() == PackedStringArray(["hairpin-valley"]),
		"back on the menu: Hairpin Valley's tile is open and NEW; Ramp Rally is still locked")
	menu.select(1)
	t.check(tiles[1].tag == "" and page.race_btn.text == "Race" and not page.lock_row.visible, "picking it clears NEW; the button reads Race")
	UiData.mark_new_track("hairpin-valley")
	menu.refresh()
	var shown: bool = tiles[1].tag == "NEW"
	m = app.start_play({"track": track, "driver": "human"})
	app.show_menu()
	t.check(shown and not UiData.is_new_track("hairpin-valley") and tiles[1].tag == "", "NEW shows once: leaving the menu clears it too")
	# a finish without a medal opens nothing; a bronze on an open track whose next one is open: no announcement
	var none := Unlocks.claim("hairpin-valley", "")
	var again := Unlocks.claim("rookie-oval", "author")
	t.check(none == "" and again == "" and not Unlocks.is_open("ramp-rally"), "no medal: nothing opens; a medal again on Rookie Oval: nothing new to announce")
	app._finish_build_task()
	SaveData.use_file(SAVE)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	menu.select(0)
	app._finish_build_task()
	menu.refresh()


## Enter on the menu (the menu reads the game's input).
func inp_enter(app: GameApp) -> void:
	app.input.clear_pressed()
	app.input.press("Enter")
	app.ui.menu.handle_keys(app.input)
	app.input.clear_pressed()


## v6.5.0: the career in the app, on a new save file: $0, 0 points and only the Racer; a car that isn't
## yours says how much money is missing, or (with the money) asks and is bought; Race the AI
## against a level is the shipped network with that level's speed cap, which finishes in its
## stored time; the finish pays the medal and the win (once); losing to the Elite pays nothing
## new; an older save file's medals are paid once, with a message.
func _app_career(t, app: GameApp) -> void:
	t.section("the app: money, points, the car shop and the AI opponents (v6.5.0)")
	var path := "user://test_game_career.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	var menu: MainMenu = app.ui.menu
	var msg: Label = app.message.text_l
	var money_l := menu.top.money_l
	var points_l := menu.top.points_l
	var races: RacePage = menu.race_page
	var page: CarPage = menu.car_page
	menu.go_tab("race")
	menu.select(0)
	menu.select_car("racer")
	menu.select_opponent("rookie")
	t.check(UiData.money() == 0 and UiData.points() == 0 and SaveData.owned_cars() == PackedStringArray(["racer"]) and money_l.text == "$0" and
		points_l.text == "0 PTS" and menu.track_page.race_btn.text == "Race", "a new career: $0, 0 points, only the Racer (the top bar: %s, %s)" % [money_l.text, points_l.text])

	# the shop (v6.19: the car page, opened by choosing a race): the yellow button of a car that isn't yours
	menu.ask_car("drive")
	var go: UiSlab = page.go_btn
	menu.select_car("kestrel")
	t.check(menu.page() == page and go.text == "Need $10,000 more" and go.disabled and not page.garage_btn.visible and not page.setup.visible and page.strip.tiles[1].side == "$10,000",
		"the Kestrel picked on the car page: not yours, for $10,000 (the button reads \"%s\"; no set-up, no garage)" % go.text)
	app.play("human", false)
	t.check(app.mode == app.menu_mode and app.message.visible and not app.message.asking and msg.text.contains("costs $10,000") and
		msg.text.contains("$10,000 more to go"), "Drive it with $0: a message says how much is missing; still on the menu")
	app.message.close()
	SaveData.add_money(12500)
	menu.refresh()
	t.check(go.text == "Buy $10,000" and not go.disabled and money_l.text == "$12,500", "with $12,500 the button reads Buy $10,000")
	go.pressed.emit()
	t.check(app.message.asking and msg.text.contains("costs $10,000") and msg.text.contains("$2,500 is left") and app.mode == app.menu_mode,
		"Buy asks first (what it costs, what is left)")
	app.message.close()
	t.check(not SaveData.owns_car("kestrel") and UiData.money() == 12500, "Cancel: nothing bought")
	go.pressed.emit()
	app.message.confirm()
	t.check(SaveData.owns_car("kestrel") and UiData.money() == 2500 and go.text == "Start" and page.setup.visible and page.garage_btn.visible and money_l.text == "$2,500" and
		app.mode == app.menu_mode and not app.message.visible and menu.page() == page, "yes: the Kestrel is yours, $2,500 left (the top bar says so); the car page reads Start")
	go.pressed.emit()
	t.check(app.mode != app.menu_mode and str(app.mode.get("car_def").id) == "kestrel" and not menu.visible, "now Start drives it")
	app.show_menu()

	# Race the Rookie AI on Seaside Stunts with the Racer (the author run of the medal sweep; the
	# track is opened first, as a bronze on Lighthouse Bay would: this new career has only track 1)
	var tid := "seaside-stunts"
	var ti := Tracks.ids().find(tid)
	SaveData.open_track(tid)
	menu.select_car("racer")
	menu.select(ti)
	var track: BuiltTrack = app.tracks[ti]
	var rookie_t := Opponents.time_of(tid, "racer", "rookie")
	var elite_t := Opponents.time_of(tid, "racer", "elite")
	menu.open_races("duel")
	var duel := races.cards.cards[1]
	var pays: int = int(Economy.payout(tid, "", "rookie", PackedStringArray()).money)
	t.check(rookie_t > 0.0 and races.ai_c.value == "rookie" and races.ai_c.options[0].sub == RacePage.short_time(rookie_t) and UiFormat.time(rookie_t).begins_with(races.ai_c.options[0].sub) and
		duel.foot == "Beating Rookie pays %s" % UiFormat.money(pays), "the race page: the Rookie AI finishes Seaside Stunts in %s; \"%s\"" % [races.ai_c.options[0].sub, duel.foot])
	menu.go_tab("race")
	var money0 := UiData.money()
	var points0 := UiData.points()
	app.play("human", true)
	var m: Node = app.mode
	t.check(m != app.menu_mode and m.get("with_ghost") == true and m.get("level") == "rookie" and float(m.get("cap")) == Opponents.cap_of(tid, "racer", "rookie") and
		app.ui.hud.start_card.stamp.text == "Seaside Stunts · Against the Rookie AI · Racer" and (m.get("ghost").car as Car).spec == Opponents.spec("racer"),
		"Race the Rookie AI: its car (v6.25: the AI's level 3 Racer) next to yours (cap %.1f m/s); \"%s\"" % [float(m.get("cap")), app.ui.hud.start_card.stamp.text])
	var medals := Medals.medal_times(track, "racer")
	_feed(app, Autopilot.medal(track, float(medals.run.aLat), float(medals.run.lookK), true, Autopilot.DECEL, Cars.spec("racer")))
	_run_until(m, func() -> bool: return m.get("phase") == "finished", 200.0)
	_feed(app, null)
	var race: RaceState = m.get("race")
	var fs: Dictionary = m.get("finish_state")
	var p: Dictionary = fs.get("payout", {})
	# (v6.32) the run's laps and sectors in the track's top 10s: items of their own, points only
	var top_items: Array = (p.get("items", []) as Array).filter(func(it: Dictionary) -> bool: return it.kind == "top")
	var ids: Array = (p.get("items", []) as Array).filter(func(it: Dictionary) -> bool: return it.kind != "top").map(func(it: Dictionary) -> String: return String(it.id))
	var top_pts := 0
	for it: Dictionary in top_items:
		top_pts += int(it.points)
	var tops: Dictionary = SaveData.get_tops(tid)
	var best_lap: float = Array(race.lap_times).min()
	var in_list: bool = (tops.laps as Array).any(func(e: Dictionary) -> bool: return e.car == "racer" and e.time == best_lap)
	var top_ids: Array = top_items.map(func(it: Dictionary) -> String: return String(it.id))
	var page_r: ResultsPage = app.ui.race.results
	page_r.show_table("earned")
	var top_row: Array = page_r.table.rows.filter(func(r: Dictionary) -> bool: return r.text == "Top 10")
	t.check(top_ids == ["top-laps", "top-s1", "top-s2", "top-s3"] and top_pts > 0 and in_list and str(top_items[0].label).begins_with("Top 10 run: ") and
		top_items.all(func(it: Dictionary) -> bool: return int(it.money) == 0) and top_row.size() == 1 and top_row[0].cols == ["+%d" % top_pts] and top_row[0].value == "" and
		String(top_row[0].tip).contains(str(top_items[0].label)),
		"the run's laps and sectors go in Seaside Stunts' top 10s (%s; %d points), one row of the results without money" % [
		", ".join(PackedStringArray(top_items.map(func(it: Dictionary) -> String: return "%s +%d" % [it.label, it.points]))), top_pts])
	# (v6.15: no nitro in races against the AI, so the author run's autopilot is slower here than the
	# author time; the medal it earns still counts and pays)
	var got := Medals.medal_for(medals, race.finish_time)
	var want: Array = []
	for k in range(Medals.ORDER.size() - 1, Medals.ORDER.find(got) - 1, -1):
		want.append(Medals.ORDER[k])
	want.append("ai-rookie")
	var w_money := 0
	var w_points := 0
	for id: String in want:
		w_money += int(Economy.reward(tid, id).money)
		w_points += int(Economy.reward(tid, id).points)
	# (v6.30) and the run's score: $1 per 100 points
	var sc_money := Economy.score_money(int((fs.get("score", {}) as Dictionary).get("total", 0)))
	if sc_money > 0:
		want.append("score")
		w_money += sc_money
	t.check(race.finished and race.finish_time > float(medals.author) and got != "" and ids == want and int(p.money) == w_money and int(p.points) == w_points + top_pts and
		p.get("won") == true and p.get("level") == "rookie" and _results(app).contains("You win") and _results(app).contains("You beat the Rookie AI: it is still on its way.") and
		UiData.money() == money0 + w_money and UiData.points() == points0 + w_points + top_pts and int(p.points_total) == UiData.points() and app.ui.race.finished,
		"the author run without nitro (%s, author %s) beats the Rookie AI: paid %s and the Rookie win, %s and %d pts" % [
		RaceState.format_time(race.finish_time), RaceState.format_time(float(medals.author)), ", ".join(PackedStringArray(want.slice(0, want.find("ai-rookie")))), UiFormat.money(w_money), w_points])
	var u: Dictionary = fs.get("unlocked", {})
	t.check(u.get("id") == "forest-rally" and u.get("number") == "13" and SaveData.opened_tracks().has("forest-rally") and UiData.is_new_track("forest-rally") and
		_results(app).contains("Forest Rally is now open."), "and it opens the next track: \"Forest Rally is now open.\"")
	var gr: RaceState = m.get("ghost").race
	_run_until(m, func() -> bool: return gr.finished, 120.0)
	t.check(gr.finished and absf(gr.finish_time - rookie_t) < 0.0005, "the Rookie AI finishes in its stored time %s (%s: the race against it is the one tools/opponents.gd measured)" % [
		UiFormat.time(rookie_t), RaceState.format_time(gr.finish_time)])
	app.show_menu()
	menu.open_races("duel")
	t.check(money_l.text == UiFormat.money(money0 + w_money) and duel.foot == "Rookie beaten already", "back on the menu: %s; %s" % [money_l.text, duel.foot])

	# lose to the Elite AI: nothing new is paid
	menu.select_opponent("elite")
	var money1 := UiData.money()
	app.play("human", true)
	m = app.mode
	_feed(app, Autopilot.medal(track, 15.0, 1.3, false, Autopilot.DECEL, Cars.spec("racer")))
	_run_until(m, func() -> bool: return m.get("phase") == "finished", 200.0)
	_feed(app, null)
	race = m.get("race")
	gr = m.get("ghost").race
	fs = m.get("finish_state")
	p = fs.get("payout", {})
	var sc_only := Economy.score_money(int((fs.get("score", {}) as Dictionary).get("total", 0)))
	var not_score: Array = (p.get("items", [1]) as Array).filter(func(it: Variant) -> bool: return not (it is Dictionary and it.kind in ["score", "top"]))
	t.check(race.finished and gr.finished and absf(gr.finish_time - elite_t) < 0.0005 and race.finish_time > gr.finish_time and
		_results(app).contains("You lose") and _results(app).contains("The Elite AI was %s s faster." % ResultsPage.secs(race.finish_time - gr.finish_time)) and
		_has_buttons(app, ["retry", "next", "garage", "menu"]) and m.get("level") == "elite" and p.get("won") == false and not_score.is_empty() and
		int(p.get("money", -1)) == sc_only and UiData.money() == money1 + sc_only, "a slower run (%s) loses to the Elite AI (%s, its stored time): nothing new is paid but the score's %s (v6.30)" % [
		RaceState.format_time(race.finish_time), RaceState.format_time(gr.finish_time), UiFormat.money(sc_only)])
	app.show_menu()

	# My AI: the player's own network as before (no AI rewards)
	menu.open_races("duel")
	menu.select_opponent(UiData.MY_AI)
	t.check(races.ai_c.value == UiData.MY_AI and duel.foot == "Your own AI pays nothing" and UiData.get_setting("opponent") == UiData.MY_AI, "My AI: a duel against the car's own network, which pays nothing")
	menu.select_opponent("rookie")
	menu.go_tab("race")
	RacePage.kind = "trial"

	# an older save file: its medals are paid once, with a message
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 3, "records": {"rookie-oval": {"racer": {"time": float(Medals.medal_times(app.tracks[0], "racer").gold) - 0.1,
		"splits": [], "physics": Car.PHYSICS_VERSION, "sig": app.tracks[0].signature(), "date": "x"}}}}))
	f.close()
	SaveData.use_file(path)
	app._welcome()
	t.check(app.message.visible and msg.text.contains("3 medals you already hold paid $1,600 and 70 points") and money_l.text == "$1,600" and
		UiData.money() == 1600, "a version 3 save file with a gold time: paid $1,600 and 70 points once, and a message says so")
	app.message.close()
	app._welcome()
	t.check(not app.message.visible, "the message shows once")
	SaveData.use_file(SAVE)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	menu.refresh()


## v6.11.0 (the garage: v7.0.0): the garage in the app: a locked car's part says so, money short says
## how much, the yellow button buys the next level; the races drive the upgraded car, the AI
## opponents their own car (v6.25: every part at level 3, whatever you bought); Watch the AI with the
## player's own network too.
func _app_upgrades(t, app: GameApp) -> void:
	t.section("the app: car upgrades (v6.11.0)")
	var path := "user://test_game_upgrades.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	var menu: MainMenu = app.ui.menu
	var msg: Label = app.message.text_l
	var money_l := menu.top.money_l
	var page: GaragePage = menu.garage
	menu.show_garage(true)
	menu.select_car("kestrel")
	t.check(menu.page() == page and page.list.rows.size() == 11 and page.list.rows.all(func(r: Dictionary) -> bool: return r.value == "" and r.dim) and
		page.level_l.text == "Not yours yet" and page.buy_btn.text == "Need %s more" % UiFormat.money(UiData.car_price("kestrel")),
		"the Kestrel not yours: its eleven parts have no price, the yellow button is the car's (\"%s\")" % page.buy_btn.text)
	app.offer_upgrade("kestrel", "engine")
	t.check(app.message.visible and not app.message.asking and msg.text.contains("Buy the Kestrel first"), "a locked car's part: a message says buy the car first")
	app.message.close()
	menu.select_car("racer")
	page.part = "engine"
	menu.refresh()
	var e1 := Upgrades.price("racer", "engine", 1)
	t.check(page.list.rows[0].text == "Engine" and page.list.rows[0].value == UiFormat.money(e1) and page.level_l.text == "Level 0 of 10" and page.now_l.text == "Stock" and
		page.buy_btn.disabled and page.buy_btn.text == "Need %s more" % UiFormat.money(e1),
		"the Racer (yours) with $0: its engine at level 0, the next level %s, the button off (\"%s\")" % [UiFormat.money(e1), page.buy_btn.text])
	inp_enter(app)
	t.check(app.message.visible and not app.message.asking and msg.text.contains("%s more to go" % UiFormat.money(e1)) and SaveData.get_upgrades("racer")[0] == 0,
		"Enter on it with $0: a message says %s more to go; nothing bought" % UiFormat.money(e1))
	app.message.close()
	SaveData.add_money(e1 + 1000)
	menu.refresh()
	var ready: bool = not page.buy_btn.disabled and page.buy_btn.text == "Buy %s" % UiFormat.money(e1) and page.next_l.text == "+5 % power"
	inp_enter(app)
	t.check(ready and SaveData.get_upgrades("racer") == PackedInt32Array([1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) and UiData.money() == 1000 and money_l.text == "$1,000" and
		page.level_l.text == "Level 1 of 10" and page.list.rows[0].value == UiFormat.money(Upgrades.price("racer", "engine", 2)) and not app.message.visible,
		"with the money: the button reads Buy %s and level 1 gives +5 %% power; Enter buys it at once: $1,000 left, level 1 and the next price in the list" % UiFormat.money(e1))
	SaveData.set_upgrades("racer", PackedInt32Array([3, 3, 3, 3, 3]))
	page.part = "tyres"
	menu.refresh()
	t.check(page.level_l.text == "Level 3 of 10" and int(GaragePage.part_state("racer", "tyres").price) == Upgrades.price("racer", "tyres", 4),
		"v6.16: at level 3 of 10 the garage offers level 4 (%s)" % UiFormat.money(Upgrades.price("racer", "tyres", 4)))
	_app_trial(t, app)
	SaveData.set_upgrades("racer", PackedInt32Array([10, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5]))
	page.part = "tyres"
	menu.refresh()
	app.offer_upgrade("racer", "tyres")
	t.check(not page.buy_btn.visible and page.list.rows.all(func(r: Dictionary) -> bool: return r.value == "Full") and app.message.visible and not app.message.asking and
		msg.text.contains("level 10 of 10 already"), "every level bought: the list reads Full, no button; the app says so")
	app.message.close()
	menu.show_garage(false)
	# Drive: the upgraded car; Race the Rookie AI: the AI's car stock, its time the stored one
	app.selected_track = 0
	menu.select(0)
	var m: Node = app.start_play({"track": app.tracks[0], "driver": "human"})
	var up_spec := Upgrades.spec("racer", PackedInt32Array([10, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5]))
	t.check((m.get("car") as Car).spec == up_spec and m.get("levels") == PackedInt32Array([10, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5]), "Drive: the Racer with everything at the top (the supercharger at 5)")
	app.show_menu()
	# (v6.38) the wing turned down to 2 on this track: the race uses 2 (and records it); another track all 5
	SaveData.set_setup("racer", app.tracks[0].id, "wing", 2)
	m = app.start_play({"track": app.tracks[0], "driver": "human"})
	var w2 := PackedInt32Array([10, 10, 10, 10, 10, 5, 5, 5, 5, 2, 5])
	var w2_ok: bool = m.get("levels") == w2 and (m.get("car") as Car).spec == Upgrades.spec("racer", w2) and (m.get("car") as Car).spec.downforce < up_spec.downforce
	app.show_menu()
	m = app.start_play({"track": app.tracks[1], "driver": "human"})
	t.check(w2_ok and m.get("levels") == PackedInt32Array([10, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5]), "the wing at 2 on %s: the race there uses 2 of the 5 levels (less downforce); %s keeps all 5" % [
		app.tracks[0].name, app.tracks[1].name])
	app.show_menu()
	SaveData.set_setup("racer", app.tracks[0].id, "wing", 5)
	# (v6.39) Soft tyres on this track: the car has their grip and wears them; another track stays on Medium
	SaveData.set_setup("racer", app.tracks[0].id, "compound", 0)
	m = app.start_play({"track": app.tracks[0], "driver": "human"})
	var soft: Car = m.get("car")
	var soft_ok: bool = int(m.get("compound")) == 0 and soft.tyre_compound == 0 and is_equal_approx(soft.spec.mu, up_spec.mu * 1.05) and soft.spec.mass == up_spec.mass
	app.show_menu()
	m = app.start_play({"track": app.tracks[1], "driver": "human"})
	soft_ok = soft_ok and (m.get("car") as Car).spec == up_spec and (m.get("car") as Car).tyre_compound == Tyres.DEFAULT
	m.call("restart")
	soft_ok = soft_ok and (m.get("car") as Car).tyre_compound == Tyres.DEFAULT and (m.get("car") as Car).tyre_km == 0.0
	t.check(soft_ok, "Soft tyres on %s: the race there has 5 %% more grip on asphalt, wearing as it goes; %s stays on Medium (the car itself), new tyres again on a restart" % [
		app.tracks[0].name, app.tracks[1].name])
	app.show_menu()
	SaveData.set_setup("racer", app.tracks[0].id, "compound", 1)
	# (v6.41) the looks given on the car page: the race's car wears them (the paint, the livery, the underglow)
	SaveData.set_look("racer", "paint", 7)
	SaveData.set_look("racer", "livery", 4)
	SaveData.set_look("racer", "glow", 3)
	m = app.start_play({"track": app.tracks[1], "driver": "human"})
	var lm: CarModel = m.get("model")
	t.check(m.get("looks") == {paint = 7, livery = 4, glow = 3} and lm.looks == {paint = 7, livery = 4, glow = 3} and lm.glow_light != null and \
		int((lm.get("_mat") as ShaderMaterial).get_shader_parameter("livery")) == 4 and (m.get("car") as Car).spec == up_spec,
		"the Racer's looks (Blue paint, Chequer livery, lime underglow): its car in the race wears them, and drives the same")
	app.show_menu()
	for k: String in ["paint", "livery", "glow"]:
		SaveData.set_look("racer", k, 0)
	var fixture := "res://tests/fixtures/game_net.json"
	if AiLink.ready() and FileAccess.file_exists(fixture):
		var parsed: Dictionary = AiLink.parse_network_file(JSON.parse_string(FileAccess.get_file_as_string(fixture)))
		# an AI opponent: the AI's car (v6.25: every part at level 3, Opponents.UPGRADES; its stored times are that car's)
		m = app.start_play({"track": app.tracks[0], "driver": "human", "ghost": true, "net": parsed.net, "level": "rookie", "ai_car": "racer"})
		t.check((m.get("car") as Car).spec == up_spec and m.get("with_ghost") == true and (m.get("ghost").car as Car).spec == Opponents.spec("racer") and
			Opponents.spec("racer") == Upgrades.spec("racer", PackedInt32Array([3, 3, 3, 3, 3])),
			"Race the Rookie AI: you drive the upgraded Racer, the AI opponent the AI's Racer (every part at level 3)")
		app.show_menu()
		# the player's own network: the upgraded car (Watch the AI and Race my AI)
		m = app.start_play({"track": app.tracks[0], "driver": "ai", "net": parsed.net, "ai_car": "racer"})
		var watched: CarSpec = (m.get("car") as Car).spec
		app.show_menu()
		m = app.start_play({"track": app.tracks[0], "driver": "human", "ghost": true, "net": parsed.net, "ai_car": "racer"})
		t.check(watched == up_spec and (m.get("ghost").car as Car).spec == up_spec, "your own network (Watch the AI, Race my AI) drives the upgraded Racer")
		app.show_menu()
	SaveData.set_upgrades("racer", Upgrades.stock())
	m = app.start_play({"track": app.tracks[0], "driver": "human"})
	t.check((m.get("car") as Car).spec == Cars.spec("racer"), "back to stock: Drive drives the stock Racer (the same spec object)")
	app.show_menu()
	SaveData.use_file(SAVE)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	menu.refresh()


## (v6.34; the garage: v7.0.0) The supercharger in the app: shut below engine 5 (the button and the app say
## why); at 5 the button asks (the trial, half back on a miss), then the trial opens; nothing is paid until it
## ends; a miss takes half the price and fits nothing, a win fits the level.
func _app_trial(t, app: GameApp) -> void:
	var menu: MainMenu = app.ui.menu
	var page: GaragePage = menu.garage
	var msg: Label = app.message.text_l
	var tr: TrialScreen = menu.trial
	var level_of := func(id: String) -> int: return int(GaragePage.part_state("racer", id).level)
	SaveData.set_upgrades("racer", PackedInt32Array([10, 0, 0, 0, 4, 0, 0]))
	page.part = "aero"
	menu.refresh()
	var aero_off: bool = page.buy_btn.disabled and page.buy_btn.text == "Needs %s 5" % String(Upgrades.part("weight").name)
	app.offer_upgrade("racer", "aero")
	t.check(aero_off and app.message.visible and not app.message.asking and msg.text.contains("it opens at level 5") and msg.text.contains("is at level 4 now") and not tr.visible,
		"the aero tune (v6.35) with the weight at 4: its button reads \"%s\", the app says it opens at level 5; no trial" % page.buy_btn.text)
	app.message.close()
	SaveData.set_upgrades("racer", PackedInt32Array([4, 0, 0, 0, 0, 0, 0]))
	page.part = "supercharger"
	menu.refresh()
	var super_off: bool = page.buy_btn.disabled and page.buy_btn.text == "Needs %s 5" % String(Upgrades.part("engine").name)
	app.offer_upgrade("racer", "supercharger")
	t.check(super_off and app.message.visible and not app.message.asking and msg.text.contains("it opens at level 5") and msg.text.contains("is at level 4 now") and not tr.visible,
		"the supercharger with the engine at 4: \"%s\", the app says it opens at level 5; no trial" % page.buy_btn.text)
	app.message.close()
	SaveData.set_upgrades("racer", PackedInt32Array([5, 0, 0, 0, 0, 0, 0]))
	var s1 := Upgrades.price("racer", "supercharger", 1)
	SaveData.add_money(2 * s1)
	var m0 := UiData.money()
	menu.refresh()
	page.buy_btn.pressed.emit()
	var asked: bool = app.message.asking and msg.text.contains("press 4 arrows in the order shown, within 3.6 seconds") and \
		msg.text.contains("half the price (%s) comes back" % UiFormat.money(s1 / 2))
	app.message.confirm()
	var opened: bool = tr.visible and tr.running and tr.trial.level == 1 and UiData.money() == m0 and level_of.call("supercharger") == 0
	t.check(asked and opened, "at engine 5 the button asks (4 arrows in 3.6 seconds, half back: %s), then the trial opens; nothing paid yet" % UiFormat.money(s1 / 2))
	# a miss: a wrong arrow
	tr.step(TuneTrial.READY_TIME + 0.05)
	tr.press("up" if tr.trial.sequence[0] != "up" else "down")
	tr.step(TrialScreen.RESULT_TIME + 0.05)
	t.check(not tr.visible and level_of.call("supercharger") == 0 and UiData.money() == m0 - (s1 - s1 / 2) and app.message.visible and
		msg.text.contains("%s of the %s came back" % [UiFormat.money(s1 / 2), UiFormat.money(s1)]) and page.level_l.text == "Level 0 of 5",
		"a wrong arrow: no level, half of %s back (%s left); the app says so" % [UiFormat.money(s1), UiFormat.money(UiData.money())])
	app.message.close()
	# again, and a win
	page.buy_btn.pressed.emit()
	app.message.confirm()
	tr.step(TuneTrial.READY_TIME + 0.05)
	for d: String in tr.trial.sequence:
		tr.press(d)
		tr.step(0.2)
	tr.step(TrialScreen.RESULT_TIME + 0.05)
	t.check(not tr.visible and SaveData.get_upgrades("racer") == PackedInt32Array([5, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0]) and UiData.money() == m0 - (s1 - s1 / 2) - s1 and
		not app.message.visible and page.level_l.text == "Level 1 of 5" and page.list.rows[1].value == UiFormat.money(Upgrades.price("racer", "supercharger", 2)),
		"again and every arrow in time: supercharger level 1 fitted for %s; the garage offers level 2 (%s)" % [UiFormat.money(s1), UiFormat.money(Upgrades.price("racer", "supercharger", 2))])


## v6.7.0: the terminal in the app: ` opens it on the menu and over the settings (and the settings' Terminal
## button), its commands change the save file and the menu at once, the keys typed into it never
## reach the menu, and ` in a race does nothing.
func _app_terminal(t, app: GameApp) -> void:
	t.section("the app: the terminal (v6.7.0)")
	var path := "user://test_game_terminal.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	var menu: MainMenu = app.ui.menu
	var term: TerminalScreen = menu.terminal
	var inp: GameInput = app.input
	var money_l := menu.top.money_l
	var points_l := menu.top.points_l
	var race_btn := menu.track_page.race_btn
	var go := menu.car_page.go_btn # (the car page is opened under the terminal, so it is redrawn after each command)
	menu.go_tab("race")
	menu.select_car("racer")
	menu.refresh()
	t.check(term.commands != null and term.commands.has_method("run") and not term.is_open, "the app hands the terminal its commands (game/terminal.gd)")
	inp.clear_pressed()
	inp.press("Backquote")
	menu.handle_keys(inp)
	t.check(term.is_open and app.mode == app.menu_mode, "` on the menu opens it")
	term.submit("money 25000")
	term.submit("points 200")
	t.check(SaveData.get_money() == 25000 and money_l.text == "$25,000" and points_l.text == "200 PTS", "money 25000, points 200: the top bar shows %s, %s at once" % [money_l.text, points_l.text])
	menu.select(0)
	menu.ask_car("drive")
	menu.select_car("dune")
	var before := go.text
	term.submit("car dune")
	t.check(before.begins_with("Buy $") and SaveData.owns_car("dune") and go.text == "Start", "car dune: the Dune is yours (the car page's button: %s, before %s)" % [go.text, before])
	term.submit("buy kestrel")
	t.check(SaveData.owns_car("kestrel") and SaveData.get_money() == 15000 and money_l.text == "$15,000", "buy kestrel: bought with the money, $15,000 left")
	inp.press("Escape")
	menu.handle_keys(inp)
	t.check(not term.is_open and app.mode == app.menu_mode and menu.page() == menu.car_page, "Esc closes it (the Esc doesn't reach the menu)")
	inp.press("KeyO")
	menu.handle_keys(inp)
	inp.press("Backquote")
	menu.handle_keys(inp)
	t.check(term.is_open and menu.settings.is_open, "O, then `: the terminal over the settings")
	inp.press("Backquote")
	menu.handle_keys(inp)
	var closed: bool = not term.is_open
	menu.settings.show_part("game")
	menu.settings.controls.terminal.pressed.emit()
	t.check(closed and term.is_open and menu.settings.is_open, "` closes it; the settings' Terminal button opens it again")
	menu.back()
	term.submit("reset career")
	t.check(SaveData.get_money() == 15000 and SaveData.owns_car("dune"), "reset career only asks")
	term.submit("reset career confirm")
	t.check(SaveData.get_money() == 0 and SaveData.owned_cars() == PackedStringArray(["racer"]) and money_l.text == "$0" and
		go.text == "Need %s more" % UiFormat.money(UiData.car_price("dune")) and go.disabled,
		"reset career confirm: $0, only the Racer; the picked Dune is for sale again (the car page's button reads %s)" % go.text)
	term.submit("unlock all")
	t.check(SaveData.owned_cars().size() == Cars.ids().size() and SaveData.tracks_unlocked() and go.text == "Start" and not go.disabled, "unlock all: every car (Start), every track")
	# (v6.17) reset everything: it asks first; then a backup next to the save file, a fresh install with the
	# settings kept, and the app drops the network and the cup it held; a second one keeps the first backup
	var clean_bk := func() -> void:
		var dir := DirAccess.open("user://")
		if dir != null:
			for f: String in dir.get_files():
				if f.begins_with("test_game_terminal.backup"):
					dir.remove(f)
	clean_bk.call()
	var net_err := app.load_network_file("res://tests/fixtures/game_net.json") if AiLink.ready() else "no AI"
	term.submit("money 15000")
	SaveData.submit_record("rookie-oval", "racer", 130.0, [])
	SaveData.set_upgrades("racer", PackedInt32Array([10, 4, 0, 2, 0]))
	SaveData.set_cup_place("rookie", "pro", 1)
	UiData.set_setting("grime", false)
	menu.go_tab("race")
	menu.select(4)
	term.submit("reset everything")
	t.check(SaveData.get_money() == 15000 and not SaveData.get_record("rookie-oval", "racer").is_empty() and not FileAccess.file_exists(SaveData.backup_path()),
		"reset everything only asks")
	term.submit("reset everything confirm")
	var bk_text := FileAccess.get_file_as_string(SaveData.backup_path())
	var bk: Variant = JSON.parse_string(bk_text) if bk_text != "" else null
	var log_t: String = term.log_text()
	t.check(SaveData.get_money() == 0 and SaveData.get_points() == 0 and SaveData.owned_cars() == PackedStringArray(["racer"]) and Upgrades.is_stock(SaveData.get_upgrades("racer")) and
		SaveData.get_record("rookie-oval", "racer").is_empty() and SaveData.network_cars().is_empty() and SaveData.cup_trophies().is_empty() and
		not SaveData.tracks_unlocked() and SaveData.opened_tracks().size() <= 1 and UiData.get_setting("grime") == false and UiData.picked_car() == "racer" and
		money_l.text == "$0" and app.network.is_empty() and app.cup == null and app.selected_track == 0 and menu.selected_track == 0 and
		race_btn.text == "Race" and menu.track_page.strip.tiles.filter(func(x: UiTile) -> bool: return x.locked).size() == 22,
		"reset everything confirm: $0, 0 pts, the Racer stock, no records, networks, trophies; Rookie Oval only, picked; a setting kept (no mud on the screen); the app holds no network (%s before)" % ("loaded" if net_err == "" else net_err))
	t.check(bk is Dictionary and int(bk.career.money) == 15000 and (bk.records as Dictionary).has("rookie-oval") and (bk.networks as Dictionary).size() == (1 if net_err == "" else 0) and
		log_t.contains("Backup of the old save: %s" % ProjectSettings.globalize_path(SaveData.backup_path())) and log_t.contains("To undo it"),
		"the backup next to the save file holds the old save ($15,000, the record, the network); the terminal says where and how to undo")
	SaveData.add_money(77)
	term.submit("reset everything confirm")
	var kept := DirAccess.get_files_at("user://")
	var older := Array(kept).filter(func(f: String) -> bool: return f.begins_with("test_game_terminal.backup-"))
	var bk2: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveData.backup_path()))
	var bk1: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://" + older[0])) if older.size() == 1 else null
	t.check(older.size() == 1 and bk1 is Dictionary and int(bk1.career.money) == 15000 and bk2 is Dictionary and int(bk2.career.money) == 77 and SaveData.get_money() == 0,
		"a second reset keeps the first backup (renamed %s) and backs up the save before it" % (older[0] if older.size() == 1 else "-"))
	clean_bk.call()
	UiData.set_setting("grime", true)
	term.submit("unlock all")
	term.submit("exit")
	inp.press("Enter")
	menu.handle_keys(inp)
	t.check(not term.is_open and app.mode == app.menu_mode and menu.page() == menu.track_page, "exit + Enter: closed, still on the menu (the Enter doesn't go on to a race)")
	# (v6.18.0) the settings' Start over row: no typing; it asks twice, then the terminal's wipe
	clean_bk.call()
	SaveData.add_money(900)
	SaveData.submit_record("rookie-oval", "racer", 131.0, [])
	Unlocks.claim("rookie-oval", "gold")
	menu.refresh()
	inp.press("KeyO")
	menu.handle_keys(inp)
	menu.settings.show_part("game")
	t.check(menu.settings.is_open and str(SettingsPage.PARTS[3].rows.back().key) == "reset" and menu.settings.controls.has("reset"), "the settings have a Start over row, the last one (after the Terminal)")
	menu.settings.controls.reset.pressed.emit()
	t.check(app.message.asking and app.message.text().contains("fresh install") and app.message.text().contains("backup") and SaveData.get_money() == 900,
		"its button asks first (what goes, the backup); nothing changed")
	app.message.handle_keys(inp) # (no key: it stays)
	inp.press("menu_back")
	app.message.handle_keys(inp)
	t.check(not app.message.visible and SaveData.get_money() == 900 and not SaveData.get_record("rookie-oval", "racer").is_empty() and not FileAccess.file_exists(SaveData.backup_path()),
		"Esc on the question: nothing reset, no backup")
	menu.settings.controls.reset.pressed.emit()
	app.message.confirm()
	t.check(app.message.asking and app.message.text().contains("Last check") and SaveData.get_money() == 900 and not SaveData.get_record("rookie-oval", "racer").is_empty(),
		"the first yes asks again (a stray Enter never wipes): still $900 and the best time")
	app.message.confirm()
	t.check(SaveData.get_money() == 0 and SaveData.get_record("rookie-oval", "racer").is_empty() and SaveData.opened_tracks().size() <= 1 and not SaveData.tracks_unlocked() and
		Terminal.medal_counts().tracks == 0 and money_l.text == "$0" and app.selected_track == 0 and FileAccess.file_exists(SaveData.backup_path()),
		"the second yes resets everything: $0, no best time, no medal, only Rookie Oval open; the menu redrew; a backup was written")
	t.check(app.message.visible and not app.message.asking and app.message.text().contains("Backup of the old save") and app.message.text().contains("To undo it"),
		"a message says it is done, where the backup is and how to undo it")
	inp.press("menu_accept")
	app.message.handle_keys(inp)
	SaveData.use_file(path) # (as a restart: the file is read again)
	t.check(SaveData.get_money() == 0 and SaveData.get_record("rookie-oval", "racer").is_empty() and SaveData.opened_tracks().size() <= 1,
		"read again from the file (a restart): still reset")
	clean_bk.call()
	inp.press("Escape")
	menu.handle_keys(inp)
	t.check(not menu.settings.is_open and not app.message.visible, "Enter closes the message, Esc Settings")
	# in a race ` does nothing (on the menu's track: going back builds no other track on a thread)
	var m: Node = app.start_play({"track": app.tracks[app.selected_track], "driver": "human"})
	for i in 60 * 4:
		inp.held = {"accelerate": true}
		app.mode.update(1.0 / 60.0)
	inp.press("Backquote")
	inp.press("menu_terminal")
	var step0 := int(m.get("race_step"))
	for i in 10:
		app.mode.update(1.0 / 60.0)
	inp.held = {}
	t.check(app.mode == m and m.get("phase") == "race" and int(m.get("race_step")) == step0 + 10 and not term.is_open and not menu.visible,
		"in a race ` does nothing: the race goes on, no terminal")
	app.show_menu()
	app._finish_build_task()
	t.check(not term.is_open and menu.visible, "back on the menu: the terminal is closed")
	SaveData.use_file(SAVE)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	menu.refresh()


## v6.7.0: game/terminal.gd on its own save file: every command with good and bad input, Tab,
## what reaches the file. Nothing typed may raise a script error.
func _terminal(t) -> void:
	t.section("the terminal's commands (v6.7.0, game/terminal.gd)")
	var path := "user://test_terminal.json"
	var fresh := func() -> void:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		SaveData.use_file(path)
	fresh.call()
	var term: Object = Terminal.new()
	var kinds := ["ok", "info", "gain", "loss", "error", "warn", "row"]
	var text_of := func(r: Dictionary) -> String:
		var out := PackedStringArray()
		for l: Array in r.lines:
			out.append(" | ".join(PackedStringArray(l.slice(1).map(func(x: Variant) -> String: return str(x)))))
		return "\n".join(out)
	var kind_of := func(r: Dictionary) -> String: return str(r.lines[0][0]) if not (r.lines as Array).is_empty() else ""
	# the table: every command has its help text, its method and a usage line
	var bad := []
	for c: Dictionary in Terminal.COMMANDS:
		if str(c.get("help", "")) == "" or not term.has_method(str(c.run)) or not c.has("args"):
			bad.append(c.name)
	t.check(bad.is_empty() and term.names() == PackedStringArray(["help", "money", "points", "car", "buy", "upgrade", "unlock", "cup", "status", "reset", "clear", "exit"]),
		"one table: %d commands, each with its help, usage and method %s" % [Terminal.COMMANDS.size(), bad])
	var r: Dictionary = term.run("")
	t.check((r.lines as Array).is_empty() and not r.changed and (term.run("   \t ").lines as Array).is_empty(), "an empty line does nothing")
	r = term.run("help")
	var rows := (r.lines as Array).filter(func(l: Array) -> bool: return l[0] == "row")
	t.check(rows.size() == Terminal.COMMANDS.size() and text_of.call(r).contains("money <n> | set <n>") and text_of.call(r).contains("unlock all | cars | tracks"), "help: a row per command")
	r = term.run("help money")
	t.check(kind_of.call(r) == "ok" and text_of.call(r).contains("money set 12000") and (r.lines as Array).size() >= 3, "help money explains it")
	r = term.run("help bogus")
	t.check(kind_of.call(r) == "error" and text_of.call(r).contains("no command \"bogus\""), "help bogus: an error naming the commands")
	r = term.run("mony 5000")
	t.check(kind_of.call(r) == "error" and text_of.call(r).contains("Did you mean money?") and SaveData.get_money() == 0 and not r.changed, "mony 5000: unknown, did you mean money; nothing changes")
	r = term.run("xyzzy")
	t.check(kind_of.call(r) == "error" and text_of.call(r).contains("Unknown command \"xyzzy\"") and not text_of.call(r).contains("Did you mean"), "xyzzy: unknown, no wild guess")

	# money and points
	r = term.run("money")
	t.check(text_of.call(r).contains("Money: $0") and not r.changed, "money on its own shows it")
	r = term.run("money 5000")
	t.check(kind_of.call(r) == "gain" and text_of.call(r) == "Money +$5,000: now $5,000" and r.changed and SaveData.get_money() == 5000, "money 5000: +$5,000")
	r = term.run("money -200")
	t.check(kind_of.call(r) == "loss" and text_of.call(r).contains("−$200: now $4,800") and SaveData.get_money() == 4800, "money -200: takes $200")
	r = term.run("money -999999")
	t.check(SaveData.get_money() == 0 and text_of.call(r).contains("now $0") and text_of.call(r).contains("never goes below $0"), "money -999999: stops at $0, says so")
	r = term.run("money -5")
	t.check(kind_of.call(r) == "info" and text_of.call(r).contains("unchanged") and not r.changed, "taking money from $0: unchanged")
	r = term.run("money set 1234")
	var r2: Dictionary = term.run("money set 1234")
	t.check(SaveData.get_money() == 1234 and r.changed and not r2.changed and text_of.call(r2).contains("unchanged"), "money set 1234 sets it (again: unchanged)")
	r = term.run("MONEY 5,000")
	var r3: Dictionary = term.run("money +$1_000")
	t.check(SaveData.get_money() == 7234 and r.changed and r3.changed, "MONEY 5,000 and money +$1_000: any case, commas, a sign, a $ and _ are fine")
	var errs := 0
	for l: String in ["money abc", "money 1.5", "money 5 6", "money set", "money set -5", "money --5", "money $", "money 5k", "money 99999999999", "money set x",
			"points lots", "points set -1", "points 1e3", "money ５０００"]:
		r = term.run(l)
		if kind_of.call(r) == "error" and not r.changed and (r.lines as Array).size() == 1:
			errs += 1
	t.check(errs == 14 and SaveData.get_money() == 7234 and SaveData.get_points() == 0, "14 bad amounts (letters, decimals, two numbers, none, below 0, too big, ...): one short error each, nothing changes")
	r = term.run("money 1000000000")
	t.check(SaveData.get_money() == 1000007234 and r.changed, "the most at a time: 1,000,000,000")
	term.run("money set 0")
	r = term.run("points 200")
	t.check(kind_of.call(r) == "gain" and text_of.call(r) == "Points +200 pts: now 200 pts" and SaveData.get_points() == 200, "points 200")
	r = term.run("points set 10")
	t.check(kind_of.call(r) == "loss" and SaveData.get_points() == 10, "points set 10: down to 10 (a loss)")
	r = term.run("points -50")
	t.check(SaveData.get_points() == 0 and text_of.call(r).contains("never go below 0"), "points -50: stops at 0")

	# cars
	r = term.run("car")
	t.check((r.lines as Array).filter(func(l: Array) -> bool: return l[0] == "row").size() == 9 and text_of.call(r).contains("Racer | yours") and
		text_of.call(r).contains("Vortex | $30,000 in the shop") and text_of.call(r).contains("Apex | $40,000 in the shop") and text_of.call(r).contains("Quadra | $26,000 in the shop") and text_of.call(r).contains("Sarthe | $50,000 in the shop") and not r.changed,
		"car on its own lists the nine cars and their prices")
	r = term.run("car Vortex")
	t.check(kind_of.call(r) == "gain" and SaveData.owns_car("vortex") and r.changed and SaveData.get_money() == 0, "car Vortex (any case): yours, free")
	r = term.run("car vortex")
	t.check(kind_of.call(r) == "info" and text_of.call(r).contains("Already yours: Vortex") and not r.changed, "car vortex again: already yours")
	r = term.run("car bus")
	t.check(kind_of.call(r) == "error" and text_of.call(r).contains("no car called \"bus\"") and text_of.call(r).contains("racer, kestrel") and not r.changed, "car bus: an error listing the cars")
	r = term.run("car kestrel THUNDER")
	t.check(SaveData.owns_car("kestrel") and SaveData.owns_car("thunder") and text_of.call(r).contains("Kestrel, Thunder"), "car kestrel THUNDER: two at once")
	r = term.run("car all")
	t.check(SaveData.owned_cars().size() == 9 and text_of.call(r).contains("Now yours: Drifter, Dune, Apex, Quadra, Sarthe") and text_of.call(r).contains("9 of 9"), "car all: every car")
	r = term.run("car all")
	t.check(text_of.call(r).contains("You already own every car") and not r.changed, "car all again: already")

	# buy (the shop's Economy.buy)
	fresh.call()
	r = term.run("buy kestrel")
	t.check(kind_of.call(r) == "error" and text_of.call(r).contains("$10,000 short") and text_of.call(r).contains("Try: money 10000") and not SaveData.owns_car("kestrel"), "buy kestrel with $0: $10,000 short")
	term.run("money 12000")
	r = term.run("buy Kestrel")
	t.check(kind_of.call(r) == "loss" and SaveData.owns_car("kestrel") and SaveData.get_money() == 2000 and r.changed and text_of.call(r).contains("$2,000 left"), "with $12,000: bought, $2,000 left")
	r = term.run("buy kestrel")
	var r4: Dictionary = term.run("buy")
	var r5: Dictionary = term.run("buy bus")
	t.check(kind_of.call(r) == "info" and SaveData.get_money() == 2000 and kind_of.call(r4) == "error" and kind_of.call(r5) == "error", "buy it again: already yours; buy alone or an unknown car: errors")

	# unlock
	r = term.run("unlock")
	var r6: Dictionary = term.run("unlock everything")
	t.check(kind_of.call(r) == "error" and kind_of.call(r6) == "error" and not SaveData.tracks_unlocked(), "unlock alone or unlock everything: try unlock all")
	r = term.run("unlock tracks")
	t.check(SaveData.tracks_unlocked() and SaveData.owned_cars().size() == 2 and r.changed, "unlock tracks: the tracks flag only")
	fresh.call()
	r = term.run("unlock cars")
	t.check(SaveData.owned_cars().size() == 9 and not SaveData.tracks_unlocked(), "unlock cars: the cars only")
	fresh.call()
	r = term.run("unlock all")
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	t.check(SaveData.owned_cars().size() == 9 and SaveData.tracks_unlocked() and r.changed and disk is Dictionary and JsMath.same(disk.version, SaveData.VERSION) and
		disk.career.tracks_unlocked == true and (disk.career.cars as Array).size() == 9, "unlock all: every car and the tracks flag, in the save file (the current version)")
	r = term.run("unlock all")
	t.check(not r.changed and text_of.call(r).contains("already"), "unlock all again: nothing new")

	# status (a gold on Rookie Oval with the Racer: it opens Hairpin Valley, for good)
	var ro := Tracks.build("rookie-oval")
	SaveData.submit_record("rookie-oval", "racer", float(Medals.medal_times(ro, "racer").gold) - 0.1, [])
	var opened := Unlocks.claim("rookie-oval", "gold")
	SaveData.submit_record("rookie-oval", "dune", float(Medals.medal_times(ro, "dune").bronze), [])
	term.run("money set 4321")
	r = term.run("status")
	var st: String = text_of.call(r)
	t.check(st.contains("Money | $4,321") and st.contains("Points | 0 pts") and st.contains("(9 of 9)") and st.contains("0 author, 1 gold, 0 silver, 1 bronze") and
		st.contains("1 of 23 tracks") and st.contains("Tracks | all 23 open (unlock tracks)") and opened == "" and SaveData.opened_tracks().has("hairpin-valley"),
		"status: money, points, cars, medal counts (1 gold, 1 bronze on one track), the tracks flag (the gold opened Hairpin Valley for good, unannounced: it was open)")
	# v6.14.0: cup (the trophy cabinet; a place set without racing, nothing paid)
	var money_c := SaveData.get_money()
	var rc1: Dictionary = term.run("cup rookie pro 1")
	var rc2: Dictionary = term.run("Cup Finale elite 4")
	var rc3: Dictionary = term.run("cup")
	var rbad: Array = [term.run("cup nope pro 1"), term.run("cup rookie master 1"), term.run("cup rookie pro 9"), term.run("cup rookie")]
	var bad_ok := rbad.all(func(x: Dictionary) -> bool: return kind_of.call(x) == "error" and not x.changed)
	var cab_ok: bool = text_of.call(rc3).contains("Rookie Cup | Pro gold") and text_of.call(rc3).contains("Grand Finale | Elite 4th") and text_of.call(rc3).contains("Asphalt Cup | -")
	st = text_of.call(term.run("status"))
	t.check(rc1.changed and text_of.call(rc1).contains("a gold trophy") and rc2.changed and SaveData.cup_place("finale", "elite") == 4 and cab_ok and bad_ok and
		st.contains("Cups | 1 of 35 trophies") and SaveData.get_money() == money_c and SaveData.cup_paid().is_empty(),
		"cup rookie pro 1 records a gold, Cup Finale elite 4 a 4th (no trophy), cup lists the cabinet, status counts 1 of 35; bad cups, levels, places error; nothing paid")
	term.run("cup rookie pro 0")
	term.run("cup finale elite 0")
	t.check(SaveData.cup_trophies().is_empty(), "cup <cup> <level> 0 takes a place away")
	var mc: Dictionary = Terminal.medal_counts()
	t.check(int(mc.gold) == 1 and int(mc.bronze) == 1 and int(mc.tracks) == 1, "medal_counts: the best medal of each track and car")

	# reset (asks first)
	r = term.run("reset career")
	t.check(kind_of.call(r) == "warn" and text_of.call(r).contains("Type yes to do it (or reset career confirm)") and text_of.call(r).contains("Tracks opened by medals stay open") and
		SaveData.get_money() == 4321 and not r.changed, "reset career: says what it would do (tracks opened by medals stay open) and how to confirm; nothing changes")
	r = term.run("reset everything")
	t.check(kind_of.call(r) == "warn" and text_of.call(r).contains("Nothing has changed yet") and text_of.call(r).contains("Type yes to do it (or reset everything confirm)") and text_of.call(r).contains("Your settings stay") and
		text_of.call(r).contains("backup") and SaveData.get_money() == 4321 and not r.changed, "reset everything: says what it would do (settings stay, a backup first), that nothing changed yet and how to confirm; nothing changes")
	# (v6.18.0) the next line may answer: no leaves it, another command drops the question, yes runs it
	r = term.run("no")
	var r_no2: Dictionary = term.run("yes")
	t.check(kind_of.call(r) == "info" and text_of.call(r).contains("was not run") and kind_of.call(r_no2) == "error" and SaveData.get_money() == 4321,
		"reset everything, then no: left as it is; a yes with nothing asked is an unknown command")
	term.run("reset career")
	term.run("money 1")
	r = term.run("yes")
	t.check(kind_of.call(r) == "error" and SaveData.get_money() == 4322, "a command in between drops the question: yes after it does nothing")
	term.run("money set 4321")
	term.run("reset career")
	r = term.run("y")
	t.check(r.changed and SaveData.get_money() == 0 and not SaveData.get_record("rookie-oval", "racer").is_empty(), "reset career, then y: the career starts over (the records stay)")
	term.run("money set 4321")
	r = term.run("reset")
	var r7: Dictionary = term.run("reset records confirm")
	var r8: Dictionary = term.run("money 5 confirm")
	t.check(kind_of.call(r) == "error" and kind_of.call(r7) == "error" and kind_of.call(r8) == "error" and SaveData.get_money() == 4321,
		"reset alone, reset records confirm, money 5 confirm: errors (confirm only follows a command that wipes)")
	r = term.run("Reset Career CONFIRM")
	t.check(r.changed and SaveData.get_money() == 0 and SaveData.owned_cars() == PackedStringArray(["racer"]) and not SaveData.tracks_unlocked() and
		not SaveData.get_record("rookie-oval", "racer").is_empty(), "reset career confirm: $0, only the Racer, the flag off; the records stay")
	st = text_of.call(term.run("status"))
	t.check(Unlocks.is_open("hairpin-valley") and not Unlocks.is_open("ramp-rally") and st.contains("Tracks | 2 of 23 open; next: Ramp Rally (bronze on Hairpin Valley)"),
		"after the reset the track the gold opened stays open, those the flag opened lock again: %s" % st.get_slice("Tracks | ", 1))
	# clear, exit
	r = term.run("clear")
	r2 = term.run("exit")
	t.check(r.clear and not r.close and r2.close and not r2.clear and (r.lines as Array).is_empty(), "clear asks the screen to clear, exit to close")

	# Tab
	var tab_ok := true
	var cases := [["", "", 12], ["mo", "money ", 1], ["M", "money ", 1], ["c", "c", 3], ["car v", "car vortex ", 1], ["car ", "car ", 10], ["car D", "car D", 2],
		["help m", "help money ", 1], ["unlock a", "unlock all ", 1], ["reset c", "reset career ", 1], ["zz", "zz", 0], ["money s", "money set ", 1],
		["car all x", "car all x", 0], ["status x", "status x", 0], ["p", "points ", 1]]
	var tab_bad := []
	for c: Array in cases:
		var res: Dictionary = term.complete(c[0])
		if res.line != c[1] or (res.options as PackedStringArray).size() != int(c[2]):
			tab_bad.append([c[0], res.line, res.options])
	t.check(tab_bad.is_empty(), "Tab: the command name, then its first argument (cars, set, all ...); several matches go as far as they agree %s" % [tab_bad])

	# nothing typed raises a script error (a script error would stop this file)
	var weird := 0
	for l: String in ["\u0001", "[b]money[/b]", "money 5000 5000 5000", "car " + "x".repeat(300), "help help help", "--", "$$$", "money -", "points +",
			"reset career confirm confirm", "unlock all all", "buy all", "status now", "exit please", "clear 5", "😀", "money 0", "points -0"]:
		r = term.run(l)
		var ok_kinds := true
		for line: Array in r.lines:
			ok_kinds = ok_kinds and kinds.has(str(line[0]))
		if r.lines is Array and ok_kinds:
			weird += 1
	t.check(weird == 18, "%d of 18 odd lines answered with known kinds of lines (no script error)" % weird)
	SaveData.use_file(SaveData.DEFAULT_PATH)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## v6.11.0: the terminal's upgrade command and buy <car> <part>; status shows the upgrades.
func _terminal_upgrades(t) -> void:
	t.section("the terminal: upgrades (v6.11.0)")
	var path := "user://test_terminal_up.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	var term: Object = Terminal.new()
	var text_of := func(r: Dictionary) -> String:
		var out := PackedStringArray()
		for l: Array in r.lines:
			out.append(" | ".join(PackedStringArray(l.slice(1).map(func(x: Variant) -> String: return str(x)))))
		return "\n".join(out)
	var kind_of := func(r: Dictionary) -> String: return str(r.lines[0][0]) if not (r.lines as Array).is_empty() else ""
	var stock := Upgrades.stock()
	var r: Dictionary = term.run("upgrade")
	var rows := (r.lines as Array).filter(func(l: Array) -> bool: return l[0] == "row")
	t.check(rows.size() == 9 and text_of.call(r).contains("Racer | engine 0, tyres 0, nitro 0, loose 0") and text_of.call(r).contains("Vortex | not yours") and not r.changed,
		"upgrade alone: every car's levels (cars not yours say so)")
	r = term.run("upgrade racer")
	t.check(text_of.call(r).contains("Engine | level 0 of 10, next %s" % UiFormat.money(Upgrades.price("racer", "engine", 1))) and
		text_of.call(r).contains("Loose grip | level 0 of 10") and not r.changed, "upgrade racer: its four parts, levels and next prices")
	r = term.run("upgrade racer engine 3")
	t.check(kind_of.call(r) == "gain" and r.changed and SaveData.get_upgrades("racer") == PackedInt32Array([3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) and SaveData.get_money() == 0 and
		text_of.call(r).contains("engine level 3 (+15 % power)"), "upgrade racer engine 3: free, at once (%s)" % text_of.call(r))
	r = term.run("upgrade Racer TIRES 2")
	var r2: Dictionary = term.run("upgrade racer tyres 2")
	t.check(SaveData.get_upgrades("racer") == PackedInt32Array([3, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0]) and r.changed and kind_of.call(r2) == "info" and not r2.changed,
		"upgrade Racer TIRES 2: any case, the part's other names; again: already")
	r = term.run("upgrade racer tyres 9")
	t.check(SaveData.get_upgrades("racer") == PackedInt32Array([3, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0]) and r.changed and text_of.call(r).contains("tyres level 9 (+25 % asphalt grip)"),
		"upgrade racer tyres 9 (v6.16: levels up to 10): %s" % text_of.call(r))
	r = term.run("upgrade racer max")
	t.check(SaveData.get_upgrades("racer") == PackedInt32Array([10, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5]) and r.changed and text_of.call(r).contains("every part at its top level (the supercharger, the aero tune, the brakes, the suspension, the wing and the nitro tune at 5)"),
		"upgrade racer max: every part at its top (10, the supercharger 5)")
	r = term.run("upgrade racer stock")
	t.check(SaveData.get_upgrades("racer") == stock and r.changed, "upgrade racer stock: back to 0")
	r = term.run("upgrade vortex max")
	t.check(kind_of.call(r) == "error" and text_of.call(r).contains("you don't own the Vortex") and not r.changed and SaveData.get_upgrades("vortex") == stock,
		"upgrade vortex max without the Vortex: an error (car vortex first)")
	term.run("car dune")
	r = term.run("upgrade all max")
	t.check(r.changed and SaveData.get_upgrades("racer") == PackedInt32Array([10, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5]) and SaveData.get_upgrades("dune") == PackedInt32Array([10, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5]) and
		SaveData.get_upgrades("vortex") == stock and text_of.call(r).contains("Every car you own (2)"), "upgrade all max: every car you own (the Racer and the Dune)")
	var st: String = text_of.call(term.run("status"))
	var spent := Upgrades.car_total("racer") + Upgrades.car_total("dune")
	t.check(st.contains("Upgrades | Racer E10 T10 N10 L10 W10 S5 A5 B5 U5 D5 X5, Dune E10 T10 N10 L10 W10 S5 A5 B5 U5 D5 X5 (%s of the %s" % [UiFormat.money(spent), UiFormat.money(Upgrades.total_all())]),
		"status: the upgraded cars and what their parts cost (%s)" % st.get_slice("Upgrades | ", 1).get_slice("\n", 0))
	r = term.run("upgrade all stock")
	st = text_of.call(term.run("status"))
	t.check(SaveData.get_upgrades("dune") == stock and st.contains("Upgrades | none: every car stock"), "upgrade all stock: every car stock; status says none")
	var errs := 0
	for l: String in ["upgrade bus max", "upgrade racer turbo 2", "upgrade racer engine 11", "upgrade racer engine -1", "upgrade racer engine x", "upgrade racer engine",
			"upgrade racer engine 1.5", "upgrade all", "upgrade all engine 3", "upgrade racer max now", "upgrade racer engine +2", "upgrade racer supercharger 6", "upgrade racer super 2", "upgrade racer aero 6", "upgrade racer aero 1", "upgrade racer brakes 6", "upgrade racer suspension 6", "upgrade racer wing 6", "upgrade racer nitrotune 6", "upgrade racer nitrotune 1"]:
		r = term.run(l)
		if kind_of.call(r) == "error" and not r.changed:
			errs += 1
	t.check(errs == 20 and SaveData.get_upgrades("racer") == stock, "20 bad upgrade lines (unknown car or part, level 11, -1, letters, missing, decimals, all with one part, the supercharger at 6 or below engine 5, the aero tune at 6 or below weight 5, the brakes, the suspension or the wing at 6, the nitro tune at 6 or below nitro 5 ...): an error each, nothing changes")
	# (v6.34) the supercharger: 0 to 5, on engine 5; the engine below 5 takes it off
	var shut_r: Dictionary = term.run("upgrade racer super 2")
	term.run("upgrade racer engine 5")
	r = term.run("upgrade racer super 3")
	var on3 := SaveData.get_upgrades("racer")
	var off_r: Dictionary = term.run("upgrade racer engine 4")
	t.check(text_of.call(shut_r).contains("the supercharger opens at engine level 5 (the Racer's is at 0). Try: upgrade racer engine 5") and
		on3 == PackedInt32Array([5, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0]) and text_of.call(r).contains("supercharger level 3 (+18 % power)") and
		SaveData.get_upgrades("racer") == PackedInt32Array([4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) and text_of.call(off_r).contains("the supercharger comes off: it needs engine level 5"),
		"upgrade racer super 3: on engine 5 only (%s); the engine at 4 takes it off" % text_of.call(r))
	term.run("upgrade racer stock")
	# (v6.35) the aero tune: on weight 5; the weight below 5 takes it off
	term.run("upgrade racer weight 5")
	r = term.run("upgrade racer aero 4")
	var a4 := SaveData.get_upgrades("racer")
	var aoff: Dictionary = term.run("upgrade racer weight 3")
	t.check(a4 == PackedInt32Array([0, 0, 0, 0, 5, 0, 4, 0, 0, 0, 0]) and text_of.call(r).contains("aero tune level 4 (-24 % drag)") and SaveData.get_upgrades("racer") == PackedInt32Array([0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0]) and
		text_of.call(aoff).contains("the aero tune comes off: it needs weight level 5"), "upgrade racer aero 4: on weight 5 only (%s); the weight at 3 takes it off" % text_of.call(r))
	term.run("upgrade racer stock")
	# (v6.36) the brakes: 0 to 5, open on a stock car
	r = term.run("upgrade racer brake 3")
	t.check(SaveData.get_upgrades("racer") == PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0]) and r.changed and text_of.call(r).contains("brakes level 3 (+24 % brake force)") and
		text_of.call(r).contains("brakes 3"), "upgrade racer brake 3: open on a stock car (%s)" % text_of.call(r))
	# (v6.37) the suspension: 0 to 5, open on a stock car too
	r = term.run("upgrade racer springs 4")
	t.check(SaveData.get_upgrades("racer") == PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 3, 4, 0, 0]) and r.changed and text_of.call(r).contains("suspension level 4 (-24 % nose dive, softer landings)") and
		text_of.call(r).contains("brakes 3, suspension 4"), "upgrade racer springs 4: open on a stock car (%s)" % text_of.call(r))
	term.run("upgrade racer stock")
	# (v6.40) the nitro tune: 0 to 5, on nitro 5; the nitro below 5 takes it off; buy points to the car page
	var nt_shut: Dictionary = term.run("upgrade racer nitrotune 2")
	term.run("upgrade racer nitro 5")
	r = term.run("upgrade racer nitrous 3")
	var x3 := SaveData.get_upgrades("racer")
	var nt_buy: Dictionary = term.run("buy racer nitrotune")
	var nt_off: Dictionary = term.run("upgrade racer nitro 4")
	t.check(text_of.call(nt_shut).contains("the nitro tune opens at nitro level 5 (the Racer's is at 0)") and
		x3 == PackedInt32Array([0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 3]) and text_of.call(r).contains("nitro tune level 3 (+36 % nitro push)") and
		text_of.call(nt_buy).contains("the nitro tune is fitted in the garage") and
		SaveData.get_upgrades("racer") == PackedInt32Array([0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0]) and text_of.call(nt_off).contains("the nitro tune comes off: it needs nitro level 5"),
		"upgrade racer nitrous 3: on nitro 5 only (%s); buy sends you to the car page's trial; the nitro at 4 takes it off" % text_of.call(r))
	term.run("upgrade racer stock")
	# buy <car> <part>: the car picker's chip, with money
	var e1 := Upgrades.price("racer", "engine", 1)
	r = term.run("buy racer engine")
	t.check(kind_of.call(r) == "error" and text_of.call(r).contains("%s short" % UiFormat.money(e1)) and text_of.call(r).contains("Try: money %d" % e1) and SaveData.get_upgrades("racer") == stock,
		"buy racer engine with $0: %s short" % UiFormat.money(e1))
	term.run("money %d" % (e1 + 100))
	r = term.run("buy Racer Engine")
	t.check(kind_of.call(r) == "loss" and r.changed and SaveData.get_upgrades("racer")[0] == 1 and SaveData.get_money() == 100 and text_of.call(r).contains("level 1 (+5 % power)") and
		text_of.call(r).contains("$100 left"), "with the money: buy Racer Engine buys level 1, $100 left")
	term.run("upgrade racer engine 10")
	r = term.run("buy racer engine")
	var r3: Dictionary = term.run("buy vortex tyres")
	var r4: Dictionary = term.run("buy racer turbo")
	var r5: Dictionary = term.run("buy racer engine now")
	var r6: Dictionary = term.run("buy racer supercharger")
	var r7: Dictionary = term.run("buy racer aero")
	var b1 := Upgrades.price("racer", "brakes", 1)
	term.run("money set %d" % (100 + b1))
	var r8: Dictionary = term.run("buy racer brakes")
	var u1 := Upgrades.price("racer", "suspension", 1)
	term.run("money set %d" % (100 + u1))
	var r9: Dictionary = term.run("buy racer suspension")
	t.check(kind_of.call(r) == "info" and text_of.call(r).contains("level 10 already") and kind_of.call(r3) == "error" and text_of.call(r3).contains("don't own the Vortex") and
		kind_of.call(r4) == "error" and text_of.call(r4).contains("no part called") and kind_of.call(r5) == "error" and SaveData.get_money() == 100 and
		kind_of.call(r6) == "error" and text_of.call(r6).contains("fitted in the garage, with a trial of arrows") and text_of.call(r6).contains("upgrade racer supercharger 1") and kind_of.call(r7) == "error" and text_of.call(r7).contains("aero tune is fitted in the garage") and
		kind_of.call(r8) == "loss" and SaveData.get_upgrades("racer")[7] == 1 and text_of.call(r8).contains("level 1 (+8 % brake force)") and
		kind_of.call(r9) == "loss" and SaveData.get_upgrades("racer")[8] == 1 and text_of.call(r9).contains("level 1 (-6 % nose dive, softer landings)") and SaveData.get_money() == 100,
		"buy at the top level: already; a car not yours, an unknown part, too many words: errors; the supercharger and the aero tune: on the car page (their trial); the brakes (%s) and the suspension (%s): bought at once" % [UiFormat.money(b1), UiFormat.money(u1)])
	# Tab: the command, then the car
	var tab_bad := []
	for c: Array in [["up", "upgrade ", 1], ["u", "u", 2], ["upgrade v", "upgrade vortex ", 1], ["upgrade al", "upgrade all ", 1], ["upgrade a", "upgrade a", 2], ["upgrade d", "upgrade d", 2]]:
		var res: Dictionary = term.complete(c[0])
		if res.line != c[1] or (res.options as PackedStringArray).size() != int(c[2]):
			tab_bad.append([c[0], res.line, res.options])
	t.check(tab_bad.is_empty(), "Tab: up -> upgrade, then the car or all %s" % [tab_bad])
	term.run("reset career confirm")
	t.check(SaveData.get_upgrades("racer") == stock and SaveData.get_upgrades("dune") == stock, "reset career confirm: every car stock again")
	SaveData.use_file(SaveData.DEFAULT_PATH)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))



# ---------------------------------------------------------------- sound (v6.12.0)

func _audio(t) -> void:
	t.section("sound: buses, volumes, the background mute, effects and music (audio/game_audio.gd)")
	var path := "user://test_game_audio.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	UiData.use_save_data(true)
	GameAudio.setup_buses()
	GameAudio.setup_buses()
	var names := []
	var sends := []
	for i in AudioServer.bus_count:
		names.append(AudioServer.get_bus_name(i))
		sends.append(str(AudioServer.get_bus_send(i)) if i > 0 else "")
	var m := AudioServer.get_bus_index("Master")
	var limiters := 0
	for k in AudioServer.get_bus_effect_count(m):
		if AudioServer.get_bus_effect(m, k) is AudioEffectHardLimiter:
			limiters += 1
	var lim := AudioServer.get_bus_effect(m, 0) as AudioEffectHardLimiter
	t.check(names == ["Master", "Music", "SFX", "Engine"] and sends == ["", "Master", "Master", "Master"] and limiters == 1 and lim != null
		and is_equal_approx(lim.ceiling_db, GameAudio.LIMIT_DB), "buses Music, SFX and Engine into Master, one hard limiter on Master at %.1f dB (made twice: still one)" % GameAudio.LIMIT_DB)
	t.check(GameAudio.volume_db(1.0) == 0.0 and absf(GameAudio.volume_db(0.5) - -12.04) < 0.01 and GameAudio.volume_db(0.0) == GameAudio.SILENT,
		"a volume v is v² in amplitude: 100% 0 dB, 50% -12 dB, 0 silent")
	var ga := GameAudio.new()
	t.tree.root.add_child(ga)
	t.check(ga.get_child_count() == GameAudio.POOL_2D + GameAudio.POOL_3D + 2, "pooled players made once: %d plain, %d positional, 2 for the music" % [GameAudio.POOL_2D, GameAudio.POOL_3D])
	var vol := func(b: String) -> float: return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(b))
	t.check(is_equal_approx(vol.call("Master"), GameAudio.volume_db(1.0)) and is_equal_approx(vol.call("Music"), GameAudio.volume_db(0.7))
		and is_equal_approx(vol.call("SFX"), GameAudio.volume_db(0.8)) and is_equal_approx(vol.call("Engine"), GameAudio.volume_db(0.8)),
		"the default volumes on the buses (master 100%, music 70%, effects and engines 80%)")
	UiData.set_setting("vol_sfx", 0.5)
	UiData.set_setting("vol_music", 0.0)
	UiData.set_setting("vol_engine", 0.3)
	ga.apply_settings()
	t.check(absf(vol.call("SFX") - -12.04) < 0.01 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) and absf(vol.call("Engine") - GameAudio.volume_db(0.3)) < 0.001,
		"changed volumes reach the buses (effects 50%: -12 dB; music 0: muted)")
	SaveData.use_file(path) # read back from the file
	t.check(is_equal_approx(float(UiData.get_setting("vol_sfx")), 0.5) and float(UiData.get_setting("vol_music")) == 0.0 and is_equal_approx(float(UiData.get_setting("vol_engine")), 0.3),
		"the volumes are saved in the save file and read back")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	(raw.settings as Dictionary).erase("vol_sfx")
	(raw.settings as Dictionary).erase("mute_unfocused")
	raw.settings["vol_master"] = "loud"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	SaveData.use_file(path)
	t.check(is_equal_approx(float(UiData.get_setting("vol_sfx")), 0.8) and UiData.get_setting("mute_unfocused") == true and is_equal_approx(float(UiData.get_setting("vol_master")), 1.0),
		"an older file without them (or a bad value) reads the defaults")
	UiData.set_setting("vol_music", 0.7)
	UiData.set_setting("vol_sfx", 0.8)
	UiData.set_setting("vol_engine", 0.8)
	ga.apply_settings()
	# the window in the background
	ga.set_focused(false)
	var muted := AudioServer.is_bus_mute(m) and ga.muted_in_background()
	ga.set_focused(true)
	t.check(muted and not AudioServer.is_bus_mute(m), "the window in the background mutes Master; in front again it plays")
	ga.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var by_note := AudioServer.is_bus_mute(m) and not ga.focused
	ga.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	t.check(by_note and not AudioServer.is_bus_mute(m), "the same from the window's focus notifications")
	UiData.set_setting("mute_unfocused", false)
	ga.apply_settings()
	ga.set_focused(false)
	t.check(not AudioServer.is_bus_mute(m) and not ga.muted_in_background(), "Mute in the background off: it keeps playing")
	ga.set_focused(true)
	UiData.set_setting("mute_unfocused", true)
	UiData.set_setting("vol_master", 0.0)
	ga.apply_settings()
	t.check(AudioServer.is_bus_mute(m), "master volume 0: Master muted")
	UiData.set_setting("vol_master", 1.0)
	ga.apply_settings()
	# every sound and the music exist and load (loops loop)
	var bad := []
	for nm: String in SoundBank.SFX:
		var d := SoundBank.sfx(nm)
		for file: String in d.files:
			var st := ga.stream(file)
			if st == null:
				bad.append(file)
			elif bool(d.loop) and not (st is AudioStreamWAV and (st as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD):
				bad.append(file + " (no loop)")
	for nm: String in SoundBank.MUSIC:
		var ms: Variant = load(SoundBank.music_path(nm))
		if not (ms is AudioStreamOggVorbis) or not (ms as AudioStreamOggVorbis).loop or (ms as AudioStreamOggVorbis).get_length() < 20.0:
			bad.append(nm)
	var themes := []
	for th: String in SoundBank.RACE_MUSIC:
		if not SoundBank.MUSIC.has(SoundBank.race_music(th)):
			themes.append(th)
	for tid: String in Tracks.ids():
		var th: String = str(Tracks.build(tid).theme)
		if not SoundBank.RACE_MUSIC.has(th):
			themes.append(tid + ": " + th)
	t.check(bad.is_empty() and themes.is_empty(), "every sound file loads (%d sounds, the loops loop), the %d music tracks loop, every track's theme has its race music %s %s" % [
		SoundBank.SFX.size(), SoundBank.MUSIC.size(), bad, themes])
	# effects: pooled, on their bus, logged; unknown names do nothing
	var h0 := ga.total
	var p := ga.play("checkpoint")
	t.check(p != null and p.playing and p.bus == "SFX" and ga.sounds_since(h0) == PackedStringArray(["checkpoint"]), "play(): a pooled player on the SFX bus, logged")
	t.check(ga.play("no_such_sound") == null and ga.total == h0 + 1, "an unknown sound: nothing (no error)")
	for i in 6:
		ga.play("key")
	var keys := 0
	for c: Node in ga.get_children():
		if c is AudioStreamPlayer and (c as AudioStreamPlayer).playing and (c as AudioStreamPlayer).bus == "SFX" and ga.get("_owner").get(c, "") == "key":
			keys += 1
	t.check(keys == int(SoundBank.sfx("key").voices), "six quick key clicks: at most %d at once (the oldest stops)" % int(SoundBank.sfx("key").voices))
	t.check(ga.play("hit_heavy") != null and ga.play("hit_heavy") == null, "the same hit twice in one moment: once (its gap)")
	var p3 := ga.play_at("land", Vector3(10, 0, 0))
	t.check(p3 is AudioStreamPlayer3D and p3.playing, "play_at(): a positional player")
	ga.play_after("medal", 0.9)
	ga.step_queue(0.5)
	var early := ga.played("medal")
	ga.step_queue(0.5)
	t.check(early == 0 and ga.played("medal") == 1 and ga.queued().is_empty(), "play_after(): the medal stinger plays 0.9 s later")
	ga.play_after("best", 0.5)
	ga.stop_effects()
	ga.step_queue(1.0)
	t.check(ga.played("best") == 0, "stop_effects() drops the queued ones too")
	# music: a cross-fade, its level for the context, ducking
	ga.music("menu")
	ga._step_music(2.0)
	var full := ga.music_volume_db()
	ga.music_level(-3.0)
	ga.duck(-8.0)
	for i in 120:
		ga._step_music(1.0 / 60.0)
	var ducked := ga.music_volume_db()
	ga.music("overdrive")
	ga._step_music(0.6)
	var mp: Array = ga.get("_music")
	var both := (mp[0] as AudioStreamPlayer).playing and (mp[1] as AudioStreamPlayer).playing
	ga._step_music(2.0)
	t.check(absf(full) < 0.01 and absf(ducked - -11.0) < 0.3 and both and not ((mp[0] as AudioStreamPlayer).playing and (mp[1] as AudioStreamPlayer).playing)
		and ga.music_name == "overdrive", "music: full level, -3 dB in a race and -8 dB more under the results (%.1f dB), a cross-fade to the next" % ducked)
	ga.music("")
	ga._step_music(2.0)
	t.check(not (mp[0] as AudioStreamPlayer).playing and not (mp[1] as AudioStreamPlayer).playing, "music(\"\") fades out")
	t.check(AudioServer.get_mix_rate() > 0.0, "headless: the dummy audio driver runs (mix rate %d Hz)" % int(AudioServer.get_mix_rate()))
	ga.free()
	UiData.reset()
	SaveData.use_file(SAVE)


## The sounds of the game in the app: the menu's clicks and music, the shop, a race's cues.
func _app_audio(t, app: GameApp) -> void:
	t.section("the app: sound (v6.12.0)")
	var path := "user://test_game_app_audio.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SaveData.use_file(path)
	CarAudio.off = false
	var a := app.audio
	var menu: MainMenu = app.ui.menu
	t.check(a != null and a.music_name == SoundBank.MENU_MUSIC and UiSound.player.is_valid(), "the app's audio: the menu music plays, the interface's sounds go to it")
	var h := a.total
	var since := func(from: int) -> PackedStringArray: return a.sounds_since(from)
	# the shop: a refusal, a purchase
	menu.select_car("vortex")
	app.play("human", false)
	t.check(app.message.visible and since.call(h).has("ui_error"), "Drive a locked car without the money: the refusal's sound (ui_error)")
	app.message.close()
	SaveData.add_money(100000)
	h = a.total
	var r := app.buy_car("kestrel")
	t.check(r.ok and since.call(h) == PackedStringArray(["cash"]), "buying a car: the cash sound")
	h = a.total
	r = app.buy_upgrade("racer", "engine")
	t.check(r.ok and since.call(h) == PackedStringArray(["cash"]), "buying an upgrade: the cash sound")
	h = a.total
	app.offer_car("dune")
	t.check(app.message.asking and since.call(h).has("ui_confirm"), "BUY asks first, with the confirm sound")
	app.message.close()
	# a volume changed on the Settings screen reaches its bus
	menu.settings.set_value("vol_engine", 0.4)
	t.check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Engine")), GameAudio.volume_db(0.4)), "Settings' Engines slider: the Engine bus follows")
	menu.settings.set_value("vol_engine", 0.8)
	# a race: the theme's music, the countdown, the checkpoints, the finish and its stinger
	menu.select_car("racer")
	h = a.total
	var m: Node = app.start_play({"track": app.tracks[0], "driver": "human"})
	var ca: CarAudio = m.get("car_audio")
	t.check(a.music_name == SoundBank.race_music(app.tracks[0].theme) and ca != null and ca.car_id == "racer" and m.get("ghost_audio") == null,
		"Drive: the race music (%s), the car's sound; no AI car" % a.music_name)
	app.input.held = {"accelerate": true}
	for i in 60:
		m.update(1.0 / 60.0)
	var rev := ca.engine.rpm
	app.input.held = {}
	_run_until(m, func() -> bool: return m.get("phase") == "race", 5.0)
	var cd: PackedStringArray = since.call(h)
	t.check(cd.count("count") == 3 and cd.count("go") == 1 and cd[cd.size() - 1] == "go", "the countdown: three beeps and GO %s" % [cd])
	t.check(rev > (m.get("car") as Car).spec.idle_rpm + 1500.0 and ca.updates > 60, "the throttle on the grid revs the engine (%d rpm)" % rev)
	var run: Dictionary = Medals.medal_times(app.tracks[0], "racer").get("run", {"aLat": 24.0, "lookK": 1.0})
	_feed(app, Autopilot.medal(app.tracks[0], float(run.aLat), float(run.lookK), true, Autopilot.DECEL, Cars.spec("racer")))
	var race: RaceState = m.get("race")
	var gates := [0]
	var same_step := [true]
	h = a.total
	var watch := func() -> bool:
		if race.splits.size() > gates[0]:
			gates[0] = race.splits.size()
			var last: String = str(a.history.back()[0]) if a.history.size() > 0 else ""
			same_step[0] = same_step[0] and (last in ["checkpoint", "lap", "finish", "medal", "best"])
		return m.get("phase") == "finished"
	_run_until(m, watch, 200.0)
	_feed(app, null)
	var got: PackedStringArray = since.call(h)
	t.check(m.get("phase") == "finished" and got.count("checkpoint") + got.count("lap") == race.splits.size() - 1 and got.has("finish") and same_step[0],
		"the race: a chime at every checkpoint (%d) and lap (%d), the finish's sound, each in the step it is taken" % [got.count("checkpoint"), got.count("lap")])
	var q: Array = a.queued()
	t.check(is_equal_approx(a.duck_db, PlayMode.FINISH_DUCK_DB) and q.size() >= 1 and str(q[0][1]) == "medal" and is_equal_approx(float(q[0][0]), PlayMode.STINGER_AT),
		"the finish: the music down %d dB, the new medal's stinger %.1f s after" % [int(PlayMode.FINISH_DUCK_DB), PlayMode.STINGER_AT])
	a.step_queue(1.0)
	t.check(a.played("medal") >= 1, "and it plays")
	# R: the countdown again, the stingers dropped, the music back up
	_tap(app, KEY_R)
	t.check(m.get("phase") == "countdown" and a.queued().is_empty() and a.duck_db == 0.0, "R: the queued stingers dropped, the music back up")
	# the pause: the engine quiet, the music down; back up when the race goes on
	var engine: AudioStreamPlayer = ca.get("_engine_player")
	_tap(app, KEY_ESCAPE)
	m.update(1.0 / 60.0)
	var hushed: bool = not engine.playing and is_equal_approx(a.duck_db, PlayMode.FINISH_DUCK_DB)
	_tap(app, KEY_ESCAPE)
	m.update(1.0 / 60.0)
	t.check(hushed and engine.playing and a.duck_db == 0.0, "the pause: the engine is quiet and the music down; back when the race goes on")
	# a wall: flat out into the first corner
	_run_until(m, func() -> bool: return m.get("phase") == "race", 5.0)
	app.input.held = {"accelerate": true}
	h = a.total
	var car: Car = m.get("car")
	_run_until(m, func() -> bool: return car.wall_hits > 0, 60.0)
	m.update(1.0 / 60.0)
	app.input.held = {}
	var hits: PackedStringArray = since.call(h)
	t.check(car.wall_hits > 0 and (hits.has("hit_heavy") or hits.has("hit_medium") or hits.has("hit_light")), "flat out into the wall: a hit sound %s" % [hits])
	# quitting mid-race (the window's close request): the music and every car's sound stop
	var ep: AudioStreamPlayer = ca.get("_engine_player")
	var was := ep.playing
	a.shutdown()
	m.update(1.0 / 60.0) # (the race goes on until the game has quit: the car's sound must not start again)
	var music_on := false
	for p: AudioStreamPlayer in a.get("_music"):
		music_on = music_on or p.playing
	var loops_on := false
	for p: Node in (ca.get("_loops") as Dictionary).values():
		loops_on = loops_on or bool(p.get("playing"))
	t.check(was and not ep.playing and not loops_on and not music_on and a.music_name == "",
		"quitting mid-race: the music and the car's engine and loops stop and stay stopped (GameAudio.shutdown)")
	# out of the race: the menu, its music, the car silent
	t.check(_pause_row(app, "menu") and app.mode == app.menu_mode and a.music_name == SoundBank.MENU_MUSIC and not ep.playing, "left from the pause: the menu music, the car's engine stops")
	# the menu's clicks
	UiSound.clear()
	app.input.press("KeyC")
	menu.handle_keys(app.input)
	t.check(UiSound.count("ui_move") >= 1, "a car change on the menu clicks")
	SaveData.use_file(SAVE)
