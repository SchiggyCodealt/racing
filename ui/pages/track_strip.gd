extends RefCounted
## track_strip.gd (v7.0.0): the strip of track photos the tracks page and the records share: every track with
## its number, the medal you hold there with the picked car, NEW on one you just opened, a padlock on one
## that is still shut (sim/unlocks.gd).

const COLUMNS := 12


## The strip on its dark band, at the bottom of page `page`: {band, strip}. Picking a track there picks it
## in the whole menu.
static func add_to(page: UiPage) -> Dictionary:
	var band := UiStyle.panel(UiStyle.box(Color(UiStyle.BG_0, 0.93), false, [UiStyle.EDGE, 12, UiStyle.EDGE, 12]))
	band.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(band, [0, 1, 1, 1], [0, 0, 0, 0])
	band.grow_vertical = Control.GROW_DIRECTION_BEGIN
	page.add_child(band)
	var strip := UiTiles.new()
	strip.columns = COLUMNS
	strip.make(UiData.track_count(), 52, 22, UiStyle.T_TINY)
	for i in strip.tiles.size():
		strip.tiles[i].photo = UiPhotos.track(UiData.track_id(i))
		strip.tiles[i].number = UiFormat.track_number(i)
		strip.tiles[i].title = UiData.track_info(i).name
	strip.picked.connect(func(i: int) -> void:
		page.set_at(strip, false)
		page.menu.select(i))
	band.add_child(strip)
	return {"band": band, "strip": strip}


static func fill(strip: UiTiles, at: int, car: String) -> void:
	strip.at = at
	for k in strip.tiles.size():
		var id := UiData.track_id(k)
		var tile := strip.tiles[k]
		var r: Variant = UiData.record(id, car)
		tile.locked = not UiData.track_open(k)
		tile.medal = UiData.medal_for(UiData.medal_times(id, car), r.time if r != null else null)
		tile.tag = "NEW" if UiData.is_new_track(id) else ""
		tile.tooltip_text = ""
		if tile.locked:
			var l := UiData.track_lock(k)
			tile.tooltip_text = "Win %s or better on %s to open it" % [String(l.medal), String(l.name)]
