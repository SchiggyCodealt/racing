class_name TrackPage
extends UiPage
## track_page.gd (v7.0.0): the first page of the menu, and the first step to a race: pick a track.
## - Bottom: a photo of every track with its number, the medal you hold there with the picked car, NEW on
##   a track you just opened, a padlock on one that is still shut (sim/unlocks.gd).
## - Left: the picked track's name, what it is, how hard it is, and the yellow button: the race page. On a
##   shut track: what opens it, and the button takes you to the track to win next; you can still watch
##   the AI drive it.
## - Right: your best time and score there with the picked car and the four medal times, the next one to
##   win in yellow, over the track seen from above.
## The 3D world behind it is the picked track, with the picked car driving round it.
## Keys: the arrows pick a track, Enter goes on, C (Shift+C) looks at another car's times, 1-9, 0, - and =
## pick tracks 1 to 12.

const DiffBars := preload("res://ui/diff_bars.gd")
const TrackMapView := preload("res://ui/track_map_view.gd")
const DIFFICULTY := ["", "Easy", "Medium", "Tricky", "Hard", "Expert"]
const TRACK_KEYS := [
	["Digit1", "Numpad1"], ["Digit2", "Numpad2"], ["Digit3", "Numpad3"], ["Digit4", "Numpad4"],
	["Digit5", "Numpad5"], ["Digit6", "Numpad6"], ["Digit7", "Numpad7"], ["Digit8", "Numpad8"],
	["Digit9", "Numpad9"], ["Digit0", "Numpad0"], ["Minus", "NumpadSubtract"], ["Equal", "NumpadAdd"],
]

var strip: UiTiles
var stamp: UiStamp
var name_l: Label
var diff: Control
var diff_l: Label
var desc_l: Label
var lock_row: HBoxContainer
var lock_l: Label
var race_btn: UiSlab
var watch_btn: UiSlab
var tower: UiTower
var map_view: Control


func _init() -> void:
	super()
	name = "TrackPage"
	tab = "race"
	var col := UiStyle.vbox(0)
	UiStyle.place(col, [0, 0, 0, 0], [UiStyle.EDGE, 32, UiStyle.EDGE + 640, 0])
	add_child(col)
	stamp = UiStamp.make("01", "")
	col.add_child(stamp)
	col.add_child(UiStyle.gap(0, 12))
	name_l = UiStyle.label("", "display_bold", UiStyle.T_TITLE)
	col.add_child(name_l)
	col.add_child(UiStyle.gap(0, 8))
	var dr := UiStyle.hbox(12)
	dr.add_child(UiStyle.label("Difficulty", "display", UiStyle.T_BODY, UiStyle.TEXT_2, 0.05, true))
	diff = DiffBars.new()
	diff.bar_w = 16.0
	diff.bar_gap = 4.0
	diff.bar_h = 9.0
	diff.custom_minimum_size = Vector2(UiStyle.difficulty_width(16.0, 4.0) + 2.0, 9)
	dr.add_child(diff)
	diff_l = UiStyle.label("", "display", UiStyle.T_BODY, UiStyle.TEXT, 0.05, true)
	dr.add_child(diff_l)
	col.add_child(dr)
	col.add_child(UiStyle.gap(0, 10))
	desc_l = body_text(480, 18)
	desc_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(desc_l)
	lock_row = UiStyle.hbox(10)
	var lk := PadlockIcon.new()
	lock_row.add_child(lk)
	lock_l = UiStyle.label("", "text_semi", 18, UiStyle.TEXT)
	lock_row.add_child(lock_l)
	var lm := UiStyle.margin([0, 12, 0, 0])
	lm.add_child(lock_row)
	col.add_child(lm)
	col.add_child(UiStyle.gap(0, 22))
	var br := UiStyle.hbox(16)
	br.add_child(UiStyle.gap(0))
	race_btn = UiSlab.make("Race", "main", ["Enter", "PadA"])
	race_btn.pressed.connect(go_on)
	br.add_child(race_btn)
	watch_btn = UiSlab.make("Watch the AI", "plain")
	watch_btn.pressed.connect(func() -> void: menu.open_races("watch"))
	br.add_child(watch_btn)
	br.add_theme_constant_override("separation", 10)
	col.add_child(br)
	# your times and the medals, the track from above
	var right := UiStyle.vbox(8)
	UiStyle.place(right, [1, 0, 1, 0], [-UiStyle.EDGE - 270, 32, -UiStyle.EDGE, 0])
	add_child(right)
	tower = UiTower.new()
	right.add_child(tower)
	var mp := UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [14, 12, 14, 12]))
	map_view = TrackMapView.new()
	map_view.custom_minimum_size = Vector2(242, 118)
	map_view.line_width = 3.0
	map_view.line_color = UiStyle.TEXT
	map_view.dot_color = UiStyle.ACCENT
	map_view.dot_size = 9.0
	mp.add_child(map_view)
	right.add_child(mp)
	# the strip
	var sp := UiStyle.panel(UiStyle.box(Color(UiStyle.BG_0, 0.93), false, [UiStyle.EDGE, 12, UiStyle.EDGE, 12]))
	sp.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(sp, [0, 1, 1, 1], [0, 0, 0, 0])
	sp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(sp)
	strip = UiTiles.new()
	strip.columns = 12
	strip.make(UiData.track_count(), 52, 22, UiStyle.T_TINY)
	strip.picked.connect(func(i: int) -> void:
		set_at(strip, false)
		menu.select(i))
	strip.chosen.connect(func(_i: int) -> void: go_on())
	for i in strip.tiles.size():
		strip.tiles[i].photo = UiPhotos.track(UiData.track_id(i))
		strip.tiles[i].number = UiFormat.track_number(i)
		strip.tiles[i].title = UiData.track_info(i).name
	sp.add_child(strip)
	add_stop(strip)
	add_stop(race_btn)
	add_stop(watch_btn)
	at = strip


class PadlockIcon extends Control:
	const W := preload("res://ui/widgets.gd")

	func _init() -> void:
		custom_minimum_size = Vector2(16, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		W.padlock(self, Vector2(1, size.y * 0.5 - 9.0), UiStyle.ACCENT, 1.55)


func open() -> void:
	at = strip
	super()


## What a track is, in capitals: "SPRINT · 4.64 KM · ASPHALT, DIRT, SNOW".
static func kind_text(t: Dictionary) -> String:
	var s := ("Circuit · %d lap%s · %s km a lap" % [int(t.laps), "" if int(t.laps) == 1 else "s", UiFormat.km(t.length)]) if t.closed \
		else "Sprint · %s km" % UiFormat.km(t.sprint_length)
	return "%s · %s" % [s, String(t.get("surfaces", "Asphalt")).replace(" + ", ", ")]


## The best open track before shut track `i`: a bronze there is what opens the next one.
static func frontier(i: int) -> int:
	while i > 0 and not UiData.track_open(i):
		i -= 1
	return i


func refresh() -> void:
	var car := UiData.picked_car()
	var i: int = menu.selected_track
	strip.at = i
	for k in strip.tiles.size():
		var id := UiData.track_id(k)
		var tile := strip.tiles[k]
		var r: Variant = UiData.record(id, car)
		tile.locked = not UiData.track_open(k)
		tile.medal = UiData.medal_for(UiData.medal_times(id, car), r.time if r != null else null)
		tile.tag = "NEW" if UiData.is_new_track(id) else ""
		tile.tooltip_text = ""
		if tile.locked:
			var l := UiData.track_lock(k)
			tile.tooltip_text = "Win %s or better on %s to open it" % [String(l.medal), String(l.name)]
	var t := UiData.track_info(i)
	stamp.number = UiFormat.track_number(i)
	stamp.text = kind_text(t)
	fit_title(name_l, t.name, UiStyle.T_TITLE, 640)
	diff.level = int(t.difficulty)
	diff_l.text = DIFFICULTY[clampi(int(t.difficulty), 1, 5)]
	desc_l.text = t.description
	var lock := UiData.track_lock(i)
	lock_row.visible = not lock.is_empty()
	watch_btn.visible = not lock.is_empty()
	if lock.is_empty():
		race_btn.text = "Race"
	else:
		lock_l.text = "Win %s or better on %s to open it" % [String(lock.medal), String(lock.name)]
		race_btn.text = "Go to %s" % UiData.track_info(frontier(i)).name
	tower.rows = medal_rows(t.id, car)
	map_view.map = UiData.track_map(i)


## The table of a track's times with car `car`: your best, the four medals (won ones filled with a tick,
## the next one yellow), your best score.
static func medal_rows(track: String, car: String) -> Array:
	var r: Variant = UiData.record(track, car)
	var best: Variant = r.time if r != null else null
	var medals := UiData.medal_times(track, car)
	var got := UiData.medal_for(medals, best)
	var next := UiData.next_medal(medals, best)
	var from := UiStyle.MEDAL_ORDER.find(got) if got != "" else UiStyle.MEDAL_ORDER.size()
	var cname := String(UiData.car_info(car).name)
	var out: Array = [{"head": true, "text": "With the %s" % cname},
		{"text": "Your best", "value": UiFormat.time(best) if best != null else "—", "dim": best == null, "me": true}]
	if medals.is_empty():
		return out
	for k in UiStyle.MEDAL_ORDER.size():
		var m: String = UiStyle.MEDAL_ORDER[k]
		var won := k >= from
		out.append({"text": UiStyle.MEDAL_NAMES[m], "value": UiFormat.time(medals[m]), "dot": m, "off": not won and String(next.get("medal", "")) != m,
			"tick": won, "on": String(next.get("medal", "")) == m, "tip": "%s medal: %s or faster" % [UiStyle.MEDAL_NAMES[m], UiFormat.time(medals[m])]})
	var score := UiData.best_score(track, car)
	out.append({"text": "Best score", "value": UiFormat.points(score) if score >= 0 else "—", "dim": score < 0,
		"tip": "Points for clean checkpoints (a combo up to x%d), drifts, jumps and close calls; walls and respawns cost points. They refill the nitro and pay money." % UiData.COMBO_MAX})
	return out


func go_on() -> void:
	var i: int = menu.selected_track
	if UiData.track_open(i):
		menu.open_races()
	else:
		UiSound.play("ui_move")
		menu.select(frontier(i))


func go_back() -> void:
	menu.ask_quit()


func keys(inp: Object) -> bool:
	for k in mini(TRACK_KEYS.size(), strip.tiles.size()):
		if inp.consume(TRACK_KEYS[k]):
			if k != menu.selected_track:
				UiSound.play("ui_move")
				menu.select(k)
			set_at(strip, false)
			return true
	return false


func prompts() -> Array:
	var open := UiData.track_open(menu.selected_track)
	return [{"keys": ["Enter"], "pad": ["PadA"], "text": "Race" if open else "Go there"},
		{"keys": ["ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"], "pad": ["PadNav"], "text": "Pick a track"},
		{"keys": ["KeyC"], "pad": ["PadY"], "text": "Other car's times"},
		{"keys": ["Escape"], "pad": ["PadB"], "text": "Quit"}]


func note() -> String:
	return "%d of %d tracks open" % [UiData.open_track_count(), UiData.track_count()]
