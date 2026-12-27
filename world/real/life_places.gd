## life_places.gd (v8.0): where the people around a real track are, what they wear and what they do.
## ------------------------------------------------------------------
##   Places.fill(crowd, site, c) -> {seats, ...}: how many of each kind
extends RefCounted

const Crowd = preload("res://world/real/life_crowd.gd")
const Trackside = preload("res://world/real/trackside.gd")
## Rows of colours.png: which tops are how frequent (a warm day at the sea: much white, some navy, some of everything)
const WHITES := 7
const DARKS := [7, 14]
const TOPS := 48
const FANS := [17, 21, 13, 23, 7, 29]  # some blocks have friends in the same colour: red, orange, blue, yellow, black, green
const FULL := 0.88

var rng := RandomNumberGenerator.new()
var crowd: Crowd
var looks: Array
var clips := {}
var hats: Array
var sex: Array


static func fill(p_crowd: Crowd, site: Site, c: RefCounted) -> Dictionary:
	var p := new()
	p.crowd = p_crowd
	p.rng.seed = 60 + int(c.seed)
	var k := Crowd.kit()
	p.looks = k.looks
	p.hats = k.hats
	p.sex = k.sex
	for i in (k.clips as Array).size():
		p.clips[k.clips[i]] = i
	return {"seats": p._seats(site)}


## What a person of a look wears: [top, bottom, hat, hair, skin, glasses]. fan >= 0: that colour on top.
func clothes(look: int, fan := -1) -> Array:
	var r := rng.randf()
	var top := rng.randi_range(0, WHITES - 1) if r < 0.34 else rng.randi_range(DARKS[0], DARKS[1]) if r < 0.52 else rng.randi_range(0, TOPS - 1)
	if fan >= 0:
		top = fan + rng.randi_range(0, 1)
	var dark: bool = looks[look] in ["m_back", "m_tank", "f_curls"]
	var skin := rng.randi_range(5, 7) if dark else mini(rng.randi_range(0, 4), rng.randi_range(0, 5))
	var hair := rng.randi_range(0, 2) if skin >= 4 or looks[look] in ["m_asian", "f_asian"] else rng.randi_range(0, 11)
	if looks[look] in ["m_panama", "f_bob", "m_belly"] and rng.randf() < 0.6:
		hair = rng.randi_range(12, 14)
	var hat := rng.randi_range(0, 13)
	if hats[look] in ["panama", "sunhat"]:
		hat = [0, 7, 8, 7, 1, 13][rng.randi_range(0, 5)]
	elif fan >= 0 and rng.randf() < 0.7:
		hat = {17: 4, 21: 9, 13: 5, 23: 10, 7: 2, 29: 6}.get(fan, 0)
	return [top, rng.randi_range(0, 23), hat, hair, skin, 1 if rng.randf() < 0.45 else 0]


## The stands: nearly full, nobody next to somebody of the same look or colour, groups of fans, a few empty corners.
func _seats(site: Site) -> int:
	var seats := Trackside.seats(site)
	var empty := FastNoiseLite.new()
	empty.seed = 5
	empty.frequency = 0.11
	var rest := [clips.sit, clips.sit, clips.sit, clips.sit_lean, clips.sit_lean, clips.sit_folded, clips.sit_folded, clips.sit]
	var ups := [clips.sit_clap, clips.sit_clap, clips.sit_cheer, clips.sit_cheer, clips.sit_wave, clips.sit_film]
	var n := 0
	var last := [-1, -1]
	var row_before := {}
	var fan := -1
	for i in seats.size():
		var s := seats[i]
		if i % 60 == 0:
			fan = FANS[rng.randi_range(0, FANS.size() - 1)] if rng.randf() < 0.22 else -1
		var p := s.origin
		if rng.randf() > FULL + 0.32 * empty.get_noise_2d(p.x * 1.6, p.z * 1.6 + p.y * 3.0):
			last = [-1, -1]
			continue
		var key := Vector2i(roundi((p.x + s.basis.z.x * -0.8) * 2.0), roundi((p.z + s.basis.z.z * -0.8) * 2.0))
		var front: Array = row_before.get(key, [-1, -1])
		var look := rng.randi_range(0, 15)
		for t in 4:
			if look != last[0] and look != front[0]:
				break
			look = rng.randi_range(0, 15)
		var d := clothes(look, fan if rng.randf() < 0.6 else -1)
		for t in 4:
			if fan >= 0 or (d[0] != last[1] and d[0] != front[1]):
				break
			d = clothes(look)
		last = [look, d[0]]
		row_before[Vector2i(roundi(p.x * 2.0), roundi(p.z * 2.0))] = last
		var size := rng.randf_range(0.955, 1.035)
		var b := s.basis.rotated(Vector3.UP, rng.randf_range(-0.16, 0.16)).scaled(Vector3.ONE * size)
		p += s.basis * Vector3(rng.randf_range(-0.03, 0.03), 0.0, rng.randf_range(-0.05, 0.03))
		var clip: int = rest[rng.randi_range(0, 7)]
		var up: int = ups[rng.randi_range(0, 5)]
		if rng.randf() < 0.05:
			clip = clips.sit_film
		if rng.randf() < 0.18:
			up = clip
		crowd.add(Transform3D(b, p), look, d, clip, up, rng.randi_range(0, 31), rng.randf())
		n += 1
	return n
