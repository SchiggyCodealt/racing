extends SceneTree
## game_e2e.gd: end-to-end runs of the real game (main.tscn) under a virtual display.
## ------------------------------------------------------------------
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path <copy> --resolution 1280x720 \
##       --script res://tests/e2e/game_e2e.gd -- scenario=<name> save=/tmp/x.json gfx=low [out=/dir] ...
## The game runs as the player sees it: keys and clicks go in as InputEvents (Input.parse_input_event) to
## the same handlers a keyboard and a mouse reach, the gamepad's menu presses through the input's press()
## and its race buttons / sticks as joypad InputEvents. A race is driven by sim/autopilot.gd
## feeding the input layer once per physics step (GameInput.feed: the stick and trigger values
## and the nitro button), so the cars go through the game's own controls(), race, score,
## recorder and save code. save=<file> keeps the player's real save file out of it.
## start_race(kind) goes from the tracks page to a race with the keys (Enter, the kind's number, Enter,
## Enter), click_race(kind) with the mouse, leave_race() out of it (the pause page's last row, or Esc on the
## results); what each page shows and does is tests/test_menu.gd's and tests/test_race_ui.gd's.
##
## Scenarios (scenario=...):
##   races     tracks=a,b,.. (default rookie-oval, seaside-stunts, v6.4's summit-rush and three
##             tracks v6.6 reworked: hairpin-valley, mountain-pass, canyon-run) cars=a,b,.. (default
##             every car): pick the track and car with the keys, a time trial, drive the
##             medal autopilot of the author time to the finish;
##             checks the results (time = the author time, author medal), the saved record,
##             score and ghost, then R: the new ghost replays the run (within 3 cm of the car),
##             then out of the race: the track's tile and table show the medal and the record.
##   modes     loads an AI network file (the AI lab's code path), a duel with it and Watch the
##             AI with the mouse, respawn (Enter) and restart (R) in a time trial, pad buttons
##             in a race (joypad events through the InputMap actions), G toggles the ghost; the pause (v7.1)
##             with the keys, the mouse and the pad (shots pause, pause_settings). v6.31:
##             your nitro in the duel (your tank shows, the AI's is empty; shot
##             race_ai_nitro), the watched AI's tank shows; with net=<file> (a network that
##             fires nitro) a shot of its first burn off the line (watch_ai_nitro).
##   training  (v7.2.0) an AI's training from the AI lab with the mouse, the keys and the pad: the settings,
##             the speeds, the cameras, another car, the settings over it, Watch it, Race it and back, Done,
##             going on later, and beginners in its place (asked first). net=<file> loads that network first
##             (default the test fixture). Shots: train_form, train, train_above, train_max, train_settings,
##             train_start_over.
##   cars      the AI network of each car (start from an empty save file): car=<id> (default dune)
##             has none yet (the AI lab says so); it is trained at Max until it autosaves, Watch it
##             drives it, another car's training is a session of its own; back in the AI lab its network is
##             there, Watch it and Race it drive it, the Racer still has none. net=<file>: then loads that
##             network for the car before watching it (screenshots of a trained AI). Shots:
##             cars_lab_none, cars_train_form, cars_train, cars_lab_ready, cars_watch.
##   menu      the menu by keyboard, mouse and gamepad: every track with the arrows, a held arrow key, the
##             3D track that follows, the cars, the tabs, the steps to a race and back; shots of the
##             pages (menu_tracks, menu_races, menu_cars ...).
##   settings1 / settings2   change settings with the keyboard on the settings page (v6.12: also
##             the music's volume and the background mute); the second
##             run (a new process on the same save file) checks they persisted and were applied.
##   shots     out=<dir>: the tracks, driving with nitro, the results, the tracks after it, the records and
##             (train=0 skips it) the AI's training: its settings, and the cars after train_seconds=40 at Max with
##             train_car=<id> (default racer) on train_track=<id> (default lighthouse-bay) (PNGs);
##             net=<file> loads that network first (training continues it).
##   perf      script time per frame of a race (a time trial with the autopilot, real time); v6.12: and the
##             car's sound's share of it (the engine synthesis, events and loops).
##   surfaces  dirt and snow (v6.3): the tracks page names a track's surfaces; a time trial with the Dune
##             on Ramp Rally (the medal autopilot): no dust on asphalt; on the dirt the tyres throw
##             up dust (a pooled effect), the tyre marks take the dirt's colour and (v6.10) mud
##             splashes the screen (world/screen_grime.gd: never in the middle, the camera does not
##             rumble), gone again soon after the dirt ends; Hairpin Valley with the Racer: snow
##             spray, grey-blue marks and snow and frost on the screen.
##             v6.23: the four rally stages with the Racer (stages=0 leaves them out, stages=only
##             runs only them, stages=<id> only that one): on gravel, sand, ice and mud what the tyres throw up, the tyre
##             marks' colour (the stage's own two slots) and the screen (mud messes it up, gravel,
##             sand and ice only lightly).
##             Shots: surfaces_menu, surfaces_transition, surfaces_dirt, surfaces_snow, surfaces_after,
##             surfaces_gravel, surfaces_sand, surfaces_ice, surfaces_mud.
##   offroad   (v8.2) off the road on tracks=<a,b,..> (default pine-ridge, dune-sea, hairpin-valley, summit-rush)
##             with cars=<id> (default racer): the medal autopilot drives, then the car leaves the road at speed and goes
##             on outwards until it is put back: the red seconds beside the time run up out there and stand
##             still after it, the camera is with the car, on the first track the results say what it cost; where
##             there are barriers it comes at a barrier's end from the road.
##             Shots: offroad_<track>_road, _out, _far, _back, _after, _barrier, offroad_results.
##   runoff    (v8.4) the real circuits, tracks=<a,b,..> (default all three): the medal autopilot drives past the first checkpoint,
##             then the car goes over the kerb and through the run-off until the barrier stops it; the red seconds, Enter back to
##             the road, on to the finish, the results name the penalty. Shots: runoff_<track>_out, _barrier.
##   economy   money, points and the car shop (v6.5.0) from a new career: $0 and only the Racer;
##             a duel with the Pro AI on Rookie Oval (the medal autopilot of the author time, starting
##             a third of a second late: the AI car leads, then
##             loses; v6.8.0: the gold opens Hairpin Valley) and, with tracks 3-12 opened and the Racer upgraded to level 3 by the
##             scenario (as bronzes and money would), the Expert AI on Seaside Stunts (the author run,
##             a gold or better: it opens Forest Rally): what the results say was earned, the
##             money and points in the top bar (Forest Rally NEW, the last tracks locked); the
##             Vortex is too dear, the Kestrel is bought (Buy asks first) and
##             driven. Shots: economy_race, economy_finish, economy_menu, economy_shop, economy_buy.
##   unlock    the tracks open one at a time (v6.8.0) from a new career: only Rookie Oval is open,
##             22 tiles locked; 2 still picks Hairpin Valley (the page says what opens it, Enter goes to
##             Rookie Oval); Watch the AI and training work there; a bronze on
##             Rookie Oval (a slow autopilot, 50 m/s at most: 2:32.900 against bronze 2:39 and
##             silver 2:27, v6.9.0's faster bronze) opens Hairpin Valley: the results
##             say so, its tile is NEW until picked, then it drives; the save file holds it.
##             Shots: unlock_menu, unlock_locked, unlock_finish, unlock_menu_after.
##   terminal  the terminal (v6.7.0) from a new career: ` on the menu opens it with the input
##             focused; typed commands (key events with their characters) run: help, money 25000
##             (the top bar shows it at once, the save file holds it), points 200, status; a
##             mistyped command and a bad number give an error and change nothing; Up / Down bring
##             back earlier lines, Tab completes; letters typed there never reach the menu (O, H, C,
##             Enter); ` closes it. The settings' Open button (clicked) opens it
##             over them, Esc closes it back to them; the pad opens it there (A) and closes it (B);
##             exit + Enter closes it without going on to a race; in a race ` does nothing. Then reset everything
##             (v6.17.0) asks first, reset everything confirm puts it back to a fresh install, the backup next to the save
##             holds the old career, settings stay; and the settings' Start over button (v6.18.0): it asks
##             twice. Shots: terminal_menu, terminal_over_settings, terminal_reset_everything,
##             settings_reset_ask, settings_reset_done.
##   upgrades  car upgrades (v6.11.0) from a new career: the Racer's parts in the garage (level 0, the next
##             price, a part that needs another one first, a locked car's without prices);
##             the stock Racer drives Rookie Oval with the medal autopilot of the author run (the
##             author time); then money (the terminal's) buys every level of every part (81 presses of Enter;
##             the supercharger's, the aero tune's and the nitro tune's ask and open their
##             trial of arrows, the first try missed on purpose: half back); the same drive again: faster than
##             the author time (the medal times stay stock), the record and ghost keep the levels, R: the ghost replays the
##             upgraded run within 3 cm. Shots: upgrades_garage, upgrades_trial_ask,
##             upgrades_trial_missed, upgrades_trial(_fitted), upgrades_aero_trial(_fitted),
##             upgrades_max, upgrades_race, upgrades_finish.
##   audio     sound and music (v6.12.0), best run under Movie Maker (--write-movie out.avi: the
##             audio is mixed in lockstep with the 60 fps frames, so every number is exact; without
##             it the dummy driver mixes in real time and the checks hold within a few frames).
##             AudioEffectCaptures tap Master (before and after its limiter), Music, SFX and Engine,
##             every frame is logged (audio_frames.csv: rpm, gear, ground, the bus levels, the car's
##             loop levels; audio_events.csv: each sound and its frame) and clips are recorded
##             (menu_music.wav, race1_*.wav, race2_*.wav; race*_engine.wav: the Engine bus, float).
##             The menu: its music plays at a sane level without clipping, a car change clicks;
##             the settings' sliders with the arrow keys (the bus volumes follow, Music off is
##             silent), the window in the background mutes the output (its peak meter) and in front
##             plays again (shot: audio_settings). race1=seaside-stunts car1=drifter and
##             race2=mountain-pass car2=dune (none: left out) with the medal autopilot: the race's theme music, a free
##             rev on the grid, the countdown's beeps 60 frames apart, a chime in the frame of every
##             checkpoint, lap and the finish, each cue raising the SFX bus at once, the finish's
##             stinger 0.9 s later and the music ducked; not silent, no clipping (the limiter's
##             ceiling); the engine sounds at the firing frequency of the sim's rpm (Goertzel, every
##             0.25 s) and through the gear changes (the pitch drops at the upshifts); landings,
##             nitro, blow-off, wind; gravel on dirt and snow on snow, neither on asphalt. Then
##             car3=thunder flat out into Rookie Oval's first barrier: the hit sound in the frame of
##             the contact, heard at once; a duel with the test network: its car is a quieter
##             3D sound at its place. Prints "AUDIO" lines with the measured levels.
##   field     a grid race (v6.13.0) on track=<id> (default rookie-oval) at level=<id> (default
##             elite) with the Racer, picked with the mouse: the grid (five AI cars ahead,
##             two wide, you last on the start spot); the medal autopilot of the author run drives to
##             the finish (a shot when an AI car is close ahead, the place and the standings on the display);
##             the results with the podium of the top three behind them: the order across the line, the pay
##             by place; R starts it again. Prints PERF lines: the
##             physics step of the six cars and the AI engines' script time per frame.
##             Shots: field_page, field_grid, field_battle, field_finish, field_podium.
##   endurance an endurance race (v6.33.0) on track=<id> (default rookie-oval) at level=<id> (default
##             pro) for laps=<n> (default 10) with the Racer, picked with the mouse: the grid of ten (nine AI cars ahead); Esc after GO pauses (nothing
##             moves), Enter goes on; R pauses too, with Restart lit; the medal autopilot of the author run
##             drives every lap (fast-forwarded; a shot with the standings of ten); the results with the ten
##             over the podium, "of 10 · Pro grid", the endurance places paid and no medal.
##             Prints PERF lines for the ten cars' physics step.
##             Shots: endurance_page, endurance_grid, endurance_pause, endurance_battle,
##             endurance_finish, endurance_podium.
##   cup       a championship (v6.14.0): cup=<id> (default rookie) at level=<id> (default rookie)
##             with the Racer: T opens the cups, the arrow keys pick the cup and the level, Enter and Enter (the
##             car page) start race 1 (you last on the grid); each race is driven to
##             the finish by the medal autopilot of the author run (fast-forwarded); the results
##             say the points, Enter shows the standings, Enter and Enter race the next one, from
##             your slot in them. After the last race the trophy moment (the podium with gold,
##             silver and bronze trophies, the final standings, the cup's pay); Enter: the cups page,
##             with the trophy. races=<n> (default all) drives only the first n
##             races; the rest end on the grid at once, in the grid's order (a shorter run).
##             Shots: cup_page, cup_race1_finish, cup_standings, cup_grid2, cup_trophy, cup_won.
##   garage    the garage (v6.43.0): the picked car on its turntable with its parts and looks, turning; the
##             looks picked with the keys and the mouse, kept for that car; another car; from the car
##             page and back; then a time trial: the car in the race wears them. Shots: garage, garage_looks, garage_race.
##   views     the cameras of a race: on track=<id> (default rookie-oval) with cars=<id> (default racer), kind=trial|duel|grid|watch:
##             V from behind the car onto the bonnet and into the cockpit on the start line; the medal autopilot (watch: the
##             AI) drives to each place of at=<m,m,..> (metres from the line, default 300; on monaco 1225 is the
##             hairpin, 1640 the tunnel) and there a shot from each camera (only=cockpit: just that one); Enter and Esc in the cockpit; the save file has the choice. With drawn=0
##             nothing is drawn on the way. Shots: views_start, views_start_bonnet, views_start_cockpit, views_<m>_<camera>,
##             views_pause.
##   Every other scenario starts by owning every car, every track open (the terminal's unlock
##   tracks) and picking My AI as the opponent (they were written before the career: they drive
##   every car on every track and race the car's own network).
## Prints "ok"/"FAIL" lines and "E2E <scenario>: n passed, m failed"; quits with 1 on a failure.
## only_shots=1 draws nothing but the pictures, for a busy machine without a graphics card.
## out=<dir> (default user://e2e) also holds the scratch files of the modes scenario;
## net=<file> is the network it loads (default the test fixture, a browser-format file).

const Leave = preload("res://game/leave.gd")
const AiLink := preload("res://game/ai_link.gd")
const PlayMode := preload("res://modes/play_mode.gd")
const FieldMode := preload("res://modes/field_mode.gd")

var app: GameApp
var opts := {}
var scenario := ""
var out_dir := ""
var passed := 0
var failed := 0
var only_shots := false
var _pilot: Autopilot = null


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	scenario = str(opts.get("scenario", "races"))
	out_dir = str(opts.get("out", ProjectSettings.globalize_path("user://e2e")))
	DirAccess.make_dir_recursive_absolute(out_dir)
	only_shots = str(opts.get("only_shots", "0")) != "0"
	if only_shots:
		Engine.max_fps = 60 # (undrawn frames fly by: what waits a number of frames should see the usual time pass)
	if only_shots or scenario == "offroad" or (scenario == "views" and str(opts.get("drawn", "1")) == "0"): # (nor the menu: a town's first pictures take minutes in software)
		RenderingServer.render_loop_enabled = false
	var scene: PackedScene = load("res://main.tscn")
	app = scene.instantiate()
	root.add_child(app)
	_main.call_deferred()


func _main() -> void:
	await frames(3)
	await wait_until(func() -> bool: return not app.building_track(), 60.0)
	var t0 := Time.get_ticks_msec()
	if not (scenario in ["economy", "terminal", "unlock", "upgrades"]):
		for c: String in Cars.ids():
			SaveData.give_car(c)
		SaveData.unlock_tracks(true)
		app.ui.menu.select_opponent(UiData.MY_AI)
	match scenario:
		"races":
			await races()
		"modes":
			await modes()
		"training":
			await training()
		"cars":
			await cars()
		"menu":
			await menu_nav()
		"settings1":
			await settings_set()
		"settings2":
			await settings_check()
		"shots":
			await shots()
		"perf":
			await perf()
		"surfaces":
			await surfaces()
		"economy":
			await economy()
		"terminal":
			await terminal()
		"unlock":
			await unlock()
		"upgrades":
			await upgrades()
		"audio":
			await audio_run()
		"field":
			await field_race()
		"endurance":
			await endurance_race()
		"offroad":
			await offroad_run()
		"runoff":
			await runoff_run()
		"cup":
			await cup_run()
		"garage":
			await garage_run()
		"views":
			await views_run()
		_:
			check(false, "unknown scenario " + scenario)
	print("E2E %s: %d passed, %d failed (%.1f s)" % [scenario, passed, failed, (Time.get_ticks_msec() - t0) / 1000.0])
	Engine.time_scale = 1.0
	# (v6.12) stop the sound and let the audio thread let go of it before quitting
	app.audio.shutdown()
	await frames(3)
	Leave.now(self, 1 if failed > 0 or passed == 0 else 0)


# ---------------------------------------------------------------- helpers

func check(ok: bool, msg: String) -> bool:
	print("%s %s" % ["ok  " if ok else "FAIL", msg])
	if ok:
		passed += 1
	else:
		failed += 1
	return ok


func frames(n: int) -> void:
	for i in n:
		await process_frame


## Wait until cond() is true (checked every frame) or `timeout` seconds of real time pass.
func wait_until(cond: Callable, timeout: float) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000.0)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


## A press and release of physical key `k` (with Shift held when `shift`).
func key(k: Key, shift: bool = false) -> void:
	if shift:
		_key_event(KEY_SHIFT, true, false)
	_key_event(k, true, shift)
	await frames(2)
	_key_event(k, false, shift)
	if shift:
		_key_event(KEY_SHIFT, false, false)
	await frames(1)


func _key_event(k: Key, down: bool, shift: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	e.shift_pressed = shift
	Input.parse_input_event(e)


## From the tracks page to a race on the picked track with the picked car, with the keys: Enter, the number
## of its kind ("trial", "duel", "grid", "watch"), Enter (the car page), Enter (its START).
func start_race(kind: String = "trial") -> void:
	await key(KEY_ENTER)
	await key((KEY_1 + RacePage.KINDS.find(kind)) as Key)
	await key(KEY_ENTER)
	await key(KEY_ENTER)


## The same with the mouse, against AI level `level` ("" as picked).
func click_race(kind: String = "trial", level: String = "") -> void:
	var menu: MainMenu = app.ui.menu
	await click(menu.track_page.race_btn)
	await click_kind(kind, level)
	await click(menu.race_page.go_btn)
	await click(menu.car_page.go_btn)


## On the race page: the card of `kind`, then the AI level, with the mouse.
func click_kind(kind: String, level: String = "") -> void:
	var rp: RacePage = app.ui.menu.race_page
	if RacePage.kind != kind:
		await click(rp.cards.cards[RacePage.KINDS.find(kind)])
		await frames(2)
	if level != "":
		await click_option(rp.field_c if kind == "grid" else rp.ai_c, level)
		await frames(2)


## Click option `id` of a row of options.
func click_option(c: Control, id: Variant) -> void:
	var k: int = c.call("index_of", id)
	await click(c, (c.call("item_rect" if c is UiChoice else "cell", k) as Rect2).get_center())


## Out of the race the way a player goes: Esc stands it still, the arrows go to the pause page's last row, Enter
## leaves (to the menu, the training or the cup's standings). When the race is over Esc on the results does.
func leave_race() -> void:
	var m: Node = app.mode
	var pages: RaceMenu = app.ui.race
	for i in 3:
		if app.mode != m or pages.page() == pages.pause:
			break
		await key(KEY_ESCAPE)
	if app.mode != m:
		return
	for i in 10:
		if pages.pause.picked == "menu":
			break
		await key(KEY_DOWN)
	await key(KEY_ENTER)


## The results come a moment after the finish: wait for them (false: they don't).
func results_up() -> bool:
	return await wait_until(func() -> bool: return app.ui.race.page() == app.ui.race.results, 30.0)


## Everything the results say, with the table that shows, on one line.
func results_text() -> String:
	return " | ".join(app.ui.race.results.texts())


## What the race display names at the start: "Rookie Oval · Time trial · Racer".
func race_name() -> String:
	return app.ui.hud.start_card.stamp.text


## A gamepad press on the menu, as its poll makes it (MenuInput's codes: "NavRight", "PadA" ...).
func pad_menu(code: String) -> void:
	app.input.pad_active = true
	app.input.press(code)
	await frames(2)


## Every one of these is on the screen, whole.
func on_screen(list: Array) -> bool:
	var win := root.get_visible_rect().size
	for c: Control in list:
		var r := c.get_global_rect()
		if not (c.is_visible_in_tree() and r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= win.x + 0.5 and r.end.y <= win.y + 0.5):
			print("  (off the screen: %s %s)" % [c.name, r])
			return false
	return true


## A gamepad button press and release (device 0) through the InputMap.
func pad_button(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		e.device = 0
		Input.parse_input_event(e)
		await frames(2)


func pad_axis(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	e.device = 0
	Input.parse_input_event(e)


## Click a Control with the left mouse button: its middle, or `at` in it (scrolled into view first, as a
## player would).
func click(c: Control, at: Vector2 = Vector2.INF) -> void:
	await scroll_to(c)
	# (the interface layer is scaled, and so is the whole picture in a window that isn't 1280 x 720)
	var p := root.get_final_transform() * c.get_global_transform_with_canvas() * (c.size * 0.5 if at == Vector2.INF else at)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		Input.parse_input_event(e)
		await frames(2)


## Scroll the ScrollContainer around `c` (if any) so that `c` shows.
func scroll_to(c: Control) -> void:
	var up := c.get_parent()
	while up != null and not (up is ScrollContainer):
		up = up.get_parent()
	if up != null:
		(up as ScrollContainer).ensure_control_visible(c)
		await frames(2)


func shot(name: String) -> void:
	var on := RenderingServer.render_loop_enabled
	if not on:
		RenderingServer.render_loop_enabled = true
		await frames(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/%s.png" % [out_dir, name]
	img.save_png(path)
	print("shot ", path, " ", img.get_size())
	RenderingServer.render_loop_enabled = on


## The key that picks track `i` on the menu (1-9, 0, -, =: the first 12 tracks).
static func track_key(i: int) -> Key:
	if i < 9:
		return (KEY_1 + i) as Key
	return [KEY_0, KEY_MINUS, KEY_EQUAL][mini(i, 11) - 9]


## Pick track `id` and car `car` on the menu with the keyboard (tracks past the 12th: = picks
## the 12th, then → moves on to it).
func pick(track_id: String, car: String) -> void:
	var i := Tracks.ids().find(track_id)
	await key(track_key(i))
	for k in maxi(0, i - 11):
		await key(KEY_RIGHT)
	var tries := 0
	while UiData.picked_car() != car and tries < 8:
		await key(KEY_C)
		tries += 1
	await wait_until(func() -> bool: return not app.building_track(), 60.0)


## Drive the race in progress with the medal autopilot (aLat, lookK), feeding the input layer.
## It knows the car's grip on dirt and snow, as the medal sweep's autopilot does.
func autopilot(a_lat: float, look_k: float, nitro: bool = true) -> void:
	var m: Node = app.mode
	var cid: String = str((m.get("car_def") as Dictionary).get("id", Cars.DEFAULT_CAR)) if m.get("car_def") is Dictionary else Cars.DEFAULT_CAR
	# (v6.11: the car with its upgrades; the stock spec itself when it has none)
	var spec: CarSpec = m.get("car_spec") if m.get("car_spec") is CarSpec else Cars.spec(cid)
	drive_with(Autopilot.medal(m.get("track"), a_lat, look_k, nitro, Autopilot.DECEL, spec))


## Drive the race in progress with autopilot `p`, feeding the input layer.
func drive_with(p: Autopilot) -> void:
	_pilot = p
	var inp := app.input
	inp.feed = func(_speed: float) -> void:
		var mode: Node = app.mode
		if mode == null or mode.get("car") == null:
			return
		var c: Car.Controls = _pilot.drive(mode.get("car"))
		inp.pad_steer = c.steer
		inp.pad_throttle = maxf(0.0, c.throttle)
		inp.pad_brake = maxf(0.0, -c.throttle)
		if c.nitro > 0.0:
			inp.held["nitro"] = true
		else:
			inp.held.erase("nitro")


func stop_autopilot() -> void:
	app.input.feed = Callable()
	app.input.held.clear()
	app.input.pad_steer = 0.0
	app.input.pad_throttle = 0.0
	app.input.pad_brake = 0.0


## V steps through the cameras of a real race, a picture from each.
func views_run() -> void:
	var tid := str(opts.get("track", "rookie-oval"))
	var cid := str(opts.get("cars", "racer"))
	var kind := str(opts.get("kind", "trial"))
	if app.ui.menu.selected_track != Tracks.ids().find(tid) or UiData.picked_car() != cid: # (track=<id> is the game's option too)
		await pick(tid, cid)
	if kind != "trial":
		app.ui.menu.select_opponent("pro")
	await start_race(kind)
	RenderingServer.render_loop_enabled = true
	var m: Node = app.mode
	if not check(m != app.menu_mode and m.get("camera") is ChaseCamera, "%s, %s: a race (%s)" % [tid, cid, race_name()]):
		return
	var cam: ChaseCamera = m.get("camera")
	var model: CarModel = m.get("model")
	var car: Car = m.get("car")
	var track: BuiltTrack = m.get("track")
	# where the camera is in the car, and what it sees of it
	var place := func() -> String:
		var p: Vector3 = model.global_transform.affine_inverse() * cam.global_position
		var eye: Vector3 = model.rig.get("eye", (model.rig["head"] as Vector3) + Vector3(0, 0, 0.1))
		return "cockpit" if p.distance_to(eye) < 0.2 else "bonnet" if p.z > 0.0 and p.y < 1.6 else "chase" if p.z < -5.0 else "?"
	check(cam.view == "chase" and place.call() == "chase", "the race starts behind the car")
	if not opts.has("only"):
		await shot("views_start")
	for v: String in ["bonnet", "cockpit"]:
		await key(KEY_V)
		check(cam.view == v and place.call() == v and model.view == v and app.ui.hud.clock.lines[2].contains("Camera"), "V: %s, at once (\"%s\")" % [v, app.ui.hud.clock.lines[2]])
		if not opts.has("only") or str(opts.only) == v:
			await shot("views_start_" + v)
	if kind != "watch":
		var run: Dictionary = Medals.medal_times(track, cid).get("run", {"aLat": 20.0, "lookK": 1.0})
		autopilot(float(run.aLat), float(run.lookK))
	for at: String in str(opts.get("at", "300")).split(",", false):
		var to := roundi(float(at) / track.seg_len)
		fast(true)
		var there := await wait_until(func() -> bool: return m.get("phase") == "race" and car.idx >= to and car.idx < to + 60, 600.0)
		fast(false)
		if not check(there, "%s m: the car gets there" % at):
			break
		var off := PackedStringArray()
		for v: String in ["cockpit", "chase", "bonnet"]:
			if not opts.has("only") or str(opts.only) == v:
				await frames(1)
				if cam.view != v or place.call() != v:
					off.append("%s: %s" % [v, place.call()])
				await shot("views_%s_%s" % [at, v])
			await key(KEY_V)
		check(off.is_empty() and cam.view == "cockpit", "%s m, at %.0f km/h: V steps through the cameras%s" % [at, car.speed * 3.6, "" if off.is_empty() else ", but " + ", ".join(off)])
	stop_autopilot()
	if kind != "watch":
		await key(KEY_ENTER)
		check(cam.view == "cockpit" and place.call() == "cockpit", "back at the checkpoint, still in the cockpit")
	await key(KEY_ESCAPE)
	await frames(3)
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveData.path))
	check(m.get("paused") == true and place.call() == "cockpit" and raw.settings.get("view") == "cockpit", "the pause holds the picture; the save file has the camera")
	if not opts.has("only"):
		await shot("views_pause")
	await key(KEY_ESCAPE)
	await leave_race()
	check(app.mode == app.menu_mode, "out of the race")


func fast(on: bool) -> void:
	Engine.time_scale = float(opts.get("speed", "12")) if on else 1.0
	app.max_frame = 1.0 if on else 0.1
	# (v8.0: drawn=0 draws nothing while the race is run fast, for a track with a real town, a second a frame here)
	RenderingServer.render_loop_enabled = not only_shots and (not on or str(opts.get("drawn", "1")) != "0")
	if only_shots or str(opts.get("drawn", "1")) == "0":
		app.world.visible = not on # (see _drawn)


# ---------------------------------------------------------------- races

func races() -> void:
	var tracks: PackedStringArray = str(opts.get("tracks", "rookie-oval,hairpin-valley,seaside-stunts,mountain-pass,canyon-run,summit-rush")).split(",")
	var cars: PackedStringArray = str(opts.get("cars", ",".join(Cars.ids()))).split(",")
	for tid in tracks:
		for cid in cars:
			await one_race(tid, cid)


func one_race(tid: String, cid: String) -> void:
	var tag := "%s / %s" % [tid, cid]
	var track := Tracks.build(tid)
	var medals := Medals.medal_times(track, cid)
	check(not medals.is_empty(), "%s: medal times exist" % tag)
	var run: Dictionary = medals.get("run", {"aLat": 24.0, "lookK": 1.0})
	await pick(tid, cid)
	check(app.mode == app.menu_mode and app.ui.menu.selected_track == Tracks.ids().find(tid) and UiData.picked_car() == cid,
		"%s: picked on the menu with the keys" % tag)
	await start_race()
	var m: Node = app.mode
	if not check(m != app.menu_mode and m.get("track") == track and str(m.get("car_def").id) == cid, "%s: Enter, 1, Enter, Enter: the time trial" % tag):
		return
	check(app.world.track == track and app.ui.hud.visible and not app.ui.menu.visible and race_name() == "%s · Time trial · %s" % [track.name, Cars.get_car(cid).name], "%s: the race shows its track and the race display (%s)" % [tag, race_name()])
	autopilot(float(run.aLat), float(run.lookK))
	fast(true)
	var done := await wait_until(func() -> bool: return m.get("phase") == "finished", 900.0)
	fast(false)
	stop_autopilot()
	if not check(done, "%s: the autopilot finishes" % tag):
		return
	var race: RaceState = m.get("race")
	var fs: Dictionary = m.get("finish_state")
	var t := race.finish_time
	check(absf(t - float(medals.author)) < 0.0005, "%s: finish %s = the author time %s (same physics, input and steps as the medal run)" % [
		tag, RaceState.format_time(t), RaceState.format_time(float(medals.author))])
	var up := await results_up()
	check(up and fs.get("medal", {}).get("got") == "author" and fs.has("record") and results_text().contains(UiFormat.time(t)) and results_text().contains("Author medal | New best"), "%s: the results: author medal, new best" % tag)
	var rec := SaveData.get_record(tid, cid)
	check(not rec.is_empty() and absf(float(rec.time) - t) < 1e-9 and (rec.splits as Array).size() == race.splits.size(), "%s: record and splits saved" % tag)
	var sc := SaveData.get_best_score(tid, cid)
	var score: ScoreState = m.get("score")
	if score.total > 0.0:
		check(not sc.is_empty() and is_equal_approx(float(sc.score), score.total), "%s: best score %s saved" % [tag, ScoreState.format_points(score.total)])
	else: # (as the web game: a score of 0 is never a best score)
		check(sc.is_empty(), "%s: score 0 (the run grinds the walls): no best score saved" % tag)
	var g := Replay.unpack_ghost(SaveData.load_ghost(tid, cid), track, race.laps, cid)
	check(not g.is_empty() and absf(float(g.time) - t) < 1e-9, "%s: ghost saved (%d samples)" % [tag, (g.get("steps", PackedInt32Array()) as PackedInt32Array).size()])
	check(str(fs.get("ghost_note", "?")) == "", "%s: nothing to say about the ghost: it is saved and shown" % tag)
	# R: race again against the new ghost; it replays the run within a few cm of the same drive
	await key(KEY_R)
	check(m.get("phase") == "countdown" and m.get("race_step") == 0 and app.ui.race.page() == null, "%s: R restarts" % tag)
	check(m.get("pb") != null, "%s: the new best run is raced as the ghost" % tag)
	autopilot(float(run.aLat), float(run.lookK))
	fast(true)
	var worst := [0.0]
	var seen := [0]
	var probe := func() -> bool:
		var pb: Replay.GhostPlayer = m.get("pb")
		var c: Car = m.get("car")
		var s: int = m.get("race_step")
		if s > 0 and pb != null and pb.pose(float(s)):
			worst[0] = maxf(worst[0], Vector3(pb.car.x - c.x, pb.car.y - c.y, pb.car.z - c.z).length())
			seen[0] += 1
		return s > 60 * 25 or m.get("phase") == "finished"
	await wait_until(probe, 300.0)
	fast(false)
	stop_autopilot()
	check(seen[0] > 20 and worst[0] < 0.03, "%s: the ghost replays the run: %d frames, at most %.3f m from the car" % [tag, seen[0], worst[0]])
	check(m.get("pb_model").visible == false or m.get("pb_model").get("_fade") <= 1.0, "%s: ghost drawn faded on top of the car" % tag)
	# out of the race: the tracks, with the record
	await leave_race()
	await frames(2)
	check(app.mode == app.menu_mode and app.ui.menu.visible and not app.ui.hud.visible, "%s: the pause's last row: back to the menu" % tag)
	var r: Variant = UiData.record(tid, cid)
	check(r != null and absf(float(r.time) - t) < 1e-9 and UiData.has_ghost(tid, cid)
		and UiData.best_score(tid, cid) == (int(score.total) if score.total > 0.0 else -1),
		"%s: the menu's data: best %s, score %d, ghost saved" % [tag, RaceState.format_time(t), UiData.best_score(tid, cid)])
	var page: TrackPage = app.ui.menu.track_page
	var shown := page.tower.rows.map(func(x: Dictionary) -> String: return str(x.get("value", "")))
	check(app.ui.menu.page() == page and page.strip.tiles[Tracks.ids().find(tid)].medal == "author" and shown.has(UiFormat.time(t)),
		"%s: the track's tile has the author medal, its table your best %s" % [tag, UiFormat.time(t)])


# ---------------------------------------------------------------- modes

func modes() -> void:
	var tid := "rookie-oval"
	await pick(tid, "racer")
	# the AI network: Load network's code path with a file in the web game's format
	var net_path := str(opts.get("net", "res://tests/fixtures/game_net.json"))
	var err := app.load_network_file(net_path)
	check(err == "" and not app.network.is_empty(), "load a web network file: %s" % (err if err != "" else "ok"))
	var menu: MainMenu = app.ui.menu
	check(UiData.ai_status().ready and UiData.opponent() == UiData.MY_AI, "the Racer has an AI of its own now, picked as the opponent")
	check(SaveData.load_network() != null, "the loaded network is remembered in the save file")
	var bad := out_dir.path_join("bad_net.json")
	var f := FileAccess.open(bad, FileAccess.WRITE)
	f.store_string("{\"sizes\": [11, 8, 2], \"weights\": [[0]], \"biases\": [[0]]}")
	f.close()
	var err2 := app.load_network_file(bad)
	check(err2 != "" and app.message.visible, "a v1 network is refused with a message: %s" % err2)
	await key(KEY_ENTER)
	check(not app.message.visible and app.mode == app.menu_mode, "Enter closes the message (and doesn't drive)")
	# save the network to a file and read it back
	var saved := out_dir.path_join("saved_net.json")
	check(app.save_network_file(saved) == "" and AiLink.parse_network_file(JSON.parse_string(FileAccess.get_file_as_string(saved))).has("net"),
		"Save network writes a file that loads back")

	# a duel with it
	await click_race("duel")
	var m: Node = app.mode
	if check(m != app.menu_mode and m.get("with_ghost") == true and m.get("ghost_model") != null, "Race, Duel, My AI (clicked): the duel"):
		autopilot(24.0, 1.3)
		fast(true)
		await wait_until(func() -> bool: return (m.get("race") as RaceState).next_gate >= 2, 120.0)
		fast(false)
		var g: Dictionary = m.get("ghost")
		check((g.race as RaceState).next_gate > 0 or (g.car as Car).prog > 50.0, "the AI ghost drives (progress %.0f samples)" % (g.car as Car).prog)
		var hud: RaceHud = app.ui.hud
		await wait_until(func() -> bool: return hud.clock.lines[1].contains(" AI "), 20.0) # (a split shows there for a moment)
		check(race_name().contains(" · Against your AI · ") and hud.clock.lines[1].contains(" AI "), "%s: the race display has the gap to its car: %s" % [race_name(), hud.clock.lines[1]])
		check(hud.speedo.level >= 0.0 and not hud.speedo.no_nitro and (g.car as Car).nitro == 0.0,
			"v6.31: your nitro against a single AI (the tank shows %.0f %%); the AI's tank empty" % (hud.speedo.level * 100.0))
		await shot("race_ai_nitro")
		stop_autopilot()
		await leave_race()
	# Watch the AI
	await click_race("watch")
	m = app.mode
	if check(m != app.menu_mode and m.get("driver") == "ai", "Race, Watch the AI (clicked)"):
		if opts.has("net"): # (a trained network: a shot of its first burn, which comes off the line with a full tank)
			var wc: Car = m.get("car")
			var burning := await wait_until(func() -> bool: return m.get("phase") == "race" and ((m.get("race") as RaceState).time >= 1.2 and wc.boosting or (m.get("race") as RaceState).time >= 8.0), 120.0)
			print("  (the AI %s nitro for the shot, tank %.0f %%)" % ["burns" if burning and wc.boosting else "is not burning", wc.nitro * 100.0])
			await shot("watch_ai_nitro")
		fast(true)
		await wait_until(func() -> bool: return (m.get("race") as RaceState).time > 20.0, 120.0)
		fast(false)
		await frames(2)
		check((m.get("car") as Car).prog > 100.0, "the AI drives: %.0f samples in 20 s" % (m.get("car") as Car).prog)
		check(m.get("rays").visible and app.ui.hud.watch_panel.visible, "sensor rays and the network panel show")
		var mc: Car = m.get("car")
		check(app.ui.hud.speedo.level >= 0.0 and not app.ui.hud.speedo.no_nitro, "v6.15: the watched AI's nitro shows (tank %.0f %%)" % (mc.nitro * 100.0))
		await shot("watch_ai")
		await leave_race()
	# a time trial: respawn, restart, the gamepad's race buttons and stick, the ghost toggle
	await start_race()
	m = app.mode
	autopilot(24.0, 1.3)
	fast(true)
	await wait_until(func() -> bool: return (m.get("race") as RaceState).next_gate >= 1, 120.0)
	fast(false)
	stop_autopilot()
	await frames(3)
	var race: RaceState = m.get("race")
	var c: Car = m.get("car")
	var before := c.prog
	var at := float(race.respawn.idx) # (where the car crossed the checkpoint)
	Engine.time_scale = 0.0 # (no steps while the key is down: the car stays where it was put)
	await key(KEY_ENTER)
	Engine.time_scale = 1.0
	check(c.prog < before and absf(c.prog - (at + PlayMode.RESPAWN_AHEAD)) <= 1.5,
		"Enter respawns %d samples past where the car crossed the checkpoint (%.1f, crossed at %.0f -> %.1f)"
		% [PlayMode.RESPAWN_AHEAD, before, at, c.prog])
	check(int((m.get("score") as ScoreState).counts.respawns) == 1, "the respawn costs points")
	await pad_button(JOY_BUTTON_B)
	check(int((m.get("score") as ScoreState).counts.respawns) == 2, "pad B respawns too")
	# the pad's stick and triggers through the InputMap actions
	pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	pad_axis(JOY_AXIS_LEFT_X, -0.5)
	await frames(3)
	var ctrl := app.input.controls(1.0 / 60.0, Car.Controls.new(), 30.0)
	check(is_equal_approx(ctrl.throttle, 1.0) and absf(ctrl.steer - GameInput.stick_curve(0.5)) < 1e-4 and app.input.pad_active,
		"stick half left -> steer %.3f, RT -> throttle %.2f, the pad is the active input" % [ctrl.steer, ctrl.throttle])
	pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	pad_axis(JOY_AXIS_LEFT_X, 0.0)
	await frames(2)
	# G / Y: no ghost on this run (the menu ghost setting stays); a note says why
	await key(KEY_G)
	check(str(m.get("note").get("text", "")) != "", "G without a ghost: %s" % m.get("note").get("text", ""))
	await pad_button(JOY_BUTTON_BACK)
	check(m.get("phase") == "countdown" and m.get("race_step") == 0, "pad View restarts")
	await key(KEY_R)
	check(m.get("phase") == "countdown", "R restarts")
	await _pauses(m)


## (v7.2.0) An AI's training from the AI lab: its settings, then the crowd, with the mouse, the keys and the pad.
func training() -> void:
	var menu: MainMenu = app.ui.menu
	await pick("rookie-oval", "racer")
	var err := app.load_network_file(str(opts.get("net", "res://tests/fixtures/game_net.json")))
	if app.message.visible: # (what it was trained with)
		await key(KEY_ENTER)
	check(err == "" and UiData.ai_status().ready, "the Racer has an AI (generation %s)" % str(UiData.ai_status().get("generation")))
	await click(menu.top.tab_button("ai"))
	await click(menu.ai.train_btn)
	await frames(20)
	var form := menu.train
	var before := form.tracks()
	check(app.mode == app.menu_mode and menu.page() == form and form.at == form.start_btn and form.from_c.value == false and on_screen([form.start_btn, form.panel, form.band, form.strip.tiles[-1]]),
		"AI lab, Train more (clicked): how it trains next, all of it on the screen: %s" % form.tracks_l.text)
	await click(form.strip.tiles[6])
	await click(form.strip.tiles[0])
	var ticked := form.tracks()
	await click_option(form.part_c, "advanced")
	await frames(3)
	await click_option(form.crowd_c, 40)
	await shot("train_form")
	for i in 3: # (v7.6.0: Tab goes on through Scoring and Rules)
		await key(KEY_TAB)
	check(ticked != before and (ticked.has("coastal-gp") or before.has("coastal-gp")) and form.text_l.text.begins_with("40 cars start together") and form.basics.is_visible_in_tree(),
		"clicks tick tracks (%s) and pick a crowd of 40; Tab three times: Scoring, Rules, the basics again" % [ticked])
	# with the keys: down to the tracks, Enter ticks there; up again, Enter starts
	for i in 6: # (v7.6.0: the basics have the driving style too)
		if form.at == form.strip:
			break
		await key(KEY_DOWN)
	var n := form.strip.ticked.size()
	await key(KEY_ENTER)
	var one_off: bool = form.strip.ticked.size() != n and app.mode == app.menu_mode
	await key(KEY_ENTER)
	for i in 4:
		if form.at == form.start_btn:
			break
		await key(KEY_UP)
	await key(KEY_ENTER)
	await frames(30)
	var tm := app.train_mode
	if not check(one_off and form.strip.ticked.size() == n and tm != null and app.mode == tm and not menu.visible, "arrows down to the tracks: Enter ticks; up to START TRAINING: Enter starts it"):
		return
	var page: TrainRunPage = tm.get("page")
	var s: Object = tm.get("session")
	var tr: Trainer = s.get("trainer")
	var parts: Array = [page.stamp, page.note_box, page.table, page.car_box, page.chart_box, page.bar, app.ui.race.bar]
	check(app.ui.race.page() == page and tr.agents.size() == 40 and tr.tracks.map(func(t: BuiltTrack) -> String: return t.id) == form.tracks() and on_screen(parts) and page.gen_l.text == "Generation %d" % (tr.generation + 1),
		"40 cars drive %s: %s" % [page.stamp.text, page.gen_l.text])
	await frames(60)
	await shot("train")
	# another car: Tab, F the leader again, a click on one in the 3D view (they stand still for it: Space)
	await key(KEY_TAB)
	var by_tab := int(s.get("selected"))
	await key(KEY_F)
	var lead := int(s.get("selected"))
	await key(KEY_SPACE)
	await frames(3)
	var cam: Camera3D = tm.get("camera")
	var tried := 0
	for a: Trainer.Agent in tr.agents:
		var spot := Vector3(a.car.x, a.car.y + 0.5, a.car.z)
		var at := cam.unproject_position(spot) / app.ui.ui_scale
		if int(s.get("selected")) < 0 and a.alive and not cam.is_position_behind(spot) and page.view_rect().grow(-40.0).has_point(at):
			tried += 1
			await click(page, at)
	await frames(20)
	check(by_tab >= 0 and lead == -1 and int(s.get("selected")) >= 0 and page.car_l.text == "Car %d" % (int(s.get("selected")) + 1) and page.car_note_l.text == "your pick",
		"Tab looks at the next car, F at the leader again, a click on a car at that one (%s: %s, click %d)" % [page.car_l.text, page.car_note_l.text, tried])
	await key(KEY_SPACE)
	# from above, with the key and the mouse
	await key(KEY_V)
	await frames(20)
	var dots: bool = page.dots.is_visible_in_tree() and page.dots.at.size() == 40 and page.dots.line.size() > 20
	var inside := page.dots.line.size() > 0
	for p: Vector2 in page.dots.line:
		inside = inside and page.view_rect(true).grow(4.0).has_point(p)
	await shot("train_above")
	await click_option(page.cam_c, "chase")
	await frames(5)
	check(dots and inside and not page.dots.visible, "V: from above, a dot for each car on the track's line, clear of the panels; Behind it (clicked)")
	# Max with its key, 1× with the mouse
	await key(KEY_3)
	var told := await wait_until(func() -> bool: return page.rest_box.rate > 0, 20.0)
	check(told and app.get_viewport().disable_3d and page.rest_box.is_visible_in_tree() and page.cam_c.disabled, "3: Max, %d times as fast as real time, nothing of the 3D view is drawn" % page.rest_box.rate)
	await shot("train_max")
	await click_option(page.speed_c, "1")
	await frames(5)
	check(not app.get_viewport().disable_3d and not page.rest_box.visible, "1× (clicked): the 3D view draws again")
	# the pad: Menu stands it still, again goes on; RB the next car
	await pad_menu("PadStart")
	var stood: bool = s.get("paused") == true and page.speed_c.value == "pause"
	var clock := tr.sim_time
	await frames(20)
	stood = stood and tr.sim_time == clock
	await pad_menu("PadStart")
	await frames(20)
	check(stood and s.get("paused") == false and tr.sim_time != clock, "pad Menu: it stands still; again: it goes on")
	app.input.pad_active = false
	# the settings over it, and back
	await key(KEY_O)
	await frames(10)
	var over: bool = app.ui.race.page() == app.ui.race.settings and app.mode == tm
	await shot("train_settings")
	await key(KEY_ESCAPE)
	await frames(5)
	check(over and app.ui.race.page() == page and app.mode == tm, "O: the settings over it; Esc: back at the training")
	# watch it, race it, and back to the same training
	await click(page.watch_btn)
	await frames(3)
	check(app.mode != tm and app.mode.get("driver") == "ai", "Watch it (clicked): the AI drives alone")
	await leave_race()
	await frames(5)
	var tm2 := app.train_mode
	check(app.mode == tm2 and tm2 != tm and (tm2.get("session").get("trainer") as Trainer) == tr, "the pause's last row: back at the same training")
	page = tm2.get("page")
	if page.race_off == "":
		await key(KEY_N)
		await frames(3)
		check(app.mode != tm2 and app.mode.get("driver") == "human" and app.mode.get("with_ghost") == true, "N: you race it")
		await leave_race()
		await frames(5)
	else:
		await key(KEY_N)
		await frames(3)
		check(app.mode == tm2 and page.note_l.text == page.race_off and page.race_btn.disabled, "N on a locked track: %s" % page.note_l.text)
	await key(KEY_ESCAPE)
	await frames(5)
	check(app.mode == app.menu_mode and menu.visible and menu.page() == menu.ai, "Esc: done, back in the AI lab")
	# (the settings as they were: the same training goes on)
	await click(menu.ai.train_btn)
	await click(menu.train.start_btn)
	await frames(5)
	var kept: bool = app.mode == app.train_mode and (app.train_mode.get("session").get("trainer") as Trainer) == tr
	await click((app.train_mode.get("page") as TrainRunPage).done_btn)
	await frames(5)
	check(kept and app.mode == app.menu_mode and menu.page() == menu.ai, "Train more, START with the same settings: it goes on where it was; Done (clicked)")
	# beginners in its place: that is asked first, with Cancel lit
	await click(menu.ai.train_btn)
	await frames(5)
	await click_option(form.from_c, true)
	await click(form.start_btn)
	await frames(5)
	var asked: bool = app.message.asking and app.message.title_l.text == "Start over with beginners?" and app.mode == app.menu_mode
	await shot("train_start_over")
	await key(KEY_ENTER)
	await frames(3)
	var stayed: bool = not app.message.visible and app.mode == app.menu_mode and menu.page() == form
	await click(form.start_btn)
	await frames(3)
	await key(KEY_LEFT)
	await key(KEY_ENTER)
	await frames(10)
	var fresh: Trainer = app.train_mode.get("session").get("trainer")
	check(asked and stayed and app.mode == app.train_mode and fresh != tr and fresh.generation == 0, "Beginners: asked first (Enter: cancelled); left, Enter: they start from scratch")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(menu.page() == menu.track_page and app.mode == app.menu_mode and UiData.ai_status().ready, "Esc before their first round is over: the AI from before is still there; Esc: the tracks")


## (v7.1) The pause of the time trial `m`, which is in its countdown, with the keys, the mouse and the pad; the
## pad leaves it in the end.
func _pauses(m: Node) -> void:
	var pages: RaceMenu = app.ui.race
	var page: PausePage = pages.pause
	await wait_until(func() -> bool: return m.get("phase") == "race", 30.0)
	await frames(10)
	_key_event(KEY_UP, true, false) # (the accelerator stays down)
	await frames(5)
	await key(KEY_ESCAPE)
	var step := int(m.get("race_step"))
	await wait_until(func() -> bool: return false, 1.5)
	await frames(20)
	check(m.get("paused") == true and pages.page() == page and int(m.get("race_step")) == step and page.stamp.text == race_name() and
		on_screen([page.stamp, page.list, page.hint_l, page.facts, pages.bar]) and page.picked == "resume",
		"Esc with ↑ still down: the race stands still under the pause, all of it on the screen, and Resume stays lit")
	_key_event(KEY_UP, false, false)
	await frames(2)
	await shot("pause")
	# the mouse: Settings, a part of them, Esc back; then Resume
	await click(page.list, page.list.row_rect(page.index_of("settings")).get_center())
	await frames(4)
	var opened: bool = pages.page() == pages.settings and on_screen([pages.settings.list, pages.settings.panel])
	await shot("pause_settings")
	await key(KEY_ESCAPE)
	var back: bool = pages.page() == page and m.get("paused") == true and int(m.get("race_step")) == step
	await click(page.list, page.list.row_rect(page.index_of("resume")).get_center())
	await frames(6)
	check(opened and back and pages.page() == null and m.get("paused") == false and int(m.get("race_step")) > step, "a click on Settings opens them, Esc: back on the pause; a click on Resume: the race goes on")
	# the pad: Menu pauses, B goes on; Menu, down to the last row, A
	await pad_button(JOY_BUTTON_START)
	var by_pad: bool = pages.page() == page
	await pad_menu("PadB")
	var on: bool = pages.page() == null and m.get("paused") == false
	await pad_button(JOY_BUTTON_START)
	for i in 10:
		if page.picked == "menu":
			break
		await pad_menu("NavDown")
	await pad_menu("PadA")
	check(by_pad and on and app.mode == app.menu_mode, "pad Menu pauses, B goes on; Menu, down to \"%s\", A: the menu" % page.list.rows.back().text)


# ---------------------------------------------------------------- an AI network per car

func cars() -> void:
	var tid := str(opts.get("track", "rookie-oval"))
	var car := str(opts.get("car", "dune"))
	var cname: String = Cars.get_car(car).name
	var other := "kestrel" if car != "kestrel" else "thunder"
	var menu: MainMenu = app.ui.menu
	var lab: AiPage = menu.ai
	await pick(tid, car)
	await click(menu.top.tab_button("ai"))
	await frames(20)
	check(UiData.picked_car() == car and app.network.is_empty() and menu.page() == lab and lab.name_l.text == "%s AI" % cname and lab.text_l.text.contains("has no AI of its own yet") and
		lab.train_btn.text == "Train one" and not lab.watch_btn.visible and not lab.race_btn.visible and on_screen([lab.train_btn, lab.text_l]),
		"the %s has no AI: the AI lab says so and offers to train one, nothing to watch or race" % cname)
	await shot("cars_lab_none")
	await click(lab.train_btn)
	await frames(3)
	await frames(20)
	var form := menu.train
	if not check(menu.page() == form and form.name_l.text == "Train the %s" % cname and form.stamp.text == "Its first AI" and form.from_c.value == true and form.from_c.options[0].off and form.tracks() == [tid],
			"Train one (clicked): beginners for the %s, on the menu's track" % cname):
		return
	await shot("cars_train_form")
	await click(form.start_btn)
	await frames(10)
	var tm := app.train_mode
	if not check(tm != null and app.mode == tm and tm.get("session") != null, "START TRAINING (clicked): it trains"):
		return
	var s: Object = tm.get("session")
	var tr: Variant = s.get("trainer")
	var page: TrainRunPage = tm.get("page")
	var fleet: Node = tm.get("fleet")
	check(str(s.get("car")) == car and str(tr.get("cfg").get("car_id")) == car and str(fleet.get("car_id")) == car and page.stamp.text.contains(cname), "the crowd drives the %s, drawn as it" % cname)
	await click_option(page.speed_c, "max")
	await wait_until(func() -> bool: return float(s.get("last_saved")) > -INF and int(s.get("trainer").get("generation")) >= int(opts.get("gens", "3")), 300.0)
	await click_option(page.speed_c, "1")
	await frames(int(opts.get("train_frames", "150")))
	var saved: Variant = SaveData.load_network(car)
	check(saved is Dictionary and str((saved as Dictionary).get("car")) == car and SaveData.load_network("racer") == null,
		"training autosaved the %s's network (generation %s), with its car; the Racer has none" % [cname, str((saved as Dictionary).get("generation")) if saved is Dictionary else "-"])
	await shot("cars_train")
	await click(page.watch_btn)
	await frames(3)
	var m: Node = app.mode
	check(m != tm and m.get("driver") == "ai" and (m.get("car") as Car).spec == Cars.get_car(car).spec and (m.get("model") as CarModel).car_id == car,
		"Watch it: the AI drives the %s" % cname)
	await leave_race()
	await frames(3)
	tm = app.train_mode
	check(app.mode == tm and tm.get("session").get("trainer") == tr, "out of the race: back to the %s's session" % cname)
	await click((tm.get("page") as TrainRunPage).done_btn)
	await frames(10)
	# another car's training is a session of its own; the first one's AI stays as it is
	var gen := int((SaveData.load_network(car) as Dictionary).get("generation", 0))
	while UiData.picked_car() != other:
		await key(KEY_C)
	await frames(5)
	await click(lab.train_btn)
	await click(form.start_btn)
	await frames(10)
	tm = app.train_mode
	var s2: Object = tm.get("session")
	check(app.mode == tm and s2 != s and str(s2.get("car")) == other and s2.get("trainer") != tr and str(s2.get("trainer").get("cfg").get("car_id")) == other,
		"C to the %s, Train one, START: a training of its own" % Cars.get_car(other).name)
	await key(KEY_ESCAPE)
	await frames(5)
	while UiData.picked_car() != car:
		await key(KEY_C)
	await frames(10)
	check(app.mode == app.menu_mode and int((SaveData.load_network(car) as Dictionary).get("generation", 0)) == gen and not app.network.is_empty() and menu.page() == lab and lab.train_btn.text == "Train more" and
		str(lab.facts.rows[0].text) == "Generation" and on_screen([lab.train_btn, lab.watch_btn, lab.race_btn, lab.save_btn, lab.facts, lab.net_view]),
		"back in the AI lab: the %s's AI (generation %s), to watch or race" % [cname, lab.facts.rows[0].get("value")])
	if opts.has("net"):
		var err := app.load_network_file(str(opts.net))
		var trained := AiLink.network_car(app.network.get("meta", {}))
		check(err == "" and (trained == car) != app.message.visible, "net=%s loaded as the %s's network (trained with the %s%s)" % [
			str(opts.net).get_file(), cname, Cars.get_car(trained).name, ", a note says so" if app.message.visible else ""])
		if app.message.visible:
			await key(KEY_ENTER)
		await frames(10)
	await shot("cars_lab_ready")
	await click(lab.watch_btn)
	await frames(3)
	check(menu.page() == menu.race_page and RacePage.kind == "watch" and UiData.opponent() == UiData.MY_AI, "Watch it (clicked): the race page at Watch the AI, with your own")
	await click(menu.race_page.go_btn)
	await click(menu.car_page.go_btn)
	m = app.mode
	if check(m != app.menu_mode and m.get("driver") == "ai" and (m.get("car") as Car).spec == Cars.get_car(car).spec and (m.get("model") as CarModel).car_id == car,
			"Choose car, Watch (clicked): the %s's network drives the %s" % [cname, cname]):
		fast(true)
		await wait_until(func() -> bool: return (m.get("race") as RaceState).time > float(opts.get("watch_at", "12")), 120.0)
		fast(false)
		await frames(20)
		check((m.get("car") as Car).prog > 50.0 and race_name().ends_with(" · Watching your AI · %s" % cname), "it drives (%.0f samples): %s" % [(m.get("car") as Car).prog, race_name()])
		await shot("cars_watch")
		await leave_race()
	await click(menu.top.tab_button("ai"))
	await click(lab.race_btn)
	await frames(3)
	check(menu.page() == menu.race_page and RacePage.kind == "duel" and UiData.opponent() == UiData.MY_AI, "Race it (clicked): the race page at Duel, with your own")
	await click(menu.race_page.go_btn)
	await click(menu.car_page.go_btn)
	m = app.mode
	check(m != app.menu_mode and m.get("with_ghost") == true and (m.get("ghost_model") as CarModel).car_id == car and ((m.get("ghost") as Dictionary).car as Car).spec == Cars.get_car(car).spec,
		"the duel: the %s AI's car is a %s" % [cname, cname])
	await leave_race()
	await pick(tid, "racer")
	await click(menu.top.tab_button("ai"))
	await frames(3)
	check(app.network.is_empty() and lab.name_l.text == "Racer AI" and not lab.watch_btn.visible and lab.text_l.text.contains("has no AI of its own yet"), "the Racer still has none")


# ---------------------------------------------------------------- the menu

func menu_nav() -> void:
	var menu: MainMenu = app.ui.menu
	var page: TrackPage = menu.track_page
	var n := Tracks.ids().size()
	var top := menu.top
	check(n == 23 and menu.page() == page and page.strip.tiles.size() == n, "the menu opens with the tracks (%d)" % n)
	await key(KEY_1)
	check(menu.selected_track == 0, "1 picks track 1")
	await key(KEY_RIGHT)
	check(menu.selected_track == 1, "→ the next track")
	await key(KEY_S)
	check(menu.selected_track == 13, "S the track under it (14)")
	await key(KEY_UP)
	check(menu.selected_track == 1, "↑ back up")
	await key(KEY_EQUAL)
	check(menu.selected_track == 11, "= picks track 12")
	var reached := true
	for want in range(12, n):
		await key(KEY_RIGHT)
		reached = reached and menu.selected_track == want
	await key(KEY_RIGHT)
	check(reached and menu.selected_track == n - 1, "→ through tracks 13 to %d, and it stays on the last one" % n)
	# a held arrow key goes on, and stops when it is let go
	await key(KEY_1)
	_key_event(KEY_RIGHT, true, false)
	var went := await wait_until(func() -> bool: return menu.selected_track >= 4, 40.0) # (a slow frame counts as a short one)
	_key_event(KEY_RIGHT, false, false)
	await frames(3)
	var held_at := menu.selected_track
	await frames(20)
	check(went and menu.selected_track == held_at, "→ held goes on moving (to track %d) and stops when let go" % (held_at + 1))
	await key(KEY_1)
	await wait_until(func() -> bool: return not app.building_track(), 60.0)
	check(app.world.track == app.tracks[0], "the 3D track follows the pick (built on a thread)")
	check(on_screen(page.strip.tiles + [page.race_btn, page.tower, page.map_view, top.money_l, top.gear, menu.bar]), "%s: every tile, the button, the times, the money and the keys on screen" % root.get_visible_rect().size)
	await frames(40)
	await shot("menu_tracks")
	var car0 := UiData.picked_car()
	await key(KEY_C)
	var car1 := UiData.picked_car()
	await key(KEY_C, true)
	check(car1 != car0 and UiData.picked_car() == car0 and str(SaveData.get_setting("car")) == car0, "C: the next car (%s -> %s), Shift+C back; the pick is saved" % [car0, car1])
	await key(KEY_H)
	var listed: bool = menu.page() == menu.settings and menu.settings.part == "controls"
	await key(KEY_ESCAPE)
	check(listed and menu.page() == page and app.mode == app.menu_mode, "H opens the list of keys, Esc closes it")
	await key(KEY_O)
	var opened: bool = menu.page() == menu.settings
	await key(KEY_O)
	check(opened and menu.page() == page, "O opens the settings, O closes them")
	# the tabs: E and Q, then the mouse
	var seen := PackedStringArray([top.tab])
	for k in 5:
		await key(KEY_E)
		seen.append(top.tab)
	await key(KEY_Q)
	check(seen == PackedStringArray(["race", "garage", "cups", "records", "ai", "race"]) and top.tab == "ai", "E goes through the tabs (%s), Q back" % ", ".join(seen))
	for id: String in ["garage", "cups", "records", "ai"]:
		await click(top.tab_button(id))
		await frames(20)
		check(menu.page() == menu.pages[id] and on_screen([top.tab_button(id), top.money_l, menu.bar]), "the %s tab (clicked)" % id)
		await shot("menu_" + id)
	await click(top.gear)
	await frames(6)
	check(menu.page() == menu.settings, "the gear (clicked): the settings")
	await click(top.tab_button("race"))
	check(menu.page() == page, "the RACE tab: the tracks")
	# the way to a race with the mouse, and back
	await click(page.strip.tiles[4])
	check(menu.selected_track == 4 and menu.page() == page, "a click on a track picks it")
	await click(page.strip.tiles[4])
	await frames(10)
	var rp: RacePage = menu.race_page
	check(menu.page() == rp and on_screen(rp.cards.cards + [rp.go_btn]), "a click on the picked one goes on to the kinds of race")
	await click_kind("grid", "pro")
	check(RacePage.kind == "grid" and UiData.opponent() == "pro" and menu.page() == rp, "a click on Grid race, a click on Pro")
	await frames(10)
	await shot("menu_races")
	await click(rp.go_btn)
	await frames(30)
	var cp: CarPage = menu.car_page
	check(menu.page() == cp and cp.stamp.text.ends_with(" · Pro grid") and on_screen(cp.strip.tiles + [cp.go_btn, cp.garage_btn, cp.setup]), "Choose car: the cars (\"%s\")" % cp.stamp.text)
	await click(cp.strip.tiles[UiData.car_ids().find(car1)])
	check(UiData.picked_car() == car1 and app.mode == app.menu_mode, "a click on a car picks it")
	await frames(10)
	await shot("menu_cars")
	await key(KEY_ESCAPE)
	var back1: bool = menu.page() == rp
	await key(KEY_BACKSPACE)
	check(back1 and menu.page() == page and UiData.picked_car() == car1, "Esc, Backspace: back to the kinds, back to the tracks; the picks stay")
	# the gamepad (MenuInput codes, as its poll makes them)
	await key(KEY_1)
	menu.select_car(car0)
	await pad_menu("NavRight")
	check(menu.selected_track == 1, "pad right: the next track")
	await pad_menu("PadY")
	check(UiData.picked_car() == car1, "pad Y: the next car")
	menu.select_car(car0)
	await pad_menu("PadRB")
	var g1 := top.tab
	await pad_menu("PadX")
	var looks := menu.garage.view
	await pad_menu("PadX")
	await pad_menu("PadLB")
	check(g1 == "garage" and looks == "looks" and menu.garage.view == "parts" and menu.page() == page, "pad RB: the garage, X: its looks and back, LB: the tracks")
	await pad_menu("PadBack")
	var keys_shown: bool = menu.page() == menu.settings and menu.settings.part == "controls"
	await pad_menu("PadB")
	await pad_menu("PadStart")
	var sets: bool = menu.page() == menu.settings
	await pad_menu("PadB")
	check(keys_shown and sets and menu.page() == page, "pad View: the list of keys, Menu: the settings, B closes them")
	await pad_menu("PadA")
	var a1: bool = menu.page() == rp
	await pad_menu("NavLeft")
	await pad_menu("NavLeft")
	await pad_menu("NavLeft")
	var trial := RacePage.kind
	await pad_menu("PadA")
	check(a1 and trial == "trial" and menu.page() == cp and app.mode == app.menu_mode, "pad A: the kinds, left to Time trial, A: the cars; nothing started yet")
	await pad_menu("NavRight")
	check(UiData.picked_car() == car1, "pad right there: the next car")
	await pad_menu("PadB")
	await pad_menu("PadB")
	check(menu.page() == page, "pad B, B: back to the tracks")
	await pad_menu("PadA")
	await pad_menu("PadA")
	await pad_menu("PadA")
	await frames(3)
	check(app.mode != app.menu_mode and app.mode.get("driver") == "human" and not menu.visible, "pad A, A, A: the time trial starts")
	await leave_race()
	check(app.mode == app.menu_mode and menu.page() == page, "out of it: back to the tracks")


# ---------------------------------------------------------------- settings

func settings_set() -> void:
	var menu: MainMenu = app.ui.menu
	var st: SettingsPage = menu.settings
	await key(KEY_O)
	check(menu.page() == st and st.part == "display", "O opens the settings, at Display")
	await key(KEY_RIGHT) # into the rows: Fullscreen
	await key(KEY_DOWN)
	await key(KEY_RIGHT) # Graphics High -> Medium
	await key(KEY_RIGHT) # -> Low
	await key(KEY_DOWN)
	await key(KEY_ENTER) # Vertical sync On -> Off
	await key(KEY_DOWN)
	await key(KEY_RIGHT) # Interface size Full -> 90 %
	await key(KEY_RIGHT) # -> 80 %
	await key(KEY_DOWN)
	await key(KEY_RIGHT) # Mud and snow on the screen On -> Off
	await frames(3)
	await shot("settings_display")
	await key(KEY_ESCAPE) # (back to the list)
	await key(KEY_DOWN) # Sound
	await key(KEY_RIGHT)
	await key(KEY_DOWN) # Music 70 % -> 60 %
	await key(KEY_LEFT)
	for i in 3:
		await key(KEY_DOWN)
	await key(KEY_RIGHT) # Quiet in the background On -> Off
	await frames(3)
	await shot("settings_sound")
	await key(KEY_ESCAPE)
	await key(KEY_DOWN)
	await frames(3)
	await shot("settings_controls")
	await key(KEY_DOWN) # Game
	await key(KEY_RIGHT)
	await key(KEY_RIGHT) # Camera Behind the car -> Bonnet
	await key(KEY_DOWN)
	await key(KEY_RIGHT) # Race your best run On -> Off
	await frames(3)
	await shot("settings_game")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(menu.page() == menu.track_page, "Esc: the list, Esc: back to the tracks")
	await key(KEY_C) # next car
	await frames(3)
	check(UiData.get_setting("quality") == "low" and app.world.quality == "low" and not app.world.auto_quality, "graphics Low applied (pinned)")
	check(UiData.get_setting("vsync") == false and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED, "vertical sync off applied")
	check(is_equal_approx(float(UiData.get_setting("ui_scale")), 0.8) and is_equal_approx(app.ui.ui_scale, 0.8), "interface at 80 % applied")
	check(UiData.get_setting("ghost") == false, "best run ghost off")
	check(UiData.get_setting("view") == "bonnet", "the camera on the bonnet")
	check(UiData.get_setting("grime") == false and not ScreenGrime.enabled, "mud and snow on the screen off applied")
	check(is_equal_approx(float(UiData.get_setting("vol_music")), 0.6) and UiData.get_setting("mute_unfocused") == false
		and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), GameAudio.volume_db(0.6)),
		"music 60%% (the Music bus at %.1f dB), mute in the background off" % AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")))
	print("PICKED ", UiData.picked_car())


func settings_check() -> void:
	await frames(5)
	check(UiData.get_setting("quality") == "low" and app.world.quality == "low" and not app.world.auto_quality, "after a restart: quality Low")
	check(UiData.get_setting("vsync") == false and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED, "after a restart: vsync off")
	check(is_equal_approx(app.ui.ui_scale, 0.8), "after a restart: interface 80%")
	await key(KEY_ENTER)
	await key(KEY_1)
	var rp: RacePage = app.ui.menu.race_page
	check(UiData.get_setting("ghost") == false and app.ui.menu.page() == rp and rp.ghost_c.is_visible_in_tree() and rp.ghost_c.value == false, "after a restart: ghost off (on the race page too)")
	await key(KEY_ESCAPE)
	check(UiData.picked_car() == Cars.ids()[1], "after a restart: the picked car (%s)" % UiData.picked_car())
	check(UiData.get_setting("grime") == false and not ScreenGrime.enabled, "after a restart: screen dirt and snow off")
	check(UiData.get_setting("view") == "bonnet", "after a restart: the camera on the bonnet")
	check(is_equal_approx(float(UiData.get_setting("vol_music")), 0.6) and UiData.get_setting("mute_unfocused") == false
		and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), GameAudio.volume_db(0.6)),
		"after a restart: music 60% on the Music bus, mute in the background off")
	# put them back (and check the file holds them)
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveData.path))
	check(raw.settings.quality == "low" and raw.settings.vsync == false and raw.settings.ghost == false and raw.settings.grime == false
		and is_equal_approx(float(raw.settings.vol_music), 0.6) and raw.settings.mute_unfocused == false,
		"the save file holds the settings")


# ---------------------------------------------------------------- screenshots

func shots() -> void:
	var size := DisplayServer.window_get_size() # (the window's pixels, not the 2D stretch size)
	var tag := "%dx%d" % [size.x, size.y]
	var tid := str(opts.get("track", "night-highway"))
	if opts.has("net"): # (net=<file>: training goes on from it)
		check(app.load_network_file(str(opts.net)) == "", "network loaded for the shots")
	await pick(tid, "racer")
	await frames(30)
	await shot("menu_" + tag)
	await start_race()
	var m: Node = app.mode
	var run: Dictionary = Medals.medal_times(Tracks.build(tid), "racer").get("run", {"aLat": 24.0, "lookK": 1.0})
	autopilot(float(run.aLat), float(run.lookK), false) # (no nitro yet: the banked points fill the tank for the shot)
	fast(true)
	var at := float(opts.get("at", "50"))
	await wait_until(func() -> bool: return (m.get("race") as RaceState).time > at, 600.0)
	fast(false)
	# nitro: hold it for the shot
	var c: Car = m.get("car")
	app.input.feed = func(_s: float) -> void:
		var cc: Car.Controls = _pilot.drive(m.get("car"))
		app.input.pad_steer = cc.steer
		app.input.pad_throttle = 1.0
		app.input.pad_brake = 0.0
		app.input.held["nitro"] = true
	await wait_until(func() -> bool: return c.boosting, 30.0)
	await frames(8)
	check(c.boosting, "nitro burning for the shot (tank %.0f%%)" % (c.nitro * 100.0))
	await shot("drive_" + tag)
	autopilot(float(run.aLat), float(run.lookK))
	fast(true)
	await wait_until(func() -> bool: return m.get("phase") == "finished", 900.0)
	fast(false)
	stop_autopilot()
	var up := await results_up()
	await frames(10)
	check(up, "the results are up")
	await shot("finish_" + tag)
	await key(KEY_ESCAPE)
	await frames(30)
	await shot("menu_after_" + tag)
	# (v6.26.0) the run's laps and sectors are the track's records now: R shows them
	await key(KEY_R)
	await frames(20)
	var menu: MainMenu = app.ui.menu
	var rec: RecordsPage = menu.records
	var n_laps: int = Tracks.build(tid).laps if Tracks.build(tid).closed else 1
	var heads := rec.towers.map(func(x: UiTower) -> String: return str(x.rows[0].text))
	var filled := rec.towers.map(func(x: UiTower) -> int: return x.rows.filter(func(r: Dictionary) -> bool: return r.has("tag") and str(r.text) != "").size())
	check(menu.page() == rec and rec.name_l.text == Tracks.build(tid).name and heads == ["Fastest laps", "Sector 1", "Sector 2", "Sector 3"] and filled == [n_laps, n_laps, n_laps, n_laps] and
		str(rec.towers[0].rows[1].text) == "Racer" and str(rec.ideal.rows[0].value) != "—",
		"R opens this track's records: %s places taken; your best sectors together %s" % [filled, rec.ideal.rows[0].value])
	await shot("records_" + tag)
	await key(KEY_ESCAPE)
	await frames(10)
	check(menu.page() == menu.track_page, "Esc closes the records")
	if str(opts.get("train", "1")) == "1":
		await train_shot(tag)


## An AI's training for the screenshots: its settings, then a new session on the menu's track, trained at Max
## for train_seconds (nothing of the 3D view is drawn meanwhile), then 1× for a moment so the cars are drawn.
func train_shot(tag: String) -> void:
	await pick(str(opts.get("train_track", "lighthouse-bay")), str(opts.get("train_car", "racer")))
	await click(app.ui.menu.top.tab_button("ai"))
	await click(app.ui.menu.ai.train_btn)
	await frames(20)
	var form: TrainPage = app.ui.menu.train
	check(app.ui.menu.page() == form and on_screen([form.start_btn, form.panel, form.band]), "the AI lab opens how it trains")
	await shot("train_form_" + tag)
	await click(form.start_btn)
	await frames(10)
	var tm := app.train_mode
	if not check(tm != null and app.mode == tm, "START TRAINING: it trains"):
		return
	var page: TrainRunPage = tm.get("page")
	await click_option(page.speed_c, "max")
	var t_end := Time.get_ticks_msec() + int(float(opts.get("train_seconds", "40")) * 1000.0)
	await wait_until(func() -> bool: return Time.get_ticks_msec() > t_end, 600.0)
	await click_option(page.speed_c, "1")
	await frames(int(opts.get("train_frames", "90")))
	var tr: Variant = tm.get("session").get("trainer")
	check(tr != null and int(tr.get("generation")) > 0 and not app.get_viewport().disable_3d,
		"training for the shot: generation %s, the 3D view drawn" % (str(tr.get("generation")) if tr != null else "-"))
	await shot("train_" + tag)


# ---------------------------------------------------------------- road surfaces

func surfaces() -> void:
	var stamp: UiStamp = app.ui.menu.track_page.stamp
	var stages := str(opts.get("stages", "1"))
	if stages in ["0", "1"]:
		for want: Array in [["rookie-oval", "Asphalt"], ["mountain-pass", "Asphalt, dirt, packed snow"], ["ramp-rally", "Asphalt, dirt"]]:
			await pick(want[0], "dune")
			await frames(4)
			check(stamp.text.ends_with(" · " + want[1]), "the tracks page names the surfaces of %s: \"%s\"" % [want[0], stamp.text])
		await frames(20)
		await shot("surfaces_menu")
		await _surface_drive("ramp-rally", "dune", "dirt", true)
		await _surface_drive("hairpin-valley", "racer", "snow", false)
	# v6.23: the rally stages' surfaces with the Racer, made to slide with the handbrake where it
	# has not slid by itself 120-600 m into the surface; stages=0 leaves them out, stages=only runs only them (with gfx=high the whole
	# scenario takes over 15 minutes in software rendering)
	if stages != "0":
		for want: Array in [["pine-ridge", "Asphalt, gravel"], ["dune-sea", "Asphalt, gravel, sand"], ["frozen-lake", "Asphalt, packed snow, ice"], ["monsoon-trail", "Asphalt, gravel, mud"]]:
			await pick(want[0], "dune")
			await frames(4)
			check(stamp.text.ends_with(" · " + want[1]), "the tracks page names the surfaces of %s: \"%s\"" % [want[0], stamp.text])
		for d: Array in [["pine-ridge", "gravel", 60], ["dune-sea", "sand", 300], ["frozen-lake", "ice", 100], ["monsoon-trail", "mud", 100]]: # (it slides by itself 550 m into the sand)
			if stages in ["1", "only", d[0]]:
				await _surface_drive(d[0], "racer", d[1], false, d[2], true)


## Drive (medal autopilot) to the first stretch of `sid` on track `tid` with car `cid`: the tyres
## throw up nothing on asphalt; on the surface they throw up its dust (or snow), leave marks of its
## colour, and mud (or snow) splashes the screen, outside its middle (v6.10, in place of the
## camera's rumble). transition: a shot just before the border too, and the screen clean again on
## the asphalt after the stretch.
func _surface_drive(tid: String, cid: String, sid: String, transition: bool, reach: int = 160, flick: bool = false) -> void:
	var tag := "%s / %s" % [tid, cid]
	await pick(tid, cid)
	await start_race()
	var m: Node = app.mode
	var track: BuiltTrack = m.get("track")
	var si := Surfaces.index_of(sid)
	var first := -1
	for i in track.count:
		if track.surface[i] == si:
			first = i
			break
	if not check(first > 0, "%s: the track has %s (from sample %d)" % [tag, sid, first]):
		return
	var last := first
	while last + 1 < track.count and track.surface[last + 1] == si:
		last += 1
	var run: Dictionary = Medals.medal_times(track, cid).get("run", {"aLat": 20.0, "lookK": 1.0})
	autopilot(float(run.aLat), float(run.lookK))
	var c: Car = m.get("car")
	var model: CarModel = m.get("model")
	var cam: ChaseCamera = m.get("camera")
	fast(true)
	await wait_until(func() -> bool: return c.idx >= first - 70, 300.0)
	fast(false) # (the last stretch at normal speed: a fast frame could jump the border)
	await wait_until(func() -> bool: return c.idx >= first - 8, 300.0)
	# (v6.23) what the surface throws up (dust puffs or clumps of snow / mud), its slot in the road's
	# look (the tyre marks' colour) and what lands on the screen (mud for "dust" surfaces, else snow)
	var puffs: bool = Surfaces.throw_of(si) == "puffs"
	var muddy: bool = String(Surfaces.def(si).dust) == "dust"
	var what: String = "dust" if puffs else ("mud" if muddy else "snow")
	var pool: CarEffects.Spray = model.dust if puffs else model.spray
	# (v6.23: only where asphalt comes before the stretch; Frozen Lake's ice follows packed snow)
	if track.surface[maxi(0, first - 8)] == Surfaces.ASPHALT:
		check(pool == null or pool.alive == 0, "%s: on asphalt (sample %d) the tyres throw up no %s" % [tag, c.idx, what])
	if transition:
		await shot("surfaces_transition")
	# into the stretch, then a moment sliding on it (or the last of it)
	await wait_until(func() -> bool: return c.idx >= first + 30 and c.idx < last - 10, 60.0)
	# (reach: how far into the stretch to wait for a slide, in samples of 2 m)
	await wait_until(func() -> bool: return c.slip > 0.35 or c.idx >= mini(last - 10, first + reach), 40.0 if reach <= 160 else 240.0)
	# (slower from here: at 40 m/s a software-rendered frame can cover more than the 3 m a tyre mark's piece may
	# be long, so none would be laid)
	Engine.time_scale = 0.25
	var flicked: bool = flick and c.slip <= 0.35
	if flicked:
		# (v6.23) the medal autopilot does not slide early on the stages (it plans inside the grip):
		# a pull of the handbrake with some steering makes the car slide, as a player would
		var feed: Callable = app.input.feed
		app.input.feed = func(_speed: float) -> void:
			app.input.pad_steer = 0.7
			app.input.pad_throttle = 0.6
			app.input.pad_brake = 0.0
			app.input.held["handbrake"] = true
		await game_seconds(0.6) # (game time: in software rendering a frame can take a second)
		app.input.held.erase("handbrake")
		app.input.feed = feed
	# the most puffs alive over 12 frames, against 8 at full emission scaled by the graphics quality's
	# share (CarEffects.spark_share: low emits 30 %, about 8 puffs alive here with random lives, so one
	# frame's count against 8 was a coin flip; v6.9.0)
	var most := 0
	for k in 12:
		await frames(1)
		pool = model.dust if puffs else model.spray
		most = maxi(most, pool.alive if pool != null else 0)
	Engine.time_scale = 1.0
	var need: int = maxi(3, ceili(8.0 * CarEffects.spark_share))
	var slot := model.skids.newest_tint.x if Surfaces.slots(track)[0] == si else model.skids.newest_tint.y
	check(pool != null and most >= need and pool.node.visible, "%s: on the %s (sample %d, %.0f km/h, slip %.2f) the tyres throw up %s: up to %d puffs alive over 12 frames (at least %d at this quality's %d %% emission; pool %d)" % [
		tag, sid, c.idx, c.speed * 3.6, c.slip, what, most, need, roundi(CarEffects.spark_share * 100.0), pool.max if pool != null else 0])
	check(model.skids.used > 0 and slot > 0.9, "%s: the newest tyre mark has the %s's colour (weight %.2f)" % [tag, sid, slot])
	var g: ScreenGrime = m.get("grime")
	var kind := 0 if muddy else 1
	var messy: bool = float(Surfaces.def(si).get("grime", 1.0)) >= 0.8
	var splats := 0
	var inside := 0
	if g != null:
		for b: ScreenGrime.Blob in g.blobs():
			splats += 1 if b.kind == kind else 0
			inside += 1 if g.keep_metric(b.pos, g.reach(b)) < 0.999 else 0
	var layer := 0.0
	if g != null:
		layer = g.film if muddy else g.frost
	# (gravel, sand and ice dirty the screen far less than dirt, mud and snow: there only "none in the middle")
	check(g != null and g.visible and (splats >= 3 and layer > 0.1 or not messy) and inside == 0,
		"%s: %s on the screen: %d splats, %s %.2f, none in the middle%s" % [tag, "mud" if muddy else "snow", splats, "film" if muddy else "frost", layer, "" if messy else " (a light surface: %.0f %% of the mess)" % (float(Surfaces.def(si).grime) * 100.0)])
	# (a shake now can only be a wall's)
	# (not after a handbrake slide: it can end on a bank or over a crest, and a landing shakes too)
	if not flicked:
		check(cam.shake == 0.0 or cam.trauma > 0.0 or cam.rumble > 0.01, "%s: the camera does not rumble on the %s (shake %.3f)" % [tag, sid, cam.shake])
	await shot("surfaces_" + sid)
	if transition and g != null:
		# past the stretch: the screen clears on the asphalt
		fast(true)
		await wait_until(func() -> bool: return c.idx > last + 12, 300.0)
		fast(false)
		var t0 := Time.get_ticks_msec()
		await wait_until(func() -> bool: return g.count() == 0 and g.film < 0.2, 120.0) # (real time: slow frames run the overlay slower)
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		check(g.count() == 0 and g.film < 0.2 and track.surface[c.idx] == Surfaces.ASPHALT,
			"%s: back on asphalt the mud is gone (after %.1f s of real time at this frame rate; film %.2f)" % [tag, secs, g.film])
		await shot("surfaces_after")
	stop_autopilot()
	await leave_race()
	await frames(4)


# ---------------------------------------------------------------- performance

## Script time of a race frame, measured in the game while it races (Drive with the autopilot,
## real time): two marker nodes, processed first and last of every frame, time everything the
## frame's _process callbacks do (the input poll, the mode's physics steps, the car model,
## camera, HUD, world), without the drawing; the play mode times its physics steps itself and
## the autopilot (test input, not part of the game) is timed and taken out.
## (Performance.TIME_PROCESS is no use here: it includes the wait for the renderer.)
class Stamp extends Node:
	var t := 0
	func _process(_d: float) -> void:
		t = Time.get_ticks_usec()


func perf() -> void:
	var tid := str(opts.get("track", "night-highway"))
	var with_ai := opts.has("net") # (net=<file>: a duel, the AI network stepping too)
	if with_ai:
		check(app.load_network_file(str(opts.net)) == "", "network loaded for a duel")
	await pick(tid, str(opts.get("car", "racer")))
	if with_ai:
		app.play("human", true)
		await frames(2)
	else:
		await start_race()
	var m: Node = app.mode
	autopilot(24.0, 1.3)
	var pilot_feed: Callable = app.input.feed
	var pilot_usec := [0]
	app.input.feed = func(sp: float) -> void:
		var t0 := Time.get_ticks_usec()
		pilot_feed.call(sp)
		pilot_usec[0] += Time.get_ticks_usec() - t0
	var first := Stamp.new()
	first.process_priority = -1000000
	var last := Stamp.new()
	last.process_priority = 1000000
	root.add_child(first)
	root.add_child(last)
	await wait_until(func() -> bool: return m.get("phase") == "race", 30.0)
	await frames(30) # (past the start)
	RenderingServer.render_loop_enabled = str(opts.get("drawn", "1")) != "0"
	var steps0: int = m.get("steps_run")
	var usec0: int = m.get("step_usec")
	var ca: CarAudio = m.get("car_audio") # (v6.12: the car's sound, part of the frame's script time)
	var au0 := ca.usec if ca != null else 0
	var au_n0 := ca.updates if ca != null else 0
	var au_s0 := ca.samples if ca != null else 0
	var pilot0: int = pilot_usec[0]
	var per_frame := PackedFloat64Array()
	var t_end := Time.get_ticks_msec() + int(float(opts.get("seconds", "20")) * 1000.0)
	var t_prev := Time.get_ticks_usec()
	var wall := 0.0
	await process_frame
	while Time.get_ticks_msec() < t_end:
		await process_frame
		# (the stamps of the frame just processed: this coroutine resumes before the next one)
		per_frame.append((last.t - first.t) / 1000.0)
		var t_now := Time.get_ticks_usec()
		wall += (t_now - t_prev) / 1000.0
		t_prev = t_now
	var n := per_frame.size()
	var steps: int = int(m.get("steps_run")) - steps0
	var pilot_ms: float = (pilot_usec[0] - pilot0) / 1000.0
	var step_ms: float = ((int(m.get("step_usec")) - usec0) / 1000.0 - pilot_ms) / maxf(1, steps)
	var total := 0.0
	for v in per_frame:
		total += v
	var sorted := per_frame.duplicate()
	sorted.sort()
	var frame_ms: float = (total - pilot_ms) / maxf(1, n)
	var other_ms: float = frame_ms - step_ms * steps / maxf(1, n)
	# (v6.12) the car's sound renders the engine for the time a frame took (up to CarAudio.LEAD_MAX), so
	# on these slow frames it costs several times what it does at 60 fps: take it out of the rest and
	# add back its cost for 1/60 s of engine (400 samples)
	var au_here := 0.0
	var au_60 := 0.0
	var au_per := 0.0
	var au_us := 0.0
	if ca != null:
		var au_frames := maxf(1, ca.updates - au_n0)
		au_here = (ca.usec - au0) / 1000.0 / au_frames
		au_per = float(ca.samples - au_s0) / au_frames
		au_us = (ca.usec - au0) / maxf(1, ca.samples - au_s0)
		au_60 = au_here * 400.0 / maxf(1.0, au_per)
	other_ms -= au_here
	print("PERF %s%s: %d frames, %d physics steps (%.1f per frame, the frames are slow here)" % [
		tid, " + AI ghost" if with_ai else "", n, steps, float(steps) / maxf(1, n)])
	print("PERF script time per frame (all _process, autopilot taken out): avg %.2f ms (raw median %.2f, p95 %.2f)" % [
		frame_ms, sorted[n / 2], sorted[int(n * 0.95)]])
	print("PERF   physics step %.3f ms each; the rest of a frame (model, camera, HUD, world, input) %.2f ms" % [step_ms, other_ms])
	if ca != null:
		print("PERF   sound (audio/car_audio.gd: the engine synthesized at %d Hz, events, loops) %.3f ms per frame here (%.0f engine samples a frame); %.2f µs a sample: %.2f ms a frame at 60 fps (400 samples)" % [
			int(CarAudio.ENGINE_RATE), au_here, au_per, au_us, au_60])
	print("PERF   at 60 fps (1 step a frame, the sound for 1/60 s): %.2f ms of 16.7; worst catch-up frame (6 steps): %.2f ms" % [
		other_ms + step_ms + au_60, other_ms + 6.0 * step_ms + au_60])
	print("PERF   autopilot (test input) %.3f ms per step; wall clock %.1f ms per frame incl. drawing (llvmpipe)" % [
		pilot_ms / maxf(1, steps), wall / maxf(1, n)])
	check(steps > 0 and other_ms + step_ms + au_60 < 16.0, "a race frame's script time fits in 16 ms")
	first.queue_free()
	last.queue_free()
	stop_autopilot()


# ---------------------------------------------------------------- Race the field (v6.13.0)

## (v8.2) Off the road and back, on each of opts.tracks.
func offroad_run() -> void:
	var first := true
	for tid: String in str(opts.get("tracks", "pine-ridge,dune-sea,hairpin-valley,summit-rush")).split(","):
		await _offroad_on(tid, first)
		first = false


## Steers the race's car to the heading `yaw.call()` at full throttle.
func _head_for(car: Car, yaw: Callable, throttle: float = 1.0) -> void:
	app.input.feed = func(_speed: float) -> void:
		app.input.held.erase("nitro")
		app.input.pad_steer = clampf(wrapf(float(yaw.call()) - car.yaw, -PI, PI) * 3.0, -1.0, 1.0)
		app.input.pad_throttle = throttle
		app.input.pad_brake = 0.0


## A picture in a run where nothing else is drawn (open land with its trees takes long here).
func _picture(name: String) -> void:
	_drawn(true)
	await frames(3)
	await shot(name)
	_drawn(false)


## (The software Vulkan here goes on working on a visible world with the drawing loop off: the world is hidden too.)
func _drawn(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	app.world.visible = on


## Whether a car can leave the road at sample i towards `side` and drive on straight past the limit.
func _way_out(tr: BuiltTrack, i: int, side: float) -> bool:
	for k in range(0, 50, 5):
		var j := tr.wrap(i + k)
		if tr.runoff[2 * j + (0 if side > 0.0 else 1)] < 35.0 or tr.fenced[j] != 0:
			return false
	if absf(wrapf(tr.heading(tr.wrap(i + 30)) - tr.heading(i), -PI, PI)) > 0.25:
		return false
	var yaw := tr.heading(i) + side * 0.6
	for ahead: float in [8.0, 16.0]: # (m: at speed it takes a while to turn, so it leaves the road about that much further on)
		var j := tr.wrap(i + roundi(ahead / tr.seg_len))
		var x: float = tr.px[j]
		var z: float = tr.pz[j]
		if Collision.collide_solids(tr.land, x, z, x + sin(yaw) * 130.0, z + cos(yaw) * 130.0, 4.0, INF, Collision.Contact.new()):
			return false
	return true


func _offroad_on(tid: String, to_the_end: bool) -> void:
	var track := Tracks.build(tid)
	var run: Dictionary = Medals.medal_times(track, "racer").get("run", {"aLat": 18.0, "lookK": 1.3})
	await pick(tid, str(opts.get("cars", "racer")))
	await start_race()
	var m: Node = app.mode
	if not check(m != app.menu_mode and track.open_edges and track.land != null, "%s: a track with open land beside the road" % tid):
		return
	_drawn(false)
	await wait_until(func() -> bool: return m.get("phase") == "race", 60.0)
	var car: Car = m.get("car")
	var race: RaceState = m.get("race")
	var hud: RaceHud = app.ui.hud
	autopilot(float(run.aLat), float(run.lookK))
	# to a place with a clear way out: room beside the road, no barrier, no tree on the line (yaw) it takes
	var side := [0.0, 0.0]
	await wait_until(func() -> bool:
		if race.time < float(opts.get("at", "7")) or car.speed < 22.0 or not car.grounded or absf(car.lat) > 3.0:
			return false
		for s: float in [1.0, -1.0]:
			if _way_out(track, car.idx, s):
				side[0] = s
				side[1] = track.heading(car.idx) + s * 0.6
				return true
		return false, 200.0)
	if not check(side[0] != 0.0, "%s: a clear way out into the land" % tid):
		return
	await _picture("offroad_%s_road" % tid)
	var pen0 := race.penalty
	var backs0 := car.put_backs
	check(hud.clock.lines[3] == UiFormat.penalty(pen0), "%s: on the road the clock says \"%s\"" % [tid, hud.clock.lines[3]])
	var v0 := car.speed
	_head_for(car, func() -> float: return side[1])
	var seen := [0.0, false, 0.0] # farthest out, the red seconds shown running, the fastest out there
	var out := func() -> float: return absf(car.lat) - track.hw[car.idx]
	await wait_until(func() -> bool:
		seen[0] = maxf(seen[0], out.call())
		return race.penalty > pen0 + 0.45 or car.put_backs > backs0, 60.0)
	seen[1] = hud.clock.lines[3] == UiFormat.penalty(race.penalty) and hud.clock.lines[3] != ""
	await _picture("offroad_%s_out" % tid)
	var far := [false]
	await wait_until(func() -> bool:
		seen[0] = maxf(seen[0], out.call())
		seen[2] = maxf(seen[2], car.speed)
		far[0] = out.call() > 25.0
		return far[0] or car.put_backs > backs0, 60.0)
	if far[0]:
		await _picture("offroad_%s_far" % tid)
	var pen := race.penalty
	check(seen[1] and pen > pen0 + 0.4, "%s: off the road at %d km/h: \"%s\" beside the time" % [tid, roundi(v0 * 3.6), hud.clock.lines[3]])
	# on and on outwards: the limit puts it back
	await wait_until(func() -> bool:
		seen[0] = maxf(seen[0], out.call())
		return car.put_backs > backs0, 60.0)
	var t0 := race.time
	autopilot(float(run.aLat), float(run.lookK)) # (at once: pointed outwards still it would be off the road again)
	await _picture("offroad_%s_back" % tid)
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	check(car.put_backs == backs0 + 1 and seen[0] > 30.0 and absf(car.lat) < track.hw[car.idx] and car.speed < 15.0 and cam.global_position.distance_to(Vector3(car.x, car.y, car.z)) < 14.0,
		"%s: put back on the road from %.0f m beside it (%.1f m from the middle, %d km/h, the camera %.1f m from the car)" % [
			tid, seen[0], absf(car.lat), roundi(car.speed * 3.6), cam.global_position.distance_to(Vector3(car.x, car.y, car.z))])
	pen = race.penalty
	await wait_until(func() -> bool: return race.time > t0 + 6.0 and car.speed > 20.0, 90.0)
	await _picture("offroad_%s_after" % tid)
	check(race.penalty == pen and hud.clock.lines[3] == UiFormat.penalty(pen), "%s: on the road again the clock keeps \"%s\"" % [tid, hud.clock.lines[3]])
	check(on_screen([hud.tower, hud.clock, hud.minimap, hud.speedo]), "the race display: every part on the screen")
	await _barrier_end(tid, track, car)
	if to_the_end:
		autopilot(float(run.aLat), float(run.lookK))
		fast(true)
		_drawn(false)
		var done := await wait_until(func() -> bool: return m.get("phase") == "finished", 600.0)
		fast(false)
		_drawn(false)
		stop_autopilot()
		var up := await results_up()
		check(done and up and is_finite(race.finish_time) and results_text().contains(UiFormat.penalty(race.penalty)) and results_text().contains("for being off the road"),
			"finished %s; the results: %s" % [RaceState.format_time(race.finish_time), results_text().left(400)])
		await _picture("offroad_results")
	stop_autopilot()
	await leave_race()
	await frames(10)


## (v8.4) The real circuits: over the kerb and through the run-off to the barrier, back by Enter, on to the end.
func runoff_run() -> void:
	for tid: String in str(opts.get("tracks", "silverstone,spielberg,le-mans")).split(","):
		var track := Tracks.build(tid)
		var run: Dictionary = Medals.medal_times(track, "racer").get("run", {"aLat": 18.0, "lookK": 1.3})
		await pick(tid, str(opts.get("cars", "racer")))
		await start_race()
		var m: Node = app.mode
		if not check(m != app.menu_mode and track.edges != null and track.open_edges, "%s: a circuit with run-off beside the road" % tid):
			return
		_drawn(false)
		await wait_until(func() -> bool: return m.get("phase") == "race", 60.0)
		var car: Car = m.get("car")
		var race: RaceState = m.get("race")
		var hud: RaceHud = app.ui.hud
		autopilot(float(run.aLat), float(run.lookK))
		# to a place whose barrier stands 12 to 45 m off the road for the next 60 m
		var side := [0.0, 0.0]
		await wait_until(func() -> bool:
			if race.time < float(opts.get("at", "7")) or race.splits.size() < 1 or car.speed < 22.0 or absf(car.lat) > 3.0:
				return false
			for s: float in [1.0, -1.0]:
				var ok := true
				for k in range(0, 60, 4):
					var w: float = track.wall_at[2 * track.wrap(car.idx + k) + (0 if s > 0.0 else 1)]
					ok = ok and w > 12.0 and w < 45.0
				if ok:
					side[0] = s
					side[1] = track.heading(car.idx) + s * 0.6
					return true
			return false, 200.0)
		if not check(side[0] != 0.0, "%s: a place with run-off and a barrier behind it" % tid):
			return
		var pen0 := race.penalty
		var hits := car.wall_hits
		var backs := car.put_backs
		_head_for(car, func() -> float: return side[1])
		var seen := [0.0, {}]
		var look := func() -> void:
			seen[0] = maxf(seen[0], absf(car.lat) - track.hw[car.idx])
			seen[1][track.edges.at(track, car.idx, car.lat)] = true
		await wait_until(func() -> bool:
			look.call()
			return race.penalty > pen0 + 0.45 or car.put_backs > backs, 60.0)
		check(hud.clock.lines[3] == UiFormat.penalty(race.penalty) and hud.clock.lines[3] != "", "%s: beyond the kerb: \"%s\" beside the time" % [tid, hud.clock.lines[3]])
		await _picture("runoff_%s_out" % tid)
		await wait_until(func() -> bool:
			look.call()
			return car.wall_hits > hits or car.put_backs > backs, 60.0)
		await _picture("runoff_%s_barrier" % tid)
		check(car.wall_hits > hits and car.put_backs == backs and seen[0] > 8.0 and (seen[1] as Dictionary).size() > 1, "%s: the barrier stops it %.0f m beside the road, over %d kinds of ground" % [tid, seen[0], (seen[1] as Dictionary).size()])
		stop_autopilot()
		await key(KEY_ENTER)
		var pen := race.penalty
		check(absf(car.lat) < track.hw[car.idx] and hud.clock.lines[3] == UiFormat.penalty(pen) and pen > pen0, "%s: Enter: back on the road at the checkpoint, the clock keeps \"%s\"" % [tid, hud.clock.lines[3]])
		autopilot(float(run.aLat), float(run.lookK))
		fast(true)
		_drawn(false)
		var done := await wait_until(func() -> bool: return m.get("phase") == "finished", 600.0)
		fast(false)
		_drawn(false)
		stop_autopilot()
		var up := await results_up()
		check(done and up and results_text().contains(UiFormat.penalty(race.penalty)), "%s: finished in %s, the results name the penalty" % [tid, RaceState.format_time(race.finish_time)])
		_drawn(true)
		await leave_race()
		await frames(5)


## On to the next barrier with an open end, and along the edge of the road into it: it leads the car in.
func _barrier_end(tid: String, track: BuiltTrack, car: Car) -> void:
	var at := [-1, 0.0]
	for f: Dictionary in track.fences:
		if not f.closed and int(f.from) - 40 > car.idx and (at[0] < 0 or int(f.from) < at[0]):
			at = [int(f.from), f.side]
	if at[0] < 0:
		return
	fast(true)
	_drawn(false)
	var there := await wait_until(func() -> bool: return car.idx >= at[0] - 28, 300.0)
	fast(false)
	_drawn(false)
	var side: float = at[1]
	_head_for(car, func() -> float: return track.heading(track.wrap(car.idx + 4)) + side * clampf((track.hw[car.idx] - 0.6 - car.lat * side) * 0.08, -0.2, 0.2), 0.6)
	var slowest := [INF]
	var hits := car.wall_hits
	await wait_until(func() -> bool:
		slowest[0] = minf(slowest[0], car.speed)
		return car.idx >= at[0] - 6 or car.idx > at[0] + 30, 20.0)
	await _picture("offroad_%s_barrier" % tid)
	await wait_until(func() -> bool:
		slowest[0] = minf(slowest[0], car.speed)
		return car.idx > at[0] + 15, 20.0)
	check(there and slowest[0] > 8.0 and absf(car.lat) < track.hw[car.idx] and absf(car.lat) < 20.0, "%s: along the edge of the road into a barrier's end: it leads the car on (slowest %d km/h, %d steps against it)" % [
		tid, roundi(slowest[0] * 3.6), car.wall_hits - hits])


func field_race() -> void:
	var tid := str(opts.get("track", "rookie-oval"))
	var lv := str(opts.get("level", "elite"))
	var menu: MainMenu = app.ui.menu
	var rp: RacePage = menu.race_page
	var win := Vector2(root.size)
	await pick(tid, "racer")
	await click(menu.track_page.race_btn)
	await click_kind("grid", lv)
	await frames(10)
	var card: UiCards.Card = rp.cards.cards[2]
	check(menu.page() == rp and RacePage.kind == "grid" and UiData.opponent() == lv and RacePage.field_level() == lv and on_screen([rp.go_btn, rp.field_c, rp.laps_c, rp.cards]),
		"Race, Grid race, %s (clicked): everything on screen at %dx%d (\"%s\")" % [Opponents.level_name(lv), int(win.x), int(win.y), card.foot])
	await shot("field_page")
	await click(rp.go_btn)
	await click(menu.car_page.go_btn)
	var m: Node = app.mode
	if not check(m != app.menu_mode and m.name == "FieldMode" and race_name().ends_with(" · %s grid · Racer" % Opponents.level_name(lv)), "Choose car, Start (clicked): %s" % race_name()):
		return
	var fr: FieldRace = m.get("field")
	var track: BuiltTrack = m.get("track")
	var car: Car = m.get("car")
	await frames(6) # (still in the countdown)
	var ahead := 0
	for k in 5:
		if fr.racers[k].car.prog > car.prog and (m.get("ai_models") as Array)[k].visible:
			ahead += 1
	var names: PackedStringArray = []
	for e: Dictionary in m.get("lineup"):
		names.append("%s (%s)" % [e.name, Cars.get_car(String(e.car)).name])
	check(m.get("phase") == "countdown" and ahead == 5 and absf(car.prog - float(track.start_idx)) < 0.05, "the grid: five AI cars ahead of you (%s), you last on the start spot" % ", ".join(names))
	await shot("field_grid")
	var run: Dictionary = Medals.medal_times(track, "racer").run
	await wait_until(func() -> bool: return m.get("phase") == "race", 30.0)
	autopilot(float(run.aLat), float(run.lookK))
	var steps0: int = m.get("steps_run")
	var usec0: int = m.get("step_usec")
	var near := func() -> bool:
		var rt: float = (m.get("race") as RaceState).time
		if rt >= 45.0:
			return true
		if rt < 8.0:
			return false
		for k in 5:
			var c: Car = fr.racers[k].car
			var d := Vector2(c.x - car.x, c.z - car.z)
			var fwd := Vector2(sin(car.yaw), cos(car.yaw))
			if d.dot(fwd) > 5.0 and d.dot(fwd) < 14.0 and absf(d.cross(fwd)) < 4.0:
				return true
		return false
	fast(true)
	await wait_until(near, 120.0)
	fast(false)
	await frames(30)
	var tower: TimingTower = app.ui.hud.tower
	var bd: Dictionary = m.get("board")
	check(tower.place == int(bd.pos) and tower.lines.size() == 6 and tower.lines[int(bd.pos) - 1].contains(" YOU ") and on_screen([tower, app.ui.hud.clock, app.ui.hud.minimap, app.ui.hud.speedo]),
		"mid-race (%.0f s): you %s; %s; %s" % [(m.get("race") as RaceState).time, Field.place_name(tower.place), ", ".join(tower.lines), app.ui.hud.clock.lines[1]])
	await shot("field_battle")
	var vu0: int = m.get("voice_usec")
	var vf0: int = m.get("voice_frames")
	var vs0 := 0
	for a: CarAudio in m.get("ai_audio"):
		vs0 += a.samples
	await frames(240)
	var vu: int = int(m.get("voice_usec")) - vu0
	var vf: int = int(m.get("voice_frames")) - vf0
	var vs := -vs0
	for a: CarAudio in m.get("ai_audio"):
		vs += a.samples
	var steps: int = int(m.get("steps_run")) - steps0
	var step_ms: float = (int(m.get("step_usec")) - usec0) / 1000.0 / maxf(1, steps)
	var us_sample: float = float(vu) / maxf(1, vs)
	print("PERF field: physics step of the six cars (the AI networks, contacts, races; the autopilot's input included) %.3f ms each over %d steps" % [step_ms, steps])
	print("PERF field: AI engines (%d voices at once) %.3f ms per frame here (%.0f samples a frame), %.2f us a sample: %.2f ms a frame at 60 fps (%d x 400 samples)" % [
		FieldMode.VOICES, float(vu) / 1000.0 / maxf(1, vf), float(vs) / maxf(1, vf), us_sample, us_sample * 400.0 * FieldMode.VOICES / 1000.0, FieldMode.VOICES])
	check(vf > 0 and step_ms < 6.0, "the field's step and the AI engines measured (%.2f ms a step)" % step_ms)
	fast(true)
	await wait_until(func() -> bool: return m.get("phase") == "finished", 600.0)
	fast(false)
	stop_autopilot()
	await frames(2)
	await shot("field_finish")
	var up := await results_up()
	var place := fr.position(fr.player_index)
	var fs: Dictionary = m.get("finish_state")
	var p: Dictionary = fs.get("payout", {})
	var fids: Array = (p.get("items", []) as Array).filter(func(it: Dictionary) -> bool: return String(it.kind) == "field").map(func(it: Dictionary) -> String: return String(it.id))
	var res: ResultsPage = app.ui.race.results
	check(up and (m.get("race") as RaceState).finished and PackedStringArray(fids) == Economy.field_ids(lv, place) and results_text().contains("%s | of 6 · %s grid" % [Field.place_name(place), Opponents.level_name(lv)]) and
		res.shown == "result" and res.table.rows.size() == 7 and on_screen([res.stamp, res.big, res.text_l, res.tabs, res.table] + res.buttons.values()),
		"the results: %s in %s, %s paid by place (%s), the order across the line, all of it on the screen" % [Field.place_name(place),
		RaceState.format_time((m.get("race") as RaceState).finish_time), UiFormat.money(int(p.get("money", 0))), ", ".join(fids)])
	await wait_until(func() -> bool: return m.get("podium_on") == true and fr.all_done(), 30.0)
	await frames(90)
	var pod: Podium = m.get("podium")
	check(pod != null and pod.visible and pod.has(1) and pod.has(2) and pod.has(3) and pod.camera.current and fr.all_done(),
		"the podium: the top three on their blocks (%s, %s, %s), every AI finished" % [fr.code_of(fr.standings()[0]), fr.code_of(fr.standings()[1]), fr.code_of(fr.standings()[2])])
	await shot("field_podium")
	await key(KEY_R)
	await frames(10)
	check(m.get("phase") == "countdown" and m.get("podium_on") == false and app.ui.race.page() == null, "R: the grid again")
	await leave_race()
	await frames(10)
	check(app.mode == app.menu_mode, "out of the race: back to the menu")


# ---------------------------------------------------------------- endurance races (v6.33.0)

func endurance_race() -> void:
	var tid := str(opts.get("track", "rookie-oval"))
	var lv := str(opts.get("level", "pro"))
	var laps := int(opts.get("laps", "10"))
	var menu: MainMenu = app.ui.menu
	var rp: RacePage = menu.race_page
	var page: CarPage = menu.car_page
	await pick(tid, "racer")
	await click(menu.track_page.race_btn)
	await click_kind("grid", lv)
	await click_option(rp.laps_c, laps)
	await frames(10)
	check(RacePage.laps == laps and on_screen([rp.go_btn, rp.field_c, rp.laps_c, rp.info_l]), "%d laps (clicked): \"%s\"" % [laps, rp.info_l.text])
	await shot("endurance_page")
	await click(rp.go_btn)
	await frames(3)
	check(menu.page() == page and page.stamp.text.ends_with(" · %s grid, %d laps" % [Opponents.level_name(lv), laps]), "the car page: \"%s\"" % page.stamp.text)
	await click(page.go_btn)
	var m: Node = app.mode
	if not check(m != app.menu_mode and m.name == "FieldMode" and int(m.get("endurance")) == laps and race_name().ends_with(" · %s grid, %d laps · Racer" % [Opponents.level_name(lv), laps]),
			"Start: %s" % race_name()):
		return
	var fr: FieldRace = m.get("field")
	var track: BuiltTrack = m.get("track")
	var car: Car = m.get("car")
	await frames(6)
	var ahead := 0
	for k in Field.ENDURANCE_AI:
		if fr.racers[k].car.prog > car.prog and (m.get("ai_models") as Array)[k].visible:
			ahead += 1
	check(m.get("phase") == "countdown" and fr.racers.size() == 10 and ahead == 9, "the grid: nine AI cars ahead of you, ten in all")
	await shot("endurance_grid")
	await wait_until(func() -> bool: return m.get("phase") == "race" and (m.get("race") as RaceState).time > 1.5, 30.0)
	await key(KEY_ESCAPE)
	var t0: float = (m.get("race") as RaceState).time
	await frames(40)
	var pages: RaceMenu = app.ui.race
	check(m.get("paused") == true and app.mode == m and (m.get("race") as RaceState).time == t0 and pages.page() == pages.pause and pages.pause.picked == "resume",
		"Esc pauses: the race clock stays at %s under the pause" % RaceState.format_time(t0))
	await key(KEY_ENTER)
	await frames(20)
	check(m.get("paused") == false and (m.get("race") as RaceState).time > t0, "Enter goes on")
	await key(KEY_R)
	await frames(10)
	check(m.get("paused") == true and m.get("phase") == "race" and pages.page() == pages.pause and pages.pause.picked == "restart", "R only pauses, with Restart lit: \"%s\"" % pages.pause.hint_l.text)
	await shot("endurance_pause")
	await key(KEY_ESCAPE)
	var run: Dictionary = Medals.medal_times(track, "racer").run
	autopilot(float(run.aLat), float(run.lookK), false)
	fast(true)
	await wait_until(func() -> bool: return (m.get("race") as RaceState).time > 75.0, 200.0)
	fast(false)
	var steps0: int = m.get("steps_run")
	var usec0: int = m.get("step_usec")
	await frames(180)
	var steps: int = int(m.get("steps_run")) - steps0
	var step_ms: float = (int(m.get("step_usec")) - usec0) / 1000.0 / maxf(1, steps)
	print("PERF endurance: physics step of the ten cars %.3f ms each over %d steps" % [step_ms, steps])
	var bd: Dictionary = m.get("board")
	check(int(bd.of) == 10 and app.ui.hud.tower.lines.size() == 10 and app.ui.hud.tower.place == int(bd.pos) and step_ms < 8.0, "lap 2: the standings of ten (you %s), %.2f ms a step" % [Field.place_name(int(bd.pos)), step_ms])
	await shot("endurance_battle")
	fast(true)
	await wait_until(func() -> bool: return m.get("phase") == "finished", 3000.0)
	fast(false)
	stop_autopilot()
	await frames(2)
	await shot("endurance_finish")
	var up := await results_up()
	var place := fr.position(fr.player_index)
	var fs: Dictionary = m.get("finish_state")
	var p: Dictionary = fs.get("payout", {})
	var eids: Array = (p.get("items", []) as Array).filter(func(it: Dictionary) -> bool: return String(it.kind) == "endurance").map(func(it: Dictionary) -> String: return String(it.id))
	var medal_items: Array = (p.get("items", []) as Array).filter(func(it: Dictionary) -> bool: return String(it.kind) == "medal")
	var race: RaceState = m.get("race")
	check(up and race.finished and PackedStringArray(eids) == Economy.endu_ids(laps, lv, place) and medal_items.is_empty() and results_text().contains("%s | of 10 · %s grid" % [Field.place_name(place), Opponents.level_name(lv)]) and
		results_text().contains("| %d laps |" % laps) and pages.results.table.rows.size() == 11 and SaveData.get_record(tid, "racer").is_empty(),
		"the finish: %s after %d laps in %s, the endurance places paid (%s, %s), no medal and no record" % [Field.place_name(place), race.lap_times.size(),
		RaceState.format_time(race.finish_time), ", ".join(eids), UiFormat.money(int(p.get("money", 0)))])
	await wait_until(func() -> bool: return m.get("podium_on") == true and fr.all_done(), 120.0)
	await frames(90)
	var lapped := 0
	for r: Dictionary in fr.results():
		if int(r.down) > 0:
			lapped += 1
	check(fr.all_done() and (m.get("podium") as Podium).has(1), "the podium; every AI finished (%d lapped)" % lapped)
	await shot("endurance_podium")
	await key(KEY_ESCAPE)
	await frames(10)
	check(app.mode == app.menu_mode, "Esc: back to the menu")
	RacePage.laps = 0


# ---------------------------------------------------------------- championships (v6.14.0)

func cup_run() -> void:
	var cid := str(opts.get("cup", "rookie"))
	var lv := str(opts.get("level", "rookie"))
	var menu: MainMenu = app.ui.menu
	var cs: CupPage = menu.cups
	var tracks := Cups.tracks_of(cid)
	var n_drive := mini(int(opts.get("races", str(tracks.size()))), tracks.size())
	await pick(tracks[0], "racer")
	await key(KEY_T)
	await frames(4)
	check(menu.page() == cs and not cs.is_standings and cs.note() == "0 of 35 trophies", "T opens the cups (%s)" % cs.note())
	var tries := 0
	while CupPage.picked_cup != cid and tries < 7:
		await key(KEY_RIGHT)
		tries += 1
	tries = 0
	while CupPage.picked_level != lv and tries < 6:
		if cs.at != cs.level_c:
			await key(KEY_UP)
		await key(KEY_RIGHT if Opponents.rank(CupPage.picked_level) < Opponents.rank(lv) else KEY_LEFT)
		tries += 1
	await frames(4)
	check(CupPage.picked_cup == cid and CupPage.picked_level == lv and cs.go_btn.text == "Start cup" and on_screen(cs.strip.tiles + [cs.go_btn, cs.level_c, cs.cards, cs.cabinet]),
		"%s at %s picked with the arrow keys, everything on screen (\"%s\")" % [Cups.name_of(cid), Opponents.level_name(lv), cs.pay_l.text])
	await shot("cup_page")
	await key(KEY_ENTER)
	await frames(4)
	check(menu.page() == menu.car_page, "Enter: the car page (\"%s\")" % menu.car_page.stamp.text)
	await key(KEY_ENTER)
	await frames(6)
	var money0 := UiData.money()
	var race_pay := 0
	for k in tracks.size():
		var m: Node = app.mode
		if not check(m != app.menu_mode and m.name == "FieldMode" and m.get("cup") == app.cup and (m.get("track") as BuiltTrack).id == tracks[k],
				"race %d of %d: %s" % [k + 1, tracks.size(), race_name()]):
			return
		var fr: FieldRace = m.get("field")
		var track: BuiltTrack = m.get("track")
		var car: Car = m.get("car")
		var g := app.cup.grid()
		var slot := fr.racers[fr.player_index].slot
		var ahead := 0
		for j in Field.AI_COUNT:
			if fr.racers[j].car.prog > car.prog:
				ahead += 1
		check(slot == g.find(Cups.PLAYER) and ahead == slot and absf(car.prog - float(track.start_idx)) < 0.05,
			"the grid by the standings (%s): you %s, %d AI cars ahead of you, on the usual start spot" % [", ".join(g), Field.place_name(slot + 1), ahead])
		if k == 1:
			await shot("cup_grid2")
		var last := k + 1 == tracks.size()
		if k >= n_drive:
			# (a shorter run: the race ends on the grid, in the grid's order, and counts so)
			await frames(30)
			m.set("phase", "finished")
			m.call("cup_continue")
			await frames(8)
		else:
			var run: Dictionary = Medals.medal_times(track, "racer").run
			await wait_until(func() -> bool: return m.get("phase") == "race", 30.0)
			autopilot(float(run.aLat), float(run.lookK))
			fast(true)
			await wait_until(func() -> bool: return m.get("phase") == "finished", 600.0)
			fast(false)
			stop_autopilot()
			await frames(2)
			var place := fr.position(fr.player_index)
			var fs: Dictionary = m.get("finish_state")
			race_pay += int((fs.get("payout", {}) as Dictionary).get("money", 0))
			var line := "Race %d of %d in the %s: +%d points." % [k + 1, tracks.size(), Cups.name_of(cid), Cups.points_for(place)]
			check(results_text().contains(line) and app.ui.race.results.buttons.keys() == ["standings"],
				"race %d driven to the finish: %s in %s; \"%s\"" % [k + 1, Field.place_name(place), RaceState.format_time((m.get("race") as RaceState).finish_time), line])
			if last: # (the trophy moment comes by itself)
				await wait_until(func() -> bool: return m.get("trophy_on") == true, 30.0)
			else:
				await results_up()
				if k == 0:
					await frames(20)
					await shot("cup_race1_finish")
				await key(KEY_ENTER)
			await frames(8)
		if last:
			break
		check(app.mode == app.menu_mode and cs.is_standings and app.cup.races_done() == k + 1 and cs.table.rows.size() == 7 and cs.go_btn.text == "Race %d" % (k + 2) and
			on_screen([cs.table, cs.go_btn, cs.quit_btn, cs.cards]),
			"after race %d: the standings (you %s, %d points), everything on screen; the button reads %s" % [k + 1, Field.place_name(app.cup.place()),
			int(app.cup.table()[app.cup.table().map(func(x: Dictionary) -> String: return String(x.id)).find(Cups.PLAYER)].points), cs.go_btn.text])
		if k == 0:
			await shot("cup_standings")
		await key(KEY_ENTER)
		await key(KEY_ENTER)
		await frames(6)
	# the trophy moment
	var mt: Node = app.mode
	await frames(120)
	var cplace := int(((mt.get("finish_state") as Dictionary).get("cup_final", {}) as Dictionary).get("place", 0))
	var pod: Podium = mt.get("podium")
	var fs3: Dictionary = mt.get("finish_state")
	var pay: Dictionary = fs3.get("payout", {})
	var pids: PackedStringArray = []
	for it: Dictionary in pay.get("items", []):
		pids.append(String(it.id))
	var res: ResultsPage = app.ui.race.results
	check(mt.get("trophy_on") == true and app.ui.race.page() == res and res.shown == "standings" and on_screen([res.stamp, res.big, res.text_l, res.tabs, res.table] + res.buttons.values()) and pod != null and pod.visible and pod.camera.current and pod.trophy(1) != null and pod.trophy(1).kind == "gold" and
		pod.trophy(2).kind == "silver" and pod.trophy(3).kind == "bronze" and _ends_with(pids, Economy.cup_ids(cid, lv, cplace)) and
		SaveData.get_cup_run().is_empty() and SaveData.cup_place(cid, lv) == cplace,
		"the trophy moment: the top three with gold, silver and bronze trophies on the podium; you %s; the last race and the cup pay %s (%s); all of it on the screen" % [
		Field.place_name(cplace), UiFormat.money(int(pay.get("money", 0))), ", ".join(pids)])
	print("CUP %s %s: you %s, races paid %s, the last one with the cup %s, money %s -> %s" % [cid, lv, Field.place_name(cplace), UiFormat.money(race_pay), UiFormat.money(int(pay.get("money", 0))),
		UiFormat.money(money0), UiFormat.money(UiData.money())])
	await shot("cup_trophy")
	await key(KEY_ENTER)
	await frames(10)
	check(app.mode == app.menu_mode and menu.page() == cs and not cs.is_standings and cs.strip.tiles[Cups.index_of(cid)].medal == Cups.trophy(cplace) and
		cs.note() == "%d of 35 trophies" % (1 if Cups.trophy(cplace) != "" else 0), "Enter: the cups with the %s's trophy (%s)" % [Cups.name_of(cid), cs.note()])
	await shot("cup_won")


## `all` ends with `last` (the cup's pay after its last race's).
static func _ends_with(all: PackedStringArray, last: PackedStringArray) -> bool:
	return all.slice(all.size() - last.size()) == last


# ---------------------------------------------------------------- money, points, the car shop (v6.5.0)

func economy() -> void:
	var menu: MainMenu = app.ui.menu
	var page: TrackPage = menu.track_page
	var money_l: Label = menu.top.money_l
	var points_l: Label = menu.top.points_l
	check(UiData.money() == 0 and UiData.points() == 0 and SaveData.owned_cars() == PackedStringArray(["racer"]) and money_l.text == "$0" and
		points_l.text == "0 PTS" and on_screen([money_l, points_l]), "a new career: $0, 0 points, only the Racer; the top bar shows them")
	await pick("rookie-oval", "racer")

	# race the Pro AI on Rookie Oval: start a third of a second late, so its car leads for the shot (v6.15: no
	# nitro in races against the AI, so the author run's autopilot is 2:04.083 here; v6.25: the Pro AI 2:14.267,
	# the Expert 2:01.433, the Elite 1:54.450)
	var money0 := UiData.money()
	await click(page.race_btn)
	await click_kind("duel", "pro")
	check(RacePage.kind == "duel" and UiData.opponent() == "pro" and menu.race_page.cards.cards[1].foot == "Beating Pro pays %s" % UiFormat.money(_sum("rookie-oval", ["ai-rookie", "ai-amateur", "ai-pro"]).x),
		"Race, Duel, Pro (clicked): \"%s\"" % menu.race_page.cards.cards[1].foot)
	await click(menu.race_page.go_btn)
	await click(menu.car_page.go_btn)
	var m: Node = app.mode
	if not check(m != app.menu_mode and m.get("with_ghost") == true and m.get("level") == "pro" and race_name().contains(" · Against the Pro AI · "),
			"Choose car, Start (clicked): %s" % race_name()):
		return
	var track: BuiltTrack = m.get("track")
	var run: Dictionary = Medals.medal_times(track, "racer").run
	# (at normal speed: a fast-forwarded frame can be up to a second of race time, which made the late start
	# anything from 0.5 to 1.5 s)
	await wait_until(func() -> bool: return m.get("phase") == "race" and (m.get("race") as RaceState).time >= 0.3, 60.0)
	autopilot(float(run.aLat), float(run.lookK))
	print("  (the autopilot starts %.3f s late)" % (m.get("race") as RaceState).time)
	fast(true)
	var gcar: Car = m.get("ghost").car
	var c: Car = m.get("car")
	# (the shot when the player is close behind it: under 22 m, from 5 s; v6.25: the Pro AI's level 3 car pulls
	# away at first and is held to its cap from the first long straight)
	await wait_until(func() -> bool: return (m.get("race") as RaceState).time >= 5.0 and gcar.prog > c.prog and \
		Vector3(gcar.x - c.x, gcar.y - c.y, gcar.z - c.z).length() < 22.0 or (m.get("race") as RaceState).time >= 40.0, 120.0)
	fast(false)
	var led := gcar.prog > c.prog # (now: where a frame takes a tenth of a second, the player is past it 20 frames later)
	var gap := Vector3(gcar.x - c.x, gcar.y - c.y, gcar.z - c.z).length()
	await frames(20)
	check(led and gap < 60.0 and (m.get("ghost_model") as CarModel).visible, "the Pro AI's car leads, %.0f m ahead: %s" % [gap, app.ui.hud.clock.lines[1]])
	await shot("economy_race")
	fast(true)
	await wait_until(func() -> bool: return m.get("phase") == "finished", 600.0)
	fast(false)
	stop_autopilot()
	var up := await results_up()
	await frames(10)
	var race: RaceState = m.get("race")
	var fs: Dictionary = m.get("finish_state")
	var p: Dictionary = fs.get("payout", {})
	var said := results_text()
	var want := ["bronze", "silver", "gold", "ai-rookie", "ai-amateur", "ai-pro"]
	var w := _sum("rookie-oval", want)
	w += _extras(m, want)
	var ids: Array = (p.get("items", []) as Array).map(func(it: Dictionary) -> String: return String(it.id))
	check(race.finished and Medals.medal_for(Medals.medal_times(track, "racer"), race.finish_time) == "gold" and p.get("won") == true and ids == want and
		int(p.money) == w.x and int(p.points) == w.y and UiData.money() == money0 + w.x and up and app.ui.race.results.shown == "earned" and said.contains("+" + UiFormat.money(w.x)),
		"%s (gold) beats the Pro AI: paid three medals and three AI levels, %s and %d pts" % [RaceState.format_time(race.finish_time), UiFormat.money(w.x), w.y])
	check(said.contains("You win") and said.contains("You beat the Pro AI") and said.contains("Hairpin Valley is now open."), "the results: %s" % said)
	await shot("economy_finish")
	await key(KEY_ESCAPE)
	await frames(10)
	await key(KEY_ENTER)
	await frames(3)
	var foot: String = menu.race_page.cards.cards[1].foot
	await key(KEY_ESCAPE)
	check(app.mode == app.menu_mode and menu.page() == page and money_l.text == UiFormat.money(UiData.money()) and foot == "Pro beaten already",
		"back on the tracks: %s, %s; the race page says \"%s\"" % [money_l.text, points_l.text, foot])

	check(Dictionary(fs.get("unlocked", {})).get("id") == "hairpin-valley" and not page.strip.tiles[1].locked and page.strip.tiles[1].tag == "NEW",
		"the gold opened Hairpin Valley: its tile is NEW")

	# the Expert AI on Seaside Stunts (the author run): more money on a later track (v6.8.0: tracks
	# 3-12 opened here as bronzes on each would; the run then opens Forest Rally). v6.25: the Expert is about
	# the author time now, so the Racer gets every part at level 3 first (the AI's own car), as money would buy
	for i in range(2, 12):
		SaveData.open_track(Tracks.ids()[i])
	SaveData.set_upgrades("racer", Opponents.UPGRADES)
	await pick("seaside-stunts", "racer")
	var money1 := UiData.money()
	await click_race("duel", "expert")
	m = app.mode
	if not check(m != app.menu_mode and m.get("level") == "expert", "Race the Expert AI on Seaside Stunts"):
		return
	run = Medals.medal_times(m.get("track"), "racer").run
	autopilot(float(run.aLat), float(run.lookK))
	fast(true)
	await wait_until(func() -> bool: return m.get("phase") == "finished", 600.0)
	fast(false)
	stop_autopilot()
	await frames(10)
	p = (m.get("finish_state") as Dictionary).get("payout", {})
	var medal2 := Medals.medal_for(Medals.medal_times(m.get("track"), "racer"), (m.get("race") as RaceState).finish_time)
	want = (["bronze", "silver", "gold", "author"] if medal2 == "author" else ["bronze", "silver", "gold"]) + ["ai-rookie", "ai-amateur", "ai-pro", "ai-expert"]
	w = _sum("seaside-stunts", want)
	w += _extras(m, want)
	ids = (p.get("items", []) as Array).map(func(it: Dictionary) -> String: return String(it.id))
	check((medal2 == "gold" or medal2 == "author") and ids == want and int(p.money) == w.x and UiData.money() == money1 + w.x,
		"the author run without nitro in the level 3 Racer (%s, %s) beats the Expert AI on Seaside Stunts (x2.1): %s, %d pts" % [
		RaceState.format_time((m.get("race") as RaceState).finish_time), medal2, UiFormat.money(w.x), w.y])
	check(Dictionary((m.get("finish_state") as Dictionary).get("unlocked", {})).get("id") == "forest-rally", "and opens Forest Rally")
	await leave_race()
	await frames(30)
	var tiles: Array[UiTile] = page.strip.tiles
	check(money_l.text == UiFormat.money(UiData.money()) and points_l.text == "%s PTS" % UiFormat.points(UiData.points()) and tiles[12].tag == "NEW" and
		tiles[13].locked and tiles[14].locked and UiData.open_track_count() == 13, "the menu: %s, %s; Forest Rally NEW, the last two tracks locked" % [money_l.text, points_l.text])
	await shot("economy_menu")

	# the shop (the car page): the Vortex is too dear, the Kestrel is bought
	var shop: CarPage = menu.car_page
	await key(KEY_ENTER)
	await key(KEY_1)
	await key(KEY_ENTER)
	check(menu.page() == shop and shop.stamp.text.ends_with(" · Time trial") and shop.go_btn.text == "Start", "Enter, 1, Enter: the car page (\"%s\")" % shop.stamp.text)
	while UiData.picked_car() != "vortex":
		await key(KEY_RIGHT)
	check(shop.go_btn.disabled and shop.go_btn.text == "Need %s more" % UiFormat.money(UiData.car_price("vortex") - UiData.money()), "→ to the Vortex: \"%s\"" % shop.go_btn.text)
	await key(KEY_ENTER)
	check(app.mode == app.menu_mode and not app.message.visible and menu.page() == shop and not SaveData.owns_car("vortex"), "Enter there does nothing")
	while UiData.picked_car() != "kestrel":
		await key(KEY_LEFT)
	await frames(10)
	var money2 := UiData.money()
	check(shop.go_btn.text == "Buy $10,000" and not shop.go_btn.disabled and not SaveData.owns_car("kestrel"), "← to the Kestrel: \"%s\"" % shop.go_btn.text)
	await shot("economy_shop")
	await key(KEY_ENTER)
	await frames(10)
	check(app.message.asking and app.message.text().contains("costs $10,000"), "Enter asks first: %s" % app.message.text())
	await shot("economy_buy")
	await key(KEY_ENTER)
	await frames(4)
	check(SaveData.owns_car("kestrel") and UiData.money() == money2 - 10000 and shop.go_btn.text == "Start" and money_l.text == UiFormat.money(money2 - 10000) and
		app.mode == app.menu_mode, "Enter (yes): the Kestrel is yours, %s left; the button reads Start" % money_l.text)
	await key(KEY_ENTER)
	check(app.mode != app.menu_mode and str((app.mode.get("car_def") as Dictionary).id) == "kestrel", "Enter: the race in the Kestrel")
	await leave_race()
	await frames(4)
	check(app.mode == app.menu_mode, "back on the menu")


## The money (x) and points (y) of rewards `ids` on track `tid`.
func _sum(tid: String, ids: Array) -> Vector2i:
	var v := Vector2i.ZERO
	for id: String in ids:
		var r := Economy.reward(tid, id)
		v += Vector2i(int(r.money), int(r.points))
	return v


## (v6.30) What a finished run adds to its medal and AI rewards: the margin under the author time (first
## time on this track with this car) and its score's money. Appends their ids to `want`; returns the money.
func _extras(m: Node, want: Array) -> Vector2i:
	var fs: Dictionary = m.get("finish_state")
	var medals: Dictionary = Medals.medal_times(m.get("track"), String((m.get("car_def") as Dictionary).id))
	var add := Vector2i.ZERO
	var under := Economy.under_ms(float(medals.author), (m.get("race") as RaceState).finish_time)
	if under > 0:
		want.append("under-%d" % under)
		add.x += under
	var sm := Economy.score_money(int((fs.get("score", {}) as Dictionary).get("total", 0)))
	if sm > 0:
		want.append("score")
		add.x += sm
	# (v6.32) the top-10 lists the run's laps and sectors made: points by place (checked in test_sim)
	for it: Dictionary in (fs.get("payout", {}) as Dictionary).get("items", []):
		if str(it.kind) == "top":
			want.append(str(it.id))
			add.y += int(it.points)
	return add


# ---------------------------------------------------------------- the terminal (v6.7.0)

## Type `text` as key presses with their characters (letters, digits, space, minus; others by
## character only), then Enter when `enter`.
func type_text(text: String, enter: bool = true) -> void:
	for ch in text:
		var k: Key = KEY_NONE
		var c := ch.to_upper().unicode_at(0)
		if (c >= KEY_A and c <= KEY_Z) or (c >= KEY_0 and c <= KEY_9):
			k = c as Key
		elif ch == " ":
			k = KEY_SPACE
		elif ch == "-":
			k = KEY_MINUS
		for down: bool in [true, false]:
			var e := InputEventKey.new()
			e.keycode = k
			e.physical_keycode = k
			e.unicode = ch.unicode_at(0) if down else 0
			e.pressed = down
			Input.parse_input_event(e)
		await frames(1)
	if enter:
		await key(KEY_ENTER)
	await frames(1)


func terminal() -> void:
	var menu: MainMenu = app.ui.menu
	var term: TerminalScreen = menu.terminal
	var page: TrackPage = menu.track_page
	var money_l: Label = menu.top.money_l
	var points_l: Label = menu.top.points_l
	check(UiData.money() == 0 and SaveData.owned_cars() == PackedStringArray(["racer"]) and not term.visible, "a new career: $0, only the Racer; the terminal is closed")
	await key(KEY_QUOTELEFT)
	check(term.visible and term.line.has_focus() and app.mode == app.menu_mode, "` on the menu opens the terminal, the input has the keyboard focus")
	await type_text("help")
	check(term.log_text().contains("> help") and term.log_text().contains("money <n> | set <n>") and term.log_text().contains("unlock all"), "help lists the commands")
	await type_text("money 25000")
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveData.path))
	check(UiData.money() == 25000 and money_l.text == "$25,000" and term.log_text().contains("Money +$25,000: now $25,000") and
		disk is Dictionary and int(disk.career.money) == 25000, "money 25000: +$25,000 (the top bar %s at once, the save file too)" % money_l.text)
	await type_text("points 200")
	check(UiData.points() == 200 and points_l.text == "200 PTS", "points 200: %s" % points_l.text)
	await type_text("mony 5")
	await type_text("money lots")
	check(UiData.money() == 25000 and term.log_text().contains("Did you mean money?") and term.log_text().contains("\"lots\" is not a whole number"),
		"a mistyped command and a bad number: short errors, nothing changes")
	await type_text("status")
	check(term.log_text().contains("$25,000") and term.log_text().contains("Racer (1 of %d)" % Cars.ids().size()) and term.log_text().contains("0 author"), "status: money, points, cars, medals")
	check(menu.selected_track == 0 and menu.page() == page and app.mode == app.menu_mode and UiData.picked_car() == "racer",
		"the letters and Enter typed there never reached the menu (no settings on O, no keys on H, no next car on C, no race page on Enter)")
	await frames(10)
	await shot("terminal_menu")
	# history and Tab
	await key(KEY_UP)
	var first := term.line.text
	await key(KEY_UP)
	var second := term.line.text
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	check(first == "status" and second == "money lots" and term.line.text == "" and term.line.has_focus(), "Up / Down: the lines typed before (%s, %s), then the empty line again" % [first, second])
	await type_text("unl", false)
	await key(KEY_TAB)
	check(term.line.text == "unlock " and term.line.has_focus() and term.visible, "Tab completes unl to \"unlock \" (the focus stays)")
	for i in term.line.text.length():
		await key(KEY_BACKSPACE)
	await type_text("c", false)
	await key(KEY_TAB)
	check(term.line.text == "c" and term.log_text().contains("Tab: car, cup, clear"), "Tab with several matches lists them (car, cup, clear)")
	await key(KEY_BACKSPACE)
	await key(KEY_QUOTELEFT)
	check(not term.visible and app.mode == app.menu_mode and menu.page() == page, "` closes it")
	await key(KEY_QUOTELEFT)
	check(term.visible and term.line.text == "", "` again: open, and no ` was typed into the input")
	await key(KEY_ESCAPE)
	check(not term.visible and app.mode == app.menu_mode, "Esc closes it (still on the menu)")

	# the money buys the Kestrel on the car page
	while UiData.picked_car() != "kestrel":
		await key(KEY_C)
	await frames(4)
	var shop: CarPage = menu.car_page
	await key(KEY_ENTER)
	await key(KEY_1)
	await key(KEY_ENTER)
	await frames(4)
	check(menu.page() == shop and shop.go_btn.text == "Buy $10,000", "the Kestrel on the car page: Buy $10,000 (the terminal's money counts)")
	await key(KEY_ENTER)
	await frames(4)
	check(app.message.asking, "Buy asks first")
	await key(KEY_ENTER)
	await frames(4)
	check(SaveData.owns_car("kestrel") and UiData.money() == 15000 and money_l.text == "$15,000" and shop.go_btn.text == "Start", "bought: the Kestrel is yours, $15,000 left")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(menu.page() == page, "Esc, Esc: back to the tracks")

	# the settings' Terminal row and its button
	var st: SettingsPage = menu.settings
	await key(KEY_O)
	while st.part != "game":
		await key(KEY_DOWN)
	await frames(10)
	var open_btn: UiSlab = st.controls.get("terminal")
	check(menu.page() == st and open_btn != null and on_screen(st.controls.values()), "O, down to Game: the Terminal row with its Open button")
	await click(open_btn)
	check(term.visible and menu.page() == st and term.line.has_focus(), "Open (clicked) opens the terminal over the settings")
	await type_text("buy dune")
	check(not SaveData.owns_car("dune") and term.log_text().contains("$3,000 short"), "buy dune with $15,000: $3,000 short, nothing bought")
	await type_text("money 3000")
	await type_text("buy dune")
	check(SaveData.owns_car("dune") and UiData.money() == 0 and money_l.text == "$0" and term.log_text().contains("Bought the Dune for $18,000"), "money 3000, buy dune: the Dune is bought with it ($0 left)")
	await frames(6)
	await shot("terminal_over_settings")
	await key(KEY_ESCAPE)
	check(not term.visible and menu.page() == st, "Esc closes the terminal: back to the settings")
	await key(KEY_QUOTELEFT)
	check(term.visible and menu.page() == st, "` in the settings opens it again")
	await key(KEY_QUOTELEFT)
	check(not term.visible and menu.page() == st, "and ` closes it")
	await key(KEY_O)
	check(menu.page() == page and app.mode == app.menu_mode, "O closes the settings")
	# the gamepad: Menu, the Terminal row, A opens it, B closes it
	await pad_menu("PadStart")
	for i in 8:
		if menu.page() != st or st.at == st.controls.get("terminal"):
			break
		await pad_menu("NavRight" if st.at == st.list else "NavDown")
	check(menu.page() == st and st.at == st.controls.get("terminal"), "pad Menu, right, down: the Terminal row (where the settings were left)")
	await pad_menu("PadA")
	check(term.visible, "pad A opens the terminal")
	await pad_menu("PadB")
	check(not term.visible and menu.page() == st, "pad B closes it (back to the settings)")
	await pad_menu("PadB")
	await pad_menu("PadB")
	check(menu.page() == page, "pad B: the list of parts, B: the tracks")
	# exit + Enter closes it without the Enter reaching the menu
	await key(KEY_QUOTELEFT)
	await type_text("exit")
	await frames(3)
	check(not term.visible and app.mode == app.menu_mode and menu.page() == page, "exit + Enter closes the terminal and goes nowhere else")

	# in a race ` does nothing
	while UiData.picked_car() != "dune":
		await key(KEY_C)
	await start_race()
	var m: Node = app.mode
	check(m != app.menu_mode and str((m.get("car_def") as Dictionary).id) == "dune", "a time trial with the Dune")
	await wait_until(func() -> bool: return m.get("phase") == "race", 30.0)
	app.input.held = {"accelerate": true}
	await frames(30)
	var step0 := int(m.get("race_step"))
	await key(KEY_QUOTELEFT)
	await frames(30)
	app.input.held = {}
	check(app.mode == m and m.get("phase") == "race" and int(m.get("race_step")) > step0 and not term.visible and not menu.visible,
		"in a race ` does nothing: no terminal, the race goes on (step %d -> %d)" % [step0, int(m.get("race_step"))])
	await leave_race()
	await frames(4)
	check(app.mode == app.menu_mode and not term.visible, "out of the race: the menu, the terminal closed")

	# reset everything (v6.17.0): asks first, then a fresh install; the menu redraws at once
	var backup := SaveData.backup_path()
	DirAccess.remove_absolute(backup)
	SaveData.set_setting("grime", false)
	await key(KEY_QUOTELEFT)
	await type_text("points 50")
	await type_text("reset everything")
	check(SaveData.owns_car("dune") and UiData.points() == 250 and term.log_text().contains("Type yes to do it (or reset everything confirm)") and not FileAccess.file_exists(backup),
		"reset everything: asks first (Type yes to do it, or reset everything confirm), nothing changes, no backup yet")
	await type_text("reset everything confirm")
	await frames(6)
	check(UiData.money() == 0 and UiData.points() == 0 and SaveData.owned_cars() == PackedStringArray(["racer"]) and UiData.picked_car() == "racer" and
		money_l.text == "$0" and points_l.text == "0 PTS" and menu.selected_track == 0 and term.visible,
		"reset everything confirm: $0, 0 points, only the Racer, Rookie Oval picked; the top bar redrew at once (%s, %s)" % [money_l.text, points_l.text])
	var bk: Variant = JSON.parse_string(FileAccess.get_file_as_string(backup))
	check(bk is Dictionary and int(bk.career.points) == 250 and (bk.career.cars as Array).has("dune") and term.log_text().contains(ProjectSettings.globalize_path(backup)) and
		term.log_text().contains("To undo it") and SaveData.get_setting("grime") == false,
		"the backup next to the save holds the old career (250 pts, the Dune); the terminal says where and how to undo; the settings stayed")
	await frames(6)
	await shot("terminal_reset_everything")
	await key(KEY_ESCAPE)
	check(not term.visible and app.mode == app.menu_mode and menu.page() == page and page.race_btn.text == "Race", "Esc: back on the tracks, ready to race")
	# (v6.18.0) the settings' Start over: the same wipe without typing; it asks twice, with Cancel lit
	DirAccess.remove_absolute(backup)
	SaveData.add_money(4200)
	SaveData.submit_record("rookie-oval", "racer", 140.0, [])
	menu.refresh()
	await key(KEY_O)
	await key(KEY_RIGHT)
	for i in 4:
		if st.at == st.controls.get("reset"):
			break
		await key(KEY_DOWN)
	check(menu.page() == st and st.part == "game" and st.at == st.controls.get("reset"), "O, right, down to the last row: Start over")
	await key(KEY_ENTER)
	await frames(6)
	check(app.message.asking and app.message.text().contains("fresh install") and UiData.money() == 4200, "Enter on it asks first; nothing changed")
	await shot("settings_reset_ask")
	await key(KEY_ENTER)
	await frames(6)
	check(not app.message.visible and UiData.money() == 4200 and menu.page() == st, "Enter there is Cancel: nothing changed")
	await key(KEY_ENTER)
	await frames(3)
	await key(KEY_LEFT)
	await key(KEY_ENTER)
	await frames(6)
	check(app.message.asking and app.message.text().contains("Last check") and UiData.money() == 4200 and not FileAccess.file_exists(backup),
		"left to Reset everything, Enter: it asks again; still $4,200, no backup yet")
	await key(KEY_LEFT)
	await key(KEY_ENTER)
	await frames(6)
	check(UiData.money() == 0 and SaveData.get_record("rookie-oval", "racer").is_empty() and app.message.visible and not app.message.asking and
		app.message.text().contains("Backup of the old save") and FileAccess.file_exists(backup) and money_l.text == "$0",
		"left, Enter again resets everything: $0, no best time; a message says where the backup is")
	await shot("settings_reset_done")
	await key(KEY_ENTER)
	await key(KEY_O)
	check(not app.message.visible and menu.page() == page and app.mode == app.menu_mode, "Enter closes the message, O the settings: back on the tracks")
	SaveData.set_setting("grime", true)
	DirAccess.remove_absolute(backup)


# ---------------------------------------------------------------- the tracks open one at a time (v6.8.0)

func unlock() -> void:
	var menu: MainMenu = app.ui.menu
	var page: TrackPage = menu.track_page
	var tiles: Array[UiTile] = page.strip.tiles
	menu.select_opponent("rookie")
	var locked := tiles.filter(func(x: UiTile) -> bool: return x.locked).size()
	check(UiData.open_track_count() == 1 and locked == 22 and not tiles[0].locked and page.note() == "1 of 23 tracks open", "a new career: only Rookie Oval is open, 22 tiles locked (%s)" % page.note())
	await frames(10)
	await shot("unlock_menu")
	# the keys still pick a locked track
	await key(KEY_2)
	await wait_until(func() -> bool: return not app.building_track(), 60.0)
	await frames(30)
	check(menu.selected_track == 1 and page.lock_row.is_visible_in_tree() and page.lock_l.text == "Win bronze or better on Rookie Oval to open it" and page.race_btn.text == "Go to Rookie Oval" and
		on_screen([page.lock_row, page.race_btn, page.watch_btn]), "2 picks locked Hairpin Valley: \"%s\"; the button reads %s" % [page.lock_l.text, page.race_btn.text])
	await shot("unlock_locked")
	await key(KEY_ENTER)
	await frames(5)
	check(app.mode == app.menu_mode and menu.page() == page and menu.selected_track == 0, "Enter there: to Rookie Oval, the track to win first")
	# Watch the AI and training work on a locked track
	await key(KEY_2)
	await click(page.watch_btn)
	await click(menu.race_page.go_btn)
	await click(menu.car_page.go_btn)
	await frames(30)
	var wm: Node = app.mode
	check(wm != app.menu_mode and wm.get("driver") == "ai" and (wm.get("track") as BuiltTrack).id == "hairpin-valley", "Watch the AI (clicked) with the Rookie AI: it drives Hairpin Valley")
	await leave_race()
	await frames(10)
	check(app.mode == app.menu_mode, "out of it: back on the menu")
	await click(menu.top.tab_button("ai"))
	await click(menu.ai.train_btn)
	var there: bool = menu.page() == menu.train and menu.train.tracks() == ["hairpin-valley"]
	await click(menu.train.start_btn)
	await frames(20)
	var tm := app.train_mode
	if check(there and tm != null and app.mode == tm and (tm.get("shown_track") as BuiltTrack).id == "hairpin-valley", "the AI lab's Train one, START: it trains on locked Hairpin Valley"):
		var run: TrainRunPage = tm.get("page")
		var off := run.race_btn.disabled
		await key(KEY_N)
		await frames(3)
		check(off and app.mode == tm and run.note_l.text == "Hairpin Valley is still locked: win bronze or better on Rookie Oval to race there.", "racing it there is off, N says why: %s" % run.note_l.text)
	await key(KEY_ESCAPE)
	await frames(10)
	var in_lab: bool = app.mode == app.menu_mode and menu.page() == menu.ai
	await key(KEY_ESCAPE)
	check(in_lab and menu.page() == page, "Esc: back in the AI lab, Esc: the tracks")
	# a bronze on Rookie Oval opens Hairpin Valley
	await key(KEY_1)
	await wait_until(func() -> bool: return not app.building_track(), 60.0)
	check(page.race_btn.text == "Race" and not page.lock_row.is_visible_in_tree(), "1: Rookie Oval, Race")
	await start_race()
	var m: Node = app.mode
	if not check(m != app.menu_mode and m.get("driver") == "human" and (m.get("track") as BuiltTrack).id == "rookie-oval", "a time trial on Rookie Oval"):
		return
	# (v6.9.0: bronze is 2:39 now; corner grip 13 m/s² and 50 m/s at most finish in 2:32.900, between
	# silver and bronze; v6.8.0's 11 m/s² and 40 m/s took 2:49.750)
	drive_with(Autopilot.basic(m.get("track"), 13.0, 7.5, 50.0, Cars.spec("racer")))
	fast(true)
	await wait_until(func() -> bool: return m.get("phase") == "finished", 900.0)
	fast(false)
	stop_autopilot()
	var up := await results_up()
	await frames(10)
	var fs: Dictionary = m.get("finish_state")
	var race: RaceState = m.get("race")
	var u: Dictionary = fs.get("unlocked", {})
	var res: ResultsPage = app.ui.race.results
	check(race.finished and Dictionary(fs.get("payout", {})).get("medal") == "bronze" and u.get("id") == "hairpin-valley" and up and
		results_text().contains("Bronze medal") and results_text().contains("Hairpin Valley is now open.") and res.buttons.keys()[0] == "next" and on_screen(res.buttons.values()),
		"%s, a bronze: the results say Hairpin Valley is open now, their yellow button goes on to it" % RaceState.format_time(race.finish_time))
	await shot("unlock_finish")
	await key(KEY_ESCAPE)
	await frames(30)
	check(app.mode == app.menu_mode and not tiles[1].locked and tiles[1].tag == "NEW" and tiles[2].locked and tiles[0].medal == "bronze" and UiData.open_track_count() == 2,
		"back on the menu: Rookie Oval's bronze, Hairpin Valley open and NEW; Ramp Rally locked")
	await shot("unlock_menu_after")
	await key(KEY_2)
	await wait_until(func() -> bool: return not app.building_track(), 60.0)
	check(tiles[1].tag == "" and page.race_btn.text == "Race" and not page.lock_row.is_visible_in_tree(), "2 picks it: NEW gone, the button reads Race")
	await start_race()
	await frames(5)
	check(app.mode != app.menu_mode and (app.mode.get("track") as BuiltTrack).id == "hairpin-valley", "a time trial on Hairpin Valley")
	await leave_race()
	await frames(10)
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveData.path))
	check(disk is Dictionary and JsMath.same(disk.get("version"), SaveData.VERSION) and (disk.career as Dictionary).get("tracks_open") == ["hairpin-valley"],
		"the save file: career.tracks_open = [\"hairpin-valley\"] (version %d)" % SaveData.VERSION)


# ---------------------------------------------------------------- upgrades (v6.11.0)

## (v6.34) Play the open trial screen with the keys (arrows and WASD): every arrow, or (`miss`) the
## first right and the second wrong; `shot_name`: a shot half way. Returns the result line.
func play_trial(miss: bool, shot_name: String = "") -> String:
	var tr: TrialScreen = app.ui.menu.trial
	await wait_until(func() -> bool: return tr.trial.state == "go", 5.0)
	var keys := {"up": KEY_UP, "down": KEY_S, "left": KEY_LEFT, "right": KEY_D}
	var seq := tr.trial.sequence
	for i in seq.size():
		if miss and i == 1:
			await key(keys["up" if seq[i] != "up" else "down"])
			break
		if shot_name != "" and i == seq.size() / 2:
			await shot(shot_name)
		await key(keys[seq[i]])
	await frames(3)
	var result := tr.status_text
	if shot_name != "":
		await shot(shot_name + "_fitted")
	await wait_until(func() -> bool: return not tr.visible, 5.0)
	await frames(4)
	return result


func upgrades() -> void:
	var menu: MainMenu = app.ui.menu
	var g: GaragePage = menu.garage
	var msg: Label = app.message.text_l
	var tid := "rookie-oval"
	var full := PackedInt32Array([10, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5])
	check(UiData.money() == 0 and SaveData.owned_cars() == PackedStringArray(["racer"]) and Upgrades.is_stock(SaveData.get_upgrades("racer")),
		"a new career: $0, the Racer, stock")
	await pick(tid, "racer")
	await key(KEY_U)
	await frames(10)
	var worth := PackedStringArray(g.list.rows.map(func(r: Dictionary) -> String: return String(r.value)))
	check(menu.page() == g and g.list.rows.size() == 11 and worth[0] == UiFormat.money(Upgrades.price("racer", "engine", 1)) and worth[1] == "Engine 5" and worth[3] == "Nitro 5" and
		worth[9] == "Weight 5" and g.buy_btn.disabled and on_screen([g.list, g.side, g.buy_btn, g.stand, g.strip]),
		"U: the garage with the Racer's eleven parts (%s), all on screen; the button reads \"%s\"" % [", ".join(worth), g.buy_btn.text])
	# the Kestrel (not yours): no prices on its parts, the button sells the car
	while UiData.picked_car() != "kestrel":
		await key(KEY_C)
	await frames(4)
	check(g.list.rows.all(func(r: Dictionary) -> bool: return r.value == "") and g.level_l.text == "Not yours yet" and g.buy_btn.text == "Need $10,000 more", "the Kestrel (not yours): no prices; the button reads \"%s\"" % g.buy_btn.text)
	while UiData.picked_car() != "racer":
		await key(KEY_C)
	await key(KEY_ESCAPE)
	await frames(4)
	check(menu.page() == menu.track_page, "Esc: back to the tracks")
	# the stock Racer: the author run
	var track: BuiltTrack = app.tracks[0]
	var medals := Medals.medal_times(track, "racer")
	var run: Dictionary = medals.run
	await start_race()
	var m: Node = app.mode
	if not check(m != app.menu_mode and (m.get("car") as Car).spec == Cars.spec("racer"), "a time trial in the stock Racer"):
		return
	autopilot(float(run.aLat), float(run.lookK))
	fast(true)
	await wait_until(func() -> bool: return m.get("phase") == "finished", 600.0)
	fast(false)
	stop_autopilot()
	var t0: float = (m.get("race") as RaceState).finish_time
	var w0: int = int((m.get("score") as ScoreState).counts.wall_hits)
	check(absf(t0 - float(medals.author)) < 0.0005, "the stock Racer's author run: %s (the author time %s)" % [RaceState.format_time(t0), RaceState.format_time(float(medals.author))])
	await leave_race()
	await frames(10)
	# money (the terminal), then every level of every part with Enter
	await key(KEY_QUOTELEFT)
	var need := Upgrades.car_total("racer")
	var s1 := Upgrades.price("racer", "supercharger", 1)
	need += s1 - s1 / 2 # (v6.34: the supercharger's first trial is missed on purpose: half of level 1's price is gone)
	await type_text("money %d" % (need + 5000 - UiData.money()))
	await key(KEY_QUOTELEFT)
	await frames(6)
	await key(KEY_U)
	await frames(10)
	var money0 := UiData.money()
	check(money0 == need + 5000 and menu.page() == g and not g.buy_btn.disabled, "the terminal's money: %s; the garage's button reads \"%s\"" % [menu.top.money_l.text, g.buy_btn.text])
	await shot("upgrades_garage")
	await key(KEY_ENTER)
	await frames(4)
	check(SaveData.get_upgrades("racer")[0] == 1 and UiData.money() == money0 - Upgrades.price("racer", "engine", 1) and menu.top.money_l.text == UiFormat.money(UiData.money()) and
		not app.message.visible, "Enter: the engine at level 1, %s left" % menu.top.money_l.text)
	var presses := 1
	var trials: PackedStringArray = []
	var order := PackedStringArray()
	# (down the list; a part under another one comes after it, so everything can be bought in one go but the
	# nitro tune, the aero tune and the supercharger, whose part above them is at its top by then)
	for k in GaragePage.ORDER.size():
		var pid: String = GaragePage.ORDER[k]
		if k > 0:
			await key(KEY_DOWN)
		order.append(g.part)
		while int(GaragePage.part_state("racer", pid).level) < Upgrades.max_level(pid) and presses < 90:
			if not bool(GaragePage.part_state("racer", pid).open):
				break
			await key(KEY_ENTER)
			await frames(3)
			presses += 1
			if app.message.asking:
				if trials.is_empty():
					await shot("upgrades_trial_ask")
				await key(KEY_ENTER)
				await frames(3)
			if menu.trial.visible:
				# (v6.34) the supercharger's trial: the first try misses on purpose (half back), the rest are played
				var lv := int(GaragePage.part_state("racer", pid).level) + 1
				var tshot := "" if lv < 5 else String({supercharger = "upgrades_trial", aero = "upgrades_aero_trial", nitrotune = "upgrades_nitro_trial"}.get(pid, ""))
				trials.append(await play_trial(trials.is_empty(), tshot))
				if app.message.visible and not app.message.asking:
					await shot("upgrades_trial_missed")
					await key(KEY_ENTER)
					await frames(3)
	await frames(6)
	check(order == PackedStringArray(GaragePage.ORDER) and SaveData.get_upgrades("racer") == full and g.list.rows.all(func(r: Dictionary) -> bool: return r.value == "Full") and
		not g.buy_btn.visible and UiData.money() == 5000 and presses == 81 and trials.size() == 16 and Array(trials).count("FITTED") == 15 and trials[0] == "MISSED: WRONG ARROW",
		"down the list with Enter: %d presses, every part at its top (the supercharger after six trials, the first missed on purpose: \"%s\", %s of %s back; the aero tune and the nitro tune after five each), the list reads Full, %s left" % [
		presses, trials[0] if not trials.is_empty() else "-", UiFormat.money(s1 / 2), UiFormat.money(s1), UiFormat.money(UiData.money())])
	var b0: Dictionary = UiData.car_info("racer").bars
	var bu := Upgrades.bars("racer", full)
	check(float(bu.speed) > float(b0.speed) and float(bu.grip) > float(b0.grip) and float(bu.acceleration) > float(b0.acceleration) and float(bu.nitro) > float(b0.nitro) and
		g.stand.model != null and g.stand.model.levels == full,
		"the Racer's bars: speed %.2f -> %.2f, acceleration %.2f -> %.2f, grip %.2f -> %.2f, nitro %.2f -> %.2f; the car on the stand has it all" % [
		float(b0.speed), float(bu.speed), float(b0.acceleration), float(bu.acceleration), float(b0.grip), float(bu.grip), float(b0.nitro), float(bu.nitro)])
	await shot("upgrades_max")
	await key(KEY_ESCAPE)
	await frames(4)
	# the upgraded Racer, the same autopilot: faster than the author time
	await start_race()
	m = app.mode
	if not check(m != app.menu_mode and (m.get("car") as Car).spec == Upgrades.spec("racer", full), "a time trial in the upgraded Racer"):
		return
	autopilot(float(run.aLat), float(run.lookK))
	fast(true)
	await wait_until(func() -> bool: return (m.get("race") as RaceState).time >= 20.0, 120.0)
	fast(false)
	await frames(20)
	await shot("upgrades_race")
	fast(true)
	await wait_until(func() -> bool: return m.get("phase") == "finished", 600.0)
	fast(false)
	stop_autopilot()
	await frames(30)
	var t3: float = (m.get("race") as RaceState).finish_time
	var fs: Dictionary = m.get("finish_state")
	var rec := SaveData.get_record(tid, "racer")
	# (the autopilot keeps the stock car's author settings: its corner speeds don't use the extra grip, and the
	# quicker car arrives at the corners faster, so it gains less than a sweep tuned for it would)
	var w3: int = int((m.get("score") as ScoreState).counts.wall_hits)
	check(t3 < t0 * 0.995 and fs.get("medal", {}).get("got") == "author" and absf(float(rec.time) - t3) < 1e-9 and rec.up == full,
		"the upgraded Racer, the same autopilot (the author run's settings): %s against %s stock (%.1f %% quicker; the author time stays %s); the record keeps the levels; wall contacts %d (stock %d)" % [
		RaceState.format_time(t3), RaceState.format_time(t0), (1.0 - t3 / t0) * 100.0, RaceState.format_time(float(medals.author)), w3, w0])
	await results_up()
	await frames(10)
	await shot("upgrades_finish")
	# R: the upgraded run's ghost replays it
	await key(KEY_R)
	autopilot(float(run.aLat), float(run.lookK))
	fast(true)
	var worst := [0.0]
	var seen := [0]
	var probe := func() -> bool:
		var pb: Replay.GhostPlayer = m.get("pb")
		var c: Car = m.get("car")
		var s: int = m.get("race_step")
		if s > 0 and pb != null and pb.pose(float(s)):
			worst[0] = maxf(worst[0], Vector3(pb.car.x - c.x, pb.car.y - c.y, pb.car.z - c.z).length())
			seen[0] += 1
		return s > 60 * 25 or m.get("phase") == "finished"
	await wait_until(probe, 300.0)
	fast(false)
	stop_autopilot()
	check(seen[0] > 20 and worst[0] < 0.03, "R: the upgraded run's ghost replays it: %d frames, at most %.3f m from the car" % [seen[0], worst[0]])
	await leave_race()
	await frames(6)
	check(app.mode == app.menu_mode, "back on the menu")


# ---------------------------------------------------------------- the garage (v6.43.0, v7.0.0)

## The garage: U opens it for the picked car (upgraded and dressed up): the car on its
## turntable in that configuration, turning; the list with what the shut parts need; the looks with the keys and the
## mouse, kept in the save for that car; C another car (the stand follows); Esc back; then from the car
## page (its Garage button) and back; a time trial: the car in the race wears the looks.
func garage_run() -> void:
	var menu: MainMenu = app.ui.menu
	var g: GaragePage = menu.garage
	var st: CarStand = g.stand
	var car := str(opts.get("car", "thunder"))
	var cname := String(Cars.get_car(car).name)
	var lv := PackedInt32Array([10, 6, 4, 2, 5, 0, 3, 5, 2, 3, 0])
	SaveData.set_upgrades(car, lv)
	SaveData.set_look(car, "livery", 1)
	SaveData.set_look(car, "glow", 1)
	SaveData.add_money(150000)
	await pick(str(opts.get("track", "seaside-stunts")), car)
	await key(KEY_U)
	await frames(6)
	var m: CarModel = st.model
	check(menu.page() == g and m != null and st.car_id == car and m.levels == lv and m.upgrade_mesh != null and int(m.looks.livery) == 1 and m.glow_decal != null and
		g.name_l.text == cname and g.note() == "40 of 80 upgrade levels",
		"U: the garage for the %s (%s), the car on its stand with its upgrades' parts, stripes and a cyan underglow" % [cname, g.note()])
	var a0 := st.angle()
	await frames(90)
	check(absf(angle_difference(a0, st.angle())) > 0.05, "the stand turns (%.2f -> %.2f rad)" % [a0, st.angle()])
	var rows: Array = g.list.rows
	check(rows[0].value == "Full" and rows[1].value == UiFormat.money(Upgrades.price(car, "supercharger", 1)) and rows[3].value == "Nitro 5" and rows[4].pips == [6, 10],
		"the parts: the engine full, the supercharger at %s, the nitro tune needs Nitro 5, the tyres at 6 of 10" % rows[1].value)
	check(on_screen([g.list, g.side, g.strip, st]), "the parts, the panel, the cars and the car on screen")
	await shot("garage")
	# (v7.4) a level bought shows on the car at once: the suspension's third brings its gas bottles
	for i in GaragePage.ORDER.find("suspension"):
		await key(KEY_DOWN)
	await frames(3)
	var tri0: int = m.triangles()
	await key(KEY_ENTER)
	await frames(4)
	m = st.model
	lv[8] = 3
	check(g.part == "suspension" and SaveData.get_upgrades(car) == lv and m.levels == lv and m.triangles() > tri0,
		"Enter buys the suspension's third level: the car on the stand shows it (%d triangles before, %d after)" % [tri0, m.triangles()])
	await shot("garage_bought")
	# the looks: with the keys (→ in the paints seven times, down to the liveries, → once), then the mouse
	await key(KEY_TAB)
	await frames(4)
	for i in 7:
		await key(KEY_RIGHT)
	var paint := int(SaveData.get_looks(car).paint)
	for i in 6:
		if g.at == g.livery_c:
			break
		await key(KEY_DOWN)
	var at_livery: bool = g.at == g.livery_c
	await key(KEY_RIGHT)
	var livery := int(SaveData.get_looks(car).livery)
	await click_option(g.glow_c, 3)
	await click_option(g.paint_c, 7)
	await frames(4)
	var lk := SaveData.get_looks(car)
	m = st.model
	check(g.view == "looks" and paint == 7 and at_livery and livery != 1 and int(lk.glow) == 3 and int(lk.paint) == 7 and int(m.looks.paint) == 7 and int(m.looks.glow) == 3,
		"Tab: the looks; the keys (paint %d, livery %d) and the mouse change them (%s), the car on the stand wears them (paint %d, underglow %d)" % [paint, livery, Looks.text(lk), int(m.looks.paint), int(m.looks.glow)])
	check(on_screen([g.paint_c, g.livery_c, g.glow_c]), "the looks on screen")
	await shot("garage_looks")
	await key(KEY_TAB)
	# C: the next car; the stand follows
	await key(KEY_C)
	await frames(4)
	var next := UiData.picked_car()
	check(next != car and st.car_id == next and g.name_l.text == String(Cars.get_car(next).name), "C: the next car (%s) on the stand" % next)
	await key(KEY_C, true)
	await key(KEY_ESCAPE)
	await frames(4)
	check(menu.page() == menu.track_page and UiData.picked_car() == car, "Esc: back to the tracks with the %s" % cname)
	# from the car page: the Garage button; Esc back to the car page
	await key(KEY_ENTER)
	await key(KEY_1)
	await key(KEY_ENTER)
	await frames(4)
	var page: CarPage = menu.car_page
	await click(page.garage_btn)
	await frames(4)
	var over: bool = menu.page() == g
	await key(KEY_ESCAPE)
	await frames(3)
	check(over and menu.page() == page, "the car page's Garage button: the garage, Esc: back to the car page")
	# (v7.3) the set-up kept as a preset under a name typed in, loaded on the next track with its key, and on
	# this one again with a click
	await click_option(page.tyres_c, 0)
	await click_option(page.wing_c, 1)
	await shot("garage_setup")
	await key(KEY_P)
	await wait_until(func() -> bool: return menu.presets.visible, 5.0)
	await frames(10)
	var given := menu.presets.field.text
	await type_text("Jumps", false)
	await shot("garage_preset")
	await key(KEY_ENTER)
	await frames(4)
	var kept: Dictionary = SaveData.get_presets(car)[0]
	check(given == "Sprint" and not menu.presets.visible and menu.page() == page and kept == {name = "Jumps", wing = 1, compound = 0}, "P: the set-up is kept as %s (%s was written in)" % [kept.get("name", "nothing"), given])
	var here := page.track_id
	for k: Key in [KEY_ESCAPE, KEY_ESCAPE, KEY_RIGHT, KEY_ENTER, KEY_1, KEY_ENTER]:
		await key(k)
	await frames(4)
	var stock := SaveData.get_setup(car, page.track_id)
	await key(KEY_1)
	await frames(4)
	check(menu.page() == page and page.track_id != here and stock == {wing = 5, compound = 1} and SaveData.get_setup(car, page.track_id) == {wing = 1, compound = 0} and bool(page.presets_c.items[0].on),
		"1 loads it on %s (it was %s)" % [page.track_id, PresetScreen.words(stock, 3)])
	for k: Key in [KEY_ESCAPE, KEY_ESCAPE, KEY_LEFT, KEY_ENTER, KEY_1, KEY_ENTER]:
		await key(k)
	await click_option(page.tyres_c, 2)
	await click(page.presets_c, page.presets_c.item_rect(0).get_center())
	await frames(4)
	check(page.track_id == here and SaveData.get_setup(car, here) == {wing = 1, compound = 0} and int(page.tyres_c.value) == 0, "a click loads it on %s" % here)
	await wait_until(func() -> bool: return not app.building_track(), 60.0)
	await key(KEY_ENTER)
	await frames(30)
	var pm: Node = app.mode
	if not check(pm != app.menu_mode and pm.get("model") != null, "Enter starts the time trial"):
		return
	var model: CarModel = pm.get("model")
	var mat := model.get("_mat") as ShaderMaterial
	check(model.looks == lk and model.glow_light != null and model.glow_decal != null and mat != null and int(mat.get_shader_parameter("livery")) == int(lk.livery),
		"the %s in the race wears them: the paint, the livery in its shader, the underglow under it" % cname)
	check(int(pm.get("compound")) == 0 and model.levels[Upgrades.index_of("wing")] == 1, "and it drives on the preset: soft tyres, wing %d" % model.levels[Upgrades.index_of("wing")])
	var md := Medals.medal_times(pm.get("track"), car)
	autopilot(float(md.run.aLat), float(md.run.lookK), false)
	await game_seconds(float(opts.get("drive_s", "5")))
	await shot("garage_race")
	stop_autopilot()
	await leave_race()
	await frames(10)
	check(app.mode == app.menu_mode, "out of it: back on the menu")


# ---------------------------------------------------------------- sound and music (v6.12.0)

## One bus tapped with an AudioEffectCapture (`pre`: in front of the bus's other effects, the
## Master's limiter; else after them). A bus's effects run before its own volume and mute: the
## Music, SFX and Engine taps hear their bus before its volume, the Master tap the mix of the
## three after their volumes but before the master volume (the output's level is the Master tap's
## plus GameAudio.volume_db(vol_master); AudioServer's Master peak meter is after it). Every frame drain() takes what was mixed since: its RMS and peak, and while
## `keep` the samples as mono at half the mix rate (pairs averaged).
class Tap:
	var bus := ""
	var cap := AudioEffectCapture.new()
	var keep := false
	var samples := PackedFloat32Array()
	var rms := 0.0
	var peak := 0.0
	var got := 0
	var _odd := false
	var _half := 0.0

	func _init(p_bus: String, pre: bool = false) -> void:
		bus = p_bus
		cap.buffer_length = 2.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), cap, 0 if pre else -1)

	func remove() -> void:
		var b := AudioServer.get_bus_index(bus)
		for k in AudioServer.get_bus_effect_count(b):
			if AudioServer.get_bus_effect(b, k) == cap:
				AudioServer.remove_bus_effect(b, k)
				return

	func drain() -> void:
		var n := cap.get_frames_available()
		got = n
		rms = 0.0
		peak = 0.0
		if n <= 0:
			return
		var buf := cap.get_buffer(n)
		var s2 := 0.0
		var pk := 0.0
		for v: Vector2 in buf:
			s2 += v.x * v.x + v.y * v.y
			pk = maxf(pk, maxf(absf(v.x), absf(v.y)))
			if keep:
				var m := (v.x + v.y) * 0.5
				if _odd:
					samples.append((_half + m) * 0.5)
				else:
					_half = m
				_odd = not _odd
		rms = sqrt(s2 / (2.0 * n))
		peak = pk


## Runs last in every frame: drains the taps, then calls on_frame (the scenario's log).
class Probe extends Node:
	var taps: Array = []
	var on_frame: Callable

	func _init() -> void:
		process_priority = 2000000
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_d: float) -> void:
		for t: Tap in taps:
			t.drain()
		if on_frame.is_valid():
			on_frame.call()


## The audio run's state: the taps, the frame log, the sounds played and where each part began.
var _au := {}
const AU_COLS := ["frame", "part", "phase", "rpm", "gear", "speed", "slip", "dust", "snow", "splits", "wall_hits",
	"mix_rms", "mix_peak", "pre_peak", "out_peak_db", "engine_rms", "sfx_rms", "music_rms", "engine_n",
	"gravel", "snow_lvl", "squeal", "wind", "scrape", "nitro", "boost", "limiter", "music_db", "t_game", "t_audio", "spool"]
const COL_T_GAME := 28
const COL_T_AUDIO := 29
const COL_SPOOL := 30


func audio_run() -> void:
	var a: GameAudio = app.audio
	var out := out_dir
	var rate := AudioServer.get_mix_rate()
	var movie := Engine.get_write_movie_path() != ""
	print("AUDIO mix rate %d Hz, %s, %s" % [rate, "Movie Maker (lockstep) " + Engine.get_write_movie_path() if movie else "real time (no Movie Maker)",
		AudioServer.get_output_device()])
	var names := PackedStringArray()
	for i in AudioServer.bus_count:
		names.append("%s -> %s" % [AudioServer.get_bus_name(i), AudioServer.get_bus_send(i)] if i > 0 else AudioServer.get_bus_name(i))
	check(AudioServer.get_bus_index("Music") > 0 and AudioServer.get_bus_index("SFX") > 0 and AudioServer.get_bus_index("Engine") > 0,
		"the buses: %s" % ", ".join(names))
	var lim := AudioServer.get_bus_effect(0, 0)
	check(lim is AudioEffectHardLimiter, "a hard limiter on Master (ceiling %.1f dB)" % (lim as AudioEffectHardLimiter).ceiling_db if lim is AudioEffectHardLimiter else "no limiter")
	# the taps: Master before and after the limiter, Music, SFX and Engine
	var taps := {"pre": Tap.new("Master", true), "mix": Tap.new("Master"), "music": Tap.new("Music"), "sfx": Tap.new("SFX"), "engine": Tap.new("Engine")}
	var rec := AudioEffectRecord.new()
	rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, rec, -1)
	var probe := Probe.new()
	probe.taps = taps.values()
	_au = {"rows": [], "events": [], "seen": -1, "part": 0, "taps": taps, "parts": {}, "t_game": 0.0, "f0": Engine.get_process_frames(),
		"w0": Time.get_ticks_usec(), "lockstep": movie}
	probe.on_frame = _audio_log
	root.add_child(probe)
	# ---- the menu: its music, then the clicks
	await wait_until(func() -> bool: return a.music_name == "menu", 10.0)
	await game_seconds(1.5) # (the music fades in)
	_audio_part("menu")
	rec.set_recording_active(true)
	await game_seconds(8.0)
	rec.set_recording_active(false)
	_save_clip(rec, out.path_join("menu_music.wav"))
	var mm := _audio_stats("menu")
	print("AUDIO menu music (8 s, master %.0f%%, music %.0f%%): mix RMS %.1f dBFS, peak %.1f dBFS; heard (after the master volume) RMS %.1f dBFS" % [
		float(UiData.get_setting("vol_master")) * 100.0, float(UiData.get_setting("vol_music")) * 100.0,
		mm.mix_rms_db, mm.mix_peak_db, mm.mix_rms_db + GameAudio.volume_db(float(UiData.get_setting("vol_master")))])
	check(mm.covered > 0.9 and mm.mix_rms_db > -40.0 and mm.mix_rms_db < -12.0 and mm.music_rms_db > -45.0,
		"the menu music plays: RMS %.1f dBFS, %.0f%% of the time has sound" % [mm.mix_rms_db, mm.covered * 100.0])
	check(mm.mix_peak < 0.95, "the menu: no clipping (peak %.3f)" % mm.mix_peak)
	var n0 := a.total
	await key(KEY_C)
	await frames(3)
	check(_sounds_since(n0).has("ui_move"), "a car change on the menu clicks (ui_move)")
	# ---- the settings' sliders with the keys
	var menu: MainMenu = app.ui.menu
	var st: SettingsPage = menu.settings
	n0 = a.total
	await key(KEY_O)
	await frames(4)
	check(menu.page() == st and _sounds_since(n0).has("ui_confirm"), "O opens the settings (ui_confirm)")
	while st.part != "sound":
		await key(KEY_DOWN)
	await key(KEY_RIGHT)
	check(st.at == st.controls.get("vol_master") and on_screen(st.controls.values()), "down to Sound, right: the volumes, all on screen")
	n0 = a.total
	var v_master := float(UiData.get_setting("vol_master"))
	await key(KEY_LEFT)
	await frames(2)
	var mi := AudioServer.get_bus_index("Master")
	var v1 := float(UiData.get_setting("vol_master"))
	check(is_equal_approx(v1, v_master - 0.1) and is_equal_approx(AudioServer.get_bus_volume_db(mi), GameAudio.volume_db(v1))
		and _sounds_since(n0).has("ui_move"), "left on Everything: %d%% -> %d%% (Master bus %.1f dB), a click at the new level" % [
		roundi(v_master * 100.0), roundi(v1 * 100.0), AudioServer.get_bus_volume_db(mi)])
	await key(KEY_RIGHT)
	check(is_equal_approx(float(UiData.get_setting("vol_master")), v_master), "right: back to %d%%" % roundi(v_master * 100.0))
	await key(KEY_DOWN) # Music
	var v_music := float(UiData.get_setting("vol_music"))
	var steps := roundi(v_music * 10.0)
	for i in steps + 1: # (the last one stays at Off)
		await key(KEY_LEFT)
	_audio_part("music_off")
	await game_seconds(0.8)
	var off_stats := _audio_stats("music_off", 0.4)
	check(float(UiData.get_setting("vol_music")) == 0.0 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) and off_stats.mix_rms_db < -60.0,
		"Music down to Off: the Music bus is muted, the mix is silent (%.0f dBFS)" % off_stats.mix_rms_db)
	for i in steps:
		await key(KEY_RIGHT)
	check(is_equal_approx(float(UiData.get_setting("vol_music")), v_music), "and back up to %d%% with the keys" % roundi(v_music * 100.0))
	await frames(30)
	await shot("audio_settings")
	# the window to the background: everything is muted; back to the front: heard again
	_audio_part("background")
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await game_seconds(0.5)
	var bg_peak: float = _audio_stats("background", 0.3).out_peak_db
	var muted := AudioServer.is_bus_mute(mi) and a.muted_in_background()
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_audio_part("foreground")
	await game_seconds(0.5)
	var fg_peak: float = _audio_stats("foreground", 0.3).out_peak_db
	check(muted and bg_peak < -100.0 and fg_peak > -40.0 and not AudioServer.is_bus_mute(mi),
		"in the background the output is silent (peak %.0f dB), in front it plays again (peak %.1f dB)" % [bg_peak, fg_peak])
	n0 = a.total
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(menu.page() == menu.track_page and _sounds_since(n0).has("ui_back"), "Esc, Esc closes the settings (ui_back)")
	# ---- race 1: Seaside Stunts with the Drifter (turbo four): countdown, jumps, checkpoints, finish
	if str(opts.get("race1", "")) != "none":
		await _audio_race(str(opts.get("race1", "seaside-stunts")), str(opts.get("car1", "drifter")), "race1", true)
	# ---- race 2: Mountain Pass with the Dune: gravel and snow
	if str(opts.get("race2", "")) != "none":
		await _audio_race(str(opts.get("race2", "mountain-pass")), str(opts.get("car2", "dune")), "race2", true)
	# ---- a wall: Rookie Oval with the Thunder, full throttle and full lock into the barrier
	await _audio_wall(str(opts.get("car3", "thunder")))
	# ---- the AI opponent's car: positional
	await _audio_ai()
	# back on the menu: the menu music again, no car sounds
	await game_seconds(2.0)
	check(app.mode == app.menu_mode and a.music_name == "menu", "back on the menu: its music again (%s, %s)" % [app.mode.name if app.mode != null else "-", a.music_name])
	_write_audio_log(out.path_join("audio_frames.csv"), out.path_join("audio_events.csv"))
	for t: Tap in taps.values():
		t.remove()
	for k in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, k) == rec:
			AudioServer.remove_bus_effect(0, k)
			break
	probe.queue_free()


## Wait `s` seconds of game time (Movie Maker: exactly s × fps frames).
func game_seconds(s: float) -> void:
	var t := 0.0
	while t < s:
		await process_frame
		t += app.get_process_delta_time()


func _audio_part(nm: String) -> void:
	var parts: Dictionary = _au.parts
	parts[nm] = (_au.rows as Array).size()
	_au.part = parts.size()


## The sound names played since app.audio.total was `n0`.
func _sounds_since(n0: int) -> PackedStringArray:
	return app.audio.sounds_since(n0)


## One frame of the log (Probe.on_frame).
func _audio_log() -> void:
	var t: Dictionary = _au.taps
	var f := Engine.get_process_frames()
	var m: Node = app.mode
	var car: Car = m.get("car") if m != null and m != app.menu_mode and m.get("car") is Car else null
	var ca: CarAudio = m.get("car_audio") if car != null and m.get("car_audio") is CarAudio else null
	var loose := CarAudio.loose_at(m.get("track"), car.idx) if car != null else Vector2.ZERO
	var race: RaceState = m.get("race") if car != null and m.get("race") is RaceState else null
	var lv: Dictionary = ca.levels if ca != null else {}
	var ph := ["countdown", "race", "finished"].find(str(m.get("phase"))) if car != null else -1
	var out_db := maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0))
	# the clocks: game time (what the modes step: the frame's delta, capped as the app caps it) and
	# audio time (Movie Maker: the frames at 60 fps; real time: the wall clock the driver mixes by)
	_au.t_game = float(_au.t_game) + minf(app.get_process_delta_time(), app.max_frame)
	var t_audio: float = (f - int(_au.f0)) / 60.0 if bool(_au.lockstep) else (Time.get_ticks_usec() - int(_au.w0)) / 1e6
	(_au.rows as Array).append(PackedFloat32Array([f, _au.part, ph,
		ca.engine.rpm if ca != null else 0.0, car.gear if car != null else 0, car.speed if car != null else 0.0, car.slip if car != null else 0.0,
		loose.x, loose.y, race.splits.size() if race != null else 0, car.wall_hits if car != null else 0,
		(t.mix as Tap).rms, (t.mix as Tap).peak, (t.pre as Tap).peak, out_db, (t.engine as Tap).rms, (t.sfx as Tap).rms, (t.music as Tap).rms,
		(t.engine as Tap).samples.size(),
		lv.get("gravel", 0.0), lv.get("snow", 0.0), lv.get("tyre_squeal", 0.0), lv.get("wind", 0.0), lv.get("scrape", 0.0), lv.get("nitro", 0.0),
		car.boost if car != null else 0.0, 1.0 if ca != null and ca.engine.limiter else 0.0, app.audio.music_volume_db(),
		_au.t_game, t_audio, ca.engine.spool if ca != null else 0.0]))
	# the sounds played since the last frame
	var h: Array = app.audio.history
	var seen: int = _au.seen
	var new: Array = []
	for i in range(h.size() - 1, -1, -1):
		if int(h[i][3]) <= seen:
			break
		new.push_front([int(h[i][3]), str(h[i][0])])
	(_au.events as Array).append_array(new)
	_au.seen = f


## Levels over part `nm` (from where it began, or its last `last_s` seconds): RMS in dBFS of the mix
## (Master before its volume), Music, SFX and Engine; the peaks; how much of the time had sound.
func _audio_stats(nm: String, last_s: float = -1.0, to: int = -1) -> Dictionary:
	var rows: Array = _au.rows
	var a: int = int((_au.parts as Dictionary).get(nm, 0))
	var b := rows.size() if to < 0 else to
	if last_s > 0.0 and b > 0:
		var t_end: float = rows[b - 1][COL_T_AUDIO]
		while a < b - 1 and float(rows[a][COL_T_AUDIO]) < t_end - last_s:
			a += 1
	var s := {"mix": 0.0, "music": 0.0, "sfx": 0.0, "engine": 0.0}
	var col := {"mix": 11, "music": 17, "sfx": 16, "engine": 15}
	var peak := 0.0
	var pre := 0.0
	var out_peak := -400.0
	var with_sound := 0
	for i in range(a, b):
		var r: PackedFloat32Array = rows[i]
		for k: String in s:
			s[k] += r[col[k]] * r[col[k]]
		peak = maxf(peak, r[12])
		pre = maxf(pre, r[13])
		out_peak = maxf(out_peak, r[14])
		if r[12] > 0.0005:
			with_sound += 1
	var n := maxi(1, b - a)
	var db := func(x: float) -> float: return linear_to_db(maxf(1e-10, sqrt(x / n)))
	return {"mix_rms_db": db.call(s.mix), "music_rms_db": db.call(s.music), "sfx_rms_db": db.call(s.sfx), "engine_rms_db": db.call(s.engine),
		"mix_peak": peak, "mix_peak_db": linear_to_db(maxf(1e-10, peak)), "pre_peak": pre, "out_peak_db": out_peak, "covered": float(with_sound) / n, "frames": n}


func _save_clip(rec: AudioEffectRecord, path: String) -> void:
	var w := rec.get_recording()
	if w != null:
		w.save_to_wav(path)
		print("clip ", path, " %.1f s" % w.get_length())


## A race with the medal autopilot of the author run, logged; checks what was heard.
func _audio_race(tid: String, cid: String, tag: String, finish: bool) -> void:
	var a: GameAudio = app.audio
	var taps: Dictionary = _au.taps
	var eng: Tap = taps.engine
	await pick(tid, cid)
	var medals := Medals.medal_times(Tracks.build(tid), cid)
	var run: Dictionary = medals.get("run", {"aLat": 24.0, "lookK": 1.0})
	eng.samples = PackedFloat32Array()
	eng.keep = true
	_audio_part(tag)
	var e0 := (_au.events as Array).size()
	var rec := AudioEffectRecord.new()
	rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, rec, -1)
	rec.set_recording_active(true)
	await start_race()
	var m: Node = app.mode
	if not check(m != app.menu_mode and str(m.get("car_def").id) == cid, "%s: a time trial with the %s on %s" % [tag, cid, tid]):
		return
	var ca: CarAudio = m.get("car_audio")
	check(ca != null and ca.engine.car_id == cid and not ca.positional, "%s: the car's sound (%s, %s)" % [tag, cid, ca.engine.character.get("name", "?") if ca != null else "-"])
	var theme := (m.get("track") as BuiltTrack).theme
	check(a.music_name == SoundBank.race_music(theme), "%s: the race music for the %s theme (%s)" % [tag, theme, a.music_name])
	# the countdown: hold the throttle (a free rev), then let go
	app.input.held["accelerate"] = true
	await game_seconds(1.2)
	var rev_rpm := ca.engine.rpm
	app.input.held.erase("accelerate")
	check(rev_rpm > (m.get("car") as Car).spec.idle_rpm + 1500.0,
		"%s: the throttle on the grid revs the engine (%d rpm, idle %d)" % [tag, rev_rpm, (m.get("car") as Car).spec.idle_rpm])
	var skips0 := ca.skips()
	autopilot(float(run.aLat), float(run.lookK))
	# (the limit in game time: Movie Maker runs at a few frames a second here, 1/60 s of game each)
	var race: RaceState = m.get("race")
	await wait_until(func() -> bool: return m.get("phase") == "finished" or race.time > 400.0, 6000.0)
	var done: bool = m.get("phase") == "finished"
	stop_autopilot()
	await game_seconds(3.5) # (the finish, the medal stinger, the music down)
	var dry := ca.skips() - skips0
	var lead := ca.queued()
	rec.set_recording_active(false)
	eng.keep = false
	var rows: Array = _au.rows
	var r0: int = int((_au.parts as Dictionary)[tag])
	var r1 := rows.size()
	_save_clip(rec, out_dir.path_join("%s_%s_%s.wav" % [tag, tid, cid]))
	for k in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, k) == rec:
			AudioServer.remove_bus_effect(0, k)
			break
	_save_f32(eng.samples, rate_half(), out_dir.path_join("%s_engine.wav" % tag))
	check(done, "%s: the autopilot finishes (%.1f s)" % [tag, race.time])
	# the sounds and the frames they fell on
	var ev: Array = (_au.events as Array).slice(e0)
	var first := {}
	var counts := {}
	for e: Array in ev:
		counts[e[1]] = int(counts.get(e[1], 0)) + 1
		if not first.has(e[1]):
			first[e[1]] = int(e[0])
	print("AUDIO %s sounds: %s" % [tag, counts])
	print("AUDIO %s car events: %s" % [tag, ca.events])
	# the game time of each frame (Movie Maker: 1/60 s a frame; real time: the frames' deltas)
	var tg := {}
	var frame_dt := PackedFloat32Array()
	for i in range(r0, r1):
		tg[int(rows[i][0])] = float(rows[i][COL_T_GAME])
		if i > r0:
			frame_dt.append(float(rows[i][COL_T_AUDIO]) - float(rows[i - 1][COL_T_AUDIO]))
	frame_dt.sort()
	var med_dt: float = frame_dt[frame_dt.size() / 2] if frame_dt.size() > 0 else 1.0
	# the engine is fed a frame ahead (CarAudio.LEAD_MAX): at fewer than ~10 fps it runs dry between
	# frames, so its pitch and the turbo are measured only when the frames keep up (Movie Maker always)
	var smooth := bool(_au.lockstep) or med_dt <= 1.0 / 30.0
	var slack := 1.0 / 60.0 + 0.002 if bool(_au.lockstep) else app.max_frame + 0.002
	print("AUDIO %s: %d frames, median %.1f ms of audio a frame%s" % [tag, r1 - r0, med_dt * 1000.0, " (Movie Maker)" if bool(_au.lockstep) else ""])
	# countdown: 3, 2, 1 a second apart, GO a second after the 1
	var beeps: Array = ev.filter(func(e: Array) -> bool: return e[1] == "count" or e[1] == "go")
	var spaced := beeps.size() == 4 and str(beeps[3][1]) == "go"
	var gaps := []
	for i in range(1, beeps.size()):
		var d: float = float(tg.get(int(beeps[i][0]), 0.0)) - float(tg.get(int(beeps[i - 1][0]), 0.0))
		gaps.append(snappedf(d, 0.001))
		spaced = spaced and absf(d - 1.0) <= slack
	check(spaced, "%s: countdown 3, 2, 1, GO: %d beeps, %s s apart" % [tag, beeps.size(), gaps])
	# gates: a chime in the frame each split was taken
	var gate_frames := []
	for i in range(r0 + 1, r1):
		if rows[i][9] > rows[i - 1][9]:
			gate_frames.append(int(rows[i][0]))
	var chimes: Array = ev.filter(func(e: Array) -> bool: return e[1] in ["checkpoint", "lap", "finish"])
	var on_time := 0
	for g: int in gate_frames:
		for c: Array in chimes:
			if absi(int(c[0]) - g) <= 1:
				on_time += 1
				break
	check(gate_frames.size() == race.splits.size() and on_time == gate_frames.size(),
		"%s: every checkpoint, lap and the finish chimes in the frame it is taken (%d of %d)" % [tag, on_time, gate_frames.size()])
	# heard: the SFX bus rises right after each cue (the 5 frames after against the 8 before)
	var rises := _rises(ev, ["count", "go", "checkpoint", "lap", "finish", "medal", "best"], r0, r1)
	print("AUDIO %s cue onsets (dB rise of the SFX bus in the 83 ms after): %s" % [tag, rises])
	var heard := 0
	var total := 0
	for k: String in rises:
		for d: float in rises[k]:
			total += 1
			if d >= 3.0:
				heard += 1
	check(total > 0 and heard >= int(ceil(total * 0.8)), "%s: the cues are heard when they play (%d of %d raise the SFX bus 3 dB or more)" % [tag, heard, total])
	# the finish: the music goes down, the stinger after it
	var fs: Dictionary = m.get("finish_state")
	if done:
		var fin := int(first.get("finish", -1))
		var sting := "medal" if bool(fs.get("medal", {}).get("new", false)) else ("best" if fs.has("record") else "")
		var after: float = float(tg.get(int(first.get(sting, -1)), -9.0)) - float(tg.get(fin, 0.0)) if sting != "" else PlayMode.STINGER_AT
		var duck_ok := float(rows[r1 - 1][27]) < PlayMode.MUSIC_DB - 6.0
		check(fin > 0 and absf(after - PlayMode.STINGER_AT) <= slack and duck_ok,
			"%s: finish, then the %s stinger %.3f s later; the music down to %.1f dB" % [tag, sting, after, rows[r1 - 1][27]])
	var st := _audio_stats(tag, -1.0, r1)
	var lim_frames := 0
	for i in range(r0, r1):
		if rows[i][13] > db_to_linear(GameAudio.LIMIT_DB):
			lim_frames += 1
	print("AUDIO %s levels: mix RMS %.1f dBFS (heard %.1f), engine %.1f, SFX %.1f, music %.1f; peak %.3f after the limiter, %.3f before (the limiter works in %.1f%% of the frames)" % [
		tag, st.mix_rms_db, st.mix_rms_db + GameAudio.volume_db(float(UiData.get_setting("vol_master"))), st.engine_rms_db, st.sfx_rms_db, st.music_rms_db,
		st.mix_peak, st.pre_peak, 100.0 * lim_frames / maxf(1, r1 - r0)])
	check(st.covered > 0.98 and st.mix_rms_db > -32.0 and st.mix_rms_db < -8.0, "%s: not silent, sane level (mix RMS %.1f dBFS)" % [tag, st.mix_rms_db])
	check(st.mix_peak <= db_to_linear(GameAudio.LIMIT_DB) + 0.01, "%s: no clipping (peak %.3f, the limiter's ceiling %.3f)" % [tag, st.mix_peak, db_to_linear(GameAudio.LIMIT_DB)])
	# the engine's pitch follows the rpm
	print("AUDIO %s engine buffer: %.0f ms rendered ahead at the end, ran dry %d times in the race" % [tag, lead * 1000.0, dry])
	if smooth:
		check(dry == 0 and lead <= CarAudio.LEAD_MAX, "%s: the engine never runs dry and is rendered %.0f ms ahead" % [tag, lead * 1000.0])
	var pt := _pitch_track(eng.samples, rows, r0, r1, int(ca.engine.character.cylinders))
	print("AUDIO %s engine pitch: %d windows, lag %d frames: firing frequency %.1f dB above its neighbours (median); %.0f%% of windows >= 6 dB, %.0f%% of the %d windows just after a gear change; %d upshifts, the pitch drops at %d" % [
		tag, pt.windows, pt.lag, pt.median_db, pt.share * 100.0, pt.shift_share * 100.0, pt.shift_windows, pt.upshifts, pt.drops])
	if smooth:
		check(pt.windows > 50 and pt.share >= 0.8, "%s: the engine sounds at the firing frequency of the sim's rpm (%.0f%% of %d windows)" % [tag, pt.share * 100.0, pt.windows])
		check(pt.upshifts == 0 or (pt.shift_share >= 0.7 and pt.drops >= int(ceil(pt.upshifts * 0.7))),
			"%s: through the gear changes too (%d upshifts, the pitch drops at %d)" % [tag, pt.upshifts, pt.drops])
	else:
		print("AUDIO %s: the engine's pitch is not checked: %.0f ms frames (run it under Movie Maker)" % [tag, med_dt * 1000.0])
	# the ground under the car
	var on_dirt := [0, 0.0]
	var on_snow := [0, 0.0]
	var on_road := [0, 0.0, 0.0]
	for i in range(r0, r1):
		var r: PackedFloat32Array = rows[i]
		if r[2] != 1.0 or r[5] < 15.0:
			continue
		if r[7] > 0.9:
			on_dirt[0] += 1
			on_dirt[1] += r[19]
		elif r[8] > 0.9:
			on_snow[0] += 1
			on_snow[1] += r[20]
		elif r[7] + r[8] < 0.05:
			on_road[0] += 1
			on_road[1] += r[19]
			on_road[2] += r[20]
	if on_dirt[0] > 0 or on_snow[0] > 0:
		print("AUDIO %s ground: dirt %d frames (gravel %.2f), snow %d frames (snow %.2f), asphalt %d frames (gravel %.3f, snow %.3f)" % [
			tag, on_dirt[0], on_dirt[1] / maxf(1, on_dirt[0]), on_snow[0], on_snow[1] / maxf(1, on_snow[0]), on_road[0],
			on_road[1] / maxf(1, on_road[0]), on_road[2] / maxf(1, on_road[0])])
		check((on_dirt[0] == 0 or on_dirt[1] / on_dirt[0] > 0.25) and (on_snow[0] == 0 or on_snow[1] / on_snow[0] > 0.25)
			and on_road[1] / maxf(1, on_road[0]) < 0.02 and on_road[2] / maxf(1, on_road[0]) < 0.02,
			"%s: gravel crunch on the dirt, snow on the snow, neither on asphalt" % tag)
	if int(ca.events.get("land", 0)) > 0 or tid == "seaside-stunts":
		check(int(ca.events.get("land", 0)) > 0 and int(counts.get("land", 0)) > 0, "%s: landings thump (%d)" % [tag, int(ca.events.get("land", 0))])
	if float(ca.engine.character.get("turbo", 0.0)) > 0.0:
		var spool := 0.0
		for i in range(r0, r1):
			spool = maxf(spool, rows[i][COL_SPOOL])
		print("AUDIO %s turbo: spool up to %.2f, %d blow-offs" % [tag, spool, int(counts.get("blowoff", 0))])
		if smooth:
			check(int(counts.get("blowoff", 0)) > 0, "%s: the turbo blows off on a lift (%d, spool up to %.2f)" % [tag, int(counts.get("blowoff", 0)), spool])
	var boosted := 0
	var nitro_lvl := 0.0
	for i in range(r0, r1):
		if rows[i][26] > 0.3:
			boosted += 1
		nitro_lvl = maxf(nitro_lvl, rows[i][25])
	if boosted > 0:
		check(int(counts.get("nitro_on", 0)) > 0 and nitro_lvl > 0.2, "%s: the nitro lights (%d) and rushes (loop up to %.2f)" % [tag, int(counts.get("nitro_on", 0)), nitro_lvl])
	var wind := 0.0
	for i in range(r0, r1):
		wind = maxf(wind, rows[i][22])
	check(wind > 0.2, "%s: wind with speed (up to %.2f)" % [tag, wind])
	var ep: Node = ca.get("_engine_player")
	await leave_race()
	_audio_part(tag + "_menu")
	await game_seconds(0.5)
	var after := _audio_stats(tag + "_menu", 0.3)
	check(app.mode == app.menu_mode and (not is_instance_valid(ep) or not bool(ep.get("playing"))) and after.engine_rms_db < -80.0 and a.music_name == "menu",
		"%s: out of the race: the engine stops (%.0f dBFS), the menu music comes back" % [tag, after.engine_rms_db])


func rate_half() -> float:
	return AudioServer.get_mix_rate() * 0.5


## Save mono float samples as a 32-bit float WAV (the analysis reads it).
func _save_f32(buf: PackedFloat32Array, rate: float, path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	var data := buf.to_byte_array()
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + data.size())
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(3) # IEEE float
	f.store_16(1)
	f.store_32(int(rate))
	f.store_32(int(rate) * 4)
	f.store_16(4)
	f.store_16(32)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(data.size())
	f.store_buffer(data)
	f.close()
	print("engine audio ", path, " %.1f s" % (buf.size() / rate))


## The rise of the SFX bus (dB) right after each sound named in `names`: the loudest of the 5
## frames after it against the RMS of the 8 frames before.
func _rises(ev: Array, names: Array, r0: int, r1: int) -> Dictionary:
	var rows: Array = _au.rows
	var at := {}
	for i in range(r0, r1):
		at[int(rows[i][0])] = i
	var out := {}
	for e: Array in ev:
		if not (e[1] in names) or not at.has(int(e[0])):
			continue
		var i: int = at[int(e[0])]
		if i - 8 < r0 or i + 6 > r1:
			continue
		var before := 0.0
		for k in range(i - 8, i):
			before += rows[k][16] * rows[k][16]
		before = sqrt(before / 8.0)
		var after := 0.0
		for k in range(i + 1, i + 6):
			after = maxf(after, rows[k][16])
		if not out.has(e[1]):
			out[e[1]] = []
		(out[e[1]] as Array).append(snappedf(linear_to_db(maxf(after, 1e-9)) - linear_to_db(maxf(before, 1e-9)), 0.1))
	return out


## Goertzel power of `n` samples of `s` from `a` (Hann window) at `f` Hz (`rate`).
static func _goertzel(s: PackedFloat32Array, a: int, n: int, f: float, rate: float) -> float:
	var w := TAU * f / rate
	var c := 2.0 * cos(w)
	var s1 := 0.0
	var s2 := 0.0
	var k := TAU / (n - 1)
	for i in n:
		var s0 := s[a + i] * (0.5 - 0.5 * cos(k * i)) + c * s1 - s2
		s2 = s1
		s1 = s0
	return s1 * s1 + s2 * s2 - c * s1 * s2


## Does the engine's sound follow the sim's rpm? Every 0.25 s of driving, a window of the Engine bus
## (85-170 ms) is measured at the firing frequency of the rpm logged `lag` frames earlier
## (EngineVoice.firing_hz) and 2.5 semitones either side; the firing frequency should stand out.
## The lag (the generator's lead and the mix) is the one that fits best over the first windows.
## Upshifts: the pitch 0.15 s before against 0.25 s after (it should drop).
func _pitch_track(s: PackedFloat32Array, rows: Array, r0: int, r1: int, cyl: int) -> Dictionary:
	var rate := rate_half()
	var cand := []
	for i in range(r0 + 30, r1 - 30, 15):
		var r: PackedFloat32Array = rows[i]
		if r[2] == 1.0 and r[3] > 1500.0:
			cand.append(i)
	var shift_rows := {}
	var upshifts := []
	for i in range(r0 + 1, r1):
		if rows[i][2] == 1.0 and rows[i][4] > rows[i - 1][4] and rows[i - 1][4] >= 1.0:
			upshifts.append(i)
			for k in range(i, mini(r1, i + 24)):
				shift_rows[k] = true
	var prom := func(i: int, lag: int) -> float:
		var rpm: float = rows[i - lag][3]
		var f0 := EngineVoice.firing_hz(cyl, rpm)
		var n := clampi(int(12.0 * rate / f0), 2048, 4096)
		var c := int(rows[i][18]) - n / 2
		if c < 0 or c + n >= s.size():
			return -999.0
		var p0 := _goertzel(s, c, n, f0, rate)
		var pl := _goertzel(s, c, n, f0 * pow(2.0, -2.5 / 12.0), rate)
		var ph := _goertzel(s, c, n, f0 * pow(2.0, 2.5 / 12.0), rate)
		return 10.0 * log(maxf(p0, 1e-20) / maxf(0.5 * (pl + ph), 1e-20)) / log(10.0)
	var best_lag := 4
	var best := -1e9
	for lag: int in range(1, 11):
		var sum := 0.0
		var cnt := 0
		for j in range(0, mini(cand.size(), 60)):
			var v: float = prom.call(cand[j], lag)
			if v > -900.0:
				sum += v
				cnt += 1
		if cnt > 0 and sum / cnt > best:
			best = sum / cnt
			best_lag = lag
	var vals := PackedFloat32Array()
	var good := 0
	var sw := 0
	var sgood := 0
	for i: int in cand:
		var v: float = prom.call(i, best_lag)
		if v < -900.0:
			continue
		vals.append(v)
		if v >= 6.0:
			good += 1
		if shift_rows.has(i):
			sw += 1
			if v >= 6.0:
				sgood += 1
	# the windows right after the upshifts (every one, not only those on the 0.25 s grid)
	var drops := 0
	for i: int in upshifts:
		var before := _peak_hz(s, rows, i - 9, best_lag, cyl, rate)
		var after := _peak_hz(s, rows, i + 15, best_lag, cyl, rate)
		if before > 0.0 and after > 0.0 and after < before * 0.95:
			drops += 1
		var v: float = prom.call(mini(i + 15, r1 - 31), best_lag)
		if v > -900.0:
			sw += 1
			if v >= 6.0:
				sgood += 1
	vals.sort()
	return {"windows": vals.size(), "lag": best_lag, "median_db": vals[vals.size() / 2] if vals.size() > 0 else 0.0,
		"share": float(good) / maxf(1, vals.size()), "shift_windows": sw, "shift_share": float(sgood) / maxf(1, sw),
		"upshifts": upshifts.size(), "drops": drops}


## The strongest frequency near the firing frequency of row `i` (± 40 %, 1/4-semitone steps), Hz.
func _peak_hz(s: PackedFloat32Array, rows: Array, i: int, lag: int, cyl: int, rate: float) -> float:
	if i - lag < 0 or i >= rows.size():
		return -1.0
	var f0 := EngineVoice.firing_hz(cyl, rows[i - lag][3])
	var n := 4096
	var c := int(rows[i][18]) - n / 2
	if c < 0 or c + n >= s.size() or f0 < 20.0:
		return -1.0
	var best := 0.0
	var at := -1.0
	for k in range(-24, 25):
		var f := f0 * pow(2.0, k / 48.0)
		var p := _goertzel(s, c, n, f, rate)
		if p > best:
			best = p
			at = f
	return at


## Full throttle down the straight into the first corner's barrier: the hit is heard when it happens.
func _audio_wall(cid: String) -> void:
	await pick("rookie-oval", cid)
	_audio_part("wall")
	var e0 := (_au.events as Array).size()
	await start_race()
	var m: Node = app.mode
	var ca: CarAudio = m.get("car_audio")
	var car: Car = m.get("car")
	await wait_until(func() -> bool: return m.get("phase") == "race", 30.0)
	var inp := app.input
	inp.feed = func(_sp: float) -> void:
		inp.pad_throttle = 1.0
		inp.pad_steer = 0.0
	var hit := await wait_until(func() -> bool: return car.wall_hits > 0, 120.0)
	await game_seconds(2.0)
	stop_autopilot()
	var rows: Array = _au.rows
	var r0: int = int((_au.parts as Dictionary).wall)
	var r1 := rows.size()
	var first := -1
	var speed := 0.0
	for i in range(r0 + 1, r1):
		if rows[i][10] > rows[i - 1][10]:
			first = int(rows[i][0])
			speed = rows[i - 1][5]
			break
	var ev: Array = (_au.events as Array).slice(e0)
	var hits: Array = ev.filter(func(e: Array) -> bool: return str(e[1]).begins_with("hit_"))
	var rises := _rises(ev, ["hit_light", "hit_medium", "hit_heavy"], r0, r1)
	var scrape := 0.0
	for i in range(r0, r1):
		scrape = maxf(scrape, rows[i][23])
	print("AUDIO wall: first contact frame %d at %.1f m/s; hits %s; SFX rise %s dB; car events %s; scrape loop up to %.2f" % [
		first, speed, hits, rises, ca.events, scrape])
	check(hit and hits.size() > 0 and absi(int(hits[0][0]) - first) <= 1,
		"the %s into the wall at %.0f m/s: %s in the frame it hits (frame %d, the contact %d)" % [cid, speed, hits[0][1] if hits.size() > 0 else "no hit sound", int(hits[0][0]) if hits.size() > 0 else -1, first])
	var rose := false
	for k: String in rises:
		for d: float in rises[k]:
			rose = rose or d >= 3.0
	check(rose, "the hit is heard at once (the SFX bus up %s dB in the 83 ms after it)" % [rises])
	await leave_race()
	await frames(4)


## Race the AI ghost (the test network) for a few seconds: its car is a quieter positional sound.
func _audio_ai() -> void:
	var net_path := str(opts.get("net", "res://tests/fixtures/game_net.json"))
	await pick("rookie-oval", "racer")
	if not check(app.load_network_file(net_path) == "", "the AI network loaded"):
		return
	if app.message.visible: # (a note: the network was trained with another car)
		app.message.close()
		await frames(2)
	app.play("human", true)
	await frames(2)
	var m: Node = app.mode
	var ga: CarAudio = m.get("ghost_audio")
	autopilot(24.0, 1.3)
	await wait_until(func() -> bool: return m.get("phase") == "race", 30.0)
	await game_seconds(5.0)
	stop_autopilot()
	var ep: Node = ga.get("_engine_player") if ga != null else null
	check(ga != null and ga.positional and ep is AudioStreamPlayer3D and bool(ep.get("playing")) and ga.updates > 30 and is_equal_approx(ga.level, 0.6)
		and ga.get_parent() == m.get("ghost_model") and m.get("pb_model") == null,
		"a duel: the AI car's engine plays in 3D from its car (level %.1f, %d updates); no best-run ghost sound" % [ga.level if ga != null else 0.0, ga.updates if ga != null else 0])
	if ga != null:
		var d := (ga.global_position - (m.get("ghost_model") as Node3D).global_position).length()
		check(d < 0.01, "the AI car's sound is where its car is")
	await leave_race()
	await frames(4)


## The frame log (one row a frame, AU_COLS) and the sounds played (frame, name) as CSV.
func _write_audio_log(frames_path: String, events_path: String) -> void:
	var f := FileAccess.open(frames_path, FileAccess.WRITE)
	if f == null:
		return
	var parts := PackedStringArray()
	for k: String in _au.parts:
		parts.append("%s=%d" % [k, int(_au.parts[k])])
	f.store_line("# parts (row index where each began): " + " ".join(parts))
	f.store_line(",".join(PackedStringArray(AU_COLS)))
	for r: PackedFloat32Array in _au.rows:
		var line := PackedStringArray()
		for v in r:
			line.append(str(snappedf(v, 0.00001)))
		f.store_line(",".join(line))
	f.close()
	var g := FileAccess.open(events_path, FileAccess.WRITE)
	if g == null:
		return
	g.store_line("frame,sound")
	for e: Array in _au.events:
		g.store_line("%d,%s" % [int(e[0]), e[1]])
	g.close()
	print("audio log %s (%d frames), %s (%d sounds)" % [frames_path, (_au.rows as Array).size(), events_path, (_au.events as Array).size()])
