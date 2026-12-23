class_name UiChoice
extends Control
## choice.gd (v7.0.0): one of a few, side by side: an AI level, the tyres, on or off. The picked one is
## yellow; left and right (nav) or a click change it.
##   options   [{id, text, sub (a small second line), off (it can't be picked), swatch (a Color), tip}]
##   value     the picked option's id
##   caption   what it is, in small capitals over it ("" none)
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
		update_minimum_size()
		queue_redraw()
## a line beside the caption, in the text's grey
var note := "":
	set(v):
		note = v
		queue_redraw()
var item_h := 44.0
var pad_x := 16.0
var font_size := UiStyle.T_ROW
var gap := 3.0
## every option as wide as the widest (false: each as wide as its text)
var even := true
## the least width of an option
var least_w := 0.0
## fill the control's whole width
var stretch := false
## the picked one is white, not yellow (a page's own tabs, where another yellow says what is next)
var quiet := false
## (v7.2.0) at the row's end one more press goes on to what stands beside it (a held arrow stops there)
var leads_on := false
var disabled := false:
	set(v):
		disabled = v
		mouse_default_cursor_shape = Control.CURSOR_ARROW if v else Control.CURSOR_POINTING_HAND
		queue_redraw()
var focused := false:
	set(v):
		focused = v
		queue_redraw()
var _hot := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN


static func make(cap: String, opts: Array, v: Variant) -> UiChoice:
	var c := UiChoice.new()
	c.caption = cap
	c.options = opts
	c.value = v
	return c


## Is `a` the option `b`? (names and numbers can be mixed: "auto", 0.9)
static func same(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(float(a), float(b))
	return typeof(a) == typeof(b) and a == b


## On / Off.
static func toggle(cap: String, on: bool) -> UiChoice:
	return make(cap, [{"id": true, "text": "On"}, {"id": false, "text": "Off"}], on)


func _cap_h() -> float:
	return 24.0 if caption != "" else 0.0


func _font() -> Font:
	return UiStyle.font("display_bold", font_size, 0.02)


func _sub_font() -> Font:
	return UiStyle.font("display", UiStyle.T_TINY, 0.0, true)


func _own_w(o: Dictionary) -> float:
	var w := _font().get_string_size(String(o.text), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if String(o.get("sub", "")) != "":
		w = maxf(w, _sub_font().get_string_size(String(o.sub), HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.T_TINY).x)
	if o.has("swatch"):
		w += (20.0 if String(o.text) != "" else 16.0)
	return maxf(least_w, ceilf(w) + 2.0 * pad_x)


func _widths() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var most := 0.0
	for o: Dictionary in options:
		var w := _own_w(o)
		out.append(w)
		most = maxf(most, w)
	var n := options.size()
	if n == 0:
		return out
	if stretch and size.x > 0.0:
		var w := (size.x - (n - 1) * gap) / n
		if even or most <= w:
			for k in n:
				out[k] = w
			return out
		# (their own widths, the room left shared out)
		var sum := 0.0
		for x in out:
			sum += x
		var more := (size.x - (n - 1) * gap - sum) / n
		for k in n:
			out[k] += more
		return out
	if even:
		for k in n:
			out[k] = most
	return out


## Where option `k` is, in the control.
func item_rect(k: int) -> Rect2:
	var ws := _widths()
	var x := 0.0
	for i in k:
		x += ws[i] + gap
	return Rect2(x, _cap_h(), ws[k], item_h) if k >= 0 and k < ws.size() else Rect2()


func _get_minimum_size() -> Vector2:
	var most := 0.0
	var sum := 0.0
	for o: Dictionary in options:
		var w := _own_w(o)
		most = maxf(most, w)
		sum += w
	var n := options.size()
	if stretch:
		return Vector2(0, _cap_h() + item_h)
	return Vector2((most * n if even else sum) + maxf(0.0, n - 1) * gap, _cap_h() + item_h)


func index_of(id: Variant) -> int:
	for k in options.size():
		if same(options[k].id, id):
			return k
	return -1


func _at(p: Vector2) -> int:
	for k in options.size():
		if item_rect(k).has_point(p):
			return k
	return -1


func _can(k: int) -> bool:
	return k >= 0 and k < options.size() and not bool(options[k].get("off", false)) and not disabled


## Pick option `k` as if it was clicked.
func pick(k: int) -> void:
	if not _can(k):
		if k >= 0 and k < options.size():
			UiSound.play("ui_error")
		return
	if same(options[k].id, value):
		return
	UiSound.play("ui_move")
	value = options[k].id
	changed.emit(value)


func nav(dir: String) -> bool:
	if dir != "left" and dir != "right":
		return false
	var k := index_of(value)
	var step := 1 if dir == "right" else -1
	var to := k + step
	while to >= 0 and to < options.size() and not _can(to):
		to += step
	if to < 0 or to >= options.size():
		return not leads_on # (the end: stay)
	pick(to)
	return true


func focus_rect() -> Rect2:
	var r := get_global_rect()
	var s := get_global_transform().get_scale()
	return Rect2(r.position + Vector2(0, _cap_h() * s.y), r.size - Vector2(0, _cap_h() * s.y))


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
	return String(options[k].get("tip", tooltip_text)) if k >= 0 else tooltip_text


func _draw() -> void:
	if caption != "":
		var w := W.mid(self, UiStyle.font("display", UiStyle.T_SMALL, 0.08), UiStyle.T_SMALL, 0, 8, caption.to_upper(), UiStyle.TEXT if focused else UiStyle.TEXT_3)
		if note != "":
			W.mid(self, UiStyle.font("text", UiStyle.T_SMALL), UiStyle.T_SMALL, w + 14.0, 8, note, UiStyle.TEXT_2, HORIZONTAL_ALIGNMENT_LEFT, maxf(20.0, size.x - w - 14.0))
	var f := _font()
	for k in options.size():
		var o: Dictionary = options[k]
		var r := item_rect(k)
		var on: bool = same(o.id, value) and not disabled
		var off := not _can(k)
		var back := UiStyle.BG_3
		if on:
			back = UiStyle.TEXT if quiet else UiStyle.ACCENT
		elif off:
			back = Color(UiStyle.BG_2, 0.9)
		elif k == _hot:
			back = UiStyle.BG_4
		draw_rect(r, back)
		var ink := UiStyle.ACCENT_INK if on else (Color(UiStyle.TEXT_3, 0.75) if off else UiStyle.TEXT)
		var sub := String(o.get("sub", ""))
		var cx := r.get_center().x
		var cy := r.get_center().y
		var ty := cy if sub == "" else cy - 8.0
		if o.has("swatch"):
			var tw := f.get_string_size(String(o.text), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var sx := cx - (tw + (20.0 if tw > 0.0 else 16.0)) * 0.5
			draw_rect(Rect2(sx, ty - 8.0, 16, 16), Color(0, 0, 0, 0.55))
			draw_rect(Rect2(sx + 1.0, ty - 7.0, 14, 14), o.swatch)
			W.mid(self, f, font_size, sx + 22.0, ty, String(o.text), ink)
		else:
			W.mid(self, f, font_size, cx, ty, String(o.text), ink, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 6.0)
		if sub != "":
			W.mid(self, _sub_font(), UiStyle.T_TINY, cx, cy + 10.0, sub, Color(UiStyle.ACCENT_INK, 0.72) if on else (Color(UiStyle.TEXT_3, 0.75) if off else UiStyle.TEXT_3), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 6.0)
	if focused:
		W.ring(self, Rect2(0, _cap_h(), size.x, item_h), UiStyle.TEXT, false, 2.0)
