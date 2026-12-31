extends RefCounted
## test_menu.gd (v7.0.0): headless checks of the menu (ui/main_menu.gd), its pages (ui/pages/), the parts they
## are made of (ui/kit/) and what opens over them: the upgrade trial, the terminal, the messages.
## - every page at several window shapes: all that can be pressed is inside the page and apart
## - the keys, the gamepad and the mouse: the tabs, the way back, the highlight, the steps to a race
## - what each page says and does: medals, locks, prices, pay, upgrades, looks, the set-up, cups, records,
##   your own AI, the settings
## The look is checked by eye (tests/visual/ui_preview.gd). No frames pass here, so everything is laid out by
## hand (_settle).

const Fx := preload("res://tests/visual/ui_fixture.gd")


func run(t) -> bool:
	_kit(t)
	_fit(t)
	_tabs(t)
	_held(t)
	_pad(t)
	_mouse(t)
	_tracks(t)
	_locked(t)
	_kinds(t)
	_cars(t)
	_setup(t)
	_presets(t)
	_garage(t)
	_looks(t)
	_trial(t)
	_cups(t)
	_records(t)
	_ai(t)
	_train(t)
	_reach(t)
	_settings(t)
	_sound(t)
	_terminal(t)
	_messages(t)
	_scale(t)
	UiSound.clear()
	UiData.reset()
	return true


# ================================================================= helpers

## Lay everything under `n` out now (normally done before the next frame is drawn): containers sort their
## children, and what is placed by its anchors grows to what is in it.
func _settle(n: Node) -> void:
	for i in 5:
		_sort(n)


func _sort(n: Node) -> void:
	if n is Control and n.get_parent() is Control and not (n.get_parent() is Container):
		var o: float = (n as Control).offset_left
		(n as Control).offset_left = o + 1.0
		(n as Control).offset_left = o
	if n is Container:
		n.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for c in n.get_children():
		_sort(c)


## The menu on track `track` in a window of `size` interface pixels: [its holder, the menu].
func _menu(t, track := 9, size := Vector2(1280, 720)) -> Array:
	var h := Control.new()
	h.size = size
	t.tree.root.add_child(h)
	var menu := MainMenu.new()
	menu.selected_track = track
	h.add_child(menu)
	menu.show_menu(true)
	_settle(h)
	return [h, menu]


## `codes` pressed this frame (on the gamepad: `pad`), handed to `to`. (The menu's page is laid out first: the
## arrows go to what is nearest.)
func _keys(to: Object, codes: Array, pad := false) -> void:
	if to is MainMenu and codes.size() > 0 and (String(codes[0]).begins_with("Arrow") or String(codes[0]).begins_with("Nav")):
		_settle(to.page())
	var inp := Fx.FakeInput.new()
	inp.pad_active = pad
	for c in codes:
		inp.press(c)
	to.handle_keys(inp)


## A left click at `p` in control `c`.
func _click(c: Control, p: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = p
	c.call("_gui_input", e)


## How often a signal of the menu was sent: a counter that connects itself.
func _count(sig: Signal, n_args: int = 0) -> Array:
	var got := []
	match n_args:
		0: sig.connect(func() -> void: got.append(true))
		1: sig.connect(func(a: Variant) -> void: got.append(a))
		2: sig.connect(func(a: Variant, b: Variant) -> void: got.append([a, b]))
	return got


## Row `text` of a table (UiTower, UiPickList), {} none.
func _row(rows: Array, text: String) -> Dictionary:
	for r: Dictionary in rows:
		if String(r.get("text", "")) == text:
			return r
	return {}


# ================================================================= the parts

func _kit(t) -> void:
	t.section("the shared parts (ui/kit)")
	UiSound.clear()
	var c := UiChoice.make("Level", [{"id": "a", "text": "A"}, {"id": "b", "text": "B", "off": true}, {"id": "c", "text": "C"}], "a")
	var got := _count(c.changed, 1)
	var up := c.nav("up")
	c.nav("right")
	var on_c: bool = c.value == "c" and got == ["c"]
	t.check(not up and on_c and c.nav("right") and c.value == "c", "a choice: right skips what can't be picked and stays at the end; up is the page's")
	c.pick(1)
	c.disabled = true
	c.nav("left")
	t.check(c.value == "c" and got.size() == 1 and UiSound.count("ui_error") == 1, "a click on what can't be picked does nothing but buzz; nothing moves while it is off")
	t.check(UiChoice.same(0.9, 0.9) and UiChoice.same(1, 1.0) and not UiChoice.same("auto", 0.9) and UiChoice.same(true, true) and not UiChoice.same(true, "true"),
		"names, numbers and yes / no compare without an error")
	c.disabled = false
	_click(c, c.item_rect(0).get_center())
	t.check(c.value == "a" and got == ["c", "a"], "a click picks what is under it")
	c.free()
	# ten blocks
	var s := UiSlider.new()
	s.size = Vector2(300, 40)
	s.value = 0.7
	var vols := _count(s.changed, 1)
	s.nav("right")
	var eighty: bool = s.text() == "80 %"
	for i in 12:
		s.nav("left")
	t.check(eighty and s.text() == "Off" and s.value == 0.0 and vols.size() == 9, "a slider steps by 10 %, down to Off, and stays there")
	_click(s, Vector2((300.0 - UiSlider.TEXT_W) * 0.5 - 4.0, 20.0))
	t.check(is_equal_approx(s.value, 0.5), "a click half way along: 50 %")
	s.free()
	# the strip of photos
	var tl := UiTiles.new()
	tl.columns = 12
	tl.make(23, 50, 20, 14)
	var picks := _count(tl.picked, 1)
	var choices := _count(tl.chosen, 1)
	tl.at = 11
	tl.nav("down")
	var last := tl.at
	var stay := tl.nav("right")
	var out := tl.nav("down")
	tl.nav("up")
	t.check(last == 22 and stay and not out and tl.at == 10 and not tl.nav("up") and picks == [22, 10],
		"a strip of 23 in two rows: down from the last column goes to the last photo, right stays there, down and up at the edges are the page's")
	tl.tiles[4].pressed.emit()
	tl.tiles[4].pressed.emit()
	t.check(tl.at == 4 and picks.back() == 4 and choices == [4] and tl.tiles[4].picked and not tl.tiles[10].picked, "a click picks a photo, a click on the picked one chooses it")
	tl.free()
	# the same with boxes to tick
	var tk := UiTickTiles.new()
	tk.columns = 12
	tk.make(23, 50, 20, 14)
	var toggles := _count(tk.toggled, 1)
	tk.tick([30, 5, 2])
	var began: bool = tk.ticked == [2, 5] and tk.at == 2 and tk.tiles[2].picked and tk.tiles[5].picked and not tk.tiles[3].picked
	tk.focused = true
	tk.nav("right")
	var moved: bool = tk.at == 3 and tk.tiles[3].lit and not tk.tiles[2].lit and not tk.tiles[3].picked and tk.ticked == [2, 5] and toggles.is_empty()
	tk.accept()
	tk.tiles[2].pressed.emit()
	t.check(began and moved and tk.ticked == [3, 5] and toggles == [3, 2] and tk.at == 2, "tick boxes: the arrows only move the frame, Enter and a click tick and untick")
	UiSound.clear()
	tk.toggle(3)
	tk.toggle(5)
	t.check(tk.ticked == [5] and UiSound.count("ui_error") == 1 and toggles.size() == 3 and not tk.nav("up") and tk.nav("left"), "the last tick stays (a buzz); up from the first row is the page's")
	tk.free()
	# a button
	var b := UiSlab.make("Buy $1,000", "main", ["Enter", "PadA"])
	var presses := _count(b.pressed)
	var wide := b.get_minimum_size().x
	b.most_w = 200.0
	var fits: bool = b.get_minimum_size().x <= 200.5 and wide > 200.0
	b.accept()
	b.disabled = true
	b.text = b.text
	b.accept()
	t.check(fits and presses.size() == 1 and b.call("_cap") == "", "a button writes a long text smaller to fit (%d -> 200 px); while it is off it shows no key and can't be pressed" % roundi(wide))
	b.free()
	# the bars at the top and the bottom
	var top := UiTopBar.new()
	top.tab = "race"
	var next := [top.next_tab(1), top.next_tab(-1)]
	top.tab = ""
	t.check(next == ["garage", "ai"] and top.next_tab(1) == "race" and top.next_tab(-1) == "ai", "the tabs go round; from the settings (no tab) to the first or the last")
	top.free()
	var bar := UiPromptBar.new()
	var codes := _count(bar.pressed_code, 1)
	var list := [{"keys": ["Enter"], "pad": ["PadA"], "text": "Race"}, {"keys": ["ArrowDown"], "pad": [], "text": "Its settings"}]
	bar.show_prompts(list, "3 of 5")
	bar.prompt("Race").pressed.emit()
	bar.show_pad(true)
	t.check(codes == ["Enter"] and bar.items.size() == 1 and bar.items[0].code == "PadA" and bar.note_l.text == "3 of 5",
		"the bar with the keys: a click on one presses it; with the gamepad it shows the pad's buttons and drops what the pad has none for")
	bar.free()


# ================================================================= every page in every window

## What must be inside its page and apart from each other, by page.
func _blocks(menu: MainMenu, id: String) -> Array:
	var tp := menu.track_page
	var cp := menu.car_page
	var g := menu.garage
	match id:
		"race": return [tp.stamp, tp.name_l, tp.desc_l, tp.lock_row, tp.race_btn, tp.watch_btn, tp.tower, tp.map_view, tp.strip]
		"kinds": return [menu.race_page.stamp, menu.race_page.head_l, menu.race_page.cards, menu.race_page.bar]
		"car": return [cp.stamp, cp.name_l, cp.text_l, cp.bars, cp.go_btn, cp.garage_btn, cp.setup, cp.strip]
		"garage": return [g.name_l, g.view_c, g.list, g.looks_box, g.side, g.strip]
		"cups": return [menu.cups.stamp, menu.cups.name_l, menu.cups.text_l, menu.cups.level_c, menu.cups.pay_l, menu.cups.go_btn, menu.cups.quit_btn, menu.cups.cards, menu.cups.cabinet,
			menu.cups.rules_l, menu.cups.table, menu.cups.strip]
		"records": return [menu.records.stamp, menu.records.name_l, menu.records.ideal] + menu.records.towers + [menu.records.strip]
		"train": return [menu.train.stamp, menu.train.name_l, menu.train.text_l, menu.train.tracks_l, menu.train.notes_l, menu.train.start_btn, menu.train.panel, menu.train.band]
		"ai": return [menu.ai.stamp, menu.ai.name_l, menu.ai.text_l, menu.ai.facts, menu.ai.train_btn, menu.ai.watch_btn, menu.ai.race_btn, menu.ai.net_box, menu.ai.strip]
	return [menu.settings.list, menu.settings.panel]


## "" when everything the page shows is inside it and apart, else what isn't.
func _wrong(menu: MainMenu, id: String) -> String:
	var room := (menu.pages[id] as Control).get_global_rect().grow(0.6)
	var seen: Array = []
	for c: Control in _blocks(menu, id):
		if not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		if not room.encloses(r):
			return "%s sticks out: %s of %s" % [c.name if not String(c.name).begins_with("@") else c.get_class(), r, room]
		for o: Array in seen:
			if (o[1] as Rect2).grow(-0.6).intersects(r.grow(-0.6)):
				return "%s over %s (%s, %s)" % [c, o[0], r, o[1]]
		seen.append([c, r])
	if id in ["cups", "kinds"]: # (v8.2: four races make narrow cards)
		for c: UiCards.Card in (menu.cups.cards if id == "cups" else menu.race_page.cards).cards:
			if c.is_visible_in_tree() and c.text_over() > 0.0:
				return "the text of the card %s runs %.0f px over (%s | %s)" % [c.title, c.text_over(), c.text, c.foot]
	for c: Control in (menu.pages[id] as UiPage).live():
		var sc := _scrolled_in(c) # (v7.6.0: in a panel that scrolls, the panel must be inside)
		if not room.encloses(sc.get_global_rect() if sc != null else c.get_global_rect()):
			return "%s (to press) sticks out" % c
	return ""


## The ScrollContainer `c` is in, or null.
static func _scrolled_in(c: Control) -> ScrollContainer:
	var n := c.get_parent()
	while n != null:
		if n is ScrollContainer:
			return n
		n = n.get_parent()
	return null


## Every page in windows of several shapes: the frame is never smaller than 1280 x 720 (the project's stretch),
## a window of another shape has more room on one side, a smaller Interface size more on both.
func _fit(t) -> void:
	t.section("every page in windows of every shape")
	for case: Array in [[Vector2(1280, 720), "16:9"], [Vector2(1280, 800), "16:10"], [Vector2(1280, 960), "4:3"], [Vector2(1720, 720), "21:9"], [Vector2(1280, 1700), "on its side"],
			[Vector2(1829, 1029), "Interface size 70 %"]]:
		Fx.save_data_v5()
		UiData.store.career.money = 3500000
		UiData.store.career.upgrades = {"racer": [10, 3, 5, 0, 5, 2, 0, 1, 1, 5, 0]}
		UiData.store.career.cups = {"paid": [], "trophies": {"rookie": {"pro": 1, "elite": 3}}}
		CupPage.picked_cup = "grand-prix"
		CupPage.picked_level = "elite"
		var hm := _menu(t, 9, case[0])
		var menu: MainMenu = hm[1]
		menu.ai.net_of = func(_id: String) -> Dictionary: return Fx.network()
		var bad: PackedStringArray = []
		var look := func(what: String) -> void:
			_settle(hm[0])
			var w := _wrong(menu, menu.stack.back())
			if w != "":
				bad.append("%s: %s" % [what, w])
		look.call("tracks")
		for i in UiData.track_count():
			menu.select(i)
			look.call("track %d" % (i + 1))
		UiData.store.career.tracks_open = ["hairpin-valley"]
		menu.select(22)
		look.call("a shut track")
		UiData.store.career.tracks_open = null
		for k: String in RacePage.KINDS:
			menu.open_races(k)
			look.call("race: " + k)
		menu.ask_car("drive")
		look.call("car")
		for id: String in UiData.car_ids():
			menu.select_car(id)
			look.call("car " + id)
		menu.select_car("racer")
		menu.go_tab("garage")
		for id: String in GaragePage.ORDER:
			menu.garage.part = id
			menu.refresh()
			look.call("garage " + id)
		menu.garage.show_view("looks")
		look.call("looks")
		menu.garage.show_view("parts")
		for id: String in UiData.car_ids().slice(1):
			menu.select_car(id)
			look.call("garage, %s to buy" % id)
		menu.select_car("racer")
		menu.go_tab("cups")
		for id: String in Cups.ids():
			CupPage.picked_cup = id
			menu.refresh()
			look.call("cup " + id)
		for id: String in ["rally", "grand-prix"]:
			var run := CupRun.start(id, "elite", "racer")
			menu.cups.run_view = func() -> Dictionary: return UiData.cup_view(run)
			menu.cups.open()
			look.call("a cup running, " + id)
		menu.go_tab("records")
		look.call("records")
		menu.go_tab("ai")
		look.call("AI lab")
		# (the longest there is to say: its AI from another car and other tracks, on all the tracks)
		UiData.store.network.car = "thunder"
		menu.link("train")
		for part: String in ["basics", "advanced", "scoring", "rules"]:
			menu.train.part_c.pick(menu.train.part_c.index_of(part))
			for ticks: Array in [[7], [21, 22], range(UiData.track_count())]:
				menu.train.strip.tick(ticks)
				menu.train.refresh()
				look.call("training, %s, %d tracks" % [part, ticks.size()])
		menu.back()
		UiData.store.network = null
		menu.ai.net_of = Callable()
		menu.refresh()
		look.call("AI lab, none yet")
		menu.link("train")
		look.call("training its first AI")
		menu.back()
		menu.show_settings(true)
		for id: String in ["display", "sound", "controls", "game", "about"]:
			menu.settings.show_part(id)
			look.call("settings " + id)
		# what lies over a page
		menu.trial.start("Fit the supercharger", "Supercharger level 5 of 5 for the Racer (+30 % power, $42,000). Press the arrows in order before the bar runs out: a miss fits nothing and gives $21,000 back.", 5, 1)
		_settle(hm[0])
		var band := menu.trial.band.get_global_rect()
		if not Rect2(Vector2.ZERO, case[0]).encloses(band) or menu.trial._row.size.x < 8 * TrialScreen.PLATE + 7 * TrialScreen.PLATE_GAP:
			bad.append("the trial's band %s, its row %s" % [band, menu.trial._row.size])
		for d: String in menu.trial._arrow_btns:
			if not band.encloses((menu.trial._arrow_btns[d] as Control).get_global_rect()):
				bad.append("the trial's %s button" % d)
		menu.trial.give_up()
		menu.trial.close()
		for k in SaveData.PRESETS:
			UiData.set_preset("racer", k, "Qualifying", {"wing": 0, "compound": 1})
		for change: bool in [false, true]:
			if change:
				menu.presets.edit("racer", 1)
			else:
				menu.presets.keep("racer", {"wing": 5, "compound": 1})
			_settle(hm[0])
			var room := menu.presets.band.get_global_rect()
			if not Rect2(Vector2.ZERO, case[0]).encloses(room):
				bad.append("the presets' band %s" % room)
			var parts: Array = []
			for row: Array in menu.presets.rows():
				parts.append_array(row)
			for i in parts.size():
				var r: Rect2 = (parts[i] as Control).get_global_rect()
				if not room.encloses(r) or r.size.x < (parts[i] as Control).get_combined_minimum_size().x:
					bad.append("the presets' %s sticks out: %s of %s" % [parts[i], r, room])
				for j in i:
					if (parts[j] as Control).get_global_rect().grow(-0.6).intersects(r.grow(-0.6)):
						bad.append("the presets' %s over %s" % [parts[i], parts[j]])
			menu.presets.close()
		t.check(bad.is_empty(), "%dx%d (%s): every page's parts inside it and apart%s" % [case[0].x, case[0].y, case[1], "" if bad.is_empty() else ": " + "; ".join(bad)])
		hm[0].free()
	CupPage.picked_cup = ""
	CupPage.picked_level = ""
	RacePage.kind = "trial"
	UiData.reset()


# ================================================================= getting around

func _tabs(t) -> void:
	t.section("the tabs and the way back")
	Fx.save_data_v5()
	RacePage.kind = "trial"
	var hm := _menu(t, 0)
	var menu: MainMenu = hm[1]
	var order := []
	for i in 5:
		_keys(menu, ["KeyE"])
		order.append(menu.stack.back())
	t.check(order == ["garage", "cups", "records", "ai", "race"] and menu.top.tab == "race" and menu.stack == ["race"], "E goes through the tabs, round to the tracks")
	_keys(menu, ["KeyQ"])
	t.check(menu.page() == menu.ai and menu.top.tab == "ai" and menu.ai.visible and not menu.track_page.visible, "Q goes the other way: the AI lab, its tab lit, only its page showing")
	_keys(menu, ["Escape"])
	t.check(menu.page() == menu.track_page, "Esc: back to the tracks")
	_keys(menu, ["Enter"])
	_keys(menu, ["Enter"])
	var at_car: bool = menu.stack == ["race", "kinds", "car"]
	_keys(menu, ["KeyU"])
	var over: bool = menu.stack == ["race", "kinds", "car", "garage"] and menu.top.tab == "garage"
	_keys(menu, ["Escape"])
	t.check(at_car and over and menu.page() == menu.car_page and menu.top.tab == "race", "Enter twice: the car page; U: the garage over it; Esc: back to the car page")
	_keys(menu, ["KeyT"])
	menu.go_tab("race")
	var kept: bool = menu.page() == menu.car_page
	menu.go_tab("race")
	t.check(kept and menu.stack == ["race"], "from another tab RACE goes back to where you were on the way to a race, from there to the tracks")
	for k: Array in [["KeyU", "garage"], ["KeyT", "cups"], ["KeyR", "records"], ["KeyO", "settings"]]:
		_keys(menu, [k[0]])
		var opened: bool = menu.stack.back() == k[1]
		_keys(menu, [k[0]])
		t.check(opened and menu.stack == ["race"], "%s opens the %s from anywhere and closes it again" % [String(k[0]).trim_prefix("Key"), k[1]])
	_keys(menu, ["KeyH"])
	var ctl: bool = menu.page() == menu.settings and menu.settings.part == "controls"
	_keys(menu, ["KeyO"])
	_keys(menu, ["KeyO"])
	t.check(ctl and menu.settings.part == "controls", "H opens the settings at the controls; the settings open where they were left")
	menu.settings.show_part("display")
	_keys(menu, ["Slash"])
	t.check(menu.page() == menu.settings and menu.settings.part == "controls", "with the settings open, ? goes to the controls")
	_keys(menu, ["Escape"])
	var quits := _count(menu.quit_requested)
	_keys(menu, ["Escape"])
	t.check(menu.stack == ["race"] and quits.size() == 1, "Esc on the tracks asks to leave the game")
	_keys(menu, ["Enter"])
	_keys(menu, ["Backspace"])
	t.check(menu.stack == ["race"] and quits.size() == 1, "Backspace goes back too")
	menu.go_tab("cups")
	menu.show_menu(false)
	var gone: bool = not menu.visible and not menu.cups.visible
	menu.show_menu(true)
	t.check(gone and menu.stack == ["race"] and menu.track_page.visible, "after a race the menu opens with the tracks")
	menu.show_menu(false)
	menu.go_tab("ai")
	var ai_first: bool = menu.stack.back() == "ai"
	hm[0].free()
	t.check(ai_first, "a page can be opened before the menu shows")
	UiData.reset()


func _pad(t) -> void:
	t.section("the gamepad")
	Fx.save_data_v5()
	RacePage.kind = "trial"
	var hm := _menu(t)
	var menu: MainMenu = hm[1]
	var tp := menu.track_page
	_keys(menu, ["NavLeft"], true)
	t.check(menu.selected_track == 8 and tp.at == tp.strip and not tp.race_btn.focused, "left on the tracks: the track before (the picked photo shows where you are)")
	t.check(menu.bar.items[0].code == "PadA" and menu.top._caps[0].get("code") != "KeyQ", "the bars show the pad's buttons now")
	_keys(menu, ["NavUp"], true)
	t.check(tp.at == tp.race_btn and tp.race_btn.focused, "up from the photos: the yellow button, outlined")
	_keys(menu, ["NavDown"], true)
	t.check(tp.at == tp.strip and menu.selected_track == 8 and not tp.race_btn.focused, "down again: the photos")
	_keys(menu, ["NavRight"], true) # (back to an all-asphalt track, whose opponents stay as they are)
	_keys(menu, ["PadA"], true)
	var kinds: bool = menu.page() == menu.race_page
	_keys(menu, ["NavRight"], true)
	var duel: bool = RacePage.kind == "duel"
	_keys(menu, ["NavDown"], true)
	var rp := menu.race_page
	var on_ai: bool = rp.at == rp.ai_c and rp.ai_c.focused
	_keys(menu, ["NavRight"], true)
	t.check(kinds and duel and on_ai and UiData.opponent() == "amateur", "A: the kinds of race; right: Duel; down: its opponents; right: the Amateur")
	_keys(menu, ["PadA"], true)
	var starts := _count(menu.race_ghost)
	var cp := menu.car_page
	var at_car: bool = menu.page() == cp and cp.at == cp.strip
	_keys(menu, ["PadA"], true)
	t.check(at_car and starts.size() == 1, "A: the cars; A: the race starts")
	_keys(menu, ["PadB"], true)
	_keys(menu, ["PadB"], true)
	t.check(menu.stack == ["race"], "B twice: back to the tracks")
	_keys(menu, ["PadY"], true)
	t.check(UiData.picked_car() == "kestrel" and (tp.tower.rows[0] as Dictionary).text == "With the Kestrel", "Y: the next car, its times beside the track")
	_keys(menu, ["PadRB"], true)
	_keys(menu, ["PadX"], true)
	t.check(menu.page() == menu.garage and menu.garage.view == "looks", "RB: the garage; X: the looks")
	_keys(menu, ["PadX"], true)
	_keys(menu, ["PadLB"], true)
	_keys(menu, ["PadStart"], true)
	var set_open: bool = menu.page() == menu.settings
	_keys(menu, ["PadStart"], true)
	_keys(menu, ["PadBack"], true)
	t.check(set_open and menu.page() == menu.settings and menu.settings.part == "controls", "Menu: the settings; View: the controls")
	_keys(menu, ["PadB"], true)
	_keys(menu, ["ArrowRight"], false)
	t.check(menu.bar.items[0].code == "Enter", "a key on the keyboard: its keys are shown again")
	UiData.set_setting("car", "racer")
	hm[0].free()
	UiData.reset()


func _mouse(t) -> void:
	t.section("the mouse")
	Fx.save_data_v5()
	RacePage.kind = "trial"
	var hm := _menu(t, 0)
	var menu: MainMenu = hm[1]
	menu.input = MenuInput.new()
	menu.add_child(menu.input)
	menu.track_page.strip.tiles[4].pressed.emit()
	var picked: bool = menu.selected_track == 4 and menu.page() == menu.track_page
	menu.track_page.strip.tiles[4].pressed.emit()
	t.check(picked and menu.page() == menu.race_page, "a click picks a track, a click on the picked one goes on")
	menu.race_page.cards.cards[2].pressed.emit()
	var grid: bool = RacePage.kind == "grid" and menu.page() == menu.race_page
	menu.race_page.go_btn.pressed.emit()
	t.check(grid and menu.page() == menu.car_page and menu.pending == "race_field", "a click on Grid race picks it, its yellow button goes on to the cars")
	var goes := _count(menu.race_field)
	menu.car_page.strip.tiles[0].pressed.emit()
	t.check(goes.size() == 1, "a click on the picked car starts")
	menu.bar.prompt("Back").pressed.emit()
	menu.handle_keys(menu.input)
	t.check(menu.page() == menu.race_page, "the keys at the bottom can be clicked: Back")
	menu.top.tab_button("cups").pressed.emit()
	var cups: bool = menu.page() == menu.cups
	menu.top.gear_pressed.emit()
	var gear: bool = menu.page() == menu.settings
	menu.top.gear_pressed.emit()
	t.check(cups and gear and menu.page() == menu.cups, "a click on a tab opens it, the gear opens the settings and closes them")
	menu.go_tab("race")
	menu.go_tab("race")
	_keys(menu, ["ArrowUp"])
	var ring: bool = menu.track_page.race_btn.focused
	menu.page().show_focus(false)
	t.check(ring and not menu.track_page.race_btn.focused, "the outline shows for the keys and goes when the mouse moves")
	_keys(menu, ["ArrowDown"])
	t.check(menu.track_page.at == menu.track_page.race_btn and menu.track_page.race_btn.focused, "the first arrow key after the mouse only shows where the highlight is")
	RacePage.kind = "trial"
	hm[0].free()
	UiData.reset()


# ================================================================= the tracks

## (v7.2.0) A real arrow key held down goes on moving, but not in the page that opens meanwhile.
func _held(t) -> void:
	t.section("an arrow key held down")
	Fx.save_data_v5()
	var hm := _menu(t, 0)
	var menu: MainMenu = hm[1]
	menu.input = Fx.FakeInput.new()
	var hold := func(down: bool, frames: int) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_RIGHT
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		if down:
			_keys(menu, ["ArrowRight"])
		for i in frames:
			menu._process(0.05)
	hold.call(true, 14)
	var far := menu.selected_track
	_keys(menu, ["Enter"])
	_settle(menu.page())
	var cards := menu.race_page.cards
	var first := cards.at
	for i in 30:
		menu._process(0.05)
	var rests: bool = menu.page() == menu.race_page and cards.at == first
	hold.call(false, 1)
	hold.call(true, 9)
	var on := cards.at
	hold.call(false, 1)
	t.check(far >= 4 and rests and on > first + 1, "right held goes on along the tracks (to %d), rests in the page Enter opens, and pressed again there it goes on (card %d to %d)" % [far + 1, first + 1, on + 1])
	(hm[0] as Control).free()


func _tracks(t) -> void:
	t.section("the tracks page")
	Fx.save_data_v5()
	var hm := _menu(t)
	var menu: MainMenu = hm[1]
	var tp := menu.track_page
	var picked := _count(menu.track_selected, 1)
	for pair in [["Digit1", 0], ["Digit0", 9], ["Minus", 10], ["Equal", 11], ["Numpad5", 4]]:
		_keys(menu, [pair[0]])
		t.check(menu.selected_track == pair[1] and tp.name_l.text == UiData.track_info(pair[1]).name, "%s picks track %d, %s" % [pair[0], pair[1] + 1, tp.name_l.text])
	t.check(picked == [0, 9, 10, 11, 4], "the game hears of every pick (it builds the track behind the menu)")
	_keys(menu, ["ArrowDown"])
	var below := menu.selected_track
	_keys(menu, ["ArrowRight"])
	_keys(menu, ["KeyA"])
	_keys(menu, ["KeyW"])
	t.check(below == 16 and menu.selected_track == 4, "down: the track under it (17); right, A and W back to track 5")
	menu.select(22)
	_keys(menu, ["ArrowRight"])
	t.check(menu.selected_track == 22, "right from the last track stays there")
	for case: Array in [[2, "Circuit · 3 laps · %.2f km a lap · Asphalt, dirt" % (Tracks.build("ramp-rally").length / 1000.0)],
			[7, "Sprint · %.2f km · Asphalt, dirt, packed snow" % (Tracks.build("mountain-pass").race_length() / 1000.0)], [22, "Circuit · 1 lap · 13.59 km a lap · Asphalt"]]:
		menu.select(case[0])
		t.check(tp.stamp.text == case[1] and tp.stamp.number == UiFormat.track_number(case[0]), "track %d: %s" % [case[0] + 1, tp.stamp.text])
	menu.select(15)
	t.check(tp.stamp.text.ends_with("Asphalt, gravel") and tp.diff_l.text == TrackPage.DIFFICULTY[int(UiData.track_info(15).difficulty)] and tp.desc_l.text == UiData.track_info(15).description,
		"a rally stage: \"%s\", %s" % [tp.stamp.text, tp.diff_l.text])
	# the times beside it
	menu.select(9)
	var rows := tp.tower.rows
	var m := UiData.medal_times("night-highway", "racer")
	t.check(rows.size() == 7 and rows[0].text == "With the Racer" and _row(rows, "Your best").value == "3:35.050" and _row(rows, "Gold").value == UiFormat.time(m.gold) and _row(rows, "Best score").value == "66,000",
		"the times: your best 3:35.050, the four medals, the best score")
	var got := UiData.medal_for(m, 215.05)
	var next := String(UiData.next_medal(m, 215.05).medal)
	var marks_ok := got != "" and next != ""
	for id: String in UiStyle.MEDAL_ORDER:
		var r := _row(rows, UiStyle.MEDAL_NAMES[id])
		marks_ok = marks_ok and bool(r.on) == (id == next) and bool(r.tick) == (float(m[id]) >= 215.05)
	t.check(marks_ok, "the medals you hold are ticked (%s and what is under it), the next one (%s) is yellow" % [got, next])
	UiData.set_setting("car", "sarthe")
	menu.refresh()
	t.check(_row(tp.tower.rows, "Your best").value == "—" and _row(tp.tower.rows, "Best score").value == "—", "no run with that car: dashes")
	UiData.set_setting("car", "racer")
	var ids := UiData.car_ids()
	_keys(menu, ["KeyC"])
	var c1 := UiData.picked_car()
	_keys(menu, ["KeyC", "Shift+KeyC"])
	_keys(menu, ["KeyC", "Shift+KeyC"])
	t.check(c1 == ids[1] and UiData.picked_car() == ids[ids.size() - 1], "C: the next car; Shift+C the one before, round to the last")
	UiData.set_setting("car", "racer")
	menu.refresh()
	t.check(tp.strip.tiles.size() == 23 and tp.strip.tiles[9].picked and tp.strip.tiles[9].medal == got and tp.strip.tiles[3].medal == "" and tp.note() == "23 of 23 tracks open",
		"the photos: 23, the picked one lit, the medal you hold on it; %s" % tp.note())
	var tr := UiData.track_info(9)
	t.check(tp.race_btn.text == "Race" and not tp.lock_row.visible and not tp.watch_btn.visible and tr.name == "Night Highway", "an open track: RACE, nothing about a lock")
	t.check(not menu.covers_world, "the 3D world shows behind it")
	hm[0].free()
	UiData.reset()


## Shut tracks (v6.8.0): the store's career.tracks_open.
func _locked(t) -> void:
	t.section("shut tracks and NEW ones")
	Fx.save_data_v5()
	RacePage.kind = "trial"
	var hm := _menu(t)
	var menu: MainMenu = hm[1]
	var tp := menu.track_page
	var tiles := tp.strip.tiles
	UiData.store.career.tracks_open = ["hairpin-valley"]
	menu.select(0)
	t.check(UiData.open_track_count() == 2 and not tiles[0].locked and not tiles[1].locked and tiles[2].locked and tiles[22].locked and tp.note() == "2 of 23 tracks open" and
		tiles[2].tooltip_text == "Win bronze or better on Hairpin Valley to open it", "two tracks open: a padlock on the other 21 (Ramp Rally: \"%s\")" % tiles[2].tooltip_text)
	_keys(menu, ["Digit3"])
	t.check(menu.selected_track == 2 and tp.lock_row.visible and tp.lock_l.text == "Win bronze or better on Hairpin Valley to open it" and tp.race_btn.text == "Go to Hairpin Valley" and tp.watch_btn.visible,
		"3 picks shut Ramp Rally: what opens it, a button to the track to win, and watching the AI there")
	_keys(menu, ["Enter"])
	t.check(menu.selected_track == 1 and menu.page() == tp, "Enter goes to Hairpin Valley")
	menu.select(5)
	t.check(tp.lock_l.text.ends_with(". Hairpin Valley comes first.") and tp.race_btn.text == "Go to Hairpin Valley", "one further on: \"%s\"" % tp.lock_l.text)
	tp.watch_btn.pressed.emit()
	var rp := menu.race_page
	var only_watch: bool = menu.page() == rp and RacePage.kind == "watch" and rp.cards.cards[0].locked and rp.cards.cards[1].locked and rp.cards.cards[2].locked and not rp.cards.cards[3].locked
	_keys(menu, ["Digit1"])
	_keys(menu, ["ArrowLeft"])
	t.check(only_watch and RacePage.kind == "watch" and rp.cards.at == 3 and rp.cards.cards[0].foot == "This track is still locked", "watching is the only race there; the others stay shut")
	RacePage.kind = "trial"
	_keys(menu, ["Escape"])
	# a track a finish just opened is NEW until it is picked or the menu is left
	UiData.store.career.tracks_open = ["hairpin-valley", "ramp-rally"]
	UiData.mark_new_track("ramp-rally")
	menu.select(1)
	var was_new: bool = tiles[2].tag == "NEW" and not tiles[2].locked and tiles[1].tag == ""
	menu.select(2)
	var seen: bool = tiles[2].tag == ""
	UiData.mark_new_track("ramp-rally")
	menu.select(0)
	menu.show_menu(false)
	menu.show_menu(true)
	t.check(was_new and seen and tiles[2].tag == "", "a track you just opened is NEW until you pick it or leave the menu")
	hm[0].free()
	UiData.reset()


# ================================================================= the kinds of race

func _kinds(t) -> void:
	t.section("the race page")
	Fx.save_data_v5()
	RacePage.kind = "trial"
	RacePage.laps = 0
	var hm := _menu(t)
	var menu: MainMenu = hm[1]
	var rp := menu.race_page
	menu.open_races()
	var foots := func() -> Array: return rp.cards.cards.map(func(c: UiCards.Card) -> String: return c.foot)
	var next := String(UiData.next_medal(UiData.medal_times("night-highway", "racer"), 215.05).medal)
	var want := ["%s pays %s" % [UiStyle.MEDAL_NAMES[next], UiFormat.money(int(UiData.medal_pays("night-highway", "racer", next).money))],
		"Beating Rookie pays %s" % UiFormat.money(int(UiData.opponent_levels("night-highway", "racer")[0].pays.money)),
		"A win pays %s" % UiFormat.money(int(UiData.field_pays("night-highway", "racer", "rookie", 1).money)), ""]
	t.check(foots.call() == want, "four kinds of race, each with what it pays now: %s" % ", ".join(want))
	t.check(rp.ghost_c.visible and not rp.ai_c.visible and not rp.laps_c.visible and rp.ghost_c.value == true and rp.info_l.text.begins_with("G switches the ghost"), "Time trial: your best run as a ghost, on")
	_keys(menu, ["ArrowDown"])
	_keys(menu, ["ArrowRight"])
	t.check(rp.at == rp.ghost_c and UiData.get_setting("ghost") == false, "down to it, right: off")
	UiData.set_setting("ghost", true)
	_keys(menu, ["Digit2"])
	var lv := UiData.opponent_levels("night-highway", "racer")
	var subs := rp.ai_c.options.map(func(o: Dictionary) -> String: return String(o.get("sub", "")))
	t.check(RacePage.kind == "duel" and rp.at == rp.cards and rp.ai_c.visible and rp.ai_c.caption == "Opponent" and rp.ai_c.options.size() == 6 and subs[2] == RacePage.short_time(float(lv[2].time)) and
		subs[5] == "generation 60", "2: Duel; five AI levels with the time each finishes in and My AI (%s)" % ", ".join(subs))
	menu.select_opponent("pro")
	var pay := Economy.payout("night-highway", "", "pro", PackedStringArray())
	t.check(foots.call()[1] == "Beating Pro pays %s" % UiFormat.money(int(pay.money)) and rp.info_l.text.begins_with("Pro: between gold and silver pace."), "the Pro: beating it pays %s; \"%s\"" % [UiFormat.money(int(pay.money)), rp.info_l.text])
	UiData.store.career.paid["night-highway|racer"] = ["ai-rookie", "ai-amateur", "ai-pro"]
	menu.refresh()
	t.check(foots.call()[1] == "Pro beaten already", "beaten before: \"%s\"" % foots.call()[1])
	menu.select_opponent(UiData.MY_AI)
	t.check(foots.call()[1] == "Your own AI pays nothing" and rp.info_l.text == "Your Racer's own AI, generation 60.", "My AI: \"%s\", pays nothing" % rp.info_l.text)
	_keys(menu, ["Digit3"])
	var laps := rp.laps_c.options.map(func(o: Dictionary) -> int: return int(o.id))
	t.check(rp.field_c.visible and not rp.ai_c.visible and rp.field_c.value == "rookie" and rp.laps_c.visible and laps == [0] + Array(Field.ENDURANCE_LAPS) and rp.info_l.text.begins_with("Six cars"),
		"3: Grid race; AI drivers only (your own AI doesn't race in it: the Rookie), the laps %s" % [laps])
	rp.laps_c.pick(2)
	t.check(RacePage.laps == Field.ENDURANCE_LAPS[1] and rp.info_l.text.begins_with("Endurance: ten cars"), "%d laps: \"%s\"" % [RacePage.laps, rp.info_l.text])
	_keys(menu, ["Enter"])
	t.check(menu.pending == "race_field" and UiData.opponent() == "rookie" and menu.car_page.stamp.text == "Night Highway · Rookie grid, %d laps" % RacePage.laps, "Enter: the cars, with \"%s\" over them" % menu.car_page.stamp.text)
	_keys(menu, ["Escape"])
	menu.select(7)
	t.check(RacePage.laps == 0 and not rp.laps_c.visible and rp.info_l.text.contains("start to finish"), "a sprint has no laps to pick")
	_keys(menu, ["Digit4"])
	var watch: bool = rp.ai_c.visible and rp.ai_c.caption == "Driver"
	_keys(menu, ["Enter"])
	t.check(watch and menu.pending == "watch_ai" and menu.car_page.go_btn.text == "Watch", "4: Watch the AI, its driver; the car page's button says WATCH")
	_keys(menu, ["Escape"])
	UiData.store.network = null
	menu.refresh()
	t.check(rp.ai_c.options[5].off and rp.ai_c.options[5].sub == "not trained", "no AI of your own: it can't be picked")
	t.check(not menu.covers_world, "the 3D world shows behind it")
	RacePage.kind = "trial"
	hm[0].free()
	UiData.reset()


# ================================================================= the car

func _cars(t) -> void:
	t.section("the car page and buying a car")
	Fx.save_data_v5()
	UiData.store.career.money = 15000
	UiData.store.career.points = 1234
	var hm := _menu(t, 9)
	var menu: MainMenu = hm[1]
	var cp := menu.car_page
	t.check(menu.top.money_l.text == "$15,000" and menu.top.points_l.text == "1,234 PTS", "the money and the points at the top of every page: %s, %s" % [menu.top.money_l.text, menu.top.points_l.text])
	menu.ask_car("drive")
	t.check(cp.stamp.number == "10" and cp.stamp.text == "Night Highway · Time trial" and cp.name_l.text == "Racer" and cp.go_btn.text == "Start" and not cp.go_btn.disabled and cp.garage_btn.visible and
		menu.covers_world, "what starts, over the car: \"%s\"; the Racer is yours: START" % cp.stamp.text)
	var tiles := cp.strip.tiles
	var ids := UiData.car_ids()
	var shut := range(tiles.size()).filter(func(k: int) -> bool: return tiles[k].locked)
	t.check(tiles.size() == 9 and shut == [1, 2, 3, 4, 5, 6, 7, 8] and tiles[1].side == "$10,000" and tiles[1].side_color == UiStyle.GOOD and tiles[8].side == "$50,000" and tiles[8].side_color == UiStyle.TEXT_3 and
		tiles[0].side == "3:35.0" and tiles[0].medal == UiData.medal_for(UiData.medal_times("night-highway", "racer"), 215.05),
		"nine cars: your time and medal here on the Racer, a price on each of the others (green where the money is there)")
	var b := cp.bars.bars
	t.check(b.map(func(x: Dictionary) -> String: return x.name) == ["Speed", "Accel", "Grip", "Brakes", "Drift", "Nitro"] and String(b[0].text) == "278 km/h", "six bars: Speed (%s), Accel, Grip, Brakes, Drift, Nitro" % b[0].text)
	_keys(menu, ["ArrowRight", ])
	_keys(menu, ["ArrowRight"])
	_keys(menu, ["ArrowRight"])
	var picks := UiData.picked_car()
	t.check(picks == "drifter" and cp.name_l.text == "Drifter" and cp.go_btn.text == "Buy $14,000" and not cp.go_btn.disabled and not cp.garage_btn.visible and not cp.setup.visible,
		"three to the right: the Drifter, BUY $14,000; no garage or set-up for a car that isn't yours")
	var drives := _count(menu.drive)
	_keys(menu, ["Enter"])
	t.check(drives.size() == 1, "Enter asks for the race; the game asks to buy the car first (tests/test_game.gd)")
	menu.select_car("vortex")
	_keys(menu, ["Enter"])
	t.check(cp.go_btn.text == "Need $15,000 more" and cp.go_btn.disabled and drives.size() == 1, "the Vortex ($30,000): \"%s\", and nothing starts" % cp.go_btn.text)
	var r1 := UiData.buy_car("drifter")
	var r2 := UiData.buy_car("vortex")
	var r3 := UiData.buy_car("drifter")
	menu.select_car("drifter")
	t.check(r1.ok and not r2.ok and r2.error == "money" and int(r2.short) == 29000 and r3.error == "owned" and UiData.money() == 1000 and not tiles[3].locked and tiles[3].side == "" and
		cp.go_btn.text == "Start" and menu.top.money_l.text == "$1,000", "the Drifter bought: START, $1,000 left; the Vortex is $29,000 short")
	# what the page starts
	var got := {"race_ghost": _count(menu.race_ghost), "race_field": _count(menu.race_field), "watch_ai": _count(menu.watch_ai), "cup_start": _count(menu.cup_start, 2)}
	var says := {}
	UiData.set_setting("opponent", "expert")
	RacePage.laps = 0
	for k: String in got:
		var args: Array = ["rookie", "pro"] if k == "cup_start" else []
		menu.ask_car(k, args)
		says[k] = "%s %s (%s)" % [cp.stamp.number, cp.stamp.text, cp.go_btn.text]
		_keys(menu, ["Enter"])
	t.check(says == {"race_ghost": "10 Night Highway · Against the Expert AI (Start)", "race_field": "10 Night Highway · Expert grid (Start)", "watch_ai": "10 Night Highway · Watching the Expert AI (Watch)",
		"cup_start": "1 Rookie Cup · Pro drivers (Race)"} and got.race_ghost.size() == 1 and got.race_field.size() == 1 and got.watch_ai.size() == 1 and got.cup_start == [["rookie", "pro"]],
		"each kind of race says what it is and starts: %s" % ", ".join(says.values()))
	t.check(menu.stack == ["race", "cups", "car"] and menu.top.tab == "cups" and cp.track_id == "rookie-oval", "a cup's race: under CUPS, its first track's set-up")
	menu.ask_car("watch_ai")
	menu.select_car("sarthe")
	t.check(cp.go_btn.text == "Watch" and not cp.go_btn.disabled and cp.can_start(), "the AI can be watched in a car that isn't yours")
	hm[0].free()
	UiData.reset()


## The tyres (v6.39) and the wing (v6.38) for a car on a track.
func _setup(t) -> void:
	t.section("the set-up: tyres and wing for this track")
	Fx.save_data_v5()
	var hm := _menu(t, 9)
	var menu: MainMenu = hm[1]
	var cp := menu.car_page
	menu.ask_car("drive")
	var tid := "night-highway"
	var kept := func() -> bool: return ((UiData.store.career.get("setups", {}) as Dictionary).get("racer", {}) as Dictionary).has(tid)
	t.check(cp.setup.visible and cp.track_id == tid and cp.setup_l.text.contains("Night Highway: asphalt") and cp.tyres_c.options.size() == 4 and int(cp.tyres_c.value) == 1 and
		cp.wing_c.disabled and cp.wing_l.text.begins_with("No wing on this car yet"), "the Racer on Night Highway (\"%s\"): Medium tyres, no wing yet" % cp.setup_l.text)
	cp.tyres_c.pick(0)
	t.check(int(UiData.get_setup("racer", tid).compound) == 0 and cp.tyres_l.text.contains("more grip on asphalt") and cp.at == cp.tyres_c, "Soft: kept for that car and track; \"%s\"" % cp.tyres_l.text)
	_keys(menu, ["ArrowRight"])
	_keys(menu, ["ArrowRight"])
	t.check(int(cp.tyres_c.value) == 1 and not kept.call(), "the arrows change them too; Medium again: nothing kept")
	UiData.store.career.upgrades = {"racer": [0, 0, 0, 0, 0, 0, 0, 0, 0, 3]}
	menu.refresh()
	var all: bool = not cp.wing_c.disabled and int(cp.wing_c.value) == 3 and cp.wing_c.options.size() == 6 and cp.wing_c.options[4].off and not cp.wing_c.options[3].off
	cp.pick_wing(2)
	var two: bool = int(cp.wing_c.value) == 2 and int(UiData.get_setup("racer", tid).wing) == 2 and cp.wing_l.text.contains("km/h")
	cp.pick_wing(3)
	t.check(all and two and int(cp.wing_c.value) == 3 and int(UiData.get_setup("racer", tid).wing) == 5 and not kept.call(),
		"three wing levels: all three used, 4 and 5 can't be picked; 2 is kept for that track; 3 is all of it again, nothing kept")
	UiData.set_setting("opponent", "pro")
	menu.ask_car("watch_ai")
	var none: bool = not cp.setup.visible
	menu.select_opponent(UiData.MY_AI)
	t.check(none and cp.setup.visible, "an AI level drives without your set-up, your own AI with it")
	hm[0].free()
	UiData.reset()


## (v7.3) Set-ups kept by name: the window that names them, and loading one on another track.
func _presets(t) -> void:
	t.section("presets: set-ups kept by name, for every track")
	Fx.save_data_v5()
	UiData.store.career.upgrades = {"racer": [0, 0, 0, 0, 0, 0, 0, 0, 0, 3]}
	var hm := _menu(t, 9)
	var menu: MainMenu = hm[1]
	var cp := menu.car_page
	var w := menu.presets
	# the places as they show, the yellow one with a star
	var show := func() -> String:
		return ", ".join(cp.presets_c.items.map(func(o: Dictionary) -> String: return String(o.text) + ("*" if bool(o.get("on", false)) else "")))
	# (the line says that its text changed at the end of a frame; none pass here)
	var type := func(words: String) -> void:
		for ch in words:
			_type_key(t, KEY_SPACE if ch == " " else (ch.to_upper().unicode_at(0)) as Key, ch)
			w.field.line.text_changed.emit(w.field.line.text)
	menu.ask_car("drive")
	_settle(hm[0])
	t.check(show.call() == "Empty, Empty, Empty" and cp.save_btn.text == "Save preset" and menu.bar.prompt("Presets") != null, "none yet: three empty places")
	cp.tyres_c.pick(0)
	cp.pick_wing(2)
	_keys(menu, ["KeyP"])
	t.check(w.visible and w.title_l.text == "Save this set-up" and w.text_l.text == "Soft tyres, wing 2. The Racer can load it on every track." and w.field.text == "Sprint" and w.field.line.has_focus() and
		w.field.line.get_selected_text() == "Sprint" and not w.place_c.visible and not w.del_b.visible, "P: \"%s\", a name that suits it is written in and marked" % w.text_l.text)
	_keys(menu, ["Enter"])
	t.check(not w.visible and menu.stack == ["race", "kinds", "car"] and show.call() == "Sprint*, Empty, Empty" and UiData.get_presets("racer")[0] == {"name": "Sprint", "wing": 2, "compound": 0} and
		cp.save_btn.text == "Edit preset" and String(cp.presets_c.items[0].sub) == "Soft, wing 2", "Enter keeps it (and starts nothing): %s, %s" % [show.call(), cp.presets_c.items[0].sub])

	# a name of your own, typed; the letters are the name's, whatever they do on the page
	cp.tyres_c.pick(2)
	cp.pick_wing(0)
	_keys(menu, ["KeyP"])
	var before := [w.field.text, w.place, w.place_c.visible]
	type.call("le mans")
	_keys(menu, ["KeyU", "KeyC", "KeyD", "KeyS", "KeyE", "Digit1", "Space", "Backspace"])
	t.check(before == ["Long race", 1, true] and w.visible and w.field.text == "le mans" and w.names_c.index_of(w.names_c.value) == -1 and menu.stack.back() == "car" and UiData.picked_car() == "racer" and
		String(w.place_c.options[0].text) == "Sprint" and String(w.place_c.options[1].text) == "Empty", "typing \"le mans\" writes over the name given; U, C, D, S, E, 1, Space and Backspace do nothing else")
	type.call("wwwwwwwwwwwwww")
	var long: String = w.field.text
	t.check(UiSlots.fits(long) and not UiSlots.fits(long + "w") and long.begins_with("le mansww") and long.length() <= SaveData.PRESET_NAME, "a name only gets as long as its button shows (\"%s\")" % long)
	w.field.text = "Le Mans"
	_keys(menu, ["Enter"])
	t.check(show.call() == "Sprint, Le Mans*, Empty" and UiData.get_presets("racer")[1] == {"name": "Le Mans", "wing": 0, "compound": 2} and String(cp.presets_c.items[1].sub) == "Hard, no wing", "kept in the first empty place")

	# another track: one key, one click
	menu.select(11)
	menu.ask_car("drive")
	_settle(hm[0])
	var fresh: String = show.call()
	_keys(menu, ["Digit1"])
	t.check(fresh == "Sprint, Le Mans, Empty" and show.call() == "Sprint*, Le Mans, Empty" and UiData.get_setup("racer", "seaside-stunts") == {"wing": 2, "compound": 0} and int(cp.tyres_c.value) == 0 and
		int(cp.wing_c.value) == 2 and UiData.get_setup("racer", "night-highway") == {"wing": 0, "compound": 2}, "1 loads the first on Seaside Stunts; Night Highway keeps its own")
	_click(cp.presets_c, cp.presets_c.item_rect(1).get_center())
	var second: bool = show.call() == "Sprint, Le Mans*, Empty" and int(cp.tyres_c.value) == 2 and not w.visible
	_click(cp.presets_c, cp.presets_c.item_rect(1).get_center())
	t.check(second and w.visible and w.editing and w.title_l.text == "Le Mans" and w.del_b.visible and w.yes_b.text == "Rename" and not w.place_c.visible, "a click loads the second; a click on the one in use opens it to rename or delete")
	type.call("Night")
	_keys(menu, ["Enter"])
	var named: bool = show.call() == "Sprint, Night*, Empty" and UiData.get_presets("racer")[1] == {"name": "Night", "wing": 0, "compound": 2}
	_keys(menu, ["KeyP"])
	_keys(menu, ["ArrowDown"])
	_keys(menu, ["ArrowDown"])
	var at_yes: bool = w.yes_b.focused and not w.yes_b.key_rests
	_keys(menu, ["ArrowRight"])
	var at_del: bool = w.del_b.focused and w.yes_b.key_rests
	_keys(menu, ["Enter"])
	t.check(named and at_yes and at_del and not w.visible and show.call() == "Sprint, Empty, Empty" and UiData.get_setup("racer", "seaside-stunts") == {"wing": 0, "compound": 2},
		"renamed; then down, down, right and Enter deletes it, and the car stays as it is set")

	# the row of places: over one that is taken it brings its name along, unless you typed one
	_keys(menu, ["KeyP"])
	_keys(menu, ["ArrowDown"])
	_keys(menu, ["ArrowDown"])
	_keys(menu, ["ArrowLeft"])
	t.check(w.place == 0 and w.field.text == "Sprint" and w.yes_b.text == "Replace Sprint" and w.names_c.index_of("Sprint") >= 0, "the place of Sprint: REPLACE SPRINT, under its name")
	_keys(menu, ["ArrowRight"])
	var back: bool = w.place == 1 and w.field.text == "Long race" and w.yes_b.text == "Save"
	type.call("Mine")
	_keys(menu, ["ArrowDown"])
	_keys(menu, ["ArrowDown"])
	_keys(menu, ["ArrowLeft"])
	var stays: bool = w.place == 0 and w.field.text == "Mine"
	_keys(menu, ["Escape"])
	t.check(back and stays and not w.visible and menu.stack.back() == "car" and show.call() == "Sprint, Empty, Empty", "an empty place again: SAVE; a name of your own stays; Esc leaves everything as it was")
	_click(cp.presets_c, cp.presets_c.item_rect(2).get_center())
	_keys(menu, ["Enter"])
	t.check(show.call() == "Sprint, Empty, Long race*", "a click on an empty place keeps it there")
	cp.tyres_c.pick(3)
	cp.pick_wing(1)
	_keys(menu, ["KeyP"])
	_keys(menu, ["Enter"])
	cp.pick_wing(3)
	_keys(menu, ["KeyP"])
	t.check(show.call() == "Sprint, Rally, Long race" and w.place == 0 and w.yes_b.text == "Replace Sprint", "all three taken: it asks for one to replace")
	_keys(menu, ["Escape"])

	# a gamepad: X, a name to pick, A
	UiData.drop_preset("racer", 0)
	menu.refresh()
	_keys(menu, ["PadX"], true)
	var on_names: bool = w.visible and w.names_c.focused
	_keys(menu, ["PadRight", "NavRight"], true)
	var picked: String = w.field.text
	_keys(menu, ["PadA"], true)
	t.check(on_names and picked == "All-round" and show.call() == "All-round*, Rally, Long race", "a gamepad starts on the names: X, right, A keeps it as All-round (%s)" % show.call())
	_keys(menu, ["PadX"], true)
	_keys(menu, ["PadB"], true)
	t.check(not w.visible and menu.stack.back() == "car", "B closes the window, not the page")

	# the arrows on the page: along the places without loading any
	cp.tyres_c.pick(1)
	cp.set_at(cp.presets_c, false)
	cp.show_focus(true)
	cp.presets_c.at = 0
	_keys(menu, ["ArrowRight"])
	menu.show_prompts()
	t.check(cp.presets_c.at == 1 and int(cp.tyres_c.value) == 1 and menu.bar.prompt("Load Rally") != null and cp.go_btn.key_rests, "right goes on to Rally without loading it; the bar says what Enter does")
	_keys(menu, ["Enter"])
	t.check(show.call() == "All-round, Rally*, Long race" and int(cp.tyres_c.value) == 3, "Enter loads it")
	# with the mouse: a click loads one, and Enter after it is the yellow button's, as its key says
	var started := _count(menu.drive)
	cp.show_focus(false)
	_click(cp.presets_c, cp.presets_c.item_rect(2).get_center())
	var lit: bool = show.call() == "All-round, Rally, Long race*" and not cp.go_btn.key_rests
	_keys(menu, ["Enter"])
	t.check(lit and started.size() == 1 and not w.visible, "a click loads the third, Enter then starts the race")
	# more wing bought: "all of it" stays all of it; no wing at all: only the tyres count
	UiData.put_setup("racer", "seaside-stunts", UiData.get_presets("racer")[0])
	UiData.store.career.upgrades = {"racer": [0, 0, 0, 0, 0, 0, 0, 0, 0, 4]}
	menu.refresh()
	var more: bool = show.call() == "All-round*, Rally, Long race" and String(cp.presets_c.items[0].sub) == "Rally, wing 4"
	UiData.store.career.upgrades = {}
	menu.refresh()
	t.check(more and String(cp.presets_c.items[1].sub) == "Rally" and String(cp.presets_c.items[2].sub) == "Hard", "a preset with all of the wing gets the next level too; without a wing it says the tyres only")
	menu.select_car("kestrel")
	t.check(not cp.setup.visible or show.call() == "Empty, Empty, Empty", "another car has its own")
	hm[0].free()

	# every name on offer fits its button, and the best one comes first
	var fit := true
	for n: String in PresetScreen.NAMES:
		fit = fit and UiSlots.fits(n) and n.length() <= SaveData.PRESET_NAME
	var first := func(c: int, use: int) -> String: return PresetScreen.names({"compound": c, "wing": use}, 3)[0]
	t.check(fit and first.call(0, 5) == "Sprint" and first.call(1, 5) == "All-round" and first.call(1, 0) == "Top speed" and first.call(2, 1) == "Long race" and first.call(3, 5) == "Rally" and
		PresetScreen.names({"compound": 0, "wing": 5}, 3, ["Sprint"])[0] == "Corners", "the names on offer: one that suits the set-up first, none that is taken")
	UiData.reset()


# ================================================================= the garage

func _garage(t) -> void:
	t.section("the garage: the upgrades")
	Fx.save_data_v5()
	UiData.store.career.money = 20000
	UiData.store.career.upgrades = {"racer": [5, 0, 2, 0, 0, 1]}
	UiData.set_setting("car", "racer")
	var hm := _menu(t)
	var menu: MainMenu = hm[1]
	var g := menu.garage
	var asked := _count(menu.upgrade, 1)
	var buys := _count(menu.buy_car, 1)
	_keys(menu, ["KeyU"])
	t.check(g.visible and g.view == "parts" and g.part == "engine" and g.list.rows.size() == 11 and g.stand.car_id == "racer" and g.stand.model != null and g.stand.model.levels[0] == 5 and
		menu.covers_world and g.note() == "8 of 80 upgrade levels", "U: the Racer on its turntable with its parts on, eleven parts in the list; %s" % g.note())
	var names := g.list.rows.map(func(r: Dictionary) -> String: return String(r.text))
	t.check(names == ["Engine", "Supercharger", "Nitro", "Nitro tune", "Tyres", "Loose grip", "Suspension", "Brakes", "Weight", "Aero tune", "Wing"] and
		_row(g.list.rows, "Supercharger").sub and _row(g.list.rows, "Aero tune").sub and _row(g.list.rows, "Nitro tune").sub and not _row(g.list.rows, "Wing").sub,
		"the parts by what they do; the three tuned ones under the part they build on")
	var sc := _row(g.list.rows, "Supercharger")
	t.check(sc.pips == [1, 5] and sc.value == UiFormat.money(UiData.upgrade_price("racer", "supercharger")) and _row(g.list.rows, "Nitro tune").value == "Nitro 5" and _row(g.list.rows, "Aero tune").value == "Weight 5" and
		_row(g.list.rows, "Engine").value == UiFormat.money(UiData.upgrade_price("racer", "engine")),
		"each with its levels and the next one's price, or what it needs first (Nitro tune: %s)" % _row(g.list.rows, "Nitro tune").value)
	# the picked part
	t.check(g.level_l.text == "Level 5 of 10" and g.part_l.text == "Engine" and g.now_l.text == Upgrades.effect("engine", 5) and g._next_c.text == "Level 6" and g.next_l.text == Upgrades.effect("engine", 6) and g.buy_btn.text == "Buy %s" % UiFormat.money(UiData.upgrade_price("racer", "engine")) and
		not g.buy_btn.disabled and float(g.bars.bars[0].to) > float(g.bars.bars[0].v), "the Engine: %s, now %s, level 6 %s; the bars show what that adds" % [g.level_l.text, g.now_l.text, g.next_l.text])
	_keys(menu, ["Enter"])
	_keys(menu, ["ArrowDown"])
	var on_sc: bool = g.part == "supercharger" and g.what_l.text.contains("You fit it by hand")
	_keys(menu, ["Enter"])
	t.check(asked == ["engine", "supercharger"] and on_sc, "Enter asks to buy the picked part's next level; the supercharger says you fit it by hand")
	g.part = "nitrotune"
	menu.refresh()
	t.check(g.buy_btn.disabled and g.buy_btn.text == "Needs Nitro 5" and is_equal_approx(float(g.bars.bars[5].to), float(g.bars.bars[5].v)), "a part that isn't open yet: NEEDS NITRO 5")
	UiData.store.career.money = 10
	g.part = "tyres"
	menu.refresh()
	var price := Upgrades.price("racer", "tyres", 1)
	t.check(g.buy_btn.disabled and g.buy_btn.text == "Need %s more" % UiFormat.money(price - 10) and _row(g.list.rows, "Tyres").tone == UiStyle.TEXT_3, "$10: \"%s\", the prices grey" % g.buy_btn.text)
	# buying in the store: in order, not past the top, not for a locked car, not without the money
	UiData.store.career.money = 20000
	UiData.store.career.upgrades = {}
	var r1 := UiData.buy_upgrade("racer", "engine")
	var r2 := UiData.buy_upgrade("vortex", "engine")
	var r3 := UiData.buy_upgrade("racer", "turbo")
	menu.refresh()
	t.check(r1.ok and int(r1.level) == 1 and UiData.money() == 20000 - Upgrades.price("racer", "engine", 1) and r2.error == "locked" and r3.error == "unknown" and
		_row(g.list.rows, "Engine").pips == [1, 10] and _row(g.list.rows, "Engine").value == UiFormat.money(Upgrades.price("racer", "engine", 2)), "a level bought: one more block, the next price; nothing for a locked car or an unknown part")
	UiData.store.career.money = 10
	var r4 := UiData.buy_upgrade("racer", "tyres")
	t.check(not r4.ok and r4.error == "money" and int(r4.short) == price - 10, "without the money the store says how much is missing")
	# everything bought
	UiData.store.career.upgrades = {"racer": [10, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5]}
	g.part = "engine"
	menu.refresh()
	var full := g.list.rows.all(func(r: Dictionary) -> bool: return r.value == "Full")
	var r5 := UiData.buy_upgrade("racer", "nitro")
	var stock := preload("res://ui/pages/car_strip.gd").bars("racer", Upgrades.clean([]), Upgrades.clean([]))
	var more := true
	for k in 6:
		more = more and float(g.bars.bars[k].v) >= float(stock[k].v) and float(g.bars.bars[k].v) <= 1.0
	t.check(full and r5.error == "max" and not g.buy_btn.visible and g.note() == "80 of 80 upgrade levels" and more, "everything bought: Full, no button; no bar shorter than stock (%s, stock %s)" % [g.bars.bars[0].text, stock[0].text])
	# the looks and the other cars
	_keys(menu, ["Tab"])
	var looks: bool = g.view == "looks" and g.looks_box.visible and not g.list.visible and g.at == g.paint_c
	_keys(menu, ["Tab"])
	t.check(looks and g.list.visible and g.at == g.list, "Tab: the looks and back")
	_keys(menu, ["KeyC"])
	t.check(g.name_l.text == "Kestrel" and g.level_l.text == "Not yours yet" and g.buy_btn.text == "Need $9,990 more" and g.note() == "" and _row(g.list.rows, "Engine").value == "", "C: the Kestrel, not yours: \"%s\"" % g.buy_btn.text)
	UiData.store.career.money = 10000
	menu.refresh()
	_keys(menu, ["Enter"])
	t.check(g.buy_btn.text == "Buy $10,000" and buys == ["kestrel"], "with the money Enter asks to buy the car")
	hm[0].free()
	UiData.reset()


## (v6.41) The paint, the livery and the underglow.
func _looks(t) -> void:
	t.section("the garage: the looks")
	Fx.save_data_v5()
	UiData.set_setting("car", "racer")
	var hm := _menu(t)
	var menu: MainMenu = hm[1]
	var g := menu.garage
	menu.go_tab("garage")
	g.show_view("looks")
	t.check(g.paint_c.options.size() == Looks.list("paint").size() and g.livery_c.options.size() == Looks.list("livery").size() and g.glow_c.options.size() == Looks.list("glow").size() and int(g.paint_c.value) == 0 and
		g.paint_c.options[1].has("swatch") and not g.livery_c.options[1].has("swatch"), "every paint and glow as a colour, the liveries by name (%d, %d, %d)" % [g.paint_c.options.size(), g.livery_c.options.size(), g.glow_c.options.size()])
	_keys(menu, ["ArrowRight"])
	_keys(menu, ["ArrowRight"])
	t.check(UiData.get_looks("racer").paint == 1 and g.stand.model != null and int(g.stand.model.looks.paint) == 1, "right: the first paint, on the car at once")
	g.glow_c.pick(1)
	g.livery_c.pick(2)
	t.check(UiData.get_looks("racer") == {paint = 1, livery = 2, glow = 1} and g.stand.model.glow_decal != null, "a livery and an underglow: %s" % Looks.text(UiData.get_looks("racer")))
	menu.select_car("vortex")
	g.paint_c.pick(3)
	t.check(g.paint_c.disabled and UiData.get_looks("vortex").paint == 0 and not (UiData.store.career.get("looks", {}) as Dictionary).has("vortex"), "a car that isn't yours keeps its looks")
	# down from any paint: the liveries, the underglows, the cars (never past a row that is not under the pick)
	menu.select_car("racer")
	_settle(hm[0])
	var ways := {}
	for k in [7, 10, 13]:
		g.paint_c.pick(k)
		g.livery_c.pick(1)
		g.glow_c.pick(1)
		g.set_at(g.paint_c, false)
		var way := []
		for i in 5:
			_keys(menu, ["ArrowDown"])
			way.append("paints" if g.at == g.paint_c else ("liveries" if g.at == g.livery_c else ("glows" if g.at == g.glow_c else ("cars" if g.at == g.strip else "?"))))
		ways[k] = way
	t.check(ways.values().all(func(w: Array) -> bool: return w[0] == "liveries" and w.has("glows") and w.find("glows") > w.rfind("liveries") and w.back() == "cars"), "down from any paint: the liveries, the underglows, the cars (%s)" % ", ".join(ways[13]))
	for c: UiGridChoice in [g.paint_c, g.livery_c, g.glow_c]:
		c.pick(0)
	t.check(not (UiData.store.career as Dictionary).has("looks"), "the factory looks again: nothing kept")
	g.show_view("parts")
	hm[0].free()
	UiData.reset()


# ================================================================= the trial that fits a tuned part

## (v6.34) Over the garage: the row shows ("GET READY", presses ignored), then the clock runs; the arrow keys, WASD,
## the d-pad (both of its codes in one press) and the arrow buttons; a win, a wrong arrow, the clock, Esc; the
## result stays for a moment (Enter skips it) and `finished` comes once; the keys don't reach the page.
func _trial(t) -> void:
	t.section("the trial that fits a tuned part")
	Fx.save_data_v5()
	UiData.set_setting("car", "racer")
	var hm := _menu(t)
	var menu: MainMenu = hm[1]
	menu.go_tab("garage")
	var tr: TrialScreen = menu.trial
	var got := _count(tr.finished, 1)
	const CODE := {"up": ["ArrowUp"], "down": ["KeyS"], "left": ["PadLeft", "NavLeft"], "right": ["KeyD"]}
	# a level 1 trial: four arrows; presses before the clock starts don't count
	tr.start("Fit the supercharger", "Supercharger level 1 of 5 for the Racer", 1, 7)
	var ready_ok: bool = tr.visible and tr.running and tr.status_text == "GET READY" and tr.trial.sequence.size() == 4 and tr.title_l.text == "Fit the supercharger"
	_keys(menu, CODE[tr.trial.sequence[0]])
	ready_ok = ready_ok and tr.trial.done == 0 and tr.trial.state == "ready" and menu.garage.part == "engine"
	tr.step(TuneTrial.READY_TIME + 0.05)
	var go_ok: bool = tr.status_text == "GO" and tr.trial.state == "go"
	var seq: PackedStringArray = tr.trial.sequence
	for k in seq.size():
		if k == 2:
			(tr._arrow_btns[seq[k]] as BaseButton).pressed.emit() # (a click on the arrow button)
		else:
			_keys(menu, CODE[seq[k]], seq[k] == "left")
		tr.step(0.1)
	var won_ok: bool = tr.trial.state == "won" and tr.status_text == "FITTED" and not tr.running and tr.visible and got.is_empty() and (tr._arrow_btns["up"] as BaseButton).disabled
	tr.step(TrialScreen.RESULT_TIME + 0.05)
	t.check(ready_ok and go_ok and won_ok and got == [true] and not tr.visible and menu.garage.visible and menu.garage.part == "engine",
		"GET READY (a press doesn't count, nor reach the garage), GO, four arrows by keys, the d-pad and a click: FITTED; the result stays %.1f s, then finished once" % TrialScreen.RESULT_TIME)
	# a level 5 trial: eight arrows; a wrong one is a miss at once, Enter skips the result
	got.clear()
	tr.start("Fit the supercharger", "level 5", 5, 3)
	tr.step(TuneTrial.READY_TIME + 0.05)
	var eight: bool = tr.trial.sequence.size() == 8 and is_equal_approx(tr.trial.limit, 3.6)
	_keys(menu, CODE[tr.trial.sequence[0]])
	_keys(menu, CODE["up" if tr.trial.sequence[1] != "up" else "down"])
	var wrong_ok: bool = tr.status_text == "MISSED: WRONG ARROW" and tr.trial.done == 1 and tr.visible
	_keys(menu, ["Enter"])
	t.check(eight and wrong_ok and got == [false] and not tr.visible, "level 5: eight arrows in 3.6 s; a wrong one is a miss at once, Enter skips the result")
	# the clock running out; Esc giving up; closing after the result sends nothing more
	got.clear()
	tr.start("Fit the supercharger", "level 3", 3, 11)
	tr.step(TuneTrial.READY_TIME + 0.05)
	tr.step(1.0)
	var mid := tr.trial.left()
	tr.step(3.0)
	var time_ok: bool = tr.status_text == "MISSED: OUT OF TIME" and mid > 2.5 and mid < 2.8
	tr.close()
	var one: bool = got == [false]
	tr.start("Fit the supercharger", "level 2", 2, 5)
	_keys(menu, ["Escape"])
	var quit_ok: bool = tr.status_text == "MISSED: GAVE UP" and tr.visible and menu.garage.visible
	tr.close()
	tr.close()
	t.check(time_ok and one and quit_ok and got == [false, false] and not tr.visible and menu.garage.visible, "out of time (%.2f s left after 1 s of 3.72), and Esc even while GET READY: a miss, finished once each" % mid)
	hm[0].free()
	UiData.reset()


# ================================================================= the cups

func _cups(t) -> void:
	t.section("the cups page")
	UiData.reset() # (every track open; the trophies in the store)
	UiData.store.career.cups = {"paid": [], "trophies": {"rookie": {"pro": 1, "elite": 3}, "asphalt": {"rookie": 2}}}
	CupPage.picked_cup = ""
	CupPage.picked_level = "pro"
	var hm := _menu(t, 0)
	var menu: MainMenu = hm[1]
	var cp := menu.cups
	_keys(menu, ["KeyT"])
	var tiles := cp.strip.tiles
	t.check(cp.visible and not cp.is_standings and tiles.size() == 7 and CupPage.picked_cup == "rookie" and cp.name_l.text == "Rookie Cup" and cp.go_btn.text == "Start cup" and tiles[0].medal == "gold" and
		tiles[1].medal == "silver" and tiles[2].medal == "" and cp.note() == "3 of 35 trophies", "T: seven cups, the best trophy on each; the Rookie Cup picked; %s" % cp.note())
	t.check(cp.cards.cards.map(func(c: UiCards.Card) -> String: return c.title) == ["Rookie Oval", "Hairpin Valley", "Ramp Rally"] and cp.level_c.options.size() == 5 and
		cp.level_c.options[4].sub == UiFormat.money(int(UiData.cup_pays("rookie", "elite", 1).money)) and cp.cabinet.cup == "rookie" and cp.cabinet.level == "pro",
		"its three races, the five levels of AI drivers with what winning pays (%s to %s), your trophies" % [cp.level_c.options[0].sub, cp.level_c.options[4].sub])
	_keys(menu, ["ArrowRight"])
	_keys(menu, ["ArrowUp"])
	var on_btn: bool = cp.at == cp.go_btn
	_keys(menu, ["ArrowUp"])
	var on_lv: bool = cp.at == cp.level_c
	_keys(menu, ["ArrowRight"])
	t.check(CupPage.picked_cup == "asphalt" and on_btn and on_lv and CupPage.picked_level == "expert", "right: the Asphalt Cup; up to its button and to the AI drivers; right: the Experts")
	_keys(menu, ["Enter"])
	t.check(menu.pending == "cup_start" and menu.pending_args == ["asphalt", "expert"] and menu.page() == menu.car_page and menu.car_page.go_btn.text == "Race", "Enter: the car for its first race")
	_keys(menu, ["Escape"])
	t.check(menu.page() == cp, "Esc: back to the cup")
	# a cup that is still shut
	UiData.store.career.tracks_open = ["hairpin-valley", "ramp-rally"]
	CupPage.picked_cup = "asphalt"
	menu.refresh()
	var miss := Cups.missing("asphalt")
	t.check(tiles[1].locked and not tiles[0].locked and cp.level_c.disabled and cp.pay_l.text.begins_with("Still shut: it opens with") and cp.go_btn.text == "Go to Ramp Rally" and miss.size() > 0,
		"a shut cup: \"%s\"" % cp.pay_l.text)
	_keys(menu, ["Enter"])
	t.check(menu.page() == menu.track_page and menu.selected_track == 2, "Enter goes to the track to win next")
	UiData.store.career.tracks_open = null
	# a cup in progress
	var run := CupRun.start("rookie", "pro", "racer")
	cp.run_view = func() -> Dictionary: return UiData.cup_view(run)
	menu.go_tab("cups")
	var first: bool = cp.is_standings and cp.text_l.text.begins_with("The first race: Rookie Oval") and cp.go_btn.text == "Race 1" and cp.at == cp.go_btn and not cp.strip.is_visible_in_tree()
	var res: Array = [{"id": Cups.PLAYER, "place": 2}]
	for k in Field.AI_COUNT:
		res.append({"id": run.drivers[k], "place": 1 if k == 0 else k + 2})
	run.add(res)
	cp.open()
	var rows := cp.table.rows
	t.check(first and rows.size() == 7 and rows[2].text == "You" and rows[2].on and rows[2].cols == ["2nd", "·", "·"] and rows[2].value == "8" and not rows[1].on and rows[1].cols[0] == "1st",
		"a cup running: the standings, your line lit (2nd, 8 points), a dot for the races to come")
	var foots := cp.cards.cards.map(func(c: UiCards.Card) -> String: return c.foot)
	t.check(cp.stamp.text == "Race 2 of 3 · Pro drivers · Racer" and cp.go_btn.text == "Race 2" and foots == ["2nd, 8 points", "Next race", ""] and cp.cards.at == 1 and cp.quit_btn.visible,
		"%s; the races: %s" % [cp.stamp.text, ", ".join(foots.slice(0, 2))])
	var nexts := _count(menu.cup_next)
	UiData.set_setting("car", "kestrel")
	_keys(menu, ["Enter"])
	var to_car: bool = menu.page() == menu.car_page and menu.pending == "cup_next" and UiData.picked_car() == "racer" and menu.car_page.track_id == "hairpin-valley"
	_keys(menu, ["Enter"])
	t.check(to_car and nexts.size() == 1 and menu.car_page.stamp.text == "Rookie Cup · Race 2: Hairpin Valley", "Enter: the car page with the cup's car (\"%s\"), Enter: the race" % menu.car_page.stamp.text)
	_keys(menu, ["Escape"])
	var quits := _count(cp.quit_cup)
	_keys(menu, ["ArrowRight"])
	_keys(menu, ["ArrowRight"])
	_keys(menu, ["Enter"])
	t.check(quits.size() == 1 and nexts.size() == 1, "right to Quit cup, Enter: the game asks")
	CupPage.picked_cup = ""
	CupPage.picked_level = ""
	hm[0].free()
	UiData.reset()


# ================================================================= the records

func _records(t) -> void:
	t.section("the records page")
	UiData.reset()
	UiData.store["tops"] = {"rookie-oval": {"laps": [{"time": 72.004, "car": "racer", "up": [], "date": "2026-11-19T08:00:00"}, {"time": 72.95, "car": "kestrel", "up": [1, 0, 0, 0, 0], "date": ""}],
		"sectors": [[{"time": 24.5, "car": "racer", "up": [3, 0, 0, 0, 1], "date": ""}], [{"time": 20.0, "car": "kestrel", "up": [], "date": ""}], [{"time": 26.0, "car": "racer", "up": [], "date": ""}]]}}
	var hm := _menu(t, 0)
	var menu: MainMenu = hm[1]
	var rec := menu.records
	_keys(menu, ["KeyR"])
	var laps := rec.towers[0].rows
	t.check(rec.visible and rec.name_l.text == "Rookie Oval" and rec.towers.size() == 4 and laps.size() == 11 and laps[0].text == "Fastest laps" and laps[1].text == "Racer" and laps[1].value == "1:12.004" and laps[1].me and
		laps[2].text == "Kestrel" and laps[3].value == "—" and String(laps[1].tip).contains("2026-11-19") and String(laps[2].tip).contains("18 points"),
		"R: the picked track's ten fastest laps and sectors: %s %s, %s %s" % [laps[1].text, laps[1].value, laps[2].text, laps[2].value])
	t.check(rec.towers[1].rows[1].value == "24.500" and rec.towers[1].rows[0].text == "Sector 1" and String(rec.towers[1].rows[1].tip).contains("ngine 3"), "a sector under a minute without the 0:, the car's upgrades in its tooltip")
	t.check(rec.ideal.rows[0].value == "1:10.500" and String(rec.ideal.rows[0].tip).contains("1.504 s faster"), "your best sectors together: 1:10.500")
	_keys(menu, ["ArrowRight"])
	t.check(menu.selected_track == 1 and rec.name_l.text == "Hairpin Valley" and rec.ideal.rows[0].value == "—" and rec.towers[0].rows[1].value == "—", "right: the next track, no records yet: dashes")
	menu.select(7)
	t.check(rec.towers[0].rows[0].text == "Fastest runs" and rec.note().begins_with("1st to 10th place pay 25, 18, 15"), "a sprint has runs, not laps; %s" % rec.note())
	_keys(menu, ["Enter"])
	t.check(menu.stack == ["race", "kinds"] and menu.selected_track == 7, "Enter: a race there")
	_keys(menu, ["KeyR"])
	UiData.store.career.tracks_open = []
	_keys(menu, ["Enter"])
	t.check(menu.page() == rec, "not on a shut track")
	hm[0].free()
	UiData.reset()


# ================================================================= your own AI

func _ai(t) -> void:
	t.section("the AI lab")
	Fx.save_data_v5()
	RacePage.kind = "trial"
	var hm := _menu(t)
	var menu: MainMenu = hm[1]
	var ai := menu.ai
	ai.net_of = func(_id: String) -> Dictionary: return Fx.network()
	ai.info_of = func(id: String) -> Dictionary: return {"generation": 60} if id == "racer" else {}
	menu.go_tab("ai")
	t.check(ai.name_l.text == "Racer AI" and ai.train_btn.text == "Train more" and _row(ai.facts.rows, "Generation").value == "60" and _row(ai.facts.rows, "Trained on").value == "Rookie Oval and 2 more" and
		_row(ai.facts.rows, "Score").value == "1,417" and ai.net_view.visible and ai.watch_btn.visible and ai.save_btn.visible, "a car with an AI: its generation, where it learned, its score, its network")
	t.check(ai.strip.tiles[0].side == "Gen 60" and ai.strip.tiles[1].side == "" and not ai.strip.tiles[8].locked, "the cars: Gen 60 on the Racer; every car can have an AI, yours or not")
	var saves := _count(menu.save_network)
	var loads := _count(menu.load_network)
	_keys(menu, ["Enter"])
	var on: bool = menu.stack == ["race", "ai", "train"] and menu.page() == menu.train and menu.top.tab == "ai"
	_keys(menu, ["Escape"])
	ai.save_btn.pressed.emit()
	ai.load_btn.pressed.emit()
	t.check(on and menu.page() == ai and saves.size() == 1 and loads.size() == 1, "Enter goes on to how it trains, Esc comes back; save and load")
	ai.watch_btn.pressed.emit()
	var watch: bool = menu.stack == ["race", "kinds"] and RacePage.kind == "watch" and UiData.opponent() == UiData.MY_AI
	menu.go_tab("ai")
	ai.race_btn.pressed.emit()
	t.check(watch and menu.page() == menu.race_page and RacePage.kind == "duel" and UiData.opponent() == UiData.MY_AI, "watch it and race it lead to the race page with your AI as the driver")
	UiData.store.network = null
	ai.net_of = Callable()
	ai.info_of = Callable()
	menu.go_tab("ai")
	t.check(ai.train_btn.text == "Train one" and not ai.facts.visible and not ai.watch_btn.visible and not ai.save_btn.visible and ai.load_btn.visible and not ai.net_view.visible, "a car without one: TRAIN ONE, or load a file")
	RacePage.kind = "trial"
	hm[0].free()
	UiData.reset()


# ================================================================= how it trains next (v7.2.0)

func _train(t) -> void:
	t.section("how an AI trains next")
	Fx.save_data_v5()
	TrainPage._for = ""
	RacePage.kind = "trial"
	var hm := _menu(t)
	var menu: MainMenu = hm[1]
	var p := menu.train
	var starts := _count(menu.train_start, 1)
	menu.go_tab("ai")
	menu.link("train")
	_settle(hm[0])
	var st := UiData.ai_status()
	t.check(p.visible and menu.top.tab == "ai" and p.at == p.start_btn and p.basics.visible and not p.advanced.visible and p.name_l.text == "Train the Racer" and p.stamp.text == "Generation 60 so far",
		"it opens on START TRAINING, with the basics beside it")
	t.check(p.tracks() == st.trained_on and p.from_c.value == false and p.walls_c.value == st.walls and p.count_l.text == "3 tracks ticked" and p.tracks_l.text.begins_with("On 3 tracks, one after the other: Rookie Oval, "),
		"as this AI trained last: %s" % p.tracks_l.text)
	_keys(menu, ["Enter"])
	var f: Dictionary = starts[0]
	t.check(starts.size() == 1 and f.car == "racer" and f.tracks == st.trained_on and f.fresh == false and f.walls == st.walls and f.keys().slice(0, 8) == ["car", "tracks", "fresh", "walls", "population_size", "laps", "mutation_rate", "hidden"] and
		TrainPage.SLIDERS.keys().all(func(k: String) -> bool: return f.has(k)) and f.cooling == false and f.variety == false,
		"Enter starts at once: %s" % [f])
	# the tracks: the frame moves, Enter ticks, and starts no training there
	_keys(menu, ["ArrowDown"])
	_keys(menu, ["ArrowDown"])
	_settle(hm[0])
	var on_strip: bool = p.at == p.strip and p.strip.focused
	menu.show_prompts()
	var words: bool = menu.bar.prompt("Untick") != null and menu.bar.prompt("Start training") == null and p.start_btn.key_rests
	p.strip.at = 6
	_keys(menu, ["Enter"])
	t.check(on_strip and words and starts.size() == 1 and p.strip.ticked.has(6) and p.count_l.text == "4 tracks ticked" and p.photo.texture == UiPhotos.track(UiData.track_id(6)),
		"down to the tracks: Enter ticks Coastal GP there (the yellow button's key rests), its photo comes up")
	for i: int in p.strip.ticked.duplicate():
		if st.trained_on.has(UiData.track_id(i)):
			p.strip.toggle(i)
	t.check(p.tracks() == ["coastal-gp"] and p.tracks_l.text == "On Coastal GP." and p.notes_l.text.begins_with("It learned on Rookie Oval, ") and p.notes_l.text.ends_with(" too and may forget them: tick them to keep them."), "off the tracks it knows: a warning (%s)" % p.notes_l.text)
	p.show_focus(false)
	t.check(not p.start_btn.key_rests and p.enter_goes_on(), "with the mouse Enter is the yellow button's again")
	# basics and advanced
	_keys(menu, ["Tab"])
	t.check(p.advanced.visible and not p.basics.visible and p.part_c.value == "advanced" and p.brain_c.disabled and p.brain_c.note == "its AI keeps the 16 + 8 it has" and p.brain_c.value == [16, 8] and p.laps_c.disabled == not UiData.track_info(6).closed,
		"Tab: the advanced settings; an AI keeps the brain it has")
	p.crowd_c.pick(p.crowd_c.index_of(160))
	p.change_c.pick(p.change_c.index_of(0.2))
	t.check(p.text_l.text.begins_with("160 cars start together, all with its AI") and p.form().population_size == 160 and p.form().mutation_rate == 0.2, "a crowd of 160, bigger changes")
	p.strip.tick([7]) # (a sprint)
	p.refresh()
	var sprint: bool = p.laps_c.disabled and p.laps_c.note.contains("no laps")
	p.strip.tick([0])
	p.refresh()
	t.check(sprint and not p.laps_c.disabled, "laps only with a circuit")
	# (v7.6.0) scoring and rules: Tab goes on through the four parts
	_keys(menu, ["Tab"])
	var on_scoring: bool = p.scoring.visible and not p.advanced.visible and p.part_c.value == "scoring"
	_keys(menu, ["Tab"])
	t.check(on_scoring and p.rules_box.visible and p.part_c.value == "rules" and p.sliders.stall_time.is_visible_in_tree() and not p.sliders.score_finish.is_visible_in_tree(),
		"Tab: the scoring, then the rules")
	_keys(menu, ["Tab"])
	t.check(p.basics.visible and p.part_c.value == "basics" and p.style_c.value == "balanced" and p.usual_btn.disabled == false, "and round to the basics; the usual scoring is Balanced (the crowd and changes aren't the usual ones: BACK TO USUAL can be pressed)")
	p.style_c.pick(p.style_c.index_of("safe"))
	f = p.form()
	t.check(f.wall_second == 8.0 and f.wall_hit == 0.4 and f.score_finish == 400.0 and f.off_cost == 2.0 and p.sliders.wall_second.value == 8.0, "Safe: walls and leaving the road cost more, a smaller finish bonus")
	p.sliders.score_gates.set_value(300.0)
	t.check(p.style_c.value == "own" and p.form().score_gates == 300.0, "a slider moved on Scoring: its own style")
	p.part_c.pick(p.part_c.index_of("rules"))
	p.show_focus(true)
	p.set_at(p.sliders.min_pace)
	_keys(menu, ["ArrowRight"])
	t.check(p.form().min_pace == 9.0 and p.sliders.min_pace.text() == "32 km/h", "on the rules the arrows step a slider: slowest pace 9 m/s (%s)" % p.sliders.min_pace.text())
	p.part_c.pick(p.part_c.index_of("advanced"))
	p.set_at(p.sliders.stop_stale)
	var seen: bool = p.scroll.get_global_rect().encloses(p.sliders.stop_stale.get_global_rect().grow(-1.0)) or p.scroll.get_v_scroll_bar().max_value <= p.scroll.size.y
	p.variety_c.pick(1)
	p.cool_c.pick(1)
	p.sliders.stop_stale.set_value(30.0)
	f = p.form()
	t.check(seen and f.variety and f.cooling and f.stop_stale == 30 and f.stop_after == 0, "advanced: variety, cooling, stop with no new best for 30 rounds (the panel scrolls to the highlight)")
	p.part_c.pick(p.part_c.index_of("scoring"))
	p.walls_c.pick(p.walls_c.index_of("crash"))
	t.check(p.sliders.wall_second.disabled and p.sliders.wall_hit.disabled and not p.live().has(p.sliders.wall_hit), "walls put a car out: their costs can't be set")
	p.walls_c.pick(p.walls_c.index_of("ride"))
	p.back_to_usual()
	f = p.form()
	t.check(p.usual_btn.disabled and f.population_size == 80 and f.mutation_rate == 0.1 and f.score_gates == 200.0 and f.min_pace == 8.0 and not f.variety and not f.cooling and f.stop_stale == 0 and p.style_c.value == "balanced",
		"BACK TO USUAL: every setting as usual again")
	p.crowd_c.pick(p.crowd_c.index_of(160))
	# beginners in its place
	p.part_c.pick(p.part_c.index_of("basics"))
	p.from_c.pick(1)
	t.check(p.form().fresh and p.notes_l.text.begins_with("The beginners take the place of its AI of generation 60.") and p.text_l.text.begins_with("160 beginners start together"), "beginners: they take its place (%s)" % p.notes_l.text)
	_keys(menu, ["PadX"], true)
	t.check(not p.brain_c.disabled and p.part_c.value == "advanced", "they can have another brain (X on the pad: the advanced settings)")
	p.brain_c.pick(3)
	t.check(p.form().hidden == [16, 8], "two layers: %s" % [p.form().hidden])
	# left and opened again: as it was, until the AI has learned more
	_keys(menu, ["Escape"])
	menu.link("train")
	t.check(p.form().fresh and p.form().population_size == 160 and p.basics.visible and p.at == p.start_btn, "opened again: what you picked is still there")
	_keys(menu, ["Escape"])
	UiData.store.network.generation = 75
	UiData.store.network.trained_on = ["monaco"]
	UiData.store.network.walls = "crash"
	UiData.store.network.laps = 2
	UiData.store.network.population = 45
	UiData.store.network.mutation = 0.06
	UiData.store.network.settings = {"score_finish": 650.0, "min_pace": 6.0, "variety": true, "mutation_size": 0.8, "stop_after": 100.0}
	menu.link("train")
	f = p.form()
	t.check(f.score_finish == 650.0 and f.min_pace == 6.0 and f.variety and f.mutation_size == 0.8 and f.stop_after == 100 and f.score_gates == 200.0 and p.style_c.value == "own",
		"(v7.6.0) and with the exact settings it trained with: %s" % [f])
	t.check(p.stamp.text == "Generation 75 so far" and f.tracks == ["monaco"] and not f.fresh and f.walls == "crash" and f.laps == 2 and f.population_size == 40 and is_equal_approx(f.mutation_rate, 0.05), "after more training: how it trained last (a crowd of 45 is 40 here, 6 %% is 5 %%): %s" % [f])
	# the next car has none: the menu's track, the usual settings, beginners
	UiData.store.network = null
	_keys(menu, ["KeyC"])
	f = p.form()
	var usual := {"car": "kestrel", "tracks": [UiData.track_id(9)], "fresh": true, "walls": "ride", "population_size": 80, "laps": 1, "mutation_rate": 0.1, "hidden": [12], "cooling": false, "variety": false}
	for k: String in TrainPage.SLIDERS:
		usual[k] = int(TrainPage.USUAL[k]) if k.begins_with("stop_") else TrainPage.USUAL[k]
	t.check(p.name_l.text == "Train the Kestrel" and p.stamp.text == "Its first AI" and f == usual
		and p.from_c.options[0].off, "C: the next car, its first AI: beginners on the menu's track with the usual settings")
	hm[0].free()
	TrainPage._for = ""
	UiData.reset()


## From where a page opens, the arrow keys get to everything that can be pressed there: 1500 presses in all
## directions meet every stop. And a held arrow never leaves a row for the one beside it.
func _reach(t) -> void:
	t.section("everything can be reached with the arrows")
	Fx.save_data_v5()
	UiData.store.career.upgrades = {"racer": [10, 3, 5, 0, 5, 2, 0, 1, 1, 5, 0]}
	UiData.store.career.money = 3500000
	var hm := _menu(t, 0)
	var menu: MainMenu = hm[1]
	var lost: PackedStringArray = []
	var found := [0, 0]
	# (`keep` brings back what the page showed, should a press have changed it: another kind of race, the other settings)
	var walk := func(what: String, keep := Callable()) -> void:
		_settle(hm[0])
		var p := menu.page()
		p.show_focus(true)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var seen := {}
		var all := {}
		for i in 1500:
			if keep.is_valid():
				keep.call()
			for c: Control in p.live():
				all[c] = true
			seen[p.at] = true
			if i > 200 and p.live().all(func(c: Control) -> bool: return seen.has(c)) and all.keys().all(func(c: Control) -> bool: return seen.has(c)):
				break
			p.move(["left", "right", "up", "down"][rng.randi() % 4])
		found[0] += 1
		found[1] += all.size()
		for c: Control in all:
			if not seen.has(c):
				lost.append("%s: %s" % [what, c.get("caption") if c is UiChoice else (c.get("text") if c is UiSlab else str(c))])
	walk.call("tracks")
	for k: String in RacePage.KINDS:
		menu.go_tab("race")
		menu.select(0)
		menu.open_races(k)
		walk.call("race, " + k, func() -> void:
			if RacePage.kind != k:
				menu.race_page.pick(k))
	# (the settings of one kind of race, never leaving it: a grid race on a circuit has the AI drivers and the laps side by side)
	menu.race_page.pick("grid")
	_settle(hm[0])
	var rp := menu.race_page
	rp.set_at(rp.field_c, false)
	var beside: bool = rp.field_c.leads_on and rp.laps_c.leads_on
	for i in 12:
		rp.move("right", true)
	var held: bool = rp.at == rp.field_c
	rp.move("right")
	t.check(beside and held and rp.at == rp.laps_c, "a grid race: right held stops at the last AI driver, one more press goes on to the laps")
	for i in 12:
		rp.move("left", true)
	held = rp.at == rp.laps_c
	rp.move("left")
	t.check(held and rp.at == rp.field_c, "and back")
	RacePage.kind = "trial"
	menu.go_tab("race")
	menu.ask_car("drive")
	walk.call("car")
	menu.go_tab("garage")
	walk.call("garage")
	menu.garage.show_view("looks")
	walk.call("looks")
	for id: String in ["cups", "records", "ai"]:
		menu.go_tab(id)
		walk.call(id)
	menu.link("train")
	for i in 4:
		var part := menu.train.part_c
		part.pick(i)
		walk.call("training, " + String(part.value), func() -> void:
			if part.index_of(part.value) != i:
				part.pick(i))
	t.check(lost.is_empty() and found[0] == 15 and found[1] >= 50, "%d stops on %d pages%s" % [found[1], found[0], "" if lost.is_empty() else ", not reached: " + "; ".join(lost)])
	hm[0].free()
	RacePage.kind = "trial"
	RacePage.laps = 0
	TrainPage._for = ""
	UiData.reset()


# ================================================================= the settings

func _settings(t) -> void:
	t.section("the settings page")
	UiData.reset()
	var hm := _menu(t, 0)
	var menu: MainMenu = hm[1]
	var s := menu.settings
	s.apply_display = false
	s.part = "display"
	var got := _count(s.setting_changed, 2)
	_keys(menu, ["KeyO"])
	t.check(s.visible and s.at == s.list and s.controls.keys() == ["fullscreen", "quality", "vsync", "ui_scale", "grime"] and s.controls.quality.value == "high" and s.controls.vsync.value == true and
		menu.top.tab == "", "O: Display first: %s" % ", ".join(s.controls.keys()))
	_settle(hm[0])
	_keys(menu, ["ArrowRight"])
	_keys(menu, ["ArrowUp"])
	var up_list: bool = s.at == s.list
	_keys(menu, ["ArrowRight"])
	var on_first: bool = up_list and s.at == s.controls.fullscreen and s.controls.fullscreen.focused
	_keys(menu, ["ArrowDown"])
	_keys(menu, ["ArrowRight"])
	_keys(menu, ["ArrowRight"])
	t.check(on_first and s.at == s.controls.quality and UiData.get_setting("quality") == "low" and got == [["quality", "medium"], ["quality", "low"]],
		"right: into the rows; down, right twice: Graphics medium, then low, the game hears of it")
	_keys(menu, ["ArrowLeft"])
	_keys(menu, ["ArrowLeft"])
	_keys(menu, ["ArrowLeft"])
	var ultra: bool = UiData.get_setting("quality") == "ultra"
	_keys(menu, ["ArrowRight"])
	t.check(ultra and UiData.get_setting("quality") == "high", "left three times: ultra (v8.0); right: high again")
	t.check((s.controls.quality as UiChoice).options.map(func(q: Dictionary) -> String: return q.id) == World.Themes.QUALITY_ORDER, "the page offers every quality level of the world")
	_keys(menu, ["ArrowDown"])
	_keys(menu, ["Enter"])
	var flipped: bool = s.at == s.controls.vsync and UiData.get_setting("vsync") == false
	_keys(menu, ["PadA"], true)
	menu.show_prompts()
	t.check(flipped and UiData.get_setting("vsync") == true and menu.bar.prompt("Change") != null, "Enter flips a switch, A flips it back")
	s.controls.ui_scale.pick(2)
	var small: bool = is_equal_approx(float(UiData.get_setting("ui_scale")), 0.8) and UiChoice.same(s.controls.ui_scale.value, 0.8)
	UiData.set_setting("ui_scale", 1.5)
	s.refresh()
	t.check(small and s.controls.ui_scale.value == "auto", "Interface size 80 %; a size over the full one from before v7 reads as Full")
	s.controls.grime.pick(1)
	t.check(UiData.get_setting("grime") == false and got.back() == ["grime", false], "no mud and snow on the screen")
	# the other parts
	s.set_at(s.list, false)
	_keys(menu, ["ArrowDown"])
	_keys(menu, ["ArrowDown"])
	var ctl: bool = s.part == "controls" and s.controls.is_empty()
	_keys(menu, ["ArrowDown"])
	var acts := _count(s.action, 1)
	t.check(ctl and s.part == "game" and s.controls.keys() == ["view", "ghost", "terminal", "reset"], "down the list: Sound, Controls, Game")
	var resets := _count(menu.reset_requested)
	s.controls.reset.pressed.emit()
	s.controls.terminal.pressed.emit()
	t.check(acts == ["reset", "terminal"] and resets.size() == 1 and menu.terminal.visible, "Reset asks the game (it asks twice), Open opens the terminal")
	menu.terminal.close()
	_keys(menu, []) # (the frame it closed in)
	s.controls.ghost.pick(1)
	t.check(UiData.get_setting("ghost") == false, "the ghost off")
	var from: Variant = s.controls.view.value
	s.controls.view.pick(2)
	t.check(from == "chase" and UiData.get_setting("view") == "cockpit" and s.controls.view.options.map(func(o: Dictionary) -> String: return o.id) == Array(preload("res://world/car_views.gd").ORDER),
		"the camera: behind the car until another is picked, every one the race has")
	# every control of the game is listed
	var listed := {}
	for r: Array in SettingsPage.DRIVING + SettingsPage.MENUS:
		for c: Variant in (r[1] as Array) + (r[2] if r[2] is Array else []):
			listed[c] = true
	var missing := ["KeyR", "KeyG", "KeyV", "Space", "ShiftLeft", "Enter", "Escape", "KeyQ", "KeyE", "KeyC", "KeyU", "KeyT", "KeyO", "KeyH", "Backquote", "PadRT", "PadLT", "PadX", "PadY", "PadB", "PadStart", "PadBack",
		"PadLB", "PadRB"].filter(func(c: String) -> bool: return not listed.has(c))
	t.check(missing.is_empty(), "the controls list every key and button%s" % ("" if missing.is_empty() else ", not: %s" % ", ".join(missing)))
	s.show_focus(false)
	_keys(menu, ["PadB"], true)
	t.check(menu.page() == menu.track_page, "after the mouse, B closes them at once")
	s.part = "display"
	hm[0].free()
	UiData.reset()


## (v6.12.0) The volumes.
func _sound(t) -> void:
	t.section("the settings: sound")
	UiData.reset()
	UiSound.clear()
	var hm := _menu(t, 0)
	var menu: MainMenu = hm[1]
	var s := menu.settings
	s.apply_display = false
	s.part = "sound"
	menu.show_settings(true)
	_settle(hm[0])
	var got := _count(s.setting_changed, 2)
	t.check(s.controls.keys() == ["vol_master", "vol_music", "vol_engine", "vol_sfx", "mute_unfocused"] and s.controls.vol_master.text() == "100 %" and s.controls.vol_music.text() == "70 %" and
		s.controls.vol_sfx.text() == "80 %" and s.controls.vol_engine.text() == "80 %" and s.controls.mute_unfocused.value == true, "everything 100 %, music 70 %, engines and effects 80 %, quiet in the background")
	_keys(menu, ["ArrowRight"])
	_keys(menu, ["ArrowDown"])
	UiSound.clear()
	_keys(menu, ["ArrowLeft"])
	t.check(s.at == s.controls.vol_music and is_equal_approx(float(UiData.get_setting("vol_music")), 0.6) and got.back()[0] == "vol_music" and is_equal_approx(float(got.back()[1]), 0.6) and UiSound.count("ui_move") == 1,
		"right into them, down: the music; left: 60 %, one click at the new volume")
	for i in 9:
		_keys(menu, ["ArrowLeft"])
	t.check(float(UiData.get_setting("vol_music")) == 0.0 and s.controls.vol_music.text() == "Off" and UiSound.count("ui_move") == 7, "down to Off, quiet at the end")
	_keys(menu, ["NavRight"], true)
	t.check(is_equal_approx(float(UiData.get_setting("vol_music")), 0.1), "the gamepad steps it too")
	s.controls.mute_unfocused.pick(1)
	t.check(UiData.get_setting("mute_unfocused") == false, "sound in the background: on")
	UiSound.clear()
	_keys(menu, ["Escape"])
	var at_list: bool = menu.page() == s and s.at == s.list
	_keys(menu, ["Escape"])
	t.check(at_list and menu.page() == menu.track_page and UiSound.count("ui_back") == 2, "Esc goes from the rows to the list, then closes the settings, each with the back sound")
	s.part = "display"
	hm[0].free()
	UiSound.clear()
	UiData.reset()


# ================================================================= the terminal

## A stand-in for game/terminal.gd: run echoes the line (or closes / clears / changes on
## exit / clear / money), complete offers some names.
class FakeTerminal:
	extends RefCounted
	var ran: Array = []
	func run(line: String) -> Dictionary:
		ran.append(line)
		var w := line.strip_edges()
		return {"lines": [["ok", "ran " + w], ["row", "Money", "$5"]], "changed": w.begins_with("money"), "close": w == "exit", "clear": w == "clear"}
	func complete(line: String) -> Dictionary:
		if line == "mo":
			return {"line": "money ", "options": ["money"]}
		if line == "c":
			return {"line": "c", "options": ["car", "clear"]}
		return {"line": line, "options": []}


## A key press through the viewport (as a keyboard sends it to the focused control).
func _type_key(t, code: Key, ch: String = "", ctrl := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.unicode = ch.unicode_at(0) if ch != "" else 0
	e.ctrl_pressed = ctrl
	e.pressed = true
	t.tree.root.push_input(e)
	var up := e.duplicate() as InputEventKey
	up.pressed = false
	up.unicode = 0
	t.tree.root.push_input(up)


func _terminal(t) -> void:
	t.section("the terminal (v6.7.0)")
	UiData.reset()
	var h := Control.new()
	h.size = Vector2(1280, 720)
	t.tree.root.add_child(h)
	var term := TerminalScreen.new()
	h.add_child(term)
	var fake := FakeTerminal.new()
	term.commands = fake
	var changes := _count(term.changed)
	term.open()
	_settle(h)
	t.check(term.is_open and term.line.has_focus() and term.log_text().contains("Type help for the commands"), "open: the input has the focus, a welcome line in the log")
	UiSound.clear()
	for ch in "hi":
		_type_key(t, (ch.to_upper().unicode_at(0)) as Key, ch)
	_type_key(t, KEY_ENTER)
	t.check(fake.ran == ["hi"] and term.line.text == "" and term.log_text().contains("> hi") and term.log_text().contains("ran hi") and
		term.log_text().contains("Money") and term.history == PackedStringArray(["hi"]), "typing hi and Enter (key events): the line runs, the log shows it and the result (a row too); the input is empty")
	t.check(UiSound.count("key") == 2 and UiSound.count("key_enter") == 1, "each key clicks, Enter has its own sound")
	term.submit("money 5")
	term.submit("money 5")
	t.check(changes.size() == 2 and term.history == PackedStringArray(["hi", "money 5"]), "a command that changed the career says so; the same line twice is kept once")
	_type_key(t, KEY_D, "d")
	var was := []
	for k: Key in [KEY_UP, KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_DOWN]:
		_type_key(t, k)
		was.append(term.line.text)
	t.check(was == ["money 5", "hi", "hi", "money 5", "d", "d"] and term.line.has_focus(), "Up and Down: the lines typed before, then back to what was being typed (%s)" % ", ".join(was))
	term.line.text = "mo"
	term.line.caret_column = 2
	_type_key(t, KEY_TAB)
	t.check(term.line.text == "money " and term.line.caret_column == 6 and term.line.has_focus(), "Tab completes mo to \"money \" (the focus stays on the input)")
	term.line.text = "c"
	term.press_code("Tab")
	t.check(term.line.text == "c" and term.log_text().contains("Tab: car, clear"), "Tab with several matches lists them (here from a click on its key at the bottom)")
	term.line.text = ""
	_type_key(t, KEY_QUOTELEFT, "`")
	_type_key(t, KEY_ESCAPE)
	t.check(term.line.text == "" and term.is_open, "` and Esc type nothing (the menu closes it on them)")
	_keys(term, ["KeyO", "Enter", "Digit1"])
	t.check(term.is_open, "other keys leave it open")
	for code: String in ["Backquote", "Escape", "PadB", "PadStart"]:
		term.open()
		_keys(term, [code], code.begins_with("Pad"))
		t.check(not term.is_open and not term.line.has_focus(), "%s closes it (the input lets go of the focus)" % code)
	term.open()
	term.submit("clear")
	t.check(not term.log_text().contains("ran hi") and term.log_text().contains("ran clear"), "a command that clears: the log starts over")
	_type_key(t, KEY_L, "l", true)
	t.check(term.log_text().strip_edges() == "" and term.line.text == "", "Ctrl+L clears the log")
	term.submit("exit")
	t.check(not term.is_open, "exit closes it")
	term.open()
	for i in TerminalScreen.MAX_LINES:
		term.print_lines([["info", "line %d" % i]])
	t.check((term.get("_entries") as Array).size() == TerminalScreen.MAX_LINES and term.log_text().contains("line %d" % (TerminalScreen.MAX_LINES - 1)) and
		not term.log_text().contains("ran clear"), "the log keeps the last %d lines" % TerminalScreen.MAX_LINES)
	for i in TerminalScreen.MAX_HISTORY + 10:
		term.submit("x%d" % i)
	t.check(term.history.size() == TerminalScreen.MAX_HISTORY and term.history[term.history.size() - 1] == "x%d" % (TerminalScreen.MAX_HISTORY + 9), "the history keeps the last %d lines" % TerminalScreen.MAX_HISTORY)
	term.commands = null
	term.submit("anything")
	t.check(term.log_text().contains("No commands here"), "without commands it says so (no script error)")
	term.close()
	h.free()

	t.section("the terminal over the menu")
	Fx.save_data_v5()
	var hm := _menu(t)
	var menu: MainMenu = hm[1]
	menu.terminal.commands = FakeTerminal.new()
	_keys(menu, ["Backquote"])
	t.check(menu.terminal.is_open and menu.terminal.line.has_focus() and menu.bar.prompt("Run") != null and menu.bar.prompt("Race") == null, "` opens it over the page; the bar at the bottom shows its keys")
	var sel := menu.selected_track
	_keys(menu, ["KeyO", "KeyH", "KeyC", "Digit3", "Enter", "ArrowRight", "KeyE"])
	t.check(menu.terminal.is_open and menu.stack == ["race"] and menu.selected_track == sel and UiData.picked_car() == "racer", "keys typed into it never reach the page (O, H, C, 3, Enter, right, E)")
	_keys(menu, ["Escape"])
	t.check(not menu.terminal.is_open and menu.stack == ["race"] and menu.bar.prompt("Race") != null, "Esc closes it, the page's keys are back")
	menu.show_terminal(true)
	_keys(menu, [])
	menu.terminal.submit("exit")
	_keys(menu, ["Enter"]) # (the Enter that ran exit, read by the menu in the same frame)
	t.check(not menu.terminal.is_open and menu.stack == ["race"], "exit and Enter close it without starting anything (that frame's keys were typed into it)")
	_keys(menu, ["Enter"])
	t.check(menu.stack == ["race", "kinds"], "the next Enter is the page's again")
	menu.show_terminal(true)
	menu.show_menu(false)
	t.check(not menu.terminal.is_open, "leaving the menu closes it")
	hm[0].free()
	UiData.reset()


# ================================================================= messages and questions

func _messages(t) -> void:
	t.section("messages and questions")
	var h := Control.new()
	h.size = Vector2(1280, 720)
	t.tree.root.add_child(h)
	var m := MessageScreen.new()
	h.add_child(m)
	m.show_message("Not saved", "The file could not be written.")
	t.check(m.visible and not m.asking and m.title_l.text == "Not saved" and m.text() == "The file could not be written.", "a message: a heading, a sentence, OK")
	_keys(m, ["Space"])
	t.check(not m.visible, "Space closes it")
	var yes := [0]
	var add := func() -> void: yes[0] += 1
	m.ask("Buy the Kestrel?", "It costs $10,000.", "Buy it", add)
	var asks: bool = m.asking and m._yes.text == "Buy it" and m._yes.kind == "main" and m._ok.text == "Cancel"
	_keys(m, ["Escape"])
	t.check(asks and not m.visible and yes[0] == 0, "a question: Esc cancels")
	m.ask("Buy the Kestrel?", "It costs $10,000.", "Buy it", add)
	_keys(m, ["PadA"], true)
	t.check(not m.visible and yes[0] == 1, "A says yes, once")
	m.ask("Buy the Kestrel?", "It costs $10,000.", "Buy it", add)
	_keys(m, ["ArrowRight"])
	var moved: bool = m._ok.focused and m._yes.call("_cap") == "" and m._ok.call("_cap") == "Enter"
	_keys(m, ["Enter"])
	t.check(moved and yes[0] == 1, "right goes to Cancel, and Enter with it")
	m.ask("Reset all progress?", "Everything is gone.", "Reset everything", add, true)
	var safe: bool = m._yes.kind == "danger" and m._ok.kind == "main" and m._ok.call("_cap") == "Enter"
	_keys(m, ["Enter"])
	var kept: bool = yes[0] == 1
	m.ask("Reset all progress?", "Everything is gone.", "Reset everything", add, true)
	_keys(m, ["ArrowLeft"])
	_keys(m, ["Enter"])
	t.check(safe and kept and yes[0] == 2, "a question about what can't be undone: Enter cancels; left, Enter does it")
	h.free()


# ================================================================= the interface's size

func _scale(t) -> void:
	t.section("interface size (UiRoot)")
	t.check(UiRoot.scale_for("auto") == 1.0 and UiRoot.scale_for(1.5) == 1.0 and is_equal_approx(UiRoot.scale_for(0.8), 0.8) and is_equal_approx(UiRoot.scale_for(0.2), 0.6), "Full is 1 (sizes over it from before v7 too), the smallest 0.6")
	UiData.reset()
	var root := UiRoot.new()
	t.tree.root.add_child(root)
	root.fit()
	var full := root.frame.size
	UiData.set_setting("ui_scale", 0.8)
	root.fit()
	t.check(full.x >= 1.0 and is_equal_approx(root.scale.x, 0.8) and absf(root.frame.size.x - full.x / 0.8) <= 1.0, "80 %%: the screens have a quarter more room (%d -> %d px wide)" % [roundi(full.x), roundi(root.frame.size.x)])
	root.free()
	UiData.reset()
