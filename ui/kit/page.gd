class_name UiPage
extends Control
## page.gd (v7.0.0): the base of every page of the menu (ui/pages/). A page fills the room between the bar
## with the tabs and the bar with the keys, and works the same way everywhere:
## - `stops`: what the arrow keys, WASD, the d-pad or the stick go to: strips of photos, tables, choices,
##   buttons. A stop first gets the direction itself (nav: the next photo, the next choice); when it has
##   nothing that way the highlight goes to the nearest stop there.
## - Enter, Space or A presses the stop (accept) when it is something to press, else it does the page's
##   next step (go_on), which is also what the page's one yellow button does.
## - Esc, Backspace or B goes back (go_back).
## - prompts(): the keys the bar at the bottom shows.
## The white outline of the highlight shows while the keys or the pad are used and hides for the mouse.

const PadNav := preload("res://ui/pad_nav.gd")
const GO := ["Enter", "NumpadEnter", "Space", "PadA"]
const BACK := ["Escape", "Backspace", "PadB"]

## The menu (ui/main_menu.gd): the pages reach each other and the game's signals through it.
var menu: Control
## The tab lit while the page shows.
var tab := ""
var stops: Array = []
## The stop the highlight is on.
var at: Control = null
## True while the page draws over the whole 3D view (the game can stop drawing that then).
var covers_world := false
var _show_focus := false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


var is_open: bool:
	get:
		return visible


## Show the page (the menu calls it).
func open() -> void:
	visible = true
	refresh()
	if not live().has(at):
		at = null
		set_at(first_stop(), false)
	modulate.a = 0.0
	var tw := create_tween()
	if tw != null:
		tw.tween_property(self, "modulate:a", 1.0, 0.12)


func close() -> void:
	visible = false


## Redraw from UiData.
func refresh() -> void:
	pass


## The page's next step: the yellow button's.
func go_on() -> void:
	pass


func go_back() -> void:
	menu.back()


## [{keys, pad, text}]: ui/kit/prompt_bar.gd.
func prompts() -> Array:
	return []


## A word at the right end of the bar with the keys.
func note() -> String:
	return ""


# ---------------------------------------------------------------- the highlight

func add_stop(c: Control) -> Control:
	stops.append(c)
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			set_at(c, false))
	return c


## The stops that show and can be used now.
func live() -> Array:
	return stops.filter(func(c: Control) -> bool: return c.is_visible_in_tree() and c.get("disabled") != true)


func first_stop() -> Control:
	var l := live()
	return l[0] if not l.is_empty() else null


func set_at(c: Control, sound := true) -> void:
	if at != null and is_instance_valid(at) and "focused" in at:
		at.set("focused", false)
	if sound and c != null and c != at:
		UiSound.play("ui_move")
	at = c
	if at != null and "focused" in at:
		at.set("focused", _show_focus)
	_show_go_key()


## The keys or the pad are in use (true) or the mouse is (false: no outline).
func show_focus(on: bool) -> void:
	if on == _show_focus:
		return
	_show_focus = on
	if at != null and is_instance_valid(at) and "focused" in at:
		at.set("focused", on)
	_show_go_key()


## True when Enter (A) does the page's next step from where the highlight is, false when it presses what is
## lit there.
func enter_goes_on() -> bool:
	return not (_show_focus and (at is UiSlots or (at is UiSlab and (at as UiSlab).kind != "main")))


## The yellow button's key fades while it would press something else.
func _show_go_key() -> void:
	var on := enter_goes_on()
	for c: Variant in stops:
		if is_instance_valid(c) and c is UiSlab and (c as UiSlab).kind == "main":
			(c as UiSlab).key_rests = not on


## The prompt for Enter (A): the lit button's words, else those of the page's next step.
func enter_prompt(text: String) -> Dictionary:
	return {"keys": ["Enter"], "pad": ["PadA"], "text": text if enter_goes_on() else (at as UiSlots).enter_text() if at is UiSlots else (at as UiSlab).text}


static func rect_of(c: Control) -> Rect2:
	return c.call("focus_rect") if c.has_method("focus_rect") else c.get_global_rect()


## Go on in direction `dir`: in the stop the highlight is on, else to the nearest one there. `held`: the key
## or the stick is held down.
func move(dir: String, held := false) -> void:
	var list := live()
	if list.is_empty():
		return
	if not list.has(at):
		set_at(list[0])
		return
	if held and at.has_method("at_end") and bool(at.call("at_end", dir)):
		return # (a held key stops at the end of a list that goes round)
	if at.has_method("nav") and bool(at.call("nav", dir)):
		return
	if held and at.get("leads_on") == true and dir in ["left", "right"]:
		return # (holding it to the last option never runs on into the next row of them)
	# (from the picked photo or option to the nearest stop, each as wide as it is: straight down from the last
	# paint is the liveries, whichever of them is picked)
	var rects := list.map(func(c: Control) -> Rect2: return c.get_global_rect())
	var k: int = PadNav.nearest(rect_of(at), dir, rects, list.find(at))
	if k >= 0:
		set_at(list[k])


func press_at() -> void:
	# (a button the mouse was on isn't where the keys are: Enter is the yellow one's then, as its key says)
	var clicked := (at is UiSlab or at is UiSlots) and enter_goes_on()
	if not clicked and at != null and live().has(at) and at.has_method("accept") and bool(at.call("accept")):
		return
	go_on()


# ---------------------------------------------------------------- keys

## The direction pressed this frame, "" none: the arrow keys, WASD, the d-pad or the stick.
static func direction(inp: Object) -> String:
	var d := String(inp.nav_dir())
	if d != "":
		return d
	if inp.consume(["ArrowRight", "KeyD"]):
		return "right"
	if inp.consume(["ArrowLeft", "KeyA"]):
		return "left"
	if inp.consume(["ArrowDown", "KeyS"]):
		return "down"
	if inp.consume(["ArrowUp", "KeyW"]):
		return "up"
	return ""


## Keys and gamepad while the page shows (the menu calls it every frame).
func handle_keys(inp: Object) -> void:
	if inp.consume(BACK):
		go_back()
		return
	if keys(inp):
		return
	var d := direction(inp)
	if d != "":
		# (the first press after the mouse only shows where the keys are, unless that shows anyway)
		var seen: bool = _show_focus or at == null or (at.has_method("wants_ring") and not at.call("wants_ring"))
		show_focus(true)
		if seen:
			move(d, inp.get("repeating") == true)
	if inp.consume(GO):
		press_at()


## A page's own keys, before the usual ones; true when one changed the page.
func keys(_inp: Object) -> bool:
	return false


# ---------------------------------------------------------------- what pages share

## The page's one big name, at most `max_w` wide (long ones a little smaller).
static func fit_title(l: Label, text: String, size: int, max_w: float) -> void:
	l.text = text
	var s: int = load("res://ui/widgets.gd").fit_size("display_bold", text.to_upper(), size, max_w, 40)
	UiStyle.style_label(l, "display_bold", s, UiStyle.TEXT, 0.0, true, false, false, s * 0.98)


## A sentence, wrapped at `w` px.
static func body_text(w: float, size: int = UiStyle.T_BODY, color: Color = UiStyle.TEXT_2) -> Label:
	var l := UiStyle.label("", "text", size, color, 0.0, false, false, false, roundf(size * 1.42))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w
	return l
