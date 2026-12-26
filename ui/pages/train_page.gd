class_name TrainPage
extends UiPage
## train_page.gd (v7.2.0): how the picked car's AI trains next: the step between the AI lab and the training
## itself (modes/train_mode.gd, ui/pages/train_run_page.gd).
## - Left: what will happen, on which tracks, what to know about it, and the yellow START TRAINING. The
##   highlight begins on it, so Enter starts with everything as it is.
## - Right: the settings. Basics: what it starts with and what a wall does. Advanced (Tab, X on the pad): how
##   many cars, the laps, how much changes from round to round, the size of the brain.
## - Bottom: every track, several can be ticked: each car drives them all, one after the other.
## An AI opens the page the way it trained last: its tracks and its settings. A car without one: the track
## picked on the menu and the usual settings. What you change here stays until that AI has learned more.

const PANEL_W := 500.0
const LEFT_W := 640.0
const STRIP_H := 206.0
const USUAL := {"walls": "ride", "population": 80, "laps": 1, "mutation": 0.1, "hidden": [12]}
const CROWDS := [[20, "quick rounds"], [40, "quicker"], [80, "normal"], [160, "slower"], [400, "slow rounds"]]
const LAPS := [[1, "normal"], [2, "a flying lap"], [3, "two of them"]]
const CHANGES := [[0.03, "tiny"], [0.05, "small"], [0.1, "normal"], [0.2, "big"], [0.4, "huge"]]
const BRAINS := [[[8], "small"], [[12], "normal"], [[16], "big"], [[16, 8], "two layers"], [[24, 12], "two layers"]]

## What is picked: {fresh, walls, population, laps, mutation, hidden}, and for which AI (kept while the
## game runs).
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
	part_c = UiChoice.make("", [{"id": "basics", "text": "Basics"}, {"id": "advanced", "text": "Advanced"}], "basics")
	part_c.quiet = true
	part_c.stretch = true
	part_c.item_h = 38.0
	part_c.changed.connect(func(_v: Variant) -> void: _show_part())
	box.add_child(part_c)
	basics = UiStyle.vbox(16)
	box.add_child(basics)
	advanced = UiStyle.vbox(13)
	box.add_child(advanced)
	from_c = _choice(basics, "Start with", [], "fresh")
	walls_c = _choice(basics, "A car that hits a wall", [{"id": "ride", "text": "Drives on", "sub": "but loses points"}, {"id": "crash", "text": "Is out", "sub": "learns clean lines"}], "walls")
	crowd_c = _choice(advanced, "Cars at once", _options(CROWDS), "population")
	crowd_c.note = "a bigger crowd finds the way sooner"
	laps_c = _choice(advanced, "Laps of a circuit", _options(LAPS), "laps")
	change_c = _choice(advanced, "How much changes", _options(CHANGES, func(v: Variant) -> String: return "%d %%" % roundi(float(v) * 100.0)), "mutation")
	change_c.note = "from round to round; big jumps find new ways"
	brain_c = _choice(advanced, "Brain cells", _options(BRAINS, cells_text), "hidden")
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
	for c: Control in [start_btn, part_c, from_c, walls_c, crowd_c, laps_c, change_c, brain_c, strip]:
		add_stop(c)
	at = start_btn
	_show_part()


## A full-width row of options that sets `key` of `picks`.
func _choice(box: VBoxContainer, caption: String, options: Array, key: String) -> UiChoice:
	var c := UiChoice.make(caption, options, null)
	c.stretch = true
	c.pad_x = 6.0
	c.changed.connect(func(v: Variant) -> void:
		set_at(c, false)
		picks[key] = v
		refresh())
	box.add_child(c)
	return c


static func _options(list: Array, text: Callable = Callable()) -> Array:
	return list.map(func(o: Array) -> Dictionary:
		return {"id": o[0], "text": text.call(o[0]) if text.is_valid() else str(o[0]), "sub": o[1]})


func _show_part() -> void:
	basics.visible = part_c.value == "basics"
	advanced.visible = not basics.visible
	panel.offset_bottom = panel.offset_top # (as high as what is in it now)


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
## hidden} (ai/trainer.gd's settings).
func form() -> Dictionary:
	return {"car": UiData.picked_car(), "tracks": tracks(), "fresh": bool(picks.fresh), "walls": String(picks.walls), "population_size": int(picks.population),
		"laps": int(picks.laps), "mutation_rate": float(picks.mutation), "hidden": (picks.hidden as Array).duplicate()}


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
	walls_c.note = "or a cone, where there are no walls" if strip.ticked.any(func(i: int) -> bool: return String(UiData.track_info(i).get("surfaces", "Asphalt")) != "Asphalt") else ""
	crowd_c.value = picks.population
	var circuit := strip.ticked.any(func(i: int) -> bool: return bool(UiData.track_info(i).closed))
	laps_c.disabled = not circuit
	laps_c.note = "more laps teach it the flying lap too" if circuit else "none is ticked: a sprint has no laps"
	laps_c.value = picks.laps
	change_c.value = picks.mutation
	brain_c.disabled = not fresh
	brain_c.note = "more can learn more, but learn slower" if fresh else "its AI keeps the %s it has" % cells_text(_inner(st))
	brain_c.value = picks.hidden if fresh else _inner(st)
	var one := strip.ticked.size() == 1
	count_l.text = "%d track%s ticked" % [strip.ticked.size(), "" if one else "s"]
	count_note_l.text = "Tick more, and every car drives them all, one after the other." if one else "Every car drives them all, one after the other."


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
		part_c.pick(1 - part_c.index_of(part_c.value))
		if not live().has(at):
			set_at(part_c, false)
		return true
	return false


func prompts() -> Array:
	return [{"keys": ["Enter"], "pad": ["PadA"], "text": "Start training" if enter_goes_on() else ("Untick" if strip.ticked.has(strip.at) else "Tick")},
		{"keys": ["ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"], "pad": ["PadNav"], "text": "Move"},
		{"keys": ["Tab"], "pad": ["PadX"], "text": "Advanced" if part_c.value == "basics" else "Basics"},
		{"keys": ["KeyC"], "pad": ["PadY"], "text": "Next car"},
		{"keys": ["Escape"], "pad": ["PadB"], "text": "Back"}]


func note() -> String:
	return "What it learns saves itself"
