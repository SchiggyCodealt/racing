class_name RacePage
extends UiPage
## race_page.gd (v7.0.0): the second step to a race: what kind, on the track picked before.
## - Four cards: Time trial (you and the clock), Duel (one AI car beside you), Grid race (a starting grid of
##   six cars, or ten in an endurance race) and Watch the AI. The green line is what it pays now.
## - Under them what that kind lets you set: the ghost of your best run; the AI level with the time it
##   finishes in with your car, or your own trained AI; the race's length.
## - The yellow button goes on to the cars.
## On a shut track only Watch the AI is open.
## Keys: left / right pick the kind, down goes to its settings, Enter goes on, 1-4 pick a kind.

const KINDS := ["trial", "duel", "grid", "watch"]
const NAMES := {"trial": "Time trial", "duel": "Duel", "grid": "Grid race", "watch": "Watch the AI"}
const TEXTS := {
	"trial": "You against the clock. Win medals, set records, race your own ghost.",
	"duel": "One AI car beside you. Cross the line first to win.",
	"grid": "A starting grid of AI cars, and you start last. A sprint, or up to 40 laps.",
	"watch": "Sit back while the AI drives, with its sensors and its brain on screen.",
}
const CARD_KEYS := [["Digit1", "Numpad1"], ["Digit2", "Numpad2"], ["Digit3", "Numpad3"], ["Digit4", "Numpad4"]]

## The kind picked last (kept while the game runs), the grid race's level and length (0: the track's own laps).
static var kind := "trial"
static var laps := 0

var stamp: UiStamp
var head_l: Label
var cards: UiCards
var bar: PanelContainer
var ghost_c: UiChoice
var ai_c: UiChoice
var field_c: UiChoice
var laps_c: UiChoice
var info_l: Label
var go_btn: UiSlab


func _init() -> void:
	super()
	name = "RacePage"
	tab = "race"
	var scrim := ColorRect.new()
	scrim.color = Color(UiStyle.BG_0, 0.72)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)
	var col := UiStyle.vbox(10)
	UiStyle.place(col, [0, 0, 1, 0], [UiStyle.EDGE, 26, -UiStyle.EDGE, 0])
	add_child(col)
	stamp = UiStamp.make("", "", UiStyle.TEXT)
	col.add_child(stamp)
	head_l = UiStyle.label("Choose your race", "display_bold", UiStyle.T_HEAD, UiStyle.TEXT, 0.02, true, false, false, 44)
	col.add_child(head_l)
	cards = UiCards.new()
	UiStyle.place(cards, [0, 0, 1, 1], [UiStyle.EDGE, 128, -UiStyle.EDGE, -186])
	add_child(cards)
	for k: String in KINDS:
		cards.add(UiPhotos.event(k), NAMES[k], TEXTS[k])
	cards.picked.connect(func(i: int) -> void:
		set_at(cards, false)
		pick(KINDS[i]))
	cards.chosen.connect(func(_i: int) -> void: go_on())
	add_stop(cards)
	# what the kind lets you set, and the yellow button
	bar = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [20, 16, 24, 20]))
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(bar, [0, 1, 1, 1], [UiStyle.EDGE, -158, -UiStyle.EDGE, -30])
	add_child(bar)
	var row := UiStyle.hbox(26)
	bar.add_child(row)
	var opts := UiStyle.vbox(8)
	opts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(opts)
	var set_row := UiStyle.hbox(26)
	opts.add_child(set_row)
	ghost_c = UiChoice.toggle("Your best run as a ghost", true)
	ghost_c.least_w = 90.0
	ghost_c.changed.connect(func(v: Variant) -> void:
		set_at(ghost_c, false)
		UiData.set_setting("ghost", v)
		refresh())
	set_row.add_child(ghost_c)
	ghost_c.leads_on = true
	ai_c = UiChoice.make("Opponent", [], null)
	ai_c.leads_on = true
	ai_c.changed.connect(func(v: Variant) -> void:
		set_at(ai_c, false)
		menu.select_opponent(String(v)))
	set_row.add_child(ai_c)
	field_c = UiChoice.make("AI drivers", [], null)
	field_c.pad_x = 10.0
	field_c.leads_on = true
	field_c.changed.connect(func(v: Variant) -> void:
		set_at(field_c, false)
		menu.select_opponent(String(v)))
	set_row.add_child(field_c)
	laps_c = UiChoice.make("Laps", [], 0)
	laps_c.pad_x = 10.0
	laps_c.leads_on = true
	laps_c.changed.connect(func(v: Variant) -> void:
		set_at(laps_c, false)
		laps = int(v)
		refresh())
	set_row.add_child(laps_c)
	info_l = UiStyle.label("", "text", 16, UiStyle.TEXT_2)
	info_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info_l.custom_minimum_size.x = 1
	opts.add_child(info_l)
	go_btn = UiSlab.make("Choose car", "main", ["Enter", "PadA"])
	go_btn.pressed.connect(go_on)
	var gm := UiStyle.margin([0, 0, 0, 0])
	gm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gm.add_child(go_btn)
	row.add_child(gm)
	for c: Control in [ghost_c, ai_c, field_c, laps_c, go_btn]:
		add_stop(c)
	at = cards


func open() -> void:
	at = cards
	super()


## The AI level of the grid race: the opponent picked, or the first level when that is your own AI.
static func field_level() -> String:
	var o := UiData.opponent()
	return o if Opponents.rank(o) >= 0 else String(Opponents.ids()[0])


func pick(k: String) -> void:
	kind = k
	refresh()


## True when kind `k` can be raced on the picked track.
func can(k: String) -> bool:
	return k == "watch" or UiData.track_open(menu.selected_track)


func refresh() -> void:
	var i: int = menu.selected_track
	var t := UiData.track_info(i)
	var car := UiData.picked_car()
	var cname := String(UiData.car_info(car).name)
	stamp.number = UiFormat.track_number(i)
	stamp.text = "%s · %s" % [t.name, TrackPage.kind_text(t)]
	if not can(kind):
		kind = "watch"
	cards.at = KINDS.find(kind)
	var circuit := String(Tracks.def(t.id).get("type", "")) == "circuit"
	if not circuit:
		laps = 0
	var lv := UiData.opponent_levels(t.id, car)
	var st := UiData.ai_status()
	var opp := UiData.opponent()
	var opts: Array = []
	var fopts: Array = []
	var picked := {}
	for l: Dictionary in lv:
		var has := float(l.time) > 0.0
		var o := {"id": l.id, "text": l.name, "sub": short_time(float(l.time)) if has else "none here", "off": not has, "tip": "%s: %s" % [l.name, l.blurb]}
		opts.append(o)
		fopts.append(o)
		if l.id == (opp if kind != "grid" else field_level()):
			picked = l
	opts.append({"id": UiData.MY_AI, "text": "My AI", "sub": "generation %s" % str(st.get("generation", "?")) if st.ready else "not trained", "off": not st.ready,
		"tip": "The %s's own AI, trained by you in the AI Lab" % cname})
	ai_c.options = opts
	ai_c.value = opp
	ai_c.caption = "Opponent" if kind == "duel" else "Driver"
	field_c.options = fopts
	field_c.value = field_level()
	var lo: Array = [{"id": 0, "text": str(int(t.laps)), "sub": "6 cars"}]
	for n: int in Field.ENDURANCE_LAPS:
		lo.append({"id": n, "text": str(n), "sub": "10 cars"})
	laps_c.options = lo
	laps_c.value = laps
	ghost_c.value = bool(UiData.get_setting("ghost"))
	ghost_c.visible = kind == "trial"
	ai_c.visible = kind == "duel" or kind == "watch"
	field_c.visible = kind == "grid"
	laps_c.visible = kind == "grid" and circuit
	# what each kind pays now
	var rec: Variant = UiData.record(t.id, car)
	var medals := UiData.medal_times(t.id, car)
	var next := UiData.next_medal(medals, rec.time if rec != null else null)
	for k in KINDS.size():
		var c := cards.cards[k]
		var pay := 0
		var what := ""
		c.locked = not can(KINDS[k])
		match KINDS[k]:
			"trial":
				if not next.is_empty():
					pay = int(UiData.medal_pays(t.id, car, next.medal).money)
					what = "%s pays" % UiStyle.MEDAL_NAMES[next.medal]
				else:
					what = "Every medal won"
			"duel":
				var l: Dictionary = {}
				for x: Dictionary in lv:
					if x.id == opp:
						l = x
				if l.is_empty():
					what = "Your own AI pays nothing"
				else:
					pay = int(l.pays.money)
					what = "Beating %s pays" % l.name if pay > 0 else "%s beaten already" % l.name
			"grid":
				pay = int((UiData.endurance_pays(t.id, car, field_level(), laps, 1) if laps > 0 else UiData.field_pays(t.id, car, field_level(), 1)).money)
				what = "A win pays" if pay > 0 else "Won already"
			"watch":
				what = ""
		if c.locked:
			c.foot = "This track is still locked"
		else:
			c.foot = "%s %s" % [what, UiFormat.money(pay)] if pay > 0 else what
		c.foot_dim = pay <= 0
	info_l.text = info(t, car, cname, picked, st, opp, circuit)


## The line under the settings: what they mean here.
func info(t: Dictionary, car: String, cname: String, l: Dictionary, st: Dictionary, opp: String, circuit: bool) -> String:
	match kind:
		"trial":
			if not UiData.has_ghost(t.id, car):
				return "No run to race yet with the %s: your first finish makes the ghost." % cname
			return "G switches the ghost on and off while you drive."
		"duel":
			if opp == UiData.MY_AI:
				return "Your %s's own AI, generation %s." % [cname, str(st.get("generation", "?"))] if st.ready else "Train it in the AI Lab first."
			return "%s: %s. Times are with the %s." % [String(l.get("name", "")), String(l.get("blurb", "")).get_slice(": ", 1), cname] if not l.is_empty() else ""
		"grid":
			if laps > 0:
				return "Endurance: ten cars, %s km, tyres wear. No records or medals. No nitro." % String.num(float(t.length) * laps / 1000.0, 0)
			return "Six cars%s. The time still counts for medals and records. No nitro." % ("" if circuit else ", start to finish")
		"watch":
			return "It drives the car you pick next, on any track, and pays nothing."
	return ""


## A finish time for a small label: "2:04.2".
static func short_time(t: float) -> String:
	var s := UiFormat.time(t)
	return s.left(s.length() - 2)


func go_on() -> void:
	if not can(kind):
		UiSound.play("ui_error")
		return
	if kind == "grid" and UiData.opponent() != field_level():
		menu.select_opponent(field_level())
	menu.ask_car({"trial": "drive", "duel": "race_ghost", "grid": "race_field", "watch": "watch_ai"}[kind])


func keys(inp: Object) -> bool:
	for k in CARD_KEYS.size():
		if inp.consume(CARD_KEYS[k]):
			if KINDS[k] != kind:
				UiSound.play("ui_move")
			set_at(cards, false)
			pick(KINDS[k])
			return true
	return false


func prompts() -> Array:
	return [{"keys": ["Enter"], "pad": ["PadA"], "text": "Choose car"},
		{"keys": ["ArrowLeft", "ArrowRight"], "pad": ["PadNav"], "text": "Kind of race"},
		{"keys": ["ArrowDown"], "pad": [], "text": "Its settings"},
		{"keys": ["Escape"], "pad": ["PadB"], "text": "Back"}]
