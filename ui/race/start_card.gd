class_name StartCard
extends Control
## start_card.gd (v7.1.0): what the race display says at the first start of a race, at the bottom between the
## map and the speed: which track, what kind of race and which car, and the keys that drive it (the
## gamepad's buttons while that is what you used last). It goes a few seconds after GO and stays away on a
## restart; Esc has the keys too.
##
##   card.show_card({number, text, keys: [{keys, pad, text}]})     keys as ui/kit/prompt_bar.gd's prompts
##   card.go()          GO: it leaves `stay` s later
##   card.hide_now()
##   card.advance(dt)

const KeyCap := preload("res://ui/key_cap.gd")
const W := preload("res://ui/widgets.gd")
const STAY := 4.0
const FADE := 0.6
const PER_ROW := 4

var info: Dictionary = {}
var stamp: UiStamp
var _box: PanelContainer
var _rows: VBoxContainer
var _pad := false
var _t := -1.0          # s left (-1: it stays until GO)
## s it stays after GO (shorter where it covers something: the dials of the cockpit)
var stay := STAY


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_to_group("ui_keys")
	_box = UiStyle.panel(UiStyle.box(UiStyle.PLATE, false, [18, 14, 18, 14]))
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	UiStyle.place(_box, [0.5, 1, 0.5, 1], [0, 0, 0, 0]) # (as big as what is in it, on the bottom edge)
	var col := UiStyle.vbox(12)
	stamp = UiStamp.make("", "", UiStyle.TEXT)
	stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(stamp)
	_rows = UiStyle.vbox(8)
	col.add_child(_rows)
	_box.add_child(col)
	add_child(_box)


func show_pad(on: bool) -> void:
	_pad = on
	if visible:
		_fill()


func show_card(i: Dictionary) -> void:
	info = i
	stamp.number = String(i.get("number", ""))
	stamp.text = String(i.get("text", ""))
	_t = -1.0
	modulate.a = 1.0
	visible = true
	_fill()


func go() -> void:
	if visible and _t < 0.0:
		_t = stay


func hide_now() -> void:
	visible = false
	_t = -1.0


func advance(dt: float) -> void:
	if not visible or _t < 0.0:
		return
	_t = minf(_t, stay) - dt
	modulate.a = clampf(_t / FADE, 0.0, 1.0)
	if _t <= 0.0:
		hide_now()


## The words of the keys now, for tests: "Space Drift".
func texts() -> PackedStringArray:
	var out := PackedStringArray()
	for d: Dictionary in info.get("keys", []):
		var codes: Array = d.get("pad", []) if _pad else d.get("keys", [])
		if not codes.is_empty():
			out.append("%s %s" % [KeyCap.name_of(String(codes[0])), d.text])
	return out


func _fill() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var row: HBoxContainer = null
	for d: Dictionary in info.get("keys", []):
		var codes: Array = d.get("pad", []) if _pad else d.get("keys", [])
		if codes.is_empty():
			continue
		if row == null or row.get_child_count() >= PER_ROW:
			row = UiStyle.hbox(26, BoxContainer.ALIGNMENT_CENTER)
			_rows.add_child(row)
		var item := UiStyle.hbox(5)
		for c: String in codes:
			item.add_child(KeyCap.of(c))
		var l := UiStyle.label(" " + String(d.text), "text", 16, UiStyle.TEXT_2)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(l)
		row.add_child(item)
