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
		strip.tiles[k].buyable = true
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


## The ends of the bars: [the weakest stock car or a little under it, the best one with everything bought].
const SPEED := [200.0, 440.0]   # km/h
const ACCEL := [13.5, 2.8]      # s to 200 km/h (by its ratio, so every level shows)
const GRIP := [1.3, 3.15]       # g, slow and fast corners together
const BRAKES := [36.0, 17.0]    # m from 100 km/h to a stop
const DRIFT := [0.0, 1.8]       # s a slide holds
const NITRO := [0.0, 2500.0]    # J/kg of push in a full tank


## The six bars of a car, `levels` its upgrades, `to` what they'd be next (or the same).
static func bars(car: String, levels: PackedInt32Array, to: PackedInt32Array) -> Array:
	var a := _shares(car, levels)
	var b := _shares(car, to)
	var st := Upgrades.stats(car, to)
	return [
		{"name": "Speed", "v": a[0], "to": b[0], "text": "%d km/h" % roundi(float(st.top)), "tip": "Top speed"},
		{"name": "Accel", "v": a[1], "to": b[1], "text": "%.1f s" % float(st.accel200), "tip": "From standing to 200 km/h"},
		{"name": "Grip", "v": a[2], "to": b[2], "text": "%.2f g" % _grip(st), "tip": "How hard it corners on asphalt, slow and fast corners together"},
		{"name": "Brakes", "v": a[3], "to": b[3], "text": "%.1f m" % float(st.brake100), "tip": "From 100 km/h to a stop"},
		{"name": "Drift", "v": a[4], "to": b[4], "text": "%.1f s" % float(st.drift), "tip": "How long it holds a slide"},
		{"name": "Nitro", "v": a[5], "to": b[5], "text": "%.1f s" % float(st.tankTime), "tip": "How long a full tank lasts; the bar is all the push in it"},
	]


static func _grip(st: Dictionary) -> float:
	return (float(st.grip) + float(st.gripFast)) * 0.5


static func _shares(car: String, levels: PackedInt32Array) -> Array:
	var st := Upgrades.stats(car, levels)
	var sp := Upgrades.spec(car, levels)
	return [_share(float(st.top), SPEED), clampf(log(ACCEL[0] / float(st.accel200)) / log(ACCEL[0] / ACCEL[1]), 0.04, 1.0),
		_share(_grip(st), GRIP), _share(float(st.brake100), BRAKES), _share(float(st.drift), DRIFT),
		_share(sp.nitro_power * sp.nitro_time / sp.mass, NITRO)]


static func _share(v: float, ends: Array) -> float:
	return clampf((v - ends[0]) / (ends[1] - ends[0]), 0.04, 1.0)
