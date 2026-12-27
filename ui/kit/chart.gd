class_name UiChart
extends Control
## chart.gd (v7.2.0): how something grew, round after round: one line or two over the same scale, the one that
## counts white, the other grey. Its heading, the lines' names and their latest numbers stand over it; the
## mouse shows the numbers of any round.
##   title    the heading ("Score")
##   step     what the numbers under it count ("Generation")
##   lines    [{name, color}]
##   rows     [[round, the first line's value, the second one's ...], ...], oldest first
##   empty    what stands there before the first round is over
##   side     (v7.6.0) one more line on its own scale, thin, in its colour: {name, color, values [one per row],
##            fmt (value -> words)}; {} none. Its name and latest value stand in the plot's top left corner.
##   marks    (v7.6.0) rounds where something was changed: a thin line through the plot at each

const W := preload("res://ui/widgets.gd")

const HEAD_H := 30.0
const FOOT_H := 20.0
const LINE_W := 2.0
const DOT := 4.0

var title := ""
var step := ""
var lines: Array = []
var empty := ""
var side: Dictionary = {}:
	set(v):
		side = v
		queue_redraw()
var marks: Array = []:
	set(v):
		marks = v
		queue_redraw()
var rows: Array = []:
	set(v):
		rows = v
		if _hot >= rows.size():
			_hot = -1
		queue_redraw()
var _hot := -1       # the row under the mouse


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)


## The next clean number for a scale's step: 1, 2, 2.5 or 5 times a power of ten, at least `v`.
static func clean_step(v: float) -> float:
	if v <= 0.0:
		return 1.0
	var p := pow(10.0, floorf(log(v) / log(10.0) + 1e-9))
	for k: float in [1.0, 2.0, 2.5, 5.0, 10.0]:
		if k * p >= v - 1e-9 * p:
			return k * p
	return 10.0 * p


## The highest value of all lines.
func most() -> float:
	var m := 0.0
	for r: Array in rows:
		for k in range(1, r.size()):
			m = maxf(m, float(r[k]))
	return m


func _font(bold := false) -> Font:
	return UiStyle.font("display_bold" if bold else "display", UiStyle.T_TINY, 0.0, true)


## The part of the control the lines are drawn in, with a scale of `n` steps of `s`.
func _plot(s: float, n: int) -> Rect2:
	var w := 0.0
	for k in n + 1:
		w = maxf(w, _font().get_string_size(UiFormat.points(s * k), HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.T_TINY).x)
	return Rect2(w + 8.0, HEAD_H + 6.0, size.x - w - 8.0 - DOT - 2.0, size.y - HEAD_H - 6.0 - FOOT_H)


## The scale's step and how many of them: about one line every 34 px.
func grid() -> Array:
	var h := size.y - HEAD_H - 6.0 - FOOT_H
	var s := clean_step(maxf(most(), 1.0) / maxf(1.0, floorf(h / 34.0)))
	return [s, maxi(1, ceili(maxf(most(), 1.0) / s - 1e-6))]


func _x_of(r: Rect2, k: int) -> float:
	var a := float(rows[0][0])
	var b := float(rows[-1][0])
	return r.end.x if b <= a else r.position.x + r.size.x * (float(rows[k][0]) - a) / (b - a)


func _draw() -> void:
	# the heading, the names and the latest numbers
	W.mid(self, UiStyle.font("display_bold", 22, 0.03), 22, 0, HEAD_H * 0.5, title.to_upper(), UiStyle.TEXT)
	var x := size.x
	for k in range(lines.size() - 1, -1, -1):
		var vf := UiStyle.font("display_bold", UiStyle.T_ROW, 0.0, true)
		if not rows.is_empty():
			x -= W.mid(self, vf, UiStyle.T_ROW, x, HEAD_H * 0.5, UiFormat.points(float(rows[-1][k + 1])), UiStyle.TEXT, HORIZONTAL_ALIGNMENT_RIGHT) + 7.0
		x -= W.mid(self, UiStyle.font("text", UiStyle.T_SMALL), UiStyle.T_SMALL, x, HEAD_H * 0.5, String(lines[k].name), UiStyle.TEXT_2, HORIZONTAL_ALIGNMENT_RIGHT) + 7.0
		draw_rect(Rect2(x - 16.0, HEAD_H * 0.5 - 1.5, 16, 3), lines[k].color)
		x -= 16.0 + 18.0
	if rows.is_empty():
		W.mid(self, UiStyle.font("text", UiStyle.T_SMALL), UiStyle.T_SMALL, size.x * 0.5, (size.y + HEAD_H) * 0.5, empty, UiStyle.TEXT_2, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		return
	# the scale
	var g := grid()
	var s: float = g[0]
	var n: int = g[1]
	var r := _plot(s, n)
	for k in n + 1:
		var y := roundf(r.end.y - r.size.y * k / n) + 0.5
		draw_line(Vector2(r.position.x, y), Vector2(size.x, y), Color(1, 1, 1, 0.10 if k > 0 else 0.22), 1.0)
		W.mid(self, _font(), UiStyle.T_TINY, r.position.x - 8.0, y, UiFormat.points(s * k), UiStyle.TEXT_3, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_rounds(r)
	_draw_marks(r)
	_draw_side(r)
	# the lines, the first one on top, each ending in a dot
	for k in range(lines.size() - 1, -1, -1):
		var pts := points_of(k, r, s * n)
		if pts.size() > 1:
			draw_polyline(pts, lines[k].color, LINE_W, true)
		_dot(pts[-1], lines[k].color)
	if _hot >= 0:
		_draw_hot(r, s * n)


## Line `k`'s points in plot `r` (`top`: the scale's end): one for each pixel at most, for a long run the best
## of the first line's values there and the mean of the others'.
func points_of(k: int, r: Rect2, top: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var per := maxi(1, ceili(rows.size() / maxf(1.0, r.size.x)))
	var i := 0
	while i < rows.size():
		var to := mini(rows.size(), i + per)
		var v := 0.0
		for j in range(i, to):
			v = maxf(v, float(rows[j][k + 1])) if k == 0 else v + float(rows[j][k + 1]) / (to - i)
		out.append(Vector2(_x_of(r, to - 1), r.end.y - r.size.y * clampf(v / top, 0.0, 1.0)))
		i = to
	return out


## (v7.6.0) A thin line where something was changed.
func _draw_marks(r: Rect2) -> void:
	if rows.size() < 2:
		return
	var a := float(rows[0][0])
	var b := float(rows[-1][0])
	for m: Variant in marks:
		var v := float(m)
		if v < a or v > b:
			continue
		var x := roundf(r.position.x + r.size.x * (v - a) / (b - a)) + 0.5
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(UiStyle.ACCENT, 0.55), 1.0)


## (v7.6.0) The side line, on its own scale (its highest value a little under the top).
func _draw_side(r: Rect2) -> void:
	if side.is_empty() or rows.is_empty():
		return
	var vals: Array = side.values
	var top := 0.0
	for v: Variant in vals:
		top = maxf(top, float(v))
	if top <= 0.0 or vals.size() != rows.size():
		return
	top *= 1.15
	var pts := PackedVector2Array()
	var per := maxi(1, ceili(rows.size() / maxf(1.0, r.size.x)))
	var i := 0
	while i < rows.size():
		var to := mini(rows.size(), i + per)
		pts.append(Vector2(_x_of(r, to - 1), r.end.y - r.size.y * clampf(float(vals[to - 1]) / top, 0.0, 1.0)))
		i = to
	if pts.size() > 1:
		draw_polyline(pts, side.color, 1.5, true)
	# its name and latest value in the plot's top left corner
	var x := r.position.x + 8.0
	x += W.mid(self, UiStyle.font("text", UiStyle.T_TINY), UiStyle.T_TINY, x, r.position.y + 8.0, String(side.name), UiStyle.TEXT_2) + 5.0
	W.mid(self, UiStyle.font("display_bold", UiStyle.T_SMALL, 0.0, true), UiStyle.T_SMALL, x, r.position.y + 8.0, String(side.fmt.call(float(vals[-1]))), side.color)


func _dot(p: Vector2, c: Color) -> void:
	draw_circle(p, DOT + 2.0, UiStyle.BG_0, true, -1.0, true)
	draw_circle(p, DOT, c, true, -1.0, true)


## The rounds' numbers under the plot: the first, the last, and clean ones between as there is room.
func _draw_rounds(r: Rect2) -> void:
	var f := _font()
	var y := size.y - FOOT_H * 0.5 + 2.0
	var a := int(rows[0][0])
	var b := int(rows[-1][0])
	var last := str(b)
	var from := r.end.x - W.mid(self, f, UiStyle.T_TINY, r.end.x + DOT, y, last, UiStyle.TEXT_3, HORIZONTAL_ALIGNMENT_RIGHT) - 14.0
	if b <= a:
		return
	var to := r.position.x + W.mid(self, f, UiStyle.T_TINY, r.position.x, y, str(a), UiStyle.TEXT_3) + 14.0
	var every := maxi(1, int(clean_step((b - a) / maxf(1.0, floorf(r.size.x / 70.0)))))
	var g := (a / every + 1) * every
	while g < b:
		var gx := r.position.x + r.size.x * (g - a) / float(b - a)
		var w := f.get_string_size(str(g), HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.T_TINY).x * 0.5
		if gx - w > to and gx + w < from:
			W.mid(self, f, UiStyle.T_TINY, gx, y, str(g), UiStyle.TEXT_3, HORIZONTAL_ALIGNMENT_CENTER)
		g += every


## The round under the mouse: a line through the plot, a dot on each line, its numbers in a box beside it.
func _draw_hot(r: Rect2, top: float) -> void:
	var row: Array = rows[_hot]
	var x := _x_of(r, _hot)
	draw_line(Vector2(roundf(x) + 0.5, r.position.y), Vector2(roundf(x) + 0.5, r.end.y), UiStyle.TEXT_3, 1.0)
	for k in range(lines.size() - 1, -1, -1):
		_dot(Vector2(x, r.end.y - r.size.y * clampf(float(row[k + 1]) / top, 0.0, 1.0)), lines[k].color)
	var head := "%s %d" % [step, int(row[0])]
	var vf := UiStyle.font("display_bold", 16, 0.0, true)
	var nf := UiStyle.font("text", UiStyle.T_TINY)
	var vw := 0.0
	var w := UiStyle.text_width(head, "display", UiStyle.T_TINY, 0.04)
	for k in lines.size():
		vw = maxf(vw, vf.get_string_size(UiFormat.points(float(row[k + 1])), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
	for k in lines.size():
		w = maxf(w, 20.0 + vw + 8.0 + nf.get_string_size(String(lines[k].name), HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.T_TINY).x)
	var box := Rect2(x + 12.0, r.position.y, w + 20.0, 28.0 + 20.0 * lines.size())
	if box.end.x > size.x:
		box.position.x = x - 12.0 - box.size.x
	draw_rect(box, UiStyle.BG_3)
	W.mid(self, UiStyle.font("display", UiStyle.T_TINY, 0.04), UiStyle.T_TINY, box.position.x + 10.0, box.position.y + 13.0, head, UiStyle.TEXT_2)
	for k in lines.size():
		var y := box.position.y + 32.0 + 20.0 * k
		draw_rect(Rect2(box.position.x + 10.0, y - 1.5, 12, 3), lines[k].color)
		W.mid(self, vf, 16, box.position.x + 30.0, y, UiFormat.points(float(row[k + 1])), UiStyle.TEXT)
		W.mid(self, nf, UiStyle.T_TINY, box.position.x + 38.0 + vw, y, String(lines[k].name), UiStyle.TEXT_2)


## The round nearest to height x of the mouse.
func row_at(x: float) -> int:
	if rows.is_empty():
		return -1
	var g := grid()
	var r := _plot(g[0], g[1])
	var a := float(rows[0][0])
	var b := float(rows[-1][0])
	var want := a + (b - a) * clampf((x - r.position.x) / maxf(1.0, r.size.x), 0.0, 1.0)
	var lo := 0
	var hi := rows.size() - 1
	while hi - lo > 1: # (the rounds are in order)
		var m := (lo + hi) / 2
		if float(rows[m][0]) <= want:
			lo = m
		else:
			hi = m
	return lo if want - float(rows[lo][0]) <= float(rows[hi][0]) - want else hi


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var k := row_at((e as InputEventMouseMotion).position.x)
		if k != _hot:
			_hot = k
			queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hot != -1:
		_hot = -1
		queue_redraw()
