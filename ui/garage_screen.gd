class_name GarageScreen
extends "res://ui/dialog_screen.gd"
## garage_screen.gd (v6.43.0): the garage, a page of its own for the picked car's upgrades and looks, so
## the car page keeps its room however many parts there are. It opens from the car page (its Garage
## button or U) and from the menu (the Garage button beside RACE, or U), over either; Back returns there.
## - A line: the car, how many upgrade levels it has of all, your money.
## - Left: the car on a turntable (ui/car_stand.gd), in its current configuration: the parts its upgrades
##   show and its paint, livery and underglow; drag it to turn it. Under it its top speed and mass, and the
##   Looks row: paint, livery and underglow (a click the next one, a right click the one before).
## - Right: every upgrade part as a row: its key, its chip (level pips and the next level's price; what
##   opens it while it is shut, MAX when it is full) and a line on what it does now and next, or what it
##   needs ("Needs Engine 5: now 3") and whether it is fitted with the trial of arrows.
## The chips and the looks buttons are the car page's own (CarScreen builds, refreshes and wires them:
## a chip asks the game to buy, which asks first); this page lays them out, adds the lines and the car,
## and moves the highlight.
##
## Keys: 1-9, 0 and - buy that part's next level, P / V / G the paint, livery and underglow (Shift: the
## one before), C / Shift+C the next / previous car, arrows / WASD move the highlight (the chips, the looks),
## Enter or Space presses it, Esc or Backspace goes back. Gamepad: the d-pad / stick moves, A presses,
## LB / RB the car, B goes back.

const PadRing := preload("res://ui/pad_ring.gd")
const PadNav := preload("res://ui/pad_nav.gd")
const CarStandScript := preload("res://ui/car_stand.gd")
## The part keys, in the parts' order (the car page's).
const KEYS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-"]

## The car page whose chips, looks buttons and actions this page uses.
var page: Control
var stand: SubViewportContainer
var info_l: Label
var stats_l: Label
var looks_note: Label
var money_l: Label
## the parts: [{row, chip, line}] in the parts' order
var rows: Array = []
var hint: Label
var _grid: GridContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _parts_head: Label
var _ring: Control
var _at: Control = null   # the control the highlight is on (null: none)


func _init(p_page: Control = null) -> void:
	super("Garage")
	name = "GarageScreen"
	max_width = 1180.0
	page = p_page
	close_button.tooltip_text = "Back"
	(close_button.get_meta("label") as Label).text = "Back"
	info_l = UiStyle.label("", "text", UiStyle.FS_M, UiStyle.TEXT_2, 0.0, false, false, false, 22)
	info_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info_l.custom_minimum_size.x = 1
	var im := UiStyle.margin([0, UiStyle.S1, 0, UiStyle.S4])
	im.add_child(info_l)
	body.add_child(im)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", UiStyle.S5)
	_grid.add_theme_constant_override("v_separation", UiStyle.S4)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_grid)
	# left: the car, its numbers, its looks
	_left = UiStyle.vbox(UiStyle.S2)
	_left.custom_minimum_size.x = 430
	var sp := UiStyle.panel(UiStyle.box(UiStyle.BG_0, false, [0, 0, 0, 0]))
	stand = CarStandScript.new()
	stand.custom_minimum_size = Vector2(430, 262)
	sp.add_child(stand)
	_left.add_child(sp)
	stats_l = UiStyle.label("", "text", UiStyle.FS_S, UiStyle.TEXT_2, 0.0, false, false, false, 18)
	stats_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stats_l.custom_minimum_size.x = 1
	_left.add_child(stats_l)
	var lcap := UiStyle.label("Looks", "display_bold", UiStyle.FS_S, UiStyle.TEXT_2, 0.1, true, false, false, UiStyle.FS_S)
	lcap.mouse_filter = Control.MOUSE_FILTER_PASS
	lcap.tooltip_text = "How the car looks, free and kept for each car on every track: its paint, a livery painted over it and an underglow light on the road under it. A click picks the next one, a right click the one before. Looks only: the car drives the same."
	var lcm := UiStyle.margin([0, UiStyle.S3, 0, 0])
	lcm.add_child(lcap)
	_left.add_child(lcm)
	var looks_row := UiStyle.hbox(UiStyle.S1)
	looks_row.name = "LooksRow"
	if page != null:
		for key: String in ["paint", "livery", "glow"]:
			var b: Button = page.look_btns[key]
			if b.get_parent() != null:
				b.get_parent().remove_child(b)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(110, 30)
			looks_row.add_child(b)
	_left.add_child(looks_row)
	looks_note = UiStyle.label("", "text", UiStyle.FS_S, UiStyle.TEXT_3, 0.0, false, false, false, 18)
	looks_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	looks_note.custom_minimum_size.x = 1
	_left.add_child(looks_note)
	_grid.add_child(_left)
	# right: the parts
	_right = UiStyle.vbox(UiStyle.S1)
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UiStyle.hbox(UiStyle.S2)
	var ucap := UiStyle.label("Upgrades", "display_bold", UiStyle.FS_S, UiStyle.TEXT_2, 0.1, true, false, false, UiStyle.FS_S)
	ucap.mouse_filter = Control.MOUSE_FILTER_PASS
	ucap.tooltip_text = "Upgrade the car, a level at a time, bought in order with your money. Some parts open once another is far enough (the supercharger at engine 5, the aero tune at weight 5, the nitro tune at nitro 5) and are fitted with a quick trial of arrows. Medal times stay the stock car's and the AI opponents keep their own car."
	head.add_child(ucap)
	_parts_head = UiStyle.label("", "text", UiStyle.FS_S, UiStyle.TEXT_3)
	_parts_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_parts_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_parts_head)
	var hm := UiStyle.margin([0, 0, 0, UiStyle.S1])
	hm.add_child(head)
	_right.add_child(hm)
	if page != null:
		var chips: Array = page.part_chips
		for k in chips.size():
			var chip: Button = chips[k]
			if chip.get_parent() != null:
				chip.get_parent().remove_child(chip)
			var row := UiStyle.hbox(UiStyle.S2)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var cap := KeyCap.in_btn(KEYS[k] if k < KEYS.size() else "")
			cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cap.custom_minimum_size.x = 20
			row.add_child(cap)
			chip.custom_minimum_size = Vector2(236, 30)
			chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			row.add_child(chip)
			var line := UiStyle.label("", "text", UiStyle.FS_S, UiStyle.TEXT_2, 0.0, false, false, false, 18)
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			line.custom_minimum_size.x = 1
			line.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_child(line)
			chip.mouse_entered.connect(func() -> void: _set_at(chip, false))
			_right.add_child(row)
			rows.append({"row": row, "chip": chip, "line": line})
	_grid.add_child(_right)
	# your money and the keys
	var foot := UiStyle.hbox(UiStyle.S4)
	money_l = UiStyle.label("", "display_bold", UiStyle.FS_L, UiStyle.TEXT, 0.02, false, true, false, UiStyle.FS_L)
	money_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	money_l.mouse_filter = Control.MOUSE_FILTER_PASS
	money_l.tooltip_text = "Your money: it buys cars and upgrades. Medals and wins against the AI pay it."
	foot.add_child(money_l)
	hint = UiStyle.label("1-9, 0, - buy a level · P V G looks · C next car · arrows move · Enter choose · Esc back", "text", UiStyle.FS_S, UiStyle.TEXT_3)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.custom_minimum_size.x = 1
	foot.add_child(hint)
	var fm := UiStyle.margin([0, UiStyle.S4, 0, 0])
	fm.add_child(foot)
	body.add_child(fm)
	_ring = PadRing.new()
	add_child(_ring)


func open() -> void:
	refresh()
	super()
	_set_at(_first(), false)


func close() -> void:
	_ring.set_target(null)
	_at = null
	super()


## Redraw from UiData for the picked car: the line, the car on its turntable, its numbers, the parts'
## lines and the looks note (the chips and the looks buttons are refreshed by the car page).
func refresh() -> void:
	var car := UiData.picked_car()
	var info := UiData.car_info(car)
	var cname := String(info.name)
	var owned := UiData.owns_car(car)
	var lv := UiData.upgrade_levels(car)
	var parts := UiData.upgrade_parts()
	var have := UiData.money()
	var got := 0
	var all := 0
	for k in parts.size():
		got += lv[k]
		all += int(parts[k].max)
	info_l.text = ("%s · %d of %d upgrade levels" % [cname, got, all]) if owned else "%s · not yours yet: %s on the car page" % [cname, UiFormat.money(UiData.car_price(car))]
	money_l.text = UiFormat.money(have)
	_parts_head.text = "%d of %d levels" % [got, all]
	var st := UiData.car_stats(car)
	stats_l.text = "%s · %d km/h · %.2f t%s" % [cname, roundi(float(st.top)), float(st.get("mass", 0.0)) / 1000.0,
		"" if Upgrades.is_stock(lv) else " with its upgrades"]
	var lk := UiData.get_looks(car)
	looks_note.text = Looks.text(lk) if owned else "Buy the %s to choose its looks" % cname
	stand.show_car(car, lv, lk)
	for k in rows.size():
		var r: Dictionary = rows[k]
		(r.line as Label).text = part_line(car, parts[k], lv, owned)
		(r.line as Label).tooltip_text = (r.chip as Control).tooltip_text
		(r.line as Label).add_theme_color_override("font_color", UiStyle.TEXT_3 if not owned or (r.chip as Control).get("needs_text") != "" else UiStyle.TEXT_2)
	if _at != null and not _nav().has(_at):
		_set_at(_first(), false)


## What part `p` of car `car` at `lv` does next and now, or what it needs (one line, the next level first so
## it shows in a narrow window): "Level 3: +15 % power (now +10 %)", "Level 1: +6 % power · arrow trial ·
## forced induction ...", "Needs Engine 5 (now 3), then level 1: +6 % power · arrow trial", "All 10 levels: +50 % power".
static func part_line(_car: String, p: Dictionary, lv: PackedInt32Array, owned := true) -> String:
	var id := String(p.id)
	var i := Upgrades.index_of(id)
	var level: int = lv[i]
	var top := int(p.max)
	var trial := " · arrow trial" if bool(p.get("trial", false)) else ""
	if not owned:
		return "Level 1: %s · %s" % [Upgrades.effect(id, 1), String(p.what)]
	var need: Dictionary = p.get("needs", {})
	if not need.is_empty():
		var have: int = lv[Upgrades.index_of(String(need.part))]
		if have < int(need.level):
			return "Needs %s %d (now %d), then level 1: %s%s" % [String(Upgrades.part(String(need.part)).name), int(need.level), have, Upgrades.effect(id, 1), trial]
	if level >= top:
		return "All %d levels: %s" % [top, Upgrades.effect(id, level)]
	if level == 0:
		return "Level 1: %s%s · %s" % [Upgrades.effect(id, 1), trial, String(p.what)]
	var now := Upgrades.effect(id, level).split(" ")
	return "Level %d: %s (now %s)%s" % [level + 1, Upgrades.effect(id, level + 1), now[0] + (" %" if now.size() > 1 and now[1] == "%" else ""), trial]


## The control the highlight is on (null: none), for tests.
func target() -> Control:
	return _at


## Where the highlight can go: the chips and the looks buttons (shown and on).
func _nav() -> Array:
	var out: Array = []
	for r: Dictionary in rows:
		out.append(r.chip)
	if page != null:
		for key: String in ["paint", "livery", "glow"]:
			out.append(page.look_btns[key])
	return out.filter(func(c: Control) -> bool: return c.is_visible_in_tree() and not (c as BaseButton).disabled)


func _first() -> Control:
	var nav := _nav()
	return nav[0] if not nav.is_empty() else null


func _set_at(c: Control, sound: bool) -> void:
	if sound and c != _at:
		UiSound.play("ui_move")
	_at = c
	if c != null and visible:
		_ring.set_target(c, true, 3.0)
	else:
		_ring.set_target(null)


## Keys and gamepad while the page is open (MainMenu forwards them).
func handle_keys(inp: Object) -> void:
	if inp.consume(["Escape", "Backspace", "PadB"]):
		UiSound.play("ui_back")
		close()
		return
	if page == null:
		return
	if inp.consume(["KeyC"]):
		page.cycle(-1 if inp.consume(["Shift+KeyC"]) else 1)
		UiSound.play("ui_move")
		refresh()
	var step := (1 if inp.consume(["PadRB"]) else 0) - (1 if inp.consume(["PadLB"]) else 0)
	if step != 0:
		page.cycle(step)
		UiSound.play("ui_move")
		refresh()
	for key: String in page.LOOK_KEYS: # P paint, V livery, G underglow (Shift: the one before)
		if inp.consume([page.LOOK_KEYS[key]]):
			page.step_look(key, -1 if inp.consume(["Shift+" + page.LOOK_KEYS[key]]) else 1)
			refresh()
	var keys: Array = page.PART_KEYS
	for k in mini(rows.size(), keys.size()):
		if inp.consume(keys[k]):
			_set_at(rows[k].chip, false)
			page.upgrade.emit(String(rows[k].chip.part_id))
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
		_at = _first()
	if dir != "" and _at != null:
		var next := PadNav.nearest_control(_at, dir, nav)
		if next != null:
			_set_at(next, true)
	if inp.consume(["Enter", "Space", "NumpadEnter", "PadA"]) and _at != null:
		(_at as BaseButton).pressed.emit()
		refresh()


func _on_layout(w: float) -> void:
	var inner := inner_width(w)
	var two := inner >= 900.0
	_grid.columns = 2 if two else 1
	_left.custom_minimum_size.x = clampf(inner * 0.4, 360.0, 470.0) if two else 0.0
	stand.custom_minimum_size = Vector2(_left.custom_minimum_size.x if two else inner, 262.0 if two else minf(262.0, inner * 0.5))
	if _at != null and visible:
		_ring.set_target(_at, true, 3.0)
