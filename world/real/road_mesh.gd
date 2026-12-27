## road_mesh.gd (v8.0): surface arrays for the road's meshes, with the attributes its shaders read.
## ------------------------------------------------------------------
## Points are given as (sample, m from it along the lap, m left of the middle, m above the road), so
## everything lies exactly on the road the car drives on (TrackCtx.surf_y, straight between samples).
##   var m := RoadMesh.new(ctx, line)       line: RoadLine data {lat, brake, power}, per sample
##   m.strip(s0, s1, la, lb, ...)           a band between two distances from the middle, cut at the samples
##   m.instance(mat, name)                  -> MeshInstance3D (null when empty)
extends RefCounted

const TrackCtx = preload("res://world/track_ctx.gd")

var c: TrackCtx
var t: BuiltTrack
var sl := 2.0
var lap := 0.0
var line_lat: PackedFloat32Array
var line_brake: PackedFloat32Array
var line_power: PackedFloat32Array
var ups: PackedVector3Array
var pos := PackedVector3Array()
var nor := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var col := PackedColorArray()
var c0 := PackedFloat32Array()
var c1 := PackedFloat32Array()
var idx := PackedInt32Array()


func _init(p_c: TrackCtx, line: Dictionary) -> void:
	c = p_c
	t = c.track
	sl = t.seg_len
	lap = t.count * sl
	line_lat = line.lat
	line_brake = line.brake
	line_power = line.power
	if not line.has("ups"):
		# the road's normal at every sample
		var u := PackedVector3Array()
		u.resize(t.count)
		for i in t.count:
			var a := c.wrap(i - 1)
			var b := c.wrap(i + 1)
			var d := Vector3(t.px[b] - t.px[a], t.py[b] - t.py[a], t.pz[b] - t.pz[a])
			u[i] = d.cross(Vector3(t.nx[i], -c.tan_b[i], t.nz[i])).normalized()
			if u[i].y < 0.0:
				u[i] = -u[i]
		line["ups"] = u
	ups = line.ups


## A vertex on the road, s m along the lap (any number: it wraps), lat m left of the middle, dy above it.
func at(s: float, lat: float, dy := 0.0) -> Vector3:
	var f := s / sl
	var i := floori(f)
	f -= i
	var a := c.wrap(i)
	var b := c.wrap(i + 1)
	return Vector3(
		lerpf(t.px[a] + t.nx[a] * lat, t.px[b] + t.nx[b] * lat, f), lerpf(t.py[a] - lat * c.tan_b[a], t.py[b] - lat * c.tan_b[b], f) + dy,
		lerpf(t.pz[a] + t.nz[a] * lat, t.pz[b] + t.nz[b] * lat, f))


## Half the road's width at s.
func hw(s: float) -> float:
	var f := s / sl
	var i := floori(f)
	return lerpf(t.hw[c.wrap(i)], t.hw[c.wrap(i + 1)], f - i)


func vert(s: float, lat: float, dy: float, color: Color, p_uv2 := Vector2.ZERO, extra := Vector4.ZERO) -> int:
	var f := s / sl
	var i := floori(f)
	f -= i
	var a := c.wrap(i)
	var b := c.wrap(i + 1)
	pos.append(Vector3(
		lerpf(t.px[a] + t.nx[a] * lat, t.px[b] + t.nx[b] * lat, f), lerpf(t.py[a] - lat * c.tan_b[a], t.py[b] - lat * c.tan_b[b], f) + dy,
		lerpf(t.pz[a] + t.nz[a] * lat, t.pz[b] + t.nz[b] * lat, f)))
	nor.append(ups[a].lerp(ups[b], f))
	uv.append(Vector2(lat, s))
	uv2.append(p_uv2)
	col.append(color)
	c0.append(lerpf(line_lat[a], line_lat[b], f))
	c0.append(lerpf(line_brake[a], line_brake[b], f))
	c0.append(lerpf(line_power[a], line_power[b], f))
	c0.append(lerpf(t.hw[a], t.hw[b], f))
	c1.append(extra.x)
	c1.append(extra.y)
	c1.append(extra.z)
	c1.append(extra.w)
	return pos.size() - 1


## Two triangles; a, b on the left, d, e on the right (a, d at the start): seen from above.
func face(a: int, b: int, d: int, e: int) -> void:
	idx.append_array([a, b, d, b, e, d])


## A band along the road from s0 to s1 between la (left) and lb m from the middle (each a number, or a
## Callable(s) -> float), cut at every sample it crosses. uv2 runs over 0..1 across and along (or in `rect`).
func strip(s0: float, s1: float, la: Variant, lb: Variant, color: Color, extra := Vector4.ZERO, dy := 0.006, rect := Rect2(0, 0, 1, 1), turned := false) -> void:
	var cuts := PackedFloat32Array([s0])
	var k := floori(s0 / sl) + 1
	while k * sl < s1 - 0.02:
		if k * sl > s0 + 0.02:
			cuts.append(k * sl)
		k += 1
	cuts.append(s1)
	var pa := -1
	var pb := -1
	for s in cuts:
		var f := (s - s0) / (s1 - s0)
		var l: float = la.call(s) if la is Callable else float(la)
		var r: float = lb.call(s) if lb is Callable else float(lb)
		var a := vert(s, l, dy, color, rect.position + rect.size * (Vector2(f, 0.0) if turned else Vector2(0.0, 1.0 - f)), extra)
		var b := vert(s, r, dy, color, rect.position + rect.size * (Vector2(f, 1.0) if turned else Vector2(1.0, 1.0 - f)), extra)
		if pa >= 0:
			face(pa, a, pb, b)
		pa = a
		pb = b


## A polygon (points: Vector2(m left, m ahead) around (s, lat)), convex, drawn as a fan.
func shape(s: float, lat: float, pts: PackedVector2Array, color: Color, extra := Vector4.ZERO, dy := 0.006) -> void:
	var first := pos.size()
	for p in pts:
		vert(s + p.y, lat + p.x, dy, color, Vector2.ZERO, extra)
	var cw := Geometry2D.is_polygon_clockwise(pts)
	for k in range(1, pts.size() - 1):
		idx.append_array([first, first + k + 1, first + k] if cw else [first, first + k, first + k + 1])


func smooth_normals() -> void:
	nor.fill(Vector3.ZERO)
	for k in range(0, idx.size(), 3):
		var a := idx[k]
		var b := idx[k + 1]
		var d := idx[k + 2]
		var f := (pos[d] - pos[a]).cross(pos[b] - pos[a])
		nor[a] += f
		nor[b] += f
		nor[d] += f
	for k in nor.size():
		nor[k] = nor[k].normalized()


func instance(mat: Material, name: String, shadow := false) -> MeshInstance3D:
	if idx.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_CUSTOM0] = c0
	arr[Mesh.ARRAY_CUSTOM1] = c1
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
