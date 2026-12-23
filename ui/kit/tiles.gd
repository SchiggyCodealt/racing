class_name UiTiles
extends Container
## tiles.gd (v7.0.0): the strip of photos at the bottom of a page: the tracks, the cars, the cups, in
## `columns` columns of the same width. One is picked; the arrow keys (nav) move the pick, a click picks,
## a click on the picked one (or Enter) chooses it.
##   signal picked(i)   another tile is picked
##   signal chosen(i)   the picked one was clicked or Enter pressed on it

const W := preload("res://ui/widgets.gd")

signal picked(i: int)
signal chosen(i: int)

var columns := 12:
	set(v):
		columns = maxi(1, v)
		update_minimum_size()
		queue_sort()
var gap := 6.0
## the picked tile (-1 none)
var at := 0:
	set(v):
		at = v
		_show_at()
var tiles: Array[UiTile] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Make `n` tiles, photos `photo_h` px high over a row of `name_h` px.
func make(n: int, photo_h: float, name_h: float, font_size: int) -> void:
	for t in tiles:
		t.queue_free()
		remove_child(t)
	tiles.clear()
	for i in n:
		var t := UiTile.new()
		t.photo_h = photo_h
		t.name_h = name_h
		t.font_size = font_size
		t.pressed.connect(_on_pressed.bind(i))
		tiles.append(t)
		add_child(t)
	_show_at()
	update_minimum_size()


func _show_at() -> void:
	for i in tiles.size():
		if tiles[i].picked != (i == at):
			tiles[i].picked = i == at


func _on_pressed(i: int) -> void:
	if i == at:
		chosen.emit(i)
	else:
		UiSound.play("ui_move")
		at = i
		picked.emit(i)


func rows() -> int:
	return ceili(tiles.size() / float(columns))


func _get_minimum_size() -> Vector2:
	if tiles.is_empty():
		return Vector2.ZERO
	var h: float = tiles[0].get_combined_minimum_size().y
	return Vector2(columns * 40.0 + (columns - 1) * gap, rows() * h + (rows() - 1) * gap)


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or tiles.is_empty():
		return
	var w := (size.x - (columns - 1) * gap) / columns
	var h := (size.y - (rows() - 1) * gap) / rows()
	for i in tiles.size():
		fit_child_in_rect(tiles[i], Rect2((i % columns) * (w + gap), (i / columns) * (h + gap), w, h))


## The tile an arrow key leads to (the same one when there is nothing that way).
func next(dir: String) -> int:
	var to := at
	match dir:
		"left": to = at - 1
		"right": to = at + 1
		"up": to = at - columns
		"down":
			to = at + columns
			if to >= tiles.size() and at / columns < rows() - 1:
				to = tiles.size() - 1
	return to if to >= 0 and to < tiles.size() else at


## An arrow key: move the pick. False when there is nothing that way (the page moves on then).
func nav(dir: String) -> bool:
	var to := next(dir)
	if to == at:
		return dir == "left" or dir == "right" # (the ends of the strip: stay)
	UiSound.play("ui_move")
	at = to
	picked.emit(to)
	return true


func accept() -> bool:
	chosen.emit(at)
	return true


## (the picked tile's own yellow shows where the keys are)
func wants_ring() -> bool:
	return false


func focus_rect() -> Rect2:
	return tiles[at].get_global_rect() if at >= 0 and at < tiles.size() else get_global_rect()
