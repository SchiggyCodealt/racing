extends RefCounted
## test_air.gd (v8.2): the air of the off-road tracks (world/real/air.gd): haze in the sky's colours, weather, the veil by quality, the night;
## the shade under the cars; what the wheels throw up on each surface (world/car_effects.gd).

const Themes = preload("res://world/themes.gd")
const Air = preload("res://world/real/air.gd")

const PLACES := {"hairpin-valley": "crisp", "ramp-rally": "haze", "mountain-pass": "cloud_banks", "canyon-run": "clear", "forest-rally": "morning_mist",
	"northern-lights": "clear", "summit-rush": "showers", "pine-ridge": "fair", "dune-sea": "blowing_sand", "frozen-lake": "light_snow", "monsoon-trail": "rain",
	"rookie-oval": "fair", "grand-marathon": "clear", "banked-speedway": "clear", "technical-trial": "clear", "coastal-gp": "clear", "night-highway": "clear",
	"lighthouse-bay": "fair", "seaside-stunts": "fair", "silverstone": "fair", "spielberg": "crisp", "le-mans": "clear"}
## (v8.3) where the lamps are on
const LIGHT := {"speedway": "dusk", "bay": "dusk", "sarthe": "dusk", "city": "night"}


func run(t) -> bool:
	_haze(t)
	_weathers(t)
	_places(t)
	_evening(t)
	_shade(t)
	_loose(t)
	return true


func _lum(c: Vector3) -> float:
	return c.dot(Vector3(0.2126, 0.7152, 0.0722))


func _haze(t) -> void:
	t.section("haze")
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Air.HAZE))
	var ok := true
	var n := 0
	for nm: String in Themes.NAMES:
		var th: Dictionary = Themes.THEMES[nm]
		if not th.has("real") or not (th["real"] as Dictionary).has("air"):
			continue
		n += 1
		var map: String = th["real"]["sky"]["map"]
		ok = ok and all.has(map) and (all[map][2] as Array).size() == int(all[map][0]) * int(all[map][1]) * 3 and ResourceLoader.exists("res://assets/real/sky/%s.hdr" % map)
	t.check(ok and n == 22, "%d places, each with its sky and the colours of its haze round the horizon (data/haze.json)" % n)
	t.check(not all.has("riviera") and not (Themes.THEMES["riviera"]["real"] as Dictionary).has("air"), "Monaco keeps its own haze, no veil")


func _weathers(t) -> void:
	t.section("weather")
	var ok := true
	for k: String in Air.ALIASES:
		ok = ok and Air.WEATHERS.has(Air.ALIASES[k])
	for k: String in Air.WEATHERS:
		var w: Dictionary = Air.WEATHERS[k]
		for f: String in ["sun", "sky", "haze", "veil", "soft", "wet", "rain", "snow", "wind", "sat"]:
			ok = ok and w.has(f)
	t.check(ok, "every weather has all its numbers, every other name means one of them")
	t.check(Air.named("blowing sand", "clear") == "blowing_sand" and Air.named("nonsense", "clear") == "clear" and Air.named("sunny", "clear") == "fair", "names with spaces, other names, unknown ones")
	var falls := true
	for i in Themes.QUALITY_ORDER.size() - 1:
		var a: Dictionary = Themes.QUALITY[Themes.QUALITY_ORDER[i]]["real"]
		var b: Dictionary = Themes.QUALITY[Themes.QUALITY_ORDER[i + 1]]["real"]
		falls = falls and int(a["veil"]) >= int(b["veil"]) and float(a["fall"]) >= float(b["fall"])
	t.check(falls and int(Themes.QUALITY["low"]["real"]["veil"]) == 0, "the veil and what falls get less with the graphics level; no veil at low")


## Every one of the twenty-two tracks: its weather, its haze (never paler than the brighter half of the horizon), the veil by quality.
func _places(t) -> void:
	t.section("places")
	for tid: String in PLACES:
		var tr := Tracks.build(tid)
		var site := Site.of(tr)
		if site == null:
			t.check(false, "%s has land (data/sites/%s, tools/land/make.py)" % [tid, tid])
			continue
		var w := World.new()
		w.set_theme(tr.theme, site)
		w.set_quality("medium")
		var air: Air = w.air
		var ok: bool = air != null and air.weather == PLACES[tid]
		var row := Array(air._haze.slice(0, air._haze_w)).map(func(c: Vector3) -> float: return _lum(c * air._haze_tint))
		row.sort()
		var mid: float = row[row.size() / 2]
		ok = ok and _lum(air._haze_one) <= mid * 1.001 and _lum(air._haze_least) <= _lum(air._haze_one) * 1.001
		var veil := air._veil != null and air._veil.visible
		var with := w.env.fog_light_color
		w.set_quality("low")
		var without := not air._veil.visible and w.env.fog_light_color.get_luminance() >= with.get_luminance() - 1e-4
		w.set_quality("high")
		var names := air.get_children().map(func(c: Node) -> String: return String(c.name))
		var fall: String = {"rain": "Rain", "showers": "Rain", "light_snow": "Snow", "morning_mist": "Leaves"}.get(PLACES[tid], "")
		ok = ok and (fall == "" or names.has(fall)) and (tid != "northern-lights" or names.has("Aurora"))
		t.check(ok and veil and without, "%s: %s, haze %.2f of a horizon of %.2f..%.2f, veil from medium up%s" % [tid, air.weather, _lum(air._haze_one), row[0], row[-1], ", " + fall.to_lower() if fall != "" else ""])
		w.free()


## (v8.3) Dusk and night: lamps, windows and headlights are on where the theme says so, and only there; the sun sets over the sea.
func _evening(t) -> void:
	t.section("dusk and night")
	var ok := true
	for tid: String in PLACES:
		var nm := Tracks.build(tid).theme
		var th: Dictionary = Themes.THEMES[nm]
		var walled: bool = not (th["real"] as Dictionary).has("night") or nm == "city"
		ok = ok and Themes.light_of(nm) == LIGHT.get(nm, "day")
		if LIGHT.has(nm):
			ok = ok and bool(th["lamps"]) and float(th["headlights"]) > 0.0
		elif walled:
			ok = ok and not bool(th["lamps"])
	t.check(ok and Themes.light_of("nope") == "day", "windows, lamps and headlights at dusk (speedway, bay, sarthe) and at night (city), by day nowhere")
	var site := Site.of(Tracks.build("coastal-gp"))
	var out := Vector2.ZERO
	for b: Dictionary in site.info.water:
		if b.kind == "sea":
			out = Vector2(b.out[0], b.out[1])
	var sun: Vector3 = Themes.sun_direction(Themes.THEMES["bay"]["real"])
	t.check(out.dot(Vector2(sun.x, sun.z).normalized()) > 0.9, "the harbour town's sun sets over the sea")
	var w := World.new()
	w.set_theme("cliffs", Site.of(Tracks.build("lighthouse-bay")))
	var own: float = w.air._shade
	w.set_weather("crisp")
	t.check(own > 0.4 and w.air._shade < 0.2, "a place's own cloud shadows (%.2f) hold in its usual weather only" % own)
	w.free()


func _shade(t) -> void:
	t.section("the shade under the cars")
	var ok := true
	var least := 1.0
	for id: String in Cars.ids():
		var car := CarModel.new(id)
		var d: Decal = car.get_node("ContactShadow")
		var img := d.texture_albedo.get_image()
		var w := img.get_width()
		var h := img.get_height()
		var mid := img.get_pixel(w / 2, h / 2).a
		least = minf(least, mid)
		var hw := 0.0
		for q: Dictionary in car.wheels:
			hw = maxf(hw, absf((q["c"] as Vector3).x))
			# (where a tyre stands)
			var p := Vector2((q["c"] as Vector3).x / d.size.x + 0.5, ((q["c"] as Vector3).z - d.position.z) / d.size.z + 0.5)
			ok = ok and img.get_pixel(clampi(int(p.x * w), 0, w - 1), clampi(int(p.y * h), 0, h - 1)).a > 0.9
		ok = ok and mid > 0.8 and img.get_pixel(0, h / 2).a < 0.06 and img.get_pixel(w / 2, 0).a < 0.06 and d.size.x > hw * 2.0 + 0.6 and d.cull_mask & CarModel.CAR_LAYER == 0
		car.free()
	t.check(ok, "every car: dark under its floor (%.2f at least), darker where the tyres stand, soft towards the rim" % least)


func _loose(t) -> void:
	t.section("what the wheels throw up")
	var ok := true
	for k: String in CarEffects.LOOSE:
		var d: Dictionary = CarEffects.LOOSE[k]
		for f: String in ["dust", "dense", "life", "size", "fall", "up", "take", "drag", "lumps", "lump", "wet", "bounce"]:
			ok = ok and d.has(f)
		ok = ok and d["life"][0] < d["life"][1] and d["size"][0] < d["size"][1]
	t.check(ok, "every surface's entry is complete")
	var missing := PackedStringArray()
	for tid: String in PLACES:
		var tr := Tracks.build(tid)
		var col: Dictionary = (Themes.get_theme(tr.theme)["real"] as Dictionary).get("loose", {})
		for sid: String in tr.surfaces_used():
			if Surfaces.throw_of(Surfaces.index_of(sid)) != "" and not (CarEffects.LOOSE.has(sid) and col.has(sid)):
				missing.append(tid + ": " + sid)
		if not CarEffects.LOOSE.has(String(col.get("off", ""))) or not col.has(String(col.get("off", ""))):
			missing.append(tid + ": beside asphalt")
	t.check(missing.is_empty(), "each place has a colour for every loose surface it has and for what lies beside its asphalt %s" % ", ".join(missing))
	var s := CarEffects.Spray.new("dust", Color(0.6, 0.5, 0.4), 20)
	for k in 30:
		s.emit(0, 0, 0, 0, 30, 1.0, CarEffects.LOOSE["sand"])
	var full := s.alive
	for k in 30:
		s.update(0.1)
	t.check(full == 20 and s.alive == 0 and not s.node.visible, "a pool never holds more than it has (20 of 30) and is off again when the last cloud has gone")
	s.node.free()
