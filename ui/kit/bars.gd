class_name UiBars
extends Control
## bars.gd (v7.0.0): a car's numbers as bars: name, bar, value. `bars`: [{name, v (0..1), to (0..1: what the
## picked upgrade makes of it, the difference in green, or red when it is less), text, tip}].

const W := preload("res://ui/widgets.gd")

var bars: Array = []:
	set(v):
		bars = v
		update_minimum_size()
		queue_redraw()
var row_h := 30.0
var name_w := 64.0
var value_w := 78.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


func _get_tooltip(p: Vector2) -> String:
	var k := int(p.y / row_h)
	return String(bars[k].get("tip", "")) if k >= 0 and k < bars.size() else ""


func _get_minimum_size() -> Vector2:
	return Vector2(200, bars.size() * row_h)


func _draw() -> void:
	for k in bars.size():
		var b: Dictionary = bars[k]
		var cy := (k + 0.5) * row_h
		W.mid(self, UiStyle.font("display", UiStyle.T_BODY), UiStyle.T_BODY, 0, cy, String(b.name), UiStyle.TEXT_2)
		var r := Rect2(name_w, cy - 4.5, size.x - name_w - value_w, 9)
		draw_rect(r, Color(1, 1, 1, 0.17))
		var v := clampf(float(b.v), 0.0, 1.0)
		var to := clampf(float(b.get("to", b.v)), 0.0, 1.0)
		draw_rect(Rect2(r.position, Vector2(r.size.x * minf(v, to), 9)), UiStyle.TEXT)
		if absf(to - v) > 0.002:
			var a := minf(v, to)
			draw_rect(Rect2(r.position.x + r.size.x * a, r.position.y, maxf(2.0, r.size.x * absf(to - v)), 9), UiStyle.GOOD if to > v else UiStyle.BAD)
		var ink := UiStyle.TEXT if absf(to - v) <= 0.002 else (UiStyle.GOOD if to > v else UiStyle.BAD)
		W.mid(self, UiStyle.font("display_bold", UiStyle.T_BODY, 0.0, true), UiStyle.T_BODY, size.x, cy, String(b.text), ink, HORIZONTAL_ALIGNMENT_RIGHT)
