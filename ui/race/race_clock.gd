class_name RaceClock
extends Control
## race_clock.gd (v7.1.0): the race time at the top centre of the race display, (v8.2) right beside it, red, the
## seconds that being off the road has added to it, and one row under it:
## - for SPLIT_TIME s after a checkpoint the split: how far you are ahead of your best run (green) or behind
##   it (red); the time itself when there is no best run yet (and no gaps to show); at the end of a lap the lap's time with it; at
##   the finish without a best run only FINISH (the time is right above it);
## - else, in a race with a grid, the gaps to the car ahead (a triangle up) and the car behind (down), and in
##   a duel the gap to the AI, up while it is ahead.
## Under that a note when there is one (the ghost on or off, a top-10 lap, the AI stuck). Drawn by hand.
##
##   clock.show_time(s)
##   clock.show_penalty(s, live)          0: none; live: it is counting now (a red line under it)
##   clock.split(label, time, delta)      delta null: no best run
##   clock.show_gaps([{up, name, gap}])   one or two; [] none
##   clock.show_note(text)                "" none
##   clock.advance(dt)
##   clock.lines                          what it shows, for tests: [time, the row under it, the note, the penalty]

const W := preload("res://ui/widgets.gd")
const SPLIT_TIME := 2.2
const TALL := 56.0         # the time's plate
const LEAST_W := 212.0
const ROW := 34.0          # the row under it
const NOTE_H := 30.0
const FADE := 0.2
const PEN_SIZE := 32       # the penalty's figures

var _time := "0:00.000"
var _pen := ""                # "+3.4"
var _pen_live := false
var _split: Dictionary = {}   # {label, time, delta}
var _split_t := 0.0
var _gaps: Array = []
var _note := ""
var _note_a := 0.0            # how visible the note is
var _note_was := ""           # what fades out

var lines: PackedStringArray:
	get:
		return PackedStringArray([_time, _row_text(), _note, _pen])


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(440, TALL + ROW + 8.0 + NOTE_H)


func clear() -> void:
	_split = {}
	_split_t = 0.0
	_gaps = []
	_note = ""
	_note_was = ""
	_note_a = 0.0
	_pen = ""
	_pen_live = false
	queue_redraw()


func show_time(t: float) -> void:
	var s := UiFormat.time(t)
	if s != _time:
		_time = s
		queue_redraw()


## The seconds added for being off the road; `live`: they are running up now.
func show_penalty(v: float, live: bool) -> void:
	var s := UiFormat.penalty(v)
	live = live and s != ""
	if s != _pen or live != _pen_live:
		_pen = s
		_pen_live = live
		queue_redraw()


func split(label: String, time: float, delta: Variant) -> void:
	if delta == null and label.begins_with("SPLIT") and not _gaps.is_empty():
		return # (nothing to compare with: the gaps say more)
	_split = {"label": label, "time": time, "delta": delta}
	_split_t = SPLIT_TIME
	queue_redraw()


func show_gaps(list: Array) -> void:
	if list != _gaps:
		_gaps = list
		queue_redraw()


func show_note(text: String) -> void:
	if text == _note:
		return
	_note = text
	if text != "":
		_note_was = text
	queue_redraw()


func advance(dt: float) -> void:
	if _split_t > 0.0:
		_split_t = maxf(0.0, _split_t - dt)
		queue_redraw()
	var want := 1.0 if _note != "" else 0.0
	if _note_a != want:
		_note_a = move_toward(_note_a, want, dt / FADE)
		queue_redraw()


## A gap: "0.42", from ten seconds "12.3".
static func gap_text(g: float) -> String:
	var a := absf(g)
	return ("%.1f" % a) if a >= 10.0 else ("%.2f" % a)


## What the row under the time says (tests).
func _row_text() -> String:
	if _split_t > 0.0:
		var d: Variant = _split.get("delta")
		var head := ("%s %s" % [_split.label, _split_time()]).strip_edges()
		return head if d == null else "%s %s" % [head, UiFormat.delta(float(d))]
	var out := PackedStringArray()
	for g: Dictionary in _gaps:
		out.append("%s %s %s" % ["ahead" if bool(g.up) else "behind", g.name, gap_text(float(g.gap))])
	return ", ".join(out)


func _split_time() -> String:
	return "" if _split.label == "FINISH" else UiFormat.time(_split.time)


func _draw() -> void:
	var cx := size.x * 0.5
	var f := UiStyle.font("display_bold", 46, 0.0, true)
	var w := maxf(LEAST_W, roundf(f.get_string_size(_time, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x) + 44.0)
	draw_rect(Rect2(cx - w * 0.5, 0, w, TALL), UiStyle.PANEL)
	W.mid(self, f, 46, cx, TALL * 0.5, _time, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	if _pen != "":
		var pf := UiStyle.font("display_bold", PEN_SIZE, 0.0, true)
		var pw := maxf(76.0, roundf(pf.get_string_size(_pen, HORIZONTAL_ALIGNMENT_LEFT, -1, PEN_SIZE).x) + 24.0)
		var px := cx + w * 0.5
		draw_rect(Rect2(px, 0, pw, TALL), UiStyle.PANEL)
		draw_rect(Rect2(px, 10, 1, TALL - 20.0), UiStyle.LINE)
		if _pen_live:
			draw_rect(Rect2(px, TALL - 4.0, pw, 4), UiStyle.BAD)
		W.mid(self, pf, PEN_SIZE, px + pw * 0.5, TALL * 0.5, _pen, UiStyle.BAD, HORIZONTAL_ALIGNMENT_CENTER)
	if _split_t > 0.0:
		_draw_split(cx, w)
	else:
		_draw_gaps(cx, w)
	if _note_a > 0.0 and _note_was != "":
		var nf := UiStyle.font("text", 16)
		var nw := minf(size.x, nf.get_string_size(_note_was, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 28.0)
		var y := TALL + ROW + 8.0
		draw_rect(Rect2(cx - nw * 0.5, y, nw, NOTE_H), Color(UiStyle.PANEL, UiStyle.PANEL.a * _note_a))
		W.mid(self, nf, 16, cx, y + NOTE_H * 0.5, _note_was, Color(UiStyle.TEXT, _note_a), HORIZONTAL_ALIGNMENT_CENTER, nw - 20.0)


## At a checkpoint the difference on green or red; at the end of a lap, or without a best run, the name and
## the time before it, together as wide as the clock.
func _draw_split(cx: float, w: float) -> void:
	var d: Variant = _split.get("delta")
	var label := String(_split.label)
	var a := clampf(_split_t / FADE, 0.0, 1.0)
	var long := d == null or label.begins_with("LAP")
	var fs := 21 if long else 23
	var f := UiStyle.font("display_bold", fs, 0.0, true)
	var lf := UiStyle.font("display", UiStyle.T_SMALL, 0.06)
	var cy := TALL + ROW * 0.5
	var ds := "" if d == null else UiFormat.delta(float(d))
	var dw := 0.0
	if d != null:
		dw = maxf(76.0, roundf(f.get_string_size(ds, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) + (20.0 if long else 26.0))
	var x := roundf(cx - dw * 0.5)
	if long:
		x = roundf(cx - w * 0.5)
		var ts := _split_time()
		var lw := lf.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.T_SMALL).x
		var tw := f.get_string_size(ts, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if ts != "" else -8.0
		var bw := maxf(w - dw, lw + tw + 26.0)
		var tx := x + (bw - lw - 8.0 - tw) * 0.5
		draw_rect(Rect2(x, TALL, bw, ROW), Color(UiStyle.PANEL, UiStyle.PANEL.a * a))
		W.mid(self, lf, UiStyle.T_SMALL, tx, cy, label, Color(UiStyle.TEXT_2, a))
		W.mid(self, f, fs, tx + lw + 8.0, cy, ts, Color(UiStyle.TEXT, a))
		x += bw
	if d != null:
		draw_rect(Rect2(x, TALL, dw, ROW), Color(UiStyle.GOOD if float(d) <= 0.0 else UiStyle.BAD, a))
		W.mid(self, f, fs, x + dw * 0.5, cy, ds, Color(UiStyle.BG_0, a), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_gaps(cx: float, w: float) -> void:
	var n := _gaps.size()
	if n == 0:
		return
	var fs := UiStyle.T_NAV
	var bold := UiStyle.font("display_bold", fs, 0.0, true)
	var name_f := UiStyle.font("display", fs, 0.02)
	var cy := TALL + ROW * 0.5
	var x := cx - w * 0.5
	var cw := (w - (n - 1) * 2.0) / n
	for g: Dictionary in _gaps:
		draw_rect(Rect2(x, TALL, cw, ROW), UiStyle.PLATE)
		draw_rect(Rect2(x, TALL, cw, 1), UiStyle.LINE)
		var gs := gap_text(float(g.gap))
		var gw := bold.get_string_size(gs, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var nw := name_f.get_string_size(String(g.name), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tx := x + (cw - (10.0 + 7.0 + nw + 8.0 + gw)) * 0.5
		W.wedge(self, Vector2(tx + 5.0, cy), 10.0, bool(g.up), UiStyle.TEXT_2)
		W.mid(self, name_f, fs, tx + 17.0, cy, String(g.name), UiStyle.TEXT_2)
		W.mid(self, bold, fs, tx + 17.0 + nw + 8.0, cy, gs, UiStyle.TEXT)
		x += cw + 2.0
