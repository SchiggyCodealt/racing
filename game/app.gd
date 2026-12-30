class_name GameApp
extends Node
## app.gd (port of web/src/main.js): the game's shell, the script of main.tscn.
## ------------------------------------------------------------------
## Builds the tracks, the 3D world (one World for the whole session) and the interface
## (UiRoot: the menu and its pages, the race display, the pad notice) and runs a small state
## machine of modes, each a Node with enter() / update(dt) / exit():
##   menu       the menu over the picked track, the picked car driving round it (modes/menu_mode.gd,
##              modes/menu_drive.gd)
##   play       a time trial or a duel with one AI (modes/play_mode.gd)
##   watch      Watch the AI (modes/watch_mode.gd)
##   field      a grid race (modes/field_mode.gd, v6.13.0), and each race of a cup (v6.14.0)
##   train      an AI while it trains (modes/train_mode.gd, ai/; its session is kept between visits)
## Every frame: the input polls the pads first (GameInput, process_priority -100), then
## _process hands the frame time (at most 0.1 s) to the active mode, which steps its physics
## at a fixed 60 Hz and draws in between.
##
## Also here: the threaded track switch (World.build_track_node on a WorkerThreadPool task,
## so the menu never hitches while a new track is built), the graphics quality (the
## "quality" setting: the picked level, and while a race runs too slowly the frame-time governor
## steps down from it, never up; Low = pinned low; v8.0: Ultra and Medium can be picked too) and the display settings
## (fullscreen, vsync; the interface size is UiRoot's), the save data wiring (UiData reads
## sim/save.gd's file), the AI networks (one per car, from the save file; the AI lab,
## Watch the AI and a duel with "My AI" use the picked car's; loaded and saved through file
## dialogs in the web game's JSON format), and short messages.
## v6.5.0: the career (sim/economy.gd): a race needs a car you own; the car page
## sells the others (buy_car asks first). A duel and Watch the
## AI use the menu's opponent: an AI level (the shipped network of the track and car with the
## level's speed cap, sim/opponents.gd) or "My AI" (the picked car's own network, as before). A
## save file upgraded to version 4 gets a one-time message about the money its medals paid.
## v6.11.0: car upgrades (sim/upgrades.gd): the garage buys the next level of a
## part of the picked car (some are fitted by hand: start_trial); the races, Watch the
## AI with the player's own network and the training screen drive the car with its upgrades.
## v6.7.0: the terminal (ui/terminal_screen.gd, opened from the settings or with ` on the menu) runs
## game/terminal.gd's commands (money, points, cars, unlock all ...) on the save file; the menu
## redraws after one changed the career.
## v6.13.0: a grid race (modes/field_mode.gd, sim/field.gd): five AI drivers at
## the race page's level on the selected track with the picked car (play_field), refused on a
## locked track or with a car you don't own.
## v6.33.0: an endurance race: the race page's length (10 to 40 laps, on a circuit) makes it
## ten cars, Field.ENDURANCE_AI drivers, for that many laps (play_field's `laps`).
## v6.14.0: championships (sim/cups.gd, sim/cup_run.gd, ui/pages/cup_page.gd): the CUPS tab (or
## T): pick a cup and a level, Start races its tracks one after the other as
## grid races (start_cup, cup_race) against the same five drivers with the picked car; between races the
## standings (cup_standings: the same page with the table, the next track behind it), Quit cup
## (asking first) drops it and pays nothing for the cup; the last race ends in the trophy moment
## (modes/field_mode.gd) and the cup's pay (cup_result). `cup` is the cup in progress, kept in the save
## file after every race, so it carries on after a restart.
## v6.12.0: sound (audio/): `audio` (GameAudio) makes the buses, applies the volume settings, mutes in
## the background, plays the effects and the music: the menu's loop on the menu and the training
## screen, each race mode its theme's (modes/play_mode.gd, which also gives each car its CarAudio);
## the interface's clicks come through UiSound (ui/ui_sound.gd), a purchase rings the till, a refusal
## buzzes.
##
## Command line (after "--"; tools and the end-to-end tests): gfx=ultra|high|medium|low pins the
## quality (governor off), save=<path> uses another save file, track=<id> starts on that track.

const Leave = preload("res://game/leave.gd")
const AiLink := preload("res://game/ai_link.gd")
const MenuMode := preload("res://modes/menu_mode.gd")
const PlayMode := preload("res://modes/play_mode.gd")
const WatchMode := preload("res://modes/watch_mode.gd")
const FieldMode := preload("res://modes/field_mode.gd")
const Terminal := preload("res://game/terminal.gd")
const TRAIN_MODE_PATH := "res://modes/train_mode.gd"
const TITLE := "Track Rush"

var world: World
var ui: UiRoot
var input: GameInput
## The sound (v6.12.0).
var audio: GameAudio
var tracks: Array[BuiltTrack] = []
var selected_track := 0
## The picked car's AI network (the AI lab, Watch the AI and a duel with it):
## {net: NeuralNetwork, meta: the file's Dictionary}, or {} when that car has none yet.
var network: Dictionary = {}
## Every car's network, parsed from the save file when first asked: car id -> {net, meta} or {}.
var _networks: Dictionary = {}
var mode: Node = null
var menu_mode: Node
var train_mode: Node = null       # the last training screen made (a new one each visit)
var message: Control
## (v6.14) The cup in progress (null: none), as the save file keeps it.
var cup: CupRun = null
## Command-line options (see the header).
var options: Dictionary = {}
## Quality pinned from the command line ("" none).
var forced_quality := ""
## The longest frame the modes are handed (s): a slower frame runs the game slower instead of
## stepping the physics in big bursts (the end-to-end runs raise it with Engine.time_scale).
var max_frame := 0.1

var _build_task := -1
var _build_for: BuiltTrack = null
var _build_node: Node3D = null
var _shaders: Array[Resource] = [] # (v8.2) see _hold_shaders()
var _want_track: BuiltTrack = null
var _dialog: FileDialog = null
var _dialog_open := false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		options[kv[0]] = kv[1] if kv.size() > 1 else "1"
	get_window().title = TITLE
	get_tree().auto_accept_quit = false # (closing the window goes through quit_game)
	if options.has("save"):
		SaveData.use_file(str(options.save))
	if World.Themes.QUALITY.has(str(options.get("gfx", ""))):
		forced_quality = str(options.gfx)

	_hold_shaders("res://world")
	input = GameInput.new()
	input.name = "GameInput"
	add_child(input)
	audio = GameAudio.new()
	add_child(audio)
	UiSound.player = audio.play_ui

	# the tracks (cached by sim/ Tracks) and the save data, before the interface reads them
	for id: String in Tracks.ids():
		tracks.append(Tracks.build(id))
	UiData.use_tracks(tracks)
	UiData.use_save_data(true)
	UiData.on_setting_changed = _on_setting_changed
	audio.apply_settings() # (v6.12) the saved volumes and mute (its _ready ran before the save was read)
	var start: int = Tracks.ids().find(str(options.get("track", "")))
	selected_track = maxi(0, start)
	_sync_network()

	# the 3D world (every mode brings its own camera)
	world = World.new()
	add_child(world)
	_apply_quality()
	_apply_display()
	ScreenGrime.enabled = bool(UiData.get_setting("grime"))

	# the interface, reading keys and pads through the game's input
	ui = UiRoot.new()
	ui.remove_child(ui.input)
	ui.input.free()
	ui.input = input
	ui.menu.input = input
	ui.race.input = input
	var term := Terminal.new()
	term.wiped.connect(_after_wipe)
	ui.menu.terminal.commands = term
	input.notice = ui.notice.show_text
	add_child(ui)
	message = MessageScreen.new()
	ui.frame.add_child(message)
	message.closed.connect(_on_dialog_closed)
	ui.menu.ai.net_of = network_picture
	ui.menu.ai.info_of = network_info
	ui.menu.select(selected_track)
	ui.menu.drive.connect(func() -> void: play("human", false))
	ui.menu.race_ghost.connect(func() -> void: play("human", true))
	ui.menu.watch_ai.connect(func() -> void: play("ai", false))
	ui.menu.train_start.connect(start_training)
	ui.menu.race_field.connect(func() -> void: play_field("", RacePage.laps))
	# (v6.14) championships: the cups page asks, the app races
	cup = CupRun.from_dict(SaveData.get_cup_run())
	if cup == null and not SaveData.get_cup_run().is_empty():
		SaveData.clear_cup_run() # (a cup this version can't carry on)
	ui.menu.cups.run_view = func() -> Dictionary: return UiData.cup_view(cup)
	# (v6.19) its START CUP and RACE n go through the menu's car page first
	ui.menu.cup_start.connect(func(id: String, lv: String) -> void: start_cup(id, lv))
	ui.menu.cup_next.connect(func() -> void: cup_next_race())
	ui.menu.cups.quit_cup.connect(ask_quit_cup)
	ui.menu.reset_requested.connect(ask_reset_everything)
	ui.menu.quit_requested.connect(ask_quit)
	ui.menu.buy_car.connect(offer_car)
	ui.menu.load_network.connect(load_network_dialog)
	ui.menu.upgrade.connect(func(part: String) -> void: offer_upgrade(UiData.picked_car(), part))
	ui.menu.save_network.connect(save_network_dialog)
	ui.menu.track_selected.connect(func(i: int) -> void:
		selected_track = i
		if mode == menu_mode:
			show_track_async(tracks[i]))
	ui.menu.car_selected.connect(func(_id: String) -> void: _sync_network())

	show_track(tracks[selected_track])
	menu_mode = MenuMode.new()
	menu_mode.setup(self)
	add_child(menu_mode)
	show_menu()
	_welcome()


## A save file from before v6.5.0 was paid for the medals it holds: say so once.
func _welcome() -> void:
	var w := SaveData.take_welcome()
	if w.is_empty():
		return
	show_message("Money and points", ("New in this version: medals and wins against the AI opponents pay money and career points, and money buys cars. " +
		"The %d medals you already hold paid %s and %s points. You own the Racer; the garage sells the other cars.") % [
		int(w.medals), UiFormat.money(int(w.money)), UiFormat.points(int(w.points))])
	ui.menu.refresh()


func _process(delta: float) -> void:
	_poll_build()
	if message.visible:
		message.handle_keys(input)
	if mode != null:
		mode.update(minf(delta, max_frame))
	_sync_3d()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_finish_build_task()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()
	if what == NOTIFICATION_PREDELETE and audio != null and UiSound.player == Callable(audio, "play_ui"):
		UiSound.player = Callable()


# ---------------------------------------------------------------- modes

## Make `m` the active mode: the old one exits (and is freed, except the menu), the new one
## enters. Clicked buttons lose focus, so Space or Enter in a race never press one.
func set_mode(m: Node) -> void:
	get_viewport().gui_release_focus()
	var old := mode
	if old != null:
		old.exit()
	mode = m
	if m.get_parent() == null:
		add_child(m)
	var race: bool = m.get("uses_hud") == true # (the race modes draw the race display)
	ui.race.close()
	ui.race.driving = race
	ui.menu.show_menu(m == menu_mode)
	ui.hud.show_hud(race)
	if not race:
		# the menu and the training screen: the menu's music, nothing else (v6.12.0)
		audio.stop_effects()
		audio.music(SoundBank.MENU_MUSIC)
		audio.music_level(0.0)
		audio.duck(0.0)
	m.enter()
	input.clear_pressed()
	if old != null and old != m and old != menu_mode:
		old.queue_free()
	_sync_3d()


## Stop rendering the 3D view while nothing of it is seen: under the menu's pages that cover it all, and
## while an AI trains at Max (modes/train_mode.gd: resting).
func _sync_3d() -> void:
	var off: bool = mode != null and (ui.menu.covers_world if mode == menu_mode else mode.get("resting") == true)
	if get_viewport().disable_3d != off:
		get_viewport().disable_3d = off


func show_menu() -> void:
	set_mode(menu_mode)


## (v7.1) The track after the one just raced, -1 when there is none or it isn't open yet.
func next_track() -> int:
	var i := selected_track + 1
	return i if i < tracks.size() and UiData.track_open(i) else -1


## (v7.1) From the results to the next track: the same `kind` of race there ("drive", "race_ghost",
## "race_field", "watch_ai"), at the car page, whose yellow button starts it.
func go_next_track(kind: String) -> void:
	var i := next_track()
	show_menu()
	if i < 0:
		return
	if not tracks[i].closed:
		RacePage.laps = 0 # (an endurance race needs a circuit)
	ui.menu.select(i)
	ui.menu.ask_car(kind)


## (v7.1) From the results to the garage, over the menu.
func go_garage() -> void:
	show_menu()
	ui.menu.show_garage(true)


## Leaving the game (Esc on the menu's first page): asks first.
func ask_quit() -> void:
	ui.menu.input = null
	UiSound.play("ui_confirm")
	message.ask("Quit Track Rush?", "Everything is saved.", "Quit", quit_game)


func quit_game() -> void:
	_finish_build_task()
	audio.shutdown()
	Leave.now(get_tree())


## Drive (driver "human"), Race the AI (ghost) or Watch the AI (driver "ai") on the selected
## track. You drive only a car you own (a locked one is offered for sale instead), and only on an
## open track (v6.8.0, sim/unlocks.gd: a locked track says what opens it; Watch the AI works on
## every track). The AI drives the picked car: the menu's opponent level (the shipped network with
## that level's speed cap), or with "My AI" the car's own trained network.
func play(driver: String, ghost: bool) -> void:
	var car := UiData.picked_car()
	if driver == "human" and not UiData.owns_car(car):
		offer_car(car)
		return
	if driver == "human" and not UiData.track_open(selected_track):
		refuse("Track locked", locked_text(selected_track))
		return
	if driver == "ai" or ghost:
		if not AiLink.ready():
			refuse("AI not ready", AiLink.not_ready_text())
			return
		var level := UiData.opponent()
		var t := tracks[selected_track]
		if level != UiData.MY_AI:
			var opp := AiLink.opponent(t.id, car)
			if opp.has("error"):
				refuse("No AI opponent", str(opp.error))
				return
			start_play({"track": t, "driver": driver, "ghost": ghost, "ai_car": car, "net": AiLink.clone_net(opp.net),
				"level": level, "cap": Opponents.cap_of(t.id, car, level)})
			return
		_sync_network()
		if network.is_empty():
			refuse("No AI of its own yet", "The %s has no AI you trained yet. Train one in the AI Lab or load a saved one there, or pick one of the AI drivers, Rookie to Elite." % Cars.get_car(car).name)
			return
	start_play({"track": tracks[selected_track], "driver": driver, "ghost": ghost, "ai_car": car,
		"net": AiLink.clone_net(network.net) if not network.is_empty() else null})


## (v6.13) Race the field on the selected track with the picked car: five AI drivers at field level
## `level` (default the menu's AI level). Refused like Drive (a car you don't own is offered for sale, a
## locked track says what opens it), and with My AI picked or no AI opponents here.
## (v6.33) `laps` 10, 20, 30 or 40 on a circuit: an endurance race (Field.ENDURANCE_AI drivers, ten cars).
func play_field(level: String = "", laps: int = 0) -> void:
	var car := UiData.picked_car()
	if not UiData.owns_car(car):
		offer_car(car)
		return
	if not UiData.track_open(selected_track):
		refuse("Track locked", locked_text(selected_track))
		return
	if not AiLink.ready():
		refuse("AI not ready", AiLink.not_ready_text())
		return
	var lv := level if level != "" else UiData.opponent()
	if Opponents.rank(lv) < 0:
		refuse("Pick the AI drivers", "A grid race puts five AI drivers on the grid with you. Pick how good they are first, Rookie to Elite, where you choose the race. Your own AI only races alone.")
		return
	var t := tracks[selected_track]
	var endu := laps if Field.ENDURANCE_LAPS.has(laps) and t.closed else 0
	var lineup := Field.lineup(t.id, lv, car, Field.ENDURANCE_AI if endu > 0 else Field.AI_COUNT)
	var nets: Array = []
	for e: Dictionary in lineup:
		var opp := AiLink.opponent(t.id, String(e.car))
		if opp.has("error"):
			lineup = []
			break
		nets.append(AiLink.clone_net(opp.net))
	if lineup.is_empty():
		refuse("No AI drivers", "There are no AI drivers for %s with the %s in this version of the game, so there is no grid race." % [t.name, Cars.get_car(car).name])
		return
	UiSound.play("ui_confirm")
	var opts := {"track": t, "field": lv, "lineup": lineup, "nets": nets}
	if endu > 0:
		opts.laps = endu
	start_field(opts)


## Start Race the field (opts: see modes/field_mode.gd). Returns the mode.
func start_field(opts: Dictionary) -> Node:
	var m: Node = FieldMode.new()
	m.setup(self, opts)
	set_mode(m)
	return m


# ---------------------------------------------------------------- championships (v6.14.0)

## The cup screen over the menu: the picker, or the standings of the cup in progress.
func show_cups() -> void:
	if mode != menu_mode:
		show_menu()
	ui.menu.show_cups(true)


## Start cup `cup_id` at field level `level` with the picked car (a cup in progress is dropped: the
## screen asks first). Refused like Race the field: a cup not open yet, a car you don't own (offered for
## sale), the AI not ready. Returns the first race's mode, or null.
func start_cup(cup_id: String, level: String) -> Node:
	var car := UiData.picked_car()
	if not Cups.is_open(cup_id):
		var miss := Cups.missing(cup_id)
		refuse("Cup locked", "The %s opens when all its tracks are open: %s %s still locked." % [Cups.name_of(cup_id),
			", ".join(Array(miss).map(func(id: String) -> String: return String(Tracks.def(id).get("name", id)))), "is" if miss.size() == 1 else "are"])
		return null
	if not UiData.owns_car(car):
		offer_car(car)
		return null
	if not AiLink.ready():
		refuse("AI not ready", AiLink.not_ready_text())
		return null
	var run := CupRun.start(cup_id, level, car)
	if run == null:
		return null
	cup = run
	SaveData.set_cup_run(cup.to_dict())
	UiSound.play("ui_confirm")
	return cup_race()


## (v6.19) The next race of the cup in progress with the car picked now (the menu's car page comes up
## before every cup race): another car than the cup's so far becomes the cup's car from this race on.
## The AI drivers and the standings stay; the field's pace follows the new car, as in any field race.
## A car you don't own is offered for sale instead. Returns the race's mode, or null.
func cup_next_race() -> Node:
	if cup == null or cup.finished():
		return null
	var car := UiData.picked_car()
	if not UiData.owns_car(car):
		offer_car(car)
		return null
	if car != cup.car:
		cup.car = car
		SaveData.set_cup_run(cup.to_dict())
	UiSound.play("ui_confirm")
	return cup_race()


## The next race of the cup in progress: its track, the five drivers on the grid the standings give,
## you on your slot. Returns the mode (null when there is no cup or no field for the track and car).
func cup_race() -> Node:
	if cup == null or cup.finished():
		return null
	var tid := cup.next_track()
	var i := Tracks.ids().find(tid)
	var f := cup.field(tid)
	var nets: Array = []
	for e: Dictionary in f.lineup:
		var opp := AiLink.opponent(tid, String(e.car))
		if opp.has("error"):
			nets = []
			break
		nets.append(AiLink.clone_net(opp.net))
	if i < 0 or (f.lineup as Array).is_empty() or nets.size() != (f.lineup as Array).size():
		refuse("No AI drivers", "There are no AI drivers for %s with the %s in this version of the game." % [String(Tracks.def(tid).get("name", tid)), Cars.get_car(cup.car).name])
		return null
	selected_track = i
	return start_field({"track": tracks[i], "field": cup.level, "lineup": f.lineup, "nets": nets, "car": cup.car, "cup": cup,
		"player_slot": int(f.player_slot), "return_to": cup_standings})


## A cup race's results are in (modes/field_mode.gd: FieldRace.results() rows, frozen when you leave
## the finish or the trophy moment comes): they go into the cup and the save file. After the last race
## the cup pays by your place (Economy.claim_cup: once per cup, level and place) and the trophy is kept.
## Returns {final: bool, place, table, payout (the last race only)}.
func cup_result(rows: Array) -> Dictionary:
	if cup == null or not cup.add(rows):
		return {}
	var out := {"final": cup.finished(), "place": cup.place(), "table": cup.table()}
	if cup.finished():
		out.payout = Economy.claim_cup(cup.cup, cup.level, cup.place())
		audio.play("cash")
	else:
		SaveData.set_cup_run(cup.to_dict())
	return out


## Between races (and Esc in a cup race): the menu with the cup's standings over it, the next track
## behind them. A finished cup goes back to the plain menu.
func cup_standings() -> void:
	if cup != null and cup.finished():
		cup = null
	show_menu()
	if cup == null:
		return
	var i := Tracks.ids().find(cup.next_track())
	if i >= 0:
		ui.menu.select(i)
	ui.menu.show_cups(true)


## The trophy moment is over: the cups, whose cabinet shows the new trophy, or (`to_menu`) the tracks.
func end_cup(to_menu: bool = false) -> void:
	cup = null
	show_menu()
	if not to_menu:
		ui.menu.show_cups(true)


## Quit cup (the cup screen's button): asks first; quitting pays nothing for the cup (the races run
## keep what they paid).
func ask_quit_cup() -> void:
	if cup == null:
		return
	ui.menu.input = null
	UiSound.play("ui_confirm")
	message.ask("Quit the %s?" % Cups.name_of(cup.cup), "You are %s after %d of %d races. Quitting ends this cup: it pays nothing and gives no trophy (the races you ran keep their medals, records and race pay)." % [
		Field.place_name(cup.place()), cup.races_done(), cup.race_count()], "Quit cup", quit_cup, true)


## Drop the cup in progress now (no pay, no trophy).
func quit_cup() -> void:
	cup = null
	SaveData.clear_cup_run()
	ui.menu.cups.refresh()


## Why locked track `i` can't be driven, and what opens it (the menu's message).
func locked_text(i: int) -> String:
	var lock := UiData.track_lock(i)
	return "%s opens when you win a %s medal or better on %s (track %s), with any car. You can watch the AI drive it already." % [
		UiData.track_info(i).name, str(lock.get("medal", Unlocks.MEDAL)), str(lock.get("name", "")), UiFormat.track_number(int(lock.get("index", i - 1)))]


## A locked car was asked to drive: offer it for its price (asking first), or say how much money
## is missing.
func offer_car(car_id: String) -> void:
	var cname: String = Cars.get_car(car_id).name
	var price := UiData.car_price(car_id)
	var have := UiData.money()
	if have < price:
		refuse("The %s is locked" % cname, "The %s costs %s and you have %s: %s more to go. Medals, wins and good scores pay money." % [
			cname, UiFormat.money(price), UiFormat.money(have), UiFormat.money(price - have)])
		return
	ui.menu.input = null
	UiSound.play("ui_confirm")
	message.ask("Buy the %s?" % cname, "The %s costs %s. You have %s, so %s is left after buying it. It is yours for good: drive it on every track, and train its AI." % [
		cname, UiFormat.money(price), UiFormat.money(have), UiFormat.money(have - price)], "Buy for %s" % UiFormat.money(price), buy_car.bind(car_id))


## Buy car `car_id` now (Economy.buy): {ok, error, price, short}. The menu shows it as yours.
func buy_car(car_id: String) -> Dictionary:
	var r := UiData.buy_car(car_id)
	if r.ok:
		audio.play("cash")
	elif r.error == "money":
		refuse("Not enough money", "The %s costs %s: %s more to go." % [Cars.get_car(car_id).name, UiFormat.money(int(r.price)), UiFormat.money(int(r.short))])
	ui.menu.refresh()
	return r


## The garage's yellow button: buy the next level of part `part` for car `car_id`, or say why it can't be
## bought (the car isn't yours, every level is bought, the part that opens it is short, the money is short).
## The page says what it does and costs, so it is bought at once (v7.0.0; it asked before). (v6.34) A
## supercharger, aero tune (v6.35) or nitro tune (v6.40) level is fitted with a trial (start_trial), where a
## miss pays half back: that one asks first.
func offer_upgrade(car_id: String, part: String) -> void:
	var p := Upgrades.part(part)
	if p.is_empty():
		return
	var cname: String = Cars.get_car(car_id).name
	if not UiData.owns_car(car_id):
		refuse("The %s is not yours yet" % cname, "Buy the %s first. Then you can upgrade it." % cname)
		return
	var levels := UiData.upgrade_levels(car_id)
	var lv: int = levels[Upgrades.index_of(part)]
	var top := Upgrades.max_level(part)
	if lv >= top:
		refuse("%s: every level" % p.name, "The %s's %s is at level %d of %d already (%s)." % [cname, String(p.name).to_lower(), lv, top,
			Upgrades.effect(part, lv)])
		return
	if not Upgrades.is_open(part, levels):
		var n := Upgrades.needs(part)
		var np := Upgrades.part(String(n.part))
		refuse("%s %d first" % [np.name, int(n.level)], "The %s builds on the %s: it opens at level %d. The %s's is at level %d now." % [
			String(p.name).to_lower(), String(np.name).to_lower(), int(n.level), cname, levels[Upgrades.index_of(String(n.part))]])
		return
	var price := UiData.upgrade_price(car_id, part)
	var have := UiData.money()
	if have < price:
		refuse("Not enough money", "%s level %d for the %s costs %s and you have %s: %s more to go. Medals, wins and good scores pay money." % [
			p.name, lv + 1, cname, UiFormat.money(price), UiFormat.money(have), UiFormat.money(price - have)])
		return
	if not Upgrades.has_trial(part):
		buy_upgrade(car_id, part)
		return
	ui.menu.input = null
	UiSound.play("ui_confirm")
	var r := TuneTrial.rule(lv + 1)
	message.ask("Fit the %s, level %d?" % [String(p.name).to_lower(), lv + 1],
		"You fit it by hand: press %d arrows in the order shown, within %s seconds. If you miss, nothing is fitted and half the price (%s) comes back. You can try again as often as you like." % [
			int(r.count), String.num(float(r.limit), 2), UiFormat.money(price / 2)],
		"Pay %s and fit it" % UiFormat.money(price), start_trial.bind(car_id, part))


## (v6.34) Fit the next level of part `part` (the supercharger, the aero tune, the nitro tune) on car `car_id`: the trial screen
## over the garage; its result buys the level (won) or takes half the price (missed).
func start_trial(car_id: String, part: String) -> void:
	var p := Upgrades.part(part)
	var lv: int = UiData.upgrade_levels(car_id)[Upgrades.index_of(part)] + 1
	var price := UiData.upgrade_price(car_id, part)
	var t: TrialScreen = ui.menu.trial
	for c: Dictionary in t.finished.get_connections():
		t.finished.disconnect(c.callable)
	t.finished.connect(trial_done.bind(car_id, part), CONNECT_ONE_SHOT)
	t.start("Fit the %s" % String(p.name).to_lower(), "%s level %d of %d for the %s (%s, %s). Press the arrows in order before the bar runs out: a miss fits nothing and gives %s back." % [
		p.name, lv, Upgrades.max_level(part), Cars.get_car(car_id).name, Upgrades.effect(part, lv), UiFormat.money(price), UiFormat.money(price / 2)], lv)


## (v6.34) The trial of car `car_id`'s part `part` ended: fit the level and take the price (won), or
## take half of it (missed) and say so. Returns Economy.buy_upgrade's answer.
func trial_done(won: bool, car_id: String, part: String) -> Dictionary:
	var p := Upgrades.part(part)
	var r := UiData.buy_upgrade(car_id, part, won)
	if r.ok and won:
		audio.play("cash")
	elif r.ok:
		show_message("Missed: no %s level %d" % [String(p.name).to_lower(), int(r.level) + 1],
			"The %s didn't fit: %s of the %s came back, so the try cost %s. The %s is still at level %d; try again whenever you like." % [
				String(p.name).to_lower(), UiFormat.money(int(r.refund)), UiFormat.money(int(r.price)), UiFormat.money(int(r.price) - int(r.refund)),
				String(p.name).to_lower(), int(r.level)])
	elif r.error == "money":
		refuse("Not enough money", "That costs %s: %s more to go." % [UiFormat.money(int(r.price)), UiFormat.money(int(r.short))])
	ui.menu.refresh()
	return r


## Buy the next level of part `part` for car `car_id` now: {ok, error, price, level, short}.
func buy_upgrade(car_id: String, part: String) -> Dictionary:
	var r := UiData.buy_upgrade(car_id, part)
	if r.ok:
		audio.play("cash")
	elif r.error == "money":
		refuse("Not enough money", "That costs %s: %s more to go." % [UiFormat.money(int(r.price)), UiFormat.money(int(r.short))])
	ui.menu.refresh()
	return r


## Start a race mode (opts: see modes/play_mode.gd; return_to: where leaving it goes, default the
## menu; the training screen passes its own). Returns the mode.
func start_play(opts: Dictionary) -> Node:
	var m: Node = (WatchMode if str(opts.get("driver", "human")) == "ai" else PlayMode).new()
	m.setup(self, opts)
	set_mode(m)
	return m


## The training's script (modes/train_mode.gd), null when the AI's scripts don't load.
func _training() -> GDScript:
	var s: Variant = load(TRAIN_MODE_PATH) if AiLink.ready() and ResourceLoader.exists(TRAIN_MODE_PATH) else null
	return s if s is GDScript and (s as GDScript).can_instantiate() else null


## (v7.2) START TRAINING (`form`: ui/pages/train_page.gd): the training from before goes on when it is the
## same one, else a new one begins with the car's AI, or with beginners. Those would replace an AI the car
## has already, so that is asked first.
func start_training(form: Dictionary) -> void:
	var s := _training()
	if s == null:
		refuse("AI not ready", AiLink.not_ready_text())
		return
	if s.call("goes_on", form):
		s.call("carry_on", form) # (v7.6.0: how it breeds, from its next round on)
		s.get("session").paused = false
		train()
		return
	var car := String(form.car)
	var own := network_for(car)
	if bool(form.fresh) and not own.is_empty():
		var cname: String = Cars.get_car(car).name
		ui.menu.input = null
		UiSound.play("ui_confirm")
		message.ask("Start over with beginners?", "They take the place of the %s's AI (generation %s) as soon as their first round is over. To keep it, save it to a file in the AI Lab first." % [
			cname, str(network_info(car).get("generation", "?"))], "Start over", _begin_training.bind(form, {}), true)
		return
	_begin_training(form, {} if bool(form.fresh) else own)


func _begin_training(form: Dictionary, from: Dictionary) -> void:
	_training().call("begin", form, from)
	train()


## An AI while it trains (modes/train_mode.gd): the session begun last, also when Watch it or Race it comes
## back to it. Without one: the page where it begins.
func train() -> void:
	var s := _training()
	if s == null or s.get("session") == null:
		show_ai_lab()
		ui.menu.link("train")
		return
	var m: Node = s.new()
	UiSound.play("ui_confirm")
	m.call("setup", self)
	m.connect("exit_requested", _on_train_done)
	m.connect("watch_requested", _on_train_play.bind("ai", false))
	m.connect("race_requested", _on_train_play.bind("human", true))
	m.connect("network_saved", _set_network)
	train_mode = m
	set_mode(m)


## The menu at the AI lab.
func show_ai_lab() -> void:
	show_menu()
	ui.menu.go_tab("ai")


## Done with training for now: the AI lab. The session waits in case it goes on.
func _on_train_done() -> void:
	show_ai_lab()
	var s: Object = _training().get("session")
	if bool(s.get("save_failed")):
		refuse("The AI isn't saved", "The save file can't be written, so what the %s's AI learned is lost when you close the game. Save it to a file here in the AI Lab." % Cars.get_car(String(s.get("car"))).name)


## Watch it / Race it while an AI trains: the race goes back to the training. The AI drives
## the session's car (car_id); racing it, the player drives the menu's car.
func _on_train_play(t: BuiltTrack, net: Object, car_id: String, driver: String, ghost: bool) -> void:
	start_play({"track": t, "driver": driver, "ghost": ghost, "net": AiLink.clone_net(net), "ai_car": car_id,
		"return_to": train})


# ---------------------------------------------------------------- the 3D track

## Show `t` now (a race needs it): waits for a build already running, else builds it here.
func show_track(t: BuiltTrack) -> void:
	_want_track = t
	if _build_task != -1:
		_finish_build_task()
	if world.track != t:
		world.show_track(t)
	ui.menu.world_shows(t.id)


## Show `t` when it is built on a worker thread (the menu: the old track stays and the orbit
## goes on meanwhile). Asking again before it is done only changes which track comes next.
func show_track_async(t: BuiltTrack) -> void:
	_want_track = t
	if _build_task != -1 or world.track == t:
		return
	_build_for = t
	_build_task = WorkerThreadPool.add_task(_build_in_thread.bind(t), false, "Track Rush: build track")


func _build_in_thread(t: BuiltTrack) -> void:
	_build_node = World.build_track_node(t)


## True while a track is being built on a worker thread.
func building_track() -> bool:
	return _build_task != -1


func _poll_build() -> void:
	if _build_task != -1 and WorkerThreadPool.is_task_completed(_build_task):
		_finish_build_task()
		if _want_track != null and world.track != _want_track and mode == menu_mode:
			show_track_async(_want_track)


## (v8.2) Loads the shaders under `dir` and keeps them. A worker thread's load() of a shader that includes another
## file (#include) comes back only after the main loop has gone round: a race started while its track was being built,
## which waits in _finish_build_task, froze the game. (All of them: some 10 ms; the driver compiles them when they are
## drawn, as before.)
func _hold_shaders(dir: String) -> void:
	for f: String in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			_hold_shaders(dir.path_join(f.trim_suffix("/")))
		elif f.get_extension() == "gdshader":
			_shaders.append(load(dir.path_join(f)))


## Wait for the build task (if any) and show its track when it is still the one wanted.
func _finish_build_task() -> void:
	if _build_task == -1:
		return
	# (v8.0) the build asks the renderer for things and waits for the answer, which only this thread gives: waiting
	# for the build without answering would stop the game for good
	while not WorkerThreadPool.is_task_completed(_build_task):
		RenderingServer.force_sync()
		OS.delay_msec(1)
	WorkerThreadPool.wait_for_task_completion(_build_task)
	_build_task = -1
	var node := _build_node
	_build_node = null
	if node == null:
		return
	if _build_for == _want_track and is_instance_valid(world):
		world.show_track(_build_for, node)
		ui.menu.world_shows(_build_for.id)
	else:
		node.free()


# ---------------------------------------------------------------- settings

func _on_setting_changed(key: String, _value: Variant) -> void:
	if key == "quality":
		_apply_quality()
	elif key == "grime":
		ScreenGrime.enabled = bool(UiData.get_setting("grime"))
	elif key == "view":
		if mode != null and mode.has_method("show_view"):
			mode.call("show_view")
	elif key in GameAudio.VOLUMES or key == "mute_unfocused":
		audio.apply_settings()


## The graphics quality: the setting (the governor may step down from it; Low: pinned), or the
## command line's gfx= (pinned).
func _apply_quality() -> void:
	if forced_quality != "":
		world.auto_quality = false
		world.set_quality(forced_quality)
		return
	var q := str(UiData.get_setting("quality"))
	world.auto_quality = q != "low"
	world.set_quality(q if World.Themes.QUALITY.has(q) else "high")


## Fullscreen and vsync as saved (the Settings screen applies changes itself).
func _apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if bool(UiData.get_setting("fullscreen")):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(UiData.get_setting("vsync")) else DisplayServer.VSYNC_DISABLED)


# ---------------------------------------------------------------- the AI networks

## Car `car_id`'s AI network {net, meta}, or {} when it has none (parsed from the save file once).
func network_for(car_id: String) -> Dictionary:
	if not _networks.has(car_id):
		var parsed: Dictionary = {}
		var saved: Variant = SaveData.load_network(car_id)
		if saved != null and AiLink.ready():
			parsed = AiLink.parse_network_file(saved)
			if parsed.has("error"):
				push_warning("The %s's saved network could not be read: %s" % [car_id, parsed.error])
				parsed = {}
		_networks[car_id] = parsed
	return _networks[car_id]


## Car `car_id`'s network as the AI lab draws it: {sizes, weights, acts}, {} none.
func network_picture(car_id: String) -> Dictionary:
	var n := network_for(car_id)
	if n.is_empty():
		return {}
	var sizes: Array = []
	for k: int in n.net.get("sizes"):
		sizes.append(k)
	return {"sizes": sizes, "weights": n.net.get("weights"), "acts": n.net.get("acts")}


## Car `car_id`'s network in short: {generation}, {} none.
func network_info(car_id: String) -> Dictionary:
	var st: Variant = AiLink.status_of(network_for(car_id), car_id)
	return {"generation": st.generation} if st != null else {}


## v6.17.0: the terminal's `reset everything` emptied the save file: drop the networks read from it,
## the cup in progress and the training, go back to the first track, redraw the menu.
## (v6.18.0) Settings' "Reset all progress" button: the terminal's `reset everything` without typing.
## It asks twice (the second answer does it), so a stray Enter never wipes a career; then
## SaveData.reset_everything (a backup first), the app drops what it held (_after_wipe), the menu
## redraws and a message says what happened and where the backup is.
func ask_reset_everything() -> void:
	ui.menu.input = null
	UiSound.play("ui_confirm")
	message.ask("Reset all progress?", "The game goes back to a fresh install: your money, points, cars, upgrades, times, scores, medals, opened tracks, trophies and every AI you trained are gone. Your settings stay, and a backup of the save file is written first.",
		"Reset everything", func() -> void:
			ui.menu.input = null
			message.ask("Really reset everything?", "Last check: after this your medals, best times, cars and opened tracks are gone. It can only be undone by hand, from the backup file.",
				"Yes, reset it all", reset_everything, true), true)


## Wipe the save file now (asked and confirmed already): {ok, backup, kept} of SaveData.reset_everything.
func reset_everything() -> Dictionary:
	var r: Dictionary = SaveData.reset_everything()
	if not bool(r.ok):
		refuse("Nothing was reset", "The backup of your save file could not be written (%s), so nothing was changed." % String(r.backup))
		return r
	_after_wipe()
	UiSound.play("ui_confirm")
	show_message("Everything is reset", "The game is back to a fresh install: %s, %s pts, the Racer, Rookie Oval open, no best times or medals. Your settings are kept.\n\nBackup of the old save: %s\nTo undo it: close the game, then rename the backup to %s (replacing the new one)." % [
		UiFormat.money(SaveData.get_money()), UiFormat.points(SaveData.get_points()), String(r.backup), SaveData.path.get_file()])
	return r


func _after_wipe() -> void:
	_networks.clear()
	cup = null
	_drop_training()
	selected_track = 0
	if ui != null:
		ui.menu.select(0)
	_sync_network()


## Forget the training kept from before (`car_id`: only when it trains that car).
func _drop_training(car_id: String = "") -> void:
	if not ResourceLoader.has_cached(TRAIN_MODE_PATH):
		return
	var s := load(TRAIN_MODE_PATH) as GDScript
	if car_id == "" or (s.get("session") != null and s.get("session").car == car_id):
		s.set("session", null)


## `network` and the menu's AI status follow the picked car.
func _sync_network() -> void:
	var car := UiData.picked_car()
	network = network_for(car)
	UiData.set_ai_status(AiLink.status_of(network, car))
	if ui != null:
		ui.menu.refresh()


## Car `car_id`'s network is now `parsed` ({net, meta} or {}; already in the save file, e.g. by
## the training screen). Default: the picked car's.
func _set_network(parsed: Dictionary, car_id: String = "") -> void:
	_networks[car_id if car_id != "" else UiData.picked_car()] = parsed
	_sync_network()


## A network chosen or trained elsewhere: car `car_id`'s network from now on (default: the
## picked car's), remembered in the save file. `data` is its file (the web format).
func adopt_network(parsed: Dictionary, data: Dictionary = {}, car_id: String = "") -> void:
	var car := car_id if car_id != "" else UiData.picked_car()
	_set_network(parsed, car)
	if not parsed.is_empty():
		SaveData.save_network(data if data.has("network") else AiLink.network_file(parsed.net, parsed.get("meta", {})), car)


## Load network… : a JSON file picked in a file dialog (the web game's format).
func load_network_dialog() -> void:
	if not AiLink.ready():
		show_message("AI not ready", AiLink.not_ready_text())
		return
	_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, "Load an AI", "", replace_network)


## The file picked in the dialog (v7.2.0). It takes the place of the AI the car has already: asked first.
func replace_network(path: String) -> void:
	if network.is_empty() or _read_network_file(path).has("error"):
		load_network_file(path)
		return
	var car := UiData.picked_car()
	ui.menu.input = null
	UiSound.play("ui_confirm")
	message.ask("Replace the %s's AI?" % Cars.get_car(car).name, "The AI in this file takes the place of the one it has (generation %s). To keep that one, save it to a file first." % str(network_info(car).get("generation", "?")),
		"Replace", load_network_file.bind(path), true)


## Load the network file at `path` as the picked car's network. A network trained with another
## car is allowed: it drives the picked car from now on, and a message says so. Returns "" or
## the error shown to the player.
func load_network_file(path: String) -> String:
	var file := _read_network_file(path)
	if file.has("error"):
		show_message("Not loaded", "This file could not be loaded: %s" % file.error)
		return file.error
	var car := UiData.picked_car()
	_drop_training(car) # (it would go on with the AI this one replaces)
	adopt_network(file.parsed, file.data, car)
	var trained := AiLink.network_car(file.parsed.get("meta", {}))
	if trained != car:
		show_message("AI loaded", other_car_note(trained, car))
	return ""


## What is in the network file at `path`: {parsed: {net, meta}, data}, or {error}.
static func _read_network_file(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if text == "" or json.parse(text) != OK:
		return {"error": "Not a network file"}
	var parsed := AiLink.parse_network_file(json.data)
	if parsed.has("error"):
		return {"error": str(parsed.error)}
	return {"parsed": parsed, "data": json.data if json.data is Dictionary else {}}


## What to say about a network trained with car `trained` that now drives car `car`.
static func other_car_note(trained: String, car: String) -> String:
	var t: String = Cars.get_car(trained).name
	var c: String = Cars.get_car(car).name
	return "This AI learned to drive with the %s. It drives the %s now, a car it doesn't know, so it may brake too early or too late and hit walls. Train it on with the %s and it learns that car too." % [
		t, c, c]


## Save network… : the loaded network as a JSON file (with its training info when it has it).
func save_network_dialog() -> void:
	if network.is_empty():
		return
	var data := network_file_data()
	_open_dialog(FileDialog.FILE_MODE_SAVE_FILE, "Save the AI", "ai-%s-gen%d.json" % [AiLink.network_car(data), int(data.get("generation", 0))],
		save_network_file)


## The loaded network's file: its own file when it has one, else a new one around the network.
func network_file_data() -> Dictionary:
	var meta: Dictionary = network.get("meta", {})
	return meta if meta.has("network") else AiLink.network_file(network.net)


## Write the loaded network to `path` (JSON, one-space indent like the web's download).
## Returns "" or the error.
func save_network_file(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		show_message("Not saved", "The AI could not be saved to %s" % path)
		return "Could not write the file"
	f.store_string(JSON.stringify(network_file_data(), " "))
	f.close()
	return ""


func _open_dialog(file_mode: FileDialog.FileMode, title: String, file_name: String, done: Callable) -> void:
	if _dialog != null and is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.title = title
	_dialog.file_mode = file_mode
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.filters = PackedStringArray(["*.json ; Network files"])
	_dialog.use_native_dialog = true
	if file_name != "":
		_dialog.current_file = file_name
	_dialog.file_selected.connect(func(p: String) -> void:
		_dialog_open = false
		_on_dialog_closed()
		done.call(p))
	_dialog.canceled.connect(func() -> void:
		_dialog_open = false
		_on_dialog_closed())
	add_child(_dialog)
	_dialog_open = true
	ui.menu.input = null # (the menu ignores the keys typed into the dialog)
	_dialog.popup_file_dialog()


## A file dialog or the message closed: the menu reads the keys again once neither is open.
func _on_dialog_closed() -> void:
	if not message.visible and not _dialog_open:
		ui.menu.input = input
		input.clear_pressed()


## A refusal (locked, not enough money, no AI): the message with the interface's buzz.
func refuse(title: String, text: String) -> void:
	UiSound.play("ui_error")
	show_message(title, text)


## A short message over everything (the web's alert()).
func show_message(title: String, text: String) -> void:
	ui.menu.input = null
	message.show_message(title, text)
