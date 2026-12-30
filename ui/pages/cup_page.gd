class_name CupPage
extends UiPage
## cup_page.gd (v7.0.0): the cups: three or four races in a row against the same AI drivers for a trophy.
## - No cup running: the strip of cups at the bottom (with the best trophy you won in each), left the picked
##   cup, how strong the AI drivers are with what winning pays at each level, and START CUP; right its
##   races as pictures and your trophies, one place per level. A shut cup says which tracks open it.
## - A cup running: its races with your places, the next one lit, the standings, RACE n and Quit cup. It
##   stays saved when you leave the page or the game.
## Data comes through UiData (cup_list, cup_pays) and `run_view`, which the game sets: UiData.cup_view of the
## cup in progress, {} none.

signal start_cup(cup_id: String, level: String)
signal next_race
signal quit_cup

const W := preload("res://ui/widgets.gd")
const LEFT_W := 430.0

## Returns the standings of the cup in progress ({} none): the game's UiData.cup_view(cup).
var run_view: Callable = Callable()
## The cup and the level picked last (kept while the game runs).
static var picked_cup := ""
static var picked_level := ""

var stamp: UiStamp
var name_l: Label
var text_l: Label
var level_c: UiChoice
var pay_l: Label
var go_btn: UiSlab
var quit_btn: UiSlab
var cards: UiCards
var cabinet: Cabinet
var rules_l: Label
var table: UiTower
var strip: UiTiles
var _band: PanelContainer
var _back: TextureRect
var _view: Dictionary = {}
var _cup: Dictionary = {}


## Your trophies of one cup: a place for every AI level, filled in its colour where you came first to third.
class Cabinet extends Control:
	const W := preload("res://ui/widgets.gd")
	var cup := "":
		set(v):
			cup = v
			queue_redraw()
	var level := "":
		set(v):
			level = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		custom_minimum_size = Vector2(400, 118)
		tooltip_text = "Finish a cup in the top three to win its trophy. Every level of the AI drivers has its own."

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UiStyle.PANEL)
		W.mid(self, UiStyle.font("display", UiStyle.T_SMALL, 0.08), UiStyle.T_SMALL, 16, 18, "YOUR TROPHIES", UiStyle.TEXT_3)
		var won: Dictionary = UiData.cup_trophies().get(cup, {})
		var ids := Opponents.ids()
		var w := (size.x - 32.0) / ids.size()
		for k in ids.size():
			var cx := 16.0 + (k + 0.5) * w
			var place := int(won.get(ids[k], 0))
			var kind := Cups.trophy(place)
			W.trophy(self, cx, 34.0, 42.0, UiStyle.MEDAL_COLORS[kind] if kind != "" else Color(1, 1, 1, 0.10))
			W.mid(self, UiStyle.font("display", 16), 16, cx, 95.0, "%s%s" % [Opponents.level_name(ids[k]), "" if place == 0 else " · %s" % Field.place_name(place)],
				UiStyle.TEXT if ids[k] == level else UiStyle.TEXT_3, HORIZONTAL_ALIGNMENT_CENTER, w - 4.0)


func _init() -> void:
	super()
	name = "CupPage"
	tab = "cups"
	covers_world = true
	_back = TextureRect.new()
	_back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	var scrim := ColorRect.new()
	scrim.color = Color(UiStyle.BG_0, 0.80)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)
	var col := UiStyle.vbox(0)
	UiStyle.place(col, [0, 0, 0, 0], [UiStyle.EDGE, 32, UiStyle.EDGE + LEFT_W, 0])
	add_child(col)
	stamp = UiStamp.make("", "")
	col.add_child(stamp)
	col.add_child(UiStyle.gap(0, 12))
	name_l = UiStyle.label("", "display_bold", UiStyle.T_TITLE)
	col.add_child(name_l)
	col.add_child(UiStyle.gap(0, 8))
	text_l = body_text(LEFT_W - 10.0, 18)
	text_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(text_l)
	col.add_child(UiStyle.gap(0, 20))
	level_c = UiChoice.make("AI drivers", [], null)
	level_c.stretch = true
	level_c.item_h = 50.0
	level_c.pad_x = 4.0
	level_c.changed.connect(func(v: Variant) -> void:
		set_at(level_c, false)
		picked_level = String(v)
		refresh())
	col.add_child(level_c)
	pay_l = body_text(LEFT_W - 10.0, 16)
	pay_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var pm := UiStyle.margin([0, 10, 0, 0])
	pm.add_child(pay_l)
	col.add_child(pm)
	col.add_child(UiStyle.gap(0, 22))
	var row := UiStyle.hbox(10)
	row.add_child(UiStyle.gap(0))
	go_btn = UiSlab.make("Start cup", "main", ["Enter", "PadA"])
	go_btn.pressed.connect(go_on)
	row.add_child(go_btn)
	quit_btn = UiSlab.make("Quit cup", "plain")
	quit_btn.tooltip_text = "End this cup: no trophy and no cup pay (the races you ran keep theirs)"
	quit_btn.pressed.connect(func() -> void: quit_cup.emit())
	row.add_child(quit_btn)
	col.add_child(row)
	# the races, the trophies or the standings
	var right := UiStyle.vbox(16)
	UiStyle.place(right, [0, 0, 1, 0], [UiStyle.EDGE + LEFT_W + 40, 32, -UiStyle.EDGE, 0])
	add_child(right)
	cards = UiCards.new()
	cards.fixed = true
	cards.custom_minimum_size.y = 250
	right.add_child(cards)
	cabinet = Cabinet.new()
	right.add_child(cabinet)
	table = UiTower.new()
	right.add_child(table)
	rules_l = body_text(400, 16)
	rules_l.text = "The same five AI drivers in every race. 1st to 6th score %s points; the best three at the end win a trophy." % ", ".join(Array(Cups.POINTS).map(func(p: int) -> String: return str(p)))
	right.add_child(rules_l)
	# the cups
	_band = UiStyle.panel(UiStyle.box(Color(UiStyle.BG_0, 0.93), false, [UiStyle.EDGE, 12, UiStyle.EDGE, 12]))
	_band.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(_band, [0, 1, 1, 1], [0, 0, 0, 0])
	_band.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_band)
	strip = UiTiles.new()
	strip.columns = Cups.ids().size()
	strip.make(Cups.ids().size(), 72, 26, 16)
	strip.picked.connect(func(i: int) -> void:
		set_at(strip, false)
		picked_cup = Cups.ids()[i]
		refresh())
	strip.chosen.connect(func(_i: int) -> void: go_on())
	_band.add_child(strip)
	for c: Control in [strip, level_c, go_btn, quit_btn]:
		add_stop(c)


## True while the page shows a cup in progress.
var is_standings: bool:
	get:
		return visible and not _view.is_empty()


func open() -> void:
	_view = _run()
	at = go_btn if not _view.is_empty() else strip
	super()


func _run() -> Dictionary:
	return run_view.call() if run_view.is_valid() else {}


static func _first_open(list: Array) -> String:
	for c: Dictionary in list:
		if bool(c.open):
			return String(c.id)
	return Cups.ids()[0]


## The picture that stands for a cup: its last race, so no two pages show the same one first.
static func photo_of(cup_id: String) -> Texture2D:
	var ts := Cups.tracks_of(cup_id)
	return UiPhotos.track(ts[ts.size() - 1]) if not ts.is_empty() else null


func refresh() -> void:
	var list := UiData.cup_list()
	if picked_cup == "" or Cups.cup(picked_cup).is_empty():
		picked_cup = _first_open(list)
	if Opponents.rank(picked_level) < 0:
		picked_level = RacePage.field_level()
	_view = _run()
	var running := not _view.is_empty()
	var id := String(_view.cup) if running else picked_cup
	for c: Dictionary in list:
		if c.id == id:
			_cup = c
	_band.visible = not running
	level_c.visible = not running
	cabinet.visible = not running
	rules_l.visible = not running
	table.visible = running
	quit_btn.visible = running
	_back.texture = photo_of(id)
	stamp.number = String(_cup.number)
	fit_title(name_l, String(_cup.name), UiStyle.T_TITLE, LEFT_W)
	_fill_cards(running)
	if running:
		_show_standings()
	else:
		_show_cup(list)


func _fill_cards(running: bool) -> void:
	var trs: Array = _cup.tracks
	if cards.cards.size() != trs.size():
		cards.clear()
		for t in trs:
			cards.add(null, "", "")
	var done := int(_view.done) if running else -1
	var me := {}
	if running:
		for r: Dictionary in _view.rows:
			if bool(r.me):
				me = r
	for k in trs.size():
		var c := cards.cards[k]
		var i := Tracks.ids().find(String(trs[k].id))
		var t := UiData.track_info(i)
		c.photo = UiPhotos.track(String(trs[k].id))
		c.number = str(k + 1)
		c.title = String(t.name)
		# (v8.2: four races make narrow cards: a sprint says only its length, and the picture is lower)
		c.text = "%s%s km\n%s" % ["%d laps, " % int(t.laps) if t.closed and int(t.laps) > 1 else ("1 lap, " if t.closed else ("" if trs.size() > 3 else "Start to finish, ")),
			UiFormat.km(float(t.length) * int(t.laps) if t.closed else float(t.sprint_length)), String(t.get("surfaces", "Asphalt")).replace(" + ", ", ")]
		c.share = (0.48 if running else 0.52) if trs.size() < 4 else (0.40 if running else 0.48)
		c.locked = not running and not bool(trs[k].open)
		c.foot = ""
		if running:
			var ps: Array = me.get("places", [])
			if k < done and k < ps.size():
				var p := int(ps[k])
				c.foot = "%s, %d points" % [Field.place_name(p) if p > 0 else "Out", Cups.points_for(p, p <= 0)]
				c.foot_dim = p > 3 or p <= 0
			elif k == done:
				c.foot = "Next race"
				c.foot_dim = true
	cards.at = done if running else -1
	cards.custom_minimum_size.y = 278 if running else 250


func _show_cup(list: Array) -> void:
	var open := bool(_cup.open)
	stamp.text = "%d races · %s" % [(_cup.tracks as Array).size(), TrackPage.DIFFICULTY[clampi(int(_cup.difficulty), 1, 5)]]
	text_l.text = String(_cup.blurb)
	var opts: Array = []
	for lid: String in Opponents.ids():
		var pay := UiData.cup_pays(String(_cup.id), lid, 1)
		opts.append({"id": lid, "text": Opponents.level_name(lid), "sub": UiFormat.money(int(pay.money)) if int(pay.money) > 0 else "won",
			"tip": "Winning the %s against %s drivers pays %s" % [String(_cup.name), Opponents.level_name(lid), UiFormat.money(int(pay.money))] if int(pay.money) > 0 else "You won this one already"})
	level_c.options = opts
	level_c.value = picked_level
	level_c.disabled = not open
	if open:
		var pay := UiData.cup_pays(String(_cup.id), picked_level, 1)
		pay_l.text = ("Winning it pays %s and %s points, on top of what each race pays." % [UiFormat.money(int(pay.money)), UiFormat.points(int(pay.points))]) if int(pay.money) > 0 \
			else "You have won this cup at this level. Its races still pay for what is new in them."
		go_btn.text = "Start cup"
	else:
		var miss := Cups.missing(String(_cup.id))
		var f := TrackPage.frontier(Tracks.ids().find(miss[0]))
		pay_l.text = "Still shut: it opens with %s. Win bronze or better on %s to get there." % [
			" and ".join(Array(miss).map(func(t: String) -> String: return String(Tracks.def(t).get("name", t)))), UiData.track_info(f).name]
		go_btn.text = "Go to %s" % UiData.track_info(f).name
	cabinet.cup = String(_cup.id)
	cabinet.level = picked_level
	strip.at = Cups.index_of(String(_cup.id))
	for k in list.size():
		var c: Dictionary = list[k]
		var tile := strip.tiles[k]
		tile.photo = photo_of(String(c.id))
		tile.title = String(c.name)
		tile.number = String(c.number)
		tile.locked = not bool(c.open)
		tile.tooltip_text = "" if bool(c.open) else "Opens with %s" % String(c.missing)
		var best := 0
		for lid: String in c.trophies:
			var p := int(c.trophies[lid])
			if p > 0 and p <= 3 and (best == 0 or p < best):
				best = p
		tile.medal = Cups.trophy(best)


func _show_standings() -> void:
	var v := _view
	var done := int(v.done)
	var nx: Dictionary = v.get("next", {})
	stamp.text = "Race %d of %d · %s drivers · %s" % [mini(done + 1, int(v.count)), int(v.count), String(v.level_name), String(v.car_name)]
	if done == 0:
		text_l.text = "The first race: %s. You start %s on the grid." % [String(nx.get("name", "")), Field.place_name(int(nx.get("slot", 6)))]
	elif nx.is_empty():
		text_l.text = "The cup is over."
	else:
		text_l.text = "You are %s after %d race%s. Next: %s, where you start %s on the grid." % [Field.place_name(int(v.place)), done, "" if done == 1 else "s", String(nx.name), Field.place_name(int(nx.slot))]
	pay_l.text = "You can take another car for every race. Leave whenever you like: the cup waits for you here."
	go_btn.text = "Race %d" % (done + 1)
	go_btn.disabled = nx.is_empty()
	var n := int(v.count)
	var head: Array = []
	for k in n:
		head.append("Race %d" % (k + 1))
	var rows: Array = [{"head": true, "text": "Standings", "cols": head, "value": "Points", "value_w": 64.0}]
	for r: Dictionary in v.rows:
		var cs: Array = []
		var ps: Array = r.places
		for k in n:
			cs.append(Field.place_name(int(ps[k])) if k < ps.size() and int(ps[k]) > 0 else ("Out" if k < done else "·"))
		rows.append({"tag": str(int(r.pos)), "bar": W.bar_color(r.color), "text": r.name, "cols": cs, "value": str(int(r.points)), "value_w": 64.0, "on": bool(r.me)})
	table.rows = rows


func go_on() -> void:
	if not _view.is_empty():
		if go_btn.disabled:
			UiSound.play("ui_error")
		else:
			next_race.emit()
		return
	if bool(_cup.open):
		start_cup.emit(String(_cup.id), picked_level)
		return
	UiSound.play("ui_move")
	menu.select(TrackPage.frontier(Tracks.ids().find(Cups.missing(String(_cup.id))[0])))
	menu.go_tab("race")


func prompts() -> Array:
	if not _view.is_empty():
		return [enter_prompt(go_btn.text), {"keys": ["ArrowRight"], "pad": ["PadNav"], "text": "Quit cup"},
			{"keys": ["Escape"], "pad": ["PadB"], "text": "Back"}]
	return [enter_prompt(go_btn.text), {"keys": ["ArrowLeft", "ArrowRight"], "pad": ["PadNav"], "text": "Pick a cup"},
		{"keys": ["ArrowUp"], "pad": [], "text": "AI drivers"}, {"keys": ["Escape"], "pad": ["PadB"], "text": "Back"}]


func note() -> String:
	var n := 0
	for id: String in UiData.cup_trophies():
		for lid: String in UiData.cup_trophies()[id]:
			if Cups.trophy(int(UiData.cup_trophies()[id][lid])) != "":
				n += 1
	return "%d of %d trophies" % [n, Cups.ids().size() * Opponents.ids().size()]
