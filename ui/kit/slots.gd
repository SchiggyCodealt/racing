class_name UiSlots
extends Control
## slots.gd (v7.3.0): a row of places to keep something in, each a button with its name and, small under it,
## what is in it. The one in use now is yellow; an empty one is grey and says what a press does while the
## mouse or the keys are on it. Left and right move the white frame along the row without pressing anything;
## Enter (A) or a click presses.
##   items     [{text, sub (the small line), on (in use now), empty, act (what a press does, in words), tip}]
##   caption   what the row is, in small capitals over it;  note  a line beside that, in the text's grey
##   signal pressed(k)

const W := preload("res://ui/widgets.gd")

signal pressed(k: int)

## The sizes a name is written in, and the widest it can be to fit a place at the smaller one.
const NAME := [17, 14]
const NAME_W := 82.0

var items: Array = []:
	set(v):
		items = v
		at = clampi(at, 0, maxi(0, items.size() - 1))
		queue_redraw()
var caption := "":
	set(v):
		caption = v
		update_minimum_size()
		queue_redraw()
var note := "":
	set(v):
		note = v
		queue_redraw()
var item_h := 46.0
var gap := 3.0
## The place the keys are on.
var at := 0
## The keys are in this row (the page): it starts at the place in use.
var focused := false:
	set(v):
		if v and not focused:
			for k in items.size():
				if bool(items[k].get("on", false)):
					at = k
					break
		focused = v
		queue_redraw()
var _hot := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN


## Can a place show `text` as its name in full?
static func fits(text: String) -> bool:
	return UiStyle.text_width(text, "display_bold", NAME[1], 0.02) <= NAME_W


func _cap_h() -> float:
	return 24.0 if caption != "" else 0.0


func _get_minimum_size() -> Vector2:
	return Vector2(0, _cap_h() + item_h)


func item_rect(k: int) -> Rect2:
	var w := (size.x - (items.size() - 1) * gap) / maxi(1, items.size())
	return Rect2(k * (w + gap), _cap_h(), w, item_h)


func _at(p: Vector2) -> int:
	for k in items.size():
		if item_rect(k).has_point(p):
			return k
	return -1


func press(k: int) -> void:
	if k >= 0 and k < items.size():
		at = k
		queue_redraw()
		pressed.emit(k)


func nav(dir: String) -> bool:
	if dir != "left" and dir != "right":
		return false
	var to := clampi(at + (1 if dir == "right" else -1), 0, maxi(0, items.size() - 1))
	if to != at:
		UiSound.play("ui_move")
		at = to
		queue_redraw()
	return true


func accept() -> bool:
	press(at)
	return true


## What Enter (A) does here, in words.
func enter_text() -> String:
	return String(items[at].get("act", "")) if at < items.size() else ""


## (the first arrow key after the mouse only shows which place the keys are on)
func wants_ring() -> bool:
	return true


func focus_rect() -> Rect2:
	var r := item_rect(at)
	var s := get_global_transform().get_scale()
	return Rect2(get_global_position() + r.position * s, r.size * s)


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
			press(k)


func _get_tooltip(p: Vector2) -> String:
	var k := _at(p)
	return String(items[k].get("tip", tooltip_text)) if k >= 0 else tooltip_text


func _draw() -> void:
	if caption != "":
		var w := W.mid(self, UiStyle.font("display", UiStyle.T_SMALL, 0.08), UiStyle.T_SMALL, 0, 8, caption.to_upper(), UiStyle.TEXT if focused else UiStyle.TEXT_3)
		if note != "":
			W.mid(self, UiStyle.font("text", UiStyle.T_SMALL), UiStyle.T_SMALL, w + 14.0, 8, note, UiStyle.TEXT_2, HORIZONTAL_ALIGNMENT_LEFT, maxf(20.0, size.x - w - 14.0))
	for k in items.size():
		var o: Dictionary = items[k]
		var r := item_rect(k)
		var on := bool(o.get("on", false))
		var empty := bool(o.get("empty", false))
		var here := k == _hot or (focused and k == at)
		draw_rect(r, UiStyle.ACCENT if on else (UiStyle.BG_4 if k == _hot else (UiStyle.BG_2 if empty else UiStyle.BG_3)))
		var text := String(o.act) if empty and here else String(o.text)
		var ink := UiStyle.ACCENT_INK if on else (UiStyle.TEXT_3 if empty and not here else UiStyle.TEXT)
		var sub := String(o.get("sub", ""))
		var c := r.get_center()
		var fs := W.fit_size("display_bold", text, NAME[0], r.size.x - 8.0, NAME[1], 0.02)
		W.mid(self, UiStyle.font("display_bold", fs, 0.02), fs, c.x, c.y if sub == "" else c.y - 8.0, text, ink, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 6.0)
		if sub != "":
			W.mid(self, UiStyle.font("display", UiStyle.T_TINY, 0.0, true), UiStyle.T_TINY, c.x, c.y + 11.0, sub, Color(UiStyle.ACCENT_INK, 0.72) if on else UiStyle.TEXT_3, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 4.0)
	if focused and at < items.size():
		W.ring(self, item_rect(at), UiStyle.TEXT, false, 1.0, 2.0)
