class_name UiStamp
extends Control
## stamp.gd (v7.0.0): the line over a page's big name: a number in a white block and what it is in small
## capitals: [08] SPRINT · 4.64 KM · ASPHALT, DIRT, SNOW.

const W := preload("res://ui/widgets.gd")

var number := "":
	set(v):
		number = v
		update_minimum_size()
		queue_redraw()
var text := "":
	set(v):
		text = v
		update_minimum_size()
		queue_redraw()
var ink := UiStyle.TEXT_2:
	set(v):
		ink = v
		queue_redraw()


static func make(n: String, t: String, color: Color = UiStyle.TEXT_2) -> UiStamp:
	var s := UiStamp.new()
	s.number = n
	s.text = t
	s.ink = color
	return s


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _num_w() -> float:
	return maxf(36.0, UiStyle.text_width(number, "display_bold", 21, 0.0, true) + 14.0) if number != "" else 0.0


func _get_minimum_size() -> Vector2:
	var n := _num_w()
	return Vector2(n + (12.0 if n > 0.0 else 0.0) + ceilf(UiStyle.text_width(text.to_upper(), "display", UiStyle.T_BODY, 0.05)), 30)


func _draw() -> void:
	var n := _num_w()
	if n > 0.0:
		draw_rect(Rect2(0, 0, n, 30), UiStyle.TEXT)
		W.mid(self, UiStyle.font("display_bold", 21, 0.0, true), 21, n * 0.5, 15, number, UiStyle.BG_0, HORIZONTAL_ALIGNMENT_CENTER)
		n += 12.0
	W.mid(self, UiStyle.font("display", UiStyle.T_BODY, 0.05), UiStyle.T_BODY, n, 15, text.to_upper(), ink)
