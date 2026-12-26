class_name PresetScreen
extends UiBand
## preset_screen.gd (v7.3.0): the window over the car page that keeps a set-up (the tyres and the wing) under a
## name, renames one and deletes one. A car has SaveData.PRESETS places for them, and the car page loads one
## on any track with one press.
##   keep(car, setup, place)   keep `setup` at `place` (-1: the first empty one, else the first)
##   edit(car, place)          rename or delete the one there
##   signal changed            one was kept, renamed or deleted
## The name is typed, or picked from a few below it (all a gamepad needs); with presets there already a row
## shows the three places, and picking one that is taken replaces it (it brings its name along). Letters
## always go to the name; the arrows move between the rows, Enter (A) presses the yellow button from anywhere
## but the other two, Esc (B) leaves everything as it was.

## Names to pick from; the first that fits the set-up is written in already (names()).
const NAMES := ["All-round", "Sprint", "Long race", "Rally", "Top speed", "Corners"]
## How many of them show.
const SHOWN := 5

signal changed

var car := ""
## The set-up being kept: {wing, compound}.
var setup := {}
var place := 0
## One that is there already is renamed or deleted.
var editing := false

var field: UiField
var names_c: UiChoice
var place_c: UiChoice
var yes_b: UiSlab
var del_b: UiSlab
var no_b: UiSlab
var _place_gap: Control
var _at: Control
var _list: Array[Dictionary] = []   # the car's presets
var _wing := 0                      # the wing levels the car has
var _auto := ""                     # the name written in for you (a name of your own stays)


func _init() -> void:
	super()
	body.add_child(UiStyle.gap(0, 22))
	field = UiField.new()
	field.caption = "Name"
	field.custom_minimum_size.x = 302
	field.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	field.takes = func(t: String) -> bool: return UiSlots.fits(t)
	field.typed.connect(func(_t: String) -> void:
		_light(field)
		names_c.value = field.text)
	field.line.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			_light(field))
	body.add_child(field)
	body.add_child(UiStyle.gap(0, 8))
	names_c = _row(40.0)
	names_c.changed.connect(func(v: Variant) -> void:
		_light(names_c)
		_write(String(v)))
	_place_gap = UiStyle.gap(0, 20)
	body.add_child(_place_gap)
	place_c = _row(50.0)
	place_c.caption = "Place"
	place_c.changed.connect(func(v: Variant) -> void:
		_light(place_c)
		_go_to(int(v)))
	body.add_child(UiStyle.gap(0, 26))
	var row := UiStyle.hbox(10)
	row.add_child(UiStyle.gap(0))
	yes_b = _button("Save", "main", ["Enter", "PadA"], confirm)
	del_b = _button("Delete", "danger", [], delete)
	no_b = _button("Cancel", "plain", ["Escape", "PadB"], cancel)
	for b: UiSlab in [yes_b, del_b, no_b]:
		row.add_child(b)
	body.add_child(row)
	add_to_group("ui_keys")


func _row(h: float) -> UiChoice:
	var c := UiChoice.make("", [], null)
	c.stretch = true
	c.item_h = h
	body.add_child(c)
	return c


func _button(text: String, kind: String, codes: Array, does: Callable) -> UiSlab:
	var b := UiSlab.make(text, kind, codes)
	b.tall = 52.0
	b.font_size = 24
	b.pressed.connect(does)
	return b


## The gamepad was used last (true), or the keyboard.
func show_pad(on: bool) -> void:
	_pad = on


# ---------------------------------------------------------------- opening it

## Keep `what` for `car_id`, at place `k` (-1: the first empty one; none: the first).
func keep(car_id: String, what: Dictionary, k: int = -1) -> void:
	_start(car_id, false)
	setup = what.duplicate()
	if k < 0:
		k = maxi(0, _list.find({}))
	set_texts("Save this set-up", "%s. The %s can load it on every track." % [words(setup, _wing, true), String(UiData.car_info(car).name)])
	_open(k)


## Rename or delete the preset at place `k` of `car_id`.
func edit(car_id: String, k: int) -> void:
	_start(car_id, true)
	setup = _list[k].duplicate()
	if setup.is_empty():
		return
	set_texts(String(setup.name), "%s. Give it another name, or delete it." % words(setup, _wing, true))
	_open(k)


func _start(car_id: String, change: bool) -> void:
	car = car_id
	editing = change
	_list = UiData.get_presets(car)
	_wing = UiData.upgrade_levels(car)[Upgrades.index_of("wing")]
	del_b.visible = change


func _open(k: int) -> void:
	var some := _list.any(func(p: Dictionary) -> bool: return not p.is_empty())
	place_c.visible = some and not editing
	_place_gap.visible = place_c.visible
	var opts: Array = []
	for i in _list.size():
		var p := _list[i]
		opts.append({"id": i, "text": "Empty" if p.is_empty() else String(p.name), "sub": "" if p.is_empty() else words(p, _wing)})
	place_c.options = opts
	field.text = _auto
	_go_to(k)
	open()
	_light(names_c if _pad else field) # (a gamepad can't type: it starts on the names to pick from)
	field.begin()


func close() -> void:
	field.end()
	super()


## It goes to place `k`: the names left to pick from, and the one written in, unless you typed your own.
func _go_to(k: int) -> void:
	place = k
	place_c.value = k
	var taken: Array = []
	for i in _list.size():
		if i != k or editing:
			taken.append(String(_list[i].get("name", "")))
	var opts: Array = []
	for n: String in names(setup, _wing, taken).slice(0, SHOWN):
		opts.append({"id": n, "text": n})
	names_c.options = opts
	var mine := field.text != _auto
	_auto = String(opts[0].text) if _list[k].is_empty() else String(_list[k].name)
	field.hint = SaveData.preset_name("", k)
	if mine:
		names_c.value = field.text
	else:
		_write(_auto)
	yes_b.text = "Rename" if editing else ("Save" if _list[k].is_empty() else "Replace %s" % String(_list[k].name))


## Write `name` into the line, marked: the next letter typed replaces it.
func _write(name_: String) -> void:
	field.text = name_
	field.line.select_all()
	names_c.value = name_


# ---------------------------------------------------------------- words

## The tyres and the wing of `s` in a few words, for a car with `wing` levels of the wing: "Soft, wing 2"
## (`long`: "Soft tyres, wing 2").
static func words(s: Dictionary, wing: int, long := false) -> String:
	var out := String(Tyres.def(int(s.compound)).name) + (" tyres" if long else "")
	if wing > 0:
		var use := mini(wing, int(s.wing))
		out += ", wing %d" % use if use > 0 else ", no wing"
	return out


## Names for `s`, the one that suits it best first, without those in `taken`.
static func names(s: Dictionary, wing: int, taken: Array = []) -> Array:
	var use := mini(wing, int(s.wing))
	var first: Array = ["Sprint", "All-round", "Long race", "Rally"].slice(int(s.compound), int(s.compound) + 1)
	if wing > 0 and use == 0:
		first.insert(0 if int(s.compound) == Tyres.DEFAULT else 1, "Top speed")
	elif wing > 0 and use == wing:
		first.append("Corners")
	var out: Array = []
	for n: String in first + NAMES:
		if not out.has(n) and not taken.has(n):
			out.append(n)
	return out


# ---------------------------------------------------------------- what the buttons do

func confirm() -> void:
	UiSound.play("ui_confirm")
	UiData.set_preset(car, place, field.text, setup)
	close()
	changed.emit()


func delete() -> void:
	UiSound.play("ui_confirm")
	UiData.drop_preset(car, place)
	close()
	changed.emit()


func cancel() -> void:
	UiSound.play("ui_back")
	close()


# ---------------------------------------------------------------- keys

## What the arrows go to: the rows from top to bottom, the buttons side by side in the last.
func rows() -> Array:
	var out: Array = [[field], [names_c]]
	if place_c.visible:
		out.append([place_c])
	out.append([yes_b, del_b, no_b] if del_b.visible else [yes_b, no_b])
	return out


## The keys are on `c` now.
func _light(c: Control) -> void:
	_at = c
	for s: Control in [field, names_c, place_c, yes_b, del_b, no_b]:
		s.set("focused", s == c)
	yes_b.key_rests = c == del_b or c == no_b # (Enter presses that one then)


func _move(dir: String) -> void:
	var list := rows()
	var r := 0
	while not (list[r] as Array).has(_at):
		r += 1
	var to: Control = _at
	if dir == "up" or dir == "down":
		var next := clampi(r + (1 if dir == "down" else -1), 0, list.size() - 1)
		to = list[next][0] if next != r else _at
	elif _at is UiChoice:
		(_at as UiChoice).nav(dir)
	else:
		var row: Array = list[r] # (in the name's row left and right are the text cursor's)
		to = row[clampi(row.find(_at) + (1 if dir == "right" else -1), 0, row.size() - 1)]
	if to != _at:
		UiSound.play("ui_move")
		_light(to)


## Keys and pad while it is open (the menu hands over its input); letters are the name's.
func handle_keys(inp: Object) -> void:
	if inp.consume(["Escape", "PadB", "PadStart"]):
		cancel()
		return
	var dir := String(inp.nav_dir())
	for d: String in ["up", "down", "left", "right"]:
		if inp.consume(["Arrow" + d.capitalize()]) and dir == "":
			dir = d
	if dir != "":
		_move(dir)
	if inp.consume(["Enter", "NumpadEnter", "PadA"]):
		if _at == del_b or _at == no_b:
			(_at as UiSlab).accept()
		else:
			confirm()
	elif not field.line.has_focus():
		field.begin() # (the letters keep going to the name)
