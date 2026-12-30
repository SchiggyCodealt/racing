class_name ResultsPage
extends UiPage
## results_page.gd (v7.1.0): how the race went, when you have finished: big what counts (your time, your place
## in a grid race, YOU WIN or YOU LOSE in a duel), the medal, in a sentence or two what is next, and on the
## right the tables: what it paid, the score, the laps, the result, a cup's standings. Along the bottom what
## you can do now, the next step in yellow.
##
## show_state(state, fresh) with what the race mode knows (no game logic in here; `fresh`: a new race's
## results, so the first table shows and the yellow button is lit; else the same ones again, with more of the
## others' times). The keys of `state`:
##   number, text    the stamp: the track's number, "Mountain Pass · Time trial · Drifter"
##   buttons         [{id, text, codes: [key, pad], also: [more codes]}], the first one is yellow
##   podium          the podium stands in the picture: the words keep to the left of it
##   time            the race time (s);  ai: the AI drove it (Watch the AI);  car: your car's name
##   duel            {won, name ("the Pro AI", "your AI"), by (s; INF: it hasn't finished)}
##   field           {place, of, level (its name), rows (FieldRace.results), laps (an endurance race's), cup
##                   {name, race, of, points}}
##   cup_final       {name, place, of, level, trophy ("gold" ... or ""), rows [{pos, name, color, places,
##                   points, me}], races (track names)}: the trophy moment after a cup's last race
##   medal           {got, new} | {got: "", bronze (s)} | {}: the medal of this time
##   record          {prev (s or null)} when the time is your new best;  best {car, time}: your best when not
##   next            {medal, time}: the next medal over your best;  all_medals: you have every one
##   unlocked        {name}: the track this race opened
##   penalty         the seconds of the time that being off the road added (v8.2);  sector_records: the sectors ([0..2]) driven faster than ever here
##   ghost_note      something about the ghost of your best run, when it isn't simply saved
##   payout          Economy.claim's, with money_total, points_total, medal, level, won, field
##   score           {total, new_best, prev (-1 none), rows [{label, note, points}], nitro_earned, nitro_lost,
##                   nitro_off}
##   laps            the lap times (s);  sectors: per lap its sector times (Sectors.Clock.times)
##   sector_was      [s or null, 3 of them]: the fastest sectors here before this race
##   signal chosen(id)    a button

signal chosen(id: String)

const W := preload("res://ui/widgets.gd")
const TABLE_W := 360.0
const CUP_W := 470.0
const TEXT_W := 640.0
const PODIUM_TEXT_W := 400.0
const GUARD := 0.6       # s in which Space and A (the handbrake a moment ago) press nothing
const MOST_LAPS := 10    # a long race shows its fastest ones
const POINTS_W := 56.0   # the column with the career points
const MONEY_W := 82.0    # and the one with the money
const TOP_W := 134.0     # px beside "Top 10" for the places

var state: Dictionary = {}
var stamp: UiStamp
var big: Big
var text_l: RichTextLabel
var tabs: UiChoice
var table: UiTower
var foot_l: Label
## id -> its UiSlab
var buttons: Dictionary = {}
var _tables: Array = []
var _row: HBoxContainer
var _right: VBoxContainer
var _plain: TextureRect      # the dark over the picture
var _side: TextureRect       # and with the podium in it: from the left and the right,
var _ends: TextureRect       # from the top and the bottom
var _age := 0.0


## The headline and the line under it, drawn by hand: [trophy] 2ND of 6 · Pro grid / 1:58.214 (o) GOLD MEDAL
## [NEW BEST].
class Big extends Control:
	const W := preload("res://ui/widgets.gd")
	const SIZE := 130
	const CY := 66.0         # the headline's middle
	const UNDER_CY := 154.0
	const HEAD_PEN := 48     # the penalty beside a time that is the headline
	var head := ""
	var aside := ""
	var trophy := ""
	var time := ""
	var pen := ""           # what being off the road added to it (red)
	var medal := ""
	var off := false         # that medal isn't won: a ring
	var words := ""
	var tag := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## The headline's size: smaller for one that needs more than the room.
	func head_size() -> int:
		var room := size.x - (SIZE * 0.95 if trophy != "" else 0.0) - (UiStyle.text_width(aside, "display", 26) + 20.0 if aside != "" else 0.0) - (UiStyle.text_width(pen, "display_bold", HEAD_PEN) + 24.0 if pen != "" and time == "" else 0.0)
		return W.fit_size("display_bold", head.to_upper(), SIZE, room, 60)

	func _draw() -> void:
		var x := 0.0
		var fs := head_size()
		if trophy != "":
			W.trophy(self, 0.45 * SIZE, CY - 0.37 * SIZE, 0.74 * SIZE, UiStyle.MEDAL_COLORS.get(trophy, UiStyle.ACCENT))
			x += 0.95 * SIZE
		x += W.mid(self, UiStyle.font("display_bold", fs), fs, x, CY, head.to_upper(), UiStyle.TEXT)
		if pen != "" and time == "":
			W.mid(self, UiStyle.font("display_bold", HEAD_PEN, 0.0, true), HEAD_PEN, x + 20.0, CY + 0.35 * fs - 0.35 * HEAD_PEN, pen, UiStyle.BAD)
		if aside != "": # (on the headline's own line)
			W.mid(self, UiStyle.font("display", 26), 26, x + 18.0, CY + 0.35 * fs - 0.35 * 26.0, aside, UiStyle.TEXT_2)
		x = 0.0
		if time != "":
			x += W.mid(self, UiStyle.font("display_bold", 44, 0.0, true), 44, x, UNDER_CY, time, UiStyle.TEXT)
			if pen != "":
				x += 12.0 + W.mid(self, UiStyle.font("display_bold", 30, 0.0, true), 30, x + 12.0, UNDER_CY + 4.0, pen, UiStyle.BAD)
			x += 26.0
		if medal != "":
			UiStyle.draw_medal(self, Vector2(x + 15.0, UNDER_CY), 30.0, medal, off)
			x += 45.0
		if words != "":
			x += W.mid(self, UiStyle.font("display_bold", 38), 38, x, UNDER_CY, words.to_upper(), UiStyle.TEXT_2 if off else UiStyle.TEXT) + 18.0
		if tag != "":
			var f := UiStyle.font("display_bold", 18, 0.04)
			var tw := f.get_string_size(tag.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 22.0
			W.slab(self, Rect2(x, UNDER_CY - 13.0, tw, 26), UiStyle.ACCENT)
			W.mid(self, f, 18, x + tw * 0.5, UNDER_CY, tag.to_upper(), UiStyle.ACCENT_INK, HORIZONTAL_ALIGNMENT_CENTER)


func _init() -> void:
	super()
	name = "ResultsPage"
	mouse_filter = Control.MOUSE_FILTER_STOP
	_plain = _fade([[0.0, 0.95], [0.5, 0.86], [1.0, 0.62]])
	_side = _fade([[0.0, 0.86], [0.2, 0.72], [0.32, 0.42], [0.42, 0.14], [0.52, 0.0], [0.62, 0.0], [1.0, 0.3]])
	_ends = _fade([[0.0, 0.8], [0.3, 0.45], [0.55, 0.0], [0.76, 0.0], [1.0, 0.85]], true)
	stamp = UiStamp.make("", "", UiStyle.TEXT)
	UiStyle.place(stamp, [0, 0, 0, 0], [UiStyle.EDGE, 52, UiStyle.EDGE, 82]) # (as wide as it needs)
	add_child(stamp)
	big = Big.new()
	add_child(big)
	text_l = RichTextLabel.new()
	text_l.bbcode_enabled = true
	text_l.fit_content = true
	text_l.scroll_active = false
	text_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k: Array in [["normal_font", "text"], ["bold_font", "text_semi"]]:
		text_l.add_theme_font_override(k[0], UiStyle.font(k[1], 18, 0.0, false, 27))
		text_l.add_theme_font_size_override(String(k[0]) + "_size", 18)
	text_l.add_theme_color_override("default_color", UiStyle.TEXT_2)
	UiStyle.place(text_l, [0, 0, 0, 0], [UiStyle.EDGE, 294, UiStyle.EDGE + TEXT_W, 294])
	add_child(text_l)
	_right = UiStyle.vbox(8)
	add_child(_right)
	tabs = UiChoice.new()
	tabs.quiet = true
	tabs.stretch = true
	tabs.item_h = 40.0
	tabs.changed.connect(func(_id: Variant) -> void: _show_table())
	_right.add_child(tabs)
	table = UiTower.new()
	_right.add_child(table)
	foot_l = body_text(TABLE_W, UiStyle.T_SMALL)
	_right.add_child(foot_l)
	_row = UiStyle.hbox(14)
	UiStyle.place(_row, [0, 1, 0, 1], [UiStyle.EDGE + 6, -116, UiStyle.EDGE + 6, -58])
	add_child(_row)
	add_stop(tabs)


## The dark over the picture: [[where 0..1, how dark], ...], left to right (`down`: top to bottom).
func _fade(at_: Array, down: bool = false) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(at_.map(func(p: Array) -> float: return p[0]))
	g.colors = PackedColorArray(at_.map(func(p: Array) -> Color: return Color(UiStyle.BG_0, p[1])))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 4 if down else 256
	gt.height = 256 if down else 4
	if down:
		gt.fill_to = Vector2(0, 1)
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(t)
	return t


# ================================================================= showing it

func show_state(s: Dictionary, fresh: bool = true) -> void:
	state = s
	var podium := bool(s.get("podium", false))
	_plain.visible = not podium
	_side.visible = podium
	_ends.visible = podium
	stamp.number = String(s.get("number", ""))
	stamp.text = String(s.get("text", ""))
	_show_big()
	text_l.size.x = PODIUM_TEXT_W if podium else TEXT_W
	text_l.text = " ".join(PackedStringArray(sentences(s).map(func(l: Dictionary) -> String:
		return "[b][color=#%s]%s[/color][/b]" % [UiStyle.TEXT.to_html(false), l.text] if bool(l.get("strong", false)) else String(l.text))))
	# the tables
	var tw := CUP_W if s.has("cup_final") else TABLE_W
	UiStyle.place(_right, [1, 0, 1, 0], [-UiStyle.EDGE - tw, 52, -UiStyle.EDGE, 52])
	UiStyle.place(big, [0, 0, 1, 0], [UiStyle.EDGE, 100, -UiStyle.EDGE - tw - 24, 280]) # (up to the tables)
	table.least_w = tw
	foot_l.custom_minimum_size.x = tw
	_tables = tables(s)
	var was: Variant = tabs.value
	tabs.options = _tables.map(func(t: Dictionary) -> Dictionary: return {"id": t.id, "text": t.text})
	tabs.visible = _tables.size() > 1
	if fresh or tabs.index_of(was) < 0:
		tabs.value = _tables[0].id if not _tables.is_empty() else ""
	_show_table()
	if fresh:
		_age = 0.0
		_make_buttons(s.get("buttons", []))


func _show_big() -> void:
	var b := headline(state)
	for k: String in ["head", "aside", "trophy", "time", "pen", "medal", "off", "words", "tag"]:
		big.set(k, b.get(k, false if k == "off" else ""))
	big.queue_redraw()


func _show_table() -> void:
	var k := tabs.index_of(tabs.value)
	var t: Dictionary = _tables[k] if k >= 0 and k < _tables.size() else {}
	table.rows = t.get("rows", [])
	table.visible = not table.rows.is_empty()
	foot_l.text = String(t.get("foot", ""))
	foot_l.visible = foot_l.text != ""


## The table that shows: "earned", "score", "laps", "result", "standings".
var shown: String:
	get:
		return String(tabs.value) if tabs.value is String else ""


## Show table `id`, as a click on its tab.
func show_table(id: String) -> void:
	tabs.pick(tabs.index_of(id))


func _make_buttons(list: Array) -> void:
	for b: UiSlab in buttons.values():
		stops.erase(b)
		_row.remove_child(b)
		b.queue_free()
	buttons.clear()
	at = null
	for d: Dictionary in list: # (the first one is lit)
		var b := UiSlab.make(String(d.text), "main" if buttons.is_empty() else "plain", d.get("codes", []))
		b.pressed.connect(func() -> void: _choose(String(d.id)))
		_row.add_child(b)
		buttons[String(d.id)] = b
		add_stop(b)
		if at == null:
			set_at(b, false)


func has_button(id: String) -> bool:
	return buttons.has(id)


func _choose(id: String) -> void:
	UiSound.play("ui_back" if id == "menu" else "ui_confirm")
	chosen.emit(id)


func open() -> void:
	super()
	_age = 0.0


func _process(dt: float) -> void:
	_age += dt


# ================================================================= keys

func first_stop() -> Control:
	return buttons.values()[0] if not buttons.is_empty() else super()


## The button for code `code` ("" none).
func _button_of(code: String) -> String:
	for d: Dictionary in state.get("buttons", []):
		if (d.get("codes", []) as Array).has(code) or (d.get("also", []) as Array).has(code):
			return String(d.id)
	return ""


## Esc and B: the button that has them.
func go_back() -> void:
	var id := _button_of("Escape")
	if id != "":
		_choose(id)


func go_on() -> void:
	if not buttons.is_empty():
		(buttons.values()[0] as UiSlab).pressed.emit()


func keys(inp: Object) -> bool:
	if _age < GUARD:
		inp.consume(["Space", "PadA"])
	if tabs.visible:
		var step := (1 if inp.consume(["Tab", "KeyE", "PadRB"]) else 0) - (1 if inp.consume(["Shift+Tab", "KeyQ", "PadLB"]) else 0)
		if step != 0:
			tabs.pick(posmod(tabs.index_of(tabs.value) + step, tabs.options.size()))
			return true
	for d: Dictionary in state.get("buttons", []):
		for code: String in (d.get("codes", []) as Array) + (d.get("also", []) as Array):
			if not UiPage.GO.has(code) and inp.consume([code]):
				_choose(String(d.id))
				return true
	return false


func prompts() -> Array:
	var out: Array = []
	var lit := (at as UiSlab).text if at is UiSlab else ((buttons.values()[0] as UiSlab).text if not buttons.is_empty() else "")
	if lit != "":
		out.append({"keys": ["Enter"], "pad": ["PadA"], "text": lit})
	if buttons.size() > 1 or tabs.visible:
		out.append({"keys": ["ArrowLeft", "ArrowRight"], "pad": ["PadNav"], "text": "Move"})
	if tabs.visible:
		out.append({"keys": ["Tab"], "pad": ["PadRB"], "text": "Next table"})
	for d: Dictionary in state.get("buttons", []):
		var codes: Array = (d.get("codes", []) as Array) + (d.get("also", []) as Array)
		if String(d.id) == "retry" and codes.has("KeyR") and String(d.text) != lit:
			out.append({"keys": ["KeyR"], "pad": ["PadBack"], "text": d.text})
	var back_ := _button_of("Escape")
	if back_ != "" and (buttons[back_] as UiSlab).text != lit:
		out.append({"keys": ["Escape"], "pad": ["PadB"], "text": (buttons[back_] as UiSlab).text})
	return out


# ================================================================= the words

## What is written big: {head, aside, trophy, time, pen, medal, off, words, tag}.
static func headline(s: Dictionary) -> Dictionary:
	var t := UiFormat.time(s.get("time"))
	if s.has("cup_final"):
		var c: Dictionary = s.cup_final
		var kind := String(c.get("trophy", ""))
		return {"head": Field.place_name(int(c.place)), "aside": "of %d · %s drivers" % [int(c.of), c.level], "trophy": kind,
			"words": "Champion" if int(c.place) == 1 else ("%s trophy" % kind if kind != "" else "No trophy this time")}
	var out := {"head": t}
	if s.has("field"):
		var f: Dictionary = s.field
		out = {"head": Field.place_name(int(f.place)), "aside": "of %d · %s grid" % [int(f.of), f.level], "time": t}
		if int(f.get("laps", 0)) > 0:
			out.words = "%d laps" % int(f.laps)
	elif s.has("duel"):
		out = {"head": "You win" if bool(s.duel.won) else "You lose", "time": t}
	var m: Dictionary = s.get("medal", {})
	if not m.is_empty():
		var got := String(m.get("got", ""))
		out.medal = got if got != "" else "bronze"
		out.off = got == ""
		out.words = "No medal" if got == "" else UiStyle.MEDAL_NAMES[got] + " medal"
	if float(s.get("penalty", 0.0)) > 0.0: # (v8.2: the red seconds beside the time)
		out.pen = UiFormat.penalty(float(s.penalty))
	if s.has("record"):
		out.tag = "New best"
	return out


## The sentences under it: [{text, strong}].
static func sentences(s: Dictionary) -> Array:
	var out: Array = []
	var say := func(text: String, strong: bool = false) -> void: out.append({"text": text, "strong": strong})
	if s.has("cup_final"):
		var c: Dictionary = s.cup_final
		match String(c.get("trophy", "")):
			"gold": say.call("The gold trophy of the %s is yours." % c.name, true)
			"": say.call("The best three of the %s take a trophy home." % c.name)
			var kind:
				say.call("The %s trophy of the %s is yours." % [kind, c.name], true)
				say.call("Win the cup for the gold one.")
		return out
	var t := float(s.get("time", 0.0))
	if bool(s.get("ai", false)):
		if s.has("best"):
			var d := t - float(s.best.time)
			say.call("Your best with the %s is %s: %s." % [s.best.car, UiFormat.time(s.best.time),
				"the AI was %s s faster" % secs(-d) if d < 0.0 else "you are %s s faster" % secs(d)])
		elif String(s.get("car", "")) != "":
			say.call("You have no time with the %s here yet." % s.car)
		return out
	# the opponent
	if s.has("duel"):
		var by := float(s.duel.get("by", INF))
		var who := String(s.duel.name)
		if not is_finite(by):
			say.call("You beat %s: it is still on its way." % who)
		elif bool(s.duel.won):
			say.call("You beat %s by %s s." % [who, secs(by)])
		else:
			say.call("%s was %s s faster." % [who.left(1).to_upper() + who.substr(1), secs(by)])
	if s.has("field") and s.field.has("cup"):
		var c: Dictionary = s.field.cup
		say.call("Race %d of %d in the %s: +%d points." % [int(c.race), int(c.of), c.name, int(c.points)], true)
	if s.has("field") and int(s.field.get("laps", 0)) > 0: # (why there is no medal here)
		say.call("There are no medals in an endurance race: your place, your score and your laps pay.")
	# against your best
	if s.has("record"):
		var prev: Variant = s.record.get("prev")
		if prev == null:
			say.call("Your first time here with the %s." % String(s.get("car", "")))
		else:
			say.call("%s s faster than your old best." % secs(float(prev) - t))
	elif s.has("best"):
		say.call("%s s off your best, %s." % [secs(t - float(s.best.time)), UiFormat.time(s.best.time)])
	# the next medal
	var m: Dictionary = s.get("medal", {})
	var nx: Dictionary = s.get("next", {})
	if not m.is_empty() and String(m.get("got", "")) == "":
		say.call("Bronze takes %s, %s s faster." % [UiFormat.time(m.bronze), secs(t - float(m.bronze))])
	elif not nx.is_empty() and t > float(nx.time):
		say.call("%s s to the %s." % [secs(t - float(nx.time)), "author time" if String(nx.medal) == "author" else "%s medal" % nx.medal])
	elif bool(s.get("all_medals", false)):
		say.call("You have every medal here.")
	if s.has("unlocked"):
		say.call("%s is now open." % s.unlocked.name, true)
	if float(s.get("penalty", 0.0)) > 0.0:
		say.call("%s s of it for being off the road." % UiFormat.penalty(float(s.penalty)).trim_prefix("+"))
	var recs: Array = Array(s.get("sector_records", []))
	if not recs.is_empty():
		say.call("Sector record%s:\u00a0%s." % ["" if recs.size() == 1 else "s", ",\u00a0".join(PackedStringArray(recs.map(func(k: int) -> String: return Sectors.name(k))))])
	if String(s.get("ghost_note", "")) != "":
		say.call(String(s.ghost_note))
	return out


## "5.347": seconds without a sign.
static func secs(v: float) -> String:
	return "%.3f" % absf(v)


# ================================================================= the tables

## The tables of state `s`: [{id, text (its tab), rows (ui/kit/tower.gd's), foot (a small sentence under it)}].
static func tables(s: Dictionary) -> Array:
	var out: Array = []
	if s.has("cup_final"):
		out.append({"id": "standings", "text": "Standings", "rows": standings_rows(s.cup_final)})
	if s.has("field"):
		out.append({"id": "result", "text": "Last race" if s.has("cup_final") else "Result", "rows": result_rows(s.field)})
	if s.has("payout"):
		out.append({"id": "earned", "text": "Earned", "rows": earned_rows(s.payout, s.get("score", {}), "Race and cup" if s.has("cup_final") else "This race"), "foot": earned_foot(s.payout)})
	if s.has("score") and not s.has("cup_final"):
		out.append({"id": "score", "text": "Score", "rows": score_rows(s.score)})
	var lr := lap_rows(s)
	if not lr.is_empty() and not s.has("cup_final"):
		out.append({"id": "laps", "text": "Sectors" if (s.get("sectors", []) as Array).size() < 2 else "Laps", "rows": lr})
	return out


## What the race paid, a row each: the medals, the AI levels, the places and the top 10s together.
static func earned_rows(p: Dictionary, score: Dictionary = {}, title: String = "This race") -> Array:
	var rows: Array = [{"head": true, "text": title, "cols": ["Points"], "col_w": POINTS_W, "value": "Money", "value_w": MONEY_W}]
	var sums: Dictionary = {} # kind -> its row's {row, money, points}
	var tops := PackedInt32Array() # the places in the top 10s
	for it: Dictionary in p.get("items", []):
		var kind := String(it.get("kind", ""))
		var money := int(it.get("money", 0))
		var pts := int(it.get("points", 0))
		var id := String(it.get("id", ""))
		var r := {"text": String(it.get("label", ""))}
		match kind:
			"medal": r = {"text": String(it.label), "dot": id}
			"ai": r = {"text": String(it.label)}
			"field", "endurance", "cup":
				r = {"text": _place_of(id)}
				if kind == "cup":
					r.aside = "in the cup"
			"under": r = {"text": "%s s under author" % secs(int(id.get_slice("-", 1)) / 1000.0), "tip": "Every millisecond under the author time pays $1, once."}
			"score": r = {"text": "Score %s" % UiFormat.points(int(score.get("total", 0)))} if not score.is_empty() else {"text": "Score"}
			"top": r = {"text": "Top 10", "aside": String(it.label).trim_prefix("Top 10 ").replace(": ", " "), "tip": String(it.label)}
		if kind == "top":
			tops.append_array(PackedInt32Array(it.get("places", [])))
		if kind in ["ai", "field", "endurance", "cup", "top"] and sums.has(kind):
			# (the levels and places below the one you reached count too: one row for all of them)
			var sum: Dictionary = sums[kind]
			sum.money += money
			sum.points += pts
			if kind == "top":
				sum.row.aside += ", " + String(r.aside)
				sum.row.tip += "\n" + String(r.tip)
			else: # (the best one comes last)
				sum.row.text = r.text
			_pay(sum.row, sum.money, sum.points)
			continue
		_pay(r, money, pts)
		rows.append(r)
		if kind in ["ai", "field", "endurance", "cup", "top"]:
			sums[kind] = {"row": r, "money": money, "points": pts}
	if tops.size() > 1 and UiStyle.text_width(String(sums.top.row.aside), "display", UiStyle.T_ROW - 2) > TOP_W:
		tops.sort()
		sums.top.row.aside = "%d times, best %s" % [tops.size(), Field.place_name(tops[0])]
	var got := int(p.get("money", 0))
	var pts_all := int(p.get("points", 0))
	rows.append({"text": "Earned", "on": true, "cols": ["+%s" % UiFormat.points(pts_all)] if pts_all > 0 else [""], "col_w": POINTS_W, "value": "+" + UiFormat.money(got) if got > 0 else "$0", "value_w": MONEY_W})
	rows.append({"text": "You have", "cols": [UiFormat.points(int(p.get("points_total", 0)))], "col_w": POINTS_W, "value": UiFormat.money(int(p.get("money_total", 0))), "value_w": MONEY_W})
	return rows


static func _pay(r: Dictionary, money: int, pts: int) -> void:
	r.cols = ["+%d" % pts if pts > 0 else ""]
	r.col_w = POINTS_W
	r.value = "+" + UiFormat.money(money) if money > 0 else ""
	r.value_w = MONEY_W
	r.tone = UiStyle.GOOD


## "2nd place" of a place reward's id ("field-pro-2", "endu-20-pro-1", "cup-rookie-pro-3").
static func _place_of(id: String) -> String:
	var parts := id.split("-")
	return "%s place" % Field.place_name(int(parts[parts.size() - 1]))


## The sentence under what was earned: why nothing was, or what was paid in an earlier race.
static func earned_foot(p: Dictionary) -> String:
	if (p.get("items", []) as Array).is_empty():
		return nothing_paid(p)
	var rep: Array = Array(p.get("repeat", []))
	return "Paid before: %s." % _labels(rep) if not rep.is_empty() else ""


static func _labels(ids: Array) -> String:
	return ", ".join(PackedStringArray(ids.map(func(id: Variant) -> String: return Economy.label(str(id)))))


## Why a race earned nothing: its medal, win or place was paid before, or it had none.
static func nothing_paid(p: Dictionary) -> String:
	var rep: Array = Array(p.get("repeat", []))
	if not rep.is_empty() and str(rep[0]).begins_with(Economy.CUP_PREFIX):
		return "Nothing new: this place in this cup was paid before. A better place or harder drivers pay more."
	if p.has("items") and not p.has("medal") and not p.has("field"):
		return "This cup paid nothing: the first four are paid."
	if str(p.get("field", "")) != "":
		if not rep.is_empty():
			return "Nothing new: this place and medal were paid before. A better place, a better medal or harder drivers pay more."
		return "No medal and last place: beat the bronze time or one AI driver to earn money."
	if not rep.is_empty():
		return "Nothing new: %s paid before. A better medal or a harder AI pays more." % _labels(rep)
	if str(p.get("level", "")) != "" and not p.get("won", false):
		return "No medal and no win: beat the bronze time or the %s AI to earn money." % Opponents.level_name(str(p.level))
	return "No medal: beat the bronze time (or an AI) to earn money."


## The style score, category by category.
static func score_rows(sc: Dictionary) -> Array:
	var rows: Array = [{"head": true, "text": "Driving style", "value": "Points"}]
	for r: Dictionary in sc.get("rows", []):
		var pts := int(r.points)
		rows.append({"text": String(r.label), "aside": String(r.get("note", "")), "value": ("+" if pts > 0 else "") + UiFormat.points(pts), "tone": UiStyle.BAD if pts < 0 else (UiStyle.GOOD if pts > 0 else UiStyle.TEXT_3)})
	var prev := int(sc.get("prev", -1))
	var best := bool(sc.get("new_best", false))
	rows.append({"text": "Score", "aside": "your best here" if best else "", "value": UiFormat.points(int(sc.get("total", 0))), "on": true})
	if prev >= 0:
		rows.append({"text": "Best before" if best else "Your best", "value": UiFormat.points(prev)})
	var earned := float(sc.get("nitro_earned", 0.0))
	if not bool(sc.get("nitro_off", false)) and earned >= 0.05:
		var lost := float(sc.get("nitro_lost", 0.0))
		rows.append({"text": "Nitro earned", "aside": "%.1f lost, the tank was full" % lost if lost >= 0.05 else "", "value": "%.1f %s" % [earned, "tank" if "%.1f" % earned == "1.0" else "tanks"]})
	return rows


## The laps with their sectors (the fastest ones of a long race), or the sectors of a race without laps.
static func lap_rows(s: Dictionary) -> Array:
	var laps: Array = Array(s.get("laps", []))
	var secs_: Array = s.get("sectors", [])
	var recs: Array = Array(s.get("sector_records", []))
	if secs_.is_empty() or (secs_[0] as PackedFloat64Array).is_empty():
		return []
	if secs_.size() < 2:
		var rows: Array = [{"head": true, "text": "Sector", "value": "Time"}]
		var was: Array = s.get("sector_was", [])
		for k in (secs_[0] as PackedFloat64Array).size():
			rows.append({"tag": str(k + 1), "text": "", "value": UiFormat.time(secs_[0][k])})
			if recs.has(k):
				rows.back().merge({"tone": UiStyle.GOOD, "aside": "the fastest here"})
			elif k < was.size() and was[k] != null:
				rows.back().aside = "%s s off the fastest" % secs(float(secs_[0][k]) - float(was[k]))
		return rows
	var order: Array = range(mini(laps.size(), secs_.size()))
	var best := INF
	for k: int in order:
		best = minf(best, float(laps[k]))
	var few := order.size() <= MOST_LAPS
	if not few:
		order.sort_custom(func(a: int, b: int) -> bool: return float(laps[a]) < float(laps[b]))
		order = order.slice(0, MOST_LAPS)
	var out: Array = [{"head": true, "text": "Lap" if few else "Fastest", "cols": ["S1", "S2", "S3"], "value": "Time", "value_w": 78.0}]
	for k: int in order:
		var cs: Array = []
		for t: float in secs_[k]:
			cs.append(RaceMinimap.short_time(t))
		var r := {"text": str(k + 1) if few else "Lap %d" % (k + 1), "cols": cs, "value": UiFormat.time(laps[k]), "value_w": 78.0, "me": true}
		if is_equal_approx(float(laps[k]), best):
			r.tone = UiStyle.GOOD
		out.append(r)
	return out


## The order across the line of a grid race.
static func result_rows(f: Dictionary) -> Array:
	var rows: Array = [{"head": true, "text": "%s grid" % String(f.get("level", "")), "value": "Gap"}]
	for r: Dictionary in f.get("rows", []):
		var t := float(r.get("time", INF))
		var gap := float(r.get("gap", INF))
		var down := int(r.get("down", 0))
		var v := UiFormat.time(t)
		if bool(r.get("dnf", false)):
			v = "Out"
		elif not is_finite(t):
			v = "On track"
		elif down > 0:
			v = "+%d lap%s" % [down, "" if down == 1 else "s"]
		elif int(r.get("place", 0)) > 1 and is_finite(gap):
			v = "+%.3f" % gap
		var row := {"tag": str(int(r.get("place", 0))), "bar": W.bar_color(r.get("color", Color.WHITE)), "text": String(r.get("name", "")), "aside": String(r.get("car", "")),
			"value": v, "on": bool(r.get("me", false)), "me": true, "dim": not is_finite(t)}
		if float(r.get("pen", 0.0)) > 0.0: # (v8.2: seconds of its time for being off the road)
			row.chip = penalty_chip(float(r.pen))
		rows.append(row)
	return rows


## Seconds of a time that being off the road added, as a red block in a table's row.
static func penalty_chip(v: float) -> Dictionary:
	return {"text": UiFormat.penalty(v), "back": UiStyle.BAD, "ink": UiStyle.BG_0}


## A cup's table at its end, with the place in every race.
static func standings_rows(c: Dictionary) -> Array:
	var races: Array = c.get("races", [])
	var heads: Array = []
	for k in races.size():
		heads.append("R%d" % (k + 1))
	var rows: Array = [{"head": true, "text": String(c.get("name", "Standings")), "cols": heads, "col_w": 46.0, "value": "Points", "value_w": 58.0}]
	for r: Dictionary in c.get("rows", []):
		var cs: Array = []
		var ps: Array = r.get("places", [])
		for k in races.size():
			cs.append(Field.place_name(int(ps[k])) if k < ps.size() and int(ps[k]) > 0 else "Out")
		rows.append({"tag": str(int(r.pos)), "bar": W.bar_color(r.get("color", Color.WHITE)), "text": String(r.name), "cols": cs, "col_w": 46.0,
			"value": str(int(r.points)), "value_w": 58.0, "on": bool(r.get("me", false)), "me": true,
			"tip": ", ".join(PackedStringArray(range(races.size()).map(func(k: int) -> String: return "%s: %s" % [races[k], cs[k]])))})
	return rows


# ================================================================= tests

## Everything written on the page (the shown table only), for tests.
func texts() -> PackedStringArray:
	var out := PackedStringArray([stamp.number, stamp.text, big.head, big.aside, ("%s %s" % [big.time, big.pen]).strip_edges(), big.words, big.tag, text_l.get_parsed_text()])
	for r: Dictionary in table.rows:
		out.append(" ".join(PackedStringArray([String(r.get("tag", "")), String(r.get("text", "")), ("%s %s" % [r.get("aside", ""), (r.get("chip", {}) as Dictionary).get("text", "")]).strip_edges(), " ".join(PackedStringArray(r.get("cols", []))), String(r.get("value", ""))])).strip_edges())
	out.append(foot_l.text)
	for b: UiSlab in buttons.values():
		out.append(b.text)
	return out
