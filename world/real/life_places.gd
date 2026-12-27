## life_places.gd (v8.0): where the people around a real track are, what they wear and what they do.
## ------------------------------------------------------------------
##   Places.fill(crowd, site, c) -> {seats, ...}: how many of each kind
## The pieces to stand on are asked for, not copied: the trackside's own functions put theirs into a Recorder, the city's into a
## Finder, the boats' decks are found on their meshes. data/sites/<id>/life.json only has what no rule can know:
##   fans [side, from, to (m), density 0..1] along the barriers;  groups [x, z, radius, people, look at the road 0/1];
##   solid: models of landmarks.json with things to walk round;  clear [x, z, radius]: no groups there;  sea {way: [[x, z], ...], kind, speed (m/s), boats}: courses of boats under way;  helicopter, gulls, pigeons [x, y, z, radius, n]
extends RefCounted

const Crowd = preload("res://world/real/life_crowd.gd")
const Trackside = preload("res://world/real/trackside.gd")
const Road = preload("res://world/real/road.gd")
const Kit = preload("res://world/real/kit.gd")
const CityKit = preload("res://world/real/city_kit.gd")
const Moving = preload("res://world/real/life_moving.gd")
const Walls = preload("res://world/real/city_walls.gd")
const DEEP := 0.9  # m the barrier takes
## Rows of colours.png: which tops are how frequent (a warm day at the sea: much white, some navy, some of everything)
const WHITES := 7
const DARKS := [7, 14]
const TOPS := 48
const FANS := [17, 21, 13, 23, 7, 29]  # some blocks have friends in the same colour: red, orange, blue, yellow, black, green
const FULL := 0.88

var rng := RandomNumberGenerator.new()
var site: Site
var life: Dictionary
var place: Trackside.Placer
var rec: Recorder
var crowd: Crowd
var looks: Array
var clips := {}
var hats: Array
var sex: Array


static func fill(p_crowd: Crowd, site: Site, c: RefCounted) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var p := new()
	p.crowd = p_crowd
	p.rng.seed = 60 + int(c.seed)
	var k := Crowd.kit()
	p.looks = k.looks
	p.hats = k.hats
	p.sex = k.sex
	for i in (k.clips as Array).size():
		p.clips[k.clips[i]] = i
	p.site = site
	p.life = site.json("life") if FileAccess.file_exists(site.path("life.json")) else {}
	p._look_for()
	var data := Road.site_data(site)
	p.place = Trackside.Placer.new(site, c, data)
	p.rec = Recorder.new(340.0)
	if data.has("pits"):
		var dummy := Node3D.new()
		Trackside._pits(dummy, p.rec, site, c, Road.line_data(site, c), data.pits)
		dummy.free()
	for q: Array in data.get("posts", []):
		Trackside._post(p.rec, p.place, q)
	Trackside._along(p.rec, p.place)
	p_crowd.lamps = p.rec.at.get("lamp", [])
	p._obstacles()
	p._poles()
	var n := {"ready": Time.get_ticks_msec() - t0}
	for what: String in ["seats", "pits", "posts", "photographers", "fences", "groups", "houses", "boats"]:
		var before := p_crowd.who.size()
		var t := Time.get_ticks_msec()
		p.call("_" + what)
		n[what] = [p_crowd.who.size() - before, Time.get_ticks_msec() - t]
	return n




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
func _seats() -> void:
	var seats := Trackside.seats(site)
	var empty := FastNoiseLite.new()
	empty.seed = 5
	empty.frequency = 0.11
	var rest := [clips.sit, clips.sit, clips.sit, clips.sit_lean, clips.sit_lean, clips.sit_folded, clips.sit_folded, clips.sit]
	var ups := [clips.sit_clap, clips.sit_clap, clips.sit_cheer, clips.sit_cheer, clips.sit_wave, clips.sit_film]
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
		if rng.randf() < 0.014:
			clip = clips.sit_flag
			up = clip
			crowd.flag(Transform3D(b, p), look, clip, up, i & 31, rng.randi_range(0, 8), 1.0)
			crowd.add(Transform3D(b, p), look, d, clip, up, i & 31, 0.0)
			continue
		crowd.add(Transform3D(b, p), look, d, clip, up, rng.randi_range(0, 31), rng.randf())


## Flags along the backs of the stands and on the pits' roof.
func _poles() -> void:
	var nations := [0, 1, 2, 3, 4, 5, 6, 0, 9, 7]
	var k := 0
	for s: Dictionary in Trackside.plan(site):
		if s.roof:
			continue
		for q: Array in Moving.poles_of(s):
			crowd.pole(q[0], 4.6, 1.75, nations[k % 10])
			k += 1
	var i := 0
	for x: Transform3D in rec.at.get("pit_bay", []):
		i += 1
		if i % 2:
			crowd.pole(x * Vector3(0.0, 10.7, 7.6), 5.2, 2.0, nations[k % 10])
			k += 1


# ---- the rest of the town --------------------------------------------------------------

## Notes where the trackside puts its pieces.
class Recorder:
	extends Kit.Batch

	var at := {}

	func add(piece: String, x: Transform3D, _tint := Color.WHITE, _battered := 0.5) -> void:
		at.get_or_add(piece, []).append(x)


## Goes through a house as the city does, but only notes its balconies and roof terraces.
class Finder:
	extends Walls

	var balconies := []  # [a place on its floor, outwards, length, depth]
	var terraces := []   # [ring, height of the floor]

	func _balcony(pts: PackedVector2Array, us: PackedFloat32Array, dirs: PackedVector2Array, x0: float, x1: float, y: float, _sh: float, _bw: float, deep: float,
			_open0: bool, _open1: bool, _last: bool, _nb: int) -> void:
		for j in dirs.size():
			var a := x0 if j == 0 else maxf(x0, us[j])
			var e := x1 if j == dirs.size() - 1 else minf(x1, us[j + 1])
			if e - a > 0.7 and deep > 0.75:
				var d := Vector3(dirs[j].x, 0, dirs[j].y)
				balconies.append([Vector3(pts[j].x, y, pts[j].y) + d * ((a + e) * 0.5 - us[j]), _out(dirs[j]), e - a, deep])

	func _parapet(ring: PackedVector2Array, top: float, h: float) -> void:
		if h > 0.75:
			terraces.append([ring, top])

	func _wall_quad(_a: Vector2, _e: Vector2, _na: Vector3, _ne: Vector3, _ua: float, _ub: float, _ya: float, _ye: float, _ha: float, _he: float, _top: float,
			_y0: float, _o: int, _style: float, _nb: int, _bw: float, _sh: float, _line0: float, _eave: float, _gk: float, _mg: float, _pattern: int) -> void:
		pass

	func _roof(_o: int, _w: int, _top: float) -> void:
		pass

	func _item(_k: int, _top: float, _o: int) -> void:
		pass

	func _eaves(_ring: PackedVector2Array, _top: float, _over: float) -> void:
		pass

	func _sweep(_ring: PackedVector2Array, _party: PackedByteArray, _y: float, _profile: PackedVector2Array, _tint: Color) -> void:
		pass


var _things := {}   # 1 m cells with something in them: trees, lamps, signs
var _solid := []    # what stands about, of the landmarks: cells of _find_solid()
var _blocks := {}   # 16 m cells -> houses and stands [Rect2, ring]


func _obstacles() -> void:
	for what: String in _finds:
		if what.begins_with("solid"):
			_solid.append(_found(what))
	for piece: String in ["lamp", "sign", "signal", "sign_board", "sign_street"]:
		for x: Transform3D in rec.at.get(piece, []):
			_things[Vector2i(floori(x.origin.x), floori(x.origin.z))] = true
	if FileAccess.file_exists(site.path("plants.json")):
		var t: Dictionary = site.json("plants")
		for list: String in ["trees", "fill"]:
			for it: Array in t.get(list, []):
				_things[Vector2i(floori(it[2]), floori(it[3]))] = true
	if FileAccess.file_exists(site.path("furniture.json")):
		for it: Array in site.json("furniture").items:
			_things[Vector2i(floori(it[1]), floori(it[2]))] = true
	for list: Array in [place.houses, place.taken]:
		for h: Array in list:
			var r: Rect2 = h[0]
			for i in range(floori(r.position.x / 16.0), floori(r.end.x / 16.0) + 1):
				for k in range(floori(r.position.y / 16.0), floori(r.end.y / 16.0) + 1):
					_blocks.get_or_add(Vector2i(i, k), []).append(h)


## May somebody stand here (not on the road, in a house, a stand, a post, a tree or the water)?
func _free(x: float, z: float) -> bool:
	if _things.has(Vector2i(floori(x), floori(z))):
		return false
	for d: Vector2 in [Vector2(-0.22, -0.22), Vector2(0.22, -0.22), Vector2(-0.22, 0.22), Vector2(0.22, 0.22)]:
		var k := Vector2i(floori((x + d.x) * 2.0), floori((z + d.y) * 2.0))
		for c: Dictionary in _solid:
			if c.has(k):
				return false
	var p := Vector2(x, z)
	for h: Array in _blocks.get(Vector2i(floori(x / 16.0), floori(z / 16.0)), []):
		if (h[0] as Rect2).has_point(p):
			for q: Vector2 in [Vector2.ZERO, Vector2(0.4, 0.0), Vector2(-0.4, 0.0), Vector2(0.0, 0.4), Vector2(0.0, -0.4)]:
				if Geometry2D.is_point_in_polygon(p + q, h[1]):
					return false
	return site.near(x, z, 25.0).d > DEEP + 0.25 and site.height(x, z) > 0.7


## Somebody at p (feet) looking along `to`; kind: "fan", or a look of the kit; what they do comes from the lists.
func _person(p: Vector3, to: Vector3, look: int, d: Array, rest: Array, ups: Array, turn := 0.35, r := -1.0) -> void:
	var z := -Vector3(to.x, 0.0, to.z).normalized()
	var b := Basis(Vector3.UP.cross(z), Vector3.UP, z).rotated(Vector3.UP, rng.randf_range(-turn, turn)).scaled(Vector3.ONE * rng.randf_range(0.955, 1.035))
	var clip: int = clips[rest[rng.randi_range(0, rest.size() - 1)]]
	var up: int = clips[ups[rng.randi_range(0, ups.size() - 1)]] if not ups.is_empty() else clip
	crowd.add(Transform3D(b, p), look, d, clip, up, rng.randi_range(0, 31), rng.randf() if r < 0.0 else r)


const REST := ["stand", "stand", "stand_folded", "stand_hips", "stand", "stand_film"]
const UPS := ["stand_clap", "stand_cheer", "stand_film", "stand", "stand_cheer", "stand_folded"]


func _fan(p: Vector3, to: Vector3, turn := 0.35, rest: Array = REST, ups: Array = UPS) -> void:
	var look := rng.randi_range(0, 15)
	if look == _last_look:
		look = (look + 5) % 16
	_last_look = look
	_person(p, to, look, clothes(look), rest, ups, turn)

var _last_look := -1


func _uniform(who: String, top: int, bottom: int, hat: int) -> Array:
	var d := clothes(looks.find(who))
	return [top, bottom, hat, d[3], d[4], d[5]]


## Up to three rows behind the barriers where there is pavement: life.json "fans", and here and there a few anywhere.
func _fences() -> void:
	var lap := place.lap
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.013
	var fans: Array = life.get("fans", [])
	for side: float in [1.0, -1.0]:
		var s := 0.0
		while s < lap:
			s += 0.62
			var want := 0.28 + 0.9 * noise.get_noise_2d(s, side * 90.0)
			for f: Array in fans:
				if float(f[0]) == side and s > float(f[1]) and s < float(f[2]):
					want = maxf(want, f[3]) if float(f[3]) > 0.0 else -1.0
			if want < 0.25 or place.bare(s) or place.c.near_gate(place.c.wrap(roundi(s / place.c.track.seg_len)), 2):
				continue
			var f := place.frame(s, side)
			for row in 3:
				if rng.randf() > want * [1.15, 0.85, 0.5][row]:
					continue
				var p := f * Vector3(rng.randf_range(-0.14, 0.14), 0.0, DEEP + 0.45 + row * 0.66 + rng.randf_range(-0.08, 0.10))
				if not _free(p.x, p.z):
					break
				var g := site.height(p.x, p.z)
				if absf(g - f.origin.y) > 1.3:
					break
				_fan(Vector3(p.x, g, p.z), -f.basis.z)


## People about town: squares, terraces, by the harbour.
func _groups() -> void:
	for g: Array in life.get("groups", []):
		for i in int(g[3]):
			var a := rng.randf() * TAU
			var r := float(g[2]) * sqrt(rng.randf())
			var p := Vector2(float(g[0]) + cos(a) * r, float(g[1]) + sin(a) * r)
			if not _free(p.x, p.y) or (life.get("clear", []) as Array).any(func(c: Array) -> bool: return p.distance_to(Vector2(c[0], c[1])) < float(c[2])):
				continue
			var n := site.near(p.x, p.y, 60.0)
			var to := Vector3(cos(a * 7.0), 0.0, sin(a * 7.0))
			if int(g[4]) > 0 and n.i >= 0:
				to = Vector3(site.track.px[n.i] - p.x, 0.0, site.track.pz[n.i] - p.y)
			_fan(Vector3(p.x, site.height(p.x, p.y), p.y), to, 0.5)


## Mechanics before the garages, the teams' people at the wall, guests above them.
func _pits() -> void:
	var tops := [58, 50, 53, 54, 49, 52, 51, 55, 56, 57]
	var legs := [26, 25, 28, 29, 24, 27, 26, 30, 30, 27]
	var bays: Array = []
	for piece: String in ["pit_bay", "pit_shut"]:
		for x: Transform3D in rec.at.get(piece, []):
			bays.append([x, piece == "pit_shut"])
	bays.sort_custom(func(a: Array, b: Array) -> bool: return a[0].origin.x + a[0].origin.z * 0.01 < b[0].origin.x + b[0].origin.z * 0.01)
	var mech := looks.find("mechanic")
	for i in bays.size():
		var x: Transform3D = bays[i][0]
		var team: int = (i / 3) % 10
		var d := func() -> Array: return _uniform("mechanic", tops[team], legs[team], [2, 0, 3, 5, 4, 1][team % 6])
		var out := -x.basis.z
		for k in (rng.randi_range(0, 2) if bays[i][1] else rng.randi_range(3, 5)):
			var p := x * Vector3(-2.0 + k * 1.05 + rng.randf_range(-0.2, 0.2), 0.0, rng.randf_range(-1.5, -0.35))
			_person(p, out, mech, d.call(), ["stand", "stand_folded", "stand_hips", "stand_folded"], [], 0.9, 0.0)
		if not bays[i][1]:
			for k in rng.randi_range(1, 2):
				_person(x * Vector3(rng.randf_range(-0.8, 1.0), 0.05, rng.randf_range(2.6, 5.2)), out, mech, d.call(), ["stand", "stand_hips"], [], 3.1, 0.0)
		# guests: on the balcony and on the roof
		for k in 6:
			if rng.randf() < 0.5:
				_fan(x * Vector3(-2.1 + k * 0.8, 4.13, -0.82), out, 0.3, ["stand_rail", "stand", "stand_rail", "stand_film", "stand_folded"])
			if rng.randf() < 0.55:
				_fan(x * Vector3(-2.1 + k * 0.8, 10.74, -0.12 + rng.randf_range(0.0, 0.2)), out, 0.4, ["stand_rail", "stand", "stand_hips", "stand_film"])
	for i in (rec.at.get("pit_perch", []) as Array).size():
		var x: Transform3D = rec.at.pit_perch[i]
		for k in 5:
			if rng.randf() < 0.75:
				var b := x.basis.orthonormalized()
				crowd.add(Transform3D(b, x * Vector3(-1.5 + k * 0.75, 1.10, 1.17)), looks.find("m_cap") if k % 2 else looks.find("f_tail"), _uniform("m_cap", tops[i % 10], 27, 2), clips.sit_lean if rng.randf() < 0.3 else clips.sit, clips.sit, rng.randi_range(0, 31), 0.0)


## Marshals: two on every post, one with a flag; some by the extinguishers and the cranes.
func _posts() -> void:
	var men := [looks.find("marshal"), looks.find("marshal_f")]
	var orange := func(l: int) -> Array: return _uniform(looks[l], 48 + rng.randi_range(0, 1), 24, 0)
	for x: Transform3D in rec.at.get("marshal", []):
		for k in 2:
			var l: int = men[(k + rng.randi_range(0, 1)) % 2]
			var p := x * Vector3(-0.55 + k * 1.05, 1.19, 1.5)
			if k == 0:
				var z := x.basis.z.normalized()
				var b := Basis(Vector3.UP.cross(z), Vector3.UP, z)
				var ph := rng.randi_range(0, 31)
				crowd.flag(Transform3D(b, p), l, clips.stand_flag, clips.stand_flag, ph, 12 + rng.randi_range(0, 2), 0.8)
				crowd.add(Transform3D(b, p), l, orange.call(l), clips.stand_flag, clips.stand_flag, ph, 0.0)
			else:
				_person(p, -x.basis.z, l, orange.call(l), ["stand", "stand_hips", "stand_folded"], [], 0.4, 0.0)
	var i := 0
	for x: Transform3D in rec.at.get("extinguishers", []) + rec.at.get("crane", []) + rec.at.get("crane", []):
		i += 1
		if i % 2:
			continue
		var p := x * Vector3(rng.randf_range(-1.6, 1.6), 0.0, 1.45)
		if _free(p.x, p.z) and absf(site.height(p.x, p.z) - x.origin.y) < 1.2:
			var l: int = men[rng.randi_range(0, 1)]
			_person(Vector3(p.x, site.height(p.x, p.z), p.z), -x.basis.z, l, orange.call(l), ["stand", "stand_folded", "stand_hips"], [], 0.5, 0.0)


## Photographers in yellow vests where the kerbs are: on the outside of the bends.
func _photographers() -> void:
	var l := looks.find("photo")
	for k: Array in Road.site_data(site).get("kerbs", []):
		var side := -float(k[0])
		for q in rng.randi_range(1, 3):
			var f := place.frame(lerpf(k[1], k[2], rng.randf()) + 6.0, side)
			var p := f * Vector3(0.0, 0.0, DEEP + 0.42)
			var g := site.height(p.x, p.z)
			if not place.bare(k[1]) and _free(p.x, p.z) and absf(g - f.origin.y) < 1.2:
				_person(Vector3(p.x, g, p.z), -f.basis.z + f.basis.x * rng.randf_range(-0.6, 0.6), l, _uniform("photo", rng.randi_range(0, 16), rng.randi_range(0, 13), [2, 0, 3][q]), ["stand_photo", "stand_photo", "stand"], ["stand_photo"], 0.2, 0.0)
				_things[Vector2i(floori(p.x), floori(p.z))] = true


var _finds := {}   # "houses" -> Finder, a boat's file -> its decks; made on other threads while the stands fill
var _task := -1


func _look_for() -> void:
	var jobs := []
	var faces := {}   # (loaded here: loading on several threads at once can lock up)
	if FileAccess.file_exists(site.path("landmarks.json")):
		var marks: Dictionary = site.json("landmarks")
		var boats: Dictionary = marks.get("boats", {})
		for m: Dictionary in marks.get("models", []):
			var path := "res://assets/real/models/%s/%s.glb" % [site.id, m.file]
			if (life.get("solid", []) as Array).has(m.file) and ResourceLoader.exists(path):
				jobs.append("solid " + String(m.file))
				faces[jobs[-1]] = [Vector3(m.x, load("res://world/real/landmarks.gd").call("level", site, m), m.z), _faces_of(path)]
		for kind: String in boats:
			var path := "res://assets/real/models/%s/boat_%s.glb" % [site.id, kind]
			if marks.get("decks", {}).has(kind):
				continue
			if ResourceLoader.exists(path) and (boats[kind] as Array).any(func(b: Array) -> bool: return site.near(b[0], b[1], 60.0).d < 55.0):
				jobs.append(path)
				var f := _faces_of(path)
				var box := AABB(f[0], Vector3.ZERO)
				for v in f:
					box = box.expand(v)
				faces[path] = [box, f]
	if FileAccess.file_exists(site.path("city.bin")):
		site.json("city")
		CityKit.kinds()
		jobs.push_front("houses")
	if jobs.is_empty():
		return
	var found := []
	found.resize(jobs.size())
	for i in jobs.size():
		_finds[jobs[i]] = [found, i]
	var work := func(i: int) -> void:
		var what: String = jobs[i]
		found[i] = _find_houses() if what == "houses" else _find_solid(faces[what][0], faces[what][1]) if what.begins_with("solid") else _decks(faces[what][0], faces[what][1])
	_task = WorkerThreadPool.add_group_task(work, jobs.size(), -1, true, "life")


static func _faces_of(path: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var scene: Node = (load(path) as PackedScene).instantiate()
	for n: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		out.append_array(n.mesh.get_faces())
	scene.free()
	return out


## The half-metre cells in which a model has something between knee and head, near the road: nobody stands there.
func _find_solid(at: Vector3, f: PackedVector3Array) -> Dictionary:
	var out := {}
	var near := {}
	for i in range(0, f.size(), 3):
		var a := f[i] + at
		var k := Vector2i(floori(a.x / 8.0), floori(a.z / 8.0))
		if not near.has(k):
			near[k] = site.near(a.x, a.z, 50.0).d < 45.0
		if not near[k]:
			continue
		var g := site.height(a.x, a.z)
		var b := f[i + 1] + at
		var c := f[i + 2] + at
		if maxf(a.y, maxf(b.y, c.y)) < g + 0.25 or minf(a.y, minf(b.y, c.y)) > g + 1.8:
			continue
		var n := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.4), 1, 40)
		for u in n + 1:
			for v in n + 1 - u:
				var p := a + (b - a) * (float(u) / n) + (c - a) * (float(v) / n)
				if p.y > g + 0.25 and p.y < g + 1.8:
					out[Vector2i(floori(p.x * 2.0), floori(p.z * 2.0))] = true
	return out


func _found(what: String) -> Variant:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1
	return _finds[what][0][_finds[what][1]] if _finds.has(what) else null


func _find_houses() -> Finder:
	var plan := Walls.Plan.new()
	plan.load_from(site)
	var gone := {}
	if FileAccess.file_exists(site.path("landmarks.json")):
		for id: String in site.json("landmarks").get("replaces", []):
			gone[id.left(8)] = true
	var f := Finder.new(plan, site)
	for i in plan.ids.size():
		if int(plan.b[i * Walls.Plan.WB + 7]) < 1 and not gone.has(String(plan.ids[i]).left(8)):
			f.building(i)
	return f


## The town looks on: from its balconies and roof terraces near the road.
func _houses() -> void:
	var f: Finder = _found("houses")
	if f == null:
		return
	for b: Array in f.balconies:
		var p: Vector3 = b[0]
		var out: Vector3 = b[1]
		var r := rng.randf()
		var n := site.near(p.x, p.z, 50.0)
		if n.i < 0 or n.d > 40.0 or r > (0.42 if n.d < 15.0 else 0.25):
			continue
		var to := Vector3(site.track.px[n.i] - p.x, 0.0, site.track.pz[n.i] - p.z).normalized()
		if to.dot(out) < 0.15 or p.y - site.track.py[n.i] > 38.0 or p.y - site.track.py[n.i] < 2.5:
			continue
		var along := out.cross(Vector3.UP)
		var l: float = b[2]
		for k in rng.randi_range(1, mini(4, int(l / 0.7))):
			_fan(p + out * (float(b[3]) - 0.40) + along * rng.randf_range(-0.5, 0.5) * maxf(l - 0.9, 0.0), out.lerp(to, 0.4), 0.3, ["stand_rail", "stand_rail", "stand", "stand_film", "stand_folded"])
	for t: Array in f.terraces:
		var ring: PackedVector2Array = t[0]
		for i in ring.size():
			var a := ring[i]
			var e := ring[(i + 1) % ring.size()]
			var m := (a + e) * 0.5
			var n := site.near(m.x, m.y, 40.0)
			var l := a.distance_to(e)
			if n.i < 0 or n.d > 28.0 or l < 3.0 or float(t[1]) - site.track.py[n.i] > 34.0 or rng.randf() > 0.55:
				continue
			var d := (e - a) / l
			var inside := Vector2(-d.y, d.x)
			if not Geometry2D.is_point_in_polygon(m + inside * 0.8, ring):
				inside = -inside
			var to := Vector2(site.track.px[n.i], site.track.pz[n.i]) - m
			if to.dot(-inside) < 0.0:
				continue
			for k in rng.randi_range(2, mini(12, int(l / 0.8))):
				var q := a + d * rng.randf_range(0.8, l - 0.8) + inside * rng.randf_range(0.6, 0.85)
				if Geometry2D.is_point_in_polygon(q + inside * 0.4, ring):
					_fan(Vector3(q.x, float(t[1]) + 0.02, q.y), Vector3(-inside.x, 0.0, -inside.y), 0.45, ["stand_rail", "stand", "stand_hips", "stand_film", "stand_folded"])


## Parties on the yachts nearest to the road: at the places landmarks.json names ("decks": [x, y, z, turn from the bow in
## degrees, 1 = sits]), or else wherever the model has an open deck.
func _boats() -> void:
	if not FileAccess.file_exists(site.path("landmarks.json")):
		return
	var marks: Dictionary = site.json("landmarks")
	var boats: Dictionary = marks.get("boats", {})
	for kind: String in boats:
		var path := "res://assets/real/models/%s/boat_%s.glb" % [site.id, kind]
		var spots: Array = marks.get("decks", {}).get(kind, [])
		if spots.is_empty() and not _finds.has(path):
			continue
		var decks: Array = _found(path) if spots.is_empty() else []
		var floors := {}
		for q: Array in spots:
			if int(q[4]) == 0:
				floors[snappedf(q[1], 0.1)] = true
		for b: Array in boats[kind]:
			var n := site.near(b[0], b[1], 60.0)
			if n.i < 0 or n.d > 55.0:
				continue
			var x := Transform3D(Basis(Vector3.UP, deg_to_rad(b[2])), Vector3(b[0], 0.0, b[1]))
			var to := Vector3(site.track.px[n.i] - x.origin.x, 0.0, site.track.pz[n.i] - x.origin.z)
			for q: Array in spots:
				var sits := int(q[4]) > 0
				if rng.randf() > 0.7 or (sits and not floors.has(snappedf(q[1], 0.1))):
					continue
				var out := x.basis * Vector3(cos(deg_to_rad(q[3])), 0.0, -sin(deg_to_rad(q[3])))
				if sits:
					_fan(x * Vector3(q[0], float(q[1]) + 0.43, q[2]), out, 0.15, ["sit", "sit_lean", "sit_folded"], ["sit_clap", "sit_wave", "sit_film", "sit"])
				else:
					_fan(x * Vector3(q[0], q[1], q[2]), out.lerp(to.normalized(), 0.35), 0.5, ["stand", "stand_folded", "stand_hips", "stand", "stand_film"])
			var used := {}
			for k in mini(decks.size() / 3, rng.randi_range(5, 14)):
				var q: Vector3 = decks[rng.randi_range(0, decks.size() - 1)]
				if used.has(Vector2i(floori(q.x / 0.6), floori(q.z / 0.6))):
					continue
				used[Vector2i(floori(q.x / 0.6), floori(q.z / 0.6))] = true
				_fan(x * q, to, 0.8, ["stand", "stand_folded", "stand_hips", "stand", "stand_film"])


## Places with a level floor, nothing overhead for 2 m and no edge near, on the after half of a boat (its frame).
static func _decks(box: AABB, f: PackedVector3Array) -> Array:
	const C := 0.35
	if box.size.x < 16.0:
		return []
	var hits := {}  # cell -> [height, 1 = looks up]
	for i in range(0, f.size(), 3):
		var a := f[i]
		var b := f[i + 1]
		var c := f[i + 2]
		if minf(a.x, minf(b.x, c.x)) > box.end.x * 0.55 or maxf(a.y, maxf(b.y, c.y)) < 0.5:
			continue
		var n := (c - a).cross(b - a)
		var flat := absf(n.y) > 0.92 * n.length()
		var a2 := Vector2(a.x, a.z)
		var b2 := Vector2(b.x, b.z)
		var c2 := Vector2(c.x, c.z)
		var w := (b2 - a2).cross(c2 - a2)
		if absf(w) < 0.0001:
			continue
		for u in range(ceili(minf(a.x, minf(b.x, c.x)) / C), floori(maxf(a.x, maxf(b.x, c.x)) / C) + 1):
			for v in range(ceili(minf(a.z, minf(b.z, c.z)) / C), floori(maxf(a.z, maxf(b.z, c.z)) / C) + 1):
				var p := Vector2(u, v) * C
				var s := (p - a2).cross(c2 - a2) / w
				var t := (b2 - a2).cross(p - a2) / w
				if s >= 0.0 and t >= 0.0 and s + t <= 1.0:
					hits.get_or_add(Vector2i(u, v), []).append(Vector2(a.y + (b.y - a.y) * s + (c.y - a.y) * t, 1.0 if flat else 0.0))
	var out := []
	for cell: Vector2i in hits:
		for h: Vector2 in hits[cell]:
			if h.y < 0.5 or h.x < 0.6 or h.x > minf(8.0, box.end.y * 0.5):
				continue
			var ok := true
			for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var level := false
				for o: Vector2 in hits.get(cell + d, []):
					if o.x > h.x + 0.12 and o.x < h.x + 1.95:
						ok = false
					elif absf(o.x - h.x) < 0.10 and o.y > 0.5:
						level = true
				ok = ok and level
			if ok:
				out.append(Vector3(cell.x * C, h.x, cell.y * C))
	return out
