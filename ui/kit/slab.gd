class_name UiSlab
extends BaseButton
## slab.gd (v7.0.0): the leaning button. Its kinds:
##   main   the yellow one: the next step. A page has one at most, and Enter / A presses it from
##          anywhere on the page.
##   plain  dark: everything else you can press.
##   danger dark with red words: what can't be undone.
## It can show the key that presses it (`codes`: the keyboard's and the pad's; the pad's while the pad is
## what you used last: the group "ui_keys").
##
##   var b := UiSlab.make("Race", "main", ["Enter", "PadA"])
##   b.pressed.connect(...)

const W := preload("res://ui/widgets.gd")
const KeyCap := preload("res://ui/key_cap.gd")

var kind := "main":
	set(v):
		kind = v
		queue_redraw()
var text := "":
	set(v):
		text = v
		update_minimum_size()
		queue_redraw()
var font_size := UiStyle.T_MAIN
var tall := 58.0
var pad_x := 34.0
## the widest it may get: a longer text is written smaller (0: as wide as its text)
var most_w := 0.0
## [the keyboard's code, the pad's] ([] none)
var codes: Array = []
var focused := false:
	set(v):
		focused = v
		queue_redraw()
var _pad_mode := false


static func make(t: String, k: String = "main", key_codes: Array = []) -> UiSlab:
	var b := UiSlab.new()
	b.kind = k
	b.codes = key_codes
	if k != "main":
		b.font_size = UiStyle.T_NAV + 1
		b.pad_x = 26.0
	b.text = t
	return b


## A smaller one, for the end of a table's row or a panel.
static func small(t: String, key_codes: Array = []) -> UiSlab:
	var b := make(t, "plain", key_codes)
	b.font_size = UiStyle.T_ROW
	b.tall = 40.0
	b.pad_x = 20.0
	return b


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_to_group("ui_keys")


func show_pad(on: bool) -> void:
	_pad_mode = on
	update_minimum_size()
	queue_redraw()


func _spacing() -> float:
	return 0.07 if kind == "main" else 0.05


## The text's size: font_size, or what fits most_w.
func _size() -> int:
	if most_w <= 0.0:
		return font_size
	var c := _cap_w()
	return W.fit_size("display_bold", text.to_upper(), font_size, most_w - 2.0 * pad_x - (c + 14.0 if c > 0.0 else 0.0), 14, _spacing())


func _font() -> Font:
	return UiStyle.font("display_bold", _size(), _spacing())


## (one that can't be pressed shows no key; set `disabled` before `text`, which measures the button again)
func _cap() -> String:
	if codes.is_empty() or disabled:
		return ""
	return String(codes[1]) if _pad_mode and codes.size() > 1 else String(codes[0])


func _cap_w() -> float:
	var c := _cap()
	if c == "":
		return 0.0
	if c in ["PadA", "PadB", "PadX", "PadY"] or KeyCap.ARROW_CODES.has(c):
		return 22.0
	return maxf(22.0, UiStyle.text_width(KeyCap.name_of(c), "display", UiStyle.T_TINY, 0.02) + 12.0)


func _get_minimum_size() -> Vector2:
	var w := _font().get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, _size()).x + 2.0 * pad_x
	var c := _cap_w()
	return Vector2(ceilf(w + (c + 14.0 if c > 0.0 else 0.0)), tall)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT]:
		queue_redraw()


func _draw() -> void:
	var main := kind == "main" and not disabled
	var down := is_pressed()
	var hot := is_hovered() and not disabled
	var back := UiStyle.ACCENT if main else UiStyle.BG_3
	if hot:
		back = UiStyle.ACCENT_HI if main else UiStyle.BG_4
	if down and not disabled:
		back = UiStyle.ACCENT if main else UiStyle.BTN_ACTIVE
	if disabled:
		back = UiStyle.BG_2
	W.slab(self, Rect2(Vector2.ZERO, size), back)
	if focused:
		W.ring(self, Rect2(Vector2.ZERO, size), UiStyle.TEXT, true, 2.0)
	var ink := UiStyle.ACCENT_INK if main else (UiStyle.TEXT_3 if disabled else (UiStyle.BAD if kind == "danger" else UiStyle.TEXT))
	var cw := _cap_w()
	var fs := _size()
	var tw := _font().get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := (size.x - tw - (cw + 14.0 if cw > 0.0 else 0.0)) * 0.5
	W.mid(self, _font(), fs, x, size.y * 0.5, text.to_upper(), ink)
	if cw > 0.0:
		var c := _cap()
		var r := Rect2(x + tw + 14.0, size.y * 0.5 - 11.0, cw, 22.0)
		var cb := Color(UiStyle.ACCENT_INK, 0.17) if main else Color(1, 1, 1, 0.10)
		if c in ["PadA", "PadB", "PadX", "PadY"]:
			draw_circle(r.get_center(), 11.0, cb, true, -1.0, true)
		else:
			draw_rect(r, cb)
		if KeyCap.ARROW_CODES.has(c):
			W.arrow(self, r.get_center(), KeyCap.ARROWS[KeyCap.ARROW_CODES[c]], ink, 12.0)
		else:
			W.mid(self, UiStyle.font("display", UiStyle.T_TINY, 0.02), UiStyle.T_TINY, r.get_center().x, r.get_center().y, KeyCap.name_of(c), ink, HORIZONTAL_ALIGNMENT_CENTER)


## Enter / A on it.
func accept() -> bool:
	if disabled:
		UiSound.play("ui_error")
	else:
		pressed.emit()
	return true
