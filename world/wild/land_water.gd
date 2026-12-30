## land_water.gd (v8.2): the water of invented land, from site.json "water" (tools/land/terrain.py):
##   {kind: "lake", level, poly: [[x, z], ...]}                         a level sheet, 7 m wider than the outline
##   {kind: "river", line: [[x, z, level, half width], ...]}            a ribbon along the bed
##   frozen: true on either: ice (the ground's own look of it)          kind "wash": a dry bed, nothing to draw
extends RefCounted

const WIDER := 7.0
## (tests: one more lake, when a place has none)
static var extra: Array = []


## One mesh each for all open water and all ice of the site: [open, frozen], null where there is none.
static func meshes(site: Site) -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = [null, null]
	for ice in 2:
		var v := PackedVector3Array()
		var c := PackedColorArray()
		var idx := PackedInt32Array()
		for w: Dictionary in (site.info.get("water", []) as Array) + extra:
			if int(bool(w.get("frozen", false))) != ice:
				continue
			if w.kind == "lake":
				_lake(w, v, c, idx)
			elif w.kind == "river":
				_river(w, v, c, idx)
		if idx.is_empty():
			continue
		var n := PackedVector3Array()
		n.resize(v.size())
		n.fill(Vector3.UP)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out[ice] = m
	return out


static func _lake(w: Dictionary, v: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array) -> void:
	var p := PackedVector2Array()
	for q: Array in w.poly:
		var a := Vector2(q[0], q[1])
		if p.is_empty() or a.distance_squared_to(p[p.size() - 1]) > 1.0:
			p.append(a)
	if p.size() > 3 and p[0].distance_squared_to(p[p.size() - 1]) < 1.0:
		p.remove_at(p.size() - 1)
	for o in Geometry2D.offset_polygon(p, WIDER):
		if Geometry2D.is_polygon_clockwise(o) != Geometry2D.is_polygon_clockwise(p):
			continue # (a hole)
		var t := Geometry2D.triangulate_polygon(o)
		var base := v.size()
		for a in o:
			v.append(Vector3(a.x, float(w.level), a.y))
			c.append(Color(0.5, 0.5, 0.0))
		for i in range(0, t.size(), 3):
			_tri(v, idx, base + t[i], base + t[i + 1], base + t[i + 2])


static func _river(w: Dictionary, v: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array) -> void:
	var l: Array = w.line
	for i in l.size():
		var a: Array = l[maxi(i - 1, 0)]
		var b: Array = l[mini(i + 1, l.size() - 1)]
		var d := Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1]))
		var fall := (float(a[2]) - float(b[2])) / maxf(d.length(), 0.1)
		d = d.normalized() * (1.0 if fall >= 0.0 else -1.0)
		var half := float(l[i][3]) + WIDER * 0.6
		var side := Vector2(-d.y, d.x) * (1.0 if fall >= 0.0 else -1.0)
		var speed := clampf(0.30 + absf(fall) * 9.0, 0.0, 1.0)
		for s: float in [-1.0, 0.0, 1.0]:
			v.append(Vector3(float(l[i][0]) + side.x * half * s, float(l[i][2]), float(l[i][1]) + side.y * half * s))
			c.append(Color(d.x * 0.5 + 0.5, d.y * 0.5 + 0.5, speed * (1.0 if s == 0.0 else 0.45)))
		if i > 0:
			var q := v.size() - 6
			for k in 2:
				_tri(v, idx, q + k, q + k + 1, q + k + 3)
				_tri(v, idx, q + k + 1, q + k + 4, q + k + 3)


## Godot's front faces go clockwise: seen from above here.
static func _tri(v: PackedVector3Array, idx: PackedInt32Array, a: int, b: int, c: int) -> void:
	if (v[b] - v[a]).cross(v[c] - v[a]).y > 0.0:
		idx.append_array(PackedInt32Array([a, c, b]))
	else:
		idx.append_array(PackedInt32Array([a, b, c]))
