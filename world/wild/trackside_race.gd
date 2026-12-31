## trackside_race.gd (v8.3): what a race organiser puts beside a walled track's road: the gantry over the line, the checkpoints' lights,
## hoardings and brake boards, arrows, marshal posts, flags, lamps and floodlights (lit), the motorway's overhead signs.
## ------------------------------------------------------------------
## By rules from the road and its plan (road_plan.gd), so it fits any road. All of it stands behind the barriers: nothing is ever hit.
extends RefCounted

const RoadLook = preload("res://world/wild/road_look.gd")
const Plan = preload("res://world/wild/road_plan.gd")
const RoadKit = preload("res://world/wild/road_kit.gd")
const Walls = preload("res://world/wild/road_walls.gd")
const Works = preload("res://world/wild/road_works.gd")
const RealGates = preload("res://world/real/gates.gd")
const Gates = preload("res://world/wild/road_gates.gd")
const TrackMesh = preload("res://world/track_mesh.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const SIGNS := RoadKit.SIGNS
const BOARDS := RoadKit.BOARDS
const CLEAR := 7.2

var k: RoadLook
var p: Plan
var t: BuiltTrack
var c: TrackCtx
var site: Site
var root: Node3D
var b: RoadKit.Batch      # small things
var far: RoadKit.Batch    # seen from afar
var rng := RandomNumberGenerator.new()
var _spots: Array = []


static func _make(p_root: Node3D, look: RoadLook) -> RefCounted:
	var s := new()
	s.k = look
	s.p = look.plan
	s.t = look.t
	s.c = look.c
	s.site = look.site
	s.root = p_root
	s.b = RoadKit.Batch.new(RoadKit.of(look), 200.0)
	s.far = RoadKit.Batch.new(RoadKit.of(look), 420.0)
	s.rng.seed = look.c.seed + 77
	for q: Dictionary in look.site.json("spots"):
		if q.kind != "lookout":
			s._spots.append(Vector3(float(q.x), float(q.r), float(q.z)))
	return s


## The gantry over the line and the checkpoints (part of the layer "road").
static func gates(node: Node3D, p_root: Node3D, look: RoadLook) -> void:
	var s := _make(p_root, look)
	if s.t.closed:
		s._gantry(0, true)
	else:
		s._gantry(s.t.start_line, true)
		s._gantry(s.t.finish_idx, false)
	s._checkpoints(node)
	s.b.build(p_root, "gates")
	s.far.build(p_root, "gates-far")


static func build(p_root: Node3D, look: RoadLook) -> void:
	var s := _make(p_root, look)
	s._lamps()
	s._overhead()
	s._brakes()
	s._chevrons()
	s._marshals()
	s._hoardings()
	s._flags()
	s._fire()
	s._festoons()
	s.b.build(p_root, "small")
	s.far.build(p_root, "far")


# ---- where things stand ------------------------------------------------------------------------------

## The frame of the road at sample i: x to the right of the way the cars go, z back at them.
func _facing(i: int) -> Transform3D:
	return RealGates._facing(c, i)


## How far beyond the road's edge a post may stand at sample i: just behind the barrier, before a noise wall.
func _behind(i: int, side: float) -> float:
	var kind := p.walls(side)[i]
	if p.in_tunnel[i] != 0:
		return 0.32
	return 0.85 if kind.begins_with("step") else Walls.depth(k, i, side) + 0.28


## The frame of something e m beyond the edge that faces the cars, turned towards the road by `turn`; on the road's level near it.
func _stand(i: int, side: float, e: float, turn := 0.12) -> Transform3D:
	i = c.wrap(i)
	var z := -Vector3(t.tx[i], 0.0, t.tz[i]).normalized()
	var v := k.edge(i, side, e)
	v.y = c.edge_y(i, side) if e < float(k.place.apron) + 0.1 or p.on_bridge[i] != 0 else minf(v.y, c.edge_y(i, side))
	return Transform3D(Basis(Vector3.UP, side * turn) * Basis(Vector3.UP.cross(z), Vector3.UP, z), v)


## Is there room for something of radius r at x: no other stretch of road, no place that is another's, level with the road?
func _room(x: Transform3D, r: float, near: float, spots := true) -> bool:
	var v := x.origin
	if float(site.near(v.x, v.z, 30.0).d) < near:
		return false
	for s: Vector3 in _spots if spots else []:
		if Vector2(s.x - v.x, s.z - v.z).length() < s.y + r:
			return false
	return true


func _near_works(s: float, clear: float) -> bool:
	if not p.tunnel.is_empty() and s > float(p.tunnel[0]) - clear and s < float(p.tunnel[1]) + clear:
		return true
	if not p.gallery.is_empty() and s > float(p.gallery[0]) - clear and s < float(p.gallery[1]) + clear:
		return true
	for f in p.flyovers + p.footbridges:
		if absf(float(f.s) - s) < clear:
			return true
	return false


# ---- gantries -----------------------------------------------------------------------------------------------

## Two legs behind the barriers and a beam of trusses over the road; -> the frame of its middle, `high` m above the road.
func _beam(i: int, high: float, thick := 1.0) -> Transform3D:
	var f := _facing(i)
	var arm := t.hw[i] + maxf(_behind(i, 1.0), _behind(i, -1.0)) + 0.55
	var n := ceili(arm)
	for q in n:
		far.add("truss", f * Transform3D(Basis.from_scale(Vector3(arm / n, thick, thick)), Vector3(-arm + (q + 0.5) * 2.0 * arm / n, high, 0.0)), Color.WHITE, 0.0, 0.1)
	for s: float in [-1.0, 1.0]:
		var v := f * Vector3(s * arm, 0.0, 0.0)
		var g := minf(site.height(v.x, v.z), c.edge_y(i, -s)) - f.origin.y
		far.add("leg_foot", f * Transform3D(Basis.IDENTITY, Vector3(s * arm, maxf(g, -3.0) - 0.1, 0.0)), Color.WHITE, 0.0, 0.3)
		far.add("leg", f * Transform3D(Basis.from_scale(Vector3(1.0, high + 0.3 - g, 1.0)), Vector3(s * arm, g, 0.0)), Color.WHITE, 0.0, 0.2)
	return f * Transform3D(Basis.IDENTITY, Vector3(0.0, high, 0.0))


func _gantry(i: int, start: bool) -> void:
	i = c.wrap(i)
	var rise := absf(c.tan_b[i]) * t.hw[i]
	var f := _beam(i, CLEAR + 0.75 + rise, 1.25)
	var wide := minf((t.hw[i] * 2.0 - 0.5) / 12.0, 1.4)
	for back in 2:
		var x := f * Transform3D(Basis(Vector3.UP, PI * back) * Basis.from_scale(Vector3(wide, wide * 1.25, 1.0)), Vector3(0.0, 0.22, 0.46 * (1.0 if back == 0 else -1.0)))
		far.sign("name_board", x, Vector2(0, float(k.place.row)))
	var arch := Marker3D.new()
	arch.name = "start-arch" if start else "finish-arch"
	arch.transform = f
	root.add_child(arch)
	if start:
		far.add("start_lights", f * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.95, 0.14)), Color.WHITE, 0.0, 0.1)
	if not t.closed:
		# what it is: a board on each leg
		for s: float in [-1.0, 1.0]:
			far.sign("sign", _stand(i, -s, _behind(i, -s) + 0.4, 0.0).translated_local(Vector3(0.0, 1.0, 0.45)), SIGNS.flag if not start else SIGNS.time)


## The checkpoints' lights: a panel on a post at each side of the road, behind the barrier, coloured by the game.
func _checkpoints(node: Node3D) -> void:
	node.cp_materials.resize(t.cp_samples.size())
	for q in t.cp_samples.size():
		var m := Gates.light_material(node)
		node.cp_materials[q] = m
		var i := t.cp_samples[q]
		for side: float in [1.0, -1.0]:
			# (over the barrier, and low enough for a tunnel's wall)
			var x := _stand(i, side, _behind(i, side) + 0.12, 0.22)
			x.basis = x.basis.scaled_local(Vector3(0.66, 0.95, 0.6) if p.in_tunnel[i] != 0 else Vector3(1.32, 1.32, 1.0))
			far.add("cp_stand", x, Color.WHITE, 0.0, 0.1)
			Gates.light(root, x, m, q, side)


## Overhead signs of the motorway: the way to go, and what is allowed in each lane.
func _overhead() -> void:
	var many := int(k.place.get("gantries", 0))
	for q in many:
		var s := p.lap * (q + 0.35) / many
		var tries := 0
		while tries < 20 and (_near_works(s, 60.0) or p.to_line(s) < 120.0 or absf(c.kappa[p.at(s)]) > 0.006 or k.kick[p.at(s)] > 0.01):
			s += 14.0
			tries += 1
		if tries == 20 or s > p.lap - 20.0:
			continue
		var i := p.at(s)
		var f := _beam(i, CLEAR + 1.6)
		var h := t.hw[i]
		far.sign("way_sign", f * Transform3D(Basis.IDENTITY, Vector3(-h * 0.36, 0.15, 0.40)), BOARDS.city if q % 2 == 0 else BOARDS.airport)
		if q % 2 == 0:
			far.sign("exit_sign", f * Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3(h * 0.62, 0.05, 0.40)), BOARDS.exit)
		else:
			for o in 3:
				far.sign("small_sign", f * Transform3D(Basis.IDENTITY, Vector3(h * (0.16 + o * 0.30), -0.1, 0.36)), [BOARDS["80"], BOARDS["80"], BOARDS.closed][o])
		# small lamps under it
		for x: float in [-0.5, -0.2, 0.62]:
			far.add("led_tube", f * Transform3D(Basis(Vector3.RIGHT, -1.0).scaled_local(Vector3(1.6, 1.0, 1.0)), Vector3(x * h, -1.45, 1.25)), Color.WHITE, 0.0, 0.1)


# ---- lamps -----------------------------------------------------------------------------------------------------

func _lamps() -> void:
	if p.lamps.is_empty():
		return
	var l: Dictionary = k.place.lamps
	var piece := String(l.piece)
	var n := 0
	for q in p.lamps:
		if q.off:
			continue
		var f: Transform3D = q.foot
		match piece:
			"mast":
				far.add("mast", f, Color.WHITE, 0.0, 0.2)
			"flood":
				far.add("flood", f, Color.WHITE, 0.0, 0.2)
			_:
				b.add("lamp", f * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO), Color.WHITE, 0.0, 0.2)
				b.add("lantern", f * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO), Color.WHITE, 0.0, 0.2)
		if float(l.light) <= 0.0:
			continue
		var light: Light3D
		if piece == "prom":
			var o := OmniLight3D.new()
			o.omni_range = float(l.range)
			light = o
		else:
			var o := SpotLight3D.new()
			o.spot_range = float(l.range)
			o.spot_angle = 68.0 if piece == "mast" else 52.0
			o.spot_angle_attenuation = 0.7
			o.spot_attenuation = 1.0 if piece == "mast" else 1.2
			light = o
		light.name = "lamp-light"
		var d: Vector3 = Vector3.DOWN
		if piece == "flood":
			var i: int = q.i
			d = (Vector3(t.px[i], t.py[i], t.pz[i]) - Vector3(q.at)).normalized()
		light.transform = Transform3D(Basis.looking_at(d, f.basis.z), q.at)
		light.light_color = Color.html(l.color)
		light.light_energy = float(l.light)
		light.light_specular = 0.5
		light.light_cull_mask = 0xFFFFF ^ 2  # (the road reckons with its lamps itself)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 300.0 if piece == "flood" else 120.0
		light.distance_fade_length = 80.0 if piece == "flood" else 40.0
		root.add_child(light)
		n += 1


# ---- boards -------------------------------------------------------------------------------------------------------

func _brakes() -> void:
	if k.place.has("lanes"):
		return
	for q in p.corners.size():
		var o: Dictionary = p.corners[q]
		if o.radius > 72.0 or absf(o.turn) < 0.7:
			continue
		var room := 1000.0
		if q > 0:
			room = (int(o.from) - int(p.corners[q - 1].to)) * t.seg_len
		var side := -signf(o.turn)
		for d: float in [200.0, 100.0, 50.0]:
			if room < d + 12.0:
				continue
			var i := int(o.from) - roundi(d / t.seg_len)
			if not t.closed and i < t.start_line + 8:
				continue
			i = c.wrap(i)
			if k.kick[i] > 0.02 or p.in_tunnel[i] != 0 or _near_works(i * t.seg_len, 3.0):
				continue
			b.sign("sign", _stand(i, side, _behind(i, side) + 0.35), SIGNS["%d" % int(d)], 0.0, 0.0, 0.2)


## Arrows round the outside of the slow corners.
func _chevrons() -> void:
	for o in p.corners:
		if o.radius > 62.0 or absf(o.turn) < 0.6:
			continue
		var left: bool = o.turn > 0.0
		var side := -1.0 if left else 1.0
		var chev: Vector2 = SIGNS[("arrow_" if k.place.get("yellow", false) else "chevron_") + ("left" if left else "right")]
		var n := clampi(roundi((int(o.to) - int(o.from)) * t.seg_len / 9.0), 3, 9)
		for m in n:
			var i := c.wrap(int(o.from) + roundi((int(o.to) - int(o.from)) * (m + 0.7) / (n + 0.3)))
			if p.in_tunnel[i] != 0 or _near_works(i * t.seg_len, 2.0):
				continue
			var x := _stand(i, side, _behind(i, side) + 0.1)
			var before := c.wrap(i - roundi(minf(26.0, float(o.radius) * 0.8) / t.seg_len))
			var z := Vector3(t.px[before] - x.origin.x, 0.0, t.pz[before] - x.origin.z).normalized()
			x.basis = Basis(Vector3.UP.cross(z), Vector3.UP, z)
			x.origin.y += 0.62
			b.sign("chevron", x, chev, 0.0, 0.0, 0.2)


## Hoardings: beyond the outside of the corners, where the cars drive towards them, and along the straights.
func _hoardings() -> void:
	var prints: Array = [BOARDS.orsa, BOARDS.nova, BOARDS.soleada, BOARDS.voltage]
	var n := rng.randi_range(0, 3)
	var last := -1000.0
	var want := roundi(float(k.place.get("boards", 0.0)) * p.lap / 1000.0)
	var made := 0
	for o in p.corners:
		if absf(o.turn) < 0.5 or made >= want * 0.6:
			continue
		var side := -signf(o.turn)
		var i := c.wrap(roundi(lerpf(int(o.from), int(o.apex), 0.7)))
		if i * t.seg_len - last < 70.0 and i * t.seg_len > last:
			continue
		if _hoarding(i, side, 9.0, prints[n % 4], c.wrap(int(o.from) - roundi(50.0 / t.seg_len))):
			n += 1
			made += 1
			last = i * t.seg_len
	var s := rng.randf_range(40.0, 120.0)
	var gap := p.lap / maxf(want - made, 1.0)
	while s < p.lap - 30.0:
		var i := p.at(s)
		if absf(c.kappa[i]) < 0.01 and p.to_line(s) > 60.0:
			for side: float in ([1.0, -1.0] if rng.randf() < 0.5 else [-1.0, 1.0]):
				if _hoarding(i, side, 6.4, prints[n % 4], c.wrap(i - roundi(60.0 / t.seg_len))):
					n += 1
					break
		s += gap * rng.randf_range(0.7, 1.3)


func _hoarding(i: int, side: float, e: float, cell: Vector2, seen: int) -> bool:
	var s := i * t.seg_len
	if p.on_bridge[i] != 0 or p.in_tunnel[i] != 0 or _near_works(s, 12.0) or k.kick[i] > 0.02 or p.walls(side)[i].begins_with("step_") or p.walls(side)[i] == "sea":
		return false
	var x := _stand(i, side, e, 0.3)
	x.origin.y = site.height(x.origin.x, x.origin.z)
	var up := c.edge_y(i, side) - x.origin.y
	if up > 3.0 or up < -2.5 or not _room(x, 3.5, e * 0.7):
		return false
	for l in p.lamps:
		if not l.off and (l.foot as Transform3D).origin.distance_to(x.origin) < 4.0:
			return false
	var z := Vector3(t.px[seen] - x.origin.x, 0.0, t.pz[seen] - x.origin.z).normalized()
	x.basis = Basis(Vector3.UP.cross(z), Vector3.UP, z)
	# (its legs are 1.5 m clear of the ground: lift it to be seen over the barrier)
	x.origin.y += clampf(up, 0.0, 0.8)
	far.sign("hoarding", x, cell, 0.0, 0.0, 0.3)
	return true


# ---- people of the race ----------------------------------------------------------------------------------------------

## Marshal posts behind the barrier, before the corners and every 350 m or so, a flag beside them.
func _marshals() -> void:
	if k.place.has("lanes"):
		return
	var spots := PackedFloat32Array()
	for o in p.corners:
		if absf(o.turn) > 0.6:
			spots.append(int(o.from) * t.seg_len - 10.0)
	var last := -1000.0
	for s in spots:
		if s - last < 170.0 or s < 10.0:
			continue
		for side: float in [1.0, -1.0]:
			var i := p.at(s)
			if p.on_bridge[i] != 0 or _near_works(s, 6.0) or k.kick[i] > 0.02 or p.walls(side)[i] == "sea" or p.walls(side)[i] == "lego_high":
				continue
			var v := k.edge(i, side, 2.6)
			if c.edge_y(i, side) - site.height(v.x, v.z) > 1.5:
				continue
			var z := Vector3(t.nx[i], 0.0, t.nz[i]).normalized() * side
			var x := Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), c.P(i, side * t.hw[i]))
			if not _room(Transform3D(x.basis, v), 1.0, 1.5, false):
				continue
			far.add("marshal", x.translated_local(Vector3(0.0, -0.05, 0.12 if p.fenced(side)[i] == 0 else 0.3)), Color.WHITE, 0.0, 0.2)
			far.flag(_stand(i + 2, side, 2.1, -0.5), 1)
			last = s
			break


func _flags() -> void:
	var list: Array = []
	for g: int in ([0] if t.closed else [t.start_line, t.finish_idx]):
		for q in 5:
			list.append(g + roundi((q * 9.0 - 26.0) / t.seg_len))
	if k.place.get("flags", false):
		var s := 60.0
		while s < p.lap - 60.0:
			list.append(p.at(s))
			s += 46.0
	var n := 0
	for g: int in list:
		if not t.closed and (g < 2 or g > t.count - 3):
			continue
		var i := c.wrap(g)
		for side: float in ([1.0, -1.0] if not k.place.get("flags", false) else [-p.outside()]):
			if _near_works(i * t.seg_len, 4.0) or p.walls(side)[i].begins_with("step"):
				continue
			var x := _stand(i, side, _behind(i, side) + 0.5, -0.5)
			x.basis = x.basis.scaled_local(Vector3.ONE * 1.35)
			far.flag(x, [0, 1, 4, 2, 6, 3, 5, 7][n % 8])
		n += 1


## Extinguishers behind the barriers.
func _fire() -> void:
	var s := 14.0
	while s < p.lap:
		var i := p.at(s)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		if ["club", "armco", "concrete", "rw", "white", "lego"].has(p.walls(side)[i]) and p.fenced(side)[i] == 0 and k.kick[i] < 0.02:
			var z := Vector3(t.nx[i], 0.0, t.nz[i]).normalized() * side
			b.add("extinguishers", Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), c.P(i, side * t.hw[i])), Color.WHITE, 0.0, 0.1)
		s += rng.randf_range(55.0, 95.0)


## The show's: chains of bulbs on poles along both sides of the ramps and the start.
func _festoons() -> void:
	if not k.place.get("show", false):
		return
	for j: Dictionary in t.kickers:
		var a := int(j.foot) * t.seg_len - 24.0
		for side: float in [1.0, -1.0]:
			var before := Vector3.ZERO
			for q in 9:
				var s := a + q * 8.0
				if s < 4.0 or s > p.lap - 4.0:
					continue
				var i := p.at(s)
				var x := _stand(i, side, 2.6, 0.0)
				var g := site.height(x.origin.x, x.origin.z)
				var top := c.edge_y(i, side) + 4.6
				b.add("leg", Transform3D(x.basis.scaled_local(Vector3(0.25, top - g + 0.5, 0.25)), Vector3(x.origin.x, g - 0.4, x.origin.z)), Color.WHITE, 0.0, 0.2)
				var now := Vector3(x.origin.x, top, x.origin.z)
				if before != Vector3.ZERO:
					for o in 2:
						var u := before.lerp(now, o * 0.5)
						var v := before.lerp(now, o * 0.5 + 0.5)
						var d := (v - u) / 4.0
						var z := d.cross(Vector3.UP).normalized()
						b.add("festoon", Transform3D(Basis(d, Vector3.UP, z), (u + v) * 0.5), Color.WHITE, 0.0, 0.1)
				before = now
