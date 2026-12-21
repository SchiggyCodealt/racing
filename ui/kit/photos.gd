class_name UiPhotos
extends RefCounted
## photos.gd (v7.0.0): the pictures of the tracks, the cars and the kinds of race (assets/photos, taken in
## the game's own world by tools/photos.gd). UiPhotos.track("monaco"), .car("racer"), .event("duel").

const DIR := "res://assets/photos/"

static var _kept := {}


static func track(id: String) -> Texture2D:
	return _pic(id)


static func car(id: String) -> Texture2D:
	return _pic("car-" + id)


static func event(kind: String) -> Texture2D:
	return _pic("event-" + kind)


static func _pic(name: String) -> Texture2D:
	if not _kept.has(name):
		var p := DIR + name + ".jpg"
		_kept[name] = load(p) if ResourceLoader.exists(p) else null
	return _kept[name]


## Draw picture `t` over all of `r` (cut to its shape, the middle kept), tinted `tint`.
static func cover(ci: CanvasItem, t: Texture2D, r: Rect2, tint: Color = Color.WHITE) -> void:
	if t == null:
		ci.draw_rect(r, UiStyle.BG_3 * tint)
		return
	var s := t.get_size()
	var k := minf(s.x / r.size.x, s.y / r.size.y)
	var part := r.size * k
	ci.draw_texture_rect_region(t, r, Rect2((s - part) * 0.5, part), tint)
