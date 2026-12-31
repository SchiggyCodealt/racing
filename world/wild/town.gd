## town.gd (v8.3): the city, the harbour town, grandstands, pit buildings, the funfair (docs/3d-walled.md; area city).
## ------------------------------------------------------------------
## data/sites/<id>/town.json, made by tools/land/town.py; a track without that file gets nothing. Pieces:
##   town_kit.gd       faces, boxes, beams, tubes in one material (town_parts.gdshader), lattices, small lights
##   town_stands.gd    grandstands, pits, control tower, pylon, screens
##   town_city.gd      streets of houses (city.bin), towers, roads, railway, bridge, station, billboards, neon, cranes
##   town_harbour.gd   boats, jetties, breakwater, church, hotel, promenade, the pier
##   town_fair.gd      the rides; town_moves.gd turns them, and has the traffic and the trains
##   town_life.gd      the people on the stands and in the pits
##   town_built.gd     (v8.4) the real circuits' buildings, baked from their real outlines (built.bin)
## "light" (day | dusk | night) says whether windows, lamps and signs shine.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const Themes = preload("res://world/themes.gd")
const Kit = preload("res://world/wild/town_kit.gd")
const Stands = preload("res://world/wild/town_stands.gd")
const City = preload("res://world/wild/town_city.gd")
const Harbour = preload("res://world/wild/town_harbour.gd")
const Fair = preload("res://world/wild/town_fair.gd")
const Moves = preload("res://world/wild/town_moves.gd")
const Life = preload("res://world/wild/town_life.gd")
const Built = preload("res://world/wild/town_built.gd")


static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	if not FileAccess.file_exists(site.path("town.json")):
		return
	var root := RealTrack.root(node, "town")
	var d: Dictionary = site.json("town")
	var light := Themes.light_of(site.track.theme)
	root.set_meta("night", light == "night")
	var stats := {}
	var clock := func(what: String, t0: int) -> void: stats[what + "_ms"] = Time.get_ticks_msec() - t0
	var lights := Kit.Lights.new()
	var moves := Moves.new()
	moves.name = "moves"
	root.add_child(moves)
	var t := Time.get_ticks_msec()
	stats.merge(Stands.build(root, d, light))
	clock.call("stands", t)
	if FileAccess.file_exists(site.path("built.json")):
		t = Time.get_ticks_msec()
		stats.merge(Built.build(root, site, light))
		clock.call("built", t)
	t = Time.get_ticks_msec()
	stats.merge(City.houses(root, site, light))
	clock.call("houses", t)
	t = Time.get_ticks_msec()
	if not d.get("towers", []).is_empty():
		City.towers(root, d.towers, lights)
	City.ways(root, site, d, light, lights)
	clock.call("ways", t)
	t = Time.get_ticks_msec()
	var g := Kit.Geo.new()
	City.tower_tops(g)
	City.boards(g, d, site, lights)
	City.cranes(g, d, lights)
	if light == "night":
		City.neon(g, site, light)
	if d.has("church"):
		Harbour.church(g, d.church, lights)
	if d.has("hotel"):
		Harbour.hotel(g, d.hotel, lights)
	Harbour.jetties(g, d.get("jetties", []), float(d.get("level", 0.0)))
	if d.has("mole"):
		Harbour.mole(g, d.mole, lights)
	if not g.empty():
		root.add_child(g.node("things", light, light != "night"))
	if d.has("bridge"):
		City.bridge(root, d.bridge, 8.0, light, lights)
	if d.has("station"):
		City.station(root, d.station, 4.6, light, lights)
	Harbour.boats(root, d.get("boats", []), float(d.get("level", 0.0)))
	Harbour.promenade(root, d, light, lights)
	if d.has("pier"):
		Harbour.pier(root, d.pier, site, light, lights)
	if d.has("fair"):
		Fair.build(root, d.fair, light, lights, moves)
	clock.call("things", t)
	t = Time.get_ticks_msec()
	stats.traffic = moves.traffic(d, light)
	moves.parked(root, d, site)
	stats.crowd = Life.build(root, site, d, lights)
	if lights.count() > 0:
		root.add_child(lights.lights("lights"))
	clock.call("life", t)
	node.stats["town"] = stats


## Fewer people and small things on lower quality; "low" has no halos and its houses cast no shadows.
static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var root: Node3D = node.get_node("town")
	var level: Variant = Themes.QUALITY.find_key(q)
	var l := String(level) if level != null else "high"
	var share: float = q.get("scenery", 1.0)
	if root.has_node("crowd"):
		var crowd: Node3D = root.get_node("crowd")
		crowd.set_level(l)
		if bool(root.get_meta("night", false)):   # (the moon's shadows of thousands of people cost more than they show)
			for mi: MultiMeshInstance3D in crowd._live.mid:
				if mi != null:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for n in root.get_children():
		if n is GeometryInstance3D and (String(n.name).begins_with("many_") or String(n.name).begins_with("built_")):   # (v8.4)
			if n.has_meta("reach"):
				n.visibility_range_end = float(n.get_meta("reach")) * lerpf(0.45, 1.0, share)
		elif n is GeometryInstance3D and (String(n.name).begins_with("lamp_posts") or String(n.name).begins_with("prom_")):
			if not n.has_meta("reach"):
				n.set_meta("reach", n.visibility_range_end)
			n.visibility_range_end = float(n.get_meta("reach")) * lerpf(0.4, 1.0, share)
		elif String(n.name).begins_with("h") and n.has_node("walls"):
			for m: GeometryInstance3D in n.get_children():
				var p := City.CityKit.NAMES.find(m.name)
				if p >= 0:
					m.visibility_range_end = City.REACH[p] * lerpf(0.35, 1.0, share)
					m.visible = share > 0.5 or p != City.CityKit.LEAF
