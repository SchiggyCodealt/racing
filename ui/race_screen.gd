class_name RaceScreen
extends "res://ui/dialog_screen.gd"
## race_screen.gd (v6.42.0): the race page, over the menu. It opens when you pick the track you have
## selected (a click on its tile, Enter, the menu's RACE button or the pad's A), and it is where the
## kind of race is chosen; the car page (ui/car_screen.gd) comes next, over it, and its Back returns here.
## - A line saying which track (`event_text`, set by the menu).
## - One card per kind of race, like the car page's car cards: Time trial (with the best-run ghost
##   option), Race the AI, Race the field and Watch the AI; each with what it is and its button.
## - The AI driver row under them (an AI level, Rookie to Elite, or My AI) with what it does on this
##   track: it sets the AI for Race the AI, Race the field and Watch the AI.
## The buttons and the AI row are the menu's own (MainMenu builds them and keeps them up to date and
## wired); this page lays them out and moves the highlight.
##
## Keys: 1-4 that card's race, arrows / WASD move the highlight (the cards, the ghost option, the AI
## levels), Enter or Space presses it (Time trial when the page opens), Esc or Backspace goes back to the
## tracks. Gamepad: the d-pad / stick moves, A presses, B goes back.

const PadRing := preload("res://ui/pad_ring.gd")
const PadNav := preload("res://ui/pad_nav.gd")
const CARD_KEYS := [["Digit1", "Numpad1"], ["Digit2", "Numpad2"], ["Digit3", "Numpad3"], ["Digit4", "Numpad4"]]

## Which track, e.g. "12 Seaside Stunts · Sprint · 3.02 km".
var event_text := "":
	set(v):
		event_text = v
		if _event_l != null:
			_event_l.text = v
var cards_grid: GridContainer
## the cards: [{panel, button, extra}] in order (1-4)
var cards: Array = []
## the AI driver row's column (caption, levels, what it does)
var ai_box: VBoxContainer
var hint: Label
var _event_l: Label
var _ring: Control
var _at: Control = null   # the control the highlight is on
var _boxes := {}          # the card styles: normal, picked


func _init() -> void:
	super("Choose your race")
	name = "RaceScreen"
	max_width = 1040.0
	close_button.tooltip_text = "Back to the tracks"
	(close_button.get_meta("label") as Label).text = "Back"
	_event_l = UiStyle.label("", "text", UiStyle.FS_M, UiStyle.TEXT_2, 0.0, false, false, false, 22)
	_event_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_event_l.custom_minimum_size.x = 1
	var em := UiStyle.margin([0, UiStyle.S1, 0, UiStyle.S4])
	em.add_child(_event_l)
	body.add_child(em)
	cards_grid = GridContainer.new()
	cards_grid.columns = 2
	cards_grid.add_theme_constant_override("h_separation", UiStyle.S2)
	cards_grid.add_theme_constant_override("v_separation", UiStyle.S2)
	cards_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(cards_grid)
	ai_box = UiStyle.vbox(0)
	var am := UiStyle.margin([0, UiStyle.S4, 0, 0])
	am.add_child(ai_box)
	body.add_child(am)
	hint = UiStyle.label("1-4 race · arrows move · Enter choose · Esc back", "text", UiStyle.FS_S, UiStyle.TEXT_3)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.custom_minimum_size.x = 1
	var hm := UiStyle.margin([0, UiStyle.S3, 0, 0])
	hm.add_child(hint)
	body.add_child(hm)
	for k: String in ["normal", "picked"]:
		var sb := UiStyle.box(UiStyle.CARD_HI if k == "picked" else UiStyle.CARD, false, [UiStyle.S4, UiStyle.S3, UiStyle.S4, UiStyle.S3])
		if k == "picked":
			sb.border_width_bottom = 3
			sb.border_color = UiStyle.ACCENT
		else:
			sb.border_width_bottom = 3
			sb.border_color = Color(0, 0, 0, 0)
		_boxes[k] = sb
	_ring = PadRing.new()
	add_child(_ring)


## Add a card: `title`, what the race is (`what`), the button that chooses it and an optional control
## under it (the time trial's ghost option). Its number key is its place (1-4).
func add_card(title: String, what: String, btn: Button, extra: Control = null) -> PanelContainer:
	var p := UiStyle.panel(_boxes.normal)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var col := UiStyle.vbox(UiStyle.S2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := UiStyle.hbox(UiStyle.S2)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := UiStyle.label(title, "display_bold", UiStyle.FS_L, UiStyle.TEXT, 0.04, true, false, false, UiStyle.FS_L)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(t)
	var cap := KeyCap.in_btn(str(cards.size() + 1))
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(cap)
	col.add_child(head)
	var d := UiStyle.label(what, "text", UiStyle.FS_S, UiStyle.TEXT_2, 0.0, false, false, false, 18)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(1, 36)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(d)
	var row := UiStyle.hbox(UiStyle.S4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if btn.get_parent() != null:
		btn.get_parent().remove_child(btn)
	btn.custom_minimum_size.x = 210
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(btn)
	if extra != null:
		if extra.get_parent() != null:
			extra.get_parent().remove_child(extra)
		extra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(extra)
	col.add_child(row)
	p.add_child(col)
	var k := cards.size()
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if (e as InputEventMouseButton).double_click:
				choose(k)
			else:
				_set_at(btn, true))
	btn.mouse_entered.connect(func() -> void: _style_cards())
	cards_grid.add_child(p)
	cards.append({"panel": p, "button": btn, "extra": extra})
	return p


## Add a row to the AI driver column (moved from wherever it is).
func add_ai(node: Control) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	ai_box.add_child(node)


func open() -> void:
	super()
	var first: Control = cards[0].button if not cards.is_empty() else null
	_set_at(first if first != null and not bool(first.get("disabled")) else _first_enabled(), false)


func close() -> void:
	_ring.set_target(null)
	_at = null
	super()


## (v6.43) Hide the highlight while another page covers this one (the car page; the ring draws above its
## siblings), and show it again when that page closes.
func cover(on: bool) -> void:
	if on:
		_ring.set_target(null)
	elif visible and _at != null:
		_ring.set_target(_at, true, 3.0)


## Press card `k`'s button (0-3), if it is on.
func choose(k: int) -> void:
	if k < 0 or k >= cards.size():
		return
	var b: Button = cards[k].button
	_set_at(b, true)
	if not b.disabled:
		b.pressed.emit()


## The control the highlight is on (null: none), for tests.
func target() -> Control:
	return _at


## Where the highlight can go: the cards' buttons, their extras and the AI levels (shown and on).
func _nav() -> Array:
	var out: Array = []
	for c: Dictionary in cards:
		out.append(c.button)
		if c.extra != null:
			out.append(c.extra)
	for b: Node in _ai_buttons(ai_box):
		out.append(b)
	return out.filter(func(c: Control) -> bool: return c.is_visible_in_tree() and not bool(c.get("disabled")))


func _ai_buttons(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is BaseButton:
			out.append(c)
		else:
			out.append_array(_ai_buttons(c))
	return out


func _first_enabled() -> Control:
	var nav := _nav()
	return nav[0] if not nav.is_empty() else null


func _set_at(c: Control, sound: bool) -> void:
	if sound and c != _at:
		UiSound.play("ui_move")
	_at = c
	_ring.set_target(c, true, 3.0) if c != null and visible else _ring.set_target(null)
	_style_cards()


## The card the highlight is in is drawn picked (lighter, the accent line under it).
func _style_cards() -> void:
	for c: Dictionary in cards:
		var on: bool = _at != null and (_at == c.button or _at == c.extra)
		(c.panel as PanelContainer).add_theme_stylebox_override("panel", _boxes.picked if on else _boxes.normal)


## Keys and gamepad while the page is open (MainMenu forwards them).
func handle_keys(inp: Object) -> void:
	if inp.consume(["Escape", "Backspace", "PadB"]):
		UiSound.play("ui_back")
		close()
		return
	for k in mini(cards.size(), CARD_KEYS.size()):
		if inp.consume(CARD_KEYS[k]):
			choose(k)
			return
	var dir: String = inp.nav_dir() if inp.has_method("nav_dir") else ""
	if dir == "":
		if inp.consume(["ArrowRight", "KeyD"]):
			dir = "right"
		elif inp.consume(["ArrowLeft", "KeyA"]):
			dir = "left"
		elif inp.consume(["ArrowDown", "KeyS"]):
			dir = "down"
		elif inp.consume(["ArrowUp", "KeyW"]):
			dir = "up"
	var nav := _nav()
	if not nav.has(_at):
		_at = _first_enabled()
	if dir != "" and _at != null:
		var next := PadNav.nearest_control(_at, dir, nav)
		if next != null:
			_set_at(next, true)
	if inp.consume(["Enter", "Space", "NumpadEnter", "PadA"]) and _at != null:
		if _at is BaseButton:
			(_at as BaseButton).pressed.emit()
		elif _at.has_method("press"): # (the ghost option, a CheckToggle)
			_at.call("press")


func _on_layout(w: float) -> void:
	cards_grid.columns = 2 if inner_width(w) >= 640.0 else 1
	if _at != null and visible:
		_ring.set_target(_at, true, 3.0)
