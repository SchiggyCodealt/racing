class_name UiTower
extends Control
## tower.gd (v7.0.0): the table every page and the race display use, like a race's timing tower: rows of a
## name on the left and a number on the right over a dark panel.
##   rows   [{text, aside (more about it in grey behind it), value, dot (a medal), off (that medal isn't won:
##          a ring), tag (a number in a white block at the left; `quiet`: grey, without the block), bar (a
##          Color: the driver's), on (yellow), head (a small heading row), tone (the value's Color), tick, dim,
##          strike (the value struck through), chip ({text, back, ink}: a small block before the value), tip,
##          cols (short texts in columns COL_W, or `col_w`, wide before the value: a cup's places)}]
## The rows are for reading; a table you pick from is ui/kit/pick_list.gd.

const W := preload("res://ui/widgets.gd")

const COL_W := 58.0

var rows: Array = []:
	set(v):
		rows = v
		update_minimum_size()
		queue_redraw()
var row_h := 34.0:
	set(v):
		row_h = v
		update_minimum_size()
		queue_redraw()
var head_h := 30.0
var pad_x := 12.0
var font_size := UiStyle.T_ROW
var back := UiStyle.PANEL
var least_w := 240.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func height_of(r: Dictionary) -> float:
	return head_h if bool(r.get("head", false)) else row_h


func _get_minimum_size() -> Vector2:
	var h := 0.0
	for r: Dictionary in rows:
		h += height_of(r)
	return Vector2(least_w, h)


func _get_tooltip(p: Vector2) -> String:
	var y := 0.0
	for r: Dictionary in rows:
		y += height_of(r)
		if p.y < y:
			return String(r.get("tip", ""))
	return ""


func _draw() -> void:
	var y := 0.0
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, get_combined_minimum_size().y)), back)
	for k in rows.size():
		var r: Dictionary = rows[k]
		var h := height_of(r)
		draw_row(self, Rect2(0, y, size.x, h), r, k > 0 and not bool(rows[k - 1].get("on", false)), pad_x, font_size)
		y += h


## One row in `box` (also ui/kit/pick_list.gd's and the race display's).
static func draw_row(ci: CanvasItem, box: Rect2, r: Dictionary, line: bool, pad: float, fs: int) -> void:
	var on := bool(r.get("on", false))
	var cy := box.get_center().y
	if bool(r.get("head", false)):
		if line:
			ci.draw_rect(Rect2(box.position, Vector2(box.size.x, 1)), UiStyle.LINE)
		W.mid(ci, UiStyle.font("display", UiStyle.T_SMALL, 0.08), UiStyle.T_SMALL, box.position.x + pad, cy, String(r.text).to_upper(), UiStyle.TEXT_3)
		var hx := box.end.x - pad
		if String(r.get("value", "")) != "":
			W.mid(ci, UiStyle.font("display", UiStyle.T_SMALL, 0.02, true), UiStyle.T_SMALL, hx, cy, String(r.value), UiStyle.TEXT_2, HORIZONTAL_ALIGNMENT_RIGHT)
		_cols(ci, r, hx - float(r.get("value_w", 0.0)) - 10.0, cy, UiStyle.T_SMALL, UiStyle.TEXT_3)
		return
	if on:
		ci.draw_rect(box, UiStyle.ACCENT)
	elif line:
		ci.draw_rect(Rect2(box.position, Vector2(box.size.x, 1)), UiStyle.LINE)
	var x := box.position.x + pad
	if String(r.get("tag", "")) != "" and bool(r.get("quiet", false)):
		W.mid(ci, UiStyle.font("display", fs, 0.0, true), fs, box.position.x + box.size.y * 0.5, cy, String(r.tag), UiStyle.ACCENT_INK if on else UiStyle.TEXT_3, HORIZONTAL_ALIGNMENT_CENTER)
		x = box.position.x + box.size.y + 10.0
	elif String(r.get("tag", "")) != "":
		var tf := UiStyle.font("display_bold", fs, 0.0, true)
		var tw := box.size.y
		ci.draw_rect(Rect2(box.position, Vector2(tw, box.size.y)), UiStyle.TEXT)
		W.mid(ci, tf, fs, box.position.x + tw * 0.5, cy, String(r.tag), UiStyle.BG_0, HORIZONTAL_ALIGNMENT_CENTER)
		x = box.position.x + tw + 10.0
	if r.has("bar"):
		ci.draw_rect(Rect2(x, cy - 9.0, 5, 18), r.bar)
		x += 13.0
	if String(r.get("dot", "")) != "":
		var d := 14.0
		if on: # (a dark rim, or gold is lost on the yellow)
			ci.draw_circle(Vector2(x + d * 0.5, cy), d * 0.5 + 1.5, UiStyle.ACCENT_INK, true, -1.0, true)
		UiStyle.draw_medal(ci, Vector2(x + d * 0.5, cy), d, String(r.dot), bool(r.get("off", false)))
		x += d + 10.0
	var right := box.end.x - pad
	if bool(r.get("tick", false)):
		W.tick(ci, Vector2(right - 6.0, cy), 13.0, UiStyle.ACCENT_INK if on else UiStyle.GOOD)
		right -= 22.0
	var dim := bool(r.get("dim", false))
	var vink: Color = UiStyle.ACCENT_INK if on else (r.tone if r.has("tone") else (UiStyle.TEXT_3 if dim else UiStyle.TEXT))
	var vs := String(r.get("value", ""))
	if vs != "":
		var vf := UiStyle.font("display_bold", fs + 1, 0.0, true)
		var vw := W.mid(ci, vf, fs + 1, right, cy, vs, vink, HORIZONTAL_ALIGNMENT_RIGHT)
		if bool(r.get("strike", false)):
			ci.draw_line(Vector2(right - vw - 3.0, cy + 1.0), Vector2(right + 3.0, cy + 1.0), vink, 1.5)
		right -= maxf(vw, float(r.get("value_w", 0.0))) + 10.0
	elif r.has("value_w"): # (nothing there: the columns before it still line up)
		right -= float(r.value_w) + 10.0
	if r.has("chip"):
		var cf := UiStyle.font("display_bold", fs - 2, 0.0, true)
		var ct := String(r.chip.text)
		var cw := cf.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2).x + 12.0
		ci.draw_rect(Rect2(right - cw, cy - 10.0, cw, 20), r.chip.back)
		W.mid(ci, cf, fs - 2, right - cw * 0.5, cy, ct, r.chip.ink, HORIZONTAL_ALIGNMENT_CENTER)
		right -= cw + 8.0
	right = _cols(ci, r, right, cy, fs, UiStyle.ACCENT_INK if on else UiStyle.TEXT_2)
	x += 10.0 + W.mid(ci, UiStyle.font("display", fs), fs, x, cy, String(r.get("text", "")),
		UiStyle.ACCENT_INK if on else (UiStyle.TEXT_3 if dim else (UiStyle.TEXT if bool(r.get("me", false)) else UiStyle.TEXT_2)), HORIZONTAL_ALIGNMENT_LEFT, maxf(10.0, right - x))
	if String(r.get("aside", "")) != "" and right - x > 24.0:
		W.mid(ci, UiStyle.font("display", fs - 2), fs - 2, x, cy, String(r.aside), Color(UiStyle.ACCENT_INK, 0.7) if on else UiStyle.TEXT_3, HORIZONTAL_ALIGNMENT_LEFT, right - x)


## The row's short columns, the last one ending at `right`; returns where they start.
static func _cols(ci: CanvasItem, r: Dictionary, right: float, cy: float, fs: int, ink: Color) -> float:
	var cs: Array = r.get("cols", [])
	var cw := float(r.get("col_w", COL_W))
	for k in range(cs.size() - 1, -1, -1):
		W.mid(ci, UiStyle.font("display", fs, 0.0, true), fs, right - cw * 0.5, cy, String(cs[k]), ink, HORIZONTAL_ALIGNMENT_CENTER, cw - 4.0)
		right -= cw
	return right
