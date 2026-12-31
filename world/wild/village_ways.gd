## village_ways.gd (v8.2): worn ways over the ground (lanes, tracks with two ruts, foot paths) and the wires between poles.
## ------------------------------------------------------------------
##   Ways.build(site, paths, look) -> Node3D      paths [[kind, width, [[x, z], ...]], ...]; draped over the ground, in chunks
##   Ways.wires(list) -> Node3D                   [x, y, z, x, y, z] each, hanging a little; never thinner than a pixel
extends RefCounted

const WAY = preload("res://world/wild/village_way.gdshader")
const WIRE = preload("res://world/wild/village_wire.gdshader")
const TEX := "res://assets/real/tex/tr_wildplaces/"
const STEP := 2.0
const KINDS := {"track": 0.0, "lane": 0.5, "foot": 1.0}


static func build(site: Site, paths: Array, look: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "ways"
	if paths.is_empty():
		return root
	var m := ShaderMaterial.new()
	m.shader = WAY
	m.set_shader_parameter("albedo_tex", load(TEX + "albedo.jpg"))
	m.set_shader_parameter("dust", look.dust)
	m.set_shader_parameter("snow", look.snow)
	m.render_priority = -8
	var chunks := {}
	for p: Array in paths:
		if p[0] == "walk":                                     # (v8.3) only where people stroll (life_folk.gd), on a paving that is there already
			continue
		var c := Curve2D.new()
		var pts: Array = p[2]
		for i in pts.size():
			var o := Vector2(pts[i][0], pts[i][1])
			var a := Vector2(pts[maxi(i - 1, 0)][0], pts[maxi(i - 1, 0)][1])
			var b := Vector2(pts[mini(i + 1, pts.size() - 1)][0], pts[mini(i + 1, pts.size() - 1)][1])
			c.add_point(o, (a - b) / 6.0, (b - a) / 6.0)
		var long := c.get_baked_length()
		if long < 2.0:
			continue
		var n := maxi(2, ceili(long / STEP))
		var half := float(p[1]) * 0.5 * 1.35
		var kind: float = KINDS.get(p[0], 0.0)
		var o0 := c.sample_baked(0.0)
		var key := Vector2i(floori(o0.x / 220.0), floori(o0.y / 220.0))
		var g: Dictionary = chunks.get_or_add(key, {"v": PackedVector3Array(), "u": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()})
		var base: int = g.v.size()
		for i in n + 1:
			var s := long * i / n
			var o := c.sample_baked(s, true)
			var d := (c.sample_baked(minf(s + 0.5, long), true) - c.sample_baked(maxf(s - 0.5, 0.0), true)).normalized()
			var side := Vector2(-d.y, d.x)
			var fade := minf(minf(s, long - s) / 2.5, 1.0)
			for k in 5:
				var u := k * 0.5 - 1.0
				var q := o + side * u * half
				g.v.append(Vector3(q.x, site.height(q.x, q.y) + 0.03, q.y))
				g.u.append(Vector2(u, s))
				g.c.append(Color(kind, fade, half * 0.1))
			if i < n:
				for k in 4:
					var a := base + i * 5 + k
					g.i.append_array(PackedInt32Array([a, a + 1, a + 5, a + 1, a + 6, a + 5]))
	for key: Vector2i in chunks:
		var g: Dictionary = chunks[key]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g.v
		arr[Mesh.ARRAY_TEX_UV] = g.u
		arr[Mesh.ARRAY_COLOR] = g.c
		arr[Mesh.ARRAY_INDEX] = g.i
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 420.0
		root.add_child(mi)
	return root


static func wires(list: Array) -> Node3D:
	if list.is_empty():
		return null
	var root := Node3D.new()
	root.name = "wires"
	var m := ShaderMaterial.new()
	m.shader = WIRE
	var chunks := {}
	for w: Array in list:
		var a := Vector3(w[0], w[1], w[2])
		var b := Vector3(w[3], w[4], w[5])
		var key := Vector2i(floori(a.x / 260.0), floori(a.z / 260.0))
		(chunks.get_or_add(key, []) as Array).append([a, b, float(w[6]) if w.size() > 6 else 0.022])
	for key: Vector2i in chunks:
		root.add_child(strands(chunks[key], m))
	return root


## Hanging ropes [from, to, sag as a share of the length], each a ribbon that turns to the camera.
static func strands(list: Array, m: Material, r := 0.012, parts := 10) -> MeshInstance3D:
	var v := PackedVector3Array()
	var t := PackedVector3Array()
	var u := PackedVector2Array()
	var idx := PackedInt32Array()
	for w: Array in list:
		var a: Vector3 = w[0]
		var b: Vector3 = w[1]
		var sag: float = float(w[2]) * a.distance_to(b)
		var base := v.size()
		for i in parts + 1:
			var f := float(i) / parts
			var p := a.lerp(b, f) - Vector3(0.0, 4.0 * sag * f * (1.0 - f), 0.0)
			var d := (b - a - Vector3(0.0, 4.0 * sag * (1.0 - 2.0 * f), 0.0)).normalized()
			for s: float in [-1.0, 1.0]:
				v.append(p)
				t.append(d)
				u.append(Vector2(s, r))
			if i < parts:
				var q := base + i * 2
				idx.append_array(PackedInt32Array([q, q + 1, q + 2, q + 1, q + 3, q + 2]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = t
	arr[Mesh.ARRAY_TEX_UV] = u
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
