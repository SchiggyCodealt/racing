## life_moving.gd (v8.0): what moves around a real track besides people: boats under way, birds, a television helicopter, bunting.
## ------------------------------------------------------------------
##   var m := LifeMoving.new();  m.build(site, crowd)
## Where: data/sites/<id>/life.json (see life_places.gd). Birds and bunting move in their shaders; the helicopter and the boats go
## round their courses in _process, also while the race is paused. "low" has none of it.
extends Node3D

const DIR := "res://assets/real/models/life/"
const THINGS = preload("res://world/real/life_things.gdshader")
const BIRD = preload("res://world/real/life_bird.gdshader")
const WAKE = preload("res://world/real/life_wake.gdshader")
const ROTOR = preload("res://world/real/life_rotor.gdshader")
const BUNTING = preload("res://world/real/life_bunting.gdshader")
const Crowd = preload("res://world/real/life_crowd.gd")
const Trackside = preload("res://world/real/trackside.gd")
const POINTS := 96     # of a boat's course, evenly spaced

var bird_mats: Array[ShaderMaterial] = []
var _boats := []       # {node, wake, way: PackedVector2Array, long, speed, at}
var _heli: Node3D
var _rotor: MeshInstance3D
var _round := []       # helicopter: x, y, z, radius
var _angle := 0.7
var _crowd: Crowd


func build(site: Site, crowd: Crowd) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crowd = crowd
	var d: Dictionary = site.json("life") if FileAccess.file_exists(site.path("life.json")) else {}
	_birds(site, d, crowd.lamps)
	for w: Dictionary in d.get("sea", []):
		_boat(site, w)
	if d.has("helicopter"):
		_helicopter(d.helicopter)
	_bunting(site)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt := minf(delta, 0.1)
	for b: Dictionary in _boats:
		b.at = fposmod(b.at + b.speed * dt, b.long)
		var p := _on(b, b.at)
		var ahead := _on(b, b.at + 6.0)
		var v := (ahead - p).normalized()
		var turn := v.angle_to((_on(b, b.at + 14.0) - ahead).normalized())
		var n: Node3D = b.node
		# (the bow is the boats' +x; planing it comes up a little, and leans into the bend)
		var x := Vector3(v.x, 0.045, v.y).normalized()
		var z := x.cross(Vector3.UP).normalized()
		n.transform = Transform3D(Basis(x, z.cross(x), z).rotated(x, turn * 0.5), Vector3(p.x, 0.10 + 0.05 * sin(b.at * 0.35), p.y))
		(b.wake as ShaderMaterial).set_shader_parameter("at", b.at)
	if _heli != null:
		_angle += dt * 17.0 / float(_round[3])
		var a := _angle
		var y := float(_round[1]) + 7.0 * sin(a * 1.7)
		_heli.position = Vector3(float(_round[0]) + cos(a) * _round[3], y, float(_round[2]) + sin(a) * _round[3])
		# (nose along the way, a little inwards: the camera looks at the track)
		_heli.basis = Basis(Vector3.UP, -a + PI + 0.5) * Basis(Vector3.RIGHT, -0.07) * Basis(Vector3.BACK, -0.14)
		_rotor.rotation.y = fposmod(_rotor.rotation.y - dt * 38.0, TAU)
	if _crowd != null and not bird_mats.is_empty() and _crowd.mats.has("far"):
		for m in bird_mats:
			m.set_shader_parameter("focus", (_crowd.mats.far as ShaderMaterial).get_shader_parameter("focus"))
			m.set_shader_parameter("trail", (_crowd.mats.far as ShaderMaterial).get_shader_parameter("trail"))


# ---- boats under way -------------------------------------------------------------------

func _on(b: Dictionary, s: float) -> Vector2:
	var w: PackedVector2Array = b.way
	var f := fposmod(s / b.long, 1.0) * POINTS
	var i := int(f)
	return w[i % POINTS].lerp(w[(i + 1) % POINTS], f - i)


## w: {way: [[x, z], ...] (a closed course), kind (a boat of the site), speed (m/s), boats}
func _boat(site: Site, w: Dictionary) -> void:
	var path := "res://assets/real/models/%s/boat_%s.glb" % [site.id, w.kind]
	if not ResourceLoader.exists(path):
		return
	var c := Curve2D.new()
	var p: Array = w.way
	for i in p.size() + 1:
		var a := Vector2(p[(i - 1 + p.size()) % p.size()][0], p[(i - 1 + p.size()) % p.size()][1])
		var o := Vector2(p[i % p.size()][0], p[i % p.size()][1])
		var e := Vector2(p[(i + 1) % p.size()][0], p[(i + 1) % p.size()][1])
		c.add_point(o, (a - e) / 6.0, (e - a) / 6.0)
	var long := c.get_baked_length()
	var way := PackedVector2Array()
	for i in POINTS:
		way.append(c.sample_baked(long * i / POINTS, true))
	var scene: Node = (load(path) as PackedScene).instantiate()
	var meshes: Array[Mesh] = []
	for n: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		meshes.append(n.mesh)
	scene.free()
	var mesh := meshes[0]
	for m in meshes:
		if m.get_aabb().size.x > mesh.get_aabb().size.x:
			mesh = m
	var marks: GDScript = load("res://world/real/landmarks.gd")
	var box := mesh.get_aabb()
	for k in int(w.get("boats", 1)):
		var n := Node3D.new()
		for part in meshes:
			var mi := MeshInstance3D.new()
			mi.mesh = part
			for i in part.get_surface_count():
				var old := part.surface_get_material(i)
				mi.set_surface_override_material(i, marks.call("mat", "boat_cut" if old != null and old.resource_name == "cut" else "boat"))
			mi.set_instance_shader_parameter("paint", [Color.WHITE, Color(0.055, 0.085, 0.18), Color(0.97, 0.97, 0.95)][k % 3])
			mi.set_instance_shader_parameter("sway", 0.6)
			n.add_child(mi)
		var man := MeshInstance3D.new()
		man.mesh = load(DIR + "skipper.res")
		man.material_override = _thing_mat()
		man.position = Vector3(box.position.x + box.size.x * 0.42, 0.62, 0.35)
		man.rotation.y = -PI / 2.0
		man.visibility_range_end = 220.0
		n.add_child(man)
		add_child(n)
		var m := ShaderMaterial.new()
		m.shader = WAKE
		m.set_shader_parameter("way", way)
		m.set_shader_parameter("long", long)
		m.set_shader_parameter("wide", box.size.z * 0.42)
		m.set_shader_parameter("stern", box.position.x + 0.6)
		var wake := MeshInstance3D.new()
		wake.mesh = _strip()
		wake.material_override = m
		wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var lo := way[0]
		var hi := way[0]
		for q in way:
			lo = lo.min(q)
			hi = hi.max(q)
		wake.custom_aabb = AABB(Vector3(lo.x - 20.0, -1.0, lo.y - 20.0), Vector3(hi.x - lo.x + 40.0, 2.0, hi.y - lo.y + 40.0))
		add_child(wake)
		_boats.append({"node": n, "wake": m, "way": way, "long": long, "speed": float(w.speed), "at": long * (float(w.get("start", 0.0)) + float(k) / float(w.get("boats", 1)))})


## The wake's surface: x = how far back (0..1), z = across (-1..1); its place comes from the course, in the shader.
static func _strip() -> ArrayMesh:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in 29:
		for k in 5:
			v.append(Vector3(i / 28.0, 0.0, k / 2.0 - 1.0))
	for i in 28:
		for k in 4:
			var a := i * 5 + k
			idx.append_array([a, a + 1, a + 5, a + 1, a + 6, a + 5])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# ---- the helicopter --------------------------------------------------------------------

static var _mat: ShaderMaterial


static func _thing_mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = THINGS
	return _mat


func _helicopter(at: Array) -> void:
	_round = at
	_heli = Node3D.new()
	_heli.name = "helicopter"
	var body := MeshInstance3D.new()
	body.mesh = load(DIR + "heli.res")
	body.material_override = _thing_mat()
	_heli.add_child(body)
	_rotor = MeshInstance3D.new()
	_rotor.mesh = load(DIR + "rotor.res")
	_rotor.material_override = _thing_mat()
	_rotor.position = Vector3(0.0, 2.95, 0.0)
	_rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heli.add_child(_rotor)
	# the blades' and the tail rotor's blur
	for q: Array in [[Vector3(0.0, 3.03, 0.0), Basis.IDENTITY, 5.35], [Vector3(-0.22, 2.35, 6.1), Basis(Vector3.BACK, PI / 2.0), 0.95]]:
		var disc := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * float(q[2]) * 2.0
		disc.mesh = pm
		var m := ShaderMaterial.new()
		m.shader = ROTOR
		disc.material_override = m
		disc.transform = Transform3D(q[1], q[0])
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_heli.add_child(disc)
	add_child(_heli)


# ---- birds -----------------------------------------------------------------------------

func _birds(site: Site, d: Dictionary, lamps: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var fly := PackedFloat32Array()
	var sit := PackedFloat32Array()
	# INSTANCE_CUSTOM: x 0 = a gull, 1 = a pigeon, y the circle's radius, z phase, w speed (m/s); 0: it sits
	for g: Array in d.get("gulls", []):
		for i in int(g[4]):
			var p := Vector3(float(g[0]) + rng.randf_range(-0.5, 0.5) * g[3], float(g[1]) + rng.randf_range(-5.0, 7.0), float(g[2]) + rng.randf_range(-0.5, 0.5) * g[3])
			_put(fly, p, 0.0, rng.randf_range(0.9, 1.15), Vector4(0.0, float(g[3]) * rng.randf_range(0.4, 1.0), rng.randf(), rng.randf_range(6.0, 9.0) * (1.0 if rng.randf() < 0.7 else -1.0)))
	for i in lamps.size():
		var x: Transform3D = lamps[i]
		if x.origin.y < 9.0 and rng.randf() < 0.3:
			_put(sit, x.origin + Vector3(0.0, 5.33, 0.0), rng.randf() * TAU, rng.randf_range(0.95, 1.1), Vector4(0.0, 0.0, rng.randf(), 0.0))
	for g: Array in d.get("pigeons", []):
		for i in int(g[4]):
			var a := rng.randf() * TAU
			var r := float(g[3]) * sqrt(rng.randf())
			var p := Vector2(float(g[0]) + cos(a) * r, float(g[2]) + sin(a) * r)
			if site.near(p.x, p.y, 25.0).d > 1.2:
				_put(sit, Vector3(p.x, maxf(site.height(p.x, p.y), float(g[1])), p.y), rng.randf() * TAU, rng.randf_range(0.5, 0.58), Vector4(1.0, 1.0, rng.randf(), 0.0))
	for q: Array in [["bird_fly", fly, 14.0], ["bird_sit", sit, 9.0]]:
		var b: PackedFloat32Array = q[1]
		if b.is_empty():
			continue
		var m := ShaderMaterial.new()
		m.shader = BIRD
		bird_mats.append(m)
		var mi := MultiMeshInstance3D.new()
		mi.name = q[0]
		mi.multimesh = Crowd._multi(load("%s%s.res" % [DIR, q[0]]))
		Crowd._fill(mi.multimesh, b)
		mi.multimesh.custom_aabb = mi.multimesh.custom_aabb.grow(80.0 if q[0] == "bird_fly" else 10.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


static func _put(into: PackedFloat32Array, p: Vector3, yaw: float, s: float, custom: Vector4) -> void:
	var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
	into.append_array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z, custom.x, custom.y, custom.z, custom.w])


# ---- bunting ---------------------------------------------------------------------------

## Strings of pennants along the backs of the stands, from flagpole to flagpole (life_places.gd puts the poles there).
func _bunting(site: Site) -> void:
	var b := PackedFloat32Array()
	for s: Dictionary in Trackside.plan(site):
		if s.roof:
			continue
		for q: Array in poles_of(s):
			if q[1] == null:
				continue
			var a: Vector3 = q[0]
			var e: Vector3 = q[1]
			var x := e - a
			var z := x.cross(Vector3.UP).normalized()
			b.append_array([x.x, 0.0, z.x, a.x, x.y, 1.0, z.y, a.y + 2.6, x.z, 0.0, z.z, a.z, x.length(), 0.0, 0.0, 0.0])
	if b.is_empty():
		return
	var mi := MultiMeshInstance3D.new()
	mi.name = "bunting"
	mi.multimesh = Crowd._multi(_pennants())
	Crowd._fill(mi.multimesh, b)
	mi.multimesh.custom_aabb = mi.multimesh.custom_aabb.grow(12.0)
	var m := ShaderMaterial.new()
	m.shader = BUNTING
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 700.0
	add_child(mi)


## The feet of the flagpoles along a stand's back, each with the next one's (null: the last).
static func poles_of(s: Dictionary) -> Array:
	var at: Transform3D = s.at
	var out := []
	var y: float = s.rows * Trackside.RISE + 0.1
	var z: float = s.rows * Trackside.ROW + 0.12
	for k in range(0, int(s.n) + 1, 2):
		var next: Variant = at * Vector3((k + 2) * 5.0, y, z) if k + 2 <= int(s.n) else null
		out.append([at * Vector3(k * 5.0, y, z), next])
	return out


## 16 pennants and the line they hang on, 0..1 along x.
static func _pennants() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in 16:
		var x := (i + 0.5) / 16.0
		for q: Vector2 in [Vector2(-0.38, 0.0), Vector2(0.38, 0.0), Vector2(0.0, -0.42)]:
			v.append(Vector3(x + q.x / 16.0, q.y, 0.0))
			uv.append(Vector2(float(i), -q.y / 0.42))
		for q: Vector2 in [Vector2(-0.5, 0.012), Vector2(0.5, 0.012), Vector2(0.5, -0.012), Vector2(-0.5, 0.012), Vector2(0.5, -0.012), Vector2(-0.5, -0.012)]:
			v.append(Vector3(x + q.x / 16.0, q.y, 0.0))
			uv.append(Vector2(-1.0, 0.0))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
