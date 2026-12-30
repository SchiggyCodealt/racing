class_name TrainRunPage
extends UiPage
## train_run_page.gd (v7.2.0): an AI while it trains (modes/train_mode.gd), in the frame of the pages over a
## race (ui/race/race_menu.gd), with the crowd of cars driving in the middle:
## - Left: the track and the car, the generation, what happened last, and the table: this round (how many
##   still drive, who is out and why) and the best so far (the score, the best time on each track).
## - Right: the car that is shown, with its brain at work, and the score from round to round.
## - Bottom: the speed (at Max the picture rests), the camera, and what you can do: done, race it, watch it.
## Space pauses, 1 2 3 are the speeds, V turns the camera, Tab takes the next car and F the best one again.
## (v7.6.0) T (or TUNE) opens the Tune panel over the cars: how it breeds, changed while it trains, from the next
## round on (ai/trainer.gd set_evolution); a thin yellow line on the chart marks each round where that happened.
## The chart also shows how much changes from round to round (thin yellow, its own scale) when that can move
## (changes follow progress) or was moved.
## At Max the cars aren't drawn: the track's photo stands there, with how many times faster it goes. From above
## they are specks: each has a dot on the track's line, white while it drives, grey where it went out, yellow
## for the one shown.
##   signal chosen(id)   "watch", "race", "done", "next", "prev", "best", "pause", "speed_1", "speed_6",
##                       "speed_max", "cam_chase", "cam_overview"
##   signal tuned(key, value)   (v7.6.0) a setting of the Tune panel moved: a key of TUNE or "cooling"

signal chosen(id: String)
signal tuned(key: String, value: Variant)

const W := preload("res://ui/widgets.gd")
const NetworkView := preload("res://ui/network_view.gd")
const LEFT_W := 304.0
const RIGHT_W := 380.0
const TOP := 20.0
const BAR_H := 94.0
const BAR_GAP := 14.0          # under the bar, over it and between the panels
const NET_H := 336.0           # the car's panel at least (its labels stay readable), and at most
const NET_MOST := 548.0
const CHART_MOST := 300.0
const NOTE_Y := 136.0
const TABLE_Y := 180.0
const ROW_H := 30.0
const HEAD_H := 28.0
const GUARD := 0.6             # s in which Enter (it started the training a moment ago) presses nothing
const SPEED_NOTES := {"pause": "it stands still", "1": "real time", "6": "six times as fast", "max": "as fast as this PC can"}
## (v7.6.0) The Tune panel's sliders: key -> [caption, least, most, step, how it reads] (ai/trainer.gd RANGES).
const TUNE := {
	"mutation_rate": ["How much changes", 0.01, 0.5, 0.01, "pct"],
	"mutation_size": ["How far a change goes", 0.05, 2.0, 0.05, "x"],
	"elite_share": ["Best kept as they are", 0.01, 0.3, 0.01, "pct"],
	"fresh_share": ["New random cars", 0.0, 0.2, 0.01, "pct0"],
	"crossover": ["Two parents mixed", 0.0, 1.0, 0.05, "pct"],
	"stop_after": ["Stop after", 0.0, 1000.0, 10.0, "rounds"],
	"stop_stale": ["Stop with no new best for", 0.0, 200.0, 5.0, "rounds"],
}
const TUNE_W := 470.0
## Why a car is out (ai/trainer.gd's REASONS), in the table's words.
const OUT := {"stalled": "stuck", "backwards": "wrong way", "wall": "hit a wall", "too slow": "too slow", "cut off": "too far behind", "time": "out of time", "off the road": "off the road"}

var stamp: UiStamp
var gen_l: Label
var note_box: PanelContainer
var note_l: Label
var table: UiTower
var car_box: PanelContainer
var car_l: Label
var car_note_l: Label
var speed_l: Label
var net_view: Control
var chart_box: PanelContainer
var chart: UiChart
var bar: PanelContainer
var speed_c: UiChoice
var cam_c: UiChoice
var done_btn: UiSlab
var race_btn: UiSlab
var watch_btn: UiSlab
var tune_btn: UiSlab
var tune_box: PanelContainer
var tune_sliders := {}        # key -> UiNumSlider
var cool_c: UiChoice
var rest_box: Resting
var dots: Dots
## Racing it is possible here ("" yes, else why not).
var race_off := ""
var _picked := false          # the car shown is one you picked
var _age := 0.0
var _speed := "1"             # the speed to go on with after a pause
var _rows := {}               # what the table shows (set_round)


## At Max the cars aren't drawn: the track's photo, and how fast it goes.
class Resting extends Control:
	const W := preload("res://ui/widgets.gd")
	var photo: Texture2D
	var rate := 0
	var slow := false
	var mid := Vector2.ZERO     # where the words are centred

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		visible = false

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		UiPhotos.cover(self, photo, r)
		draw_rect(r, Color(UiStyle.BG_0, 0.72))
		W.mid(self, UiStyle.font("display_bold", 130, 0.0, true), 130, mid.x, mid.y - 34.0, "%s×" % UiFormat.points(rate) if rate > 0 else "…", UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		var y := mid.y + 48.0
		for l: String in ["as fast as real time.", "To see them drive, pick 1× or 6×."] + (["The fast trainer didn't load, so this is slow."] if slow else []):
			W.mid(self, UiStyle.font("text", 18), 18, mid.x, y, l, UiStyle.TEXT_2, HORIZONTAL_ALIGNMENT_CENTER)
			y += 26.0


## The cars seen from above.
class Dots extends Control:
	var line := PackedVector2Array() # the track's middle
	var at := PackedVector2Array()
	var out := PackedByteArray()   # 1: it went out there
	var shown := -1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		if line.size() > 1:
			draw_polyline(line, Color(UiStyle.BG_0, 0.6), 6.0)
			draw_polyline(line, UiStyle.TEXT_2, 2.0, true)
		for grey: int in [1, 0]:
			for k in at.size():
				if out[k] == grey and k != shown:
					_dot(at[k], 3.5, UiStyle.TEXT_3 if grey == 1 else UiStyle.TEXT)
		if shown >= 0 and shown < at.size():
			_dot(at[shown], 5.5, UiStyle.ACCENT)

	func _dot(p: Vector2, r: float, c: Color) -> void:
		draw_circle(p, r + 1.5, UiStyle.BG_0)
		draw_circle(p, r, c)


func _init() -> void:
	super()
	name = "TrainRunPage"
	var shade := UiStyle.shade(0.9, 0.66, 0.5)
	UiStyle.place(shade, [0, 0, 0, 1], [0, 0, 620, 0])
	add_child(shade)
	rest_box = Resting.new() # (over the shade: its picture is dark enough, and the shade would grey half the number)
	rest_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(rest_box)
	dots = Dots.new()
	dots.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dots)
	stamp = UiStamp.make("", "", UiStyle.TEXT)
	UiStyle.place(stamp, [0, 0, 0, 0], [UiStyle.EDGE, TOP, UiStyle.EDGE, TOP + 30]) # (as wide as it needs)
	add_child(stamp)
	gen_l = UiStyle.label("", "display_bold", 72, UiStyle.TEXT, 0.0, true, true, false, 72)
	UiStyle.place(gen_l, [0, 0, 0, 0], [UiStyle.EDGE - 2, 58, UiStyle.EDGE + 600, 130])
	add_child(gen_l)
	note_box = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [12, 4, 14, 5]))
	UiStyle.place(note_box, [0, 0, 0, 0], [UiStyle.EDGE, NOTE_Y, UiStyle.EDGE, NOTE_Y]) # (as wide as its text)
	add_child(note_box)
	note_l = UiStyle.label("", "text", UiStyle.T_BODY, UiStyle.TEXT_2)
	note_box.add_child(note_l)
	table = UiTower.new()
	table.least_w = LEFT_W
	table.row_h = ROW_H
	table.head_h = HEAD_H
	UiStyle.place(table, [0, 0, 0, 0], [UiStyle.EDGE, TABLE_Y, UiStyle.EDGE + LEFT_W, TABLE_Y])
	add_child(table)
	# the car that is shown
	car_box = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [14, 8, 14, 8]))
	car_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(car_box)
	var cv := UiStyle.vbox(4)
	car_box.add_child(cv)
	var ch := UiStyle.hbox(10)
	cv.add_child(ch)
	car_l = UiStyle.label("", "display_bold", 22, UiStyle.TEXT, 0.03, true, true, false, 28)
	ch.add_child(car_l)
	car_note_l = UiStyle.label("", "text", UiStyle.T_SMALL, UiStyle.TEXT_2)
	car_note_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	car_note_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ch.add_child(car_note_l)
	speed_l = UiStyle.label("", "display_bold", UiStyle.T_ROW, UiStyle.TEXT, 0.0, false, true)
	speed_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ch.add_child(speed_l)
	net_view = NetworkView.new()
	net_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	net_view.tooltip_text = "Its brain: left what it senses, right what it does"
	cv.add_child(net_view)
	chart_box = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [14, 6, 14, 6]))
	chart_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(chart_box)
	chart = UiChart.new()
	chart.title = "Score"
	chart.step = "Generation"
	chart.lines = [{"name": "best", "color": UiStyle.TEXT}, {"name": "average", "color": UiStyle.TEXT_3}]
	chart.empty = "It starts when the first round is over."
	chart_box.add_child(chart)
	# the speed, the camera, what you can do
	bar = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [20, 12, 26, 14]))
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bar)
	var row := UiStyle.hbox(18)
	bar.add_child(row)
	speed_c = UiChoice.make("Speed", [{"id": "pause", "text": "Pause"}, {"id": "1", "text": "1×"}, {"id": "6", "text": "6×"}, {"id": "max", "text": "Max"}], "1")
	speed_c.pad_x = 13.0
	speed_c.leads_on = true
	speed_c.changed.connect(func(v: Variant) -> void:
		set_at(speed_c, false)
		chosen.emit("pause" if v == "pause" else "speed_" + String(v)))
	row.add_child(speed_c)
	cam_c = UiChoice.make("Camera", [{"id": "chase", "text": "Behind it"}, {"id": "overview", "text": "From above"}], "chase")
	cam_c.pad_x = 13.0
	cam_c.leads_on = true
	cam_c.changed.connect(func(v: Variant) -> void:
		set_at(cam_c, false)
		chosen.emit("cam_" + String(v)))
	row.add_child(cam_c)
	var gap := UiStyle.gap(0)
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	var br := UiStyle.hbox(8)
	row.add_child(br)
	tune_btn = UiSlab.make("Tune", "plain", ["KeyT"])
	tune_btn.pressed.connect(toggle_tune)
	br.add_child(tune_btn)
	done_btn = UiSlab.make("Done", "plain", ["Escape", "PadB"])
	done_btn.pressed.connect(func() -> void: chosen.emit("done"))
	br.add_child(done_btn)
	race_btn = UiSlab.make("Race it", "plain", ["KeyN", "PadX"])
	race_btn.pressed.connect(func() -> void: chosen.emit("race"))
	br.add_child(race_btn)
	watch_btn = UiSlab.make("Watch it", "main", ["Enter", "PadA"])
	watch_btn.pressed.connect(go_on)
	br.add_child(watch_btn)
	for b: UiSlab in [tune_btn, done_btn, race_btn]:
		b.pad_x = 20.0
	watch_btn.pad_x = 28.0
	_make_tune()
	for c: Control in [speed_c, cam_c, tune_btn, done_btn, race_btn, watch_btn]:
		add_stop(c)
	at = speed_c
	resized.connect(_layout)
	_layout()


## (v7.6.0) The Tune panel: hidden until T.
func _make_tune() -> void:
	tune_box = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [16, 12, 16, 14]))
	tune_box.mouse_filter = Control.MOUSE_FILTER_STOP
	tune_box.visible = false
	add_child(tune_box)
	var v := UiStyle.vbox(6)
	tune_box.add_child(v)
	var head := UiStyle.hbox(10)
	v.add_child(head)
	head.add_child(UiStyle.label("TUNE", "display_bold", 22, UiStyle.TEXT, 0.03, true))
	var n := UiStyle.label("from the next round on", "text", UiStyle.T_SMALL, UiStyle.TEXT_2)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(n)
	for k: String in TUNE:
		var d: Array = TUNE[k]
		var sl := UiNumSlider.make(String(d[0]), float(d[1]), float(d[2]), float(d[3]), TrainPage._reads(String(d[4])))
		sl.custom_minimum_size.y = 30.0
		sl.changed.connect(func(val: float) -> void:
			set_at(sl, false)
			tuned.emit(k, int(val) if k.begins_with("stop_") else val))
		v.add_child(sl)
		tune_sliders[k] = sl
		add_stop(sl)
	cool_c = UiChoice.make("Changes follow progress", [{"id": false, "text": "Off"}, {"id": true, "text": "On"}], false)
	cool_c.item_h = 34.0
	cool_c.stretch = true
	cool_c.changed.connect(func(val: Variant) -> void:
		set_at(cool_c, false)
		tuned.emit("cooling", bool(val)))
	v.add_child(cool_c)
	add_stop(cool_c)


## (v7.6.0) Open or close the Tune panel (T).
func toggle_tune() -> void:
	tune_box.visible = not tune_box.visible
	UiSound.play("ui_move")
	if tune_box.visible:
		set_at(tune_sliders.mutation_rate, false)
	elif tune_box.is_ancestor_of(at):
		set_at(tune_btn, false)
	_layout()


## (v7.6.0) The Tune panel's values: the trainer's evolution() (plus what was set and waits for the next round).
func set_tune(values: Dictionary) -> void:
	for k: String in tune_sliders:
		if values.has(k):
			(tune_sliders[k] as UiNumSlider).value = float(values[k])
	if values.has("cooling"):
		cool_c.value = bool(values.cooling)


## The panels at the right share the height there is; the table gets the rows that fit.
func _layout() -> void:
	var by := size.y - BAR_GAP - BAR_H
	UiStyle.place(bar, [0, 0, 1, 0], [UiStyle.EDGE, by, -UiStyle.EDGE, by + BAR_H])
	var room := by - BAR_GAP - TOP
	var net_h := clampf(room - 10.0 - CHART_MOST, NET_H, NET_MOST)
	var x := -UiStyle.EDGE - RIGHT_W
	UiStyle.place(car_box, [1, 0, 1, 0], [x, TOP, -UiStyle.EDGE, TOP + net_h])
	UiStyle.place(chart_box, [1, 0, 1, 0], [x, TOP + net_h + 10.0, -UiStyle.EDGE, TOP + net_h + 10.0 + minf(CHART_MOST, room - net_h - 10.0)])
	var vr := view_rect()
	UiStyle.place(tune_box, [0, 0, 0, 0], [vr.position.x + 14.0, by - BAR_GAP, vr.position.x + 14.0 + minf(TUNE_W, vr.size.x - 28.0), by - BAR_GAP])
	tune_box.grow_vertical = Control.GROW_DIRECTION_BEGIN # (as high as it needs, up from over the bar)
	rest_box.mid = vr.get_center()
	rest_box.queue_redraw()
	_fill_table()


## The part of the page the cars show in: between the table and the panels, over the bar; from above also
## under the generation.
func view_rect(from_above: bool = false) -> Rect2:
	var l := UiStyle.EDGE + LEFT_W
	var top := TABLE_Y if from_above else 0.0
	return Rect2(l, top, maxf(100.0, size.x - l - UiStyle.EDGE - RIGHT_W), maxf(100.0, size.y - BAR_H - BAR_GAP - top))


func open() -> void:
	at = speed_c
	_age = 0.0
	super()


func _process(dt: float) -> void:
	_age += dt


# ================================================================= what it shows

## Track `id` is driven: its number and "Lighthouse Bay · Vortex · track 2 of 3" in the stamp.
func set_track(id: String, number: String, text: String) -> void:
	stamp.number = number
	stamp.text = text
	rest_box.photo = UiPhotos.track(id)
	rest_box.queue_redraw()


## What happened last, or what to do. `tone`: UiStyle.GOOD for a new best, BAD for trouble.
func set_note(text: String, tone: Color = UiStyle.TEXT_2) -> void:
	if text != note_l.text:
		note_l.text = text
		note_box.reset_size()
	note_l.add_theme_color_override("font_color", tone)


## The round: `stats` (ai/trainer.gd's live_stats), `open_land`: this track has open land beside it; `crash`: a car
## that hits a wall is out; `times`: every track's best, [{name, time, lap (null: none)}].
func set_round(stats: Dictionary, open_land: bool, crash: bool, times: Array) -> void:
	_rows = {"stats": stats, "open": open_land, "crash": crash, "times": times}
	gen_l.text = "Generation %d" % (int(stats.generation) + 1) # (the AI lab counts the finished ones)
	_fill_table()


func _fill_table() -> void:
	if _rows.is_empty():
		return
	var st: Dictionary = _rows.stats
	var deaths: Dictionary = st.get("deaths", {})
	var fin := int(deaths.get("finished", 0))
	var out_n := maxi(0, int(st.size) - int(st.alive) - fin)
	var rows: Array = [{"head": true, "text": "This round", "value": clock(float(st.sim_time))},
		{"text": "Still driving", "value": "%d of %d" % [int(st.alive), int(st.size)], "me": true},
		{"text": "Finished", "value": str(fin), "dim": fin == 0},
		{"text": "Out", "value": str(out_n), "aside": why_out(deaths), "dim": out_n == 0}]
	if not bool(_rows.crash):
		rows.append({"text": "Hit something" if bool(_rows.open) else "Touched a wall", "value": str(int(st.get("wall_cars", 0))), "dim": int(st.get("wall_cars", 0)) == 0})
	rows.append({"head": true, "text": "Best so far"})
	var best: Variant = st.get("best_fitness")
	rows.append({"text": "Score", "value": UiFormat.points(float(best)) if best != null else "—", "dim": best == null, "me": best != null,
		"tip": "How far it gets, how fast it is there, and a bonus for finishing" + ("" if bool(_rows.crash) else ". Walls cost points") + (". So does being off the road" if bool(_rows.open) else "")})
	var times: Array = _rows.times
	var room := int((view_rect().size.y - BAR_GAP - TABLE_Y - 2.0 * HEAD_H - (rows.size() - 2) * ROW_H) / ROW_H)
	var most := times.size() if times.size() <= room else maxi(1, room - 1)
	for t: Dictionary in times.slice(0, most):
		var d := {"text": t.name, "value": UiFormat.time(t.time) if t.get("time") != null else "not finished yet", "dim": t.get("time") == null}
		if t.get("lap") != null:
			d.tip = "Best lap: %s" % UiFormat.time(t.lap)
		rows.append(d)
	if most < times.size():
		rows.append({"text": "and %d more" % (times.size() - most), "dim": true, "tip": ", ".join(PackedStringArray(times.slice(most).map(func(t: Dictionary) -> String: return String(t.name))))})
	table.rows = rows
	table.reset_size()


## A short time: "0:12.4".
static func clock(t: float) -> String:
	var s := UiFormat.time(t)
	return s.left(s.length() - 2)


## The two commonest reasons to be out: "20 stuck, 9 wrong way".
static func why_out(deaths: Dictionary) -> String:
	var list: Array = []
	for k: String in OUT:
		if int(deaths.get(k, 0)) > 0:
			list.append([int(deaths[k]), OUT[k]])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return ", ".join(PackedStringArray(list.slice(0, 2).map(func(a: Array) -> String: return "%d %s" % a)))


## The car whose brain shows: {index, clicked, alive, death_reason, speed (m/s)}, {} none.
func set_shown(info: Dictionary) -> void:
	_picked = bool(info.get("clicked", false))
	if info.is_empty():
		car_l.text = ""
		car_note_l.text = ""
		speed_l.text = ""
		return
	car_l.text = "Car %d" % (int(info.index) + 1)
	var why := String(info.get("death_reason", ""))
	car_note_l.text = ("your pick" if _picked else "in the lead") if bool(info.alive) else ("has finished" if why == "finished" else "is out: %s" % String(OUT.get(why, why)))
	speed_l.text = "%d km/h" % roundi(absf(float(info.speed)) * 3.6)


func draw_net(net: Dictionary) -> void:
	net_view.draw_net(net)


## Where the cars are on the page, seen from above (`at` empty: not from there), which ones are out (1), and
## the one shown.
func set_dots(at_px: PackedVector2Array, out: PackedByteArray = PackedByteArray(), shown: int = -1) -> void:
	dots.visible = not at_px.is_empty()
	dots.at = at_px
	dots.out = out
	dots.shown = shown
	dots.queue_redraw()


## The score after every round: [{gen, best, avg, and since v7.6.0 rate (the share that changed), changed (the
## Tune panel's changes), stop}]. `rate_line`: show how much changes as a thin line (cooling moves it).
func set_history(history: Array, rate_line: bool = false) -> void:
	chart.rows = history.map(func(h: Dictionary) -> Array: return [int(h.gen) + 1, float(h.best), float(h.avg)])
	var rates: Array = history.map(func(h: Dictionary) -> float: return float(h.get("rate", NAN)))
	var moved := rates.any(func(r: float) -> bool: return not is_nan(r) and not is_nan(float(rates[-1])) and not is_equal_approx(r, float(rates[-1])))
	chart.side = {"name": "changes", "color": UiStyle.ACCENT, "values": rates.map(func(r: float) -> float: return 0.0 if is_nan(r) else r),
		"fmt": func(r: float) -> String: return "%d %%" % roundi(r * 100.0)} if (rate_line or moved) and not rates.is_empty() and not rates.any(func(r: float) -> bool: return is_nan(r)) else {}
	chart.marks = history.filter(func(h: Dictionary) -> bool: return h.has("changed")).map(func(h: Dictionary) -> int: return int(h.gen) + 1)


## Light the speed and the camera in use.
func sync(speed: String, paused: bool, cam: String) -> void:
	_speed = speed
	speed_c.value = "pause" if paused else speed
	speed_c.note = SPEED_NOTES[speed_c.value]
	cam_c.value = cam
	cam_c.note = "grey ones are out" if cam == "overview" else ""


## At Max the cars aren't drawn (true): how many times faster than real time it goes; `slow`: without the
## native trainer.
func rest(on: bool, rate: int = 0, slow: bool = false) -> void:
	if on and (not rest_box.visible or rate != rest_box.rate):
		rest_box.slow = slow
		rest_box.rate = rate
		rest_box.queue_redraw()
	rest_box.visible = on
	cam_c.disabled = on


## Racing the AI on this track: "" possible, else why not.
func set_race(why: String) -> void:
	race_off = why
	race_btn.disabled = why != ""
	race_btn.tooltip_text = why
	race_btn.text = "Race it" # (it shows no key when it can't be pressed: measured again)


# ================================================================= keys

func go_on() -> void:
	chosen.emit("watch")


func go_back() -> void:
	if tune_box.visible:
		toggle_tune() # (Esc closes the Tune panel first)
		return
	chosen.emit("done")


func keys(inp: Object) -> bool:
	if _age < GUARD:
		inp.consume(["Enter", "NumpadEnter", "PadA"])
	if inp.consume(["Space", "PadStart"]):
		speed_c.pick(speed_c.index_of(_speed if speed_c.value == "pause" else "pause"))
		return true
	for k: Array in [["1", ["Digit1", "Numpad1"]], ["6", ["Digit2", "Numpad2"]], ["max", ["Digit3", "Numpad3"]]]:
		if inp.consume(k[1]):
			speed_c.pick(speed_c.index_of(k[0]))
			return true
	if inp.consume(["KeyN", "PadX"]):
		chosen.emit("race")
		return true
	if inp.consume(["KeyT"]):
		toggle_tune()
		return true
	if rest_box.visible:
		return false # (no cars to look at)
	if inp.consume(["KeyV", "PadY"]):
		cam_c.pick(1 - cam_c.index_of(cam_c.value))
		return true
	for k: Array in [["prev", ["Shift+Tab", "PadLB"]], ["next", ["Tab", "PadRB"]], ["best", ["KeyF", "PadBack"]]]:
		if inp.consume(k[1]):
			UiSound.play("ui_move")
			chosen.emit(k[0])
			return true
	return false


func prompts() -> Array:
	var out: Array = [enter_prompt("Watch it"),
		{"keys": ["Space"], "pad": ["PadStart"], "text": "Go on" if speed_c.value == "pause" else "Pause"},
		{"keys": ["Digit1", "Digit2", "Digit3"], "pad": [], "text": "Speed", "press": ""}]
	if not rest_box.visible:
		out.append({"keys": ["KeyV"], "pad": ["PadY"], "text": "Camera"})
		out.append({"keys": ["Tab"], "pad": ["PadRB"], "text": "Next car"})
	if _picked and not rest_box.visible:
		out.append({"keys": ["KeyF"], "pad": ["PadBack"], "text": "Best car"})
	out.append({"keys": ["KeyT"], "pad": [], "text": "Close tune" if tune_box.visible else "Tune"})
	out.append({"keys": ["KeyO"], "pad": [], "text": "Settings"})
	out.append({"keys": ["Escape"], "pad": ["PadB"], "text": "Close tune" if tune_box.visible else "Done"})
	return out
