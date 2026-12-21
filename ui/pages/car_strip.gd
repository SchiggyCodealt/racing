extends RefCounted
## car_strip.gd (v7.0.0): the strip of cars the car page, the garage and the AI lab share: a photo of every
## car, its name, its price while it isn't yours; with a track, your best time and medal there with it.

const CARS_H := 72.0


## The strip on its dark band, at the bottom of page `page`: {band, strip}.
static func add_to(page: UiPage) -> Dictionary:
	var band := UiStyle.panel(UiStyle.box(Color(UiStyle.BG_0, 0.93), false, [UiStyle.EDGE, 12, UiStyle.EDGE, 12]))
	band.mouse_filter = Control.MOUSE_FILTER_STOP
	UiStyle.place(band, [0, 1, 1, 1], [0, 0, 0, 0])
	band.grow_vertical = Control.GROW_DIRECTION_BEGIN
	page.add_child(band)
	var strip := UiTiles.new()
	var ids := UiData.car_ids()
	strip.columns = ids.size()
	strip.make(ids.size(), CARS_H, 26, 16)
	for k in ids.size():
		strip.tiles[k].title = UiData.car_info(ids[k]).name
	band.add_child(strip)
	return {"band": band, "strip": strip}


## Show the cars as they are now; `track` ("" none): your best time there with each.
static func fill(strip: UiTiles, track: String = "") -> void:
	var ids := UiData.car_ids()
	var have := UiData.money()
	strip.at = ids.find(UiData.picked_car())
	for k in ids.size():
		var id: String = ids[k]
		var t := strip.tiles[k]
		var own := UiData.owns_car(id)
		t.photo = CarPhotos.of(id)
		t.locked = not own
		t.medal = ""
		t.side = ""
		if not own:
			var p := UiData.car_price(id)
			t.side = UiFormat.money(p)
			t.side_color = UiStyle.GOOD if have >= p else UiStyle.TEXT_3
		elif track != "":
			var r: Variant = UiData.record(track, id)
			if r != null:
				t.side = RacePage.short_time(float(r.time))
				t.side_color = UiStyle.TEXT_2
				t.medal = UiData.medal_for(UiData.medal_times(track, id), r.time)
		t.tooltip_text = String(UiData.car_info(id).description)


## The five bars of a car, `levels` its upgrades, `to` what they'd be next (or the same).
static func bars(car: String, levels: PackedInt32Array, to: PackedInt32Array) -> Array:
	var a := Upgrades.bars(car, levels)
	var b := Upgrades.bars(car, to)
	var st := Upgrades.stats(car, to)
	return [
		{"name": "Speed", "v": a.speed, "to": b.speed, "text": "%d km/h" % roundi(float(st.top))},
		{"name": "Accel", "v": a.acceleration, "to": b.acceleration, "text": "%.1f s" % float(st.accel200)},
		{"name": "Grip", "v": a.grip, "to": b.grip, "text": "%.2f g" % float(st.grip)},
		{"name": "Drift", "v": a.drift, "to": b.drift, "text": "%.1f s" % float(st.drift)},
		{"name": "Nitro", "v": a.nitro, "to": b.nitro, "text": "%.1f s" % float(st.tankTime)},
	]
