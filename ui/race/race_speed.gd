class_name RaceSpeed
extends Control
## race_speed.gd (v7.1.0): the block at the bottom right of the race display: the gear in white, the speed,
## the revs as a white bar (red from the point where the car changes up, where the bar's red end shows it
## all the time) and the nitro tank in the nitro's blue, brighter while it burns. Where nobody has nitro (a
## race with a grid) the empty bar says so. Drawn by hand; it is redrawn only when something changed.
##
##   speed.show_speed(kmh)
##   speed.show_revs(gear, rpm, spec)      spec {idle_rpm, redline, upshift_rpm}; gear null: no gear, no revs
##   speed.show_nitro(level, boosting)     0..1; null: no tank to show
##   speed.show_no_nitro(on)               the bar with NO_NITRO in it
##   speed.nitro_text, speed.gear_text     what the bars say (tests)

const W := preload("res://ui/widgets.gd")
const WIDTH := 270.0
const TALL := 116.0
const NO_NITRO := "No nitro in grid races"
const GEAR := Rect2(43, 10, 44, 52)     # (clear of the widest speed, 400)
const REV_Y := 84.0
const REV_H := 10.0
const TANK_Y := 100.0
const TANK_H := 16.0
const BACK := Color(11 / 255.0, 13 / 255.0, 16 / 255.0, 0.72)
const LOW := 0.25          # the tank's bar turns red under this

var kmh := 0
var gear_text := ""        # "" none
var fill := 0.0
var red_from := 0.95
var red := false
var level := -1.0          # the tank (-1: none)
var boosting := false
var no_nitro := false
var _state := ""
var _in_tank: Control      # the bar's words again, dark, seen only over its filled part

var nitro_text: String:
	get:
		if no_nitro:
			return NO_NITRO
		if level < 0.0:
			return ""
		return "NITRO EMPTY" if level <= 0.0 else "NITRO"


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, TALL)
	_in_tank = Control.new()
	_in_tank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_in_tank.clip_contents = true
	_in_tank.draw.connect(func() -> void: _tank_words(_in_tank, Vector2(0, 0), UiStyle.BG_0))
	add_child(_in_tank)


func show_speed(v: int) -> void:
	if v != kmh:
		kmh = v
		queue_redraw()


func show_revs(gear: Variant, rpm: Variant, spec: Dictionary) -> void:
	if gear == null or rpm == null:
		if gear_text != "":
			gear_text = ""
			_state = ""
			queue_redraw()
		return
	var idle := float(spec.get("idle_rpm", 1000))
	var redline := float(spec.get("redline", 8000))
	var up := float(spec.get("upshift_rpm", 7600))
	var g := "R" if int(gear) < 0 else "N" if int(gear) == 0 else str(int(gear))
	var r := roundf(float(rpm) / 25.0) * 25.0
	var st := "%s %s %s %s" % [g, r, redline, up]
	if st == _state:
		return
	_state = st
	gear_text = g
	red_from = clampf((up - idle * 0.8) / (redline - idle * 0.8), 0.0, 1.0)
	fill = clampf((r - idle * 0.8) / (redline - idle * 0.8), 0.0, 1.0)
	red = r >= up - 25.0
	queue_redraw()


## The tank, in half-percent steps.
func show_nitro(lvl: Variant, boost: bool) -> void:
	var v := -1.0 if lvl == null else roundf(clampf(float(lvl), 0.0, 1.0) * 200.0) / 200.0
	if v == level and boost == boosting:
		return
	level = v
	boosting = boost and v > 0.0
	queue_redraw()


func show_no_nitro(on: bool) -> void:
	if on != no_nitro:
		no_nitro = on
		queue_redraw()


func _draw() -> void:
	# the gear and the speed, both on one middle line, km/h on the speed's foot
	var cy := GEAR.get_center().y
	if gear_text != "":
		draw_rect(GEAR.grow(1.5), Color(0, 0, 0, 0.25))
		draw_rect(GEAR, UiStyle.TEXT)
		W.mid(self, UiStyle.font("display_bold", 38), 38, GEAR.get_center().x, cy, gear_text, UiStyle.BG_0, HORIZONTAL_ALIGNMENT_CENTER)
	var f := UiStyle.font("display_bold", 94)
	_shadowed(f, 94, 226.0, cy, str(kmh), UiStyle.TEXT)
	_shadowed(UiStyle.font("display", UiStyle.T_ROW, 0.03), UiStyle.T_ROW, WIDTH, cy + 0.35 * 94 - 0.35 * UiStyle.T_ROW, "KM/H", UiStyle.TEXT)
	# the revs: the red end marks where the car changes up
	if gear_text != "":
		draw_rect(Rect2(0, REV_Y, WIDTH, REV_H), BACK)
		draw_rect(Rect2(WIDTH * red_from, REV_Y, WIDTH * (1.0 - red_from), REV_H), Color(UiStyle.BAD, 0.75))
		if fill > 0.0:
			draw_rect(Rect2(0, REV_Y, WIDTH * fill, REV_H), UiStyle.BAD if red else UiStyle.TEXT)
	# the nitro
	_in_tank.visible = level > 0.0 and not no_nitro
	if level < 0.0 and not no_nitro:
		return
	var tank := Rect2(0, TANK_Y, WIDTH, TANK_H)
	draw_rect(tank, BACK)
	if no_nitro:
		_tank_words(self, tank.position, UiStyle.TEXT_2)
		return
	_tank_words(self, tank.position, UiStyle.BAD if level <= LOW else UiStyle.TEXT_2)
	if level > 0.0:
		if boosting: # (a soft glow round what burns)
			for k in [6.0, 4.0, 2.0]:
				draw_rect(Rect2(tank.position, Vector2(WIDTH * level, TANK_H)).grow(k), Color(UiStyle.BOOST, 0.13))
		draw_rect(Rect2(tank.position, Vector2(WIDTH * level, TANK_H)), UiStyle.BOOST.lightened(0.35) if boosting else UiStyle.BOOST)
		_in_tank.position = tank.position
		_in_tank.size = Vector2(WIDTH * level, TANK_H)
		_in_tank.queue_redraw()


func _tank_words(ci: CanvasItem, at: Vector2, ink: Color) -> void:
	var s := nitro_text
	W.mid(ci, UiStyle.font("display_bold", UiStyle.T_TINY, 0.08 if not no_nitro else 0.03), UiStyle.T_TINY, at.x + 8.0, at.y + TANK_H * 0.5, s, ink)


## A read-out straight on the 3D view, ending at x, with the soft shadow that keeps it readable.
func _shadowed(f: Font, fs: int, x: float, cy: float, s: String, ink: Color) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2(x - w, cy + 0.35 * fs)
	draw_string_outline(f, at + Vector2(0, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.22))
	draw_string_outline(f, at + Vector2(0, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, Color(0, 0, 0, 0.40))
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
