class_name CarPage
extends UiPage
## car_page.gd (v7.0.0): the last step to a race: which car, on which tyres and with how much wing, then the
## yellow START.
## - The picked car stands in the middle of the page, turning, as it is now: its parts, paint and lights.
## - Left: what is about to start, the car's name, what it is good at, its five numbers with everything
##   bought, START (BUY with the price for a car you don't own) and the way to the garage.
## - Right: its set-up for this track, free and kept for each car and track: the tyres (sim/tyres.gd) and
##   how much of its wing it uses.
## - Bottom: every car with your best time and medal on this track, or its price.
## It opens from the race page and from a cup (menu.ask_car); menu.start_pending() starts what was chosen.

const CarStrip := preload("res://ui/pages/car_strip.gd")
const LEFT_W := 372.0
const RIGHT_W := 300.0

## The track the race is on ("" unknown: no set-up then).
var track_id := ""
var stand: CarStand
var stamp: UiStamp
var name_l: Label
var text_l: Label
var bars: UiBars
var go_btn: UiSlab
var garage_btn: UiSlab
var setup: PanelContainer
var setup_l: Label
var tyres_c: UiChoice
var tyres_l: Label
var wing_c: UiChoice
var wing_l: Label
var strip: UiTiles
var _band: Control


func _init() -> void:
	super()
	name = "CarPage"
	tab = "race"
	covers_world = true
	stand = CarStand.new()
	stand.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(stand)
	var col := UiStyle.vbox(0)
	UiStyle.place(col, [0, 0, 0, 0], [UiStyle.EDGE, 28, UiStyle.EDGE + LEFT_W, 0])
	add_child(col)
	stamp = UiStamp.make("", "", UiStyle.TEXT)
	col.add_child(stamp)
	col.add_child(UiStyle.gap(0, 12))
	name_l = UiStyle.label("", "display_bold", UiStyle.T_TITLE)
	col.add_child(name_l)
	col.add_child(UiStyle.gap(0, 6))
	text_l = body_text(LEFT_W - 20.0)
	text_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(text_l)
	col.add_child(UiStyle.gap(0, 14))
	bars = UiBars.new()
	bars.custom_minimum_size.x = LEFT_W - 20.0
	bars.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(bars)
	col.add_child(UiStyle.gap(0, 18))
	var row := UiStyle.hbox(18)
	row.add_child(UiStyle.gap(0))
	go_btn = UiSlab.make("Start", "main", ["Enter", "PadA"])
	go_btn.pressed.connect(go_on)
	row.add_child(go_btn)
	garage_btn = UiSlab.make("Garage", "plain", ["KeyU"])
	garage_btn.tooltip_text = "Buy upgrades for the car and change its looks"
	garage_btn.pressed.connect(func() -> void: menu.show_garage(true))
	row.add_child(garage_btn)
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	# the set-up for this track
	setup = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [16, 14, 16, 16]))
	setup.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(setup, [1, 0, 1, 0], [-UiStyle.EDGE - RIGHT_W, 28, -UiStyle.EDGE, 0])
	add_child(setup)
	var box := UiStyle.vbox(0)
	setup.add_child(box)
	box.add_child(UiStyle.label("Set-up", "display_bold", 26, UiStyle.TEXT, 0.03, true, false, false, 28))
	setup_l = UiStyle.label("", "text", UiStyle.T_SMALL, UiStyle.TEXT_2)
	setup_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	setup_l.custom_minimum_size.x = 1
	box.add_child(setup_l)
	box.add_child(UiStyle.gap(0, 16))
	tyres_c = UiChoice.make("Tyres", [], null)
	tyres_c.stretch = true
	tyres_c.item_h = 40.0
	tyres_c.pad_x = 4.0
	var opts: Array = []
	for i in Tyres.count():
		opts.append({"id": i, "text": String(Tyres.def(i).name), "tip": "%s tyres: %s" % [String(Tyres.def(i).name), Tyres.text(i)]})
	tyres_c.options = opts
	tyres_c.changed.connect(func(v: Variant) -> void:
		set_at(tyres_c, false)
		UiData.set_setup(UiData.picked_car(), track_id, "compound", int(v))
		refresh())
	box.add_child(tyres_c)
	box.add_child(UiStyle.gap(0, 8))
	tyres_l = body_text(RIGHT_W - 32.0, UiStyle.T_SMALL)
	tyres_l.custom_minimum_size.y = 64
	box.add_child(tyres_l)
	box.add_child(UiStyle.gap(0, 16))
	wing_c = UiChoice.make("Wing", [], null)
	wing_c.stretch = true
	wing_c.item_h = 40.0
	wing_c.pad_x = 4.0
	wing_c.changed.connect(func(v: Variant) -> void:
		set_at(wing_c, false)
		pick_wing(int(v)))
	box.add_child(wing_c)
	box.add_child(UiStyle.gap(0, 8))
	wing_l = body_text(RIGHT_W - 32.0, UiStyle.T_SMALL)
	wing_l.custom_minimum_size.y = 64
	box.add_child(wing_l)
	# the cars
	var s := CarStrip.add_to(self)
	strip = s.strip
	_band = s.band
	strip.picked.connect(func(i: int) -> void:
		set_at(strip, false)
		menu.select_car(UiData.car_ids()[i]))
	strip.chosen.connect(func(_i: int) -> void: go_on())
	for c: Control in [strip, go_btn, garage_btn, tyres_c, wing_c]:
		add_stop(c)
	at = strip
	resized.connect(_place_car)
	_band.resized.connect(_place_car)


## The car between the two columns and over the strip.
func _place_car() -> void:
	var l := UiStyle.EDGE + LEFT_W + 10.0
	stand.room = Rect2(l, 10.0, maxf(200.0, size.x - l - UiStyle.EDGE - RIGHT_W - 10.0), maxf(200.0, size.y - _band.size.y - 10.0))


func open() -> void:
	at = strip
	super()
	_place_car()


## Watch the AI drives any car; a race needs one that is yours.
func can_start() -> bool:
	return menu.pending == "watch_ai" or UiData.owns_car(UiData.picked_car())


## What the yellow button says for the race that was chosen.
func go_text() -> String:
	if menu.pending == "watch_ai":
		return "Watch"
	if menu.pending == "cup_start" or menu.pending == "cup_next":
		return "Race"
	return "Start"


func refresh() -> void:
	var car := UiData.picked_car()
	var info := UiData.car_info(car)
	var own := UiData.owns_car(car)
	var levels := UiData.upgrade_levels(car)
	var set_ := UiData.get_setup(car, track_id)
	var used := Upgrades.with_setup(levels, set_)
	stamp.number = menu.event_number(menu.pending, menu.pending_args)
	stamp.text = menu.event_text(menu.pending, menu.pending_args)
	fit_title(name_l, String(info.name), UiStyle.T_TITLE, LEFT_W)
	text_l.text = String(info.description)
	bars.bars = CarStrip.bars(car, used, used)
	if can_start():
		go_btn.text = go_text()
		go_btn.disabled = false
	else:
		var price := UiData.car_price(car)
		var have := UiData.money()
		go_btn.disabled = have < price
		go_btn.text = "Buy %s" % UiFormat.money(price) if have >= price else "Need %s more" % UiFormat.money(price - have)
	go_btn.tooltip_text = "" if not go_btn.disabled else "Medals, wins and good scores pay money"
	garage_btn.visible = own
	stand.show_car(car, used, UiData.get_looks(car))
	CarStrip.fill(strip, track_id)
	# the set-up: for your own car on a track that is known; an AI level drives without one
	setup.visible = own and track_id != "" and not (menu.pending == "watch_ai" and UiData.opponent() != UiData.MY_AI)
	if not setup.visible:
		return
	var t: Dictionary = Tracks.def(track_id)
	setup_l.text = "For %s (%s)" % [String(t.get("name", track_id)), surfaces(track_id)]
	tyres_c.value = int(set_.compound)
	tyres_l.text = "%s." % _capital(Tyres.text(int(set_.compound)))
	var wi := Upgrades.index_of("wing")
	var have_wing: int = levels[wi]
	var use := mini(have_wing, int(set_.wing))
	var w: Array = [{"id": 0, "text": "Off"}]
	for k in Upgrades.max_level("wing"):
		w.append({"id": k + 1, "text": str(k + 1), "off": k + 1 > have_wing})
	wing_c.options = w
	wing_c.value = use
	wing_c.disabled = have_wing == 0
	if have_wing == 0:
		wing_l.text = "No wing on this car yet. The garage sells one: more grip in fast corners, a little less top speed."
	else:
		var st := Upgrades.stats(car, used)
		wing_l.text = "More wing grips harder in fast corners and costs top speed. Now %.2f g at speed, %d km/h at most." % [float(st.gripFast), roundi(float(st.top))]


## A track's surfaces in small letters: "asphalt, dirt".
static func surfaces(id: String) -> String:
	var i := Tracks.ids().find(id)
	return String(UiData.track_info(i).get("surfaces", "Asphalt")).replace(" + ", ", ").to_lower() if i >= 0 else ""


static func _capital(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


## Use `n` levels of the wing on this track (every level bought is kept as "all of it", so a level bought
## later counts too).
func pick_wing(n: int) -> void:
	var car := UiData.picked_car()
	var have := UiData.upgrade_levels(car)[Upgrades.index_of("wing")]
	UiData.set_setup(car, track_id, "wing", n if n < have else int(SaveData.SETUP_KEYS.wing[2]))
	refresh()


func go_on() -> void:
	if go_btn.disabled:
		UiSound.play("ui_error")
		return
	menu.start_pending()


func prompts() -> Array:
	var out: Array = [{"keys": ["Enter"], "pad": ["PadA"], "text": go_text() if can_start() else "Buy"},
		{"keys": ["ArrowLeft", "ArrowRight"], "pad": ["PadNav"], "text": "Pick a car"}]
	if setup.visible:
		out.append({"keys": ["ArrowUp"], "pad": [], "text": "Tyres and wing"})
	if garage_btn.visible:
		out.append({"keys": ["KeyU"], "pad": [], "text": "Garage"})
	out.append({"keys": ["Escape"], "pad": ["PadB"], "text": "Back"})
	return out
