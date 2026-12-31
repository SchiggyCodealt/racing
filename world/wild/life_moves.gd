## life_moves.gd (v8.2): what moves about a wild track besides people and animals: birds, tractors and sledges at work, boats, the
## television helicopter. All in the shader or one small _process; goes on in the pause.
extends Node3D

const LIFE := "res://assets/real/models/life/"
const BIRDS = preload("res://world/wild/life_birds.gdshader")
const THINGS = preload("res://world/real/life_things.gdshader")
const RealMoving = preload("res://world/real/life_moving.gd")
const Crowd = preload("res://world/real/life_crowd.gd")
const Kit = preload("res://world/wild/village_kit.gd")
const VillageLook = preload("res://world/wild/village.gd")
## Birds: [size, speed (m/s)] of KINDS' order in the shader.
const KINDS: PackedStringArray = ["crow", "vulture", "eagle", "geese", "egret", "gull"]
const SIZES := [0.75, 1.75, 1.6, 1.25, 1.0, 1.0]
const SPEEDS := [8.0, 9.0, 10.0, 13.0, 7.0, 8.0]
const POINTS := 128

var _site: Site
var _birds: Array[ShaderMaterial] = []
var _movers: Array[Dictionary] = []


func setup(site: Site, d: Dictionary) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_site = site
	_fly(d)
	for m: Array in d.get("movers", []):
		_mover(m)
	if d.has("heli"):
		var h: Array = (d.heli as Array).duplicate()
		var top := -INF
		for i in 48:
			var a := i * TAU / 48.0
			top = maxf(top, site.height(float(h[0]) + cos(a) * float(h[3]), float(h[2]) + sin(a) * float(h[3])))
		h[1] = maxf(float(h[1]), top + 38.0)
		var heli := RealMoving.new()
		heli.name = "helicopter"
		heli.process_mode = Node.PROCESS_MODE_ALWAYS
		heli._helicopter(h)
		add_child(heli)


func set_level(level: String) -> void:
	visible = level != "low"


func cars(at: PackedVector4Array) -> void:
	var a := at.duplicate()
	a.resize(6)
	for m in _birds:
		m.set_shader_parameter("near_cars", mini(at.size(), 6))
		m.set_shader_parameter("cars", a)


# ---- birds -----------------------------------------------------------------------------

func _fly(d: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var fly := PackedFloat32Array()
	var sit := PackedFloat32Array()
	for g: Array in d.get("birds", []):
		var k := KINDS.find(g[0])
		if k < 0:
			continue
		var y := maxf(_site.height(g[1], g[3]), _site.track.py[maxi(_site.near(g[1], g[3], 100.0).i, 0)]) + float(g[2])
		var way := 1.0 if rng.randf() < 0.6 else -1.0
		for i in int(g[5]):
			var p := Vector3(g[1], y, g[3])
			var r := float(g[4])
			var own := i / 32.0
			if k != 3:
				p += Vector3(rng.randf_range(-0.4, 0.4) * r, rng.randf_range(-3.0, 6.0) * (2.0 if k in [1, 2] else 1.0), rng.randf_range(-0.4, 0.4) * r)
				r *= rng.randf_range(0.45, 1.0)
				own = rng.randf()
				if k in [0, 5] and rng.randf() < 0.4:
					way = -way
			RealMoving._put(fly, p, 0.0, SIZES[k] * rng.randf_range(0.92, 1.08), Vector4(k, r, own, SPEEDS[k] * way * (1.0 if k == 3 else rng.randf_range(0.85, 1.15))))
		# some of them sit in the fields by the road
		if k in [0, 4, 5]:
			for t in 30:
				var i := rng.randi_range(0, _site.track.count - 1)
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var off := side * (_site.track.hw[i] + rng.randf_range(6.0, 16.0))
				var q := Vector2(_site.track.px[i] + _site.track.nx[i] * off, _site.track.pz[i] + _site.track.nz[i] * off)
				if _site.near(q.x, q.y, 30.0).d < 5.0:
					continue
				for n in rng.randi_range(3, 6):
					var o := q + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.4, 3.0)
					if _site.near(o.x, o.y, 30.0).d > 3.5:
						RealMoving._put(sit, Vector3(o.x, _site.height(o.x, o.y), o.y), rng.randf() * TAU, SIZES[k] * rng.randf_range(0.9, 1.05), Vector4(k, 0.0, rng.randf(), 0.0))
				break
	for q: Array in [["bird_fly", fly, 170.0, 900.0], ["bird_sit", sit, 16.0, 160.0]]:
		var b: PackedFloat32Array = q[1]
		if b.is_empty():
			continue
		var m := ShaderMaterial.new()
		m.shader = BIRDS
		_birds.append(m)
		var mi := MultiMeshInstance3D.new()
		mi.name = q[0]
		mi.multimesh = Crowd._multi(load("%s%s.res" % [LIFE, q[0]]))
		Crowd._fill(mi.multimesh, b)
		mi.multimesh.custom_aabb = mi.multimesh.custom_aabb.grow(q[2])
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# ---- tractors, sledges, boats --------------------------------------------------------------

## m: [kind, speed, [[x, z], ...] a closed course, height of the water or null, (v8.3) where on it it starts (0 .. 1), its paint]
func _mover(m: Array) -> void:
	var mesh := Kit.mesh(m[0])
	if mesh == null:
		return
	var c := Curve2D.new()
	var p: Array = m[2]
	var k := p.size()
	for i in k + 1:
		var a := Vector2(p[(i - 1 + k) % k][0], p[(i - 1 + k) % k][1])
		var o := Vector2(p[i % k][0], p[i % k][1])
		var e := Vector2(p[(i + 1) % k][0], p[(i + 1) % k][1])
		c.add_point(o, (a - e) / 6.0, (e - a) / 6.0)
	var long := c.get_baked_length()
	var way := PackedVector2Array()
	for i in POINTS:
		way.append(c.sample_baked(long * i / POINTS, true))
	var n := Node3D.new()
	n.name = m[0]
	var at := Vector3(way[0].x, _site.height(way[0].x, way[0].y), way[0].y)
	var kit: Kit = Kit.of(_site.info.get("biome", ""), VillageLook.snow_at(_site, at))
	for level: String in ["base", "near"]:
		var part := Kit.mesh(m[0], level)
		if part == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = part
		kit.dress(mi, part)
		var own: String = m[5] if m.size() > 5 and m[5] != "" else ("b3402e" if m[0] == "tractor" else "3a5f84")
		mi.set_instance_shader_parameter("own_paint", Color(own).srgb_to_linear())
		mi.visibility_range_end = 120.0 if level == "near" else (1800.0 if String(m[0]).begins_with("yacht") else 700.0)
		n.add_child(mi)
	var man := MeshInstance3D.new()
	man.mesh = load(LIFE + "skipper.res")
	var sm := ShaderMaterial.new()
	sm.shader = THINGS
	man.material_override = sm
	man.rotation.y = -PI / 2.0
	man.visibility_range_end = 220.0
	if m[0] in ["longboat", "rowboat", "coble", "dinghy_b"]:
		man.position = Vector3({"longboat": -2.6, "coble": -1.4, "dinghy_b": -0.7}.get(m[0], -0.4), 0.30 if m[0] == "coble" else 0.18, 0.0)
		n.add_child(man)
	elif m[0] == "snowmobile":
		man.position = Vector3(-0.45, 0.12, 0.0)
		n.add_child(man)
	else:
		man.free()
	add_child(n)
	_movers.append({"node": n, "way": way, "long": long, "v": float(m[1]), "at": long * (float(m[4]) if m.size() > 4 else 0.0), "y": m[3], "mid": c.sample_baked(long * 0.5)})


func _on(b: Dictionary, s: float) -> Vector2:
	var w: PackedVector2Array = b.way
	var f := fposmod(s / float(b.long), 1.0) * POINTS
	var i := int(f)
	return w[i % POINTS].lerp(w[(i + 1) % POINTS], f - i)


func _process(delta: float) -> void:
	if _movers.is_empty() or not is_visible_in_tree():
		return
	var dt := minf(delta, 0.1)
	for b: Dictionary in _movers:
		b.at = fposmod(float(b.at) + float(b.v) * dt, float(b.long))
		var p := _on(b, b.at)
		var q := _on(b, float(b.at) + 1.6)
		var r := _on(b, float(b.at) - 1.6)
		var x: Vector3
		var y: float
		if b.y == null:                 # on the ground, tilted with it
			var hq := _site.height(q.x, q.y)
			var hr := _site.height(r.x, r.y)
			x = Vector3(q.x - r.x, hq - hr, q.y - r.y).normalized()
			y = (hq + hr) * 0.5
		else:
			x = Vector3(q.x - r.x, 0.0, q.y - r.y).normalized()
			y = float(b.y) + 0.03 * sin(float(b.at) * 0.7)
		var z := x.cross(Vector3.UP).normalized()
		if b.y == null:
			var s := Vector3(z.x, _site.height(p.x + z.x, p.y + z.z) - _site.height(p.x, p.y), z.z)
			z = s.normalized()
		(b.node as Node3D).transform = Transform3D(Basis(x, z.cross(x).normalized(), z).orthonormalized(), Vector3(p.x, y, p.y))
