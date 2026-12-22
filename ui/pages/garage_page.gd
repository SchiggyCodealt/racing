class_name GaragePage
extends UiPage
## garage_page.gd (v7.0.0): the garage: the picked car on its turntable, what it can be given and what it
## looks like.
## - Left: UPGRADES or LOOKS (Tab, X on the pad). The upgrades: every part (sim/upgrades.gd) in the order
##   of what it does, with its levels as blocks and the next one's price; a part that builds on another one
##   sits under it. The looks: the paint, the livery and the underglow, free to change.
## - Right: the picked part: its level, what it does now and at the next level, the car's numbers with
##   what the next level adds in green, and the yellow button that buys it. The supercharger, the aero tune
##   and the nitro tune are fitted by hand (ui/trial_screen.gd): the game asks first.
## - Bottom: every car. A car that isn't yours shows its price and can be bought here.

const CarStrip := preload("res://ui/pages/car_strip.gd")
const LEFT_W := 396.0
const RIGHT_W := 320.0
## The parts as the list shows them (the save file keeps its own order), and those that build on the one
## above them.
const ORDER := ["engine", "supercharger", "nitro", "nitrotune", "tyres", "loose", "suspension", "brakes", "weight", "aero", "wing"]
const SUBS := ["supercharger", "nitrotune", "aero"]

## "parts" or "looks" (kept while the game runs).
var view := "parts"
## The part picked in the list.
var part := "engine"
var stand: CarStand
var name_l: Label
var view_c: UiChoice
var list: UiPickList
var looks_box: VBoxContainer
var paint_c: UiGridChoice
var livery_c: UiGridChoice
var glow_c: UiGridChoice
var side: PanelContainer
var part_l: Label
var level_l: Label
## "Now" and "Level 6" with what the part does then.
var now_l: Label
var next_l: Label
var _next_c: Label
var _effects: VBoxContainer
var what_l: Label
var bars: UiBars
var buy_btn: UiSlab
var strip: UiTiles
var _band: Control


func _init() -> void:
	super()
	name = "GaragePage"
	tab = "garage"
	covers_world = true
	stand = CarStand.new()
	stand.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(stand)
	var col := UiStyle.vbox(0)
	UiStyle.place(col, [0, 0, 0, 0], [UiStyle.EDGE, 18, UiStyle.EDGE + LEFT_W, 0])
	add_child(col)
	var head := UiStyle.hbox(16)
	name_l = UiStyle.label("", "display_bold", 52)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	view_c = UiChoice.make("", [{"id": "parts", "text": "Upgrades"}, {"id": "looks", "text": "Looks"}], "parts")
	view_c.quiet = true
	view_c.item_h = 36.0
	view_c.pad_x = 14.0
	view_c.even = false
	view_c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	view_c.changed.connect(func(v: Variant) -> void: show_view(String(v)))
	head.add_child(view_c)
	col.add_child(head)
	col.add_child(UiStyle.gap(0, 10))
	list = UiPickList.new()
	list.custom_minimum_size.x = LEFT_W
	list.picked.connect(func(i: int) -> void:
		set_at(list, false)
		part = ORDER[i]
		refresh())
	list.chosen.connect(func(_i: int) -> void: go_on())
	col.add_child(list)
	looks_box = UiStyle.vbox(18)
	looks_box.custom_minimum_size.x = LEFT_W
	var lp := UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [16, 14, 16, 16]))
	lp.mouse_filter = Control.MOUSE_FILTER_STOP
	var lv := UiStyle.vbox(20)
	lp.add_child(lv)
	looks_box.add_child(lp)
	paint_c = _grid("Paint", 7, "paint")
	lv.add_child(paint_c)
	livery_c = _grid("Livery", 3, "livery")
	livery_c.cell_h = 36.0
	lv.add_child(livery_c)
	glow_c = _grid("Underglow", 8, "glow")
	lv.add_child(glow_c)
	col.add_child(looks_box)
	# the picked part
	side = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [18, 14, 18, 18]))
	side.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(side, [1, 0, 1, 0], [-UiStyle.EDGE - RIGHT_W, 18, -UiStyle.EDGE, 0])
	add_child(side)
	var box := UiStyle.vbox(0)
	side.add_child(box)
	level_l = UiStyle.label("", "display", UiStyle.T_SMALL, UiStyle.TEXT_3, 0.08, true)
	box.add_child(level_l)
	part_l = UiStyle.label("", "display_bold", UiStyle.T_SUB, UiStyle.TEXT, 0.02, true, false, false, 36)
	box.add_child(part_l)
	_effects = UiStyle.vbox(0)
	box.add_child(_effects)
	now_l = _effect_row("Now", UiStyle.TEXT)[1]
	var nr := _effect_row("", UiStyle.GOOD)
	_next_c = nr[0]
	next_l = nr[1]
	box.add_child(UiStyle.gap(0, 8))
	what_l = body_text(RIGHT_W - 36.0, 16)
	what_l.custom_minimum_size.y = 72
	box.add_child(what_l)
	box.add_child(UiStyle.gap(0, 10))
	bars = UiBars.new()
	bars.row_h = 26.0
	bars.name_w = 52.0
	bars.value_w = 76.0
	box.add_child(bars)
	box.add_child(UiStyle.gap(0, 14))
	buy_btn = UiSlab.make("Buy", "main", ["Enter", "PadA"])
	buy_btn.tall = 52.0
	buy_btn.pad_x = 16.0
	buy_btn.font_size = 24
	buy_btn.most_w = RIGHT_W - 50.0
	buy_btn.pressed.connect(go_on)
	var bm := UiStyle.margin([7, 0, 7, 0]) # (the lean stays inside the panel)
	bm.add_child(buy_btn)
	box.add_child(bm)
	# the cars
	var s := CarStrip.add_to(self)
	strip = s.strip
	_band = s.band
	strip.picked.connect(func(i: int) -> void:
		set_at(strip, false)
		menu.select_car(UiData.car_ids()[i]))
	strip.chosen.connect(func(_i: int) -> void: go_on())
	for c: Control in [list, view_c, paint_c, livery_c, glow_c, buy_btn, strip]:
		add_stop(c)
	at = list
	resized.connect(_place_car)
	_band.resized.connect(_place_car)


## A line of the table over the bars: [what it is, the words beside it].
func _effect_row(cap: String, ink: Color) -> Array:
	var r := UiStyle.hbox(0)
	var c := UiStyle.label(cap, "display", UiStyle.T_BODY, UiStyle.TEXT_3)
	c.custom_minimum_size = Vector2(66, 24)
	r.add_child(c)
	var l := UiStyle.label("", "display", UiStyle.T_BODY, ink, 0.0, false, true)
	r.add_child(l)
	_effects.add_child(r)
	return [c, l]


func _grid(cap: String, columns: int, key: String) -> UiGridChoice:
	var g := UiGridChoice.new()
	g.caption = cap
	g.columns = columns
	g.changed.connect(func(v: Variant) -> void:
		set_at(g, false)
		UiData.set_look(UiData.picked_car(), key, int(v))
		refresh())
	return g


func _place_car() -> void:
	var l := UiStyle.EDGE + LEFT_W + 10.0
	stand.room = Rect2(l, 10.0, maxf(200.0, size.x - l - UiStyle.EDGE - RIGHT_W - 10.0), maxf(200.0, size.y - _band.size.y - 10.0))


func open() -> void:
	at = list if view == "parts" else paint_c
	super()
	_place_car()


## "parts" or "looks".
func show_view(v: String) -> void:
	view = v
	refresh()
	set_at(list if v == "parts" and UiData.owns_car(UiData.picked_car()) else (paint_c if v == "looks" and not paint_c.disabled else strip), false)


## Part `id` as the list and the panel show it: {id, name, what, level, top, open (its needed part is
## there), needs, price, short (the money missing), next (the level the button buys, 0 none)}.
static func part_state(car: String, id: String) -> Dictionary:
	var p := Upgrades.part(id)
	var levels := UiData.upgrade_levels(car)
	var lv: int = levels[Upgrades.index_of(id)]
	var top := Upgrades.max_level(id)
	var price := UiData.upgrade_price(car, id) if lv < top else 0
	return {"id": id, "name": String(p.name), "what": String(p.what), "level": lv, "top": top, "open": Upgrades.is_open(id, levels),
		"needs": Upgrades.needs(id), "price": price, "short": maxi(0, price - UiData.money()), "next": lv + 1 if lv < top else 0}


func refresh() -> void:
	var car := UiData.picked_car()
	var info := UiData.car_info(car)
	var cname := String(info.name)
	var own := UiData.owns_car(car)
	var levels := UiData.upgrade_levels(car)
	var looks := UiData.get_looks(car)
	fit_title(name_l, cname, 52, LEFT_W - 170.0)
	view_c.value = view
	list.visible = view == "parts"
	looks_box.visible = view == "looks"
	# the parts
	var rows: Array = []
	for id: String in ORDER:
		var s := part_state(car, id)
		var r := {"text": s.name, "pips": [s.level, s.top], "sub": SUBS.has(id), "tip": "%s: %s" % [s.name, s.what]}
		if not own:
			r.value = ""
			r.dim = true
		elif int(s.next) == 0:
			r.value = "Full"
			r.dim = true
		elif not s.open:
			r.value = "%s %d" % [String(Upgrades.part(String(s.needs.part)).name), int(s.needs.level)]
			r.dim = true
		else:
			r.value = UiFormat.money(int(s.price))
			r.tone = UiStyle.GOOD if int(s.short) == 0 else UiStyle.TEXT_3
		rows.append(r)
	list.rows = rows
	list.at = ORDER.find(part)
	# the looks
	for g: Array in [[paint_c, "paint"], [livery_c, "livery"], [glow_c, "glow"]]:
		var c: UiGridChoice = g[0]
		var opts: Array = []
		var ds := Looks.list(String(g[1]))
		for k in ds.size():
			var o := {"id": k, "text": String(ds[k].name)}
			if g[1] == "paint":
				o.swatch = Looks.paint_color(car, k)
			elif g[1] == "glow":
				o.swatch = Looks.glow_color(k)
			if ds[k].has("what"):
				o.tip = "%s: %s" % [String(ds[k].name), String(ds[k].what)]
			opts.append(o)
		c.options = opts
		c.value = int(looks[g[1]])
		c.disabled = not own
	# the panel on the right
	var to := levels.duplicate()
	if not own:
		_show_car_to_buy(car, info)
	elif view == "looks":
		level_l.text = "Looks"
		part_l.text = cname
		_effects.visible = false
		what_l.text = "Paint, livery and underglow are free and change nothing about how it drives. They show in every race."
		buy_btn.visible = false
	else:
		var s := part_state(car, part)
		level_l.text = "Level %d of %d" % [int(s.level), int(s.top)]
		part_l.text = s.name
		_effects.visible = true
		now_l.text = Upgrades.effect_brief(part, int(s.level))
		next_l.get_parent().visible = int(s.next) > 0
		_next_c.text = "Level %d" % int(s.next)
		next_l.text = Upgrades.effect_brief(part, int(s.next))
		buy_btn.visible = int(s.next) > 0
		what_l.text = "%s." % CarPage._capital(String(s.what))
		if int(s.next) > 0:
			if s.open:
				to[Upgrades.index_of(part)] = int(s.next)
				buy_btn.disabled = int(s.short) > 0
				buy_btn.text = ("Buy %s" % UiFormat.money(int(s.price))) if int(s.short) == 0 else "Need %s more" % UiFormat.money(int(s.short))
				if Upgrades.has_trial(part):
					what_l.text += " You fit it by hand: a miss costs half the price."
			else:
				buy_btn.disabled = true
				buy_btn.text = "Needs %s %d" % [String(Upgrades.part(String(s.needs.part)).name), int(s.needs.level)]
	bars.bars = CarStrip.bars(car, levels, to)
	stand.show_car(car, levels, looks)
	CarStrip.fill(strip)


func _show_car_to_buy(car: String, info: Dictionary) -> void:
	var price := UiData.car_price(car)
	var short := price - UiData.money()
	level_l.text = "Not yours yet"
	part_l.text = String(info.name)
	_effects.visible = false
	what_l.text = String(info.description)
	buy_btn.visible = true
	buy_btn.disabled = short > 0
	buy_btn.text = "Buy %s" % UiFormat.money(price) if short <= 0 else "Need %s more" % UiFormat.money(short)


## Buy: the picked part's next level, or the car when it isn't yours.
func go_on() -> void:
	var car := UiData.picked_car()
	if not UiData.owns_car(car):
		menu.buy_car.emit(car)
		return
	if view == "looks" or not buy_btn.visible:
		return
	menu.upgrade.emit(part)


func keys(inp: Object) -> bool:
	if inp.consume(["Tab", "PadX"]):
		UiSound.play("ui_move")
		show_focus(true)
		show_view("looks" if view == "parts" else "parts")
		return true
	return false


func prompts() -> Array:
	var car := UiData.picked_car()
	var out: Array = []
	if not UiData.owns_car(car):
		out.append({"keys": ["Enter"], "pad": ["PadA"], "text": "Buy"})
	elif view == "parts":
		if buy_btn.visible: # (not at the part's top level)
			out.append({"keys": ["Enter"], "pad": ["PadA"], "text": "Buy the level"})
		out.append({"keys": ["ArrowUp", "ArrowDown"], "pad": ["PadNav"], "text": "Pick a part"})
	else:
		out.append({"keys": ["ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"], "pad": ["PadNav"], "text": "Pick a look"})
	out.append({"keys": ["Tab"], "pad": ["PadX"], "text": "Looks" if view == "parts" else "Upgrades"})
	out.append({"keys": ["KeyC"], "pad": ["PadY"], "text": "Next car"})
	out.append({"keys": ["Escape"], "pad": ["PadB"], "text": "Back"})
	return out


func note() -> String:
	var levels := UiData.upgrade_levels(UiData.picked_car())
	var have := 0
	var top := 0
	for p: Dictionary in Upgrades.PARTS:
		have += levels[Upgrades.index_of(String(p.id))]
		top += Upgrades.max_level(String(p.id))
	return "%d of %d upgrade levels" % [have, top] if UiData.owns_car(UiData.picked_car()) else ""
