extends RefCounted
## test_ui.gd: headless checks of the interface's data: the formats, the data adapter and medal rules, the
## minimap fitting, the key names, the highlight's geometry. (The menu, its pages and what opens over them:
## tests/test_menu.gd; what shows in a race, the pause and the results: tests/test_race_ui.gd.) The look is
## checked by eye with tests/visual/ui_preview.gd.

const Fx := preload("res://tests/visual/ui_fixture.gd")
const PadNav := preload("res://ui/pad_nav.gd")
const TrackMapView := preload("res://ui/track_map_view.gd")
const CheckToggle := preload("res://ui/check_toggle.gd")


func run(t) -> bool:
	_formats(t)
	_data(t)
	_maps(t)
	_keys(t)
	_pad_nav(t)
	_old_parts(t)
	UiData.reset()
	return true


func _formats(t) -> void:
	t.section("formats (race.js formatTime / formatDelta, score.js formatPoints)")
	t.check(UiFormat.time(221.967) == "3:41.967", "time 221.967 -> 3:41.967")
	t.check(UiFormat.time(754.321) == "12:34.321", "time 754.321 -> 12:34.321 (12 minutes)")
	t.check(UiFormat.time(119.9996) == "2:00.000", "time rounds once: 119.9996 -> 2:00.000")
	t.check(UiFormat.time(null) == "--:--.---", "no time -> --:--.---")
	t.check(UiFormat.delta(6.917) == "+6.917" and UiFormat.delta(-0.412) == "-0.412", "deltas +6.917 / -0.412")
	t.check(UiFormat.points(40940) == "40,940" and UiFormat.points(9876543) == "9,876,543", "points with thousands commas")
	t.check(UiFormat.points(-560) == "−560", "negative points with a real minus sign")
	t.check(UiFormat.track_number(0) == "01" and UiFormat.km(3120.0) == "3.12", "track number 01, 3.12 km")


func _data(t) -> void:
	t.section("data adapter and medals (medals.js medalFor / nextMedal)")
	Fx.save_data_v5()
	t.check(UiData.track_count() == 23, "23 tracks (%d)" % UiData.track_count())
	t.check(UiData.track_id(9) == "night-highway" and UiData.track_info(9).name == "Night Highway", "track 10 is Night Highway")
	var real: bool = not UiData._tracks.is_empty()
	t.check(real, "tracks come from sim/ (Tracks.build), not the fixture")
	var surf := []
	for i in UiData.track_count():
		surf.append(UiData.track_info(i).surfaces)
	t.check(surf[0] == "Asphalt" and surf[1] == "Asphalt + packed snow" and surf[2] == "Asphalt + dirt" and surf[7] == "Asphalt + dirt + packed snow" and \
		surf[8] == "Asphalt + dirt" and surf[12] == "Asphalt + dirt" and surf[13] == "Asphalt + packed snow" and surf[14] == "Asphalt + dirt + packed snow" and \
		surf.count("Asphalt") == 12 and surf[19] == "Asphalt" and surf[21] == "Asphalt" and surf[22] == "Asphalt", "the road surfaces of every track (v6.3, v6.4; v6.28: the grand-prix circuits asphalt only; v6.33: Le Mans too): %s" % ", ".join(surf))
	t.check(UiData.car_ids() == ["racer", "kestrel", "thunder", "drifter", "dune", "vortex", "apex", "quadra", "sarthe"], "cars in picker order: %s" % [UiData.car_ids()])
	var racer := UiData.car_info("racer")
	t.check(absf(racer.top - 277.7) < 0.01 and racer.mass == 1250.0, "racer: 277.7 km/h, 1250 kg (%s, %s)" % [racer.top, racer.mass])
	t.check(UiData.car_info("nope").id == "racer", "an unknown car gives the racer")
	t.check(racer.rev.redline > racer.rev.upshift_rpm and racer.rev.upshift_rpm > racer.rev.idle_rpm, "rev limits idle < upshift < redline")
	var got := UiData.medal_times("night-highway", "racer")
	var from_sim := FileAccess.file_exists(UiData.MEDALS_JSON)
	t.check((got.size() == 4 and got.author < got.gold and got.gold < got.silver and got.silver < got.bronze) or (from_sim and got.is_empty()),
		"medal times from %s: four, author fastest (%s)" % ["data/medals.json" if from_sim else "the fixture", got])
	var m := {"author": 196.5, "gold": 209.0, "silver": 236.0, "bronze": 295.0} # (fixed times: medals.js rules)
	t.check(UiData.medal_for(m, 215.05) == "silver", "3:35.050 earns silver")
	t.check(UiData.medal_for(m, m.gold) == "gold" and UiData.medal_for(m, m.gold + 0.0004) == "gold" and UiData.medal_for(m, m.gold + 0.001) == "silver",
		"medals to the millisecond shown")
	t.check(UiData.medal_for(m, m.bronze + 1.0) == "" and UiData.medal_for(m, null) == "" and UiData.medal_for({}, 100.0) == "", "no medal: too slow, no time, no medal times")
	var nx := UiData.next_medal(m, 215.05)
	t.check(nx.medal == "gold" and is_equal_approx(nx.time, m.gold), "next medal after silver is gold")
	t.check(UiData.next_medal(m, null).medal == "bronze" and UiData.next_medal(m, m.author - 1.0).is_empty(), "next medal: bronze with no time, none after author")
	t.check(UiData.best_score("night-highway", "racer") == 66000 and UiData.best_score("rookie-oval", "racer") == -1, "best score, -1 for none")
	t.check(UiData.has_ghost("night-highway", "racer") and not UiData.has_ghost("rookie-oval", "racer"), "ghost saved only where set")
	t.check(UiData.ai_status().ready and UiData.ai_status().generation == 60, "AI status from the stored network")
	var changed := []
	UiData.on_setting_changed = func(k: String, v: Variant) -> void: changed.append([k, v])
	UiData.set_setting("quality", "low")
	t.check(UiData.get_setting("quality") == "low" and changed == [["quality", "low"]], "settings write through and notify")
	UiData.on_setting_changed = Callable()
	t.check(UiData.get_setting("ui_scale") == "auto" and UiData.get_setting("vsync") == true, "setting defaults")


func _maps(t) -> void:
	t.section("minimaps (menu.js trackMap)")
	var m := UiData.track_map(9)
	t.check(m.points.size() >= 80 and m.points.size() <= 200, "minimap has %d points (about 160)" % m.points.size())
	var inside := true
	for p: Vector2 in m.points:
		inside = inside and p.x >= 0.0 and p.y >= 0.0 and p.x <= m.size.x + 0.01 and p.y <= m.size.y + 0.01
	t.check(inside, "every point inside the map's box")
	# a tall track is turned a quarter, so the map is wider than tall
	var px := PackedFloat64Array()
	var pz := PackedFloat64Array()
	for k in 100:
		var a := TAU * k / 100.0
		px.append(30.0 * cos(a))
		pz.append(200.0 * sin(a))
	var tall := TrackMapView.make_map(px, pz, 100, true, 0, -1)
	t.check(tall.size.x >= tall.size.y, "a tall track is drawn turned (%s)" % tall.size)
	t.check(tall.finish == null and tall.closed, "a circuit has no finish dot")


func _key(code: Key, shift := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.shift_pressed = shift
	e.pressed = true
	return e


func _keys(t) -> void:
	t.section("key names (the web's KeyboardEvent.code)")
	t.check(MenuInput.key_code(_key(KEY_H)) == "KeyH" and MenuInput.key_code(_key(KEY_1)) == "Digit1", "KeyH, Digit1")
	t.check(MenuInput.key_code(_key(KEY_KP_3)) == "Numpad3" and MenuInput.key_code(_key(KEY_KP_ENTER)) == "NumpadEnter", "Numpad3, NumpadEnter")
	t.check(MenuInput.key_code(_key(KEY_MINUS)) == "Minus" and MenuInput.key_code(_key(KEY_EQUAL)) == "Equal", "Minus, Equal")
	t.check(MenuInput.key_code(_key(KEY_UP)) == "ArrowUp" and MenuInput.key_code(_key(KEY_ESCAPE)) == "Escape", "ArrowUp, Escape")
	t.check(MenuInput.key_code(_key(KEY_QUOTELEFT)) == "Backquote", "the key under Esc is Backquote (the terminal, v6.7.0)")
	var inp := MenuInput.new()
	inp.press("KeyC")
	t.check(inp.consume(["KeyX", "KeyC"]) and not inp.consume(["KeyC"]), "consume takes a press once")
	inp.press("NavLeft")
	t.check(inp.nav_dir() == "left" and inp.nav_dir() == "", "nav_dir reads the d-pad once")
	inp.free()


func _pad_nav(t) -> void:
	t.section("gamepad highlight geometry (input.js nearestTo)")
	# a 3 x 2 grid of 100 x 80 tiles, 10 apart, and a wide bar under it
	var r: Array = []
	for row in 2:
		for col in 3:
			r.append(Rect2(col * 110, row * 90, 100, 80))
	r.append(Rect2(0, 200, 320, 40))
	t.check(PadNav.nearest(r[0], "right", r, 0) == 1, "right of the first tile: the second")
	t.check(PadNav.nearest(r[1], "down", r, 1) == 4, "down from the top middle: the bottom middle")
	t.check(PadNav.nearest(r[5], "down", r, 5) == 6, "down from the bottom row: the bar")
	t.check(PadNav.nearest(r[2], "right", r, 2) == -1 and PadNav.nearest(r[0], "up", r, 0) == -1, "nothing beyond the edge")
	t.check(PadNav.nearest(r[6], "up", r, 6) == 4, "up from the bar: the tile above its centre")
	t.check(PadNav.same_row(r[0], r[2]) and not PadNav.same_row(r[0], r[3]), "same row")


## What the training screen still uses: the check box and wrapped lines.
func _old_parts(t) -> void:
	t.section("the check box and wrapped lines")
	var c := CheckToggle.new()
	t.tree.root.add_child(c) # (minimum sizes update only in the tree)
	var on := []
	c.toggled.connect(func(v: bool) -> void: on.append(v))
	c.text = "Race my best-run ghost"
	var one := c.get_combined_minimum_size()
	c.wrap_width = 100.0
	var two := c.get_combined_minimum_size()
	t.check(two.y > one.y and two.x < one.x, "the check box label wraps when told to")
	c.press()
	c.disabled = true
	c.press()
	t.check(on == [true], "the check box toggles, not while disabled")
	c.free()
	var f := UiStyle.font("text", UiStyle.FS_S)
	var wrapped := UiStyle.wrap_text("Gamepad connected: Xbox Wireless Controller · RT accelerate · LT brake", f, UiStyle.FS_S, 150.0)
	var ok := wrapped.split("\n").size() > 1
	for line in wrapped.split("\n"):
		ok = ok and (f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.FS_S).x <= 150.0 or not line.contains(" "))
	t.check(ok, "wrap_text keeps lines within the width")
