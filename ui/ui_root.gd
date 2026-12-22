class_name UiRoot
extends CanvasLayer
## ui_root.gd
## ------------------------------------------------------------------
## The whole interface on one canvas layer above the 3D view: the race display, the pages over a race (the
## pause and the results: ui/race/race_menu.gd), the menu, the gamepad notice on top, and the MenuInput that
## feeds the menu keys and pad presses. The game connects the menu's signals, and the race modes drive the
## race display and its pages; this node only puts the pieces together.
##
## Size (v7.0.0): every screen is laid out for 1280x720 and scaled with the window (the project's
## canvas_items stretch, which draws the text at the window's own pixels), so a big window shows the
## same screen bigger. A window of another shape gives the screens more room on one side. The setting
## "ui_scale" (Settings: Interface size) makes everything smaller, with more room around it: "auto" is
## full size, else a factor from 0.6 to 1.

var input: MenuInput
var hud: RaceHud
var race: RaceMenu
var menu: MainMenu
var notice: PadNotice
## Holds every screen; its size is the window in interface pixels.
var frame: Control
## The interface's size setting in use (0.6..1).
var ui_scale := 1.0


func _init() -> void:
	layer = 10
	frame = Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size = Vector2(1280, 720)
	add_child(frame)
	input = MenuInput.new()
	add_child(input)
	hud = RaceHud.new()
	frame.add_child(hud)
	race = RaceMenu.new()
	race.input = input
	race.covered.connect(func(on: bool) -> void: hud.cover(on))
	frame.add_child(race)
	menu = MainMenu.new()
	menu.input = input
	frame.add_child(menu)
	notice = PadNotice.new()
	frame.add_child(notice)
	input.notice = notice.show_text
	for page: SettingsPage in [menu.settings, race.settings]:
		page.setting_changed.connect(func(key: String, _v: Variant) -> void:
			if key == "ui_scale":
				fit())


func _ready() -> void:
	get_viewport().size_changed.connect(fit)
	fit()


## The menu (true) or the race display (false).
func show_menu(on: bool) -> void:
	menu.show_menu(on)
	hud.show_hud(not on)


## The interface's scale for setting `v`: "auto" (or a size over the full one, from before v7.0) is 1.
static func scale_for(v: Variant) -> float:
	return clampf(float(v), 0.6, 1.0) if v is float or v is int else 1.0


## Lay the interface out for the window's shape (on every resize and Interface size change).
func fit() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	ui_scale = scale_for(UiData.get_setting("ui_scale"))
	scale = Vector2.ONE * ui_scale
	frame.size = (vp.get_visible_rect().size / ui_scale).ceil()
