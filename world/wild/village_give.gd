## village_give.gd (v8.2): the things of the land that give way to a car: fences, tapes, signs, hay bales, washing, pots, crates.
## ------------------------------------------------------------------
##   var g := Give.new();  g.setup(track node, site);  g.add(model, where, paint)...;  g.done(biome)
## They stand in MultiMeshes (village_kit.gd). TrackMesh.touch() tells where the cars are; what one drives over is thrown, falls or
## rolls away, comes to rest on the ground and stays there until the restart (TrackMesh.reset_cones calls reset()).
extends Node3D

const Kit = preload("res://world/wild/village_kit.gd")
const Village = preload("res://world/wild/village.gd")
const CELL := 8.0
const LONG := 2.4       # m from the car's middle to its ends, and to its sides
const WIDE := 1.15
const ROLLS: PackedStringArray = ["bale_round", "bale_round2"]
## These lie flat after a push, hinged at their foot; everything else tumbles.
const HINGED: PackedStringArray = ["fence_rail", "fence_rail2", "fence_worm", "fence_wire", "fence_wire2", "fence_board", "fence_picket", "fence_cane", "tape", "snownet",
	"laundry", "laundry2", "board_rally", "board_service", "board_marshal", "signpost", "scarecrow", "lantern_paper", "lantern_oil", "prayer"]

var _site: Site
var _new := {}                 # [model, snowy] -> [xforms, paints]
var _at: Array[Transform3D] = []
var _half := PackedFloat32Array()   # half its length along its own x
var _kind := PackedStringArray()
var _parts: Array[Array] = []  # item -> [[MultiMesh, index], ...]
var _cells := {}               # Vector2i -> PackedInt32Array
var _down := PackedByteArray()
var _live: Array[Dictionary] = []
var _moved := {}               # item -> Transform3D: where those are that have given way


func setup(node: Node3D, site: Site) -> void:
	_site = site
	node.touchers.append(touch)
	if "resetters" in node:
		node.resetters.append(reset)
	set_process(false)


func add(id: String, at: Transform3D, paint: Color) -> void:
	var info := Kit.info(id)
	if info.is_empty():
		return
	var e: Array = _new.get_or_add([id, Village.snow_at(_site, at.origin)], [[], [], []])
	e[0].append(at)
	e[1].append(paint)
	e[2].append(_at.size())
	var s: Array = info.size
	var half := (float(s[1]) - float(s[0])) * 0.5 * at.basis.x.length()
	for u: float in [-0.8, 0.0, 0.8] if half > 1.0 else [0.0]:
		var p := at.origin + at.basis.x.normalized() * half * u
		var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		var l: PackedInt32Array = _cells.get(c, PackedInt32Array())
		if not l.has(_at.size()):
			l.append(_at.size())
			_cells[c] = l
	_at.append(at)
	_half.append(half)
	_kind.append(id)
	_parts.append([])
	_down.append(0)


func done(biome: String) -> void:
	for key: Array in _new:
		var e: Array = _new[key]
		var kit := Kit.of(biome, key[1])
		var s: Array = Kit.info(key[0]).size
		var tall: float = maxf(float(s[4]), float(s[1]) - float(s[0]))
		for mi: MultiMeshInstance3D in kit.many(self, key[0], e[0], e[1], 240.0 if tall > 1.6 else 130.0, 45.0, tall > 1.0):
			mi.multimesh.custom_aabb = mi.multimesh.custom_aabb.grow(14.0)
			var index: PackedInt32Array = mi.get_meta("index")
			for k in index.size():
				_parts[e[2][index[k]]].append([mi.multimesh, k])
	_new.clear()


## A car at `pos` moving at `vel`: what stands under it or its nose goes.
func touch(pos: Vector3, vel: Vector3) -> void:
	var v := Vector2(vel.x, vel.z)
	var speed := v.length()
	if speed < 0.6:
		return
	var f := v / speed
	var c := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	for i in range(c.x - 1, c.x + 2):
		for k in range(c.y - 1, c.y + 2):
			for n: int in _cells.get(Vector2i(i, k), PackedInt32Array()):
				if _down[n] == 0 and _hit(n, pos, f):
					_push(n, pos, vel, speed)


func _hit(n: int, pos: Vector3, f: Vector2) -> bool:
	var at := _at[n]
	var x := Vector2(at.basis.x.x, at.basis.x.z).normalized()
	var o := Vector2(at.origin.x - pos.x, at.origin.z - pos.z)
	# the nearest point of its middle line, in the car's frame
	var t := clampf(-o.dot(x), -_half[n], _half[n])
	if absf(at.origin.y - pos.y) > 2.5:
		return false
	for u: float in [t, clampf(t + 0.8, -_half[n], _half[n]), clampf(t - 0.8, -_half[n], _half[n])]:
		var p := o + x * u
		if absf(p.dot(f)) < LONG + 0.1 and absf(p.dot(Vector2(f.y, -f.x))) < WIDE + 0.1:
			return true
	return false


func _push(n: int, pos: Vector3, vel: Vector3, speed: float) -> void:
	_down[n] = 1
	var at := _at[n]
	var away := Vector3(vel.x, 0.0, vel.z)
	var f := {"n": n, "t": 0.0, "at": at, "p": at.origin}
	if HINGED.has(_kind[n]):
		var z := at.basis.z.normalized()
		f.mode = 0
		f.turn = 1.0 if z.dot(away) >= 0.0 else -1.0
		f.fast = clampf(speed * 0.22, 1.6, 6.5)
		f.a = 0.0
		f.slide = away * 0.16
	elif ROLLS.has(_kind[n]):
		f.mode = 1
		var side := at.basis.z.normalized()           # it rolls about its own axis, z
		var way := side.cross(Vector3.UP)
		f.way = way * signf(way.dot(away) if absf(way.dot(away)) > 0.01 else 1.0)
		f.v = clampf(absf(way.dot(away)) * 0.75 + speed * 0.15, 0.8, 16.0)
		f.a = 0.0
		f.r = float(Kit.info(_kind[n]).get("roll", 0.6))
	else:
		f.mode = 2
		var out := (at.origin - pos)
		out.y = 0.0
		f.v = away * 0.62 + out.normalized() * minf(speed * 0.2, 3.0) + Vector3(0.0, 1.6 + speed * 0.13, 0.0)
		f.axis = Vector3(away.z, 0.0, -away.x).normalized()
		f.w = 2.0 + speed * 0.35
		f.a = 0.0
		f.high = float(Kit.info(_kind[n]).size[4]) * 0.5
	_live.append(f)
	set_process(true)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var keep: Array[Dictionary] = []
	for f: Dictionary in _live:
		f.t += dt
		var at: Transform3D = f.at
		var x := at
		var on := true
		match int(f.mode):
			0:  # over, about its foot, with a little bounce; the push carries it on
				f.fast += dt * 11.0
				f.a += float(f.fast) * dt
				var u := minf(float(f.t) * 2.5, 1.0)
				var o := at.origin + (f.slide as Vector3) * (1.0 - (1.0 - u) * (1.0 - u))
				o.y = _site.height(o.x, o.z)
				var a := minf(float(f.a), 1.5)
				if float(f.a) >= 1.5:
					var b := float(f.a) - 1.5
					a = 1.5 - 0.12 * absf(sin(b * 2.2)) * exp(-b * 0.7)
					on = b < 5.0
				var h := _slope(o, at.basis.z.normalized() * float(f.turn))
				x = Transform3D(Basis(at.basis.x.normalized(), (a + h * smoothstep(0.7, 1.5, a)) * float(f.turn)) * at.basis, o + Vector3(0.0, 0.05, 0.0))
			1:  # it rolls, slower and slower, faster downhill
				var g := (_site.height(f.p.x + f.way.x, f.p.z + f.way.z) - _site.height(f.p.x, f.p.z))
				f.v = float(f.v) - (2.6 + g * 7.0) * dt
				if float(f.v) <= 0.05 or float(f.t) > 14.0:
					on = false
				else:
					f.p += (f.way as Vector3) * float(f.v) * dt
					f.a += float(f.v) * dt / float(f.r)
				f.p.y = _site.height(f.p.x, f.p.z)
				var ax: Vector3 = Vector3.UP.cross(f.way)
				var up := Vector3(0.0, float(f.r), 0.0)
				x = Transform3D(Basis(ax, float(f.a)) * at.basis, Vector3.ZERO)
				x.origin = (f.p as Vector3) + up - Basis(ax, float(f.a)) * up
			2:  # thrown: tumbles, bounces once or twice, lies
				f.v.y -= 9.81 * dt
				f.p += (f.v as Vector3) * dt
				f.a += float(f.w) * dt
				var y := _site.height(f.p.x, f.p.z)
				if f.p.y < y and f.v.y < 0.0:
					f.p.y = y
					if f.v.y < -1.8:
						f.v = Vector3(f.v.x * 0.55, -f.v.y * 0.28, f.v.z * 0.55)
						f.w *= 0.55
					else:
						on = false
						f.a = PI * 0.5 * roundf(float(f.a) / (PI * 0.5))
				var mid := Vector3(0.0, float(f.high), 0.0)
				var b := Basis(f.axis, float(f.a))
				x = Transform3D(b * at.basis, (f.p as Vector3) + mid - b * mid)
		_move(f.n, x)
		if on:
			keep.append(f)
	_live = keep
	if _live.is_empty():
		set_process(false)


## How much further than flat it falls: the ground's fall towards `way` (radians).
func _slope(o: Vector3, way: Vector3) -> float:
	return atan((_site.height(o.x, o.z) - _site.height(o.x + way.x * 1.2, o.z + way.z * 1.2)) / 1.2)


func _move(n: int, x: Transform3D) -> void:
	_moved[n] = x
	for p: Array in _parts[n]:
		(p[0] as MultiMesh).set_instance_transform(p[1], x)


## Everything stands again.
func reset() -> void:
	_live.clear()
	for n in _down.size():
		if _down[n] != 0:
			_down[n] = 0
			_move(n, _at[n])
	_moved.clear()
	set_process(false)
