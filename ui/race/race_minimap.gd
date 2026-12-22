class_name RaceMinimap
extends Control
## race_minimap.gd (v7.1.0; v6.26.0 before): the map at the bottom left of the race display: the track from
## above in its three sectors (sim/sectors.gd), the cars as dots and, along its foot, the sector times of
## the lap being driven.
## ------------------------------------------------------------------
## The map is the track's centre line turned a quarter when it is taller than wide (as the menu's little
## maps: a rotation, never a mirror), fitted into MAP. The road behind you this lap is white, a sector done
## faster than the track's record green, the road to come grey. A short bar marks the start line (and a
## sprint's finish). Your car is the yellow dot on top, the others have their colours.
## The three cells: S1 S2 S3 with a bar in the sector's colour and the lap's times (green: a new record; the
## record's time in grey until the sector is done; a dash when there is none).
##
##   set_track(track)          the map (once per race)
##   show_state(s)             every frame: {sector (0..2, 3 done), cells: [{time (s or null), state:
##                             "best" | "done" | "now" | "next"}, ...] × 3, records: [s or null] × 3,
##                             cars: [{x, z, color, me}]}
##   lines -> PackedStringArray  what the cells read ("S1 24.512 best", ...: tests)

const W := preload("res://ui/widgets.gd")
const WIDTH := 216.0
const MAP := Rect2(12, 10, 192, 108)
const CELL_Y := 126.0
const CELL_H := 30.0
const LINE_W := 4.0
const NEXT_COLOR := Color(1, 1, 1, 0.40)
const DIM_COLOR := Color(1, 1, 1, 0.14)   # a sprint's road before the start and past the finish

var lines := PackedStringArray()

var _dots: Control
var _sectors: Array = [] # [PackedVector2Array] × 3, where they are drawn
var _dim: Array = []     # [PackedVector2Array]
var _ticks: Array = []   # [[Vector2 a, Vector2 b]] start (and finish) bars
var _box := Vector2.ONE
var _turn := false
var _x0 := 0.0
var _x1 := 0.0
var _z0 := 0.0
var _z1 := 0.0
var _pad := 0.0
var _k := 1.0
var _off := Vector2.ZERO
var _cells: Array = []   # [{text, ink, state}]
var _cars: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, CELL_Y + CELL_H)
	_dots = Control.new()
	_dots.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_cars)
	add_child(_dots)


## The map of `t`: the centre line split by sector, fitted into MAP (turned when taller than wide).
func set_track(t: BuiltTrack) -> void:
	var n: int = t.N if t.closed else t.count
	_x0 = INF
	_x1 = -INF
	_z0 = INF
	_z1 = -INF
	for i in n:
		_x0 = minf(_x0, t.px[i])
		_x1 = maxf(_x1, t.px[i])
		_z0 = minf(_z0, t.pz[i])
		_z1 = maxf(_z1, t.pz[i])
	_turn = _z1 - _z0 > _x1 - _x0
	var w := (_z1 - _z0) if _turn else (_x1 - _x0)
	var h := (_x1 - _x0) if _turn else (_z1 - _z0)
	_pad = maxf(w, h) * 0.03
	_box = Vector2(w + 2.0 * _pad, h + 2.0 * _pad)
	_k = minf(MAP.size.x / _box.x, MAP.size.y / _box.y)
	_off = MAP.position + (MAP.size - _box * _k) * 0.5
	var m: PackedInt32Array = Sectors.marks(t)
	var step := maxi(1, roundi(n / 240.0))
	var spans: Array = []
	if t.closed:
		spans = [[0, m[0]], [m[0], m[1]], [m[1], t.N]]
	else:
		spans = [[t.start_idx, m[0]], [m[0], m[1]], [m[1], t.finish_idx]]
	_sectors = []
	for sp: Array in spans:
		_sectors.append(_run(t, int(sp[0]), int(sp[1]), step))
	_dim = []
	if not t.closed:
		if t.start_idx > 0:
			_dim.append(_run(t, 0, t.start_idx, step))
		if t.finish_idx < t.count - 1:
			_dim.append(_run(t, t.finish_idx, t.count - 1, step))
	_ticks = [_tick(t, 0 if t.closed else t.start_idx)]
	if not t.closed:
		_ticks.append(_tick(t, t.finish_idx))
	_cars = []
	_cells = []
	queue_redraw()
	_dots.queue_redraw()


## Samples a..b (b may be N on a circuit: sample 0 again) as they are drawn, every `step`-th and both ends.
func _run(t: BuiltTrack, a: int, b: int, step: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var i := a
	while i < b:
		out.append(at(t.px[_wrap(t, i)], t.pz[_wrap(t, i)]))
		i += step
	out.append(at(t.px[_wrap(t, b)], t.pz[_wrap(t, b)]))
	return out


static func _wrap(t: BuiltTrack, i: int) -> int:
	return posmod(i, t.N) if t.closed else clampi(i, 0, t.count - 1)


## A bar across the road at sample i.
func _tick(t: BuiltTrack, i: int) -> Array:
	var j := _wrap(t, i)
	var p := at(t.px[j], t.pz[j])
	var d := (at(t.px[j] + t.nx[j] * 10.0, t.pz[j] + t.nz[j] * 10.0) - p).normalized() * 7.0
	return [p + d, p - d]


## Where world x / z is drawn (the menu maps' quarter turn when the track is taller than wide).
func at(x: float, z: float) -> Vector2:
	return _off + ((Vector2(_z1 - z, x - _x0) if _turn else Vector2(x - _x0, z - _z0)) + Vector2(_pad, _pad)) * _k


func show_state(s: Dictionary) -> void:
	var cells: Array = s.get("cells", [])
	var recs: Array = s.get("records", [])
	var out := PackedStringArray()
	var now: Array = []
	for k in Sectors.COUNT:
		var c: Dictionary = cells[k] if k < cells.size() and cells[k] is Dictionary else {}
		var st := str(c.get("state", "next"))
		var tv: Variant = c.get("time")
		var rec: Variant = recs[k] if k < recs.size() else null
		var txt := "—"
		var ink := UiStyle.TEXT_3
		if tv != null and (st == "best" or st == "done"):
			txt = short_time(float(tv))
			ink = UiStyle.GOOD if st == "best" else UiStyle.TEXT
		elif rec != null:
			txt = short_time(float(rec))
			ink = UiStyle.TEXT_3 if st == "next" else UiStyle.TEXT_2
		now.append({"text": txt, "ink": ink, "state": st})
		out.append("%s %s %s" % [Sectors.name(k), txt, st])
	lines = out
	if now != _cells:
		_cells = now
		queue_redraw()
	_cars = s.get("cars", [])
	_dots.queue_redraw()


## A sector time as the cells show it: "24.512" under a minute, else "1:04.5".
static func short_time(t: float) -> String:
	var s := RaceState.format_time(t)
	return s.substr(2) if s.begins_with("0:") else s.substr(0, s.length() - 2)


static func _color(st: String) -> Color:
	match st:
		"now", "done":
			return UiStyle.TEXT
		"best":
			return UiStyle.GOOD
	return NEXT_COLOR


func _draw() -> void:
	draw_rect(Rect2(0, 0, WIDTH, CELL_Y + CELL_H), UiStyle.PLATE)
	if _sectors.is_empty():
		return
	for d: PackedVector2Array in _dim:
		draw_polyline(d, DIM_COLOR, LINE_W, true)
	# (what is still to come first, so the road done lies on top where they meet)
	for pass_: bool in [true, false]:
		for i in Sectors.COUNT:
			var st := String(_cells[i].state) if i < _cells.size() else "next"
			if (st == "next") == pass_:
				draw_polyline(_sectors[i], _color(st), LINE_W, true)
	for tk: Array in _ticks:
		draw_line(tk[0], tk[1], UiStyle.BG_0, 5.0, true)
		draw_line(tk[0], tk[1], UiStyle.TEXT, 2.5, true)
	var cw := WIDTH / Sectors.COUNT
	for i in _cells.size():
		var c: Dictionary = _cells[i]
		var x := i * cw
		var st := String(c.state)
		draw_rect(Rect2(x + (0.0 if i == 0 else 1.0), CELL_Y, cw - (0.0 if i == 0 else 1.0), 3), Color(_color(st), 0.22) if st == "next" else _color(st))
		var cy := CELL_Y + 3.0 + (CELL_H - 3.0) * 0.5
		W.mid(self, UiStyle.font("display", UiStyle.T_TINY), UiStyle.T_TINY, x + 8.0, cy, Sectors.name(i), UiStyle.TEXT if st == "now" else UiStyle.TEXT_3)
		W.mid(self, UiStyle.font("display", UiStyle.T_SMALL, 0.0, true), UiStyle.T_SMALL, x + cw - 7.0, cy, String(c.text), c.ink, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_cars() -> void:
	var me: Dictionary = {}
	for c: Variant in _cars:
		if not (c is Dictionary):
			continue
		if bool(c.get("me", false)):
			me = c
			continue
		var p := at(float(c.x), float(c.z))
		_dots.draw_circle(p, 5.0, Color(0, 0, 0, 0.75), true, -1.0, true)
		_dots.draw_circle(p, 4.0, W.bar_color(c.get("color", UiStyle.TEXT_2)), true, -1.0, true)
	if not me.is_empty():
		var p := at(float(me.x), float(me.z))
		_dots.draw_circle(p, 7.0, Color(0, 0, 0, 0.85), true, -1.0, true)
		_dots.draw_circle(p, 5.5, UiStyle.ACCENT, true, -1.0, true)
