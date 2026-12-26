class_name UiField
extends Control
## field.gd (v7.3.0): a line to type a name in: a dark plate with the text cursor, its caption over it. The
## screen it is on calls begin() so that typing goes there, and leaves the letters alone while it does: the
## arrows up and down, Enter, Tab and Esc stay the screen's (ui/preset_screen.gd).
##   text      what is typed
##   takes     Callable(text) -> bool: a letter that makes it something it doesn't take isn't written
##   hint      what an empty line means, in grey
##   signal typed(text)

const W := preload("res://ui/widgets.gd")

signal typed(text: String)

var line: LineEdit
var takes := Callable()
var caption := "":
	set(v):
		caption = v
		queue_redraw()
var hint := "":
	set(v):
		line.placeholder_text = v
	get:
		return line.placeholder_text
var text := "":
	set(v):
		line.text = v
		_was = v
		line.caret_column = v.length()
	get:
		return line.text
## The keys are here: a white frame.
var focused := false:
	set(v):
		focused = v
		queue_redraw()
var _was := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size.y = 24.0 + 46.0
	line = UiStyle.line_edit(20)
	line.keep_editing_on_text_submit = true
	UiStyle.place(line, [0, 0, 1, 1], [14, 24, -14, 0])
	line.gui_input.connect(_on_line_input)
	line.text_changed.connect(_on_typed)
	add_child(line)


## Typing goes here from now on; what is there is marked, so the first letter replaces it.
func begin() -> void:
	if not line.is_visible_in_tree():
		return
	line.grab_focus()
	line.edit()
	line.caret_column = line.text.length()
	line.select_all()


func end() -> void:
	if line.has_focus():
		line.release_focus()


func _on_typed(t: String) -> void:
	if takes.is_valid() and t.length() > _was.length() and not bool(takes.call(t)):
		var c := maxi(0, line.caret_column - (t.length() - _was.length()))
		line.text = _was
		line.caret_column = c
		UiSound.play("ui_error")
		return
	_was = t
	typed.emit(t)


## (these keys are the screen's: the line would jump to its ends with them, or stop taking letters; left and
## right too while the frame is on something else)
func _on_line_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k != null and k.pressed and (k.keycode in [KEY_UP, KEY_DOWN, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_TAB] or (not focused and k.keycode in [KEY_LEFT, KEY_RIGHT])):
		line.accept_event()


func _draw() -> void:
	if caption != "":
		W.mid(self, UiStyle.font("display", UiStyle.T_SMALL, 0.08), UiStyle.T_SMALL, 0, 8, caption.to_upper(), UiStyle.TEXT if focused else UiStyle.TEXT_3)
	var r := Rect2(0, 24, size.x, size.y - 24.0)
	draw_rect(r, UiStyle.BG_2)
	if focused:
		W.ring(self, r, UiStyle.TEXT, false, 0.0, 2.0)
