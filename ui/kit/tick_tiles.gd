class_name UiTickTiles
extends UiTiles
## tick_tiles.gd (v7.2.0): a strip of photos of which several can be ticked: the tracks an AI trains on. A
## ticked one is yellow with a tick in its box; the arrow keys move the white frame, Enter (A) or a click
## ticks and unticks. The last one ticked stays.
##   ticked           the numbers of the ticked tiles, in order
##   signal toggled   one was ticked or unticked

signal toggled(i: int)

var ticked: Array[int] = []
## The white frame shows (the page: the keys are here).
var focused := false:
	set(v):
		focused = v
		_show_at()


func make(n: int, photo_h: float, name_h: float, font_size: int) -> void:
	super(n, photo_h, name_h, font_size)
	for t in tiles:
		t.box = true
	_show_at()


func _show_at() -> void:
	for i in tiles.size():
		tiles[i].picked = ticked.has(i)
		tiles[i].lit = focused and i == at


## Tick these tiles and no others (the ones there are); the frame goes to the first of them.
func tick(list: Array) -> void:
	ticked.clear()
	for i in tiles.size():
		if list.has(i):
			ticked.append(i)
	if not ticked.is_empty():
		at = ticked[0]
	_show_at()


func toggle(i: int) -> void:
	if i < 0 or i >= tiles.size():
		return
	if ticked.size() == 1 and ticked[0] == i:
		UiSound.play("ui_error")
		return
	UiSound.play("ui_move")
	if ticked.has(i):
		ticked.erase(i)
	else:
		ticked.append(i)
		ticked.sort()
	_show_at()
	toggled.emit(i)


func _on_pressed(i: int) -> void:
	at = i
	toggle(i)


func nav(dir: String) -> bool:
	var to := next(dir)
	if to == at:
		return dir == "left" or dir == "right"
	UiSound.play("ui_move")
	at = to
	return true


func accept() -> bool:
	toggle(at)
	return true


func wants_ring() -> bool:
	return true
