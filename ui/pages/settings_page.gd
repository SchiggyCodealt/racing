class_name SettingsPage
extends UiPage
## settings_page.gd (v7.0.0): the settings, in four parts picked on the left: Display, Sound, Controls (every
## key and button) and Game. Each row is a name, what it means, and its choice on the right; a change
## counts at once and is saved (UiData.set_setting). The gear in the top bar opens it, or O; H opens the
## controls.
##   signal setting_changed(key, value)   for the game
##   signal action(key)                   "terminal", "reset"
## "fullscreen" and "vsync" are the window's: this page applies them itself (apply_display; off in tests).
## (v7.1) The pause menu of a race has this page too (`in_race`: without the terminal and starting over).

signal setting_changed(key: String, value: Variant)
signal action(key: String)

const KeyCap := preload("res://ui/key_cap.gd")
const PARTS := [
	{"id": "display", "name": "Display", "rows": [
		{"key": "fullscreen", "label": "Fullscreen", "type": "toggle", "hint": "Fill the whole screen instead of a window."},
		{"key": "quality", "label": "Graphics", "type": "choice", "options": [["ultra", "Ultra"], ["high", "High"], ["medium", "Medium"], ["low", "Low"]],
			"hint": "Ultra is for strong graphics cards, Low for slow PCs."},
		{"key": "vsync", "label": "Vertical sync", "type": "toggle", "hint": "No tearing, a little more input lag."},
		{"key": "ui_scale", "label": "Interface size", "type": "choice", "options": [["auto", "Full"], [0.9, "90 %"], [0.8, "80 %"], [0.7, "70 %"]],
			"hint": "Smaller menus and race display, with more room around them."},
		{"key": "grime", "label": "Mud and snow on the screen", "type": "toggle", "hint": "Splashes at the edges on loose ground; they slide off on asphalt."},
	]},
	{"id": "sound", "name": "Sound", "rows": [
		{"key": "vol_master", "label": "Everything", "type": "slider", "hint": "The whole game's volume."},
		{"key": "vol_music", "label": "Music", "type": "slider", "hint": "In the menus and in races."},
		{"key": "vol_engine", "label": "Engines", "type": "slider", "hint": "Your car's and the others'."},
		{"key": "vol_sfx", "label": "Effects", "type": "slider", "hint": "Tyres, ground, walls, wind, buttons."},
		{"key": "mute_unfocused", "label": "Quiet in the background", "type": "toggle", "hint": "No sound while another window is in front."},
	]},
	{"id": "controls", "name": "Controls", "rows": []},
	{"id": "game", "name": "Game", "rows": [
		{"key": "view", "label": "Camera", "type": "choice", "options": [["chase", "Behind the car"], ["bonnet", "Bonnet"], ["cockpit", "Cockpit"]],
			"hint": "Where you see the race from. V steps through them while you drive."},
		{"key": "ghost", "label": "Race your best run", "type": "toggle", "hint": "A see-through copy of your best run drives along in a time trial."},
		{"key": "terminal", "label": "Terminal", "type": "action", "button": "Open", "codes": ["Backquote"], "hint": "Change your money, points and cars by typing. Type help for the list."},
		{"key": "reset", "label": "Start over", "type": "action", "button": "Reset", "hint": "Money, cars, times, medals and tracks go back to the start. It asks twice and keeps a backup."},
	]},
	{"id": "about", "name": "About", "rows": []},
]
## (v8.0) Whose work is in the game: the licences of the heights and of the map ask for this in the game itself.
const ABOUT := [
	["The game", "Track Rush %s by SchiggyCodealt, under the MIT License. Made with Godot Engine (godotengine.org/license)."],
	["The map of Monaco", "Map data © OpenStreetMap contributors, Overture Maps Foundation (ODbL, openstreetmap.org/copyright). The line of the circuits: Tomislav Bacinger's f1-circuits (MIT)."],
	["Its heights", "Produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. Changed for the game."],
	["Photographs and people", "Surfaces, plants and skies from Poly Haven, the people's bodies from MakeHuman (both CC0). Lettering: Barlow (SIL Open Font License)."],
	["Not real", "Every brand, team, shop and boat name is invented. The game has nothing to do with any racing series, circuit, hotel or car maker. The full list is in CREDITS.txt beside the game."],
]
## Every control: [what, the keyboard's codes, the gamepad's]; a String in the pad's place is shown as text.
const DRIVING := [
	["Accelerate", ["ArrowUp", "KeyW"], ["PadRT"]],
	["Brake, then reverse", ["ArrowDown", "KeyS"], ["PadLT"]],
	["Steer", ["ArrowLeft", "ArrowRight", "KeyA", "KeyD"], "Left stick"],
	["Handbrake, to drift", ["Space"], ["PadA"]],
	["Nitro", ["ShiftLeft"], ["PadX", "PadRB"]],
	["To the last checkpoint", ["Enter", "Backspace"], ["PadB"]],
	["Start again", ["KeyR"], ["PadBack"]],
	["Ghost on or off", ["KeyG"], ["PadY"]],
	["Camera", ["KeyV"], ["PadLB"]],
	["Pause", ["Escape"], ["PadStart"]],
]
const MENUS := [
	["Move around", ["ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"], "Stick or D-pad"],
	["Go on", ["Enter", "Space"], ["PadA"]],
	["Back", ["Escape", "Backspace"], ["PadB"]],
	["Next tab", ["KeyQ", "KeyE"], ["PadLB", "PadRB"]],
	["Next car", ["KeyC"], ["PadY"]],
	["Garage", ["KeyU"], []],
	["Cups", ["KeyT"], []],
	["Records", ["KeyR"], []],
	["Settings", ["KeyO"], ["PadStart"]],
	["Controls", ["KeyH"], ["PadBack"]],
	["Terminal", ["Backquote"], []],
]
const LIST_W := 240.0
const PANEL_W := 936.0
const TIPS := [
	"Drift: pull the handbrake going into a corner, then steer against the slide and hold it with the throttle.",
	"Clean checkpoints build a combo up to x5. Points refill the nitro; a wall or a respawn ends the combo.",
]

## Apply "fullscreen" and "vsync" to the window when they change.
var apply_display := true
## Opened from a race: what would change the career isn't there.
var in_race := false
## The part shown (kept while the game runs).
var part := "display"
var list: UiPickList
var panel: PanelContainer
var title_l: Label
var _box: VBoxContainer
## key -> its control (a UiChoice, a UiSlider or a UiSlab), of the part shown
var controls := {}


func _init() -> void:
	super()
	name = "SettingsPage"
	tab = ""
	var scrim := ColorRect.new()
	scrim.color = Color(UiStyle.BG_0, 0.72)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)
	var head := UiStyle.label("Settings", "display_bold", UiStyle.T_HEAD, UiStyle.TEXT, 0.02, true, false, false, 44)
	UiStyle.place(head, [0, 0, 0, 0], [UiStyle.EDGE, 26, UiStyle.EDGE + 300, 70])
	add_child(head)
	list = UiPickList.new()
	list.row_h = 46.0
	list.font_size = 21
	list.pad_x = 16.0
	list.rows = PARTS.map(func(p: Dictionary) -> Dictionary: return {"text": p.name, "me": true})
	UiStyle.place(list, [0, 0, 0, 0], [UiStyle.EDGE, 86, UiStyle.EDGE + LIST_W, 86 + 46 * PARTS.size()])
	list.picked.connect(func(i: int) -> void:
		set_at(list, false)
		show_part(String(PARTS[i].id)))
	list.chosen.connect(func(_i: int) -> void: move("right"))
	add_child(list)
	panel = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [26, 14, 26, 18]))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(panel, [0, 0, 0, 0], [UiStyle.EDGE + LIST_W + 24, 26, UiStyle.EDGE + LIST_W + 24 + PANEL_W, 0])
	add_child(panel)
	_box = UiStyle.vbox(0)
	panel.add_child(_box)
	add_stop(list)
	at = list


func open() -> void:
	at = list
	show_part(part)
	super()


## Show part `id` ("display", "sound", "controls", "game", "about").
func show_part(id: String) -> void:
	part = id
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	for c: Control in controls.values():
		stops.erase(c)
	controls.clear()
	var k := _index(id)
	list.at = k
	if id == "controls":
		_build_controls()
	elif id == "about":
		_build_about()
	else:
		var rows: Array = (PARTS[k].rows as Array).filter(func(r: Dictionary) -> bool: return not in_race or String(r.type) != "action")
		for i in rows.size():
			if i > 0:
				_box.add_child(_rule())
			_box.add_child(_row(rows[i]))
	panel.offset_bottom = panel.offset_top # (as high as what is in it now)
	refresh()
	if menu != null and menu.has_method("show_prompts"):
		menu.show_prompts()


static func _index(id: String) -> int:
	for k in PARTS.size():
		if PARTS[k].id == id:
			return k
	return 0


static func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = UiStyle.LINE
	r.custom_minimum_size.y = 1
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _row(def: Dictionary) -> Control:
	var m := UiStyle.margin([0, 13, 0, 13])
	var line := UiStyle.hbox(24)
	m.add_child(line)
	var words := UiStyle.vbox(1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiStyle.label(def.label, "text_semi", 19, UiStyle.TEXT))
	words.add_child(UiStyle.label(def.hint, "text", UiStyle.T_SMALL, UiStyle.TEXT_2))
	line.add_child(words)
	var key := String(def.key)
	var c: Control
	match String(def.type):
		"choice", "toggle":
			var ch := UiChoice.new()
			ch.options = _options(def)
			ch.least_w = 74.0
			ch.item_h = 40.0
			ch.changed.connect(func(v: Variant) -> void:
				set_at(ch, false)
				set_value(key, v))
			c = ch
		"slider":
			var sl := UiSlider.new()
			sl.changed.connect(func(v: float) -> void:
				set_at(sl, false)
				set_value(key, v))
			c = sl
		"action":
			var b := UiSlab.small(def.button, def.get("codes", []))
			b.pressed.connect(func() -> void: action.emit(key))
			c = b
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(c)
	add_stop(c)
	controls[key] = c
	return m


static func _options(def: Dictionary) -> Array:
	if String(def.type) == "toggle":
		return [{"id": true, "text": "On"}, {"id": false, "text": "Off"}]
	return (def.options as Array).map(func(o: Array) -> Dictionary: return {"id": o[0], "text": o[1]})


func refresh() -> void:
	for key: String in controls:
		var c: Control = controls[key]
		if c is UiChoice:
			var v: Variant = UiData.get_setting(key)
			if key == "ui_scale": # (sizes over the full one are gone since v7.0)
				v = "auto" if not (v is float) or float(v) >= 1.0 else snappedf(float(v), 0.1)
			(c as UiChoice).value = v
		elif c is UiSlider:
			(c as UiSlider).value = float(UiData.get_setting(key))


## Set a setting, as its control does.
func set_value(key: String, value: Variant) -> void:
	UiData.set_setting(key, value)
	if apply_display:
		if key == "fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
		elif key == "vsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if value else DisplayServer.VSYNC_DISABLED)
	setting_changed.emit(key, value)
	refresh()
	if key.begins_with("vol_"): # (after the change: heard at its new level)
		UiSound.play("ui_move")


# ---------------------------------------------------------------- the controls

func _build_controls() -> void:
	var row := UiStyle.hbox(40)
	row.add_child(keys_table("Driving", DRIVING))
	row.add_child(keys_table("Menus", MENUS))
	_box.add_child(row)
	_box.add_child(UiStyle.gap(0, 10))
	for tip: String in TIPS:
		var l := body_text(PANEL_W - 52.0, UiStyle.T_SMALL)
		l.text = tip
		_box.add_child(l)


func _build_about() -> void:
	for i in ABOUT.size():
		if i > 0:
			_box.add_child(_rule())
		_box.add_child(UiStyle.gap(0, 8))
		_box.add_child(UiStyle.label(String(ABOUT[i][0]), "text_semi", 19, UiStyle.TEXT))
		var l := body_text(PANEL_W - 52.0, UiStyle.T_SMALL)
		l.text = String(ABOUT[i][1]).replace("%s", str(ProjectSettings.get_setting("application/config/version")))
		_box.add_child(l)
		_box.add_child(UiStyle.gap(0, 8))


## A list of keys (DRIVING, MENUS) under its name, `w` px wide (also the pause menu's).
static func keys_table(head: String, rows: Array, w: float = (PANEL_W - 52.0 - 40.0) * 0.5) -> Control:
	var col := UiStyle.vbox(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.custom_minimum_size.x = w
	var h := UiStyle.hbox(0)
	var hl := UiStyle.label(head, "display_bold", 22, UiStyle.TEXT, 0.03, true)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(hl)
	for t: Array in [["Keyboard", 132.0], ["Gamepad", 108.0]]:
		var l := UiStyle.label(t[0], "display", UiStyle.T_SMALL, UiStyle.TEXT_3, 0.06, true)
		l.custom_minimum_size.x = t[1]
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
	col.add_child(h)
	for r: Array in rows:
		col.add_child(_rule())
		var line := UiStyle.hbox(0)
		line.custom_minimum_size.y = 33
		var what := UiStyle.label(r[0], "text", 16, UiStyle.TEXT)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(what)
		for k in 2:
			var cell := UiStyle.hbox(4)
			cell.custom_minimum_size.x = [132.0, 108.0][k]
			var v: Variant = r[1 + k]
			if v is String:
				var l := UiStyle.label(v, "display", 16, UiStyle.TEXT_2)
				l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				cell.add_child(l)
			else:
				for code: String in v:
					var cap := KeyCap.of(code)
					cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					cell.add_child(cap)
			line.add_child(cell)
		col.add_child(line)
	return col


## Enter (A) on a choice takes its next option, so a switch flips.
func go_on() -> void:
	if at is UiChoice:
		var c := at as UiChoice
		c.pick((c.index_of(c.value) + 1) % c.options.size())


## The first row's control (null: the part has none).
func _first() -> Control:
	return controls.values()[0] if not controls.is_empty() else null


## Right from the list goes into its rows, up from the first of them back to the list.
func move(dir: String, held := false) -> void:
	if at == list and dir == "right":
		if _first() != null:
			set_at(_first())
	elif dir == "up" and at != null and at == _first():
		set_at(list)
	else:
		super(dir, held)


## Back, with the keys or the pad in the rows: to the list first.
func go_back() -> void:
	if _show_focus and at != list:
		UiSound.play("ui_back")
		set_at(list, false)
	else:
		super()


func prompts() -> Array:
	var out := [{"keys": ["ArrowUp", "ArrowDown"], "pad": ["PadNav"], "text": "Pick a part" if at == list else "Move"}]
	if at == list:
		if _first() != null:
			out.append({"keys": ["Enter"], "pad": ["PadA"], "text": "Go to its settings"})
	elif at is UiSlab:
		out.append({"keys": ["Enter"], "pad": ["PadA"], "text": (at as UiSlab).text})
	else:
		var turns := at is UiChoice
		out.append({"keys": ["ArrowLeft", "ArrowRight"] + (["Enter"] if turns else []), "pad": ["PadA"] if turns else [], "text": "Change"})
	out.append({"keys": ["Escape"], "pad": ["PadB"], "text": "Back"})
	return out
