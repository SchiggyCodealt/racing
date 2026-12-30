class_name TimingTower
extends Control
## timing_tower.gd (v7.1.0; the standings alone since v6.20.0): the block at the top left of the race
## display: your place in yellow (P3) with the lap beside it, and under them, in a race with a grid, the
## standings in the way the F1 games show them: the places in white, then for every car its colour, the
## driver's three letters and the gap to the leader ("Leader" for the first, "+1.23", "+12.3" from ten
## seconds, "+1 lap" for a car that has finished with fewer laps, "OUT" for one that gave up; a chequered
## square marks a car that has finished). Your row is
## the yellow one. When the order changes the drivers slide to their new places, and one that gained or
## lost a place shows a green or red arrow for a moment. Without a grid only the lap shows, over the whole
## width. Drawn by hand; it never takes input.
##
## (v8.2) The seconds a driver got for being off the road stand in a small red block before the gap.
##
##   tower.show_lap(what, value, of)   "LAP", "2", "/3" · "TO GO", "2.4", " KM" · "FINISHED", "", ""
##   tower.show_board(board)           FieldRace.board(me) ({pos, rows: [{i, code, color, gap (s behind the
##                                     leader), down (laps), me, finished, dnf, pen}]} in race order); {} none
##   tower.advance(dt)                 the sliding and the arrows (the race display calls it every frame)
##   tower.head, tower.lines           what it shows as text, for tests: "LAP 2/3"; "1 BRA Leader", "2 YOU +0.85" ...

const W := preload("res://ui/widgets.gd")
const WIDTH := 216.0
const HEAD_H := 52.0       # your place and the lap
const PLACE_W := 64.0
const ROW_H := 30.0
const NUM_W := 30.0        # the white column with the places
const SLIDE := 12.0        # 1/s: how fast a driver closes on their place
const ARROW_TIME := 2.5    # s a gained / lost place shows its arrow

var rows: Array = []                 # [{i, code, color, gap_text, me, finished, dnf}] in race order
var place := 0                       # yours (0: no grid)
var lines := PackedStringArray()
var head := ""
var _lap: Array = ["LAP", "1", "/1"]
var _y: Dictionary = {}              # racer i -> the row's y now
var _place: Dictionary = {}          # racer i -> its place at the last board
var _arrow: Dictionary = {}          # racer i -> {dir: 1 gained / -1 lost, t}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _get_minimum_size() -> Vector2:
	return Vector2(WIDTH, HEAD_H + rows.size() * ROW_H)


## A gap to the leader: "+1.24", from ten seconds "+12.3".
static func gap_text(g: float) -> String:
	var a := maxf(0.0, g)
	return "+" + (("%.1f" % a) if a >= 10.0 else ("%.2f" % a))


func show_lap(what: String, value: String, of: String = "") -> void:
	var now := [what, value, of]
	if now == _lap:
		return
	_lap = now
	head = ("%s %s%s" % now).strip_edges()
	queue_redraw()


func show_board(board: Dictionary) -> void:
	var src: Array = board.get("rows", [])
	if src.is_empty():
		if not rows.is_empty():
			clear()
		return
	var n0 := rows.size()
	rows = []
	lines = PackedStringArray()
	place = int(board.get("pos", 1))
	var seen: Dictionary = {}
	for k in src.size():
		var d: Dictionary = src[k]
		var i := int(d.get("i", k))
		var down := int(d.get("down", 0))
		var txt := "Leader" if k == 0 else gap_text(float(d.get("gap", 0.0)))
		if bool(d.get("dnf", false)):
			txt = "OUT"
		elif down > 0:
			txt = "+%d lap%s" % [down, "" if down == 1 else "s"]
		rows.append({"i": i, "code": str(d.get("code", "")), "color": d.get("color", Color.WHITE), "gap_text": txt, "me": bool(d.get("me", false)),
			"finished": bool(d.get("finished", false)), "dnf": bool(d.get("dnf", false)), "pen": UiFormat.penalty(float(d.get("pen", 0.0)))})
		lines.append(("%d %s %s %s" % [k + 1, str(d.get("code", "")), txt, ("(%s)" % rows[k].pen) if rows[k].pen != "" else ""]).strip_edges())
		seen[i] = true
		if _place.has(i) and int(_place[i]) != k:
			_arrow[i] = {"dir": 1 if k < int(_place[i]) else -1, "t": ARROW_TIME}
		_place[i] = k
		if not _y.has(i):
			_y[i] = _row_y(k)
	for i: Variant in _y.keys():
		if not seen.has(i):
			_y.erase(i)
			_place.erase(i)
			_arrow.erase(i)
	if rows.size() != n0:
		update_minimum_size()
	queue_redraw()


## Forget the last race (the drivers start on their places again).
func clear() -> void:
	rows = []
	place = 0
	lines = PackedStringArray()
	_y.clear()
	_place.clear()
	_arrow.clear()
	update_minimum_size()
	queue_redraw()


func _row_y(k: int) -> float:
	return HEAD_H + k * ROW_H


func advance(dt: float) -> void:
	var moved := false
	for k in rows.size():
		var i: int = rows[k].i
		var want := _row_y(k)
		var y: float = _y.get(i, want)
		if absf(y - want) > 0.25:
			y = lerpf(y, want, minf(1.0, SLIDE * dt))
			moved = true
		else:
			y = want
		_y[i] = y
	for i: Variant in _arrow.keys():
		_arrow[i].t = float(_arrow[i].t) - dt
		if float(_arrow[i].t) <= 0.0:
			_arrow.erase(i)
		moved = true
	if moved:
		queue_redraw()


func _draw() -> void:
	# your place and the lap
	var x := 0.0
	if place > 0:
		x = PLACE_W
		draw_rect(Rect2(0, 0, PLACE_W, HEAD_H), UiStyle.ACCENT)
		var ps := "P%d" % place
		var fs := W.fit_size("display_bold", ps, 40, PLACE_W - 10.0, 24)
		W.mid(self, UiStyle.font("display_bold", fs), fs, PLACE_W * 0.5, HEAD_H * 0.5, ps, UiStyle.ACCENT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(Rect2(x, 0, WIDTH - x, HEAD_H), UiStyle.PLATE)
	W.mid(self, UiStyle.font("display", UiStyle.T_BODY, 0.08), UiStyle.T_BODY, x + 12.0, HEAD_H * 0.5, String(_lap[0]), UiStyle.TEXT_2)
	var right := WIDTH - 12.0
	var base := HEAD_H * 0.5 + 0.35 * 32.0
	var of := String(_lap[2])
	if of != "":
		var f2 := UiStyle.font("display", 21, 0.0, true)
		right -= f2.get_string_size(of, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		draw_string(f2, Vector2(right, base), of, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UiStyle.TEXT_3)
		right -= 1.0
	var f1 := UiStyle.font("display_bold", 32, 0.0, true)
	draw_string(f1, Vector2(right - f1.get_string_size(String(_lap[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x, base), String(_lap[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, UiStyle.TEXT)
	if rows.is_empty():
		return
	# the places
	var fs := UiStyle.T_ROW
	var bold := UiStyle.font("display_bold", fs, 0.0, true)
	draw_rect(Rect2(NUM_W, HEAD_H, WIDTH - NUM_W, rows.size() * ROW_H), UiStyle.PLATE)
	draw_rect(Rect2(0, HEAD_H, NUM_W, rows.size() * ROW_H), UiStyle.TEXT)
	for k in rows.size():
		W.mid(self, bold, fs, NUM_W * 0.5, _row_y(k) + ROW_H * 0.5, str(k + 1), UiStyle.BG_0, HORIZONTAL_ALIGNMENT_CENTER)
		draw_rect(Rect2(NUM_W, _row_y(k), WIDTH - NUM_W, 1), UiStyle.LINE)
	# the drivers; yours last, so it is on top while they slide past each other
	var me := -1
	for k in rows.size():
		if bool(rows[k].me):
			me = k
		else:
			_draw_row(k)
	if me >= 0:
		_draw_row(me)


func _draw_row(k: int) -> void:
	var r: Dictionary = rows[k]
	var y: float = roundf(float(_y.get(r.i, _row_y(k))))
	var cy := y + ROW_H * 0.5
	var me := bool(r.me)
	var dim := bool(r.dnf)
	if me:
		draw_rect(Rect2(NUM_W, y, WIDTH - NUM_W, ROW_H), UiStyle.ACCENT)
	var x := NUM_W + 8.0
	draw_rect(Rect2(x, cy - 9.0, 5, 18), W.bar_color(r.color))
	x += 13.0
	var ink := UiStyle.ACCENT_INK if me else (UiStyle.TEXT_3 if dim else UiStyle.TEXT)
	x += W.mid(self, UiStyle.font("display", UiStyle.T_NAV, 0.03), UiStyle.T_NAV, x, cy, String(r.code), ink) + 11.0
	# a place gained or lost
	if _arrow.has(r.i):
		var a: Dictionary = _arrow[r.i]
		var col: Color = UiStyle.ACCENT_INK if me else (UiStyle.GOOD if int(a.dir) > 0 else UiStyle.BAD)
		W.wedge(self, Vector2(x + 5.0, cy), 9.0, int(a.dir) > 0, Color(col, clampf(float(a.t) / 0.4, 0.0, 1.0)))
	var right := WIDTH - 10.0
	if bool(r.finished) and not dim:
		W.chequer(self, Vector2(right - 5.0, cy), 10.0)
		right -= 16.0
	right -= W.mid(self, UiStyle.font("display_bold", UiStyle.T_ROW, 0.0, true), UiStyle.T_ROW, right, cy, String(r.gap_text), ink, HORIZONTAL_ALIGNMENT_RIGHT) + 5.0
	if String(r.pen) != "":
		var pf := UiStyle.font("display_bold", UiStyle.T_TINY, 0.0, true)
		var pw := pf.get_string_size(String(r.pen), HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.T_TINY).x + 8.0
		if right - pw >= x: # (else there is an arrow, or no room: the results have it)
			draw_rect(Rect2(right - pw, cy - 9.0, pw, 18), UiStyle.BAD)
			W.mid(self, pf, UiStyle.T_TINY, right - pw * 0.5, cy, String(r.pen), UiStyle.BG_0, HORIZONTAL_ALIGNMENT_CENTER)
