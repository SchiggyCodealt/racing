class_name UiSlider
extends Control
## slider.gd (v7.0.0): a volume from 0 to 100 % in tenths: ten leaning blocks and the number. Left and right
## (nav) step it, a click or a drag sets it.
##   signal changed(value)   0..1

const W := preload("res://ui/widgets.gd")
const STEP := 0.1
const TEXT_W := 62.0

signal changed(value: float)

var value := 0.8:
	set(v):
		value = snappedf(clampf(v, 0.0, 1.0), STEP)
		queue_redraw()
var focused := false:
	set(v):
		focused = v
		queue_redraw()
var _drag := false


func _init() -> void:
	custom_minimum_size = Vector2(300, 40)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Set it as the player would; says so when it moved.
func set_value(v: float) -> void:
	var old := value
	value = v
	if not is_equal_approx(old, value):
		changed.emit(value)


func text() -> String:
	return "%d %%" % roundi(value * 100.0) if value > 0.0 else "Off"


func nav(dir: String) -> bool:
	if dir != "left" and dir != "right":
		return false
	set_value(value + (STEP if dir == "right" else -STEP))
	return true


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = (e as InputEventMouseButton).pressed
		if _drag:
			set_value(value_at((e as InputEventMouseButton).position.x))
		accept_event()
	elif e is InputEventMouseMotion and _drag:
		set_value(value_at((e as InputEventMouseMotion).position.x))
		accept_event()


## The value a click at `x` means: the block under it (left of the first: nothing).
func value_at(x: float) -> float:
	return clampf(ceilf(x / (size.x - TEXT_W) * 10.0 - 0.2) / 10.0, 0.0, 1.0)


func _draw() -> void:
	var w := (size.x - TEXT_W) / 10.0
	var lit := roundi(value * 10.0)
	for k in 10:
		W.slab(self, Rect2(k * w + 2.0, size.y * 0.5 - 9.0, w - 4.0, 18), UiStyle.ACCENT if k < lit else UiStyle.BG_4)
	W.mid(self, UiStyle.font("display_bold", UiStyle.T_ROW, 0.0, true), UiStyle.T_ROW, size.x - 4.0, size.y * 0.5, text(),
		UiStyle.TEXT if value > 0.0 else UiStyle.TEXT_3, HORIZONTAL_ALIGNMENT_RIGHT)
	if focused:
		W.ring(self, Rect2(-6, 0, size.x + 6.0, size.y), UiStyle.TEXT, false, 0.0, 2.0)
