class_name MainMenu
extends Control
## main_menu.gd (v7.0.0): the menu, in one frame that never changes: the bar with the tabs, your money and
## the settings on top (ui/kit/top_bar.gd), the keys that work now at the bottom (ui/kit/prompt_bar.gd),
## and one page between them (ui/pages/).
##
##   RACE       pick a track -> the kind of race -> the car -> START (track_page, race_page, car_page)
##   GARAGE     the picked car's upgrades and looks (garage)
##   CUPS       the cups, or the standings of the one you are in (cups; its races ask for the car too)
##   RECORDS    the ten best laps and sectors of every track (records)
##   AI LAB     each car's own AI: watch, race, save, load (ai), and how it trains next (train)
##   the gear   the settings and every control (settings)
##
## Everywhere: the arrows (or WASD, the d-pad, the stick) move, Enter / Space / A does the page's next step
## or presses what is lit, Esc / Backspace / B goes back, Q and E (LB and RB) go through the tabs. The mouse
## can do all of it too. Letters go straight to a page: U garage, T cups, R records, O settings, H controls,
## ` the terminal; C (Y on the pad) takes the next car, Shift+C the one before.
##
## `stack` is the way back: the steps to a race, then a page opened on top of them. Back goes down one.
## Every bit of game data comes through UiData; the menu only emits signals and the game acts on them
## (game/app.gd). `input` is a MenuInput or anything with its interface; it is read every frame while the
## menu shows. Over the pages: the trial that fits a tuned part (trial) and the terminal.

signal drive
signal race_ghost
signal watch_ai
signal race_field
## Train the picked car's AI: ui/pages/train_page.gd's form().
signal train_start(form: Dictionary)
signal load_network
signal save_network
signal track_selected(index: int)
signal car_selected(id: String)
signal opponent_selected(id: String)
## Buy car `id`, or the next level of part `part` of the picked car.
signal buy_car(id: String)
signal upgrade(part: String)
## Start cup `cup_id` against AI drivers of level `level`, or the next race of the cup in progress (with the
## car picked now).
signal cup_start(cup_id: String, level: String)
signal cup_next
signal reset_requested
signal quit_requested

## The steps to a race, first to last.
const FLOW := ["race", "kinds", "car"]
## Held arrow keys repeat in the menu (s).
const REPEAT_AFTER := 0.36
const REPEAT_EVERY := 0.085
const HELD := {"left": [KEY_LEFT, KEY_A], "right": [KEY_RIGHT, KEY_D], "up": [KEY_UP, KEY_W], "down": [KEY_DOWN, KEY_S]}

var input: Object = null
var selected_track := 0
## What the car page starts: "drive", "race_ghost", "race_field", "watch_ai", "cup_start" (args: cup id,
## level) or "cup_next".
var pending := "drive"
var pending_args: Array = []

var top: UiTopBar
var bar: UiPromptBar
var track_page: TrackPage
var race_page: RacePage
var car_page: CarPage
var garage: GaragePage
var cups: CupPage
var records: RecordsPage
var ai: AiPage
var train: TrainPage
var settings: SettingsPage
var trial: TrialScreen
var terminal: TerminalScreen
## name -> page, and the names of the pages open, the one that shows last.
var pages := {}
var stack: Array = ["race"]

var _photo: TextureRect      # the picked track's picture while the 3D world still shows another track
var _shade: TextureRect
var _world := ""             # the track the 3D world shows (the game says: world_shows)
var _pad := false
var _terminal_was_open := false
var _held_for := 0.0
var _held_dir := ""
var _prompts_in := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo = TextureRect.new()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_photo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_photo)
	_shade = UiStyle.shade(0.92, 0.74, 0.42)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.anchor_right = 0.8
	add_child(_shade)
	var room := Control.new()
	room.name = "Pages"
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.clip_contents = true
	UiStyle.place(room, [0, 0, 1, 1], [0, UiStyle.TOP_H, 0, -UiStyle.BOTTOM_H])
	add_child(room)
	track_page = TrackPage.new()
	race_page = RacePage.new()
	car_page = CarPage.new()
	garage = GaragePage.new()
	cups = CupPage.new()
	records = RecordsPage.new()
	ai = AiPage.new()
	train = TrainPage.new()
	settings = SettingsPage.new()
	pages = {"race": track_page, "kinds": race_page, "car": car_page, "garage": garage, "cups": cups, "records": records, "ai": ai, "train": train, "settings": settings}
	for id: String in pages:
		var p: UiPage = pages[id]
		p.menu = self
		room.add_child(p)
	add_child(CarPhotos.new())
	(get_child(get_child_count() - 1) as CarPhotos).taken.connect(refresh)
	top = UiTopBar.new()
	UiStyle.place(top, [0, 0, 1, 0], [0, 0, 0, UiStyle.TOP_H])
	top.tab_picked.connect(go_tab)
	top.gear_pressed.connect(func() -> void: show_settings(page() != settings))
	add_child(top)
	bar = UiPromptBar.new()
	UiStyle.place(bar, [0, 1, 1, 1], [0, -UiStyle.BOTTOM_H, 0, 0])
	bar.pressed_code.connect(func(code: String) -> void:
		if terminal.visible:
			terminal.press_code(code)
		elif input != null and input.has_method("press"):
			input.press(code))
	add_child(bar)
	terminal = TerminalScreen.new()
	add_child(terminal)
	terminal.changed.connect(refresh)
	terminal.closed.connect(show_prompts)
	trial = TrialScreen.new()
	add_child(trial)
	cups.start_cup.connect(func(id: String, lv: String) -> void: ask_car("cup_start", [id, lv]))
	cups.next_race.connect(func() -> void: ask_car("cup_next"))
	settings.action.connect(func(key: String) -> void:
		if key == "terminal":
			show_terminal(true)
		elif key == "reset":
			reset_requested.emit())


func _ready() -> void:
	_go(stack)


# ================================================================= the pages

## The page that shows.
func page() -> UiPage:
	return pages[stack.back()]


## Open the pages named in `to`: the last one shows, the others are the way back.
func _go(to: Array) -> void:
	stack = to.duplicate()
	var now := page()
	for p: UiPage in pages.values():
		if p != now and p.visible:
			p.close()
	now.show_focus(false if not _pad else true)
	now.open()
	_refresh_frame()


## A tab: its page over the steps to a race, so Back still leads there; RACE itself goes back to those
## steps, or from one of them to the tracks.
func go_tab(id: String) -> void:
	var flow := _flow()
	if id == "race":
		if flow.size() < stack.size() and flow != ["race"]:
			_confirm(flow)
		else:
			_confirm(["race"])
		return
	if stack.back() == id:
		return
	_confirm(flow + [id])


## A page on top of this one (a link: the garage from the car page, the settings from anywhere).
func link(id: String) -> void:
	if stack.back() == id:
		return
	var to := stack.duplicate()
	to.erase(id)
	_confirm(to + [id])


func _confirm(to: Array) -> void:
	UiSound.play("ui_confirm")
	_go(to)


## The steps to a race at the bottom of the way back.
func _flow() -> Array:
	var out: Array = []
	for k in mini(stack.size(), FLOW.size()):
		if stack[k] != FLOW[k]:
			break
		out.append(FLOW[k])
	return out


## Back: the page under this one; from the tracks, leaving the game.
func back() -> void:
	if stack.size() <= 1:
		ask_quit()
		return
	UiSound.play("ui_back")
	_go(stack.slice(0, stack.size() - 1))


func ask_quit() -> void:
	quit_requested.emit()


## The menu shows (true) or a race does. The next time it opens with the tracks.
func show_menu(on: bool) -> void:
	if not on and visible:
		UiData.clear_new_tracks() # (the NEW marks were seen)
	visible = on
	if on:
		_go(stack)
	else:
		trial.visible = false
		terminal.close()
		for p: UiPage in pages.values():
			p.close()
		stack = ["race"]


func _toggle(id: String, on: bool) -> void:
	if on:
		link(id)
	elif stack.back() == id:
		back()


func show_garage(on: bool) -> void:
	_toggle("garage", on)


func show_cups(on: bool) -> void:
	_toggle("cups", on)


func show_records(on: bool) -> void:
	_toggle("records", on)


func show_settings(on: bool) -> void:
	_toggle("settings", on)


## The settings at the list of every key and button.
func show_controls(on: bool) -> void:
	if on:
		settings.part = "controls"
		if page() == settings:
			settings.show_part("controls")
	_toggle("settings", on)


func show_terminal(on: bool) -> void:
	if on:
		terminal.open()
		_terminal_was_open = true
		show_prompts()
	else:
		terminal.close()


## True while the page covers the whole 3D view (the game can leave it undrawn).
var covers_world: bool:
	get:
		return visible and page().covers_world


# ================================================================= the data

## Redraw from UiData: the bars and the page that shows.
func refresh() -> void:
	if page().visible:
		page().refresh()
	_refresh_frame()


func _refresh_frame() -> void:
	top.tab = page().tab
	top.set_wallet(UiData.money(), UiData.points())
	_shade.visible = page() == track_page
	show_prompts()


func show_prompts() -> void:
	if terminal.visible:
		bar.show_prompts(terminal.prompts())
	else:
		bar.show_prompts(page().prompts(), page().note())


## Pick track `i` (the game builds it behind the menu on track_selected).
func select(i: int) -> void:
	selected_track = i
	var id := UiData.track_id(i)
	UiData.clear_new_tracks(id) # (seen)
	_show_photo()
	track_selected.emit(i)
	refresh()


## The 3D world shows track `id` now: its picture in front of it fades.
func world_shows(id: String) -> void:
	_world = id
	_show_photo()


func _show_photo() -> void:
	var id := UiData.track_id(selected_track)
	var want := id != _world
	if want:
		_photo.texture = UiPhotos.track(id)
	var tw := create_tween() if is_inside_tree() else null
	if tw == null:
		_photo.modulate.a = 1.0 if want else 0.0
	else:
		tw.tween_property(_photo, "modulate:a", 1.0 if want else 0.0, 0.05 if want else 0.35)


func select_car(id: String) -> void:
	UiData.set_setting("car", id)
	car_selected.emit(id)
	refresh()


## The next (1) or previous (-1) car.
func cycle_car(step: int) -> void:
	var ids := UiData.car_ids()
	select_car(ids[posmod(ids.find(UiData.picked_car()) + step, ids.size())])


## An AI level (Rookie to Elite) or UiData.MY_AI, the picked car's own network.
func select_opponent(id: String) -> void:
	UiData.set_setting("opponent", id)
	opponent_selected.emit(id)
	refresh()


# ================================================================= the way to a race

## The kinds of race for the picked track, `kind` ("trial", "duel", "grid", "watch"; "" the last one) picked.
func open_races(kind: String = "") -> void:
	if kind != "":
		RacePage.kind = kind
	_confirm(["race", "kinds"])


## A race was chosen: `kind` as `pending`. The car page comes up, and its yellow button starts it. Before a
## cup's next race the page shows the cup's car.
func ask_car(kind: String, args: Array = []) -> void:
	pending = kind
	pending_args = args
	var from_cup := kind.begins_with("cup_")
	if kind == "cup_next":
		var c := String(_cup_view().get("car", ""))
		if UiData.car_ids().has(c) and c != UiData.picked_car():
			select_car(c)
	car_page.track_id = race_track(kind, args)
	car_page.tab = "cups" if from_cup else "race"
	_confirm(["race", "cups", "car"] if from_cup else FLOW)


func _cup_view() -> Dictionary:
	return cups.run_view.call() if cups.run_view.is_valid() else {}


## The track race `kind` runs on (a cup: its first race, or the next one), "" unknown.
func race_track(kind: String, args: Array = []) -> String:
	match kind:
		"cup_start":
			var ts := Cups.tracks_of(String(args[0])) if not args.is_empty() else PackedStringArray()
			return ts[0] if not ts.is_empty() else ""
		"cup_next":
			return String((_cup_view().get("next", {}) as Dictionary).get("id", ""))
	return UiData.track_id(selected_track)


## The number in the white block over the car's name: the race's track, a cup's number.
func event_number(kind: String, args: Array = []) -> String:
	match kind:
		"cup_start":
			return str(Cups.index_of(String(args[0])) + 1) if not args.is_empty() else ""
		"cup_next":
			return str(Cups.index_of(String(_cup_view().get("cup", ""))) + 1)
	return UiFormat.track_number(selected_track)


## What is about to start, in a few words.
func event_text(kind: String, args: Array = []) -> String:
	var where := String(UiData.track_info(selected_track).name)
	var opp := UiData.opponent()
	match kind:
		"race_ghost":
			return "%s · Against my AI" % where if opp == UiData.MY_AI else "%s · Against the %s AI" % [where, Opponents.level_name(opp)]
		"race_field":
			var who := "%s grid" % Opponents.level_name(RacePage.field_level())
			return "%s · %s%s" % [where, who, ", %d laps" % RacePage.laps if RacePage.laps > 0 else ""]
		"watch_ai":
			return "%s · Watching %s" % [where, "my AI" if opp == UiData.MY_AI else "the %s AI" % Opponents.level_name(opp)]
		"cup_start":
			return "%s · %s drivers" % [Cups.name_of(String(args[0])), Opponents.level_name(String(args[1]))] if args.size() > 1 else ""
		"cup_next":
			var v := _cup_view()
			return "%s · Race %d: %s" % [String(v.get("name", "")), int(v.get("done", 0)) + 1, String((v.get("next", {}) as Dictionary).get("name", ""))]
	return "%s · Time trial" % where


## The car page's yellow button: what was chosen starts.
func start_pending() -> void:
	match pending:
		"drive": drive.emit()
		"race_ghost": race_ghost.emit()
		"race_field": race_field.emit()
		"watch_ai": watch_ai.emit()
		"cup_start": cup_start.emit(String(pending_args[0]), String(pending_args[1]))
		"cup_next": cup_next.emit()


# ================================================================= keys, the gamepad and the mouse

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if input != null:
		handle_keys(input)
		_repeat(dt)
	_prompts_in -= dt
	if _prompts_in <= 0.0: # (a page changes what its keys do as you go along)
		_prompts_in = 0.1
		show_prompts()


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if (e is InputEventMouseMotion and (e as InputEventMouseMotion).relative.length() > 1.5) or e is InputEventMouseButton:
		page().show_focus(false)


## An arrow key held down goes on moving.
func _repeat(dt: float) -> void:
	var dir := ""
	if not (terminal.visible or trial.visible):
		for d: String in HELD:
			for k: Key in HELD[d]:
				if Input.is_physical_key_pressed(k):
					dir = d
	if dir != _held_dir:
		_held_dir = dir
		_held_for = 0.0
	elif dir != "":
		_held_for += minf(dt, 0.05) # (a frame that hangs is no long press)
		if _held_for >= REPEAT_AFTER:
			_held_for -= REPEAT_EVERY
			page().move(dir, true)


## This frame's keys and pad presses.
func handle_keys(inp: Object) -> void:
	var pad := bool(inp.get("pad_active"))
	if pad != _pad:
		_pad = pad
		if is_inside_tree():
			get_tree().call_group("ui_keys", "show_pad", pad)
	if terminal.visible or _terminal_was_open:
		# the typing goes to its input; when it closed itself this frame, this frame's keys were typed into it
		if terminal.visible:
			terminal.handle_keys(inp)
		_terminal_was_open = terminal.visible
		inp.clear_pressed()
		return
	if trial.visible:
		trial.handle_keys(inp)
		inp.clear_pressed()
		return
	if not _global(inp):
		page().handle_keys(inp)
	_terminal_was_open = terminal.visible
	inp.clear_pressed()


## The keys that work on every page; true when one was pressed.
func _global(inp: Object) -> bool:
	if inp.consume(["Backquote"]):
		UiSound.play("ui_confirm")
		show_terminal(true)
		return true
	var step := (1 if inp.consume(["KeyE", "PadRB"]) else 0) - (1 if inp.consume(["KeyQ", "PadLB"]) else 0)
	if step != 0:
		go_tab(top.next_tab(step))
		return true
	for l: Array in [["garage", ["KeyU"]], ["cups", ["KeyT"]], ["records", ["KeyR"]]]:
		if inp.consume(l[1]):
			_toggle(l[0], stack.back() != l[0])
			return true
	if inp.consume(["KeyO", "PadStart"]):
		show_settings(page() != settings)
		return true
	if inp.consume(["KeyH", "Slash", "PadBack"]):
		show_controls(page() != settings or settings.part != "controls")
		return true
	if inp.consume(["KeyC", "PadY"]):
		UiSound.play("ui_move")
		cycle_car(-1 if inp.consume(["Shift+KeyC"]) else 1)
		return true
	return false
