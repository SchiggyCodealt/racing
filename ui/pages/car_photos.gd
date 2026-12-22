class_name CarPhotos
extends Node
## car_photos.gd (v7.0.0): the pictures on the car tiles. A car as it left the factory has one shipped
## with the game (assets/photos/car-<id>.jpg); one you painted or upgraded gets its own, taken here in the
## garage's studio, one a frame or two, and kept while the game runs.
##   CarPhotos.of(id) -> Texture2D   what to show now (the shipped one until the car's own is taken)
##   signal taken                    a new one is ready: draw the tiles again
## The menu holds one of these (its `ready_` cars are taken only while it is in the tree).

signal taken

static var _kept := {}      # key -> Texture2D
static var _here: CarPhotos = null

var _queue: Array = []      # [[key, id, levels, looks]]
var _vp: SubViewport
var _stand: CarStand
var _wait := 0


## What tells two pictures apart.
static func key_of(id: String) -> String:
	return "%s|%s|%s" % [id, ",".join(Array(UiData.upgrade_levels(id)).map(func(x: int) -> String: return str(x))), var_to_str(UiData.get_looks(id))]


static func of(id: String) -> Texture2D:
	if not UiData.owns_car(id) or (Upgrades.is_stock(UiData.upgrade_levels(id)) and Looks.text(UiData.get_looks(id)) == Looks.text({})):
		return UiPhotos.car(id)
	var k := key_of(id)
	if _kept.has(k):
		return _kept[k]
	if _here != null and is_instance_valid(_here):
		_here.ask(k, id)
	return UiPhotos.car(id)


func _enter_tree() -> void:
	_here = self


func _exit_tree() -> void:
	if _here == self:
		_here = null


func ask(key: String, id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for q: Array in _queue:
		if q[0] == key:
			return
	_queue.append([key, id, UiData.upgrade_levels(id), UiData.get_looks(id)])


func _process(_dt: float) -> void:
	if _queue.is_empty():
		if _vp != null:
			_vp.queue_free()
			_vp = null
		return
	if _vp == null:
		_vp = SubViewport.new()
		_vp.size = Vector2i(480, 270)
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_vp)
		_stand = CarStand.new()
		_stand.spin = 0.0
		_stand.size = Vector2(480, 270)
		_vp.add_child(_stand)
		_wait = 0
	var q: Array = _queue[0]
	if _wait == 0:
		_stand.show_car(q[1], q[2], q[3])
	_wait += 1
	if _wait < 5: # (the model, its light and its picture take a few frames)
		return
	var img := _vp.get_texture().get_image()
	if img != null and not img.is_empty():
		img.generate_mipmaps()
		_kept[q[0]] = ImageTexture.create_from_image(img)
	_queue.pop_front()
	_wait = 0
	taken.emit()
