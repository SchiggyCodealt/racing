class_name UiCards
extends Container
## cards.gd (v7.0.0): big cards side by side, a picture, a name and a sentence each: the kinds of race.
## One is picked (yellow); left and right (nav) or a click pick, a click on the picked one chooses it.
## `fixed`: the cards only show (a cup's races: `at` is the next one, -1 none).
##   signal picked(i), signal chosen(i)

const W := preload("res://ui/widgets.gd")

signal picked(i: int)
signal chosen(i: int)

var gap := 16.0
var fixed := false
var at := 0:
	set(v):
		at = v
		for k in cards.size():
			cards[k].picked = k == v
var cards: Array[Card] = []


class Card extends BaseButton:
	const W := preload("res://ui/widgets.gd")
	var photo: Texture2D:
		set(v):
			photo = v
			queue_redraw()
	var title := "":
		set(v):
			title = v
			queue_redraw()
	var text := "":
		set(v):
			text = v
			queue_redraw()
	var number := "":      # in the picture's corner
		set(v):
			number = v
			queue_redraw()
	var share := 0.5       # how much of the card is picture
	var foot := "":        # a line at the bottom, in green (what it pays)
		set(v):
			foot = v
			queue_redraw()
	var foot_dim := false
	var locked := false:
		set(v):
			locked = v
			queue_redraw()
	var picked := false:
		set(v):
			picked = v
			z_index = 1 if v else 0
			queue_redraw()
	var _para := TextParagraph.new()

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT]:
			queue_redraw()

	func _lay_text() -> void:
		_para.clear()
		_para.width = size.x - 32.0
		_para.line_spacing = 2.0
		_para.add_string(text, UiStyle.font("text", 16), 16)

	## (v8.2) How far the text runs past its room: the line at the bottom (`foot`) or the card's edge (0 or less: it fits).
	func text_over() -> float:
		_lay_text()
		return roundf(size.y * share) + 58.0 + _para.get_size().y - (size.y - (33.0 if foot != "" else 4.0))

	func _draw() -> void:
		var hot := is_hovered() and mouse_filter != Control.MOUSE_FILTER_IGNORE
		var ph := roundf(size.y * share)
		draw_rect(Rect2(Vector2.ZERO, size), UiStyle.BG_1)
		UiPhotos.cover(self, photo, Rect2(0, 0, size.x, ph))
		if locked:
			draw_rect(Rect2(0, 0, size.x, ph), Color(UiStyle.BG_0, 0.8))
			W.padlock(self, Vector2(size.x * 0.5 - 13.5, ph * 0.5 - 17.0), UiStyle.TEXT_2, 3.0)
		elif hot and not picked:
			draw_rect(Rect2(0, 0, size.x, ph), Color(1, 1, 1, 0.08))
		if number != "":
			var nf := UiStyle.font("display_bold", UiStyle.T_ROW, 0.0, true)
			var nw := maxf(30.0, nf.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.T_ROW).x + 14.0)
			draw_rect(Rect2(0, 0, nw, 24), UiStyle.ACCENT if picked else UiStyle.BG_0)
			W.mid(self, nf, UiStyle.T_ROW, nw * 0.5, 12, number, UiStyle.ACCENT_INK if picked else UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		var y := ph
		if picked:
			draw_rect(Rect2(0, y, size.x, 48), UiStyle.ACCENT)
		var ts: int = W.fit_size("display_bold", title.to_upper(), UiStyle.T_MAIN, size.x - 32.0, 18, 0.03)
		W.mid(self, UiStyle.font("display_bold", ts, 0.03), ts, 16, y + 25.0, title.to_upper(),
			UiStyle.ACCENT_INK if picked else (UiStyle.TEXT_3 if locked else UiStyle.TEXT))
		_lay_text()
		_para.draw(get_canvas_item(), Vector2(16, y + 58.0), UiStyle.TEXT_3 if locked else UiStyle.TEXT_2)
		if foot != "":
			W.mid(self, UiStyle.font("display", UiStyle.T_BODY, 0.01, true), UiStyle.T_BODY, 16, size.y - 22.0, foot, UiStyle.TEXT_3 if foot_dim or locked else UiStyle.GOOD,
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 32.0)
		if picked:
			W.ring(self, Rect2(Vector2.ZERO, size), UiStyle.ACCENT, false, 0.0, 4.0)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func add(photo: Texture2D, title: String, text: String) -> Card:
	var c := Card.new()
	c.photo = photo
	c.title = title
	c.text = text
	var i := cards.size()
	if fixed:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.pressed.connect(func() -> void:
		if fixed:
			return
		if i == at:
			chosen.emit(i)
		else:
			_pick(i))
	cards.append(c)
	add_child(c)
	at = at
	return c


func clear() -> void:
	for c in cards:
		remove_child(c)
		c.queue_free()
	cards.clear()


func _pick(i: int) -> void:
	UiSound.play("ui_move")
	at = i
	picked.emit(i)


func _get_minimum_size() -> Vector2:
	return Vector2(cards.size() * 180.0, 240)


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or cards.is_empty():
		return
	var w := (size.x - (cards.size() - 1) * gap) / cards.size()
	for k in cards.size():
		fit_child_in_rect(cards[k], Rect2(k * (w + gap), 0, w, size.y))


func nav(dir: String) -> bool:
	if dir != "left" and dir != "right":
		return false
	var to := at + (1 if dir == "right" else -1)
	if to >= 0 and to < cards.size():
		_pick(to)
	return true


func wants_ring() -> bool:
	return false


func focus_rect() -> Rect2:
	return cards[at].get_global_rect() if at >= 0 and at < cards.size() else get_global_rect()
