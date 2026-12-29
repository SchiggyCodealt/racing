extends SceneTree
## fit_upgrades.gd: measures the realistic cars for the upgrades' pieces (world/car_parts.gd) and writes assets/real/cars/upgrades_fit.res.
## Run it again when a car's body, wheels or mounts changed:
##
##   godot --headless --path . --script res://tools/real/car/fit_upgrades.gd [-- car=racer]     (one car: the others stay as they are)
##
## Per car: wheels (front, rear): tyre [[r, x]] the outside of the rubber from the rim to the tread, face [[r, x]] how far the spokes, the hub and the nut
## stand out, disc_r, disc_x (its own disc's radius and outer face), caliper_r, caliper_x, caliper_a (its own caliper's outside and angle),
## barrel (the room inside the rim there); sill [[z, x]] the edge a skirt is bolted to; bottles: a Transform3D for each left bottle, set
## down on what is under it; posts: the same for the supports of the added wing; plate: where its
## end plates are, against the outside of the car's own; flaps: car_parts.gd SPOTS' flaps, on the wheel houses' rear walls (rear, front).

const Kit = preload("res://world/car_kit.gd")
const Real = preload("res://world/car_real.gd")
const Parts = preload("res://world/car_parts.gd")
const Cars = preload("res://sim/cars.gd")


func _initialize() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("car="):
			only = a.substr(4)
	var res := Resource.new()
	var cars := {}
	if ResourceLoader.exists(Parts.FIT):
		cars = load(Parts.FIT).get_meta("cars").duplicate(true)
	for id: String in Cars.ids():
		if Real.has(id) and (only == "" or only == id):
			cars[id] = measure(id)
			print(id, ": ", cars[id])
	res.set_meta("cars", cars)
	print(error_string(ResourceSaver.save(res, Parts.FIT, ResourceSaver.FLAG_COMPRESS)))
	quit()


static func measure(id: String) -> Dictionary:
	var kit: Kit = Real.kit(id, 1)
	var rg := Real.rig(id)
	var at := Parts.mounts(id, rg)
	var out := {"wheels": [_wheel(kit, rg["wheels"][0], 0), _wheel(kit, rg["wheels"][2], 2)]}
	# what stands still, as something to throw rays at
	var solid := PackedVector3Array()
	for t in range(0, kit.idx.size(), 3):
		var b := kit.bones[kit.idx[t] * 4]
		if b == Kit.BODY or b == Kit.FLAP:
			for j in 3:
				solid.append(kit.pos[kit.idx[t + j]])
	var tm := TriangleMesh.new()
	tm.create_from_faces(solid)
	var down := func(x: float, y: float, z: float) -> float:
		var h := tm.intersect_ray(Vector3(x, y, z), Vector3.DOWN)
		return h["position"].y if not h.is_empty() else -INF
	if at.has("skirt"):
		var s: Array = at["skirt"]
		var c := PackedVector2Array()
		for i in 17:
			var z := lerpf(float(s[2]) - 0.05, float(s[3]) + 0.05, i / 16.0)
			var x := 0.0
			for dy: float in [-0.012, -0.004, 0.004, 0.012]:
				var h := tm.intersect_ray(Vector3(float(s[0]) + 0.12, float(s[1]) + dy, z), Vector3.LEFT)
				if not h.is_empty() and h["position"].x > float(s[0]) - 0.25:
					x = maxf(x, h["position"].x)
			if x > 0.0:
				c.append(Vector2(z, x))
		out["sill"] = c
	out["flaps"] = [_flap(tm, rg["wheels"][2]), _flap(tm, rg["wheels"][0])].filter(func(a: Array) -> bool: return not a.is_empty())
	out["middles"] = at.get("bottles", []).map(func(b: Array) -> float: return b[6] if b.size() > 6 else 0.0)
	out["bottles"] = []
	for b: Array in at.get("bottles", []):
		var yaw := Basis(Vector3.UP, b[3])
		var c := Vector3(b[0], b[1], b[2])
		if b.size() > 5 and b[5]: # (its place is meant exactly)
			out["bottles"].append(Transform3D(yaw * Basis(Vector3.RIGHT, -float(b[4])), c))
			continue
		out["bottles"].append(_set_down(func(x: float, z: float) -> Vector3:
			var p := c + yaw * Vector3(x, 0, z)
			var y: float = down.call(p.x, c.y + 0.10, p.z)
			return Vector3(p.x, y if y > c.y - 0.25 else c.y, p.z), Vector2(0.07, 0.13)))
	if at.has("wing"): # (its end plates lie against the outside of the car's own)
		var s: Array = at["wing"]["side"]
		var x := 0.0
		for t: float in [0.3, 0.5, 0.7]:
			for dy: float in [0.006, 0.02, 0.035]:
				var h := tm.intersect_ray(Vector3(float(s[0]) + 0.08, float(s[1]) + dy, lerpf(s[2], s[3], t)), Vector3.LEFT)
				if not h.is_empty() and h["position"].x > float(s[0]) - 0.08:
					x = maxf(x, h["position"].x)
		out["plate"] = x + 0.0039 if x > 0.0 else float(s[0])
	out["posts"] = []
	for p: Array in (at.get("wing", {}) as Dictionary).get("posts", []):
		var high: float = float(at["wing"]["at"][0]) + 0.02 if p.size() < 3 else p[2]
		out["posts"].append(_set_down(func(x: float, z: float) -> Vector3: return Vector3(p[0] + x, down.call(p[0] + x, high, p[1] + z), p[1] + z), Vector2(0.012, 0.06)))
	return out


## A mud flap for left wheel wd: its bar on the lower edge of the wheel house's rear wall; [x, top y, z, width, lowest y] or [].
static func _flap(tm: TriangleMesh, wd: Dictionary) -> Array:
	var c: Vector3 = wd["c"]
	var low := INF
	var z := 0.0
	for i in 40:
		var y := c.y + 0.25 - i * 0.01
		var ok := true
		var zz := 0.0
		for x: float in [-0.3, 0.0, 0.3]:
			var h := tm.intersect_ray(Vector3(c.x + x * float(wd["w"]), y, c.z - float(wd["r"]) * 0.8), Vector3.FORWARD)
			ok = ok and not h.is_empty() and h["position"].z > c.z - float(wd["r"]) - 0.22
			if ok:
				zz += h["position"].z / 3.0
		if ok and y > 0.24:
			low = y
			z = zz
	return [] if low == INF else [c.x, low + 0.02, z, float(wd["w"]) + 0.01, 0.075]


## Where something with four feet at (+-half.x, +-half.y) comes to stand on a ground (x, z) -> point: a level frame on their middle plane,
## as high as the highest foot, sunk in by 3 mm.
static func _set_down(ground: Callable, half: Vector2) -> Transform3D:
	var q: Array[Vector3] = []
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		q.append(ground.call(s.x * half.x, s.y * half.y))
	var f := (q[0] + q[1] - q[2] - q[3]).normalized()
	var side := (q[0] + q[2] - q[1] - q[3])
	side = (side - f * side.dot(f)).normalized()
	var up := f.cross(side)
	var mid := (q[0] + q[1] + q[2] + q[3]) * 0.25
	var high := 0.0
	for p in q:
		high = maxf(high, (p - mid).dot(up))
	return Transform3D(Basis(side, up, f), mid + up * (high - 0.003))


## Wheel i (a left one) as car_parts.gd needs it; r and x from its centre, x outwards.
static func _wheel(kit: Kit, wd: Dictionary, i: int) -> Dictionary:
	var c: Vector3 = wd["c"]
	var tyre := {}
	var face := {}
	var m := {"disc_r": 0.0, "disc_x": 0.0, "caliper_r": 0.0, "caliper_x": 0.0, "caliper_a": 0.0, "barrel": INF}
	var cal := Vector2.ZERO
	var lo := INF
	for v in kit.pos.size():
		var b := kit.bones[v * 4]
		if b != Kit.SPIN0 + i and b != Kit.UPRIGHT0 + i:
			continue
		var p := kit.pos[v] - c
		var r := Vector2(p.y, p.z).length()
		var k := int(kit.kind[v])
		if b == Kit.UPRIGHT0 + i:
			if k == Kit.GLOSS:
				m["caliper_r"] = maxf(m["caliper_r"], r)
				m["caliper_x"] = maxf(m["caliper_x"], p.x)
				cal += Vector2(p.z, p.y)
		elif k == 14: # (car_real.gdshader: a disc)
			m["disc_r"] = maxf(m["disc_r"], r)
			m["disc_x"] = maxf(m["disc_x"], p.x)
	m["caliper_a"] = cal.angle()
	if m["disc_r"] == 0.0: # (hidden behind a wheel cover)
		m["disc_r"] = float(wd["r"]) * 0.68 - 0.055
		m["disc_x"] = float(wd["w"]) * 0.5 - 0.135
	if m["caliper_r"] == 0.0:
		m["caliper_r"] = m["disc_r"] + 0.02
		m["caliper_x"] = m["disc_x"] + 0.03
		m["caliper_a"] = PI if i == 0 else 0.0
	for t in range(0, kit.idx.size(), 3):
		if kit.bones[kit.idx[t] * 4] != Kit.SPIN0 + i:
			continue
		var k := int(kit.kind[kit.idx[t]])
		var q := [kit.pos[kit.idx[t]] - c, kit.pos[kit.idx[t + 1]] - c, kit.pos[kit.idx[t + 2]] - c]
		var n := clampi(ceili(maxf(q[0].distance_to(q[1]), maxf(q[1].distance_to(q[2]), q[2].distance_to(q[0]))) / 0.004), 1, 24)
		for a in n + 1:
			for b in n + 1 - a:
				var p: Vector3 = (q[0] * a + q[1] * b + q[2] * (n - a - b)) / n
				var r := Vector2(p.y, p.z).length()
				var g := roundi(r / 0.004)
				if k == Kit.TYRE:
					if p.x > 0.0:
						tyre[g] = maxf(tyre.get(g, -INF), p.x)
						lo = minf(lo, r)
				else:
					face[g] = maxf(face.get(g, -INF), p.x)
					if k != 14 and r > float(m["disc_r"]) + 0.004 and p.x > float(m["disc_x"]) - 0.02 and p.x < float(m["caliper_x"]) + 0.006:
						m["barrel"] = minf(m["barrel"], r)
	if m["barrel"] == INF:
		m["barrel"] = float(wd["r"]) * 0.61
	m["tyre"] = _line(tyre)
	m["face"] = _line(face)
	return m


static func _line(d: Dictionary) -> PackedVector2Array:
	var keys := d.keys()
	keys.sort()
	var out := PackedVector2Array()
	for g: int in keys:
		out.append(Vector2(g * 0.004, d[g]))
	return out
