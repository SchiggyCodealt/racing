class_name UiPickList
extends Control
## pick_list.gd (v7.0.0): a table you pick a row from (the garage's parts, the settings' pages): rows as
## ui/kit/tower.gd draws them, plus for a part its levels as small blocks (`pips`: [bought, of how many])
## and `sub` (it belongs to the row above: indented with a corner line). Up and down (nav) or a click
## pick; Enter or a click on the picked one chooses it.
##   signal picked(i), signal chosen(i)
## (v7.1) A list of things to do (`commands`: the pause menu): the mouse over a row picks it, one click
## chooses it, up from the first goes to the last, and a row can show the key that does it at its right
## (`codes`: [the keyboard's, the pad's]).

const W := preload("res://ui/widgets.gd")
const Tower := preload("res://ui/kit/tower.gd")
const KeyCap := preload("res://ui/key_cap.gd")

signal picked(i: int)
signal chosen(i: int)

var rows: Array = []:
	set(v):
		rows = v
		update_minimum_size()
		queue_redraw()
var at := 0:
	set(v):
		at = v
		queue_redraw()
var row_h := 33.0:
	set(v):
		row_h = v
		update_minimum_size()
		queue_redraw()
var value_w := 80.0
var pad_x := 12.0
var font_size := UiStyle.T_ROW
var back := UiStyle.PANEL
var focused := false:
	set(v):
		focused = v
		queue_redraw()
## a list of things to do, not of things to look at (see the header)
var commands := false
var _hot := -1
var _pad_mode := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_to_group("ui_keys")


func show_pad(on: bool) -> void:
	_pad_mode = on
	queue_redraw()


func _get_minimum_size() -> Vector2:
	return Vector2(240, rows.size() * row_h)


func row_rect(k: int) -> Rect2:
	return Rect2(0, k * row_h, size.x, row_h)


func pick(k: int) -> void:
	if k < 0 or k >= rows.size() or k == at:
		return
	UiSound.play("ui_move")
	at = k
	picked.emit(k)


func nav(dir: String) -> bool:
	if dir != "up" and dir != "down":
		return false
	var to := at + (1 if dir == "down" else -1)
	if commands:
		to = posmod(to, maxi(1, rows.size()))
	if to < 0 or to >= rows.size():
		return false
	pick(to)
	return true


## A list that goes round is at its end in direction `dir`: only a new press goes on from there.
func at_end(dir: String) -> bool:
	return commands and (dir == "up" and at == 0 or dir == "down" and at == rows.size() - 1)


func accept() -> bool:
	chosen.emit(at)
	return true


func wants_ring() -> bool:
	return false


func focus_rect() -> Rect2:
	var s := get_global_transform().get_scale()
	var r := row_rect(at)
	return Rect2(get_global_rect().position + r.position * s, r.size * s)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hot != -1:
		_hot = -1
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var k := int((e as InputEventMouseMotion).position.y / row_h)
		if k != _hot:
			_hot = k
			queue_redraw()
			if commands:
				pick(k)
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var k := int((e as InputEventMouseButton).position.y / row_h)
		if k >= 0 and k < rows.size():
			accept_event()
			if k == at or commands:
				at = k
				chosen.emit(k)
			else:
				pick(k)


func _get_tooltip(p: Vector2) -> String:
	var k := int(p.y / row_h)
	return String(rows[k].get("tip", "")) if k >= 0 and k < rows.size() else ""


func _draw() -> void:
	draw_rect(Rect2(0, 0, size.x, rows.size() * row_h), back)
	for k in rows.size():
		var r: Dictionary = (rows[k] as Dictionary).duplicate()
		var box := row_rect(k)
		var on := k == at
		if k == _hot and not on:
			draw_rect(box, Color(1, 1, 1, 0.06))
		r["on"] = on
		var pips: Array = r.get("pips", [])
		if pips.is_empty() and not bool(r.get("sub", false)):
			Tower.draw_row(self, box, r, k > 0 and k - 1 != at, pad_x, font_size)
			var codes: Array = r.get("codes", [])
			if not codes.is_empty():
				var c := String(codes[1]) if _pad_mode and codes.size() > 1 else String(codes[0])
				KeyCap.draw_cap(self, size.x - pad_x - KeyCap.cap_width(c), box.get_center().y, c, UiStyle.ACCENT_INK if on else UiStyle.TEXT_2,
					Color(UiStyle.ACCENT_INK, 0.17) if on else Color(1, 1, 1, 0.10))
			continue
		var dim := bool(r.get("dim", false))
		if on:
			draw_rect(box, UiStyle.ACCENT)
		elif k > 0 and k - 1 != at:
			draw_rect(Rect2(box.position, Vector2(box.size.x, 1)), UiStyle.LINE)
		var ink := UiStyle.ACCENT_INK if on else (UiStyle.TEXT_3 if dim else UiStyle.TEXT_2)
		var cy := box.get_center().y
		var x := pad_x
		if bool(r.get("sub", false)): # (the corner that ties it to the part above)
			var c := Color(ink, 0.55)
			draw_line(Vector2(x + 5.0, box.position.y + 5.0), Vector2(x + 5.0, cy), c, 1.5)
			draw_line(Vector2(x + 5.0, cy), Vector2(x + 14.0, cy), c, 1.5)
			x += 24.0
		var right := size.x - pad_x
		W.mid(self, UiStyle.font("display_bold", font_size, 0.0, true), font_size, right, cy, String(r.get("value", "")),
			UiStyle.ACCENT_INK if on else (r.tone if r.has("tone") else (UiStyle.TEXT_3 if dim else UiStyle.TEXT)), HORIZONTAL_ALIGNMENT_RIGHT, value_w)
		right -= value_w + 10.0
		if pips.size() == 2:
			var n := int(pips[1])
			var w := n * 9.0 + (n - 1) * 2.0
			for i in n:
				var full := i < int(pips[0])
				var pc := Color(UiStyle.ACCENT_INK, 1.0 if full else 0.24) if on else (UiStyle.TEXT if full else Color(1, 1, 1, 0.18))
				draw_rect(Rect2(right - w + i * 11.0, cy - 6.0, 9, 12), pc)
			right -= w + 10.0
		W.mid(self, UiStyle.font("display", font_size), font_size, x, cy, String(r.get("text", "")), ink, HORIZONTAL_ALIGNMENT_LEFT, maxf(10.0, right - x))
	if focused and at >= 0 and at < rows.size():
		pass # (the yellow row shows where the keys are)
