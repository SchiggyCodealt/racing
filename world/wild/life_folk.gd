## life_folk.gd (v8.2): who the people of a wild track are, what they wear and what they do.
## ------------------------------------------------------------------
##   Folk.fill(crowd, site, places) -> {how many of each kind}
## Where they stand comes from places.json (people [x, z, yaw, act, height above the ground]; none nearer than 12 m to the road's
## edge); the village's paths get people who walk to and fro. The place says what they wear: SETS.
extends RefCounted

const Crowd = preload("res://world/real/life_crowd.gd")
const DIR := "res://assets/real/models/wild/people/"
const VillageLook = preload("res://world/wild/village.gd")
## Looks of kit.json for the weather, the first ones more often.
const SETS := {
	"cold": ["c_parka", "c_pom", "c_wool", "c_long", "c_hood", "c_parka", "c_pom", "c_fhood", "c_old", "c_child"],
	"cool": ["j_man", "j_woman", "j_cap", "m_shirt", "j_man", "j_woman", "f_bob", "m_jeans", "f_tail"],
	"warm": ["m_cap", "m_jeans", "f_tail", "m_shirt", "f_bun", "m_belly", "m_asian", "f_bob", "m_panama", "child"],
	"sand": ["r_thobe", "r_turban", "r_veil", "r_elder", "r_thobe", "r_turban", "r_veil2", "m_panama", "f_tail", "m_jeans"],
	"beach": ["m_tank", "f_tank", "f_dress", "m_panama", "child", "m_cap", "f_tail", "m_belly", "f_tank", "m_shirt"],
	"rain": ["p_cape", "p_cap", "p_fcape", "p_cape", "p_fcape", "p_child", "m_asian", "f_tail", "p_straw"],
}
const WEATHER := {"alpine": "cool", "pass": "cool", "highland": "cool", "autumn": "cool", "arctic": "cold", "frozen": "cold", "dunes": "sand", "jungle": "rain",
	"cliffs": "cool", "city": "cool", "beach": "beach"}
const TEAMS := [48, 50, 51, 53, 55, 57]
## Rows of colours.png a jacket, a raincoat, a robe is made of.
const JACKETS := [17, 18, 20, 21, 22, 12, 13, 14, 11, 7, 9, 25, 26, 29, 33, 35, 42, 44, 45, 38]
const OILSKINS := [22, 23, 17, 13, 29, 25, 21, 33, 14, 26]
const ROBES := [0, 1, 3, 4, 6, 24, 40, 39, 16, 10, 38, 9]
const VEILS := [2, 3, 7, 8, 1, 12, 13]

var rng := RandomNumberGenerator.new()
var crowd: Crowd
var site: Site
var looks := {}
var clips := {}
var kit: Dictionary
var set_name := ""
var last := -1


static func fill(p_crowd: Crowd, p_site: Site, d: Dictionary, p_seed: int) -> Dictionary:
	var f := new()
	f.crowd = p_crowd
	f.site = p_site
	f.rng.seed = 40 + p_seed
	f.kit = Crowd.kit(DIR)
	for i in (f.kit.looks as Array).size():
		f.looks[f.kit.looks[i]] = i
	for i in (f.kit.clips as Array).size():
		f.clips[f.kit.clips[i]] = i
	f.set_name = WEATHER.get(p_site.info.get("biome", ""), "warm")
	var n := {}
	for q: Array in d.get("people", []):
		f.person(Vector2(q[0], q[1]), float(q[2]), q[3], float(q[4]))
		n[q[3]] = int(n.get(q[3], 0)) + 1
	n["walk"] = f._walkers(d)
	f._poles(d)
	return n


## Its place on the ground: x and z lean with it (life_people.gdshaderinc takes the lean out of the body again). yaw: 0 looks to +z.
func at(p: Vector2, yaw: float, up: float, size: float) -> Transform3D:
	var b := Basis(Vector3.UP, yaw + PI).scaled(Vector3.ONE * size)
	var gx := (site.height(p.x + 1.2, p.y) - site.height(p.x - 1.2, p.y)) / 2.4
	var gz := (site.height(p.x, p.y + 1.2) - site.height(p.x, p.y - 1.2)) / 2.4
	b.x.y = b.x.x * gx + b.x.z * gz
	b.z.y = b.z.x * gx + b.z.z * gz
	return Transform3D(b, Vector3(p.x, site.height(p.x, p.y) + up, p.y))


func person(p: Vector2, yaw: float, act: String, up := 0.0) -> void:
	var s := set_name
	if s == "cool" and VillageLook.snow_at(site, Vector3(p.x, site.height(p.x, p.y), p.y)):
		s = "cold"
	var look := "marshal" if act == "marshal" else ("photo" if act == "photo" else ("mechanic" if act == "mech" else ""))
	if look == "marshal" and rng.randf() < 0.4 and s != "cold":
		look = "marshal_f"
	if s == "cold" and look in ["marshal", "photo"]:
		look = "c_" + look
	if act == "bathe":
		look = ["m_tank", "f_tank", "f_tank", "m_tank", "child", "f_dress"][rng.randi() % 6]
	if act == "work":
		look = {"beach": "m_panama", "rain": ["p_straw", "p_fstraw"][rng.randi() % 2], "sand": "r_turban", "cold": "c_old", "cool": "j_cap", "warm": "m_panama"}[s]
	if look == "":
		var l: Array = SETS[s]
		look = l[rng.randi_range(0, l.size() - 1)]
		if looks[look] == last:
			look = l[rng.randi_range(0, l.size() - 1)]
	var id: int = looks[look]
	last = id
	var clip: String = "stand"
	var up_clip: String = "stand_cheer"
	match act:
		"bathe":
			clip = ["stand", "stand_hips", "stand_talk", "stand_folded"][rng.randi() % 4]
			up_clip = ["stand_cheer", clip, "stand_clap"][rng.randi() % 3]
		"fan", "stand", "roof":
			clip = ["stand", "stand", "stand_folded", "stand_hips", "stand", "stand_talk"][rng.randi() % 6]
			up_clip = ["stand_cheer", "stand_cheer", "stand_clap", "stand_clap", "stand_film", "stand_cheer"][rng.randi() % 6]
			if rng.randf() < 0.12:
				up_clip = clip
		"talk":
			clip = ["stand_talk", "stand_talk", "stand", "stand_hips", "stand_folded"][rng.randi() % 5]
			up_clip = ["stand_cheer", "stand_clap", clip, clip][rng.randi() % 4]
		"mech":
			clip = ["stand_talk", "stand_hips", "stand", "stand_work"][rng.randi() % 4]
			up_clip = clip
		"work":
			clip = "stand_work"
			up_clip = "stand_hips"
		"marshal":
			clip = ["stand_hips", "stand", "stand_folded"][rng.randi() % 3]
			up_clip = "stand_flag" if rng.randf() < 0.5 else clip
		"photo":
			clip = "stand_photo"
			up_clip = clip
		"sit":
			clip = ["sit_lean", "sit", "sit_folded"][rng.randi() % 3]
			up_clip = "sit_wave"
	var c := clothes(look, s)
	var x := at(p, yaw, up, rng.randf_range(0.96, 1.04))
	var phase := rng.randi_range(0, 31)
	if act == "fan" and rng.randf() < 0.03:
		crowd.flag(x, id, clips.stand_flag, clips.stand_flag, phase, [0, 1, 2, 3, 4, 5, 6, 7, 8][rng.randi() % 9], 1.0)
		crowd.add(x, id, c, clips.stand_flag, clips.stand_flag, phase, 0.0)
		return
	if act == "marshal" and up_clip == "stand_flag":
		crowd.flag(x, id, clips.stand_flag, clips.stand_flag, phase, 12 + rng.randi() % 3, 0.8)
		clip = "stand_flag"
	crowd.add(x, id, c, clips[clip], clips[up_clip], phase, 0.0 if act in ["marshal", "photo", "mech", "work"] else rng.randf())


## [top, bottom, hat, hair, skin, glasses]: rows of colours.png (tools/real/life/bake.py).
func clothes(look: String, s: String) -> Array:
	var kind := look.substr(0, 2)
	var top := rng.randi_range(0, 47)
	var bottom := rng.randi_range(0, 15)
	var hat := rng.randi_range(0, 14)
	var skin := mini(rng.randi_range(0, 4), rng.randi_range(0, 4))
	if s == "sand" or kind == "r_":
		skin = rng.randi_range(3, 6)
	elif s == "rain" or "asian" in look:
		skin = rng.randi_range(2, 5)
	elif s == "cold":
		skin = mini(rng.randi_range(0, 2), rng.randi_range(0, 4))
	var hair := rng.randi_range(0, 2) if skin >= 3 else rng.randi_range(0, 11)
	if look in ["m_panama", "f_bob", "m_belly", "c_old", "r_elder"] and rng.randf() < 0.6:
		hair = rng.randi_range(12, 14)
	match kind:
		"c_":
			top = JACKETS[rng.randi() % JACKETS.size()]
			bottom = [0, 3, 7, 8, 9, 10, 0, 19][rng.randi() % 8]
		"j_":
			top = JACKETS[rng.randi() % JACKETS.size()]
			bottom = rng.randi_range(0, 13)
		"p_":
			top = OILSKINS[rng.randi() % OILSKINS.size()]
			bottom = [0, 3, 7, 8, 18, 19, 20][rng.randi() % 7]
		"r_":
			top = ROBES[rng.randi() % ROBES.size()]
			bottom = [20, 8, 3, 19, 21][rng.randi() % 5]
			hat = [0, 1, 7, 8, 4, 2, 10][rng.randi() % 7]
			if "veil" in look:
				top = [8, 10, 11, 36, 38, 33, 28, 20][rng.randi() % 8]
				hat = [0, 7, 8, 2, 3, 12, 13][rng.randi() % 7]
	if look in ["p_straw", "p_fstraw"]:
		top = [10, 13, 26, 38, 41, 3][rng.randi() % 6]
		hat = 7 + rng.randi() % 2
	if "panama" in look:
		hat = [0, 7, 8, 7, 1, 13][rng.randi() % 6]
	if "marshal" in look:
		top = 48 + rng.randi() % 2
		bottom = 24 if rng.randf() < 0.6 else 27
		hat = [0, 9, 4][rng.randi() % 3]
	elif look == "mechanic":
		top = TEAMS[rng.randi() % TEAMS.size()]
		bottom = {48: 24, 50: 25, 51: 26, 53: 28, 55: 31, 57: 27}[top]
	elif look in ["photo", "c_photo"]:
		top = [7, 8, 9, 38, 10][rng.randi() % 5]
	return [top, bottom, hat, hair, skin, 1 if rng.randf() < (0.4 if s in ["warm", "sand", "beach"] else 0.12) else 0]


## People who walk to and fro on the ways of the village: where 12 m of it are straight, even and away from the road.
func _walkers(d: Dictionary) -> int:
	var n := 0
	var taken := []
	var off := 12.5 if site.track.open_edges else 2.4        # (v8.3) behind a wall they stroll nearer to the road
	var most := 26 if site.track.open_edges else 70
	for path: Array in d.get("paths", []):
		var pts: Array = path[2]
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			var long := a.distance_to(b)
			var k := 0.0
			while k + Crowd.WAY <= long and n < most:
				var v := (b - a) / long
				var side := Vector2(-v.y, v.x) * float(path[1]) * rng.randf_range(-0.3, 0.3)
				var p := a + v * (k + rng.randf_range(0.0, 1.0)) + side
				k += rng.randf_range(16.0, 34.0)
				var e := p + v * Crowd.WAY
				if site.near(p.x, p.y).d < off or site.near(e.x, e.y).d < off or taken.any(func(o: Vector2) -> bool: return o.distance_to(p) < 9.0):
					continue
				var h0 := site.height(p.x, p.y)
				var h1 := site.height(e.x, e.y)
				var even := true
				for f in 5:
					var m := p.lerp(e, (f + 1) / 6.0)
					if absf(site.height(m.x, m.y) - lerpf(h0, h1, (f + 1) / 6.0)) > 0.09:
						even = false
				if not even:
					continue
				taken.append(p)
				_walker(p, v, (h1 - h0) / Crowd.WAY)
				n += 1
				if rng.randf() < 0.45:      # two together
					_walker(p + Vector2(-v.y, v.x) * 0.75 + v * 0.2, v, (h1 - h0) / Crowd.WAY)
					n += 1
	return n


func _walker(p: Vector2, v: Vector2, rise: float) -> void:
	var s := set_name
	if s == "cool" and VillageLook.snow_at(site, Vector3(p.x, site.height(p.x, p.y), p.y)):
		s = "cold"
	var l: Array = SETS[s]
	var look: String = l[rng.randi_range(0, l.size() - 1)]
	var x := at(p, atan2(v.x, v.y), 0.0, 1.0)
	x.basis.z.y = -rise
	crowd.add(x, looks[look], clothes(look, s), clips.stand_walk, clips.stand_walk, rng.randi_range(0, 31), 0.0)


func _poles(d: Dictionary) -> void:
	var k := 0
	for q: Array in d.get("poles", []):
		crowd.pole(Vector3(q[0], site.height(q[0], q[1]), q[1]), float(q[2]), float(q[3]), [0, 1, 2, 3, 10, 4, 5, 6, 13, 9][k % 10])
		k += 1
