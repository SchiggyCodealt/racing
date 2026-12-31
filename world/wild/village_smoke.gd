## village_smoke.gd (v8.2): smoke from chimneys and camp fires, their flames, and the lamps that shine on the snow at night.
## ------------------------------------------------------------------
## Smoke and flames: one MultiMesh each, every instance a whole column (a ribbon, cards), moved in the shader. Lamps: the few nearest to the
## camera get a real light (LAMPS), the others only glow (village_kit.gd).
extends Node3D

const SMOKE = preload("res://world/wild/village_smoke.gdshader")
const FLAME = preload("res://world/wild/village_flame.gdshader")
const RIBBON := 14
const LAMPS := {"ultra": 10, "high": 8, "medium": 4, "low": 0}

var _lamps: Array[Vector3] = []
var _fires: Array[Vector3] = []
var _lights: Array[OmniLight3D] = []
var _dark := false
var _t := 0.0
var _next := 0.0
var _use := 8


func setup(smokes: Array[Vector3], fires: Array[Vector3], lights: Array[Vector3], look: Dictionary, biome: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fires = fires
	_lamps = lights
	_dark = biome in ["arctic"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var rows := PackedFloat32Array()
	for p in smokes:
		if rng.randf() < (0.4 if float(look.snow) < 0.5 and biome in ["desert", "dunes", "canyon", "pinewood"] else (0.8 if float(look.snow) > 0.5 else 0.55)):
			_row(rows, p, Vector4(rng.randf(), rng.randf_range(4.0, 11.0), rng.randf_range(0.7, 1.25), 0.0))
	for p in fires:
		_row(rows, p + Vector3(0.0, 0.7, 0.0), Vector4(rng.randf(), 5.5, 0.75, 1.0))
	if not rows.is_empty():
		add_child(_many("puffs", rows, _ribbon(RIBBON), SMOKE, 420.0, Vector3(6.0, 14.0, 6.0)))
	rows = PackedFloat32Array()
	for p in fires:
		_row(rows, p, Vector4(rng.randf(), 0.0, 1.0, 0.0))
	if not rows.is_empty():
		add_child(_many("flames", rows, _cards(5), FLAME, 260.0, Vector3(1.0, 2.0, 1.0)))


## (v8.3) Dust that hangs over a crusher and where machines dig: [x, y, z, how high it rises, its size].
func dust(list: Array, colour: Color) -> void:
	var rows := PackedFloat32Array()
	for i in list.size():
		var q: Array = list[i]
		for k in 3:
			_row(rows, Vector3(q[0] + 1.6 * sin(k * 2.1 + i), q[1], q[2] + 1.6 * cos(k * 2.1 + i)), Vector4(fposmod(i * 0.37 + k * 0.29, 1.0), float(q[3]) * (0.8 + 0.2 * k), float(q[4]), 1.0))
	if rows.is_empty():
		return
	var mi := _many("dust", rows, _ribbon(RIBBON), SMOKE, 420.0, Vector3(9.0, 14.0, 9.0))
	(mi.material_override as ShaderMaterial).set_shader_parameter("tint", Vector3(colour.r, colour.g, colour.b))
	add_child(mi)


static func _row(into: PackedFloat32Array, p: Vector3, c: Vector4) -> void:
	into.append_array(PackedFloat32Array([1.0, 0.0, 0.0, p.x, 0.0, 1.0, 0.0, p.y, 0.0, 0.0, 1.0, p.z, c.x, c.y, c.z, c.w]))


func _many(what: String, rows: PackedFloat32Array, mesh: Mesh, shader: Shader, far: float, room: Vector3) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = rows.size() / 16
	mm.buffer = rows
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for i in range(0, rows.size(), 16):
		var p := Vector3(rows[i + 3], rows[i + 7], rows[i + 11])
		lo = lo.min(p)
		hi = hi.max(p)
	mm.custom_aabb = AABB(lo - room, hi - lo + room * 2.0)
	var mi := MultiMeshInstance3D.new()
	mi.name = what
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("far", far)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## n cards; UV2.x = which one it is, 0 .. 1.
static func _cards(n: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var u := PackedVector2Array()
	var w := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in n:
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(Vector3(q.x, q.y, 0.0))
			u.append(q * 0.5 + Vector2(0.5, 0.5))
			w.append(Vector2(float(i) / n, 0.0))
		idx.append_array(PackedInt32Array([i * 4, i * 4 + 2, i * 4 + 1, i * 4, i * 4 + 3, i * 4 + 2]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_TEX_UV2] = w
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## A strip of n pieces: VERTEX.x across (-1, 1), UV.y along it.
static func _ribbon(n: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var u := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in n + 1:
		for x: float in [-1.0, 1.0]:
			v.append(Vector3(x, float(i) / n, 0.0))
			u.append(Vector2(x * 0.5 + 0.5, float(i) / n))
		if i < n:
			idx.append_array(PackedInt32Array([i * 2, i * 2 + 2, i * 2 + 1, i * 2 + 1, i * 2 + 2, i * 2 + 3]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func set_level(level: String) -> void:
	for n in ["puffs", "flames"]:
		if has_node(NodePath(n)):
			(get_node(NodePath(n)) as Node3D).visible = level != "low"
	_use = LAMPS.get(level, 8)
	while _lights.size() > _use:
		var l: OmniLight3D = _lights.pop_back()
		l.queue_free()


func _process(delta: float) -> void:
	_t += delta
	for l in _lights:
		if l.has_meta("fire"):
			l.light_energy = 2.6 + 0.7 * sin(_t * 11.0) + 0.5 * sin(_t * 17.3 + 1.0)
	_next -= delta
	if _next > 0.0 or _use == 0 or not is_inside_tree():
		return
	_next = 0.4
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var ahead := at - cam.global_basis.z * 18.0
	var best := []
	for p in _fires:
		if p.distance_to(at) < 90.0:
			best.append([p.distance_to(ahead) - 15.0, p + Vector3(0.0, 0.7, 0.0), true])
	if _dark:
		for p in _lamps:
			if p.distance_to(at) < 95.0:
				best.append([p.distance_to(ahead), p, false])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	best.resize(mini(best.size(), _use))
	while _lights.size() < best.size():
		var l := OmniLight3D.new()
		l.shadow_enabled = false
		add_child(l)
		_lights.append(l)
	for i in _lights.size():
		var l := _lights[i]
		l.visible = i < best.size()
		if not l.visible:
			continue
		l.position = best[i][1]
		l.light_color = Color(1.0, 0.52, 0.20) if best[i][2] else Color(1.0, 0.70, 0.40)
		l.omni_range = 9.0 if best[i][2] else 11.0
		if best[i][2]:
			l.set_meta("fire", true)
		else:
			l.remove_meta("fire")
			l.light_energy = 1.9
