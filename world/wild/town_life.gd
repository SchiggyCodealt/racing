## town_life.gd (v8.3): the people of the stands, the pits, the pier and the fair (drawn by world/real/life_crowd.gd, dressed by
## life_folk.gd), and the flashes of the cameras on the big stands.
extends RefCounted

const Kit = preload("res://world/wild/town_kit.gd")
const Stands = preload("res://world/wild/town_stands.gd")
const Crowd = preload("res://world/real/life_crowd.gd")
const Folk = preload("res://world/wild/life_folk.gd")
const MOST := 19000


static func build(root: Node3D, site: Site, d: Dictionary, lights: Kit.Lights) -> int:
	var seats := Stands.seats(d)
	if seats.is_empty() and d.get("people", []).is_empty():
		return 0
	var f := Folk.new()
	f.crowd = Crowd.new(Folk.DIR)
	f.crowd.name = "crowd"
	f.site = site
	f.rng.seed = 311
	f.kit = Crowd.kit(Folk.DIR)
	for i in (f.kit.looks as Array).size():
		f.looks[f.kit.looks[i]] = i
	for i in (f.kit.clips as Array).size():
		f.clips[f.kit.clips[i]] = i
	f.set_name = "cool" if d.light == "night" or site.info.get("biome", "") in ["speedway", "farmland", "cliffs"] else "warm"
	var share := minf(0.86, float(MOST) / maxf(1.0, seats.size()))
	var c: Dictionary = f.clips
	var rest := [c.sit, c.sit, c.sit_lean, c.sit_lean, c.sit_folded, c.sit]
	var ups := [c.sit_clap, c.sit_clap, c.sit_cheer, c.sit_cheer, c.sit_wave, c.sit_film]
	var looks: Array = Folk.SETS[f.set_name]
	var n := 0
	for s in seats:
		if f.rng.randf() > share:
			continue
		var look: String = looks[f.rng.randi_range(0, looks.size() - 1)]
		var up: int = ups[f.rng.randi() % 6]
		var clip: int = rest[f.rng.randi() % 6]
		var phase := f.rng.randi_range(0, 31)
		if f.rng.randf() < 0.012:
			clip = c.sit_flag
			up = clip
			f.crowd.flag(s, f.looks[look], clip, up, phase, f.rng.randi() % 9, 1.0)
		f.crowd.add(s, f.looks[look], f.clothes(look, f.set_name), clip, up, phase, f.rng.randf())
		n += 1
	for p: Array in d.get("people", []):
		var act: String = p[4]
		f.person(Vector2(p[0], p[2]), float(p[3]), act, float(p[1]) - site.height(p[0], p[2]))
		n += 1
	f.crowd.done()
	root.add_child(f.crowd)
	if d.has("flashes"):
		for i in 260:
			var s: Transform3D = seats[f.rng.randi() % seats.size()]
			lights.add(s.origin + Vector3(0, 0.75, 0), 0.9, Color(0.85, 0.92, 1.0), 5.0, 2, f.rng.randf(), 0.0032)
	return n
