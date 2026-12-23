class_name UiTile
extends BaseButton
## tile.gd (v7.0.0): a photo you can pick, in a strip (ui/kit/tiles.gd): a track, a car, a cup.
##   photo, title       the picture and the name under it
##   number             the white-on-black number in its corner ("08"), "" none
##   medal              the medal won there ("author" ... "bronze", "" none): a dot in the other corner
##   tag                a small yellow tag there instead ("NEW")
##   side               text at the right of the name (a price)
##   locked             dark, grey, with a padlock (`buyable`: a car you can buy: less dark, a small one in the
##                      corner)
##   picked             the yellow outline and name
##   box                (v7.2.0) one of several that can be ticked (ui/kit/tick_tiles.gd): a box in its corner,
##                      with the tick while it is picked;  lit: the keys are on it (the white outline)

const W := preload("res://ui/widgets.gd")

var photo: Texture2D:
	set(v):
		photo = v
		queue_redraw()
var title := "":
	set(v):
		title = v
		queue_redraw()
var number := "":
	set(v):
		number = v
		queue_redraw()
var medal := "":
	set(v):
		medal = v
		queue_redraw()
var tag := "":
	set(v):
		tag = v
		queue_redraw()
var side := "":
	set(v):
		side = v
		queue_redraw()
var side_color := UiStyle.TEXT_2:
	set(v):
		side_color = v
		queue_redraw()
var locked := false:
	set(v):
		locked = v
		queue_redraw()
var buyable := false
var picked := false:
	set(v):
		picked = v
		_raise() # (its outline over the tiles beside it)
		queue_redraw()
var box := false:
	set(v):
		box = v
		queue_redraw()
var lit := false:
	set(v):
		lit = v
		_raise()
		queue_redraw()
var photo_h := 52.0
var name_h := 22.0
var font_size := UiStyle.T_TINY


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS # (a big photo drawn small)


func _raise() -> void:
	z_index = 2 if lit else (1 if picked else 0)


func _get_minimum_size() -> Vector2:
	return Vector2(40, photo_h + name_h)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT]:
		queue_redraw()


func _draw() -> void:
	var hot := is_hovered()
	var pr := Rect2(0, 0, size.x, size.y - name_h)
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.BG_2)
	UiPhotos.cover(self, photo, pr, Color.WHITE)
	if locked and buyable:
		draw_rect(pr, Color(UiStyle.BG_0, 0.35 if hot or picked else 0.52))
		W.padlock(self, Vector2(size.x - 18.0, 6.0), UiStyle.TEXT, 1.2)
	elif locked:
		draw_rect(pr, Color(UiStyle.BG_0, 0.70 if hot or picked else 0.80))
		var k := clampf(pr.size.y / 52.0, 1.0, 1.5) * 1.6
		W.padlock(self, pr.get_center() - Vector2(4.5, 5.75) * k, UiStyle.TEXT_2, k)
	elif hot and not picked:
		draw_rect(pr, Color(1, 1, 1, 0.10))
	# the name's row
	var nr := Rect2(0, size.y - name_h, size.x, name_h)
	draw_rect(nr, UiStyle.ACCENT if picked else (UiStyle.BG_4 if hot else UiStyle.BG_2))
	var ink := UiStyle.ACCENT_INK if picked else (UiStyle.TEXT_3 if locked and not hot else UiStyle.TEXT if hot else UiStyle.TEXT_2)
	var pad := 5.0 if size.x < 110.0 else 7.0
	var room := size.x - 2.0 * pad
	if side != "":
		var sf := UiStyle.font("display", font_size, 0.0, true)
		room -= W.mid(self, sf, font_size, size.x - pad, nr.get_center().y, side, UiStyle.ACCENT_INK if picked else side_color, HORIZONTAL_ALIGNMENT_RIGHT) + 6.0
	var fs := W.fit_size("display", title, font_size, room, 11)
	W.mid(self, UiStyle.font("display", fs), fs, pad, nr.get_center().y, title, ink, HORIZONTAL_ALIGNMENT_LEFT, room)
	# the corners
	if number != "":
		var nf := UiStyle.font("display_bold", UiStyle.T_TINY, 0.0, true)
		var nw := maxf(22.0, nf.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.T_TINY).x + 10.0)
		draw_rect(Rect2(0, 0, nw, 18), UiStyle.ACCENT if picked else UiStyle.BG_0)
		W.mid(self, nf, UiStyle.T_TINY, nw * 0.5, 9, number, UiStyle.ACCENT_INK if picked else UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	if box:
		var br := Rect2(size.x - 24.0, 5, 19, 19)
		draw_rect(br, UiStyle.ACCENT if picked else Color(UiStyle.BG_0, 0.8))
		if picked:
			W.tick(self, br.get_center(), 13.0, UiStyle.ACCENT_INK)
		else:
			draw_rect(br.grow(-0.75), UiStyle.TEXT if hot else UiStyle.TEXT_2, false, 1.5)
	elif tag != "":
		var tf := UiStyle.font("display_bold", 13)
		var tw := tf.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 12.0
		draw_rect(Rect2(size.x - tw, 0, tw, 17), UiStyle.ACCENT)
		W.mid(self, tf, 13, size.x - tw * 0.5, 8.5, tag, UiStyle.ACCENT_INK, HORIZONTAL_ALIGNMENT_CENTER)
	elif medal != "":
		var d := 13.0
		draw_circle(Vector2(size.x - 6.0 - d * 0.5, 5.0 + d * 0.5), d * 0.5 + 1.5, Color(0, 0, 0, 0.45), true, -1.0, true)
		UiStyle.draw_medal(self, Vector2(size.x - 6.0 - d * 0.5, 5.0 + d * 0.5), d, medal)
	if picked:
		W.ring(self, Rect2(Vector2.ZERO, size), UiStyle.ACCENT, false, -1.0)
	if lit:
		W.ring(self, Rect2(Vector2.ZERO, size), UiStyle.TEXT, false, 2.0, 2.0)
