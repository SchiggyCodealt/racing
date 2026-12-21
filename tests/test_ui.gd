extends RefCounted
## test_ui.gd: headless checks of the interface's data and of what shows in a race: the formats, the data
## adapter and medal rules, the minimap fitting, the key names, the highlight's geometry, the race display's
## states and the finish panel with its payout, unlock, field and cup standings. (The menu, its pages and what
## opens over them: tests/test_menu.gd.) The look is checked by eye with tests/visual/ui_preview.gd.
## No frames pass here, so the containers are laid out by hand (_settle).

const Fx := preload("res://tests/visual/ui_fixture.gd")
const PadNav := preload("res://ui/pad_nav.gd")
const TrackMapView := preload("res://ui/track_map_view.gd")
const NitroGauge := preload("res://ui/nitro_gauge.gd")
const CheckToggle := preload("res://ui/check_toggle.gd")


func run(t) -> bool:
	_formats(t)
	_data(t)
	_maps(t)
	_keys(t)
	_pad_nav(t)
	_hud(t)
	_finish(t)
	_payout(t)
	_unlock_line(t)
	_field_ui(t)
	_cup_final(t)
	_minimap(t)
	_old_parts(t)
	UiData.reset()
	return true


## Lay out every container under `n` now (normally done before the next frame is drawn).
func _settle(n: Node) -> void:
	for i in 4:
		_sort(n)


func _sort(n: Node) -> void:
	if n is Container:
		n.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for c in n.get_children():
		_sort(c)


## A 1280 x 720 holder under the tree's root (the menu and HUD fill their parent).
func _holder(t, size := Vector2(1280, 720)) -> Control:
	var h := Control.new()
	h.size = size
	t.tree.root.add_child(h)
	return h


func _press(inp, codes: Array, pad := false) -> Object:
	inp.pad_active = pad
	for c in codes:
		inp.press(c)
	return inp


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


func _hud(t) -> void:
	t.section("race HUD states (hud.js)")
	Fx.save_data_v5()
	var h := _holder(t)
	var hud := RaceHud.new()
	h.add_child(hud)
	hud.show_hud(true)
	var s := Fx.hud_drive()
	hud.update(s, 0.016)
	_settle(h)
	t.check(hud.get("_time").text == "0:57.533" and hud.get("_lap_val").text == "1/3" and hud.get("_cp_val") == null, "time and lap (v6.27: no checkpoint counter)")
	t.check(hud.get("_speed").text == "154" and hud.get("_points").text == "10,000" and hud.get("_combo_l").text == "x5", "speed, score, combo")
	t.check(hud.get("_medal_plate").visible and hud.get("_medal_val").text == "3:28.000", "the next medal under the best time")
	var w0: float = hud.get("_time").get_combined_minimum_size().x
	s.time = 51.111
	hud.update(s, 0.016)
	t.check(is_equal_approx(hud.get("_time").get_combined_minimum_size().x, w0), "the time keeps its width while the digits change")
	s.best = null
	s.medal = null
	s.nitro = null
	s.score = null
	s.sprint = true
	hud.update(s, 0.016)
	t.check(hud.get("_best_val").text == "—", "no best time shows a dash")
	t.check(not hud.get("_medal_plate").visible and not hud.get("_nitro").visible and not hud.get("_score_plate").visible,
		"no medal, nitro or score: their plates go")
	t.check(hud.get("_lap_lbl").text == "Sprint" and not hud.get("_lap_val").get_parent().visible, "a sprint shows 'Sprint' and no lap count")
	s = Fx.hud_drive()
	s.time = 300.0
	hud.update(s, 0.016)
	t.check(hud.get("_medal_strike").visible and not hud.get("_medal_check").visible, "past the medal time: struck through")
	s.finished = true
	s.time = 200.0
	hud.update(s, 0.016)
	t.check(hud.get("_medal_check").visible, "finished inside it: ticked")
	t.check(NitroGauge.state_for(0.0, false) == "empty" and NitroGauge.state_for(50.0, true) == "boost" and NitroGauge.state_for(20.0, false) == "low"
		and NitroGauge.state_for(60.0, false) == "", "nitro gauge states")
	hud.score_pops(Fx.pops())
	hud.score_pops(Fx.pops())
	t.check(hud.get("_pops").size() == RaceHud.POP_MAX, "at most %d popups" % RaceHud.POP_MAX)
	hud.show_panel(Fx.panel_finish())
	t.check(hud.panel_open and not hud.get("_speed_row").visible and not hud.get("_keys").visible, "the finish panel hides speed and key hints")
	hud.hide_panel()
	t.check(not hud.panel_open and hud.get("_keys").visible, "and they come back")
	h.free()


func _finish(t) -> void:
	t.section("finish panel (playMode.js onFinish)")
	var h := _holder(t)
	var f := FinishPanel.new()
	h.add_child(f)
	f.set_window_size(Vector2(1280, 720))
	f.update(Fx.panel_finish())
	_settle(h)
	var texts := _texts(f)
	t.check(texts.has("3:41.967") and texts.has("Silver medal") and texts.has("+6.917") and texts.has("+13.967"), "time, medal, deltas to the best and the next medal")
	t.check(texts.has("Nitro earned: 2.5 tanks") and texts.has("+40,000") and texts.has("−560"), "breakdown points and the nitro note")
	t.check(f.get("_bd_rows").size() == 4, "four breakdown rows")
	var p := Fx.panel_record()
	p.score.nitro_earned = 1.0
	p.score.nitro_lost = 0.0
	f.update(p)
	texts = _texts(f)
	t.check(texts.has("Nitro earned: 1.0 tank") and texts.has("New personal best") and texts.has("New best score"), "one tank; record and best-score lines")
	f.update(Fx.panel_stress())
	texts = _texts(f)
	t.check(texts.has("12:34.321") and texts.has("1,234,567") and texts.has("No medal: bronze is 4:53.000"), "12-minute time, a seven-digit score, no medal")
	f.set_window_size(Vector2(800, 600))
	_settle(h)
	t.check(is_equal_approx(f.size.x, 800.0 - 24.0), "narrow window: full width less 24 px (%s)" % f.size.x)
	h.free()


## v6.5.0: what a finish pays, on the finish panel.
func _payout(t) -> void:
	t.section("the finish panel's payout (v6.5.0)")
	t.check(UiFormat.money(12345) == "$12,345" and UiFormat.money(0) == "$0" and UiFormat.money(-50) == "−$50", "money: $12,345, $0, −$50")
	var h := _holder(t)
	var f := FinishPanel.new()
	h.add_child(f)
	f.set_window_size(Vector2(1280, 720))
	var p := Fx.panel_payout()
	f.update(p)
	_settle(h)
	var texts := _texts(f)
	var want_m: int = 0
	for id: String in ["silver", "gold", "ai-rookie", "ai-amateur", "ai-pro"]:
		want_m += int(Economy.reward("night-highway", id).money)
	t.check(int(p.payout.money) == want_m and texts.has("Earned") and texts.has("+" + UiFormat.money(want_m)) and texts.has("+%d pts" % int(p.payout.points)) and
		texts.has("You have $24,350 · 862 pts") and texts.has("Silver medal") and texts.has("Gold medal") and texts.has("Beat the Pro AI") and
		texts.has("+" + UiFormat.money(int(Economy.reward("night-highway", "gold").money))) and texts.has("Paid before: Bronze medal") and
		texts.has("Pro AI: 3:40.000, you win by 12.567 s!"), "payout: EARNED %s and %d pts, each reward (silver and gold, the Rookie, Amateur and Pro wins), the totals, what was paid before" % [
		UiFormat.money(want_m), int(p.payout.points)])
	t.check(f.get_global_rect().end.y <= 720.5 and f.get_global_rect().position.y >= -0.5, "with the payout the panel fits 1280 x 720 (%d px high)" % roundi(f.size.y))
	p.payout = {"items": [], "money": 0, "points": 0, "money_total": 100, "points_total": 5, "repeat": ["bronze", "silver"], "medal": "silver", "level": "", "won": false}
	f.update(p)
	texts = _texts(f)
	t.check(texts.has("+$0") and texts.has("Nothing new: Bronze medal, Silver medal paid before. A better medal or a harder AI pays more."), "nothing new: says what was paid before")
	p.payout = {"items": [], "money": 0, "points": 0, "money_total": 0, "points_total": 0, "repeat": [], "medal": "", "level": "elite", "won": false}
	f.update(p)
	t.check(_texts(f).has("No medal and no win: beat the bronze time or the Elite AI to earn money."), "no medal, lost to the Elite: how to earn money")
	f.set_window_size(Vector2(800, 600))
	f.update(Fx.panel_payout())
	_settle(h)
	t.check(f.get_global_rect().end.y <= 600.5, "800 x 600: the payout panel still fits (%d px high)" % roundi(f.size.y))
	h.free()
	UiData.reset()


## v6.8.0: the track a run opened, on the finish panel.
func _unlock_line(t) -> void:
	t.section("the finish panel's unlock line (v6.8.0)")
	var h := _holder(t)
	var f := FinishPanel.new()
	h.add_child(f)
	var sizes_ok := true
	var heights: PackedStringArray = []
	for sz: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(1024, 600), Vector2(800, 600), Vector2(480, 800)]:
		h.size = sz
		f.set_window_size(sz)
		f.update(Fx.panel_payout())
		_settle(h)
		var h0 := f.size.y
		f.update(Fx.panel_unlock())
		_settle(h)
		var r := f.get_global_rect()
		sizes_ok = sizes_ok and r.end.y <= sz.y + 0.5 and r.position.y >= -0.5 and r.end.x <= sz.x + 0.5 and r.position.x >= -0.5
		heights.append("%dx%d: %d px high, +%d (at %d, %d)" % [sz.x, sz.y, roundi(r.size.y), roundi(r.size.y - h0), roundi(r.position.x), roundi(r.position.y)])
	var narrow := _texts(f)
	f.set_window_size(Vector2(1280, 720))
	f.update(Fx.panel_unlock())
	var texts := _texts(f)
	t.check(texts.has("Lighthouse Bay unlocked") and texts.has("track 11 is open: pick it on the menu") and narrow.has("Lighthouse Bay unlocked") and
		not narrow.has("track 11 is open: pick it on the menu") and sizes_ok,
		"the finish panel says Lighthouse Bay unlocked, track 11 is open (480 px wide: the first part only); with the payout it fits (%s)" % ", ".join(heights))
	f.update(Fx.panel_payout())
	t.check(not _texts(f).has("Lighthouse Bay unlocked"), "no unlock: no such line")
	h.free()
	UiData.reset()


## v6.13.0: Race the field on the HUD (place, the cars ahead and behind, the standings) and on the
## finish panel (the place line, the field's rows with times and gaps, docked on the right).
func _field_ui(t) -> void:
	t.section("Race the field: the HUD's field block and the finish panel (v6.13.0)")
	var h := _holder(t)
	var hud := RaceHud.new()
	h.add_child(hud)
	hud.show_hud(true)
	var s := Fx.hud_drive()
	hud.update(s, 0.016)
	var plate: Control = hud.get("_field_plate")
	var off := not plate.visible and hud.field_text.is_empty()
	var cols := [Color("#eef0f2"), Color("#2b2e36"), Color("#d7263d"), Color("#d63af9"), Color("#c8a96a"), Color("#6f4cff")]
	var codes := ["BRA", "VAN", "YOU", "PAR", "REY", "OST"]
	var gaps: Array = [-3.41, -0.85, null, 1.24, 12.5, 0.0]
	var rows: Array = []
	for k in 6:
		rows.append({"i": k, "code": codes[k], "name": codes[k], "color": cols[k], "gap": gaps[k], "me": k == 2, "finished": false, "dnf": k == 5})
	s.field = {"pos": 3, "of": 6, "rows": rows, "ahead": {"code": "VAN", "gap": 0.85}, "behind": {"code": "PAR", "gap": 1.24}}
	hud.update(s, 0.016)
	_settle(h)
	var ft := hud.field_text
	t.check(off and plate.visible and ft == PackedStringArray(["P3/6", "ahead VAN 0.85", "behind PAR 1.24", "1 BRA Leader", "2 VAN +2.56", "3 YOU +3.41", "4 PAR +4.65", "5 REY +15.9", "6 OST OUT"]),
		"the HUD: no field block in Drive; in a field race P3/6, the cars ahead and behind with their gaps, the timing tower's rows with the gaps to the leader (+15.9 past 10 s, an out car): %s" % " | ".join(ft))
	# (v6.20; v6.27 top right) the timing tower: above the place, best time and medal, one row per car, yours marked
	var tower: TimingTower = hud.get("_tower")
	var best_plate: Control = hud.get("_best_plate")
	var place_plate: Control = hud.get("_field_plate")
	var tr := tower.get_global_rect()
	t.check(tower.visible and tower.rows.size() == 6 and bool(tower.rows[2].me) and tower.head.begins_with("Lap ") and tr.end.x > 1200.0 and
		tr.end.x <= 1280.0 and tr.position.y < 40.0 and tr.end.y <= place_plate.get_global_rect().position.y + 0.5 and
		place_plate.get_global_rect().end.y <= best_plate.get_global_rect().position.y + 0.5 and is_equal_approx(tr.size.x, TimingTower.WIDTH),
		"the timing tower: six rows at the top right above the place and the best time (\"%s\", %d x %d px at x %d), your row marked" % [tower.head, roundi(tr.size.x), roundi(tr.size.y), roundi(tr.position.x)])
	t.check(TimingTower.gap_text(0.004) == "+0.00" and TimingTower.gap_text(9.994) == "+9.99" and TimingTower.gap_text(12.34) == "+12.3" and
		TimingTower.leader_gaps([{"gap": null}, {"gap": 0.7}, {"gap": 3.0}]) == PackedFloat64Array([0.0, 0.7, 3.0]) and TimingTower.leader_gaps([]).is_empty(),
		"tower gaps: to the leader (+0.00, +9.99, +12.3 from ten seconds); leading yourself they are the gaps to you")
	# you pass VAN: the rows swap places by sliding, a green arrow on yours and a red one on VAN's
	var swapped: Array = [rows[0].duplicate(), rows[2].duplicate(), rows[1].duplicate(), rows[3], rows[4], rows[5]]
	swapped[0].gap = -2.56
	swapped[1].gap = null
	swapped[2].gap = 0.4
	s.field = {"pos": 2, "of": 6, "rows": swapped, "ahead": {"code": "BRA", "gap": 2.56}, "behind": {"code": "VAN", "gap": 0.4}}
	hud.update(s, 0.016)
	var ys: Dictionary = tower.get("_y")
	var arrows: Dictionary = tower.get("_arrow")
	var mid := float(ys[2]) > tower._row_y(1) and float(ys[2]) < tower._row_y(2) and float(ys[1]) > tower._row_y(1) and float(ys[1]) < tower._row_y(2)
	var marked := arrows.size() == 2 and int(arrows[2].dir) == 1 and int(arrows[1].dir) == -1
	for k in 60:
		hud.update(s, 0.016)
	var there := is_equal_approx(float(ys[2]), tower._row_y(1)) and is_equal_approx(float(ys[1]), tower._row_y(2)) and arrows.size() == 2
	for k in 120:
		hud.update(s, 0.016)
	t.check(mid and marked and there and arrows.is_empty() and hud.field_text[4] == "2 YOU +2.56" and hud.field_text[5] == "3 VAN +2.96",
		"a pass: the two rows slide to their new places (not a jump), a green arrow on your row and a red one on VAN's for %.1f s; then \"%s\", \"%s\"" % [TimingTower.ARROW_TIME, hud.field_text[4], hud.field_text[5]])
	s.field = {"pos": 1, "of": 6, "rows": rows.slice(0, 2), "ahead": {}, "behind": {"code": "VAN", "gap": 0.5}}
	hud.update(s, 0.016)
	t.check(hud.field_text[0] == "P1/6" and hud.field_text[1] == "ahead " and not (hud.get("_ahead_l") as Control).visible and tower.rows.size() == 2, "leading: no car ahead shown; the tower follows the field (two rows)")
	t.check(RaceHud.field_gap(0.004) == "+0.00" and RaceHud.field_gap(-10.04) == "-10.0", "gaps: two decimals, one past 10 s")
	hud.show_hud(false)
	hud.show_hud(true)
	hud.update(Fx.hud_drive(), 0.016)
	t.check(not tower.visible and tower.rows.is_empty() and hud.field_text.is_empty(), "the next Drive: no tower")
	h.free()
	h = _holder(t)
	var f := FinishPanel.new()
	h.add_child(f)
	f.set_window_size(Vector2(1280, 720))
	var st := Fx.panel_finish()
	var res: Array = []
	var names := ["Ada Brandt", "You", "Rico Vance", "Juno Park", "Sol Reyes", "Kai Ostrom"]
	var times: Array = [150.2, 151.45, 153.0, INF, INF, INF]
	for k in 6:
		res.append({"place": k + 1, "i": k, "name": names[k], "code": names[k].substr(0, 3).to_upper(), "car": "Racer", "color": cols[k],
			"time": times[k], "gap": float(times[k]) - 150.2, "me": k == 1, "dnf": k == 5})
	st.field = {"place": 2, "of": 6, "level": "Pro", "rows": res}
	st.dock = "right"
	f.update(st)
	_settle(h)
	var texts := _texts(f)
	var frows: Array = f.find_children("*", "ResultRow", true, false)
	t.check(texts.has("2nd") and texts.has("of 6 · Pro field") and texts.has("You") and texts.has("Ada Brandt") and texts.has("2:31.450") and texts.has("Winner") and texts.has("+1.250") and texts.has("racing…") and texts.has("OUT"),
		"the finish panel: 2nd of 6 · Pro field, every driver with the time and the gap to the winner so far (racing… for the cars still on track, OUT for a car out)")
	var lined := frows.size() == 6
	for k in frows.size():
		var rr: ResultRow = frows[k]
		lined = lined and rr.place == k + 1 and rr.me == (k == 1) and is_equal_approx(rr.size.x, (frows[0] as ResultRow).size.x) and rr.get_global_rect().end.x <= f.get_global_rect().end.x
	t.check(lined, "the results as six F1-style rows (the place in a box, the car's colour, driver, car, time, gap), yours marked, all one width inside the panel (%d px)" % roundi((frows[0] as ResultRow).size.x if frows.size() > 0 else 0.0))
	t.check(f.position.x + f.size.x > 1280.0 - 40.0 and f.position.x > 1280.0 * 0.3, "docked on the right (x %.0f, %.0f wide): the podium is on the left" % [f.position.x, f.size.x])
	f.set_window_size(Vector2(800, 600))
	_settle(h)
	t.check(is_equal_approx(f.size.x, 800.0 - 24.0), "a narrow window keeps it full width")
	h.free()


## v6.14.0: the trophy moment: the cup's final standings on the finish panel.
func _cup_final(t) -> void:
	t.section("a cup's final standings (v6.14.0)")
	UiData.reset()
	var run := CupRun.start("rookie", "pro", "racer")
	var res: Array = [{"id": Cups.PLAYER, "place": 2}]
	for k in Field.AI_COUNT:
		res.append({"id": run.drivers[k], "place": 1 if k == 0 else k + 2})
	run.add(res)
	var h := _holder(t)
	var f := FinishPanel.new()
	h.add_child(f)
	f.set_window_size(Vector2(1280, 720))
	run.add(res)
	run.add(res)
	var view := UiData.cup_view(run)
	var st := Fx.panel_finish()
	st.title = "Rookie Cup"
	st.cup_final = {"place": int(view.place), "of": 6, "level": "Pro", "trophy": Cups.trophy(int(view.place)), "rows": view.rows,
		"races": (view.races as Array).map(func(r: Dictionary) -> String: return String(r.name))}
	st.dock = "right"
	st.keys = [["Enter", "B", "menu"]]
	st.payout = Economy.cup_payout("rookie", "pro", int(view.place), [])
	f.update(st)
	_settle(h)
	var ft := _texts(f)
	var fr := f.get_global_rect()
	t.check(ft.has("2nd") and ft.has("Pts") and ft.has("menu") and fr.end.y <= 720.5 and fr.position.y >= -0.5 and fr.position.x > 1280.0 * 0.3,
		"the trophy moment's panel at 1280 x 720: 2nd, the final standings and the cup's pay, docked right (x %d, %d..%d px)" % [roundi(fr.position.x), roundi(fr.position.y), roundi(fr.end.y)])
	f.set_window_size(Vector2(800, 600))
	_settle(h)
	fr = f.get_global_rect()
	t.check(fr.end.y <= 600.5 and fr.position.y >= -0.5, "800 x 600: it still fits (%d px high)" % roundi(fr.size.y))
	h.free()
	UiData.reset()


## (v6.26.0) The race display's minimap with the sector times.
func _minimap(t) -> void:
	t.section("minimap and sector times (v6.26.0)")
	UiData.reset()
	var h := _holder(t)
	var hud := RaceHud.new()
	h.add_child(hud)
	hud.show_hud(true)
	var oval := Tracks.build("rookie-oval")
	hud.set_minimap(oval)
	var s := Fx.hud_drive()
	hud.update(s, 0.016)
	var hidden_without: bool = not hud.minimap.visible
	s.minimap = {"sector": 1, "cells": [{"time": 24.512, "state": "best"}, {"state": "now"}, {"state": "next"}],
		"records": [24.512, 20.0, null], "cars": [{"x": oval.px[0], "z": oval.pz[0], "me": true}, {"x": oval.px[50], "z": oval.pz[50], "color": Color.RED}]}
	hud.update(s, 0.016)
	_settle(h)
	var r := hud.minimap.get_global_rect()
	var lap_r: Rect2 = (hud.get("_race_plate") as Control).get_global_rect()
	var score_r: Rect2 = (hud.get("_score_plate") as Control).get_global_rect()
	t.check(hidden_without and hud.minimap.visible and hud.minimap.lines == PackedStringArray(["S1 24.512 best", "S2 20.000 now", "S3 — next"]) and
		r.position.x < 80.0 and r.position.y >= lap_r.end.y - 0.5 and r.end.y <= score_r.position.y + 0.5 and r.end.y < 400.0,
		"the minimap shows only with a state, top left under the lap plate (%s): S1 green 24.512, S2 being driven with the record 20.000 in grey, S3 still to come" % [r])
	hud.show_panel(Fx.panel_finish())
	var off_panel: bool = not hud.minimap.visible
	hud.hide_panel()
	h.size = Vector2(640, 360)
	hud.update(s, 0.016)
	t.check(off_panel and not hud.minimap.visible, "it goes under the finish panel and on a small window")
	h.free()


func _texts(n: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if n is Label:
		out.append((n as Label).text.strip_edges())
	for c in n.get_children():
		out.append_array(_texts(c))
	return out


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
