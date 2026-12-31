## land_far.gd (v8.2): the land from the grid's edge to the horizon, 25 km away (land_far.bin, made by tools/land/far.py).
## ------------------------------------------------------------------
## One mesh in up to 24 groups (12 directions, near and far). The camera sees 6 km: the shader pulls what is further away
## nearer along the line of sight (from 3.6 km on), so every ridge stands exactly where it should. The haze still counts the
## true distance: land_haze.gdshaderinc does the same sums as the engine's depth fog, with the numbers of the Environment.
## The woods out to 5 km are cards of trees on it (land_woods.gdshader), a MultiMesh for each of 8 directions.
extends Node3D

const FAR := 3600.0
const DEEP := 2200.0

var mat: ShaderMaterial
var woods: ShaderMaterial
## (v8.3) more materials that take the haze's numbers (land_haze.gdshaderinc): the sea's, the far houses'
var hazy: Array[ShaderMaterial] = []
var _fog: Array = []


static func load_bin(path: String) -> Dictionary:
	var f := FileAccess.get_file_as_bytes(path)
	if f.is_empty():
		return {}
	var nv := f.decode_u32(0)
	var nt := f.decode_u32(4)
	var ng := f.decode_u32(8)
	var nw := f.decode_u32(12)
	var b := f.slice(16).decompress(nv * 20 + nt * 12 + ng * 32 + nw * 48 + 256, FileAccess.COMPRESSION_DEFLATE)
	var at := nv * 12
	var w := nv * 20 + nt * 12 + ng * 32
	return {"pos": b.slice(0, at).to_vector3_array(), "a": b.slice(at, at + nv * 4), "b": b.slice(at + nv * 4, at + nv * 8),
		"idx": b.slice(at + nv * 8, at + nv * 8 + nt * 12).to_int32_array(), "groups": b.slice(at + nv * 8 + nt * 12, w).to_float32_array(),
		"woods": b.slice(w, w + nw * 48).to_float32_array(), "stands": b.slice(w + nw * 48).to_float32_array()}


func setup(p_mat: ShaderMaterial, p_woods: ShaderMaterial, d: Dictionary, track: BuiltTrack) -> void:
	name = "far"
	mat = p_mat
	woods = p_woods
	var eyes := _eyes(track)
	var g: PackedFloat32Array = d.groups
	for k in g.size() / 8:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var idx: PackedInt32Array = d.idx.slice(int(g[k * 8]), int(g[k * 8]) + int(g[k * 8 + 1]))
		# (only the corners this group uses)
		var lo := idx.duplicate()
		lo.sort()
		var from := lo[0]
		var to := lo[lo.size() - 1] + 1
		for i in idx.size():
			idx[i] -= from
		arr[Mesh.ARRAY_VERTEX] = (d.pos as PackedVector3Array).slice(from, to)
		arr[Mesh.ARRAY_CUSTOM0] = (d.a as PackedByteArray).slice(from * 4, to * 4)
		arr[Mesh.ARRAY_CUSTOM1] = (d.b as PackedByteArray).slice(from * 4, to * 4)
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = _box(AABB(Vector3(g[k * 8 + 2], g[k * 8 + 3], g[k * 8 + 4]), Vector3(g[k * 8 + 5] - g[k * 8 + 2], g[k * 8 + 6] - g[k * 8 + 3], g[k * 8 + 7] - g[k * 8 + 4])), eyes)
		add_child(mi)
	_plant(d, eyes)


## stands: 8 times first card, how many, box (8 float32).
func _plant(d: Dictionary, eyes: PackedVector3Array) -> void:
	var g: PackedFloat32Array = d.stands
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	for k in g.size() / 8:
		var n := int(g[k * 8 + 1])
		if n == 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = card
		mm.instance_count = n
		mm.buffer = (d.woods as PackedFloat32Array).slice(int(g[k * 8]) * 12, (int(g[k * 8]) + n) * 12)
		var lo := Vector3(g[k * 8 + 2], g[k * 8 + 3], g[k * 8 + 4])
		mm.custom_aabb = _box(AABB(lo, Vector3(g[k * 8 + 5], g[k * 8 + 6] + 30.0, g[k * 8 + 7]) - lo), eyes)
		var mi := MultiMeshInstance3D.new()
		mi.name = "woods_%d" % k
		mi.multimesh = mm
		mi.material_override = woods
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func apply_quality(q: Dictionary) -> void:
	# (the furthest cards come last in every stand)
	var share := 1.0 if float(q.get("scenery", 1.0)) > 0.8 else 0.7 if float(q.get("scenery", 1.0)) > 0.4 else 0.4
	for c in get_children():
		if c is MultiMeshInstance3D:
			(c as MultiMeshInstance3D).multimesh.visible_instance_count = int((c as MultiMeshInstance3D).multimesh.instance_count * share)


## Where the camera may be: the road's extent.
static func _eyes(t: BuiltTrack) -> PackedVector3Array:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for i in range(0, t.count, 8):
		var p := Vector3(t.px[i], t.py[i], t.pz[i])
		lo = lo.min(p)
		hi = hi.max(p)
	var m := (lo + hi) * 0.5
	return PackedVector3Array([m, Vector3(lo.x, m.y, lo.z), Vector3(hi.x, m.y, lo.z), Vector3(lo.x, m.y, hi.z), Vector3(hi.x, m.y, hi.z)])


static func squeeze(p: Vector3, eye: Vector3) -> Vector3:
	var d := p.distance_to(eye)
	return p if d < FAR else eye + (p - eye) * ((FAR + DEEP * (1.0 - exp((FAR - d) / DEEP))) / d)


## The box round what the shader makes of a group, seen from anywhere on the road.
static func _box(b: AABB, eyes: PackedVector3Array) -> AABB:
	var out := AABB(squeeze(b.get_center(), eyes[0]), Vector3.ZERO)
	for e in eyes:
		for x in 5:
			for y in 2:
				for z in 5:
					out = out.expand(squeeze(b.position + b.size * Vector3(x * 0.25, y, z * 0.25), e))
	return out.grow(120.0)


func _process(_dt: float) -> void:
	var env := get_world_3d().environment
	if env == null:
		return
	var c := env.fog_light_color.srgb_to_linear()
	var now := [env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH, Vector3(c.r, c.g, c.b) * env.fog_light_energy,
		Vector4(env.fog_depth_begin, env.fog_depth_end, env.fog_depth_curve, env.fog_density), env.fog_sun_scatter]
	if now != _fog:
		_fog = now
		var sun := Vector3.UP
		var light := Vector3.ZERO
		for l: DirectionalLight3D in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
			if l.visible and l.get_world_3d() == get_world_3d():
				sun = l.global_basis.z
				var s := l.light_color.srgb_to_linear()
				light = Vector3(s.r, s.g, s.b) * l.light_energy
				break
		for m: ShaderMaterial in [mat, woods] + hazy:
			m.set_shader_parameter("haze_color", now[1])
			m.set_shader_parameter("haze", now[2] if now[0] else Vector4(1, 2, 1, 0))
			m.set_shader_parameter("haze_sun", now[3])
			m.set_shader_parameter("sun_to", sun)
			m.set_shader_parameter("sun_light", light)
