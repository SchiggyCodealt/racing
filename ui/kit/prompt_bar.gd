class_name UiPromptBar
extends Control
## prompt_bar.gd (v7.0.0): the bar under every page: the keys that do something now and what they do, for
## the keyboard or the gamepad, whichever was used last. Every prompt can be clicked: that counts as its key.
##   prompts   [{keys: [codes: ui/menu_input.gd's names], pad: [codes], text}]; a prompt of arrow keys only
##             says what they move, and so does one with `press` "" (several keys that each do their own)
##   signal pressed_code(code)

const KeyCap := preload("res://ui/key_cap.gd")
const W := preload("res://ui/widgets.gd")

signal pressed_code(code: String)

var prompts: Array = []
var items: Array[Prompt] = []
## a short word at the right end (what the AI is doing, how many tracks are open)
var note_l: Label
var _row: HBoxContainer
var _pad := false


class Prompt extends BaseButton:
	const W := preload("res://ui/widgets.gd")
	var code := ""        # what a click presses ("" nothing)
	var text := ""
	var caps: HBoxContainer

	func _init(p_codes: Array, p_text: String, press: bool = true) -> void:
		focus_mode = Control.FOCUS_NONE
		text = p_text
		caps = UiStyle.hbox(5)
		caps.set_anchors_preset(Control.PRESET_FULL_RECT)
		for c: String in p_codes:
			caps.add_child(KeyCap.of(c))
			if press and code == "" and not KeyCap.ARROW_CODES.has(c) and c != "PadNav":
				code = c
		add_child(caps)
		if code != "":
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		else:
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func _get_minimum_size() -> Vector2:
		return Vector2(caps.get_combined_minimum_size().x + 8.0 + ceilf(UiStyle.text_width(text, "text", 16)), 22)

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT]:
			queue_redraw()

	func _draw() -> void:
		W.mid(self, UiStyle.font("text", 16), 16, caps.get_combined_minimum_size().x + 8.0, size.y * 0.5, text, UiStyle.TEXT if is_hovered() else UiStyle.TEXT_2)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.y = UiStyle.BOTTOM_H
	var bg := ColorRect.new()
	bg.color = UiStyle.BG_0
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_row = UiStyle.hbox(26)
	UiStyle.place(_row, [0, 0, 1, 1], [UiStyle.EDGE, 0, -UiStyle.EDGE, 0])
	add_child(_row)
	note_l = UiStyle.label("", "text", 16, UiStyle.TEXT_3)
	note_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	note_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	note_l.custom_minimum_size.x = 1
	_row.add_child(note_l)
	add_to_group("ui_keys")


func show_pad(on: bool) -> void:
	_pad = on
	_fill()


func show_prompts(list: Array, note: String = "") -> void:
	note_l.text = note
	if list == prompts:
		return
	prompts = list
	_fill()


func _fill() -> void:
	for p in items:
		_row.remove_child(p)
		p.queue_free()
	items.clear()
	for d: Dictionary in prompts:
		var codes: Array = d.get("pad", []) if _pad else d.get("keys", [])
		if codes.is_empty():
			continue
		var p := Prompt.new(codes, String(d.text), String(d.get("press", "-")) != "")
		if p.code != "":
			p.pressed.connect(func() -> void: pressed_code.emit(p.code))
		items.append(p)
		_row.add_child(p)
		_row.move_child(p, items.size() - 1)


## The prompt that says `text` (tests).
func prompt(text: String) -> Prompt:
	for p in items:
		if p.text == text:
			return p
	return null
