extends Control
## key_cap.gd
## ------------------------------------------------------------------
## A key as the prompts and buttons show it: a dark block with the key's name in Barlow Condensed, an
## arrow for the arrow keys (the fonts have no arrow glyphs), or a gamepad button (A, B, X, Y as round
## ones). KeyCap.make("Esc") / KeyCap.arrow("left") / KeyCap.of("PadA"); `ink_on`: the see-through cap on
## the yellow button. KeyCap.name_of() has the names of the codes ui/menu_input.gd uses.

const W := preload("res://ui/widgets.gd")
const ARROWS := {"up": 0.0, "down": PI, "left": -PI / 2, "right": PI / 2}
## The caps of the codes that aren't their own name ("KeyC" is C, "Digit1" is 1, "PadLB" is LB).
const NAMES := {"Escape": "Esc", "Enter": "Enter", "NumpadEnter": "Enter", "Space": "Space", "Backspace": "Back", "Backquote": "`", "Tab": "Tab",
	"Minus": "-", "Equal": "=", "Slash": "?", "ShiftLeft": "Shift", "PadStart": "Menu", "PadBack": "View", "PadNav": "D-pad"}
const ARROW_CODES := {"ArrowUp": "up", "ArrowDown": "down", "ArrowLeft": "left", "ArrowRight": "right"}

var text := "":
	set(v):
		text = v
		update_minimum_size()
		queue_redraw()
var arrow_dir := "":         # "", "up", "down", "left", "right"
	set(v):
		arrow_dir = v
		update_minimum_size()
		queue_redraw()
var round_ := false          # a gamepad's A, B, X or Y
var in_button := false       # (the old screens' flatter cap inside a button)
var ink_on := false          # on the yellow button: dark on a see-through block
var cap_h := 22.0
var font_size := UiStyle.T_TINY


static func make(t: String, h: float = 22.0, fs: int = UiStyle.T_TINY) -> Control:
	var k: Control = load("res://ui/key_cap.gd").new()
	k.cap_h = h
	k.font_size = fs
	k.text = t
	return k


static func arrow(dir: String) -> Control:
	var k: Control = load("res://ui/key_cap.gd").new()
	k.arrow_dir = dir
	return k


## The cap of code `code` (a key's or a pad button's: MenuInput's names).
static func of(code: String) -> Control:
	var k: Control = load("res://ui/key_cap.gd").new()
	k.show_code(code)
	return k


## The cap that sits inside a button.
static func in_btn(t: String) -> Control:
	var k: Control = load("res://ui/key_cap.gd").new()
	k.in_button = true
	k.cap_h = 20.0
	k.text = t
	return k


## What the cap of `code` says.
static func name_of(code: String) -> String:
	if NAMES.has(code):
		return NAMES[code]
	for pre: String in ["Key", "Digit", "Numpad", "Pad"]:
		if code.begins_with(pre):
			return code.trim_prefix(pre)
	return code


## (v7.1) How wide the cap of `code` is when draw_cap draws it ("" 0).
static func cap_width(code: String) -> float:
	if code == "":
		return 0.0
	if code in ["PadA", "PadB", "PadX", "PadY"] or ARROW_CODES.has(code):
		return 22.0
	return maxf(22.0, UiStyle.text_width(name_of(code), "display", UiStyle.T_TINY, 0.02) + 12.0)


## (v7.1) Draw the cap of `code` in a button or a row of a list: from x on, centred on height `cy`, its
## letters in `ink` on `back`.
static func draw_cap(ci: CanvasItem, x: float, cy: float, code: String, ink: Color, back: Color) -> void:
	var r := Rect2(x, cy - 11.0, cap_width(code), 22.0)
	if code in ["PadA", "PadB", "PadX", "PadY"]:
		ci.draw_circle(r.get_center(), 11.0, back, true, -1.0, true)
	else:
		ci.draw_rect(r, back)
	if ARROW_CODES.has(code):
		W.arrow(ci, r.get_center(), ARROWS[ARROW_CODES[code]], ink, 12.0)
	else:
		W.mid(ci, UiStyle.font("display", UiStyle.T_TINY, 0.02), UiStyle.T_TINY, r.get_center().x, cy, name_of(code), ink, HORIZONTAL_ALIGNMENT_CENTER)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func show_code(code: String) -> void:
	round_ = code in ["PadA", "PadB", "PadX", "PadY"]
	arrow_dir = ARROW_CODES.get(code, "")
	text = "" if arrow_dir != "" else name_of(code)


func _font() -> Font:
	return UiStyle.font("display", font_size, 0.02)


func _get_minimum_size() -> Vector2:
	if arrow_dir != "" or round_:
		return Vector2(cap_h, cap_h)
	if text == "":
		return Vector2.ZERO
	var w := _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 12.0
	return Vector2(maxf(cap_h, ceilf(w)), cap_h)


func _draw() -> void:
	if text == "" and arrow_dir == "":
		return
	var back := Color(UiStyle.ACCENT_INK, 0.17) if ink_on else (Color(1, 1, 1, 0.10) if in_button else UiStyle.BG_3)
	var ink := UiStyle.ACCENT_INK if ink_on else UiStyle.TEXT
	if round_:
		draw_circle(size * 0.5, cap_h * 0.5, back, true, -1.0, true)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), back)
	if arrow_dir != "":
		W.arrow(self, size * 0.5, ARROWS[arrow_dir], ink, 12.0)
		return
	W.mid(self, _font(), font_size, size.x * 0.5, size.y * 0.5, text, ink, HORIZONTAL_ALIGNMENT_CENTER)
