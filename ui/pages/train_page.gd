class_name TrainPage
extends UiPage
## train_page.gd (v7.2.0): how the picked car's AI trains next: the step between the AI lab and the training
## itself (modes/train_mode.gd, ui/pages/train_run_page.gd).
## - Left: what will happen, on which tracks, what to know about it, and the yellow START TRAINING. The
##   highlight begins on it, so Enter starts with everything as it is.
## - Right: the settings, in four parts (Tab, X on the pad, goes to the next). Basics: what it starts with, what a
##   wall does and the driving style. Advanced: how many cars, the laps, how much changes from round to round,
##   the size of the brain, and (v7.6.0) the finer breeding numbers, stopping by itself, cooling and variety.
##   Scoring (v7.6.0): what a car earns and what walls and (v8.2) being off the road cost, exactly. Rules (v7.6.0): when a car is
##   taken out of a round. Under them BACK TO USUAL puts every setting back. The numbers are sliders
##   (ui/kit/num_slider.gd) with a mark at the usual value; the panel scrolls where they don't all fit.
## - Bottom: every track, several can be ticked: each car drives them all, one after the other.
## An AI opens the page the way it trained last: its tracks and its settings. A car without one: the track
## picked on the menu and the usual settings. What you change here stays until that AI has learned more.
## The settings' names, usual values and ranges are ai/trainer.gd's (DEFAULT_TRAINING, RANGES, STYLES: the tests
## check they agree; this page is also shown without the AI scripts).

const PANEL_W := 500.0
const LEFT_W := 640.0
const STRIP_H := 206.0
const USUAL := {"walls": "ride", "population": 80, "laps": 1, "mutation": 0.1, "hidden": [12],
	# (v7.6.0) the trainer's own names from here on
	"score_distance": 1000.0, "score_gates": 200.0, "score_finish": 500.0, "score_speed": 50.0, "off_cost": 1.0, "wall_second": 4.0, "wall_hit": 0.2,
	"stall_time": 3.0, "backwards": 20.0, "min_pace": 8.0, "gate_slack": 10.0, "time_slack": 20.0, "finish_cutoff": 1.25,
	"mutation_size": 0.5, "elite_share": 0.05, "fresh_share": 0.03, "crossover": 0.7, "stop_after": 0.0, "stop_stale": 0.0,
	"cooling": false, "variety": false}
## (v7.6.0) The driving styles: the scoring each sets (Trainer.STYLES).
const STYLES := {
	"safe": {"score_distance": 1000.0, "score_gates": 200.0, "score_finish": 400.0, "score_speed": 50.0, "off_cost": 2.0, "wall_second": 8.0, "wall_hit": 0.4},
	"balanced": {"score_distance": 1000.0, "score_gates": 200.0, "score_finish": 500.0, "score_speed": 50.0, "off_cost": 1.0, "wall_second": 4.0, "wall_hit": 0.2},
	"fast": {"score_distance": 1000.0, "score_gates": 200.0, "score_finish": 700.0, "score_speed": 50.0, "off_cost": 0.5, "wall_second": 2.0, "wall_hit": 0.1},
}
## (v7.6.0) Every slider: key -> [part, caption, least, most, step (Trainer.RANGES), how its value reads, what it does].
const SLIDERS := {
	"mutation_size": ["advanced", "How far a change goes", 0.05, 2.0, 0.05, "x", "How far a weight that changes moves. Bigger finds new ways, smaller polishes."],
	"elite_share": ["advanced", "Best kept as they are", 0.01, 0.3, 0.01, "pct", "The share of the best cars that go on to the next round unchanged."],
	"fresh_share": ["advanced", "New random cars", 0.0, 0.2, 0.01, "pct0", "The share of brand-new random cars each round, to keep new ideas coming."],
	"crossover": ["advanced", "Two parents mixed", 0.0, 1.0, 0.05, "pct", "How often a new car mixes two good ones instead of copying one."],
	"stop_after": ["advanced", "Stop after", 0.0, 1000.0, 10.0, "rounds", "It pauses by itself after this many rounds and keeps the best."],
	"stop_stale": ["advanced", "Stop with no new best for", 0.0, 200.0, 5.0, "rounds", "It pauses by itself when no new best came for this many rounds."],
	"score_distance": ["scoring", "Getting far", 0.0, 2000.0, 50.0, "pts", "Points for the whole race distance, a share for part of it."],
	"score_gates": ["scoring", "Checkpoints", 0.0, 1000.0, 25.0, "pts", "Points for all checkpoints, a share for each one taken."],
	"score_finish": ["scoring", "Finishing quickly", 0.0, 1500.0, 25.0, "pts", "The bonus for finishing at 180 km/h on average, up to half as much again when quicker. Walls cost from it."],
	"score_speed": ["scoring", "Speed, not finished", 0.0, 200.0, 5.0, "pts", "A small bonus for the average speed of a car that doesn't finish."],
	"wall_second": ["scoring", "Each second on a wall", 0.0, 20.0, 0.5, "s", "Seconds off the finishing time for each second against a wall."],
	"wall_hit": ["scoring", "Each m/s a wall takes", 0.0, 1.0, 0.05, "s2", "Seconds off for each m/s of speed a wall takes: a hard hit costs more than a brush."],
	"off_cost": ["scoring", "Each second off the road", 0.0, 5.0, 0.1, "s", "Seconds on the clock for each second off the road, where there is open land beside it. In a race it is one."],
	"stall_time": ["rules", "Stuck for", 1.0, 10.0, 0.5, "s", "A car that gets no further for this long is out."],
	"backwards": ["rules", "Wrong way for", 5.0, 100.0, 5.0, "m", "A car this far behind its furthest point is out."],
	"min_pace": ["rules", "Slowest pace", 2.0, 30.0, 1.0, "kmh", "A car slower than this from checkpoint to checkpoint is out."],
	"gate_slack": ["rules", "Extra time each checkpoint", 2.0, 40.0, 1.0, "plus", "Seconds it gets on top of the slowest pace to reach the next checkpoint."],
	"time_slack": ["rules", "Extra time for the race", 5.0, 120.0, 5.0, "plus", "Seconds on top of the slowest pace for the whole race."],
	"finish_cutoff": ["rules", "Time after the winner", 1.05, 3.0, 0.05, "pct", "Once one finishes, the others have this share of its time (and 5 s) to do so too."],
}
const CROWDS := [[20, "quick rounds"], [40, "quicker"], [80, "normal"], [160, "slower"], [400, "slow rounds"]]
const LAPS := [[1, "normal"], [2, "a flying lap"], [3, "two of them"]]
const CHANGES := [[0.03, "tiny"], [0.05, "small"], [0.1, "normal"], [0.2, "big"], [0.4, "huge"]]
const BRAINS := [[[8], "small"], [[12], "normal"], [[16], "big"], [[16, 8], "two layers"], [[24, 12], "two layers"]]

## What is picked: {fresh, walls, population, laps, mutation, hidden} and (v7.6.0) every key of SLIDERS,
## cooling and variety, and for which AI (kept while the game runs).
static var picks := {}
static var _for := ""

var photo: TextureRect
var stamp: UiStamp
var name_l: Label
var text_l: Label
var tracks_l: Label
var notes_l: Label
var start_btn: UiSlab
var panel: PanelContainer
var part_c: UiChoice
var basics: VBoxContainer
var advanced: VBoxContainer
var from_c: UiChoice
var walls_c: UiChoice
var crowd_c: UiChoice
var laps_c: UiChoice
var change_c: UiChoice
var brain_c: UiChoice
var style_c: UiChoice
var scoring: VBoxContainer
var rules_box: VBoxContainer
var scroll: ScrollContainer
var parts: VBoxContainer
var cool_c: UiChoice
var variety_c: UiChoice
var usual_btn: UiSlab
var more_l: Label             # where the panel scrolls: is there more below or above
var sliders := {}            # key -> UiNumSlider
var band: PanelContainer
var strip: UiTickTiles
var count_l: Label
var count_note_l: Label


func _init() -> void:
	super()
	name = "TrainPage"
	tab = "ai"
	covers_world = true
	photo = TextureRect.new()
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.set_anchors_preset(Control.PRESET_FULL_RECT)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(photo)
	var scrim := UiStyle.shade(0.94, 0.84, 0.5)
	(((scrim.texture as GradientTexture2D).gradient) as Gradient).set_color(2, Color(UiStyle.BG_0, 0.5))
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(scrim)
	var col := UiStyle.vbox(0)
	UiStyle.place(col, [0, 0, 0, 0], [UiStyle.EDGE, 28, UiStyle.EDGE + LEFT_W, 0])
	add_child(col)
	stamp = UiStamp.make("AI", "", UiStyle.TEXT)
	col.add_child(stamp)
	col.add_child(UiStyle.gap(0, 12))
	name_l = UiStyle.label("", "display_bold", UiStyle.T_TITLE)
	col.add_child(name_l)
	col.add_child(UiStyle.gap(0, 8))
	text_l = body_text(LEFT_W - 40.0)
	text_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(text_l)
	col.add_child(UiStyle.gap(0, 10))
	tracks_l = body_text(LEFT_W - 40.0, UiStyle.T_BODY, UiStyle.TEXT)
	UiStyle.style_label(tracks_l, "text_semi", UiStyle.T_BODY, UiStyle.TEXT, 0.0, false, false, false, 24)
	tracks_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(tracks_l)
	col.add_child(UiStyle.gap(0, 10))
	notes_l = body_text(LEFT_W - 40.0, UiStyle.T_SMALL)
	notes_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(notes_l)
	col.add_child(UiStyle.gap(0, 18))
	var row := UiStyle.hbox(10)
	row.add_child(UiStyle.gap(0))
	start_btn = UiSlab.make("Start training", "main", ["Enter", "PadA"])
	start_btn.pressed.connect(go_on)
	row.add_child(start_btn)
	col.add_child(row)
	# the settings
	panel = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [16, 14, 16, 16]))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(panel, [1, 0, 1, 0], [-UiStyle.EDGE - PANEL_W, 14, -UiStyle.EDGE, 0])
	add_child(panel)
	var box := UiStyle.vbox(16)
	panel.add_child(box)
	part_c = UiChoice.make("", [{"id": "basics", "text": "Basics"}, {"id": "advanced", "text": "Advanced"}, {"id": "scoring", "text": "Scoring"},
		{"id": "rules", "text": "Rules"}], "basics")
	part_c.quiet = true
	part_c.stretch = true
	part_c.item_h = 38.0
	part_c.changed.connect(func(_v: Variant) -> void: _show_part())
	box.add_child(part_c)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = false
	box.add_child(scroll)
	parts = UiStyle.vbox(0)
	parts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(parts)
	basics = UiStyle.vbox(16)
	parts.add_child(basics)
	advanced = UiStyle.vbox(13)
	parts.add_child(advanced)
	scoring = UiStyle.vbox(6)
	parts.add_child(scoring)
	rules_box = UiStyle.vbox(6)
	parts.add_child(rules_box)
	from_c = _choice(basics, "Start with", [], "fresh")
	walls_c = _choice(basics, "A car that hits a wall", [{"id": "ride", "text": "Drives on", "sub": "but loses points"}, {"id": "crash", "text": "Is out", "sub": "learns clean lines"}], "walls")
	crowd_c = _choice(advanced, "Cars at once", _options(CROWDS), "population")
	crowd_c.note = "a bigger crowd finds the way sooner"
	laps_c = _choice(advanced, "Laps of a circuit", _options(LAPS), "laps")
	change_c = _choice(advanced, "How much changes", _options(CHANGES, func(v: Variant) -> String: return "%d %%" % roundi(float(v) * 100.0)), "mutation")
	change_c.note = "from round to round; big jumps find new ways"
	brain_c = _choice(advanced, "Brain cells", _options(BRAINS, cells_text), "hidden")
	style_c = _choice(basics, "Driving style", [{"id": "safe", "text": "Safe", "sub": "walls cost more"}, {"id": "balanced", "text": "Balanced", "sub": "as usual"},
		{"id": "fast", "text": "Fast", "sub": "quick finish"}, {"id": "own", "text": "Your own", "sub": "on Scoring", "off": true}], "")
	style_c.changed.connect(func(v: Variant) -> void:
		if STYLES.has(v):
			picks.merge(STYLES[v], true)
			refresh())
	scoring.add_child(_say("What a car earns in a round, and what walls and leaving the road cost it. The white mark is the usual value."))
	rules_box.add_child(_say("When a car is taken out of a round, so the next round can start."))
	for k: String in SLIDERS:
		var d: Array = SLIDERS[k]
		var sl := UiNumSlider.make(String(d[1]), float(d[2]), float(d[3]), float(d[4]), _reads(String(d[5])), float(USUAL[k]))
		sl.tooltip_text = String(d[6])
		sl.changed.connect(func(v: float) -> void:
			set_at(sl, false)
			picks[k] = v
			refresh())
		{"advanced": advanced, "scoring": scoring, "rules": rules_box}[d[0]].add_child(sl)
		sliders[k] = sl
	var toggles := UiStyle.hbox(14)
	advanced.add_child(toggles)
	cool_c = _choice(toggles, "Changes follow progress", [{"id": false, "text": "Off"}, {"id": true, "text": "On"}], "cooling")
	cool_c.tooltip_text = "Smaller changes after a new best, bigger ones when it is stuck: between a quarter and twice How much changes."
	variety_c = _choice(toggles, "Variety", [{"id": false, "text": "Off"}, {"id": true, "text": "On"}], "variety")
	variety_c.tooltip_text = "Each car starts a little aside and its sensors are a little off: it copes with more, but learns slower."
	for c: UiChoice in [cool_c, variety_c]:
		c.item_h = 36.0
		c.leads_on = true # (side by side: at the end of one, on to the other)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	more_l = UiStyle.label("", "text", UiStyle.T_SMALL, UiStyle.TEXT_3)
	more_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(more_l)
	scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _say_more())
	usual_btn = UiSlab.small("Back to usual")
	usual_btn.pressed.connect(back_to_usual)
	usual_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(usual_btn)
	# the tracks
	band = UiStyle.panel(UiStyle.box(Color(UiStyle.BG_0, 0.93), false, [UiStyle.EDGE, 10, UiStyle.EDGE, 12]))
	band.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(band, [0, 1, 1, 1], [0, 0, 0, 0])
	band.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(band)
	var bv := UiStyle.vbox(6)
	band.add_child(bv)
	var bh := UiStyle.hbox(14)
	bv.add_child(bh)
	count_l = UiStyle.label("", "display", UiStyle.T_SMALL, UiStyle.TEXT_3, 0.08, true)
	bh.add_child(count_l)
	count_note_l = UiStyle.label("", "text", UiStyle.T_SMALL, UiStyle.TEXT_2)
	bh.add_child(count_note_l)
	strip = UiTickTiles.new()
	strip.columns = preload("res://ui/pages/track_strip.gd").COLUMNS
	strip.make(UiData.track_count(), 52, 22, UiStyle.T_TINY)
	for i in strip.tiles.size():
		strip.tiles[i].photo = UiPhotos.track(UiData.track_id(i))
		strip.tiles[i].number = UiFormat.track_number(i)
		strip.tiles[i].title = UiData.track_info(i).name
	strip.toggled.connect(func(i: int) -> void:
		set_at(strip, false)
		_show_photo(i if strip.ticked.has(i) else strip.ticked[0])
		refresh())
	bv.add_child(strip)
	for c: Control in [start_btn, usual_btn, part_c, from_c, walls_c, style_c, crowd_c, laps_c, change_c, brain_c] + sliders.values() + [cool_c, variety_c, strip]:
		add_stop(c)
	at = start_btn
	_show_part()
	resized.connect(_show_part)
	band.resized.connect(_show_part)


## A full-width row of options that sets `key` of `picks` ("": none).
func _choice(box: BoxContainer, caption: String, options: Array, key: String) -> UiChoice:
	var c := UiChoice.make(caption, options, null)
	c.stretch = true
	c.pad_x = 6.0
	c.changed.connect(func(v: Variant) -> void:
		set_at(c, false)
		if key != "":
			picks[key] = v
			refresh())
	box.add_child(c)
	return c


## A line of small print at the top of a part.
func _say(text: String) -> Label:
	var l := body_text(PANEL_W - 40.0, UiStyle.T_SMALL)
	l.text = text
	return l


## How a slider's value reads, by its kind (SLIDERS).
static func _reads(kind: String) -> Callable:
	match kind:
		"pts": return func(v: float) -> String: return "%d pts" % roundi(v)
		"pct": return func(v: float) -> String: return "%d %%" % roundi(v * 100.0)
		"pct0": return func(v: float) -> String: return "%d %%" % roundi(v * 100.0) if v > 0.0 else "None"
		"x": return func(v: float) -> String: return "%.2f" % v
		"s": return func(v: float) -> String: return "%.1f s" % v
		"s2": return func(v: float) -> String: return "%.2f s" % v
		"m": return func(v: float) -> String: return "%d m" % roundi(v)
		"kmh": return func(v: float) -> String: return "%d km/h" % roundi(v * 3.6)
		"plus": return func(v: float) -> String: return "+%d s" % roundi(v)
		"rounds": return func(v: float) -> String: return "%d rounds" % roundi(v) if v > 0.0 else "Never"
	return func(v: float) -> String: return str(v)


## The driving style the scoring is now: a STYLES key, or "own".
static func style_of(p: Dictionary) -> String:
	for id: String in STYLES:
		var same := true
		for k: String in STYLES[id]:
			if not is_equal_approx(float(p.get(k, NAN)), float(STYLES[id][k])):
				same = false
		if same:
			return id
	return "own"


## BACK TO USUAL: every setting as usual (what it starts with, the brain of beginners and the tracks stay).
func back_to_usual() -> void:
	var fresh: bool = picks.get("fresh", true)
	var hidden: Variant = picks.get("hidden", USUAL.hidden)
	picks = USUAL.duplicate(true)
	picks.fresh = fresh
	picks.hidden = hidden
	UiSound.play("ui_confirm")
	refresh()


## Up and down in the panel that scrolls go row by row, the hidden rows too (the nearest on screen could be the
## tracks, past rows scrolled out of sight); past its first row up to the parts, past its last down to the tracks.
func move(dir: String, held := false) -> void:
	if dir == "up" and at == strip and not strip.nav("up"):
		set_at(start_btn) # (up from the tracks: the next step, not BACK TO USUAL beside it)
		return
	if (dir == "up" or dir == "down") and at != null and scroll.is_ancestor_of(at):
		var rows := _rows()
		if not rows.is_empty():
			var k := rows.find_custom(func(r: Array) -> bool: return r.has(at))
			var to := k + (1 if dir == "down" else -1)
			if to >= rows.size():
				set_at(strip)
			elif to < 0:
				set_at(part_c)
			else:
				var x := at.get_global_rect().get_center().x
				var best: Control = rows[to][0]
				for c: Control in rows[to]:
					if absf(c.get_global_rect().get_center().x - x) < absf(best.get_global_rect().get_center().x - x):
						best = c
				set_at(best)
			return
	super(dir, held)


## The stops of the part shown, row by row (those side by side in one row), top first.
func _rows() -> Array:
	var rows: Array = []
	var last := -INF
	for c: Control in live():
		if not scroll.is_ancestor_of(c):
			continue
		var y := c.get_global_rect().position.y
		if rows.is_empty() or absf(y - last) > 4.0:
			rows.append([c])
			last = y
		else:
			rows[-1].append(c)
	return rows


## Keep the highlight in sight where the panel scrolls.
func set_at(c: Control, sound := true) -> void:
	super(c, sound)
	if c != null and scroll != null and scroll.is_ancestor_of(c):
		scroll.ensure_control_visible(c)


static func _options(list: Array, text: Callable = Callable()) -> Array:
	return list.map(func(o: Array) -> Dictionary:
		return {"id": o[0], "text": text.call(o[0]) if text.is_valid() else str(o[0]), "sub": o[1]})


func _show_part() -> void:
	basics.visible = part_c.value == "basics"
	advanced.visible = part_c.value == "advanced"
	scoring.visible = part_c.value == "scoring"
	rules_box.visible = part_c.value == "rules"
	scroll.scroll_vertical = 0
	# (as high as what is in it now, up to the tracks: then it scrolls)
	var shown: Control = {"basics": basics, "advanced": advanced, "scoring": scoring, "rules": rules_box}[part_c.value]
	var floor_y := band.position.y if band.size.y > 0.0 and size.y > 0.0 else (size.y if size.y > 0.0 else 720.0) - STRIP_H
	var room := floor_y - 14.0 - panel.offset_top - 14.0 - 38.0 - 16.0 - 18.0 - 16.0 - 16.0
	scroll.custom_minimum_size.y = minf(shown.get_combined_minimum_size().y, maxf(120.0, room))
	more_l.visible = shown.get_combined_minimum_size().y > scroll.custom_minimum_size.y + 1.0
	panel.offset_bottom = panel.offset_top
	_say_more()


## Below the panel that scrolls: what more there is out of sight.
func _say_more() -> void:
	if more_l == null or not more_l.visible:
		return
	var bar := scroll.get_v_scroll_bar()
	var down := scroll.scroll_vertical < bar.max_value - scroll.size.y - 1.0
	more_l.text = "More below  ▼" if down or scroll.scroll_vertical <= 0 else "More above  ▲"


func open() -> void:
	_defaults()
	part_c.value = "basics"
	part_c.changed.emit("basics")
	at = start_btn
	super()


## The picks for the AI there is now: how it trained last, or the usual ones on the menu's track.
func _defaults() -> void:
	var st := UiData.ai_status()
	var id := "%s|%s|%s" % [UiData.picked_car(), "%s, %s" % [str(st.get("generation")), ",".join(PackedStringArray(st.get("trained_on", [])))] if st.ready else "none",
		menu.selected_track if not st.ready else -1]
	if id == _for:
		return
	_for = id
	picks = USUAL.duplicate(true)
	picks.fresh = not st.ready
	var on: Array = []
	if st.ready:
		if String(st.get("walls", "")) != "":
			picks.walls = String(st.walls)
		# (v7.6.0) the settings it trained with, exactly
		var was: Dictionary = st.get("settings", {}) if st.get("settings") is Dictionary else {}
		for k: String in was:
			if SLIDERS.has(k) and (was[k] is float or was[k] is int):
				picks[k] = clampf(float(was[k]), float(SLIDERS[k][2]), float(SLIDERS[k][3]))
			elif k in ["cooling", "variety"]:
				picks[k] = was[k] == true
		for k: Array in [["population", CROWDS], ["laps", LAPS], ["mutation", CHANGES]]:
			if float(st.get(k[0], 0.0)) > 0.0:
				picks[k[0]] = nearest(k[1], float(st[k[0]]))
		on = _indices(st.get("trained_on", []))
	strip.tick(on if not on.is_empty() else [menu.selected_track])
	_show_photo(strip.ticked[0])


static func nearest(list: Array, v: float) -> Variant:
	var best: Variant = list[0][0]
	for o: Array in list:
		if absf(float(o[0]) - v) < absf(float(best) - v):
			best = o[0]
	return best


static func _indices(ids: Array) -> Array:
	var out: Array = []
	for i in UiData.track_count():
		if ids.has(UiData.track_id(i)):
			out.append(i)
	return out


## The ids of the ticked tracks.
func tracks() -> Array:
	return strip.ticked.map(func(i: int) -> String: return UiData.track_id(i))


## What START TRAINING hands over: {car, tracks [ids], fresh, walls, population_size, laps, mutation_rate,
## hidden} and (v7.6.0) every key of SLIDERS, cooling and variety (ai/trainer.gd's settings).
func form() -> Dictionary:
	var f := {"car": UiData.picked_car(), "tracks": tracks(), "fresh": bool(picks.fresh), "walls": String(picks.walls), "population_size": int(picks.population),
		"laps": int(picks.laps), "mutation_rate": float(picks.mutation), "hidden": (picks.hidden as Array).duplicate(),
		"cooling": bool(picks.cooling), "variety": bool(picks.variety)}
	for k: String in SLIDERS:
		f[k] = int(picks[k]) if k.begins_with("stop_") else float(picks[k])
	return f


func refresh() -> void:
	_defaults() # (C takes the next car)
	var car := UiData.picked_car()
	var cname := String(UiData.car_info(car).name)
	var st := UiData.ai_status()
	var gen := str(st.get("generation", "?"))
	var fresh := bool(picks.fresh)
	stamp.text = "Generation %s so far" % gen if st.ready else "Its first AI"
	fit_title(name_l, "Train the %s" % cname, UiStyle.T_TITLE, LEFT_W)
	var n := int(picks.population)
	text_l.text = ("%d beginners start together, and most get stuck at first. The ones that get furthest go on with small changes, round after round, until they drive like pros. What they learn saves itself." % n) if fresh \
		else "%d cars start together, all with its AI, each a little different. The quickest go on, round after round. What they learn saves itself." % n
	tracks_l.text = tracks_text()
	notes_l.text = "\n".join(PackedStringArray(notes(cname, st)))
	notes_l.visible = notes_l.text != ""
	from_c.options = [{"id": false, "text": "Its AI", "sub": "generation %s" % gen if st.ready else "none yet", "off": not st.ready},
		{"id": true, "text": "Beginners", "sub": "from scratch"}]
	from_c.value = fresh
	walls_c.value = picks.walls
	walls_c.note = "or a tree, or has to be put back on the road" if strip.ticked.any(func(i: int) -> bool: return String(UiData.track_info(i).get("surfaces", "Asphalt")) != "Asphalt") else ""
	crowd_c.value = picks.population
	var circuit := strip.ticked.any(func(i: int) -> bool: return bool(UiData.track_info(i).closed))
	laps_c.disabled = not circuit
	laps_c.note = "more laps teach it the flying lap too" if circuit else "none is ticked: a sprint has no laps"
	laps_c.value = picks.laps
	change_c.value = picks.mutation
	style_c.value = style_of(picks)
	style_c.note = "" if picks.walls == "ride" else "walls are out: leaving the road still counts"
	for k: String in sliders:
		var sl: UiNumSlider = sliders[k]
		sl.value = float(picks[k])
		sl.disabled = k.begins_with("wall_") and picks.walls != "ride"
	cool_c.value = bool(picks.cooling)
	variety_c.value = bool(picks.variety)
	usual_btn.disabled = _usual()
	brain_c.disabled = not fresh
	brain_c.note = "more can learn more, but learn slower" if fresh else "its AI keeps the %s it has" % cells_text(_inner(st))
	brain_c.value = picks.hidden if fresh else _inner(st)
	var one := strip.ticked.size() == 1
	count_l.text = "%d track%s ticked" % [strip.ticked.size(), "" if one else "s"]
	count_note_l.text = "Tick more, and every car drives them all, one after the other." if one else "Every car drives them all, one after the other."


## Every setting is the usual one already.
func _usual() -> bool:
	for k: String in USUAL:
		if k != "hidden" and picks.get(k) != USUAL[k] and not (USUAL[k] is float and is_equal_approx(float(picks.get(k, NAN)), float(USUAL[k]))):
			return false
	return true


## The sizes of the AI's hidden layers.
static func _inner(st: Dictionary) -> Array:
	var s: Array = st.get("sizes", [])
	return s.slice(1, maxi(1, s.size() - 1)).map(func(v: Variant) -> int: return int(v))


## "16 + 8"
static func cells_text(cells: Array) -> String:
	return " + ".join(PackedStringArray(cells.map(func(n: int) -> String: return str(n))))


## "On Monaco." / "On 3 tracks, one after the other: Monaco, Spa and the Sarthe."
func tracks_text() -> String:
	var names: Array = strip.ticked.map(func(i: int) -> String: return String(UiData.track_info(i).name))
	if names.size() == 1:
		return "On %s." % names[0]
	return "On %d tracks, one after the other: %s." % [names.size(), listed(names, 4)]


## "A, B and C", or "A, B, C and 5 more".
static func listed(names: Array, most: int) -> String:
	if names.size() == 1:
		return String(names[0])
	var shown := names.slice(0, most - 1 if names.size() > most else names.size() - 1)
	return "%s and %s" % [", ".join(PackedStringArray(shown)), "%d more" % (names.size() - shown.size()) if names.size() > most else String(names[-1])]


## What to know before it starts: at most two sentences, the weightiest first.
func notes(cname: String, st: Dictionary) -> Array:
	var out: Array = []
	if st.ready:
		var trained := String(st.get("trained_car", st.get("car", "")))
		var lost: Array = _indices(st.get("trained_on", [])).filter(func(i: int) -> bool: return not strip.ticked.has(i))
		if bool(picks.fresh):
			out.append("The beginners take the place of its AI of generation %s." % str(st.get("generation", "?")))
		else:
			if trained != UiData.picked_car() and UiData.car_ids().has(trained):
				out.append("It learned with the %s. Its generations with the %s count from 0." % [String(UiData.car_info(trained).name), cname])
			if not lost.is_empty():
				out.append("It learned on %s too and may forget %s: tick %s to keep %s." % ([listed(lost.map(func(i: int) -> String: return String(UiData.track_info(i).name)), 3)]
					+ (["it", "it", "it"] if lost.size() == 1 else ["them", "them", "them"])))
	if not Upgrades.is_stock(UiData.upgrade_levels(UiData.picked_car())):
		out.append("It drives the %s with your upgrades." % cname)
	return out.slice(0, 2)


func _show_photo(i: int) -> void:
	photo.texture = UiPhotos.track(UiData.track_id(i))


func go_on() -> void:
	menu.train_start.emit(form())


## On the tracks Enter ticks; everywhere else it starts the training, as the yellow button on every page.
func enter_goes_on() -> bool:
	return not (_show_focus and at == strip)


func keys(inp: Object) -> bool:
	if inp.consume(["Tab", "PadX"]):
		part_c.pick((part_c.index_of(part_c.value) + 1) % part_c.options.size())
		if not live().has(at):
			set_at(part_c, false)
		return true
	return false


func prompts() -> Array:
	return [{"keys": ["Enter"], "pad": ["PadA"], "text": "Start training" if enter_goes_on() else ("Untick" if strip.ticked.has(strip.at) else "Tick")},
		{"keys": ["ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"], "pad": ["PadNav"], "text": "Move"},
		{"keys": ["Tab"], "pad": ["PadX"], "text": String(part_c.options[(part_c.index_of(part_c.value) + 1) % part_c.options.size()].text)},
		{"keys": ["KeyC"], "pad": ["PadY"], "text": "Next car"},
		{"keys": ["Escape"], "pad": ["PadB"], "text": "Back"}]


func note() -> String:
	return "What it learns saves itself"
