class_name UiNumSlider
extends Control
## num_slider.gd (v7.6.0): one setting with an exact value, in one row: its name at the left, a bar that fills
## from `lo` to `hi`, and the value at the right (`fmt` writes it). Left and right (nav) step it by `step`, a
## click or a drag sets it. At an end one more press goes on to what stands beside it. A mark on the bar shows the usual value (`usual`, NAN: none); the value is white
## where it differs from it. The page's training settings (ui/pages/train_page.gd, the Tune panel).
##   signal changed(value)

const W := preload("res://ui/widgets.gd")
const BAR_H := 10.0

signal changed(value: float)

var caption := "":
	set(v):
		caption = v
		queue_redraw()
var lo := 0.0
var hi := 1.0
var step := 0.1
var usual := NAN
## value -> its words ("12 %", "Off")
var fmt: Callable = func(v: float) -> String: return str(v)
var caption_w := 190.0
var text_w := 78.0
var disabled := false:
	set(v):
		disabled = v
		queue_redraw()
var value := 0.0:
	set(v):
		value = _snap(v)
		queue_redraw()
var focused := false:
	set(v):
		focused = v
		queue_redraw()
var _drag := false


static func make(cap: String, p_lo: float, p_hi: float, p_step: float, p_fmt: Callable = Callable(), p_usual: float = NAN) -> UiNumSlider:
	var s := UiNumSlider.new()
	s.caption = cap
	s.lo = p_lo
	s.hi = p_hi
	s.step = p_step
	s.usual = p_usual
	if p_fmt.is_valid():
		s.fmt = p_fmt
	return s


func _init() -> void:
	custom_minimum_size = Vector2(300, 34)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _snap(v: float) -> float:
	v = clampf(v, lo, hi)
	return clampf(lo + roundf((v - lo) / step) * step, lo, hi) if step > 0.0 else v


## Set it as the player would; says so when it moved.
func set_value(v: float) -> void:
	if disabled:
		return
	var old := value
	value = v
	if not is_equal_approx(old, value):
		changed.emit(value)


func text() -> String:
	return String(fmt.call(value))


func nav(dir: String) -> bool:
	if dir != "left" and dir != "right":
		return false
	if disabled or (dir == "right" and value >= hi) or (dir == "left" and value <= lo):
		return false # (at its end: the highlight goes on to what stands beside it)
	set_value(value + (step if dir == "right" else -step))
	return true


## The bar's rectangle.
func bar_rect() -> Rect2:
	return Rect2(caption_w, size.y * 0.5 - BAR_H * 0.5, maxf(20.0, size.x - caption_w - text_w - 10.0), BAR_H)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = (e as InputEventMouseButton).pressed
		if _drag:
			set_value(value_at((e as InputEventMouseButton).position.x))
		accept_event()
	elif e is InputEventMouseMotion and _drag:
		set_value(value_at((e as InputEventMouseMotion).position.x))
		accept_event()


## The value a click at `x` means.
func value_at(x: float) -> float:
	var r := bar_rect()
	return lo + (hi - lo) * clampf((x - r.position.x) / r.size.x, 0.0, 1.0)


func _share(v: float) -> float:
	return clampf((v - lo) / (hi - lo), 0.0, 1.0) if hi > lo else 0.0


func _draw() -> void:
	var cy := size.y * 0.5
	var dim := UiStyle.TEXT_3 if disabled else UiStyle.TEXT_2
	W.mid(self, UiStyle.font("text", UiStyle.T_SMALL), UiStyle.T_SMALL, 0.0, cy, caption, dim, HORIZONTAL_ALIGNMENT_LEFT, caption_w - 8.0)
	var r := bar_rect()
	W.slab(self, r, UiStyle.BG_4)
	var fill := Rect2(r.position, Vector2(r.size.x * _share(value), r.size.y))
	if fill.size.x > 1.0:
		W.slab(self, fill, UiStyle.TEXT_3 if disabled else UiStyle.ACCENT)
	if not is_nan(usual):
		var ux := roundf(r.position.x + r.size.x * _share(usual)) + 0.5
		draw_line(Vector2(ux, r.position.y - 4.0), Vector2(ux, r.end.y + 4.0), UiStyle.TEXT, 2.0)
	var off := not is_nan(usual) and not is_equal_approx(value, usual)
	W.mid(self, UiStyle.font("display_bold", UiStyle.T_ROW, 0.0, true), UiStyle.T_ROW, size.x - 2.0, cy, text(),
		UiStyle.TEXT if off and not disabled else dim, HORIZONTAL_ALIGNMENT_RIGHT)
	if focused:
		W.ring(self, Rect2(-6, 0, size.x + 8.0, size.y), UiStyle.TEXT, false, 0.0, 2.0)
