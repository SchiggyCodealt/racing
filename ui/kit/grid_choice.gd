class_name UiGridChoice
extends Control
## grid_choice.gd (v7.0.0): one of many, in rows: the paints and underglows as colours, the liveries as
## names. All four directions move the pick; a click picks.
##   options   [{id, text, swatch (a Color; a transparent one is "off": a struck-out cell)}]
##   signal changed(id)

const W := preload("res://ui/widgets.gd")

signal changed(id: Variant)

var options: Array = []:
	set(v):
		options = v
		update_minimum_size()
		queue_redraw()
var value: Variant = null:
	set(v):
		value = v
		queue_redraw()
var caption := "":
	set(v):
		caption = v
		queue_redraw()
var columns := 7
var cell_h := 38.0
var gap := 5.0
var disabled := false:
	set(v):
		disabled = v
		queue_redraw()
var focused := false:
	set(v):
		focused = v
		queue_redraw()
var _hot := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _rows() -> int:
	return ceili(options.size() / float(columns))


func _get_minimum_size() -> Vector2:
	return Vector2(columns * 40.0, 24.0 + _rows() * cell_h + maxf(0.0, _rows() - 1) * gap)


func cell(k: int) -> Rect2:
	var w := (size.x - (columns - 1) * gap) / columns
	return Rect2((k % columns) * (w + gap), 24.0 + (k / columns) * (cell_h + gap), w, cell_h)


func index_of(id: Variant) -> int:
	for k in options.size():
		if UiChoice.same(options[k].id, id):
			return k
	return -1


func _at(p: Vector2) -> int:
	for k in options.size():
		if cell(k).has_point(p):
			return k
	return -1


func pick(k: int) -> void:
	if k < 0 or k >= options.size() or disabled or UiChoice.same(options[k].id, value):
		return
	UiSound.play("ui_move")
	value = options[k].id
	changed.emit(value)


func nav(dir: String) -> bool:
	var k := index_of(value)
	var to := k
	match dir:
		"left": to = k - 1
		"right": to = k + 1
		"up": to = k - columns
		"down":
			to = k + columns
			if to >= options.size() and k / columns < _rows() - 1:
				to = options.size() - 1
	if to < 0 or to >= options.size():
		return dir == "left" or dir == "right"
	pick(to)
	return true


func focus_rect() -> Rect2:
	var s := get_global_transform().get_scale()
	var r := cell(maxi(0, index_of(value)))
	return Rect2(get_global_rect().position + r.position * s, r.size * s)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hot != -1:
		_hot = -1
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var k := _at((e as InputEventMouseMotion).position)
		if k != _hot:
			_hot = k
			queue_redraw()
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var k := _at((e as InputEventMouseButton).position)
		if k >= 0:
			accept_event()
			pick(k)


func _get_tooltip(p: Vector2) -> String:
	var k := _at(p)
	return String(options[k].get("tip", options[k].text)) if k >= 0 else ""


func _draw() -> void:
	var w := W.mid(self, UiStyle.font("display", UiStyle.T_SMALL, 0.08), UiStyle.T_SMALL, 0, 8, caption.to_upper(), UiStyle.TEXT if focused else UiStyle.TEXT_3)
	var on := index_of(value)
	if on >= 0:
		W.mid(self, UiStyle.font("display", UiStyle.T_BODY), UiStyle.T_BODY, w + 12.0, 8, String(options[on].text), UiStyle.TEXT)
	for k in options.size():
		var o: Dictionary = options[k]
		var r := cell(k)
		if o.has("swatch"):
			var c: Color = o.swatch
			draw_rect(r, UiStyle.BG_3 if c.a < 0.05 else c)
			if c.a < 0.05:
				draw_line(r.position + Vector2(10, r.size.y - 9), Vector2(r.end.x - 10, r.position.y + 9), UiStyle.TEXT_3, 2.0, true)
			if k == _hot and k != on:
				W.ring(self, r, Color(1, 1, 1, 0.5), false, -2.0, 2.0)
		else:
			draw_rect(r, UiStyle.ACCENT if k == on else (UiStyle.BG_4 if k == _hot else UiStyle.BG_3))
			W.mid(self, UiStyle.font("display_bold", UiStyle.T_BODY, 0.02), UiStyle.T_BODY, r.get_center().x, r.get_center().y, String(o.text),
				UiStyle.ACCENT_INK if k == on else UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 6.0)
		if k == on:
			W.ring(self, r, UiStyle.ACCENT, false, 0.0)
			if focused:
				W.ring(self, r, UiStyle.TEXT, false, 3.0, 2.0)
