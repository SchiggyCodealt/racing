class_name RaceMenu
extends Control
## race_menu.gd (v7.1.0): the pages over a race: the pause (Esc), the settings from there, and the results
## when you have finished, in the menu's frame: the page, and the keys that work now along the bottom
## (ui/kit/prompt_bar.gd). The race display (ui/race/race_hud.gd) fades out under them. (v7.2.0) The training
## (modes/train_mode.gd) shows its page in the same frame.
##
##   race.open_pause(state)           ui/race/pause_page.gd's state
##   race.open_results(state, wait)   ui/race/results_page.gd's state; the page comes `wait` s later (the race
##                                    display still shows the end of the run), or at once on Enter or Esc
##   race.update_results(state)       the same run's results again (the times of the others coming in): the
##                                    tab and the button that are lit stay
##   race.open_page(page)             another mode's own page (ui/pages/train_run_page.gd): it shows until
##   race.drop_page(page)             this takes it away again; O and H open the settings over it too
##   race.close()                     back to driving
##   race.advance(dt)                 the race mode calls it every frame (the wait, the prompts)
##   race.handle_keys(input)          and this one while busy
##   race.page()                      the page that shows (null none);  race.busy: one shows or is about to
##   signal action(id)                what was chosen: a row of the pause page or a button of the results
##
## The mouse pointer hides while you drive and comes back when it moves or a page opens.

signal action(id: String)
signal covered(on: bool)

const HIDE_POINTER_AFTER := 1.5   # s without the mouse moving
const REPEAT_AFTER := 0.36
const REPEAT_EVERY := 0.085

var input: Object = null
var bar: UiPromptBar
var pause: PausePage
var results: ResultsPage
var settings: SettingsPage
## A race is being driven (the race modes): the pointer hides.
var driving := false:
	set(v):
		driving = v
		_still = 0.0
		if not v:
			_pointer(true)
var _pages: Array[UiPage] = []
var _page: UiPage = null
var _guest: UiPage = null        # another mode's page (open_page)
var _room: Control
var _under: UiPage = null        # where the settings go back to
var _wait := -1.0                # s until the results show (-1: not waiting)
var _pad := false
var _prompts_in := 0.0
var _held_dir := ""
var _held_for := 0.0
var _still := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room = Control.new()
	_room.name = "Pages"
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room.clip_contents = true
	UiStyle.place(_room, [0, 0, 1, 1], [0, 0, 0, -UiStyle.BOTTOM_H])
	add_child(_room)
	pause = PausePage.new()
	results = ResultsPage.new()
	settings = SettingsPage.new()
	settings.in_race = true
	_pages = [pause, results, settings]
	for p: UiPage in _pages:
		p.menu = self
		_room.add_child(p)
	pause.chosen.connect(func(id: String) -> void:
		if id == "settings":
			open_settings()
		else:
			action.emit(id))
	results.chosen.connect(func(id: String) -> void: action.emit(id))
	bar = UiPromptBar.new()
	UiStyle.place(bar, [0, 1, 1, 1], [0, -UiStyle.BOTTOM_H, 0, 0])
	bar.pressed_code.connect(func(code: String) -> void:
		if input != null and input.has_method("press"):
			input.press(code))
	bar.visible = false
	add_child(bar)


## The page that shows, null while you drive.
func page() -> UiPage:
	return _page


## A page shows, or the results are about to.
var busy: bool:
	get:
		return _page != null or _wait >= 0.0


## The results are up, or about to be.
var finished: bool:
	get:
		return _page == results or _wait >= 0.0


func open_pause(state: Dictionary) -> void:
	pause.show_state(state)
	_show(pause)


func open_results(state: Dictionary, wait: float = 0.0) -> void:
	results.show_state(state, true)
	if wait > 0.0:
		_wait = wait
	else:
		_show(results)
		show_prompts() # (the results of a cup's last race are already up when its trophies come)


func update_results(state: Dictionary) -> void:
	results.show_state(state, false)


func open_page(p: UiPage) -> void:
	_guest = p
	p.menu = self
	_room.add_child(p)
	_room.move_child(p, 0) # (the settings open over it)
	_show(p)


func drop_page(p: UiPage) -> void:
	if p != _guest:
		return
	_under = null
	_show(null)
	_guest = null
	_room.remove_child(p)
	p.queue_free()


func open_settings(part: String = "") -> void:
	if _page == settings:
		return
	_under = _page
	if part != "":
		settings.part = part
	UiSound.play("ui_confirm")
	_show(settings)


func close() -> void:
	_wait = -1.0
	_show(null)


func _show(p: UiPage) -> void:
	if p != null:
		_wait = -1.0
	if p == _page:
		return
	if _page != null:
		_page.close()
	_page = p
	bar.visible = p != null
	if p != null:
		_pad = bool(input.get("pad_active")) if input != null else _pad
		if is_inside_tree():
			get_tree().call_group("ui_keys", "show_pad", _pad)
		p.show_focus(true)
		p.open()
		_pointer(true)
		show_prompts()
	_still = 0.0
	covered.emit(p != null)


## A page's Back: from the settings to where they were opened, else what the page says.
func back() -> void:
	if _page == settings:
		UiSound.play("ui_back")
		_show(_under)
		return
	if _page == pause:
		action.emit("resume")


func show_prompts() -> void:
	if _page != null:
		bar.show_prompts(_page.prompts(), _page.note())


# ================================================================= every frame

## The race mode's frame: the wait for the results, the keys shown for the keyboard or the pad.
func advance(dt: float) -> void:
	if _wait >= 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_show(results)
	var pad := bool(input.get("pad_active")) if input != null else false
	if pad != _pad:
		_pad = pad
		if is_inside_tree():
			get_tree().call_group("ui_keys", "show_pad", pad)
	_prompts_in -= dt
	if _prompts_in <= 0.0:
		_prompts_in = 0.1
		show_prompts()


## This frame's keys while `busy`. Nothing of them is left for the race.
func handle_keys(inp: Object, dt: float = 0.0) -> void:
	if _wait >= 0.0:
		# (Space and A may still be the handbrake)
		if inp.consume(["Enter", "NumpadEnter", "Escape", "PadStart", "PadB"]):
			_show(results)
		elif inp.consume(["KeyR", "PadBack"]) and results.has_button("retry"):
			inp.clear_pressed()
			action.emit("retry")
			return
		inp.clear_pressed()
		return
	if _page == null:
		return
	if _page != results and inp.consume(["KeyO"]):
		if _page == settings:
			back()
		else:
			open_settings()
	elif (_page == pause or _page == _guest) and inp.consume(["KeyH", "Slash"]):
		open_settings("controls")
	else:
		_page.handle_keys(inp)
		if _page != null:
			_repeat(dt)
	inp.clear_pressed()


## An arrow key held down goes on moving.
func _repeat(dt: float) -> void:
	var dir := ""
	for d: String in MainMenu.HELD:
		for k: Key in MainMenu.HELD[d]:
			if Input.is_physical_key_pressed(k):
				dir = d
	if dir != _held_dir:
		_held_dir = dir
		_held_for = 0.0
	elif dir != "":
		_held_for += minf(dt, 0.05)
		if _held_for >= REPEAT_AFTER:
			_held_for -= REPEAT_EVERY
			_page.move(dir, true)


# ================================================================= the mouse

func _input(e: InputEvent) -> void:
	var moved: bool = (e is InputEventMouseMotion and (e as InputEventMouseMotion).relative.length() > 1.5) or e is InputEventMouseButton
	if not moved:
		return
	_still = 0.0
	if driving:
		_pointer(true)
	if _page != null:
		_page.show_focus(false)


func _process(dt: float) -> void:
	if not driving or _page != null:
		return
	_still += dt
	if _still >= HIDE_POINTER_AFTER:
		_pointer(false)


func _pointer(on: bool) -> void:
	var want := Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != want:
		Input.mouse_mode = want


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and driving:
		_pointer(true)
