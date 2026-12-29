## car_parts.gd
## ------------------------------------------------------------------
## What a car's upgrades (sim/upgrades.gd) look like (v8.0: modelled like the realistic cars): every part has a piece of its own on the
## car, and each level makes it bigger or adds to it. Modelled by tools/real/car/upgrades.py, a mesh a level, packed into
## assets/real/cars/upgrades.res; this file puts them on the car as one more skinned mesh drawn with the car's own material
## (CarModel.upgrade_mesh), so they show in the garage, on the car page and its tiles, and in a race:
##   - engine: exhaust tips: polished steel, from 4 burnt titanium with an inner pipe, from 7 in a carbon sleeve
##   - tyres: painted arcs on the tyres' sides that grow into a ring by 5, then a second pair further out
##   - nitro: a blue ring round each tail pipe with an injector more each level, fed by braided hoses; a second ring from 5
##   - loose grip: rubber mud flaps under an alloy bar, longer each level; the name from 3, a stripe from 5, stays from 7
##   - weight: carbon covers over the hubs, bigger each level; windows from 4, a turbofan's blades from 7
##   - supercharger: by the car's kind: a ribbed blower on the engine, or sealed carbon intakes with charge pipes and a snail
##   - aero tune: a carbon blade along each sill, a fin more each level
##   - brakes: a bigger disc in front of the car's own (grooved, drilled, floating, carbon), a red caliper with a piston more each level
##   - suspension: dark coil-overs inside the wheel houses, between the chassis and the uprights
##   - wing: another plane above the car's own wing between its own end plates: higher, steeper, up to three elements.
##     The levels a car races with are its set-up's (Upgrades.with_setup), so the plane is what you picked
##   - nitro tune: blue bottles in clamped brackets, bigger each level, a second pair from level 4
## Where they go: the car's own rig["mounts"] (docs/3d-cars.md), SPOTS here for what looked better elsewhere, and what
## tools/real/car/fit_upgrades.gd measured on the car (assets/real/cars/upgrades_fit.res: how high the deck is under a bottle, how the tyre bulges,
## how far its own disc and caliper stand out): run it again after a car's body changed. tests/test_world.gd checks that each piece
## touches its car and is not inside out. A car without a realistic body has the pieces of car_parts_old.gd.
##
##   CarParts.build("racer", levels, rig, 1) -> CarKit   (rig: CarBuild.rig(id); detail 1 full, 0 light)
##   CarParts.piece("racer", 5, levels, rig, 1) -> CarKit of one part (sim/upgrades.gd's order), cached
##
## Car frame: x = left, y = up, z = forward, the origin on the road between the axles.
extends RefCounted

const Kit = preload("res://world/car_kit.gd")
const Old = preload("res://world/car_parts_old.gd")
const MESHES := "res://assets/real/cars/upgrades.res"
const FIT := "res://assets/real/cars/upgrades_fit.res"

## The parts, as sim/upgrades.gd orders them.
enum {ENGINE, TYRES, NITRO, LOOSE, WEIGHT, BLOWER, AERO, BRAKES, SPRINGS, WING, BOTTLES}

const TYRE_YELLOW := Color(1.0, 0.72, 0.16) # (sRGB)
## The sizes upgrades.py models at.
const PIPE := 0.05
const RIM := 0.2516
const DISC := 0.2
const COIL := 0.4

## What a car's mounts leave open, or what sits better elsewhere (metres in the car's frame; x is the left piece's).
##   charger  "roots" (a blower on the engine), "airbox" (an intake on each side of a fin), "airbox1" (one in the middle)
##   blower   [y, z, size, pitch (+ nose down)] its foot on the middle line; an airbox also [x, roll] of its left half
##   bottles  [[x, y, z, yaw, pitch], the second pair (level 4 on)]: fit_upgrades.gd sets them down on what is under them; a sixth
##            number `true`: exactly there; a seventh: the middle the pair stands on both sides of (0: the car's)
##   skirt    [x, y, rear z, front z] of the edge the blade is bolted to; x: where to look for it from
##   wing     {at: [y, z] of the plane's front edge, chord, side: [x, foot y, rear z, front z] of the end plates (the plane reaches from one to
##            the other; fit_upgrades.gd puts them against the car's own), posts: [[x, z]] its supports}
##   bare     true: open wheels, the coil-overs are in sight (round the car's own dampers)
##   coils    [[top x, y, z, bottom x, y, z, how thick (1)] front, rear]
##   flaps    [[x, top y, z, width, lowest y], ...] the left ones: the rear one, a front one (level 4 on). Without it fit_upgrades.gd
##            hangs them on the wheel houses' rear walls; "hub": on stays from the rear uprights (open wheels)
const SPOTS := {
	"racer": {
		"charger": "airbox", "blower": [0.775, -1.36, 1.0, 0.0],
		"bottles": [[0.47, 0.79, -1.48, 0.0, 0.0], [0.47, 0.76, -2.1, 0.0, 0.0]],
		"skirt": [1.0, 0.108, -0.80, 0.86],
		"wing": {"at": [1.40, -2.02], "chord": 0.34, "side": [0.966, 1.24, -2.44, -1.98], "posts": [[0.5, -2.02]]},
		"coils": [[0.47, 0.40, 1.27, 0.625, 0.165, 1.32, 0.72], [0.52, 0.64, -1.36, 0.60, 0.32, -1.40, 0.9]],
	},
	"thunder": {
		"charger": "roots", "blower": [0.775, 1.22, 0.92, 0.06],
		"bottles": [[0.24, 0.93, -1.96, 0.0, 0.0], [0.36, 0.815, -1.4, 0.0, 0.0]],
		"skirt": [1.09, 0.112, -1.0, 1.06],
		"wing": {"at": [1.47, -2.02], "chord": 0.34, "side": [0.976, 1.33, -2.47, -2.0], "posts": [[0.5, -2.02]]},
		"coils": [[0.625, 0.64, 1.52, 0.66, 0.262, 1.50, 0.75], [0.635, 0.70, -1.38, 0.64, 0.34, -1.41, 0.6]],
	},
	"quadra": {
		"charger": "airbox1", "blower": [0.858, 1.42, 0.9, 0.11],
		"bottles": [[0.3, 0.92, -1.3, 0.0, 0.0], [0.14, 0.92, -1.3, 0.0, 0.0]],
		"skirt": [0.865, 0.235, -0.62, 0.66],
		"wing": {"at": [1.29, -1.86], "chord": 0.28, "side": [0.7, 1.12, -2.12, -1.84], "posts": [[0.3, -1.9]]},
		"flaps": [[0.868, 0.348, -1.8185, 0.28, 0.055], [0.868, 0.338, 0.6615, 0.28, 0.055]], # (behind the car's own)
		"coils": [[0.63, 0.66, 1.256, 0.695, 0.36, 1.276, 0.8], [0.64, 0.66, -1.241, 0.70, 0.36, -1.221, 0.8]],
	},
	"kestrel": {
		"charger": "roots", "blower": [0.715, 1.02, 0.80, 0.10],
		"bottles": [[0.30, 0.80, -1.70, 0.0, 0.0], [-0.205, 0.45, -0.322, PI, 1.2, true, -0.29]], # (the deck, then the passenger's seat)
		"skirt": [0.85, 0.163, -0.78, 0.82],
		"wing": {"at": [0.97, -1.80], "chord": 0.27, "side": [0.68, 0.92, -2.09, -1.77], "posts": [[0.36, -1.86]]},
		"coils": [[0.602, 0.60, 1.25, 0.625, 0.222, 1.25, 0.62], [0.598, 0.62, -1.20, 0.602, 0.25, -1.21, 0.62]],
	},
	"dune": {
		"charger": "roots", "blower": [1.03, -1.52, 0.9, 0.0],
		"bottles": [[0.383, 1.3, -1.1, 0.0, 0.59], [0.612, 0.905, 0.03, 0.0, 0.0]],
		"skirt": [0.5, 0.345, -0.62, 0.46],
		"wing": {"at": [1.69, -0.20], "chord": 0.40, "side": [0.50, 1.655, -0.68, -0.16], "posts": [[0.397, -0.28], [0.402, -0.55]]},
		"coils": [[0.38, 0.856, 0.965, 0.56, 0.352, 1.127], [0.49, 0.917, -0.87, 0.712, 0.515, -1.10]], "bare": true, # (beside its own)
		"flaps": "hub",
	},
	"vortex": {
		"charger": "airbox", "blower": [0.785, -1.17, 0.72, 0.0, 0.335, -0.62],
		"bottles": [[0.46, 0.735, -1.62, 0.0, 0.0], [0.46, 0.735, -2.06, 0.0, 0.0]],
		"skirt": [1.075, 0.098, -1.05, 1.06],
		"wing": {"at": [1.20, -2.16], "chord": 0.30, "side": [0.957, 1.10, -2.52, -2.13], "posts": [[0.62, -2.24]], "flap": true}, # (it turns with the car's own)
		"coils": [[0.645, 0.52, 1.47, 0.70, 0.245, 1.495, 0.6], [0.655, 0.727, -1.46, 0.66, 0.285, -1.535, 0.55]],
	},
	"apex": {
		"charger": "airbox", "blower": [0.565, -0.98, 0.85, -0.33, 0.165, -0.42],
		"bottles": [[0.47, 0.655, 0.02, 0.0, 0.0], [0.69, 0.11, -0.80, 0.0, 0.0]],
		"skirt": [0.81, 0.105, -0.68, 0.50],
		"wing": {"at": [1.17, -1.96], "chord": 0.30, "side": [0.585, 1.06, -2.33, -1.92], "posts": [[0.2, -2.05]]},
		"coils": [[0.15, 0.455, 1.40, 0.55, 0.27, 1.44], [0.13, 0.47, -1.36, 0.52, 0.275, -1.41]], "bare": true,
		"flaps": "hub",
	},
	"sarthe": {
		"charger": "airbox", "blower": [0.70, -1.30, 0.8, 0.12, 0.31, -0.8],
		"bottles": [[0.47, 0.665, -1.67, 0.0, 0.0], [0.47, 0.65, -2.12, 0.0, 0.0]],
		"skirt": [1.03, 0.118, -0.9, 0.95],
		"wing": {"at": [1.20, -2.24], "chord": 0.36, "side": [0.991, 1.12, -2.66, -2.16], "posts": [[0.5, -2.36]]},
		"coils": [[0.655, 0.60, 1.53, 0.66, 0.25, 1.54, 0.6], [0.65, 0.625, -1.52, 0.66, 0.258, -1.585, 0.6]],
	},
}

static var _cache := {}
static var _meshes: Dictionary = {}
static var _fits: Dictionary = {}


# =============================================================================
# public
# =============================================================================

## Every piece of car `id`'s upgrades at `levels` (0: none of that part), `rg` its rig (CarBuild.rig).
static func build(id: String, levels: PackedInt32Array, rg: Dictionary, detail := 1) -> Kit:
	if not rg.has("eye"): # (its rig comes from the car's resource)
		return Old.build(id, levels, rg, detail)
	var kit := Bolted.new()
	for p in mini(levels.size(), BOTTLES + 1):
		if levels[p] > 0:
			kit.add_kit(piece(id, p, levels, rg, detail))
	return kit


## The piece(s) of part `p` alone, built once a car, level and detail.
static func piece(id: String, p: int, levels: PackedInt32Array, rg: Dictionary, detail := 1) -> Kit:
	if not rg.has("eye"):
		return Old.piece(id, p, levels, rg, detail)
	var k: int = levels[p] if p < levels.size() else 0
	var e: int = levels[ENGINE] if p == NITRO and levels.size() > 0 else 0 # (the collars sit on the engine's tips)
	var key := "%s:%d:%d:%d:%d" % [id, p, k, e, detail]
	if _cache.has(key):
		return _cache[key]
	var kit := Bolted.new()
	kit.light = detail == 0
	var at := mounts(id, rg)
	var f := fit(id)
	if k > 0:
		match p:
			ENGINE:
				_tips(kit, rg, k)
			TYRES:
				_bands(kit, rg, f, k)
			NITRO:
				_collars(kit, rg, k, e)
			LOOSE:
				_flaps(kit, at, rg, f, k)
			WEIGHT:
				_covers(kit, rg, f, k)
			BLOWER:
				_charger(kit, at, k)
			AERO:
				_skirts(kit, at, f, k)
			BRAKES:
				_brakes(kit, rg, f, k)
			SPRINGS:
				_coils(kit, at, k)
			WING:
				_wing(kit, at, f, k)
			BOTTLES:
				_bottles(kit, at, f, k)
	kit.finish()
	_cache[key] = kit
	return kit


## Where car `id` carries its pieces: its own rig's mounts with SPOTS over them.
static func mounts(id: String, rg: Dictionary) -> Dictionary:
	var m: Dictionary = rg.get("mounts", {}).duplicate()
	m.merge(SPOTS.get(id, {}), true)
	return m


## What fit_upgrades.gd measured on car `id`.
static func fit(id: String) -> Dictionary:
	if _fits.is_empty() and ResourceLoader.exists(FIT):
		_fits = load(FIT).get_meta("cars")
	return _fits.get(id, {})


## Where the blower of car `id` ends in front (z) at level k, for the bonnet camera; -INF: none stands on the bonnet's middle line.
static func blower_front(id: String, rg: Dictionary, k: int) -> float:
	var at := mounts(id, rg)
	var kind := String(at.get("charger", "roots"))
	if k <= 0 or kind == "airbox" or not at.has("blower") or not ResourceLoader.exists(MESHES):
		return -INF
	var b: Array = at["blower"]
	var far := -INF
	for q: Vector3 in _mesh("%s%d" % ["airbox1_" if kind == "airbox1" else kind, k])["pos"]:
		far = maxf(far, q.z)
	return float(b[1]) + far * float(b[2])


static func _mesh(name: String) -> Dictionary:
	if _meshes.is_empty():
		_meshes = load(MESHES).get_meta("parts")
	return _meshes[name]


# =============================================================================
# the wheels: painted tyres, covers, brakes
# =============================================================================

## A wheel's frame: +x is its outside; the right ones are turned round.
static func _wheel_frame(wd: Dictionary) -> Transform3D:
	var c: Vector3 = wd["c"]
	return Transform3D(Basis(Vector3.UP, 0.0 if c.x > 0.0 else PI), c)


## A measured curve [[r, x], ...] at r.
static func _curve(c: PackedVector2Array, r: float) -> float:
	if c.is_empty():
		return 0.0
	for i in range(1, c.size()):
		if r <= c[i].x:
			return lerpf(c[i - 1].y, c[i].y, clampf((r - c[i - 1].x) / maxf(c[i].x - c[i - 1].x, 1e-6), 0.0, 1.0))
	return c[c.size() - 1].y


## Yellow paint on the tyres' sides: two arcs at the rim that meet at 5, two more at the shoulder that meet at 10.
static func _bands(kit: Bolted, rg: Dictionary, f: Dictionary, k: int) -> void:
	for i in rg["wheels"].size():
		var wd: Dictionary = rg["wheels"][i]
		var m: Dictionary = f["wheels"][0 if wd["front"] else 1]
		var tyre: PackedVector2Array = m["tyre"]
		var r0: float = tyre[0].x
		var side: float = float(wd["r"]) - r0
		var xf := _wheel_frame(wd)
		_arcs(kit, tyre, xf, Kit.SPIN0 + i, r0 + side * 0.075, r0 + side * (0.165 + 0.004 * k), deg_to_rad(18.0 + 36.0 * (mini(k, 5) - 1)) if k < 5 else PI)
		if k > 5:
			_arcs(kit, tyre, xf, Kit.SPIN0 + i, r0 + side * 0.70, r0 + side * (0.755 + 0.006 * (k - 5)), deg_to_rad(20.0 + 36.0 * (k - 6)) if k < 10 else PI)


## Two arcs on a tyre's side from radius r0 to r1, `span` radians each, their middles in front of and behind the hub.
static func _arcs(kit: Bolted, tyre: PackedVector2Array, xf: Transform3D, bone: int, r0: float, r1: float, span: float) -> void:
	var step := deg_to_rad(15.0 if kit.light else 7.5)
	var rows := 2
	var n := maxi(2, ceili(span / step))
	for half in 2:
		var pos := PackedVector3Array()
		var nor := PackedVector3Array()
		var idx := PackedInt32Array()
		for j in n + 1:
			var a := half * PI + (float(j) / n - 0.5) * span
			for q in rows:
				var r := lerpf(r0, r1, float(q) / (rows - 1))
				var slope := (_curve(tyre, r + 0.004) - _curve(tyre, r - 0.004)) / 0.008
				var d := Vector3(0, sin(a), cos(a))
				var nn := (Vector3.RIGHT - d * slope).normalized()
				pos.append(xf * (d * r + Vector3.RIGHT * _curve(tyre, r) + nn * 0.0012))
				nor.append(xf.basis * nn)
				if j < n and q < rows - 1:
					var c := j * rows + q
					idx.append_array([c, c + 1, c + rows, c + 1, c + rows + 1, c + rows])
		kit.put_raw(pos, nor, TYRE_YELLOW, 12, idx, bone) # (12: car_real.gdshader's satin)


static func _covers(kit: Bolted, rg: Dictionary, f: Dictionary, k: int) -> void:
	for i in rg["wheels"].size():
		var wd: Dictionary = rg["wheels"][i]
		var face: PackedVector2Array = f["wheels"][0 if wd["front"] else 1]["face"]
		var s := float(wd["r"]) * 0.68 / RIM
		kit.put(_mesh("cover%d" % k), Transform3D(Basis.from_scale(Vector3(1.0, s, s)), Vector3.ZERO), Kit.SPIN0 + i,
			func(p: Vector3) -> Vector3: return Vector3(_curve(face, Vector2(p.y, p.z).length()), 0, 0), _wheel_frame(wd))


## A disc just in front of the car's own and as much bigger as the rim lets it be; the caliper over the car's own.
static func _brakes(kit: Bolted, rg: Dictionary, f: Dictionary, k: int) -> void:
	for i in rg["wheels"].size():
		var wd: Dictionary = rg["wheels"][i]
		var m: Dictionary = f["wheels"][0 if wd["front"] else 1]
		var xf := _wheel_frame(wd)
		var room: float = m["barrel"]
		var r := lerpf(minf(float(m["disc_r"]) + 0.001, room - 0.012), room - 0.006, (k - 1) / 4.0)
		var x: float = float(m["disc_x"]) + 0.002
		kit.put(_mesh("disc%d" % k), xf * Transform3D(Basis.from_scale(Vector3(1.0, r / DISC, r / DISC)), Vector3(x, 0, 0)), Kit.SPIN0 + i)
		var s := minf(maxf(float(m["caliper_r"]) + 0.0008, r + 0.010), room - 0.0008) / 0.224
		var deep := clampf((float(m["caliper_x"]) + 0.002 - x) / 0.0345, 0.7, 1.35)
		var phi: float = m["caliper_a"]
		if xf.basis.x.x < 0.0:
			phi = PI - phi
		kit.put(_mesh("caliper%d" % k), xf * Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - phi) * Basis.from_scale(Vector3(deep, s, s)), Vector3(x, 0, 0)), Kit.UPRIGHT0 + i)


# =============================================================================
# the tail pipes
# =============================================================================

## The tip of a tail pipe at engine level `e`: [its radius for a pipe of 1, how much further back it ends] (upgrades.py tip_radius).
static func _tip(e: int) -> Vector2:
	if e == 0:
		return Vector2(1.0, 0.0)
	return Vector2(1.12 + 0.1 * mini(e, 3) + 0.03 * maxi(e - 3, 0), 0.03 * mini(e, 3) + 0.005 * maxi(e - 3, 0))


## The mouth of tail pipe `nz` with a tip of engine level e. Pipes that end side by side: bigger tips are moved apart, as far as their pipe
## still ends inside them.
static func _mouth(rg: Dictionary, nz: Array, e: int) -> Vector3:
	var at: Vector3 = nz[0]
	var r: float = nz[1] * _tip(e).x
	var push := Vector3.ZERO
	for o: Array in rg["nozzles"]:
		var d: Vector3 = at - o[0]
		d.z = 0.0
		if d.length() > 0.001:
			push += d.normalized() * clampf(r * 1.2 + 0.004 - d.length() * 0.5, 0.0, r - float(nz[1]) - 0.001)
	return at + push - Vector3(0, 0, _tip(e).y)


static func _tips(kit: Bolted, rg: Dictionary, k: int) -> void:
	for nz: Array in rg["nozzles"]:
		var q: float = nz[1] / PIPE
		kit.put(_mesh("tip%d" % k), Transform3D(Basis.from_scale(Vector3(q, q, 1.0)), _mouth(rg, nz, k)), Kit.BODY)


static func _collars(kit: Bolted, rg: Dictionary, k: int, e: int) -> void:
	for nz: Array in rg["nozzles"]:
		var q: float = nz[1] * _tip(e).x / PIPE
		kit.put(_mesh("collar%d" % k), Transform3D(Basis.from_scale(Vector3(q, q, 1.0)), _mouth(rg, nz, e)), Kit.BODY)


# =============================================================================
# on the body
# =============================================================================

static func _flaps(kit: Bolted, at: Dictionary, rg: Dictionary, f: Dictionary, k: int) -> void:
	if at.get("flaps") is String:
		_hub_flaps(kit, rg, k)
		return
	var spots: Array = at.get("flaps", f.get("flaps", []))
	for i in spots.size():
		if i > 0 and k < 4:
			break
		var s: Array = spots[i]
		var high := minf(1.0, (float(s[1]) - float(s[4])) / 0.36)
		for sx: float in [1.0, -1.0]:
			kit.put(_mesh("flap%d" % k), Transform3D(Basis.from_scale(Vector3(float(s[3]) / 0.342, high, 1.0)), Vector3(sx * s[0], s[1], s[2])), Kit.BODY)


## Behind the rear wheels of a car without wheel houses: on two stays from the upright, so they rise and fall with the wheel.
static func _hub_flaps(kit: Bolted, rg: Dictionary, k: int) -> void:
	for i in [2, 3]:
		var wd: Dictionary = rg["wheels"][i]
		var c: Vector3 = wd["c"]
		var sx := signf(c.x)
		var r: float = wd["r"]
		var w: float = wd["w"]
		var top := Vector3(c.x, c.y + 0.02, c.z - r - 0.035)
		kit.put(_mesh("flap%d" % k), Transform3D(Basis.from_scale(Vector3((w + 0.02) / 0.342, minf(1.0, (top.y - 0.075) / 0.36), 1.0)), top), Kit.UPRIGHT0 + i)
		var inner := absf(c.x) - w * 0.5
		for y: float in [0.10, -0.08]:
			var a := Vector3(sx * (inner + 0.03), c.y + y, c.z)
			var b := Vector3(sx * (inner - 0.03), c.y + y * 0.5, c.z - r * 0.72)
			_rod(kit, a, b, 2.2, Kit.UPRIGHT0 + i)
			_rod(kit, b, top + Vector3(-sx * w * 0.42, -0.006, -0.004), 2.2, Kit.UPRIGHT0 + i)


## A round bar from a to b, `thick` times the rod's 4.2 mm radius.
static func _rod(kit: Bolted, a: Vector3, b: Vector3, thick: float, bone: int) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.UP).normalized()
	kit.put(_mesh("rod"), Transform3D(Basis(x * thick, b - a, x.cross(y) * thick), (a + b) * 0.5), bone)


static func _charger(kit: Bolted, at: Dictionary, k: int) -> void:
	var b: Array = at["blower"]
	var kind: String = at.get("charger", "roots")
	var turn := Basis(Vector3.RIGHT, b[3])
	var size := Basis.from_scale(Vector3.ONE * float(b[2]))
	if kind != "airbox":
		kit.put(_mesh("%s%d" % ["airbox1_" if kind == "airbox1" else kind, k]), Transform3D(turn * size, Vector3(0, b[0], b[1])), Kit.BODY)
		return
	var x: float = b[4] if b.size() > 4 else 0.0
	var roll: float = b[5] if b.size() > 5 else 0.0
	for sx: float in [1.0, -1.0]:
		kit.put(_mesh("airbox%d%s" % [k, "" if sx > 0.0 else "r"]), Transform3D(turn * Basis(Vector3.BACK, sx * roll) * size, Vector3(sx * x, b[0], b[1])), Kit.BODY)


## The blade follows the sill it is bolted to; the fins stand on it, turned out a little; thin stays hold it from level 3.
static func _skirts(kit: Bolted, at: Dictionary, f: Dictionary, k: int) -> void:
	var s: Array = at["skirt"]
	var sill: PackedVector2Array = f["sill"] # [z, x]
	var mid: float = (float(s[2]) + float(s[3])) * 0.5
	var l: float = (float(s[3]) - float(s[2])) * (0.76 + 0.048 * k)
	var y: float = s[1]
	for side in 2:
		var sx := 1.0 - 2.0 * side
		kit.put(_mesh("skirt%d%s" % [k, "" if side == 0 else "r"]), Transform3D(Basis.from_scale(Vector3(1, 1, l)), Vector3(0, y, mid)), Kit.BODY,
			func(p: Vector3) -> Vector3: return Vector3(sx * _curve(sill, p.z), 0, 0))
		var wide := 0.040 + 0.005 * k
		for i in k + 1:
			var z := mid + (float(i) / k - 0.5) * l * 0.78
			var x := _curve(sill, z) + wide * 0.44
			kit.put(_mesh("fin%d" % k), Transform3D(Basis(Vector3.UP, sx * -0.13), Vector3(sx * x, y + 0.002, z)), Kit.BODY)


static func _coils(kit: Bolted, at: Dictionary, k: int) -> void:
	var c: Array = at["coils"]
	for i in 4:
		var q: Array = c[i / 2]
		var sx := 1.0 if i % 2 == 0 else -1.0
		var top := Vector3(sx * q[0], q[1], q[2])
		var low := Vector3(sx * q[3], q[4], q[5])
		var y := (top - low).normalized()
		var x := y.cross(Vector3.BACK).normalized()
		var thick: float = q[6] if q.size() > 6 else 1.0
		kit.put(_mesh("coil%d" % k), Transform3D(Basis(x * thick, y * ((top - low).length() / COIL), x.cross(y) * thick), low), Kit.BODY, Callable(), Transform3D.IDENTITY, Kit.UPRIGHT0 + i, top, low)


## The plane between end plates of its own, bolted to the outside of the car's.
static func _wing(kit: Bolted, at: Dictionary, f: Dictionary, k: int) -> void:
	var w: Dictionary = at["wing"]
	var bone: int = Kit.FLAP if w.get("flap", false) else Kit.BODY
	var side: Array = w["side"]
	var x: float = f.get("plate", side[0])
	var span: float = x * 2.0 - 0.003 if x > 0.0 else w["span"]
	var chord: float = w["chord"]
	var foot: float = side[1]
	var y: float = float(w["at"][0]) + 0.012 * (k - 1)
	var top: float = y + chord * [0.19, 0.26, 0.42, 0.48, 0.62][k - 1] + 0.012
	kit.put(_mesh("wing%d" % k), Transform3D(Basis.from_scale(Vector3(span, chord, chord)), Vector3(0, y, w["at"][1])), bone)
	var long: float = float(side[3]) - float(side[2])
	for sx: float in [1.0, -1.0]:
		kit.put(_mesh("plate%d" % k), Transform3D(Basis.from_scale(Vector3(1.0, top - foot, long)), Vector3(sx * x, foot, side[3])), bone)
		var s := long * 0.92
		kit.put(_mesh("wname"), Transform3D(Basis(Vector3.UP, 0.0 if sx > 0.0 else PI) * Basis.from_scale(Vector3(1, s, s)), Vector3(sx * (x + 0.0048), foot + (top - foot) * 0.42, (float(side[2]) + float(side[3])) * 0.5 - long * 0.03)), bone)
	var stands: Array = f.get("posts", [])
	for i in stands.size():
		var stand: Transform3D = stands[i]
		var p := stand.origin
		var a := 0.10 + 0.035 * k
		var under: float = y + (float(w["at"][1]) - p.z) * tan(a) - chord * 0.045
		for sx: float in [1.0, -1.0]:
			kit.put(_mesh("pylon"), Transform3D(Basis.from_scale(Vector3(1, under - p.y + 0.012, 1)), Vector3(sx * p.x, p.y - 0.006, p.z)), bone)
			kit.put(_mesh("foot"), _on_side(stand, sx), bone)


static func _bottles(kit: Bolted, at: Dictionary, f: Dictionary, k: int) -> void:
	var spots: Array = f["bottles"]
	for i in spots.size():
		if i > 0 and k < 4:
			break
		var n := k if i == 0 else k - 2 # (the second pair comes with level 4, two sizes behind)
		var q: Transform3D = spots[i]
		for sx: float in [1.0, -1.0]:
			var xf := _on_side(q, sx)
			if sx < 0.0:
				xf.origin.x += 2.0 * float((f["middles"] as Array)[i])
			kit.put(_mesh("bottle%d" % n), xf, Kit.BODY)


## A place on the left as it is on the right (sx -1): what stands there is turned, not mirrored, so that its lettering reads.
static func _on_side(q: Transform3D, sx: float) -> Transform3D:
	if sx > 0.0:
		return q
	var b := q.basis
	return Transform3D(Basis(Vector3(b.x.x, -b.x.y, -b.x.z), Vector3(-b.y.x, b.y.y, b.y.z), Vector3(-b.z.x, b.z.y, b.z.z)), Vector3(-q.origin.x, q.origin.y, q.origin.z))


# =============================================================================
# the kit
# =============================================================================

## A CarKit that is put together from ready meshes: what to_mesh() needs is kept, so that another level only strings arrays together.
class Bolted extends "res://world/car_kit.gd":
	var light := false
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var atlas := PackedFloat32Array()
	var far := PackedInt32Array() # fewer triangles for a distance (Godot's winding)

	## Puts mesh `m` (an entry of upgrades.res) at `xf` on bone `bone`. bend: what to add to a corner, after `xf`, before `then`;
	## bone2: the bone at `b` when it is blended from `a` (all `bone`) to `b`.
	func put(m: Dictionary, xf: Transform3D, bone: int, bend := Callable(), then := Transform3D.IDENTITY, bone2 := -1, a := Vector3.ZERO, b := Vector3.ZERO) -> void:
		if light:
			m = m["low"]
		var far_idx: PackedInt32Array = m["idx" if light else "far"]
		var p: PackedVector3Array = xf * (m["pos"] as PackedVector3Array)
		var n: PackedVector3Array = Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (m["nor"] as PackedVector3Array)
		if bend.is_valid():
			for i in p.size():
				p[i] += bend.call(p[i])
			p = then * p
			n = Transform3D(then.basis, Vector3.ZERO) * n
		var s := pos.size()
		pos.append_array(p)
		nor.append_array(n)
		col.append_array(m["col"])
		kind.append_array(m["kind"])
		atlas.append_array(m["atlas"])
		for i in m["idx"]:
			idx.append(s + i)
		for i in far_idx:
			far.append(s + i)
		if bone2 < 0:
			_one_bone(p.size(), bone)
			return
		var ab := b - a
		var len2 := ab.length_squared()
		for q in p:
			var t := smoothstep(0.2, 0.8, clampf((q - a).dot(ab) / len2, 0.0, 1.0))
			bones.append_array([bone, bone2, 0, 0])
			weights.append_array([1.0 - t, t, 0.0, 0.0])

	## Adds plain triangles in one colour (sRGB).
	func put_raw(p: PackedVector3Array, n: PackedVector3Array, c: Color, k: int, tri: PackedInt32Array, bone: int) -> void:
		var s := pos.size()
		pos.append_array(p)
		nor.append_array(n)
		for i in p.size():
			col.append(c)
			kind.append(k)
			atlas.append(0.0)
			atlas.append(0.0)
		for i in tri:
			idx.append(s + i)
			far.append(s + i)
		_one_bone(p.size(), bone)

	func _one_bone(n: int, bone: int) -> void:
		var bb := PackedInt32Array([bone, 0, 0, 0])
		var ww := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
		while bb.size() < n * 4: # (doubling: a hundred times quicker than one by one)
			bb.append_array(bb)
			ww.append_array(ww)
		bones.append_array(bb.slice(0, n * 4))
		weights.append_array(ww.slice(0, n * 4))

	## The rest positions for the shader, once everything is in; the triangles in the web's winding, as every CarKit's.
	func finish() -> void:
		uv.resize(pos.size())
		uv2.resize(pos.size())
		for i in pos.size():
			var p := pos[i]
			uv[i] = Vector2(p.x, p.z)
			uv2[i] = Vector2(kind[i], p.y)
		idx.reverse()

	func add_kit(o: RefCounted) -> void:
		var s := pos.size()
		pos.append_array(o.pos)
		nor.append_array(o.nor)
		col.append_array(o.col)
		kind.append_array(o.kind)
		bones.append_array(o.bones)
		weights.append_array(o.weights)
		uv.append_array(o.uv)
		uv2.append_array(o.uv2)
		atlas.append_array(o.atlas)
		if s == 0:
			idx = o.idx.duplicate()
			far = o.far.duplicate()
			return
		var n := idx.size()
		idx.resize(n + o.idx.size())
		for i in o.idx:
			idx[n] = s + i
			n += 1
		n = far.size()
		far.resize(n + o.far.size())
		for i in o.far:
			far[n] = s + i
			n += 1

	func to_mesh(skinned: bool) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		if pos.is_empty():
			return mesh
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = pos
		a[Mesh.ARRAY_NORMAL] = nor
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_CUSTOM0] = atlas
		if skinned:
			a[Mesh.ARRAY_BONES] = bones
			a[Mesh.ARRAY_WEIGHTS] = weights
		var out := idx.duplicate()
		out.reverse()
		a[Mesh.ARRAY_INDEX] = out
		var lods := {}
		if not light and far.size() < idx.size():
			lods[0.004] = far # (from about 6 m on)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		return mesh
