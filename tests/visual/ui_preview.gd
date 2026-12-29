extends SceneTree
## ui_preview.gd
## ------------------------------------------------------------------
## Renders every screen of the interface with fixture data (tests/visual/ui_fixture.gd) at the
## window size Godot was started with, saves PNGs and checks the layout: nothing outside the
## window, no parts of the race display, the pause, the results or an AI's training on top of each other, no
## button or label squeezed below its size.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path <copy> --resolution 1280x720 \
##     --script res://tests/visual/ui_preview.gd -- --out=/tmp/shots [--bg=/dir] [--screens=menu,drive,pause,results,training]
## --bg: a folder with backdrops bg-menu-WxH.png / bg-drive-WxH.png (the web game's 3D view
## without its interface; the 1280x720 ones are scaled to other sizes), else a dark gradient.
## Prints one line per screen and "LAYOUT PROBLEMS: n"; quits with 1 when there are any.

const Leave = preload("res://game/leave.gd")
const Fx := preload("res://tests/visual/ui_fixture.gd")

var out_dir := "/tmp/ui_shots"
var bg_dir := ""
var only: PackedStringArray = []
var problems: Array[String] = []
var _bg: TextureRect
var _tag := ""
var _view := Vector2(1280, 720)   # the interface's size (UiRoot.frame) in its own pixels


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--bg="):
			bg_dir = a.substr(5)
		elif a.begins_with("--screens="):
			only = a.substr(10).split(",")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _want(name: String) -> bool:
	return only.is_empty() or only.has(name) or only.has(name.get_slice("-", 0))


func _run() -> void:
	var win := get_root().size
	_tag = "%dx%d" % [win.x, win.y]
	_bg = TextureRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	get_root().add_child(_bg)
	await _menu_screens()
	await _race_screens()
	print("LAYOUT PROBLEMS: %d" % problems.size())
	for p in problems:
		print("  ", p)
	Leave.now(self, 1 if not problems.is_empty() else 0)


func _backdrop(kind: String) -> void:
	var tex: Texture2D = null
	if bg_dir != "":
		for f in ["%s/bg-%s-%s.png" % [bg_dir, kind, _tag], "%s/bg-%s-1280x720.png" % [bg_dir, kind]]:
			if FileAccess.file_exists(f):
				tex = ImageTexture.create_from_image(Image.load_from_file(f))
				break
	if tex == null:
		var g := Gradient.new()
		g.set_color(0, Color("#0d1424"))
		g.set_color(1, Color("#06070a"))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		tex = gt
	_bg.texture = tex


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	var path := "%s/%s-%s.png" % [out_dir, name, _tag]
	img.save_png(path)
	print("saved ", path)


# ================================================================= the menu

## The interface as the game adds it (UiRoot: its own pixels, the menu or the HUD).
func _make_ui(track: int) -> UiRoot:
	var ui := UiRoot.new()
	ui.menu.selected_track = track
	ui.menu.input = null # (the shots drive the menu with fake presses)
	get_root().add_child(ui)
	_view = ui.frame.size
	return ui


## Rename track `i` for the stress shots (the built track when sim/ is there, else the fixture).
func _rename(i: int, name_: String) -> void:
	UiData.track_count()
	if not UiData._tracks.is_empty():
		UiData._tracks[i].name = name_
	else:
		UiData.fixture().tracks[i].name = name_


## Every page of the menu, then the pages with the most to fit (long names, 12-minute times, a rich career).
func _menu_screens() -> void:
	_backdrop("menu")
	Fx.save_data_v5()
	var ui := _make_ui(9)
	ui.show_menu(true)
	await process_frame
	print("interface %s at scale %.2f" % [_view, ui.ui_scale])
	await _menu_pages(ui.menu, "menu")
	if _want("menu-stress"):
		Fx.save_data_stress()
		UiData.store.career.merge({"money": 3500000, "points": 98765, "upgrades": {"racer": [10, 3, 5, 0, 5, 2, 0, 1, 1, 5, 0]},
			"cups": {"paid": [], "trophies": {"rookie": {"pro": 1, "elite": 3}}}}, true)
		var names: Array = []
		for i in UiData.track_count():
			names.append(UiData.track_info(i).name)
		_rename(9, "Night Highway Extended Grand Prix")
		_rename(3, "Banked Speedway Of The Seven Hills")
		ui.queue_free()
		ui = _make_ui(9)
		ui.show_menu(true)
		await process_frame
		await _menu_pages(ui.menu, "menu-stress")
		for i in names.size():
			_rename(i, names[i])
	ui.queue_free()
	Fx.save_data_v5()
	await process_frame


## One picture and one check of every page, named `prefix`-page.
func _menu_pages(menu: MainMenu, prefix: String) -> void:
	menu.ai.net_of = func(_id: String) -> Dictionary: return Fx.network()
	for s: Array in [
			["tracks", func() -> void: menu.go_tab("race")],
			["races", func() -> void: menu.open_races("duel")],
			["car", func() -> void:
				UiData.set_preset("racer", 0, "Sprint", {"wing": 5, "compound": 1})
				UiData.set_preset("racer", 1, "Long race", {"wing": 0, "compound": 2})
				menu.ask_car("drive")],
			["presets", func() -> void: menu.presets.keep("racer", {"wing": 5, "compound": 3})],
			["preset", func() -> void: menu.presets.edit("racer", 1)],
			["garage", func() -> void:
				menu.presets.close()
				menu.go_tab("garage")],
			["looks", func() -> void: menu.garage.show_view("looks")],
			["cups", func() -> void: menu.go_tab("cups")],
			["records", func() -> void: menu.go_tab("records")],
			["ai", func() -> void: menu.go_tab("ai")],
			["train", func() -> void:
				menu.go_tab("ai")
				menu.link("train")
				menu.train.strip.tick([7, 9, 10, 11] if prefix == "menu" else range(UiData.track_count()))
				menu.train.refresh()],
			["train-advanced", func() -> void: menu.train.part_c.pick(1)],
			["train-scoring", func() -> void: menu.train.part_c.pick(2)],
			["train-rules", func() -> void: menu.train.part_c.pick(3)],
			["settings", func() -> void: menu.show_settings(true)],
			["controls", func() -> void: menu.show_controls(true)]]:
		var name := "%s-%s" % [prefix, s[0]]
		(s[1] as Callable).call()
		if _want(name) or only.has(prefix):
			await _shot(name)
			_check_tree(menu, name, Rect2(Vector2.ZERO, menu.size))


## Every visible Control of `root` inside `view`, and no Button or Label narrower than its minimum. What a
## strip or a list scrolls out of sight (inside a control that clips) is not looked at.
func _check_tree(root: Control, name: String, view: Rect2) -> void:
	var stack: Array = [root]
	while not stack.is_empty():
		var c: Control = stack.pop_back()
		if not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		if r.size.x > 0 and r.size.y > 0 and not view.grow(1.0).encloses(r):
			problems.append("%s %s: %s %s sticks out of %s" % [name, _tag, c.get_class(), _describe(c), r])
		if (c is Button or c is Label) and c.size.x + 0.5 < c.get_combined_minimum_size().x:
			problems.append("%s %s: %s %s squeezed (%d < %d)" % [name, _tag, c.get_class(), _describe(c), c.size.x, c.get_combined_minimum_size().x])
		if c.clip_contents and c != root and c.name != "Pages":
			continue
		for k in c.get_children():
			if k is Control:
				stack.append(k)


func _describe(c: Control) -> String:
	if c is Label:
		return "'%s'" % (c as Label).text.left(30)
	if c is Button:
		return "'%s'" % (c as Button).text
	return str(c.name)


func _check_inside(c: Control, what: String, may_scroll: bool = false) -> void:
	var view := Rect2(Vector2.ZERO, _view)
	if may_scroll and (_view.x < 1280 or _view.y < 720):
		view = Rect2(0, -100000, _view.x, 200000) # (a dialog scrolls in a small window, as the web's does)
	var r := c.get_global_rect()
	if not view.grow(1.0).encloses(r):
		problems.append("%s %s: %s outside the window (%s)" % [what, _tag, what, r])


# ================================================================= the race

## The race display, the pause and the results with made-up states (each named here can be asked for).
func _race_screens() -> void:
	_backdrop("drive")
	Fx.save_data_v5()
	var ui := _make_ui(9)
	ui.show_menu(false)
	var hud := ui.hud
	var race := ui.race
	race.input = null
	var night := Tracks.build("night-highway")
	hud.show_hud(true)
	hud.set_minimap(night)
	await process_frame
	const KEYS := [{"keys": ["ArrowUp", "ArrowLeft", "ArrowDown", "ArrowRight"], "pad": ["PadRT", "PadLT", "PadNav"], "text": "Drive"}, {"keys": ["Space"], "pad": ["PadA"], "text": "Drift"},
		{"keys": ["ShiftLeft"], "pad": ["PadX"], "text": "Nitro"}, {"keys": ["KeyR"], "pad": ["PadBack"], "text": "Restart"}, {"keys": ["Enter"], "pad": ["PadB"], "text": "Last checkpoint"},
		{"keys": ["KeyG"], "pad": ["PadY"], "text": "Ghost"}, {"keys": ["KeyV"], "pad": ["PadLB"], "text": "Camera"}, {"keys": ["Escape"], "pad": ["PadStart"], "text": "Pause"}]
	if _want("drive-start"):
		hud.show_start({"number": "10", "text": "Night Highway · Time trial · Racer", "keys": KEYS})
		hud.countdown("2")
		await _display(hud, "drive-start", Fx.hud_drive().merged({"time": 0.0, "speed": 0.0, "gear": 1, "rpm": 1500.0, "nitro": 1.0, "boosting": false, "score": {"total": 0, "mult": 1, "live": null}}, true), night)
	if _want("drive"):
		await _display(hud, "drive", Fx.hud_drive(), night)
	if _want("drive-events"): # a drift building up, popups, a split, a note
		hud.score_pops(Fx.pops())
		hud.split("SPLIT 6", 57.533, -0.412)
		await _display(hud, "drive-events", Fx.hud_drive().merged({"note": "Ghost on (G)", "score": {"total": 23450, "mult": 3, "live": {"kind": "drift", "time": 1.8, "points": 1240}}}, true), night)
	if _want("drive-grid"):
		await _display(hud, "drive-grid", Fx.hud_grid(), night)
	if _want("drive-duel"): # the medal's time is gone, the tank almost empty, a sprint
		await _display(hud, "drive-duel", Fx.hud_drive().merged({"sprint": true, "to_go": 2437.0, "vs": {"name": "AI", "gap": 0.423}, "nitro": 0.18, "boosting": false, "best": null, "medal": {"medal": "bronze", "time": 50.0}}, true), night)
	if _want("drive-stress"): # everything at once: ten cars, 12-minute times, a seven-digit score
		hud.show_start({"number": "7", "text": "Dirt and Snow Cup, race 2 of 4 · Grand Marathon · Amateur grid · Le Mans Prototype", "keys": KEYS})
		hud.score_pops(Fx.pops())
		hud.split("LAP 12", 700.123, 12.345)
		await _display(hud, "drive-stress", Fx.hud_stress(), night)
	if _want("watch"):
		hud.show_watch(true, "What the AI thinks")
		hud.watch_net(Fx.network())
		await _display(hud, "watch", Fx.hud_drive().merged({"score": null, "medal": null, "note": "AI was stuck: back to its last checkpoint"}, true), night)
		hud.show_watch(false)
	# the pages over it
	var room := Rect2(Vector2.ZERO, _view - Vector2(0, UiStyle.BOTTOM_H))
	if _want("pause"):
		race.open_pause(Fx.pause())
		await _shot("pause")
		_check_page(race, "pause", Fx.pause_fits(race.pause, room))
	for part: String in ["display", "sound", "controls", "game", "about"]:
		if _want("pause-settings"):
			race.open_settings(part)
			race.settings.show_part(part)
			await _shot("pause-settings-" + part)
			_check_page(race, "pause-settings-" + part, Fx.apart(room, [race.settings.list, race.settings.panel]))
	var states := {"trial": Fx.results(), "won": Fx.results_won(), "grid": Fx.results_grid(), "cup-race": Fx.results_cup_race(), "endurance": Fx.results_endurance(), "trophy": Fx.results_trophy(),
		"stress": Fx.results_stress(), "watch": Fx.results_watch()}
	for id: String in states:
		var name := "results-" + id
		if not _want(name):
			continue
		race.open_results(states[id])
		for d: Dictionary in ResultsPage.tables(states[id]):
			race.results.show_table(d.id)
			await _shot("%s-%s" % [name, d.id])
			_check_page(race, "%s-%s" % [name, d.id], Fx.results_fit(race.results, room))
	var training := TrainRunPage.new()
	race.open_page(training)
	for state: String in ["first", "usual", "above", "most", "max", "tune"]:
		if _want("training-" + state):
			Fx.training(training, state)
			race.show_prompts()
			await _shot("training-" + state)
			_check_page(race, "training-" + state, Fx.training_fits(training, room))
	race.close()
	if _want("notice"):
		var n := ui.notice
		n.show_text("Gamepad connected: Xbox Wireless Controller · RT accelerate · LT brake · A handbrake · X nitro · View on the menu lists every button")
		for i in 20:
			await process_frame
		n._process(1.0)
		await _shot("notice")
		_check_inside(n.get("_plate"), "notice")
	ui.queue_free()
	await process_frame


## The race display with state `s`: a picture, and whether its parts fit.
func _display(hud: RaceHud, name: String, s: Dictionary, track: BuiltTrack) -> void:
	s.minimap = Fx.map_state(track)
	for i in 8:
		hud.update(s, 0.03)
	await _shot(name)
	var w := Fx.hud_fits(hud)
	if w != "":
		problems.append("%s %s: %s" % [name, _tag, w])
	hud.show_hud(true)


func _check_page(race: RaceMenu, name: String, w: String) -> void:
	if w != "":
		problems.append("%s %s: %s" % [name, _tag, w])
	_check_tree(race, name, Rect2(Vector2.ZERO, race.size))
