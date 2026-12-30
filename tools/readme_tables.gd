extends SceneTree
## readme_tables.gd (v8.2): writes the README's two tables that follow from the data: the author times (data/medals.json)
## and the tracks (data/tracks.json, as built), between <!-- times --> / <!-- tracks --> and <!-- end -->; and in the table of
## the surfaces where each is found (the last cell).
##   godot --headless --path . --script res://tools/readme_tables.gd

## The place each track lies in, for people (themes are names for the code).
const PLACES := {
	"alpine": "a high valley in the Alps, the first snow", "desert": "red desert under mesas", "pass": "a mountain pass",
	"canyon": "a gorge of banded red rock", "autumn": "beech and maple woods in autumn", "arctic": "Lapland, night, northern lights",
	"highland": "glens, heather, a snowy top", "pinewood": "pine woods between lakes", "dunes": "a sea of dunes, an oasis",
	"frozen": "a frozen lake and its shore", "jungle": "jungle hills in the rains", "riviera": "Monaco", "parkland": "English fields",
	"styria": "Styrian hills", "sarthe": "woods and farmland, evening", "farmland": "farmland, hedgerows", "vineyards": "wine country",
	"speedway": "a superspeedway at dusk", "quarry": "an old stone quarry", "bay": "a Mediterranean harbour town, sunset",
	"cliffs": "Atlantic cliffs", "beach": "a seaside resort", "city": "a big city at night", "meadow": "meadows", "dusk": "dusk",
	"night": "night", "seaside": "the seaside",
}


func _init() -> void:
	var cars: Array[String] = []
	cars.assign(Cars.ids())
	var times := "| Track | " + " | ".join(cars.map(func(c: String) -> String: return String(Cars.get_car(c).name))) + " |\n" + "| --- ".repeat(cars.size() + 1) + "|\n"
	var rows := "| # | Track | Type | Length | Lowest to highest | Place | Road | Difficulty | What it asks of you |\n" + "| --- ".repeat(9) + "|\n"
	var where := {}   # surface -> [[share, track], ...]
	var n := 0
	for def: Dictionary in Tracks.defs():
		n += 1
		var id: String = def.id
		var t := Tracks.build(id)
		times += "| %s | %s |\n" % [def.name, " | ".join(cars.map(func(c: String) -> String: return _time(Medals.medal_times(t, c).author)))]
		var share := {}
		if t.has_surfaces():
			for i in t.count:
				var s := Surfaces.id(t.surface[i])
				share[s] = int(share.get(s, 0)) + 1
		var kinds: Array = share.keys()
		kinds.sort_custom(func(a: String, b: String) -> bool: return share[a] > share[b])
		var road := ", ".join(kinds.map(func(s: String) -> String: return "%s %d %%" % [{"snow": "packed snow"}.get(s, s), roundi(100.0 * share[s] / t.count)])) if kinds.size() > 1 else "asphalt"
		for s: String in kinds:
			if kinds.size() > 1 and s != "asphalt":
				(where.get_or_add(s, []) as Array).append([roundi(100.0 * share[s] / t.count), String(def.name)])
		var low := INF
		var high := -INF
		for y in t.py:
			low = minf(low, y)
			high = maxf(high, y)
		var km := TrackBuilder.race_length(t, 1) / 1000.0
		rows += "| %d | %s | %s | %.2f km%s | %d m | %s | %s | %s | %s |\n" % [n, def.name, "Sprint" if not t.closed else "%d lap%s" % [t.laps, "" if t.laps == 1 else "s"], km,
			"/lap" if t.closed else "", roundi(high - low), PLACES.get(String(def.theme), def.theme), road, "★".repeat(int(def.difficulty)), def.description]
	var text := FileAccess.get_file_as_string("res://README.md")
	for p: Array in [["times", times], ["tracks", rows]]:
		var a := text.find("<!-- %s -->" % p[0])
		var b := text.find("<!-- end -->", a)
		if a < 0 or b < 0:
			push_error("README.md: no <!-- %s --> ... <!-- end -->" % p[0])
			continue
		text = text.substr(0, a) + "<!-- %s -->\n\n%s\n" % p + text.substr(b)
	for s: String in where:
		var row := text.find("\n| %s" % {"snow": "Packed snow"}.get(s, s.capitalize()), text.find("| Surface | Grip |")) + 1
		var end := text.find("\n", row)
		var line := text.substr(row, end - row).trim_suffix(" |")
		(where[s] as Array).sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		line = line.substr(0, line.rfind(" | ")) + " | " + ", ".join((where[s] as Array).map(func(a: Array) -> String: return "%s (%d %%)" % [a[1], a[0]])) + " |"
		text = text.substr(0, row) + line + text.substr(end)
	var f := FileAccess.open("res://README.md", FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("README.md: %d tracks, %d cars" % [n, cars.size()])
	quit()


func _time(s: float) -> String:
	return "%d:%06.3f" % [int(s) / 60, fmod(s, 60.0)]
