class_name UiTopBar
extends Control
## top_bar.gd (v7.0.0): the bar over every page of the menu: the game's name, the tabs, your money and
## points, and the gear that opens the settings. Q and E (LB and RB) step through the tabs.
##   signal tab_picked(id), signal gear_pressed

const W := preload("res://ui/widgets.gd")
const KeyCap := preload("res://ui/key_cap.gd")
const TABS := [["race", "Race"], ["garage", "Garage"], ["cups", "Cups"], ["records", "Records"], ["ai", "AI Lab"]]

signal tab_picked(id: String)
signal gear_pressed

## the tab shown ("" none: the settings)
var tab := "race":
	set(v):
		tab = v
		for b in tabs:
			b.queue_redraw()
		if gear != null:
			gear.queue_redraw()
var tabs: Array[Tab] = []
var gear: Gear
var money_l: Label
var points_l: Label
var _row: HBoxContainer
var _caps: Array = []


class Tab extends BaseButton:
	const W := preload("res://ui/widgets.gd")
	var id := ""
	var text := ""
	var bar: UiTopBar

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _get_minimum_size() -> Vector2:
		return Vector2(ceilf(UiStyle.text_width(text.to_upper(), "display_bold", UiStyle.T_NAV, 0.07)) + 42.0, UiStyle.TOP_H)

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT]:
			queue_redraw()

	func _draw() -> void:
		var on := bar.tab == id
		if on:
			W.slab(self, Rect2(Vector2.ZERO, size), UiStyle.ACCENT)
		W.mid(self, UiStyle.font("display_bold", UiStyle.T_NAV, 0.07), UiStyle.T_NAV, size.x * 0.5 + 0.7, size.y * 0.5, text.to_upper(),
			UiStyle.ACCENT_INK if on else (UiStyle.TEXT if is_hovered() else UiStyle.TEXT_2), HORIZONTAL_ALIGNMENT_CENTER)


class Gear extends BaseButton:
	const W := preload("res://ui/widgets.gd")
	var bar: UiTopBar

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(40, 34)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tooltip_text = "Settings (O)"

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT]:
			queue_redraw()

	func _draw() -> void:
		var on := bar.tab == ""
		W.slab(self, Rect2(Vector2.ZERO, size), UiStyle.ACCENT if on else (UiStyle.BG_4 if is_hovered() else UiStyle.BG_3))
		W.gear(self, size * 0.5, 19.0, UiStyle.ACCENT_INK if on else UiStyle.TEXT)


class Brand extends Control:
	const W := preload("res://ui/widgets.gd")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _get_minimum_size() -> Vector2:
		return Vector2(ceilf(UiStyle.text_width("TRACK RUSH", "display_bold", 25, 0.05)) + 24.0, UiStyle.TOP_H)

	func _draw() -> void:
		W.slab(self, Rect2(0, size.y * 0.5 - 12.0, 11, 24), UiStyle.ACCENT)
		W.mid(self, UiStyle.font("display_bold", 25, 0.05), 25, 22, size.y * 0.5, "TRACK RUSH", UiStyle.TEXT)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.y = UiStyle.TOP_H
	var bg := ColorRect.new()
	bg.color = UiStyle.BG_0
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_row = UiStyle.hbox(0)
	UiStyle.place(_row, [0, 0, 1, 1], [32, 0, -UiStyle.EDGE, 0])
	add_child(_row)
	_row.add_child(Brand.new())
	_row.add_child(UiStyle.gap(22))
	_caps.append(KeyCap.of("KeyQ"))
	_row.add_child(_caps[0])
	_row.add_child(UiStyle.gap(10))
	for t: Array in TABS:
		var b := Tab.new()
		b.id = t[0]
		b.text = t[1]
		b.bar = self
		b.pressed.connect(func() -> void: tab_picked.emit(b.id))
		tabs.append(b)
		_row.add_child(b)
	_row.add_child(UiStyle.gap(10))
	_caps.append(KeyCap.of("KeyE"))
	_row.add_child(_caps[1])
	var sp := UiStyle.gap(1)
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.add_child(sp)
	money_l = UiStyle.label("", "display_bold", 23, UiStyle.TEXT, 0.0, false, true)
	money_l.mouse_filter = Control.MOUSE_FILTER_PASS
	money_l.tooltip_text = "Your money: it buys cars and upgrades. Medals, wins and good scores pay it."
	money_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(money_l)
	_row.add_child(UiStyle.gap(14))
	points_l = UiStyle.label("", "display", 16, UiStyle.TEXT_2, 0.03, false, true)
	points_l.mouse_filter = Control.MOUSE_FILTER_PASS
	points_l.tooltip_text = "Your career points: every medal, win and place on a top 10 adds to them."
	points_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(points_l)
	_row.add_child(UiStyle.gap(18))
	gear = Gear.new()
	gear.bar = self
	gear.pressed.connect(func() -> void: gear_pressed.emit())
	_row.add_child(gear)
	add_to_group("ui_keys")


func show_pad(on: bool) -> void:
	_caps[0].show_code("PadLB" if on else "KeyQ")
	_caps[1].show_code("PadRB" if on else "KeyE")


func set_wallet(money: int, points: int) -> void:
	money_l.text = UiFormat.money(money)
	points_l.text = "%s PTS" % UiFormat.points(points)


func tab_button(id: String) -> BaseButton:
	for b in tabs:
		if b.id == id:
			return b
	return null


## The tab `step` on from the one shown.
func next_tab(step: int) -> String:
	var ids: Array = TABS.map(func(t: Array) -> String: return t[0])
	var k := ids.find(tab)
	if k < 0:
		return ids[0] if step > 0 else ids[ids.size() - 1]
	return ids[posmod(k + step, ids.size())]
