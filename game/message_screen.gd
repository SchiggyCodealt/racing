class_name MessageScreen
extends UiBand
## message_screen.gd (v7.0.0: on ui/kit/band.gd): what the game has to say ("Network loaded", "Not enough
## money") or asks ("Buy the Kestrel?"), over the menu.
##   show_message(title, text)                       one button, OK
##   ask(title, text, yes_text, on_yes, danger)      the yes button runs `on_yes`; Cancel only closes
## Enter, Space or A presses the button that is lit (yes; for a `danger` question, something that can't be
## undone, Cancel), left and right move between them, Esc, Backspace or B cancels.

var _yes: UiSlab
var _ok: UiSlab
var _on_yes: Callable = Callable()
var _on := 0          # the button Enter presses: 0 yes, 1 the other one


func _init() -> void:
	super()
	body.add_child(UiStyle.gap(0, 26))
	var row := UiStyle.hbox(10)
	row.add_child(UiStyle.gap(0))
	_yes = UiSlab.make("", "main", ["Enter", "PadA"])
	_yes.tall = 52.0
	_yes.font_size = 24
	_yes.visible = false
	_yes.pressed.connect(confirm)
	row.add_child(_yes)
	_ok = UiSlab.make("OK", "main", ["Enter", "PadA"])
	_ok.tall = 52.0
	_ok.font_size = 24
	_ok.pressed.connect(func() -> void:
		UiSound.play("ui_back")
		close())
	row.add_child(_ok)
	body.add_child(row)


## Show `words` under `title` (in place of a message that is still open).
func show_message(title: String, words: String) -> void:
	set_texts(title, words)
	_on_yes = Callable()
	_yes.visible = false
	_dress(_ok, "main", "OK", ["Enter", "PadA"])
	_light(1, false)
	open()


## Ask: `yes_text` on the button that calls `on_yes` (after closing), Cancel beside it.
func ask(title: String, words: String, yes_text: String, on_yes: Callable, danger: bool = false) -> void:
	set_texts(title, words)
	_on_yes = on_yes
	_yes.visible = true
	_dress(_yes, "danger" if danger else "main", yes_text, [])
	_dress(_ok, "main" if danger else "plain", "Cancel", [])
	_light(1 if danger else 0, false)
	open()


func _dress(b: UiSlab, kind: String, text: String, codes: Array) -> void:
	b.kind = kind
	b.codes = codes
	b.text = text


## Enter presses button `k` now (its key moves there with it).
func _light(k: int, ring: bool) -> void:
	_on = k
	_yes.focused = ring and k == 0
	_ok.focused = ring and k == 1
	if _yes.visible:
		_dress(_yes, _yes.kind, _yes.text, ["Enter", "PadA"] if k == 0 else [])
		_dress(_ok, _ok.kind, _ok.text, ["Enter", "PadA"] if k == 1 else ["Escape", "PadB"])


## True while a question (ask) is open.
var asking: bool:
	get:
		return visible and _yes.visible


## The yes button: closes and runs its callback.
func confirm() -> void:
	UiSound.play("ui_confirm")
	var cb := _on_yes
	_on_yes = Callable()
	close()
	if cb.is_valid():
		cb.call()


## The words shown (tests).
func text() -> String:
	return text_l.text


## Keys and pad while it is open (the game hands over its input).
func handle_keys(inp: Object) -> void:
	follow_pad(inp, [_yes, _ok])
	var d := UiPage.direction(inp)
	if asking and (d == "left" or d == "right"):
		UiSound.play("ui_move")
		_light(0 if d == "left" else 1, true)
	elif inp.consume(["menu_accept"] + UiPage.GO):
		if asking and _on == 0:
			inp.clear_pressed()
			confirm()
			return
		UiSound.play("ui_back")
		close()
	elif inp.consume(["menu_back", "menu", "PadStart"] + UiPage.BACK):
		UiSound.play("ui_back")
		close()
	inp.clear_pressed()
