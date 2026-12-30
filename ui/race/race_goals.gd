class_name RaceGoals
extends Control
## race_goals.gd (v7.1.0): the table at the top right of the race display: what you are driving for. In
## yellow the next medal and its time (struck through once this run is slower, ticked when it is won), your
## best time, and the score with its combo; in an endurance race the last and the best lap instead, and the
## tyres once they wear. Under it, joined on, the drift, jump or wall contact going on, and then the points
## just won or lost, newest last. Drawn by hand with the rows of ui/kit/tower.gd.
##
##   goals.show_rows(rows)        rows of UiTower.draw_row
##   goals.show_live(l)           {kind: "drift" | "air" | "wall", time, points} or null
##   goals.add_pops(events)       the score's events (sim/score.gd): {kind, text, points, mult, combo_lost}
##   goals.clear_score()          forget the popups (a new race)
##   goals.advance(dt)
##   goals.lines                  the rows as text, for tests: "Gold 1:23.456", "Score 3,240 x3"
##   goals.pops                   [{text, points, t}] the popups up now

const W := preload("res://ui/widgets.gd")
const Tower := preload("res://ui/kit/tower.gd")
const WIDTH := 208.0
const ROW_H := 34.0
const POP_H := 30.0
const POP_TIME := 2.2    # s a popup stays up (it fades out over the last POP_FADE s)
const POP_FADE := 0.4
const POP_MAX := 4       # popups shown at once; the oldest goes first
const LIVE_NAMES := {"drift": "Drift", "air": "Air", "wall": "Wall"}

var rows: Array = []
var live: Dictionary = {}
var pops: Array = []         # [{text, aside, points, mult, bad, t}]
var _open := 0.0             # how far the live row is open (0..1)
var _live_was: Dictionary = {}

var lines: PackedStringArray:
	get:
		var out := PackedStringArray()
		for r: Dictionary in rows:
			var s := "%s %s" % [r.text, r.get("value", "")]
			if r.has("chip"):
				s += " " + String(r.chip.text)
			if bool(r.get("tick", false)):
				s += " won"
			if bool(r.get("strike", false)):
				s += " missed"
			out.append(s)
		return out


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _get_minimum_size() -> Vector2:
	return Vector2(WIDTH, rows.size() * ROW_H + ROW_H + 8.0 + POP_MAX * (POP_H + 2.0))


func show_rows(list: Array) -> void:
	if list == rows:
		return
	var n := rows.size()
	rows = list
	if rows.size() != n:
		update_minimum_size()
	queue_redraw()


func show_live(l: Variant) -> void:
	var now: Dictionary = l if l is Dictionary else {}
	if now == live:
		return
	live = now
	if not now.is_empty():
		_live_was = now
	queue_redraw()


func add_pops(events: Array) -> void:
	for ev: Dictionary in events:
		var kind := str(ev.get("kind", ""))
		var pts := int(ev.get("points", 0))
		pops.append({"text": str(ev.get("text", "")), "aside": "combo lost" if bool(ev.get("combo_lost", false)) else "", "points": pts,
			"mult": int(ev.get("mult", 1)), "bad": pts < 0 or kind in ["wall", "respawn", "off", "back"], "t": POP_TIME})
		while pops.size() > POP_MAX:
			pops.pop_front()
	queue_redraw()


func clear_score() -> void:
	pops.clear()
	live = {}
	_live_was = {}
	_open = 0.0
	queue_redraw()


func advance(dt: float) -> void:
	var want := 0.0 if live.is_empty() else 1.0
	if _open != want:
		_open = move_toward(_open, want, dt / 0.12)
		queue_redraw()
	if pops.is_empty():
		return
	for p: Dictionary in pops:
		p.t = float(p.t) - dt
	pops = pops.filter(func(p: Dictionary) -> bool: return float(p.t) > 0.0)
	queue_redraw()


func _draw() -> void:
	var y := 0.0
	draw_rect(Rect2(0, 0, WIDTH, rows.size() * ROW_H), UiStyle.PLATE)
	for k in rows.size():
		Tower.draw_row(self, Rect2(0, y, WIDTH, ROW_H), rows[k], k > 0 and not bool(rows[k - 1].get("on", false)), 12.0, UiStyle.T_ROW)
		y += ROW_H
	# the drift, jump or wall contact going on
	if _open > 0.0 and not _live_was.is_empty():
		var wall := String(_live_was.get("kind", "")) == "wall"
		var pts := float(_live_was.get("points", 0.0))
		var r := {"text": "Crash" if bool(_live_was.get("solid", false)) else String(LIVE_NAMES.get(_live_was.get("kind", ""), "")), "me": true, "tone": UiStyle.BAD if wall else UiStyle.GOOD,
			"value": (UiFormat.points(pts) if pts < 0.0 else "") if wall else "+" + UiFormat.points(pts)}
		if not wall:
			r.aside = "%.1f s" % float(_live_was.get("time", 0.0))
		var h := ROW_H * _open
		draw_rect(Rect2(0, y, WIDTH, h), UiStyle.PLATE)
		if _open >= 1.0:
			Tower.draw_row(self, Rect2(0, y, WIDTH, ROW_H), r, true, 12.0, UiStyle.T_ROW)
		y += h
	# the points just won or lost
	y += 8.0
	for p: Dictionary in pops:
		var age := POP_TIME - float(p.t)
		var e := 1.0 - pow(1.0 - clampf(age / 0.2, 0.0, 1.0), 3.0)
		var a := minf(e, clampf(float(p.t) / POP_FADE, 0.0, 1.0))
		_draw_pop(p, Rect2(16.0 * (1.0 - e), y, WIDTH, POP_H), a)
		y += POP_H + 2.0


func _draw_pop(p: Dictionary, r: Rect2, a: float) -> void:
	var cy := r.get_center().y
	draw_rect(r, Color(UiStyle.PLATE, UiStyle.PLATE.a * a))
	var bad := bool(p.bad)
	var tone: Color = UiStyle.BAD if bad else UiStyle.GOOD
	var right := r.end.x - 12.0
	var pts := int(p.points)
	if pts != 0:
		right -= W.mid(self, UiStyle.font("display_bold", UiStyle.T_ROW, 0.0, true), UiStyle.T_ROW, right, cy, ("+" if pts > 0 else "") + UiFormat.points(pts), Color(tone, a), HORIZONTAL_ALIGNMENT_RIGHT) + 8.0
	if int(p.mult) > 1:
		right -= W.mid(self, UiStyle.font("display_bold", UiStyle.T_SMALL, 0.0, true), UiStyle.T_SMALL, right, cy, "x%d" % int(p.mult), Color(UiStyle.TEXT, a), HORIZONTAL_ALIGNMENT_RIGHT) + 8.0
	var ink: Color = UiStyle.TEXT if pts != 0 else (UiStyle.BAD if bad else UiStyle.TEXT_2)
	var x := r.position.x + 12.0
	x += W.mid(self, UiStyle.font("display", UiStyle.T_BODY), UiStyle.T_BODY, x, cy, String(p.text), Color(ink, a), HORIZONTAL_ALIGNMENT_LEFT, right - x) + 8.0
	if String(p.aside) != "" and right - x > 30.0:
		W.mid(self, UiStyle.font("display", UiStyle.T_SMALL), UiStyle.T_SMALL, x, cy, String(p.aside), Color(UiStyle.TEXT_3, a), HORIZONTAL_ALIGNMENT_LEFT, right - x)
