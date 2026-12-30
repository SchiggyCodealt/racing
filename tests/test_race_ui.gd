extends RefCounted
## test_race_ui.gd (v7.1.0): headless checks of what shows during and after a race (ui/race/): the race display,
## the pause and the results, with the keys, the gamepad and the mouse, and how they and the page of an AI's
## training (its keys: tests/test_ai.gd) fit windows of every shape.
## The states are made up (tests/visual/ui_fixture.gd); that the race modes hand over the right ones is
## tests/test_game.gd's. The look is checked by eye with tests/visual/ui_preview.gd.
## No frames pass here, so the containers are laid out by hand (_settle).

const Fx := preload("res://tests/visual/ui_fixture.gd")
const SHAPES := [[Vector2(1280, 720), "16:9"], [Vector2(1280, 800), "16:10"], [Vector2(1280, 960), "4:3"], [Vector2(1720, 720), "21:9"], [Vector2(1280, 1700), "on its side"],
	[Vector2(1829, 1029), "Interface size 70 %"]]


func run(t) -> bool:
	Fx.save_data_v5()
	_display(t)
	_clock(t)
	_goals(t)
	_tower(t)
	_minimap(t)
	_start_card(t)
	_pause(t)
	_held_keys(t)
	_words(t)
	_tables(t)
	_money(t)
	_results(t)
	_fit(t)
	UiSound.clear()
	UiData.reset()
	return true


# ================================================================= helpers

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


func _holder(t, size := Vector2(1280, 720)) -> Control:
	var h := Control.new()
	h.size = size
	t.tree.root.add_child(h)
	return h


## The race display in a window: [its holder, the display].
func _hud(t, size := Vector2(1280, 720)) -> Array:
	var h := _holder(t, size)
	var hud := RaceHud.new()
	h.add_child(hud)
	hud.show_hud(true)
	return [h, hud]


## The pages over a race in a window: [its holder, the race menu, what it sent].
func _race(t, size := Vector2(1280, 720)) -> Array:
	var h := _holder(t, size)
	var race := RaceMenu.new()
	h.add_child(race)
	var sent := []
	race.action.connect(func(id: String) -> void: sent.append(id))
	return [h, race, sent]


## `codes` pressed this frame (`pad`: on the gamepad), handed to the pages.
func _keys(race: RaceMenu, codes: Array, pad := false) -> void:
	if race.page() != null:
		_settle(race.page())
	var inp := Fx.FakeInput.new()
	inp.pad_active = pad
	for c in codes:
		inp.press(c)
	race.handle_keys(inp)


func _click(c: Control, p: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = p
	c.call("_gui_input", e)


func _join(list: Variant) -> String:
	return " | ".join(PackedStringArray(list))


func _say(s: Dictionary) -> String:
	return " ".join(PackedStringArray(ResultsPage.sentences(s).map(func(l: Dictionary) -> String: return l.text)))


## Row `text` of a table, {} none.
func _row(rows: Array, text: String) -> Dictionary:
	for r: Dictionary in rows:
		if String(r.get("text", "")) == text:
			return r
	return {}


func _table(s: Dictionary, id: String) -> Array:
	for d: Dictionary in ResultsPage.tables(s):
		if d.id == id:
			return d.rows
	return []


# ================================================================= the race display

func _display(t) -> void:
	t.section("the race display: the lap, the speed, the nitro")
	var hh := _hud(t)
	var hud: RaceHud = hh[1]
	var s := Fx.hud_drive()
	hud.update(s, 0.016)
	t.check(hud.tower.head == "LAP 1/3" and hud.tower.place == 0 and hud.tower.lines.is_empty() and hud.clock.lines[0] == "0:57.533", "the time and the lap; no standings without other cars")
	t.check(hud.speedo.kmh == 154 and hud.speedo.gear_text == "4" and hud.speedo.nitro_text == "NITRO" and hud.speedo.boosting and not hud.speedo.red, "154 km/h in fourth, the nitro burning")
	s.merge({"sprint": true, "to_go": 2449.0, "rpm": 7990.0, "nitro": 0.0}, true)
	hud.update(s, 0.016)
	var far := hud.tower.head
	var empty := hud.speedo.nitro_text
	s.to_go = 847.0
	hud.update(s, 0.016)
	t.check(far == "TO GO 2.4 km" and hud.tower.head == "TO GO 850 m", "a sprint counts down how far it still goes: %s, then %s" % [far, hud.tower.head])
	t.check(empty == "NITRO EMPTY" and hud.speedo.red and not hud.speedo.boosting, "an empty tank says so; the revs turn red where the car changes up")
	s = Fx.hud_grid()
	hud.update(s, 0.016)
	t.check(hud.speedo.nitro_text == "No nitro in grid races", "in a grid race the bar says that there is no nitro")
	s = Fx.hud_drive()
	for k: String in ["nitro", "score", "medal", "best", "gear"]:
		s[k] = null
	hud.update(s, 0.016)
	t.check(hud.speedo.nitro_text == "" and hud.speedo.gear_text == "" and hud.goals.lines == PackedStringArray(["Best —"]), "without a tank, points, medals or a best time they just aren't there (%s)" % _join(hud.goals.lines))
	s.finished = true
	hud.update(s, 0.016)
	t.check(hud.tower.head == "FINISHED", "and past the line it says FINISHED")
	hud.countdown("3")
	var three := hud.countdown_text
	hud.countdown("GO!")
	var go := hud.countdown_text
	hud.countdown("")
	t.check(three == "3" and go == "GO!" and hud.countdown_text == "", "the countdown: 3, GO!, nothing")
	hud.show_watch(true, "What the AI thinks")
	hud.watch_net(Fx.network())
	var on := hud.watch_panel.visible
	hud.show_watch(false)
	t.check(on and not hud.watch_panel.visible, "Watch the AI has its network on the left")
	(hh[0] as Control).free()


func _clock(t) -> void:
	t.section("the time, the splits and the gaps")
	var hh := _hud(t)
	var hud: RaceHud = hh[1]
	var s := Fx.hud_drive()
	hud.update(s, 0.016)
	hud.split("SPLIT 2", 57.533, -0.412)
	var ahead := hud.clock.lines[1]
	hud.split("LAP 1", 71.25, 12.345)
	var lap := hud.clock.lines[1]
	hud.split("SPLIT 3", 80.0, null)
	var first := hud.clock.lines[1]
	hud.split("FINISH", 221.967, null)
	var end := hud.clock.lines[1]
	t.check(ahead == "SPLIT 2 0:57.533 -0.412" and lap == "LAP 1 1:11.250 +12.345" and first == "SPLIT 3 1:20.000" and end == "FINISH",
		"a split against your best run (%s), a lap with its own time (%s), without a best run the time alone (%s), at the finish nothing twice (%s)" % [ahead, lap, first, end])
	for k in 60:
		hud.update(s, 0.05)
	t.check(hud.clock.lines[1] == "", "after %.1f s it is gone" % RaceClock.SPLIT_TIME)
	hud.update(Fx.hud_grid(), 0.016)
	var gaps := hud.clock.lines[1]
	hud.split("SPLIT 4", 90.0, null)
	t.check(gaps == "ahead VAN 0.85, behind PAR 1.24" and hud.clock.lines[1] == gaps, "a grid race: the gaps to the cars ahead and behind (%s); a split with nothing to compare stays away" % gaps)
	s.vs = {"name": "AI", "gap": 2.144}
	hud.update(s, 0.016)
	var up := hud.clock.lines[1]
	s.vs.gap = -11.27
	hud.update(s, 0.016)
	t.check(up == "ahead AI 2.14" and hud.clock.lines[1] == "behind AI 11.3", "a duel: the AI is 2.14 s ahead, later 11.3 s behind")
	s.note = "Ghost off (G)"
	hud.update(s, 0.016)
	t.check(hud.clock.lines[2] == "Ghost off (G)", "a note under it")
	# (v8.2) the seconds for being off the road, red beside the time
	t.check(hud.clock.lines[3] == "", "nothing beside the time while you keep to the road")
	s.merge({"penalty": 3.4167, "off": true}, true)
	hud.update(s, 0.016)
	var live: bool = hud.clock.lines[3] == "+3.4" and bool(hud.clock.get("_pen_live"))
	s.penalty = 3.4834
	hud.update(s, 0.016)
	var up2 := hud.clock.lines[3]
	s.off = false
	hud.update(s, 0.016)
	t.check(live and up2 == "+3.5" and hud.clock.lines[3] == "+3.5" and not bool(hud.clock.get("_pen_live")) and UiFormat.penalty(0.01) == "+0.1" and UiFormat.penalty(0.0) == "",
		"off the road: +3.4 beside the time, counting (then +3.5); it stays when you are back on the road")
	hud.blink()
	var black: bool = (hud.get("_black") as ColorRect).visible and (hud.get("_black") as ColorRect).color.a == 1.0
	for k in 40:
		hud.update(s, 0.016)
	t.check(black and not (hud.get("_black") as ColorRect).visible, "put back on the road: black, gone after %.2f s" % RaceHud.BLINK)
	hud.new_race()
	t.check(hud.clock.lines[1] == "" and hud.clock.lines[2] == "" and hud.clock.lines[3] == "", "a new race forgets them")
	(hh[0] as Control).free()


func _goals(t) -> void:
	t.section("the medal, the best time and the points")
	var hh := _hud(t)
	var hud: RaceHud = hh[1]
	var s := Fx.hud_drive()
	hud.update(s, 0.016)
	t.check(hud.goals.lines == PackedStringArray(["Gold 3:28.000", "Best 3:35.050", "Score 10,000 x5"]) and bool(hud.goals.rows[0].on), "the next medal in yellow, your best, the score with its combo: %s" % _join(hud.goals.lines))
	s.time = 208.001
	hud.update(s, 0.016)
	var missed := hud.goals.lines[0]
	s.merge({"time": 208.0004, "finished": true}, true)
	hud.update(s, 0.016)
	t.check(missed == "Gold 3:28.000 missed" and hud.goals.lines[0] == "Gold 3:28.000 won", "past its time the medal is struck through; finished inside it (to the millisecond shown) it is ticked")
	s = Fx.hud_drive()
	s.medal = {"medal": "author", "time": 195.45, "all": true}
	hud.update(s, 0.016)
	t.check(hud.goals.lines[0] == "Author 3:15.450 won" and not bool(hud.goals.rows[0].on), "with every medal the author's stays, ticked")
	s.score = {"total": 9500, "mult": 1, "live": {"kind": "drift", "time": 1.8, "points": 1240}}
	hud.update(s, 0.016)
	var lost := hud.goals.lines[2]
	s.score.mult = 2
	hud.update(s, 0.016)
	t.check(lost == "Score 9,500 x1" and hud.goals.lines[2] == "Score 9,500 x2" and hud.goals.live.kind == "drift", "a lost combo says x1 until the next one; the drift going on is under the table")
	s.long = {"last": null, "best": 72.5}
	s.tyres = {"name": "Medium", "grip": 0.812}
	hud.update(s, 0.016)
	t.check(hud.goals.lines.slice(0, 3) == PackedStringArray(["Last lap —", "Best lap 1:12.500", "Medium tyres 81 %"]) and hud.goals.rows[2].tone == UiStyle.BAD, "an endurance race: the last and the best lap, and the tyres, red once they are worn")
	for k in 2:
		hud.score_pops(Fx.pops())
	var most := hud.goals.pops.size()
	var newest := String(hud.goals.pops.back().aside)
	for k in 50:
		hud.update(s, 0.05)
	t.check(most == RaceGoals.POP_MAX and newest == "combo lost" and hud.goals.pops.is_empty(), "at most %d popups, the newest last, gone after %.1f s" % [RaceGoals.POP_MAX, RaceGoals.POP_TIME])
	(hh[0] as Control).free()


func _tower(t) -> void:
	t.section("the standings")
	var hh := _hud(t)
	var hud: RaceHud = hh[1]
	var tower := hud.tower
	var s := Fx.hud_grid()
	hud.update(s, 0.016)
	t.check(tower.place == 3 and tower.lines == PackedStringArray(["1 BRA Leader", "2 VAN +2.56", "3 YOU +3.41", "4 PAR +4.65", "5 REY +15.9", "6 ACH OUT"]) and bool(tower.rows[2].me),
		"P3, every car with its gap to the leader, the one that gave up OUT: %s" % _join(tower.lines))
	var flag := Fx.hud_grid()
	for k in 5:
		flag.field.rows[k].merge({"finished": true, "down": maxi(0, k - 2)}, true)
	hud.update(flag, 0.016)
	t.check(TimingTower.gap_text(0.004) == "+0.00" and TimingTower.gap_text(9.994) == "+9.99" and TimingTower.gap_text(12.34) == "+12.3" and
		tower.lines == PackedStringArray(["1 BRA Leader", "2 VAN +2.56", "3 YOU +3.41", "4 PAR +1 lap", "5 REY +2 laps", "6 ACH OUT"]),
		"gaps to the leader: +0.00, +9.99, +12.3 from ten seconds; under the flag of a long race the laps short: %s" % _join(tower.lines))
	var pen := Fx.hud_grid()
	pen.field.rows[1].pen = 2.35
	pen.field.rows[2].pen = 12.0
	hud.update(pen, 0.016)
	t.check(tower.lines[1] == "2 VAN +2.56 (+2.4)" and tower.lines[2] == "3 YOU +3.41 (+12.0)" and tower.lines[0] == "1 BRA Leader", "(v8.2) the seconds for being off the road stand before the gap: %s" % _join(tower.lines))
	hud.update(s, 0.016)
	# you pass VAN: the rows swap by sliding, a green arrow on yours and a red one on VAN's
	var rows: Array = (s.field.rows as Array).duplicate(true)
	var mine: Dictionary = rows[2]
	rows[2] = rows[1]
	rows[1] = mine
	rows[1].gap = 2.56
	rows[2].gap = 2.96
	s.field = {"pos": 2, "of": 6, "rows": rows, "ahead": {"code": "BRA", "gap": 2.56}, "behind": {"code": "VAN", "gap": 0.4}}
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
	t.check(mid and marked and there and arrows.is_empty() and tower.lines[1] == "2 YOU +2.56" and tower.lines[2] == "3 VAN +2.96",
		"a pass: the two rows slide to their new places, with a green and a red arrow for %.1f s" % TimingTower.ARROW_TIME)
	hud.update(Fx.hud_grid(), 0.016)
	var again := (tower.get("_arrow") as Dictionary).size()
	hud.new_race()
	hud.update(Fx.hud_grid(), 0.016)
	t.check(again == 2 and (tower.get("_arrow") as Dictionary).is_empty() and tower.lines.size() == 6, "a restart puts everybody back on the grid without arrows")
	s.field = {"pos": 1, "of": 2, "rows": rows.slice(1, 3), "ahead": {}, "behind": {"code": "VAN", "gap": 0.4}}
	hud.update(s, 0.016)
	t.check(tower.place == 1 and tower.lines.size() == 2 and hud.clock.lines[1] == "behind VAN 0.40", "leading: only the car behind")
	hud.show_hud(false)
	hud.show_hud(true)
	hud.update(Fx.hud_drive(), 0.016)
	t.check(tower.rows.is_empty() and tower.place == 0, "the next time trial has none")
	(hh[0] as Control).free()


func _minimap(t) -> void:
	t.section("the map and the sector times")
	var hh := _hud(t)
	var hud: RaceHud = hh[1]
	var oval := Tracks.build("rookie-oval")
	hud.set_minimap(oval)
	var s := Fx.hud_drive()
	hud.update(s, 0.016)
	var off := not hud.minimap.visible
	s.minimap = Fx.map_state(oval)
	hud.update(s, 0.016)
	t.check(off and hud.minimap.visible and hud.minimap.lines == PackedStringArray(["S1 24.512 best", "S2 20.000 now", "S3 — next"]),
		"a new sector record, the sector being driven with the record in grey, the one to come: %s" % _join(hud.minimap.lines))
	(hh[0] as Control).free()


func _start_card(t) -> void:
	t.section("the card before the start")
	var hh := _hud(t)
	var hud: RaceHud = hh[1]
	hud.show_start({"number": "10", "text": "Night Highway · Time trial · Racer", "keys": [{"keys": ["Space"], "pad": ["PadA"], "text": "Drift"}, {"keys": ["KeyG"], "pad": [], "text": "Ghost"},
		{"keys": ["Escape"], "pad": ["PadStart"], "text": "Pause"}]})
	var keys := hud.start_card.texts()
	hud.start_card.show_pad(true)
	var pad := hud.start_card.texts()
	t.check(hud.start_card.visible and hud.start_card.stamp.text == "Night Highway · Time trial · Racer" and keys == PackedStringArray(["Space Drift", "G Ghost", "Esc Pause"]) and
		pad == PackedStringArray(["A Drift", "Menu Pause"]), "the track, the kind of race, the car and the keys (%s); with the gamepad its buttons (%s)" % [_join(keys), _join(pad)])
	var s := Fx.hud_drive()
	for k in 40:
		hud.update(s, 0.5)
	var stays := hud.start_card.visible
	hud.countdown("GO!")
	for k in 12:
		hud.update(s, 0.5)
	t.check(stays and not hud.start_card.visible, "it stays until GO! and goes a moment later")
	(hh[0] as Control).free()


# ================================================================= the pause

func _pause(t) -> void:
	t.section("the pause")
	var rr := _race(t)
	var race: RaceMenu = rr[1]
	var sent: Array = rr[2]
	var cover := []
	race.covered.connect(func(on: bool) -> void: cover.append(on))
	race.open_pause(Fx.pause())
	var p := race.pause
	t.check(race.page() == p and race.busy and not race.finished and p.picked == "resume" and p.hint_l.text == "Go on where you stopped." and cover == [true] and race.bar.visible,
		"Esc: Resume is lit, a line under the list says what it does; the race display makes room")
	_keys(race, ["ArrowDown"])
	_keys(race, ["ArrowDown"])
	_keys(race, ["ArrowUp"])
	var hint := p.hint_l.text
	_keys(race, ["Enter"])
	t.check(p.picked == "restart" and sent == ["restart"] and hint.contains("14 laps"), "down, down, up and Enter: Restart (\"%s\")" % hint)
	var what := race.page().prompts().map(func(d: Dictionary) -> String: return d.text)
	t.check(what == ["Move", "Restart", "Resume"], "the keys along the bottom: %s" % _join(what))
	sent.clear()
	_keys(race, ["KeyR"])
	_keys(race, ["Escape"])
	_keys(race, ["PadB"], true)
	_keys(race, ["PadStart"], true)
	_keys(race, ["PadBack"], true)
	t.check(sent == ["restart", "resume", "resume", "resume", "restart"], "R starts again, Esc, B and Menu go on, View starts again: %s" % _join(sent))
	sent.clear()
	_keys(race, ["NavDown"], true)
	_keys(race, ["NavDown"], true)
	_keys(race, ["NavDown"], true)
	_keys(race, ["PadA"], true)
	t.check(p.picked == "menu" and sent == ["menu"], "with the d-pad down to Quit to the menu, A")
	sent.clear()
	_settle(p)
	_click(p.list, Vector2(60.0, PausePage.ROW_H * 2.5))
	t.check(sent == ["respawn"], "one click on a row does it: Last checkpoint")
	# the settings from here
	sent.clear()
	_keys(race, ["KeyO"])
	var in_settings: bool = race.page() == race.settings and sent.is_empty()
	_keys(race, ["Escape"])
	var back: bool = race.page() == p
	_keys(race, ["KeyH"])
	t.check(in_settings and back and race.page() == race.settings and race.settings.part == "controls" and not p.visible, "O opens the settings, Esc comes back to the pause, H opens the settings at the keys")
	race.settings.part = "display"
	_keys(race, ["KeyO"])
	p.list.at = p.index_of("settings")
	_keys(race, ["Enter"])
	t.check(race.page() == race.settings and sent.is_empty() and not race.settings.list.rows.is_empty(), "Settings in the list opens them too")
	race.close()
	t.check(race.page() == null and not race.busy and not race.bar.visible and cover.back() == false, "closed: the race display comes back")
	var st := Fx.pause()
	st.pick = "restart"
	race.open_pause(st)
	t.check(p.picked == "restart", "a long race's R opens it with Restart lit")
	(rr[0] as Control).free()


## (v7.2.0) Real key `k` goes down or up.
func _hold(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## `n` frames of 0.05 s without a new press.
func _wait_frames(race: RaceMenu, n: int) -> void:
	var inp := Fx.FakeInput.new()
	for i in n:
		race.advance(0.05)
		race.handle_keys(inp, 0.05)


func _held_keys(t) -> void:
	t.section("a key held since the race (v7.2.0)")
	var rr := _race(t)
	var race: RaceMenu = rr[1]
	var p := race.pause
	var rests := true
	for k: Key in [KEY_UP, KEY_S]: # (accelerating, braking)
		_hold(k, true)
		race.open_pause(Fx.pause())
		_settle(p)
		_wait_frames(race, 30)
		rests = rests and p.picked == "resume"
		_hold(k, false)
		race.close()
	race.open_pause(Fx.pause())
	_settle(p)
	_wait_frames(race, 1)
	_hold(KEY_DOWN, true)
	_keys(race, ["ArrowDown"])
	var once := p.picked
	_wait_frames(race, 40)
	var last := p.picked
	_keys(race, ["ArrowDown"])
	t.check(rests and once == "restart" and last == "menu" and p.picked == "resume",
		"the accelerator or the brake still down moves nothing in the pause; an arrow pressed there and held goes to the last row and stays, only a new press starts at the top again")
	_hold(KEY_DOWN, false)
	race.close()
	# the finish: ↑ and → are still down when the results come
	_hold(KEY_UP, true)
	_hold(KEY_RIGHT, true)
	race.open_results(Fx.results(), 1.0)
	_wait_frames(race, 24)
	_settle(race.results)
	var lit: Control = race.results.at
	_wait_frames(race, 30)
	_hold(KEY_RIGHT, false)
	_wait_frames(race, 30)
	t.check(race.page() == race.results and lit is UiSlab and (lit as UiSlab).kind == "main" and race.results.at == lit, "nor in the results: the next step stays lit")
	_hold(KEY_UP, false)
	race.close()
	# the stick you steer with
	var pads := MenuInput.new()
	race.input = pads
	var seen := []
	for step: Array in [[true, 0.0], [true, 0.5], [true, 0.7], [true, 9.0], [false, 9.1], [true, 9.2], [true, 9.7]]:
		if step[1] == 0.7:
			race.open_pause(Fx.pause())
		pads._take({"NavLeft": true} if step[0] else {}, step[1])
		seen.append(pads.nav_dir())
	t.check(seen == ["left", "left", "", "", "", "left", "left"], "a stick held while the pause opens rests until it was let go: %s" % [seen])
	pads.free()
	(rr[0] as Control).free()


# ================================================================= the results: the words

func _words(t) -> void:
	t.section("the results in words")
	var s := Fx.results()
	var b := ResultsPage.headline(s)
	t.check(b.head == "3:41.967" and b.medal == "silver" and b.words == "Silver medal" and not b.has("tag"), "a time trial: the time in big, the medal under it")
	t.check(_say(s) == "6.917 s off your best, 3:35.050. 13.967 s to the gold medal.", _say(s))
	s = Fx.results_won()
	b = ResultsPage.headline(s)
	t.check(b.head == "You win" and b.time == "3:27.433" and b.words == "Gold medal" and b.tag == "New best", "a duel won: YOU WIN, then the time, the medal, NEW BEST")
	t.check(_say(s).replace("\u00a0", " ") == "You beat the Pro AI by 12.567 s. 7.617 s faster than your old best. 11.983 s to the author time. Lighthouse Bay is now open. Sector records: S1, S3.", _say(s))
	s.duel.by = INF
	t.check(_say(s).begins_with("You beat the Pro AI: it is still on its way."), "the AI hasn't finished: you still win")
	s.duel = {"won": false, "name": "your AI", "by": 0.5}
	t.check(ResultsPage.headline(s).head == "You lose" and _say(s).begins_with("Your AI was 0.500 s faster."), "lost to your own AI")
	s = Fx.results()
	s.medal = {"got": "", "bronze": 220.0}
	s.erase("best")
	s.record = {"prev": null}
	b = ResultsPage.headline(s)
	t.check(b.off and b.medal == "bronze" and b.words == "No medal" and _say(s) == "Your first time here with the Racer. Bronze takes 3:40.000, 1.967 s faster.", "no medal: an empty ring; %s" % _say(s))
	s = Fx.results_grid()
	b = ResultsPage.headline(s)
	t.check(b.head == "2nd" and b.aside == "of 6 · Pro grid" and b.time == "2:31.450" and b.words == "Author medal" and _say(s).ends_with("You have every medal here."), "a grid race: 2ND of 6 · Pro grid, the time and its medal")
	s = Fx.results_cup_race()
	t.check(_say(s).begins_with("Race 2 of 4 in the Dirt and Snow Cup: +8 points.") and bool(ResultsPage.sentences(s)[0].strong) and _say(s).contains("13.0 s of it for being off the road.") and ResultsPage.headline(s).pen == "+13.0" and _say(s).contains("Its ghost could not be saved."),
		"a race of a cup says its points first; the seconds off the road, and a ghost that wasn't saved")
	var rows := _table(s, "result")
	t.check(rows[2].chip.text == "+13.0" and rows[2].chip.back == UiStyle.BAD and rows[4].chip.text == "+0.7" and not rows[1].has("chip") and not rows[3].has("chip"),
		"(v8.2) the result's rows show them too, in red")
	s.penalty = 0.0
	t.check(not _say(s).contains("off the road") and not ResultsPage.headline(s).has("pen"), "none: nothing said")
	s = Fx.results_endurance()
	b = ResultsPage.headline(s)
	t.check(b.head == "9th" and b.words == "20 laps" and not b.has("medal"), "an endurance race: the place and the laps")
	t.check(_say(s).contains("There are no medals in an endurance race") and not _say(Fx.results_grid()).contains("endurance"), "and why there is no medal (%s)" % _say(s))
	s = Fx.results_watch()
	t.check(ResultsPage.headline(s).head == "3:39.400" and _say(s) == "Your best with the Racer is 3:35.050: you are 4.350 s faster.", "watching the AI: %s" % _say(s))
	s.time = 200.0
	t.check(_say(s).ends_with("the AI was 15.050 s faster."), "or it was faster")
	for k in 4:
		s = Fx.results_trophy(k + 1)
		b = ResultsPage.headline(s)
		t.check(b.head == Field.place_name(k + 1) and b.words == ["Champion", "silver trophy", "bronze trophy", "No trophy this time"][k] and b.trophy == ["gold", "silver", "bronze", ""][k], "a cup's end in place %d: %s. %s" % [k + 1, b.words, _say(s)])


# ================================================================= the results: the tables

func _tables(t) -> void:
	t.section("the results' tables")
	var ids := func(s: Dictionary) -> Array: return ResultsPage.tables(s).map(func(d: Dictionary) -> String: return "%s (%s)" % [d.text, d.id])
	t.check(ids.call(Fx.results()) == ["Earned (earned)", "Score (score)", "Laps (laps)"] and ids.call(Fx.results_grid()) == ["Result (result)", "Earned (earned)", "Score (score)", "Laps (laps)"] and
		ids.call(Fx.results_trophy()) == ["Standings (standings)", "Last race (result)", "Earned (earned)"] and ids.call(Fx.results_watch()) == ["Laps (laps)"], "which ones, the first one shows at once")
	# the score
	var rows := _table(Fx.results(), "score")
	t.check(rows.map(func(r: Dictionary) -> String: return ("%s %s" % [r.text, r.get("value", "")])) == ["Driving style Points", "Clean checkpoints +40,000", "Clean laps +2,000", "Walls −560", "Respawns −500", "Score 40,940", "Your best 66,000", "Nitro earned 2.5 tanks"] and
		bool(rows[5].on) and rows[3].tone == UiStyle.BAD, "the points, kind by kind; the total in yellow; your best; the nitro they were worth")
	rows = _table(Fx.results_won(), "score")
	t.check(_row(rows, "Best before").value == "66,000" and String(_row(rows, "Score").aside) == "your best here" and _row(rows, "Nitro earned").value == "1.0 tank" and String(_row(rows, "Nitro earned").aside).begins_with("0.6 lost"), "a new best score says so; one tank, of which 0.6 found no room")
	# the laps
	rows = _table(Fx.results(), "laps")
	t.check(rows.size() == 4 and rows[2].cols == ["24.500", "24.617", "24.000"] and rows[3].tone == UiStyle.GOOD and not rows[2].has("tone") and rows[3].value == "1:13.033", "the laps with their sectors, the fastest one green")
	rows = _table(Fx.results_endurance(), "laps")
	var ts := rows.slice(1).map(func(r: Dictionary) -> String: return r.value)
	var sorted := ts.duplicate()
	sorted.sort()
	t.check(rows[0].text == "Fastest" and rows.size() == ResultsPage.MOST_LAPS + 1 and ts == sorted and rows[1].text == "Lap 1" and rows[1].value == "1:15.000", "of twenty laps the ten fastest, fastest first")
	var s := Fx.results()
	s.merge({"laps": [66.35], "sectors": [PackedFloat64Array([24.467, 22.717, 19.167])], "sector_records": [1], "sector_was": [19.616, 24.0, null]}, true)
	rows = _table(s, "laps")
	t.check(ResultsPage.tables(s).back().text == "Sectors" and rows[1].aside == "4.851 s off the fastest" and rows[2].aside == "the fastest here" and rows[2].tone == UiStyle.GOOD and not rows[3].has("aside"), "a race without laps: its three sectors against the fastest here")
	s.sectors = []
	t.check(_table(s, "laps").is_empty(), "and no table when there are no times")
	# the order across the line
	rows = _table(Fx.results_grid(), "result")
	t.check(rows.map(func(r: Dictionary) -> String: return ("%s %s %s" % [r.get("tag", ""), r.text, r.value]).strip_edges()) == ["Pro grid Gap", "1 Ada Brandt 2:30.200", "2 You +1.560", "3 Rico Vance +3.740", "4 Juno Park On track", "5 Sol Reyes On track", "6 Mila Achterberg Out"] and
		bool(rows[2].on) and bool(rows[4].dim), "the winner's time, then the gaps; who still races and who is out")
	rows = _table(Fx.results_endurance(), "result")
	t.check(rows.size() == 11 and rows[8].value == "+2 laps" and rows[9].text == "You", "ten cars; two laps down in an endurance race")
	# a cup's standings
	rows = _table(Fx.results_trophy(2), "standings")
	t.check(rows[0].text == "Dirt and Snow Cup" and rows[0].cols == ["R1", "R2", "R3", "R4"] and rows[2].cols == ["2nd", "2nd", "5th", "Out"] and rows[2].value == "28" and bool(rows[2].on) and String(rows[2].tip).begins_with("Canyon Run: 2nd, Forest Rally: 2nd"), "a cup's end: every race's place and the points")


func _money(t) -> void:
	t.section("what a race paid")
	t.check(UiFormat.money(12345) == "$12,345" and UiFormat.money(0) == "$0" and UiFormat.money(-50) == "−$50", "money: $12,345, $0, −$50")
	var s := Fx.results_won()
	var rows := _table(s, "earned")
	var want := 0
	for id: String in ["silver", "gold", "ai-rookie", "ai-amateur", "ai-pro"]:
		want += int(Economy.reward("night-highway", id).money)
	var ai := 0
	for id: String in ["ai-rookie", "ai-amateur", "ai-pro"]:
		ai += int(Economy.reward("night-highway", id).money)
	var total := int(s.payout.money)
	t.check(_row(rows, "Silver medal").dot == "silver" and _row(rows, "Gold medal").value == "+" + UiFormat.money(int(Economy.reward("night-highway", "gold").money)) and _row(rows, "Beat the Pro AI").value == "+" + UiFormat.money(ai) and
		_row(rows, "Beat the Rookie AI").is_empty() and _row(rows, "Bronze medal").is_empty(), "the medals one by one; beating the Pro AI in one row, with the easier ones it includes")
	t.check(_row(rows, "4.321 s under author").value == "+$4,321" and _row(rows, "Score 73,120").value == "+$731" and total == want + 4321 + 731 and _row(rows, "Earned").value == "+" + UiFormat.money(total) and bool(_row(rows, "Earned").on),
		"the time under the author's, the score, and all of it: %s" % _row(rows, "Earned").value)
	var top := _row(rows, "Top 10")
	t.check(top.cols == ["+61"] and top.value == "" and top.aside == "laps 1st, 4th, S1 2nd" and String(top.tip) == "Top 10 laps: 1st, 4th\nTop 10 S1: 2nd", "the top 10s together: %s, 61 points" % top.aside)
	(s.payout.items as Array).append({"id": "top-s2", "kind": "top", "money": 0, "points": 25, "places": [1, 5, 6], "label": "Top 10 S2: 1st, 5th, 6th"})
	t.check(_row(_table(s, "earned"), "Top 10").aside == "6 times, best 1st", "too many of them for the row: how many, and the best")
	t.check(_row(rows, "You have").value == "$24,350" and _row(rows, "You have").cols == ["862"], "and what you have now")
	t.check(ResultsPage.earned_foot(s.payout) == "Paid before: Bronze medal.", "what an earlier race already paid")
	rows = _table(Fx.results_grid(), "earned")
	t.check(not _row(rows, "2nd place").is_empty() and _row(rows, "6th place").is_empty() and _row(rows, "3rd place").is_empty(), "a grid race: 2nd place, with the places under it in one row")
	var both := _table(Fx.results_trophy(), "earned")
	t.check(both[0].text == "Race and cup" and rows[0].text == "This race", "at a cup's end the last race and the cup together")
	# nothing earned: why
	var p := {"items": [], "money": 0, "points": 0, "repeat": ["bronze", "silver"], "medal": "silver", "level": "", "won": false}
	t.check(ResultsPage.earned_foot(p) == "Nothing new: Bronze medal, Silver medal paid before. A better medal or a harder AI pays more.", ResultsPage.earned_foot(p))
	p = {"items": [], "money": 0, "points": 0, "repeat": [], "medal": "", "level": "elite", "won": false}
	t.check(ResultsPage.earned_foot(p) == "No medal and no win: beat the bronze time or the Elite AI to earn money.", ResultsPage.earned_foot(p))
	p.level = ""
	t.check(ResultsPage.earned_foot(p) == "No medal: beat the bronze time (or an AI) to earn money.", ResultsPage.earned_foot(p))
	p.field = "pro"
	t.check(ResultsPage.earned_foot(p) == "No medal and last place: beat the bronze time or one AI driver to earn money.", ResultsPage.earned_foot(p))
	p = {"items": [], "money": 0, "points": 0, "repeat": []}
	t.check(ResultsPage.earned_foot(p) == "This cup paid nothing: the first four are paid.", ResultsPage.earned_foot(p))
	rows = ResultsPage.earned_rows(p)
	t.check(rows.size() == 3 and rows[1].value == "$0", "and the table says $0")


# ================================================================= the results: keys, pad, mouse

func _results(t) -> void:
	t.section("the results: keys, gamepad and mouse")
	var rr := _race(t)
	var race: RaceMenu = rr[1]
	var sent: Array = rr[2]
	var res := race.results
	race.open_results(Fx.results(), 1.0)
	var waiting: bool = race.busy and race.finished and race.page() == null
	_keys(race, ["Space"])
	_keys(race, ["PadA"], true)
	var still: bool = race.page() == null
	race.advance(0.6)
	race.advance(0.6)
	t.check(waiting and still and race.page() == res, "they come a second after the finish; the handbrake (Space, A) doesn't hurry them")
	race.close()
	race.open_results(Fx.results(), 1.0)
	_keys(race, ["Enter"])
	t.check(race.page() == res and res.shown == "earned" and sent.is_empty(), "Enter shows them at once")
	_keys(race, ["Space"])
	_keys(race, ["PadA"], true)
	var guarded := sent.is_empty()
	res._process(1.0)
	_keys(race, ["Space"])
	t.check(guarded and sent == ["next"], "Space and A press nothing at first (the handbrake), then the yellow button")
	sent.clear()
	for codes: Array in [["Enter"], ["KeyN"], ["KeyR"], ["KeyU"], ["Escape"], ["Backspace"]]:
		_keys(race, codes)
	t.check(sent == ["next", "next", "retry", "garage", "menu", "menu"], "Enter and N next track, R retry, U garage, Esc menu: %s" % _join(sent))
	sent.clear()
	for codes: Array in [["PadA"], ["PadX"], ["PadBack"], ["PadY"], ["PadB"]]:
		_keys(race, codes, true)
	t.check(sent == ["next", "next", "retry", "garage", "menu"], "the gamepad: A and X, View, Y, B: %s" % _join(sent))
	sent.clear()
	_keys(race, ["Tab"])
	var two := res.shown
	_keys(race, ["KeyE"])
	var three := res.shown
	_keys(race, ["PadRB"], true)
	var one := res.shown
	_keys(race, ["Shift+Tab"])
	t.check(two == "score" and three == "laps" and one == "earned" and res.shown == "laps" and sent.is_empty(), "Tab, E and RB show the next table, Shift+Tab the one before")
	_keys(race, ["ArrowRight"])
	_keys(race, ["ArrowRight"])
	var lit := (res.at as UiSlab).text
	_keys(race, ["Enter"])
	t.check(lit == "Garage" and sent == ["garage"], "right, right and Enter: Garage")
	_keys(race, ["ArrowUp"])
	var on_tabs: bool = res.at == res.tabs
	_keys(race, ["ArrowLeft"])
	_keys(race, ["ArrowDown"])
	t.check(on_tabs and res.shown == "score" and res.at is UiSlab, "up goes to the tables' tabs, left the one before, down back to the buttons")
	sent.clear()
	(res.buttons.retry as UiSlab).pressed.emit()
	_settle(res)
	_click(res.tabs, res.tabs.item_rect(0).get_center())
	t.check(sent == ["retry"] and res.shown == "earned", "a click on a button, a click on a tab")
	# more times come in: what is lit stays
	race.open_results(Fx.results_grid())
	var first := res.shown
	_keys(race, ["Tab"])
	_keys(race, ["ArrowRight"])
	var s := Fx.results_grid()
	s.field.rows = Fx.field_rows(6, 2)
	race.update_results(s)
	t.check(first == "result" and res.shown == "earned" and (res.at as UiSlab).text == "Retry" and _table(res.state, "result")[4].value == "+6.540", "while the others finish the table and the button stay as they are")
	# the same page again after a cup's last race: the trophy
	race.open_results(Fx.results_trophy())
	t.check(race.page() == res and res.shown == "standings" and (res.at as UiSlab).text == "Cups" and (res.at as UiSlab).focused and res.buttons.size() == 2, "the trophy page after the last race: Cups is lit")
	var words := res.texts()
	t.check(words.has("2nd") and words.has("silver trophy") and words.has("2 You  2nd 2nd 5th Out 28") and words.has("Menu"), "and says it all: %s" % _join(words))
	var what := res.prompts().map(func(d: Dictionary) -> String: return d.text)
	race.open_results(Fx.results_cup_race())
	var few := res.prompts().map(func(d: Dictionary) -> String: return d.text)
	t.check(what == ["Cups", "Move", "Next table", "Menu"] and few == ["Standings", "Move", "Next table"], "the keys along the bottom never say the same thing twice: %s; %s" % [_join(what), _join(few)])
	race.open_results(Fx.results_watch())
	t.check(not res.tabs.visible and res.table.visible, "one table alone has no tabs")
	(rr[0] as Control).free()


# ================================================================= in windows of every shape

func _fit(t) -> void:
	t.section("the race display, the pause, the results and the training in windows of every shape")
	var oval := Tracks.build("rookie-oval")
	for case: Array in SHAPES:
		var bad: PackedStringArray = []
		var hh := _hud(t, case[0])
		var hud: RaceHud = hh[1]
		hud.set_minimap(oval)
		for name: String in ["drive", "grid", "stress", "watch"]:
			var s: Dictionary = {"drive": Fx.hud_drive(), "grid": Fx.hud_grid(), "stress": Fx.hud_stress(), "watch": Fx.hud_drive()}[name]
			s.minimap = Fx.map_state(oval)
			if name == "watch":
				s.note = "AI was stuck: back to its last checkpoint"
			hud.show_hud(true)
			hud.show_watch(name == "watch", "What the AI thinks")
			hud.show_start({"number": "10", "text": "Dirt and Snow Cup, race 2 of 4 · Grand Marathon · Amateur grid · Le Mans Prototype", "keys": [
				{"keys": ["ArrowUp", "ArrowLeft", "ArrowDown", "ArrowRight"], "pad": ["PadRT", "PadLT", "PadNav"], "text": "Drive"}, {"keys": ["Space"], "pad": ["PadA"], "text": "Drift"},
				{"keys": ["ShiftLeft"], "pad": ["PadX"], "text": "Nitro"}, {"keys": ["KeyR"], "pad": ["PadBack"], "text": "Restart"}, {"keys": ["Enter"], "pad": ["PadB"], "text": "Last checkpoint"},
				{"keys": ["KeyG"], "pad": ["PadY"], "text": "Ghost"}, {"keys": ["KeyV"], "pad": ["PadLB"], "text": "Camera"}, {"keys": ["Escape"], "pad": ["PadStart"], "text": "Pause"}]})
			hud.update(s, 0.016)
			hud.score_pops(Fx.pops())
			hud.split("LAP 12", 700.123, 12.345)
			_settle(hh[0])
			var w := Fx.hud_fits(hud)
			if w != "":
				bad.append("%s: %s" % [name, w])
		(hh[0] as Control).free()
		var rr := _race(t, case[0])
		var race: RaceMenu = rr[1]
		var room := Rect2(Vector2.ZERO, (case[0] as Vector2) - Vector2(0, UiStyle.BOTTOM_H))
		race.open_pause(Fx.pause())
		for id: String in ["resume", "restart"]:
			race.pause.list.at = race.pause.index_of(id)
			race.pause._show_hint()
			_settle(rr[0])
			var w := Fx.pause_fits(race.pause, room)
			if w != "":
				bad.append("pause: %s" % w)
		race.open_settings("display")
		for id: String in ["display", "sound", "controls", "game", "about"]:
			race.settings.show_part(id)
			_settle(rr[0])
			var w := Fx.apart(room, [race.settings.list, race.settings.panel])
			if w != "":
				bad.append("settings %s: %s" % [id, w])
		var states := {"trial": Fx.results(), "won": Fx.results_won(), "grid": Fx.results_grid(), "a cup's race": Fx.results_cup_race(), "endurance": Fx.results_endurance(), "champion": Fx.results_trophy(1),
			"no trophy": Fx.results_trophy(4), "stress": Fx.results_stress(), "watch": Fx.results_watch()}
		for name: String in states:
			race.open_results(states[name])
			var res := race.results
			for d: Dictionary in ResultsPage.tables(states[name]):
				res.show_table(d.id)
				_settle(rr[0])
				var w := Fx.results_fit(res, room)
				if w != "":
					bad.append("%s, %s: %s" % [name, d.id, w])
		var training := TrainRunPage.new()
		race.open_page(training)
		for state: String in ["first", "usual", "above", "most", "max"]:
			Fx.training(training, state)
			_settle(rr[0])
			var w := Fx.training_fits(training, room)
			if w != "":
				bad.append("training, %s: %s" % [state, w])
		t.check(bad.is_empty(), "%dx%d (%s): every part inside and apart%s" % [case[0].x, case[0].y, case[1], "" if bad.is_empty() else ": " + "; ".join(bad)])
		(rr[0] as Control).free()
