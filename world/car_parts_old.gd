## car_parts_old.gd
## ------------------------------------------------------------------
## The upgrades' pieces of the cars that have no realistic body yet (assets/real/cars/<car>.res): car_parts.gd asks here for them.
## To be deleted with the last of those cars.
##
## (v7.4.0; the first five parts were in car_build.gd since v6.11) What a car's upgrades (sim/upgrades.gd) look
## like: every part has a piece of its own on the car, and each level makes it bigger or adds to it. They are one
## more skinned kit (world/car_kit.gd) drawn with the car's material (CarModel.upgrade_mesh), so they show in the
## garage, on the car page and its tiles, and in a race:
##   - engine: polished exhaust tips, a size up and a little further out each level
##   - tyres: a yellow ring on every tyre's sidewall, wider each level
##   - nitro: blue bands round the tail pipes, one a level up to 4, then thicker until they meet as a sleeve
##   - loose grip: mud flaps behind the rear wheels (cars with wheel arches and without flaps of their own)
##   - weight: a carbon cover over every wheel's hub, bigger each level
##   - supercharger: a ribbed blower with a scoop on top, over the engine (through the bonnet, or behind the
##     cabin of the cars with the engine there): longer, taller, more ribs, a wider mouth
##   - aero tune: skirts along the sills with small upright fins on them, one a level, longer and deeper
##   - brakes: a bright drilled disc behind every wheel's spokes, bigger each level, in a red caliper that
##     reaches further round it and has one more piston each level
##   - suspension: a purple coil-over at every wheel, a thicker spring each level, with a gas bottle from 3 on
##   - wing: a plane above the car's own rear wing (on posts where it has none), higher and steeper each level.
##     The levels a car races with are its set-up's (Upgrades.with_setup), so the plane is what you picked
##   - nitro tune: blue nitro bottles strapped to the car, bigger each level, a second pair from level 4
## Levels 4-10 of the first five grow in small steps, so the tips stay on the car and the rings on the tyre.
## PLACES says where the newer pieces sit on each car: every car has the engine, the sills and the rear deck
## somewhere else. tests/test_world.gd checks that each piece touches its car and is not inside out.
##
##   CarPartsOld.build("racer", levels, rig, 1) -> CarKit   (rig: CarBuild.rig(id); detail 1 full, 0 light)
##   CarPartsOld.piece("racer", 5, levels, rig, 1) -> CarKit of one part (sim/upgrades.gd's order), cached
##
## Car frame: x = left, y = up, z = forward, the origin on the road between the axles.
extends RefCounted

const Geo = preload("res://world/geo.gd")
const Shapes = preload("res://world/car_shapes.gd")
const Kit = preload("res://world/car_kit.gd")
const Themes = preload("res://world/themes.gd")

## The parts, as sim/upgrades.gd orders them.
enum {ENGINE, TYRES, NITRO, LOOSE, WEIGHT, BLOWER, AERO, BRAKES, SPRINGS, WING, BOTTLES}

## Bare alloy: the kit's half-metal finish (METAL mirrors its surroundings, which are dark in the garage).
const ALLOY := Kit.CARBON
## The pieces' own colours (0xRRGGBB): each part keeps its colour on every car.
const STEEL := 0xd9dde4
const NITRO_BLUE := 0x2f8cff
const TYRE_YELLOW := 0xffc83d
const BRAKE_RED := 0xf0261c
const SPRING_PURPLE := 0x9b4dff
const BRASS := 0xe0ac48
const RUBBER := 0x0d0d0f

## Where each car carries them (metres in the car's own frame, not stretched like its shape). x is the left
## piece's; everything but the blower and the wing is there on both sides.
##   blower   [y, z, size, pitch]: the foot of the supercharger on the middle line
##   bottles  [x, y, z, yaw, pitch] of the nitro bottles' middle: the first pair, the second (level 4 on)
##   coils    [x, y, z of the top, x, y, z of the bottom] of a coil-over: the front one, the rear one; a last
##            `true`: it stands up through the bodywork, its top joined to the other side's by a brace (none at
##            all on a car whose own are in the open: they get the spring)
##   skirt    [x, top y, rear z, front z] of the sill the skirt hangs from
##   wing     {at: [y, z] of the plane's front edge at level 0, span, chord, side: [x, foot y, rear z, front z]
##            of the end plates, kind: their colour, bone, posts: [[x, foot y, z]] where it stands on its own}
const PLACES := {
	"racer": {
		"blower": [0.80, -1.44, 1.0, 0.0],
		"bottles": [[0.47, 0.79, -1.48, 0.0, 0.0], [0.47, 0.76, -2.1, 0.0, 0.0]],
		"coils": [[0.64, 0.84, 1.2, 0.25, 0.62, 1.2], [0.64, 0.93, -1.79, 0.2, 0.87, -1.79]],
		"skirt": [0.9, 0.23, -0.95, 1.0],
		"wing": {"at": [1.3, -2.02], "span": 1.9, "chord": 0.34, "side": [0.97, 1.28, -2.42, -1.98], "kind": Kit.PAINT},
	},
	"kestrel": {
		"blower": [0.52, 1.1, 0.9, 0.0],
		"bottles": [[0.45, 0.73, -1.08, 0.0, 0.0], [0.45, 0.715, -1.55, 0.0, 0.0]],
		"coils": [[0.64, 0.79, 1.2, 0.27, 0.555, 1.2], [0.62, 0.83, -1.83, 0.2, 0.79, -1.83]],
		"skirt": [0.85, 0.22, -0.84, 0.88],
		"wing": {"at": [0.9, -1.6], "span": 1.34, "chord": 0.3, "side": [0.67, 0.88, -1.94, -1.58], "kind": Kit.PAINT, "posts": [[0.36, 0.7, -1.66]]},
	},
	"thunder": {
		"blower": [0.56, 1.2, 1.1, 0.0],
		"bottles": [[0.48, 0.77, -1.55, 0.0, 0.0], [0.26, 0.74, -2.12, 0.0, 0.0]],
		"coils": [[0.66, 0.8, 1.2, 0.3, 0.615, 1.2], [0.66, 0.89, -2.02, 0.5, 0.77, -2.3]],
		"skirt": [0.93, 0.23, -0.98, 1.08],
		"wing": {"at": [1.4, -1.94], "span": 2.06, "chord": 0.38, "side": [1.05, 1.38, -2.42, -1.9], "kind": Kit.PAINT},
	},
	"drifter": {
		"blower": [0.67, 1.08, 1.0, 0.0],
		"bottles": [[0.7, 0.965, -1.12, 0.0, 0.0], [0.84, 0.97, -1.12, 0.0, 0.0]],
		"coils": [[0.65, 0.935, 1.25, 0.27, 0.665, 1.25], [0.66, 0.95, -1.93, 0.24, 0.915, -1.93]],
		"skirt": [0.87, 0.33, -0.85, 0.9],
		"wing": {"at": [1.5, -1.5], "span": 1.2, "chord": 0.3, "side": [0.6, 1.45, -1.84, -1.44], "kind": Kit.ACCENT},
	},
	"dune": {
		"blower": [1.05, -1.52, 0.95, 0.0],
		"bottles": [[0.5, 1.26, -1.38, 0.0, 0.61], [0.56, 0.94, -0.36, 0.0, 0.0]],
		"coils": [],
		"skirt": [0.49, 0.42, -0.72, 0.72],
		"wing": {"at": [1.7, -0.12], "span": 1.1, "chord": 0.6, "side": [0.55, 1.66, -0.8, -0.08], "kind": Kit.PAINT, "posts": [[0.41, 1.56, -0.2], [0.41, 1.6, -0.7]]},
	},
	"vortex": {
		"blower": [0.71, -1.7, 1.1, 0.0],
		"bottles": [[0.5, 0.69, -1.5, 0.0, 0.0], [0.25, 0.68, -2.3, 0.0, 0.0]],
		"coils": [[0.66, 0.745, 1.25, 0.26, 0.545, 1.25], [0.64, 0.82, -2.05, 0.46, 0.735, -2.35]],
		"skirt": [0.95, 0.2, -1.1, 1.08],
		"wing": {"at": [1.21, -2.3], "span": 2.08, "chord": 0.36, "side": [1.06, 1.19, -2.67, -2.24], "kind": Kit.PAINT, "bone": Kit.FLAP},
	},
	"apex": {
		"blower": [0.87, -1.22, 0.64, 0.34],
		"bottles": [[0.6, 0.56, -0.12, 0.0, 0.0], [0.46, 0.57, -0.3, 0.0, 0.0]],
		"coils": [[0.07, 0.715, 1.02, 0.17, 0.635, 1.38], [0.12, 0.78, -1.5, 0.22, 0.5, -1.7]],
		"skirt": [0.6, 0.2, -1.0, 0.72],
		"wing": {"at": [1.11, -1.98], "span": 1.16, "chord": 0.32, "side": [0.595, 1.09, -2.36, -1.92], "kind": Kit.ACCENT},
	},
	"quadra": {
		"blower": [0.89, 1.14, 1.0, 0.0],
		"bottles": [[0.74, 0.89, -1.18, 0.0, 0.0], [0.89, 0.89, -1.18, 0.0, 0.0]],
		"coils": [[0.46, 1.09, 1.5, 0.58, 0.85, 1.5, true], [0.5, 1.12, -1.86, 0.6, 0.88, -1.86, true]],
		"skirt": [0.76, 0.38, -0.7, 0.75],
		"wing": {"at": [1.26, -1.74], "span": 1.5, "chord": 0.36, "side": [0.75, 1.23, -2.12, -1.7], "kind": Kit.ACCENT},
	},
	"sarthe": {
		"blower": [0.72, -1.58, 1.05, 0.0],
		"bottles": [[0.5, 0.715, -1.5, 0.0, 0.0], [0.25, 0.725, -2.18, 0.0, 0.0]],
		"coils": [[0.66, 0.76, 1.3, 0.25, 0.485, 1.3], [0.64, 0.84, -2.1, 0.46, 0.775, -2.4]],
		"skirt": [0.95, 0.2, -1.14, 1.12],
		"wing": {"at": [1.16, -2.38], "span": 2.02, "chord": 0.36, "side": [1.02, 1.14, -2.78, -2.32], "kind": Kit.ACCENT},
	},
}

static var _cache := {}


# =============================================================================
# public
# =============================================================================

## Every piece of car `id`'s upgrades at `levels` (0: none of that part), `rg` its rig (CarBuild.rig).
static func build(id: String, levels: PackedInt32Array, rg: Dictionary, detail := 1) -> Kit:
	var kit := Kit.new()
	for p in mini(levels.size(), BOTTLES + 1):
		if levels[p] > 0:
			kit.add_kit(piece(id, p, levels, rg, detail))
	return kit


## The piece(s) of part `p` alone, built once a car, level and detail.
static func piece(id: String, p: int, levels: PackedInt32Array, rg: Dictionary, detail := 1) -> Kit:
	var k: int = levels[p] if p < levels.size() else 0
	var e: int = levels[ENGINE] if p == NITRO and levels.size() > 0 else 0 # (the bands sit on the engine's tips)
	var key := "%s:%d:%d:%d:%d" % [id, p, k, e, detail]
	if _cache.has(key):
		return _cache[key]
	var kit := Kit.new()
	var s := Shapes.shape_of(id)
	var at: Dictionary = PLACES.get(id, PLACES["racer"])
	if k > 0:
		match p:
			ENGINE:
				_tips(kit, s, k, detail)
			TYRES:
				_rings(kit, rg, k, detail)
			NITRO:
				_bands(kit, s, k, e, detail)
			LOOSE:
				_flaps(kit, s, rg)
			WEIGHT:
				_covers(kit, rg, k, detail)
			BLOWER:
				_blower(kit, at["blower"], k, detail)
			AERO:
				_skirts(kit, at["skirt"], k, detail)
			BRAKES:
				_brakes(kit, rg, k, detail)
			SPRINGS:
				_springs(kit, s, rg, at["coils"], k, detail)
			WING:
				_wing(kit, at["wing"], k)
			BOTTLES:
				_bottles(kit, at["bottles"], k, detail)
	_cache[key] = kit
	return kit


static func _lin(hex: int) -> Color:
	return Themes.lin(hex)


## A wheel laid out facing +x (the outside of a left wheel) at its place, turned round for the right side.
static func _wheel_frame(wd: Dictionary) -> Transform3D:
	var c: Vector3 = wd["c"]
	return Transform3D(Basis(Vector3.UP, 0.0 if c.x > 0.0 else PI), c)


# =============================================================================
# the first five parts
# =============================================================================

## The tip of a tail pipe of radius `r` at engine level `e`: [its radius, how much further back it ends].
static func _tip(r: float, e: int) -> Vector2:
	if e == 0:
		return Vector2(r, 0.0)
	return Vector2(r * (1.12 + 0.1 * mini(e, 3) + 0.03 * maxi(e - 3, 0)), 0.03 * mini(e, 3) + 0.005 * maxi(e - 3, 0))


static func _tips(kit: Kit, s: Dictionary, k: int, detail: int) -> void:
	var seg := 14 if detail else 8
	for nz: Array in Shapes.nozzles(s):
		var ep: Vector3 = nz[0]
		var t := _tip(nz[1], k)
		var r := t.x
		var back := t.y
		kit.add(Geo.cylinder(r, r * 1.04, 0.16, seg, 1, true).rotate_x(PI / 2.0).translate(ep.x, ep.y, ep.z + 0.08 - back), Kit.METAL, Kit.BODY, _lin(STEEL))
		kit.add(Geo.cylinder(r * 0.8, r * 0.8, 0.15, seg, 1, false).rotate_x(PI / 2.0).translate(ep.x, ep.y, ep.z + 0.085 - back), Kit.CARBON, Kit.BODY, _lin(0x050506))
		kit.add(Geo.ring(r * 0.8, r, seg).rotate_y(PI).translate(ep.x, ep.y, ep.z - back), Kit.METAL, Kit.BODY, _lin(0xeef1f5))


static func _bands(kit: Kit, s: Dictionary, k: int, e: int, detail: int) -> void:
	var seg := 14 if detail else 8
	for nz: Array in Shapes.nozzles(s):
		var ep: Vector3 = nz[0]
		var t := _tip(nz[1], e)
		var band := 0.009 + 0.0013 * maxi(k - 4, 0) # (thicker from level 5, a sleeve at 10)
		for i in mini(k, 4):
			kit.add(Geo.torus(t.x + band - 0.003, band, 6 if detail else 4, seg).translate(ep.x, ep.y, ep.z - t.y + 0.025 + 0.035 * i), Kit.GLOSS, Kit.BODY, _lin(NITRO_BLUE))


static func _rings(kit: Kit, rg: Dictionary, k: int, detail: int) -> void:
	for i in rg["wheels"].size():
		var wd: Dictionary = rg["wheels"][i]
		var r0: float = wd["r"] * 0.745
		var w := 0.012 + 0.008 * mini(k, 3) + 0.003 * maxi(k - 3, 0)
		if rg.has("eye"): # (v8: a realistic tyre's lettering stays clear: a finer line at the rim's edge)
			r0 = wd["r"] * 0.7
			w = 0.006 + 0.004 * mini(k, 3) + 0.001 * maxi(k - 3, 0)
		kit.add(Geo.ring(r0, r0 + w, (56 if rg.has("eye") else 28) if detail else 16).rotate_y(PI / 2.0).translate(wd["w"] / 2.0 + 0.004, 0, 0).xform(_wheel_frame(wd)), Kit.GLOSS, Kit.SPIN0 + i, _lin(TYRE_YELLOW))


static func _covers(kit: Kit, rg: Dictionary, k: int, detail: int) -> void:
	for i in rg["wheels"].size():
		var wd: Dictionary = rg["wheels"][i]
		var r1: float = wd["r"] * (0.2 + 0.05 * mini(k, 3) + 0.012 * maxi(k - 3, 0))
		kit.add(Geo.ring(0.012, r1, (40 if rg.has("eye") else 20) if detail else 12).rotate_y(PI / 2.0).translate(wd["w"] / 2.0 + 0.006, 0, 0).xform(_wheel_frame(wd)), Kit.CARBON, Kit.SPIN0 + i, _lin(0x0b0c0f))


static func _flaps(kit: Kit, s: Dictionary, rg: Dictionary) -> void:
	if not s["fenders"] or s["mudflaps"]:
		return
	for wd: Dictionary in rg["wheels"]:
		if wd["front"]:
			continue
		var c: Vector3 = wd["c"]
		var w: float = wd["w"] * 0.92
		var h: float = wd["r"] * 0.8
		var z: float = c.z - wd["r"] - 0.07
		kit.add(Geo.box(w, h, 0.02).translate(c.x, 0.07 + h / 2.0, z), Kit.MATTE, Kit.BODY, _lin(0x17181b))
		kit.add(Geo.box(w, 0.045, 0.024).translate(c.x, 0.07 + 0.03, z), Kit.ACCENT, Kit.BODY)


# =============================================================================
# the supercharger
# =============================================================================

## Laid out with its foot at the origin (y up, z forward), then set on the car: a base plate, the case with ribs
## round it between two end plates, a pulley and its belt in front, and the scoop with its throttle plates.
static func _blower(kit: Kit, at: Array, k: int, detail: int) -> void:
	var size: float = at[2]
	var xf := Transform3D(Basis(Vector3.RIGHT, at[3]) * Basis.from_scale(Vector3.ONE * size), Vector3(0, at[0], at[1]))
	var B := Kit.BODY
	var w := 0.21 + 0.022 * k
	var h := 0.085 + 0.017 * k
	var l := 0.25 + 0.035 * k
	kit.add(Geo.box(w + 0.07, 0.09, l + 0.05).translate(0, -0.025, 0).xform(xf), Kit.CARBON, B, _lin(0x1c1e23))
	kit.add(_slice(w, h, l, detail).translate(0, 0.02, 0).xform(xf), ALLOY, B, _lin(0x7f8693))
	var ribs := 3 + k if detail else 3
	for i in ribs:
		var z := lerpf(-l * 0.5 + 0.045, l * 0.5 - 0.045, float(i) / (ribs - 1))
		kit.add(_slice(w + 0.022, h + 0.012, 0.012, detail).translate(0, 0.02, z).xform(xf), ALLOY, B, _lin(0xb4bac5))
	for sz: float in [1.0, -1.0]:
		kit.add(_slice(w + 0.034, h + 0.018, 0.022, detail).translate(0, 0.02, sz * l * 0.5).xform(xf), ALLOY, B, _lin(0xc3c8d1))
	# the drive: a snout with a toothed pulley, the belt down into the car
	var seg := 16 if detail else 8
	var py := 0.02 + h * 0.52
	var pz := l * 0.5 + 0.05
	var pr := 0.05 + 0.004 * k
	kit.add(Geo.cylinder(0.03, 0.036, 0.05, seg).rotate_x(PI / 2.0).translate(0, py, l * 0.5 + 0.03).xform(xf), Kit.METAL, B, _lin(STEEL))
	kit.add(Geo.cylinder(pr, pr, 0.05, seg).rotate_x(PI / 2.0).translate(0, py, pz + 0.01).xform(xf), Kit.MATTE, B, _lin(RUBBER))
	kit.add(Geo.cylinder(pr * 0.62, pr * 0.62, 0.012, seg).rotate_x(PI / 2.0).translate(0, py, pz + 0.038).xform(xf), Kit.METAL, B, _lin(BRASS))
	for sx: float in [1.0, -1.0]:
		kit.add(Geo.box(0.012, py + 0.06, 0.044).translate(sx * (pr - 0.006), (py - 0.06) * 0.5, pz + 0.01).xform(xf), Kit.MATTE, B, _lin(RUBBER))
	# the scoop: a wedge open to the front, wider and taller each level
	var sw := 0.13 + 0.033 * k
	var sh := 0.07 + 0.018 * k
	var sl := l * 0.92
	var y0 := 0.02 + h
	var side := PackedVector2Array([Vector2(-sl * 0.5, 0), Vector2(sl * 0.5 - 0.03, 0), Vector2(sl * 0.5 + 0.02, sh * 0.9), Vector2(sl * 0.5 - 0.01, sh)])
	Geo.bezier(side, side[3], Vector2(sl * 0.1, sh * 1.02), Vector2(-sl * 0.25, sh * 0.8), Vector2(-sl * 0.5, sh * 0.22), 5 if detail else 2)
	kit.add(Geo.extrude(side, sw).rotate_y(-PI / 2.0).translate(sw * 0.5, y0, 0).xform(xf), Kit.PAINT, B)
	# its mouth: dark, with brass throttle plates
	var lean := atan2(0.05, sh * 0.9)
	var mouth := Transform3D(Basis(Vector3.RIGHT, lean), Vector3(0, y0 + sh * 0.45, sl * 0.5 - 0.004))
	kit.add(Geo.plane(sw - 0.024, sh * 0.8).xform(mouth).xform(xf), Kit.CARBON, B, _lin(0x050506))
	var n := 2 if k < 3 else 3
	var tr := minf((sw - 0.034) / (2.0 * n), sh * 0.36) * 0.94
	for i in n:
		var x := (i - (n - 1) * 0.5) * (sw - 0.03) / n
		kit.add(Geo.circle(tr, 14 if detail else 8).translate(x, 0, 0.002).xform(mouth).xform(xf), Kit.METAL, B, _lin(BRASS))
		if detail:
			kit.add(Geo.box(tr * 2.0, 0.006, 0.006).translate(x, 0, 0.004).xform(mouth).xform(xf), Kit.METAL, B, _lin(0x2a2c31))


## A slice of the blower's case: `w` wide and `h` high with rounded shoulders, `l` along z about the origin.
static func _slice(w: float, h: float, l: float, detail: int) -> Geo:
	var o := PackedVector2Array([Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), Vector2(w * 0.5, h * 0.45)])
	var n := 4 if detail else 2
	Geo.quadratic(o, o[2], Vector2(w * 0.5, h), Vector2(w * 0.2, h), n)
	o.append(Vector2(-w * 0.2, h))
	Geo.quadratic(o, o[o.size() - 1], Vector2(-w * 0.5, h), Vector2(-w * 0.5, h * 0.45), n)
	return Geo.extrude(o, l).translate(0, 0, -l * 0.5)


# =============================================================================
# the aero tune
# =============================================================================

## A blade along each sill, turned out at the foot, and the fins that stand on it.
static func _skirts(kit: Kit, at: Array, k: int, detail: int) -> void:
	var x: float = at[0]
	var top: float = at[1]
	var mid: float = (at[2] + at[3]) * 0.5
	var l: float = (at[3] - at[2]) * (0.7 + 0.06 * k)
	var h := 0.09 + 0.012 * k
	var lip := 0.05 + 0.006 * k
	for sx: float in [1.0, -1.0]:
		var o := PackedVector2Array([Vector2(0, top), Vector2(0.02, top), Vector2(0.026, top - h + 0.03), Vector2(lip, top - h + 0.014), Vector2(lip, top - h), Vector2(0, top - h)])
		for i in o.size():
			o[i] = Vector2(sx * (x + o[i].x), o[i].y)
		kit.add(Geo.extrude(o, l).translate(0, 0, mid - l * 0.5), Kit.PAINT, Kit.BODY)
		for i in k:
			var z := mid + (i - (k - 1) * 0.5) * l / 5.0
			var fin := PackedVector2Array([Vector2(-0.1, 0), Vector2(0.09, 0), Vector2(0.03, 0.085 + 0.006 * k), Vector2(-0.07, 0.1 + 0.006 * k)])
			kit.add(Geo.extrude(fin, 0.014).rotate_y(-PI / 2.0).rotate_y(sx * -0.14).translate(sx * (x + lip - 0.012), top - h + 0.008, z), Kit.STRIPE, Kit.BODY)


# =============================================================================
# the brakes
# =============================================================================

## Behind the spokes of every wheel: a steel disc with a ring of holes, and a red caliper low on it, where the
## wheel arch leaves it to be seen (behind the axle in front, ahead of it at the back).
static func _brakes(kit: Kit, rg: Dictionary, k: int, detail: int) -> void:
	var seg := 32 if detail else 16
	for i in rg["wheels"].size():
		var wd: Dictionary = rg["wheels"][i]
		var c: Vector3 = wd["c"]
		var sx := signf(c.x)
		var r: float = wd["r"] * 0.68 - 0.05 + 0.007 * k # (the rim ends at 0.68 of the wheel)
		var x := c.x + sx * (float(wd["w"]) * 0.5 - 0.115)
		var face := Basis(Vector3.UP, sx * PI / 2.0)
		kit.add(Geo.ring(r * 0.5, r, seg).xform(Transform3D(face, Vector3(x + sx * 0.011, c.y, c.z))), ALLOY, Kit.SPIN0 + i, _lin(0xe6e9ef))
		kit.add(Geo.cylinder(r, r, 0.022, seg, 1, true).rotate_z(PI / 2.0).translate(x, c.y, c.z), Kit.METAL, Kit.SPIN0 + i, _lin(0x8f949d))
		kit.add(Geo.ring(0.03, r * 0.52, seg / 2).xform(Transform3D(face, Vector3(x + sx * 0.012, c.y, c.z))), Kit.CARBON, Kit.SPIN0 + i, _lin(0x24262b))
		if detail:
			for h in 14:
				var a := h * TAU / 14.0
				var hr := r * (0.68 if h % 2 else 0.86)
				kit.add(Geo.circle(0.011, 6).xform(Transform3D(face, Vector3(x + sx * 0.0125, c.y + hr * sin(a), c.z + hr * cos(a)))), Kit.CARBON, Kit.SPIN0 + i, _lin(0x15161a))
		# the caliper: an arc round the middle direction d
		var phi := deg_to_rad(215.0 if wd["front"] else 325.0)
		var d := Vector3(0, sin(phi), cos(phi))
		var frame := Transform3D(Basis(d, Vector3(0, -cos(phi), sin(phi)), Vector3.RIGHT), Vector3(x, c.y, c.z))
		var half := deg_to_rad(20.0 + 6.0 * k)
		var o := PackedVector2Array()
		var steps := 4 + k if detail else 3
		for j in steps + 1:
			var a := lerpf(-half, half, float(j) / steps)
			o.append(Vector2(cos(a), sin(a)) * (r + 0.012))
		for j in steps + 1:
			var a := lerpf(half, -half, float(j) / steps)
			o.append(Vector2(cos(a), sin(a)) * r * 0.6)
		kit.add(Geo.extrude(o, 0.062).translate(0, 0, -0.031).xform(frame), Kit.GLOSS, Kit.UPRIGHT0 + i, _lin(BRAKE_RED))
		if detail:
			var n := k + 1
			for j in n:
				var a := lerpf(-half, half, (j + 0.5) / n)
				var p := Vector3(cos(a), sin(a), 0) * r * 0.8
				kit.add(Geo.cylinder(0.017, 0.017, 0.01, 8).rotate_x(PI / 2.0).translate(p.x, p.y, sx * 0.034).xform(frame), Kit.METAL, Kit.UPRIGHT0 + i, _lin(STEEL))


# =============================================================================
# the suspension
# =============================================================================

## A coil-over at every wheel: across the gap between the nose and the front arch and on the rear deck of a car
## with wheel arches; round the car's own damper where its suspension is in the open.
static func _springs(kit: Kit, s: Dictionary, rg: Dictionary, coils: Array, k: int, detail: int) -> void:
	for c: Array in coils:
		var upright := c.size() > 6
		for sx: float in [1.0, -1.0]:
			var a := Vector3(sx * c[0], c[1], c[2])
			var b := Vector3(sx * c[3], c[4], c[5])
			_coil_over(kit, a, b, k, detail)
			# (a foot under each end that lies on the bodywork)
			for p: Vector3 in ([b] if upright else [a, b]):
				kit.add(Geo.box(0.05, 0.1, 0.075).translate(p.x, p.y - 0.045, p.z), Kit.CARBON, Kit.BODY, _lin(0x1c1e23))
		if upright:
			kit.add(Geo.tube(Vector3(c[0], c[1], c[2]), Vector3(-c[0], c[1], c[2]), 0.014 + 0.001 * k, -1.0, 8 if detail else 5), Kit.METAL, Kit.BODY, _lin(STEEL))
	if not coils.is_empty():
		return
	for i in rg["wheels"].size():
		var ends := own_damper(s, rg["wheels"][i])
		_coil_over(kit, ends[0], ends[1], k, detail, Kit.UPRIGHT0 + i, 0.022) # (outside the spring it came with)


## Where the coil-over of a car with open wheels goes (car_build.gd draws it there): [top, bottom].
static func own_damper(s: Dictionary, wd: Dictionary) -> Array:
	var c: Vector3 = wd["c"]
	var sx := signf(c.x)
	var outer := absf(c.x) - float(wd["w"]) / 2.0 - 0.02
	return [Vector3(sx * (absf(c.x) - 0.5), c.y + 0.42, c.z - 0.06), Vector3(sx * (outer - 0.04), c.y + 0.06, c.z)]


## One coil-over from its top mount `a` to its bottom mount `b` (that end on bone `low`, if it isn't the body's);
## `wider`: how much further out its spring winds.
static func _coil_over(kit: Kit, a: Vector3, b: Vector3, k: int, detail: int, low := Kit.BODY, wider := 0.0) -> void:
	var add := func(g: Geo, kind: int, hex: int) -> void:
		if low == Kit.BODY:
			kit.add(g, kind, Kit.BODY, _lin(hex))
		else:
			kit.add_blend(g, kind, Kit.BODY, low, a, b, _lin(hex))
	var d := b - a
	var l := d.length()
	var along := Geo.basis_y(d / l)
	var seg := 10 if detail else 6
	add.call(Geo.tube(a, b, 0.017, -1.0, seg), Kit.METAL, STEEL)
	add.call(Geo.tube(a - d / l * 0.012, a + d * 0.1, 0.034, -1.0, seg), Kit.METAL, 0x6f747e)
	add.call(Geo.tube(a + d * 0.78, b, 0.03, -1.0, seg), Kit.METAL, 0x6f747e)
	var r := 0.031 + 0.0065 * k + wider
	add.call(_spring(r, 0.006 + 0.0017 * k, l * 0.7, 6.0, 10 if detail else 6, 5 if detail else 3).xform(Transform3D(along, a + d * 0.1)), Kit.GLOSS, SPRING_PURPLE)
	if k >= 3:
		# the gas bottle beside it, on the upper side
		var out := (Vector3.UP - d / l * (d / l).y).normalized() * (r + 0.03)
		add.call(Geo.tube(a + d * 0.12 + out, a + d * (0.4 + 0.05 * k) + out, 0.02, -1.0, seg), Kit.METAL, BRASS)
		add.call(Geo.tube(a + d * 0.05, a + d * 0.16 + out, 0.009, -1.0, 5), Kit.METAL, STEEL)


## A coil round the y axis from y = 0 to `h`: radius `r`, `turns` of a wire `wire` thick (its radius).
static func _spring(r: float, wire: float, h: float, turns: float, seg: int, sides: int) -> Geo:
	var g := Geo.new()
	var n := int(turns * seg)
	for i in n + 1:
		var a := float(i) / seg * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var c := out * r + Vector3(0, h * i / n, 0)
		var up := Vector3(-sin(a) * TAU * r, h / turns, cos(a) * TAU * r).normalized().cross(out)
		for j in sides:
			var v := float(j) / sides * TAU
			var nn := out * cos(v) + up * sin(v)
			g.pos.append(c + nn * wire)
			g.nor.append(nn)
	for i in n:
		for j in sides:
			var p := i * sides + j
			var q := i * sides + (j + 1) % sides
			g.quad(p, q, q + sides, p + sides)
	return g


# =============================================================================
# the wing
# =============================================================================

## The plane on top of the car's own wing, between end plates that grow out of the ones it has.
static func _wing(kit: Kit, at: Dictionary, k: int) -> void:
	var bone: int = at.get("bone", Kit.BODY)
	var kind: int = at["kind"]
	var side: Array = at["side"]
	var rise := 0.1 + 0.032 * k
	var tilt := 0.08 + 0.075 * k
	var chord: float = at["chord"]
	var foot: float = side[1]
	var y := foot + rise - chord * sin(tilt) - 0.035
	var z: float = at["at"][1]
	kit.add(Shapes.wing_geometry(at["span"], chord, 0.05).rotate_x(tilt).translate(0, y, z), Kit.CARBON, bone, _lin(0x1d2026))
	# a bright lip along its rear edge
	var end := Vector3(0, y + chord * sin(tilt), z - chord * cos(tilt))
	kit.add(Geo.box(at["span"], 0.024, 0.014).translate(0, end.y + 0.01, end.z), Kit.STRIPE, bone)
	var o := PackedVector2Array([Vector2(side[2], foot - 0.02), Vector2(side[3], foot - 0.02), Vector2(side[3] - 0.1, foot + rise), Vector2(side[2], foot + rise)])
	for sx: float in [1.0, -1.0]:
		kit.add(Geo.extrude(o, 0.045).rotate_y(-PI / 2.0).translate(sx * side[0] + 0.0225, 0, 0), kind, bone) # (a little thicker than the plate it stands on)
	for p: Array in at.get("posts", []):
		var top := y - maxf(0.0, z - p[2]) * -tan(tilt)
		for sx: float in [1.0, -1.0]:
			kit.add(Geo.box(0.03, top - p[1], 0.12).translate(sx * p[0], (top + p[1]) * 0.5, p[2]), Kit.CARBON, bone, _lin(0x1d2026))


# =============================================================================
# the nitro tune
# =============================================================================

## Blue bottles with a white label, two steel straps, a brass valve and a line into the car.
static func _bottles(kit: Kit, places: Array, k: int, detail: int) -> void:
	for i in places.size():
		var n := k if i == 0 else k - 2 # (the second pair comes with level 4, two sizes behind)
		if i > 0 and k < 4:
			continue
		var p: Array = places[i]
		var r := 0.036 + 0.0055 * n
		var l := 0.2 + 0.045 * n
		for sx: float in [1.0, -1.0]:
			var xf := Transform3D(Basis(Vector3.UP, sx * p[3]) * Basis(Vector3.RIGHT, -p[4]), Vector3(sx * p[0], p[1], p[2])) * Transform3D(Basis.IDENTITY, Vector3(0, r, 0))
			_bottle(kit, xf, r, l, -sx, detail)


## One bottle lying along z about the origin of `xf`, its valve in front; `inward` (+1, -1) is the way its line goes.
static func _bottle(kit: Kit, xf: Transform3D, r: float, l: float, inward: float, detail: int) -> void:
	var B := Kit.BODY
	var seg := 14 if detail else 8
	var h := l * 0.5
	var o := PackedVector2Array([Vector2(0, -h), Vector2(r * 0.78, -h), Vector2(r, -h + r * 0.3), Vector2(r, h - r * 0.9), Vector2(r * 0.86, h - r * 0.4), Vector2(r * 0.4, h)])
	kit.add(Geo.lathe(o, seg).rotate_x(PI / 2.0).xform(xf), Kit.GLOSS, B, _lin(NITRO_BLUE))
	kit.add(Geo.cylinder(r + 0.0015, r + 0.0015, l * 0.22, seg, 1, true).rotate_x(PI / 2.0).xform(xf), Kit.GLOSS, B, _lin(0xf4f4f0))
	for z: float in [-l * 0.27, l * 0.22]:
		kit.add(Geo.cylinder(r + 0.004, r + 0.004, 0.018, seg, 1, true).rotate_x(PI / 2.0).translate(0, 0, z).xform(xf), Kit.METAL, B, _lin(STEEL))
		kit.add(Geo.box(r * 1.5, r * 0.9, 0.03).translate(0, -r * 0.75, z).xform(xf), Kit.CARBON, B, _lin(0x1c1e23))
	kit.add(Geo.cylinder(r * 0.36, r * 0.4, 0.035, seg).rotate_x(PI / 2.0).translate(0, 0, h + 0.012).xform(xf), Kit.METAL, B, _lin(BRASS))
	kit.add(Geo.box(r * 0.5, r * 1.1, 0.022).translate(0, r * 0.2, h + 0.035).xform(xf), Kit.METAL, B, _lin(BRASS))
	var a := Vector3(inward * r * 0.2, 0, h + 0.036)
	var b := a + Vector3(inward * 0.07, 0.012, 0.02)
	var c := b + Vector3(inward * 0.05, -r - 0.05, 0.0)
	kit.add(Geo.tube(a, b, 0.008, -1.0, 6).xform(xf), Kit.METAL, B, _lin(STEEL))
	kit.add(Geo.tube(b, c, 0.008, -1.0, 6).xform(xf), Kit.METAL, B, _lin(STEEL))
