class_name RecordsPage
extends UiPage
## records_page.gd (v7.0.0): your records on the picked track, by any car, from every race you drove
## yourself: the ten fastest laps and the ten fastest times through each of its three sectors
## (sim/top_lists.gd). Every place on a list paid career points when it was set. A row's tooltip has the
## car's upgrades, the day and the points.
## At the top the best lap your three best sectors would make together. The strip picks the track, the same
## one as on the tracks page.

const TrackStrip := preload("res://ui/pages/track_strip.gd")

var stamp: UiStamp
var name_l: Label
var ideal: UiTower
var towers: Array[UiTower] = []
var strip: UiTiles


func _init() -> void:
	super()
	name = "RecordsPage"
	tab = "records"
	var scrim := ColorRect.new()
	scrim.color = Color(UiStyle.BG_0, 0.72)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)
	stamp = UiStamp.make("", "", UiStyle.TEXT)
	UiStyle.place(stamp, [0, 0, 0, 0], [UiStyle.EDGE, 20, UiStyle.EDGE + 700, 50])
	add_child(stamp)
	name_l = UiStyle.label("", "display_bold", UiStyle.T_HEAD)
	UiStyle.place(name_l, [0, 0, 0, 0], [UiStyle.EDGE, 54, UiStyle.EDGE + 700, 98])
	add_child(name_l)
	ideal = UiTower.new()
	ideal.least_w = 285.0
	UiStyle.place(ideal, [1, 0, 1, 0], [-UiStyle.EDGE - 285, 24, -UiStyle.EDGE, 0])
	add_child(ideal)
	var row := UiStyle.hbox(16)
	UiStyle.place(row, [0, 0, 1, 0], [UiStyle.EDGE, 108, -UiStyle.EDGE, 0])
	add_child(row)
	for k in 1 + Sectors.COUNT:
		var t := UiTower.new()
		t.row_h = 29.0
		t.least_w = 10.0
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		towers.append(t)
	strip = TrackStrip.add_to(self).strip
	strip.chosen.connect(func(_i: int) -> void: go_on())
	add_stop(strip)
	at = strip


func refresh() -> void:
	var i: int = menu.selected_track
	var t := UiData.track_info(i)
	TrackStrip.fill(strip, i, UiData.picked_car())
	stamp.number = UiFormat.track_number(i)
	stamp.text = "Your records · %s" % TrackPage.kind_text(t)
	fit_title(name_l, String(t.name), UiStyle.T_HEAD, 700)
	var tops := UiData.top_lists(String(t.id))
	var lists: Array = [tops.laps]
	lists.append_array(tops.sectors)
	var sum := 0.0
	for k in towers.size():
		var list: Array = lists[k] if k < lists.size() else []
		towers[k].rows = list_rows("Fastest laps" if k == 0 and t.closed else ("Fastest runs" if k == 0 else "Sector %d" % k), list)
		if k > 0:
			sum = INF if list.is_empty() else sum + float(list[0].time)
	var has := is_finite(sum)
	var gain := float(tops.laps[0].time) - sum if has and not (tops.laps as Array).is_empty() else 0.0
	ideal.rows = [{"text": "Your best sectors together", "value": UiFormat.time(sum) if has else "—", "dim": not has,
		"tip": "The lap you would drive with your best time in all three sectors" + (": %.3f s faster than your best" % gain if gain > 0.0005 else "")}]


## A list's rows: a heading and ten places.
static func list_rows(head: String, list: Array) -> Array:
	var out: Array = [{"head": true, "text": head}]
	for p in TopLists.SIZE:
		if p >= list.size() or not (list[p] is Dictionary):
			out.append({"tag": str(p + 1), "quiet": true, "text": "", "value": "—", "dim": true, "tip": "%s place pays %d points" % [Field.place_name(p + 1), TopLists.points_for(p + 1)]})
			continue
		var e: Dictionary = list[p]
		var day := String(e.get("date", "")).left(10)
		out.append({"tag": str(p + 1), "quiet": p > 0, "text": String(UiData.car_info(String(e.car)).get("name", e.car)), "value": short(float(e.time)), "me": p == 0,
			"tip": "%s, %s%s\n%s place: %d points" % [String(UiData.car_info(String(e.car)).get("name", e.car)), Upgrades.text(Upgrades.clean(e.get("up"))),
				"\nSet on %s" % day if day != "" else "", Field.place_name(p + 1), TopLists.points_for(p + 1)]})
	return out


## "24.512" under a minute, else "1:04.512".
static func short(t: float) -> String:
	var s := UiFormat.time(t)
	return s.substr(2) if s.begins_with("0:") else s


## Beat them: the race page for this track.
func go_on() -> void:
	if UiData.track_open(menu.selected_track):
		menu.go_tab("race")
		menu.open_races()
	else:
		UiSound.play("ui_error")


func prompts() -> Array:
	return [{"keys": ["Enter"], "pad": ["PadA"], "text": "Race here"},
		{"keys": ["ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"], "pad": ["PadNav"], "text": "Pick a track"},
		{"keys": ["Escape"], "pad": ["PadB"], "text": "Back"}]


func note() -> String:
	var pts := PackedStringArray()
	for p in TopLists.SIZE:
		pts.append(str(TopLists.points_for(p + 1)))
	return "1st to 10th place pay %s points" % ", ".join(pts)
