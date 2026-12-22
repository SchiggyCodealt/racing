class_name AiPage
extends UiPage
## ai_page.gd (v7.0.0): the AI Lab: every car can have an AI driver of its own, taught by you.
## - Left: the picked car's AI: whether it has one, how far it is, and the yellow TRAIN, which opens the
##   training screen (modes/train_mode.gd) with that car and the picked track. With an AI: watch it drive
##   or race it (both go on to the usual race pages), and Save. Load takes a network file.
## - Right: its network as it was saved, drawn (ui/network_view.gd).
## - Bottom: the cars, each with how many generations its AI has learned.

const CarStrip := preload("res://ui/pages/car_strip.gd")
const NetworkView := preload("res://ui/network_view.gd")
const LEFT_W := 420.0
const RIGHT_W := 380.0

## Returns car `id`'s network for the picture: {sizes, weights, acts} or {} (the game sets it).
var net_of: Callable = Callable()
## Returns car `id`'s AI in short: {generation} or {} (the game sets it).
var info_of: Callable = Callable()
var stand: CarStand
var stamp: UiStamp
var name_l: Label
var text_l: Label
var facts: UiTower
var train_btn: UiSlab
var watch_btn: UiSlab
var race_btn: UiSlab
var load_btn: UiSlab
var save_btn: UiSlab
var net_box: PanelContainer
var net_view: Control
var strip: UiTiles
var _band: Control


func _init() -> void:
	super()
	name = "AiPage"
	tab = "ai"
	covers_world = true
	stand = CarStand.new()
	stand.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(stand)
	var col := UiStyle.vbox(0)
	UiStyle.place(col, [0, 0, 0, 0], [UiStyle.EDGE, 28, UiStyle.EDGE + LEFT_W, 0])
	add_child(col)
	stamp = UiStamp.make("AI", "", UiStyle.TEXT)
	col.add_child(stamp)
	col.add_child(UiStyle.gap(0, 12))
	name_l = UiStyle.label("", "display_bold", UiStyle.T_TITLE)
	col.add_child(name_l)
	col.add_child(UiStyle.gap(0, 6))
	text_l = body_text(LEFT_W - 40.0)
	text_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(text_l)
	col.add_child(UiStyle.gap(0, 14))
	facts = UiTower.new()
	facts.least_w = LEFT_W - 40.0
	facts.row_h = 32.0
	facts.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(facts)
	col.add_child(UiStyle.gap(0, 20))
	var row := UiStyle.hbox(10)
	row.add_child(UiStyle.gap(0))
	train_btn = UiSlab.make("Train", "main", ["Enter", "PadA"])
	train_btn.pressed.connect(go_on)
	row.add_child(train_btn)
	watch_btn = UiSlab.make("Watch it", "plain")
	watch_btn.pressed.connect(func() -> void: _race("watch"))
	row.add_child(watch_btn)
	race_btn = UiSlab.make("Race it", "plain")
	race_btn.pressed.connect(func() -> void: _race("duel"))
	row.add_child(race_btn)
	col.add_child(row)
	# the network
	net_box = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [14, 14, 14, 14]))
	net_box.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(net_box, [1, 0, 1, 0], [-UiStyle.EDGE - RIGHT_W, 28, -UiStyle.EDGE, 0])
	add_child(net_box)
	var nb := UiStyle.vbox(8)
	net_box.add_child(nb)
	nb.add_child(UiStyle.label("What it learned", "display_bold", 26, UiStyle.TEXT, 0.03, true, false, false, 28))
	var nt := body_text(RIGHT_W - 28.0, UiStyle.T_SMALL)
	nt.text = "Left what it senses, right what it does. Blue lines push one way, red ones the other; thick ones count most."
	nb.add_child(nt)
	net_view = NetworkView.new()
	net_view.live = false
	net_view.custom_minimum_size = Vector2(RIGHT_W - 28.0, 296)
	nb.add_child(net_view)
	var fr := UiStyle.hbox(10)
	fr.add_child(UiStyle.gap(0))
	save_btn = UiSlab.small("Save to a file")
	save_btn.tooltip_text = "Keep this AI as a file, to load it later or on another PC"
	save_btn.pressed.connect(func() -> void: menu.save_network.emit())
	fr.add_child(save_btn)
	load_btn = UiSlab.small("Load a file")
	load_btn.tooltip_text = "Load a saved AI as this car's own"
	load_btn.pressed.connect(func() -> void: menu.load_network.emit())
	nb.add_child(fr)
	fr.add_child(load_btn)
	# the cars
	var s := CarStrip.add_to(self)
	strip = s.strip
	_band = s.band
	strip.picked.connect(func(i: int) -> void:
		set_at(strip, false)
		menu.select_car(UiData.car_ids()[i]))
	strip.chosen.connect(func(_i: int) -> void: go_on())
	for c: Control in [strip, train_btn, watch_btn, race_btn, save_btn, load_btn]:
		add_stop(c)
	at = strip
	resized.connect(_place_car)
	_band.resized.connect(_place_car)


func _place_car() -> void:
	var l := UiStyle.EDGE + LEFT_W - 20.0
	stand.room = Rect2(l, 10.0, maxf(200.0, size.x - l - UiStyle.EDGE - RIGHT_W - 10.0), maxf(200.0, size.y - _band.size.y - 10.0))


func open() -> void:
	at = strip
	super()
	_place_car()


func refresh() -> void:
	var car := UiData.picked_car()
	var cname := String(UiData.car_info(car).name)
	var st := UiData.ai_status()
	stamp.text = "A driver you teach yourself"
	fit_title(name_l, "%s AI" % cname, UiStyle.T_TITLE, LEFT_W)
	if st.ready:
		text_l.text = "It drives the %s on its own. Train it on more tracks to make it quicker and safer." % cname
		var on: Array = st.get("trained_on", [])
		var names := PackedStringArray(on.map(func(id: Variant) -> String: return track_name(id)))
		var rows: Array = [{"text": "Generation", "value": str(st.get("generation", "?")), "tip": "How many rounds of learning it has behind it"},
			{"text": "Trained on", "value": "%s%s" % [names[0] if not names.is_empty() else "—", " and %d more" % (names.size() - 1) if names.size() > 1 else ""], "tip": ", ".join(names)},
			{"text": "Score", "value": UiFormat.points(float(st.get("fitness", 0))), "tip": "How well its best round went: distance, speed and clean driving"}]
		var trained := String(st.get("trained_car", car))
		if trained != car and UiData.car_ids().has(trained):
			rows.append({"text": "Learned with", "value": "the %s" % String(UiData.car_info(trained).name), "tone": UiStyle.ACCENT,
				"tip": "Train it with the %s and it learns this car too" % cname})
		facts.rows = rows
	else:
		text_l.text = "This car has no AI of its own yet. Train one: a whole crowd of beginners starts on a track of your choice, the best ones carry on, and after a while they drive like pros."
	facts.visible = st.ready
	train_btn.text = "Train more" if st.ready else "Train one"
	watch_btn.visible = st.ready
	race_btn.visible = st.ready
	save_btn.visible = st.ready
	var net: Dictionary = net_of.call(car) if net_of.is_valid() else {}
	net_view.visible = not net.is_empty()
	(net_box.get_child(0).get_child(0) as Label).text = "What it learned" if not net.is_empty() else "Got one saved?"
	(net_box.get_child(0).get_child(1) as Label).text = "Left what it senses, right what it does. Blue lines push one way, red ones the other; thick ones count most." if not net.is_empty() \
		else "Load an AI you saved as a file before."
	net_view.draw_net(net)
	net_box.reset_size()
	stand.show_car(car, UiData.upgrade_levels(car), UiData.get_looks(car))
	CarStrip.fill(strip)
	if info_of.is_valid():
		var ids := UiData.car_ids()
		for k in ids.size():
			var inf: Dictionary = info_of.call(ids[k])
			strip.tiles[k].side = "Gen %s" % str(inf.generation) if not inf.is_empty() else ""
			strip.tiles[k].side_color = UiStyle.GOOD
			strip.tiles[k].locked = false


static func track_name(id: Variant) -> String:
	for i in UiData.track_count():
		if UiData.track_id(i) == String(id):
			return String(UiData.track_info(i).name)
	return String(id)


func go_on() -> void:
	menu.train_ai.emit()


## Watch it drive or race it: the race pages with your own AI as the driver.
func _race(kind: String) -> void:
	menu.select_opponent(UiData.MY_AI)
	menu.go_tab("race")
	menu.open_races(kind)


func prompts() -> Array:
	return [{"keys": ["Enter"], "pad": ["PadA"], "text": train_btn.text}, {"keys": ["ArrowLeft", "ArrowRight"], "pad": ["PadNav"], "text": "Pick a car"},
		{"keys": ["ArrowUp"], "pad": [], "text": "Its buttons"}, {"keys": ["Escape"], "pad": ["PadB"], "text": "Back"}]
